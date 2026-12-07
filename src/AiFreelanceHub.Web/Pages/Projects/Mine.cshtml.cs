using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AiFreelanceHub.Web.Pages.Projects;

// A client's own projects.
public class MineModel(ProjectRepository projectRepository, ICurrentUser currentUser) : PageModel
{
    public IReadOnlyList<MyProjectItem> Projects { get; private set; } = [];

    public async Task<IActionResult> OnGetAsync(CancellationToken ct)
    {
        if (currentUser.ClientId is not int clientId)
        {
            TempData["Error"] = "Sign in as a client to see your projects.";
            return RedirectToPage("/Projects/Index");
        }

        Projects = await projectRepository.ListByClientAsync(clientId, ct);
        return Page();
    }
}
