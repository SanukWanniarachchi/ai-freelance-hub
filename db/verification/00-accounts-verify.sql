-- Read-only checks for the account table and completed profile integration.
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
GO
SELECT AccountId, Username, Email, Role, AccountStatus, CreatedAt, UpdatedAt
FROM dbo.Accounts ORDER BY AccountId;

SELECT Role, AccountStatus, COUNT(*) AS AccountCount
FROM dbo.Accounts GROUP BY Role, AccountStatus ORDER BY Role, AccountStatus;

-- Duplicate normalized emails or usernames must never be returned.
IF EXISTS
(
    SELECT NormalizedEmail FROM dbo.Accounts
    GROUP BY NormalizedEmail HAVING COUNT(*) > 1
)
    THROW 54030, 'Duplicate normalized account email found.', 1;

IF EXISTS
(
    SELECT NormalizedUsername FROM dbo.Accounts
    WHERE Username IS NOT NULL
    GROUP BY NormalizedUsername HAVING COUNT(*) > 1
)
    THROW 54035, 'Duplicate normalized account username found.', 1;

-- Marketplace accounts (Client/Freelancer) may hold a Buyer profile, a Seller profile, or both.
-- Staff accounts (Admin/Manager) must never hold either profile.
IF OBJECT_ID(N'dbo.Clients', N'U') IS NOT NULL
BEGIN
    IF EXISTS
    (
        SELECT 1 FROM dbo.Clients AS c
        LEFT JOIN dbo.Accounts AS a ON a.AccountId = c.AccountId
        WHERE a.AccountId IS NULL OR a.Role NOT IN (N'Client', N'Freelancer')
    ) THROW 54031, 'Client profile is missing a matching marketplace account.', 1;
END;

IF OBJECT_ID(N'dbo.Freelancers', N'U') IS NOT NULL
BEGIN
    IF EXISTS
    (
        SELECT 1 FROM dbo.Freelancers AS f
        LEFT JOIN dbo.Accounts AS a ON a.AccountId = f.AccountId
        WHERE a.AccountId IS NULL OR a.Role NOT IN (N'Client', N'Freelancer')
    ) THROW 54033, 'Freelancer profile is missing a matching marketplace account.', 1;
END;

IF OBJECT_ID(N'dbo.Clients', N'U') IS NOT NULL AND OBJECT_ID(N'dbo.Freelancers', N'U') IS NOT NULL
BEGIN
    IF EXISTS
    (
        SELECT 1 FROM dbo.Accounts AS a
        LEFT JOIN dbo.Clients AS c ON c.AccountId = a.AccountId
        LEFT JOIN dbo.Freelancers AS f ON f.AccountId = a.AccountId
        WHERE a.Role IN (N'Client', N'Freelancer') AND c.ClientId IS NULL AND f.FreelancerId IS NULL
    ) THROW 54032, 'Marketplace account has neither a Buyer nor a Seller profile.', 1;
END;

-- Constraint checks. Every rejected insert is rolled back; test hashes are not
-- login credentials and never leave the transaction.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.Accounts (Email, PasswordHash, Role, AccountStatus)
    VALUES (N'bad-role@example.test', N'verification-only-hash', N'Root', N'Active');
    ROLLBACK TRANSACTION;
    THROW 54040, 'Invalid account role was not rejected.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() = 54040 THROW;
    IF ERROR_NUMBER() <> 547 THROW;
END CATCH;
PRINT 'PASS: invalid account role rejected.';

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.Accounts (Email, PasswordHash, Role, AccountStatus)
    VALUES (N'bad-status@example.test', N'verification-only-hash', N'Admin', N'Locked');
    ROLLBACK TRANSACTION;
    THROW 54041, 'Invalid account status was not rejected.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() = 54041 THROW;
    IF ERROR_NUMBER() <> 547 THROW;
END CATCH;
PRINT 'PASS: invalid account status rejected.';

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.Accounts (Email, PasswordHash, Role, AccountStatus)
    VALUES (N'blank-hash@example.test', N'', N'Admin', N'Active');
    ROLLBACK TRANSACTION;
    THROW 54042, 'Blank password hash was not rejected.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() = 54042 THROW;
    IF ERROR_NUMBER() <> 547 THROW;
END CATCH;
PRINT 'PASS: blank password hash rejected.';

DECLARE @ExistingEmail NVARCHAR(256);
SELECT TOP (1) @ExistingEmail = Email FROM dbo.Accounts ORDER BY AccountId;
IF @ExistingEmail IS NULL
    THROW 54043, 'Seed synthetic accounts before testing unique account identity.', 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.Accounts (Email, PasswordHash, Role, AccountStatus)
    VALUES (UPPER(@ExistingEmail), N'verification-only-hash', N'Admin', N'Active');
    ROLLBACK TRANSACTION;
    THROW 54044, 'Duplicate case-normalized email was not rejected.', 1;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() = 54044 THROW;
    IF ERROR_NUMBER() NOT IN (2601, 2627) THROW;
END CATCH;
PRINT 'PASS: duplicate normalized account email rejected.';
GO
