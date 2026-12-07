-- Trigger on Assignments.
-- After an assignment is added it checks the project and the proposal,
-- then changes the project status to In Progress.
CREATE OR ALTER TRIGGER dbo.TR_Assignments_AfterInsert_UpdateProjectStatus
ON dbo.Assignments
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- nothing was inserted, so there is nothing to check
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- error 53010: the project must still be Open
    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Projects AS p ON p.ProjectId = i.ProjectId
               WHERE p.Status <> N'Open')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 53010, N'Assignment rejected: the project is not Open (it may already have been assigned, completed or cancelled).', 1;
    END;

    -- error 53011: the proposal must already be Accepted
    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Proposals AS pr ON pr.ProposalId = i.ProposalId
               WHERE pr.Status <> N'Accepted')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 53011, N'Assignment rejected: the proposal must have Status = Accepted before it can be assigned.', 1;
    END;

    -- everything is fine, so set the project to In Progress
    UPDATE p
    SET    p.Status = N'In Progress'
    FROM   dbo.Projects AS p
    JOIN   inserted     AS i ON i.ProjectId = p.ProjectId;
END;
GO
