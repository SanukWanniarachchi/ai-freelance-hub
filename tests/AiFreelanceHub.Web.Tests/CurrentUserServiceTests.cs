using AiFreelanceHub.Web.Authentication;
using Microsoft.AspNetCore.Http;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Security.Claims;

namespace AiFreelanceHub.Web.Tests;

[TestClass]
public sealed class CurrentUserServiceTests
{
    [TestMethod]
    public void ClientClaimReturnsProfileId()
    {
        var service = CreateService("Client", new Claim("ClientId", "42"));
        Assert.AreEqual(42, service.GetClientId());
    }

    [TestMethod]
    public void FreelancerClaimReturnsProfileId()
    {
        var service = CreateService("Freelancer", new Claim("FreelancerId", "73"));
        Assert.AreEqual(73, service.GetFreelancerId());
    }

    [TestMethod]
    public void MissingClientClaimIsRejected()
    {
        var service = CreateService("Client");
        Assert.ThrowsExactly<UnauthorizedAccessException>(() => service.GetClientId());
    }

    [TestMethod]
    public void MalformedFreelancerClaimIsRejected()
    {
        var service = CreateService("Freelancer", new Claim("FreelancerId", "not-an-id"));
        Assert.ThrowsExactly<UnauthorizedAccessException>(() => service.GetFreelancerId());
    }

    [TestMethod]
    public void ZeroProfileIdIsRejected()
    {
        var service = CreateService("Client", new Claim("ClientId", "0"));
        Assert.ThrowsExactly<UnauthorizedAccessException>(() => service.GetClientId());
    }

    [TestMethod]
    public void WrongRoleCannotReadProfileClaim()
    {
        var service = CreateService("Admin", new Claim("ClientId", "42"));
        Assert.ThrowsExactly<UnauthorizedAccessException>(() => service.GetClientId());
    }

    [TestMethod]
    public void AnonymousPrincipalCannotReadProfileClaim()
    {
        var service = CreateService(null, new Claim("FreelancerId", "73"));
        Assert.ThrowsExactly<UnauthorizedAccessException>(() => service.GetFreelancerId());
    }

    private static CurrentUserService CreateService(string? role, params Claim[] extraClaims)
    {
        var claims = new List<Claim> { new(ClaimTypes.NameIdentifier, "1") };
        if (role is not null) claims.Add(new Claim(ClaimTypes.Role, role));
        claims.AddRange(extraClaims);
        var context = new DefaultHttpContext
        {
            User = new ClaimsPrincipal(new ClaimsIdentity(claims, role is null ? null : "test"))
        };
        return new CurrentUserService(new HttpContextAccessor { HttpContext = context });
    }
}
