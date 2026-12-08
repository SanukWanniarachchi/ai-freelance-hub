using System.Data;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Hiring;

// Gives the other classes a SQL connection using the connection string from User Secrets.
public sealed class HiringDb
{
    private readonly string _connectionString;

    public HiringDb(IConfiguration configuration)
    {
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? string.Empty;
    }

    // a new connection is made for each request, the caller closes it
    public SqlConnection CreateConnection()
    {
        if (string.IsNullOrWhiteSpace(_connectionString))
        {
            throw new InvalidOperationException(
                "ConnectionStrings:DefaultConnection is empty. Set it in User Secrets (never commit it).");
        }

        return new SqlConnection(_connectionString);
    }
}

// small helpers so every parameter gets the correct SQL type
internal static class SqlCommandExtensions
{
    public static SqlParameter AddInt(this SqlCommand command, string name, int? value)
    {
        var p = command.Parameters.Add(name, SqlDbType.Int);
        p.Value = value.HasValue ? value.Value : DBNull.Value;
        return p;
    }

    public static SqlParameter AddMoney(this SqlCommand command, string name, decimal? value)
    {
        var p = command.Parameters.Add(name, SqlDbType.Decimal);
        p.Precision = 12;
        p.Scale = 2;
        p.Value = value.HasValue ? value.Value : DBNull.Value;
        return p;
    }

    public static SqlParameter AddText(this SqlCommand command, string name, int size, string? value)
    {
        var p = command.Parameters.Add(name, SqlDbType.NVarChar, size);
        p.Value = value is null ? DBNull.Value : value;
        return p;
    }

    // output parameter, used to get the new id back from a procedure
    public static SqlParameter AddOutputInt(this SqlCommand command, string name)
    {
        var p = command.Parameters.Add(name, SqlDbType.Int);
        p.Direction = ParameterDirection.Output;
        return p;
    }
}
