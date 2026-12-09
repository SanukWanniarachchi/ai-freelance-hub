# Skill Circuit

**Skill Circuit** is an AI projects and services freelancing platform that connects clients and organizations with AI specialists across areas such as Machine Learning, Natural Language Processing, Computer Vision, Document OCR, and Data Analytics.

Built with **ASP.NET Core Razor Pages (.NET 10)** and **Microsoft SQL Server (T-SQL)** using parameterized queries, a 3NF relational schema, stored procedures, triggers, user-defined functions, and views.

## Roles

- **Buyer (Client)** — Post AI projects with required skills and budgets, search talent, review and accept proposals, record LKR payments, complete assignments, leave reviews, and raise disputes.
- **Seller (Freelancer)** — Maintain a skills and services profile, browse and filter open projects, submit or withdraw proposals, track accepted assignments and payments, leave reviews, and raise disputes.
- **Unified Marketplace Account** — Users sign up once with a unique username and can switch between **Hiring (Buyer)** and **Working (Seller)** modes from the same account.
- **Admin (Staff)** — Manage client and freelancer accounts, maintain the shared AI skills and services catalog, monitor projects and proposals, confirm or decline recorded payments, and resolve disputes.
- **Manager** — View live reports on monthly confirmed revenue, project counts by status and AI service, client activity, and freelancer ratings.

## Project Structure

- `src/AiFreelanceHub.Web` — ASP.NET Core Razor Pages web application
- `db/` — SQL Server `schema/`, `objects/`, `seed/`, and `verification/` scripts
- `scripts/` — Local database initialization script
- `tools/AiFreelanceHub.LocalAccountSeeder` — Local demonstration account seeder
- `tests/AiFreelanceHub.Web.Tests` — Automated authentication, authorization, and connection tests

## Run Locally

Prerequisites: **.NET 10 SDK**, **SQL Server LocalDB** (or SQL Server Express), and **`sqlcmd`**.

```powershell
sqllocaldb start MSSQLLocalDB
./scripts/Initialize-LocalDatabase.ps1
$env:ConnectionStrings__DefaultConnection = 'Server=(localdb)\MSSQLLocalDB;Database=SkillCircuit_Dev;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
```

Seed the local demonstration accounts (set any local password of 12+ characters):

```powershell
$env:SkillCircuit__SeedPassword = [System.Net.NetworkCredential]::new('', (Read-Host 'Local test password (12+ characters)' -AsSecureString)).Password
dotnet run --project tools/AiFreelanceHub.LocalAccountSeeder -- --integration
Remove-Item Env:SkillCircuit__SeedPassword
```

Start the application:

```powershell
dotnet run --project src/AiFreelanceHub.Web --launch-profile https
```

Open `http://localhost:5228` (or `https://localhost:7140`). You can inspect the live database in **SSMS 22** by connecting to `(localdb)\MSSQLLocalDB` (`SkillCircuit_Dev`).

### Demo Accounts

Sign in with either username or email using the password you entered during seeding:

| Role | Username | Email |
| --- | --- | --- |
| Buyer (Client) | `client01`, `client02` | `client01@example.com`, `client02@example.com` |
| Seller (Freelancer) | `freelancer01`, `freelancer02` | `freelancer01@example.com`, `freelancer02@example.com` |
| Admin (Staff) | `admin01` | `admin01@example.test` |
| Manager | `manager01` | `manager01@example.test` |

## Tests

```powershell
dotnet test AiFreelanceHub.slnx
```

SQL verification scripts are available in `db/verification/` and can be executed in order against a fresh seeded test database.
