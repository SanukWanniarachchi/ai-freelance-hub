using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Admin;

public class CatalogModel(LiveDatabase db) : PageModel
{
    public List<CatalogRow> Skills { get; private set; } = [];
    public List<CatalogRow> Services { get; private set; } = [];
    [TempData] public string? Message { get; set; }

    public async Task OnGetAsync(CancellationToken ct)
    {
        Skills = await db.ReadAsync("SELECT SkillId, SkillName FROM dbo.Skills ORDER BY SkillName",
            r => new CatalogRow(r.GetInt32(0), r.GetString(1), null), ct);
        Services = await db.ReadAsync("SELECT ServiceId, ServiceName, Description FROM dbo.Services ORDER BY ServiceName",
            r => new CatalogRow(r.GetInt32(0), r.GetString(1), r.GetString(2)), ct);
    }

    public async Task<IActionResult> OnPostSaveAsync(string kind, int? id, string? name, string? description, CancellationToken ct)
    {
        name = name?.Trim();
        description = description?.Trim();
        if (kind is not ("skill" or "service") || (id.HasValue && id.Value < 1)) return BadRequest();
        if (string.IsNullOrEmpty(name) || name.Length > 100 ||
            (kind == "service" && (string.IsNullOrEmpty(description) || description.Length > 500)))
        {
            Message = "Enter a name up to 100 characters and a service description up to 500 characters.";
            return RedirectToPage();
        }

        var sql = (kind, id.HasValue) switch
        {
            ("skill", false) => "INSERT dbo.Skills (SkillName) VALUES (@name);",
            ("skill", true) => "UPDATE dbo.Skills SET SkillName = @name WHERE SkillId = @id;",
            ("service", false) => "INSERT dbo.Services (ServiceName, Description) VALUES (@name, @description);",
            _ => "UPDATE dbo.Services SET ServiceName = @name, Description = @description WHERE ServiceId = @id;"
        };
        try
        {
            var changed = await db.WriteAsync(sql, ct, Id("@id", id), Text("@name", 100, name), Text("@description", 500, description));
            if (changed == 0) return NotFound();
            Message = "Catalog entry saved.";
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            Message = "That name is already in the catalog.";
        }
        return RedirectToPage();
    }

    public record CatalogRow(int Id, string Name, string? Description);
}
