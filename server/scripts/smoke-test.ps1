# Checks the sync rules against a running server (development run, owner id sent in the X-Dev-Owner header).
# Start the server first, in another window:
#   $env:MONOVA_DB = "Host=localhost;Port=5433;Database=monova;Username=monova_app;Password=<password>"
#   cd server\src\MonovaServer ; dotnet run --urls http://localhost:5080
# Then run:  powershell -ExecutionPolicy Bypass -File server\scripts\smoke-test.ps1
param([string]$Base = "http://localhost:5080")

$ErrorActionPreference = "Stop"
$owner = "smoke-" + [guid]::NewGuid().ToString("N").Substring(0, 12)
$headers = @{ "X-Dev-Owner" = $owner }
$failures = 0

function Send-Events($events) {
    $body = @{ events = $events } | ConvertTo-Json -Depth 8
    return Invoke-RestMethod -Method Post -Uri "$Base/v1/sync/push" -Headers $headers -ContentType "application/json" -Body $body
}

function Check($name, [bool]$ok, $detail) {
    if ($ok) { Write-Host "PASS  $name" -ForegroundColor Green }
    else { Write-Host "FAIL  $name  $detail" -ForegroundColor Red; $script:failures++ }
}

$customerId = [guid]::NewGuid().ToString()
$billId = [guid]::NewGuid().ToString()
$paymentId = [guid]::NewGuid().ToString()
$customerEvent = [guid]::NewGuid().ToString()

$customer = @{
    eventId = $customerEvent; entity = "customer"; id = $customerId; baseVersion = 0; deleted = $false
    data = @{ name = "Ravi"; phone = "9848012345"; annualRatePercent = 24; interestMethod = "perBill"; creditMonths = 1; creditDays = 0; partyType = "customer"; iOwe = $false; compound = $false; noteBase64 = ""; noteCaption = "" }
}

# 1. A new customer is applied at version 1.
$r = Send-Events @($customer)
Check "new customer applied at version 1" ($r.results[0].status -eq "applied" -and $r.results[0].version -eq 1) ($r | ConvertTo-Json -Depth 5)

# 2. The same event sent again is ignored (safe retry).
$r = Send-Events @($customer)
Check "repeated event is a duplicate" ($r.results[0].status -eq "duplicate") ($r | ConvertTo-Json -Depth 5)

# 3. A bill for that customer is applied.
$bill = @{
    eventId = [guid]::NewGuid().ToString(); entity = "bill"; id = $billId; baseVersion = 0; deleted = $false
    data = @{ customerId = $customerId; date = "2026-01-05"; billerName = "Ravi"; description = "Urea 2 bags"; amountPaise = 100000; finalPaise = 100000; notes = "" }
}
$r = Send-Events @($bill)
Check "bill for an existing customer applied" ($r.results[0].status -eq "applied") ($r | ConvertTo-Json -Depth 5)

# 4. A bill for a customer the server does not have is rejected, not applied.
$orphan = @{
    eventId = [guid]::NewGuid().ToString(); entity = "bill"; id = [guid]::NewGuid().ToString(); baseVersion = 0; deleted = $false
    data = @{ customerId = [guid]::NewGuid().ToString(); date = "2026-01-05"; amountPaise = 100; finalPaise = 100 }
}
$r = Send-Events @($orphan)
Check "bill with unknown customer is rejected" ($r.results[0].status -eq "rejected") ($r | ConvertTo-Json -Depth 5)

# 5. A negative amount is rejected by the database rules.
$negative = @{
    eventId = [guid]::NewGuid().ToString(); entity = "bill"; id = [guid]::NewGuid().ToString(); baseVersion = 0; deleted = $false
    data = @{ customerId = $customerId; date = "2026-01-05"; amountPaise = -5; finalPaise = 100 }
}
$r = Send-Events @($negative)
Check "negative amount is rejected" ($r.results[0].status -eq "rejected") ($r | ConvertTo-Json -Depth 5)

# 6. An update based on an old version is a conflict, and the server keeps its own record.
$stale = @{
    eventId = [guid]::NewGuid().ToString(); entity = "customer"; id = $customerId; baseVersion = 0; deleted = $false
    data = @{ name = "Ravi K"; phone = ""; annualRatePercent = 18; interestMethod = "perBill"; creditMonths = 1; creditDays = 0; partyType = "customer"; iOwe = $false; compound = $false; noteBase64 = ""; noteCaption = "" }
}
$r = Send-Events @($stale)
Check "stale update is a conflict" ($r.results[0].status -eq "conflict" -and $r.results[0].serverVersion -eq 1) ($r | ConvertTo-Json -Depth 5)

# 7. The same update based on the current version is applied at version 2.
$fresh = $stale.Clone()
$fresh.eventId = [guid]::NewGuid().ToString()
$fresh.baseVersion = 1
$r = Send-Events @($fresh)
Check "update on the current version applied at version 2" ($r.results[0].status -eq "applied" -and $r.results[0].version -eq 2) ($r | ConvertTo-Json -Depth 5)

# 8. An edit with a short reason is rejected (the app asks for at least 8 letters).
$shortEdit = @{
    eventId = [guid]::NewGuid().ToString(); entity = "edit"; id = [guid]::NewGuid().ToString(); baseVersion = 0; deleted = $false
    data = @{ targetKind = "bill"; targetId = $billId; at = "2026-01-06T10:00:00Z"; reason = "typo"; before = "old"; after = "new" }
}
$r = Send-Events @($shortEdit)
Check "edit with a short reason is rejected" ($r.results[0].status -eq "rejected") ($r | ConvertTo-Json -Depth 5)

# 9. A valid edit is recorded in the history.
$edit = @{
    eventId = [guid]::NewGuid().ToString(); entity = "edit"; id = [guid]::NewGuid().ToString(); baseVersion = 0; deleted = $false
    data = @{ targetKind = "bill"; targetId = $billId; at = "2026-01-06T10:00:00Z"; reason = "Wrong amount written"; before = "old"; after = "new" }
}
$r = Send-Events @($edit)
Check "valid edit recorded" ($r.results[0].status -eq "applied") ($r | ConvertTo-Json -Depth 5)

# 10. Pull returns everything in order, with the latest customer version last.
$pull = Invoke-RestMethod -Method Get -Uri "$Base/v1/sync/pull?after=0&limit=500" -Headers $headers
$customerChanges = @($pull.changes | Where-Object { $_.entity -eq "customer" -and $_.id -eq $customerId })
$lastCustomer = $customerChanges | Select-Object -Last 1
Check "pull includes the bill and the edit" (@($pull.changes | Where-Object { $_.entity -eq "bill" }).Count -ge 1 -and @($pull.changes | Where-Object { $_.entity -eq "edit" }).Count -eq 1) ($pull | ConvertTo-Json -Depth 6)
Check "pull gives the latest customer (version 2, name Ravi K)" ($lastCustomer.version -eq 2 -and $lastCustomer.data.name -eq "Ravi K") ($lastCustomer | ConvertTo-Json -Depth 5)

# 11. Pulling from the cursor returns nothing new.
$again = Invoke-RestMethod -Method Get -Uri "$Base/v1/sync/pull?after=$($pull.cursor)&limit=500" -Headers $headers
Check "pull from the cursor returns nothing new" (@($again.changes).Count -eq 0) ($again | ConvertTo-Json -Depth 5)

# 12. A request without an owner is refused.
try {
    Invoke-RestMethod -Method Get -Uri "$Base/v1/sync/pull" | Out-Null
    Check "request without sign-in is refused" $false "it was accepted"
} catch {
    Check "request without sign-in is refused" ($_.Exception.Response.StatusCode.value__ -eq 401) $_.Exception.Message
}

Write-Host ""
if ($failures -eq 0) { Write-Host "All checks passed for owner $owner" -ForegroundColor Green }
else { Write-Host "$failures check(s) failed" -ForegroundColor Red; exit 1 }
