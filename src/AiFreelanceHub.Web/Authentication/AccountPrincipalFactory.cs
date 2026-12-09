using System.Globalization;
using System.Security.Claims;
using Microsoft.AspNetCore.Authentication.Cookies;

namespace AiFreelanceHub.Web.Authentication;

public static class AccountPrincipalFactory
{
    public static bool HasValidProfileContract(AccountCredential account) => account.Role switch
    {
        "Client" or "Freelancer" => account.ClientId is > 0 || account.FreelancerId is > 0,
        "Admin" or "Manager" => account.ClientId is null && account.FreelancerId is null,
        _ => false
    };

    public static string ResolveActiveMode(AccountCredential account, string? preferredMode = null)
    {
        if (preferredMode == "Client" && account.ClientId is > 0) return "Client";
        if (preferredMode == "Freelancer" && account.FreelancerId is > 0) return "Freelancer";
        if (account.Role == "Client" && account.ClientId is > 0) return "Client";
        if (account.Role == "Freelancer" && account.FreelancerId is > 0) return "Freelancer";
        if (account.ClientId is > 0) return "Client";
        if (account.FreelancerId is > 0) return "Freelancer";
        return account.Role;
    }

    public static ClaimsPrincipal CreatePrincipal(AccountCredential account, string? preferredMode = null)
    {
        var username = !string.IsNullOrWhiteSpace(account.Username)
            ? account.Username
            : account.Email.Split('@')[0];

        var claims = new List<Claim>
        {
            new(ClaimTypes.NameIdentifier, account.AccountId.ToString(CultureInfo.InvariantCulture)),
            new(ClaimTypes.Name, account.Email),
            new("Username", username)
        };

        if (account.Role is "Admin" or "Manager")
        {
            claims.Add(new Claim(ClaimTypes.Role, account.Role));
        }
        else
        {
            if (account.ClientId is int clientId)
            {
                claims.Add(new Claim(ClaimTypes.Role, "Client"));
                claims.Add(new Claim("ClientId", clientId.ToString(CultureInfo.InvariantCulture)));
            }
            if (account.FreelancerId is int freelancerId)
            {
                claims.Add(new Claim(ClaimTypes.Role, "Freelancer"));
                claims.Add(new Claim("FreelancerId", freelancerId.ToString(CultureInfo.InvariantCulture)));
            }
            claims.Add(new Claim("ActiveMode", ResolveActiveMode(account, preferredMode)));
        }

        var identity = new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme);
        return new ClaimsPrincipal(identity);
    }

    public static bool MatchesPrincipal(ClaimsPrincipal principal, AccountCredential account)
    {
        if (!HasValidProfileContract(account)) return false;
        if (principal.FindFirst(ClaimTypes.NameIdentifier)?.Value != account.AccountId.ToString(CultureInfo.InvariantCulture))
            return false;
        if (principal.FindFirst("ClientId")?.Value != account.ClientId?.ToString(CultureInfo.InvariantCulture))
            return false;
        if (principal.FindFirst("FreelancerId")?.Value != account.FreelancerId?.ToString(CultureInfo.InvariantCulture))
            return false;

        if (account.Role is "Admin" or "Manager")
            return principal.IsInRole(account.Role) && !principal.IsInRole("Client") && !principal.IsInRole("Freelancer");

        return principal.IsInRole("Client") == (account.ClientId is > 0) &&
               principal.IsInRole("Freelancer") == (account.FreelancerId is > 0) &&
               !principal.IsInRole("Admin") && !principal.IsInRole("Manager");
    }
}
