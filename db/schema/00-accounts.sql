-- Run order 00: Vidumini with Nahid.
-- Contract: INT account key; at most one Client or Freelancer profile per account.
-- Profile tables own AccountId INT UNIQUE foreign keys (created in run order 01).
-- This script intentionally does not create either profile table.
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
GO
IF OBJECT_ID(N'dbo.Accounts', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Accounts
    (
        AccountId          INT IDENTITY(1,1) NOT NULL,
        Username           NVARCHAR(50) NULL,
        NormalizedUsername AS UPPER(LTRIM(RTRIM(Username))) PERSISTED,
        Email              NVARCHAR(256) NOT NULL,
        NormalizedEmail    AS UPPER(LTRIM(RTRIM(Email))) PERSISTED,
        PasswordHash       NVARCHAR(512) NOT NULL,
        Role               NVARCHAR(20) NOT NULL,
        AccountStatus      NVARCHAR(20) NOT NULL
            CONSTRAINT DF_Accounts_AccountStatus DEFAULT (N'Active'),
        CreatedAt          DATETIME2(0) NOT NULL
            CONSTRAINT DF_Accounts_CreatedAt DEFAULT (SYSUTCDATETIME()),
        UpdatedAt          DATETIME2(0) NULL,

        CONSTRAINT PK_Accounts PRIMARY KEY CLUSTERED (AccountId),
        CONSTRAINT CK_Accounts_Role
            CHECK (Role IN (N'Client', N'Freelancer', N'Admin', N'Manager')),
        CONSTRAINT CK_Accounts_Status
            CHECK (AccountStatus IN (N'Active', N'Suspended', N'Disabled')),
        CONSTRAINT CK_Accounts_Email_NotBlank CHECK (LEN(LTRIM(RTRIM(Email))) > 0),
        CONSTRAINT CK_Accounts_Username_Valid
            CHECK (Username IS NULL OR (LEN(LTRIM(RTRIM(Username))) BETWEEN 3 AND 50 AND Username NOT LIKE N'%[^A-Za-z0-9_.-]%')),
        CONSTRAINT CK_Accounts_PasswordHash_NotBlank CHECK (LEN(PasswordHash) > 0)
    );

    CREATE UNIQUE INDEX UX_Accounts_NormalizedEmail ON dbo.Accounts (NormalizedEmail);
    CREATE UNIQUE INDEX UX_Accounts_NormalizedUsername ON dbo.Accounts (NormalizedUsername) WHERE Username IS NOT NULL;
END;
GO
