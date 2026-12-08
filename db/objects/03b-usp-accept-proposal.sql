-- Stored procedure: a client accepts a proposal.
-- It accepts the chosen proposal, rejects the other Pending ones and creates the assignment.
-- All of it is one transaction, so either everything is saved or nothing is.
CREATE OR ALTER PROCEDURE dbo.usp_AcceptProposal
    @ProposalId   INT,
    @ClientId     INT,
    @AssignmentId INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    -- roll back the whole transaction if any error happens
    SET XACT_ABORT ON;

    DECLARE @ProjectId       INT,
            @ProjectClientId INT,
            @ProjectStatus   NVARCHAR(30),
            @ProposalStatus  NVARCHAR(20),
            @BidAmount       DECIMAL(12,2);

    SET @AssignmentId = NULL;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- find which project this proposal belongs to
        SELECT @ProjectId = ProjectId
        FROM   dbo.Proposals
        WHERE  ProposalId = @ProposalId;

        -- error 53001: there is no proposal with this id
        IF @ProjectId IS NULL
        BEGIN
            THROW 53001, N'Proposal not found.', 1;
        END;

        -- lock the project row so two people cannot accept at the same time
        SELECT @ProjectClientId = ClientId,
               @ProjectStatus   = Status
        FROM   dbo.Projects WITH (UPDLOCK, HOLDLOCK)
        WHERE  ProjectId = @ProjectId;

        -- error 53002: only the owner of the project can accept
        IF @ClientId IS NULL OR @ProjectClientId <> @ClientId
        BEGIN
            THROW 53002, N'You can only accept proposals for your own projects.', 1;
        END;

        -- error 53003: the project must be Open
        IF @ProjectStatus <> N'Open'
        BEGIN
            THROW 53003, N'This project is no longer Open, so a proposal cannot be accepted.', 1;
        END;

        -- get the status and bid of the proposal (also locked)
        SELECT @ProposalStatus = Status,
               @BidAmount      = BidAmount
        FROM   dbo.Proposals WITH (UPDLOCK, HOLDLOCK)
        WHERE  ProposalId = @ProposalId;

        -- error 53004: only a Pending proposal can be accepted
        IF @ProposalStatus <> N'Pending'
        BEGIN
            THROW 53004, N'Only a Pending proposal can be accepted.', 1;
        END;

        -- error 53005: the project must not have an assignment already
        IF EXISTS (SELECT 1 FROM dbo.Assignments WHERE ProjectId = @ProjectId)
        BEGIN
            THROW 53005, N'This project already has an assignment.', 1;
        END;

        -- mark the chosen proposal as Accepted
        UPDATE dbo.Proposals
        SET    Status = N'Accepted'
        WHERE  ProposalId = @ProposalId;

        -- reject all the other Pending proposals of this project
        UPDATE dbo.Proposals
        SET    Status = N'Rejected'
        WHERE  ProjectId  = @ProjectId
          AND  ProposalId <> @ProposalId
          AND  Status     = N'Pending';

        -- create the assignment, the agreed amount is the accepted bid
        INSERT INTO dbo.Assignments (ProjectId, ProposalId, AgreedAmount)
        VALUES (@ProjectId, @ProposalId, @BidAmount);

        SET @AssignmentId = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    -- if something failed undo everything and pass the error on
    BEGIN CATCH

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        SET @AssignmentId = NULL;
        THROW;
    END CATCH;
END;
GO
