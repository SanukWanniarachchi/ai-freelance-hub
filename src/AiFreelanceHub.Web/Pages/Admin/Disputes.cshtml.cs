using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Admin;

public class DisputesModel(LiveDatabase db) : PageModel
{
    public List<DisputeRow> Items { get; private set; } = [];
    [TempData] public string? Message { get; set; }

    public async Task OnGetAsync(CancellationToken ct)
    {
        Items = await db.ReadAsync("""
            SELECT d.DisputeId, p.Title, u.Email, d.Reason, d.Status, d.Resolution
            FROM dbo.AssignmentDisputes AS d JOIN dbo.Assignments AS a ON a.AssignmentId = d.AssignmentId
            JOIN dbo.Projects AS p ON p.ProjectId = a.ProjectId JOIN dbo.Accounts AS u ON u.AccountId = d.ReporterAccountId
            ORDER BY d.CreatedAt DESC
            """, r => new DisputeRow(r.GetInt32(0), r.GetString(1), r.GetString(2), r.GetString(3), r.GetString(4),
                r.IsDBNull(5) ? null : r.GetString(5)), ct);
    }

    public async Task<IActionResult> OnPostResolveAsync(int id, string? resolution, CancellationToken ct)
    {
        resolution = resolution?.Trim();
        if (string.IsNullOrEmpty(resolution) || resolution.Length > 1000)
        {
            Message = "Enter a resolution up to 1,000 characters.";
            return RedirectToPage();
        }

        var changed = await db.WriteAsync("""
            UPDATE dbo.AssignmentDisputes
            SET Status = N'Resolved', Resolution = @resolution, ResolvedAt = SYSUTCDATETIME()
            WHERE DisputeId = @id AND Status = N'Open';
            """, ct, Id("@id", id), Text("@resolution", 1000, resolution));
        if (changed == 0) return NotFound();
        Message = "Dispute resolved.";
        return RedirectToPage();
    }

    public record DisputeRow(int Id, string Title, string Reporter, string Reason, string Status, string? Resolution);
}
