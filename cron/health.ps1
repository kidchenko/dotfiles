#Requires -Version 5.1
<#
    health.ps1 - Daily health check (Windows)

    Windows counterpart of cron/health.sh: runs tools/doctor.ps1 -Quick and
    exits non-zero when it finds failures, so run-job.ps1 logs the day as
    FAILED. Only warnings, failures and the summary are logged - the full
    report is one `dotfiles doctor` away.

    Run by the Task Scheduler entry registered by tools/setup-cron.ps1.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'

# Shared cron.log and Log - see lib.ps1
. (Join-Path $PSScriptRoot 'lib.ps1')

$DOCTOR_SCRIPT = Join-Path (Split-Path $PSScriptRoot -Parent) 'tools\doctor.ps1'
if (-not (Test-Path $DOCTOR_SCRIPT)) {
    Log "ERROR: Doctor script not found at $DOCTOR_SCRIPT"
    exit 1
}

Log "=== Starting daily health check ==="

# doctor reports through Write-Host, i.e. the information stream (6)
& $DOCTOR_SCRIPT -Quick 6>&1 |
    ForEach-Object { "$_".Trim() } |
    Where-Object { $_ -match '^\[(warn|FAIL)\]|passed, \d+ warnings' } |
    ForEach-Object { Log "  $_" }
$code = $LASTEXITCODE

Log "=== Health check finished ==="
exit $code
