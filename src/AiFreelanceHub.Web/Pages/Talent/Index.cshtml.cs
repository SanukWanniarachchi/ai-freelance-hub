using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Mvc.RazorPages;
using static AiFreelanceHub.Web.Data.LiveDatabase;

namespace AiFreelanceHub.Web.Pages.Talent;

public class IndexModel(LiveDatabase db) : PageModel
{
    public List<TalentRow> Freelancers { get; private set; } = [];
    public async Task OnGetAsync(string? search, CancellationToken ct)
    {
        search = search?.Trim() ?? "";
        if (search.Length > 100) search = search[..100];
        Freelancers = await db.ReadAsync("""
            SELECT v.FullName, v.HourlyRate, v.Skills, v.Services, dbo.fn_GetFreelancerAverageRating(v.FreelancerId)
            FROM dbo.vw_FreelancerExpertiseSummary AS v
            JOIN dbo.Freelancers AS f ON f.FreelancerId = v.FreelancerId
            JOIN dbo.Accounts AS a ON a.AccountId = f.AccountId
            WHERE a.AccountStatus = N'Active' AND
                (@search = N'' OR CHARINDEX(@search, v.FullName) > 0 OR CHARINDEX(@search, v.Skills) > 0 OR CHARINDEX(@search, v.Services) > 0)
            ORDER BY v.FullName
            """, r => new TalentRow(r.GetString(0), r.GetDecimal(1), r.GetString(2), r.GetString(3), r.IsDBNull(4) ? null : r.GetDecimal(4)), ct,
            Text("@search", 100, search));
    }

    public record TalentRow(string Name, decimal Rate, string Skills, string Services, decimal? Rating);
}
