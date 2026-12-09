using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using AiFreelanceHub.Web.Authentication;
using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Account;

public sealed class ActivateProfileModel(LiveDatabase db, IAccountRepository accounts) : PageModel
{
    [BindProperty] public string TargetMode { get; set; } = "Freelancer";
    [BindProperty, StringLength(150)] public string? DisplayName { get; set; }
    [BindProperty, StringLength(60)] public string? Country { get; set; }
    [BindProperty] public decimal? HourlyRate { get; set; }
    [BindProperty, StringLength(500)] public string? Bio { get; set; }

    public async Task<IActionResult> OnGetAsync(string? mode, CancellationToken ct)
    {
        var account = await LoadAccountAsync(ct);
        if (account is null) return Challenge();

        TargetMode = mode == "Client" ? "Client" : "Freelancer";
        if ((TargetMode == "Client" && account.ClientId is > 0) ||
            (TargetMode == "Freelancer" && account.FreelancerId is > 0))
        {
            var principal = AccountPrincipalFactory.CreatePrincipal(account, TargetMode);
            await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme, principal,
                new AuthenticationProperties { IsPersistent = false, AllowRefresh = true });
            return RedirectToPage(TargetMode == "Client" ? "/Projects/Mine" : "/Projects/Index");
        }

        // Pre-fill sensible name from their existing profile if available
        if (TargetMode == "Freelancer" && account.ClientId is int cid)
        {
            var existing = await db.ReadAsync("SELECT CompanyName FROM dbo.Clients WHERE ClientId = @id",
                r => r.GetString(0), ct, Id("@id", cid));
            DisplayName = existing.FirstOrDefault();
        }
        else if (TargetMode == "Client" && account.FreelancerId is int fid)
        {
            var existing = await db.ReadAsync("SELECT FullName FROM dbo.Freelancers WHERE FreelancerId = @id",
                r => r.GetString(0), ct, Id("@id", fid));
            DisplayName = existing.FirstOrDefault();
        }

        return Page();
    }

    public async Task<IActionResult> OnPostAsync(CancellationToken ct)
    {
        var account = await LoadAccountAsync(ct);
        if (account is null) return Challenge();

        if (TargetMode is not ("Client" or "Freelancer")) return BadRequest();
        DisplayName = DisplayName?.Trim();
        Country = Country?.Trim();
        Bio = Bio?.Trim();

        if (string.IsNullOrWhiteSpace(DisplayName) || DisplayName.Length > 150)
            ModelState.AddModelError(nameof(DisplayName), TargetMode == "Client" ? "Enter your company or buyer name." : "Enter your full name.");

        if (TargetMode == "Client" && (string.IsNullOrWhiteSpace(Country) || Country.Length > 60))
            ModelState.AddModelError(nameof(Country), "Enter your country.");

        if (TargetMode == "Freelancer" && (HourlyRate is not decimal rate || rate <= 0 ||
            rate > 9999999999.99m || rate != decimal.Round(rate, 2)))
            ModelState.AddModelError(nameof(HourlyRate), "Enter a positive hourly rate in LKR.");

        if (!ModelState.IsValid) return Page();

        try
        {
            if (TargetMode == "Client")
            {
                await db.WriteAsync("""
                    IF NOT EXISTS (SELECT 1 FROM dbo.Clients WHERE AccountId = @accountId)
                        INSERT dbo.Clients (AccountId, CompanyName, Country) VALUES (@accountId, @name, @country);
                    """, ct, Id("@accountId", account.AccountId), Text("@name", 150, DisplayName), Text("@country", 60, Country));
            }
            else
            {
                await db.WriteAsync("""
                    IF NOT EXISTS (SELECT 1 FROM dbo.Freelancers WHERE AccountId = @accountId)
                        INSERT dbo.Freelancers (AccountId, FullName, HourlyRate, Bio) VALUES (@accountId, @name, @rate, @bio);
                    """, ct, Id("@accountId", account.AccountId), Text("@name", 150, DisplayName),
                    Money("@rate", HourlyRate!.Value), Text("@bio", 500, string.IsNullOrWhiteSpace(Bio) ? null : Bio));
            }
        }
        catch (SqlException)
        {
            ModelState.AddModelError(string.Empty, "Could not activate that profile. Please check your details and try again.");
            return Page();
        }

        var updated = await LoadAccountAsync(ct);
        if (updated is null) return Challenge();

        var principal = AccountPrincipalFactory.CreatePrincipal(updated, TargetMode);
        await HttpContext.SignInAsync(
            CookieAuthenticationDefaults.AuthenticationScheme,
            principal,
            new AuthenticationProperties { IsPersistent = false, AllowRefresh = true });

        TempData["Message"] = TargetMode == "Client"
            ? "Buyer mode activated! You can now post projects and hire talent."
            : "Seller mode activated! Add your AI skills in your profile and start bidding.";

        return RedirectToPage(TargetMode == "Client" ? "/Projects/Mine" : "/Profile/Index",
            TargetMode == "Freelancer" ? new { mode = "Freelancer" } : null);
    }

    private async Task<AccountCredential?> LoadAccountAsync(CancellationToken ct)
    {
        var email = User.Identity?.Name;
        var account = email is null ? null : await accounts.FindByEmailAsync(email, ct);
        return account is not null && account.AccountStatus == "Active" && account.Role is "Client" or "Freelancer"
            ? account
            : null;
    }
}
