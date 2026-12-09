using System.Security.Claims;

namespace AiFreelanceHub.Web.Hiring;

public interface ICurrentUser
{
    int? ClientId { get; }
    int? FreelancerId { get; }
}

public sealed class ClaimsCurrentUser(IHttpContextAccessor accessor) : ICurrentUser
{
    public int? ClientId => ReadProfile("Client", "ClientId");
    public int? FreelancerId => ReadProfile("Freelancer", "FreelancerId");

    private int? ReadProfile(string role, string claim)
    {
        var user = accessor.HttpContext?.User;
        return user?.Identity?.IsAuthenticated == true && user.IsInRole(role) &&
            int.TryParse(user.FindFirstValue(claim), out var id) && id > 0 ? id : null;
    }
}
