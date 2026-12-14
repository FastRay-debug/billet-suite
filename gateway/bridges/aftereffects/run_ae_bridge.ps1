# run_ae_bridge.ps1
# ============================================================================
# Billet Audio Works - After Effects COM runner (Windows only).
#
# The Billet MCP Gateway (port 8001) calls this script; this script is
# the ONLY part that talks to After Effects. It runs the Billet AE bridge
# (.jsx) inside the open After Effects app through COM
# (AfterFX.Application -> app.DoScriptFile) and reports the JSON result
# the bridge wrote back. It never pretends success: every failure mode
# returns ok:false with the exact install step that fixes it.
#
# Usage (gateway calls it; Fast never runs this by hand):
#   .\run_ae_bridge.ps1 -BridgeScript "<...>\billet_ae_bridge.jsx" `
#                       -JobFile "<...>\ae_job.json" `
#                       -ResultFile "<...>\ae_result.json"
#   .\run_ae_bridge.ps1 -Mode script -Script "<allowlisted .jsx>" [-TimeoutSeconds 120]
#
# Modes:
#   bridge (default) - run billet_ae_bridge.jsx with the job file the
#     gateway already wrote; read ae_result.json back. The .jsx reads its
#     job from %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\ae_job.json
#     (its own default), so -JobFile/-ResultFile must point there.
#   script - run one allowlisted .jsx directly via COM. The gateway
#     allowlist-checks the path first; this script re-checks it. A script
#     run this way writes no result file, so success only means "COM ran
#     it without an error" - the script itself must be checked in AE.
#
# Exit code: 0 whenever this script produced a JSON answer (even ok:false
# - that is a real answer, not a crash). Non-zero only if PowerShell
# itself could not run (bad args, missing files).
# Output: exactly one JSON object on stdout, nothing else.
# ============================================================================
[CmdletBinding()]
param(
    [ValidateSet("bridge", "script")][string]$Mode = "bridge",
    [string]$BridgeScript = "",
    [string]$JobFile = "",
    [string]$ResultFile = "",
    [string]$Script = "",
    [int]$TimeoutSeconds = 300
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"

function Write-Answer {
    param([hashtable]$Answer)
    $Answer | ConvertTo-Json -Depth 8 -Compress
}

function Fail {
    param([string]$Error, [string]$Step, [hashtable]$Extra = @{})
    $a = @{ ok = $false; error = $Error; install_step = $Step; bridge = "run_ae_bridge.ps1" }
    foreach ($k in $Extra.Keys) { $a[$k] = $Extra[$k] }
    Write-Answer $a
    exit 0
}

if ([string]::IsNullOrWhiteSpace($BridgeScript)) {
    $BridgeScript = Join-Path $PSScriptRoot "billet_ae_bridge.jsx"
}
$jobsDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\jobs"
if ([string]::IsNullOrWhiteSpace($JobFile)) { $JobFile = Join-Path $jobsDir "ae_job.json" }
if ([string]::IsNullOrWhiteSpace($ResultFile)) { $ResultFile = Join-Path $jobsDir "ae_result.json" }

# --- 1. After Effects must be open (COM can only reach a running app) ---
$proc = Get-Process -Name "AfterFX" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $proc) {
    Fail "After Effects is not open on the tower, so nothing was run." `
        "Open After Effects (any project for most actions), then run the tool again. If After Effects is not installed, install it from Creative Cloud - the Billet installer never downloads Adobe apps." `
        @{ checked = "Get-Process AfterFX (not running)" }
}

# --- 2. The script to run must exist ---------------------------------------
$toRun = $BridgeScript
if ($Mode -eq "script") {
    if ([string]::IsNullOrWhiteSpace($Script)) {
        Fail "run_script needs a .jsx script path." "Pass a .jsx file under %LOCALAPPDATA%\Billet Audio Works\MCP\scripts\aftereffects or C:\Rap Tyght\AI\3D Library."
    }
    $toRun = $Script
}
if (-not (Test-Path -LiteralPath $toRun)) {
    Fail "Bridge script not found: $toRun" `
        "Re-run the Billet MCP Suite installer with the After Effects component ticked - it copies the bridge files. Or copy billet_ae_bridge.jsx to %LOCALAPPDATA%\Billet Audio Works\MCP\scripts\aftereffects\ by hand." `
        @{ checked = $toRun }
}
if ($Mode -eq "bridge" -and -not (Test-Path -LiteralPath $JobFile)) {
    Fail "Job file not found: $JobFile" `
        "The gateway must write the job file first - this is a gateway bug, not an After Effects problem. Check the gateway log in %LOCALAPPDATA%\Billet Audio Works\MCP\logs\." `
        @{ checked = $JobFile }
}

# --- 3. A stale result file would lie about this run - remove it first -----
if ($Mode -eq "bridge" -and (Test-Path -LiteralPath $ResultFile)) {
    Remove-Item -LiteralPath $ResultFile -Force -ErrorAction SilentlyContinue
}

# --- 4. COM: reach the running app, run the script --------------------------
try {
    $ae = [System.Runtime.InteropServices.Marshal]::GetActiveObject("AfterFX.Application")
} catch {
    Fail "Could not reach After Effects through COM ($($_.Exception.Message)). After Effects is running but its COM server did not answer." `
        "Close After Effects fully and open it again, then run the tool again. If it keeps failing, open a project first - a fresh launch with no project sometimes does not register COM." `
        @{ checked = "Marshal.GetActiveObject(AfterFX.Application)" }
}
try {
    $ae.DoScriptFile($toRun)
} catch {
    $msg = $_.Exception.Message
    if ($Mode -eq "bridge") {
        Fail "After Effects refused to run the bridge script: $msg" `
            "In After Effects: Edit > Preferences > Scripting & Expressions > turn ON 'Allow Scripts to Write Files and Access Network', then run the tool again. Without that checkbox the bridge cannot read its job file or write its result file." `
            @{ checked = "AfterFX.Application.DoScriptFile($toRun)" }
    }
    Fail "After Effects refused to run the script: $msg" `
        "Check the script opens cleanly in After Effects (File > Scripts > Run Script File) - a script error stalls COM the same way." `
        @{ checked = "AfterFX.Application.DoScriptFile($toRun)" }
}

if ($Mode -eq "script") {
    Write-Answer @{ ok = $true; bridge = "run_ae_bridge.ps1"; mode = "script";
        script = $toRun; result = "COM ran the script without an error. The script writes no result file, so check the result in After Effects itself." }
    exit 0
}

# --- 5. Bridge mode: wait for the result file the .jsx writes ---------------
$deadline = (Get-Date).AddSeconds([Math]::Max(5, $TimeoutSeconds))
while (-not (Test-Path -LiteralPath $ResultFile)) {
    if ((Get-Date) -ge $deadline) {
        Fail "After Effects ran the bridge script but no result file appeared at $ResultFile within $TimeoutSeconds seconds." `
            "In After Effects: Edit > Preferences > Scripting & Expressions > turn ON 'Allow Scripts to Write Files and Access Network', then run the tool again. That checkbox is the usual cause - without it the bridge cannot write its result file. A render-queue render can also just be slow: check the Render Queue panel, then try again." `
            @{ checked = $ResultFile; job_file = $JobFile }
    }
    Start-Sleep -Milliseconds 250
}
try {
    $raw = Get-Content -LiteralPath $ResultFile -Raw -ErrorAction Stop
    $result = $raw | ConvertFrom-Json -ErrorAction Stop
    $result | Add-Member -NotePropertyName "via" -NotePropertyValue "com" -Force
    $result | ConvertTo-Json -Depth 8 -Compress
    exit 0
} catch {
    Fail "The bridge wrote a result file that is not valid JSON: $($_.Exception.Message)" `
        "Open $ResultFile in Notepad and check what the bridge actually wrote, then run the tool again." `
        @{ checked = $ResultFile }
}
