using AiFreelanceHub.Web.Authentication;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AiFreelanceHub.Web.Pages.Account;

public sealed class SwitchModeModel(IAccountRepository accounts) : PageModel
{
    public IActionResult OnGet() => RedirectToPage("/Index");

    public async Task<IActionResult> OnPostAsync(string mode, CancellationToken ct)
    {
        if (mode is not ("Client" or "Freelancer")) return BadRequest();

        var email = User.Identity?.Name;
        var account = email is null ? null : await accounts.FindByEmailAsync(email, ct);
        if (account is null || account.AccountStatus != "Active") return Challenge();

        var hasTargetProfile = mode == "Client" ? account.ClientId is > 0 : account.FreelancerId is > 0;
        if (!hasTargetProfile)
        {
            return RedirectToPage("/Account/ActivateProfile", new { mode });
        }

        var principal = AccountPrincipalFactory.CreatePrincipal(account, mode);
        await HttpContext.SignInAsync(
            CookieAuthenticationDefaults.AuthenticationScheme,
            principal,
            new AuthenticationProperties { IsPersistent = false, AllowRefresh = true });

        return RedirectToPage(mode == "Client" ? "/Projects/Mine" : "/Projects/Index");
    }
}
