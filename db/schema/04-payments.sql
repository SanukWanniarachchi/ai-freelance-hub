-- Run order 04: Vidumini. Requires dbo.Assignments(AssignmentId INT).
IF OBJECT_ID(N'dbo.Payments', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Payments
    (
        PaymentId       INT IDENTITY(1,1) NOT NULL,
        AssignmentId    INT NOT NULL,
        Amount          DECIMAL(12,2) NOT NULL,
        CurrencyCode    CHAR(3) NOT NULL
            CONSTRAINT DF_Payments_CurrencyCode DEFAULT ('LKR'),
        Status          NVARCHAR(20) NOT NULL
            CONSTRAINT DF_Payments_Status DEFAULT (N'Pending'),
        PaidAt          DATETIME2(0) NOT NULL
            CONSTRAINT DF_Payments_PaidAt DEFAULT (SYSUTCDATETIME()),

        CONSTRAINT PK_Payments PRIMARY KEY CLUSTERED (PaymentId),
        CONSTRAINT FK_Payments_Assignments FOREIGN KEY (AssignmentId)
            REFERENCES dbo.Assignments (AssignmentId) ON DELETE NO ACTION,
        CONSTRAINT CK_Payments_Amount CHECK (Amount > 0),
        CONSTRAINT CK_Payments_Currency CHECK (CurrencyCode = 'LKR'),
        CONSTRAINT CK_Payments_Status
            CHECK (Status IN (N'Pending', N'Confirmed', N'Failed'))
    );

    CREATE INDEX IX_Payments_Assignment_Status
        ON dbo.Payments (AssignmentId, Status) INCLUDE (Amount);
END;
GO
