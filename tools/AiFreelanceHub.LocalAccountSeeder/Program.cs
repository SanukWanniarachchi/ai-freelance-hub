using Microsoft.AspNetCore.Identity;
using Microsoft.Data.SqlClient;
using System.Data;
using System.Security.Cryptography;

const string TargetDatabase = "AiFreelanceHub_Vidumini_Test_20261207";
var connectionString = Environment.GetEnvironmentVariable("ConnectionStrings__DefaultConnection");
if (string.IsNullOrWhiteSpace(connectionString))
{
    Console.Error.WriteLine("Set ConnectionStrings__DefaultConnection to the isolated local test database first.");
    return 2;
}

if (args.Contains("--integration", StringComparer.Ordinal))
    return await IntegrationAccounts.RunAsync(connectionString);

var generated = new List<(SeedAccount User, string Password)>();
foreach (var role in new[] { "Client", "Freelancer", "Admin", "Manager" })
{
    var count = role is "Client" or "Freelancer" ? 3 : 2;
    for (var i = 1; i <= count; i++)
    {
        var email = $"{role.ToLowerInvariant()}{i:00}@example.test";
        var password = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32));
        generated.Add((new SeedAccount(email, role), password));
    }
}

var hasher = new PasswordHasher<SeedAccount>();
await using var connection = new SqlConnection(connectionString);
await connection.OpenAsync();
var databaseName = (string?)await new SqlCommand("SELECT DB_NAME();", connection).ExecuteScalarAsync();
if (!string.Equals(databaseName, TargetDatabase, StringComparison.Ordinal))
{
    Console.Error.WriteLine($"Refusing to seed database '{databaseName}'. Only '{TargetDatabase}' is permitted.");
    return 3;
}

await using var transaction = (SqlTransaction)await connection.BeginTransactionAsync(IsolationLevel.Serializable);
try
{
    await EnsureEmptyAsync(connection, transaction, "dbo.Accounts");
    await EnsureEmptyAsync(connection, transaction, "dbo.Clients");
    await EnsureEmptyAsync(connection, transaction, "dbo.Freelancers");

    foreach (var entry in generated)
    {
        entry.User.PasswordHash = hasher.HashPassword(entry.User, entry.Password);
        await using var insertAccount = new SqlCommand("""
            INSERT dbo.Accounts (Email, PasswordHash, Role, AccountStatus)
            OUTPUT INSERTED.AccountId
            VALUES (@Email, @PasswordHash, @Role, N'Active');
            """, connection, transaction);
        insertAccount.Parameters.Add("@Email", SqlDbType.NVarChar, 256).Value = entry.User.Email;
        insertAccount.Parameters.Add("@PasswordHash", SqlDbType.NVarChar, 512).Value = entry.User.PasswordHash;
        insertAccount.Parameters.Add("@Role", SqlDbType.NVarChar, 20).Value = entry.User.Role;
        var accountId = (int)(await insertAccount.ExecuteScalarAsync()
            ?? throw new InvalidOperationException("Account insert returned no AccountId."));

        if (entry.User.Role == "Client")
            await InsertProfileAsync(connection, transaction, "dbo.Clients", "ClientId", accountId);
        else if (entry.User.Role == "Freelancer")
            await InsertProfileAsync(connection, transaction, "dbo.Freelancers", "FreelancerId", accountId);
    }

    await transaction.CommitAsync();
}
catch (Exception exception)
{
    await transaction.RollbackAsync();
    Console.Error.WriteLine($"Account seeding rolled back: {exception.Message}");
    return 4;
}

Console.WriteLine("Created 10 synthetic accounts in the isolated local test database.");
Console.WriteLine("Save these randomly generated local test passwords securely; they are not stored in source files.");
foreach (var entry in generated)
    Console.WriteLine($"{entry.User.Role}\t{entry.User.Email}\t{entry.Password}");
return 0;

static async Task EnsureEmptyAsync(SqlConnection connection, SqlTransaction transaction, string tableName)
{
    // Table names are fixed in this source, not supplied by a user.
    await using var command = new SqlCommand($"SELECT COUNT_BIG(*) FROM {tableName};", connection, transaction);
    if ((long)(await command.ExecuteScalarAsync() ?? 0L) != 0)
        throw new InvalidOperationException($"{tableName} is not empty; refusing to duplicate sample rows.");
}

static async Task InsertProfileAsync(SqlConnection connection, SqlTransaction transaction, string tableName, string idName, int accountId)
{
    var sql = $"INSERT {tableName} (AccountId) OUTPUT INSERTED.{idName} VALUES (@AccountId);";
    await using var command = new SqlCommand(sql, connection, transaction);
    command.Parameters.Add("@AccountId", SqlDbType.Int).Value = accountId;
    await command.ExecuteScalarAsync();
}

internal sealed class SeedAccount(string email, string role)
{
    public string Email { get; } = email;
    public string Role { get; } = role;
    public string PasswordHash { get; set; } = string.Empty;
}
