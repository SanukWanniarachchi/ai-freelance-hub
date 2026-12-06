SELECT
    p.ProjectId,
    p.ClientId,
    p.ServiceId,
    p.Title,
    p.Budget,
    p.Status,
    p.CreatedAt,
    COUNT(ps.SkillId) AS RequiredSkillCount
FROM dbo.Projects AS p
LEFT JOIN dbo.ProjectSkills AS ps ON ps.ProjectId = p.ProjectId
GROUP BY p.ProjectId, p.ClientId, p.ServiceId, p.Title, p.Budget, p.Status, p.CreatedAt
ORDER BY p.ProjectId;

-- Use a SkillId from the loaded catalog to inspect the open-project search.
DECLARE @SkillId INT = (
    SELECT MIN(ps.SkillId)
    FROM dbo.ProjectSkills AS ps
    INNER JOIN dbo.Projects AS p ON p.ProjectId = ps.ProjectId
    WHERE p.Status = N'Open'
);

SELECT p.ProjectId, p.Title, p.ServiceId, p.Budget, p.CreatedAt
FROM dbo.ProjectSkills AS ps
INNER JOIN dbo.Projects AS p ON p.ProjectId = ps.ProjectId
WHERE ps.SkillId = @SkillId AND p.Status = N'Open'
ORDER BY p.CreatedAt DESC, p.ProjectId DESC;
