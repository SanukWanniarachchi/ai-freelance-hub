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
    public bool IsStaffPortal { get; private set; }

    public void OnGet(string? returnUrl = null, string? areaHint = null)
    {
        ReturnUrl = returnUrl;
        IsStaffPortal = string.Equals(areaHint, "staff", StringComparison.OrdinalIgnoreCase);
    }

    public async Task<IActionResult> OnPostAsync(string? returnUrl = null, string? areaHint = null, CancellationToken cancellationToken = default)
    {
        ReturnUrl = returnUrl;
        IsStaffPortal = string.Equals(areaHint, "staff", StringComparison.OrdinalIgnoreCase);
        if (!ModelState.IsValid) return Page();

        var account = await accounts.FindByEmailAsync(Input.Email, cancellationToken);
        var validHash = account is not null && VerifyPassword(account);
        if (!validHash || !string.Equals(account!.AccountStatus, "Active", StringComparison.Ordinal))
        {
            ModelState.AddModelError(string.Empty, "Email or password is incorrect.");
            return Page();
        }

        if (IsStaffPortal && account.Role is not ("Admin" or "Manager"))
        {
            ModelState.AddModelError(string.Empty, "This portal is for Admin and Manager accounts only. Use the regular sign-in page for Buyer/Seller accounts.");
            return Page();
        }

        if (!AccountPrincipalFactory.HasValidProfileContract(account))
        {
            logger.LogError("Account {AccountId} has an inconsistent role/profile relationship.", account.AccountId);
            ModelState.AddModelError(string.Empty, "This account is not configured correctly. Contact an administrator.");
            return Page();
        }

        var activeMode = AccountPrincipalFactory.ResolveActiveMode(account);
        var principal = AccountPrincipalFactory.CreatePrincipal(account, activeMode);
        await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme,
            principal, new AuthenticationProperties { IsPersistent = false, AllowRefresh = true });

        if (!string.IsNullOrWhiteSpace(ReturnUrl) && Url.IsLocalUrl(ReturnUrl)) return LocalRedirect(ReturnUrl);
        return RedirectToPage(activeMode switch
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

    public sealed class InputModel
    {
        [Required(ErrorMessage = "Enter your username or email."), StringLength(256, MinimumLength = 3)]
        public string Email { get; set; } = string.Empty;

        [Required(ErrorMessage = "Enter your password."), StringLength(256, MinimumLength = 1)]
        public string Password { get; set; } = string.Empty;
    }
}
