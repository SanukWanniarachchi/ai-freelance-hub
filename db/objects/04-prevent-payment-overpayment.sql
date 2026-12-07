-- Error 54001: confirmed payments exceed the assignment's AgreedAmount.
-- Assignment rows act as per-assignment mutexes. Locks are held to the end of
-- the caller's transaction so concurrent payment statements serialize here.
CREATE OR ALTER TRIGGER dbo.trg_Payments_PreventOverpayment
ON dbo.Payments
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @AffectedAssignments TABLE (AssignmentId INT PRIMARY KEY);

    INSERT INTO @AffectedAssignments (AssignmentId)
    SELECT AssignmentId FROM inserted
    UNION
    SELECT AssignmentId FROM deleted;

    -- Force update/range locks on each affected parent key and hold them until
    -- the outer payment transaction commits or rolls back.
    DECLARE @LockedRows INT;
    SELECT @LockedRows = COUNT(*)
    FROM dbo.Assignments AS a WITH (UPDLOCK, HOLDLOCK)
    INNER JOIN @AffectedAssignments AS x ON x.AssignmentId = a.AssignmentId;

    IF EXISTS
    (
        SELECT 1
        FROM @AffectedAssignments AS x
        INNER JOIN dbo.Assignments AS a ON a.AssignmentId = x.AssignmentId
        CROSS APPLY
        (
            SELECT COALESCE(SUM(p.Amount), CONVERT(DECIMAL(38,2), 0)) AS ConfirmedTotal
            FROM dbo.Payments AS p
            WHERE p.AssignmentId = x.AssignmentId
              AND p.Status = N'Confirmed'
        ) AS totals
        WHERE totals.ConfirmedTotal > a.AgreedAmount
    )
    BEGIN
        ;THROW 54001, 'Confirmed payments cannot exceed the assignment agreed amount.', 1;
    END;
END;
GO
