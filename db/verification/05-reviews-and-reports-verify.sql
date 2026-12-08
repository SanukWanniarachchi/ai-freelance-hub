
SELECT ReviewId, AssignmentId, ReviewDirection, Rating, Comment, CreatedAt
FROM dbo.Reviews
ORDER BY ReviewId;


SELECT
    f.FreelancerId,
    dbo.fn_GetFreelancerAverageRating(f.FreelancerId) AS AverageRating,
    COALESCE(
        CAST(dbo.fn_GetFreelancerAverageRating(f.FreelancerId) AS NVARCHAR(20)),
        N'No ratings yet'
    ) AS RatingDisplay
FROM dbo.Freelancers AS f
ORDER BY f.FreelancerId;


SELECT
    PaymentYear,
    PaymentMonth,
    MonthLabel,
    ConfirmedPaymentCount,
    TotalConfirmedAmount
FROM dbo.vw_MonthlyConfirmedPayments
ORDER BY PaymentYear, PaymentMonth;


BEGIN TRAN;
    DELETE FROM dbo.Reviews
    WHERE AssignmentId = 5 AND ReviewDirection = N'ClientToFreelancer';

    BEGIN TRY
        INSERT INTO dbo.Reviews (AssignmentId, ReviewDirection, Rating, Comment)
        VALUES (5, N'ClientToFreelancer', 6, N'Invalid rating test');
        PRINT N'UNEXPECTED: Rating 6 succeeded';
    END TRY
    BEGIN CATCH
        PRINT N'PASS (Rejected Rating 6): ' + ERROR_MESSAGE();
    END CATCH;
ROLLBACK TRAN;


BEGIN TRY
    INSERT INTO dbo.Reviews (AssignmentId, ReviewDirection, Rating, Comment)
    VALUES (1, N'ClientToFreelancer', 4, N'Duplicate direction test');
    PRINT N'UNEXPECTED: Duplicate direction succeeded';
END TRY
BEGIN CATCH
    PRINT N'PASS (Rejected Duplicate Direction): ' + ERROR_MESSAGE();
END CATCH;


BEGIN TRY
    INSERT INTO dbo.Reviews (AssignmentId, ReviewDirection, Rating, Comment)
    VALUES (999999, N'ClientToFreelancer', 5, N'Invalid assignment FK test');
    PRINT N'UNEXPECTED: Invalid FK succeeded';
END TRY
BEGIN CATCH
    PRINT N'PASS (Rejected Invalid AssignmentId): ' + ERROR_MESSAGE();
END CATCH;
