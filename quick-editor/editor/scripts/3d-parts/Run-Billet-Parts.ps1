# Run-Billet-Parts.ps1 - tower runner: builds new Billet 3D parts locally.
# Run this ON THE TOWER (Fast's machine), not in Muse chat - that is the
# point: his computer does the work all day, Muse usage stays low.
# Finds Blender generally (registry / Program Files / custom paths),
# runs Billet-Parts-Blender.py headless, drops parts categorized into
# C:\Rap Tyght\AI\3D Library. Never hard-codes one Blender version/path.
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'
$Library = 'C:\Rap Tyght\AI\3D Library'
$Script  = Join-Path $PSScriptRoot 'Billet-Parts-Blender.py'
$Log     = Join-Path $Library 'Billet-Parts-Build.log'

function Find-Blender {
    $cands = @()
    foreach ($p in @(
        'C:\Program Files\Blender Foundation\Blender*\blender.exe',
        'C:\Program Files (x86)\Blender Foundation\Blender*\blender.exe',
        "$env:LOCALAPPDATA\Blender Foundation\Blender*\blender.exe",
        "$env:ProgramFiles\Blender Foundation\Blender*\blender.exe")) {
        $cands += Get-ChildItem $p -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName
    }
    try {
        $reg = Get-ItemProperty 'HKLM:\SOFTWARE\Blender Foundation\Blender' -ErrorAction SilentlyContinue
        if ($reg -and $reg.'(default)') { $cands += $reg.'(default)' }
    } catch {}
    $cmd = Get-Command blender -ErrorAction SilentlyContinue
    if ($cmd) { $cands += $cmd.Source }
    $cands = $cands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique
    return $cands | Select-Object -First 1
}

$blender = Find-Blender
if (-not $blender) {
    Write-Host "[FAIL] Blender was not found. Checked: Program Files, Program Files (x86), LocalAppData, registry, PATH."
    Write-Host "Install Blender (blender.org) or tell the script where it is, then run this again."
    exit 1
}
Write-Host "[OK] Blender: $blender"
Write-Host "[OK] Library: $Library"
Write-Host "[OK] Script: $Script"
& $blender -b --python $Script -- $Library 2>&1 | Tee-Object -FilePath $Log -Append
if ($LASTEXITCODE -ne 0) { Write-Host "[FAIL] Blender exited $LASTEXITCODE - see $Log"; exit $LASTEXITCODE }
Write-Host "[OK] Done. New parts are categorized in $Library (Dials / Knobs / Meters / Panels / Effects)."
Write-Host "Reuse first: check the library before making another part."
