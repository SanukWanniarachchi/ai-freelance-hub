namespace AiFreelanceHub.Web.Authentication;

public interface IAccountRepository
{
    Task<AccountCredential?> FindByEmailAsync(string email, CancellationToken cancellationToken = default);
}
