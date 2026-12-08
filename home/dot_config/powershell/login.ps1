# Chezmoi source directory (where dotfiles are managed)
$DOTFILES_DIR = if ($env:XDG_DATA_HOME) {
    Join-Path $env:XDG_DATA_HOME "chezmoi"
} else {
    Join-Path $HOME ".local/share/chezmoi"
}

$Hour = (Get-Date).Hour
$Name = "Jose"
$Theme = "robbyrussell"

If ($Hour -lt 12) {"Good Morning $Name!"}

ElseIf ($Hour -gt 16) {"Good Evening $Name!"}

Else {"Good Afternoon $Name!"; }

# Allow remote execution. Only written when it actually differs - this is a
# registry write, and doing it unconditionally costs time on every shell start.
if (!($IsMacOS) -and (Get-ExecutionPolicy -Scope CurrentUser) -ne 'Bypass') {
    Set-ExecutionPolicy Bypass -Scope CurrentUser -Force -ErrorAction SilentlyContinue;
}

# use tls 1.2
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072;

# oh-my-posh resolves a bare theme name against its built-in themes. Prefer that
# over $env:POSH_THEMES_PATH: the Chocolatey/MSIX install never sets that
# variable, so the old interpolation produced "/robbyrussel.omp.json" and the
# prompt rendered CONFIG NOT FOUND.
$ThemeArg = $Theme
if ($env:POSH_THEMES_PATH) {
    $ThemeFile = Join-Path $env:POSH_THEMES_PATH "$Theme.omp.json"
    if (Test-Path $ThemeFile) { $ThemeArg = $ThemeFile }
}

# `oh-my-posh init pwsh` only prints a three-statement stub: a fresh
# POSH_SESSION_ID, POSH_CONFIG, and a call to the init script oh-my-posh
# already caches on disk. Starting the exe just to print that costs ~180 ms
# per shell, so its two paths are kept here and the stub is replayed. It is
# regenerated when the theme changes or either file is gone - an oh-my-posh
# upgrade does exactly that, since both paths carry its version.
$PoshCacheFile = [System.IO.Path]::Combine(
    $(if ($env:XDG_CACHE_HOME) { $env:XDG_CACHE_HOME } else { [System.IO.Path]::Combine($HOME, '.cache') }),
    'oh-my-posh', 'pwsh-init.txt')
$Posh = if ([System.IO.File]::Exists($PoshCacheFile)) { [System.IO.File]::ReadAllLines($PoshCacheFile) }
$PoshValid = $Posh.Count -eq 3 -and $Posh[0] -eq $ThemeArg -and
             [System.IO.File]::Exists($Posh[1]) -and [System.IO.File]::Exists($Posh[2])
if (-not $PoshValid) {
    $Posh = $null
    if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
        $PoshStub = (oh-my-posh init pwsh --config $ThemeArg) -join "`n"
        if ($PoshStub -match "POSH_CONFIG = '([^']+)'.*& '([^']+)'") {
            $Posh = $ThemeArg, $Matches[1], $Matches[2]
            [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($PoshCacheFile))
            [System.IO.File]::WriteAllLines($PoshCacheFile, [string[]]$Posh)
        } else {
            # A stub this doesn't recognise (oh-my-posh changed its output):
            # run it as-is rather than guess, and cache nothing.
            $PoshStub | Invoke-Expression
        }
    }
}
if ($Posh) {
    $env:POSH_SESSION_ID = [guid]::NewGuid().ToString()
    $env:POSH_CONFIG = $Posh[1]
    & $Posh[2]
}

# enable AWS command completion
# https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-completion.html
Register-ArgumentCompleter -Native -CommandName aws -ScriptBlock {
    param($commandName, $wordToComplete, $cursorPosition)
        $env:COMP_LINE=$wordToComplete
        if ($env:COMP_LINE.Length -lt $cursorPosition){
            $env:COMP_LINE=$env:COMP_LINE + " "
        }
        $env:COMP_POINT=$cursorPosition
        aws_completer.exe | ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
        Remove-Item Env:\COMP_LINE
        Remove-Item Env:\COMP_POINT
}

# Check for dotfiles updates - mirrors tools/update.sh on the Zsh side: it asks
# before applying anything, and it asks every time the branch is behind. Never
# applies unasked; this used to run `chezmoi update` inline on every shell start,
# rewriting files mid-session without consent.
#
# Must stay last. -Watch wraps whatever prompt is in effect, and oh-my-posh
# installs its own above. The costly half of the check (the network fetch) is
# deferred to the first prompt render rather than paid here - see update.ps1.
$DotfilesUpdateScript = Join-Path $DOTFILES_DIR "tools/update.ps1"
if (Test-Path $DotfilesUpdateScript) {
    & $DotfilesUpdateScript -Watch
}
