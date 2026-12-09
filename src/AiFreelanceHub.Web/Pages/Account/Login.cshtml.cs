using AiFreelanceHub.Web.Authentication;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using System.ComponentModel.DataAnnotations;
using System.Security.Claims;

namespace AiFreelanceHub.Web.Pages.Account;

public sealed class LoginModel(
    IAccountRepository accounts,
    IPasswordHasher<AccountCredential> passwordHasher,
    ILogger<LoginModel> logger) : PageModel
{
    [BindProperty]
    public InputModel Input { get; set; } = new();

    public string? ReturnUrl { get; private set; }

    public void OnGet(string? returnUrl = null) => ReturnUrl = returnUrl;

    public async Task<IActionResult> OnPostAsync(string? returnUrl = null, CancellationToken cancellationToken = default)
    {
        ReturnUrl = returnUrl;
        if (!ModelState.IsValid) return Page();

        var account = await accounts.FindByEmailAsync(Input.Email, cancellationToken);
        var validHash = account is not null && VerifyPassword(account);
        if (!validHash || !string.Equals(account!.AccountStatus, "Active", StringComparison.Ordinal))
        {
            ModelState.AddModelError(string.Empty, "Email or password is incorrect.");
            return Page();
        }

        if (!HasValidProfileContract(account))
        {
            logger.LogError("Account {AccountId} has an inconsistent role/profile relationship.", account.AccountId);
            ModelState.AddModelError(string.Empty, "This account is not configured correctly. Contact an administrator.");
            return Page();
        }

        var claims = new List<Claim>
        {
            new(ClaimTypes.NameIdentifier, account.AccountId.ToString(System.Globalization.CultureInfo.InvariantCulture)),
            new(ClaimTypes.Name, account.Email),
            new(ClaimTypes.Role, account.Role)
        };
        if (account.ClientId is int clientId) claims.Add(new Claim("ClientId", clientId.ToString(System.Globalization.CultureInfo.InvariantCulture)));
        if (account.FreelancerId is int freelancerId) claims.Add(new Claim("FreelancerId", freelancerId.ToString(System.Globalization.CultureInfo.InvariantCulture)));

        var identity = new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme);
        await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme,
            new ClaimsPrincipal(identity), new AuthenticationProperties { IsPersistent = false, AllowRefresh = true });

        if (!string.IsNullOrWhiteSpace(ReturnUrl) && Url.IsLocalUrl(ReturnUrl)) return LocalRedirect(ReturnUrl);
        return RedirectToPage(account.Role switch
        {
            "Client" => "/Projects/Mine",
            "Freelancer" => "/Projects/Index",
            "Admin" => "/Admin/Index",
            "Manager" => "/Management/Index",
            _ => "/Index"
        });
    }

    private bool VerifyPassword(AccountCredential account)
    {
        try
        {
            return passwordHasher.VerifyHashedPassword(account, account.PasswordHash, Input.Password) != PasswordVerificationResult.Failed;
        }
        catch (FormatException)
        {
            // Sample data includes non-login profiles whose placeholder is not a password hash.
            return false;
        }
    }

    private static bool HasValidProfileContract(AccountCredential account) => account.Role switch
    {
        "Client" => account.ClientId is > 0 && account.FreelancerId is null,
        "Freelancer" => account.FreelancerId is > 0 && account.ClientId is null,
        "Admin" or "Manager" => account.ClientId is null && account.FreelancerId is null,
        _ => false
    };

    public sealed class InputModel
    {
        [Required, EmailAddress, StringLength(256)]
        public string Email { get; set; } = string.Empty;

        [Required, StringLength(256, MinimumLength = 1)]
        public string Password { get; set; } = string.Empty;
    }
}
