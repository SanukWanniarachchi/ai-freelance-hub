-- Requires dbo.Clients(ClientId), dbo.Services(ServiceId), and dbo.Skills(SkillId).
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    CREATE TABLE dbo.Projects
    (
        ProjectId INT IDENTITY(1,1) NOT NULL,
        ClientId INT NOT NULL,
        ServiceId INT NOT NULL,
        Title NVARCHAR(150) NOT NULL,
        Description NVARCHAR(2000) NOT NULL,
        Requirements NVARCHAR(2000) NULL,
        Budget DECIMAL(12,2) NOT NULL,
        Status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_Projects_Status DEFAULT (N'Open'),
        CreatedAt DATETIME2(0) NOT NULL
            CONSTRAINT DF_Projects_CreatedAt DEFAULT (SYSUTCDATETIME()),

        CONSTRAINT PK_Projects PRIMARY KEY (ProjectId),
        CONSTRAINT FK_Projects_Clients FOREIGN KEY (ClientId)
            REFERENCES dbo.Clients (ClientId),
        CONSTRAINT FK_Projects_Services FOREIGN KEY (ServiceId)
            REFERENCES dbo.Services (ServiceId),
        CONSTRAINT CK_Projects_Title CHECK (LEN(LTRIM(RTRIM(Title))) > 0),
        CONSTRAINT CK_Projects_Description CHECK (LEN(LTRIM(RTRIM(Description))) > 0),
        CONSTRAINT CK_Projects_Budget CHECK (Budget > 0),
        CONSTRAINT CK_Projects_Status CHECK (Status IN (
            N'Open', N'In Progress', N'Completed', N'Cancelled'
        ))
    );

    CREATE TABLE dbo.ProjectSkills
    (
        ProjectId INT NOT NULL,
        SkillId INT NOT NULL,

        CONSTRAINT PK_ProjectSkills PRIMARY KEY (ProjectId, SkillId),
        CONSTRAINT FK_ProjectSkills_Projects FOREIGN KEY (ProjectId)
            REFERENCES dbo.Projects (ProjectId),
        CONSTRAINT FK_ProjectSkills_Skills FOREIGN KEY (SkillId)
            REFERENCES dbo.Skills (SkillId)
    );

    CREATE INDEX IX_Projects_ClientId
        ON dbo.Projects (ClientId);

    CREATE INDEX IX_ProjectSkills_SkillId_ProjectId
        ON dbo.ProjectSkills (SkillId, ProjectId);

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;
