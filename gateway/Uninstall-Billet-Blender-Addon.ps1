# Uninstall-Billet-Blender-Addon.ps1 - Billet MCP Suite Setup v1.3.5
# Removes the Billet MCP Gateway add-on from every Blender version's user
# addons folder (%APPDATA%\Blender Foundation\Blender\<ver>\scripts\addons)
# plus the startup safety net, when the user unticks the Blender add-on
# in the uninstaller. Blender itself, the 3D Library and all .blend
# files are NEVER touched. Best effort: a missing folder is not an
# error, and this script never throws - exit 0 always.
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
$appData = if ($env:APPDATA) { $env:APPDATA } else { Join-Path $env:USERPROFILE 'AppData\Roaming' }
$removed = 0
foreach ($ver in @('4.0','4.1','4.2','4.3','5.0','5.1','5.2','5.3')) {
    $addon = Join-Path $appData "Blender Foundation\Blender\$ver\scripts\addons\billet_blender_addon.py"
    $startup = Join-Path $appData "Blender Foundation\Blender\$ver\scripts\startup\billet_mcp_startup.py"
    foreach ($f in @($addon, $startup)) {
        if (Test-Path $f) {
            try { Remove-Item $f -Force -ErrorAction Stop; $removed++; Write-Host "Removed $f" } catch { Write-Host "Could not remove $f : $($_.Exception.Message)" }
        }
    }
}
if ($removed -eq 0) { Write-Host 'Billet Blender add-on was not in any Blender user addons folder - nothing to remove.' }
else { Write-Host "Removed $removed Billet Blender add-on file(s). If Blender is open, close and reopen it once so the add-on is gone from its Preferences list too." }
exit 0
