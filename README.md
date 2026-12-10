# Skill Circuit

**An AI freelancing marketplace for finding talent, landing work, and managing projects from proposal to review.**

PUSL2019 Information Management & Retrieval coursework · ASP.NET Core Razor Pages (.NET 10) · Microsoft SQL Server

[See the app](#see-the-app) · [Run locally](#run-locally) · [Database and tests](#database-and-tests)

![Skill Circuit homepage with links for hiring AI talent and finding freelance work](docs/screenshots/homepage.webp)

## See the app

Clients post AI projects with required skills and budgets. Freelancers find relevant work and submit proposals. An accepted proposal becomes an assignment, where both sides can track work, payment records, and reviews.

| Find AI work | Manage an assignment |
| --- | --- |
| [![Freelancer marketplace with search, skill and budget filters](docs/screenshots/marketplace.webp)](docs/screenshots/marketplace.webp) | [![Buyer assignment workspace with status, outstanding balance and payment records](docs/screenshots/assignment-workspace.webp)](docs/screenshots/assignment-workspace.webp) |
| Browse and filter open projects by skill, service, and budget. | Track progress, record payments, and leave a review after completion. |

| Maintain the AI catalogue | Review marketplace activity |
| --- | --- |
| [![Staff catalogue showing AI skills and service categories](docs/screenshots/staff-catalog.webp)](docs/screenshots/staff-catalog.webp) | [![Manager dashboard with project activity and confirmed payment totals](docs/screenshots/manager-reports.webp)](docs/screenshots/manager-reports.webp) |
| Staff manage skills and services, monitor marketplace activity, and handle disputes. | Managers review project status, client activity, freelancer ratings, and confirmed revenue. |

A marketplace account can switch between **Hiring** and **Working** after setting up the corresponding profiles. Payments are recorded in LKR and confirmed by staff.

## Run locally

Install the **.NET 10 SDK**, **SQL Server LocalDB**, and **sqlcmd**. Run the following from the repository root in PowerShell.

### 1. Create the sample database

~~~powershell
sqllocaldb start MSSQLLocalDB
./scripts/Initialize-LocalDatabase.ps1
$env:ConnectionStrings__DefaultConnection = 'Server=(localdb)\MSSQLLocalDB;Database=SkillCircuit_Dev;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
~~~

The initializer creates a fresh database and loads sample records. If you already have a database, use it directly or choose a new name with the initializer's `-Database` option and update the connection string to match.

### 2. Prepare demo accounts

Choose a local password of at least 12 characters when prompted.

~~~powershell
$env:SkillCircuit__SeedPassword = [System.Net.NetworkCredential]::new('', (Read-Host 'Local test password (12+ characters)' -AsSecureString)).Password
dotnet run --project tools/AiFreelanceHub.LocalAccountSeeder -- --integration
Remove-Item Env:SkillCircuit__SeedPassword
~~~

| Role | Demo username | Demo email |
| --- | --- | --- |
| Buyer | `client01`, `client02` | `client01@example.com`, `client02@example.com` |
| Freelancer | `freelancer01`, `freelancer02` | `freelancer01@example.com`, `freelancer02@example.com` |
| Admin | `admin01` | `admin01@example.test` |
| Manager | `manager01` | `manager01@example.test` |

### 3. Start Skill Circuit

~~~powershell
dotnet run --project src/AiFreelanceHub.Web --launch-profile http
~~~

Open [Skill Circuit at localhost:5228](http://localhost:5228). The homepage has separate sign-in links for marketplace users and staff. For HTTPS on a machine with a development certificate, use the `https` launch profile.

## Database and tests

The SQL Server schema includes 14 application tables with foreign keys, unique constraints, check constraints, and indexes. Stored procedures handle project creation and proposal submission and acceptance. Triggers enforce rules such as assignment status updates and payment limits. Views and functions supply reporting data, freelancer ratings, and outstanding balances.

| Directory | Contents |
| --- | --- |
| [Web application](src/AiFreelanceHub.Web) | Razor Pages, authentication, and database access |
| [Database](db) | [Table definitions](db/schema), [SQL objects](db/objects), [sample records](db/seed), and [verification scripts](db/verification) |
| [Local tooling](scripts) | Database initialization and the [demo account seeder](tools/AiFreelanceHub.LocalAccountSeeder) |
| [Automated tests](tests/AiFreelanceHub.Web.Tests) | Authentication, authorization, and database connection tests |

~~~powershell
dotnet test AiFreelanceHub.slnx
~~~

Run the SQL verification scripts against a fresh seeded test database. The [project creation check](db/verification/02-create-project-verify.sql) verifies that a project saves with its required skills and that an invalid skill leaves no partial project.
