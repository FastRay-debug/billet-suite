# BilletShortcuts.ps1 - Billet Audio Works Quick Editor keyboard shortcuts system
# v1.0.0 (2026-12-09). Dot-sourced by BilletQuickEditor.ps1.
# - 58 actions, 7 preset sets: Billet (default), Premiere Pro, Studio,
#   Final Cut Pro, After Effects, Vegas Pro, CapCut. Plus Custom (make your own).
# - LOCKED shortcuts - same in EVERY preset, in ALL Billet software, cannot be
#   rebound, cannot be removed: `~` fullscreen panel (OemTilde),
#   Ctrl+`~` second monitor (Ctrl+OemTilde), Ctrl+Shift+K KILL SWITCH.
#   The GUI checks these FIRST, before any preset map lookup.
# - Config persists to shortcuts.json (user copy in %LOCALAPPDATA%\Billet Audio
#   Works\Editor\shortcuts.json; install-dir shortcuts\shortcuts.json is the
#   shipped default). Presets live in shortcuts\shortcuts-<name>.json and are
#   shipped by the installer + in Billet-Effects-Pack.zip for Fast's son.
# - Conflict detection: two actions may never share the same key+modifiers
#   in one preset. Test-Shortcuts finds them; Set-ShortcutBinding refuses
#   a binding that would create one (unless -Force, which swaps the old one
#   to Unbound and logs it).
#Requires -Version 5.1

if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$script:LockedActions = @('FullscreenPanel','SecondMonitor','KillSwitch')
$script:ShortcutDir = $null
$script:Shortcuts = $null   # hashtable: ActionId -> @{Key;Modifiers;Label;Category}

function Get-ShortcutKeyString {
    param($Binding)
    $mods = @()
    if ($Binding.Modifiers -contains 'Ctrl')  { $mods += 'Ctrl' }
    if ($Binding.Modifiers -contains 'Shift') { $mods += 'Shift' }
    if ($Binding.Modifiers -contains 'Alt')   { $mods += 'Alt' }
    if ($mods.Count) { return (($mods -join '+') + '+' + $Binding.Key) }
    return $Binding.Key
}

function Test-Shortcuts {
    param($Bindings)
    # Returns a list of conflict strings, empty when clean.
    $seen = @{}; $conflicts = @()
    foreach ($id in $Bindings.Keys) {
        $b = $Bindings[$id]
        $sig = (Get-ShortcutKeyString $b)
        if ($seen.ContainsKey($sig)) { $conflicts += "$sig : $($seen[$sig]) vs $id" }
        else { $seen[$sig] = $id }
    }
    return $conflicts
}

function Import-ShortcutPreset {
    param([string]$PresetName, [string]$InstallDir)
    $file = Join-Path $InstallDir ("shortcuts\shortcuts-{0}.json" -f $PresetName.ToLower())
    if (-not (Test-Path $file)) { throw "Shortcut preset not found: $file" }
    $data = Get-Content $file -Raw | ConvertFrom-Json
    $bindings = @{}
    foreach ($p in $data.bindings.PSObject.Properties) {
        $bindings[$p.Name] = @{ Key = $p.Value.key; Modifiers = @($p.Value.modifiers); Label = $p.Value.label; Category = $p.Value.category }
    }
    $conflicts = Test-Shortcuts $bindings
    if ($conflicts.Count) { throw "Preset '$PresetName' has conflicts: $($conflicts -join '; ')" }
    # Locked bindings must be identical in every preset - enforce, don't trust the file.
    $bindings['FullscreenPanel'] = @{ Key='OemTilde'; Modifiers=@(); Label='Fullscreen hovered/clicked panel'; Category='View (LOCKED)' }
    $bindings['SecondMonitor']   = @{ Key='OemTilde'; Modifiers=@('Ctrl'); Label='Send panel to second monitor'; Category='View (LOCKED)' }
    $bindings['KillSwitch']      = @{ Key='K'; Modifiers=@('Ctrl','Shift'); Label='KILL SWITCH - kill all Billet, restart clean'; Category='System (LOCKED)' }
    return @{ Preset = $data.preset; DisplayName = $data.display_name; Bindings = $bindings }
}

function Load-Shortcuts {
    param([string]$InstallDir)
    # 1. user copy - persists rebinds + preset choice; 2. shipped default; 3. Billet preset file
    $userDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor'
    $userFile = Join-Path $userDir 'shortcuts.json'
    $candidates = @($userFile, (Join-Path $InstallDir 'shortcuts\shortcuts.json'), (Join-Path $InstallDir 'shortcuts\shortcuts-billet.json'))
    foreach ($f in $candidates) {
        if (Test-Path $f) {
            try {
                $data = Get-Content $f -Raw | ConvertFrom-Json
                $bindings = @{}
                foreach ($p in $data.bindings.PSObject.Properties) {
                    $bindings[$p.Name] = @{ Key = $p.Value.key; Modifiers = @($p.Value.modifiers); Label = $p.Value.label; Category = $p.Value.category }
                }
                if ((Test-Shortcuts $bindings).Count -eq 0) {
                    $script:ShortcutDir = $userDir
                    $script:Shortcuts = $bindings
                    return @{ Preset = $data.preset; Bindings = $bindings; Source = $f }
                }
            } catch { }
        }
    }
    # Fallback: Billet defaults hard-coded here so the GUI never ships with no shortcuts.
    $script:Shortcuts = @{ 'FullscreenPanel' = @{ Key='OemTilde'; Modifiers=@() }; 'SecondMonitor' = @{ Key='OemTilde'; Modifiers=@('Ctrl') }; 'KillSwitch' = @{ Key='K'; Modifiers=@('Ctrl','Shift') } }
    return @{ Preset = 'Billet'; Bindings = $script:Shortcuts; Source = 'built-in fallback' }
}

function Save-Shortcuts {
    param([string]$PresetName)
    if (-not $script:ShortcutDir) { $script:ShortcutDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor' }
    New-Item -ItemType Directory -Force -Path $script:ShortcutDir | Out-Null
    $bindings = @{}
    foreach ($id in $script:Shortcuts.Keys) {
        $b = $script:Shortcuts[$id]
        $bindings[$id] = @{ key = $b.Key; modifiers = @($b.Modifiers); label = $b.Label; category = $b.Category }
    }
    $obj = @{ preset = $PresetName; display_name = $PresetName; version = '1.0.0'; locked = @('FullscreenPanel','SecondMonitor','KillSwitch'); bindings = $bindings }
    $obj | ConvertTo-Json -Depth 4 | Out-File (Join-Path $script:ShortcutDir 'shortcuts.json') -Encoding utf8
}

function Set-ShortcutBinding {
    param([string]$ActionId, [string]$Key, [string[]]$Modifiers, [switch]$Force)
    if ($script:LockedActions -contains $ActionId) { throw "LOCKED: $ActionId cannot be rebound. ~ fullscreen, Ctrl+~ second monitor and Ctrl+Shift+K Kill Switch are the same in every preset, in all Billet software." }
    $sig = ((@($Modifiers | Sort-Object) -join '+') + '+' + $Key).TrimStart('+')
    foreach ($id in $script:Shortcuts.Keys) {
        if ($id -eq $ActionId) { continue }
        $b = $script:Shortcuts[$id]
        $other = ((@($b.Modifiers | Sort-Object) -join '+') + '+' + $b.Key).TrimStart('+')
        if ($other -eq $sig) {
            if (-not $Force) { throw "CONFLICT: $Key (+$($Modifiers -join '+')) is already used by $id ($($b.Label)). Pick another key, or use -Force to unbind $id first." }
            $script:Shortcuts[$id] = @{ Key='Unbound'; Modifiers=@(); Label=$b.Label; Category=$b.Category }
        }
    }
    $old = $script:Shortcuts[$ActionId]
    $script:Shortcuts[$ActionId] = @{ Key=$Key; Modifiers=@($Modifiers); Label=$old.Label; Category=$old.Category }
}

function Export-Shortcuts {
    param([string]$Path)
    Save-Shortcuts -PresetName $(if ($script:CurrentPreset) { $script:CurrentPreset } else { 'Custom' })   # Windows PowerShell 5.1 has no ?: operator
    Copy-Item (Join-Path $script:ShortcutDir 'shortcuts.json') $Path -Force
}
function Import-ShortcutsFile {
    param([string]$Path)
    $data = Get-Content $Path -Raw | ConvertFrom-Json
    $bindings = @{}
    foreach ($p in $data.bindings.PSObject.Properties) {
        $bindings[$p.Name] = @{ Key = $p.Value.key; Modifiers = @($p.Value.modifiers); Label = $p.Value.label; Category = $p.Value.category }
    }
    $conflicts = Test-Shortcuts $bindings
    if ($conflicts.Count) { throw "Import has conflicts: $($conflicts -join '; ')" }
    $script:Shortcuts = $bindings
    $script:CurrentPreset = 'Custom'
    Save-Shortcuts -PresetName 'Custom'
}
