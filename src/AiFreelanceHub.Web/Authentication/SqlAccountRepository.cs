using AiFreelanceHub.Web.Data;
using Microsoft.Data.SqlClient;
using System.Data;

namespace AiFreelanceHub.Web.Authentication;

public sealed class SqlAccountRepository(ISqlConnectionFactory connectionFactory) : IAccountRepository
{
    // Client and Freelancer profiles each store a UNIQUE AccountId FK to Accounts.
    // Lookup accepts either an email address or a username.
    private const string FindAccountSql = """
        SELECT a.AccountId, a.Email, a.PasswordHash, a.Role, a.AccountStatus,
               c.ClientId, f.FreelancerId, a.Username
        FROM dbo.Accounts AS a
        LEFT JOIN dbo.Clients AS c ON c.AccountId = a.AccountId
        LEFT JOIN dbo.Freelancers AS f ON f.AccountId = a.AccountId
        WHERE a.NormalizedEmail = UPPER(LTRIM(RTRIM(@Identifier)))
           OR a.NormalizedUsername = UPPER(LTRIM(RTRIM(@Identifier)));
        """;

    public async Task<AccountCredential?> FindByEmailAsync(string email, CancellationToken cancellationToken = default)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new SqlCommand(FindAccountSql, connection);
        command.Parameters.Add("@Identifier", SqlDbType.NVarChar, 256).Value = email.Trim();

        await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SingleRow, cancellationToken);
        if (!await reader.ReadAsync(cancellationToken)) return null;

        return new AccountCredential(
            reader.GetInt32(0), reader.GetString(1), reader.GetString(2), reader.GetString(3),
            reader.GetString(4), reader.IsDBNull(5) ? null : reader.GetInt32(5),
            reader.IsDBNull(6) ? null : reader.GetInt32(6),
            reader.IsDBNull(7) ? null : reader.GetString(7));
    }
}
