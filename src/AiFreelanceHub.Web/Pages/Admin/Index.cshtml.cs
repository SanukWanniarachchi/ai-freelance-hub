using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Admin;

public class IndexModel(LiveDatabase db) : PageModel
{
    public List<AccountRow> Accounts { get; private set; } = [];
    public List<ProjectRow> Projects { get; private set; } = [];
    public List<PaymentRow> Payments { get; private set; } = [];
    [TempData] public string? Message { get; set; }

    public async Task OnGetAsync(CancellationToken ct)
    {
        Accounts = await db.ReadAsync("""
            SELECT a.AccountId, COALESCE(a.Username, a.Email), a.Email,
                   CASE
                       WHEN c.ClientId IS NOT NULL AND f.FreelancerId IS NOT NULL THEN N'Buyer & Seller'
                       WHEN c.ClientId IS NOT NULL THEN N'Buyer (Client)'
                       ELSE N'Seller (Freelancer)'
                   END,
                   a.AccountStatus
            FROM dbo.Accounts AS a
            LEFT JOIN dbo.Clients AS c ON c.AccountId = a.AccountId
            LEFT JOIN dbo.Freelancers AS f ON f.AccountId = a.AccountId
            WHERE a.Role IN (N'Client', N'Freelancer') ORDER BY a.Email
            """, r => new AccountRow(r.GetInt32(0), r.GetString(1), r.GetString(2), r.GetString(3), r.GetString(4)), ct);
        Projects = await db.ReadAsync("""
            SELECT p.ProjectId, p.Title, p.Status, COUNT(q.ProposalId)
            FROM dbo.Projects AS p LEFT JOIN dbo.Proposals AS q ON q.ProjectId = p.ProjectId
            GROUP BY p.ProjectId, p.Title, p.Status, p.CreatedAt ORDER BY p.CreatedAt DESC
            """, r => new ProjectRow(r.GetInt32(0), r.GetString(1), r.GetString(2), r.GetInt32(3)), ct);
        Payments = await db.ReadAsync("""
            SELECT d.PaymentId, p.Title, d.Amount, d.Status
            FROM dbo.Payments AS d JOIN dbo.Assignments AS a ON a.AssignmentId = d.AssignmentId
            JOIN dbo.Projects AS p ON p.ProjectId = a.ProjectId ORDER BY d.PaidAt DESC, d.PaymentId DESC
            """, r => new PaymentRow(r.GetInt32(0), r.GetString(1), r.GetDecimal(2), r.GetString(3)), ct);
    }

    public async Task<IActionResult> OnPostAccountAsync(int id, string status, CancellationToken ct)
    {
        if (status is not ("Active" or "Suspended")) return BadRequest();
        var changed = await db.WriteAsync("""
            UPDATE dbo.Accounts SET AccountStatus = @status, UpdatedAt = SYSUTCDATETIME()
            WHERE AccountId = @id AND Role IN (N'Client', N'Freelancer') AND AccountStatus IN (N'Active', N'Suspended');
            """, ct, Id("@id", id), Text("@status", 20, status));
        if (changed == 0) return NotFound();
        Message = "Account status updated.";
        return RedirectToPage();
    }

    public async Task<IActionResult> OnPostPaymentAsync(int id, string status, CancellationToken ct)
    {
        if (status is not ("Confirmed" or "Failed")) return BadRequest();
        try
        {
            var changed = await db.WriteAsync("""
                UPDATE dbo.Payments SET Status = @status WHERE PaymentId = @id AND Status = N'Pending';
                """, ct, Id("@id", id), Text("@status", 20, status));
            if (changed == 0) return NotFound();
            Message = "Payment status updated.";
        }
        catch (SqlException ex) when (ex.Number == 54001)
        {
            Message = "Confirming this payment would exceed the agreed project amount.";
        }

        return RedirectToPage();
    }

    public record AccountRow(int Id, string Username, string Email, string Role, string Status);
    public record ProjectRow(int Id, string Title, string Status, int Proposals);
    public record PaymentRow(int Id, string Project, decimal Amount, string Status);
}
