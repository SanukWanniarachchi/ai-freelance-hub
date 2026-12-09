-- Run order 01: profiles and catalog.
-- Tables: Skills, Services, Clients, Freelancers, FreelancerSkills, FreelancerServices.
-- Run 00-accounts.sql first, because Clients and Freelancers point to dbo.Accounts.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- stop early if the accounts table is missing
IF OBJECT_ID(N'dbo.Accounts', N'U') IS NULL
    THROW 55100, N'dbo.Accounts must exist. Run 00-accounts.sql first.', 1;
GO

-- Catalog: skills a freelancer can have
IF OBJECT_ID(N'dbo.Skills', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Skills
    (
        SkillId   INT IDENTITY(1,1) NOT NULL,
        SkillName NVARCHAR(100)     NOT NULL,

        CONSTRAINT PK_Skills PRIMARY KEY CLUSTERED (SkillId),
        CONSTRAINT UQ_Skills_SkillName UNIQUE (SkillName),
        CONSTRAINT CK_Skills_SkillName_NotBlank CHECK (LEN(LTRIM(RTRIM(SkillName))) > 0)
    );
END;
GO

-- Catalog: AI services a freelancer can offer and a project can ask for
IF OBJECT_ID(N'dbo.Services', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Services
    (
        ServiceId   INT IDENTITY(1,1) NOT NULL,
        ServiceName NVARCHAR(100)     NOT NULL,
        Description NVARCHAR(500)     NOT NULL,

        CONSTRAINT PK_Services PRIMARY KEY CLUSTERED (ServiceId),
        CONSTRAINT UQ_Services_ServiceName UNIQUE (ServiceName),
        CONSTRAINT CK_Services_ServiceName_NotBlank CHECK (LEN(LTRIM(RTRIM(ServiceName))) > 0)
    );
END;
GO

-- Client profile: one profile for one client account
IF OBJECT_ID(N'dbo.Clients', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Clients
    (
        ClientId    INT IDENTITY(1,1) NOT NULL,
        AccountId   INT               NOT NULL,
        CompanyName NVARCHAR(150)     NOT NULL,
        Country     NVARCHAR(60)      NOT NULL,
        CreatedAt   DATETIME2(0)      NOT NULL
            CONSTRAINT DF_Clients_CreatedAt DEFAULT (SYSUTCDATETIME()),

        CONSTRAINT PK_Clients PRIMARY KEY CLUSTERED (ClientId),
        CONSTRAINT UQ_Clients_AccountId UNIQUE (AccountId),
        CONSTRAINT FK_Clients_Accounts FOREIGN KEY (AccountId) REFERENCES dbo.Accounts (AccountId),
        CONSTRAINT CK_Clients_CompanyName_NotBlank CHECK (LEN(LTRIM(RTRIM(CompanyName))) > 0)
    );
END;
GO

-- Freelancer profile: one profile for one freelancer account
IF OBJECT_ID(N'dbo.Freelancers', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Freelancers
    (
        FreelancerId INT IDENTITY(1,1) NOT NULL,
        AccountId    INT               NOT NULL,
        FullName     NVARCHAR(150)     NOT NULL,
        HourlyRate   DECIMAL(12,2)     NOT NULL,
        Bio          NVARCHAR(500)     NULL,
        CreatedAt    DATETIME2(0)      NOT NULL
            CONSTRAINT DF_Freelancers_CreatedAt DEFAULT (SYSUTCDATETIME()),

        CONSTRAINT PK_Freelancers PRIMARY KEY CLUSTERED (FreelancerId),
        CONSTRAINT UQ_Freelancers_AccountId UNIQUE (AccountId),
        CONSTRAINT FK_Freelancers_Accounts FOREIGN KEY (AccountId) REFERENCES dbo.Accounts (AccountId),
        CONSTRAINT CK_Freelancers_FullName_NotBlank CHECK (LEN(LTRIM(RTRIM(FullName))) > 0),
        CONSTRAINT CK_Freelancers_HourlyRate CHECK (HourlyRate > 0)
    );
END;
GO

-- Link table: which skills a freelancer has (both keys together are the primary key)
IF OBJECT_ID(N'dbo.FreelancerSkills', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.FreelancerSkills
    (
        FreelancerId INT NOT NULL,
        SkillId      INT NOT NULL,

        CONSTRAINT PK_FreelancerSkills PRIMARY KEY CLUSTERED (FreelancerId, SkillId),
        CONSTRAINT FK_FreelancerSkills_Freelancers FOREIGN KEY (FreelancerId) REFERENCES dbo.Freelancers (FreelancerId),
        CONSTRAINT FK_FreelancerSkills_Skills FOREIGN KEY (SkillId) REFERENCES dbo.Skills (SkillId)
    );
END;
GO

-- Link table: which services a freelancer offers
IF OBJECT_ID(N'dbo.FreelancerServices', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.FreelancerServices
    (
        FreelancerId INT NOT NULL,
        ServiceId    INT NOT NULL,

        CONSTRAINT PK_FreelancerServices PRIMARY KEY CLUSTERED (FreelancerId, ServiceId),
        CONSTRAINT FK_FreelancerServices_Freelancers FOREIGN KEY (FreelancerId) REFERENCES dbo.Freelancers (FreelancerId),
        CONSTRAINT FK_FreelancerServices_Services FOREIGN KEY (ServiceId) REFERENCES dbo.Services (ServiceId)
    );
END;
GO

-- Indexes for searching freelancers by skill or by service
-- (the primary keys already cover searching by freelancer)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FreelancerSkills_SkillId' AND object_id = OBJECT_ID(N'dbo.FreelancerSkills'))
    CREATE NONCLUSTERED INDEX IX_FreelancerSkills_SkillId ON dbo.FreelancerSkills (SkillId);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_FreelancerServices_ServiceId' AND object_id = OBJECT_ID(N'dbo.FreelancerServices'))
    CREATE NONCLUSTERED INDEX IX_FreelancerServices_ServiceId ON dbo.FreelancerServices (ServiceId);
GO
