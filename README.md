# Skill Circuit

Skill Circuit is an AI projects and services marketplace. Clients post projects, review bids, and choose a freelancer. Freelancers manage their skills and services, submit proposals, and track assignments. Staff manage the catalog and review accounts, recorded payments, and disputes. Managers can view the reports.

## Run the full app locally

The team uses .NET 10, SQL Server, and Razor Pages. On Windows, the quickest setup uses SQL Server Express LocalDB and the `sqlcmd` command-line tool. Run the following from the repository root in PowerShell.

```powershell
sqllocaldb start MSSQLLocalDB
./scripts/Initialize-LocalDatabase.ps1
$env:ConnectionStrings__DefaultConnection = 'Server=(localdb)\MSSQLLocalDB;Database=SkillCircuit_Dev;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
dotnet dev-certs https --trust
dotnet run --project src/AiFreelanceHub.Web --launch-profile https
```

Open the HTTPS URL shown by the app. The database installer creates a fresh database and runs the schema, SQL objects, and sample data in order. It refuses to overwrite a database. To use an existing local SQL Server Express instance, pass its name with `-Server` and set the same instance and database in your connection string. The certificate-trust options above are for local development.

## Enable demonstration accounts

Public registration supports Client and Freelancer accounts. Staff and Manager roles are provisioned separately. To enable the existing sample profiles and add local staff accounts, stop the app or open another PowerShell session with the same connection string, then run:

```powershell
$env:SkillCircuit__SeedPassword = [System.Net.NetworkCredential]::new('', (Read-Host 'Local test password (12+ characters)' -AsSecureString)).Password
dotnet run --project tools/AiFreelanceHub.LocalAccountSeeder -- --integration
Remove-Item Env:SkillCircuit__SeedPassword
```

| Portal | Local test account |
| --- | --- |
| Client | `client01@example.com` or `client02@example.com` |
| Freelancer | `freelancer01@example.com` or `freelancer02@example.com` |
| Staff | `admin01@example.test` |
| Manager | `manager01@example.test` |

Sign in with the password you entered. The app records payment entries and staff confirmations in SQL Server for the coursework workflow.

## Verify

- Run `dotnet test AiFreelanceHub.slnx`.
- Run the SQL in `db/verification/` in order on an isolated seeded test database. With legacy `sqlcmd`, use `-I` to enable `QUOTED_IDENTIFIER`.
- From the live homepage, use the client to post a project with a skill, find it and bid as the freelancer, accept as the client, and open the assignment. Record a payment, confirm it as staff, then complete the assignment and leave a review from each account. Check the confirmed amount in Manager reports.

The development-only `/app-demo` route is a browser-local UI preview. The homepage at `/` opens the SQL-backed application.
