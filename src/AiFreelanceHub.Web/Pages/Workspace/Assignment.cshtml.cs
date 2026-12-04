using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace AiFreelanceHub.Web.Pages.Workspace;

public class AssignmentModel : PageModel
{
    public string ActiveTab { get; set; } = "Assignment";

    public ProjectAssignmentVm Project { get; set; } = new();

    [TempData]
    public string? StatusMessage { get; set; }

    public void OnGet(string? tab = null)
    {
        ActiveTab = string.IsNullOrWhiteSpace(tab) ? "Assignment" : tab;
        LoadSampleData();
    }

    public IActionResult OnPostApproveSubmission()
    {
        StatusMessage = "Submission approved. You can now release the milestone payment.";
        return RedirectToPage(new { tab = "Assignment" });
    }

    public IActionResult OnPostRequestRevision()
    {
        StatusMessage = "Revision request sent to the freelancer.";
        return RedirectToPage(new { tab = "Assignment" });
    }

    public IActionResult OnPostReleasePayment()
    {
        StatusMessage = "Milestone payment of LKR 80,000 has been released from escrow.";
        return RedirectToPage(new { tab = "Assignment" });
    }

    private void LoadSampleData()
    {
        Project = new ProjectAssignmentVm
        {
            Id = 1,
            Title = "Customer support chatbot",
            Status = "In progress",
            ClientName = "Harbor Retail",
            FreelancerName = "Kavya Perera",
            BudgetFormatted = "LKR 80,000",
            Deadline = "14 days",
            EscrowStatusPrimary = "Pending client release",
            EscrowStatusSecondary = "In Escrow",
            Milestones =
            [
                new MilestoneItem
                {
                    Label = "Milestone 1",
                    Title = "Project kickoff",
                    IsCompleted = true
                },
                new MilestoneItem
                {
                    Label = "Milestone 2",
                    Title = "First draft submission (Dec 4)",
                    IsCompleted = true,
                    AttachmentName = "chatbot_v1.zip (24.3 MB)",
                    AttachmentUrl = "#"
                }
            ],
            TransactionLog =
            [
                new TransactionLogItem { Text = "1. Funded on escrow", IsDone = true },
                new TransactionLogItem { Text = "2. Awaiting final submission approval (in progress)", IsDone = false }
            ]
        };
    }

    public class ProjectAssignmentVm
    {
        public int Id { get; set; }
        public string Title { get; set; } = string.Empty;
        public string Status { get; set; } = string.Empty;
        public string ClientName { get; set; } = string.Empty;
        public string FreelancerName { get; set; } = string.Empty;
        public string BudgetFormatted { get; set; } = string.Empty;
        public string Deadline { get; set; } = string.Empty;
        public string EscrowStatusPrimary { get; set; } = string.Empty;
        public string EscrowStatusSecondary { get; set; } = string.Empty;
        public List<MilestoneItem> Milestones { get; set; } = [];
        public List<TransactionLogItem> TransactionLog { get; set; } = [];
    }

    public class MilestoneItem
    {
        public string Label { get; set; } = string.Empty;
        public string Title { get; set; } = string.Empty;
        public bool IsCompleted { get; set; }
        public string? AttachmentName { get; set; }
        public string? AttachmentUrl { get; set; }
    }

    public class TransactionLogItem
    {
        public string Text { get; set; } = string.Empty;
        public bool IsDone { get; set; }
    }
}