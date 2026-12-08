using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AiFreelanceHub.Web.Pages.Projects;

// Browse and search Open projects.
public class IndexModel(ProjectRepository projectRepository, LookupRepository lookupRepository) : PageModel
{
    [BindProperty(SupportsGet = true)] public string? Search { get; set; }
    [BindProperty(SupportsGet = true)] public int? ServiceId { get; set; }
    [BindProperty(SupportsGet = true)] public int? SkillId { get; set; }
    [BindProperty(SupportsGet = true)] public decimal? MaxBudget { get; set; }

    public IReadOnlyList<ProjectListItem> Projects { get; private set; } = [];
    public IReadOnlyList<LookupItem> Services { get; private set; } = [];
    public IReadOnlyList<LookupItem> Skills { get; private set; } = [];

    public async Task OnGetAsync(CancellationToken ct)
    {
        // a negative budget makes no sense, so ignore it
        if (MaxBudget is < 0)
        {
            MaxBudget = null;
        }

        Services = await lookupRepository.ListServicesAsync(ct);
        Skills = await lookupRepository.ListSkillsAsync(ct);
        Projects = await projectRepository.SearchOpenAsync(Search, ServiceId, SkillId, MaxBudget, ct);
    }
}
