#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
    update.ps1 - Weekly package upgrade (Windows)

    Windows counterpart of cron/update.sh. That script is hardcoded to
    /opt/homebrew/bin/brew and exits 1 on any machine without Homebrew, so it
    can never do useful work here - this uses Chocolatey instead.

    Run by the Task Scheduler entry registered by tools/setup-cron.ps1, which
    reads the -RunAsAdministrator above and registers the task with "Run with
    highest privileges". Started unelevated anyway, PowerShell refuses to run
    it and run-job.ps1 logs that as a failure.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'

# Shared cron.log and Log - see lib.ps1
. (Join-Path $PSScriptRoot 'lib.ps1')

Log "=== Starting weekly package upgrade ==="

$choco = Get-Command choco -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $choco) {
    Log "ERROR: Chocolatey not found"
    exit 1
}

# powershell-core is left out: this job runs inside pwsh, and its installer
# closes every running pwsh - including this one, mid-upgrade. PowerShell
# keeps itself current through its own updater instead.
$output = & $choco.Source upgrade all -y --no-progress --except=powershell-core 2>&1
$output | ForEach-Object { Log "  $_" }

if ($LASTEXITCODE -eq 0) {
    Log "Package upgrade completed successfully"
} else {
    Log "ERROR: choco upgrade failed (exit $LASTEXITCODE)"
    exit 1
}

Log "=== Weekly package upgrade finished ==="
