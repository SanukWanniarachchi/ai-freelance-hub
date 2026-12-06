-- Run after installing dbo.usp_CreateProject and loading the catalog.
IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) = 2
BEGIN
    RAISERROR ('Run this verification in a standalone session with implicit transactions off.', 16, 1);
    RETURN;
END;

SET NOCOUNT ON;

DECLARE @ClientId INT = (SELECT MIN(ClientId) FROM dbo.Clients);
DECLARE @ServiceId INT = (SELECT MIN(ServiceId) FROM dbo.Services);
DECLARE @SkillIds dbo.ProjectSkillIdList;

INSERT INTO @SkillIds (SkillId)
SELECT TOP (2) SkillId
FROM dbo.Skills
ORDER BY SkillId;

IF @ClientId IS NULL OR @ServiceId IS NULL OR (SELECT COUNT(*) FROM @SkillIds) <> 2
    THROW 51020, 'Load at least one client, one service, and two skills before verification.', 1;

DECLARE @MissingSkillId INT = -2147483648;
WHILE EXISTS (SELECT 1 FROM dbo.Skills WHERE SkillId = @MissingSkillId)
    SET @MissingSkillId += 1;

DECLARE @InvalidSkillIds dbo.ProjectSkillIdList;
INSERT INTO @InvalidSkillIds (SkillId)
SELECT MIN(SkillId) FROM @SkillIds;
INSERT INTO @InvalidSkillIds (SkillId) VALUES (@MissingSkillId);

DECLARE @ProjectId INT;
DECLARE @ValidTitle NVARCHAR(150) = CONCAT(N'Verification project ', NEWID());
DECLARE @InvalidTitle NVARCHAR(150) = CONCAT(N'Verification invalid skill ', NEWID());

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_CreateProject
        @ClientId = @ClientId, @ServiceId = @ServiceId,
        @Title = @ValidTitle, @Description = N'Check project creation.',
        @Budget = 12500.00, @SkillIds = @SkillIds, @ProjectId = @ProjectId OUTPUT;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.Projects
        WHERE ProjectId = @ProjectId AND Title = @ValidTitle
          AND ClientId = @ClientId AND ServiceId = @ServiceId
          AND Description = N'Check project creation.' AND Budget = 12500.00
          AND Requirements IS NULL AND Status = N'Open' AND CreatedAt IS NOT NULL
    )
        THROW 51021, 'The returned ID must identify the new open project.', 1;

    IF EXISTS (
        SELECT SkillId FROM @SkillIds
        EXCEPT
        SELECT SkillId FROM dbo.ProjectSkills WHERE ProjectId = @ProjectId
    ) OR (SELECT COUNT(*) FROM dbo.ProjectSkills WHERE ProjectId = @ProjectId) <> 2
        THROW 51022, 'The procedure must save both requested skills.', 1;

    BEGIN TRY
        EXEC dbo.usp_CreateProject
            @ClientId = @ClientId, @ServiceId = @ServiceId,
            @Title = @InvalidTitle, @Description = N'Check rollback for an invalid skill.',
            @Budget = 12500.00, @SkillIds = @InvalidSkillIds, @ProjectId = @ProjectId OUTPUT;
        THROW 51023, 'The procedure accepted a skill that does not exist.', 1;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 547
            THROW;
    END CATCH;

    IF XACT_STATE() <> 1 OR @@TRANCOUNT <> 1
        THROW 51024, 'An invalid skill must leave the caller transaction usable.', 1;

    IF EXISTS (SELECT 1 FROM dbo.Projects WHERE Title = @InvalidTitle)
        THROW 51025, 'The invalid skill left behind a partial project.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.Projects WHERE Title = @ValidTitle)
        THROW 51026, 'Rolling back the failed call also rolled back earlier caller work.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

PRINT 'PASS: project creation, skill links, and rollback on an invalid skill.';
