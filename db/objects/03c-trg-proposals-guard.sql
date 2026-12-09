-- Trigger on Proposals.
-- Checks the rules every time a proposal is added or changed.
CREATE OR ALTER TRIGGER dbo.TR_Proposals_AfterInsertUpdate_Guard
ON dbo.Proposals
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- no rows in deleted means a new proposal (INSERT)
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN

        -- error 53020: proposals can only be added to Open projects
        IF EXISTS (SELECT 1
                   FROM inserted AS i
                   JOIN dbo.Projects AS p ON p.ProjectId = i.ProjectId
                   WHERE p.Status <> N'Open')
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 53020, N'Proposal rejected: the project is not Open for proposals.', 1;
        END;

        -- error 53021: a new proposal must start as Pending
        IF EXISTS (SELECT 1 FROM inserted WHERE Status <> N'Pending')
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 53021, N'Proposal rejected: a new proposal must have Status = Pending.', 1;
        END;

        -- error 53024: an account holding both buyer and seller profiles cannot bid on its own project
        IF EXISTS (SELECT 1
                   FROM inserted AS i
                   JOIN dbo.Projects AS p ON p.ProjectId = i.ProjectId
                   JOIN dbo.Clients AS c ON c.ClientId = p.ClientId
                   JOIN dbo.Freelancers AS f ON f.FreelancerId = i.FreelancerId
                   WHERE c.AccountId = f.AccountId)
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 53024, N'Proposal rejected: you cannot submit a proposal for your own project.', 1;
        END;
    END
    -- otherwise it is an UPDATE
    ELSE
    BEGIN

        -- error 53022: the project and freelancer of a proposal cannot be changed
        IF EXISTS (SELECT 1
                   FROM inserted AS i
                   JOIN deleted  AS d ON d.ProposalId = i.ProposalId
                   WHERE i.ProjectId <> d.ProjectId
                      OR i.FreelancerId <> d.FreelancerId)
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 53022, N'Update rejected: the project and freelancer of a proposal cannot be changed.', 1;
        END;

        -- error 53023: once a proposal is decided it cannot be edited
        IF EXISTS (SELECT 1
                   FROM inserted AS i
                   JOIN deleted  AS d ON d.ProposalId = i.ProposalId
                   WHERE d.Status <> N'Pending'
                     AND (   i.Status       <> d.Status
                          OR i.BidAmount    <> d.BidAmount
                          OR i.DeliveryDays <> d.DeliveryDays
                          OR i.CoverLetter  <> d.CoverLetter))
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 53023, N'Update rejected: a proposal that has been Accepted, Rejected or Withdrawn can no longer be changed.', 1;
        END;
    END;
END;
GO
