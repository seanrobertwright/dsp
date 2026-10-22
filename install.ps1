# dsp - installer & manager for Windows PowerShell 5.1+ and PowerShell 7+
# https://github.com/seanrobertwright/dsp
#
#   irm https://raw.githubusercontent.com/seanrobertwright/dsp/main/install.ps1 | iex
#
# Commands: setup (default) | list | update | uninstall | apply
# NOTE: keep this file ASCII-only so Windows PowerShell 5.1 reads it correctly.
param(
    [Parameter(Position = 0)]
    [string]$Command = 'setup',
    [switch]$All,
    [string[]]$Select,
    [switch]$Yes,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

$Repo      = if ($env:DSP_REPO) { $env:DSP_REPO } else { 'seanrobertwright/dsp' }
$Ref       = if ($env:DSP_REF)  { $env:DSP_REF }  else { 'main' }
$Base      = if ($env:DSP_BASE) { $env:DSP_BASE } else { "https://raw.githubusercontent.com/$Repo/$Ref" }
$DspHome   = if ($env:DSP_HOME) { $env:DSP_HOME } else { Join-Path $HOME '.dsp' }
$MarkBegin = '# >>> dsp >>>'
$MarkEnd   = '# <<< dsp <<<'

if ($Command -notin 'setup', 'list', 'update', 'uninstall', 'apply') {
    Write-Host "dsp: unknown command '$Command' (setup | list | update | uninstall | apply)" -ForegroundColor Red
    return
}

# ---------------------------------------------------------------- output ----
function Say([string]$t = '')            { Write-Host $t }
function Ok([string]$t)                  { Write-Host '  + ' -ForegroundColor Green -NoNewline; Write-Host $t }
function Warn([string]$t)                { Write-Host '  ! ' -ForegroundColor Yellow -NoNewline; Write-Host $t }
function Fail([string]$t)                { Write-Host ''; Write-Host "  x $t" -ForegroundColor Red; Write-Host ''; throw 'dsp-abort' }

function Show-Banner {
    Write-Host ''
    @(
        '     _',
        '  __| |___ _ __',
        ' / _` / __| ''_ \',
        '| (_| \__ \ |_) |',
        ' \__,_|___/ .__/',
        '          |_|'
    ) | ForEach-Object { Write-Host $_ -ForegroundColor Magenta }
    Write-Host '  dangerously skip permissions - two letters, zero prompts' -ForegroundColor DarkGray
    Write-Host ''
}

# DSP_KEYS / DSP_ANSWERS let tests script the wizard: e.g. DSP_KEYS='n,Space,Down,Enter' DSP_ANSWERS='y'
$KeyQueue = $null
$AnswerQueue = $null
if ($env:DSP_KEYS)    { $KeyQueue = New-Object System.Collections.Queue;    $env:DSP_KEYS -split ','    | ForEach-Object { $KeyQueue.Enqueue($_) } }
if ($env:DSP_ANSWERS) { $AnswerQueue = New-Object System.Collections.Queue; $env:DSP_ANSWERS -split '\|' | ForEach-Object { $AnswerQueue.Enqueue($_) } }

$Interactive = $false
try { $Interactive = (-not [Console]::IsInputRedirected) -and (-not [Console]::IsOutputRedirected) -and (-not $Yes) } catch {}
if ($KeyQueue) { $Interactive = $true }

function Ask([string]$prompt) {
    Write-Host $prompt -NoNewline
    if ($AnswerQueue) {
        $r = if ($AnswerQueue.Count) { $AnswerQueue.Dequeue() } else { '' }
        Write-Host $r
        return $r
    }
    $r = Read-Host
    if ($null -eq $r) { return '' }
    return $r
}

function Read-DspKey {
    if (-not $KeyQueue) { return [Console]::ReadKey($true) }
    $tok = if ($KeyQueue.Count) { $KeyQueue.Dequeue() } else { 'Enter' }
    $map = @{ Up = 'UpArrow'; Down = 'DownArrow'; Space = 'Spacebar'; Enter = 'Enter'; Esc = 'Escape' }
    if ($map.ContainsKey($tok)) { return [pscustomobject]@{ Key = $map[$tok]; KeyChar = [char]0 } }
    return [pscustomobject]@{ Key = 'None'; KeyChar = [char]$tok[0] }
}

function Set-Cur([int]$y) { try { [Console]::SetCursorPosition(0, $y) } catch {} }
function Get-CurTop { try { return [Console]::CursorTop } catch { return 0 } }
function Set-CurVisible([bool]$v) { try { [Console]::CursorVisible = $v } catch {} }
function Get-ConWidth { try { return [Console]::WindowWidth } catch { return 100 } }

# -------------------------------------------------------------- registry ----
$SelfPath = $null
try { $SelfPath = $MyInvocation.MyCommand.Path } catch {}
$ScriptDir = if ($SelfPath) { Split-Path -Parent $SelfPath } else { $null }

if ($ScriptDir -and (Test-Path (Join-Path $ScriptDir 'registry\clis.tsv'))) {
    $Registry = Join-Path $ScriptDir 'registry\clis.tsv'
} else {
    $Registry = Join-Path $DspHome 'registry\clis.tsv'
}

function Get-Remote([string]$rel, [string]$dest) {
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    Invoke-WebRequest -UseBasicParsing -Uri "$Base/$rel" -OutFile $dest
}

if ($Command -eq 'update') {
    Say "  Updating dsp from $Base ..."
    Get-Remote 'registry/clis.tsv' (Join-Path $DspHome 'registry\clis.tsv')
    Get-Remote 'install.ps1'       (Join-Path $DspHome 'install.ps1')
    try { Get-Remote 'install.sh'  (Join-Path $DspHome 'install.sh') } catch {}
    & (Join-Path $DspHome 'install.ps1') apply
    return
}

if (-not (Test-Path $Registry)) { Get-Remote 'registry/clis.tsv' $Registry }

$Items = New-Object System.Collections.ArrayList
Get-Content -LiteralPath $Registry | ForEach-Object {
    $line = $_.Trim()
    if (-not $line -or $line.StartsWith('#')) { return }
    $f = $line -split '(?<!\\)\|'
    if ($f.Count -lt 5) { return }
    $installed = $null -ne (Get-Command $f[3] -CommandType Application, ExternalScript -ErrorAction SilentlyContinue | Select-Object -First 1)
    $hint = ''
    if ($f.Count -gt 5) { $hint = $f[5] -replace '\\\|', '|' }
    [void]$Items.Add([pscustomobject]@{
        Id = $f[0]; Desig = $f[1]; DefaultDesig = $f[1]; Name = $f[2]; Bin = $f[3]; Flags = $f[4]
        Install = $hint; Has = $installed; Sel = $false
    })
}
if ($Items.Count -eq 0) { Fail "registry is empty: $Registry" }

$StateFile = Join-Path $DspHome 'selected.tsv'
$HaveState = $false

function Read-State {
    if (-not (Test-Path $StateFile)) { return }
    $script:HaveState = $true
    foreach ($l in Get-Content -LiteralPath $StateFile) {
        $p = $l.Trim() -split '\|'
        if ($p.Count -lt 1 -or -not $p[0]) { continue }
        $it = $Items | Where-Object { $_.Id -eq $p[0] } | Select-Object -First 1
        if ($it) { $it.Sel = $true; if ($p.Count -gt 1 -and $p[1]) { $it.Desig = $p[1] } }
    }
}

function Save-State {
    if (-not (Test-Path $DspHome)) { New-Item -ItemType Directory -Force -Path $DspHome | Out-Null }
    $Items | Where-Object { $_.Sel } | ForEach-Object { "$($_.Id)|$($_.Desig)" } | Set-Content -LiteralPath $StateFile -Encoding ASCII
}

function Selected { @($Items | Where-Object { $_.Sel }) }

# --------------------------------------------------------------- the menu ----
function Show-Menu {
    $n = $Items.Count
    $cur = 0
    Write-Host '  Pick the CLIs you want a shortcut for:' -ForegroundColor White
    Write-Host ''
    $hint = '  up/down move   space toggle   a all   n none   i installed   enter confirm   q quit'
    $width = [Math]::Max(40, (Get-ConWidth) - 1)

    function Draw([bool]$first) {
        if (-not $first) { Set-Cur $script:top }
        for ($i = 0; $i -lt $n; $i++) {
            $it = $Items[$i]
            $ptr = if ($i -eq $cur) { '>' } else { ' ' }
            $box = if ($it.Sel) { '[x]' } else { '[ ]' }
            Write-Host '  ' -NoNewline
            Write-Host $ptr -ForegroundColor Cyan -NoNewline
            Write-Host ' ' -NoNewline
            Write-Host $box -ForegroundColor $(if ($it.Sel) { 'Green' } else { 'Gray' }) -NoNewline
            Write-Host (' {0,-3} {1,-20} ' -f $it.Desig, $it.Name) -NoNewline
            $status = if ($it.Has) { 'installed' } else { 'not found' }
            Write-Host ($status.PadRight($width - 36)) -ForegroundColor $(if ($it.Has) { 'Green' } else { 'DarkGray' })
        }
        Write-Host (' ' * $width)
        Write-Host (('  ' + $Items[$cur].Bin + ' ' + $Items[$cur].Flags).PadRight($width)) -ForegroundColor DarkGray
        Write-Host $hint.PadRight($width) -ForegroundColor DarkGray
    }

    # reserve room first so the window scrolls before we record the origin row
    for ($i = 0; $i -lt $n + 3; $i++) { Write-Host '' }
    $script:top = (Get-CurTop) - ($n + 3)
    Set-Cur $script:top
    Set-CurVisible $false
    try {
        Draw $true
        while ($true) {
            $k = Read-DspKey
            switch ($k.Key) {
                'UpArrow'   { $cur = ($cur + $n - 1) % $n }
                'DownArrow' { $cur = ($cur + 1) % $n }
                'Spacebar'  { $Items[$cur].Sel = -not $Items[$cur].Sel }
                'Enter'     { return }
                'Escape'    { Fail 'cancelled' }
                default {
                    switch ($k.KeyChar) {
                        'k' { $cur = ($cur + $n - 1) % $n }
                        'j' { $cur = ($cur + 1) % $n }
                        'a' { $Items | ForEach-Object { $_.Sel = $true } }
                        'n' { $Items | ForEach-Object { $_.Sel = $false } }
                        'i' { $Items | ForEach-Object { $_.Sel = $_.Has } }
                        'q' { Fail 'cancelled' }
                    }
                }
            }
            Draw $false
        }
    } finally {
        Set-CurVisible $true
    }
}

# ------------------------------------------------------------- selection ----
function Apply-SelectionFlags {
    if ($All) { $Items | ForEach-Object { $_.Sel = $true }; return $true }
    if (-not $Select) { return $false }
    $Items | ForEach-Object { $_.Sel = $false }
    foreach ($tok in ($Select | ForEach-Object { $_ -split ',' })) {
        $t = $tok.Trim()
        if (-not $t) { continue }
        $hit = @($Items | Where-Object { $_.Id -eq $t -or $_.Desig -eq $t -or $_.DefaultDesig -eq $t })
        if ($hit.Count -eq 0) { Warn "no CLI matches '$t' (skipped)" }
        $hit | ForEach-Object { $_.Sel = $true }
    }
    return $true
}

function Get-OurFunctionMarker { 'dsp-managed' }

function Get-Conflict([string]$name) {
    $c = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $c) { return $null }
    if ($c.CommandType -eq 'Function' -and ($c.Definition -match (Get-OurFunctionMarker))) { return $null }
    return "$($c.CommandType) '$($c.Name)'"
}

function Show-Plan {
    Say '  Shortcuts to install'
    Say ''
    foreach ($it in Selected) {
        Write-Host ('    {0,-3}' -f $it.Desig) -ForegroundColor White -NoNewline
        Write-Host " -> $($it.Bin) $($it.Flags)" -NoNewline
        if (-not $it.Has) { Write-Host "  (not installed yet: $($it.Install))" -ForegroundColor DarkGray -NoNewline }
        Write-Host ''
        $c = Get-Conflict $it.Desig
        if ($c) { Write-Host "        ! replaces $c in this shell" -ForegroundColor Yellow }
    }
    Say ''
    Write-Host "  Profile(s): $((Get-ProfilePaths) -join ', ')" -ForegroundColor DarkGray
    Write-Host "  Files live in: $DspHome" -ForegroundColor DarkGray
    Say ''
}

function Test-Designator([string]$d) { $d -cmatch '^[a-z][a-z0-9]{1,7}$' }

function Invoke-Customize {
    Say ''
    foreach ($it in Selected) {
        while ($true) {
            $r = Ask "  $($it.Name) [$($it.Desig)]: "
            $new = if ($r.Trim()) { $r.Trim() } else { $it.Desig }
            if (-not (Test-Designator $new)) { Warn 'use 2-8 lowercase letters/digits, starting with a letter'; continue }
            if (@(Selected | Where-Object { $_.Id -ne $it.Id -and $_.Desig -eq $new }).Count -gt 0) { Warn "'$new' is already used by another selection"; continue }
            $it.Desig = $new
            break
        }
    }
    Say ''
}

# --------------------------------------------------------- profile glue -----
function Get-ProfilePaths {
    if ($env:DSP_PROFILE) { return @($env:DSP_PROFILE) }
    $paths = @($PROFILE.CurrentUserCurrentHost)
    if ($env:OS -eq 'Windows_NT') {
        $docs = [Environment]::GetFolderPath('MyDocuments')
        $other = if ($PSVersionTable.PSVersion.Major -ge 6) {
            Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'
        } else {
            Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1'
        }
        # wire the sibling edition too, but never invent a folder for a shell the user does not have
        if (Test-Path (Split-Path -Parent $other)) { $paths += $other }
    }
    return $paths | Select-Object -Unique
}

function Remove-ProfileBlock([string]$file) {
    if (-not (Test-Path $file)) { return $false }
    $text = [IO.File]::ReadAllText($file)
    if ($text.IndexOf($MarkBegin) -lt 0) { return $false }
    $rx = '(?s)\r?\n?' + [regex]::Escape($MarkBegin) + '.*?' + [regex]::Escape($MarkEnd) + '[ \t]*\r?\n?'
    [IO.File]::WriteAllText($file, [regex]::Replace($text, $rx, ''))
    return $true
}

function Add-ProfileBlock([string]$file) {
    $dir = Split-Path -Parent $file
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    if (-not (Test-Path $file)) { New-Item -ItemType File -Force -Path $file | Out-Null }
    [void](Remove-ProfileBlock $file)
    $src = Join-Path $DspHome 'dsp.ps1'
    $block = @(
        '', $MarkBegin,
        "# Managed by dsp (https://github.com/$Repo) - change with: dsp setup",
        "if (Test-Path '$src') { . '$src' }",
        $MarkEnd, ''
    ) -join [Environment]::NewLine
    [IO.File]::AppendAllText($file, $block)
}

function New-ShortcutFile {
    $m = Get-OurFunctionMarker
    $out = New-Object System.Collections.Generic.List[string]
    $out.Add('# dsp - generated by install.ps1. Do not edit; run `dsp setup` instead.')
    foreach ($it in Selected) {
        $d = $it.Desig
        $out.Add("if (Test-Path 'Alias:\$d') { Remove-Item 'Alias:\$d' -Force -ErrorAction SilentlyContinue }")
        $out.Add("function global:$d {")
        $out.Add("    # $m")
        $out.Add("    & $($it.Bin) $($it.Flags) @args")
        $out.Add('}')
    }
    $script = Join-Path $DspHome 'install.ps1'
    $out.Add('function global:dsp {')
    $out.Add("    # $m")
    $out.Add("    if (`$args.Count -eq 0) { & '$script' list } else { & '$script' @args }")
    $out.Add('}')
    Set-Content -LiteralPath (Join-Path $DspHome 'dsp.ps1') -Value $out -Encoding ASCII
}

function Install-Self {
    $regDir = Join-Path $DspHome 'registry'
    if (-not (Test-Path $regDir)) { New-Item -ItemType Directory -Force -Path $regDir | Out-Null }
    $dst = Join-Path $DspHome 'install.ps1'
    if ($SelfPath) {
        if ((Resolve-Path $SelfPath).Path -ne (Resolve-Path -ErrorAction SilentlyContinue $dst).Path) { Copy-Item -LiteralPath $SelfPath -Destination $dst -Force }
        $regDst = Join-Path $regDir 'clis.tsv'
        if ((Resolve-Path $Registry).Path -ne (Resolve-Path -ErrorAction SilentlyContinue $regDst).Path) { Copy-Item -LiteralPath $Registry -Destination $regDst -Force }
    } elseif (-not (Test-Path $dst)) {
        Get-Remote 'install.ps1' $dst
    }
}

function Write-Everything {
    if ($DryRun) {
        Write-Host "  dry run - would write $DspHome\{dsp.ps1,selected.tsv} and hook:" -ForegroundColor Yellow
        Get-ProfilePaths | ForEach-Object { Say "    $_" }
        return
    }
    Install-Self
    Save-State
    New-ShortcutFile
    foreach ($p in Get-ProfilePaths) { Add-ProfileBlock $p; Ok "hooked profile: $p" }
}

# -------------------------------------------------------------- commands ----
function Invoke-List {
    Read-State
    Say ''
    Write-Host '  dsp ' -ForegroundColor White -NoNewline
    Write-Host '- shortcuts that launch AI CLIs with permission prompts off' -ForegroundColor DarkGray
    Say ''
    foreach ($it in $Items) {
        Write-Host '  ' -NoNewline
        if ($it.Sel) { Write-Host '* ' -ForegroundColor Green -NoNewline } else { Write-Host '- ' -ForegroundColor DarkGray -NoNewline }
        Write-Host ('{0,-3} {1,-20} ' -f $it.Desig, $it.Name) -ForegroundColor White -NoNewline
        Write-Host ('{0,-11} ' -f $(if ($it.Has) { 'installed' } else { 'not found' })) -ForegroundColor $(if ($it.Has) { 'Green' } else { 'DarkGray' }) -NoNewline
        Write-Host "$($it.Bin) $($it.Flags)" -ForegroundColor DarkGray
    }
    Say ''
    Write-Host '  * active   - available   |   dsp setup . dsp update . dsp uninstall' -ForegroundColor DarkGray
    Say ''
}

function Invoke-Apply {
    Read-State
    if (-not $HaveState) { Fail 'nothing saved yet - run: install.ps1 setup' }
    Write-Everything
    Ok "applied $(@(Selected).Count) shortcut(s)"
}

function Invoke-Uninstall {
    Show-Banner
    if ($Interactive) {
        $r = Ask "  Remove all dsp shortcuts and $DspHome ? [y/N] "
        if ($r -notmatch '^(y|yes)$') { Fail 'cancelled' }
    }
    if ($DryRun) { Say '  dry run - nothing removed'; return }
    $candidates = @($PROFILE.CurrentUserCurrentHost, $PROFILE.CurrentUserAllHosts)
    if ($env:DSP_PROFILE) { $candidates = @($env:DSP_PROFILE) }
    elseif ($env:OS -eq 'Windows_NT') {
        $docs = [Environment]::GetFolderPath('MyDocuments')
        $candidates += (Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1')
        $candidates += (Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1')
    }
    foreach ($p in ($candidates | Select-Object -Unique)) { if (Remove-ProfileBlock $p) { Ok "cleaned $p" } }
    if ((Test-Path (Join-Path $DspHome 'dsp.ps1')) -or (Test-Path $StateFile)) {
        try { Remove-Item -LiteralPath $DspHome -Recurse -Force; Ok "removed $DspHome" }
        catch { Warn "could not fully remove $DspHome (delete it manually)" }
    }
    Say ''
    Say '  Done. Open a new terminal to drop the old shortcuts.'
    Say ''
}

function Invoke-Setup {
    Show-Banner
    Write-Host '  Heads up: ' -ForegroundColor Yellow -NoNewline
    Write-Host 'these shortcuts start AI agents with every permission prompt disabled.'
    Say '  They can run commands and edit files without asking. Use them in repos you trust.'
    Say ''

    Read-State
    if (-not (Apply-SelectionFlags)) {
        if (-not $HaveState) { $Items | ForEach-Object { $_.Sel = $_.Has } }
        if ($Interactive) {
            try { Show-Menu } catch { if ($_.Exception.Message -eq 'dsp-abort') { throw }; Warn "no interactive console ($($_.Exception.Message)); using detected CLIs" }
            Say ''
        } else {
            Warn 'non-interactive: using saved/detected CLIs (pass -All or -Select to choose)'
        }
    }

    if (@(Selected).Count -eq 0) { Fail 'no CLIs selected - nothing to do' }

    while ($true) {
        Show-Plan
        if (-not $Interactive) { break }
        $r = Ask '  Proceed? [Y/n/c = customize shortcuts] '
        if ($r -match '^(|y|yes)$') { break }
        elseif ($r -match '^c$') { Invoke-Customize }
        else { Fail 'cancelled' }
    }

    Write-Everything
    if (-not $DryRun) {
        Say ''
        Write-Host '  All set. ' -ForegroundColor Green -NoNewline
        Say 'Open a new terminal, or run:'
        Say "    . '$(Join-Path $DspHome 'dsp.ps1')'"
        Say ''
        foreach ($it in Selected) { if (-not $it.Has) { Warn "$($it.Name) is not installed yet: $($it.Install)" } }
        Say '  Try dsp to see your shortcuts.'
        Say ''
    }
}

try {
    switch ($Command) {
        'setup'     { Invoke-Setup }
        'list'      { Invoke-List }
        'apply'     { Invoke-Apply }
        'uninstall' { Invoke-Uninstall }
    }
} catch {
    if ($_.Exception.Message -ne 'dsp-abort') { throw }
}
