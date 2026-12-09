using System.ComponentModel.DataAnnotations;
using System.Text.RegularExpressions;
using AiFreelanceHub.Web.Authentication;
using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Account;

public partial class RegisterModel(LiveDatabase db, IPasswordHasher<AccountCredential> hasher) : PageModel
{
    [BindProperty] public AccountInput Input { get; set; } = new();

    [GeneratedRegex("^[A-Za-z0-9_.-]{3,32}$")]
    private static partial Regex UsernamePattern();

    public IActionResult OnGet(string? role)
    {
        if (User.Identity?.IsAuthenticated == true) return RedirectToPage("/Index");
        Input.Role = role is "Client" or "Freelancer" or "Both" ? role : "Both";
        return Page();
    }

    public async Task<IActionResult> OnPostAsync(CancellationToken ct)
    {
        if (User.Identity?.IsAuthenticated == true) return RedirectToPage("/Index");

        Input.Username = Input.Username.Trim();
        Input.Email = Input.Email.Trim();
        Input.Name = Input.Name.Trim();
        Input.CompanyName = Input.CompanyName?.Trim();
        Input.Country = Input.Country?.Trim();

        if (!UsernamePattern().IsMatch(Input.Username))
            ModelState.AddModelError("Input.Username", "Use 3–32 letters, numbers, dots, hyphens, or underscores.");

        if (Input.Role is not ("Client" or "Freelancer" or "Both"))
            ModelState.AddModelError("Input.Role", "Choose how you want to start.");

        var wantsClient = Input.Role is "Client" or "Both";
        var wantsFreelancer = Input.Role is "Freelancer" or "Both";

        if (wantsClient && string.IsNullOrWhiteSpace(Input.Country))
            ModelState.AddModelError("Input.Country", "Enter your country for your buyer profile.");

        if (wantsFreelancer && (Input.HourlyRate is not decimal rate || rate <= 0 ||
            rate > 9999999999.99m || rate != decimal.Round(rate, 2)))
            ModelState.AddModelError("Input.HourlyRate", "Enter a positive hourly rate (LKR) with up to two decimal places.");

        if (!ModelState.IsValid) return Page();

        var primaryRole = wantsClient ? "Client" : "Freelancer";
        var companyName = string.IsNullOrWhiteSpace(Input.CompanyName) ? Input.Name : Input.CompanyName;
        var hash = hasher.HashPassword(
            new AccountCredential(0, Input.Email, "", primaryRole, "Active", null, null, Input.Username),
            Input.Password);

        try
        {
            await db.WriteAsync("""
                SET XACT_ABORT ON;
                BEGIN TRANSACTION;
                INSERT dbo.Accounts (Username, Email, PasswordHash, Role)
                VALUES (@username, @email, @hash, @role);
                DECLARE @accountId int = CONVERT(int, SCOPE_IDENTITY());
                IF @createClient = 1
                    INSERT dbo.Clients (AccountId, CompanyName, Country)
                    VALUES (@accountId, @company, @country);
                IF @createFreelancer = 1
                    INSERT dbo.Freelancers (AccountId, FullName, HourlyRate)
                    VALUES (@accountId, @name, @rate);
                COMMIT TRANSACTION;
                """, ct,
                Text("@username", 50, Input.Username),
                Text("@email", 256, Input.Email),
                Text("@hash", 512, hash),
                Text("@role", 20, primaryRole),
                Id("@createClient", wantsClient ? 1 : 0),
                Id("@createFreelancer", wantsFreelancer ? 1 : 0),
                Text("@company", 150, companyName),
                Text("@name", 150, Input.Name),
                Text("@country", 60, Input.Country),
                Money("@rate", Input.HourlyRate ?? 0));
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            var isUsernameConflict = ex.Message.Contains("Username", StringComparison.OrdinalIgnoreCase);
            ModelState.AddModelError(
                isUsernameConflict ? "Input.Username" : string.Empty,
                isUsernameConflict
                    ? "That username is already taken. Pick another one."
                    : "This email is already registered. Try signing in instead.");
            return Page();
        }

        TempData["RegistrationMessage"] = $"Account @{Input.Username} created. Sign in with your username or email.";
        return RedirectToPage("/Account/Login");
    }

    public class AccountInput
    {
        [Required(ErrorMessage = "Choose a username."), StringLength(32, MinimumLength = 3)]
        public string Username { get; set; } = "";

        [Required(ErrorMessage = "Enter your full name."), StringLength(150)]
        public string Name { get; set; } = "";

        [Required(ErrorMessage = "Enter your email."), EmailAddress, StringLength(256)]
        public string Email { get; set; } = "";

        [Required(ErrorMessage = "Choose a password (12+ characters)."), StringLength(128, MinimumLength = 12), DataType(DataType.Password)]
        public string Password { get; set; } = "";

        [Required] public string Role { get; set; } = "Both";

        [StringLength(150)] public string? CompanyName { get; set; }
        [StringLength(60)] public string? Country { get; set; }
        public decimal? HourlyRate { get; set; }
    }
}
