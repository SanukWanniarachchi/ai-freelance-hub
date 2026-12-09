
using System.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.Data.SqlClient;

internal static class IntegrationAccounts
{
    public static async Task<int> RunAsync(string connectionString)
    {
        var password = Environment.GetEnvironmentVariable("SkillCircuit__SeedPassword");
        if (password is null || password.Length < 12)
        {
            Console.Error.WriteLine("Set SkillCircuit__SeedPassword to a private local test password of at least 12 characters.");
            return 2;
        }

        var settings = new SqlConnectionStringBuilder(connectionString);
        if ((!settings.DataSource.StartsWith("(localdb)\\", StringComparison.OrdinalIgnoreCase) &&
             !settings.DataSource.StartsWith(".\\", StringComparison.Ordinal)) ||
            !settings.InitialCatalog.StartsWith("SkillCircuit_", StringComparison.Ordinal))
        {
            Console.Error.WriteLine("Use a local SkillCircuit_* database created with Initialize-LocalDatabase.ps1.");
            return 3;
        }

        var hasher = new PasswordHasher<object>();
        await using var connection = new SqlConnection(connectionString);
        await connection.OpenAsync();
        await using var transaction = (SqlTransaction)await connection.BeginTransactionAsync(IsolationLevel.Serializable);
        (string Username, string Email, string Role, bool ExistingProfile)[] accounts =
        [
            ("client01", "client01@example.com", "Client", true),
            ("client02", "client02@example.com", "Client", true),
            ("freelancer01", "freelancer01@example.com", "Freelancer", true),
            ("freelancer02", "freelancer02@example.com", "Freelancer", true),
            ("admin01", "admin01@example.test", "Admin", false),
            ("manager01", "manager01@example.test", "Manager", false)
        ];

        foreach (var account in accounts)
        {
            var sql = account.ExistingProfile ? """
                UPDATE dbo.Accounts SET PasswordHash = @hash, Username = COALESCE(Username, @username)
                WHERE Email = @email AND Role = @role;
                """ : """
                IF EXISTS (SELECT 1 FROM dbo.Accounts WHERE Email = @email AND Role = @role)
                    UPDATE dbo.Accounts SET PasswordHash = @hash, Username = COALESCE(Username, @username) WHERE Email = @email AND Role = @role;
                ELSE
                    INSERT dbo.Accounts (Username, Email, PasswordHash, Role) VALUES (@username, @email, @hash, @role);
                """;
            await using var command = new SqlCommand(sql, connection, transaction);
            command.Parameters.Add("@username", SqlDbType.NVarChar, 50).Value = account.Username;
            command.Parameters.Add("@email", SqlDbType.NVarChar, 256).Value = account.Email;
            command.Parameters.Add("@role", SqlDbType.NVarChar, 20).Value = account.Role;
            command.Parameters.Add("@hash", SqlDbType.NVarChar, 512).Value = hasher.HashPassword(new object(), password);
            if (await command.ExecuteNonQueryAsync() != 1)
            {
                Console.Error.WriteLine("A sample account could not be prepared. Initialize the catalog and profiles first.");
                return 4;
            }
        }
        await transaction.CommitAsync();
        Console.WriteLine("Prepared six local demonstration accounts.");
        return 0;
    }
}
