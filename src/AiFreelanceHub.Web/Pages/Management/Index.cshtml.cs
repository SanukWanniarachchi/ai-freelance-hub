using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AiFreelanceHub.Web.Pages.Management;

public class IndexModel(LiveDatabase db) : PageModel
{
    public List<MonthRow> Months { get; private set; } = [];
    public List<StatusRow> Statuses { get; private set; } = [];
    public List<StatusRow> Services { get; private set; } = [];
    public List<RatingRow> Ratings { get; private set; } = [];
    public async Task OnGetAsync(CancellationToken ct)
    {
        Months = await db.ReadAsync("""
            SELECT MonthLabel, ConfirmedPaymentCount, TotalConfirmedAmount
            FROM dbo.vw_MonthlyConfirmedPayments ORDER BY PaymentYear DESC, PaymentMonth DESC
            """, r => new MonthRow(r.GetString(0), r.GetInt32(1), r.GetDecimal(2)), ct);
        Statuses = await db.ReadAsync("SELECT Status, COUNT(*) FROM dbo.Projects GROUP BY Status ORDER BY Status",
            r => new StatusRow(r.GetString(0), r.GetInt32(1)), ct);
        Services = await db.ReadAsync("""
            SELECT s.ServiceName, COUNT(p.ProjectId)
            FROM dbo.Services AS s LEFT JOIN dbo.Projects AS p ON p.ServiceId = s.ServiceId
            GROUP BY s.ServiceName ORDER BY COUNT(p.ProjectId) DESC, s.ServiceName
            """, r => new StatusRow(r.GetString(0), r.GetInt32(1)), ct);
        Ratings = await db.ReadAsync("""
            SELECT FullName, dbo.fn_GetFreelancerAverageRating(FreelancerId)
            FROM dbo.Freelancers ORDER BY FullName
            """, r => new RatingRow(r.GetString(0), r.IsDBNull(1) ? null : r.GetDecimal(1)), ct);
    }

    public record MonthRow(string Month, int Count, decimal Amount);
    public record StatusRow(string Status, int Count);
    public record RatingRow(string Name, decimal? Rating);
}
