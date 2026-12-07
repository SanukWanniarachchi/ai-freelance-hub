using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Pages.Proposals;

// A freelancer sees their own proposals and can withdraw Pending ones.
public class IndexModel(ProposalRepository proposalRepository, ICurrentUser currentUser) : PageModel
{
    public IReadOnlyList<MyProposalRow> Proposals { get; private set; } = [];

    public async Task<IActionResult> OnGetAsync(CancellationToken ct)
    {
        if (currentUser.FreelancerId is not int freelancerId)
        {
            TempData["Error"] = "Sign in as a freelancer to see your proposals.";
            return RedirectToPage("/Projects/Index");
        }

        Proposals = await proposalRepository.ListByFreelancerAsync(freelancerId, ct);
        return Page();
    }

    // only the freelancer's own Pending proposal can be withdrawn
    public async Task<IActionResult> OnPostWithdrawAsync(int proposalId, CancellationToken ct)
    {
        if (currentUser.FreelancerId is not int freelancerId)
        {
            TempData["Error"] = "Sign in as a freelancer to withdraw a proposal.";
            return RedirectToPage("/Projects/Index");
        }

        try
        {
            var done = await proposalRepository.WithdrawAsync(proposalId, freelancerId, ct);
            if (done)
            {
                TempData["Message"] = "Your proposal was withdrawn.";
            }
            else
            {
                TempData["Error"] = "Only your own Pending proposals can be withdrawn.";
            }
        }
        catch (SqlException ex)
        {
            TempData["Error"] = HiringErrors.ToUserMessage(ex);
        }

        return RedirectToPage();
    }
}
