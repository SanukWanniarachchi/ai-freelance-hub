using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Hiring;

// Loads the services and skills for the dropdown lists.
public sealed class LookupRepository(HiringDb db)
{
    public Task<IReadOnlyList<LookupItem>> ListServicesAsync(CancellationToken ct = default) =>
        ListAsync($"SELECT ServiceId, {DbNames.ServiceName} FROM dbo.Services ORDER BY {DbNames.ServiceName};", ct);

    public Task<IReadOnlyList<LookupItem>> ListSkillsAsync(CancellationToken ct = default) =>
        ListAsync($"SELECT SkillId, {DbNames.SkillName} FROM dbo.Skills ORDER BY {DbNames.SkillName};", ct);

    private async Task<IReadOnlyList<LookupItem>> ListAsync(string sql, CancellationToken ct)
    {
        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);

        await conn.OpenAsync(ct);
        await using var reader = await cmd.ExecuteReaderAsync(ct);

        var list = new List<LookupItem>();
        while (await reader.ReadAsync(ct))
        {
            list.Add(new LookupItem(reader.GetInt32(0), reader.GetString(1)));
        }

        return list;
    }
}
