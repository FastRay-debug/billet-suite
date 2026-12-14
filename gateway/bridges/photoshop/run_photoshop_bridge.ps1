# run_photoshop_bridge.ps1
# ============================================================================
# Billet Audio Works - Photoshop COM / UXP runner (Windows only).
#
# The Billet MCP Gateway (port 8001) calls this script; this script is
# the part that talks to Photoshop. Three modes:
#
#   bridge (default) - run billet_photoshop_bridge.jsx inside the open
#     Photoshop app through COM (Photoshop.Application ->
#     app.DoJavaScriptFile) and read photoshop_result.json back. Photoshop
#     must be open. No special preference is needed for COM scripts.
#   script - run one allowlisted .jsx directly via COM. A script run this
#     way writes no result file, so success only means "COM ran it without
#     an error" - check the result in Photoshop itself.
#   uxp - do NOT touch COM. The gateway already wrote
#     photoshop_uxp_job.json; this script just waits for the UXP bridge
#     (.psjs, loaded in the UXP Developer Tool or the Billet UXP panel on
#     127.0.0.1:38452) to pick the job up and write
#     photoshop_uxp_result.json. If no result appears, the UXP bridge is
#     not loaded - that is reported honestly, never faked.
#
# Exit code: 0 whenever this script produced a JSON answer (even ok:false
# - that is a real answer, not a crash). Non-zero only if PowerShell
# itself could not run (bad args, missing files).
# Output: exactly one JSON object on stdout, nothing else.
# ============================================================================
[CmdletBinding()]
param(
    [ValidateSet("bridge", "script", "uxp")][string]$Mode = "bridge",
    [string]$BridgeScript = "",
    [string]$JobFile = "",
    [string]$ResultFile = "",
    [string]$Script = "",
    [int]$TimeoutSeconds = 120
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"

function Write-Answer {
    param([hashtable]$Answer)
    $Answer | ConvertTo-Json -Depth 8 -Compress
}

function Fail {
    param([string]$Error, [string]$Step, [hashtable]$Extra = @{})
    $a = @{ ok = $false; error = $Error; install_step = $Step; bridge = "run_photoshop_bridge.ps1" }
    foreach ($k in $Extra.Keys) { $a[$k] = $Extra[$k] }
    Write-Answer $a
    exit 0
}

if ([string]::IsNullOrWhiteSpace($BridgeScript)) {
    $BridgeScript = Join-Path $PSScriptRoot "billet_photoshop_bridge.jsx"
}
$jobsDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\jobs"
if ([string]::IsNullOrWhiteSpace($JobFile)) {
    $JobFile = Join-Path $jobsDir "photoshop_job.json"
}
if ([string]::IsNullOrWhiteSpace($ResultFile)) {
    $ResultFile = Join-Path $jobsDir "photoshop_result.json"
}
if ($Mode -eq "uxp") {
    # UXP job/result files have their own names - the .psjs reads these.
    if ($JobFile -eq (Join-Path $jobsDir "photoshop_job.json")) {
        $JobFile = Join-Path $jobsDir "photoshop_uxp_job.json"
    }
    if ($ResultFile -eq (Join-Path $jobsDir "photoshop_result.json")) {
        $ResultFile = Join-Path $jobsDir "photoshop_uxp_result.json"
    }
}

# --- UXP mode: no COM at all - just wait for the loaded .psjs ---------------
if ($Mode -eq "uxp") {
    if (-not (Test-Path -LiteralPath $JobFile)) {
        Fail "UXP job file not found: $JobFile" `
            "The gateway must write the job file first - this is a gateway bug, not a Photoshop problem. Check the gateway log in %LOCALAPPDATA%\Billet Audio Works\MCP\logs\." `
            @{ checked = $JobFile }
    }
    if (Test-Path -LiteralPath $ResultFile) {
        Remove-Item -LiteralPath $ResultFile -Force -ErrorAction SilentlyContinue
    }
    # NOTE: the result file was just deleted above, so the wait below only
    # ever sees a result written for THIS job. Do not re-order this.
    $deadline = (Get-Date).AddSeconds([Math]::Max(5, $TimeoutSeconds))
    while (-not (Test-Path -LiteralPath $ResultFile)) {
        if ((Get-Date) -ge $deadline) {
            Fail "The Photoshop UXP bridge did not pick up the job within $TimeoutSeconds seconds - nothing was filled, changed, or exported." `
                "Load the Billet UXP bridge in Photoshop first: open the UXP Developer Tool, load billet_photoshop_uxp.psjs (from %LOCALAPPDATA%\Billet Audio Works\MCP\scripts\photoshop\), then run the tool again. A .psjs does NOT run from File > Scripts. Generative Fill also needs Creative Cloud sign-in and Firefly credits." `
                @{ checked = $ResultFile; job_file = $JobFile }
        }
        Start-Sleep -Milliseconds 250
    }
    try {
        $raw = Get-Content -LiteralPath $ResultFile -Raw -ErrorAction Stop
        $result = $raw | ConvertFrom-Json -ErrorAction Stop
        $result | Add-Member -NotePropertyName "via" -NotePropertyValue "uxp" -Force
        $result | ConvertTo-Json -Depth 8 -Compress
        exit 0
    } catch {
        Fail "The UXP bridge wrote a result file that is not valid JSON: $($_.Exception.Message)" `
            "Open $ResultFile in Notepad and check what the bridge actually wrote, then run the tool again." `
            @{ checked = $ResultFile }
    }
}

# --- COM modes: Photoshop must be open ---------------------------------------
$proc = Get-Process -Name "Photoshop" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $proc) {
    Fail "Photoshop is not open on the tower, so nothing was run." `
        "Open Photoshop, then run the tool again. If Photoshop is not installed, install it from Creative Cloud - the Billet installer never downloads Adobe apps." `
        @{ checked = "Get-Process Photoshop (not running)" }
}

$toRun = $BridgeScript
if ($Mode -eq "script") {
    if ([string]::IsNullOrWhiteSpace($Script)) {
        Fail "run_script needs a .jsx script path." "Pass a .jsx file under %LOCALAPPDATA%\Billet Audio Works\MCP\scripts\photoshop or C:\Rap Tyght\AI\3D Library. A .psjs cannot run this way - load it in the UXP Developer Tool instead."
    }
    if ($Script -match "\.psjs$") {
        Fail "A .psjs file cannot run through COM ($Script)." `
            "Load the .psjs in Photoshop with the UXP Developer Tool (File > Load) - a .psjs does NOT run from File > Scripts and cannot run through COM. Use the UXP bridge actions (e.g. photoshop_generative_fill) instead." `
            @{ checked = $Script }
    }
    $toRun = $Script
}
if (-not (Test-Path -LiteralPath $toRun)) {
    Fail "Bridge script not found: $toRun" `
        "Re-run the Billet MCP Suite installer with the Photoshop component ticked - it copies the bridge files. Or copy billet_photoshop_bridge.jsx to %LOCALAPPDATA%\Billet Audio Works\MCP\scripts\photoshop\ by hand." `
        @{ checked = $toRun }
}
if ($Mode -eq "bridge" -and -not (Test-Path -LiteralPath $JobFile)) {
    Fail "Job file not found: $JobFile" `
        "The gateway must write the job file first - this is a gateway bug, not a Photoshop problem. Check the gateway log in %LOCALAPPDATA%\Billet Audio Works\MCP\logs\." `
        @{ checked = $JobFile }
}

# A stale result file would lie about this run - remove it first.
if ($Mode -eq "bridge" -and (Test-Path -LiteralPath $ResultFile)) {
    Remove-Item -LiteralPath $ResultFile -Force -ErrorAction SilentlyContinue
}

try {
    $ps = [System.Runtime.InteropServices.Marshal]::GetActiveObject("Photoshop.Application")
} catch {
    Fail "Could not reach Photoshop through COM ($($_.Exception.Message)). Photoshop is running but its COM server did not answer." `
        "Close Photoshop fully and open it again, then run the tool again." `
        @{ checked = "Marshal.GetActiveObject(Photoshop.Application)" }
}
try {
    $ps.DoJavaScriptFile($toRun)
} catch {
    Fail "Photoshop refused to run the script: $($_.Exception.Message)" `
        "Check the script opens cleanly in Photoshop (File > Scripts > Browse) - a script error stalls COM the same way. If the document the tool needs is not open, open it first." `
        @{ checked = "Photoshop.Application.DoJavaScriptFile($toRun)" }
}

if ($Mode -eq "script") {
    Write-Answer @{ ok = $true; bridge = "run_photoshop_bridge.ps1"; mode = "script";
        script = $toRun; result = "COM ran the script without an error. The script writes no result file, so check the result in Photoshop itself." }
    exit 0
}

# Bridge mode: wait for the result file the .jsx writes.
$deadline = (Get-Date).AddSeconds([Math]::Max(5, $TimeoutSeconds))
while (-not (Test-Path -LiteralPath $ResultFile)) {
    if ((Get-Date) -ge $deadline) {
        Fail "Photoshop ran the bridge script but no result file appeared at $ResultFile within $TimeoutSeconds seconds." `
            "Check Photoshop for a dialog box blocking the script (a modal dialog stalls the bridge until someone clicks it), close it, then run the tool again. If no dialog is showing, check the gateway log." `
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
