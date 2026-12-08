#Requires -Version 5.1
<#
    git-maintenance.ps1 - Weekly git maintenance (Windows)

    Windows counterpart of cron/git-maintenance.sh. Runs `git gc` across the
    chezmoi source and the project directories. git.exe is a normal Windows
    executable, so this needs no shell of any kind.

    Run by the Task Scheduler entry registered by tools/setup-cron.ps1.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'

# Shared cron.log and Log - see lib.ps1
. (Join-Path $PSScriptRoot 'lib.ps1')

$ChezmoiDir = if ($env:XDG_DATA_HOME) {
    Join-Path $env:XDG_DATA_HOME 'chezmoi'
} else {
    Join-Path $HOME '.local\share\chezmoi'
}

$ConfigFile = if ($env:XDG_CONFIG_HOME) {
    Join-Path $env:XDG_CONFIG_HOME 'dotfiles\config.yaml'
} else {
    Join-Path $HOME '.config\dotfiles\config.yaml'
}

# The project folders are the ones backed up - backup.folders in config.yaml -
# so a folder added there gets maintained too. These are only the fallback.
$Folders = @('kidchenko', 'lambda3', 'jetabroad')
$yq = Get-Command yq -ErrorAction SilentlyContinue | Select-Object -First 1
if ($yq -and (Test-Path $ConfigFile)) {
    $f = & $yq.Source -r '.backup.folders[]?' $ConfigFile 2>$null |
         Where-Object { $_ -and $_ -ne 'null' }
    if ($f) { $Folders = @($f) }
}
$ProjectDirs = $Folders | ForEach-Object {
    if ([System.IO.Path]::IsPathRooted($_)) { $_ } else { Join-Path $HOME $_ }
}

function Invoke-RepoMaintenance {
    param([string]$Repo)

    if (-not (Test-Path (Join-Path $Repo '.git'))) { return }

    $name = Split-Path $Repo -Leaf
    Log "Maintaining $name..."

    $out = & $git.Source -C $Repo gc --auto --quiet 2>&1
    if ($LASTEXITCODE -eq 0) {
        Log "  $name : ok"
    } else {
        Log "  $name : FAILED (exit $LASTEXITCODE)"
        $out | ForEach-Object { Log "    $_" }
    }
}

Log "=== Starting weekly git maintenance ==="

$git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue |
       Select-Object -First 1
if (-not $git) {
    Log "ERROR: git not found"
    exit 1
}

Invoke-RepoMaintenance -Repo $ChezmoiDir

foreach ($dir in $ProjectDirs) {
    if (-not (Test-Path $dir)) {
        Log "Directory not found: $dir"
        continue
    }
    Log "Scanning: $dir"
    # One level deep, matching the sh version: these are containers of repos,
    # not repos themselves, and going deeper would hit nested repos.
    Get-ChildItem $dir -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        Invoke-RepoMaintenance -Repo $_.FullName
    }
}

Log "=== Weekly git maintenance finished ==="
