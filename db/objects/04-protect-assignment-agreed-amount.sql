-- Financial-integrity guard for changes made outside the Payments table.
-- Updating an assignment already takes an exclusive parent-row lock. The
-- payment overpayment trigger takes an update lock on this same row, so these
-- checks serialize with payment insert/update and cannot race each other.
-- Error 54002: a new agreed amount would be below already-confirmed payments.
CREATE OR ALTER TRIGGER dbo.trg_Assignments_ProtectConfirmedPayments
ON dbo.Assignments
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(AgreedAmount)
        RETURN;

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i
        CROSS APPLY
        (
            SELECT COALESCE(SUM(p.Amount), CONVERT(DECIMAL(38,2), 0)) AS ConfirmedTotal
            FROM dbo.Payments AS p
            WHERE p.AssignmentId = i.AssignmentId
              AND p.Status = N'Confirmed'
        ) AS totals
        WHERE totals.ConfirmedTotal > i.AgreedAmount
    )
    BEGIN
        ;THROW 54002, 'AgreedAmount cannot be reduced below confirmed payments.', 1;
    END;
END;
GO
