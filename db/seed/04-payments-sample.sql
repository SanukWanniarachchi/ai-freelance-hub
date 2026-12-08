-- Synthetic sample data. Run once, after schema and objects, in a local test DB.
-- Uses six real Assignments: five receive two payment records each and one is
-- intentionally left unpaid. No assignment or account fixtures are fabricated.
SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF EXISTS (SELECT 1 FROM dbo.Payments)
    THROW 54010, 'Payments is not empty; do not append this sample set twice.', 1;

DECLARE @A TABLE (RowNo INT PRIMARY KEY, AssignmentId INT, AgreedAmount DECIMAL(12,2));
INSERT @A (RowNo, AssignmentId, AgreedAmount)
SELECT TOP (6) ROW_NUMBER() OVER (ORDER BY a.AssignmentId), a.AssignmentId, a.AgreedAmount
FROM dbo.Assignments AS a
WHERE a.AgreedAmount >= 1.00
ORDER BY a.AssignmentId;

IF (SELECT COUNT(*) FROM @A) < 6
    THROW 54011, 'Need six real assignments to seed five paid examples and one unpaid example.', 1;

INSERT dbo.Payments (AssignmentId, Amount, Status, PaidAt)
SELECT a.AssignmentId, v.Amount, v.PaymentStatus, SYSUTCDATETIME()
FROM @A AS a
CROSS APPLY
(
    VALUES
      (1, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.50, 2)), N'Confirmed'),
      (2, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount - ROUND(a.AgreedAmount * 0.50, 2), 2)), N'Confirmed')
) AS v(Part, Amount, PaymentStatus)
WHERE a.RowNo = 1
UNION ALL
SELECT a.AssignmentId, v.Amount, v.PaymentStatus, SYSUTCDATETIME()
FROM @A AS a
CROSS APPLY
(
    VALUES
      (1, a.AgreedAmount, N'Confirmed'),
      (2, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.10, 2)), N'Pending')
) AS v(Part, Amount, PaymentStatus)
WHERE a.RowNo = 2
UNION ALL
SELECT a.AssignmentId, v.Amount, v.PaymentStatus, SYSUTCDATETIME()
FROM @A AS a
CROSS APPLY
(
    VALUES
      (1, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.50, 2)), N'Confirmed'),
      (2, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.10, 2)), N'Failed')
) AS v(Part, Amount, PaymentStatus)
WHERE a.RowNo = 3
UNION ALL
SELECT a.AssignmentId, v.Amount, v.PaymentStatus, SYSUTCDATETIME()
FROM @A AS a
CROSS APPLY
(
    VALUES
      (1, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.10, 2)), N'Pending'),
      (2, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.10, 2)), N'Failed')
) AS v(Part, Amount, PaymentStatus)
WHERE a.RowNo = 4
UNION ALL
SELECT a.AssignmentId, v.Amount, v.PaymentStatus, SYSUTCDATETIME()
FROM @A AS a
CROSS APPLY
(
    VALUES
      (1, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.10, 2)), N'Pending'),
      (2, CONVERT(DECIMAL(12,2), ROUND(a.AgreedAmount * 0.20, 2)), N'Pending')
) AS v(Part, Amount, PaymentStatus)
WHERE a.RowNo = 5;

COMMIT TRANSACTION;
GO
