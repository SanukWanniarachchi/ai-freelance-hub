namespace AiFreelanceHub.Web.Authentication;

public sealed record AccountCredential(
    int AccountId,
    string Email,
    string PasswordHash,
    string Role,
    string AccountStatus,
    int? ClientId,
    int? FreelancerId,
    string? Username = null);
