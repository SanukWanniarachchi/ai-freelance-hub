using System.Security.Claims;

namespace AiFreelanceHub.Web.Authentication;

public sealed class CurrentUserService(IHttpContextAccessor httpContextAccessor)
{
    public int GetClientId() => GetProfileId("ClientId", "Client");

    public int GetFreelancerId() => GetProfileId("FreelancerId", "Freelancer");

    private int GetProfileId(string claimType, string requiredRole)
    {
        var user = httpContextAccessor.HttpContext?.User;
        if (user?.Identity?.IsAuthenticated != true || !user.IsInRole(requiredRole))
            throw new UnauthorizedAccessException($"An authenticated {requiredRole} account is required.");

        var value = user.FindFirstValue(claimType);
        if (!int.TryParse(value, out var profileId) || profileId <= 0)
            throw new UnauthorizedAccessException($"The signed-in account has no valid {claimType} claim.");

        return profileId;
    }
}
