<#
    lib.ps1 - Shared logging for the Windows cron jobs

    Dot-source from a job script. Every job appends to ONE file,
    ~/.local/state/dotfiles/cron.log, tagging each line with the job name so
    the whole history reads in order:

        [2026-12-08 14:32:42] [cleanup] === Starting weekly cleanup ===

    The tag is $CronJob if set, else $env:DOTFILES_CRON_JOB (set by
    run-job.ps1), else the calling script's base name.
#>

$LogDir = if ($env:XDG_STATE_HOME) {
    Join-Path $env:XDG_STATE_HOME 'dotfiles'
} else {
    Join-Path $HOME '.local\state\dotfiles'
}
$LogFile = Join-Path $LogDir 'cron.log'

if (-not $CronJob) { $CronJob = $env:DOTFILES_CRON_JOB }
if (-not $CronJob) {
    $CronJob = [System.IO.Path]::GetFileNameWithoutExtension($MyInvocation.PSCommandPath)
}

if (-not (Test-Path $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

function Log([string]$Message) {
    $line = "[{0}] [{1}] {2}{3}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'),
        $CronJob, $Message, [Environment]::NewLine

    # Missed runs all fire together after a resume, so several jobs can hit
    # the file at the same instant. Retry briefly instead of dropping a line.
    for ($i = 0; $i -lt 20; $i++) {
        try {
            [System.IO.File]::AppendAllText($LogFile, $line)
            break
        } catch [System.IO.IOException] {
            Start-Sleep -Milliseconds 50
        }
    }
    Write-Verbose $line.TrimEnd()
}
