# AI Freelance Hub

AI Freelance Hub is a platform that connects clients who need help with AI projects with freelancers who have the skills to work on them. Clients can post a project, review proposals, and choose a freelancer. Freelancers can create a profile, list their skills and services, and send proposals for projects they’re interested in.

Once a freelancer is selected, both sides can track the project, view payment records, and leave a review when the work is complete.

## Projects database setup

1. Install and seed the catalog module (`dbo.Clients`, `dbo.Services`, and `dbo.Skills`).
2. Run [the Projects schema](db/schema/02-projects-and-skills.sql).
3. For a fresh test database, set the catalog IDs in [the Projects seed](db/seed/02-projects-and-skills-seed.sql) and run it. Use the returned project IDs when seeding proposals and assignments.
4. Run [the project creation procedure script](db/objects/02-create-project.sql). W3 passes the selected skills as `dbo.ProjectSkillIdList` and reads the new ID from `@ProjectId OUTPUT`.
5. Run [the projects and skill-search queries](db/verification/02-projects-and-skills-verify.sql) and [the procedure checks](db/verification/02-create-project-verify.sql).
