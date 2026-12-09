-- Sample data: 10 skills, 10 services, 10 clients, 10 freelancers,
-- 25 freelancer-skill links and 15 freelancer-service links.
-- Run once, after the schema script, in a local test database.
-- The sample accounts use a placeholder password hash, so they are not real logins.
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF EXISTS (SELECT 1 FROM dbo.Skills) OR EXISTS (SELECT 1 FROM dbo.Freelancers) OR EXISTS (SELECT 1 FROM dbo.Clients)
    THROW 55110, N'The catalog or profiles already have data. Do not load this sample twice.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Skills (SkillName)
    VALUES (N'Python'), (N'Natural Language Processing'), (N'Large Language Models'), (N'OCR'),
           (N'Computer Vision'), (N'Data Analysis'), (N'Machine Learning'), (N'Prompt Engineering'),
           (N'SQL'), (N'Deep Learning');

    INSERT INTO dbo.Services (ServiceName, Description)
    VALUES (N'Language AI and Chatbots',        N'Chatbots and text assistants that answer customer questions.'),
           (N'Document Processing and OCR',     N'Reading invoices, receipts and forms and extracting their data.'),
           (N'Data Analytics and Dashboards',   N'Analysing business data and showing the results in dashboards.'),
           (N'Computer Vision',                 N'Models that recognise objects and defects in images.'),
           (N'Speech and Audio AI',             N'Speech to text and voice features for apps.'),
           (N'Recommendation Systems',          N'Suggesting products or content to each user.'),
           (N'Machine Learning Model Development', N'Building and testing prediction models.'),
           (N'Prompt Engineering',              N'Writing and testing prompts for language models.'),
           (N'AI Process Automation',           N'Automating routine office work with AI.'),
           (N'MLOps and Deployment',            N'Putting trained models into a working system.');

    -- accounts for the sample profiles (10 clients and 10 freelancers)
    DECLARE @Hash NVARCHAR(512) = N'SAMPLE-PLACEHOLDER-NOT-A-LOGIN';
    INSERT INTO dbo.Accounts (Username, Email, PasswordHash, Role)
    VALUES (N'client01', N'client01@example.com', @Hash, N'Client'), (N'client02', N'client02@example.com', @Hash, N'Client'),
           (N'client03', N'client03@example.com', @Hash, N'Client'), (N'client04', N'client04@example.com', @Hash, N'Client'),
           (N'client05', N'client05@example.com', @Hash, N'Client'), (N'client06', N'client06@example.com', @Hash, N'Client'),
           (N'client07', N'client07@example.com', @Hash, N'Client'), (N'client08', N'client08@example.com', @Hash, N'Client'),
           (N'client09', N'client09@example.com', @Hash, N'Client'), (N'client10', N'client10@example.com', @Hash, N'Client'),
           (N'freelancer01', N'freelancer01@example.com', @Hash, N'Freelancer'), (N'freelancer02', N'freelancer02@example.com', @Hash, N'Freelancer'),
           (N'freelancer03', N'freelancer03@example.com', @Hash, N'Freelancer'), (N'freelancer04', N'freelancer04@example.com', @Hash, N'Freelancer'),
           (N'freelancer05', N'freelancer05@example.com', @Hash, N'Freelancer'), (N'freelancer06', N'freelancer06@example.com', @Hash, N'Freelancer'),
           (N'freelancer07', N'freelancer07@example.com', @Hash, N'Freelancer'), (N'freelancer08', N'freelancer08@example.com', @Hash, N'Freelancer'),
           (N'freelancer09', N'freelancer09@example.com', @Hash, N'Freelancer'), (N'freelancer10', N'freelancer10@example.com', @Hash, N'Freelancer');

    INSERT INTO dbo.Clients (AccountId, CompanyName, Country)
    SELECT a.AccountId, v.CompanyName, v.Country
    FROM (VALUES
        (N'client01@example.com', N'Lanka Retail Hub',        N'Sri Lanka'),
        (N'client02@example.com', N'Ceylon Tea Exports',      N'Sri Lanka'),
        (N'client03@example.com', N'BlueWave Logistics',      N'Sri Lanka'),
        (N'client04@example.com', N'Colombo Finance Partners', N'Sri Lanka'),
        (N'client05@example.com', N'GreenLeaf Foods',         N'Sri Lanka'),
        (N'client06@example.com', N'Island Health Clinics',   N'Sri Lanka'),
        (N'client07@example.com', N'Serendib Travel',         N'Sri Lanka'),
        (N'client08@example.com', N'Kandy Textiles',          N'Sri Lanka'),
        (N'client09@example.com', N'Galle Fort Hotels',       N'Sri Lanka'),
        (N'client10@example.com', N'Pearl Education Services', N'Sri Lanka')
    ) AS v (Email, CompanyName, Country)
    JOIN dbo.Accounts AS a ON a.Email = v.Email;

    INSERT INTO dbo.Freelancers (AccountId, FullName, HourlyRate, Bio)
    SELECT a.AccountId, v.FullName, v.HourlyRate, v.Bio
    FROM (VALUES
        (N'freelancer01@example.com', N'Nimali Perera',       4500.00, N'Builds chatbots and text assistants.'),
        (N'freelancer02@example.com', N'Kasun Fernando',      4000.00, N'Works on document reading and image models.'),
        (N'freelancer03@example.com', N'Ishara Silva',        3500.00, N'Data analyst who builds dashboards.'),
        (N'freelancer04@example.com', N'Tharindu Jayasuriya', 5500.00, N'Trains and deploys machine learning models.'),
        (N'freelancer05@example.com', N'Sachini Wijesinghe',  5000.00, N'Prompt engineer for language models.'),
        (N'freelancer06@example.com', N'Dinesh Rajapaksa',    4800.00, N'Computer vision developer.'),
        (N'freelancer07@example.com', N'Amaya Gunawardena',   3800.00, N'Extracts data from scanned documents.'),
        (N'freelancer08@example.com', N'Ruwan Bandara',       4200.00, N'Builds recommendation systems.'),
        (N'freelancer09@example.com', N'Hiruni Madushani',    4600.00, N'Speech and language projects.'),
        (N'freelancer10@example.com', N'Chamara Dissanayake', 5200.00, N'Automates office work with AI.')
    ) AS v (Email, FullName, HourlyRate, Bio)
    JOIN dbo.Accounts AS a ON a.Email = v.Email;

    INSERT INTO dbo.FreelancerSkills (FreelancerId, SkillId)
    SELECT f.FreelancerId, s.SkillId
    FROM (VALUES
        (N'Nimali Perera', N'Python'), (N'Nimali Perera', N'Natural Language Processing'), (N'Nimali Perera', N'Large Language Models'),
        (N'Kasun Fernando', N'Python'), (N'Kasun Fernando', N'OCR'), (N'Kasun Fernando', N'Computer Vision'),
        (N'Ishara Silva', N'Data Analysis'), (N'Ishara Silva', N'SQL'), (N'Ishara Silva', N'Python'),
        (N'Tharindu Jayasuriya', N'Machine Learning'), (N'Tharindu Jayasuriya', N'Deep Learning'), (N'Tharindu Jayasuriya', N'Python'),
        (N'Sachini Wijesinghe', N'Prompt Engineering'), (N'Sachini Wijesinghe', N'Large Language Models'),
        (N'Dinesh Rajapaksa', N'Computer Vision'), (N'Dinesh Rajapaksa', N'Deep Learning'),
        (N'Amaya Gunawardena', N'OCR'), (N'Amaya Gunawardena', N'SQL'), (N'Amaya Gunawardena', N'Data Analysis'),
        (N'Ruwan Bandara', N'Machine Learning'), (N'Ruwan Bandara', N'SQL'), (N'Ruwan Bandara', N'Python'),
        (N'Hiruni Madushani', N'Natural Language Processing'), (N'Hiruni Madushani', N'Python'),
        (N'Chamara Dissanayake', N'Python')
    ) AS v (FullName, SkillName)
    JOIN dbo.Freelancers AS f ON f.FullName = v.FullName
    JOIN dbo.Skills AS s ON s.SkillName = v.SkillName;

    INSERT INTO dbo.FreelancerServices (FreelancerId, ServiceId)
    SELECT f.FreelancerId, sv.ServiceId
    FROM (VALUES
        (N'Nimali Perera', N'Language AI and Chatbots'), (N'Nimali Perera', N'Prompt Engineering'),
        (N'Kasun Fernando', N'Document Processing and OCR'), (N'Kasun Fernando', N'Computer Vision'),
        (N'Ishara Silva', N'Data Analytics and Dashboards'),
        (N'Tharindu Jayasuriya', N'Machine Learning Model Development'), (N'Tharindu Jayasuriya', N'MLOps and Deployment'),
        (N'Sachini Wijesinghe', N'Prompt Engineering'), (N'Sachini Wijesinghe', N'Language AI and Chatbots'),
        (N'Dinesh Rajapaksa', N'Computer Vision'),
        (N'Amaya Gunawardena', N'Document Processing and OCR'),
        (N'Ruwan Bandara', N'Recommendation Systems'),
        (N'Hiruni Madushani', N'Speech and Audio AI'),
        (N'Chamara Dissanayake', N'AI Process Automation'), (N'Chamara Dissanayake', N'MLOps and Deployment')
    ) AS v (FullName, ServiceName)
    JOIN dbo.Freelancers AS f ON f.FullName = v.FullName
    JOIN dbo.Services AS sv ON sv.ServiceName = v.ServiceName;

    -- make sure everything was loaded before saving
    IF (SELECT COUNT(*) FROM dbo.Clients) <> 10 OR (SELECT COUNT(*) FROM dbo.Freelancers) <> 10
       OR (SELECT COUNT(*) FROM dbo.FreelancerSkills) <> 25 OR (SELECT COUNT(*) FROM dbo.FreelancerServices) <> 15
        THROW 55111, N'The sample data was not loaded completely.', 1;

    COMMIT TRANSACTION;

    SELECT N'Skills' AS TableName, COUNT(*) AS Rows_ FROM dbo.Skills
    UNION ALL SELECT N'Services', COUNT(*) FROM dbo.Services
    UNION ALL SELECT N'Clients', COUNT(*) FROM dbo.Clients
    UNION ALL SELECT N'Freelancers', COUNT(*) FROM dbo.Freelancers
    UNION ALL SELECT N'FreelancerSkills', COUNT(*) FROM dbo.FreelancerSkills
    UNION ALL SELECT N'FreelancerServices', COUNT(*) FROM dbo.FreelancerServices;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
