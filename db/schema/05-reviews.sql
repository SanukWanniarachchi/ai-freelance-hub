-- =============================================
-- Member 5 (Dulen): Reviews Table (Run Order 05)
-- Requires: dbo.Assignments(AssignmentId)
-- =============================================

IF OBJECT_ID(N'dbo.Reviews', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Reviews
    (
        ReviewId        INT IDENTITY(1,1) NOT NULL,
        AssignmentId    INT               NOT NULL,
        ReviewDirection NVARCHAR(30)      NOT NULL,
        Rating          TINYINT           NOT NULL,
        Comment         NVARCHAR(1000)    NULL,
        CreatedAt       DATETIME2(0)      NOT NULL
            CONSTRAINT DF_Reviews_CreatedAt DEFAULT (SYSUTCDATETIME()),

        CONSTRAINT PK_Reviews
            PRIMARY KEY CLUSTERED (ReviewId),

        CONSTRAINT FK_Reviews_Assignments
            FOREIGN KEY (AssignmentId)
            REFERENCES dbo.Assignments (AssignmentId)
            ON DELETE NO ACTION,

        CONSTRAINT CK_Reviews_Direction
            CHECK (ReviewDirection IN (N'ClientToFreelancer', N'FreelancerToClient')),

        CONSTRAINT CK_Reviews_Rating
            CHECK (Rating BETWEEN 1 AND 5),

        CONSTRAINT UQ_Reviews_Assignment_Direction
            UNIQUE (AssignmentId, ReviewDirection)
    );
END;
GO