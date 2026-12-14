# Run-Billet-Parts-Render.ps1 - step two, tower runner (run ON the tower)
# Step 1 (Blender): render the REUSED library parts in all 4 skins with
#   Billet-Parts-Render-Skins.py (Blender 5.3 headless, EEVEE).
# Step 2 (ComfyUI): polish those renders with ZImageTurbo via
#   Billet-Parts-ComfyUI-Polish.py (reads live loader names from ComfyUI
#   itself on 127.0.0.1:8188 - nothing guessed; skips plainly if ComfyUI
#   is down or the model cannot be loaded).
# Step 3 (wire-in): copy the final textures (polished if present, else
#   Blender renders) into the Editor install branding\skin-textures\
#   with the SAME filenames the GUI already loads (knob-1..4.png,
#   skin1..4-panel.png) - so the next Editor launch shows the real 3D
#   baked look with no code change. Backs up the old files first.
#
# NOTIFY RULE (Fast, hard rule): if anything stops, Fast is told plainly.
# Every step logs to C:\Rap Tyght\AI\3D Library\Renders\Skins\render-run.log
# and a failure shows a topmost pop-up (what stopped, why, what to do
# next) with a 120-second timeout - on timeout the run continues to the
# next step, never hangs forever, never fails silently.
# Usage (tower, PowerShell, from the 3d-parts folder):
#   .\Run-Billet-Parts-Render.ps1
# Requires: Blender 5.3 (found generally), the 5 library .blend parts
# (Billet-Parts-Blender.py already ran), Python 3 on PATH for step 2.
# ComfyUI is OPTIONAL - step 2 skips plainly when it is not up.

if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'
$Library = 'C:\Rap Tyght\AI\3D Library'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RenderScript = Join-Path $ScriptDir 'Billet-Parts-Render-Skins.py'
$PolishScript = Join-Path $ScriptDir 'Billet-Parts-ComfyUI-Polish.py'
$RenderOut = Join-Path $Library 'Renders\Skins\gui'
$PolishedOut = Join-Path $Library 'Renders\Skins\polished'
$LogFile = Join-Path $Library 'Renders\Skins\render-run.log'
$EditorDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor'
$TexDir = Join-Path $EditorDir 'branding\skin-textures'

function Write-Log($msg) {
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg"
    Write-Host $line
    try { Add-Content -Path $LogFile -Value $line -ErrorAction SilentlyContinue } catch { }
}
function Show-Notify($title, $text) {
    # Topmost pop-up, 120 s timeout - on timeout the run CONTINUES.
    Write-Log "NOTIFY: $title - $text"
    try {
        $shell = New-Object -ComObject WScript.Shell
        $null = $shell.Popup($text, 120, $title, 0x30 + 0x1000)
    } catch { Write-Log "NOTIFY: could not show pop-up (continuing): $_" }
}
function Find-Blender {
    $cands = @(
        'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe',
        'C:\Program Files\Blender Foundation\Blender 4.3\blender.exe',
        "$env:LOCALAPPDATA\Blender Foundation\Blender 5.3\blender.exe"
    )
    foreach ($c in $cands) { if (Test-Path $c) { return $c } }
    $found = Get-ChildItem 'C:\Program Files\Blender Foundation' -Filter blender.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { return $found.FullName }
    return $null
}

New-Item -ItemType Directory -Force -Path (Split-Path $LogFile) | Out-Null
Write-Log 'Billet parts skin render run started (step two: Blender renders + ComfyUI ZImage polish + wire-in)'

# --- Pre-check: reuse - the 5 library parts must already exist ---
$parts = @(
    @{ Cat = 'Dials';   Name = 'Billet-Dial' },
    @{ Cat = 'Knobs';   Name = 'Billet-Knob' },
    @{ Cat = 'Meters';  Name = 'Billet-Meter' },
    @{ Cat = 'Panels';  Name = 'Billet-Panel' },
    @{ Cat = 'Effects'; Name = 'Billet-Bolt' }
)
$missing = @()
foreach ($p in $parts) {
    $blend = Join-Path $Library "$($p.Cat)\$($p.Name).blend"
    if (Test-Path $blend) { Write-Log "REUSE: $($p.Cat)/$($p.Name) found in library - reusing, not rebuilding" }
    else { $missing += "$($p.Cat)/$($p.Name)" }
}
if ($missing.Count -gt 0) {
    Show-Notify 'Billet 3D parts render - parts missing' ("These library parts are missing, so the render run cannot start:`n" + ($missing -join "`n") + "`n`nRun Billet-Parts-Blender.py first (or install Billet Quick Editor v1.0.22, which ships the fixed parts script), then re-run this script.")
    Write-Log "STOPPED: missing library parts: $($missing -join ', ')"
    exit 1
}

# --- Step 1: Blender renders, all 4 skins ---
$blender = Find-Blender
if (-not $blender) {
    Show-Notify 'Billet 3D parts render - Blender not found' 'Blender was not found on this machine (checked Program Files, LocalAppData, and a general search). Install Blender 5.3 from blender.org, then re-run this script. Nothing was changed.'
    Write-Log 'STOPPED: Blender not found'
    exit 1
}
Write-Log "Step 1: Blender renders with $blender"
try {
    & $blender -b --python $RenderScript -- $Library $RenderOut 2>&1 | ForEach-Object { Write-Log "blender: $_" }
    if ($LASTEXITCODE -ne 0) { throw "Blender render script exited $LASTEXITCODE" }
    $guiFiles = Get-ChildItem $RenderOut -Filter *.png -ErrorAction SilentlyContinue
    if ($guiFiles.Count -lt 8) { throw "only $($guiFiles.Count) GUI textures rendered, expected 8 (knob-1..4 + skin1..4-panel)" }
    Write-Log "Step 1 OK: $($guiFiles.Count) GUI textures rendered"
} catch {
    Show-Notify 'Billet 3D parts render - Blender step failed' ("The Blender render step stopped: $_`n`nWhat to do: check the log at $LogFile - the Blender console lines above the failure say which part/skin failed. Re-running this script is safe; it reuses the parts and re-renders.")
    Write-Log "Step 1 FAILED: $_"
    exit 1
}

# --- Step 1b: GUI frames, Skin 1 only (Fast 2026-12-10: build the whole
# look OUT OF the 3D parts). Billet-GUI-Frames-Build.py assembles real
# library parts into full GUI frames (header / left / centre / right /
# footer + tachometer gauge) and renders them at exact GUI pixel size.
# Skipped plainly (Blender renders stand) if the script is missing.
$FramesScript = Join-Path $ScriptDir 'Billet-GUI-Frames-Build.py'
$FramesOut = Join-Path $Library 'Renders\Skins\gui-frames'
$framesWired = 0
if (Test-Path $FramesScript) {
    Write-Log 'Step 1b: GUI frames (Skin 1 only) with Billet-GUI-Frames-Build.py'
    try {
        & $blender -b --python $FramesScript -- $Library 2>&1 | ForEach-Object { Write-Log "frames: $_" }
        $frameFiles = Get-ChildItem $FramesOut -Filter *.png -ErrorAction SilentlyContinue
        if ($frameFiles.Count -lt 6) { throw "only $($frameFiles.Count) frame renders, expected 6 (skin1-header/left/centre/right/footer + gauge-1)" }
        Write-Log "Step 1b OK: $($frameFiles.Count) GUI frames rendered (Skin 1, built from 3D parts)"
    } catch {
        Show-Notify 'Billet 3D parts render - GUI frames step failed' ("The Skin 1 GUI-frames step stopped: $_`n`nThe 8 skin textures above still wired in fine - the Editor keeps its baked look. Re-running this script is safe; it re-renders the frames.")
        Write-Log "Step 1b FAILED: $_ - skin textures stand, frames not wired"
    }
} else { Write-Log 'Step 1b skipped: Billet-GUI-Frames-Build.py not in 3d-parts folder - skin textures stand' }

# --- Step 2: ComfyUI ZImage polish (OPTIONAL - skips plainly) ---
$polished = @()
try {
    $py = (Get-Command python -ErrorAction SilentlyContinue).Source
    if (-not $py) { throw 'Python not on PATH' }
    Write-Log 'Step 2: ComfyUI ZImage polish'
    & $py $PolishScript $Library 2>&1 | ForEach-Object { Write-Log "comfyui: $_" }
    $polished = Get-ChildItem $PolishedOut -Filter *.png -ErrorAction SilentlyContinue
    if ($polished.Count -gt 0) { Write-Log "Step 2 OK: $($polished.Count) polished textures" }
    else { Write-Log 'Step 2 skipped (ComfyUI down or polish unavailable) - Blender renders stand as the GUI textures' }
} catch {
    Write-Log "Step 2 skipped: $_ - Blender renders stand as the GUI textures"
}

# --- Step 3: wire-in - copy final textures into the Editor install ---
if (-not (Test-Path (Join-Path $EditorDir 'BilletQuickEditor.ps1'))) {
    Show-Notify 'Billet 3D parts render - Editor not found' ("The renders are done (see $RenderOut), but the Editor install was not found at $EditorDir, so the textures could not be wired in automatically.`n`nWhat to do: install Billet Quick Editor, then copy the 8 PNGs from $RenderOut into <Editor install>\branding\skin-textures\ yourself - same filenames, no code change needed.")
    Write-Log 'Step 3 SKIPPED: Editor install not found - renders kept in library'
    exit 0
}
New-Item -ItemType Directory -Force -Path $TexDir | Out-Null
$backup = Join-Path $TexDir 'backup-before-3d-renders'
New-Item -ItemType Directory -Force -Path $backup | Out-Null
$wired = 0
foreach ($f in (Get-ChildItem $RenderOut -Filter *.png)) {
    $src = $f.FullName
    $pol = Join-Path $PolishedOut $f.Name
    if (Test-Path $pol) { $src = $pol }
    $dst = Join-Path $TexDir $f.Name
    if (Test-Path $dst) { Copy-Item $dst $backup -Force }
    Copy-Item $src $dst -Force
    Write-Log "WIRED: $($f.Name) -> $dst (from $(if ($src -eq $pol) { 'ComfyUI polished' } else { 'Blender render' }))"
    $wired++
}
Write-Log "Step 3 OK: $wired textures wired into the Editor (old files backed up to $backup)"
# Step 3b: wire the Skin 1 GUI frames (built from 3D parts) into the
# Editor skin-textures with the SAME filenames Set-SkinTextures loads
# (skin1-header/left/centre/right/footer.png + gauge-1.png).
foreach ($f in (Get-ChildItem $FramesOut -Filter *.png -ErrorAction SilentlyContinue)) {
    $dst = Join-Path $TexDir $f.Name
    if (Test-Path $dst) { Copy-Item $dst $backup -Force }
    Copy-Item $f.FullName $dst -Force
    Write-Log "WIRED FRAME: $($f.Name) -> $dst"
    $framesWired++
}
if ($framesWired -gt 0) { Write-Log "Step 3b OK: $framesWired Skin 1 GUI frames wired into the Editor" }
else { Write-Log 'Step 3b skipped: no GUI frame renders to wire in - Editor keeps its baked look' }
Show-Notify 'Billet 3D parts render - done' ("All 4 skins rendered from your 3D Library parts and wired into the Editor.`n`n$wired textures installed (knob-1..4 + skin1..4-panel)" + $(if ($framesWired -gt 0) { " + $framesWired Skin 1 GUI frames (header / panels / footer / gauge, built out of the 3D parts)" } else { "" }) + ". Restart the Billet Quick Editor and switch skins - the panels and dials now use the real 3D renders, not flat colours.`n`nRenders kept in: $RenderOut")
Write-Log 'BILLET RENDER RUN DONE'
