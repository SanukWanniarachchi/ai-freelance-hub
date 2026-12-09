using System.ComponentModel.DataAnnotations;
using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Pages.Projects;

// Project details page. A freelancer can send a proposal from here.
public class DetailsModel(
    ProjectRepository projectRepository,
    ProposalRepository proposalRepository,
    ICurrentUser currentUser) : PageModel
{
    public ProjectDetail? Project { get; private set; }
    public ProposalSummary? MyProposal { get; private set; }
    public bool IsOwner { get; private set; }
    public bool CanSubmit { get; private set; }

    [BindProperty]
    public ProposalInput Input { get; set; } = new();

    public async Task<IActionResult> OnGetAsync(int id, CancellationToken ct)
    {
        return await LoadAsync(id, ct) ? Page() : NotFound();
    }

    // freelancer submits a proposal
    public async Task<IActionResult> OnPostSubmitAsync(int id, CancellationToken ct)
    {
        if (User.Identity?.IsAuthenticated != true) return Challenge();
        if (!User.IsInRole("Freelancer")) return Forbid();

        if (!await LoadAsync(id, ct))
        {
            return NotFound();
        }

        if (currentUser.FreelancerId is not int freelancerId)
        {
            TempData["Error"] = "Sign in as a freelancer to submit a proposal.";
            return RedirectToPage(new { id });
        }

        // only allowed for Open projects where this freelancer does not own the project and has not sent a proposal yet
        if (!CanSubmit)
        {
            TempData["Error"] = IsOwner
                ? "You cannot submit a proposal for your own project."
                : "You cannot submit a proposal for this project.";
            return RedirectToPage(new { id });
        }

        if (!ModelState.IsValid)
        {
            return Page();
        }

        try
        {
            await proposalRepository.SubmitAsync(
                id, freelancerId, Input.BidAmount!.Value, Input.DeliveryDays!.Value, Input.CoverLetter, ct);
        }
        catch (SqlException ex)
        {
            ModelState.AddModelError(string.Empty, HiringErrors.ToUserMessage(ex));
            return Page();
        }

        TempData["Message"] = "Your proposal was submitted.";
        return RedirectToPage("/Proposals/Index");
    }

    // loads the project and works out who is looking at it
    private async Task<bool> LoadAsync(int id, CancellationToken ct)
    {
        Project = await projectRepository.GetDetailAsync(id, ct);
        if (Project is null)
        {
            return false;
        }

        IsOwner = currentUser.ClientId == Project.ClientId;

        if (currentUser.FreelancerId is int freelancerId)
        {
            MyProposal = await proposalRepository.GetMineForProjectAsync(id, freelancerId, ct);
            CanSubmit = Project.Status == "Open" && !IsOwner && MyProposal is null;
        }

        return Project.Status == "Open" || IsOwner || MyProposal is not null || User.IsInRole("Admin") || User.IsInRole("Manager");
    }

    // proposal form fields and their rules
    public class ProposalInput
    {
        [Required, Display(Name = "Bid amount (LKR)")]
        [Range(0.01, 9999999999.99, ErrorMessage = "Enter an amount greater than zero.")]
        public decimal? BidAmount { get; set; }

        [Required, Display(Name = "Delivery time (days)")]
        [Range(1, 365, ErrorMessage = "Delivery time must be between 1 and 365 days.")]
        public int? DeliveryDays { get; set; }

        [Required(ErrorMessage = "Write a short proposal.")]
        [StringLength(2000, ErrorMessage = "The proposal can be at most 2000 characters.")]
        [Display(Name = "Your proposal")]
        public string CoverLetter { get; set; } = string.Empty;
    }
}
