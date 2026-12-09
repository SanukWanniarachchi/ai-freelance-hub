using System.ComponentModel.DataAnnotations;
using AiFreelanceHub.Web.Authentication;
using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Account;

public class RegisterModel(LiveDatabase db, IPasswordHasher<AccountCredential> hasher) : PageModel
{
    [BindProperty] public AccountInput Input { get; set; } = new();

    public IActionResult OnGet(string? role)
    {
        if (User.Identity?.IsAuthenticated == true) return RedirectToPage("/Index");
        Input.Role = role == "Client" ? "Client" : "Freelancer";
        return Page();
    }

    public async Task<IActionResult> OnPostAsync(CancellationToken ct)
    {
        if (User.Identity?.IsAuthenticated == true) return RedirectToPage("/Index");
        if (Input.Role is not ("Client" or "Freelancer")) ModelState.AddModelError("Input.Role", "Choose client or freelancer.");
        if (Input.Role == "Client" && string.IsNullOrWhiteSpace(Input.Country))
            ModelState.AddModelError("Input.Country", "Enter your country.");
        if (Input.Role == "Freelancer" && (Input.HourlyRate is not decimal rate || rate <= 0 ||
            rate > 9999999999.99m || rate != decimal.Round(rate, 2)))
            ModelState.AddModelError("Input.HourlyRate", "Enter a positive hourly rate with up to two decimal places.");
        if (!ModelState.IsValid) return Page();

        var email = Input.Email.Trim();
        var hash = hasher.HashPassword(new AccountCredential(0, email, "", Input.Role, "Active", null, null), Input.Password);
        try
        {
            await db.WriteAsync("""
                SET XACT_ABORT ON;
                BEGIN TRANSACTION;
                INSERT dbo.Accounts (Email, PasswordHash, Role) VALUES (@email, @hash, @role);
                DECLARE @accountId int = CONVERT(int, SCOPE_IDENTITY());
                IF @role = N'Client'
                    INSERT dbo.Clients (AccountId, CompanyName, Country) VALUES (@accountId, @name, @country);
                ELSE
                    INSERT dbo.Freelancers (AccountId, FullName, HourlyRate) VALUES (@accountId, @name, @rate);
                COMMIT TRANSACTION;
                """, ct, Text("@email", 256, email), Text("@hash", 512, hash), Text("@role", 20, Input.Role),
                Text("@name", 150, Input.Name.Trim()), Text("@country", 60, Input.Country?.Trim()), Money("@rate", Input.HourlyRate ?? 0));
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            ModelState.AddModelError(string.Empty, "This registration could not be completed. Try signing in if you already have an account.");
            return Page();
        }

        TempData["RegistrationMessage"] = "Account created. Sign in to open your workspace.";
        return RedirectToPage("/Account/Login");
    }

    public class AccountInput
    {
        [Required, EmailAddress, StringLength(256)] public string Email { get; set; } = "";
        [Required, StringLength(128, MinimumLength = 12), DataType(DataType.Password)] public string Password { get; set; } = "";
        [Required] public string Role { get; set; } = "Freelancer";
        [Required, StringLength(150)] public string Name { get; set; } = "";
        [StringLength(60)] public string? Country { get; set; }
        public decimal? HourlyRate { get; set; }
    }
}
