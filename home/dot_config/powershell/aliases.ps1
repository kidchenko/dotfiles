# Functions

function GoTo {
    cd ..
}

function Cloud {
    cd ~/Documents/Dropbox
}

function _Documents {
    cd ~/Documents
}

function _Desktop {
    cd ~/Desktop
}

function Downloads {
    cd ~/Downloads
}

function Kidchenko {
    cd ~/kidchenko
}

function Playground {
    cd "~/kidchenko/playground"
}
function _Lambda3 {
    cd ~/lambda3
}
function _Jetabroad {
    cd ~/jetabroad
}

function _Thoughtworks {
    cd ~/thoughtworks
}

function _isho {
    cd ~/isho
}


function _SevenPeaks {
    cd ~/sevenpeaks
}

function Find-Text {
    Get-ChildItem -Recurse -Force | Select-String $args[0] -List
}

function List-All {
    Get-ChildItem -Force
}

function List-Directory {
    Get-ChildItem -Directory
}

function List-Hidden {
    Get-ChildItem -Hidden
}

function Get-Week {
    Get-Date -UFormat %V
}

function Run-Update {
    if (!($IsMacOS)) {
        choco.exe upgrade all -y;
    }
}

# WinMac compatibility

Set-Alias open ii

# Coreutils for Windows (winget install Microsoft.Coreutils) ships real ls,
# cat, cp, mv, rm, pwd, sort... - but PowerShell's built-in aliases of those
# names win over anything on PATH, so `ls -la` or `rm -rf` still hit the
# cmdlets. Drop each built-in that has a Coreutils binary, so they behave as
# on macOS. Interactive shells only: scripts run with -NoProfile keep the
# aliases. The cmdlets stay reachable by name and by their other aliases
# (gci, gc, cpi, mi, ri, gl, echo -> write); sorting objects now needs
# Sort-Object, since `sort` is the text-only Coreutils one.
#
# The test is what PATH would actually run once the alias is gone, not just
# whether Coreutils has a file of that name: System32 has its own sort.exe and
# find.exe, and Neovim ships a tee.exe. If one of those came first in PATH,
# removing the alias would hand the name to the wrong program.
#
# .NET calls throughout rather than Get-Command, Join-Path or Test-Path: the
# first use of those cmdlets costs ~50-90 ms, on every shell start, against
# ~5 ms for the lookups themselves.
$CoreutilsBin = if ($env:ProgramFiles) { [System.IO.Path]::Combine($env:ProgramFiles, 'coreutils', 'bin') }
if ($CoreutilsBin -and [System.IO.Directory]::Exists($CoreutilsBin)) {
    # Walks PATH the way the shell does and stops at the first match
    $pathDirs = $env:Path.Split(';', [System.StringSplitOptions]::RemoveEmptyEntries)
    $pathExts = '.exe', '.cmd', '.bat', '.com'
    function Test-FromCoreutils([string]$Name) {
        foreach ($dir in $pathDirs) {
            foreach ($ext in $pathExts) {
                if ([System.IO.File]::Exists([System.IO.Path]::Combine($dir, "$Name$ext"))) {
                    return $dir.TrimEnd('\') -eq $CoreutilsBin
                }
            }
        }
        return $false
    }
    foreach ($name in 'cat', 'cp', 'echo', 'ls', 'mv', 'pwd', 'rm', 'rmdir', 'sleep', 'sort', 'tee') {
        if (Test-FromCoreutils $name) {
            # -Force: cp and echo are AllScope; sleep, sort and tee ReadOnly
            Remove-Item "Alias:$name" -Force -ErrorAction SilentlyContinue
        }
    }
    # mkdir is a built-in function (New-Item -ItemType Directory), not an alias
    if (Test-FromCoreutils 'mkdir') {
        Remove-Item Function:mkdir -Force -ErrorAction SilentlyContinue
    }
    Remove-Item Function:Test-FromCoreutils
    Remove-Variable pathDirs, pathExts
}

# Find aliases
##
###
if (!(Get-Command grep -ErrorAction SilentlyContinue)) {
    Set-Alias grep Find-Text
}

###
##
# End of WinMac compatibility

# Easier navigation:
Set-Alias -Force ".." GoTo

# Shortcuts
Set-Alias d _Documents
Set-Alias dl Downloads
Set-Alias dt _Desktop

# Me and my stuffs
Set-Alias ko Kidchenko
Set-Alias isho _isho

# Work related
Set-Alias l3 _Lambda3
Set-Alias jeta _Jetabroad
Set-Alias tw _Thoughtworks
Set-Alias sps _Sevenpeaks

# Set-Alias play Playground

### Git aliases

function GitPush {
    git push
}

function GitPull {
    git pull -r
}

# G for git
Set-Alias g git



# gps in Ppwershell is alias for GetProcess
if (Test-Path alias:gps) {
    if ($Host.Version.Major -lt 5) {
        Remove-Alias -Name gps -Force
    }
    else {
        Remove-Item alias:gps -Force
    }
}

Set-Alias gps GitPush

Set-Alias gpl GitPull

function Reload-Profile {
    . Update-Profile
}

function Update-Profile {
    $profiles = @(
        $Profile.AllUsersAllHosts,
        $Profile.AllUsersCurrentHost,
        $Profile.CurrentUserAllHosts,
        $Profile.CurrentUserCurrentHost
    )

    foreach ($profile in $profiles) {
        if (Test-Path $profile) {
            Write-Output "Running $profile"
            . $profile
        }
    }
}

function Get-Profile {
    Write-Output $PROFILE
    cat $PROFILE
}

Set-Alias reload Reload-Profile

Set-Alias profile Get-Profile


# ls alias
# Listings with icons, through lsd - the same l / la / ll / lt as
# dot_config/zsh/aliases.sh. Plain `ls` stays the Coreutils one above: text
# output that is fast and behaves in scripts and pipes. lsd prints text too,
# so filter objects with gci (`gci | where Length -gt 1MB`), not these.
# Functions, not aliases: an alias cannot carry the flags.
$HasLsd = [bool](Get-Command lsd -CommandType Application -ErrorAction SilentlyContinue)
if ($HasLsd) {
    function l  { lsd -l @args }
    function la { lsd -lA @args }
    function ll { lsd -alF @args }
    function lt { lsd --tree @args }
} else {
    Set-Alias l ls
    Set-Alias la List-All
}

# List only directories.
# Guarded: both Brewfile and choco.ps1 install the `lsd` binary, and a
# PowerShell alias takes precedence over an external command - so defining
# this unconditionally silently shadowed the tool we just installed.
if (-not $HasLsd) {
    Set-Alias lsd List-Directory
}
Remove-Variable HasLsd

# List only hidden files
Set-Alias lsh List-Hidden

# Get week number
Set-Alias week Get-Week

# Get current date
Set-Alias today Get-Date

# Update Choco/Homebrew
Set-Alias update Run-Update

# Brave
if ($IsMacOS) {
    function Open-Brave { open -n '/Applications/Brave Browser.app' }
    Set-Alias brave Open-Brave
}
else {
    Set-Alias brave "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe"
}

# IP Aliases
if ($IsMacOS) {
    function Get-LocalIp { ipconfig getifaddr en0 }
    Set-Alias localip Get-LocalIp
}
else {
    function Get-LocalIp { (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias Ethernet*).IPAddress }
    Set-Alias localip Get-LocalIp
    Set-Alias ip Get-LocalIp
}

# todo flush / clean up
# end todo

# C# Repl - waf/csharprepl
Set-Alias csrepl csharprepl

# Alias to generate md5 from string input
if (!(Get-Command md5 -ErrorAction Ignore)) {
    function Get-Md5($value) {
        ([System.BitConverter]::ToString((New-Object -TypeName System.Security.Cryptography.MD5CryptoServiceProvider).ComputeHash((New-Object -TypeName System.Text.UTF8Encoding).GetBytes($value)))).Replace("-", "").ToLower()
    }
    Set-Alias md5 Get-Md5
}

# Alias to generate sha1 from string input
if (!(Get-Command sha1 -ErrorAction Ignore)) {
    function Get-Sha1($value) {
        ([System.BitConverter]::ToString((New-Object -TypeName System.Security.Cryptography.SHA1CryptoServiceProvider).ComputeHash((New-Object -TypeName System.Text.UTF8Encoding).GetBytes($value)))).Replace("-", "")
    }
    Set-Alias sha1 Get-Sha1
}

# Alias to generate sha256 from string input
if (!(Get-Command sha256 -ErrorAction Ignore)) {
    function Get-Sha256($value) {
        ([System.BitConverter]::ToString((New-Object -TypeName System.Security.Cryptography.SHA256CryptoServiceProvider).ComputeHash((New-Object -TypeName System.Text.UTF8Encoding).GetBytes($value)))).Replace("-", "")
    }
    Set-Alias sha256 Get-Sha256
}

# PATH
if ($IsMacOS) {
    function Write-Path { $Env:PATH.Split(":") }
    Set-Alias path Write-Path
}
else {
    function Write-Path { $Env:PATH.Split(";") }
    Set-Alias path Write-Path
}

function _SetEnv($keyValue) {
    $tuple = $keyValue.Split(":");
    [System.Environment]::SetEnvironmentVariable($tuple[0].ToString().ToUpper(), $tuple[1].ToString(), "Machine")
}

Set-Alias env _SetEnv
