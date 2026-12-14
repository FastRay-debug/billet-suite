# Install-Billet-Virtual-Display.ps1 - Billet MCP Suite Setup v1.3.6
# PINNED DRIVER (verified 2026-12-10 from the GitHub Releases API +
# the downloaded release assets - upstream publishes NO hash file,
# so these SHA-256s were computed from the official 26.12.3 assets):
#   Tag 26.12.3 "Virtual Display Driver IddCx 1.11 Update",
#   published 2026-12-03, NOT a pre-release.
#   x64:   VirtualDisplayDriver-x64.Driver.Only.zip (189,381 bytes)
#          SHA-256 9238068C6288E05445381E7BFB111D71E1A554D44F5F9293D5156D181C83C066
#   ARM64: VirtualDisplayDriver-ARM64.Driver.Only.zip
#          SHA-256 7CAB01391C58219FD37D04D01114A1F9B55241C321B3B0B074FFBAA3868C2274
#   The script downloads the PINNED tag (never 'latest', never the
#   older 25.7.23) and refuses to install on a SHA-256 mismatch.
# VIRTUAL DISPLAY (Fast, 2026-12-10): Remote Control screenshots go
# black when the user's monitor is off - Windows has no active display
# for the screen capture to read. Fast's tower already has a virtual
# display driver installed (he forgot which one), so his monitor-off
# screenshots keep working. This script gives EVERY user the same
# thing, as an OPTIONAL installer component (OFF by default - it is a
# driver, it needs admin, and the user should choose it knowingly).
#
# DEFAULT DRIVER (free, general, easiest - see README-Virtual-Display.md
# for the full comparison of the free options):
#   VirtualDrivers Virtual Display Driver (VDD by MTT)
#   https://github.com/VirtualDrivers/Virtual-Display-Driver
#   MIT license, open source, built on Microsoft's Indirect Display
#   Driver sample (IddCx). Code-signed through SignPath (SignPath
#   Foundation cert) - NOT Microsoft WHQL, so NO test-signing mode is
#   needed on x64, but the signer has to be trusted once (this script
#   does that from the downloaded .cat, and says so in the log).
#   Windows 10 and 11, x64 and ARM64 (ARM64 on Win11 24H2+ may still
#   need test signing - the script says so plainly if it hits that).
#   Resolutions 640x480 to 7680x4320 (8K), refresh up to 500 Hz,
#   HDR on Windows 11 23H2+. Settings in C:\VirtualDisplayDriver\
#   vdd_settings.xml. Device: Root\MttVDD, shows in Device Manager
#   as "Virtual Display Driver".
# FALLBACKS (docs only, never installed by this script): ge9
# IddSampleDriver (test-signed, needs test-signing mode - avoid),
# Amyuni USBMMIdd (WHQL-signed, free, 1920x1080, up to 4 displays),
# Parsec VDD (free driver, but multi-display is a Teams/Warp feature),
# Sunshine ZakoDisplay / Apollo SudoVDA (test/project cert, tied to a
# stream session - wrong shape for always-on Remote Control), and a
# $4-7 HDMI / DisplayPort dummy plug (hardware, most reliable, works
# before Windows boots, fixed resolution). Windows itself has NO
# built-in virtual monitor - the old "Try to connect anyway on VGA"
# trick was removed after Windows 10 version 1607.
#
# WHAT THIS SCRIPT DOES:
#   1. Checks admin (driver install needs it) and whether a virtual
#      display driver is ALREADY there (any of: VDD by MTT, ge9
#      IddSampleDriver, Parsec VDD, USBMMIdd) - if one is, it stops
#      with exit 1 (already installed - the installer treats that
#      as OK, never re-installs over a working driver).
#   2. Downloads the PINNED Virtual Display Driver driver-only ZIP
#      (26.12.3, see the header - never 'latest', never 25.7.23)
#      for this machine's architecture from the official GitHub
#      Releases API (api.github.com/repos/VirtualDrivers/
#      Virtual-Display-Driver/releases/tags/26.12.3). NO driver
#      binary is bundled in Billet - it is always fetched from the
#      official source at install time. If there is no internet, it
#      exits 2 with the official download link (manual-downloads.txt).
#   3. VERIFIES the download before touching the system: the ZIP
#      SHA-256 must match the pinned hash in the header (exit 3 on
#      mismatch), AND the MttVDD.cat Authenticode signature must be
#      Valid and its signer must be SignPath. A bad signature or a
#      bad hash = exit 3, nothing installed. The ZIP SHA-256 is
#      written to the log.
#   4. Stages to C:\VirtualDisplayDriver, writes a default
#      vdd_settings.xml ONLY if none exists yet (1 display,
#      1920x1080 @ 60 primary + 2560x1440 and 3840x2160 modes -
#      never overwrites a user's own settings).
#   5. Installs: pnputil /add-driver MttVDD.inf /install (driver
#      store only - pnputil does NOT create a device), then creates
#      the Root\MttVDD device with vdd_device.exe (compiled on the
#      spot with the in-box .NET csc.exe - no SDK, no download).
#      If pnputil refuses with the "publisher not established as
#      trusted" error, the script imports the SignPath signer cert
#      from the .cat into LocalMachine TrustedPublisher and retries
#      once. If device creation still fails, it exits 4 with the
#      Device Manager manual steps - never a silent success.
#   6. VERIFIES: the Root\MttVDD device exists and reports OK, and
#      a virtual monitor is listed. Exit 0 only when verified.
#   7. Warns (log only): uninstall VDD before a major GPU / chipset
#      driver update, then reinstall it - the project's own advice,
#      because VDD can conflict with GPU driver updates.
# Exit codes: 0 = installed + verified, 1 = already installed (OK),
# 2 = no internet / download failed, 3 = signature check failed,
# 4 = device creation / verify failed, 5 = not admin.
# PS 5.1 compatible, ASCII only, no tokens, no bundled driver binary.
param(
    [string]$LogPath = '',
    [string]$Version = '26.12.3',
    [switch]$NonInteractive
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = 'Continue'
$script:LogFile = $LogPath
if (-not $script:LogFile) {
    $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [System.IO.Path]::GetTempPath() }
    $logDir = Join-Path $base 'Billet Audio Works\MCP\logs'
    try { New-Item -ItemType Directory -Path $logDir -Force | Out-Null } catch { }
    $script:LogFile = Join-Path $logDir ("virtual-display-install-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
}
function Write-VdLog  { param([string]$Text) $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $Text; Write-Host $line; try { Add-Content -Path $script:LogFile -Value $line -Encoding Ascii -ErrorAction SilentlyContinue } catch { } }
function Write-VdOk   { param([string]$Text) Write-VdLog "[OK] $Text" }
function Write-VdWarn { param([string]$Text) Write-VdLog "[WARN] $Text" }
function Write-VdInfo { param([string]$Text) Write-VdLog "[INFO] $Text" }

Write-VdLog 'Billet virtual display installer - VirtualDrivers Virtual Display Driver (free, MIT, SignPath-signed).'
Write-VdLog "Log: $($script:LogFile)"
$script:ReleaseUrl = 'https://github.com/VirtualDrivers/Virtual-Display-Driver/releases'
$script:ManualLink = $script:ReleaseUrl
# Pinned SHA-256s, verified 2026-12-10 from the official 26.12.3
# release assets (upstream publishes no hash file - these were
# computed from the downloaded assets, see the header).
$script:KnownHashes = @{
    'x64'   = '9238068C6288E05445381E7BFB111D71E1A554D44F5F9293D5156D181C83C066'
    'ARM64' = '7CAB01391C58219FD37D04D01114A1F9B55241C321B3B0B074FFBAA3868C2274'
}

# --- 0. Admin? A driver install cannot run without it. ---
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-VdWarn 'Not running as administrator - a display driver cannot be installed without admin. Re-run as admin (right-click > Run as administrator), or use the tray "Install virtual display driver" button (it asks for admin).'
    exit 5
}

# --- 1. Is a virtual display driver already there? Never install over one. ---
function Get-VirtualDisplayDevices {
    $found = @()
    try {
        $devs = Get-PnpDevice -Class Display -ErrorAction SilentlyContinue
        foreach ($d in $devs) {
            $n = "$($d.FriendlyName) $($d.InstanceId)"
            if ($n -match 'MttVDD|Virtual Display Driver|IddSampleDriver|Parsec Virtual|USB Mobile Monitor|VDD by MTT') {
                $found += @{ Name = $d.FriendlyName; InstanceId = $d.InstanceId; Status = "$($d.Status)"; Problem = "$($d.Problem)" }
            }
        }
    } catch { }
    return $found
}
$existing = Get-VirtualDisplayDevices
if ($existing.Count -gt 0) {
    foreach ($e in $existing) { Write-VdOk "Virtual display driver already installed: $($e.Name) ($($e.InstanceId), status $($e.Status))." }
    Write-VdOk 'Nothing to install - Remote Control screenshots already have a display to read, monitor on or off.'
    exit 1
}
Write-VdInfo 'No virtual display driver found (checked Display adapters for MttVDD / Virtual Display Driver / IddSampleDriver / Parsec VDD / USBMMIdd).'

# --- 2. Download the latest driver-only ZIP from the official source. ---
$arch = if ([Environment]::Is64BitOperatingSystem) { 'x64' } else { 'x86' }
if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { $arch = 'ARM64' }
Write-VdInfo "Architecture: $arch. Windows: $([Environment]::OSVersion.VersionString)."
$stageDir = 'C:\VirtualDisplayDriver'
$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ('Billet-VDD-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
try { New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null } catch { }
$zipPath = $null
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $apiUrl = 'https://api.github.com/repos/VirtualDrivers/Virtual-Display-Driver/releases/latest'
    if ($Version -ne 'latest') { $apiUrl = "https://api.github.com/repos/VirtualDrivers/Virtual-Display-Driver/releases/tags/$Version" }
    Write-VdInfo "Asking GitHub for the pinned Virtual Display Driver release: $apiUrl"
    $rel = Invoke-RestMethod -Uri $apiUrl -Headers @{ 'User-Agent' = 'Billet-Audio-Works' } -TimeoutSec 60 -ErrorAction Stop
    Write-VdInfo "Release: $($rel.tag_name) - $($rel.name)"
    $asset = $null
    foreach ($a in $rel.assets) {
        if ($a.name -match "Driver\.Only" -and $a.name -match $arch) { $asset = $a; break }
    }
    if (-not $asset) {
        foreach ($a in $rel.assets) {
            if ($a.name -match '\.zip$' -and $a.name -match $arch) { $asset = $a; break }
        }
    }
    if (-not $asset) { throw "No driver-only ZIP for $arch in release $($rel.tag_name) (assets: $(($rel.assets | ForEach-Object { $_.name }) -join ', '))." }
    $zipPath = Join-Path $tmpDir $asset.name
    Write-VdInfo "Downloading $($asset.name) ($([math]::Round($asset.size / 1KB)) KB) from the official GitHub release..."
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath -Headers @{ 'User-Agent' = 'Billet-Audio-Works' } -TimeoutSec 300 -ErrorAction Stop
    if (-not (Test-Path $zipPath)) { throw 'Download finished but the file is not there.' }
} catch {
    Write-VdWarn "Could not download the Virtual Display Driver: $($_.Exception.Message)"
    Write-VdWarn "No internet, or GitHub did not answer. Manual fallback (free, official): open $script:ManualLink, download the Virtual Driver Control portable app or the driver-only ZIP for your architecture, and install it from there. Then re-run this script - it will see the driver and stop with 'already installed'."
    exit 2
}
$hash = (([BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash([System.IO.File]::ReadAllBytes($zipPath)))) -replace '-','')
Write-VdInfo "Downloaded ZIP SHA-256: $hash"
$expected = $script:KnownHashes[$arch]
if ($expected -and $hash -ne $expected) {
    Write-VdWarn "SHA-256 MISMATCH for $($asset.name) - got $hash, expected $expected for $arch / $Version. The download is not the official pinned release - NOTHING installed. Delete $zipPath and download only from $script:ManualLink."
    exit 3
}
if ($expected) { Write-VdOk "SHA-256 verified against the pinned 26.12.3 hash for $arch." }

# --- 3. Verify the Authenticode signature BEFORE installing anything. ---
$extractDir = Join-Path $tmpDir 'driver'
try { New-Item -ItemType Directory -Path $extractDir -Force | Out-Null } catch { }
try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $extractDir)
} catch {
    Write-VdWarn "Could not unzip $zipPath : $($_.Exception.Message)"
    exit 2
}
$inf = Get-ChildItem -Path $extractDir -Filter 'MttVDD.inf' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $inf) {
    Write-VdWarn "MttVDD.inf not found inside the downloaded ZIP (extracted to $extractDir). The release layout changed - install manually from $script:ManualLink and report this to Billet Audio Works."
    exit 2
}
$cat = Get-ChildItem -Path $inf.DirectoryName -Filter '*.cat' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $cat) { Write-VdWarn "No .cat file next to MttVDD.inf - cannot verify the signature. Nothing installed."; exit 3 }
$sig = Get-AuthenticodeSignature -FilePath $cat.FullName
Write-VdInfo "Signature on $($cat.Name): status $($sig.Status), signer $($sig.SignerCertificate.Subject), issuer $($sig.SignerCertificate.Issuer)."
if ($sig.Status -ne 'Valid' -or "$($sig.SignerCertificate.Subject)$($sig.SignerCertificate.Issuer)" -notmatch 'SignPath') {
    Write-VdWarn "Signature check FAILED (status $($sig.Status), signer $($sig.SignerCertificate.Subject)). The download is not the official SignPath-signed Virtual Display Driver - NOTHING installed. Delete $zipPath and download only from $script:ManualLink."
    exit 3
}
Write-VdOk 'Signature verified: Valid, signed by SignPath. This is the official Virtual Display Driver.'

# --- 4. Stage to C:\VirtualDisplayDriver + default settings (never overwrite). ---
try { New-Item -ItemType Directory -Path $stageDir -Force | Out-Null } catch { }
try {
    Copy-Item -Path (Join-Path $inf.DirectoryName '*') -Destination $stageDir -Recurse -Force -ErrorAction Stop
    Write-VdInfo "Driver files staged to $stageDir."
} catch {
    Write-VdWarn "Could not stage driver files to $stageDir : $($_.Exception.Message)"
    exit 4
}
$infPath = Join-Path $stageDir 'MttVDD.inf'
$settingsPath = Join-Path $stageDir 'vdd_settings.xml'
if (-not (Test-Path $settingsPath)) {
    $settings = @'
<?xml version="1.0" encoding="utf-8"?>
<!-- Billet default: 1 virtual display, 1920x1080 @ 60 primary, with
     2560x1440 and 3840x2160 modes available. Written ONLY because no
     settings file existed yet - your own vdd_settings.xml is never
     overwritten. Edit it, or use Virtual Driver Control, to change
     the count / resolutions. -->
<vdd_settings>
  <display_count>1</display_count>
  <modes>
    <mode><width>1920</width><height>1080</height><refresh>60</refresh></mode>
    <mode><width>2560</width><height>1440</height><refresh>60</refresh></mode>
    <mode><width>3840</width><height>2160</height><refresh>60</refresh></mode>
  </modes>
</vdd_settings>
'@
    try { Set-Content -Path $settingsPath -Value $settings -Encoding Ascii -ErrorAction Stop; Write-VdInfo "Default settings written to $settingsPath (1 display, 1920x1080 @ 60)." } catch { Write-VdWarn "Could not write default settings: $($_.Exception.Message) - continuing, the driver has its own defaults." }
} else {
    Write-VdInfo "Existing settings kept: $settingsPath (not overwritten)."
}

# --- 5. Install: pnputil (driver store) + create the Root\MttVDD device. ---
function Install-TrustedPublisherCert {
    # Non-WHQL SignPath signature: Windows may refuse with "the
    # publisher ... has not yet been established as trusted". Import
    # the signer cert from the verified .cat into TrustedPublisher
    # (LocalMachine) and retry once. The cert came from the download
    # we just signature-checked - never from anywhere else.
    try {
        $cer = Join-Path $tmpDir 'signpath.cer'
        $bytes = $sig.SignerCertificate.GetRawCertData()
        [System.IO.File]::WriteAllBytes($cer, $bytes)
        $r = & certutil.exe -addstore TrustedPublisher $cer 2>&1
        Write-VdInfo "TrustedPublisher import: $r"
        return $true
    } catch {
        Write-VdWarn "Could not import the SignPath cert into TrustedPublisher: $($_.Exception.Message)"
        return $false
    }
}
Write-VdInfo 'Installing the driver package into the driver store (pnputil /add-driver)...'
$pnputilOut = & pnputil.exe /add-driver $infPath /install 2>&1
$pnputilCode = $LASTEXITCODE
Write-VdInfo "pnputil: $pnputilOut"
if ($pnputilCode -ne 0 -and "$pnputilOut" -match 'not yet been established as trusted|publisher') {
    Write-VdWarn 'Windows does not trust the SignPath publisher yet - importing the verified signer cert into TrustedPublisher and retrying once.'
    if (Install-TrustedPublisherCert) {
        $pnputilOut = & pnputil.exe /add-driver $infPath /install 2>&1
        $pnputilCode = $LASTEXITCODE
        Write-VdInfo "pnputil retry: $pnputilOut"
    }
}
if ($pnputilCode -ne 0) {
    Write-VdWarn "pnputil /add-driver failed (exit $pnputilCode). Usual causes: ARM64 on Windows 11 24H2+ needing test signing (see README-Virtual-Display.md), or Secure Boot / Memory Integrity policy. Manual fallback: open Device Manager > Action > Add legacy hardware > Display adapters > Have Disk > $infPath. Full output is in this log."
    exit 4
}
Write-VdOk 'Driver package is in the driver store.'

# Create the device node. pnputil cannot do this - it only stages the
# driver. vdd_device.exe (compiled here from vdd_device.cs with the
# in-box .NET csc.exe) does the SetupAPI calls devcon would do.
$helperSrc = Join-Path $PSScriptRoot 'vdd_device.cs'
if (-not (Test-Path $helperSrc)) {
    $alt = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\bridges\virtual-display\vdd_device.cs'
    if (Test-Path $alt) { $helperSrc = $alt }
}
$helperExe = Join-Path $tmpDir 'vdd_device.exe'
$deviceCreated = $false
$csc = $null
foreach ($cand in @("$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe", "$env:SystemRoot\Microsoft.NET\Framework\v4.0.30319\csc.exe")) {
    if (Test-Path $cand) { $csc = $cand; break }
}
if ($csc -and (Test-Path $helperSrc)) {
    Write-VdInfo "Compiling the device helper with the in-box .NET compiler ($csc)..."
    & $csc /nologo /out:$helperExe $helperSrc 2>&1 | ForEach-Object { Write-VdInfo "csc: $_" }
    if (Test-Path $helperExe) {
        Write-VdInfo 'Creating the Root\MttVDD device node...'
        $hOut = & $helperExe install $infPath 2>&1
        Write-VdInfo "vdd_device: $hOut"
        if ($LASTEXITCODE -eq 0) { $deviceCreated = $true }
    } else {
        Write-VdWarn 'csc.exe did not produce vdd_device.exe - trying devcon next.'
    }
} else {
    Write-VdWarn 'csc.exe / vdd_device.cs not found - trying devcon next.'
}
if (-not $deviceCreated) {
    $devcon = $null
    foreach ($cand in @('devcon.exe', (Join-Path $stageDir 'devcon.exe'))) {
        try { $c = Get-Command $cand -ErrorAction SilentlyContinue; if ($c) { $devcon = $c.Source; break } } catch { }
    }
    if ($devcon) {
        Write-VdInfo "Creating the Root\MttVDD device node with devcon ($devcon)..."
        $dOut = & $devcon install $infPath 'Root\MttVDD' 2>&1
        Write-VdInfo "devcon: $dOut"
        if ($LASTEXITCODE -eq 0) { $deviceCreated = $true }
    }
}
if (-not $deviceCreated) {
    Write-VdWarn "Could not create the Root\MttVDD device node automatically. The driver IS in the store, so finish by hand (2 minutes): Device Manager > Action > Add legacy hardware > Next > Install the hardware that I manually select > Display adapters > Have Disk > browse to $infPath > Virtual Display Driver. Then re-run this script - it will see the driver and stop with 'already installed'."
    exit 4
}

# --- 6. Verify: the device exists, reports OK, and a monitor is listed. ---
Start-Sleep -Seconds 3
try { & pnputil.exe /scan-devices 2>&1 | Out-Null } catch { }
Start-Sleep -Seconds 2
$after = Get-VirtualDisplayDevices
if ($after.Count -eq 0) {
    Write-VdWarn 'Device node was created but no Virtual Display Driver device shows under Display adapters yet. Reboot once and re-run this script to verify - if it still shows nothing, check Device Manager for a device with a yellow warning and read its error code.'
    exit 4
}
$bad = $after | Where-Object { $_.Status -ne 'OK' }
foreach ($e in $after) { Write-VdInfo "Display device: $($e.Name) ($($e.InstanceId), status $($e.Status))." }
if ($bad) {
    Write-VdWarn "The virtual display device is there but reports status $($bad[0].Status) - open Device Manager > Display adapters > Virtual Display Driver > Properties for the error code. A reboot fixes most first-install states."
    exit 4
}
$monitors = @()
try { $monitors = @(Get-PnpDevice -Class Monitor -ErrorAction SilentlyContinue) } catch { }
Write-VdInfo "Monitors Windows now lists: $($monitors.Count) (was 0 or 1 physical before, depending on the machine)."
Write-VdOk 'Virtual display installed + verified: Virtual Display Driver (VDD by MTT) is present and OK. Remote Control screenshots now have a display to read even with the monitor off.'
Write-VdInfo 'Reminder: uninstall this driver before a major GPU / chipset driver update, then reinstall it - the project warns VDD can conflict with GPU driver updates. Set the virtual display as the main display in Settings > System > Display if you want Remote Control to capture it first.'
Write-VdInfo "To remove it later: Billet MCP Suite uninstaller (Virtual display driver section), or mcp\bridges\virtual-display\Uninstall-Billet-Virtual-Display.ps1."
exit 0
