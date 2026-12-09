-- Stored procedure: a freelancer submits a proposal.
-- It checks the project and the freelancer first, then adds the proposal as Pending.
CREATE OR ALTER PROCEDURE dbo.usp_SubmitProposal
    @ProjectId    INT,
    @FreelancerId INT,
    @BidAmount    DECIMAL(12,2),
    @DeliveryDays INT,
    @CoverLetter  NVARCHAR(2000),
    @ProposalId   INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProjectStatus NVARCHAR(30);

    SET @ProposalId = NULL;

    BEGIN TRY
        -- look up the project status
        SELECT @ProjectStatus = Status
        FROM   dbo.Projects
        WHERE  ProjectId = @ProjectId;

        -- error 53030: the project does not exist
        IF @ProjectStatus IS NULL
        BEGIN
            THROW 53030, N'Project not found.', 1;
        END;

        -- error 53031: the project must be Open
        IF @ProjectStatus <> N'Open'
        BEGIN
            THROW 53031, N'This project is not open for proposals.', 1;
        END;

        -- error 53032: the freelancer must exist
        IF NOT EXISTS (SELECT 1 FROM dbo.Freelancers WHERE FreelancerId = @FreelancerId)
        BEGIN
            THROW 53032, N'Freelancer not found.', 1;
        END;

        -- error 53034: an account holding both buyer and seller profiles cannot bid on its own project
        IF EXISTS (
            SELECT 1
            FROM dbo.Projects AS p
            JOIN dbo.Clients AS c ON c.ClientId = p.ClientId
            JOIN dbo.Freelancers AS f ON f.FreelancerId = @FreelancerId
            WHERE p.ProjectId = @ProjectId AND c.AccountId = f.AccountId)
        BEGIN
            THROW 53034, N'You cannot submit a proposal for your own project.', 1;
        END;

        -- error 53033: no second proposal from the same freelancer
        IF EXISTS (SELECT 1 FROM dbo.Proposals
                   WHERE ProjectId = @ProjectId AND FreelancerId = @FreelancerId)
        BEGIN
            THROW 53033, N'You have already submitted a proposal for this project.', 1;
        END;

        -- the status is not given here, the table default makes it Pending
        INSERT INTO dbo.Proposals (ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter)
        VALUES (@ProjectId, @FreelancerId, @BidAmount, @DeliveryDays, @CoverLetter);

        SET @ProposalId = SCOPE_IDENTITY();
    END TRY
    -- if two requests arrive together the unique key can still fire, so show the same friendly error
    BEGIN CATCH

        SET @ProposalId = NULL;

        IF ERROR_NUMBER() IN (2601, 2627)
            AND ERROR_MESSAGE() LIKE N'%UQ_Proposals_ProjectId_FreelancerId%'
        BEGIN
            THROW 53033, N'You have already submitted a proposal for this project.', 1;
        END;

        THROW;
    END CATCH;
END;
GO
