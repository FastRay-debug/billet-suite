# BilletHelp.ps1 - Billet Audio Works Quick Editor: Instruction Manual + Tooltips
# v1.0.0 (2026-12-09). Dot-sourced by BilletQuickEditor.ps1.
# STANDING RULE (all Billet software, Fast 2026-12-09): every product gets
# a detailed Instruction Manual (with screenshots / real pictures, very
# simple, one action per step) with keyboard shortcuts right in the manual,
# AND optional tooltips on every control (default ON, toggleable, saved).
# - Manual source: docs/INSTRUCTIONS.md (print-ready Markdown, shipped in
#   the installer). Topics are the ## headings; Search-Help searches it.
# - Tooltips: catalog below (plain words, shortcut in brackets). Toggle:
#   Help > Tooltips ON/OFF, saved to editor-settings.json in
#   %LOCALAPPDATA%\Billet Audio Works\Editor\ (TooltipsEnabled true/false).
#   Default ON for beginners. Off stays off until turned back on.
#Requires -Version 5.1

if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$script:HelpDir = $null
$script:HelpSettingsDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor'
$script:HelpSettingsFile = Join-Path $script:HelpSettingsDir 'editor-settings.json'

# Tooltip catalog - control name -> plain-word tooltip (shortcut in brackets).
# Keep each to one sentence if possible, two at most. No jargon. Never lie:
# if a step is a plan / best-effort, say so.
$script:TooltipCatalog = @{
    KillBtn        = 'Stuck? Kill all Billet and restart clean. Never touches Studio. (Ctrl+Shift+K)'
    TitleText      = 'Billet Audio Works - click for the Billet menu: projects, effects, grades, help, and more.'
    HelpBtn        = 'Open the full Instruction Manual, with pictures. (F1)'
    TooltipsBox    = 'Show tooltips - the little hints when you hover over a button. Turn off if they get in the way.'
    ProjectBox     = 'The Studio project to edit. Example: Bay 8 Studio Miami.'
    BinBox         = 'The bin in Studio with your clips. Example: Bay8 Fx30.'
    SourceDirBox   = 'Only if you tick Standalone - the folder on this computer with your clips.'
    ModeBox        = 'Pick the kind of edit: Social, Anime, Cruise, Birthday, or a character style.'
    CountSlider    = 'How many clips to cut. 1 to 50 - you choose, not fixed at 10.'
    SecondsBox     = 'How long each clip is, in seconds.'
    SongBox        = 'The song for this edit. Leave blank for Bay 8 - Three Step is the default.'
    VerticalBox    = 'Make it tall, 1080x1920, for TikTok / Reels / Shorts. (V)'
    StandaloneBox  = 'No Studio - cut plan + EDL/CSV from local files only.'
    FastBox        = 'Use the GPU / CUDA + fast proxies. Makes it quicker.'
    RamCacheBox    = 'Point the cache at a RAM disk, if you have one set up.'
    BrainlessBox   = 'Show only 3 panels: Footage / Timeline / Preview. (Ctrl+B)'
    SchoolBox      = 'Simple + safe, free for schools. No posting, Teaching Mode on. (Ctrl+Shift+S)'
    TeachingBox    = 'Explain every step in plain words as it runs. (F9)'
    LowGfxBox      = 'Flat look, 540p preview, proxies on. For old or weak computers. (F10)'
    StudentBox     = "The student's name, for their certificate."
    AssignmentBox  = 'Pick the class job: My First Edit, School News Clip, or Science Video.'
    SkinBox        = 'Change the look. Same buttons, different colours.'
    SkinPreviewBtn = 'Open the skin picture, full size.'
    PartsLibBox    = 'Where your 3D parts live. Reuse a part before building a new one.'
    ExplodedBtn    = 'See the editor taken apart into 8 parts. (Ctrl+E)'
    SecretBtn      = 'Pro / secret menu. Pro unlocks with your license file.'
    ShortcutsBtn   = 'See, search, and change every shortcut. (Ctrl+,)'
    DryRunBox      = 'Write the cut plan only. Touch nothing in Studio yet. Leave this ON until you are happy.'
    RunBtn         = 'Make the edit. (M)'
    BtnG           = 'Find the best moments, skip the boring bits. (G)'
    BtnO           = 'Tidy the project. (O)'
    BtnS           = 'Line the sound up with the picture. (S)'
    BtnT           = 'Cut the silences and dead air. (T)'
    BtnC           = 'Add words on screen. English + Spanish. (C)'
    BtnF           = 'Find music that fits. (F)'
    BtnA           = 'Make the sound clean and level. (A)'
    BtnV           = 'Make it tall, 1080x1920. (V)'
    BtnE           = 'Export every format at once. (E)'
    BtnR           = 'Find a clip that went missing. (R)'
    BtnN           = 'Save this as a new version. The old one stays safe. (N)'
    BtnP           = 'Make the thumbnail, caption, and post plan. (P)'
    BtnB           = 'Cut on the beat. (B)'
    TikTokBtn      = 'Browse TikTok next to the timeline. Browse only - never log in here.'
    InstagramBtn   = 'Browse Instagram next to the timeline. Browse only - never log in here.'
    YouTubeBtn     = 'Browse YouTube next to the timeline. Browse only - never log in here.'
    OpenBrowserBtn = 'Open the same page in your real browser.'
    FootagePanel   = 'Your clips. Pick one, it lands on the timeline. Hover + ~ to make it fullscreen.'
    TimelinePanel  = 'The useful middle panel - your cut + preview. Hover + ~ to make it fullscreen.'
    PreviewPanel   = 'What it looks like. Hover + ~ to make it fullscreen.'
}

function Get-Tooltip {
    param([string]$ControlName)
    if ($script:TooltipCatalog.ContainsKey($ControlName)) { return $script:TooltipCatalog[$ControlName] }
    return $null
}

function Get-EditorSettings {
    # Defaults: tooltips ON (beginners first), manual last topic remembered.
    # SuppressScriptErrors ON by default (v1.0.9, 2026-12-10): the Social
    # browser is the old IE control, and TikTok's JS throws script errors
    # in a loop - hiding them is the safe default, saved per user.
    $defaults = @{ TooltipsEnabled = $true; LastHelpTopic = '1. Your first edit in 5 steps'; SuppressScriptErrors = $true }
    if (Test-Path $script:HelpSettingsFile) {
        try {
            $saved = Get-Content $script:HelpSettingsFile -Raw | ConvertFrom-Json
            if ($null -ne $saved.TooltipsEnabled) { $defaults.TooltipsEnabled = [bool]$saved.TooltipsEnabled }
            if ($saved.LastHelpTopic) { $defaults.LastHelpTopic = [string]$saved.LastHelpTopic }
            if ($null -ne $saved.SuppressScriptErrors) { $defaults.SuppressScriptErrors = [bool]$saved.SuppressScriptErrors }
        } catch { }
    }
    return $defaults
}

function Set-SuppressScriptErrors {
    param([bool]$Enabled)
    $s = Get-EditorSettings
    $s.SuppressScriptErrors = $Enabled
    Save-EditorSettings $s
    return $Enabled
}

function Save-EditorSettings {
    param($Settings)
    New-Item -ItemType Directory -Force -Path $script:HelpSettingsDir | Out-Null
    $Settings | ConvertTo-Json | Out-File $script:HelpSettingsFile -Encoding utf8
}

function Set-TooltipsEnabled {
    param([bool]$Enabled)
    $s = Get-EditorSettings
    $s.TooltipsEnabled = $Enabled
    Save-EditorSettings $s
    return $Enabled
}

function Get-HelpTopics {
    param([string]$InstallDir)
    $file = Join-Path $InstallDir 'docs\INSTRUCTIONS.md'
    if (-not (Test-Path $file)) { $file = Join-Path $InstallDir 'INSTRUCTIONS.md' }
    if (-not (Test-Path $file)) { return @() }
    $topics = @()
    foreach ($line in (Get-Content $file)) {
        if ($line -match '^## (.+)$') { $topics += $Matches[1] }
    }
    return $topics
}

function Get-HelpTopic {
    param([string]$Topic, [string]$InstallDir)
    $file = Join-Path $InstallDir 'docs\INSTRUCTIONS.md'
    if (-not (Test-Path $file)) { $file = Join-Path $InstallDir 'INSTRUCTIONS.md' }
    if (-not (Test-Path $file)) { return "Instruction Manual not found. Reinstall the Billet Quick Editor, or open docs/INSTRUCTIONS.md in the install folder." }
    $lines = Get-Content $file
    $out = @(); $inTopic = $false
    foreach ($line in $lines) {
        if ($line -match '^## ') {
            if ($inTopic) { break }
            if ($line -eq "## $Topic") { $inTopic = $true; $out += $line }
            continue
        }
        if ($inTopic) { $out += $line }
    }
    if (-not $inTopic) { return "Topic not found: $Topic" }
    return ($out -join "`r`n")
}

function Search-Help {
    param([string]$Query, [string]$InstallDir)
    $file = Join-Path $InstallDir 'docs\INSTRUCTIONS.md'
    if (-not (Test-Path $file)) { $file = Join-Path $InstallDir 'INSTRUCTIONS.md' }
    if (-not (Test-Path $file)) { return @() }
    if (-not $Query) { return (Get-HelpTopics -InstallDir $InstallDir) }
    $hits = @()
    $current = ''
    foreach ($line in (Get-Content $file)) {
        if ($line -match '^## (.+)$') { $current = $Matches[1] }
        if ($line.ToLower().Contains($Query.ToLower()) -and $current -and $hits -notcontains $current) { $hits += $current }
    }
    return $hits
}
