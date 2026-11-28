# MONOVA server

ASP.NET Core (.NET 10) API with PostgreSQL. It is the official copy of the customer book; phones keep an offline copy and sync with it.

Status: **customer book sync is built and tested on the code level.** The phone side (outbox and pull) is not built yet. Not deployed.

## Layout

- `db/001_init.sql`: database schema (customers, bills, payments, edit history, change log, applied events). Migrations run once each at start-up.
- `src/MonovaServer/`: API. `Db.cs` (connection and migrations), `Sync.cs` (push, pull, rules), `Program.cs` (endpoints).
- `scripts/smoke-test.ps1`: checks the sync rules against a running server.

## Endpoints

| Method | Path | Purpose |
|---|---|---|
| GET | `/health` | Checks the database connection |
| GET | `/v1/me` | Shows the signed-in owner id |
| POST | `/v1/sync/push` | Sends a list of changes (`events`, at most 200). Each result is `applied`, `duplicate`, `conflict` or `rejected` |
| GET | `/v1/sync/pull?after=<cursor>&limit=<n>` | Returns changes after the cursor, with the new cursor |

Sign-in: the app sends its Firebase ID token as `Authorization: Bearer <token>`. The token is checked against Firebase project `monova-7516a`. No token, no access.

Sync rules (see `Sync.cs`):
- The same event id twice is ignored, so retries after a lost reply are safe.
- A change is applied only when the phone saw the latest version. Otherwise it is a `conflict` and the server keeps its own record.
- A bill or payment for a customer the server does not have is `rejected`. So is a negative amount.
- Edits are only added, never changed. A reason needs at least 8 letters.
- Deletes are marked (`deleted = true`), not removed.

## Set up the local database (once)

This laptop has PostgreSQL 17 running on port **5433**. Connect as the superuser with the password you set during install (for example through pgAdmin or `psql -h localhost -p 5433 -U postgres`), then run:

```sql
CREATE ROLE monova_app LOGIN PASSWORD '<choose a strong password>';
CREATE DATABASE monova OWNER monova_app;
```

Keep the password out of files. Set it for the session only:

```powershell
$env:MONOVA_DB = "Host=localhost;Port=5433;Database=monova;Username=monova_app;Password=<password>"
```

## Run and test locally

```powershell
cd server\src\MonovaServer
dotnet run --urls http://localhost:5080
```

In a second window:

```powershell
powershell -ExecutionPolicy Bypass -File server\scripts\smoke-test.ps1
```

Expected: 12 checks, all PASS. The development profile accepts the `X-Dev-Owner` header. That header is off outside Development.

## Oracle Cloud Always Free (production host, to do)

Manual steps (you do these in Oracle's console; I cannot create the account):

1. Create an Oracle Cloud account. The sign-up asks for a card for verification. Choose the home region close to your users.
2. Create a compute instance: **Ampere (Arm) VM.Standard.A1.Flex**, Ubuntu LTS, up to 4 OCPU and 24 GB (Always Free limits). Save the SSH key.
3. Open only ports 22 (your IP) and 443 in the instance's network security list.
4. On the VM: install PostgreSQL 17, create the `monova` database and `monova_app` role as above, and keep PostgreSQL listening on localhost only.
5. Install the .NET 10 runtime, publish the API (`dotnet publish -c Release -r linux-arm64 --self-contained false`), run it as a systemd service with `MONOVA_DB` in its environment file.
6. Put a reverse proxy with HTTPS in front (for example Caddy with a domain name you own). Plain HTTP is not acceptable for customer data.
7. Back up the database every day (`pg_dump`) to a second place that is not this VM. Test one restore before go-live.
8. Check the health endpoint from outside: `https://<your domain>/health`.

Oracle may reclaim an instance that stays idle for a long time; the API traffic from phones keeps it busy, but check Oracle's current Always Free rules before relying on it.

## Before any real data

- Approve storing customer and money records on this server (decision pending).
- Decide the owner account rules and account deletion (Play Store requirement).
- Deploy only after the smoke test passes against the deployed server.
