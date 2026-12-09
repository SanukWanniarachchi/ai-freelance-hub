# Skill Circuit

Skill Circuit is an AI projects and services marketplace. Users create a single marketplace account with a username and can switch between **Hiring (Buyer)** and **Working (Seller)** modes at any time. Buyers post projects, review bids, and hire specialists. Sellers manage their skills and services, submit proposals, and track assignments. Staff manage accounts, the AI catalog, payments, and disputes. Managers view live executive reports.

## Run the full app locally

The team uses .NET 10, SQL Server, and Razor Pages. On Windows, the quickest setup uses SQL Server Express LocalDB and the `sqlcmd` command-line tool. Run the following from the repository root in PowerShell.

```powershell
sqllocaldb start MSSQLLocalDB
./scripts/Initialize-LocalDatabase.ps1
$env:ConnectionStrings__DefaultConnection = 'Server=(localdb)\MSSQLLocalDB;Database=SkillCircuit_Dev;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
dotnet run --project src/AiFreelanceHub.Web --launch-profile https
```

Open `http://localhost:5228` (or `https://localhost:7140` if your local dev certificate is trusted via `dotnet dev-certs https --trust`). The database installer creates a fresh database (`SkillCircuit_Dev`) and runs the schema, SQL objects, and sample data in order. It refuses to overwrite an existing database. To inspect the database in **SSMS 22**, connect with Windows Authentication to `(localdb)\MSSQLLocalDB` (or pass `-Server '.\SQLEXPRESS01'` to install on SQL Server Express).

## Enable demonstration accounts

Public registration creates one marketplace account with a unique username and lets the user start as a Buyer, Seller, or Both (and activate the other mode later in one step). Staff and Manager accounts are provisioned separately. To enable the seeded demonstration logins, run:

```powershell
$env:SkillCircuit__SeedPassword = [System.Net.NetworkCredential]::new('', (Read-Host 'Local test password (12+ characters)' -AsSecureString)).Password
dotnet run --project tools/AiFreelanceHub.LocalAccountSeeder -- --integration
Remove-Item Env:SkillCircuit__SeedPassword
```

| Portal | Username | Email |
| --- | --- | --- |
| Buyer (Client) | `client01` or `client02` | `client01@example.com` or `client02@example.com` |
| Seller (Freelancer) | `freelancer01` or `freelancer02` | `freelancer01@example.com` or `freelancer02@example.com` |
| Staff (Admin) | `admin01` | `admin01@example.test` |
| Manager | `manager01` | `manager01@example.test` |

Sign in with either your username or email and the password you entered.

## Verify

- Run `dotnet test AiFreelanceHub.slnx`.
- Run the SQL scripts in `db/verification/` in order on an isolated seeded test database. With legacy `sqlcmd`, use `-I` to enable `QUOTED_IDENTIFIER`.
- From the live homepage, create a single account with a username or sign in as `client01`, post a project with a required skill, switch to or sign in as a seller to bid, accept the bid as the buyer, record a payment, confirm it as `admin01`, complete the assignment, leave both reviews, and check the confirmed total in `manager01` reports.

The development-only `/app-demo` route is a browser-local UI preview. The homepage at `/` opens the SQL-backed application.
