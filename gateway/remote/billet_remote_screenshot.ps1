# billet_remote_screenshot.ps1 - Billet MCP Suite Remote Control
# Captures the tower screen to a JPEG file. Windows only.
# Called by billet_remote_server.py (port 8002), never by hand normally.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File billet_remote_screenshot.ps1 -Out C:\Temp\screen.jpg [-Quality 70]
# Prints: OK <bytes> <path>  (exit 0) or FAIL <reason> (exit 1)
# No token, no paths with a username, no screenshot content in the log.
# ANTIVIRUS NOTE (v0.6.1, 2026-12-10): this script takes a screenshot of
# the user's OWN screen so Muse can see it over Tailscale while the user
# is testing Billet software. It is Billet MCP Suite Remote Control's own
# helper, run only by billet_remote_server.py (port 8002, Tailscale-only,
# fixed-token auth, every action audit-logged). It is plain .NET screen
# capture - Graphics.CopyFromScreen to a JPEG file. No downloads, no
# encoded commands, no Invoke-Expression, no obfuscation, no inline C#.
# Windows Defender / AMSI may STILL flag it: a network service taking
# screenshots is what remote-access tools do, so the BEHAVIOUR trips it
# even though the code is plain. That is a false positive for this
# installer. If it is blocked, the Remote server says so plainly
# ("SCREENSHOT BLOCKED BY ANTIVIRUS") with whitelist steps - whitelist
# %LOCALAPPDATA%\Billet Audio Works in Windows Security > Virus and
# threat protection > Exclusions, or restore it from Protection history
# > Quarantine. Do NOT "fix" this by adding obfuscation or encoded
# commands - that would make it look MORE malicious, not less.

param(
    [Parameter(Mandatory = $true)][string]$Out,
    [int]$Quality = 70
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'
# Display scaling (125%, 150%...): without this, Windows hands a script scaled
# coordinates and a cropped screen, so clicks land in the wrong place. Real pixels everywhere.
try { Add-Type -Namespace BilletDpi -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();' -ErrorAction Stop; [void][BilletDpi.Native]::SetProcessDPIAware() } catch { }
try {
    Add-Type -AssemblyName System.Drawing
    Add-Type -AssemblyName System.Windows.Forms
    $bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $bmp = New-Object System.Drawing.Bitmap($bounds.Width, $bounds.Height)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
    } finally { $g.Dispose() }
    $codec = $null
    foreach ($c in [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders()) {
        if ($c.MimeType -eq 'image/jpeg') { $codec = $c }
    }
    if (-not $codec) { throw 'No JPEG encoder found.' }
    $params = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $params.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter(
        [System.Drawing.Imaging.Encoder]::Quality, [int]$Quality)
    $dir = Split-Path $Out -Parent
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $bmp.Save($Out, $codec, $params)
    $bmp.Dispose()
    $len = (Get-Item $Out).Length
    Write-Host "OK $len $Out"
    exit 0
} catch {
    Write-Host "FAIL $($_.Exception.Message)"
    exit 1
}
