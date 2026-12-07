namespace AiFreelanceHub.Web.Hiring;

// Who is signed in. The id always comes from the server, never from the form.
public interface ICurrentUser
{
    int? ClientId { get; }
    int? FreelancerId { get; }
}

// Reads the ClientId or FreelancerId claim (names agreed with Vidumini).
public sealed class ClaimsCurrentUser : ICurrentUser
{
    public const string ClientClaim = "ClientId";
    public const string FreelancerClaim = "FreelancerId";
    public const string DevCookieName = "dev_user";

    public int? ClientId { get; }
    public int? FreelancerId { get; }

    public ClaimsCurrentUser(IHttpContextAccessor accessor, IHostEnvironment environment)
    {
        var http = accessor.HttpContext;
        if (http is null)
        {
            return;
        }

        ClientId = ReadClaim(http, ClientClaim);
        FreelancerId = ReadClaim(http, FreelancerClaim);

        // only in Development: use the test cookie from /Dev/SwitchUser until sign-in is merged
        if (ClientId is null && FreelancerId is null && environment.IsDevelopment())
        {
            var parts = http.Request.Cookies[DevCookieName]?.Split(':');
            if (parts is { Length: 2 } && int.TryParse(parts[1], out var id) && id > 0)
            {
                if (parts[0] == "client") { ClientId = id; }
                else if (parts[0] == "freelancer") { FreelancerId = id; }
            }
        }
    }

    private static int? ReadClaim(HttpContext http, string type) =>
        int.TryParse(http.User.FindFirst(type)?.Value, out var id) && id > 0 ? id : null;
}
