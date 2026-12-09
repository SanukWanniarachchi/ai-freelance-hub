# AI Freelance Hub

AI Freelance Hub is a platform that connects clients who need help with AI projects with freelancers who have the skills to work on them. Clients can post a project, review proposals, and choose a freelancer. Freelancers can create a profile, list their skills and services, and send proposals for projects they’re interested in.

Once a freelancer is selected, both sides can track the project, view payment records, and leave a review when the work is complete.

## Profile workspace

The default workspace is the browser-local preview. The live UI is prepared for a shared backend endpoint, pending the team's sign-in and profile/catalog integration. Set `ProfileWorkspace:Endpoint` (or `ProfileWorkspace__Endpoint` as an environment variable) to a same-origin endpoint after the backend implements this interface.

- **GET** returns JSON with `freelancer` (`name`, `title`, `location`, `bio`) and `client` (`organization`, `location`, `about`). Use strings for profile fields and `null` for a profile the signed-in account cannot access. Include `skillCatalog` and `serviceCatalog` arrays of `{ id, name }` items with numeric IDs and optional `description` on services. Include the selected numeric IDs in the `skillIds` and `serviceIds` arrays.
- **POST** accepts JSON `{ section, value }`. The section is `freelancer`, `client`, `skillIds`, or `serviceIds`, with the corresponding profile object or complete selection array as the value. Validate the `RequestVerificationToken` header and derive the editable profile from the authenticated account. Validate fields and catalog IDs on the server. Return `204 No Content` after saving and `401` or `403` for access failures.

## Marketplace preview

Run `dotnet run --project src/AiFreelanceHub.Web --launch-profile http` and open `/marketplace-preview` at the URL printed by the app. Hire talent, Find work, and Admin preview use sample data. Project drafts are stored in the browser. The preview route is available in Development.

## Skill Circuit UI demo

Run `dotnet run --project src/AiFreelanceHub.Web --launch-profile http` and open `/app-demo` at the URL printed by the app. Choose Hire Talent, Find Work, or Staff Access. The demo uses the approved Terracotta design, supports light and dark modes, and saves sample workflow data in your browser.

The demo runs in Development and uses sample accounts and records. It previews the three portals without a SQL Server connection.

## Projects database setup

1. Install and seed the catalog module (`dbo.Clients`, `dbo.Services`, and `dbo.Skills`).
2. Run [the Projects schema](db/schema/02-projects-and-skills.sql).
3. For a fresh test database, set the catalog IDs in [the Projects seed](db/seed/02-projects-and-skills-seed.sql) and run it. Use the returned project IDs when seeding proposals and assignments.
4. Run [the project creation procedure script](db/objects/02-create-project.sql). W3 passes the selected skills as `dbo.ProjectSkillIdList` and reads the new ID from `@ProjectId OUTPUT`.
5. Run [the projects and skill-search queries](db/verification/02-projects-and-skills-verify.sql) and [the procedure checks](db/verification/02-create-project-verify.sql).
