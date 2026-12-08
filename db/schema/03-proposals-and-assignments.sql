-- Creates the Proposals and Assignments tables.
-- Run it after the Projects and Freelancers tables exist.
SET NOCOUNT ON;
GO

-- stop early if the tables I depend on are missing
IF OBJECT_ID(N'dbo.Projects', N'U') IS NULL OR OBJECT_ID(N'dbo.Freelancers', N'U') IS NULL
BEGIN
    THROW 53100, N'dbo.Projects and dbo.Freelancers must exist. Run schema scripts 01 and 02 first.', 1;
END;
GO

-- Proposals: a freelancer's bid on a project
CREATE TABLE dbo.Proposals
(
    ProposalId    INT IDENTITY(1,1) NOT NULL,
    ProjectId     INT               NOT NULL,
    FreelancerId  INT               NOT NULL,
    BidAmount     DECIMAL(12,2)     NOT NULL,
    DeliveryDays  INT               NOT NULL,
    CoverLetter   NVARCHAR(2000)    NOT NULL,
    Status        NVARCHAR(20)      NOT NULL
                  CONSTRAINT DF_Proposals_Status DEFAULT (N'Pending'),
    SubmittedAt   DATETIME2         NOT NULL
                  CONSTRAINT DF_Proposals_SubmittedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Proposals PRIMARY KEY (ProposalId),

    CONSTRAINT FK_Proposals_Projects
        FOREIGN KEY (ProjectId)    REFERENCES dbo.Projects (ProjectId),
    CONSTRAINT FK_Proposals_Freelancers
        FOREIGN KEY (FreelancerId) REFERENCES dbo.Freelancers (FreelancerId),

    -- a freelancer can only send one proposal per project
    CONSTRAINT UQ_Proposals_ProjectId_FreelancerId UNIQUE (ProjectId, FreelancerId),

    -- needed so Assignments can point to ProposalId and ProjectId together
    CONSTRAINT UQ_Proposals_ProposalId_ProjectId   UNIQUE (ProposalId, ProjectId),

    -- bid must be more than 0, days between 1 and 365, cover letter not blank, status from the list
    CONSTRAINT CK_Proposals_BidAmount    CHECK (BidAmount > 0),
    CONSTRAINT CK_Proposals_DeliveryDays CHECK (DeliveryDays BETWEEN 1 AND 365),
    CONSTRAINT CK_Proposals_CoverLetter  CHECK (LEN(LTRIM(RTRIM(CoverLetter))) > 0),
    CONSTRAINT CK_Proposals_Status       CHECK (Status IN (N'Pending', N'Accepted', N'Rejected', N'Withdrawn'))
);
GO

-- makes searching a freelancer's proposals by status faster
CREATE NONCLUSTERED INDEX IX_Proposals_FreelancerId_Status
    ON dbo.Proposals (FreelancerId, Status);
GO

-- Assignments: the proposal the client accepted (only one per project)
CREATE TABLE dbo.Assignments
(
    AssignmentId  INT IDENTITY(1,1) NOT NULL,
    ProjectId     INT               NOT NULL,
    ProposalId    INT               NOT NULL,
    AgreedAmount  DECIMAL(12,2)     NOT NULL,
    AssignedAt    DATETIME2         NOT NULL
                  CONSTRAINT DF_Assignments_AssignedAt DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Assignments PRIMARY KEY (AssignmentId),

    -- UNIQUE on ProjectId means a project can only be assigned once
    CONSTRAINT UQ_Assignments_ProjectId  UNIQUE (ProjectId),
    CONSTRAINT UQ_Assignments_ProposalId UNIQUE (ProposalId),

    CONSTRAINT FK_Assignments_Projects
        FOREIGN KEY (ProjectId) REFERENCES dbo.Projects (ProjectId),

    -- this forces the proposal to belong to the same project as the assignment
    CONSTRAINT FK_Assignments_Proposals
        FOREIGN KEY (ProposalId, ProjectId) REFERENCES dbo.Proposals (ProposalId, ProjectId),

    CONSTRAINT CK_Assignments_AgreedAmount CHECK (AgreedAmount > 0)
);
GO

PRINT N'03-proposals-and-assignments.sql: dbo.Proposals and dbo.Assignments created.';
GO
