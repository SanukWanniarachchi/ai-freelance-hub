-- Returns NULL when the AssignmentId does not exist.
CREATE OR ALTER FUNCTION dbo.fn_GetOutstandingBalance
(
    @AssignmentId INT
)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @Balance DECIMAL(12,2);

    SELECT @Balance = a.AgreedAmount - COALESCE(SUM(p.Amount), CONVERT(DECIMAL(12,2), 0))
    FROM dbo.Assignments AS a
    LEFT JOIN dbo.Payments AS p
        ON p.AssignmentId = a.AssignmentId
       AND p.Status = N'Confirmed'
    WHERE a.AssignmentId = @AssignmentId
    GROUP BY a.AgreedAmount;

    RETURN @Balance;
END;
GO
