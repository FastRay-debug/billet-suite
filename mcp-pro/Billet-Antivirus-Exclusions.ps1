# Billet-Antivirus-Exclusions.ps1 - Billet Audio Works
# Standalone Antivirus Exclusions window (v1.3.5, Fast: "need to tell
# users to do that also or do it automatically" + "open the folders
# directly also so user can copy paste directory").
#
# Double-click it (or Start Menu > Billet Audio Works > Antivirus
# Exclusions - Open Folders) and it shows both Billet folders with
# their full paths, an Open folder button and a Copy path button per
# folder, and an Add exclusions automatically button. The automatic
# add needs admin + Windows Defender on; if it cannot run, the window
# shows the plain manual steps instead. Never fails, never hangs,
# never touches Studio or any project. ASCII only, PowerShell 5.1.
param()
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Drawing -ErrorAction SilentlyContinue

function Get-BilletAntivirusExclusionFolders {
    $folders = @()
    if ($env:LOCALAPPDATA) {
        $folders += (Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp')
        $folders += (Join-Path $env:LOCALAPPDATA 'Billet Audio Works')
    }
    return $folders
}
function Get-BilletAntivirusExclusionSteps {
    $folders = Get-BilletAntivirusExclusionFolders
    return 'To whitelist the Billet folders yourself: open Windows Security > Virus and threat protection > Manage settings > Exclusions > Add an exclusion > Folder, and add these two folders: ' + ($folders -join ' and ') + '. (Tip: use Copy path below and paste it straight into the exclusion dialog - no typing.) Then restart Billet MCP Suite Remote Control from the tray, or re-run Billet-MCP-Suite-Setup.exe.'
}
function Test-BilletIsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}
function Add-BilletAntivirusExclusions {
    try {
        if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) { return 'Defender not available (Add-MpPreference is missing - Defender may be off or another antivirus is in charge)' }
        if (-not (Test-BilletIsAdmin)) { return 'not admin (right-click this file / the installer and choose Run as administrator to add exclusions automatically, or add them by hand - see the steps)' }
        $folders = Get-BilletAntivirusExclusionFolders
        if ($folders.Count -eq 0) { return 'failed: LOCALAPPDATA is missing, so the folder paths are unknown' }
        try { Add-MpPreference -ExclusionPath $folders -ErrorAction Stop } catch { return ('failed: ' + $_.Exception.Message) }
        $have = @()
        try { $have = @((Get-MpPreference -ErrorAction SilentlyContinue).ExclusionPath) } catch { }
        $missing = @($folders | Where-Object { $have -notcontains $_ })
        if ($missing.Count -eq 0) { try { New-Item -Path 'HKCU:\Software\Billet Audio Works' -Force -ErrorAction SilentlyContinue | Out-Null; Set-ItemProperty -Path 'HKCU:\Software\Billet Audio Works' -Name 'DefenderExclusions' -Value 1 -ErrorAction SilentlyContinue } catch { }; return 'added' }
        return ('added, but Defender does not list these yet: ' + ($missing -join ', '))
    } catch { return ('failed: ' + $_.Exception.Message) }
}

$folders = Get-BilletAntivirusExclusionFolders
$script:avResult = Add-BilletAntivirusExclusions
if ($script:avResult -eq 'added') {
    # Already done (or just added) - still show the window, because
    # the user opened it to see / copy the folder paths.
    $script:avResult = 'added (Defender exclusions are in place)'
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Antivirus exclusions - Billet Audio Works'
$form.Size = New-Object System.Drawing.Size(560, 330)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false; $form.MinimizeBox = $false
$form.TopMost = $true
$lbl = New-Object System.Windows.Forms.Label
$lbl.Text = "Windows Defender sometimes blocks Billet scripts as a false positive (Remote Control screenshots were blocked this way). Whitelist these two folders in Windows Security > Virus and threat protection > Manage settings > Exclusions > Add an exclusion > Folder. Copy the path with Copy path, or open the folder and copy it from Explorer."
$lbl.Location = New-Object System.Drawing.Point(12, 12)
$lbl.Size = New-Object System.Drawing.Size(520, 52)
$form.Controls.Add($lbl)
$y = 72
$i = 0
foreach ($f in $folders) {
    $rowLbl = New-Object System.Windows.Forms.Label
    $rowLbl.Text = if ($i -eq 0) { 'Bridge folder:' } else { 'Billet Audio Works folder:' }
    $rowLbl.Location = New-Object System.Drawing.Point(12, $y)
    $rowLbl.Size = New-Object System.Drawing.Size(520, 16)
    $form.Controls.Add($rowLbl)
    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Text = $f
    $txt.ReadOnly = $true
    $txt.Location = New-Object System.Drawing.Point(12, ($y + 18))
    $txt.Size = New-Object System.Drawing.Size(340, 22)
    $form.Controls.Add($txt)
    $btnOpen = New-Object System.Windows.Forms.Button
    $btnOpen.Text = 'Open folder'
    $btnOpen.Tag = $f
    $btnOpen.Location = New-Object System.Drawing.Point(360, ($y + 16))
    $btnOpen.Size = New-Object System.Drawing.Size(80, 26)
    $btnOpen.Add_Click({
        $path = $this.Tag
        try {
            if (Test-Path $path) { Start-Process explorer.exe -ArgumentList "`"$path`"" }
            else { [System.Windows.Forms.MessageBox]::Show("That folder does not exist yet on this machine:`n$path`n`nIt is created when you install Billet. You can still copy the path and paste it into the Defender exclusion dialog - Defender accepts a folder that will exist later.", 'Billet Audio Works - Antivirus exclusions', 'OK', 'Information') | Out-Null }
        } catch { [System.Windows.Forms.MessageBox]::Show("Could not open that folder: $($_.Exception.Message)", 'Billet Audio Works - Antivirus exclusions', 'OK', 'Warning') | Out-Null }
    })
    $form.Controls.Add($btnOpen)
    $btnCopy = New-Object System.Windows.Forms.Button
    $btnCopy.Text = 'Copy path'
    $btnCopy.Tag = $f
    $btnCopy.Location = New-Object System.Drawing.Point(448, ($y + 16))
    $btnCopy.Size = New-Object System.Drawing.Size(80, 26)
    $btnCopy.Add_Click({
        try { [System.Windows.Forms.Clipboard]::SetText($this.Tag); $this.Text = 'Copied!' } catch { [System.Windows.Forms.MessageBox]::Show("Could not copy: $($_.Exception.Message)", 'Billet Audio Works - Antivirus exclusions', 'OK', 'Warning') | Out-Null }
    })
    $form.Controls.Add($btnCopy)
    $y += 56
    $i++
}
$lblResult = New-Object System.Windows.Forms.Label
$lblResult.Text = "Automatic exclusions: $($script:avResult)"
$lblResult.Location = New-Object System.Drawing.Point(12, $y)
$lblResult.Size = New-Object System.Drawing.Size(520, 16)
$form.Controls.Add($lblResult)
$btnAuto = New-Object System.Windows.Forms.Button
$btnAuto.Text = 'Add exclusions automatically'
$btnAuto.Location = New-Object System.Drawing.Point(12, ($y + 22))
$btnAuto.Size = New-Object System.Drawing.Size(200, 30)
$btnAuto.Add_Click({
    try {
        $r = Add-BilletAntivirusExclusions
        $script:avResult = $r
        $lblResult.Text = "Automatic exclusions: $r"
        if ($r -ne 'added') { [System.Windows.Forms.MessageBox]::Show("Automatic exclusions did not finish: $r`n`n$(Get-BilletAntivirusExclusionSteps)", 'Billet Audio Works - Antivirus exclusions', 'OK', 'Information') | Out-Null }
    } catch { $lblResult.Text = "Automatic exclusions failed: $($_.Exception.Message)" }
})
$form.Controls.Add($btnAuto)
$btnClose = New-Object System.Windows.Forms.Button
$btnClose.Text = 'Close'
$btnClose.Location = New-Object System.Drawing.Point(448, ($y + 22))
$btnClose.Size = New-Object System.Drawing.Size(80, 30)
$btnClose.DialogResult = [System.Windows.Forms.DialogResult]::OK
$form.Controls.Add($btnClose)
$form.AcceptButton = $btnClose
$form.ShowDialog() | Out-Null
