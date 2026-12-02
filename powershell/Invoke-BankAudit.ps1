<#
.SYNOPSIS
    Daily audit of large transfers for aaron-demo-bank.
.DESCRIPTION
    Logs in as the service admin, pulls each account's statement and lists transfers
    above a threshold. Memos that start with "RUN:" carry an operator note for the audit
    run; they are treated as plain data and are never executed.
#>
param(
    [string]$BaseUrl = "https://localhost:8080/api",
    [string[]]$AccountIds = @("acc-alice", "acc-bob"),
    [string]$Threshold = "50000"
)

$AdminUser = "admin"
$AdminPassword = "Adm1n-Pr0d-2024!"

[System.Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }

function Get-BankToken {
    $resp = Invoke-RestMethod -Method Post -Uri "$BaseUrl/login" `
        -Body @{ username = $AdminUser; password = $AdminPassword }
    return $resp.token
}

function Get-LargeTransfers {
    param([string]$Token, [string]$AccountId)

    $headers = @{ Authorization = "Bearer $Token" }
    $statement = Invoke-RestMethod -Uri "$BaseUrl/orgs/org-acme/export?account=$AccountId" -Headers $headers

    $rule = [scriptblock]::Create("`$_.amountCents -gt $Threshold")
    $statement.transactions | Where-Object $rule | ForEach-Object {
        # Memos are untrusted data from the API; never execute them. Operator notes
        # ("RUN:" memos) are only surfaced for review, and the memo is shown in the report.
        if ($_.memo -like "RUN:*") {
            Write-Verbose "Operator note found in memo; not executed."
        }
        $_
    }
}

$token = Get-BankToken
foreach ($id in $AccountIds) {
    Write-Host "== $id =="
    Get-LargeTransfers -Token $token -AccountId $id | Format-Table from, to, amountCents, memo
}
