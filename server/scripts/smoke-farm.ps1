# Checks the farm record sync rules against a running server (development run, owner id in the X-Dev-Owner header).
# Start the server first, in another window (same as smoke-test.ps1):
#   $env:MONOVA_DB = "Host=localhost;Port=5433;Database=monova;Username=monova_app;Password=<password>"
#   cd server\src\MonovaServer ; dotnet run --urls http://localhost:5080
# Then run:  powershell -ExecutionPolicy Bypass -File server\scripts\smoke-farm.ps1
param([string]$Base = "http://localhost:5080")

$ErrorActionPreference = "Stop"
$owner = "farm-" + [guid]::NewGuid().ToString("N").Substring(0, 12)
$headers = @{ "X-Dev-Owner" = $owner }
$failures = 0
$zero = "00000000-0000-0000-0000-000000000000"

function Send-Events($events) {
    $body = @{ events = $events } | ConvertTo-Json -Depth 8
    return Invoke-RestMethod -Method Post -Uri "$Base/v1/sync/push" -Headers $headers -ContentType "application/json" -Body $body
}

function Check($name, [bool]$ok, $detail) {
    if ($ok) { Write-Host "PASS  $name" -ForegroundColor Green }
    else { Write-Host "FAIL  $name  $detail" -ForegroundColor Red; $script:failures++ }
}

function FarmEvent($key, $kind, $base, $deleted, $record) {
    return @{
        eventId = [guid]::NewGuid().ToString(); entity = "farm"; id = $zero; baseVersion = $base; deleted = $deleted
        data = @{ kind = $kind; key = $key; record = $record }
    }
}

$key = "customer:f1"

# 1. A new farm customer is applied at version 1.
$r = Send-Events @(FarmEvent $key "customer" 0 $false @{ id = "f1"; name = "Ramesh" })
Check "new farm record applied at version 1" ($r.results[0].status -eq "applied" -and $r.results[0].version -eq 1) ($r | ConvertTo-Json -Depth 5)

# 2. A change based on an old version is a conflict, and nothing is overwritten.
$r = Send-Events @(FarmEvent $key "customer" 0 $false @{ id = "f1"; name = "Stale" })
Check "stale change is a conflict (server version 1)" ($r.results[0].status -eq "conflict" -and $r.results[0].serverVersion -eq 1) ($r | ConvertTo-Json -Depth 5)

# 3. A change based on version 1 is applied at version 2.
$r = Send-Events @(FarmEvent $key "customer" 1 $false @{ id = "f1"; name = "Ramesh Kumar" })
Check "change on the latest version applied at version 2" ($r.results[0].status -eq "applied" -and $r.results[0].version -eq 2) ($r | ConvertTo-Json -Depth 5)

# 4. Pull brings the farm record back, with the latest name and its key.
$pull = Invoke-RestMethod -Method Get -Uri "$Base/v1/sync/pull?after=0&limit=500" -Headers $headers
$farm = @($pull.changes | Where-Object { $_.entity -eq "farm" }) | Select-Object -Last 1
Check "pull gives the latest farm record" ($farm.data.key -eq $key -and $farm.data.record.name -eq "Ramesh Kumar" -and $farm.version -eq 2) ($farm | ConvertTo-Json -Depth 6)

# 5. A delete on the latest version is applied and pulled as deleted.
$r = Send-Events @(FarmEvent $key "customer" 2 $true $null)
Check "delete on the latest version applied" ($r.results[0].status -eq "applied" -and $r.results[0].version -eq 3) ($r | ConvertTo-Json -Depth 5)
$pull = Invoke-RestMethod -Method Get -Uri "$Base/v1/sync/pull?after=$($pull.cursor)&limit=500" -Headers $headers
$gone = @($pull.changes | Where-Object { $_.entity -eq "farm" }) | Select-Object -Last 1
Check "pull shows the farm record as deleted" ($gone.deleted -eq $true -and $gone.version -eq 3) ($gone | ConvertTo-Json -Depth 6)

# 6. An unknown record kind is refused and not stored.
$r = Send-Events @(FarmEvent "bogus:1" "bogus" 0 $false @{ id = "1" })
Check "unknown farm kind is rejected" ($r.results[0].status -eq "rejected") ($r | ConvertTo-Json -Depth 5)

Write-Host ""
if ($failures -eq 0) { Write-Host "All farm checks passed for owner $owner" -ForegroundColor Green }
else { Write-Host "$failures farm check(s) failed" -ForegroundColor Red; exit 1 }
