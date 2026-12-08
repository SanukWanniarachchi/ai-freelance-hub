using AiFreelanceHub.Web.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Security.Claims;

namespace AiFreelanceHub.Web.Tests;

[TestClass]
public sealed class AuthorizationAndConnectionTests
{
    [TestMethod]
    [DataRow("Client", "Client", true)]
    [DataRow("Client", "Freelancer", false)]
    [DataRow("Client", "Admin", false)]
    [DataRow("Client", "Manager", false)]
    [DataRow("Client", null, false)]
    [DataRow("Freelancer", "Client", false)]
    [DataRow("Freelancer", "Freelancer", true)]
    [DataRow("Freelancer", "Admin", false)]
    [DataRow("Freelancer", "Manager", false)]
    [DataRow("Freelancer", null, false)]
    [DataRow("Admin", "Client", false)]
    [DataRow("Admin", "Freelancer", false)]
    [DataRow("Admin", "Admin", true)]
    [DataRow("Admin", "Manager", false)]
    [DataRow("Admin", null, false)]
    [DataRow("Manager", "Client", false)]
    [DataRow("Manager", "Freelancer", false)]
    [DataRow("Manager", "Admin", false)]
    [DataRow("Manager", "Manager", true)]
    [DataRow("Manager", null, false)]
    public async Task RolePolicyAllowsOnlyItsRole(string policyRole, string? userRole, bool expected)
    {
        var services = new ServiceCollection()
            .AddLogging()
            .AddAuthorization(options =>
            {
                foreach (var role in new[] { "Client", "Freelancer", "Admin", "Manager" })
                    options.AddPolicy($"{role}Only", policy => policy.RequireRole(role));
            }).BuildServiceProvider();
        var authorization = services.GetRequiredService<IAuthorizationService>();
        var claims = userRole is null ? Array.Empty<Claim>() : new[] { new Claim(ClaimTypes.Role, userRole) };
        var identity = new ClaimsIdentity(claims, userRole is null ? null : "test");

        var result = await authorization.AuthorizeAsync(new ClaimsPrincipal(identity), $"{policyRole}Only");

        Assert.AreEqual(expected, result.Succeeded);
    }

    [TestMethod]
    public void MissingDefaultConnectionFailsWhenConnectionIsRequested()
    {
        var factory = new SqlConnectionFactory(new ConfigurationBuilder().Build());
        Assert.ThrowsExactly<InvalidOperationException>(() => factory.CreateConnection());
    }

    [TestMethod]
    public void ConfiguredConnectionIsCreatedWithoutOpeningIt()
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["ConnectionStrings:DefaultConnection"] = "Server=localhost;Database=Test;Integrated Security=True;TrustServerCertificate=True"
        }).Build();
        var connection = new SqlConnectionFactory(configuration).CreateConnection();
        using (connection)
        {
            Assert.AreEqual("localhost", connection.DataSource);
            Assert.AreEqual("Test", connection.Database);
        }
    }
}
