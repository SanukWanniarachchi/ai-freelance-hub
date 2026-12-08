# Vidumini backend and database handoff

## Integration contract

- **Account key:** `dbo.Accounts.AccountId INT IDENTITY(1,1)`.
- **Profile relationship proposal:** `dbo.Clients` and `dbo.Freelancers` each use their own `INT IDENTITY` key plus `AccountId INT NOT NULL UNIQUE` FK to Accounts. A Client role has one Client profile; a Freelancer role has one Freelancer profile; Admin and Manager have neither. The user selected this proposed contract for Step 00. Nahid's latest inspected branch still has no profile schema, so confirm it during integration; do not present it as an already-agreed teammate schema.
- **Login:** ASP.NET Core cookie authentication; `Microsoft.AspNetCore.Identity.PasswordHasher<AccountCredential>` password hashes; no ASP.NET Identity database or ORM.
- **Connection:** `ConnectionStrings:DefaultConnection`; connection factory `src/AiFreelanceHub.Web/Data/SqlConnectionFactory.cs`, namespace `AiFreelanceHub.Web.Data`. Keep the actual secret in user secrets or an untracked local configuration file.
- **Repository:** `src/AiFreelanceHub.Web/Authentication/SqlAccountRepository.cs`, using parameterized `Microsoft.Data.SqlClient` commands. It expects `Clients.AccountId` and `Freelancers.AccountId` to exist.

## Authentication and authorization

- Roles are exactly `Client`, `Freelancer`, `Admin`, `Manager`.
- Login page: `/Account/Login`; logout is a POST to `/Account/Logout` (Razor Pages antiforgery validation applies). Cookie is HTTP-only, HTTPS-only, same-site Lax, and expires after eight hours.
- Account ID is `ClaimTypes.NameIdentifier`; email is `ClaimTypes.Name`; role is `ClaimTypes.Role`.
- A Client gets `ClientId`; a Freelancer gets `FreelancerId`. Admin and Manager receive neither. Claims are read from the joined profile tables at sign-in and role/profile mismatches fail closed.
- `CurrentUserService` is in `src/AiFreelanceHub.Web/Authentication/CurrentUserService.cs`, namespace `AiFreelanceHub.Web.Authentication`. Inject it into a PageModel constructor and call `GetClientId()` or `GetFreelancerId()`. Missing, malformed, unauthenticated, and wrong-role claims throw `UnauthorizedAccessException`; never substitute ID 0 or accept an ID from a form.
- Authorization policies are registered in `Program.cs`: `ClientOnly`, `FreelancerOnly`, `AdminOnly`, `ManagerOnly`. `/Workspace` requires authentication; `/Admin` and `/Management` folders require their respective roles. Use `[Authorize(Policy = "ClientOnly")]` or page conventions for new feature folders.
- Example owner-scoped read:

```csharp
var clientId = currentUser.GetClientId();
await using var connection = connectionFactory.CreateConnection();
await connection.OpenAsync(cancellationToken);
await using var command = new SqlCommand(
    "SELECT ProjectId, Title FROM dbo.Projects WHERE ProjectId = @ProjectId AND ClientId = @ClientId;",
    connection);
command.Parameters.Add("@ProjectId", SqlDbType.Int).Value = projectId;
command.Parameters.Add("@ClientId", SqlDbType.Int).Value = clientId;
```

The ownership predicate belongs in the query that loads or mutates the row. A role check or hidden button by itself is not an ownership check.

## Payments contract

`dbo.Payments` columns: `PaymentId INT IDENTITY` PK, `AssignmentId INT` FK, `Amount DECIMAL(12,2)`, `CurrencyCode CHAR(3)` (`LKR`), `Status NVARCHAR(20)` (`Pending`, `Confirmed`, `Failed`), and `PaidAt DATETIME2(0)` defaulted in UTC. `Status` and `PaidAt` intentionally match Dulen's existing `vw_MonthlyConfirmedPayments` on `origin/feature/dulen-workspace-reviews`.

- Install table: `db/schema/04-payments.sql` after Kalpana's Assignments table.
- Function: `dbo.fn_GetOutstandingBalance(@AssignmentId INT) RETURNS DECIMAL(12,2)` in `db/objects/04-outstanding-balance.sql`. It returns NULL when the assignment does not exist. Only Confirmed payments are subtracted.
- Trigger: `dbo.trg_Payments_PreventOverpayment` in `db/objects/04-prevent-payment-overpayment.sql`; error `54001` for an overpayment. It serializes affected writes on the Assignment parent row and evaluates all affected IDs, including old and new IDs for updates.
- Run SQL object scripts after the payment and assignment tables. Seed is `db/seed/04-payments-sample.sql`; verification is `db/verification/04-payments-verify.sql`.
- `dbo.trg_Assignments_ProtectConfirmedPayments` (error 54002) also guards amount edits: it rejects a new `AgreedAmount` below confirmed payment totals and uses the parent assignment lock. This permits safe changes above the confirmed total; the amount need not be fully immutable.
- `tools/AiFreelanceHub.LocalAccountSeeder` creates 10 synthetic accounts and profile fixture rows only in the exact isolated local database. It generates random one-time passwords and ASP.NET Core hashes locally, displays passwords once to the invoking console, and stores none in source. Never reuse or commit those passwords.

## Installation and checks

1. Tables in order `00 Accounts`, `01 profiles/catalog`, `02 projects`, `03 proposals/assignments`, `04 payments`, `05 reviews`.
2. Install table-dependent SQL objects after their required tables; install Dulen's monthly payment view after `Payments`.
3. Seed prerequisite tables first, then payments/reviews. The payment seed needs six real assignments and an empty Payments table; five receive two synthetic records and one stays unpaid.
4. Execute account and payment verification only in a disposable local database. On 7 December 2026 the scripts were run against `AiFreelanceHub_Vidumini_Test_20261207` on the `SQLEXPRESS01` instance. The verification scripts are `db/verification/00-accounts-verify.sql` and `db/verification/04-payments-verify.sql`.
5. To reproduce the concurrent test in SSMS, use a local assignment with a known remaining balance. Hold the first confirmed-payment transaction open in session A, submit a competing write in session B, then commit A. The second write should resume and fail with 54001. Verify the resulting rows and balance. Never run this against a shared database.

**Environment result:** SQL Server 2025 Express instances `SQLEXPRESS` and `SQLEXPRESS01` are installed and running. `SQLEXPRESS` contains unrelated user databases and was not used; `SQLEXPRESS01` was selected because it had no user databases. LocalDB's registry configuration was inaccessible in this session, but named-instance SQL connections worked using `sqlcmd -C` (the local instance uses a development certificate). The isolated test DB is `AiFreelanceHub_Vidumini_Test_20261207`; it contains temporary dependency fixtures and must not be treated as a team integration database. The app uses Windows integrated security and `ConnectionStrings:DefaultConnection`.

**Executed results:** 10 account rows (3 Client, 3 Freelancer, 2 Admin, 2 Manager) and payment seed records were verified. Account invalid-role/status/hash/email tests passed. Payment balance, FK/amount/status, overpayment, amount/status updates, multi-row, rollback and assignment-amount guard checks passed. A pair of competing local writes produced one commit and one 54001 rejection. Backend tests: 41 passed, 0 failed, 0 skipped. Solution build: 0 warnings, 0 errors. Runtime: all four seeded roles signed in, invalid credentials were rejected, logout removed the auth cookie, and the Data Protection key was stored under the user profile with Windows DPAPI.

## Messages ready to send

### To Nahid — account schema

> I added Step 00 with `dbo.Accounts.AccountId INT IDENTITY(1,1)`. Please put `AccountId INT NOT NULL UNIQUE` on each Client/Freelancer profile as an FK to Accounts. Each role has one matching profile; Admin/Manager have none. Keep your profile IDs as `INT IDENTITY`. My login query expects `Clients.AccountId`, `Freelancers.AccountId`, plus each profile's existing `ClientId`/`FreelancerId`. Please flag any conflict before integrating.

### To Kalpana — ownership and assignment dependency

> Payment work is implemented against the confirmed `dbo.Assignments(AssignmentId INT PRIMARY KEY, ProjectId, ProposalId, AgreedAmount DECIMAL(12,2), AssignedAt DATETIME2)` contract. The payment trigger locks affected Assignment rows while checking confirmed totals. I also added `dbo.trg_Assignments_ProtectConfirmedPayments` (error 54002), which prevents lowering `AgreedAmount` below confirmed totals using the same parent lock. No further decision about amount immutability is needed for the tested integrity rule.

### To Dulen — payment integration

> I aligned the payment table to your existing monthly view: `dbo.Payments.Status` and `dbo.Payments.PaidAt`, plus `PaymentId`, `AssignmentId`, `Amount`, and `CurrencyCode`. Status values are `Pending`, `Confirmed`, `Failed`. Install your view after Step 04 and use `dbo.fn_GetOutstandingBalance(@AssignmentId INT)` for balances.

### To Kalpana — backend helper details

> The shared implementation is in `AiFreelanceHub.Web.Authentication.CurrentUserService` at `src/AiFreelanceHub.Web/Authentication/CurrentUserService.cs`: `GetClientId()` and `GetFreelancerId()`. It accepts only signed-in users with the matching role and a positive server-issued claim. Login reads profile IDs from the database; Admin/Manager get no fabricated profile IDs. Inject `CurrentUserService` into a PageModel and use its ID in a parameterized ownership predicate. SQL is accessed through `AiFreelanceHub.Web.Data.ISqlConnectionFactory` / `SqlConnectionFactory`, configured by `ConnectionStrings:DefaultConnection`. `/Workspace` requires a login; role policies `ClientOnly`, `FreelancerOnly`, `AdminOnly`, `ManagerOnly` are registered in `Program.cs`. The account query expects `Clients.AccountId` and `Freelancers.AccountId`.
