-- =============================================
-- Member 5 (Dulen): SQL Objects (Function & View)
-- Requires: dbo.Reviews, dbo.Assignments, dbo.Proposals, dbo.Payments
-- =============================================

CREATE OR ALTER FUNCTION dbo.fn_GetFreelancerAverageRating
(
    @FreelancerId INT
)
RETURNS DECIMAL(4,2)
AS
BEGIN
    DECLARE @AvgRating DECIMAL(4,2);

    SELECT @AvgRating = CAST(AVG(CAST(r.Rating AS DECIMAL(4,2))) AS DECIMAL(4,2))
    FROM dbo.Reviews AS r
    INNER JOIN dbo.Assignments AS a
        ON a.AssignmentId = r.AssignmentId
    INNER JOIN dbo.Proposals AS p
        ON p.ProposalId = a.ProposalId
    WHERE p.FreelancerId = @FreelancerId
      AND r.ReviewDirection = N'ClientToFreelancer';

    -- Returns NULL when no reviews exist (distinct no-ratings state)
    RETURN @AvgRating;
END;
GO

CREATE OR ALTER VIEW dbo.vw_MonthlyConfirmedPayments
AS
SELECT
    YEAR(p.PaidAt)                                  AS PaymentYear,
    MONTH(p.PaidAt)                                 AS PaymentMonth,
    FORMAT(DATEFROMPARTS(YEAR(p.PaidAt), MONTH(p.PaidAt), 1), 'yyyy-MM') AS MonthLabel,
    COUNT(*)                                        AS ConfirmedPaymentCount,
    CAST(SUM(p.Amount) AS DECIMAL(12,2))            AS TotalConfirmedAmount
FROM dbo.Payments AS p
WHERE p.Status = N'Confirmed'
GROUP BY
    YEAR(p.PaidAt),
    MONTH(p.PaidAt);
GO

CREATE OR ALTER TRIGGER dbo.trg_Reviews_RequireCompletedProject
ON dbo.Reviews
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- error 55001: reviews are only allowed once the project is Completed
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.Assignments AS a ON a.AssignmentId = i.AssignmentId
        JOIN dbo.Projects AS p ON p.ProjectId = a.ProjectId
        WHERE p.Status <> N'Completed')
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 55001, N'Review rejected: reviews can only be submitted after the project is Completed.', 1;
    END;
END;
GO