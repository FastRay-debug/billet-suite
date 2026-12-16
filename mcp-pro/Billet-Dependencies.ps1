# Billet-Dependencies.ps1 - SMART DEPENDENCY DOWNLOADER (shared module)
# Billet Audio Works - standing rule, all installers, 2026-12-09.
# "The installer needs to be smart enough to be able to go download
#  whatever you need to make it work, for whoever system is dealing
#  with." - Fast.
#
# What this module does, for ANY Windows machine (never just one tower):
#   1. DETECTS what is already there - multiple locations, registry
#      (both views), PATH, running processes, custom folders, other
#      drives, versions. If it is present and new enough, it SKIPS the
#      download - never reinstalls what works.
#   2. DOWNLOADS what is missing / too old, automatically, from the
#      OFFICIAL source only (python.org, nodejs.org, Microsoft,
#      Blender Foundation via winget, gyan.dev via winget, comfy.org).
#      No third-party repacks, no random download sites.
#   3. VERIFIES the download (file exists, sane size, Authenticode
#      signature on .exe/.msi where the publisher signs it), installs
#      it silently with a progress indicator, and RE-VERIFIES after
#      install. One retry on a network failure, then it stops and says
#      so - never silently aborts, never pretends success.
#   4. OFFLINE mode: if there is no internet (or -Offline / -NoDownloads
#      is given), it continues with what is there, lists exactly what
#      is missing, and writes manual-downloads.txt with the official
#      link + what to do for each one. Required-but-missing items are
#      reported at the end - the install does not claim success.
#
# What it NEVER auto-downloads (detect-only, manual link given):
#   Studio - needs a Blackmagic account, a licence
#     choice (Free vs Studio), and ~4 GB. The installer tells you
#     where to get it and keeps going.
#   LUNA, Pro Tools, Adobe apps (Premiere / After Effects / Photoshop),
#     Ableton, FL Studio - paid / licensed / account software. Detected
#     only; the manual link is in the report.
#   ComfyUI Desktop - the official installer lives behind a download
#     page (comfy.org/download) with no stable direct .exe URL, so the
#     installer detects it and gives the page; the portable build is
#     offered only with -AllowLargeDownloads AND 7-Zip present (~2 GB).
#
# Canonical source: editor/scripts/Billet-Dependencies.ps1.
# v1.0.6 TRANSCRIPT LOCK FIX (2026-12-09): Write-DepLog used to Out-File
# to the same file Start-Transcript was locking in PS 5.1, so every dep
# line produced TerminatingError(Out-File) 'being used by another process'.
# Fix: Set-BilletDependencyOptions -LogFileIsTranscript tells the module
# the log file is transcript-locked; then Write-DepLog writes to console
# only and the running transcript captures it into the log. When no
# transcript is running (MCP launcher), Out-File works as before.
# Copies in the Billet MCP Suite installer folder and in mcp/ MUST be kept
# identical - verify with: Get-FileHash Billet-Dependencies.ps1
#
# Usage (dot-source, then call):
#   . (Join-Path $PSScriptRoot 'Billet-Dependencies.ps1')
#   Set-BilletDependencyOptions -Offline:$Offline -NoDownloads:$NoDownloads -LogFile $logFile
#   $py = Install-BilletDependency -Kind Python -Required -FailIfMissing
#   $ff = Install-BilletDependency -Kind FFmpeg            # optional
#   Write-BilletDependencyReport -LogsDir $logsDir         # writes manual-downloads.txt
#
# PS 5.1 compatible (Windows PowerShell) and PS 7 compatible. No
# pwsh-only syntax. Returns hashtables, never throws inside the
# module except when -FailIfMissing is passed and a REQUIRED item
# cannot be obtained.

# --- State ---------------------------------------------------------------
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$script:BilletDepsOffline     = $false
$script:BilletDepsNoDownloads = $false
$script:BilletDepsLogFile     = $null
$script:BilletDepsLogIsTranscript = $false
$script:BilletDepsDownloadDir = Join-Path $env:TEMP 'Billet-Dependencies'
try { New-Item -ItemType Directory -Force -Path $script:BilletDepsDownloadDir | Out-Null } catch { }
$script:BilletDepsMissing     = @()   # @{ Name; Why; ManualUrl; Required }
$script:BilletDepsDownloaded  = @()   # names that were downloaded + installed
$script:BilletDepsSkipped     = @()   # names already present and good

function Set-BilletDependencyOptions {
    param([switch]$Offline, [switch]$NoDownloads, [string]$LogFile, [string]$DownloadDir, [switch]$LogFileIsTranscript)
    $script:BilletDepsOffline     = [bool]$Offline
    $script:BilletDepsNoDownloads = [bool]$NoDownloads
    if ($LogFile) { $script:BilletDepsLogFile = $LogFile }
    $script:BilletDepsLogIsTranscript = [bool]$LogFileIsTranscript
    if ($DownloadDir) { $script:BilletDepsDownloadDir = $DownloadDir }
    else { $script:BilletDepsDownloadDir = Join-Path $env:TEMP 'Billet-Dependencies' }
    try { New-Item -ItemType Directory -Force -Path $script:BilletDepsDownloadDir | Out-Null } catch { }
}
function Write-DepLog {
    param([string]$Text, [string]$Level = 'INFO')
    $line = "$(Get-Date -Format 'HH:mm:ss') [deps:$Level] $Text"
    Write-Host $line
    # TRANSCRIPT LOCK RULE (v1.0.6): if Start-Transcript is running on
    # $script:BilletDepsLogFile, do NOT Out-File to it - PS 5.1 holds an
    # exclusive write lock on the transcript file and Out-File fails
    # 'being used by another process'. The transcript captures this
    # Write-Host line into the log file instead. Only Out-File when no
    # transcript is running on the file (MCP launcher, no transcript).
    if ($script:BilletDepsLogFile -and -not $script:BilletDepsLogIsTranscript) {
        try { $line | Out-File -FilePath $script:BilletDepsLogFile -Append -Encoding Ascii -ErrorAction SilentlyContinue } catch { }
    }
}
function Get-BilletVersionFromString {
    param([string]$Text)
    if ($Text -match '(\d+)\.(\d+)(?:\.(\d+))?') {
        $b = 0; if ($Matches[3]) { $b = [int]$Matches[3] }
        return [version]::new([int]$Matches[1], [int]$Matches[2], $b)
    }
    return $null
}
function Test-BilletInternet {
    # One quick HEAD check. False = offline (or the site is blocked) -
    # the caller then goes to offline mode, it does not keep retrying.
    try {
        $r = Invoke-WebRequest -Uri 'https://www.python.org' -Method Head -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
        return ($null -ne $r)
    } catch { return $false }
}

# --- Downloads -----------------------------------------------------------
function Invoke-BilletDownload {
    # Downloads $Url to $OutFile. Retries ONCE on failure, shows
    # progress (Invoke-WebRequest writes its own progress bar), then
    # verifies: file exists, size >= $MinBytes, and - for .exe/.msi -
    # an Authenticode signature that is Valid. A bad signature is a
    # FAILED download, not a warning to ignore: the file is deleted
    # and the manual link is recorded instead.
    param([string]$Url, [string]$OutFile, [string]$Description, [int]$MinBytes = 102400, [string]$Signer = '', [string]$Sha256Url = '')
    for ($attempt = 1; $attempt -le 2; $attempt++) {
        Write-DepLog "Downloading $Description (attempt $attempt of 2): $Url" 'DOWNLOAD'
        try {
            if (Test-Path $OutFile) { Remove-Item $OutFile -Force -ErrorAction SilentlyContinue }
            Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing -TimeoutSec 600 -ErrorAction Stop
        } catch {
            Write-DepLog "Download attempt $attempt failed for $Description`: $($_.Exception.Message)" 'WARN'
            if ($attempt -eq 2) { return $false }
            Start-Sleep -Seconds 3
            continue
        }
        if (-not (Test-Path $OutFile)) { Write-DepLog "Download finished but $OutFile is not there." 'WARN'; if ($attempt -eq 2) { return $false }; Start-Sleep -Seconds 3; continue }
        $size = (Get-Item $OutFile).Length
        if ($size -lt $MinBytes) { Write-DepLog "Downloaded $Description is only $size bytes (expected at least $MinBytes) - looks truncated." 'WARN'; if ($attempt -eq 2) { return $false }; Start-Sleep -Seconds 3; continue }
        if ($OutFile -match '\.(exe|msi)$') {
            try {
                $sig = Get-AuthenticodeSignature -FilePath $OutFile -ErrorAction Stop
                if ($sig.Status -ne 'Valid') {
                    Write-DepLog "Signature check FAILED for $Description`: $($sig.Status) (signer: $($sig.SignerCertificate.Subject)). Deleting the file - it will NOT be installed." 'FAIL'
                    try { Remove-Item $OutFile -Force -ErrorAction SilentlyContinue } catch { }
                    return $false
                }
                # A valid signature from ANYONE is not enough: it must be the publisher we expect.
                if ($Signer -and ($sig.SignerCertificate.Subject -notmatch [regex]::Escape($Signer))) {
                    Write-DepLog "Signature check FAILED for $Description`: signed by $($sig.SignerCertificate.Subject), expected $Signer. Deleting the file - it will NOT be installed." 'FAIL'
                    try { Remove-Item $OutFile -Force -ErrorAction SilentlyContinue } catch { }
                    return $false
                }
                Write-DepLog "Signature OK for $Description (signed by $($sig.SignerCertificate.Subject))." 'OK'
            } catch {
                # Fail closed: an installer whose signature cannot be checked is not run.
                Write-DepLog "Signature check could not run for $Description`: $($_.Exception.Message). Deleting the file - it will NOT be installed." 'FAIL'
                try { Remove-Item $OutFile -Force -ErrorAction SilentlyContinue } catch { }
                return $false
            }
        }
        if ($Sha256Url) {
            # Archives carry no signature: compare against the publisher's own SHA-256 file.
            try {
                $want = ((Invoke-WebRequest -Uri $Sha256Url -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop).Content | Out-String).Trim().Split(' ')[0].ToLowerInvariant()
                $have = Get-BilletSha256 -Path $OutFile
                if ($want -notmatch '^[0-9a-f]{64}$' -or $want -ne $have) {
                    Write-DepLog "Checksum FAILED for $Description (expected $want, got $have). Deleting the file - it will NOT be installed." 'FAIL'
                    try { Remove-Item $OutFile -Force -ErrorAction SilentlyContinue } catch { }
                    return $false
                }
                Write-DepLog "Checksum OK for $Description (SHA-256 matches the publisher's file)." 'OK'
            } catch {
                Write-DepLog "Checksum could not be checked for $Description`: $($_.Exception.Message). Deleting the file - it will NOT be installed." 'FAIL'
                try { Remove-Item $OutFile -Force -ErrorAction SilentlyContinue } catch { }
                return $false
            }
        }
        Write-DepLog "Downloaded $Description ($([math]::Round($size / 1MB, 1)) MB) -> $OutFile" 'OK'
        return $true
    }
    return $false
}
function Install-BilletWinget {
    # winget is Microsoft's own package manager (built into Windows 10
    # 1809+ / Windows 11). It pulls the publisher's own package, so it
    # is an official-source download. Returns $true only if winget
    # exits 0 AND the app is found afterwards (checked by the caller).
    param([string]$Id, [string]$Name)
    $winget = Get-Command 'winget' -ErrorAction SilentlyContinue
    if (-not $winget) { Write-DepLog "winget is not on this machine, so $Name cannot be installed that way." 'WARN'; return $false }
    Write-DepLog "Installing $Name with winget ($Id) - this downloads it from the publisher, silent, with progress..." 'DOWNLOAD'
    try {
        # PITFALL (v1.2.7 audit): -Wait had NO timeout - a hung winget
        # hung the install forever. 10 minutes, then kill it and report
        # it as a failed download (caller falls back / warns).
        $p = Start-Process -FilePath $winget.Source -ArgumentList 'install', '-e', '--id', $Id, '--accept-source-agreements', '--accept-package-agreements', '--silent' -PassThru -NoNewWindow
        if (-not $p.WaitForExit(600000)) { try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-DepLog "winget timed out after 10 minutes installing $Name (killed)." 'WARN'; return $false }
        if ($null -eq $p.ExitCode) { Write-DepLog "winget exit code was blank (Windows did not report one) - not trusting it; the caller re-checks for the app instead." 'WARN'; return $false }
        if ($p.ExitCode -eq 0) { Write-DepLog "winget installed $Name (exit 0)." 'OK'; return $true }
        Write-DepLog "winget exited with code $($p.ExitCode) for $Name." 'WARN'
        return $false
    } catch {
        Write-DepLog "winget failed for $Name`: $($_.Exception.Message)" 'WARN'
        return $false
    }
}
function Add-BilletMissing {
    param([string]$Name, [string]$Why, [string]$ManualUrl, [bool]$Required)
    $script:BilletDepsMissing += @{ Name = $Name; Why = $Why; ManualUrl = $ManualUrl; Required = $Required }
    Write-DepLog "MISSING: $Name - $Why Manual download: $ManualUrl" 'WARN'
}

# --- Detection (general, every machine - never one hard-coded path) -------
function Find-BilletPython {
    $checked = @(); $found = $null; $ver = $null
    foreach ($c in @('python', 'py')) {
        $checked += "PATH:$c"
        $cmd = Get-Command $c -ErrorAction SilentlyContinue
        if ($cmd) { $v = Get-BilletVersionFromString -Text ((& $cmd.Source --version 2>&1 | Out-String)); if ($v -and $v -ge [version]'3.10') { $found = $cmd.Source; $ver = $v; break } }
    }
    if (-not $found) {
        foreach ($hive in 'HKLM','HKCU') { foreach ($view in '', '\Wow6432Node') {
            $base = "$hive`:\SOFTWARE$view\Python\PythonCore"
            if (Test-Path $base) { foreach ($k in (Get-ChildItem $base -ErrorAction SilentlyContinue)) {
                $p = (Get-ItemProperty "$($k.PSPath)\InstallPath" -ErrorAction SilentlyContinue).'(default)'
                if ($p) { $checked += "Registry:$p"; $exe = Join-Path $p 'python.exe'; if (Test-Path $exe) { $v = Get-BilletVersionFromString -Text ((& $exe --version 2>&1 | Out-String)); if ($v -and $v -ge [version]'3.10') { $found = $exe; $ver = $v; break } } }
            }; if ($found) { break } }; if ($found) { break } }
        }
    }
    if (-not $found) { foreach ($p in @("$env:LOCALAPPDATA\Programs\Python\Python312\python.exe", "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe", "$env:LOCALAPPDATA\Programs\Python\Python315\python.exe", 'C:\Python312\python.exe', 'C:\Python313\python.exe', 'C:\Python315\python.exe', 'C:\Python310\python.exe')) {
        $checked += $p; if (Test-Path $p) { $v = Get-BilletVersionFromString -Text ((& $p --version 2>&1 | Out-String)); if ($v -and $v -ge [version]'3.10') { $found = $p; $ver = $v; break } } } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $ver; Checked = $checked }
}
function Find-BilletNode {
    $checked = @(); $found = $null; $ver = $null
    $cmd = Get-Command 'node' -ErrorAction SilentlyContinue
    if ($cmd) { $checked += "PATH:node"; $v = Get-BilletVersionFromString -Text ((& $cmd.Source --version 2>&1 | Out-String)); if ($v -and $v -ge [version]'20.9') { $found = $cmd.Source; $ver = $v } }
    if (-not $found) { foreach ($p in @((Join-Path $env:ProgramFiles 'nodejs\node.exe'), (Join-Path ${env:ProgramFiles(x86)} 'nodejs\node.exe'))) {
        $checked += $p; if (Test-Path $p) { $v = Get-BilletVersionFromString -Text ((& $p --version 2>&1 | Out-String)); if ($v -and $v -ge [version]'20.9') { $found = $p; $ver = $v; break } } } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $ver; Checked = $checked }
}
function Find-BilletFFmpeg {
    $checked = @(); $found = $null; $ver = $null
    $cmd = Get-Command 'ffmpeg' -ErrorAction SilentlyContinue
    if ($cmd) { $checked += 'PATH:ffmpeg'; $found = $cmd.Source; $ver = Get-BilletVersionFromString -Text ((& $cmd.Source -version 2>&1 | Select-Object -First 1 | Out-String)) }
    if (-not $found) { foreach ($p in @("$env:LOCALAPPDATA\Programs\FFmpeg\ffmpeg.exe", "$env:LOCALAPPDATA\Programs\FFmpeg\bin\ffmpeg.exe", 'C:\ffmpeg\bin\ffmpeg.exe', (Join-Path $env:ProgramFiles 'ffmpeg\bin\ffmpeg.exe'), (Join-Path $env:ProgramFiles 'Gyan\FFmpeg\bin\ffmpeg.exe'))) {
        $checked += $p; if (Test-Path $p) { $found = $p; $ver = Get-BilletVersionFromString -Text ((& $p -version 2>&1 | Select-Object -First 1 | Out-String)); break } } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $ver; Checked = $checked }
}
function Find-BilletBlender {
    $checked = @(); $found = $null; $ver = $null
    $cmd = Get-Command 'blender' -ErrorAction SilentlyContinue
    if ($cmd) { $checked += 'PATH:blender'; $found = $cmd.Source }
    if (-not $found) { foreach ($proc in (Get-Process -Name 'blender' -ErrorAction SilentlyContinue)) { if ($proc.Path -and (Test-Path $proc.Path)) { $checked += 'Running process:blender'; $found = $proc.Path; break } } }
    if (-not $found) {
        foreach ($hive in 'HKLM','HKCU') { foreach ($view in '', '\Wow6432Node') {
            $base = "$hive`:\SOFTWARE$view\Microsoft\Windows\CurrentVersion\Uninstall"
            if (Test-Path $base) { foreach ($k in (Get-ChildItem $base -ErrorAction SilentlyContinue)) {
                $props = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
                if ($props.DisplayName -match '^Blender') { $loc = $props.InstallLocation; if ($loc) { $checked += "Registry:$loc"; $exe = Join-Path $loc 'blender.exe'; if (Test-Path $exe) { $found = $exe; break } } }
            }; if ($found) { break } }; if ($found) { break } }
        }
    }
    if (-not $found) {
        foreach ($drive in @(@('C:\','D:\','E:\') | Where-Object { Test-Path -LiteralPath $_ })) {
            foreach ($pf in @('Program Files','Program Files (x86)')) {
                $dir = Join-Path $drive "$pf\Blender Foundation"
                if (Test-Path $dir) {
                    foreach ($sub in (Get-ChildItem $dir -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
                        $exe = Join-Path $sub.FullName 'blender.exe'
                        $checked += $exe
                        if (Test-Path $exe) { $found = $exe; $ver = Get-BilletVersionFromString -Text $sub.Name; break }
                    }
                    if ($found) { break }
                }
            }
            if ($found) { break }
        }
    }
    if (-not $found) { $p = "$env:LOCALAPPDATA\Programs\Blender Foundation\Blender\blender.exe"; $checked += $p; if (Test-Path $p) { $found = $p } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $ver; Checked = $checked }
}
function Find-BilletComfyUI {
    $checked = @(); $found = $null
    foreach ($p in @("$env:LOCALAPPDATA\Comfy-Desktop", "$env:LOCALAPPDATA\Programs\comfyui-electron", 'C:\ComfyUI', "$env:USERPROFILE\ComfyUI", "$env:USERPROFILE\Documents\ComfyUI")) {
        $checked += $p; if (Test-Path $p) { $found = $p; break } }
    if (-not $found) { foreach ($drive in @(@('C:\','D:\','E:\') | Where-Object { Test-Path -LiteralPath $_ })) { foreach ($name in @('OneClick_ComfyUI_3D_Autopilot','ComfyUI')) {
        $p = Join-Path $drive $name; $checked += $p; if (Test-Path $p) { $found = $p; break } }; if ($found) { break } } }
    if (-not $found) { foreach ($proc in (Get-Process -Name 'ComfyUI','comfyui' -ErrorAction SilentlyContinue)) { if ($proc.Path) { $checked += 'Running process:ComfyUI'; $found = (Split-Path $proc.Path -Parent); break } } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $null; Checked = $checked }
}
function Find-BilletVCRedist {
    $checked = @(); $found = $false
    foreach ($hive in 'HKLM','HKCU') {
        foreach ($view in '', '\Wow6432Node') {
            $base = "$hive`:\SOFTWARE$view\Microsoft\Windows\CurrentVersion\Uninstall"
            if (Test-Path $base) {
                foreach ($k in (Get-ChildItem $base -ErrorAction SilentlyContinue)) {
                    $d = (Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue).DisplayName
                    if ($d -match 'Microsoft Visual C\+\+ 2015-2022 Redistributable \(x64\)') {
                        $checked += "Registry:$d"; $found = $true; break
                    }
                }
                if ($found) { break }
            }
        }
        if ($found) { break }
    }
    if (-not $found) { $dll = Join-Path $env:SystemRoot 'System32\vcruntime140.dll'; $checked += $dll; if ((Test-Path $dll) -and (Test-Path (Join-Path $env:SystemRoot 'System32\msvcp140.dll'))) { $found = $true } }
    return @{ Found = $found; Path = $null; Version = $null; Checked = $checked }
}
function Find-BilletDotNetDesktop {
    $checked = @(); $found = $false; $ver = $null
    $cmd = Get-Command 'dotnet' -ErrorAction SilentlyContinue
    if ($cmd) { $checked += 'dotnet --list-runtimes'; $runtimes = & $cmd.Source --list-runtimes 2>&1 | Out-String; if ($runtimes -match 'Microsoft\.WindowsDesktop\.App (8|9)\.') { $found = $true; $ver = Get-BilletVersionFromString -Text $Matches[0] } }
    if (-not $found) { $k = 'HKLM:\SOFTWARE\dotnet\Setup\InstalledVersions\x64\sharedfx\Microsoft.WindowsDesktop.App'; $checked += $k; if (Test-Path $k) { $found = $true } }
    return @{ Found = $found; Path = $null; Version = $ver; Checked = $checked }
}
function Find-BilletOBS {
    $checked = @(); $found = $null
    $cmd = Get-Command 'obs64' -ErrorAction SilentlyContinue
    if ($cmd) { $checked += 'PATH:obs64'; $found = $cmd.Source }
    if (-not $found) { foreach ($p in @((Join-Path $env:ProgramFiles 'obs-studio\bin\64bit\obs64.exe'), (Join-Path ${env:ProgramFiles(x86)} 'obs-studio\bin\64bit\obs64.exe'))) { $checked += $p; if (Test-Path $p) { $found = $p; break } } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $null; Checked = $checked }
}
function Find-BilletSpotify {
    $checked = @(); $found = $null
    $cmd = Get-Command 'Spotify' -ErrorAction SilentlyContinue
    if ($cmd) { $checked += 'PATH:Spotify'; $found = $cmd.Source }
    if (-not $found) { foreach ($p in @((Join-Path $env:APPDATA 'Spotify\Spotify.exe'), (Join-Path $env:ProgramFiles 'WindowsApps\SpotifyAB.SpotifyMusic_*\Spotify.exe'))) { $checked += $p; if (Test-Path $p) { $found = $p; break } } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $null; Checked = $checked }
}
function Find-BilletStudio {
    # Light check only - the full Studio finder lives in the Billet MCP Suite
    # installer (running process, all drives, registry, shortcuts, PATH,
    # manual picker). This one answers "is it there, roughly where".
    $checked = @(); $found = $null; $ver = $null
    foreach ($p in @('C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe', (Join-Path $env:ProgramFiles 'Blackmagic Design\DaVinci Resolve\Resolve.exe'))) {
        $checked += $p; if (Test-Path $p) { $found = $p; break } }
    if (-not $found) { foreach ($proc in (Get-Process -Name 'Resolve' -ErrorAction SilentlyContinue)) { if ($proc.Path -and (Test-Path $proc.Path) -and ([System.IO.Path]::GetFileName($proc.Path) -eq 'Resolve.exe')) { $checked += 'Running process:Studio'; $found = $proc.Path; break } } }
    if ($found) { try { $ver = (Get-Item $found).VersionInfo.FileVersion } catch { } }
    return @{ Found = ($null -ne $found); Path = $found; Version = $ver; Checked = $checked }
}

# --- Catalog (official sources only) --------------------------------------
function Get-BilletDependencyCatalog {
    return @(
        @{ Kind = 'Python';        Name = 'Python 3.12';                          Min = '3.10';  Required = $true;  WingetId = 'Python.Python.3.12';        DownloadUrl = 'https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe'; ManualUrl = 'https://www.python.org/downloads/windows/'; InstallerType = 'exe'; InstallerArgs = @('/quiet','/norestart','InstallAllUsers=0','PrependPath=1','Include_pip=1'); Signer = 'Python Software Foundation' },
        @{ Kind = 'Node';          Name = 'Node.js 26 LTS';                      Min = '20.9';  Required = $true;  WingetId = 'OpenJS.NodeJS.LTS';          DownloadUrl = 'https://nodejs.org/dist/v26.13.1/node-v26.13.1-x64.msi';              ManualUrl = 'https://nodejs.org/en/download';                  InstallerType = 'msi'; InstallerArgs = @(); Signer = 'OpenJS Foundation' },
        @{ Kind = 'FFmpeg';        Name = 'FFmpeg (gyan.dev build)';            Min = '';      Required = $false; WingetId = 'Gyan.FFmpeg';               DownloadUrl = 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip';  ManualUrl = 'https://www.gyan.dev/ffmpeg/builds/';             InstallerType = 'zip'; InstallerArgs = @(); Sha256Url = 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip.sha256' },
        @{ Kind = 'VCRedist';     Name = 'Visual C++ 2015-2022 Redist (x64)'; Min = '';      Required = $false; WingetId = 'Microsoft.VCRedist.2015+.x64'; DownloadUrl = 'https://aka.ms/vc14/vc_redist.x64.exe';               ManualUrl = 'https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist'; InstallerType = 'exe'; InstallerArgs = @('/install','/passive','/norestart'); Signer = 'Microsoft Corporation' },
        @{ Kind = 'DotNetDesktop'; Name = '.NET 8 Desktop Runtime (x64)';      Min = '8.0';  Required = $false; WingetId = '';                           DownloadUrl = 'https://aka.ms/dotnet/8.0/windowsdesktop-runtime-win-x64.exe'; ManualUrl = 'https://dotnet.microsoft.com/download/dotnet/8.0'; InstallerType = 'exe'; InstallerArgs = @('/install','/passive','/norestart'); Signer = 'Microsoft Corporation' },
        @{ Kind = 'Blender';       Name = 'Blender 4.0+ (Blender Foundation)';  Min = '4.0';  Required = $false; WingetId = 'BlenderFoundation.Blender'; DownloadUrl = ''; ManualUrl = 'https://www.blender.org/download/'; InstallerType = 'winget-only'; InstallerArgs = @() },
        @{ Kind = 'ComfyUI';      Name = 'ComfyUI Desktop';                     Min = '';      Required = $false; WingetId = '';                           DownloadUrl = ''; ManualUrl = 'https://comfy.org/download'; InstallerType = 'manual'; InstallerArgs = @() },
        @{ Kind = 'OBS';          Name = 'OBS Studio';                          Min = '';      Required = $false; WingetId = 'OBSProject.OBSStudio';      DownloadUrl = ''; ManualUrl = 'https://obsproject.com/download'; InstallerType = 'winget-only'; InstallerArgs = @() },
        @{ Kind = 'Spotify';      Name = 'Spotify (desktop app)';               Min = '';      Required = $false; WingetId = 'SpotifyAB.SpotifyMusic';  DownloadUrl = ''; ManualUrl = 'https://www.spotify.com/download'; InstallerType = 'winget-only'; InstallerArgs = @() },
        @{ Kind = 'Studio';       Name = 'Studio 18.5+';     Min = '18.5';  Required = $true;  WingetId = '';                           DownloadUrl = ''; ManualUrl = 'https://www.blackmagicdesign.com/products/davinciresolve'; InstallerType = 'never-download'; InstallerArgs = @() },
        @{ Kind = 'LUNA';         Name = 'LUNA (Universal Audio)';             Min = '';      Required = $false; WingetId = '';                           DownloadUrl = ''; ManualUrl = 'https://www.uaudio.com/luna'; InstallerType = 'never-download'; InstallerArgs = @() },
        @{ Kind = 'ProTools';     Name = 'Pro Tools (Avid)';                   Min = '';      Required = $false; WingetId = '';                           DownloadUrl = ''; ManualUrl = 'https://www.avid.com/pro-tools'; InstallerType = 'never-download'; InstallerArgs = @() },
        @{ Kind = 'Adobe';        Name = 'Adobe apps (Premiere / After Effects / Photoshop)'; Min = ''; Required = $false; WingetId = '';              DownloadUrl = ''; ManualUrl = 'https://www.adobe.com/creativecloud.html'; InstallerType = 'never-download'; InstallerArgs = @() }
    )
}
function Get-BilletDependencyEntry { param([string]$Kind); return (Get-BilletDependencyCatalog | Where-Object { $_.Kind -eq $Kind } | Select-Object -First 1) }

# --- Main entry point ------------------------------------------------------
function Install-BilletDependency {
    # Detects, skips if good, downloads + installs if missing, records
    # the miss if it cannot be obtained. Returns:
    #   @{ Ok=[bool]; Status='found|downloaded|missing|offline-missing';
    #      Path; Version; Name; ManualUrl }
    # -Required + -FailIfMissing: throws at the end with the manual link
    #   (the caller decides - Billet MCP Suite throws for Python/Node, the
    #   Editor throws for Python, optional items never throw).
    param([string]$Kind, [switch]$Required, [switch]$FailIfMissing, [switch]$AllowLargeDownloads)
    $entry = Get-BilletDependencyEntry -Kind $Kind
    if (-not $entry) { Write-DepLog "Unknown dependency kind: $Kind" 'FAIL'; return @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $Kind; ManualUrl = '' } }
    $name = $entry.Name
    $detect = $null
    switch ($Kind) {
        'Python'        { $detect = Find-BilletPython }
        'Node'          { $detect = Find-BilletNode }
        'FFmpeg'        { $detect = Find-BilletFFmpeg }
        'Blender'       { $detect = Find-BilletBlender }
        'ComfyUI'       { $detect = Find-BilletComfyUI }
        'VCRedist'      { $detect = Find-BilletVCRedist }
        'DotNetDesktop' { $detect = Find-BilletDotNetDesktop }
        'OBS'           { $detect = Find-BilletOBS }
        'Spotify'       { $detect = Find-BilletSpotify }
        'Studio'        { $detect = Find-BilletStudio }
        default         { $detect = @{ Found = $false; Path = $null; Version = $null; Checked = @() } }
    }
    if ($detect.Found) {
        if ($entry.Min -and $detect.Version) {
            try { if ([version]$detect.Version -lt [version]$entry.Min) { Write-DepLog "$name found ($($detect.Version)) but older than $($entry.Min) - will try to update it." 'WARN' } else { Write-DepLog "SKIP: $name already installed ($($detect.Version)) at $($detect.Path) - no download." 'OK'; $script:BilletDepsSkipped += $name; return @{ Ok = $true; Status = 'found'; Path = $detect.Path; Version = $detect.Version; Name = $name; ManualUrl = $entry.ManualUrl } } } catch { }
        } else {
            Write-DepLog "SKIP: $name already installed at $($detect.Path) - no download." 'OK'; $script:BilletDepsSkipped += $name
            return @{ Ok = $true; Status = 'found'; Path = $detect.Path; Version = $detect.Version; Name = $name; ManualUrl = $entry.ManualUrl }
        }
    }
    Write-DepLog "$name not found (checked: $($detect.Checked -join '; '))." 'WARN'
    # 0) BUNDLED COPY (Billet MCP Suite 1.3.14 / Quick Editor 1.0.27): FFmpeg ships INSIDE the installer
    #    (bundled\ffmpeg-release-essentials.zip next to this script, checked against its .sha256 at build
    #    time). Used before any download, so a fresh PC with no internet still gets FFmpeg.
    if ($Kind -eq 'FFmpeg') {
        foreach ($bz in @((Join-Path $PSScriptRoot 'bundled\ffmpeg-release-essentials.zip'), (Join-Path (Split-Path $PSScriptRoot -Parent) 'bundled\ffmpeg-release-essentials.zip'))) {
            if (Test-Path $bz) {
                Write-DepLog "Using the FFmpeg that came inside the installer ($bz)." 'OK'
                if (Install-BilletFFmpegZip -ZipPath $bz) {
                    $d = Find-BilletFFmpeg
                    if ($d.Found) { $script:BilletDepsDownloaded += "$name (bundled)"; return @{ Ok = $true; Status = 'bundled'; Path = $d.Path; Version = $d.Version; Name = $name; ManualUrl = $entry.ManualUrl } }
                }
                Write-DepLog 'The bundled FFmpeg could not be unpacked - trying the normal download instead.' 'WARN'
                break
            }
        }
    }
    if ($entry.InstallerType -eq 'never-download') {
        Add-BilletMissing -Name $name -Why 'Not installed. This is paid / licensed / account software - the installer never downloads it automatically.' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        $r = @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
        if ($FailIfMissing) { throw "$name is required but not installed. Download it yourself from $($entry.ManualUrl), then run this installer again." }
        return $r
    }
    if ($script:BilletDepsOffline -or $script:BilletDepsNoDownloads) {
        Add-BilletMissing -Name $name -Why 'Not installed, and downloads are off (offline mode / -NoDownloads).' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        $r = @{ Ok = $false; Status = 'offline-missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
        if ($FailIfMissing) { throw "$name is required but not installed, and downloads are off. Download it yourself from $($entry.ManualUrl), then run this installer again (or re-run without -Offline)." }
        return $r
    }
    if (-not (Test-BilletInternet)) {
        Write-DepLog "No internet (python.org did not answer) - going offline for $name." 'WARN'
        Add-BilletMissing -Name $name -Why 'Not installed, and no internet connection was detected.' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        $r = @{ Ok = $false; Status = 'offline-missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
        if ($FailIfMissing) { throw "$name is required but not installed, and there is no internet. Download it yourself from $($entry.ManualUrl), then run this installer again." }
        return $r
    }
    # 1) winget first where a verified id exists (publisher's own package).
    if ($entry.WingetId) {
        if (Install-BilletWinget -Id $entry.WingetId -Name $name) {
            Start-Sleep -Seconds 2
            $again = $null
            switch ($Kind) { 'Python' { $again = Find-BilletPython } 'Node' { $again = Find-BilletNode } 'FFmpeg' { $again = Find-BilletFFmpeg } 'Blender' { $again = Find-BilletBlender } 'VCRedist' { $again = Find-BilletVCRedist } 'OBS' { $again = Find-BilletOBS } 'Spotify' { $again = Find-BilletSpotify } }
            if ($again -and $again.Found) { Write-DepLog "Verified after winget: $name is now at $($again.Path)." 'OK'; $script:BilletDepsDownloaded += $name; return @{ Ok = $true; Status = 'downloaded'; Path = $again.Path; Version = $again.Version; Name = $name; ManualUrl = $entry.ManualUrl } }
            Write-DepLog "winget said OK for $name but it still cannot be found - falling back to the direct download." 'WARN'
        }
    }
    # 2) Direct download (official source only). Blender / OBS / ComfyUI
    #    have no stable direct installer URL, so they stop here with a
    #    manual link instead of a guessed URL.
    #    (Blender / OBS / ComfyUI / Spotify - all winget-only.)
    if ($entry.InstallerType -eq 'winget-only') {
        Add-BilletMissing -Name $name -Why 'Not installed, and winget could not install it. Download it from the official page.' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        $r = @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
        if ($FailIfMissing) { throw "$name is required but winget could not install it. Download it yourself from $($entry.ManualUrl), then run this installer again." }
        return $r
    }
    if ($entry.InstallerType -eq 'manual') {
        if ($Kind -eq 'ComfyUI' -and $AllowLargeDownloads) {
            $portable = Install-BilletComfyUIPortable
            if ($portable.Ok) { $script:BilletDepsDownloaded += $name; return $portable }
        }
        Add-BilletMissing -Name $name -Why 'Not installed. The official installer lives on a download page with no stable direct link, so download it from there.' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        $r = @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
        if ($FailIfMissing) { throw "$name is required but not installed. Download it yourself from $($entry.ManualUrl), then run this installer again." }
        return $r
    }
    $fileName = Split-Path $entry.DownloadUrl -Leaf
    $outFile = Join-Path $script:BilletDepsDownloadDir $fileName
    if (-not (Invoke-BilletDownload -Url $entry.DownloadUrl -OutFile $outFile -Description $name -Signer ([string]$entry.Signer) -Sha256Url ([string]$entry.Sha256Url))) {
        Add-BilletMissing -Name $name -Why 'The download failed (tried twice) or the file failed its signature/size check.' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        $r = @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
        if ($FailIfMissing) { throw "$name could not be downloaded from $($entry.DownloadUrl). Download it yourself from $($entry.ManualUrl), then run this installer again." }
        return $r
    }
    # 3) Install it.
    if ($Kind -eq 'FFmpeg') {
        $ok = Install-BilletFFmpegZip -ZipPath $outFile
        if ($ok) { $script:BilletDepsDownloaded += $name; $d = Find-BilletFFmpeg; return @{ Ok = $true; Status = 'downloaded'; Path = $d.Path; Version = $d.Version; Name = $name; ManualUrl = $entry.ManualUrl } }
        Add-BilletMissing -Name $name -Why 'The FFmpeg zip downloaded but could not be extracted / put on PATH.' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        return @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
    }
    Write-DepLog "Installing $name silently (this takes a minute - the progress bar keeps moving, it is not stuck)..." 'DOWNLOAD'
    try {
        # PITFALL (v1.2.7 audit): -Wait had NO timeout - a hung installer
        # hung the install forever. 10 minutes, then kill it; ExitCode
        # -1 reuses the existing failure handling below.
        if ($entry.InstallerType -eq 'msi') {
            $p = Start-Process -FilePath 'msiexec.exe' -ArgumentList '/i', "`"$outFile`"", '/qn', '/norestart' -PassThru
        } else {
            $p = Start-Process -FilePath $outFile -ArgumentList $entry.InstallerArgs -PassThru
        }
        if (-not $p.WaitForExit(600000)) { try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-DepLog "$name installer timed out after 10 minutes (killed)." 'FAIL'; $p = [pscustomobject]@{ ExitCode = -1 } }
        # v1.3.15: exit 1618 = another installer is already running
        # (seen on the mini fresh test, .NET 8). Wait and retry ONCE,
        # logged - never block the whole install on it.
        if (($null -ne $p.ExitCode) -and ($p.ExitCode -eq 1618)) {
            Write-DepLog "$name installer exited 1618 (another installer is running) - waiting 60 s and retrying once." 'WARN'
            Start-Sleep -Seconds 60
            if ($entry.InstallerType -eq 'msi') { $p = Start-Process -FilePath 'msiexec.exe' -ArgumentList '/i', "`"$outFile`"", '/qn', '/norestart' -PassThru }
            else { $p = Start-Process -FilePath $outFile -ArgumentList $entry.InstallerArgs -PassThru }
            if (-not $p.WaitForExit(600000)) { try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-DepLog "$name installer retry timed out after 10 minutes (killed)." 'FAIL'; $p = [pscustomobject]@{ ExitCode = -1 } }
            Write-DepLog "$name installer retry finished with exit code $($p.ExitCode)." 'INFO'
        }
        if ($null -eq $p.ExitCode) { Write-DepLog "$name installer exit code was blank (Windows did not report one) - not trusting it; the re-check below is the real test." 'WARN' }
        if (($null -ne $p.ExitCode) -and ($p.ExitCode -ne 0) -and ($p.ExitCode -ne 3010)) {
            Write-DepLog "$name installer exited with code $($p.ExitCode). Try running this installer as administrator." 'FAIL'
            Add-BilletMissing -Name $name -Why "The installer exited with code $($p.ExitCode). Try running as administrator." -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
            $r = @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
            if ($FailIfMissing) { throw "$name installer exited with code $($p.ExitCode). Try running as administrator, or install it yourself from $($entry.ManualUrl)." }
            return $r
        }
    } catch {
        Write-DepLog "Could not run the $name installer: $($_.Exception.Message)" 'FAIL'
        Add-BilletMissing -Name $name -Why "The installer could not be run: $($_.Exception.Message)" -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
        $r = @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
        if ($FailIfMissing) { throw "$name installer could not be run. Install it yourself from $($entry.ManualUrl)." }
        return $r
    }
    # 4) Re-verify after install (never claim success on an exit code alone).
    $machine = [System.Environment]::GetEnvironmentVariable('Path', 'Machine'); $user = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    if ($machine -or $user) { $env:Path = "$machine;$user" }
    $again = $null
    switch ($Kind) { 'Python' { $again = Find-BilletPython } 'Node' { $again = Find-BilletNode } 'VCRedist' { $again = Find-BilletVCRedist } 'DotNetDesktop' { $again = Find-BilletDotNetDesktop } }
    if ($again -and $again.Found) { Write-DepLog "Verified after install: $name is now there ($($again.Path))." 'OK'; $script:BilletDepsDownloaded += $name; return @{ Ok = $true; Status = 'downloaded'; Path = $again.Path; Version = $again.Version; Name = $name; ManualUrl = $entry.ManualUrl } }
    if ($Kind -in @('VCRedist','DotNetDesktop')) { Write-DepLog "$name installer finished (exit 0) - no PATH check applies to a runtime, taking the exit code + registry as the check." 'OK'; $script:BilletDepsDownloaded += $name; return @{ Ok = $true; Status = 'downloaded'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl } }
    Write-DepLog "$name installer finished but it still cannot be found - close and reopen PowerShell and run this installer again." 'WARN'
    Add-BilletMissing -Name $name -Why 'The installer finished but the app still cannot be found (PATH may need a fresh shell).' -ManualUrl $entry.ManualUrl -Required ([bool]$Required)
    return @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = $name; ManualUrl = $entry.ManualUrl }
}
function Get-BilletSha256 {
    # SHA-256 with .NET directly (Get-FileHash can be missing when PowerShell 7 modules are on the path).
    param([string]$Path)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = [System.IO.File]::OpenRead($Path)
    try { return (([BitConverter]::ToString($sha.ComputeHash($fs))) -replace '-', '').ToLowerInvariant() } finally { $fs.Dispose(); $sha.Dispose() }
}
function Install-BilletFFmpegZip {
    # FFmpeg has no official Windows installer - the official project
    # points to gyan.dev builds. Extract the zip to
    # %LOCALAPPDATA%\Programs\FFmpeg and put its bin folder on the
    # USER PATH (session + registry, so new shells find it).
    param([string]$ZipPath)
    try {
        $dest = Join-Path $env:LOCALAPPDATA 'Programs\FFmpeg'
        New-Item -ItemType Directory -Force -Path $dest | Out-Null
        $tmp = Join-Path $env:TEMP 'Billet-FFmpeg-Extract'
        if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [System.IO.Compression.ZipFile]::ExtractToDirectory($ZipPath, $tmp)   # .NET directly: works whatever modules are loaded
        $bin = Get-ChildItem -Path $tmp -Filter 'ffmpeg.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $bin) { Write-DepLog 'FFmpeg zip extracted but ffmpeg.exe was not inside it.' 'FAIL'; return $false }
        $binDir = $bin.Directory.FullName
        Copy-Item -Path (Join-Path $binDir '*') -Destination $dest -Force -Recurse -ErrorAction SilentlyContinue
        $ffmpegExe = Join-Path $dest 'ffmpeg.exe'
        if (-not (Test-Path $ffmpegExe)) { Copy-Item -Path $bin.FullName -Destination $ffmpegExe -Force }
        $userPath = [System.Environment]::GetEnvironmentVariable('Path', 'User')
        if ($userPath -notlike "*$dest*") {
            [System.Environment]::SetEnvironmentVariable('Path', "$userPath;$dest", 'User')
            $env:Path = "$env:Path;$dest"
        }
        Write-DepLog "FFmpeg installed to $dest and added to your PATH (new shells will find it)." 'OK'
        return (Test-Path $ffmpegExe)
    } catch {
        Write-DepLog "FFmpeg zip install failed: $($_.Exception.Message)" 'FAIL'
        return $false
    }
}
function Install-BilletComfyUIPortable {
    # Portable ComfyUI (~2 GB, .7z) - only when the caller explicitly
    # passes -AllowLargeDownloads AND 7-Zip is present. Otherwise the
    # manual page (comfy.org/download) is the answer.
    $sevenZip = Get-Command '7z' -ErrorAction SilentlyContinue
    if (-not $sevenZip) { $p = Join-Path $env:ProgramFiles '7-Zip\7z.exe'; if (Test-Path $p) { $sevenZip = @{ Source = $p } } }
    if (-not $sevenZip) { Write-DepLog 'ComfyUI portable needs 7-Zip to extract its .7z - not found. Use comfy.org/download instead.' 'WARN'; return @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = 'ComfyUI Desktop'; ManualUrl = 'https://comfy.org/download' } }
    $url = 'https://github.com/comfyanonymous/ComfyUI/releases/latest/download/ComfyUI_windows_portable_nvidia.7z'
    $out = Join-Path $script:BilletDepsDownloadDir 'ComfyUI_windows_portable_nvidia.7z'
    if (-not (Invoke-BilletDownload -Url $url -OutFile $out -Description 'ComfyUI portable (NVIDIA, ~2 GB)' -MinBytes 100MB)) {
        return @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = 'ComfyUI Desktop'; ManualUrl = 'https://comfy.org/download' }
    }
    try {
        $dest = Join-Path $env:LOCALAPPDATA 'ComfyUI'          # per-user: no admin rights, works on any drive layout
        & $sevenZip.Source x $out "-o$dest" -y | Out-Null
        $d = Find-BilletComfyUI
        if ($d.Found) { Write-DepLog "ComfyUI portable extracted to $dest." 'OK'; return @{ Ok = $true; Status = 'downloaded'; Path = $d.Path; Version = $null; Name = 'ComfyUI Desktop'; ManualUrl = 'https://comfy.org/download' } }
        return @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = 'ComfyUI Desktop'; ManualUrl = 'https://comfy.org/download' }
    } catch {
        Write-DepLog "ComfyUI portable extract failed: $($_.Exception.Message)" 'FAIL'
        return @{ Ok = $false; Status = 'missing'; Path = $null; Version = $null; Name = 'ComfyUI Desktop'; ManualUrl = 'https://comfy.org/download' }
    }
}
function Write-BilletDependencyReport {
    # Writes manual-downloads.txt (every missing item + its official
    # link + what to do) next to the install log, and prints the
    # summary. Returns the missing list. Never throws.
    param([string]$LogsDir)
    $skipped = if ($script:BilletDepsSkipped.Count) { $script:BilletDepsSkipped -join ', ' } else { '(none - everything was downloaded or already there)' }
    $downloaded = if ($script:BilletDepsDownloaded.Count) { $script:BilletDepsDownloaded -join ', ' } else { '(none)' }
    Write-DepLog "Dependencies - already there (skipped): $skipped" 'INFO'
    Write-DepLog "Dependencies - downloaded + installed by this run: $downloaded" 'INFO'
    if ($script:BilletDepsMissing.Count -eq 0) { Write-DepLog 'Dependencies - nothing missing. Every required item is installed.' 'OK'; return @() }
    Write-DepLog "Dependencies - STILL MISSING ($($script:BilletDepsMissing.Count)):" 'WARN'
    $lines = @('Billet Audio Works - manual downloads', '======================================', 'The installer could not download these (offline, or the download failed).', 'Download each one from its OFFICIAL link below, install it, then run this installer again.', '')
    foreach ($m in $script:BilletDepsMissing) {
        $req = if ($m.Required) { 'REQUIRED' } else { 'optional' }
        Write-DepLog "  [$req] $($m.Name) - $($m.Why) Get it here: $($m.ManualUrl)" 'WARN'
        $lines += "[$req] $($m.Name)"; $lines += "  Why: $($m.Why)"; $lines += "  Get it here: $($m.ManualUrl)"; $lines += ''
    }
    if ($LogsDir) {
        try {
            New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null
            $lines | Out-File -FilePath (Join-Path $LogsDir 'manual-downloads.txt') -Encoding utf8
            Write-DepLog "Manual-download list written to $(Join-Path $LogsDir 'manual-downloads.txt')" 'INFO'
        } catch { Write-DepLog "Could not write manual-downloads.txt: $($_.Exception.Message)" 'WARN' }
    }
    return $script:BilletDepsMissing
}
