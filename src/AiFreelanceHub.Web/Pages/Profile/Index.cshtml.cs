using System.Security.Claims;
using System.Text.Json;
using AiFreelanceHub.Web.Data;
using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Profile;

public class IndexModel(LiveDatabase db, ICurrentUser user, LookupRepository catalog) : PageModel
{
    public string ActiveEditMode { get; private set; } = "Client";
    public bool IsClient => ActiveEditMode == "Client";
    public bool HasClientProfile => user.ClientId is not null;
    public bool HasFreelancerProfile => user.FreelancerId is not null;
    public string Username => User.FindFirstValue("Username") ?? User.Identity?.Name ?? "";
    public ProfileRow? Profile { get; private set; }
    public IReadOnlyList<LookupItem> Skills { get; private set; } = [];
    public IReadOnlyList<LookupItem> Services { get; private set; } = [];
    public List<int> SelectedSkills { get; private set; } = [];
    public List<int> SelectedServices { get; private set; } = [];
    [TempData] public string? Message { get; set; }

    private string ResolveMode(string? requested)
    {
        var claimMode = User.FindFirstValue("ActiveMode");
        var choice = requested is "Client" or "Freelancer" ? requested : claimMode;
        if (choice == "Client" && user.ClientId is not null) return "Client";
        if (choice == "Freelancer" && user.FreelancerId is not null) return "Freelancer";
        return user.ClientId is not null ? "Client" : "Freelancer";
    }

    public async Task<IActionResult> OnGetAsync(string? mode, CancellationToken ct)
    {
        ActiveEditMode = ResolveMode(mode);
        if (ActiveEditMode == "Client" && user.ClientId is int client)
        {
            Profile = (await db.ReadAsync("SELECT CompanyName, Country FROM dbo.Clients WHERE ClientId = @id",
                r => new ProfileRow(r.GetString(0), r.GetString(1), null, null), ct, Id("@id", client))).SingleOrDefault();
        }
        else if (ActiveEditMode == "Freelancer" && user.FreelancerId is int freelancer)
        {
            Profile = (await db.ReadAsync("SELECT FullName, HourlyRate, Bio FROM dbo.Freelancers WHERE FreelancerId = @id",
                r => new ProfileRow(r.GetString(0), null, r.GetDecimal(1), r.IsDBNull(2) ? null : r.GetString(2)), ct,
                Id("@id", freelancer))).SingleOrDefault();
            Skills = await catalog.ListSkillsAsync(ct);
            Services = await catalog.ListServicesAsync(ct);
            SelectedSkills = await db.ReadAsync("SELECT SkillId FROM dbo.FreelancerSkills WHERE FreelancerId = @id", r => r.GetInt32(0), ct, Id("@id", freelancer));
            SelectedServices = await db.ReadAsync("SELECT ServiceId FROM dbo.FreelancerServices WHERE FreelancerId = @id", r => r.GetInt32(0), ct, Id("@id", freelancer));
        }
        return Profile is null ? NotFound() : Page();
    }

    public async Task<IActionResult> OnPostAsync(string? mode, string? name, string? country, decimal? rate, string? bio,
        int[] skillIds, int[] serviceIds, CancellationToken ct)
    {
        ActiveEditMode = ResolveMode(mode);
        name = name?.Trim();
        country = country?.Trim();
        if (!ModelState.IsValid || string.IsNullOrEmpty(name) || name.Length > 150)
        {
            Message = "Enter a profile name up to 150 characters.";
            return RedirectToPage(new { mode = ActiveEditMode });
        }

        if (ActiveEditMode == "Client" && user.ClientId is int client)
        {
            if (string.IsNullOrEmpty(country) || country.Length > 60)
            {
                Message = "Enter a country up to 60 characters.";
                return RedirectToPage(new { mode = ActiveEditMode });
            }

            await db.WriteAsync("UPDATE dbo.Clients SET CompanyName = @name, Country = @country WHERE ClientId = @id",
                ct, Id("@id", client), Text("@name", 150, name), Text("@country", 60, country));
        }
        else if (ActiveEditMode == "Freelancer" && user.FreelancerId is int freelancer)
        {
            if (rate is not decimal hourlyRate || hourlyRate <= 0 || hourlyRate > 9999999999.99m ||
                decimal.Round(hourlyRate, 2) != hourlyRate || bio?.Length > 500 || skillIds.Length > 100 || serviceIds.Length > 100)
            {
                Message = "Check the hourly rate, bio length, and skill and service selections.";
                return RedirectToPage(new { mode = ActiveEditMode });
            }
            try
            {
                await db.WriteAsync("""
                    SET XACT_ABORT ON;
                    BEGIN TRANSACTION;
                    UPDATE dbo.Freelancers SET FullName = @name, HourlyRate = @rate, Bio = @bio WHERE FreelancerId = @id;
                    DELETE FROM dbo.FreelancerSkills WHERE FreelancerId = @id;
                    DELETE FROM dbo.FreelancerServices WHERE FreelancerId = @id;
                    INSERT dbo.FreelancerSkills (FreelancerId, SkillId)
                    SELECT @id, CONVERT(int, [value]) FROM OPENJSON(@skills);
                    INSERT dbo.FreelancerServices (FreelancerId, ServiceId)
                    SELECT @id, CONVERT(int, [value]) FROM OPENJSON(@services);
                    COMMIT TRANSACTION;
                    """, ct, Id("@id", freelancer), Text("@name", 150, name), Money("@rate", hourlyRate), Text("@bio", 500, bio),
                    Text("@skills", 2000, JsonSerializer.Serialize(skillIds.Distinct())), Text("@services", 2000, JsonSerializer.Serialize(serviceIds.Distinct())));
            }
            catch (SqlException ex) when (ex.Number == 547)
            {
                Message = "A skill or service is unavailable. Try again with a current selection.";
                return RedirectToPage(new { mode = ActiveEditMode });
            }
        }
        else return Forbid();

        Message = "Profile saved.";
        return RedirectToPage(new { mode = ActiveEditMode });
    }

    public record ProfileRow(string Name, string? Country, decimal? Rate, string? Bio);
}
