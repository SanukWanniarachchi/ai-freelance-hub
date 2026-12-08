-- Tests for the Proposals and Assignments work.
-- Every test runs inside a transaction and is rolled back, so the data is not changed.
-- At the end the result grid should show 25 tests and 25 passed.
SET NOCOUNT ON;
GO

IF OBJECT_ID(N'tempdb..#Results') IS NOT NULL DROP TABLE #Results;
-- temp table that keeps the result of every test
CREATE TABLE #Results
(
    TestNo         INT           NOT NULL,
    TestName       NVARCHAR(150) NOT NULL,
    ExpectedResult NVARCHAR(200) NOT NULL,
    ActualResult   NVARCHAR(700) NULL,
    Outcome        CHAR(4)       NOT NULL
);
GO

DECLARE @ProjectId INT, @ProposalId INT, @ClientId INT, @Bid DECIMAL(12,2),
        @AssignmentId INT, @ProjStatus NVARCHAR(30), @Agreed DECIMAL(12,2),
        @PropStatus NVARCHAR(20), @OthersRejected INT, @OthersPending INT,
        @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = pr.ProjectId
FROM   dbo.Proposals pr
JOIN   dbo.Projects  p ON p.ProjectId = pr.ProjectId
WHERE  p.Status = N'Open' AND pr.Status = N'Pending'
GROUP BY pr.ProjectId
HAVING COUNT(*) >= 2
ORDER BY pr.ProjectId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project with 2+ Pending proposals (run the seeds).', 1;

    SELECT TOP (1) @ProposalId = ProposalId, @Bid = BidAmount
    FROM dbo.Proposals WHERE ProjectId = @ProjectId AND Status = N'Pending' ORDER BY ProposalId;
    SELECT @ClientId = ClientId FROM dbo.Projects WHERE ProjectId = @ProjectId;

    BEGIN TRANSACTION;

    EXEC dbo.usp_AcceptProposal @ProposalId = @ProposalId, @ClientId = @ClientId,
                                @AssignmentId = @AssignmentId OUTPUT;

    SELECT @ProjStatus = Status FROM dbo.Projects WHERE ProjectId = @ProjectId;
    SELECT @Agreed = AgreedAmount FROM dbo.Assignments WHERE AssignmentId = @AssignmentId;
    SELECT @PropStatus = Status FROM dbo.Proposals WHERE ProposalId = @ProposalId;
    SELECT @OthersRejected = COUNT(*) FROM dbo.Proposals
      WHERE ProjectId = @ProjectId AND ProposalId <> @ProposalId AND Status = N'Rejected';
    SELECT @OthersPending = COUNT(*) FROM dbo.Proposals
      WHERE ProjectId = @ProjectId AND ProposalId <> @ProposalId AND Status = N'Pending';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 1: Accept proposal - happy path
INSERT #Results
SELECT 1, N'Accept proposal - happy path',
       N'Assignment created; AgreedAmount = bid; project In Progress; proposal Accepted; others Rejected',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE N'project=' + ISNULL(@ProjStatus, N'?') + N'; proposal=' + ISNULL(@PropStatus, N'?')
               + N'; agreed=' + ISNULL(CAST(@Agreed AS NVARCHAR(30)), N'?')
               + N'; bid=' + ISNULL(CAST(@Bid AS NVARCHAR(30)), N'?')
               + N'; othersRejected=' + ISNULL(CAST(@OthersRejected AS NVARCHAR(10)), N'?')
               + N'; othersPending=' + ISNULL(CAST(@OthersPending AS NVARCHAR(10)), N'?') END,
       CASE WHEN @Err IS NULL AND @AssignmentId IS NOT NULL AND @ProjStatus = N'In Progress'
                 AND @PropStatus = N'Accepted' AND @Agreed = @Bid
                 AND @OthersRejected >= 1 AND @OthersPending = 0
            THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @ProposalId INT, @ClientId INT, @A1 INT, @A2 INT,
        @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = pr.ProjectId
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
GROUP BY pr.ProjectId HAVING COUNT(*) >= 2 ORDER BY pr.ProjectId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project with 2+ Pending proposals.', 1;

    SELECT TOP (1) @ProposalId = ProposalId FROM dbo.Proposals
      WHERE ProjectId = @ProjectId AND Status = N'Pending' ORDER BY ProposalId;
    SELECT @ClientId = ClientId FROM dbo.Projects WHERE ProjectId = @ProjectId;

    BEGIN TRANSACTION;
    EXEC dbo.usp_AcceptProposal @ProposalId, @ClientId, @A1 OUTPUT;
    BEGIN TRY
        EXEC dbo.usp_AcceptProposal @ProposalId, @ClientId, @A2 OUTPUT;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 2: Repeated acceptance of the same proposal
INSERT #Results
SELECT 2, N'Repeated acceptance of the same proposal', N'Error 53003 on the second attempt',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @A1 IS NOT NULL AND @A2 IS NULL AND @Got = 53003 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @P1 INT, @P2 INT, @ClientId INT, @A1 INT, @A2 INT,
        @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = pr.ProjectId
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
GROUP BY pr.ProjectId HAVING COUNT(*) >= 2 ORDER BY pr.ProjectId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project with 2+ Pending proposals.', 1;

    SELECT @P1 = MIN(ProposalId), @P2 = MAX(ProposalId)
    FROM dbo.Proposals WHERE ProjectId = @ProjectId AND Status = N'Pending';
    SELECT @ClientId = ClientId FROM dbo.Projects WHERE ProjectId = @ProjectId;

    BEGIN TRANSACTION;
    EXEC dbo.usp_AcceptProposal @P1, @ClientId, @A1 OUTPUT;
    BEGIN TRY
        EXEC dbo.usp_AcceptProposal @P2, @ClientId, @A2 OUTPUT;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 3: Second proposal for an already-hired project
INSERT #Results
SELECT 3, N'Second proposal for an already-hired project', N'Error 53003 - only one assignment per project',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @A1 IS NOT NULL AND @A2 IS NULL AND @Got = 53003 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @ProposalId INT, @ClientId INT, @OtherClient INT, @A INT,
        @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = pr.ProjectId
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
GROUP BY pr.ProjectId ORDER BY pr.ProjectId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project with a Pending proposal.', 1;

    SELECT TOP (1) @ProposalId = ProposalId FROM dbo.Proposals
      WHERE ProjectId = @ProjectId AND Status = N'Pending' ORDER BY ProposalId;
    SELECT @ClientId = ClientId FROM dbo.Projects WHERE ProjectId = @ProjectId;
    SELECT TOP (1) @OtherClient = ClientId FROM dbo.Clients WHERE ClientId <> @ClientId ORDER BY ClientId;

    IF @OtherClient IS NULL
        THROW 59000, N'Fixture missing: need at least 2 clients.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        EXEC dbo.usp_AcceptProposal @ProposalId, @OtherClient, @A OUTPUT;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 4: Accept by a client who does not own the project
INSERT #Results
SELECT 4, N'Accept by a client who does not own the project', N'Error 53002 (ownership check)',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @A IS NULL AND @Got = 53002 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ClientId INT, @A INT, @Got INT = 0, @Err NVARCHAR(500);
SELECT TOP (1) @ClientId = ClientId FROM dbo.Clients ORDER BY ClientId;

BEGIN TRY
    BEGIN TRANSACTION;
    BEGIN TRY
        EXEC dbo.usp_AcceptProposal -1, @ClientId, @A OUTPUT;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 5: Accept a proposal that does not exist
INSERT #Results
SELECT 5, N'Accept a proposal that does not exist', N'Error 53001',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @Got = 53001 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @P1 INT, @P2 INT, @Bid1 DECIMAL(12,2), @Bid2 DECIMAL(12,2),
        @Got INT = 0, @Msg NVARCHAR(500), @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = pr.ProjectId
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
GROUP BY pr.ProjectId HAVING COUNT(*) >= 2 ORDER BY pr.ProjectId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project with 2+ Pending proposals.', 1;

    SELECT @P1 = MIN(ProposalId), @P2 = MAX(ProposalId)
    FROM dbo.Proposals WHERE ProjectId = @ProjectId AND Status = N'Pending';
    SELECT @Bid1 = BidAmount FROM dbo.Proposals WHERE ProposalId = @P1;
    SELECT @Bid2 = BidAmount FROM dbo.Proposals WHERE ProposalId = @P2;

    BEGIN TRANSACTION;

    UPDATE dbo.Proposals SET Status = N'Accepted' WHERE ProposalId IN (@P1, @P2);
    INSERT INTO dbo.Assignments (ProjectId, ProposalId, AgreedAmount)
    VALUES (@ProjectId, @P1, @Bid1);
    BEGIN TRY
        INSERT INTO dbo.Assignments (ProjectId, ProposalId, AgreedAmount)
        VALUES (@ProjectId, @P2, @Bid2);
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
        SET @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 6: Duplicate assignment for one project (direct INSERT)
INSERT #Results
SELECT 6, N'Duplicate assignment for one project (direct INSERT)', N'Error 2627 on UQ_Assignments_ProjectId',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) + N': ' + ISNULL(LEFT(@Msg, 150), N'') END,
       CASE WHEN @Err IS NULL AND @Got = 2627 AND @Msg LIKE N'%UQ_Assignments_ProjectId%' THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProposalA INT, @BidA DECIMAL(12,2), @ProjectA INT, @ProjectB INT,
        @Got INT = 0, @Msg NVARCHAR(500), @Err NVARCHAR(500);

SELECT TOP (1) @ProposalA = pr.ProposalId, @BidA = pr.BidAmount
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
ORDER BY pr.ProjectId, pr.ProposalId;
SELECT @ProjectA = ProjectId FROM dbo.Proposals WHERE ProposalId = @ProposalA;
SELECT TOP (1) @ProjectB = ProjectId FROM dbo.Projects
WHERE Status = N'Open' AND ProjectId <> @ProjectA ORDER BY ProjectId;

BEGIN TRY
    IF @ProposalA IS NULL OR @ProjectB IS NULL
        THROW 59000, N'Fixture missing: need two Open projects, one with a Pending proposal.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.Assignments (ProjectId, ProposalId, AgreedAmount)
        VALUES (@ProjectB, @ProposalA, @BidA);
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
        SET @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 7: Assignment with proposal from another project
INSERT #Results
SELECT 7, N'Assignment with proposal from another project', N'Error 547 on FK_Assignments_Proposals',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) + N': ' + ISNULL(LEFT(@Msg, 150), N'') END,
       CASE WHEN @Err IS NULL AND @Got = 547 AND @Msg LIKE N'%FK_Assignments_Proposals%' THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @ProposalId INT, @Bid DECIMAL(12,2),
        @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProposalId = pr.ProposalId, @ProjectId = pr.ProjectId, @Bid = pr.BidAmount
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
ORDER BY pr.ProjectId, pr.ProposalId;

BEGIN TRY
    IF @ProposalId IS NULL
        THROW 59000, N'Fixture missing: need an Open project with a Pending proposal.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.Assignments (ProjectId, ProposalId, AgreedAmount)
        VALUES (@ProjectId, @ProposalId, @Bid);
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 8: Trigger: assignment for a non-Accepted proposal
INSERT #Results
SELECT 8, N'Trigger: assignment for a non-Accepted proposal', N'Error 53011 from the trigger',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @Got = 53011 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @ProposalId INT, @Bid DECIMAL(12,2),
        @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProposalId = pr.ProposalId, @ProjectId = pr.ProjectId, @Bid = pr.BidAmount
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
ORDER BY pr.ProjectId, pr.ProposalId;

BEGIN TRY
    IF @ProposalId IS NULL
        THROW 59000, N'Fixture missing: need an Open project with a Pending proposal.', 1;

    BEGIN TRANSACTION;
    UPDATE dbo.Proposals SET Status = N'Accepted' WHERE ProposalId = @ProposalId;
    UPDATE dbo.Projects  SET Status = N'Completed' WHERE ProjectId  = @ProjectId;
    BEGIN TRY
        INSERT INTO dbo.Assignments (ProjectId, ProposalId, AgreedAmount)
        VALUES (@ProjectId, @ProposalId, @Bid);
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 9: Trigger: assignment for a project that is not Open
INSERT #Results
SELECT 9, N'Trigger: assignment for a project that is not Open', N'Error 53010 from the trigger',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @Got = 53010 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @PA INT, @PB INT, @ProjA INT, @ProjB INT, @Moved INT, @Rows INT,
        @Err NVARCHAR(500);

SELECT TOP (1) @PA = pr.ProposalId, @ProjA = pr.ProjectId
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending'
ORDER BY pr.ProjectId, pr.ProposalId;

SELECT TOP (1) @PB = pr.ProposalId, @ProjB = pr.ProjectId
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' AND pr.Status = N'Pending' AND pr.ProjectId <> @ProjA
ORDER BY pr.ProjectId DESC, pr.ProposalId;

BEGIN TRY
    IF @PA IS NULL OR @PB IS NULL
        THROW 59000, N'Fixture missing: need two Open projects, each with a Pending proposal.', 1;

    BEGIN TRANSACTION;

    UPDATE dbo.Proposals SET Status = N'Accepted' WHERE ProposalId IN (@PA, @PB);

    INSERT INTO dbo.Assignments (ProjectId, ProposalId, AgreedAmount)
    SELECT ProjectId, ProposalId, BidAmount
    FROM   dbo.Proposals
    WHERE  ProposalId IN (@PA, @PB);
    SET @Rows = @@ROWCOUNT;

    SELECT @Moved = COUNT(*) FROM dbo.Projects
    WHERE ProjectId IN (@ProjA, @ProjB) AND Status = N'In Progress';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 10: Trigger: multi-row INSERT of assignments
INSERT #Results
SELECT 10, N'Trigger: multi-row INSERT of assignments', N'2 assignments inserted; 2 projects In Progress',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE CAST(@Rows AS NVARCHAR(10)) + N' inserted; ' + CAST(@Moved AS NVARCHAR(10)) + N' projects In Progress' END,
       CASE WHEN @Err IS NULL AND @Rows = 2 AND @Moved = 2 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @Got INT = 0, @Msg NVARCHAR(500), @Err NVARCHAR(500), @Exists INT;
SELECT @Exists = COUNT(*) FROM dbo.Proposals;

BEGIN TRY
    IF @Exists = 0
        THROW 59000, N'Fixture missing: dbo.Proposals is empty (run seed 03).', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.Proposals (ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter)
        SELECT TOP (1) ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter
        FROM dbo.Proposals ORDER BY ProposalId;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
        SET @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 11: Duplicate proposal (same freelancer + project)
INSERT #Results
SELECT 11, N'Duplicate proposal (same freelancer + project)', N'Error 2627 on UQ_Proposals_ProjectId_FreelancerId',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) + N': ' + ISNULL(LEFT(@Msg, 150), N'') END,
       CASE WHEN @Err IS NULL AND @Got = 2627 AND @Msg LIKE N'%UQ_Proposals_ProjectId_FreelancerId%' THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @FreelancerId INT, @Got INT = 0, @Msg NVARCHAR(500), @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = p.ProjectId, @FreelancerId = f.FreelancerId
FROM dbo.Projects p CROSS JOIN dbo.Freelancers f
WHERE p.Status = N'Open'
  AND NOT EXISTS (SELECT 1 FROM dbo.Proposals x WHERE x.ProjectId = p.ProjectId AND x.FreelancerId = f.FreelancerId)
ORDER BY p.ProjectId, f.FreelancerId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project and a freelancer who has not bid on it.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.Proposals (ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter)
        VALUES (@ProjectId, @FreelancerId, -100, 10, N'Negative bid test');
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
        SET @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 12: Negative bid amount
INSERT #Results
SELECT 12, N'Negative bid amount', N'Error 547 on CK_Proposals_BidAmount',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) + N': ' + ISNULL(LEFT(@Msg, 150), N'') END,
       CASE WHEN @Err IS NULL AND @Got = 547 AND @Msg LIKE N'%CK_Proposals_BidAmount%' THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @FreelancerId INT, @Got INT = 0, @Msg NVARCHAR(500), @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = p.ProjectId, @FreelancerId = f.FreelancerId
FROM dbo.Projects p CROSS JOIN dbo.Freelancers f
WHERE p.Status = N'Open'
  AND NOT EXISTS (SELECT 1 FROM dbo.Proposals x WHERE x.ProjectId = p.ProjectId AND x.FreelancerId = f.FreelancerId)
ORDER BY p.ProjectId, f.FreelancerId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project and a freelancer who has not bid on it.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.Proposals (ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter, Status)
        VALUES (@ProjectId, @FreelancerId, 1000, 10, N'Bad status test', N'Hired');
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
        SET @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 13: Invalid proposal status value
INSERT #Results
SELECT 13, N'Invalid proposal status value', N'Error 547 on CK_Proposals_Status',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) + N': ' + ISNULL(LEFT(@Msg, 150), N'') END,
       CASE WHEN @Err IS NULL AND @Got = 547 AND @Msg LIKE N'%CK_Proposals_Status%' THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @FreelancerId INT, @NewId INT, @Status NVARCHAR(20), @Bid DECIMAL(12,2),
        @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = p.ProjectId, @FreelancerId = f.FreelancerId
FROM dbo.Projects p CROSS JOIN dbo.Freelancers f
WHERE p.Status = N'Open'
  AND NOT EXISTS (SELECT 1 FROM dbo.Proposals x WHERE x.ProjectId = p.ProjectId AND x.FreelancerId = f.FreelancerId)
ORDER BY p.ProjectId, f.FreelancerId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project and a freelancer who has not bid on it.', 1;

    BEGIN TRANSACTION;
    EXEC dbo.usp_SubmitProposal @ProjectId = @ProjectId, @FreelancerId = @FreelancerId,
         @BidAmount = 55000, @DeliveryDays = 14,
         @CoverLetter = N'Verification test proposal', @ProposalId = @NewId OUTPUT;
    SELECT @Status = Status, @Bid = BidAmount FROM dbo.Proposals WHERE ProposalId = @NewId;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 14: usp_SubmitProposal - happy path
INSERT #Results
SELECT 14, N'usp_SubmitProposal - happy path', N'Row created with Status Pending and the submitted bid',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err
            ELSE N'status=' + ISNULL(@Status, N'?') + N'; bid=' + ISNULL(CAST(@Bid AS NVARCHAR(30)), N'?') END,
       CASE WHEN @Err IS NULL AND @NewId IS NOT NULL AND @Status = N'Pending' AND @Bid = 55000 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @FreelancerId INT, @NewId INT, @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = pr.ProjectId, @FreelancerId = pr.FreelancerId
FROM dbo.Proposals pr JOIN dbo.Projects p ON p.ProjectId = pr.ProjectId
WHERE p.Status = N'Open' ORDER BY pr.ProposalId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need an Open project that already has a proposal.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        EXEC dbo.usp_SubmitProposal @ProjectId, @FreelancerId, 50000, 10, N'Duplicate attempt', @NewId OUTPUT;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 15: usp_SubmitProposal - duplicate proposal
INSERT #Results
SELECT 15, N'usp_SubmitProposal - duplicate proposal', N'Error 53033',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @NewId IS NULL AND @Got = 53033 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @FreelancerId INT, @NewId INT, @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = ProjectId FROM dbo.Projects WHERE Status <> N'Open' ORDER BY ProjectId;
SELECT TOP (1) @FreelancerId = FreelancerId FROM dbo.Freelancers ORDER BY FreelancerId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need a project that is not Open (run seed 03).', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        EXEC dbo.usp_SubmitProposal @ProjectId, @FreelancerId, 50000, 10, N'Late proposal', @NewId OUTPUT;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 16: usp_SubmitProposal - project not Open
INSERT #Results
SELECT 16, N'usp_SubmitProposal - project not Open', N'Error 53031',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @NewId IS NULL AND @Got = 53031 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProjectId INT, @FreelancerId INT, @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProjectId = p.ProjectId, @FreelancerId = f.FreelancerId
FROM dbo.Projects p CROSS JOIN dbo.Freelancers f
WHERE p.Status <> N'Open'
  AND NOT EXISTS (SELECT 1 FROM dbo.Proposals x WHERE x.ProjectId = p.ProjectId AND x.FreelancerId = f.FreelancerId)
ORDER BY p.ProjectId, f.FreelancerId;

BEGIN TRY
    IF @ProjectId IS NULL
        THROW 59000, N'Fixture missing: need a non-Open project and a freelancer who has not bid on it.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        INSERT INTO dbo.Proposals (ProjectId, FreelancerId, BidAmount, DeliveryDays, CoverLetter)
        VALUES (@ProjectId, @FreelancerId, 40000, 10, N'Direct insert into a closed project');
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 17: Guard trigger: direct proposal insert into a non-Open project
INSERT #Results
SELECT 17, N'Guard trigger: direct proposal insert into a non-Open project', N'Error 53020',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @Got = 53020 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProposalId INT, @Got INT = 0, @Err NVARCHAR(500);
SELECT TOP (1) @ProposalId = ProposalId FROM dbo.Proposals WHERE Status = N'Accepted' ORDER BY ProposalId;

BEGIN TRY
    IF @ProposalId IS NULL
        THROW 59000, N'Fixture missing: need an Accepted proposal (run seed 03).', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE dbo.Proposals SET BidAmount = BidAmount + 1000 WHERE ProposalId = @ProposalId;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 18: Guard trigger: edit an Accepted proposal
INSERT #Results
SELECT 18, N'Guard trigger: edit an Accepted proposal', N'Error 53023',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @Got = 53023 THEN 'PASS' ELSE 'FAIL' END;
GO

DECLARE @ProposalId INT, @NewProjectId INT, @Got INT = 0, @Err NVARCHAR(500);

SELECT TOP (1) @ProposalId = pr.ProposalId, @NewProjectId = p2.ProjectId
FROM dbo.Proposals pr
JOIN dbo.Projects  p2 ON p2.ProjectId <> pr.ProjectId
WHERE pr.Status = N'Pending'
  AND NOT EXISTS (SELECT 1 FROM dbo.Proposals x
                  WHERE x.ProjectId = p2.ProjectId AND x.FreelancerId = pr.FreelancerId)
ORDER BY pr.ProposalId, p2.ProjectId;

BEGIN TRY
    IF @ProposalId IS NULL
        THROW 59000, N'Fixture missing: need a Pending proposal and another project.', 1;

    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE dbo.Proposals SET ProjectId = @NewProjectId WHERE ProposalId = @ProposalId;
    END TRY
    BEGIN CATCH
        SET @Got = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SET @Err = ERROR_MESSAGE();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END CATCH;

-- Test 19: Guard trigger: move a proposal to another project
INSERT #Results
SELECT 19, N'Guard trigger: move a proposal to another project', N'Error 53022',
       CASE WHEN @Err IS NOT NULL THEN N'ERROR: ' + @Err ELSE N'error ' + CAST(@Got AS NVARCHAR(10)) END,
       CASE WHEN @Err IS NULL AND @Got = 53022 THEN 'PASS' ELSE 'FAIL' END;
GO

-- Test 20: Consistency: assignments whose project is still Open
INSERT #Results
SELECT 20, N'Consistency: assignments whose project is still Open', N'0 rows',
       CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
FROM dbo.Assignments a JOIN dbo.Projects p ON p.ProjectId = a.ProjectId
WHERE p.Status = N'Open';

-- Test 21: Consistency: In Progress / Completed projects without an assignment
INSERT #Results
SELECT 21, N'Consistency: In Progress / Completed projects without an assignment', N'0 rows',
       CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
FROM dbo.Projects p
WHERE p.Status IN (N'In Progress', N'Completed')
  AND NOT EXISTS (SELECT 1 FROM dbo.Assignments a WHERE a.ProjectId = p.ProjectId);

-- Test 22: Consistency: assignments whose proposal is not Accepted
INSERT #Results
SELECT 22, N'Consistency: assignments whose proposal is not Accepted', N'0 rows',
       CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
FROM dbo.Assignments a JOIN dbo.Proposals pr ON pr.ProposalId = a.ProposalId
WHERE pr.Status <> N'Accepted';

-- Test 23: Consistency: AgreedAmount differs from the accepted bid
INSERT #Results
SELECT 23, N'Consistency: AgreedAmount differs from the accepted bid', N'0 rows',
       CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
FROM dbo.Assignments a JOIN dbo.Proposals pr ON pr.ProposalId = a.ProposalId
WHERE a.AgreedAmount <> pr.BidAmount;

-- Test 24: Consistency: Accepted proposals without an assignment
INSERT #Results
SELECT 24, N'Consistency: Accepted proposals without an assignment', N'0 rows',
       CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
FROM dbo.Proposals pr
WHERE pr.Status = N'Accepted'
  AND NOT EXISTS (SELECT 1 FROM dbo.Assignments a WHERE a.ProposalId = pr.ProposalId);

-- Test 25: Consistency: projects with more than one Accepted proposal
INSERT #Results
SELECT 25, N'Consistency: projects with more than one Accepted proposal', N'0 rows',
       CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
FROM (SELECT ProjectId FROM dbo.Proposals WHERE Status = N'Accepted'
      GROUP BY ProjectId HAVING COUNT(*) > 1) AS x;
GO

-- show every test
SELECT TestNo, TestName, ExpectedResult, ActualResult, Outcome
FROM   #Results
ORDER BY TestNo;

-- final summary: how many tests passed and failed
SELECT COUNT(*)                                            AS TotalTests,
       SUM(CASE WHEN Outcome = 'PASS' THEN 1 ELSE 0 END)   AS Passed,
       SUM(CASE WHEN Outcome = 'FAIL' THEN 1 ELSE 0 END)   AS Failed
FROM   #Results;
GO
