# Start-Billet-Overlay.ps1
# Billet Audio Works - Billet Overlay launcher (v1.0.0).
# Finds Python generally (PATH, then well-known locations, every drive
# is NOT needed here - Python is either on PATH or in a standard spot)
# and starts billet_overlay.py with pythonw (no black console window).
# Never hard-codes Fast's tower paths. If Python is missing it says so
# plainly with the official download link, instead of failing silently.
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$app = Join-Path $here 'billet_overlay.py'
if (-not (Test-Path $app)) { Write-Host "Billet Overlay app not found: $app"; exit 1 }
$pythonw = $null
foreach ($cand in @('pythonw', 'py')) {
    $c = Get-Command $cand -ErrorAction SilentlyContinue
    if ($c) { $pythonw = $c.Source; break }
}
if (-not $pythonw) {
    foreach ($p in @('C:\Python315\pythonw.exe', 'C:\Python313\pythonw.exe',
                     'C:\Python312\pythonw.exe', 'C:\Python311\pythonw.exe',
                     "$env:LOCALAPPDATA\Programs\Python\Python313\pythonw.exe",
                     "$env:LOCALAPPDATA\Programs\Python\Python312\pythonw.exe")) {
        if (Test-Path $p) { $pythonw = $p; break }
    }
}
if (-not $pythonw) {
    Write-Host 'Billet Overlay needs Python 3.10+ with tkinter.'
    Write-Host 'Get it here (official): https://www.python.org/downloads/'
    Write-Host 'Then run this launcher again.'
    exit 1
}
Start-Process -FilePath $pythonw -ArgumentList "`"$app`"" -WindowStyle Hidden
Write-Host "Billet Overlay started (pythonw: $pythonw)."
