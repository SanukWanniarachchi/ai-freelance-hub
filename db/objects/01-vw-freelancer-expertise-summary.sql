-- View: summary of the skills and services of every freelancer.
-- Run after 01-profiles-and-catalog.sql.
-- Skills and services are counted in separate sub-queries, so one list
-- does not multiply the other (a join of both lists would repeat rows).
CREATE OR ALTER VIEW dbo.vw_FreelancerExpertiseSummary
AS
SELECT f.FreelancerId,
       f.FullName,
       f.HourlyRate,
       (SELECT COUNT(*)
        FROM   dbo.FreelancerSkills AS fs
        WHERE  fs.FreelancerId = f.FreelancerId) AS SkillCount,
       (SELECT COUNT(*)
        FROM   dbo.FreelancerServices AS fv
        WHERE  fv.FreelancerId = f.FreelancerId) AS ServiceCount,
       ISNULL((SELECT STRING_AGG(s.SkillName, N', ') WITHIN GROUP (ORDER BY s.SkillName)
               FROM   dbo.FreelancerSkills AS fs
                      INNER JOIN
                      dbo.Skills AS s
                      ON s.SkillId = fs.SkillId
               WHERE  fs.FreelancerId = f.FreelancerId), N'No skills listed') AS Skills,
       ISNULL((SELECT STRING_AGG(sv.ServiceName, N', ') WITHIN GROUP (ORDER BY sv.ServiceName)
               FROM   dbo.FreelancerServices AS fv
                      INNER JOIN
                      dbo.Services AS sv
                      ON sv.ServiceId = fv.ServiceId
               WHERE  fv.FreelancerId = f.FreelancerId), N'No services listed') AS Services
FROM   dbo.Freelancers AS f;