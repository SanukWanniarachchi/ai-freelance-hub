using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Pages.Projects;

// A client sees the proposals of their own project and accepts one.
public class ProposalsModel(
    ProjectRepository projectRepository,
    ProposalRepository proposalRepository,
    ICurrentUser currentUser) : PageModel
{
    public ProjectDetail? Project { get; private set; }
    public IReadOnlyList<ProposalRow> Proposals { get; private set; } = [];

    public async Task<IActionResult> OnGetAsync(int id, CancellationToken ct)
    {
        return await LoadAsync(id, ct) ?? Page();
    }

    // the procedure checks that this client owns the project, then hires
    public async Task<IActionResult> OnPostAcceptAsync(int id, int proposalId, CancellationToken ct)
    {
        if (currentUser.ClientId is not int clientId)
        {
            TempData["Error"] = "Sign in as a client to accept a proposal.";
            return RedirectToPage("/Projects/Index");
        }

        try
        {
            if (!await proposalRepository.BelongsToProjectAsync(proposalId, id, clientId, ct))
            {
                TempData["Error"] = "That proposal does not belong to this project.";
                return RedirectToPage(new { id });
            }

            await proposalRepository.AcceptAsync(proposalId, clientId, ct);
            TempData["Message"] = "Proposal accepted. The project is now In Progress.";
        }
        catch (SqlException ex)
        {
            TempData["Error"] = HiringErrors.ToUserMessage(ex);
        }

        return RedirectToPage(new { id });
    }

    private async Task<IActionResult?> LoadAsync(int id, CancellationToken ct)
    {
        if (currentUser.ClientId is not int clientId)
        {
            TempData["Error"] = "Sign in as a client to see proposals.";
            return RedirectToPage("/Projects/Index");
        }

        Project = await projectRepository.GetDetailAsync(id, ct);
        if (Project is null)
        {
            return NotFound();
        }

        // a client must not see the proposals of another client
        if (Project.ClientId != clientId)
        {
            TempData["Error"] = "You can only view proposals for your own projects.";
            return RedirectToPage("/Projects/Index");
        }

        Proposals = await proposalRepository.ListForProjectAsync(id, clientId, ct);
        return null;
    }
}
