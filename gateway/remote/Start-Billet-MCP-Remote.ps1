# Start-Billet-MCP-Remote.ps1 - Billet MCP Suite Remote Control launcher (tower)
# Starts the Billet MCP Suite Remote Control server on port 8002:
# click agent + live screen (near-live stills), Tailscale only.
#
# NOT Billet MCP Suite. Billet MCP Suite is the Studio bridge on port 8000.
# This is Billet MCP Suite Remote Control, port 8002, and it reuses the
# Billet MCP Gateway fixed token - it never generates a token of its own.
# STANDALONE (v1.3.1): no gateway needed. If there is no token yet,
# this launcher generates the fixed token once (same method as the
# gateway) - it never asks you to run the gateway first. When the
# gateway IS installed it shares this same token file, so combined
# mode still works. Other people can use Remote Control the same way:
# install just Remote Control, turn it on, share the token.
#
# Only run this when Fast wants Muse testing / clicking on the tower.
# Turn it off with Stop-Billet-MCP-Remote.ps1, the tray toggle, or the
# Billet Kill Switch (it kills this server too, instantly).
# No host app needs to be open to start it. Studio is not touched.

param([string]$By = 'Fast', [switch]$NonInteractive)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'
$Root = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP'
$LogDir = Join-Path $Root 'logs'
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logs = Get-ChildItem $LogDir -Filter 'remote-*.log' -ErrorAction SilentlyContinue
$num = ('{0:D3}' -f ($logs.Count + 1))
$Log = Join-Path $LogDir "remote-$num.log"
function Log($m) { "$(Get-Date -Format 'HH:mm:ss') $m" | Tee-Object -FilePath $Log -Append }
function Get-BilletAntivirusExclusionFolders {
    # The two folders Windows Defender must leave alone. A folder
    # exclusion is recursive, so excluding 'Billet Audio Works' covers
    # the Editor, the tray, the gateway and Remote Control inside it.
    $folders = @()
    if ($env:LOCALAPPDATA) {
        $folders += (Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp')
        $folders += (Join-Path $env:LOCALAPPDATA 'Billet Audio Works')
    }
    return $folders
}
function Get-BilletAntivirusExclusionSteps {
    # Plain manual steps, for when the automatic add below cannot run
    # (not admin, Defender off, another antivirus in charge). The tray
    # dialog (right-click tray icon > Antivirus exclusions...) shows
    # these same folders with Open folder / Copy path buttons, so the
    # user pastes the path instead of typing it.
    $folders = Get-BilletAntivirusExclusionFolders
    return 'To whitelist the Billet folders yourself: open Windows Security > Virus and threat protection > Manage settings > Exclusions > Add an exclusion > Folder, and add these two folders: ' + ($folders -join ' and ') + '. (Tip: right-click the Billet tray icon > Antivirus exclusions... > Copy path, then paste it straight into the exclusion dialog - no typing.) Then restart Billet MCP Suite Remote Control from the tray, or re-run Billet-MCP-Suite-Setup.exe.'
}
function Test-BilletIsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}
function Add-BilletAntivirusExclusions {
    # AUTOMATIC EXCLUSIONS (v1.3.5, Fast: "do it automatically").
    # Best effort, never throws, never fails the install. Tries
    # Add-MpPreference -ExclusionPath for both Billet folders. Needs
    # admin rights and Windows Defender on - if either is missing it
    # says so plainly and the user does it by hand with the steps
    # above. Returns a short plain result, never a stack trace.
    try {
        if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) { return 'Defender not available (Add-MpPreference is missing - Defender may be off or another antivirus is in charge)' }
        if (-not (Test-BilletIsAdmin)) { return 'not admin (run Setup / the tray as administrator to add exclusions automatically, or add them by hand - see the steps in the tray: Antivirus exclusions...)' }
        $folders = Get-BilletAntivirusExclusionFolders
        if ($folders.Count -eq 0) { return 'failed: LOCALAPPDATA is missing, so the folder paths are unknown' }
        try { Add-MpPreference -ExclusionPath $folders -ErrorAction Stop } catch { return ('failed: ' + $_.Exception.Message) }
        $have = @()
        try { $have = @((Get-MpPreference -ErrorAction SilentlyContinue).ExclusionPath) } catch { }
        $missing = @($folders | Where-Object { $have -notcontains $_ })
        if ($missing.Count -eq 0) { try { New-Item -Path 'HKCU:\Software\Billet Audio Works' -Force -ErrorAction SilentlyContinue | Out-Null; Set-ItemProperty -Path 'HKCU:\Software\Billet Audio Works' -Name 'DefenderExclusions' -Value 1 -ErrorAction SilentlyContinue } catch { }; return 'added' }
        return ('added, but Defender does not list these yet: ' + ($missing -join ', '))
    } catch { return ('failed: ' + $_.Exception.Message) }
}

function Write-RemoteState($Status, $ByName, $Via) {
    # Last on/off change: status, who, when. Never a token.
    try {
        $state = @{ product = 'Billet MCP Suite Remote Control'; status = $Status; by = $ByName; via = $Via; at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') } | ConvertTo-Json -Compress
        Set-Content -Path (Join-Path $LogDir 'remote-state.json') -Value $state -Encoding ascii
    } catch { }
}
Log 'Billet MCP Suite Remote Control launcher - Remote Control, NOT the Billet MCP Gateway'
$script:avExclusionResult = Add-BilletAntivirusExclusions
Log "Antivirus exclusions: $script:avExclusionResult"
if ($script:avExclusionResult -ne 'added') { Log "Antivirus exclusions not added automatically: $(Get-BilletAntivirusExclusionSteps)" }

# --- Token: reuse the Billet MCP Gateway fixed token, never generate one ---
$TokenFile = Join-Path $Root '.billet-mcp-token'
if (-not (Test-Path $TokenFile)) {
    # STANDALONE: generate the fixed token once here, same method as
    # the gateway launcher (32 random bytes, base64, user-only).
    # Never logged, never regenerated after this. When the gateway IS
    # installed it shares this same file, so combined mode still works.
    try {
        New-Item -ItemType Directory -Force -Path $Root | Out-Null
        $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        $bytes = New-Object byte[] 32; $rng.GetBytes($bytes); $rng.Dispose()
        $token = [Convert]::ToBase64String($bytes) -replace '[+/=]',''
        $token | Set-Content -Path $TokenFile -Encoding ascii -NoNewline
        try { icacls $TokenFile /inheritance:r /grant:r "$env:USERNAME:(R,W)" | Out-Null } catch { }
        Log 'Remote Control token GENERATED once (shared with Billet MCP Gateway - same file). Send it to Muse once (tray: Copy Remote Control Token).'
    } catch {
        Log "FAIL: could not generate a token: $($_.Exception.Message)"
        if (-not $NonInteractive) { Read-Host 'Press Enter to close' }; exit 1
    }
} else {
    Log 'Billet MCP Gateway token found (reused - never regenerated, never printed).'
}

# --- Find Python, generally ---
$python = $null
foreach ($cand in @('py', 'python', 'python3')) {
    $c = Get-Command $cand -ErrorAction SilentlyContinue
    if ($c) { $python = $c.Source; break }
}
if (-not $python) {
    foreach ($p in @('C:\Python315\python.exe', 'C:\Python313\python.exe', 'C:\Python312\python.exe',
                     "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
                     "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe")) {
        if (Test-Path $p) { $python = $p; break }
    }
}
if (-not $python) {
    Log 'FAIL: no Python found. Install Python 3.12+ from python.org, or run Billet-MCP-Suite-Setup.exe (it downloads Python if missing).'
    if (-not $NonInteractive) { Read-Host 'Press Enter to close' }; exit 1
}
Log "Python: $python"

$Server = Join-Path $PSScriptRoot 'billet_remote_server.py'
if (-not (Test-Path $Server)) { $Server = Join-Path $Root 'remote\billet_remote_server.py' }
if (-not (Test-Path $Server)) {
    Log "FAIL: billet_remote_server.py not found next to this script or in $Root\remote"
    Log 'Fallback: tick Billet MCP Suite Remote Control in Billet-MCP-Suite-Setup.exe, then re-run.'
    if (-not $NonInteractive) { Read-Host 'Press Enter to close' }; exit 1
}

# --- Start, hidden, on Tailscale only ---
Log 'Remote Control: http://0.0.0.0:8002/  (Tailscale only - 100.64.0.0/10 + localhost)'
Log 'Screen: GET /screen.jpg, stream: GET /screen.mjpeg?fps=2 (near-live stills, 1-5 fps, not true video)'
Log 'Click: POST /api/click, /api/click_button, /api/key, /api/type - every command is written to remote-audit.log'
$env:BILLET_MCP_TOKEN = (Get-Content $TokenFile -Raw).Trim()
$proc = Start-Process -FilePath $python -ArgumentList "`"$Server`" --host 0.0.0.0 --port 8002 --by $By --via start-script" `
    -WorkingDirectory (Split-Path $Server) -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput (Join-Path $LogDir 'remote-server-out.log') `
    -RedirectStandardError (Join-Path $LogDir 'remote-server-err.log')
$proc.Id | Set-Content -Path (Join-Path $LogDir 'remote.pid') -Encoding ascii
Write-RemoteState 'on' $By 'start-script'
Log "Remote Control started (PID $($proc.Id), turned on by $By). Stop it with Stop-Billet-MCP-Remote.ps1, the tray, the Kill Switch, or Muse (gateway remote_stop)."
Start-Sleep -Seconds 3
try {
    $r = Invoke-WebRequest -Uri 'http://127.0.0.1:8002/health' -UseBasicParsing -TimeoutSec 5
    Log "Health check: $($r.StatusCode) $($r.Content)"
} catch {
    Log "Health check FAILED: $($_.Exception.Message) - see remote-server-err.log in $LogDir"
}
Log "Done. Log: $Log"
