using System.Data;
using Microsoft.Data.SqlClient;

namespace AiFreelanceHub.Web.Hiring;

// Proposals and hiring. The rules are in the database, this class only calls the procedures.
public sealed class ProposalRepository(HiringDb db)
{

    // freelancer sends a proposal (usp_SubmitProposal)
    public async Task<int> SubmitAsync(
        int projectId, int freelancerId, decimal bidAmount, int deliveryDays, string coverLetter,
        CancellationToken ct = default)
    {
        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand("dbo.usp_SubmitProposal", conn)
        {
            CommandType = CommandType.StoredProcedure
        };

        cmd.AddInt("@ProjectId", projectId);
        cmd.AddInt("@FreelancerId", freelancerId);
        cmd.AddMoney("@BidAmount", bidAmount);
        cmd.AddInt("@DeliveryDays", deliveryDays);
        cmd.AddText("@CoverLetter", 2000, coverLetter.Trim());
        var output = cmd.AddOutputInt("@ProposalId");

        await conn.OpenAsync(ct);
        await cmd.ExecuteNonQueryAsync(ct);

        return Convert.ToInt32(output.Value);
    }

    // verifies a proposal belongs to the specified project and client before accepting
    public async Task<bool> BelongsToProjectAsync(
        int proposalId, int projectId, int clientId, CancellationToken ct = default)
    {
        const string sql = """
            SELECT 1
            FROM dbo.Proposals AS pr
            JOIN dbo.Projects  AS p ON p.ProjectId = pr.ProjectId
            WHERE pr.ProposalId = @ProposalId
              AND pr.ProjectId  = @ProjectId
              AND p.ClientId    = @ClientId;
            """;

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);
        cmd.AddInt("@ProposalId", proposalId);
        cmd.AddInt("@ProjectId", projectId);
        cmd.AddInt("@ClientId", clientId);

        await conn.OpenAsync(ct);
        return await cmd.ExecuteScalarAsync(ct) is not null;
    }

    // client accepts a proposal (usp_AcceptProposal), the procedure checks the client owns the project
    public async Task<int> AcceptAsync(int proposalId, int clientId, CancellationToken ct = default)
    {
        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand("dbo.usp_AcceptProposal", conn)
        {
            CommandType = CommandType.StoredProcedure
        };

        cmd.AddInt("@ProposalId", proposalId);
        cmd.AddInt("@ClientId", clientId);
        var output = cmd.AddOutputInt("@AssignmentId");

        await conn.OpenAsync(ct);
        await cmd.ExecuteNonQueryAsync(ct);

        return Convert.ToInt32(output.Value);
    }

    // proposals of one project, the query also checks the owner so another client gets no rows
    public async Task<IReadOnlyList<ProposalRow>> ListForProjectAsync(
        int projectId, int clientId, CancellationToken ct = default)
    {
        var sql = $"""
            SELECT pr.ProposalId, pr.ProjectId, pr.FreelancerId, f.{DbNames.FreelancerName},
                   pr.BidAmount, pr.DeliveryDays, pr.CoverLetter, pr.Status, pr.SubmittedAt
            FROM dbo.Proposals   AS pr
            JOIN dbo.Projects    AS p ON p.ProjectId    = pr.ProjectId
            JOIN dbo.Freelancers AS f ON f.FreelancerId = pr.FreelancerId
            WHERE pr.ProjectId = @ProjectId AND p.ClientId = @ClientId
            ORDER BY CASE pr.Status WHEN N'Accepted' THEN 0 WHEN N'Pending' THEN 1 ELSE 2 END,
                     pr.SubmittedAt;
            """;

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);
        cmd.AddInt("@ProjectId", projectId);
        cmd.AddInt("@ClientId", clientId);

        await conn.OpenAsync(ct);
        await using var reader = await cmd.ExecuteReaderAsync(ct);

        var list = new List<ProposalRow>();
        while (await reader.ReadAsync(ct))
        {
            list.Add(new ProposalRow(
                reader.GetInt32(0), reader.GetInt32(1), reader.GetInt32(2), reader.GetString(3),
                reader.GetDecimal(4), reader.GetInt32(5), reader.GetString(6),
                reader.GetString(7), reader.GetDateTime(8)));
        }

        return list;
    }

    // the freelancer's own proposals, newest first
    public async Task<IReadOnlyList<MyProposalRow>> ListByFreelancerAsync(
        int freelancerId, CancellationToken ct = default)
    {
        const string sql = """
            SELECT pr.ProposalId, pr.ProjectId, p.Title, p.Status,
                   pr.BidAmount, pr.DeliveryDays, pr.Status, pr.SubmittedAt
            FROM dbo.Proposals AS pr
            JOIN dbo.Projects  AS p ON p.ProjectId = pr.ProjectId
            WHERE pr.FreelancerId = @FreelancerId
            ORDER BY pr.SubmittedAt DESC, pr.ProposalId DESC;
            """;

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);
        cmd.AddInt("@FreelancerId", freelancerId);

        await conn.OpenAsync(ct);
        await using var reader = await cmd.ExecuteReaderAsync(ct);

        var list = new List<MyProposalRow>();
        while (await reader.ReadAsync(ct))
        {
            list.Add(new MyProposalRow(
                reader.GetInt32(0), reader.GetInt32(1), reader.GetString(2), reader.GetString(3),
                reader.GetDecimal(4), reader.GetInt32(5), reader.GetString(6), reader.GetDateTime(7)));
        }

        return list;
    }

    // the freelancer's proposal for this project, if there is one
    public async Task<ProposalSummary?> GetMineForProjectAsync(
        int projectId, int freelancerId, CancellationToken ct = default)
    {
        const string sql = """
            SELECT ProposalId, BidAmount, DeliveryDays, CoverLetter, Status, SubmittedAt
            FROM dbo.Proposals
            WHERE ProjectId = @ProjectId AND FreelancerId = @FreelancerId;
            """;

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);
        cmd.AddInt("@ProjectId", projectId);
        cmd.AddInt("@FreelancerId", freelancerId);

        await conn.OpenAsync(ct);
        await using var reader = await cmd.ExecuteReaderAsync(ct);

        if (!await reader.ReadAsync(ct))
        {
            return null;
        }

        return new ProposalSummary(
            reader.GetInt32(0), reader.GetDecimal(1), reader.GetInt32(2),
            reader.GetString(3), reader.GetString(4), reader.GetDateTime(5));
    }

    // freelancer withdraws their own Pending proposal, false means nothing matched
    public async Task<bool> WithdrawAsync(int proposalId, int freelancerId, CancellationToken ct = default)
    {
        const string sql = """
            UPDATE dbo.Proposals
            SET    Status = N'Withdrawn'
            WHERE  ProposalId = @ProposalId
              AND  FreelancerId = @FreelancerId
              AND  Status = N'Pending';
            """;

        await using var conn = db.CreateConnection();
        await using var cmd = new SqlCommand(sql, conn);
        cmd.AddInt("@ProposalId", proposalId);
        cmd.AddInt("@FreelancerId", freelancerId);

        await conn.OpenAsync(ct);
        return await cmd.ExecuteNonQueryAsync(ct) == 1;
    }
}
