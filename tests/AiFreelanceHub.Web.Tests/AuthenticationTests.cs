using AiFreelanceHub.Web.Authentication;
using AiFreelanceHub.Web.Pages.Account;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.ComponentModel.DataAnnotations;
using System.Security.Cryptography;
using System.Security.Claims;

namespace AiFreelanceHub.Web.Tests;

[TestClass]
public sealed class AuthenticationTests
{
    private readonly PasswordHasher<AccountCredential> _hasher = new();
    private readonly string _testPassword = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32));
    private readonly string _invalidPassword = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32));

    [TestMethod]
    public void PasswordHasherAcceptsCorrectPasswordAndRejectsWrongPassword()
    {
        var account = SampleAccount("Client");
        var hash = _hasher.HashPassword(account, _testPassword);
        Assert.AreNotEqual(PasswordVerificationResult.Failed,
            _hasher.VerifyHashedPassword(account, hash, _testPassword));
        Assert.AreEqual(PasswordVerificationResult.Failed,
            _hasher.VerifyHashedPassword(account, hash, Convert.ToBase64String(RandomNumberGenerator.GetBytes(32))));
    }

    [TestMethod]
    public async Task UnknownAccountGetsGenericCredentialError()
    {
        var model = CreateLoginModel(new FakeAccountRepository(null), new FakeAuthenticationService());
        model.Input = new LoginModel.InputModel { Email = "nobody@example.test", Password = _invalidPassword };

        var result = await model.OnPostAsync();

        Assert.IsInstanceOfType<PageResult>(result);
        Assert.IsTrue(model.ModelState[string.Empty]!.Errors.Single().ErrorMessage.Contains("Email or password is incorrect."));
    }

    [TestMethod]
    public async Task WrongPasswordGetsGenericCredentialError()
    {
        var account = SampleAccount("Client");
        var model = CreateLoginModel(new FakeAccountRepository(account), new FakeAuthenticationService());
        model.Input = new LoginModel.InputModel { Email = account.Email, Password = _invalidPassword };

        var result = await model.OnPostAsync();

        Assert.IsInstanceOfType<PageResult>(result);
        Assert.IsTrue(model.ModelState[string.Empty]!.Errors.Single().ErrorMessage.Contains("Email or password is incorrect."));
    }

    [TestMethod]
    public async Task InactiveAccountCannotSignIn()
    {
        var account = SampleAccount("Client") with { AccountStatus = "Suspended" };
        var model = CreateLoginModel(new FakeAccountRepository(account), new FakeAuthenticationService());
        model.Input = new LoginModel.InputModel { Email = account.Email, Password = _testPassword };

        var result = await model.OnPostAsync();

        Assert.IsInstanceOfType<PageResult>(result);
        Assert.IsTrue(model.ModelState[string.Empty]!.Errors.Single().ErrorMessage.Contains("Email or password is incorrect."));
    }

    [TestMethod]
    [DataRow("Client", 17, null)]
    [DataRow("Freelancer", null, 29)]
    [DataRow("Admin", null, null)]
    [DataRow("Manager", null, null)]
    public async Task SuccessfulLoginIssuesRoleAndOnlyMatchingProfileClaim(string role, int? clientId, int? freelancerId)
    {
        var account = SampleAccount(role) with { ClientId = clientId, FreelancerId = freelancerId };
        var auth = new FakeAuthenticationService();
        var model = CreateLoginModel(new FakeAccountRepository(account), auth);
        model.Input = new LoginModel.InputModel { Email = account.Email, Password = _testPassword };

        var result = await model.OnPostAsync();

        Assert.IsInstanceOfType<RedirectToPageResult>(result);
        Assert.IsNotNull(auth.SignedInPrincipal);
        var principal = auth.SignedInPrincipal;
        Assert.AreEqual(role, principal.FindFirstValue(ClaimTypes.Role));
        Assert.AreEqual(clientId?.ToString(), principal.FindFirstValue("ClientId"));
        Assert.AreEqual(freelancerId?.ToString(), principal.FindFirstValue("FreelancerId"));
    }

    [TestMethod]
    public async Task RoleProfileMismatchFailsClosed()
    {
        var account = SampleAccount("Admin") with { ClientId = 17 };
        var auth = new FakeAuthenticationService();
        var model = CreateLoginModel(new FakeAccountRepository(account), auth);
        model.Input = new LoginModel.InputModel { Email = account.Email, Password = _testPassword };

        var result = await model.OnPostAsync();

        Assert.IsInstanceOfType<PageResult>(result);
        Assert.IsNull(auth.SignedInPrincipal);
    }

    [TestMethod]
    public async Task DualBuyerAndSellerAccountReceivesBothRoleAndProfileClaims()
    {
        var account = SampleAccount("Client") with { ClientId = 17, FreelancerId = 29, Username = "dualuser" };
        var auth = new FakeAuthenticationService();
        var model = CreateLoginModel(new FakeAccountRepository(account), auth);
        model.Input = new LoginModel.InputModel { Email = "dualuser", Password = _testPassword };

        var result = await model.OnPostAsync();

        Assert.IsInstanceOfType<RedirectToPageResult>(result);
        Assert.IsNotNull(auth.SignedInPrincipal);
        var principal = auth.SignedInPrincipal;
        Assert.IsTrue(principal.IsInRole("Client"));
        Assert.IsTrue(principal.IsInRole("Freelancer"));
        Assert.AreEqual("17", principal.FindFirstValue("ClientId"));
        Assert.AreEqual("29", principal.FindFirstValue("FreelancerId"));
        Assert.AreEqual("dualuser", principal.FindFirstValue("Username"));
        Assert.AreEqual("Client", principal.FindFirstValue("ActiveMode"));
    }

    [TestMethod]
    public void LoginInputRequiresUsernameOrEmailAndPassword()
    {
        var input = new LoginModel.InputModel { Email = "ab", Password = "" };
        var results = new List<ValidationResult>();
        var valid = Validator.TryValidateObject(input, new ValidationContext(input), results, validateAllProperties: true);

        Assert.IsFalse(valid);
        Assert.IsTrue(results.Count >= 2);
    }

    [TestMethod]
    public async Task LogoutSignsOutAndReturnsToHome()
    {
        var auth = new FakeAuthenticationService();
        var context = NewPageContext(auth);
        var model = new LogoutModel { PageContext = context };

        var result = await model.OnPostAsync();

        Assert.IsTrue(auth.SignedOut);
        Assert.IsInstanceOfType<RedirectToPageResult>(result);
    }

    [TestMethod]
    public void LogoutGetIsNotAllowed()
    {
        var model = new LogoutModel();
        Assert.IsInstanceOfType<ForbidResult>(model.OnGet());
    }

    private LoginModel CreateLoginModel(FakeAccountRepository repository, FakeAuthenticationService auth)
    {
        var model = new LoginModel(repository, _hasher, NullLogger<LoginModel>.Instance)
        {
            PageContext = NewPageContext(auth)
        };
        return model;
    }

    private AccountCredential SampleAccount(string role)
    {
        var account = new AccountCredential(1, $"{role.ToLowerInvariant()}@example.test", "", role, "Active", null, null);
        return account with { PasswordHash = _hasher.HashPassword(account, _testPassword) };
    }

    private static PageContext NewPageContext(FakeAuthenticationService auth)
    {
        var services = new ServiceCollection()
            .AddLogging()
            .AddSingleton<IAuthenticationService>(auth)
            .BuildServiceProvider();
        var httpContext = new DefaultHttpContext { RequestServices = services };
        return new PageContext
        {
            HttpContext = httpContext,
            ActionDescriptor = new CompiledPageActionDescriptor()
        };
    }

    private sealed class FakeAccountRepository(AccountCredential? account) : IAccountRepository
    {
        public Task<AccountCredential?> FindByEmailAsync(string email, CancellationToken cancellationToken = default) => Task.FromResult(account);
    }

    private sealed class FakeAuthenticationService : IAuthenticationService
    {
        public ClaimsPrincipal? SignedInPrincipal { get; private set; }
        public bool SignedOut { get; private set; }

        public Task<AuthenticateResult> AuthenticateAsync(HttpContext context, string? scheme) => Task.FromResult(AuthenticateResult.NoResult());
        public Task ChallengeAsync(HttpContext context, string? scheme, AuthenticationProperties? properties) => Task.CompletedTask;
        public Task ForbidAsync(HttpContext context, string? scheme, AuthenticationProperties? properties) => Task.CompletedTask;
        public Task SignInAsync(HttpContext context, string? scheme, ClaimsPrincipal principal, AuthenticationProperties? properties)
        {
            SignedInPrincipal = principal;
            return Task.CompletedTask;
        }
        public Task SignOutAsync(HttpContext context, string? scheme, AuthenticationProperties? properties)
        {
            SignedOut = true;
            return Task.CompletedTask;
        }
    }
}
