# Build-Billet-LUNA-Addon.ps1 - Billet Audio Works
# Builds the Billet LUNA Bridge Add On from source on this tower and
# packs Billet-LUNA-Bridge.lunaaddon for distribution / install.
#
# The UA LUNA Builder SDK is ALREADY installed on the tower - this script
# FINDS it (same detection as Install-Billet-LUNA-Addon.ps1) and uses it.
# It does NOT download the SDK again. If it cannot find it, it stops and
# lists everything it checked - it never guesses a path.
#
# Steps: detect SDK -> point package.json at it -> npm install
# (legacy-peer-deps, npm 10 quirk) -> npm test (MockEngine, no LUNA)
# -> ua-builder pack -> Billet-LUNA-Bridge.lunaaddon in this folder.
[CmdletBinding()]
param(
  [string]$AddonDir = $PSScriptRoot,
  [string]$SdkPath = $env:BILLET_LUNA_SDK
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = 'Stop'
function Fail($msg) { Write-Host "FAIL: $msg" -ForegroundColor Red; exit 1 }

# --- find the SDK (same candidates as the install script) ---
$sdkDir = $null
$checked = @()
if ($SdkPath) { $checked += $SdkPath; if (Test-Path (Join-Path $SdkPath 'package.json')) { $sdkDir = $SdkPath } }
if (-not $sdkDir) {
  foreach ($r in @(
    (Join-Path $env:USERPROFILE 'luna-builder-sdk'),
    (Join-Path $env:USERPROFILE 'Documents\luna-builder-sdk'),
    (Join-Path $env:USERPROFILE 'Downloads\luna-builder-sdk'),
    (Join-Path $env:USERPROFILE 'Desktop\luna-builder-sdk'),
    'C:\luna-builder-sdk', 'D:\luna-builder-sdk',
    (Join-Path $env:LOCALAPPDATA 'luna-builder-sdk')
  )) {
    $checked += $r
    if (Test-Path (Join-Path $r 'package.json')) { $sdkDir = $r; break }
  }
}
if (-not $sdkDir) {
  Write-Host 'FAIL: LUNA Builder SDK not found. Checked:' -ForegroundColor Red
  $checked | ForEach-Object { Write-Host "  - $_" }
  Write-Host 'Set BILLET_LUNA_SDK to the SDK folder (the one with package.json and dist\cli.js).'
  exit 1
}
Write-Host "SDK found: $sdkDir"

Push-Location $AddonDir
try {
  # Point package.json at the detected SDK (file: dep - the SDK is not on npm).
  $pkgPath = Join-Path $AddonDir 'package.json'
  $pkg = Get-Content $pkgPath -Raw | ConvertFrom-Json
  $sdkUri = 'file:' + ($sdkDir -replace '\\', '/')
  $pkg.devDependencies.'@uaudio/luna-builder-sdk' = $sdkUri
  $pkg | ConvertTo-Json -Depth 5 | Set-Content $pkgPath -Encoding UTF8
  Write-Host "package.json now points at $sdkUri"

  if (-not (Get-Command node -ErrorAction SilentlyContinue)) { Fail 'node is not on PATH - install Node.js 22+ first.' }
  $nodeVer = (& node --version) -replace '^v',''
  if ([version]$nodeVer -lt [version]'22.0.0') { Fail "node $nodeVer is too old - the SDK needs Node 22+." }

  Write-Host 'npm install...'
  npm install --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) { Fail "npm install exited $LASTEXITCODE" }

  Write-Host 'npm test (MockEngine - no LUNA needed)...'
  npm test
  if ($LASTEXITCODE -ne 0) { Fail "npm test failed - fix the tests before packing" }

  Write-Host 'ua-builder pack...'
  $cli = Join-Path $sdkDir 'dist\cli.js'
  & node $cli pack
  if ($LASTEXITCODE -ne 0) { Fail "ua-builder pack exited $LASTEXITCODE" }

  $pack = Get-ChildItem -Path $AddonDir -Filter '*.lunaaddon' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($pack) { Write-Host "PASS: packed $($pack.FullName) ($([math]::Round($pack.Length/1KB)) KB)" -ForegroundColor Green }
  else { Write-Host 'Pack finished but no .lunaaddon file was found in the folder - check the output above.' -ForegroundColor Yellow }
  Write-Host 'Next: run Install-Billet-LUNA-Addon.ps1, or double-click the .lunaaddon file.'
} finally { Pop-Location }
