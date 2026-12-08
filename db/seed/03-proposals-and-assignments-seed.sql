-- Sample data for Proposals and Assignments.
-- It uses the Open projects and freelancers that already exist, so no ids are typed by hand.
-- It does nothing if Proposals already has data.
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- do not seed twice
IF EXISTS (SELECT 1 FROM dbo.Proposals)
BEGIN
    PRINT N'Seed 03 skipped: dbo.Proposals already contains data.';
    RETURN;
END;

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @Msg NVARCHAR(400);

    -- take the first 12 Open projects
    SELECT TOP (12)
           CAST(ROW_NUMBER() OVER (ORDER BY ProjectId) AS INT) AS Rn,
           ProjectId,
           ClientId,
           Budget
    INTO   #P
    FROM   dbo.Projects
    WHERE  Status = N'Open'
    ORDER BY ProjectId;

    -- take the first 10 freelancers
    SELECT TOP (10)
           CAST(ROW_NUMBER() OVER (ORDER BY FreelancerId) AS INT) AS Rn,
           FreelancerId
    INTO   #F
    FROM   dbo.Freelancers
    ORDER BY FreelancerId;

    DECLARE @ProjectRows    INT = (SELECT COUNT(*) FROM #P);
    DECLARE @FreelancerRows INT = (SELECT COUNT(*) FROM #F);

    -- stop with a clear message if there is not enough data
    IF @ProjectRows < 12
    BEGIN
        SET @Msg = N'Seed 03 needs at least 12 Open projects (seed 02). Found '
                 + CAST(@ProjectRows AS NVARCHAR(10)) + N'.';
        THROW 53900, @Msg, 1;
    END;

    IF @FreelancerRows < 3
    BEGIN
        SET @Msg = N'Seed 03 needs at least 3 freelancers (seed 01). Found '
                 + CAST(@FreelancerRows AS NVARCHAR(10)) + N'. (10 recommended.)';
        THROW 53901, @Msg, 1;
    END;

    -- plan the proposals: 2 for each project and a 3rd one for the last 2 projects
    SELECT
        p.Rn,
        s.Slot,
        p.ProjectId,
        f.FreelancerId,

        CAST(ROUND(p.Budget * CASE s.Slot WHEN 1 THEN 0.94
                                          WHEN 2 THEN 0.90
                                          ELSE        0.97 END / 500.0, 0) * 500
             AS DECIMAL(12,2))                                         AS BidAmount,
        CAST(7 + ((p.Rn * 3 + s.Slot * 5) % 24) AS INT)                AS DeliveryDays,
        CAST(CHOOSE((p.Rn + s.Slot) % 6 + 1,
            N'I have built similar AI solutions before and can deliver a documented, tested implementation with weekly progress updates.',
            N'My approach is a short discovery phase, agreed accuracy targets, and then small iterative releases you can review.',
            N'I will deliver a clean, well-commented solution with setup instructions, a working demo and one week of post-delivery support.',
            N'I have hands-on experience with the required skills and will share an early working prototype so you can give feedback.',
            N'I will cover data preparation, model development and evaluation, and hand over reproducible notebooks plus a short report.',
            N'I can start immediately, communicate daily, and finish with a walkthrough session so your team can maintain the solution.')
             AS NVARCHAR(2000))                                        AS CoverLetter,
        DATEADD(DAY, -(120 - p.Rn * 8 - (s.Slot - 1)), SYSUTCDATETIME()) AS SubmittedAt,

        CASE WHEN p.Rn <= 10
              AND ((p.Rn % 2 = 1 AND s.Slot = 1) OR (p.Rn % 2 = 0 AND s.Slot = 2))
             THEN 1 ELSE 0 END                                         AS WillAccept
    INTO #Plan
    FROM #P AS p
    CROSS JOIN (VALUES (1), (2), (3)) AS s(Slot)
    JOIN #F AS f
         ON f.Rn = ((p.Rn - 1 + s.Slot - 1) % @FreelancerRows) + 1
    WHERE s.Slot <= 2 OR p.Rn >= 11;

    IF EXISTS (SELECT 1 FROM #Plan WHERE BidAmount <= 0)
    BEGIN
        THROW 53902, N'Seed 03: a calculated bid is zero - check that Projects.Budget holds realistic LKR values.', 1;
    END;

    -- add all the planned proposals
    INSERT INTO dbo.Proposals (ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter, SubmittedAt)
    SELECT ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter, SubmittedAt
    FROM   #Plan
    ORDER BY Rn, Slot;

    DECLARE @Rn           INT = 1,
            @ProposalId   INT,
            @ClientId     INT,
            @AssignmentId INT;

    -- hire a freelancer for projects 1 to 10 using the real accept procedure
    WHILE @Rn <= 10
    BEGIN
        SELECT @ClientId = ClientId FROM #P WHERE Rn = @Rn;

        SELECT @ProposalId = pr.ProposalId
        FROM   #Plan AS pl
        JOIN   dbo.Proposals AS pr
               ON pr.ProjectId = pl.ProjectId AND pr.FreelancerId = pl.FreelancerId
        WHERE  pl.Rn = @Rn AND pl.WillAccept = 1;

        EXEC dbo.usp_AcceptProposal
             @ProposalId   = @ProposalId,
             @ClientId     = @ClientId,
             @AssignmentId = @AssignmentId OUTPUT;

        SET @Rn += 1;
    END;

    -- move the assignment dates back so the data looks realistic
    UPDATE a
    SET    a.AssignedAt = DATEADD(DAY, 3, pr.SubmittedAt)
    FROM   dbo.Assignments AS a
    JOIN   dbo.Proposals   AS pr ON pr.ProposalId = a.ProposalId
    WHERE  a.ProjectId IN (SELECT ProjectId FROM #P);

    -- projects 1 to 5 become Completed, the others stay In Progress
    UPDATE dbo.Projects
    SET    Status = N'Completed'
    WHERE  ProjectId IN (SELECT ProjectId FROM #P WHERE Rn <= 5);

    -- everything worked, save it
    COMMIT TRANSACTION;

    DROP TABLE #Plan;
    DROP TABLE #F;
    DROP TABLE #P;

    -- show a quick summary of what was created
    SELECT N'Proposals'   AS TableName, COUNT(*) AS Rows_ FROM dbo.Proposals
    UNION ALL
    SELECT N'Assignments' AS TableName, COUNT(*) AS Rows_ FROM dbo.Assignments;

    SELECT Status AS ProposalStatus, COUNT(*) AS Proposals
    FROM   dbo.Proposals
    GROUP BY Status
    ORDER BY Status;

    PRINT N'Seed 03 complete.';
END TRY
-- on any error undo everything and remove the temp tables
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    IF OBJECT_ID(N'tempdb..#Plan') IS NOT NULL DROP TABLE #Plan;
    IF OBJECT_ID(N'tempdb..#F')    IS NOT NULL DROP TABLE #F;
    IF OBJECT_ID(N'tempdb..#P')    IS NOT NULL DROP TABLE #P;

    THROW;
END CATCH;
GO
