using System.Data;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Hiring;

// Projects: browse, details, my projects and creating a project.
public sealed class ProjectRepository(HiringDb db)
{

    // Open projects for the browse page, with optional search, service, skill and budget filters
    public async Task<IReadOnlyList<ProjectListItem>> SearchOpenAsync(
        string? search, int? serviceId, int? skillId, decimal? maxBudget,
        CancellationToken ct = default)
    {
        var sql = $"""
            SELECT p.ProjectId, p.Title,
                   c.{DbNames.ClientName}  AS ClientName,
                   s.{DbNames.ServiceName} AS ServiceName,
                   p.Budget, p.CreatedAt,
                   ISNULL((SELECT STRING_AGG(sk.{DbNames.SkillName}, N', ')
                                  WITHIN GROUP (ORDER BY sk.{DbNames.SkillName})
                           FROM dbo.ProjectSkills AS ps
                           JOIN dbo.Skills AS sk ON sk.SkillId = ps.SkillId
                           WHERE ps.ProjectId = p.ProjectId), N'') AS SkillNames
            FROM dbo.Projects AS p
            JOIN dbo.Clients  AS c ON c.ClientId  = p.ClientId
            JOIN dbo.Services AS s ON s.ServiceId = p.ServiceId
            WHERE p.Status = N'Open'
              AND (@Pattern IS NULL
                   OR p.Title       LIKE @Pattern ESCAPE N'\'
                   OR p.Description LIKE @Pattern ESCAPE N'\')
              AND (@ServiceId IS NULL OR p.ServiceId = @ServiceId)
              AND (@MaxBudget IS NULL OR p.Budget <= @MaxBudget)
              AND (@SkillId IS NULL OR EXISTS
                   (SELECT 1 FROM dbo.ProjectSkills AS ps2
                    WHERE ps2.ProjectId = p.ProjectId AND ps2.SkillId = @SkillId))
            ORDER BY p.CreatedAt DESC, p.ProjectId DESC;
            """;

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);
        // values go in as parameters, so typed text cannot change the query
        cmd.AddText("@Pattern", 300, BuildLikePattern(search));
        cmd.AddInt("@ServiceId", serviceId);
        cmd.AddInt("@SkillId", skillId);
        cmd.AddMoney("@MaxBudget", maxBudget);

        await conn.OpenAsync(ct);
        await using var reader = await cmd.ExecuteReaderAsync(ct);

        var list = new List<ProjectListItem>();
        while (await reader.ReadAsync(ct))
        {
            list.Add(new ProjectListItem(
                reader.GetInt32(0), reader.GetString(1), reader.GetString(2), reader.GetString(3),
                reader.GetDecimal(4), reader.GetDateTime(5), reader.GetString(6)));
        }

        return list;
    }

    // one project and its skills (two queries on the same connection)
    public async Task<ProjectDetail?> GetDetailAsync(int projectId, CancellationToken ct = default)
    {
        var sql = $"""
            SELECT p.ProjectId, p.ClientId, c.{DbNames.ClientName}, p.ServiceId, s.{DbNames.ServiceName},
                   p.Title, p.Description, p.Requirements, p.Budget, p.Status, p.CreatedAt
            FROM dbo.Projects AS p
            JOIN dbo.Clients  AS c ON c.ClientId  = p.ClientId
            JOIN dbo.Services AS s ON s.ServiceId = p.ServiceId
            WHERE p.ProjectId = @ProjectId;
            """;

        var skillSql = $"""
            SELECT sk.{DbNames.SkillName}
            FROM dbo.ProjectSkills AS ps
            JOIN dbo.Skills AS sk ON sk.SkillId = ps.SkillId
            WHERE ps.ProjectId = @ProjectId
            ORDER BY sk.{DbNames.SkillName};
            """;

        await using var conn = db.CreateConnection();
        await conn.OpenAsync(ct);

        int clientId, serviceId;
        string clientName, serviceName, title, description, status;
        string? requirements;
        decimal budget;
        DateTime createdAt;

        await using (var cmd = new SqlCommand(sql, conn))
        {
            cmd.AddInt("@ProjectId", projectId);
            await using var reader = await cmd.ExecuteReaderAsync(ct);

            if (!await reader.ReadAsync(ct))
            {
                return null;
            }

            clientId     = reader.GetInt32(1);
            clientName   = reader.GetString(2);
            serviceId    = reader.GetInt32(3);
            serviceName  = reader.GetString(4);
            title        = reader.GetString(5);
            description  = reader.GetString(6);
            requirements = reader.IsDBNull(7) ? null : reader.GetString(7);
            budget       = reader.GetDecimal(8);
            status       = reader.GetString(9);
            createdAt    = reader.GetDateTime(10);
        }

        var skills = new List<string>();
        await using (var cmd = new SqlCommand(skillSql, conn))
        {
            cmd.AddInt("@ProjectId", projectId);
            await using var reader = await cmd.ExecuteReaderAsync(ct);
            while (await reader.ReadAsync(ct))
            {
                skills.Add(reader.GetString(0));
            }
        }

        return new ProjectDetail(projectId, clientId, clientName, serviceId, serviceName,
            title, description, requirements, budget, status, createdAt, skills);
    }

    // the projects of one client with the number of proposals on each
    public async Task<IReadOnlyList<MyProjectItem>> ListByClientAsync(int clientId, CancellationToken ct = default)
    {
        const string sql = """
            SELECT p.ProjectId, p.Title, p.Status, p.Budget,
                   COUNT(pr.ProposalId) AS ProposalCount,
                   COALESCE(SUM(CASE WHEN pr.Status = N'Pending' THEN 1 ELSE 0 END), 0) AS PendingCount
            FROM dbo.Projects AS p
            LEFT JOIN dbo.Proposals AS pr ON pr.ProjectId = p.ProjectId
            WHERE p.ClientId = @ClientId
            GROUP BY p.ProjectId, p.Title, p.Status, p.Budget, p.CreatedAt
            ORDER BY p.CreatedAt DESC, p.ProjectId DESC;
            """;

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);
        cmd.AddInt("@ClientId", clientId);

        await conn.OpenAsync(ct);
        await using var reader = await cmd.ExecuteReaderAsync(ct);

        var list = new List<MyProjectItem>();
        while (await reader.ReadAsync(ct))
        {
            list.Add(new MyProjectItem(
                reader.GetInt32(0), reader.GetString(1), reader.GetString(2),
                reader.GetDecimal(3), reader.GetInt32(4), reader.GetInt32(5)));
        }

        return list;
    }

    // calls Sanuk's usp_CreateProject, the skills go in as a table parameter
    public async Task<int> CreateAsync(int clientId, NewProject project, CancellationToken ct = default)
    {
        var skills = new DataTable();
        skills.Columns.Add("SkillId", typeof(int));
        foreach (var id in project.SkillIds.Distinct())
        {
            skills.Rows.Add(id);
        }

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand("dbo.usp_CreateProject", conn)
        {
            CommandType = CommandType.StoredProcedure
        };

        cmd.AddInt("@ClientId", clientId);
        cmd.AddInt("@ServiceId", project.ServiceId);
        cmd.AddText("@Title", 150, project.Title.Trim());
        cmd.AddText("@Description", 2000, project.Description.Trim());
        cmd.AddMoney("@Budget", project.Budget);
        cmd.AddText("@Requirements", 2000,
            string.IsNullOrWhiteSpace(project.Requirements) ? null : project.Requirements.Trim());

        // table-valued parameter holding the list of skill ids
        var tvp = cmd.Parameters.Add("@SkillIds", SqlDbType.Structured);
        tvp.TypeName = "dbo.ProjectSkillIdList";
        tvp.Value = skills;

        var output = cmd.AddOutputInt("@ProjectId");

        await conn.OpenAsync(ct);
        await cmd.ExecuteNonQueryAsync(ct);

        return Convert.ToInt32(output.Value);
    }

    // escapes % _ and [ so they are searched as normal characters
    private static string? BuildLikePattern(string? search)
    {
        if (string.IsNullOrWhiteSpace(search))
        {
            return null;
        }

        var escaped = search.Trim()
            .Replace("\\", "\\\\")
            .Replace("%", "\\%")
            .Replace("_", "\\_")
            .Replace("[", "\\[");

        return $"%{escaped}%";
    }
}
