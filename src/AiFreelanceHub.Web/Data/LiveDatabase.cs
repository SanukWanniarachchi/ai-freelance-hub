using System.Data;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Data;

public sealed class LiveDatabase(ISqlConnectionFactory factory)
{
    public async Task<List<T>> ReadAsync<T>(string sql, Func<SqlDataReader, T> map,
        CancellationToken ct, params SqlParameter[] parameters)
    {
        await using var connection = factory.CreateConnection();
        await connection.OpenAsync(ct);
        await using var command = new SqlCommand(sql, connection);
        command.Parameters.AddRange(parameters);
        await using var reader = await command.ExecuteReaderAsync(ct);
        var rows = new List<T>();
        while (await reader.ReadAsync(ct)) rows.Add(map(reader));
        return rows;
    }

    public async Task<int> WriteAsync(string sql, CancellationToken ct, params SqlParameter[] parameters)
    {
        await using var connection = factory.CreateConnection();
        await connection.OpenAsync(ct);
        await using var command = new SqlCommand(sql, connection);
        command.Parameters.AddRange(parameters);
        return await command.ExecuteNonQueryAsync(ct);
    }

    public static SqlParameter Id(string name, int? value) =>
        new(name, SqlDbType.Int) { Value = value is int id ? id : DBNull.Value };

    public static SqlParameter Text(string name, int size, string? value) =>
        new(name, SqlDbType.NVarChar, size) { Value = (object?)value ?? DBNull.Value };

    public static SqlParameter Money(string name, decimal value) =>
        new(name, SqlDbType.Decimal) { Precision = 12, Scale = 2, Value = value };
}
