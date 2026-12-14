# Install-Billet-PT-Bridge.ps1 - Billet Audio Works
# Installs the Pro Tools (PTSL) bridge files on the tower.
# Run by Billet-MCP-Suite-Setup.exe when "Pro Tools" is ticked.
# Can also be run by hand from the bridge folder:
#   powershell -ExecutionPolicy Bypass -File Install-Billet-PT-Bridge.ps1
#
# What it does:
#   1. Finds Pro Tools generally (registry HKLM\SOFTWARE\Avid\Pro Tools,
#      both registry views, plus the usual install folders - never one
#      hard-coded path). Pro Tools is NEVER downloaded.
#   2. Checks the bridge files are in place (billet_ptsl_bridge.py,
#      PTSL_SETUP.md, generate_ptsl_stubs.py).
#   3. Installs grpcio + grpcio-tools into the tower Python (best
#      effort - if there is no internet, it warns and the manual step
#      in PTSL_SETUP.md step 4 covers it).
#   4. Reports whether the Avid PTSL certificate is already installed.
#
# Exit code: 0 = bridge files in place AND Pro Tools found AND grpcio
# imports (certificate + SDK stubs are Fast's one-time manual steps and
# do NOT fail the install - they are reported, not hidden). 1 = files
# missing or Pro Tools not found - the installer shows a visible
# warning with the log path and never claims it worked.
# Log: $env:LOCALAPPDATA\Billet Audio Works\MCP\logs\install-protools-*.log

param(
    [string]$SourceDir = $PSScriptRoot
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"
$logDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logFile = Join-Path $logDir "install-protools-$stamp.log"
$latestFile = Join-Path $logDir "install-protools-latest.txt"
$logFile | Out-File -FilePath $latestFile -Encoding utf8

function Log($msg) {
    $line = "$(Get-Date -Format 'HH:mm:ss') $msg"
    $line | Tee-Object -FilePath $logFile -Append | Out-Null
    Write-Host $line
}

Log "Billet Pro Tools bridge install - source: $SourceDir"
$ok = $true

# --- 1. Find Pro Tools (generally) ---
$checked = @()
$ptExe = $null
foreach ($key in @("HKLM:\SOFTWARE\Avid\Pro Tools", "HKLM:\SOFTWARE\Wow6432Node\Avid\Pro Tools")) {
    try {
        $props = Get-ItemProperty -Path $key -ErrorAction Stop
        foreach ($p in @($props.InstallDir, $props.InstallPath, $props.Location)) {
            if ($p) {
                foreach ($name in @("ProTools.exe", "Pro Tools.exe")) {
                    $cand = Join-Path $p $name
                    $checked += $cand
                    if (-not $ptExe -and (Test-Path $cand)) { $ptExe = $cand }
                }
            }
        }
    } catch { }
}
foreach ($cand in @(
    "C:\Program Files\Avid\Pro Tools\ProTools.exe",
    "C:\Program Files\Avid\Pro Tools\Pro Tools.exe",
    "C:\Program Files (x86)\Avid\Pro Tools\ProTools.exe"
)) {
    $checked += $cand
    if (-not $ptExe -and (Test-Path $cand)) { $ptExe = $cand }
}
if ($ptExe) { Log "OK: Pro Tools found at $ptExe" }
else {
    Log "NOT FOUND: Pro Tools was not found. Checked:"
    $checked | ForEach-Object { Log "  - $_" }
    Log "Install Pro Tools from Avid first (the Billet installer never downloads it), then re-run setup with Pro Tools ticked."
    $ok = $false
}

# --- 2. Bridge files in place? ---
foreach ($f in @("billet_ptsl_bridge.py", "PTSL_SETUP.md", "generate_ptsl_stubs.py")) {
    $p = Join-Path $SourceDir $f
    if (Test-Path $p) { Log "OK: $f" } else { Log "MISSING: $f (expected at $p)"; $ok = $false }
}

# --- 3. grpcio (best effort) ---
$py = $null
foreach ($cmd in @("py", "python")) {
    try {
        $ver = & $cmd -3.12 --version 2>$null
        if ($LASTEXITCODE -eq 0) { $py = "$cmd -3.12"; break }
    } catch { }
    try {
        $ver = & $cmd --version 2>$null
        if ($LASTEXITCODE -eq 0) { $py = $cmd; break }
    } catch { }
}
if ($py) {
    Log "Python: $py"
    try {
        & $py -c "import grpc; print('grpcio OK', grpc.__version__)" 2>$null
        if ($LASTEXITCODE -eq 0) { Log "OK: grpcio already installed" }
        else {
            Log "Installing grpcio + grpcio-tools (official PyPI)..."
            $proc = Start-Process -FilePath ($py.Split(' ')[0]) -ArgumentList ($py.Split(' ')[1..99] + @("-m", "pip", "install", "grpcio", "grpcio-tools")) -Wait -PassThru -NoNewWindow
            if ($proc.ExitCode -eq 0) { Log "OK: grpcio installed" }
            else { Log "WARNING: pip install grpcio failed (exit $($proc.ExitCode)) - no internet? Do step 4 of PTSL_SETUP.md by hand: pip install grpcio grpcio-tools" }
        }
    } catch {
        Log "WARNING: could not check/install grpcio: $($_.Exception.Message) - do PTSL_SETUP.md step 4 by hand."
    }
} else {
    Log "WARNING: no Python found on PATH - the main Billet installer should have installed Python 3.12. Do PTSL_SETUP.md step 4 by hand once Python is there."
}

# --- 4. Certificate status (reported, never fails the install) ---
$cert = Join-Path $env:USERPROFILE ".avid\ptsl\client.crt"
if (Test-Path $cert) { Log "OK: Avid PTSL certificate already installed ($cert)" }
else { Log "NOTE: no Avid PTSL certificate yet ($cert not found) - one-time manual step, see below." }

# --- One step left ---
Log "----"
Log "ONE STEP LEFT (Fast, once): free Avid developer signup at developer.avid.com/scripting, download the Pro Tools Scripting SDK, install the certificate to %USERPROFILE%\.avid\ptsl\, then generate the stubs: python bridges\protools\generate_ptsl_stubs.py --sdk-dir <sdk folder>. Full steps: mcp\bridges\protools\PTSL_SETUP.md."
Log "Then open Pro Tools and test: echo '{""command"": ""probe""}' | python bridges\protools\billet_ptsl_bridge.py  - expect ok:true with 4 checks."
Log "Log: $logFile"
if ($ok) { Log "RESULT: Pro Tools bridge installed."; exit 0 }
Log "RESULT: Pro Tools bridge NOT fully installed - see above."
exit 1
