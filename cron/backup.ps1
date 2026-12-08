#Requires -Version 5.1
<#
    backup.ps1 - Weekly backup job (Windows)

    Windows counterpart of cron/backup.sh. A thin scheduled-job wrapper: the
    real work, and its logging, lives in tools/backup-projects.ps1, and
    run-job.ps1 records the start and exit code.

    Run by the Task Scheduler entry registered by tools/setup-cron.ps1.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'

# Shared cron.log and Log - see lib.ps1
. (Join-Path $PSScriptRoot 'lib.ps1')

# tools\ sits next to cron\ in the chezmoi source and in any clone, so this
# always runs the backup that belongs with this job.
$BACKUP_SCRIPT = Join-Path (Split-Path $PSScriptRoot -Parent) 'tools\backup-projects.ps1'

# Distinguish "script is missing" from "backup ran and failed" - the bash side
# lacked this, which is how a wrong path went unnoticed for weeks.
if (-not (Test-Path $BACKUP_SCRIPT)) {
    Log "ERROR: Backup script not found at $BACKUP_SCRIPT"
    exit 1
}

& $BACKUP_SCRIPT backup
exit $LASTEXITCODE
