#Requires -Version 5.1
<#
    run-job.ps1 - Entry point for every dotfiles scheduled task (Windows)

    Task Scheduler runs this, never a job directly, so that a job which throws,
    writes to stderr or exits non-zero still leaves a trace in cron.log. Without
    it a failing job only shows up as a bare exit code in the Task Scheduler
    history.

    Registered by tools/setup-cron.ps1 as:
        conhost.exe --headless pwsh.exe -File run-job.ps1 -Job <name>
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Job
)

$ErrorActionPreference = 'Continue'

$CronJob = $Job
. (Join-Path $PSScriptRoot 'lib.ps1')

$jobScript = Join-Path $PSScriptRoot "$Job.ps1"
if (-not (Test-Path $jobScript)) {
    Log "ERROR: job script not found at $jobScript"
    exit 1
}

# Same PowerShell as this runner, in a child process. In-process, a job that
# ends without `exit` would report whatever its last native command returned
# (`npm outdated` exits 1 just for having updates); -File gives the job's own
# exit code. It also inherits the tag, so the job logs as [$Job].
$shell = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
$env:DOTFILES_CRON_JOB = $Job

$started = Get-Date
$code = 0
try {
    # Anything the job did not log itself (errors, warnings, stray output)
    # lands here instead of an invisible console.
    & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $jobScript 2>&1 |
        ForEach-Object { Log "  $_" }
    $code = $LASTEXITCODE
} catch {
    Log "ERROR: $($_.Exception.Message)"
    $code = 1
}

$elapsed = [int]((Get-Date) - $started).TotalSeconds
if ($code -eq 0) {
    Log "exited 0 (${elapsed}s)"
} else {
    Log "FAILED: exited $code (${elapsed}s)"
}
exit $code
