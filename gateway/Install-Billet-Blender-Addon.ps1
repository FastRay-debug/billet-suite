# Install-Billet-Blender-Addon.ps1 - Billet MCP Suite Setup v1.3.5
# FUTURE-PROOF BLENDER (Fast, 2026-12-10: "future proof this so users
# won't have to do all this"): a fresh user must get Blender control
# with ZERO manual steps in Blender. Before this, the installer only
# copied billet_blender_addon.py into $INSTDIR\mcp and told the user to
# do Preferences > Add-ons > Install from Disk > enable > sidebar >
# Start Server by hand. This script does all of it:
#   1. Finds every Blender install GENERALLY (registry both views,
#      Program Files / Program Files (x86), %LOCALAPPDATA%,
#      %USERPROFILE%, PATH, and any running blender.exe process).
#      Never hard-codes one path, one user, one drive or one version.
#   2. Copies billet_blender_addon.py into that version's user addons
#      folder (%APPDATA%\Blender Foundation\Blender\<ver>\scripts\addons)
#      AND billet_mcp_startup.py into its scripts\startup folder
#      (safety net: re-enables the add-on on the next Blender open if
#      the user preferences ever lose it).
#   3. ENABLES the add-on headless: writes a small temp .py file and
#      runs blender --background --python <file>, then VERIFIES with a
#      fresh headless run that the add-on is in the preferences. The
#      add-on itself auto-starts its 127.0.0.1:9877 socket server on
#      register(), so opening Blender is enough - no Start Server
#      click, ever.
#      v1.3.11 QUOTING FIX (Fast, 2026-12-11): the old code used
#      Start-Process -ArgumentList '--background','--python-expr',$expr.
#      PS 5.1 Start-Process joins an ARRAY ArgumentList with spaces and
#      does NOT quote elements containing spaces/semicolons, so Blender
#      received "import" as the --python-expr value and "bpy;" as a
#      file to open (live tower failure: Blender tried to open a file
#      called "...\mcp\bpy;"). A temp .py file + --python avoids the
#      whole quoting class, and the ArgumentList is now an array with
#      the path element explicitly double-quoted (PS 5.1 joins array
#      elements with bare spaces and adds no quoting of its own), so a
#      path with spaces still survives intact. Success is judged by a
#      marker printed to stdout, never by ExitCode alone - on Fast's
#      tower Blender's Start-Process ExitCode has come back null in
#      two separate runs.
#   4. If Blender is OPEN, the headless enable still runs, but the open
#      Blender may overwrite userpref.blend when IT exits - so the log
#      says so plainly, and the startup script covers the next launch.
#   5. If Blender is NOT installed, or every enable fails, the script
#      says so plainly (per version, with what was checked) and exits
#      1 - the installer shows that as a WARNING, never a silent
#      success and never an install abort. The gateway's blender_status
#      and the tray's "Fix Blender add-on" button run this same script
#      again later, so a user can fix it with one click.
# PS 5.1 compatible, ASCII only, no tokens, no internet needed.
param(
    [string]$AddonFile = '',
    [string]$StartupFile = '',
    [string]$LogPath = '',
    [switch]$NonInteractive
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = 'Continue'
$script:LogFile = $LogPath
if (-not $script:LogFile) {
    $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [System.IO.Path]::GetTempPath() }
    $logDir = Join-Path $base 'Billet Audio Works\MCP\logs'
    try { New-Item -ItemType Directory -Path $logDir -Force | Out-Null } catch { }
    $script:LogFile = Join-Path $logDir ("blender-addon-install-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
}

function Write-AddLog {
    param([string]$Text)
    $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $Text
    Write-Host $line
    try { Add-Content -Path $script:LogFile -Value $line -Encoding Ascii -ErrorAction SilentlyContinue } catch { }
}
function Write-AddOk   { param([string]$Text) Write-AddLog "[OK] $Text" }
function Write-AddWarn { param([string]$Text) Write-AddLog "[WARN] $Text" }
function Write-AddInfo { param([string]$Text) Write-AddLog "[INFO] $Text" }

Write-AddLog 'Billet Blender add-on installer - install + enable + verify, no manual Blender steps.'
Write-AddLog "Log: $($script:LogFile)"

# --- Resolve the two files to install (next to this script by default) ---
if (-not $AddonFile) { $AddonFile = Join-Path $PSScriptRoot 'billet_blender_addon.py' }
if (-not $StartupFile) { $StartupFile = Join-Path $PSScriptRoot 'billet_mcp_startup.py' }
if (-not (Test-Path $AddonFile)) {
    # Fall back to the installer copy: %LOCALAPPDATA%\Billet Audio Works\Billet Pro\mcp\
    $alt = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\billet_blender_addon.py'
    if (Test-Path $alt) { $AddonFile = $alt } else {
        Write-AddWarn "billet_blender_addon.py NOT FOUND (checked $AddonFile and $alt) - cannot install the Blender add-on. Re-run Billet-MCP-Suite-Setup.exe with the Blender add-on ticked."
        exit 1
    }
}
if (-not (Test-Path $StartupFile)) {
    $alt = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\billet_mcp_startup.py'
    if (Test-Path $alt) { $StartupFile = $alt } else { Write-AddWarn "billet_mcp_startup.py not found next to the add-on - continuing without the startup safety net (the add-on itself still auto-starts)."; $StartupFile = '' }
}
Write-AddInfo "Add-on file: $AddonFile"
if ($StartupFile) { Write-AddInfo "Startup file: $StartupFile" }

# --- Find Blender installs generally ---
function Get-BlenderVersionFromPath {
    param([string]$ExePath)
    # Folder is usually "Blender 5.3" / "Blender 4.3" - take that first.
    $parent = Split-Path (Split-Path $ExePath -Parent) -Leaf
    if ($parent -match '(\d+)\.(\d+)') { return "$($Matches[1]).$($Matches[2])" }
    return ''
}
function Get-BlenderInstalls {
    $found = @{}  # exe path (lowercase) -> @{ Exe; Version; Source }
    $add = {
        param([string]$Exe, [string]$Source)
        if (-not $Exe) { return }
        try { $full = [System.IO.Path]::GetFullPath($Exe) } catch { $full = $Exe }
        if (-not (Test-Path $full -PathType Leaf)) { return }
        $key = $full.ToLowerInvariant()
        if (-not $found.ContainsKey($key)) {
            $found[$key] = @{ Exe = $full; Version = (Get-BlenderVersionFromPath -ExePath $full); Source = $Source }
        }
    }
    # Registry, both views, both hives.
    foreach ($view in @('Registry64', 'Registry32')) {
        foreach ($hive in @('LocalMachine', 'CurrentUser')) {
            try {
                $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view)
                $k = $base.OpenSubKey('SOFTWARE\Blender Foundation')
                if ($k) {
                    foreach ($sub in $k.GetSubKeyNames()) {
                        try {
                            $sk = $k.OpenSubKey($sub)
                            $dir = $sk.GetValue('Install_Dir'); $exe = $sk.GetValue('Executable')
                            if ($exe) { & $add $exe "registry $view $hive\$sub" }
                            elseif ($dir) { & $add (Join-Path $dir 'blender.exe') "registry $view $hive\$sub" }
                        } catch { }
                    }
                }
            } catch { }
        }
    }
    # Known install folders, versions 4.0 - 5.3 (never one version only).
    $roots = @()
    if ($env:ProgramFiles) { $roots += $env:ProgramFiles }
    if (${env:ProgramFiles(x86)}) { $roots += ${env:ProgramFiles(x86)} }
    if ($env:LOCALAPPDATA) { $roots += $env:LOCALAPPDATA }
    if ($env:USERPROFILE) { $roots += $env:USERPROFILE }
    foreach ($root in $roots) {
        foreach ($ver in @('5.3','5.2','5.1','5.0','4.3','4.2','4.1','4.0')) {
            & $add (Join-Path $root "Blender Foundation\Blender $ver\blender.exe") "folder $root"
        }
    }
    # PATH + running process.
    try { $w = (Get-Command blender.exe -ErrorAction SilentlyContinue).Source; if ($w) { & $add $w 'PATH' } } catch { }
    try {
        foreach ($p in (Get-Process blender -ErrorAction SilentlyContinue)) {
            try { if ($p.Path) { & $add $p.Path 'running process' } } catch { }
        }
    } catch { }
    # Fill in a missing version from --version (slow, only when needed).
    $out = @()
    foreach ($e in $found.Values) {
        if (-not $e.Version) {
            try {
                $v = & $e.Exe --version 2>$null | Select-Object -First 1
                if ($v -match '(\d+)\.(\d+)\.\d+') { $e.Version = "$($Matches[1]).$($Matches[2])" }
            } catch { }
        }
        if (-not $e.Version) { $e.Version = '4.0' }
        $out += $e
    }
    return $out
}

$blenderOpen = $false
try { $blenderOpen = @(Get-Process blender -ErrorAction SilentlyContinue).Count -gt 0 } catch { }
if ($blenderOpen) {
    Write-AddWarn 'Blender is OPEN right now. The add-on will still be installed and enabled, but the open Blender may overwrite the saved preferences when IT closes - if Blender control still does not work after this, just close and reopen Blender once (the startup script re-enables the add-on on the next launch).'
}

$installs = Get-BlenderInstalls
if (-not $installs -or $installs.Count -eq 0) {
    Write-AddWarn 'Blender NOT FOUND in any checked place (registry HKLM/HKCU Blender Foundation both views, Program Files / Program Files (x86) / %LOCALAPPDATA% / %USERPROFILE% Blender 4.0-5.3, PATH, running processes). Install Blender from https://www.blender.org/download/ then re-run Billet-MCP-Suite-Setup.exe with the Blender add-on ticked, or run this script again.'
    exit 1
}
Write-AddInfo "Found $($installs.Count) Blender install(s):"
foreach ($b in $installs) { Write-AddInfo "  - $($b.Exe) (version $($b.Version), via $($b.Source))" }

# --- Run one headless Blender Python snippet (v1.3.11 quoting fix) ---
# Writes $Code to a temp .py file and runs blender --background
# --python <file>. NEVER --python-expr via Start-Process: PS 5.1 joins
# an array ArgumentList with bare spaces, so an expression containing
# spaces/semicolons is split and Blender treats the tail as a file to
# open. Returns @{ ExitCode; Output; Error; TimedOut }.
function Invoke-BlenderHeadless {
    param([string]$Exe, [string]$Code, [string]$Tag)
    $tmpPy = Join-Path ([System.IO.Path]::GetTempPath()) ("billet-blender-" + $Tag + "-" + [System.IO.Path]::GetRandomFileName() + ".py")
    $tmpOut = Join-Path ([System.IO.Path]::GetTempPath()) ("billet-blender-" + $Tag + "-" + [System.IO.Path]::GetRandomFileName() + ".out.txt")
    $tmpErr = Join-Path ([System.IO.Path]::GetTempPath()) ("billet-blender-" + $Tag + "-" + [System.IO.Path]::GetRandomFileName() + ".err.txt")
    try { [System.IO.File]::WriteAllText($tmpPy, $Code, [System.Text.Encoding]::ASCII) }
    catch { return @{ ExitCode = -1; Output = ''; Error = "could not write temp script $tmpPy ($($_.Exception.Message))"; TimedOut = $false } }
    # Array ArgumentList with the path element explicitly double-quoted:
    # PS 5.1 joins array elements with bare spaces and adds NO quoting
    # of its own, so a path with spaces would split without the quotes.
    # (A single verbatim string was tried first - it also produced no
    # marker and a null ExitCode on the tower, so the form changed to
    # the most compatible one. Success is judged by the marker in
    # stdout, never by ExitCode alone: on this tower Blender's
    # Start-Process ExitCode has come back null in two separate runs.)
    $argList = @('--background', '--python', ('"' + $tmpPy + '"'))
    try {
        $p = Start-Process -FilePath $Exe -ArgumentList $argList -NoNewWindow -RedirectStandardOutput $tmpOut -RedirectStandardError $tmpErr -PassThru -ErrorAction Stop
        if (-not $p.WaitForExit(120000)) {
            try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }
            return @{ ExitCode = -1; Output = ''; Error = 'timed out after 2 minutes (killed)'; TimedOut = $true; HasExited = $false }
        }
        $out = ''
        try { $out = (Get-Content $tmpOut -Raw -ErrorAction SilentlyContinue) + "`n" + (Get-Content $tmpErr -Raw -ErrorAction SilentlyContinue) } catch { }
        return @{ ExitCode = $p.ExitCode; Output = $out; Error = ''; TimedOut = $false; HasExited = $p.HasExited }
    } catch {
        return @{ ExitCode = -1; Output = ''; Error = $_.Exception.Message; TimedOut = $false; HasExited = $false }
    } finally {
        foreach ($f in @($tmpPy, $tmpOut, $tmpErr)) { try { Remove-Item $f -Force -ErrorAction SilentlyContinue } catch { } }
    }
}

# --- Install + enable + verify, per version ---
$anyOk = $false
$results = @()
foreach ($b in $installs) {
    $ver = $b.Version
    $exe = $b.Exe
    $appData = if ($env:APPDATA) { $env:APPDATA } else { Join-Path $env:USERPROFILE 'AppData\Roaming' }
    $addonDir = Join-Path $appData "Blender Foundation\Blender\$ver\scripts\addons"
    $startupDir = Join-Path $appData "Blender Foundation\Blender\$ver\scripts\startup"
    $res = @{ Version = $ver; Exe = $exe; Installed = $false; Enabled = $false; Verified = $false; Note = '' }
    try { New-Item -ItemType Directory -Path $addonDir -Force | Out-Null } catch { Write-AddWarn "Blender $ver : could not create addons folder $addonDir ($($_.Exception.Message))"; $results += $res; continue }
    try { New-Item -ItemType Directory -Path $startupDir -Force | Out-Null } catch { }
    try {
        Copy-Item -Path $AddonFile -Destination (Join-Path $addonDir 'billet_blender_addon.py') -Force
        $res.Installed = $true
        Write-AddOk "Blender $ver : add-on copied to $addonDir"
    } catch { Write-AddWarn "Blender $ver : copy failed ($($_.Exception.Message))"; $results += $res; continue }
    if ($StartupFile) {
        try { Copy-Item -Path $StartupFile -Destination (Join-Path $startupDir 'billet_mcp_startup.py') -Force; Write-AddOk "Blender $ver : startup safety net copied to $startupDir" } catch { Write-AddWarn "Blender $ver : startup script copy failed ($($_.Exception.Message)) - add-on still installed, safety net missing." }
    }
    # Enable headless: addon_enable + save_userpref, 120 s timeout.
    # The marker in stdout proves the enable code actually ran. Exit
    # code is NOT trusted here: on this tower Blender's Start-Process
    # ExitCode has come back null in two separate runs, so a missing
    # marker + null exit code used to be reported with no diagnosis.
    # Now the warning always carries the exit code, HasExited, and the
    # output tail, so the next failure says what Blender actually did.
    $enableCode = "import bpy`nbpy.ops.preferences.addon_enable(module='billet_blender_addon')`nbpy.ops.wm.save_userpref()`nprint('BILLET_ADDON_ENABLE_OK')"
    $en = Invoke-BlenderHeadless -Exe $exe -Code $enableCode -Tag ("enable-" + $ver)
    $enTail = (($en.Output -split "`n" | Where-Object { $_ -match '\S' } | Select-Object -Last 5) -join ' / ')
    if ($en.TimedOut) { Write-AddWarn "Blender $ver : headless enable timed out after 2 minutes (killed) - close Blender and run this script again, or enable it once in Blender: Preferences > Add-ons > search Billet > tick it."; $results += $res; continue }
    if ($en.Output -match 'BILLET_ADDON_ENABLE_OK') {
        $res.Enabled = $true
        Write-AddOk "Blender $ver : add-on enabled headless and preferences saved (marker seen; exit code $($en.ExitCode))."
    } else {
        Write-AddWarn "Blender $ver : headless enable produced no enable marker (exit code '$($en.ExitCode)', HasExited=$($en.HasExited), error='$($en.Error)'). Output tail: $enTail. The add-on file IS installed; enable it once in Blender: Preferences > Add-ons > search Billet > tick it, then reopen Blender."
        $results += $res; continue
    }
    # Verify with a FRESH headless run: is the add-on in the preferences?
    $verifyCode = "import bpy`nprint('BILLET_ADDON_ENABLED' if 'billet_blender_addon' in bpy.context.preferences.addons else 'BILLET_ADDON_DISABLED')"
    $vf = Invoke-BlenderHeadless -Exe $exe -Code $verifyCode -Tag ("verify-" + $ver)
    if ($vf.TimedOut) { Write-AddWarn "Blender $ver : verify timed out - enable looked OK, but not proven. Reopen Blender and check the gateway blender_status." }
    elseif ($vf.Output -match 'BILLET_ADDON_ENABLED') { $res.Verified = $true; $anyOk = $true; Write-AddOk "Blender $ver : VERIFIED - add-on is enabled in the saved preferences. Open Blender and the 127.0.0.1:9877 server starts itself; the gateway blender_status should show live_addon true." }
    else { Write-AddWarn "Blender $ver : enable ran but the fresh check says DISABLED - the preferences did not stick (Blender was probably open and overwrote them on exit). Close Blender completely, then run this script again - or just reopen Blender once, the startup script re-enables it." }
    $results += $res
}

Write-AddLog '--- Blender add-on install summary ---'
foreach ($r in $results) { Write-AddLog "  Blender $($r.Version): installed=$($r.Installed) enabled=$($r.Enabled) verified=$($r.Verified)  ($($r.Exe))" }
if ($anyOk) {
    Write-AddOk 'Blender is ready: open Blender (any version above) and the Billet MCP Gateway server starts itself on 127.0.0.1:9877. No manual steps in Blender. If Blender was open during this install, close and reopen it once.'
    Write-AddLog "Full log: $($script:LogFile)"
    exit 0
}
Write-AddWarn 'No Blender version was VERIFIED enabled. The add-on file was installed where possible - see the per-version lines above for the real reason. One-click fix: right-click the Billet tray icon > Fix Blender add-on, or run Install-Billet-Blender-Addon.ps1 again (close Blender first). Manual fallback, only if that still fails: Blender > Preferences > Add-ons > search Billet > tick Billet MCP Gateway, then reopen Blender.'
Write-AddLog "Full log: $($script:LogFile)"
exit 1
