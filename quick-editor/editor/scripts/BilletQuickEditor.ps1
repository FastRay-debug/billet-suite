# BilletQuickEditor.ps1 - Billet Audio Works Quick Editor v1.0.25
# v1.0.25 SKIN 1 ONLY, BUILT FROM 3D PARTS (2026-12-10, Fast hard correction):
#   ONLY Skin 1 Gunmetal Orange ships. Skins 2-4 are NOT built yet.
#   The look is NOT a painted texture: Billet-GUI-Frames-Build.py assembles
#   real library parts (Panel plates as frame bars, Bolt heads in the corners,
#   Meter bars as the accent glow strip, Knob as the header dial, Dial+needle
#   as the tachometer gauge) into full GUI frames in Blender and renders each
#   frame front-on at its exact GUI pixel size. Set-SkinTextures applies those
#   frame renders STRETCHED (never tiled) - tiling a 512px panel tile is what
#   made v1.0.21-24 look flat, and stretching the panel tile across the header
#   is what made the plate screws blow up into giant white blobs (seen on the
#   tower screenshot 2026-12-10 16:23, Carbon Gold). No Blender at runtime:
#   the frames are baked PNGs shipped in branding\skin-textures\; a regular
#   Windows machine runs this with PowerShell 5.1 + WPF only (Python 3.10+ /
#   FFmpeg only for the engine, installer downloads them if missing).
# v1.0.24 LOOK FIX (2026-12-10, Fast: "make it look like the picture, exactly"):
# (1) Skin dropdown list items were invisible (white text on white popup) -
# same class as the tray-menu bug: the default ComboBox template draws its
# own themed chrome and ignores the Background/Foreground setters. Fixed
# with a full ComboBox ControlTemplate (dark border + white text + orange
# arrow + dark popup) and a ComboBoxItem style (dark bg, white text,
# accent bg when selected) - paints background + text together, all skins.
# (2) Set-SkinTextures no longer fails silently: it logs every texture
# load to skin-textures.log, uses a fresh ImageBrush per panel (the old
# shared brush) and a Stretch brush for the header, and the panel edge
# glow is stronger (0.45 / Blur 14) to match the v3 renders' glowing rims.
# (3) Panel textures regenerated stronger (brushed streaks +/-30, noise
# 0.12) so the metal actually reads at screenshot size.
# v1.0.23 TEXTURE FIX (2026-12-10, step two): Apply-Skin called
# Set-SkinTextures (baked panel ImageBrush + 3D knob faces) and THEN set
# PanelLeft/Centre/Right .Background = flat $s.Panel - overwriting the
# baked texture, so the panels stayed flat even with the textures
# installed. Flat colour now runs BEFORE Set-SkinTextures, so the baked
# texture (when present) wins and the flat colour is only the fallback.
# v1.0.21 AUDIT FIXES (2026-12-10, pitfall audit before build): (1) the function
# Get-Job shadowed PowerShell's built-in Get-Job in this session - renamed to
# Get-EditorJob (definition + its one call site). (2) Startup skin restore set
# SkinBox.SelectedItem directly, so the HEADER dropdown still showed Gunmetal
# Orange after a restart with another skin saved - now restores through
# Set-SkinChoice, which syncs both dropdowns. (3) The footer "Limits on Studio
# 21.0.2.4" text was stale - speed / fades / transitions / Fusion comps and
# animated Fusion zoom are VERIFIED on Studio 21.2.1.7; only Inspector
# keyframes stay closed (Fusion path instead). Text now says so.
# v1.0.20 NO PLAIN LOOK + NEW ICON (2026-12-10, Fast: "don't give me that plain look again!"): Apply-Skin missed 7 spots that stayed hard-coded orange on other skins - knob B, preview time + cut labels, the 3 Brainless panel headers, TikTok button, POST TO border, Run glow, and the Low-Graphics glow restore - all recolored now; window icon is Fast's new orange 3D B (branding\billet-quick-editor-b.png, guarded); the already-running pop-up is a dark Billet dialog, not the default MessageBox.
# v1.0.19 SWITCHABLE SKINS FIX (2026-12-10, Fast: "Yes!!!! i want switchable looks with all 4"): audit found Bunker Dark was coded orange-gold but its v3 render is PURPLE, Blueprint panel was far too dark vs the bright steel-blue render, Apply-Skin only touched 9 elements while waveform / Hook Score / section rules / knob indicators / pill / glows stayed hard-coded orange, the dropdown was buried in the left panel (renders show it top-right in the header), the choice was never saved on switch, and Preview opened the old v1 renders. Fixed: full skin tables, whole-shell recolor, header dropdown, save on switch, Preview opens skins-v3 first.
# v1.0.18 GUI LOOK REBUILD (2026-12-10, Fast: "doesn't look anything like what we said it would"): the v1.0.17 GUI was a single flat form - plain text boxes, default WPF controls, no 3-panel layout, no header, no waveform, no knobs, no meters. Rebuilt to the APPROVED Look A Gunmetal Orange / look-v3 smart UI / skins-v3 Gunmetal Orange: brushed-gunmetal gradient header with the approved knob-B dial (orange ring, B in the centre), 3-panel layout (FOOTAGE/SETUP left, PREVIEW+TIMELINE centre, SOCIAL BROWSER right), orange waveform + CUT/GRADE/SOUND dials + AI Hook Score gauge in the centre, transport footer, gunmetal gradient buttons/panels, orange glow (DropShadowEffect) on header / Run / Kill Switch. ALL control Names preserved - Get-EditorJob, handlers, shortcuts, Kill Switch, skins, social browser, tilde fullscreen all work exactly as before. Dials / waveform / Hook Score are visual (Hook Score shows "-" until a run scores it - no fake live numbers; header meters show "-" - no fake CPU/GPU/RAM). Low Graphics Mode strips the glow effects (flat UI).
# WPF launcher GUI. Single instance (named mutex). No console window
# when launched from the Desktop shortcut (hidden powershell.exe).
# Lets Fast / his son pick: project, bin, mode/template (all 9 modes),
# HOW MANY clips (slider 1-50, default 10 - NOT fixed at 10), clip length,
# song, vertical, standalone (no Studio), fast / RAM-cache.
# MODES: 4 character styles - David Martinez / Neon Overdrive,
# Ichigo Kurosaki / Moon Fang, Goku / Aura Blast (built first),
# Megumi Fushiguro / Ten Shadows - plus Reggie Star, JJK character
# (Contractual Re-Creation / Paper Trick - confirmed by Fast 2026-12-09):
# paper-cream / sepia / ink-black grade (slope 1.08/1.06/1.00, sat 1.15),
# calm hold then a snap burst. The old TikTok-editor format preset was
# dropped and deleted - Reggie is NOT the TikTok editor.
# SCHOOL MODE (free): one switch = simple + safe - teacher dashboard,
# classroom mode, assignments, certificates, safe mode (no posting,
# social browser locked to teacher-approved list), Teaching Mode ON by
# default, Brainless 3-panel UI. LOW GRAPHICS MODE: auto-detects weak
# hardware (no dedicated GPU / <8 GB RAM / no CUDA) or manual toggle -
# flat UI, 540p preview, proxies always on, stills not live. EXPLODED
# VIEW: rendered / image-based 3D exploded diagram of the editor
# (Look A gunmetal orange, 8 labelled parts) - NOT a real-time 3D engine.
# No new 3D parts were made (Fast's call 2026-12-09): the diagram is the
# existing look-v4 exploded render, dials reuse the APPROVED knob-B dial,
# knobs reuse the VCM boost-controller style, meters reuse the Scope,
# panels reuse hypercar / transmission-diagnostics art, screws reuse the
# bolt icon. "Open the exploded render" opens the look-v4 webp.
# SECRET MENU (Pro unlock): the small "..." button - Pro is unlocked by
# the Billet license file next to the editor; Pro is paid, pricing to be
# confirmed by Fast (no price in code).
# KILL SWITCH (PERMANENT, all Billet software): red button at the top +
# Ctrl+Shift+K. Runs Billet-Kill-Switch.ps1: kills editor / MCP tray /
# MCP server / engine processes, verifies, restarts ONE editor cleanly.
# NEVER kills Resolve.exe, NEVER touches projects. Works frozen: Start
# Menu > Billet Kill Switch, tray right-click menu, or the script direct.
# 3D PARTS LIBRARY (PERMANENT): parts come from Fast's library first -
# default C:\Rap Tyght\AI\3D Library (confirmed + inventoried 2026-12-09).
# The PartsLibBox shows/saves it (parts-library.json); the engine checks
# the library per part, branding assets are the fallback.
# SWITCHABLE SKINS (4, existing renders only): SkinBox + Preview button.
# Skin 1 Gunmetal Orange (Look A, default), Skin 2 Carbon Gold,
# Skin 3 Blueprint Cyan, Skin 4 Bunker Dark. Same 3 panels,
# same shortcuts, only the look changes. The @studiobeats profile and
# studio footage in the mockups are PLACEHOLDERS. The footer keys printed
# on the Skin 3 render are a generated-image error - never copied into
# the app; the real shortcut stays hover/click + ~, Ctrl+~ second monitor.
# Writes a job JSON, then runs BilletQuickEditor-Engine.py (dry-run first if
# asked, then live via the MCP bridge). Never touches Timeline 1.
# INSTRUCTION MANUAL + TOOLTIPS (2026-12-09, Fast's rule, STANDING RULE
# for ALL Billet software): full detailed manual in docs/INSTRUCTIONS.md
# (real screenshots / skin pictures, very simple, one action per step),
# with keyboard shortcuts right in the manual, opened from Help >
# Instruction Manual (F1 / Ctrl+H). Tooltips optional: every control has
# a plain-word tooltip, ON by default, toggle in Help / Settings, saved
# to editor-settings.json. See scripts/BilletHelp.ps1 + docs/TOOLTIPS.md.
# KEYBOARD SHORTCUTS (2026-12-09, Fast's rule): full system in
# scripts/BilletShortcuts.ps1 + shortcuts/shortcuts*.json (58 actions,
# 7 presets: Billet, Premiere, Studio, Final Cut, After Effects, Vegas,
# CapCut, plus Custom). Shortcut Map window (Ctrl+,): see / search /
# rebind / reset / export / import / preset select, with conflict
# detection. LOCKED in every preset, all Billet software: ~ fullscreen
# panel, Ctrl+~ second monitor, Ctrl+Shift+K Kill Switch - checked FIRST,
# before any preset map, and Set-ShortcutBinding refuses to rebind them.
#
# FORUM HATES - one button + one key each (see forum-hates-research.md):
#   M Make My Edit . G Find The Good Bits . O Clean Up . S Sync Audio .
#   T Tighten It . C Captions . F Find My Song . A Fix My Audio .
#   V Vertical . E Export All . R Find My Media . N New Version .
#   P Make My Post Pack . B Beat Cut
# BRAINLESS MODE: 3 panels only - Footage / Timeline / Preview. The centre
# panel (Timeline / Preview) is the useful one. NO giant B in the middle.
# TILDE FULLSCREEN (Fast's rule, all Billet software): hover/click a panel
# + press `~` (OemTilde) toggles THAT panel fullscreen; Ctrl+~ moves it to
# the second monitor (best-effort - logs if only one monitor is found).
# SOCIAL PANEL: browse TikTok / Instagram / YouTube next to the timeline.
# Browse + plan + export only. DO NOT log into social accounts from the
# GUI - posting is via the export / post-pack plan, never stored credentials.
# v1.0.9 SCRIPT-ERROR LOOP FIX (2026-12-10, Fast's tower): the panel is a
# WPF <WebBrowser> control - that is the old IE / Trident engine, NOT Edge.
# TikTok's JS (webapp-desktop.*.js) throws a cross-origin "Script error"
# at Line 0 / Char 0, and the IE control asks "Do you want to continue
# running scripts on this page?" Yes / No - and TikTok throws again, so
# the pop-up loops forever and neither Yes nor No ever stops it. Fix, in
# this file, in order: (1) the panel does NOT auto-load TikTok on startup
# any more - it starts blank, it only loads a site when Fast clicks
# TikTok / Instagram / YouTube; (2) the underlying ActiveX control is
# set Silent = $true (reflection, on LoadCompleted + Navigated, try/catch,
# never throws) so script errors are hidden, never a pop-up; (3) a
# "Hide script errors" checkbox, ON by default, saved per user in
# editor-settings.json; (4) Stop + Close buttons that navigate to
# about:blank and hide the panel - that is the panel Kill Switch, and
# Ctrl+Shift+B (Toggle Social Browser, in the shortcut files + manual)
# now really toggles it; the red KILL SWITCH (Ctrl+Shift+K) still kills
# the whole editor if the UI itself is frozen. WebView2: a full swap to
# the Edge WebView2 control needs the Microsoft.Web.WebView2.Wpf assembly
# bundled with the app - that is NOT in this PS1-only launcher, so this
# build does NOT claim WebView2. It does detect the WebView2 Runtime and
# gives the official Microsoft download link if it is missing, and falls
# back to the silent IE control above - never a pop-up loop, never exit 1.
#Requires -Version 5.1
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms
$mutex = New-Object System.Threading.Mutex($false, 'BilletQuickEditorApp')
if (-not $mutex.WaitOne(0)) {
    # v1.0.20 NO PLAIN LOOK: dark Billet dialog, not the default Windows MessageBox.
    try {
        $d = New-Object System.Windows.Window
        $d.Title = 'Billet Audio Works Quick Editor'; $d.Width = 420; $d.Height = 170; $d.Background = '#0E0E12'; $d.Foreground = '#EDEDEF'; $d.WindowStartupLocation = 'CenterScreen'; $d.Topmost = $true
        $sp = New-Object System.Windows.Controls.StackPanel; $sp.Margin = '16'
        $t = New-Object System.Windows.Controls.TextBlock; $t.Text = 'BILLET AUDIO WORKS'; $t.FontWeight = 'Black'; $t.Foreground = '#FF6B1A'; $t.FontSize = 15; $sp.Children.Add($t) | Out-Null
        $m = New-Object System.Windows.Controls.TextBlock; $m.Text = 'Billet Quick Editor is already running. Check the taskbar / system tray.'; $m.TextWrapping = 'Wrap'; $m.Margin = '0,8,0,12'; $sp.Children.Add($m) | Out-Null
        $b = New-Object System.Windows.Controls.Button; $b.Content = 'OK'; $b.Width = 90; $b.Padding = '10,4'; $b.Background = '#FF6B1A'; $b.Foreground = 'White'; $b.FontWeight = 'Bold'; $b.Add_Click({ $d.Close() }); $sp.Children.Add($b) | Out-Null
        $d.Content = $sp; $d.ShowDialog() | Out-Null
    } catch { }
    exit
}
$editorDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$jobsDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor\jobs'
New-Item -ItemType Directory -Force -Path $jobsDir | Out-Null
$script:hoverPanel = 'Timeline'   # panel under the mouse for `~` fullscreen
$script:fullscreenPanel = $null   # name of the panel currently fullscreen, or $null
$script:savedWindow = $null       # WindowState/size saved before fullscreen
# Keyboard shortcuts: load BilletShortcuts.ps1 + the active shortcuts.json
# (user copy in %LOCALAPPDATA% first, shipped default second). If the
# module/file is missing the GUI still works on the built-in locked keys.
$script:Shortcuts = $null; $script:CurrentPreset = 'Billet'
$script:ShortcutModule = Join-Path $editorDir 'BilletShortcuts.ps1'
if (Test-Path $script:ShortcutModule) {
    try { . $script:ShortcutModule; $loaded = Load-Shortcuts -InstallDir $editorDir; $script:CurrentPreset = $loaded.Preset; $script:Shortcuts = $loaded.Bindings } catch { $script:Shortcuts = $null }
}
$script:EngineActions = @('M','G','O','S','T','C','F','A','V','E','R','N','P','B')
# Instruction Manual + tooltips: load BilletHelp.ps1 if present. If the
# module/file is missing the GUI still works - Help just reports it.
$script:HelpModule = Join-Path $editorDir 'BilletHelp.ps1'
$script:HelpSettings = @{ TooltipsEnabled = $true; LastHelpTopic = '1. Your first edit in 5 steps' }
if (Test-Path $script:HelpModule) {
    try { . $script:HelpModule; $script:HelpSettings = Get-EditorSettings } catch { $script:HelpSettings = @{ TooltipsEnabled = $true; LastHelpTopic = '1. Your first edit in 5 steps' } }
}

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="Billet Audio Works Quick Editor v1.0.24" Width="1240" Height="880" Background="#0E0E12" Foreground="#EDEDEF" WindowStartupLocation="CenterScreen">
<Window.Resources>
<LinearGradientBrush x:Key="GunmetalBrush" StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#2E2E35" Offset="0"/><GradientStop Color="#1A1A1F" Offset="0.5"/><GradientStop Color="#121215" Offset="1"/></LinearGradientBrush>
<LinearGradientBrush x:Key="PanelBrush" StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#26262C" Offset="0"/><GradientStop Color="#17171B" Offset="1"/></LinearGradientBrush>
<LinearGradientBrush x:Key="OrangeBrush" StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#FF8A3D" Offset="0"/><GradientStop Color="#FF6B1A" Offset="0.5"/><GradientStop Color="#D94E00" Offset="1"/></LinearGradientBrush>
<LinearGradientBrush x:Key="RedBrush" StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#E02020" Offset="0"/><GradientStop Color="#A31212" Offset="1"/></LinearGradientBrush>
<SolidColorBrush x:Key="AccentBrush" Color="#FF6B1A"/>
<SolidColorBrush x:Key="CyanBrush" Color="#2DD4E6"/>
<Style x:Key="PanelStyle" TargetType="Border"><Setter Property="Background" Value="{StaticResource PanelBrush}"/><Setter Property="BorderBrush" Value="#3A3A42"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="10"/><Setter Property="Padding" Value="12"/><Setter Property="Margin" Value="6"/></Style>
<Style x:Key="SectionHeader" TargetType="TextBlock"><Setter Property="FontSize" Value="15"/><Setter Property="FontWeight" Value="Black"/><Setter Property="Foreground" Value="White"/><Setter Property="Margin" Value="0,0,0,2"/><Setter Property="FontFamily" Value="Arial Narrow"/><Setter Property="FontStretch" Value="Condensed"/></Style>
<Style x:Key="SectionRule" TargetType="Border"><Setter Property="Height" Value="2"/><Setter Property="Background" Value="{StaticResource AccentBrush}"/><Setter Property="Margin" Value="0,2,0,10"/><Setter Property="CornerRadius" Value="1"/></Style>
<Style x:Key="FieldLabel" TargetType="TextBlock"><Setter Property="Foreground" Value="#C9C9CE"/><Setter Property="FontSize" Value="12"/><Setter Property="Margin" Value="0,6,0,0"/></Style>
<Style TargetType="Button"><Setter Property="Background" Value="{StaticResource GunmetalBrush}"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#44444C"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="8,5"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
<Style TargetType="TextBox"><Setter Property="Background" Value="#1E1E24"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#3A3A42"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="6,4"/><Setter Property="Margin" Value="0,2,0,8"/></Style>
<Style TargetType="ComboBox"><Setter Property="Background" Value="#1E1E24"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#3A3A42"/><Setter Property="Margin" Value="0,2,0,8"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBox"><Grid><Border Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="4"/><ContentPresenter Name="CP" Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}" Margin="8,4,28,4" VerticalAlignment="Center" TextElement.Foreground="White"/><ToggleButton Name="Tb" IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}" Focusable="False" Background="Transparent" BorderThickness="0" HorizontalAlignment="Right" Width="24"><Path Data="M 0 0 L 8 0 L 4 5 Z" Fill="#FF6B1A" HorizontalAlignment="Center" VerticalAlignment="Center"/></ToggleButton><Popup Name="PART_Popup" IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" Focusable="False" AllowsTransparency="True" PopupAnimation="Slide"><Border Background="#1E1E24" BorderBrush="#3A3A42" BorderThickness="1" CornerRadius="4" MinWidth="{TemplateBinding ActualWidth}"><ScrollViewer MaxHeight="220" VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer></Border></Popup></Grid></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="ComboBoxItem"><Setter Property="Background" Value="#1E1E24"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="8,4"/><Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#2E2E35"/><Setter Property="Foreground" Value="White"/></Trigger><Trigger Property="IsHighlighted" Value="True"><Setter Property="Background" Value="#2E2E35"/><Setter Property="Foreground" Value="White"/></Trigger><Trigger Property="IsSelected" Value="True"><Setter Property="Background" Value="#FF6B1A"/><Setter Property="Foreground" Value="White"/></Trigger></Style.Triggers></Style>
<Style TargetType="CheckBox"><Setter Property="Foreground" Value="#EDEDEF"/><Setter Property="Margin" Value="0,0,0,4"/></Style>
<Style TargetType="ListBox"><Setter Property="Background" Value="#1E1E24"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#3A3A42"/></Style>
<Style TargetType="GroupBox"><Setter Property="Foreground" Value="#EDEDEF"/><Setter Property="BorderBrush" Value="#3A3A42"/><Setter Property="Margin" Value="0,0,0,12"/></Style>
<Style TargetType="Slider"><Setter Property="Foreground" Value="{StaticResource AccentBrush}"/></Style>
</Window.Resources>
<Grid Name="FullPanel" Margin="10">
<Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<Button Name="KillBtn" Grid.Row="0" Content="KILL SWITCH - kill all Billet processes + restart clean  (Ctrl+Shift+K)" Height="38" Background="{StaticResource RedBrush}" Foreground="White" FontWeight="Black" FontSize="13" Margin="6,0,6,8" BorderBrush="#FF5555">
<Button.Effect><DropShadowEffect Color="#FF2020" BlurRadius="14" ShadowDepth="0" Opacity="0.5"/></Button.Effect>
</Button>
<Border Name="HeaderPanel" Grid.Row="1" Background="{StaticResource GunmetalBrush}" BorderBrush="#3A3A42" BorderThickness="1" CornerRadius="10" Margin="6,0,6,8" Padding="12,8">
<Border.Effect><DropShadowEffect Color="#FF6B1A" BlurRadius="16" ShadowDepth="0" Opacity="0.35"/></Border.Effect>
<Grid>
<Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
<Ellipse Width="8" Height="8" Fill="#55555E" Stroke="#222228" StrokeThickness="1" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="2,2,0,0"/>
<Ellipse Width="8" Height="8" Fill="#55555E" Stroke="#222228" StrokeThickness="1" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,2,2,0"/>
<Ellipse Width="8" Height="8" Fill="#55555E" Stroke="#222228" StrokeThickness="1" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="2,0,0,2"/>
<Ellipse Width="8" Height="8" Fill="#55555E" Stroke="#222228" StrokeThickness="1" HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,2,2"/>
<Grid Grid.Column="0" Width="64" Height="64" Margin="0,0,12,0">
<Ellipse Name="KnobRing" Width="60" Height="60" Stroke="#FF6B1A" StrokeThickness="3">
<Ellipse.Fill><RadialGradientBrush GradientOrigin="0.35,0.3"><GradientStop Color="#4A4A52" Offset="0"/><GradientStop Color="#1A1A1F" Offset="0.7"/><GradientStop Color="#0E0E12" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
<Ellipse.Effect><DropShadowEffect Color="#FF6B1A" BlurRadius="10" ShadowDepth="0" Opacity="0.6"/></Ellipse.Effect>
</Ellipse>
<Image Name="KnobImg" Width="50" Height="50" HorizontalAlignment="Center" VerticalAlignment="Center"/><TextBlock Name="KnobBText" Text="B" FontSize="28" FontWeight="Black" Foreground="#FF6B1A" HorizontalAlignment="Center" VerticalAlignment="Center"/>
</Grid>
<StackPanel Grid.Column="1" VerticalAlignment="Center">
<TextBlock Name="TitleText" Text="BILLET AUDIO WORKS" FontSize="24" FontWeight="Black" Foreground="#FF6B1A" FontFamily="Arial Narrow" FontStretch="Condensed"/>
<TextBlock Text="VIDEO EDITOR  *  EDIT  *  COLOR  *  AUDIO  *  EXPORT" FontSize="11" FontWeight="Bold" Foreground="#AAAAAA"/>
<TextBlock Text="Auto-edit for Studio - beat cuts, anime effects, power grades. Safe mode: never touches Timeline 1." TextWrapping="Wrap" Foreground="#AAAAAA" FontSize="11"/>
</StackPanel>
<StackPanel Grid.Column="2" VerticalAlignment="Center" HorizontalAlignment="Right">
<ComboBox Name="SkinBoxHeader" Margin="0,0,0,6" Width="190" ToolTip="Skin: Gunmetal Orange (Skin 1 only in this build)"><ComboBoxItem IsSelected="True">Gunmetal Orange</ComboBoxItem></ComboBox>
<Border Name="BrainlessPill" BorderBrush="#FF6B1A" BorderThickness="1" CornerRadius="14" Padding="10,4" Margin="0,0,0,6" Background="#1A1A1F"><TextBlock Name="BrainlessPillText" Text="*  Brainless Mode" Foreground="#FF8A3D" FontWeight="Bold"/></Border>
<TextBlock Name="MeterText" Text="CPU -  *  GPU -  *  RAM -" Foreground="#AAAAAA" FontSize="11" HorizontalAlignment="Right" Margin="0,0,0,6"/>
<Button Name="HeaderExportBtn" Content="Export 4K  ->" Background="{StaticResource OrangeBrush}" Foreground="White" FontWeight="Black" Padding="14,6"/>
</StackPanel>
</Grid>
</Border>
<Grid Grid.Row="2">
<Grid.ColumnDefinitions><ColumnDefinition Width="300"/><ColumnDefinition Width="*"/><ColumnDefinition Width="300"/></Grid.ColumnDefinitions>
<Border Name="PanelLeft" Grid.Column="0" Style="{StaticResource PanelStyle}">
<ScrollViewer VerticalScrollBarVisibility="Auto">
<StackPanel>
<TextBlock Text="#  FOOTAGE  *  SETUP" Style="{StaticResource SectionHeader}"/><Border Style="{StaticResource SectionRule}"/>
<TextBlock Text="Studio project" Style="{StaticResource FieldLabel}"/><TextBox Name="ProjectBox" Text="Bay 8 Studio Miami" Background="#222228" Foreground="White"/>
<TextBlock Text="Source bin in Studio (or source folder in Standalone mode)" Style="{StaticResource FieldLabel}"/><TextBox Name="BinBox" Text="Bay8 Fx30" Background="#222228" Foreground="White"/>
<TextBlock Text="Source folder (Standalone mode only - local media files)" Style="{StaticResource FieldLabel}"/><TextBox Name="SourceDirBox" Text="" Background="#222228" Foreground="White"/>
<TextBlock Text="Mode / template - all 9" Style="{StaticResource FieldLabel}"/>
<ComboBox Name="ModeBox" Margin="0,2,0,8"><ComboBoxItem IsSelected="True">Social</ComboBoxItem><ComboBoxItem>Anime</ComboBoxItem><ComboBoxItem>Cruise</ComboBoxItem><ComboBoxItem>Birthday</ComboBoxItem><ComboBoxItem>David Martinez</ComboBoxItem><ComboBoxItem>Ichigo Kurosaki</ComboBoxItem><ComboBoxItem>Goku</ComboBoxItem><ComboBoxItem>Reggie Star</ComboBoxItem><ComboBoxItem>Megumi Fushiguro</ComboBoxItem></ComboBox>
<TextBlock Text="Character styles: David Martinez / Neon Overdrive . Ichigo Kurosaki / Moon Fang . Goku / Aura Blast (built first) . Megumi Fushiguro / Ten Shadows. They fall back to the Anime grade (and log it) if their preset file is missing - they never crash the run." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,4"/>
<TextBlock Text="Reggie Star IS a character style - JJK (Contractual Re-Creation / Paper Trick): paper-cream / sepia / ink-black grade (slope 1.08/1.06/1.00, sat 1.15), calm hold then a snap burst. Confirmed by Fast 2026-12-09 - NOT the TikTok editor; that format preset was dropped and deleted." TextWrapping="Wrap" Foreground="#2DD4E6" Margin="0,0,0,8"/>
<TextBlock Name="CountLabel" Text="How many clips?  10" FontWeight="Bold"/>
<Slider Name="CountSlider" Minimum="1" Maximum="50" Value="10" TickFrequency="1" IsSnapToTickEnabled="True" Margin="0,2,0,4"/>
<TextBlock Text="1 to 50 clips - you choose, not fixed at 10." Foreground="#AAAAAA" Margin="0,0,0,8"/>
<TextBlock Text="Clip length (seconds)" Style="{StaticResource FieldLabel}"/><TextBox Name="SecondsBox" Text="8" Background="#222228" Foreground="White"/>
<TextBlock Text="Song (optional - Three Step is the default for Bay 8)" Style="{StaticResource FieldLabel}"/><TextBox Name="SongBox" Text="" Background="#222228" Foreground="White"/>
<CheckBox Name="VerticalBox" Content="Vertical 1080x1920 for TikTok / Reels / Shorts (note: timeline resize returns success:false on 21.0.2.4 - manual Smart Reframe)" Margin="0,0,0,4"/>
<CheckBox Name="StandaloneBox" Content="Standalone (no Studio) - cut plan + EDL/CSV + export queue from local files, no MCP" Margin="0,0,0,4"/>
<CheckBox Name="FastBox" Content="Fast mode - GPU/CUDA + NVENC detect, smart proxies, background queue (speed report in the run log)" Margin="0,0,0,4"/>
<CheckBox Name="RamCacheBox" Content="RAM-disk cache (plan: point the cache at a RAM disk; the engine does not create one by itself)" Margin="0,0,0,4"/>
<CheckBox Name="BrainlessBox" Content="Brainless Mode - 3 panels only: Footage / Timeline / Preview" Margin="0,0,0,4"/>
<CheckBox Name="SchoolBox" Content="School Mode (FREE for schools / teachers / students) - simple + safe: teacher dashboard, assignments, certificates, no posting, social locked to teacher-approved list" Margin="0,0,0,4"/>
<CheckBox Name="TeachingBox" Content="Teaching Mode - plain-word explanations as it runs (ON by default in School Mode)" Margin="0,0,0,4"/>
<CheckBox Name="LowGfxBox" Content="Low Graphics Mode - flat UI, 540p preview, proxies always on, effect previews as stills (auto-on on weak hardware: no dedicated GPU / under 8 GB RAM / no CUDA)" Margin="0,0,0,4"/>
<GroupBox Name="SchoolGroup" Header="School Mode - classroom" Foreground="#EDEDEF" Margin="0,0,0,12" Visibility="Collapsed">
<StackPanel Margin="8">
<TextBlock Text="Student name (for the completion certificate)" Style="{StaticResource FieldLabel}"/><TextBox Name="StudentBox" Text="" Background="#222228" Foreground="White"/>
<TextBlock Text="Classroom assignment template" Style="{StaticResource FieldLabel}"/><ComboBox Name="AssignmentBox" Margin="0,2,0,8"><ComboBoxItem IsSelected="True">My First Edit</ComboBoxItem><ComboBoxItem>School News Clip</ComboBoxItem><ComboBoxItem>Science Video</ComboBoxItem></ComboBox>
<TextBlock Text="Safe mode is ON in School Mode: no posting to social, and the Social browser below only shows teacher-approved profiles/trends (presets/school/teacher-approved.json). Teaching Mode explains every step in plain words. One installer installs a whole lab - no per-seat key." TextWrapping="Wrap" Foreground="#AAAAAA"/>
</StackPanel>
</GroupBox>
<TextBlock Text="Skin - same 3 panels, same shortcuts, only the look changes" Style="{StaticResource FieldLabel}"/><ComboBox Name="SkinBox" Margin="0,2,0,8"><ComboBoxItem IsSelected="True">Gunmetal Orange</ComboBoxItem></ComboBox>
<Button Name="SkinPreviewBtn" Content="Preview this skin (opens the skin render)" Margin="0,0,0,8" Padding="6,4"/>
<TextBlock Text="Skin 1 Gunmetal Orange (Look A, default) - the only skin in this build, built out of the 3D parts. Note: the @studiobeats profile and studio footage in the skin mockups are PLACEHOLDERS, not Fast's real profile/footage. Note: the footer keys printed on the Skin 3 render are a generated-image error - the real shortcut is hover/click + ~ fullscreen, Ctrl+~ second monitor; the render's footer keys are never used." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,8"/>
<TextBlock Text="3D Parts Library folder (PERMANENT rule - reuse library parts first, do not rebuild a part when a library part will do)" Style="{StaticResource FieldLabel}"/><TextBox Name="PartsLibBox" Text="C:\Rap Tyght\AI\3D Library" Background="#222228" Foreground="White"/>
<TextBlock Text="Default is Fast's confirmed library: C:\Rap Tyght\AI\3D Library (Engine parts / Blender_Ready_Assets / Skins and faceplates / Worlds). The editor checks that folder first for each exploded part, then falls back to the bundled branding assets. Saved to parts-library.json when you run." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,8"/>
<Button Name="ExplodedBtn" Content="Exploded View - see the editor taken apart (3D, Look A)" Margin="0,0,0,8" Padding="6,4"/>
<GroupBox Name="ExplodedGroup" Header="Exploded View - Billet Quick Editor, taken apart (Look A gunmetal orange)" Foreground="#EDEDEF" Margin="0,0,0,12" Visibility="Collapsed">
<StackPanel Margin="8">
<TextBlock Text="Rendered / image-based exploded diagram - NOT a real-time 3D engine. The diagram is the existing look-v4 exploded render (branding/look-v4/*3d-explo*.webp). No new 3D parts were made for this - every part below reuses an asset that already exists." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,6"/>
<TextBlock Text="1 - Top panel (header bar, Billet wordmark, gunmetal orange trim) - Look A, approved" TextWrapping="Wrap"/>
<TextBlock Text="2 - Dial 1: Cut  -  Dial 2: Grade  -  Dial 3: Sound - the APPROVED knob-B dial (3D B in the dial), boost-controller knobs as the effect-control style" TextWrapping="Wrap"/>
<TextBlock Text="3 - Timeline track (the useful centre panel - clips on the beat) - Scope meters as waveform/beat meters, waveform icon" TextWrapping="Wrap"/>
<TextBlock Text="4 - Preview screen (live preview; a still in Low Graphics Mode) - look-v3 smart UI / look-v4 school-mode render" TextWrapping="Wrap"/>
<TextBlock Text="5 - Base plate (brushed gunmetal, Billet dial icon) - hypercar engine parts + transmission-diagnostics screens" TextWrapping="Wrap"/>
<TextBlock Text="6 - Screws x4 (corner screws - the hardware-plugin detail) - bolt icon" TextWrapping="Wrap"/>
<Button Name="OpenExplodedBtn" Content="Open the exploded render (look-v4)" Margin="0,8,0,0" Padding="6,4"/>
</StackPanel>
</GroupBox>
<Button Name="SecretBtn" Content="...  Pro / secret menu" Margin="0,0,0,8" Padding="6,4"/>
<Button Name="ShortcutsBtn" Content="Keyboard Shortcuts...  (Ctrl+,) - see, change, presets: Billet / Premiere / Studio / Final Cut / After Effects / Vegas / CapCut" Margin="0,0,0,8" Padding="6,4"/>
<Button Name="HelpBtn" Content="Help - Instruction Manual  (F1 / Ctrl+H) - step-by-step, with pictures, shortcuts right in it" Margin="0,0,0,4" Padding="6,4"/>
<CheckBox Name="TooltipsBox" Content="Show tooltips - little hints when you hover over a button (ON by default, turn off if they get in the way)" IsChecked="True" Margin="0,0,0,8"/>
<CheckBox Name="DryRunBox" Content="Dry run first - write the cut plan only, don't touch Studio yet" IsChecked="True" Margin="0,0,0,12"/>
</StackPanel>
</ScrollViewer>
</Border>
<Border Name="PanelCentre" Grid.Column="1" Style="{StaticResource PanelStyle}">
<ScrollViewer VerticalScrollBarVisibility="Auto">
<StackPanel>
<TextBlock Text=">  PREVIEW  *  TIMELINE  *  BRAINLESS MODE" Style="{StaticResource SectionHeader}"/><Border Style="{StaticResource SectionRule}"/>
<Border Name="PreviewBox" Background="#000000" BorderBrush="#FF6B1A" BorderThickness="2" CornerRadius="8" Height="150" Margin="0,0,0,10">
<Grid>
<TextBlock Text="PREVIEW - your cut plays here after Build" Foreground="#AAAAAA" HorizontalAlignment="Center" VerticalAlignment="Center" TextWrapping="Wrap" TextAlignment="Center"/>
<Border Name="BestMomentBadge" BorderBrush="#FF6B1A" BorderThickness="1" CornerRadius="4" Padding="6,2" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="8" Background="#1A1A1F"><TextBlock Name="BestMomentText" Text="*  AI BEST MOMENT" Foreground="#FF8A3D" FontWeight="Bold" FontSize="11"/></Border>
<TextBlock Name="PreviewTimeText" Text="00:00:00 / 00:00:00" Foreground="#FF8A3D" FontWeight="Bold" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="10,0,0,8"/>
</Grid>
</Border>
<Border Background="#1A1A1F" BorderBrush="#33333A" BorderThickness="1" CornerRadius="8" Padding="10" Margin="0,0,0,10">
<StackPanel>
<TextBlock Text="TIMELINE  -  Snap: On  *  Beat Sync: ON  *  AI Cuts: -" FontWeight="Black" Foreground="White"/>
<Canvas Height="64" Margin="0,6,0,2">
<Polyline Name="WaveformPolyline" Points="0,32 12,20 24,44 36,14 48,38 60,26 72,48 84,18 96,36 108,24 120,46 132,12 144,34 156,28 168,44 180,16 192,38 204,26 216,48 228,20 240,36 252,24 264,44 276,14 288,38 300,28 312,46 324,18 336,34 348,26 360,44 372,12 384,36 396,24 408,48 420,20 432,38 444,28 456,44 468,16 480,34 492,26 504,44 516,18 528,32" Stroke="#FF6B1A" StrokeThickness="2"/>
<Line X1="0" Y1="32" X2="528" Y2="32" Stroke="#33333A" StrokeThickness="1"/>
</Canvas>
<TextBlock Name="CutLabelsText" Text="*  CUT 01          *  CUT 02          *  CUT 03" Foreground="#FF8A3D" FontSize="11"/>
<TextBlock Text="V1  Video" Foreground="#AAAAAA" FontSize="11"/><TextBlock Text="A1  Audio" Foreground="#AAAAAA" FontSize="11"/>
</StackPanel>
</Border>
<Grid Margin="0,0,0,10">
<Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<StackPanel Grid.Column="0" HorizontalAlignment="Center"><Grid Width="58" Height="58"><Ellipse Name="KnobRing1" Width="56" Height="56" Stroke="#FF6B1A" StrokeThickness="3"><Ellipse.Fill><RadialGradientBrush GradientOrigin="0.35,0.3"><GradientStop Color="#4A4A52" Offset="0"/><GradientStop Color="#1A1A1F" Offset="0.7"/><GradientStop Color="#0E0E12" Offset="1"/></RadialGradientBrush></Ellipse.Fill></Ellipse><Rectangle Name="KnobInd1" Width="3" Height="12" Fill="#FF6B1A" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,4,0,0"/><Image Name="KnobImg1" Width="50" Height="50" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid><TextBlock Text="CUT" Foreground="#AAAAAA" FontWeight="Bold" HorizontalAlignment="Center"/></StackPanel>
<StackPanel Grid.Column="1" HorizontalAlignment="Center"><Grid Width="58" Height="58"><Ellipse Name="KnobRing2" Width="56" Height="56" Stroke="#FF6B1A" StrokeThickness="3"><Ellipse.Fill><RadialGradientBrush GradientOrigin="0.35,0.3"><GradientStop Color="#4A4A52" Offset="0"/><GradientStop Color="#1A1A1F" Offset="0.7"/><GradientStop Color="#0E0E12" Offset="1"/></RadialGradientBrush></Ellipse.Fill></Ellipse><Rectangle Name="KnobInd2" Width="3" Height="12" Fill="#FF6B1A" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,4,0,0"/><Image Name="KnobImg2" Width="50" Height="50" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid><TextBlock Text="GRADE" Foreground="#AAAAAA" FontWeight="Bold" HorizontalAlignment="Center"/></StackPanel>
<StackPanel Grid.Column="2" HorizontalAlignment="Center"><Grid Width="58" Height="58"><Ellipse Name="KnobRing3" Width="56" Height="56" Stroke="#FF6B1A" StrokeThickness="3"><Ellipse.Fill><RadialGradientBrush GradientOrigin="0.35,0.3"><GradientStop Color="#4A4A52" Offset="0"/><GradientStop Color="#1A1A1F" Offset="0.7"/><GradientStop Color="#0E0E12" Offset="1"/></RadialGradientBrush></Ellipse.Fill></Ellipse><Rectangle Name="KnobInd3" Width="3" Height="12" Fill="#FF6B1A" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,4,0,0"/><Image Name="KnobImg3" Width="50" Height="50" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid><TextBlock Text="SOUND" Foreground="#AAAAAA" FontWeight="Bold" HorizontalAlignment="Center"/></StackPanel>
<Border Name="HookScoreBorder" Grid.Column="3" BorderBrush="#FF6B1A" BorderThickness="1" CornerRadius="8" Background="#1A1A1F" Padding="8" HorizontalAlignment="Stretch"><StackPanel HorizontalAlignment="Center"><TextBlock Name="HookScoreLabel" Text="AI HOOK SCORE" Foreground="#FF8A3D" FontWeight="Bold" FontSize="11" HorizontalAlignment="Center"/><TextBlock Name="HookScoreText" Text="-" FontSize="32" FontWeight="Black" Foreground="#FF6B1A" HorizontalAlignment="Center"/><TextBlock Text="Build My Edit to score the hook" Foreground="#AAAAAA" FontSize="10" TextWrapping="Wrap" TextAlignment="Center"/></StackPanel></Border>
</Grid>
<Grid Margin="0,0,0,10">
<Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<Border Name="ChipZoomPunch" Grid.Column="0" BorderBrush="#FF6B1A" BorderThickness="1" CornerRadius="6" Background="#1E1E24" Padding="6" Margin="2"><TextBlock Text="* Zoom Punch" Foreground="White" FontWeight="Bold" HorizontalAlignment="Center"/></Border>
<Border Grid.Column="1" BorderBrush="#33333A" BorderThickness="1" CornerRadius="6" Background="#1E1E24" Padding="6" Margin="2"><TextBlock Text="Shake" Foreground="White" FontWeight="Bold" HorizontalAlignment="Center"/></Border>
<Border Grid.Column="2" BorderBrush="#33333A" BorderThickness="1" CornerRadius="6" Background="#1E1E24" Padding="6" Margin="2"><TextBlock Text="Flash" Foreground="White" FontWeight="Bold" HorizontalAlignment="Center"/></Border>
<Border Grid.Column="3" BorderBrush="#33333A" BorderThickness="1" CornerRadius="6" Background="#1E1E24" Padding="6" Margin="2"><TextBlock Text="Glitch" Foreground="White" FontWeight="Bold" HorizontalAlignment="Center"/></Border>
</Grid>
<Button Name="RunBtn" Content="Build my edit  (M)" Height="44" Background="{StaticResource OrangeBrush}" Foreground="White" FontWeight="Black" FontSize="15" Margin="0,0,0,8">
<Button.Effect><DropShadowEffect Color="#FF6B1A" BlurRadius="14" ShadowDepth="0" Opacity="0.55"/></Button.Effect>
</Button>
<TextBlock Text="One-click fixes - every forum hate, one button, one key:" FontWeight="Bold" Margin="0,4,0,4"/>
<UniformGrid Name="HateGrid" Columns="4" Margin="0,0,0,8">
<Button Name="BtnG" Tag="G" Content="Find Good Bits (G)" Margin="2" Padding="6,4"/>
<Button Name="BtnO" Tag="O" Content="Clean Up (O)" Margin="2" Padding="6,4"/>
<Button Name="BtnS" Tag="S" Content="Sync Audio (S)" Margin="2" Padding="6,4"/>
<Button Name="BtnT" Tag="T" Content="Tighten It (T)" Margin="2" Padding="6,4"/>
<Button Name="BtnC" Tag="C" Content="Captions (C)" Margin="2" Padding="6,4"/>
<Button Name="BtnF" Tag="F" Content="Find My Song (F)" Margin="2" Padding="6,4"/>
<Button Name="BtnA" Tag="A" Content="Fix My Audio (A)" Margin="2" Padding="6,4"/>
<Button Name="BtnV" Tag="V" Content="Vertical (V)" Margin="2" Padding="6,4"/>
<Button Name="BtnE" Tag="E" Content="Export All (E)" Margin="2" Padding="6,4"/>
<Button Name="BtnR" Tag="R" Content="Find My Media (R)" Margin="2" Padding="6,4"/>
<Button Name="BtnN" Tag="N" Content="New Version (N)" Margin="2" Padding="6,4"/>
<Button Name="BtnP" Tag="P" Content="Post Pack (P)" Margin="2" Padding="6,4"/>
<Button Name="BtnB" Tag="B" Content="Beat Cut (B)" Margin="2" Padding="6,4"/>
</UniformGrid>
<TextBlock Text="Honest note: several of these are PLANS in the engine (best-effort / manual step inside Studio) - the run log and cut-plan.json say which ones, and never claim a step worked when it did not." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,12"/>
<GroupBox Name="BrainlessGroup" Header="Brainless Mode - 3 panels only" Foreground="#EDEDEF" Margin="0,0,0,12" Visibility="Collapsed">
<Grid Name="BrainlessGrid" Margin="8">
<Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="2*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<Border Name="FootagePanel" Grid.Column="0" Background="#1A1A20" BorderBrush="#33333A" BorderThickness="1" Margin="4" Padding="8"><StackPanel><TextBlock Name="FootageHeaderText" Text="FOOTAGE" FontWeight="Bold" Foreground="#FF6B1A"/><TextBlock Text="Your bin / source clips. Pick a clip, it lands on the timeline." TextWrapping="Wrap" Foreground="#AAAAAA"/></StackPanel></Border>
<Border Name="TimelinePanel" Grid.Column="1" Background="#1A1A20" BorderBrush="#FF6B1A" BorderThickness="1" Margin="4" Padding="8"><StackPanel><TextBlock Name="TimelineHeaderText" Text="TIMELINE  -  PREVIEW" FontWeight="Bold" Foreground="#FF6B1A"/><TextBlock Text="The useful centre panel: your cut + preview, side by side. Hover here and press ~ to make it fullscreen, Ctrl+~ for the second monitor." TextWrapping="Wrap" Foreground="#AAAAAA"/></StackPanel></Border>
<Border Name="PreviewPanel" Grid.Column="2" Background="#1A1A20" BorderBrush="#33333A" BorderThickness="1" Margin="4" Padding="8"><StackPanel><TextBlock Name="PreviewHeaderText" Text="PREVIEW" FontWeight="Bold" Foreground="#FF6B1A"/><TextBlock Text="What it looks like. Grade, captions, safe zones." TextWrapping="Wrap" Foreground="#AAAAAA"/></StackPanel></Border>
</Grid>
</GroupBox>
<TextBlock Name="StatusText" Text="" TextWrapping="Wrap" Margin="0,10,0,0" Foreground="#2DD4E6"/>
<TextBlock Text="SHORTCUTS - M Make My Edit . G Find Good Bits . O Clean Up . S Sync Audio . T Tighten It . C Captions . F Find My Song . A Fix My Audio . V Vertical . E Export All . R Find My Media . N New Version . P Post Pack . B Beat Cut . ~ Fullscreen panel (hover/click it first) . Ctrl+~ Second monitor . Ctrl+Shift+K KILL SWITCH (kill all Billet, restart clean - never touches Studio)" TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,10,0,0"/>
<TextBlock Text="Verified live on Studio 21.2.1.7: speed, fades, transitions, Fusion comps and animated Fusion zoom all work through the bridge. Inspector keyframes are still closed by the Studio scripting API, so animated zoom uses the Fusion path. Grades are applied per tool return - verify with a gallery still. Nothing is 100% un-reverse-engineerable: presets are checksum-verified (SHA256 manifest), which makes tampering detectable - not unbreakable." TextWrapping="Wrap" Foreground="#888888" Margin="0,10,0,0"/>
</StackPanel>
</ScrollViewer>
</Border>
<Border Name="PanelRight" Grid.Column="2" Style="{StaticResource PanelStyle}">
<ScrollViewer VerticalScrollBarVisibility="Auto">
<StackPanel>
<TextBlock Text="(o)  SOCIAL BROWSER  *  TIKTOK" Style="{StaticResource SectionHeader}"/><Border Style="{StaticResource SectionRule}"/>
<GroupBox Name="SocialGroup" Header="Social - browse + plan (no login)" Foreground="#EDEDEF" Margin="0,0,0,12">
<StackPanel Margin="8">
<TextBlock Text="Browse your profiles next to the timeline. Browse + plan + export only - do NOT log into social accounts from this GUI. Posting is via the export / post-pack plan." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,6"/>
<TextBlock Text="The browser starts EMPTY - it only loads a site when you click TikTok / Instagram / YouTube below. If a site ever loops script-error pop-ups, press Stop Browser (or Close Browser) - that stops it at once, no pop-up loop." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,6"/>
<StackPanel Orientation="Horizontal" Margin="0,0,0,6">
<Button Name="TikTokBtn" Content="TikTok" Margin="0,0,6,0" Padding="10,4" Background="#FF6B1A" Foreground="White" FontWeight="Bold"/>
<Button Name="InstagramBtn" Content="Instagram" Margin="0,0,6,0" Padding="10,4" Background="#222228" Foreground="White"/>
<Button Name="YouTubeBtn" Content="YouTube" Margin="0,0,6,0" Padding="10,4" Background="#222228" Foreground="White"/>
<Button Name="OpenBrowserBtn" Content="Open in browser" Padding="10,4" Background="#222228" Foreground="White"/>
</StackPanel>
<StackPanel Orientation="Horizontal" Margin="0,0,0,6">
<Button Name="StopBrowserBtn" Content="Stop Browser" Margin="0,0,6,0" Padding="10,4" Background="#222228" Foreground="White"/>
<Button Name="CloseBrowserBtn" Content="Close Browser (Ctrl+Shift+B)" Margin="0,0,6,0" Padding="10,4" Background="#222228" Foreground="White"/>
<Button Name="ShowBrowserBtn" Content="Show Browser" Margin="0,0,6,0" Padding="10,4" Visibility="Collapsed" Background="#222228" Foreground="White"/>
<Button Name="WebView2Btn" Content="WebView2 runtime - check / get it" Padding="10,4" Background="#222228" Foreground="White"/>
</StackPanel>
<CheckBox Name="ScriptErrorsBox" Content="Hide script errors (recommended - stops TikTok / site pop-ups)" IsChecked="True" Margin="0,0,0,6"/>
<TextBlock Name="WebView2Text" Text="Browser: built-in viewer. Script errors are hidden by default." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,0,0,6"/>
<WebBrowser Name="SocialBrowser" Height="220"/>
<TextBlock Text="Trending sounds (starter list - check the live trending page in the browser for the real list):" Margin="0,8,0,2"/>
<ListBox Name="TrendingBox" Background="#222228" Foreground="White" Height="64">
<ListBoxItem>Three Step - Fast Ray (your track, ~114 BPM)</ListBoxItem>
<ListBoxItem>TikTok Creative Center &gt; Trending sounds (live - open in browser)</ListBoxItem>
<ListBoxItem>Instagram Reels trending audio (live - open in browser)</ListBoxItem>
</ListBox>
</StackPanel>
</GroupBox>
<Border Name="PostToBorder" BorderBrush="#FF6B1A" BorderThickness="1" CornerRadius="8" Background="#1A1A1F" Padding="10" Margin="0,0,0,10"><StackPanel><TextBlock Text="POST TO" FontWeight="Black" Foreground="White"/><TextBlock Text="TikTok  *  Instagram  *  YouTube Shorts - via Export All / Post Pack (P). No login in this window." TextWrapping="Wrap" Foreground="#AAAAAA"/></StackPanel></Border>
</StackPanel>
</ScrollViewer>
</Border>
</Grid>
<Border Name="FooterPanel" Grid.Row="3" Background="{StaticResource GunmetalBrush}" BorderBrush="#3A3A42" BorderThickness="1" CornerRadius="8" Margin="6,8,6,0" Padding="10,6">
<Grid>
<Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<TextBlock Name="FooterTimeText" Grid.Column="0" Text="00:00:00 / 00:00:00  *  24fps  *  1920x1080" Foreground="#FF8A3D" FontWeight="Bold" VerticalAlignment="Center"/>
<TextBlock Grid.Column="1" Text="|&lt;&lt;    &lt;&lt;    &gt;    &gt;&gt;|" Foreground="#EDEDEF" FontSize="16" HorizontalAlignment="Center" VerticalAlignment="Center"/>
<TextBlock Grid.Column="2" Text="hover + ~ fullscreen   |   Ctrl+~ second monitor" Foreground="#AAAAAA" HorizontalAlignment="Right" VerticalAlignment="Center"/>
</Grid>
</Border>
</Grid>
</Window>

"@
$reader = New-Object System.Xml.XmlNodeReader $xaml
$win = [Windows.Markup.XamlReader]::Load($reader)
$slider = $win.FindName('CountSlider'); $label = $win.FindName('CountLabel')
$slider.Add_ValueChanged({ $label.Text = "How many clips?  $([int]$slider.Value)" })

function Find-Python {
    foreach ($c in @("$env:LOCALAPPDATA\Programs\Python\Python312\python.exe", "C:\Python315\python.exe")) { if (Test-Path $c) { return $c } }
    $p = (Get-Command python -ErrorAction SilentlyContinue).Source; if ($p) { return $p }
    $p = (Get-Command py -ErrorAction SilentlyContinue).Source; if ($p) { return "$p -3" }
    return $null
}
function Get-EditorJob($action) {
    $mode = ($win.FindName('ModeBox').SelectedItem.Content)
    return @{
        project = $win.FindName('ProjectBox').Text; bin = $win.FindName('BinBox').Text
        source_dir = $win.FindName('SourceDirBox').Text
        mode = $mode; clip_count = [int]$slider.Value
        clip_seconds = $win.FindName('SecondsBox').Text; song = $win.FindName('SongBox').Text
        vertical = $win.FindName('VerticalBox').IsChecked
        standalone = $win.FindName('StandaloneBox').IsChecked
        fast = $win.FindName('FastBox').IsChecked; ram_cache = $win.FindName('RamCacheBox').IsChecked
        school_mode = $win.FindName('SchoolBox').IsChecked
        teaching_mode = $win.FindName('TeachingBox').IsChecked
        low_graphics = $win.FindName('LowGfxBox').IsChecked
        student = $win.FindName('StudentBox').Text
        assignment = ($win.FindName('AssignmentBox').SelectedItem.Content)
        parts_library = $win.FindName('PartsLibBox').Text
        skin = ($win.FindName('SkinBox').SelectedItem.Content)
        action = $action
        out_dir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor\output'
    }
}
function Invoke-Engine($action) {
    $job = Get-EditorJob $action
    $n = 1; while (Test-Path (Join-Path $jobsDir ("job-{0:D3}.json" -f $n))) { $n++ }
    $jobFile = Join-Path $jobsDir ("job-{0:D3}.json" -f $n)
    $job | ConvertTo-Json | Out-File $jobFile -Encoding utf8
    $py = Join-Path $editorDir 'BilletQuickEditor-Engine.py'
    $pyExe = Find-Python
    if (-not $pyExe) { $win.FindName('StatusText').Text = 'Python not found. Install Python 3.10+ or run the Billet Quick Editor installer again.'; return }
    $args = "`"$py`" --job `"$jobFile`" --action $action"
    if ($win.FindName('DryRunBox').IsChecked) { $args += ' --dry-run' }
    if ($win.FindName('StandaloneBox').IsChecked) { $args += ' --standalone' }
    if ($win.FindName('FastBox').IsChecked) { $args += ' --fast' }
    if ($win.FindName('RamCacheBox').IsChecked) { $args += ' --ram-cache' }
    if ($win.FindName('SchoolBox').IsChecked) { $args += ' --school-mode' }
    if ($win.FindName('TeachingBox').IsChecked) { $args += ' --teaching-mode' }
    if ($win.FindName('LowGfxBox').IsChecked) { $args += ' --low-graphics' }
    $student = $win.FindName('StudentBox').Text
    if ($student) { $args += " --student `"$student`"" }
    if ($win.FindName('SchoolBox').IsChecked) { $args += " --assignment `"$($win.FindName('AssignmentBox').SelectedItem.Content)`"" }
    # 3D Parts Library (permanent rule): save the path so the engine (and the
    # next run) uses it; the engine checks the library first per part.
    $plib = $win.FindName('PartsLibBox').Text
    if ($plib) {
        @{ path = $plib } | ConvertTo-Json | Out-File (Join-Path $editorDir 'parts-library.json') -Encoding utf8
        $args += " --parts-library `"$plib`""
    }
    # Skin: save the choice (skin.json) and tell the engine, so the run log
    # and cut-plan.json record which skin was active.
    $skinName = $win.FindName('SkinBox').SelectedItem.Content
    if ($skinName) {
        @{ skin = "$skinName" } | ConvertTo-Json | Out-File (Join-Path $editorDir 'skin.json') -Encoding utf8
        $args += " --skin `"$skinName`""
    }
    $win.FindName('StatusText').Text = "Running engine (action $action, $($job.clip_count) clips, $($job.mode))... job saved to $jobFile"
    Start-Process $pyExe -ArgumentList $args -Wait -NoNewWindow
    $win.FindName('StatusText').Text = "Done (action $action). Job: $jobFile - check the output folder for cut-plan.json, cut-plan.edl/.csv, export-queue.json, post-pack.json and billet-quick-editor-run.log. No render was started."
}
$win.FindName('RunBtn').Add_Click({ Invoke-Engine 'M' })
$win.FindName('HeaderExportBtn').Add_Click({ Invoke-Engine 'E' })
foreach ($name in @('BtnG','BtnO','BtnS','BtnT','BtnC','BtnF','BtnA','BtnV','BtnE','BtnR','BtnN','BtnP','BtnB')) {
    $b = $win.FindName($name)
    $b.Add_Click({ param($s,$e) Invoke-Engine $s.Tag })
}
# School Mode toggle: Teaching ON by default, Brainless 3 panels shown,
# classroom group shown, Social panel LOCKED to teacher-approved only
# (buttons disabled - random browsing needs teacher approval).
$win.FindName('SchoolBox').Add_Click({
    $on = $win.FindName('SchoolBox').IsChecked
    if ($on) {
        $win.FindName('TeachingBox').IsChecked = $true
        $win.FindName('BrainlessBox').IsChecked = $true
        $win.FindName('BrainlessGroup').Visibility = 'Visible'
        $win.FindName('SchoolGroup').Visibility = 'Visible'
        foreach ($n in @('TikTokBtn','InstagramBtn','YouTubeBtn','OpenBrowserBtn')) { $win.FindName($n).IsEnabled = $false }
        $win.FindName('StatusText').Text = 'School Mode ON (FREE): simple + safe. Teaching Mode on, 3-panel Brainless view, no posting, Social browser locked to teacher-approved profiles/trends only (presets/school/teacher-approved.json). Low Graphics auto-on if this computer is weak.'
    } else {
        $win.FindName('SchoolGroup').Visibility = 'Collapsed'
        foreach ($n in @('TikTokBtn','InstagramBtn','YouTubeBtn','OpenBrowserBtn')) { $win.FindName($n).IsEnabled = $true }
        $win.FindName('StatusText').Text = 'School Mode OFF. Social browser unlocked (browse + plan only - still never logs in or posts with stored credentials).'
    }
})
# Low Graphics Mode toggle: flat UI note; the engine does the real work
# (540p preview, proxies always on, stills not live).
# v1.0.18 LOOK: Low Graphics Mode strips the orange glow (DropShadowEffect)
# from the header / Run / Kill buttons - flat panels, as the mode promises.
# Full Look A restores it. Never throws: a missing control is skipped.
function Set-LowGraphicsLook([bool]$on) {
    foreach ($n in @('HeaderPanel','RunBtn','KillBtn')) {
        $c = $win.FindName($n); if (-not $c) { continue }
        if ($on) { $c.Effect = $null } else {
            $e = New-Object System.Windows.Media.Effects.DropShadowEffect
            # v1.0.20: glow restores in the CURRENT skin accent, not hard-coded orange.
            $glowColor = '#FF6B1A'; if ($script:skinCurrent -and $script:skins[$script:skinCurrent]) { $glowColor = $script:skins[$script:skinCurrent].Accent }
            $e.Color = $glowColor; $e.BlurRadius = 14; $e.ShadowDepth = 0; $e.Opacity = 0.45
            if ($n -eq 'KillBtn') { $e.Color = '#FF2020'; $e.Opacity = 0.5 }
            $c.Effect = $e
        }
    }
}
$win.FindName('LowGfxBox').Add_Click({
    $on = [bool]$win.FindName('LowGfxBox').IsChecked
    Set-LowGraphicsLook $on
    if ($on) { $win.FindName('StatusText').Text = 'Low Graphics Mode ON: flat panels, no 3D glow, 540p preview, proxies always on, effect previews as stills. Still the fast path for old computers.' }
    else { $win.FindName('StatusText').Text = 'Low Graphics Mode OFF: full Look A 3D UI.' }
})
# Exploded View: show/hide the rendered exploded diagram parts list.
$win.FindName('ExplodedBtn').Add_Click({
    $g = $win.FindName('ExplodedGroup')
    if ($g.Visibility -eq 'Visible') { $g.Visibility = 'Collapsed' }
    else { $g.Visibility = 'Visible'; $win.FindName('StatusText').Text = 'Exploded View: the editor taken apart into 8 labelled parts (Look A gunmetal orange). Rendered / image-based diagram from the existing look-v4 render - not a real-time 3D engine. No new 3D parts were made; every part reuses an asset that already exists.' }
})
# Open the exploded render (look-v4, made by the parent agent - not regenerated).
$win.FindName('OpenExplodedBtn').Add_Click({
    $img = Get-ChildItem (Join-Path $editorDir 'branding\look-v4\*3d-explo*.webp') -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($img) { Start-Process $img.FullName; $win.FindName('StatusText').Text = "Opened exploded render: $($img.Name)" }
    else { $win.FindName('StatusText').Text = 'Exploded render not found in branding\look-v4\ - reinstall or check the branding folder.' }
})
# Secret menu (Pro unlock): Pro is unlocked by the Billet license file
# next to the editor - never by a price typed in code. Pro is paid;
# pricing is to be confirmed by Fast.
$win.FindName('SecretBtn').Add_Click({
    $lic = Join-Path $editorDir 'BilletAudioWorks-License.txt'
    if (Test-Path $lic) {
        $win.FindName('StatusText').Text = 'Secret menu - PRO UNLOCKED (BilletAudioWorks-License.txt found next to the editor). Pro features: everything in this build, plus priority support. No key is shown here, ever.'
    } else {
        $win.FindName('StatusText').Text = 'Secret menu - Pro is LOCKED. Pro is paid (pricing to be confirmed by Fast). To unlock: place your BilletAudioWorks-License.txt next to the editor and press this button again. School Mode stays FREE either way.'
    }
})
# KILL SWITCH (permanent rule, ALL Billet software): one button + one key,
# always visible. Launches the standalone kill script detached, then this
# GUI closes itself gracefully - the script waits 2s, kills every Billet
# process (editor / MCP tray / MCP server / engine), verifies they are
# gone, and restarts ONE editor cleanly. NEVER kills Resolve.exe.
# Works even when this UI is frozen: Start Menu > Billet Kill Switch,
# or the tray right-click menu, or run Billet-Kill-Switch.ps1 directly.
function Invoke-KillSwitch {
    $ks = Join-Path $editorDir 'Billet-Kill-Switch.ps1'
    if (-not (Test-Path $ks)) {
        $win.FindName('StatusText').Text = 'Kill Switch script not found next to the editor (Billet-Kill-Switch.ps1). Reinstall the Billet Quick Editor.'
        return
    }
    $win.FindName('StatusText').Text = 'KILL SWITCH: killing all Billet processes, then restarting ONE editor cleanly. Studio itself is NEVER touched.'
    Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$ks`""
    $win.Close()
}
$win.FindName('KillBtn').Add_Click({ Invoke-KillSwitch })
# SWITCHABLE SKINS (4, existing renders only): same 3 panels, same
# shortcuts, only the look changes. Apply-Skin recolors the live GUI
# (title, Run button, centre-panel border, window background).
# Old skin names (pre-v1.0.9) map to the clean v3 names, so a saved
# skin.json / registry Skin from an earlier build still works.
# v1.0.19: full skin tables, matched to the skins-v3 renders. Bunker Dark is
# PURPLE in its render (#A78BFA violet, dark purple-black panels) - the old
# #E8A04C orange-gold made it look like a dim Gunmetal Orange. Blueprint Cyan
# in its render is bright steel blue, not dark navy - panel brightened to
# #173A5E. Carbon Gold accent is the render gold #D4AF37. Accent2 = light
# accent, AccentDark = dark accent, Hdr1/Hdr2 = header gradient.
$script:skins = @{
    'Gunmetal Orange' = @{ Accent = '#FF6B1A'; Accent2 = '#FF8A3D'; AccentDark = '#D94E00'; Bg = '#0E0E12'; Panel = '#1C1C22'; Hdr1 = '#2E2E35'; Hdr2 = '#121215'; Num = 1; PanelTex = 'skin1-panel.png'; KnobImg = 'knob-1.png'; HeaderFrame = 'skin1-header.png'; LeftFrame = 'skin1-left.png'; CentreFrame = 'skin1-centre.png'; RightFrame = 'skin1-right.png'; FooterFrame = 'skin1-footer.png'; GaugeImg = 'gauge-1.png' }
    # v1.0.25: SKIN 1 ONLY. Carbon Gold / Blueprint Cyan / Bunker Dark are NOT
    # built yet (Fast 2026-12-10). Any saved old skin name maps to Gunmetal
    # Orange in Apply-Skin below - the GUI never shows a half-built skin.
}
function Convert-SkinColor($hex) { return [System.Windows.Media.ColorConverter]::ConvertFromString($hex) }
# v1.0.22 LOOK - baked textures: the v3 renders are brushed metal /
# carbon fibre / riveted steel + 3D knobs, not flat gradients. WPF cannot
# do true 3D bevels, so the look is baked once into PNGs (branding/
# skin-textures/, generated by generate-skin-textures.py; Blender renders
# replace the knob faces when Billet-Parts-Blender.py has run on the
# tower - see branding/skin-textures/README.md) and applied here as
# tiled ImageBrush panel backgrounds + knob-face Images. Any missing file
# is skipped silently - gradients stay as the fallback.
function Write-SkinTextureLog($msg) {
    # v1.0.24: textures must never fail silently again - every load is
    # logged here, so a flat panel on the tower can be diagnosed from
    # this file instead of guessed at. Never throws.
    try { "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg" | Add-Content -Path (Join-Path $editorDir 'skin-textures.log') -Encoding Ascii -ErrorAction SilentlyContinue } catch { }
}
function Set-SkinTextures($s) {
    # v1.0.24: fresh ImageBrush per panel (the old code shared ONE brush
    # across all 3 panels + header), header uses Stretch (one image across
    # the header, not tiled), every step logged. A missing file leaves the
    # flat colour fallback from Apply-Skin in place - the GUI never blanks.
        $texDir = Join-Path $editorDir 'branding\skin-textures'
    # v1.0.25 BUILT FROM 3D PARTS: each panel gets its OWN full frame render
    # (assembled Panel plates + corner Bolts + Meter glow strip, rendered in
    # Blender at the panel's exact pixel size), applied STRETCHED, never tiled.
    # Tiling is what made the old look flat. A missing frame leaves the flat
    # colour fallback and logs it - never a blank panel, never silent.
    $frames = @{ 'PanelLeft' = $s.LeftFrame; 'PanelCentre' = $s.CentreFrame; 'PanelRight' = $s.RightFrame }
    foreach ($n in @('PanelLeft', 'PanelCentre', 'PanelRight')) {
        $c = $win.FindName($n); if (-not $c) { Write-SkinTextureLog "SKIN $($s.Num) frame $n NOT FOUND in XAML"; continue }
        $f = $frames[$n]; $p = Join-Path $texDir $f
        if (-not $f -or -not (Test-Path $p)) { Write-SkinTextureLog "SKIN $($s.Num) frame MISSING: $p - flat colour fallback"; continue }
        try {
            $bi = New-Object System.Windows.Media.Imaging.BitmapImage
            $bi.BeginInit(); $bi.UriSource = [System.Uri]::new($p); $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $bi.Freeze()
            $brush = New-Object System.Windows.Media.ImageBrush
            $brush.ImageSource = $bi; $brush.Stretch = 'Fill'
            $c.Background = $brush
            Write-SkinTextureLog "SKIN $($s.Num) frame OK: $f ($((Get-Item $p).Length) bytes) applied to $n (Stretch, not tiled)"
        } catch { Write-SkinTextureLog "SKIN $($s.Num) frame FAILED: $f - $($_.Exception.Message)" }
    }
    # Header: its own wide frame render (with the real 3D Knob at the left),
    # STRETCHED - never the panel tile, whose screws blew up into giant white
    # blobs across the header in v1.0.24 (tower screenshot 2026-12-10).
    $hp2 = $win.FindName('HeaderPanel')
    if ($hp2 -and $s.HeaderFrame) {
        $p = Join-Path $texDir $s.HeaderFrame
        if (Test-Path $p) {
            try {
                $bi = New-Object System.Windows.Media.Imaging.BitmapImage
                $bi.BeginInit(); $bi.UriSource = [System.Uri]::new($p); $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $bi.Freeze()
                $hbrush = New-Object System.Windows.Media.ImageBrush
                $hbrush.ImageSource = $bi; $hbrush.Stretch = 'Fill'
                $hp2.Background = $hbrush
                Write-SkinTextureLog "SKIN $($s.Num) header frame OK: $($s.HeaderFrame) ($((Get-Item $p).Length) bytes)"
            } catch { Write-SkinTextureLog "SKIN $($s.Num) header frame FAILED: $($s.HeaderFrame) - $($_.Exception.Message)" }
        } else { Write-SkinTextureLog "SKIN $($s.Num) header frame MISSING: $p - flat colour fallback" }
    }
    # v1.0.25: footer frame (FooterFrame was in the skin table but never
    # applied - FooterPanel kept its flat gradient). Same Stretch treatment.
    $fp = $win.FindName('FooterPanel')
    if ($fp -and $s.FooterFrame) {
        $p = Join-Path $texDir $s.FooterFrame
        if (Test-Path $p) {
            try {
                $bi = New-Object System.Windows.Media.Imaging.BitmapImage
                $bi.BeginInit(); $bi.UriSource = [System.Uri]::new($p); $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $bi.Freeze()
                $fbrush = New-Object System.Windows.Media.ImageBrush
                $fbrush.ImageSource = $bi; $fbrush.Stretch = 'Fill'
                $fp.Background = $fbrush
                Write-SkinTextureLog "SKIN $($s.Num) footer frame OK: $($s.FooterFrame) ($((Get-Item $p).Length) bytes)"
            } catch { Write-SkinTextureLog "SKIN $($s.Num) footer frame FAILED: $($s.FooterFrame) - $($_.Exception.Message)" }
        } else { Write-SkinTextureLog "SKIN $($s.Num) footer frame MISSING: $p - flat colour fallback" }
    }
if ($s.KnobImg) {
        $k = Join-Path $texDir $s.KnobImg
        if (Test-Path $k) {
            try {
                $kbi = New-Object System.Windows.Media.Imaging.BitmapImage
                $kbi.BeginInit(); $kbi.UriSource = [System.Uri]::new($k); $kbi.CacheOption = 'OnLoad'; $kbi.EndInit(); $kbi.Freeze()
                $knobCount = 0
                foreach ($n in @('KnobImg', 'KnobImg1', 'KnobImg2', 'KnobImg3')) { $c = $win.FindName($n); if ($c) { $c.Source = $kbi; $knobCount++ } }
                Write-SkinTextureLog "SKIN $($s.Num) knob face OK: $($s.KnobImg) applied to $knobCount knob images"
            } catch { Write-SkinTextureLog "SKIN $($s.Num) knob face FAILED: $($s.KnobImg) - $($_.Exception.Message)" }
        } else { Write-SkinTextureLog "SKIN $($s.Num) knob face MISSING: $k" }
    }
    # v1.0.25: tachometer gauge (Dial + needle, rendered in Blender) behind
    # the Hook Score - the racing gauge from the v3 Skin 1 render.
    if ($s.GaugeImg) {
        $g = Join-Path $texDir $s.GaugeImg
        $hsb2 = $win.FindName('HookScoreBorder')
        if ($hsb2 -and (Test-Path $g)) {
            try {
                $gbi = New-Object System.Windows.Media.Imaging.BitmapImage
                $gbi.BeginInit(); $gbi.UriSource = [System.Uri]::new($g); $gbi.CacheOption = 'OnLoad'; $gbi.EndInit(); $gbi.Freeze()
                $gbrush = New-Object System.Windows.Media.ImageBrush
                $gbrush.ImageSource = $gbi; $gbrush.Stretch = 'Uniform'
                $hsb2.Background = $gbrush
                Write-SkinTextureLog "SKIN $($s.Num) gauge OK: $($s.GaugeImg) applied to HookScoreBorder"
            } catch { Write-SkinTextureLog "SKIN $($s.Num) gauge FAILED: $($s.GaugeImg) - $($_.Exception.Message)" }
        } elseif ($hsb2) { Write-SkinTextureLog "SKIN $($s.Num) gauge MISSING: $g - flat fallback" }
    }
    # Accent edge glow on the 3 panels (the renders' glowing panel rims).
    # Skipped in Low Graphics Mode - flat UI there, as promised.
    # v1.0.24: stronger (0.45 / Blur 14) so the rims read like the v3 renders.
    if (-not $win.FindName('LowGfxBox').IsChecked) {
        foreach ($n in @('PanelLeft', 'PanelCentre', 'PanelRight')) {
            $c = $win.FindName($n); if (-not $c) { continue }
            $e = New-Object System.Windows.Media.Effects.DropShadowEffect
            $e.Color = Convert-SkinColor $s.Accent; $e.BlurRadius = 14; $e.ShadowDepth = 0; $e.Opacity = 0.45
            $c.Effect = $e
        }
    }
}
function Apply-Skin($name) {
    if ($script:skinAliases.ContainsKey($name)) { $name = $script:skinAliases[$name] }
    # v1.0.25: SKIN 1 ONLY - any saved Carbon Gold / Blueprint / Bunker choice
    # (registry or skin.json) is forced to Gunmetal Orange, so the GUI never
    # shows a skin that was never built from the 3D parts.
    if ($name -ne 'Gunmetal Orange') { $name = 'Gunmetal Orange' }
    $s = $script:skins[$name]; if (-not $s) { $s = $script:skins['Gunmetal Orange']; $name = 'Gunmetal Orange' }
    # v1.0.20: remember the current skin so Set-LowGraphicsLook restores the
    # glow in the CURRENT accent, not hard-coded orange.
    $script:skinCurrent = $name
    # v1.0.19: recolor the WHOLE shell, not just title + Run. StaticResource
    # brushes are shared instances, so mutate them in place (replacing the
    # Resources entry would NOT update elements already loaded with
    # StaticResource). SectionRule / Slider use AccentBrush, buttons use
    # GunmetalBrush, panels use PanelBrush, Run/Export use OrangeBrush.
    try {
        $ab = $win.Resources['AccentBrush']; if ($ab) { $ab.Color = Convert-SkinColor $s.Accent }
        $ob = $win.Resources['OrangeBrush']; if ($ob -and $ob.GradientStops.Count -ge 3) { $ob.GradientStops[0].Color = Convert-SkinColor $s.Accent2; $ob.GradientStops[1].Color = Convert-SkinColor $s.Accent; $ob.GradientStops[2].Color = Convert-SkinColor $s.AccentDark }
        $pb2 = $win.Resources['PanelBrush']; if ($pb2 -and $pb2.GradientStops.Count -ge 2) { $pb2.GradientStops[0].Color = Convert-SkinColor $s.Panel; $pb2.GradientStops[1].Color = Convert-SkinColor $s.Bg }
        $gb = $win.Resources['GunmetalBrush']; if ($gb -and $gb.GradientStops.Count -ge 3) { $gb.GradientStops[0].Color = Convert-SkinColor $s.Hdr1; $gb.GradientStops[1].Color = Convert-SkinColor $s.Panel; $gb.GradientStops[2].Color = Convert-SkinColor $s.Hdr2 }
    } catch { }
    # v1.0.22 LOOK: baked 3D textures (not flat colours) - panel texture
    # tiled on the 3 panels + header, 3D knob faces on the 4 dials, accent
    # edge glow on the panels. Falls back to the gradients above if a
    # texture file is missing - the GUI never goes blank.
    # v1.0.23 FIX (2026-12-10): the flat panel assignment below MUST run
    # BEFORE Set-SkinTextures - it used to run after it and overwrote the
    # baked ImageBrush with a flat colour, so the panels stayed flat even
    # though the textures loaded fine. Texture (when present) wins now.
    foreach ($n in @('PanelLeft','PanelCentre','PanelRight')) { $c = $win.FindName($n); if ($c) { $c.Background = $s.Panel } }
    Set-SkinTextures $s
    $win.Background = $s.Bg
    $win.FindName('TitleText').Foreground = $s.Accent
    $win.FindName('RunBtn').Background = $s.Accent
    $win.FindName('TimelinePanel').BorderBrush = $s.Accent
    # (PanelLeft/Centre/Right flat colour is set above, before
    # Set-SkinTextures - see the v1.0.23 note there. Do NOT set it here:
    # that overwrote the baked panel texture with a flat colour.)
    foreach ($n in @('KnobRing','KnobRing1','KnobRing2','KnobRing3')) { $c = $win.FindName($n); if ($c) { $c.Stroke = $s.Accent } }
    foreach ($n in @('KnobInd1','KnobInd2','KnobInd3')) { $c = $win.FindName($n); if ($c) { $c.Fill = $s.Accent } }
    $hb = $win.FindName('HeaderExportBtn'); if ($hb) { $hb.Background = $s.Accent }
    $pb = $win.FindName('PreviewBox'); if ($pb) { $pb.BorderBrush = $s.Accent }
    $wp = $win.FindName('WaveformPolyline'); if ($wp) { $wp.Stroke = $s.Accent }
    $hs = $win.FindName('HookScoreText'); if ($hs) { $hs.Foreground = $s.Accent }
    $hsb = $win.FindName('HookScoreBorder'); if ($hsb) { $hsb.BorderBrush = $s.Accent }
    $hsl = $win.FindName('HookScoreLabel'); if ($hsl) { $hsl.Foreground = $s.Accent2 }
    $bm = $win.FindName('BestMomentBadge'); if ($bm) { $bm.BorderBrush = $s.Accent }
    $bmt = $win.FindName('BestMomentText'); if ($bmt) { $bmt.Foreground = $s.Accent2 }
    $bp = $win.FindName('BrainlessPill'); if ($bp) { $bp.BorderBrush = $s.Accent }
    $bpt = $win.FindName('BrainlessPillText'); if ($bpt) { $bpt.Foreground = $s.Accent2 }
    $cz = $win.FindName('ChipZoomPunch'); if ($cz) { $cz.BorderBrush = $s.Accent }
    # v1.0.20: the leftovers the v1.0.19 audit missed - knob B, preview time +
    # cut labels, the 3 Brainless panel headers, TikTok button, POST TO border,
    # and the Run button glow all stayed hard-coded orange on other skins.
    $tb = $win.FindName('TikTokBtn'); if ($tb) { $tb.Background = $s.Accent }
    $kb = $win.FindName('KnobBText'); if ($kb) { $kb.Foreground = $s.Accent }
    $pt2 = $win.FindName('PreviewTimeText'); if ($pt2) { $pt2.Foreground = $s.Accent2 }
    $cl = $win.FindName('CutLabelsText'); if ($cl) { $cl.Foreground = $s.Accent2 }
    foreach ($n in @('FootageHeaderText','TimelineHeaderText','PreviewHeaderText')) { $c = $win.FindName($n); if ($c) { $c.Foreground = $s.Accent } }
    $ptb = $win.FindName('PostToBorder'); if ($ptb) { $ptb.BorderBrush = $s.Accent }
    try { $rb = $win.FindName('RunBtn'); if ($rb -and $rb.Effect) { $rb.Effect.Color = Convert-SkinColor $s.Accent } } catch { }
    $ft = $win.FindName('FooterTimeText'); if ($ft) { $ft.Foreground = $s.Accent2 }
    try { $hp = $win.FindName('HeaderPanel'); if ($hp -and $hp.Effect) { $hp.Effect.Color = Convert-SkinColor $s.Accent } } catch { }
    try { $kr = $win.FindName('KnobRing'); if ($kr -and $kr.Effect) { $kr.Effect.Color = Convert-SkinColor $s.Accent } } catch { }
    # v1.0.19: SAVE the choice on switch, so it survives restart. Registry
    # (read at startup) + skin.json (read by the engine / installer).
    try {
        New-Item -Path 'HKCU:\Software\Billet Audio Works\Editor' -Force | Out-Null
        Set-ItemProperty -Path 'HKCU:\Software\Billet Audio Works\Editor' -Name 'Skin' -Value $name -ErrorAction Stop
        @{ skin = "$name" } | ConvertTo-Json | Out-File (Join-Path $editorDir 'skin.json') -Encoding utf8
    } catch { }
    $win.FindName('StatusText').Text = "Skin: $name (Skin $($s.Num), accent $($s.Accent)). Same 3 panels, same shortcuts - only the look changes."
}
# v1.0.19: one choice function, two dropdowns kept in sync (header top-right
# like the renders + the left-panel one). Guard stops the sync looping.
$script:skinSyncing = $false
function Set-SkinChoice($name) {
    if ($script:skinSyncing) { return }
    $script:skinSyncing = $true
    try {
        foreach ($boxName in @('SkinBox','SkinBoxHeader')) {
            $box = $win.FindName($boxName); if (-not $box) { continue }
            foreach ($item in $box.Items) { if ($item.Content -eq $name) { $box.SelectedItem = $item } }
        }
        Apply-Skin $name
    } finally { $script:skinSyncing = $false }
}
$win.FindName('SkinBox').Add_SelectionChanged({ Set-SkinChoice $win.FindName('SkinBox').SelectedItem.Content })
$win.FindName('SkinBoxHeader').Add_SelectionChanged({ Set-SkinChoice $win.FindName('SkinBoxHeader').SelectedItem.Content })
# Preview this skin: opens the skin render (branding/skins/*skin-N-*.webp).
$win.FindName('SkinPreviewBtn').Add_Click({
    $name = $win.FindName('SkinBox').SelectedItem.Content
    $num = $script:skins[$name].Num
    $img = Get-ChildItem (Join-Path $editorDir "branding\skins-v3\*skin-$num-*.webp") -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $img) { $img = Get-ChildItem (Join-Path $editorDir "branding\skins\*skin-$num-*.webp") -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if ($img) { Start-Process $img.FullName; $win.FindName('StatusText').Text = "Skin preview: $($img.Name) - the @studiobeats profile and studio footage in it are PLACEHOLDERS, not Fast's real profile/footage." }
    else { $win.FindName('StatusText').Text = "Skin render not found in branding\skins-v3\ - reinstall or check the branding folder." }
})
# Pre-read installer flags: School Edition installs set SchoolMode=1 /
# LowGraphics=1 in HKCU Software\Billet Audio Works\Editor.
try {
    $reg = Get-ItemProperty 'HKCU:\Software\Billet Audio Works\Editor' -ErrorAction Stop
    if ($reg.SchoolMode -eq 1) { $win.FindName('SchoolBox').IsChecked = $true; $win.FindName('TeachingBox').IsChecked = $true; $win.FindName('BrainlessGroup').Visibility = 'Visible'; $win.FindName('SchoolGroup').Visibility = 'Visible'; foreach ($n in @('TikTokBtn','InstagramBtn','YouTubeBtn','OpenBrowserBtn')) { $win.FindName($n).IsEnabled = $false } }
    if ($reg.LowGraphics -eq 1) { $win.FindName('LowGfxBox').IsChecked = $true }
    if ($reg.'3DPartsLibrary') { $win.FindName('PartsLibBox').Text = $reg.'3DPartsLibrary' }
    if ($reg.Skin -and $script:skins.ContainsKey($reg.Skin)) {
        # v1.0.21: restore through Set-SkinChoice, not by setting SkinBox
        # directly - the header dropdown was left on Gunmetal Orange after
        # a restart with another skin saved, while the left one was right.
        Set-SkinChoice $reg.Skin
    }
} catch { }
if ($win.FindName('LowGfxBox').IsChecked) { Set-LowGraphicsLook $true }
# Brainless Mode toggle: show the 3-panel group, hide the full form is NOT
# done (the form stays for setup) - the 3 panels are the working view.
$win.FindName('BrainlessBox').Add_Click({
    if ($win.FindName('BrainlessBox').IsChecked) { $win.FindName('BrainlessGroup').Visibility = 'Visible' }
    else { $win.FindName('BrainlessGroup').Visibility = 'Collapsed' }
    $win.FindName('StatusText').Text = 'Brainless Mode: 3 panels only - Footage / Timeline / Preview. Centre panel is the useful one; no giant B in the middle.'
})
# Social panel: browse only, no login. WebBrowser navigates; "Open in browser"
# hands the URL to the user's real browser instead.
# v1.0.9 SCRIPT-ERROR LOOP FIX: the panel starts EMPTY (about:blank) and
# only loads a site when Fast clicks a button - it never auto-loads TikTok
# on startup any more, so a looping site cannot trap the editor on open.
$script:socialUrl = 'https://www.tiktok.com/'
$script:SuppressScriptErrors = $true
if ($script:HelpSettings -and $null -ne $script:HelpSettings.SuppressScriptErrors) { $script:SuppressScriptErrors = [bool]$script:HelpSettings.SuppressScriptErrors }
function Set-SocialBrowserSilent {
    # Hide script-error pop-ups on the underlying IE ActiveX control.
    # WPF WebBrowser has no Silent property of its own - the ActiveX
    # control behind it does. Get it by reflection, set Silent = $true,
    # never throw: if reflection fails, the panel still works, it just
    # cannot hide the pop-ups, and Stop / Close still stop the loop.
    # Only applied when $script:SuppressScriptErrors is on.
    if (-not $script:SuppressScriptErrors) { return $false }
    try {
        $browser = $win.FindName('SocialBrowser'); if (-not $browser) { return $false }
        $flags = [System.Reflection.BindingFlags]'NonPublic, Instance'
        $ax = $null
        $prop = $browser.GetType().GetProperty('ActiveXInstance', $flags)
        if ($prop) { $ax = $prop.GetValue($browser, $null) }
        if (-not $ax) {
            $field = $browser.GetType().GetField('_axIWebBrowser2', $flags)
            if ($field) { $ax = $field.GetValue($browser) }
        }
        if ($ax) { $ax.Silent = $true; return $true }
    } catch { }
    return $false
}
function Stop-SocialBrowser {
    # Panel Kill Switch: stop the current page at once, go blank.
    # This is the immediate escape from a script-error loop: it does not
    # need Yes / No, it does not ask anything, it just stops the page.
    try { $win.FindName('SocialBrowser').Navigate('about:blank') } catch { }
    $win.FindName('StatusText').Text = 'Social browser stopped (blank page). Pick TikTok / Instagram / YouTube to load a site again, or Close Browser to hide the panel.'
}
function Close-SocialBrowser {
    Stop-SocialBrowser
    $win.FindName('SocialBrowser').Visibility = 'Collapsed'
    $win.FindName('ShowBrowserBtn').Visibility = 'Visible'
    $win.FindName('StatusText').Text = 'Social browser closed. Press Show Browser (or Ctrl+Shift+B) to bring it back.'
}
function Show-SocialBrowser {
    $win.FindName('SocialBrowser').Visibility = 'Visible'
    $win.FindName('ShowBrowserBtn').Visibility = 'Collapsed'
    $win.FindName('StatusText').Text = 'Social browser open (blank). Pick TikTok / Instagram / YouTube to load a site.'
}
function Toggle-SocialBrowser {
    if ($win.FindName('SocialBrowser').Visibility -eq 'Visible') { Close-SocialBrowser } else { Show-SocialBrowser }
}
function Test-WebView2Runtime {
    # Detect the Edge WebView2 Runtime. If it is missing, say so plainly
    # and give the official Microsoft download link - never loop, never
    # exit 1, and the panel falls back to the silent IE control above.
    # Official link: https://go.microsoft.com/fwlink/p/?LinkId=2124703
    $found = $false
    foreach ($key in @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}', 'HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}')) {
        try { if ((Get-ItemProperty $key -ErrorAction Stop).pv) { $found = $true } } catch { }
    }
    if (-not $found) {
        foreach ($p in @("$env:ProgramFiles (x86)\Microsoft\EdgeWebView\Application", "$env:ProgramFiles\Microsoft\EdgeWebView\Application")) {
            if (Test-Path $p) { $found = $true }
        }
    }
    return $found
}
$win.FindName('TikTokBtn').Add_Click({ $script:socialUrl = 'https://www.tiktok.com/'; $win.FindName('SocialBrowser').Visibility = 'Visible'; $win.FindName('ShowBrowserBtn').Visibility = 'Collapsed'; $win.FindName('SocialBrowser').Navigate($script:socialUrl); Set-SocialBrowserSilent | Out-Null })
$win.FindName('InstagramBtn').Add_Click({ $script:socialUrl = 'https://www.instagram.com/'; $win.FindName('SocialBrowser').Visibility = 'Visible'; $win.FindName('ShowBrowserBtn').Visibility = 'Collapsed'; $win.FindName('SocialBrowser').Navigate($script:socialUrl); Set-SocialBrowserSilent | Out-Null })
$win.FindName('YouTubeBtn').Add_Click({ $script:socialUrl = 'https://www.youtube.com/'; $win.FindName('SocialBrowser').Visibility = 'Visible'; $win.FindName('ShowBrowserBtn').Visibility = 'Collapsed'; $win.FindName('SocialBrowser').Navigate($script:socialUrl); Set-SocialBrowserSilent | Out-Null })
$win.FindName('OpenBrowserBtn').Add_Click({ Start-Process $script:socialUrl })
$win.FindName('StopBrowserBtn').Add_Click({ Stop-SocialBrowser })
$win.FindName('CloseBrowserBtn').Add_Click({ Close-SocialBrowser })
$win.FindName('ShowBrowserBtn').Add_Click({ Show-SocialBrowser })
$win.FindName('WebView2Btn').Add_Click({
    if (Test-WebView2Runtime) { $win.FindName('StatusText').Text = 'WebView2 Runtime is installed on this computer. The Social panel still uses the built-in viewer in this build - a full WebView2 panel needs the WebView2 control bundled, which is not in this version yet.' }
    else { $win.FindName('StatusText').Text = 'WebView2 Runtime is NOT installed. Get it here (official Microsoft link): https://go.microsoft.com/fwlink/p/?LinkId=2124703 - the Social panel keeps working with script errors hidden until then.'; Start-Process 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' }
})
$win.FindName('ScriptErrorsBox').IsChecked = $script:SuppressScriptErrors
$win.FindName('ScriptErrorsBox').Add_Click({
    $script:SuppressScriptErrors = [bool]$win.FindName('ScriptErrorsBox').IsChecked
    try { if (Get-Command Set-SuppressScriptErrors -ErrorAction SilentlyContinue) { Set-SuppressScriptErrors $script:SuppressScriptErrors | Out-Null } } catch { }
    if ($script:SuppressScriptErrors) { Set-SocialBrowserSilent | Out-Null; $win.FindName('StatusText').Text = 'Hide script errors ON - site script errors will not pop up.' }
    else { $win.FindName('StatusText').Text = 'Hide script errors OFF - site script errors may pop up again. Turn it back on to stop them.' }
})
# Re-apply Silent after every navigation / page load, and when the
# checkbox is on - the ActiveX control is only created on first load,
# so a single set at startup would miss it.
$win.FindName('SocialBrowser').Add_LoadCompleted({ Set-SocialBrowserSilent | Out-Null })
$win.FindName('SocialBrowser').Add_Navigated({ Set-SocialBrowserSilent | Out-Null })
# WebView2 status at startup (detection only - never blocks, never exits).
if (Test-WebView2Runtime) { $win.FindName('WebView2Text').Text = 'Browser: built-in viewer. WebView2 Runtime is installed. Script errors are hidden by default.' }
else { $win.FindName('WebView2Text').Text = 'Browser: built-in viewer. WebView2 Runtime is NOT installed - press "WebView2 runtime - check / get it" for the official Microsoft download link. Script errors are hidden by default.' }
# Start BLANK - do not auto-load TikTok. The old line below loaded TikTok
# on every launch, which is how the script-error loop trapped the editor.
$win.FindName('SocialBrowser').Navigate('about:blank')

# Track which panel the mouse is over, for `~` fullscreen.
foreach ($pname in @('FootagePanel','TimelinePanel','PreviewPanel')) {
    $p = $win.FindName($pname)
    if ($p) { $p.Add_MouseEnter({ param($s,$e) $script:hoverPanel = $s.Name }) }
}
# Tilde fullscreen + Ctrl+~ second monitor + one-key shortcuts.
# Best-effort: fullscreen hides the other Brainless panels and maximises the
# window; Ctrl+~ moves the window to the second screen if one exists.
$win.Add_KeyDown({
    param($s,$e)
    # Don't steal keys while typing in a text box / combo box.
    if ($e.Source -is [System.Windows.Controls.TextBox] -or $e.Source -is [System.Windows.Controls.ComboBox]) { return }
    $ctrl = ($e.KeyboardDevice.Modifiers -band [System.Windows.Input.ModifierKeys]::Control) -ne 0
    $shift = ($e.KeyboardDevice.Modifiers -band [System.Windows.Input.ModifierKeys]::Shift) -ne 0
    # KILL SWITCH hotkey (permanent rule, all Billet software): Ctrl+Shift+K.
    if ($ctrl -and $shift -and $e.Key -eq [System.Windows.Input.Key]::K) {
        Invoke-KillSwitch; $e.Handled = $true; return
    }
    if ($e.Key -eq [System.Windows.Input.Key]::OemTilde) {
        if ($ctrl) {
            $screens = [System.Windows.Forms.Screen]::AllScreens
            if ($screens.Count -ge 2) {
                $area = $screens[1].WorkingArea
                $win.WindowState = 'Normal'; $win.Left = $area.Left; $win.Top = $area.Top
                $win.Width = $area.Width; $win.Height = $area.Height
                $win.FindName('StatusText').Text = "Moved to second monitor ($($screens[1].DeviceName))."
            } else {
                $win.FindName('StatusText').Text = 'Ctrl+~ : only one monitor found - second-monitor move skipped (best-effort, logged).'
            }
        } else {
            if ($script:fullscreenPanel) {
                # Restore: show all panels again, restore saved window state.
                foreach ($pn in @('FootagePanel','TimelinePanel','PreviewPanel')) { $win.FindName($pn).Visibility = 'Visible' }
                if ($script:savedWindow) { $win.WindowState = $script:savedWindow.State; $win.Width = $script:savedWindow.Width; $win.Height = $script:savedWindow.Height }
                $win.FindName('StatusText').Text = "Fullscreen off - back to all panels."
                $script:fullscreenPanel = $null
            } else {
                $script:savedWindow = @{ State = $win.WindowState; Width = $win.Width; Height = $win.Height }
                foreach ($pn in @('FootagePanel','TimelinePanel','PreviewPanel')) {
                    if ($pn -ne $script:hoverPanel) { $win.FindName($pn).Visibility = 'Collapsed' }
                }
                $win.WindowState = 'Maximized'
                $script:fullscreenPanel = $script:hoverPanel
                $win.FindName('StatusText').Text = "Fullscreen: $($script:hoverPanel) panel. Press ~ again to restore."
            }
        }
        $e.Handled = $true; return
    }
    # F1 / Ctrl+H opens the Instruction Manual. (Locked keys ~ / Ctrl+~ /
    # Ctrl+Shift+K were already handled above, before any preset lookup.)
    if ($e.Key -eq [System.Windows.Input.Key]::F1 -or ($ctrl -and $e.Key -eq [System.Windows.Input.Key]::H)) { Show-Instructions; $e.Handled = $true; return }
    # Ctrl+, opens the Shortcut Map.
    if ($ctrl -and $e.Key -eq [System.Windows.Input.Key]::OemComma) { Show-ShortcutMap; $e.Handled = $true; return }
    if ($script:Shortcuts) {
        $mods = @()
        if ($ctrl) { $mods += 'Ctrl' }; if ($shift) { $mods += 'Shift' }
        if (($e.KeyboardDevice.Modifiers -band [System.Windows.Input.ModifierKeys]::Alt) -ne 0) { $mods += 'Alt' }
        foreach ($id in $script:Shortcuts.Keys) {
            $b = $script:Shortcuts[$id]
            if ($b.Key -eq $e.Key.ToString() -and ((@($b.Modifiers | Sort-Object) -join ',') -eq (@($mods | Sort-Object) -join ','))) {
                Invoke-ShortcutAction $id; $e.Handled = $true; return
            }
        }
    }
})

# ---------- Keyboard Shortcut Map window (Ctrl+,) ----------
function Get-ShortcutDisplay($b) {
    $k = $b.Key -replace 'OemTilde','~' -replace 'OemComma',',' -replace 'OemPeriod','.' -replace 'OemPlus','+' -replace 'OemMinus','-' -replace 'OemOpenBrackets','[' -replace 'OemCloseBrackets',']' -replace '^D([1-9])','$1'
    $m = @(); if ($b.Modifiers -contains 'Ctrl') { $m += 'Ctrl' }; if ($b.Modifiers -contains 'Shift') { $m += 'Shift' }; if ($b.Modifiers -contains 'Alt') { $m += 'Alt' }
    if ($m.Count) { return (($m -join '+') + '+' + $k) } return $k
}
function Refresh-ShortcutList($listBox, $filter) {
    $listBox.Items.Clear()
    foreach ($id in ($script:Shortcuts.Keys | Sort-Object)) {
        $b = $script:Shortcuts[$id]
        $line = "$($b.Category) | $($b.Label) | $(Get-ShortcutDisplay $b)"
        if (-not $filter -or $line.ToLower().Contains($filter.ToLower())) { $item = New-Object System.Windows.Controls.ListBoxItem; $item.Content = $line; $item.Tag = $id; $listBox.Items.Add($item) | Out-Null }
    }
}
function Show-ShortcutMap {
    if (-not $script:Shortcuts) { $win.FindName('StatusText').Text = 'Shortcuts file not loaded (BilletShortcuts.ps1 / shortcuts.json missing). Locked keys still work: ~ fullscreen, Ctrl+~ second monitor, Ctrl+Shift+K Kill Switch.'; return }
    [xml]$mx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Title="Keyboard Shortcuts - Billet Audio Works Quick Editor" Width="720" Height="620" Background="#0E0E12" Foreground="#EDEDEF" WindowStartupLocation="CenterScreen">
<StackPanel Margin="16">
<TextBlock Text="KEYBOARD SHORTCUTS" FontSize="18" FontWeight="Bold" Foreground="#FF6B1A"/>
<TextBlock Text="LOCKED in every preset, all Billet software:  ~ fullscreen panel  -  Ctrl+~ second monitor  -  Ctrl+Shift+K KILL SWITCH. These cannot be rebound - the map refuses them." TextWrapping="Wrap" Foreground="#2DD4E6" Margin="0,4,0,8"/>
<TextBlock Text="Preset - select a famous editor's shortcuts (whole editor remaps; locked keys never change)"/>
<ComboBox Name="PresetBox" Margin="0,2,0,8"><ComboBoxItem IsSelected="True">Billet</ComboBoxItem><ComboBoxItem>Premiere</ComboBoxItem><ComboBoxItem>Studio</ComboBoxItem><ComboBoxItem>FinalCut</ComboBoxItem><ComboBoxItem>AfterEffects</ComboBoxItem><ComboBoxItem>Vegas</ComboBoxItem><ComboBoxItem>CapCut</ComboBoxItem></ComboBox>
<TextBlock Text="Search (action, key, category)"/><TextBox Name="SearchBox" Margin="0,2,0,8" Background="#222228" Foreground="White"/>
<ListBox Name="MapList" Background="#222228" Foreground="White" Height="300"/>
<TextBlock Name="MapStatus" Text="Click an action, then press Rebind and press the new key(s). A conflict is refused and names the action already using that key." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,8,0,8"/>
<StackPanel Orientation="Horizontal">
<Button Name="RebindBtn" Content="Rebind selected..." Margin="0,0,6,0" Padding="10,4"/>
<Button Name="ResetBtn" Content="Reset to Defaults" Margin="0,0,6,0" Padding="10,4"/>
<Button Name="ExportBtn" Content="Export..." Margin="0,0,6,0" Padding="10,4"/>
<Button Name="ImportBtn" Content="Import..." Margin="0,0,6,0" Padding="10,4"/>
<Button Name="CloseBtn" Content="Close" Padding="10,4"/>
</StackPanel>
</StackPanel>
</Window>
"@
    $r = New-Object System.Xml.XmlNodeReader $mx
    $mw = [Windows.Markup.XamlReader]::Load($r)
    $list = $mw.FindName('MapList'); $search = $mw.FindName('SearchBox'); $status = $mw.FindName('MapStatus')
    $presetBox = $mw.FindName('PresetBox')
    foreach ($it in $presetBox.Items) { if ($it.Content -eq $script:CurrentPreset) { $presetBox.SelectedItem = $it } }
    Refresh-ShortcutList $list ''
    $search.Add_TextChanged({ Refresh-ShortcutList $list $search.Text })
    $script:rebinding = $null
    $mw.FindName('RebindBtn').Add_Click({
        $sel = $list.SelectedItem
        if (-not $sel) { $status.Text = 'Select an action in the list first.'; return }
        if ($script:LockedActions -contains $sel.Tag) { $status.Text = "LOCKED: $($sel.Tag) cannot be rebound. ~ / Ctrl+~ / Ctrl+Shift+K are the same in every preset."; return }
        $script:rebinding = $sel.Tag; $status.Text = "Press the new key(s) for '$($sel.Content)' now - Esc to cancel."
    })
    $mw.Add_KeyDown({
        param($s,$e)
        if (-not $script:rebinding) { return }
        if ($e.Key -eq [System.Windows.Input.Key]::Escape) { $script:rebinding = $null; $status.Text = 'Rebind cancelled.'; $e.Handled = $true; return }
        $mods = @()
        if (($e.KeyboardDevice.Modifiers -band [System.Windows.Input.ModifierKeys]::Control) -ne 0) { $mods += 'Ctrl' }
        if (($e.KeyboardDevice.Modifiers -band [System.Windows.Input.ModifierKeys]::Shift) -ne 0) { $mods += 'Shift' }
        if (($e.KeyboardDevice.Modifiers -band [System.Windows.Input.ModifierKeys]::Alt) -ne 0) { $mods += 'Alt' }
        if ($e.Key -in @([System.Windows.Input.Key]::LeftCtrl,[System.Windows.Input.Key]::RightCtrl,[System.Windows.Input.Key]::LeftShift,[System.Windows.Input.Key]::RightShift,[System.Windows.Input.Key]::LeftAlt,[System.Windows.Input.Key]::RightAlt)) { return }
        try {
            Set-ShortcutBinding -ActionId $script:rebinding -Key $e.Key.ToString() -Modifiers $mods
            Save-Shortcuts -PresetName 'Custom'; $script:CurrentPreset = 'Custom'
            $status.Text = "Rebound $($script:rebinding) to $(Get-ShortcutDisplay $script:Shortcuts[$script:rebinding]) and saved (preset now Custom)."
        } catch { $status.Text = $_.Exception.Message }
        $script:rebinding = $null; Refresh-ShortcutList $list $search.Text; $e.Handled = $true
    })
    $presetBox.Add_SelectionChanged({
        $name = $presetBox.SelectedItem.Content
        try {
            $p = Import-ShortcutPreset -PresetName $name -InstallDir $editorDir
            $script:Shortcuts = $p.Bindings; $script:CurrentPreset = $name; Save-Shortcuts -PresetName $name
            Refresh-ShortcutList $list $search.Text
            $status.Text = "Preset applied: $($p.DisplayName). 58 actions remapped. Locked keys unchanged: ~ / Ctrl+~ / Ctrl+Shift+K."
            $win.FindName('StatusText').Text = "Shortcut preset: $($p.DisplayName)"
        } catch { $status.Text = $_.Exception.Message }
    })
    $mw.FindName('ResetBtn').Add_Click({
        $p = Import-ShortcutPreset -PresetName 'Billet' -InstallDir $editorDir
        $script:Shortcuts = $p.Bindings; $script:CurrentPreset = 'Billet'; Save-Shortcuts -PresetName 'Billet'
        Refresh-ShortcutList $list $search.Text; $status.Text = 'Reset to Billet defaults.'
    })
    $mw.FindName('ExportBtn').Add_Click({
        $dlg = New-Object Microsoft.Win32.SaveFileDialog; $dlg.FileName = 'shortcuts.json'; $dlg.Filter = 'Shortcut set (*.json)|*.json'
        if ($dlg.ShowDialog()) { Export-Shortcuts -Path $dlg.FileName; $status.Text = "Exported to $($dlg.FileName) - send this file to his son, he imports it." }
    })
    $mw.FindName('ImportBtn').Add_Click({
        $dlg = New-Object Microsoft.Win32.OpenFileDialog; $dlg.Filter = 'Shortcut set (*.json)|*.json'
        if ($dlg.ShowDialog()) { try { Import-ShortcutsFile -Path $dlg.FileName; Refresh-ShortcutList $list $search.Text; $status.Text = "Imported $($dlg.FileName) as Custom." } catch { $status.Text = $_.Exception.Message } }
    })
    $mw.FindName('CloseBtn').Add_Click({ $mw.Close() })
    $mw.ShowDialog() | Out-Null
}
$win.FindName('ShortcutsBtn').Add_Click({ Show-ShortcutMap })

# Dispatch a shortcut action by id. Engine actions run the engine; view/mode
# actions toggle the GUI; transport/mark actions are registered, shown in
# the map, and logged (the launcher has no timeline of its own - in Studio
# mode these are the keys you press in the Studio timeline).
function Invoke-ShortcutAction($actionId) {
    $engine = @{ MakeMyEdit='M'; FindGoodBits='G'; CleanUp='O'; SyncAudio='S'; Tighten='T'; Captions='C'; FindSong='F'; FixAudio='A'; Vertical='V'; ExportAll='E'; FindMedia='R'; NewVersion='N'; PostPack='P'; BeatCut='B' }
    if ($engine.ContainsKey($actionId)) { Invoke-Engine $engine[$actionId]; return }
    switch ($actionId) {
        'ToggleSocialBrowser' { Toggle-SocialBrowser; return }
        'OpenShortcuts' { Show-ShortcutMap }
        'OpenHelp' { Show-Instructions }
        'OpenExplodedView' { $win.FindName('ExplodedBtn').RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Button]::ClickEvent))) }
        'ToggleBrainless' { $b = $win.FindName('BrainlessBox'); $b.IsChecked = -not $b.IsChecked; $win.FindName('BrainlessGroup').Visibility = $(if ($b.IsChecked) { 'Visible' } else { 'Collapsed' }) }
        'ToggleSchoolMode' { $b = $win.FindName('SchoolBox'); $b.IsChecked = -not $b.IsChecked }
        'ToggleTeachingMode' { $b = $win.FindName('TeachingBox'); $b.IsChecked = -not $b.IsChecked }
        'ToggleLowGraphics' { $b = $win.FindName('LowGfxBox'); $b.IsChecked = -not $b.IsChecked }
        default {
            $label = $script:Shortcuts[$actionId].Label
            $win.FindName('StatusText').Text = "$label - shortcut registered (see Keyboard Shortcuts map). In Studio mode press this key in the Studio timeline; the launcher has no timeline of its own."
            Add-Content (Join-Path $jobsDir 'shortcuts.log') ("{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $actionId) -ErrorAction SilentlyContinue
        }
    }
}

# ---------- Instruction Manual window (F1 / Ctrl+H) + Tooltips ----------
# Show-Instructions: searchable topic list (the ## headings in
# docs/INSTRUCTIONS.md) + the full text of the selected topic, with its
# shortcuts right in it. Print / Export opens the same .md file.
function Show-Instructions {
    $topics = @()
    if (Get-Command Get-HelpTopics -ErrorAction SilentlyContinue) { $topics = Get-HelpTopics -InstallDir $editorDir }
    if (-not $topics -or $topics.Count -eq 0) { $win.FindName('StatusText').Text = 'Instruction Manual not found (docs/INSTRUCTIONS.md). Reinstall the Billet Quick Editor.'; return }
    [xml]$hx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Title="Instruction Manual - Billet Audio Works Quick Editor" Width="760" Height="640" Background="#0E0E12" Foreground="#EDEDEF" WindowStartupLocation="CenterScreen">
<StackPanel Margin="16">
<TextBlock Text="INSTRUCTION MANUAL" FontSize="18" FontWeight="Bold" Foreground="#FF6B1A"/>
<TextBlock Text="Very simple. Look at the picture first, then do step 1, step 2, step 3. Shortcuts are right in the manual, next to each action. Tooltips are ON by default - Help &gt; Tooltips ON/OFF to turn them off." TextWrapping="Wrap" Foreground="#AAAAAA" Margin="0,4,0,8"/>
<TextBlock Text="Search the manual"/>
<TextBox Name="HelpSearchBox" Margin="0,2,0,8" Background="#222228" Foreground="White"/>
<ListBox Name="HelpTopicList" Background="#222228" Foreground="White" Height="140"/>
<TextBox Name="HelpTextBox" Background="#1A1A20" Foreground="White" Height="280" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" IsReadOnly="True" Margin="0,8,0,8"/>
<StackPanel Orientation="Horizontal">
<Button Name="HelpPrintBtn" Content="Print / Export (opens INSTRUCTIONS.md)" Margin="0,0,6,0" Padding="10,4"/>
<Button Name="HelpCloseBtn" Content="Close" Padding="10,4"/>
</StackPanel>
</StackPanel>
</Window>
"@
    $r = New-Object System.Xml.XmlNodeReader $hx
    $hw = [Windows.Markup.XamlReader]::Load($r)
    $list = $hw.FindName('HelpTopicList'); $text = $hw.FindName('HelpTextBox'); $search = $hw.FindName('HelpSearchBox')
    $refresh = {
        $list.Items.Clear()
        $q = $search.Text
        $names = $topics
        if ($q) { $names = Search-Help -Query $q -InstallDir $editorDir }
        foreach ($t in $names) { $list.Items.Add($t) | Out-Null }
        if ($list.Items.Count -gt 0) { $list.SelectedIndex = 0 }
    }
    & $refresh
    $search.Add_TextChanged($refresh)
    $list.Add_SelectionChanged({
        if ($list.SelectedItem) {
            $text.Text = Get-HelpTopic -Topic $list.SelectedItem -InstallDir $editorDir
            $s = Get-EditorSettings; $s.LastHelpTopic = $list.SelectedItem; Save-EditorSettings $s
        }
    })
    if ($script:HelpSettings.LastHelpTopic -and $list.Items.Contains($script:HelpSettings.LastHelpTopic)) { $list.SelectedItem = $script:HelpSettings.LastHelpTopic }
    $hw.FindName('HelpPrintBtn').Add_Click({
        $f = Join-Path $editorDir 'docs\INSTRUCTIONS.md'
        if (Test-Path $f) { Start-Process $f; $win.FindName('StatusText').Text = "Instruction Manual opened for print / export: $f" }
        else { $win.FindName('StatusText').Text = 'INSTRUCTIONS.md not found in docs\ - reinstall the Billet Quick Editor.' }
    })
    $hw.FindName('HelpCloseBtn').Add_Click({ $hw.Close() })
    $hw.ShowDialog() | Out-Null
}
$win.FindName('HelpBtn').Add_Click({ Show-Instructions })
# Tooltips: Apply-Tooltips sets the plain-word tooltip on every named
# control from the BilletHelp.ps1 catalog, then ToolTipService.IsEnabled
# follows the toggle - that is the global off switch (text is kept, so
# turning it back on restores every tooltip at once).
function Apply-Tooltips {
    param([bool]$Enabled)
    if (-not (Get-Command Get-Tooltip -ErrorAction SilentlyContinue)) { return }
    foreach ($name in $script:TooltipCatalog.Keys) {
        $c = $win.FindName($name)
        if ($c) {
            $c.ToolTip = (Get-Tooltip -ControlName $name)
            [System.Windows.Controls.ToolTipService]::SetIsEnabled($c, $Enabled)
        }
    }
    $win.FindName('TooltipsBox').IsChecked = $Enabled
}
$win.FindName('TooltipsBox').Add_Click({
    $on = $win.FindName('TooltipsBox').IsChecked
    if (Get-Command Set-TooltipsEnabled -ErrorAction SilentlyContinue) { Set-TooltipsEnabled -Enabled $on | Out-Null }
    Apply-Tooltips -Enabled $on
    $win.FindName('StatusText').Text = $(if ($on) { 'Tooltips ON - hover over any button for a short plain-word hint.' } else { 'Tooltips OFF - they stay off until you turn them back on (Help > Tooltips ON/OFF).' })
})
Apply-Tooltips -Enabled ([bool]$script:HelpSettings.TooltipsEnabled)

# v1.0.20 NEW ICON: Fast's new orange 3D B as the editor window icon.
# Guarded - a missing file never stops the editor opening.
try {
    $iconPath = Join-Path $editorDir 'branding\billet-quick-editor-b.png'
    if (Test-Path $iconPath) { $win.Icon = New-Object System.Windows.Media.Imaging.BitmapImage(New-Object System.Uri($iconPath)) }
} catch { }

$win.ShowDialog() | Out-Null
$mutex.ReleaseMutex()
