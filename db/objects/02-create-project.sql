IF TYPE_ID(N'dbo.ProjectSkillIdList') IS NULL
    EXEC (N'CREATE TYPE dbo.ProjectSkillIdList AS TABLE (SkillId INT NOT NULL PRIMARY KEY);');
GO

CREATE OR ALTER PROCEDURE dbo.usp_CreateProject
    @ClientId INT,
    @ServiceId INT,
    @Title NVARCHAR(150),
    @Description NVARCHAR(2000),
    @Budget DECIMAL(12,2),
    @Requirements NVARCHAR(2000) = NULL,
    @SkillIds dbo.ProjectSkillIdList READONLY,
    @ProjectId INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET IMPLICIT_TRANSACTIONS OFF;
    -- Constraint errors must allow rollback to the savepoint in a caller transaction.
    SET XACT_ABORT OFF;
    SET @ProjectId = NULL;

    DECLARE @OwnTransaction BIT = 0;
    IF @@TRANCOUNT = 0
    BEGIN
        SET @OwnTransaction = 1;
        BEGIN TRANSACTION;
    END
    ELSE
        SAVE TRANSACTION CreateProject;

    BEGIN TRY
        INSERT INTO dbo.Projects (ClientId, ServiceId, Title, Description, Budget, Requirements)
        VALUES (@ClientId, @ServiceId, @Title, @Description, @Budget, @Requirements);

        DECLARE @NewProjectId INT = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.ProjectSkills (ProjectId, SkillId)
        SELECT @NewProjectId, SkillId
        FROM @SkillIds;

        IF @OwnTransaction = 1
            COMMIT TRANSACTION;

        SET @ProjectId = @NewProjectId;
    END TRY
    BEGIN CATCH
        IF @OwnTransaction = 1 AND XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        ELSE IF @OwnTransaction = 0 AND XACT_STATE() = 1
            ROLLBACK TRANSACTION CreateProject;
        -- The caller owns a full rollback if its transaction becomes uncommittable.
        THROW;
    END CATCH;
END;
GO
