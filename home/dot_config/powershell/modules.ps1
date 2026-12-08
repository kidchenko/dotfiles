#Import-Module posh-git
# No Terminal-Icons: it cost ~400-600ms per shell and only decorates
# Get-ChildItem output. Icons come from lsd instead (l, la, ll, lt in
# aliases.ps1), which costs nothing until it runs.

# An optional module that isn't installed should quietly degrade the shell, not
# paint the top of every new terminal red. Import-Module has no "only if present"
# switch, and -ErrorAction SilentlyContinue still leaves the failure in $Error.
function Import-IfAvailable {
    param([Parameter(Mandatory)][string]$Name)

    if (Get-Module -Name $Name) { return }
    if (Get-Module -ListAvailable -Name $Name) {
        Import-Module $Name -ErrorAction SilentlyContinue
    }
}

Import-IfAvailable PSReadLine

# Pscx is deliberately NOT imported. It costs ~350ms per shell, and nothing in
# this profile calls any of its 115 commands. PowerShell's module auto-loading
# imports it on the first Pscx command actually typed, so dropping the eager
# import loses no functionality - it just stops every shell paying for it.
# (The old guard was `if (!$IsMacOS)`, which also wrongly let Pscx through on
# Linux, where it isn't published at all.)

if (Get-Module -Name PSReadLine) {
    # Predictions need a real terminal. Under redirected output (scripts, CI,
    # `pwsh -Command ... | Out-String`) this throws instead of no-opping.
    # SupportsVirtualTerminal alone is not enough - it stays true when stdout
    # is piped, so test redirection directly.
    if ($Host.UI.SupportsVirtualTerminal -and -not [Console]::IsOutputRedirected) {
        Set-PSReadLineOption -PredictionSource History
    }
    Set-PSReadLineOption -EditMode Windows

    # Ctrl+R: fuzzy history search through fzf, matching the Zsh side (see
    # dot_zlogin, which sources fzf's own key-bindings.zsh).
    #
    # PSReadLine's built-in reverse search takes a literal substring and walks
    # the matches one keypress at a time; fzf scores every entry at once and
    # shows them ranked. The PSFzf module does this too, but importing it costs
    # ~700ms per shell - twice what Pscx cost before it was dropped above - so
    # the one binding actually wanted is written out by hand here instead.
    #
    # Must stay after Set-PSReadLineOption -EditMode: changing edit mode
    # reinstalls that mode's default key table and would drop this handler.
    if ((Get-Command fzf -ErrorAction SilentlyContinue) -and
        $Host.UI.SupportsVirtualTerminal -and -not [Console]::IsOutputRedirected) {

        Set-PSReadLineKeyHandler -Chord 'Ctrl+r' `
            -BriefDescription 'FuzzyHistorySearch' `
            -LongDescription 'Search command history with fzf' `
            -ScriptBlock {

            # Whatever is already typed seeds the search, the way Ctrl+R does.
            $line = $null
            $cursor = $null
            [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)

            # Newest first, de-duplicated (566 raw entries -> 173 here).
            # Multi-line commands are flattened for display only; the table maps
            # the flattened line back to the original so what lands on the
            # command line is still the command that ran.
            $entries = [ordered]@{}
            $items = [Microsoft.PowerShell.PSConsoleReadLine]::GetHistoryItems()
            for ($i = $items.Count - 1; $i -ge 0; $i--) {
                $cmd = $items[$i].CommandLine
                if ([string]::IsNullOrWhiteSpace($cmd)) { continue }
                $display = $cmd -replace '\s*\r?\n\s*', ' ; '
                if (-not $entries.Contains($display)) { $entries[$display] = $cmd }
            }
            if ($entries.Count -eq 0) { return }

            $choice = $entries.Keys | fzf --height 40% --layout reverse --border `
                --no-sort --prompt 'history> ' --query "$line"

            # Escape and Ctrl+C print nothing, which leaves the line untouched.
            if ($choice -and $entries.Contains($choice)) {
                [Microsoft.PowerShell.PSConsoleReadLine]::RevertLine()
                [Microsoft.PowerShell.PSConsoleReadLine]::Insert($entries[$choice])
            }

            # fzf repaints the region it borrowed; redraw the prompt over it.
            [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
        }
    }
}
