SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID(N'dbo.AssignmentDisputes', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.AssignmentDisputes
    (
        DisputeId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_AssignmentDisputes PRIMARY KEY,
        AssignmentId int NOT NULL CONSTRAINT FK_AssignmentDisputes_Assignment REFERENCES dbo.Assignments (AssignmentId),
        ReporterAccountId int NOT NULL CONSTRAINT FK_AssignmentDisputes_Account REFERENCES dbo.Accounts (AccountId),
        Reason nvarchar(1000) NOT NULL,
        Status nvarchar(20) NOT NULL CONSTRAINT DF_AssignmentDisputes_Status DEFAULT (N'Open'),
        Resolution nvarchar(1000) NULL,
        CreatedAt datetime2(0) NOT NULL CONSTRAINT DF_AssignmentDisputes_CreatedAt DEFAULT (SYSUTCDATETIME()),
        ResolvedAt datetime2(0) NULL,
        CONSTRAINT CK_AssignmentDisputes_Status CHECK
            ((Status = N'Open' AND Resolution IS NULL AND ResolvedAt IS NULL) OR
             (Status = N'Resolved' AND Resolution IS NOT NULL AND ResolvedAt IS NOT NULL))
    );
    CREATE UNIQUE INDEX UX_AssignmentDisputes_OpenReporter
        ON dbo.AssignmentDisputes (AssignmentId, ReporterAccountId) WHERE Status = N'Open';
END;
GO
