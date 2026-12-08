{{- /* chezmoi:modify-template */ -}}
{{- /*
    A modify template, not a plain file: chezmoi rewrites this profile but
    carries over the block that the Coreutils for Windows installer
    (winget Microsoft.Coreutils) appends to it. .chezmoi.stdin is the file as
    it is on disk now. A plain file here would delete that block on every
    `chezmoi apply`.

    The doubled .ps1.ps1 is deliberate: chezmoi strips a script extension
    from modify_ files (it is how it picks an interpreter), so a single .ps1
    would manage a target named "Microsoft.PowerShell_profile".
*/ -}}
# PowerShell Profile for Windows
# This file is the actual PowerShell profile that Windows/PowerShell loads
# Location: ~/Documents/PowerShell/Microsoft.PowerShell_profile.ps1
#
# It sources the modular configuration from ~/.config/powershell/
# Managed by chezmoi (home/Documents/PowerShell/modify_...). The Coreutils
# block below is the installer's own and is kept as it is.

# Determine config directory (XDG-aware, works on Windows and Unix)
$ConfigDir = if ($env:XDG_CONFIG_HOME) {
    Join-Path $env:XDG_CONFIG_HOME "powershell"
} elseif ($IsWindows -or $env:OS -eq "Windows_NT") {
    # Windows: Use standard .config location
    Join-Path $env:USERPROFILE ".config\powershell"
} else {
    # Unix (macOS/Linux)
    Join-Path $HOME ".config/powershell"
}

# Source the main profile from .config/powershell/
#
# The filename must stay Microsoft.PowerShell_profile.ps1: on macOS/Linux that
# same path IS the profile pwsh loads natively, so this shim and Unix share one
# file. (This previously pointed at "profile.ps1", which ships nowhere - the
# chain was severed and Windows loaded no config at all.)
$MainProfile = Join-Path $ConfigDir "Microsoft.PowerShell_profile.ps1"
if (Test-Path $MainProfile) {
    . $MainProfile
} else {
    Write-Warning "PowerShell config not found at: $MainProfile"
    Write-Host "Run 'chezmoi apply' to set up your dotfiles."
}
{{- $coreutils := .chezmoi.stdin | regexFind "(?s)# DO NOT MODIFY -- coreutils -- [0-9a-f-]+\\r?\\n.*?# DO NOT MODIFY -- coreutils -- [0-9a-f-]+" }}
{{- if $coreutils }}

{{ $coreutils }}

# Coreutils' block above rewrites every typed line that names one of its tools
# to run the Coreutils binary - quoting arguments so that `find -name '*.txt'`
# reaches it unglobbed, which no alias can do. ls and la are taken out of its
# list so they keep meaning lsd (see ~/.config/powershell/aliases.ps1).
# Must stay after the block: the list only exists once it has run.
if ($global:__COREUTILS__) {
    [void]$global:__COREUTILS__.Remove('ls')
    [void]$global:__COREUTILS__.Remove('la')
}
{{- end }}
