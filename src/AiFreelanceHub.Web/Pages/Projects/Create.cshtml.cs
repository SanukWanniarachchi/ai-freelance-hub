using System.ComponentModel.DataAnnotations;
using AiFreelanceHub.Web.Hiring;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Pages.Projects;

// Page where a client posts a new project.
public class CreateModel(
    ProjectRepository projectRepository,
    LookupRepository lookupRepository,
    ICurrentUser currentUser) : PageModel
{
    public IReadOnlyList<LookupItem> Services { get; private set; } = [];
    public IReadOnlyList<LookupItem> Skills { get; private set; } = [];

    [BindProperty]
    public ProjectInput Input { get; set; } = new();

    // only clients can open this page
    public async Task<IActionResult> OnGetAsync(CancellationToken ct)
    {
        if (currentUser.ClientId is null)
        {
            TempData["Error"] = "Sign in as a client to post a project.";
            return RedirectToPage("/Projects/Index");
        }

        await LoadListsAsync(ct);
        return Page();
    }

    public async Task<IActionResult> OnPostAsync(CancellationToken ct)
    {

        if (currentUser.ClientId is not int clientId)
        {
            TempData["Error"] = "Sign in as a client to post a project.";
            return RedirectToPage("/Projects/Index");
        }

        // at least one skill must be chosen
        if (Input.SkillIds.Count == 0)
        {
            ModelState.AddModelError("Input.SkillIds", "Choose at least one required skill.");
        }

        if (!ModelState.IsValid)
        {
            await LoadListsAsync(ct);
            return Page();
        }

        try
        {
            // the client id comes from the signed-in user, not from the form
            var project = new NewProject(
                Input.ServiceId!.Value, Input.Title, Input.Description, Input.Budget!.Value,
                Input.Requirements, Input.SkillIds);

            var projectId = await projectRepository.CreateAsync(clientId, project, ct);

            TempData["Message"] = "Your project was posted.";
            return RedirectToPage("/Projects/Details", new { id = projectId });
        }
        catch (SqlException ex)
        {
            ModelState.AddModelError(string.Empty, HiringErrors.ToUserMessage(ex));
            await LoadListsAsync(ct);
            return Page();
        }
    }

    private async Task LoadListsAsync(CancellationToken ct)
    {
        Services = await lookupRepository.ListServicesAsync(ct);
        Skills = await lookupRepository.ListSkillsAsync(ct);
    }

    // the form fields and their validation rules
    public class ProjectInput
    {
        [Required(ErrorMessage = "Choose a service.")]
        [Display(Name = "AI service")]
        public int? ServiceId { get; set; }

        [Required(ErrorMessage = "Enter a title.")]
        [StringLength(150, ErrorMessage = "The title can be at most 150 characters.")]
        public string Title { get; set; } = string.Empty;

        [Required(ErrorMessage = "Describe the project.")]
        [StringLength(2000, ErrorMessage = "The description can be at most 2000 characters.")]
        public string Description { get; set; } = string.Empty;

        [StringLength(2000, ErrorMessage = "Requirements can be at most 2000 characters.")]
        public string? Requirements { get; set; }

        [Required, Display(Name = "Budget (LKR)")]
        [Range(0.01, 9999999999.99, ErrorMessage = "Enter a budget greater than zero.")]
        public decimal? Budget { get; set; }

        [Display(Name = "Required skills")]
        public List<int> SkillIds { get; set; } = [];
    }
}
