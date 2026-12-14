# Install-Billet-LUNA-Addon.ps1 - Billet Audio Works
# Installs the Billet LUNA Bridge Add On into LUNA on this tower.
#
# The UA LUNA Builder SDK is ALREADY installed on the tower (Claude Code
# installed it, then Fast ran it in the terminal) - this script DETECTS it
# generally and NEVER downloads it again if it is found. If it is not
# found anywhere, it says so plainly and lists everything it checked.
#
# What it does, in order:
#   1. Find ua-builder (the SDK CLI) - env BILLET_LUNA_SDK, then the
#      usual places on this machine (see Find-UaBuilder).
#   2. If found: run `ua-builder install` from the Add On folder, which
#      links/copies it into LUNA's Add Ons folder:
#      %ProgramData%\Universal Audio\LUNA\Add Ons
#      (ua-builder asks once for administrator approval on first install).
#   3. If ua-builder is NOT found but a Billet-LUNA-Bridge.lunaaddon file
#      exists next to this script: copy it into the Add Ons folder and
#      tell Fast to double-click it (LUNA installs .lunaaddon files).
#   4. Print the next steps: open LUNA, Add Ons > Windows > Billet LUNA
#      Bridge, then start the bridge server (Start-Billet-LUNA-Bridge.ps1).
[CmdletBinding()]
param(
  [string]$AddonDir = $PSScriptRoot,   # folder holding manifest.json
  [string]$SdkPath = $env:BILLET_LUNA_SDK
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = 'Stop'
$logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir ("luna-addon-install-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
function Log($msg) { $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg"; Write-Host $line; Add-Content -Path $log -Value $line }
function LogChecked($label, $list) { Log "$label - checked:"; foreach ($p in $list) { Log "  - $p" } }

function Find-UaBuilder {
  $checked = @()
  $found = $null
  # 1. Explicit env var (folder or the ua-builder CLI itself)
  if ($SdkPath) {
    $checked += $SdkPath
    if (Test-Path (Join-Path $SdkPath 'dist\cli.js')) { return @{ Path = Join-Path $SdkPath 'dist\cli.js'; Checked = $checked } }
    if (Test-Path $SdkPath -PathType Leaf) { return @{ Path = $SdkPath; Checked = $checked } }
  }
  # 2. On PATH already
  $onPath = Get-Command ua-builder -ErrorAction SilentlyContinue
  if ($onPath) { return @{ Path = $onPath.Source; Checked = $checked } }
  # 3. Usual places a git clone / npm install lands (general, no hard-coded user)
  $roots = @(
    (Join-Path $env:USERPROFILE 'luna-builder-sdk'),
    (Join-Path $env:USERPROFILE 'Documents\luna-builder-sdk'),
    (Join-Path $env:USERPROFILE 'Downloads\luna-builder-sdk'),
    (Join-Path $env:USERPROFILE 'Desktop\luna-builder-sdk'),
    'C:\luna-builder-sdk', 'D:\luna-builder-sdk',
    (Join-Path $env:LOCALAPPDATA 'luna-builder-sdk'),
    (Join-Path $env:APPDATA 'npm\node_modules\@uaudio\luna-builder-sdk')
  )
  foreach ($r in $roots) {
    $checked += $r
    $cli = Join-Path $r 'dist\cli.js'
    if (Test-Path $cli) { return @{ Path = $cli; Checked = $checked } }
    $cli2 = Join-Path $r 'node_modules\.bin\ua-builder.cmd'
    if (Test-Path $cli2) { return @{ Path = $cli2; Checked = $checked } }
  }
  # 4. node_modules next to the Add On (npm install in the Add On folder)
  $localCli = Join-Path $AddonDir 'node_modules\.bin\ua-builder.cmd'
  $checked += $localCli
  if (Test-Path $localCli) { return @{ Path = $localCli; Checked = $checked } }
  return @{ Path = $null; Checked = $checked }
}

Log "Billet LUNA Bridge Add On - install"
if (-not (Test-Path (Join-Path $AddonDir 'manifest.json'))) {
  Log "FAIL: manifest.json not found in $AddonDir. Run this script from the Billet LUNA Bridge folder (bridges\luna) or pass -AddonDir."
  exit 1
}

$found = Find-UaBuilder
if ($found.Path) {
  Log "Found the LUNA Builder SDK CLI: $($found.Path)"
  Log "Running: ua-builder install (links the Add On into LUNA's Add Ons folder - may ask once for administrator approval)"
  Push-Location $AddonDir
  try {
    if ($found.Path -like '*.cmd') { & $found.Path install 2>&1 | Tee-Object -FilePath $log -Append }
    else { & node $found.Path install 2>&1 | Tee-Object -FilePath $log -Append }
    if ($LASTEXITCODE -ne 0) { Log "FAIL: ua-builder install exited $LASTEXITCODE. See the log: $log"; exit 1 }
  } finally { Pop-Location }
  Log "PASS: Add On installed. Next steps:"
  Log "  1. Open LUNA 3.1.2+ (Fast has 3.1.2.4699 - good)."
  Log "  2. Add Ons > Windows > Billet LUNA Bridge - it should be listed and open."
  Log "  3. Start the bridge server: Start-Billet-LUNA-Bridge.ps1 (in this folder)."
  Log "  4. In the gateway, luna_status should then answer ok:true."
  exit 0
}

LogChecked "LUNA Builder SDK (ua-builder) NOT found" $found.Checked
# Fallback: a packed .lunaaddon file installs by double-click / copy.
$lunaaddon = Get-ChildItem -Path $AddonDir -Filter '*.lunaaddon' -ErrorAction SilentlyContinue | Select-Object -First 1
$addonsFolder = Join-Path $env:ProgramData 'Universal Audio\LUNA\Add Ons'
if ($lunaaddon) {
  Log "Found packed Add On: $($lunaaddon.FullName)"
  Log "LUNA installs .lunaaddon files by double-click. Copying it into LUNA's Add Ons folder as well: $addonsFolder"
  try {
    New-Item -ItemType Directory -Force -Path $addonsFolder | Out-Null
    Copy-Item $lunaaddon.FullName -Destination (Join-Path $addonsFolder $lunaaddon.Name) -Force
    Log "Copied. Double-click the .lunaaddon file if LUNA does not list Billet LUNA Bridge yet, then open Add Ons > Windows > Billet LUNA Bridge."
    exit 0
  } catch {
    Log "Could not copy into $addonsFolder (needs administrator): $_"
    Log "Double-click $($lunaaddon.FullName) instead - LUNA installs it."
    exit 1
  }
}

Log "FAIL: no ua-builder and no .lunaaddon file found."
Log "The SDK was already installed on this tower - tell Muse where it is (the folder with dist\cli.js, or set BILLET_LUNA_SDK to it), or run Build-Billet-LUNA-Addon.ps1, which finds it and packs the .lunaaddon for you."
Log "Log: $log"
exit 1
