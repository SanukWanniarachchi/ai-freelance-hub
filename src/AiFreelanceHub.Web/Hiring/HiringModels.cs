// Simple record classes that carry data from the database to the pages.
namespace AiFreelanceHub.Web.Hiring;

public sealed record LookupItem(int Id, string Name);

public sealed record ProjectListItem(
    int ProjectId, string Title, string ClientName, string ServiceName,
    decimal Budget, DateTime CreatedAt, string SkillNames);

public sealed record ProjectDetail(
    int ProjectId, int ClientId, string ClientName, int ServiceId, string ServiceName,
    string Title, string Description, string? Requirements, decimal Budget,
    string Status, DateTime CreatedAt, IReadOnlyList<string> Skills);

public sealed record MyProjectItem(
    int ProjectId, string Title, string Status, decimal Budget,
    int ProposalCount, int PendingCount);

public sealed record ProposalRow(
    int ProposalId, int ProjectId, int FreelancerId, string FreelancerName,
    decimal BidAmount, int DeliveryDays, string CoverLetter, string Status, DateTime SubmittedAt);

public sealed record MyProposalRow(
    int ProposalId, int ProjectId, string ProjectTitle, string ProjectStatus,
    decimal BidAmount, int DeliveryDays, string Status, DateTime SubmittedAt);

public sealed record ProposalSummary(
    int ProposalId, decimal BidAmount, int DeliveryDays,
    string CoverLetter, string Status, DateTime SubmittedAt);

public sealed record NewProject(
    int ServiceId, string Title, string Description, decimal Budget,
    string? Requirements, IReadOnlyCollection<int> SkillIds);
