-- Tests for the profiles and catalog tables and the view vw_FreelancerExpertiseSummary.
-- Tests that change data run inside a transaction that is rolled back.
-- Run in a local test database after the schema, view and seed scripts.
-- At the end the result grid should show 13 tests and 13 passed.
SET NOCOUNT ON;

IF OBJECT_ID(N'tempdb..#Results') IS NOT NULL DROP TABLE #Results;
CREATE TABLE #Results
(
    TestNo         INT           NOT NULL,
    TestName       NVARCHAR(150) NOT NULL,
    ExpectedResult NVARCHAR(200) NOT NULL,
    ActualResult   NVARCHAR(200) NULL,
    Outcome        VARCHAR(4)    NOT NULL
);

DECLARE @Got INT, @Msg NVARCHAR(2000), @Count INT;

-- Tests 1 to 6: every table has at least 10 rows
INSERT INTO #Results
SELECT 1, N'Skills has at least 10 rows', N'10 or more rows', CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) >= 10 THEN 'PASS' ELSE 'FAIL' END FROM dbo.Skills;
INSERT INTO #Results
SELECT 2, N'Services has at least 10 rows', N'10 or more rows', CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) >= 10 THEN 'PASS' ELSE 'FAIL' END FROM dbo.Services;
INSERT INTO #Results
SELECT 3, N'Clients has at least 10 rows', N'10 or more rows', CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) >= 10 THEN 'PASS' ELSE 'FAIL' END FROM dbo.Clients;
INSERT INTO #Results
SELECT 4, N'Freelancers has at least 10 rows', N'10 or more rows', CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) >= 10 THEN 'PASS' ELSE 'FAIL' END FROM dbo.Freelancers;
INSERT INTO #Results
SELECT 5, N'FreelancerSkills has at least 10 rows', N'10 or more rows', CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) >= 10 THEN 'PASS' ELSE 'FAIL' END FROM dbo.FreelancerSkills;
INSERT INTO #Results
SELECT 6, N'FreelancerServices has at least 10 rows', N'10 or more rows', CAST(COUNT(*) AS NVARCHAR(20)) + N' rows',
       CASE WHEN COUNT(*) >= 10 THEN 'PASS' ELSE 'FAIL' END FROM dbo.FreelancerServices;

-- Test 7: duplicate skill name
SET @Got = NULL; SET @Msg = NULL;
BEGIN TRANSACTION;
BEGIN TRY
    INSERT INTO dbo.Skills (SkillName) SELECT TOP (1) SkillName FROM dbo.Skills ORDER BY SkillId;
END TRY
BEGIN CATCH
    SET @Got = ERROR_NUMBER(); SET @Msg = ERROR_MESSAGE();
END CATCH;
ROLLBACK TRANSACTION;
INSERT INTO #Results VALUES (7, N'Duplicate skill name', N'Error 2627 on UQ_Skills_SkillName',
    N'Error ' + ISNULL(CAST(@Got AS NVARCHAR(20)), N'none'),
    CASE WHEN @Got = 2627 AND @Msg LIKE N'%UQ_Skills_SkillName%' THEN 'PASS' ELSE 'FAIL' END);

-- Test 8: the same skill linked twice to one freelancer
SET @Got = NULL; SET @Msg = NULL;
BEGIN TRANSACTION;
BEGIN TRY
    INSERT INTO dbo.FreelancerSkills (FreelancerId, SkillId)
    SELECT TOP (1) FreelancerId, SkillId FROM dbo.FreelancerSkills ORDER BY FreelancerId, SkillId;
END TRY
BEGIN CATCH
    SET @Got = ERROR_NUMBER(); SET @Msg = ERROR_MESSAGE();
END CATCH;
ROLLBACK TRANSACTION;
INSERT INTO #Results VALUES (8, N'Same skill linked twice to one freelancer', N'Error 2627 on PK_FreelancerSkills',
    N'Error ' + ISNULL(CAST(@Got AS NVARCHAR(20)), N'none'),
    CASE WHEN @Got = 2627 AND @Msg LIKE N'%PK_FreelancerSkills%' THEN 'PASS' ELSE 'FAIL' END);

-- Test 9: skill link with a skill that does not exist
SET @Got = NULL; SET @Msg = NULL;
BEGIN TRANSACTION;
BEGIN TRY
    INSERT INTO dbo.FreelancerSkills (FreelancerId, SkillId)
    SELECT TOP (1) FreelancerId, -1 FROM dbo.Freelancers ORDER BY FreelancerId;
END TRY
BEGIN CATCH
    SET @Got = ERROR_NUMBER(); SET @Msg = ERROR_MESSAGE();
END CATCH;
ROLLBACK TRANSACTION;
INSERT INTO #Results VALUES (9, N'Skill link with an unknown skill', N'Error 547 on FK_FreelancerSkills_Skills',
    N'Error ' + ISNULL(CAST(@Got AS NVARCHAR(20)), N'none'),
    CASE WHEN @Got = 547 AND @Msg LIKE N'%FK_FreelancerSkills_Skills%' THEN 'PASS' ELSE 'FAIL' END);

-- Test 10: negative hourly rate
SET @Got = NULL; SET @Msg = NULL;
BEGIN TRANSACTION;
BEGIN TRY
    INSERT INTO dbo.Accounts (Email, PasswordHash, Role)
    VALUES (N'verify.badrate@example.com', N'TEST-ONLY', N'Freelancer');
    INSERT INTO dbo.Freelancers (AccountId, FullName, HourlyRate)
    VALUES (SCOPE_IDENTITY(), N'Negative Rate Test', -100.00);
END TRY
BEGIN CATCH
    SET @Got = ERROR_NUMBER(); SET @Msg = ERROR_MESSAGE();
END CATCH;
ROLLBACK TRANSACTION;
INSERT INTO #Results VALUES (10, N'Negative hourly rate', N'Error 547 on CK_Freelancers_HourlyRate',
    N'Error ' + ISNULL(CAST(@Got AS NVARCHAR(20)), N'none'),
    CASE WHEN @Got = 547 AND @Msg LIKE N'%CK_Freelancers_HourlyRate%' THEN 'PASS' ELSE 'FAIL' END);

-- Test 11: a second client profile for the same account
SET @Got = NULL; SET @Msg = NULL;
BEGIN TRANSACTION;
BEGIN TRY
    INSERT INTO dbo.Clients (AccountId, CompanyName, Country)
    SELECT TOP (1) AccountId, N'Second Profile Test', N'Sri Lanka' FROM dbo.Clients ORDER BY ClientId;
END TRY
BEGIN CATCH
    SET @Got = ERROR_NUMBER(); SET @Msg = ERROR_MESSAGE();
END CATCH;
ROLLBACK TRANSACTION;
INSERT INTO #Results VALUES (11, N'Second client profile for the same account', N'Error 2627 on UQ_Clients_AccountId',
    N'Error ' + ISNULL(CAST(@Got AS NVARCHAR(20)), N'none'),
    CASE WHEN @Got = 2627 AND @Msg LIKE N'%UQ_Clients_AccountId%' THEN 'PASS' ELSE 'FAIL' END);

-- Test 12: the view counts match a direct count for every freelancer
SELECT @Count = COUNT(*)
FROM dbo.vw_FreelancerExpertiseSummary AS v
WHERE v.SkillCount   <> (SELECT COUNT(*) FROM dbo.FreelancerSkills   WHERE FreelancerId = v.FreelancerId)
   OR v.ServiceCount <> (SELECT COUNT(*) FROM dbo.FreelancerServices WHERE FreelancerId = v.FreelancerId);
INSERT INTO #Results VALUES (12, N'View: SkillCount and ServiceCount equal a direct count for every freelancer',
    N'0 freelancers with a different count', CAST(@Count AS NVARCHAR(20)) + N' freelancers with a different count',
    CASE WHEN @Count = 0 THEN 'PASS' ELSE 'FAIL' END);

-- Test 13: a freelancer with no skills and no services is still shown
DECLARE @SkillCount INT, @ServiceCount INT, @Skills NVARCHAR(4000), @Services NVARCHAR(4000);
BEGIN TRANSACTION;
    INSERT INTO dbo.Accounts (Email, PasswordHash, Role)
    VALUES (N'verify.noskills@example.com', N'TEST-ONLY', N'Freelancer');
    INSERT INTO dbo.Freelancers (AccountId, FullName, HourlyRate)
    VALUES (SCOPE_IDENTITY(), N'No Skills Test', 1000.00);
    SELECT @SkillCount = SkillCount, @ServiceCount = ServiceCount, @Skills = Skills, @Services = Services
    FROM dbo.vw_FreelancerExpertiseSummary WHERE FullName = N'No Skills Test';
ROLLBACK TRANSACTION;
INSERT INTO #Results VALUES (13, N'View: freelancer with no skills and no services',
    N'Counts 0 and 0, text No skills listed and No services listed',
    N'Counts ' + ISNULL(CAST(@SkillCount AS NVARCHAR(10)), N'none') + N' and ' + ISNULL(CAST(@ServiceCount AS NVARCHAR(10)), N'none'),
    CASE WHEN @SkillCount = 0 AND @ServiceCount = 0 AND @Skills = N'No skills listed' AND @Services = N'No services listed'
         THEN 'PASS' ELSE 'FAIL' END);

-- show every test
SELECT TestNo, TestName, ExpectedResult, ActualResult, Outcome FROM #Results ORDER BY TestNo;

-- final summary
SELECT COUNT(*) AS TotalTests,
       SUM(CASE WHEN Outcome = 'PASS' THEN 1 ELSE 0 END) AS Passed,
       SUM(CASE WHEN Outcome = 'FAIL' THEN 1 ELSE 0 END) AS Failed
FROM #Results;

-- the view result, used as evidence
SELECT * FROM dbo.vw_FreelancerExpertiseSummary ORDER BY FreelancerId;
GO
