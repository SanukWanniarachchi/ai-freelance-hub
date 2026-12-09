using System.Security.Claims;
using AiFreelanceHub.Web.Data;
using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Workspace;

public class AssignmentModel(LiveDatabase db, ICurrentUser user) : PageModel
{
    public bool IsClient => Selected?.IsClientSide ?? (user.ClientId is not null);
    public List<AssignmentRow> Assignments { get; private set; } = [];
    public List<PaymentRow> Payments { get; private set; } = [];
    public List<ReviewRow> Reviews { get; private set; } = [];
    public List<DisputeRow> Disputes { get; private set; } = [];
    public AssignmentRow? Selected { get; private set; }
    [TempData] public string? Message { get; set; }

    private const string Ownership = "(p.ClientId = @client OR q.FreelancerId = @freelancer)";
    private const string FromAssignment = """
        FROM dbo.Assignments AS a
        JOIN dbo.Projects AS p ON p.ProjectId = a.ProjectId
        JOIN dbo.Proposals AS q ON q.ProposalId = a.ProposalId
        """;

    private SqlParameter[] OwnerParameters() => [Id("@client", user.ClientId), Id("@freelancer", user.FreelancerId)];

    public async Task<IActionResult> OnGetAsync(int? id, CancellationToken ct)
    {
        Assignments = await db.ReadAsync(
            $"SELECT a.AssignmentId, p.Title, p.Status, a.AgreedAmount, dbo.fn_GetOutstandingBalance(a.AssignmentId), CAST(CASE WHEN p.ClientId = @client THEN 1 ELSE 0 END AS bit) {FromAssignment} WHERE {Ownership} ORDER BY a.AssignedAt DESC",
            r => new AssignmentRow(r.GetInt32(0), r.GetString(1), r.GetString(2), r.GetDecimal(3), r.GetDecimal(4), r.GetBoolean(5)), ct, OwnerParameters());
        Selected = id.HasValue ? Assignments.Find(a => a.Id == id.Value) : Assignments.FirstOrDefault();
        if (id.HasValue && Selected is null) return NotFound();
        if (Selected is not { } current) return Page();
        Payments = await db.ReadAsync(
            $"SELECT d.Amount, d.Status, d.PaidAt {FromAssignment} JOIN dbo.Payments AS d ON d.AssignmentId = a.AssignmentId WHERE a.AssignmentId = @id AND {Ownership} ORDER BY d.PaidAt DESC",
            r => new PaymentRow(r.GetDecimal(0), r.GetString(1), r.GetDateTime(2)), ct, [Id("@id", current.Id), .. OwnerParameters()]);
        Reviews = await db.ReadAsync(
            $"SELECT d.ReviewDirection, d.Rating, d.Comment {FromAssignment} JOIN dbo.Reviews AS d ON d.AssignmentId = a.AssignmentId WHERE a.AssignmentId = @id AND {Ownership}",
            r => new ReviewRow(r.GetString(0), r.GetByte(1), r.IsDBNull(2) ? null : r.GetString(2)), ct, [Id("@id", current.Id), .. OwnerParameters()]);
        Disputes = await db.ReadAsync("""
            SELECT Reason, Status, Resolution FROM dbo.AssignmentDisputes
            WHERE AssignmentId = @id AND ReporterAccountId = @account ORDER BY CreatedAt DESC
            """, r => new DisputeRow(r.GetString(0), r.GetString(1), r.IsDBNull(2) ? null : r.GetString(2)), ct,
            Id("@id", current.Id), Id("@account", AccountId));
        return Page();
    }

    public async Task<IActionResult> OnPostCompleteAsync(int id, CancellationToken ct)
    {
        if (user.ClientId is not int clientId) return Forbid();
        var changed = await db.WriteAsync($"""
            UPDATE p SET Status = N'Completed'
            {FromAssignment}
            WHERE a.AssignmentId = @id AND p.ClientId = @client AND p.Status = N'In Progress';
            """, ct, Id("@id", id), Id("@client", clientId));
        if (changed == 0) return NotFound();
        Message = "Assignment completed.";
        return RedirectToPage(new { id });
    }

    public async Task<IActionResult> OnPostPaymentAsync(int id, decimal amount, CancellationToken ct)
    {
        if (user.ClientId is not int clientId) return Forbid();
        if (!ModelState.IsValid || amount <= 0 || amount > 9999999999.99m || amount != decimal.Round(amount, 2))
        {
            Message = "Enter a positive amount with up to two decimal places.";
            return RedirectToPage(new { id });
        }
        var changed = await db.WriteAsync($"""
            INSERT dbo.Payments (AssignmentId, Amount)
            SELECT a.AssignmentId, @amount
            {FromAssignment}
            WHERE a.AssignmentId = @id AND p.ClientId = @client
              AND @amount <= dbo.fn_GetOutstandingBalance(a.AssignmentId);
            """, ct, Id("@id", id), Id("@client", clientId), Money("@amount", amount));
        Message = changed == 0 ? "The payment exceeds the balance or the assignment is unavailable." : "Payment recorded as pending.";
        return RedirectToPage(new { id });
    }

    public async Task<IActionResult> OnPostReviewAsync(int id, int rating, string? comment, CancellationToken ct)
    {
        if (!ModelState.IsValid || rating is < 1 or > 5 || comment?.Length > 1000)
        {
            Message = "Enter a rating from 1 to 5 and a comment up to 1,000 characters.";
            return RedirectToPage(new { id });
        }
        try
        {
            var changed = await db.WriteAsync($"""
                INSERT dbo.Reviews (AssignmentId, ReviewDirection, Rating, Comment)
                SELECT a.AssignmentId,
                       CASE WHEN p.ClientId = @client THEN N'ClientToFreelancer' ELSE N'FreelancerToClient' END,
                       @rating, @comment
                {FromAssignment}
                WHERE a.AssignmentId = @id AND {Ownership} AND p.Status = N'Completed';
                """, ct, [Id("@id", id), .. OwnerParameters(), Id("@rating", rating), Text("@comment", 1000, comment)]);
            Message = changed == 0 ? "Only participants in a completed assignment can leave a review." : "Review submitted.";
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            Message = "You already reviewed this assignment.";
        }
        return RedirectToPage(new { id });
    }

    private int? AccountId => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : null;

    public async Task<IActionResult> OnPostDisputeAsync(int id, string? reason, CancellationToken ct)
    {
        reason = reason?.Trim();
        if (AccountId is not int accountId) return Forbid();
        if (string.IsNullOrEmpty(reason) || reason.Length > 1000)
        {
            Message = "Enter a reason up to 1,000 characters.";
            return RedirectToPage(new { id });
        }

        try
        {
            var changed = await db.WriteAsync($"""
                INSERT dbo.AssignmentDisputes (AssignmentId, ReporterAccountId, Reason)
                SELECT a.AssignmentId, @account, @reason
                {FromAssignment}
                WHERE a.AssignmentId = @id AND {Ownership};
                """, ct, [Id("@id", id), .. OwnerParameters(), Id("@account", accountId), Text("@reason", 1000, reason)]);
            if (changed == 0) return NotFound();
            Message = "Dispute submitted to staff.";
        }
        catch (SqlException ex) when (ex.Number is 2601 or 2627)
        {
            Message = "You already have an open dispute for this assignment.";
        }
        return RedirectToPage(new { id });
    }

    public record DisputeRow(string Reason, string Status, string? Resolution);
    public record AssignmentRow(int Id, string Title, string Status, decimal Agreed, decimal Outstanding, bool IsClientSide);
    public record PaymentRow(decimal Amount, string Status, DateTime PaidAt);
    public record ReviewRow(string Direction, byte Rating, string? Comment);
}
