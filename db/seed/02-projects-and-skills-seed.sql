-- Run after loading the catalog and creating dbo.Projects and dbo.ProjectSkills.
-- Look up the named sample records created by the catalog seed.
IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) = 2
BEGIN
    RAISERROR ('Run the Projects seed in a standalone session with implicit transactions off.', 16, 1);
    RETURN;
END;

DECLARE @ClientA INT = (SELECT c.ClientId FROM dbo.Clients AS c JOIN dbo.Accounts AS a ON a.AccountId = c.AccountId WHERE a.Email = N'client01@example.com');
DECLARE @ClientB INT = (SELECT c.ClientId FROM dbo.Clients AS c JOIN dbo.Accounts AS a ON a.AccountId = c.AccountId WHERE a.Email = N'client02@example.com');
DECLARE @ClientC INT = (SELECT c.ClientId FROM dbo.Clients AS c JOIN dbo.Accounts AS a ON a.AccountId = c.AccountId WHERE a.Email = N'client03@example.com');
DECLARE @LanguageServiceId INT = (SELECT ServiceId FROM dbo.Services WHERE ServiceName = N'Language AI and Chatbots');
DECLARE @DocumentServiceId INT = (SELECT ServiceId FROM dbo.Services WHERE ServiceName = N'Document Processing and OCR');
DECLARE @AnalyticsServiceId INT = (SELECT ServiceId FROM dbo.Services WHERE ServiceName = N'Data Analytics and Dashboards');
DECLARE @LanguageSkillId INT = (SELECT SkillId FROM dbo.Skills WHERE SkillName = N'Natural Language Processing');
DECLARE @DocumentSkillId INT = (SELECT SkillId FROM dbo.Skills WHERE SkillName = N'OCR');
DECLARE @AnalyticsSkillId INT = (SELECT SkillId FROM dbo.Skills WHERE SkillName = N'Data Analysis');

IF @ClientA IS NULL OR @ClientB IS NULL OR @ClientC IS NULL
   OR @LanguageServiceId IS NULL OR @DocumentServiceId IS NULL OR @AnalyticsServiceId IS NULL
   OR @LanguageSkillId IS NULL OR @DocumentSkillId IS NULL OR @AnalyticsSkillId IS NULL
    THROW 51010, 'Load the 01 sample catalog and profiles before seeding projects.', 1;

DECLARE @SampleProjects TABLE
(
    Title NVARCHAR(150) NOT NULL PRIMARY KEY,
    ClientId INT NOT NULL,
    ServiceId INT NOT NULL,
    SkillId INT NOT NULL,
    Description NVARCHAR(2000) NOT NULL,
    Budget DECIMAL(12,2) NOT NULL
);

INSERT INTO @SampleProjects (Title, ClientId, ServiceId, SkillId, Description, Budget)
VALUES
    (N'Customer support chatbot', @ClientA, @LanguageServiceId, @LanguageSkillId,
        N'Build a chatbot that answers questions from the store FAQ.', 45000.00),
    (N'Bilingual FAQ assistant', @ClientB, @LanguageServiceId, @LanguageSkillId,
        N'Answer common customer questions in Sinhala and English.', 55000.00),
    (N'Product review sentiment dashboard', @ClientC, @LanguageServiceId, @LanguageSkillId,
        N'Classify customer feedback and summarize sentiment by product.', 28000.00),
    (N'Support ticket classifier', @ClientA, @LanguageServiceId, @LanguageSkillId,
        N'Route incoming support tickets to the right team.', 32000.00),
    (N'Invoice OCR prototype', @ClientB, @DocumentServiceId, @DocumentSkillId,
        N'Extract supplier names, invoice numbers, and totals from PDFs.', 65000.00),
    (N'Receipt data extractor', @ClientC, @DocumentServiceId, @DocumentSkillId,
        N'Capture receipt dates and amounts from mobile photos.', 38000.00),
    (N'Knowledge base document tagging', @ClientA, @DocumentServiceId, @DocumentSkillId,
        N'Tag internal documents by topic to improve browsing and search.', 24000.00),
    (N'Scanned form digitization', @ClientB, @DocumentServiceId, @DocumentSkillId,
        N'Convert scanned application forms into structured records.', 52000.00),
    (N'Retail demand forecasting', @ClientC, @AnalyticsServiceId, @AnalyticsSkillId,
        N'Forecast weekly demand from historical sales data.', 75000.00),
    (N'Delivery time prediction', @ClientA, @AnalyticsServiceId, @AnalyticsSkillId,
        N'Estimate delivery times using past order and route data.', 47000.00),
    (N'Sales anomaly alerts', @ClientB, @AnalyticsServiceId, @AnalyticsSkillId,
        N'Flag unusual daily sales figures for review.', 26000.00),
    (N'Customer churn analysis', @ClientC, @AnalyticsServiceId, @AnalyticsSkillId,
        N'Identify customers likely to stop using a subscription service.', 58000.00);

DECLARE @SeededProjects TABLE
(
    ProjectId INT NOT NULL PRIMARY KEY,
    Title NVARCHAR(150) NOT NULL
);

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1
        FROM dbo.Projects AS project WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN @SampleProjects AS sample
            ON sample.ClientId = project.ClientId AND sample.Title = project.Title
    )
        THROW 51011, 'A sample project already exists for this client. Run the seed on a fresh test database.', 1;

    INSERT INTO dbo.Projects (ClientId, ServiceId, Title, Description, Budget)
    OUTPUT inserted.ProjectId, inserted.Title INTO @SeededProjects (ProjectId, Title)
    SELECT ClientId, ServiceId, Title, Description, Budget
    FROM @SampleProjects;

    INSERT INTO dbo.ProjectSkills (ProjectId, SkillId)
    SELECT seeded.ProjectId, sample.SkillId
    FROM @SeededProjects AS seeded
    INNER JOIN @SampleProjects AS sample ON sample.Title = seeded.Title;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT p.ProjectId, p.Title, p.Budget, p.Status
FROM @SeededProjects AS seeded
INNER JOIN dbo.Projects AS p ON p.ProjectId = seeded.ProjectId
ORDER BY p.ProjectId;
