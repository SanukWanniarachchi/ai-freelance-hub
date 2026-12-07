-- Read-only checks plus isolated rollback tests. Run only in your local test DB.
SET NOCOUNT ON;

-- Balance should equal agreed amount less confirmed payments. Missing IDs return NULL.
SELECT a.AssignmentId, a.AgreedAmount,
       COALESCE(SUM(CASE WHEN p.Status = N'Confirmed' THEN p.Amount END), 0) AS ConfirmedTotal,
       dbo.fn_GetOutstandingBalance(a.AssignmentId) AS FunctionBalance
FROM dbo.Assignments AS a
LEFT JOIN dbo.Payments AS p ON p.AssignmentId = a.AssignmentId
GROUP BY a.AssignmentId, a.AgreedAmount
ORDER BY a.AssignmentId;
IF EXISTS
(
    SELECT 1
    FROM dbo.Assignments AS a
    LEFT JOIN dbo.Payments AS p ON p.AssignmentId = a.AssignmentId
    GROUP BY a.AssignmentId, a.AgreedAmount
    HAVING dbo.fn_GetOutstandingBalance(a.AssignmentId)
        <> a.AgreedAmount - COALESCE(SUM(CASE WHEN p.Status = N'Confirmed' THEN p.Amount END), CONVERT(DECIMAL(12,2), 0))
)
    THROW 54027, 'Outstanding balance function does not match the confirmed-payment calculation.', 1;
IF dbo.fn_GetOutstandingBalance(-2147483648) IS NOT NULL
    THROW 54020, 'Expected NULL for an unknown AssignmentId.', 1;

-- Spot status coverage, unpaid assignments, and payment history.
SELECT Status, COUNT(*) AS PaymentCount FROM dbo.Payments GROUP BY Status;
SELECT a.AssignmentId, a.AgreedAmount
FROM dbo.Assignments AS a
WHERE NOT EXISTS (SELECT 1 FROM dbo.Payments AS p WHERE p.AssignmentId = a.AssignmentId);

-- Valid partial payment and exact full payment should succeed; rollback keeps the
-- verification database unchanged. Missing matching assignments are reported as skips.
DECLARE @ValidAssignmentId INT, @Balance DECIMAL(12,2);
SELECT TOP (1) @ValidAssignmentId = a.AssignmentId,
       @Balance = dbo.fn_GetOutstandingBalance(a.AssignmentId)
FROM dbo.Assignments AS a
WHERE dbo.fn_GetOutstandingBalance(a.AssignmentId) >= 0.02
ORDER BY a.AssignmentId;
IF @ValidAssignmentId IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    INSERT dbo.Payments (AssignmentId, Amount, Status)
    VALUES (@ValidAssignmentId, 0.01, N'Confirmed');
    ROLLBACK TRANSACTION;
    PRINT 'PASS: valid partial confirmed payment accepted (rolled back).';
END
ELSE PRINT 'SKIP: no assignment has at least LKR 0.02 outstanding.';

DECLARE @UnpaidAssignmentId INT, @FullAmount DECIMAL(12,2);
SELECT TOP (1) @UnpaidAssignmentId = a.AssignmentId,
       @FullAmount = a.AgreedAmount
FROM dbo.Assignments AS a
WHERE NOT EXISTS
(
    SELECT 1 FROM dbo.Payments AS p
    WHERE p.AssignmentId = a.AssignmentId AND p.Status = N'Confirmed'
)
ORDER BY a.AssignmentId;
IF @UnpaidAssignmentId IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    INSERT dbo.Payments (AssignmentId, Amount, Status)
    VALUES (@UnpaidAssignmentId, @FullAmount, N'Confirmed');
    ROLLBACK TRANSACTION;
    PRINT 'PASS: exact full confirmed payment accepted (rolled back).';
END
ELSE PRINT 'SKIP: no assignment without confirmed payments is available.';

-- Overpayment insert must be rejected (54001) and leave no row behind.
DECLARE @AssignmentId INT, @OverAmount DECIMAL(12,2), @Before INT;
SELECT TOP (1) @AssignmentId = AssignmentId, @OverAmount = AgreedAmount + 0.01
FROM dbo.Assignments ORDER BY AssignmentId;
SELECT @Before = COUNT(*) FROM dbo.Payments;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.Payments (AssignmentId, Amount, Status) VALUES (@AssignmentId, @OverAmount, N'Confirmed');
    ROLLBACK TRANSACTION;
    THROW 54021, 'Overpayment insert was not rejected.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() NOT IN (54001, 54021) THROW;
    IF ERROR_NUMBER() = 54021 THROW;
END CATCH;
IF (SELECT COUNT(*) FROM dbo.Payments) <> @Before
    THROW 54022, 'Rejected overpayment left a row behind.', 1;

-- Editing an existing confirmed amount beyond the assignment total must be rejected.
DECLARE @ConfirmedPaymentId INT;
SELECT TOP (1) @ConfirmedPaymentId = p.PaymentId, @AssignmentId = p.AssignmentId,
       @OverAmount = a.AgreedAmount + 0.01
FROM dbo.Payments AS p INNER JOIN dbo.Assignments AS a ON a.AssignmentId = p.AssignmentId
WHERE p.Status = N'Confirmed' ORDER BY p.PaymentId;
IF @ConfirmedPaymentId IS NOT NULL
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Payments SET Amount = @OverAmount
        WHERE PaymentId = @ConfirmedPaymentId;
        ROLLBACK TRANSACTION;
        THROW 54023, 'Confirmed amount edit was not rejected.', 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() = 54023 THROW;
        IF ERROR_NUMBER() <> 54001 THROW;
    END CATCH;
    PRINT 'PASS: confirmed payment amount edit that overpays was rejected.';
END
ELSE PRINT 'SKIP: no confirmed payment row is available for edit test.';

-- A status-only change to Confirmed must be rejected when its amount exceeds the balance.
DECLARE @PendingPaymentId INT;
SELECT TOP (1) @PendingPaymentId = p.PaymentId, @AssignmentId = p.AssignmentId
FROM dbo.Payments AS p
WHERE p.Status = N'Pending'
  AND dbo.fn_GetOutstandingBalance(p.AssignmentId) < p.Amount
ORDER BY p.PaymentId;
IF @PendingPaymentId IS NOT NULL
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Payments SET Status = N'Confirmed' WHERE PaymentId = @PendingPaymentId;
        ROLLBACK TRANSACTION;
        THROW 54026, 'Status-only overpayment change was not rejected.', 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() = 54026 THROW;
        IF ERROR_NUMBER() <> 54001 THROW;
    END CATCH;
    PRINT 'PASS: status-only overpayment change was rejected.';
END
ELSE PRINT 'SKIP: no pending row would overpay if confirmed.';

-- Other constraint smoke checks. Each rejected statement runs in its own transaction.
DECLARE @ConstraintTests TABLE (TestName NVARCHAR(40), Amount DECIMAL(12,2), Status NVARCHAR(20), AssignmentId INT, ExpectedError INT);
INSERT @ConstraintTests VALUES
 (N'Invalid assignment', 1.00, N'Pending', -2147483648, 547),
 (N'Negative amount', -1.00, N'Pending', @AssignmentId, 547),
 (N'Zero amount', 0.00, N'Pending', @AssignmentId, 547),
 (N'Invalid status', 1.00, N'Unknown', @AssignmentId, 547);
DECLARE @TestName NVARCHAR(40), @TestAmount DECIMAL(12,2), @TestStatus NVARCHAR(20), @TestAssignmentId INT, @ExpectedError INT;
DECLARE constraint_tests CURSOR LOCAL FAST_FORWARD FOR
    SELECT TestName, Amount, Status, AssignmentId, ExpectedError FROM @ConstraintTests;
OPEN constraint_tests;
FETCH NEXT FROM constraint_tests INTO @TestName, @TestAmount, @TestStatus, @TestAssignmentId, @ExpectedError;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.Payments (AssignmentId, Amount, Status)
        VALUES (@TestAssignmentId, @TestAmount, @TestStatus);
        ROLLBACK TRANSACTION;
        THROW 54024, 'Invalid payment input was not rejected.', 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() = 54024 THROW;
        IF ERROR_NUMBER() <> @ExpectedError THROW;
    END CATCH;
    FETCH NEXT FROM constraint_tests INTO @TestName, @TestAmount, @TestStatus, @TestAssignmentId, @ExpectedError;
END;
CLOSE constraint_tests;
DEALLOCATE constraint_tests;

-- Two-row overpayment for one assignment must reject and roll back both rows.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.Payments (AssignmentId, Amount, Status)
    SELECT @AssignmentId, a.AgreedAmount, N'Confirmed'
    FROM dbo.Assignments AS a WHERE a.AssignmentId = @AssignmentId
    UNION ALL
    SELECT @AssignmentId, a.AgreedAmount, N'Confirmed'
    FROM dbo.Assignments AS a WHERE a.AssignmentId = @AssignmentId;
    ROLLBACK TRANSACTION;
    THROW 54025, 'Multi-row overpayment was not rejected.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() = 54025 THROW;
    IF ERROR_NUMBER() <> 54001 THROW;
END CATCH;
PRINT 'PASS: multi-row overpayment rejected and rolled back.';

-- Multi-row UPDATE must also reject an aggregate overpayment.
DECLARE @MultiAssignmentId INT;
SELECT TOP (1) @MultiAssignmentId = p.AssignmentId
FROM dbo.Payments AS p
GROUP BY p.AssignmentId
HAVING COUNT(*) >= 2
ORDER BY p.AssignmentId;
IF @MultiAssignmentId IS NOT NULL
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE p SET Status = N'Confirmed', Amount = a.AgreedAmount
        FROM dbo.Payments AS p
        INNER JOIN dbo.Assignments AS a ON a.AssignmentId = p.AssignmentId
        WHERE p.AssignmentId = @MultiAssignmentId;
        ROLLBACK TRANSACTION;
        THROW 54028, 'Multi-row overpayment update was not rejected.', 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() = 54028 THROW;
        IF ERROR_NUMBER() <> 54001 THROW;
    END CATCH;
    PRINT 'PASS: multi-row overpayment update rejected and rolled back.';
END
ELSE PRINT 'SKIP: no assignment has multiple payment rows for multi-row update test.';

-- Assignment changes must not lower AgreedAmount below existing confirmed rows.
DECLARE @PaidAssignmentId INT, @ConfirmedAmount DECIMAL(12,2);
SELECT TOP (1) @PaidAssignmentId = a.AssignmentId, @ConfirmedAmount = SUM(p.Amount)
FROM dbo.Assignments AS a
INNER JOIN dbo.Payments AS p ON p.AssignmentId = a.AssignmentId
WHERE p.Status = N'Confirmed'
GROUP BY a.AssignmentId
ORDER BY a.AssignmentId;
IF @PaidAssignmentId IS NOT NULL
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Assignments SET AgreedAmount = @ConfirmedAmount - 0.01
        WHERE AssignmentId = @PaidAssignmentId;
        ROLLBACK TRANSACTION;
        THROW 54029, 'Assignment amount was reduced below its confirmed payments.', 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() = 54029 THROW;
        IF ERROR_NUMBER() <> 54002 THROW;
    END CATCH;
    PRINT 'PASS: assignment amount edit below confirmed payments rejected.';
END
ELSE PRINT 'SKIP: no confirmed assignment is available for amount-edit test.';

-- Multi-row and concurrent tests: use the SSMS instructions in docs/vidumini-handoff.md.
GO
