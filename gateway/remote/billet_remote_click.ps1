# billet_remote_click.ps1 - Billet MCP Suite Remote Control
# Clicks / keys / types on the tower, on Muse's command only.
# Called by billet_remote_server.py (port 8002), never by hand normally.
# Never clicks without a command from the server. Never clicks Studio
# projects or timelines - scope is installer windows + Studio chrome
# (see WINDOW_SCOPE below, and the server checks it first too).
#
# Actions:
#   -Action ClickXY -X <int> -Y <int>
#   -Action ClickButton -Name <button text> [-Window <title>] [-TimeoutSec <int>]
#   -Action Key -Key <ENTER|ESC|TAB|F1..|A..Z|0..9> [-Modifiers CTRL,ALT,SHIFT,WIN]
#   -Action Type -Text <text, max 2000 chars>
# Prints OK <detail> (exit 0), NOTFOUND <detail> (exit 2), FAIL <reason> (exit 1).
# Typed text is never written to a log file by this script.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('ClickXY', 'ClickButton', 'Key', 'Type')][string]$Action,
    [int]$X = 0,
    [int]$Y = 0,
    [string]$Window = '',
    [string]$Name = '',
    [string]$Key = '',
    [string]$Modifiers = '',
    [string]$Text = '',
    [int]$TimeoutSec = 5
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'

# Scope: only these windows may be clicked by button name.
$script:WindowScope = @('Billet MCP Suite Setup', 'Billet Quick Editor Setup', 'Billet MCP Gateway', 'Billet Audio Works', 'DaVinci Resolve', 'Studio')

# Display scaling (125%, 150%...): without this, Windows hands a script scaled
# coordinates and a cropped screen, so clicks land in the wrong place. Real pixels everywhere.
try { Add-Type -Namespace BilletDpi -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();' -ErrorAction Stop; [void][BilletDpi.Native]::SetProcessDPIAware() } catch { }
Add-Type -AssemblyName System.Windows.Forms
$mouseCode = @'
using System;
using System.Runtime.InteropServices;
public static class BilletMouse {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, UIntPtr dwExtraInfo);
  public const uint LEFTDOWN = 0x0002;
  public const uint LEFTUP = 0x0004;
  public static void ClickAt(int x, int y) {
    SetCursorPos(x, y);
    mouse_event(LEFTDOWN, (uint)x, (uint)y, 0, UIntPtr.Zero);
    mouse_event(LEFTUP, (uint)x, (uint)y, 0, UIntPtr.Zero);
  }
}
'@
try { Add-Type -TypeDefinition $mouseCode -ErrorAction Stop } catch { }

function Send-KeysEscaped([string]$s) {
    # SendKeys special chars: + ^ % ~ ( ) { } [ ]
    $out = ''
    foreach ($ch in $s.ToCharArray()) {
        if ('+^%~(){}[]'.Contains($ch)) { $out += '{' + $ch + '}' } else { $out += $ch }
    }
    return $out
}

try {
    if ($Action -eq 'ClickXY') {
        if ($X -lt 0 -or $Y -lt 0 -or $X -gt 10000 -or $Y -gt 10000) { Write-Host 'FAIL x/y out of range 0-10000'; exit 1 }
        [BilletMouse]::ClickAt($X, $Y)
        Write-Host "OK clicked at $X,$Y"
        exit 0
    }

    if ($Action -eq 'ClickButton') {
        if (-not $Name) { Write-Host 'FAIL ClickButton needs -Name'; exit 1 }
        if ($Window) {
            $inScope = $false
            foreach ($w in $script:WindowScope) { if ($Window -like "*$w*") { $inScope = $true } }
            if (-not $inScope) { Write-Host "FAIL window out of scope: $Window"; exit 1 }
        }
        Add-Type -AssemblyName UIAutomationClient
        Add-Type -AssemblyName UIAutomationTypes
        $deadline = (Get-Date).AddSeconds([Math]::Max(1, [Math]::Min($TimeoutSec, 30)))
        while ((Get-Date) -lt $deadline) {
            $root = [System.Windows.Automation.AutomationElement]::RootElement
            $windows = $root.FindAll([System.Windows.Automation.TreeScope]::Children,
                [System.Windows.Automation.Condition]::TrueCondition)
            foreach ($win in $windows) {
                try { $title = $win.Current.Name } catch { $title = '' }
                if ($Window -and $title -notlike "*$Window*") { continue }
                if (-not $Window) {
                    $ok = $false
                    foreach ($w in $script:WindowScope) { if ($title -like "*$w*") { $ok = $true } }
                    if (-not $ok) { continue }
                }
                $cond = New-Object System.Windows.Automation.PropertyCondition(
                    [System.Windows.Automation.AutomationElement]::NameProperty, $Name)
                $el = $win.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
                if ($el) {
                    try {
                        $pt = $el.GetClickablePoint()
                        [BilletMouse]::ClickAt([int]$pt.X, [int]$pt.Y)
                        Write-Host "OK clicked button '$Name' in '$title' at $([int]$pt.X),$([int]$pt.Y)"
                        exit 0
                    } catch {
                        # Element found but no clickable point: try its Invoke pattern.
                        try {
                            $pat = $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
                            $pat.Invoke()
                            Write-Host "OK invoked button '$Name' in '$title'"
                            exit 0
                        } catch { }
                    }
                }
            }
            Start-Sleep -Milliseconds 500
        }
        Write-Host "NOTFOUND button '$Name' not found in scope window '$Window' after $TimeoutSec seconds"
        exit 2
    }

    if ($Action -eq 'Key') {
        if (-not $Key) { Write-Host 'FAIL Key needs -Key'; exit 1 }
        $prefix = ''
        foreach ($m in ($Modifiers -split ',')) {
            $mm = $m.Trim().ToUpper()
            if ($mm -eq 'CTRL') { $prefix += '^' }
            elseif ($mm -eq 'ALT') { $prefix += '%' }
            elseif ($mm -eq 'SHIFT') { $prefix += '+' }
            elseif ($mm -eq 'WIN') { $prefix += '' }
            elseif ($mm) { Write-Host "FAIL unknown modifier: $m"; exit 1 }
        }
        $k = $Key.ToUpper()
        $send = switch ($k) {
            'ENTER' { '{ENTER}' } 'ESC' { '{ESC}' } 'TAB' { '{TAB}' }
            'SPACE' { ' ' } 'BACKSPACE' { '{BACKSPACE}' } 'DELETE' { '{DELETE}' }
            'INSERT' { '{INSERT}' } 'HOME' { '{HOME}' } 'END' { '{END}' }
            'PGUP' { '{PGUP}' } 'PGDN' { '{PGDN}' }
            'UP' { '{UP}' } 'DOWN' { '{DOWN}' } 'LEFT' { '{LEFT}' } 'RIGHT' { '{RIGHT}' }
            'PRINTSCREEN' { '{PRTSC}' }
            default {
                if ($k -match '^F([1-9]|1[0-2])$') { "{$k}" }
                elseif ($k.Length -eq 1) { $k }
                else { $null }
            }
        }
        if (-not $send) { Write-Host "FAIL key not allowed: $Key"; exit 1 }
        if ($Modifiers -split ',' -contains 'WIN') {
            # Win key via SendKeys is not reliable; use the Windows key
            # through the shell: Win+R style is out of scope - refuse.
            Write-Host 'FAIL WIN modifier is not supported for key presses'; exit 1
        }
        [System.Windows.Forms.SendKeys]::SendWait("$prefix$send")
        Write-Host "OK pressed key $Key modifiers $Modifiers"
        exit 0
    }

    if ($Action -eq 'Type') {
        if (-not $Text -or $Text.Length -gt 2000) { Write-Host 'FAIL Type needs text, 1-2000 chars'; exit 1 }
        [System.Windows.Forms.SendKeys]::SendWait((Send-KeysEscaped $Text))
        Write-Host "OK typed $($Text.Length) chars"
        exit 0
    }
} catch {
    Write-Host "FAIL $($_.Exception.Message)"
    exit 1
}
