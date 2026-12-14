; Billet-Quick-Editor-Setup.nsi
; ============================================================
; Billet Audio Works - Professional Video Editor for Studio
; Version 1.0.27 (2026-12-14, Fast): the Editor is its OWN program - the Billet MCP Gateway section is gone (the gateway ships only in Billet MCP Suite Setup); FFmpeg ships INSIDE the installer (bundled\ffmpeg-release-essentials.zip, gyan.dev, sha256-checked at build) so editing / beat detection works on a fresh PC with no download; built with the real tower art (Look A Gunmetal Orange) and the 50-file Effects pack.
; Version 1.0.26 (2026-12-14, T-006 pitfall audit on the Muse-Claude bridge): CLEAN UP built into the installer - third Start-page button "Clean Up..." plus a Start Menu shortcut run Billet-Editor-Cleanup.ps1 (ported from MCP Pro v1.3.12): lists leftovers from earlier or failed installs (temp logs, cancelled-install markers, stale install-pid, old install logs, old backups, broken Editor shortcuts, orphaned uninstall entries, Billet Fusion templates / scripts / LUTs left in Studio after the Editor is gone), then "Remove leftovers" or "Remove everything" (stop the Editor, run uninstall.exe, sweep what is left). Only Editor files - MCP Pro / Suite / AI Stems untouched. Stale version stamps fixed (bootstrap log said v1.0.24, Run-Billet-Silent-Install expected 1.0.21). Source only - no EXE built.
; Version 1.0.25 (2026-12-10, Fast hard correction: build the look OUT OF the 3D parts, Skin 1 only):
;   GUI frames are assembled from real library parts in Blender (Billet-GUI-Frames-Build.py) and
;   rendered at exact GUI size - Panel plates as frame bars, Bolt heads in corners, Meter bars as
;   glow strip, Knob as header dial, Dial+needle as tachometer gauge. Set-SkinTextures applies them
;   STRETCHED, never tiled. Skin 1 Gunmetal Orange only; skins 2-4 not built yet.
; Version 1.0.24 (2026-12-10, Fast: "make it look like the picture, exactly"): skin dropdown items were invisible (white on white, same class as tray-menu bug) - BilletQuickEditor.ps1 now has a full dark ComboBox template + ComboBoxItem style; Set-SkinTextures logs to skin-textures.log, fresh brush per panel, stronger glow; panel textures regenerated stronger; installer PRESERVES existing branding\skin-textures\*.png (tower Blender renders) instead of overwriting them; 3D-parts section now ships Billet-Parts-Render-Skins.py, Billet-Parts-ComfyUI-Polish.py and Run-Billet-Parts-Render.ps1 (they were never in the installer - the runner could never run on the tower).
; Version 1.0.22 (2026-12-10, Fast: editor text colours BACK + no PowerShell window + hang fix): same batch as Pro v1.3.8 - dark MUI colours + DarkInnerPageShow dark recolour removed, installer pages back to NSIS default light with black text (Fast: "looks goofy"); main install Exec -WindowStyle Hidden; taskkill via nsExec; Kill Switch shortcut Hidden; step-failure fallback Popup times out after 120 s and continues. Source only - no EXE built.
; Version 1.0.21 (2026-12-10): AUDIT FIXES, pitfall audit before build.
;   (1) Install-Billet-Editor.ps1 called Write-Warn, which does not exist
;   (only Warn) - outside the big try, so it would have died with no
;   install-done.txt and Setup.exe would poll 30 minutes. Now Warn.
;   (2) BilletQuickEditor.ps1 Get-Job shadowed PowerShell's built-in
;   Get-Job - renamed Get-EditorJob. (3) Startup skin restore set only
;   the left dropdown - the header dropdown stayed on Gunmetal Orange
;   after a restart; now restores through Set-SkinChoice (both synced).
;   (4) Uninstaller never deleted Billet-Antivirus-Exclusions.ps1 (shipped
;   since v1.0.20) or editor-settings.json - both deleted now.
;   (5) Antivirus steps text named the wrong product (Billet MCP Suite
;   Remote Control / Billet-MCP-Suite-Setup.exe) in both .ps1 files - now
;   Billet Quick Editor / Billet-Quick-Editor-Setup.exe. (6) Stale footer
;   text in the editor GUI (21.0.2.4 limits) updated to verified 21.2.1.7.
;   The v1.0.21 antivirus-exclusions call fix (call moved after the
;   Add-BilletAntivirusExclusions definition, out of the transcript catch
;   where it only ran on transcript failure AND died "not recognized")
;   was already in Install-Billet-Editor.ps1 source - this is the version
;   that ships it. Version bumped everywhere (VI, DisplayVersion,
;   registry, welcome/start pages, pre-launch log, mode-flags.json).
; Version 1.0.18 (2026-12-10): CLOBBERED-REGISTER ABORT - v1.0.17 STILL aborted after exit 0, even though TrimCRLF made the code read "[0] length 1". ROOT CAUSE (proven by tracing the code, and by Billet MCP Suite v1.3.2 which already learned this lesson): the exit code lived in scratch register $R1, and pollAfter calls GetLatestLogPath BETWEEN the "[0] length 1" DetailPrint and the ${If} $R1 != "0" test. GetLatestLogPath calls TrimCRLF, whose own comment says it "Uses $R0/$R1 only - callers must not rely on those across the call" - TrimCRLF leaves $R1 = the last character of the log filename ("g" from "install-001.log"). So the test became "g" != "0" = TRUE, the "installer stopped" box fired, OpenInstallLog ran Notepad, then Abort showed "Installation Aborted" - after a fully successful install. FIX (same as Billet MCP Suite v1.3.2): the exit code now lives in named Var $EditorExitCode, never in scratch $R1, through pollDone / pollAfter / timeout. Belt and braces: GetLatestLogPath now Push/Pop-preserves $R0 and $R1 around its TrimCRLF call, so no caller can be clobbered by it again.
; Version 1.0.20 (2026-12-10): ANTIVIRUS EXCLUSIONS (Fast: "need to tell users to do that also or do it automatically" + "open the folders directly also so user can copy paste directory") - the installer now tries Add-MpPreference -ExclusionPath for both Billet folders automatically (admin + Defender on, best effort, logged, never fails the install) and logs the plain manual steps when it could not; Billet-Antivirus-Exclusions.ps1 ships with the install and shows both folder paths with Open folder + Copy path buttons.
; Version 1.0.20 (2026-12-10, continued): NEW ORANGE 3D B ICON - Fast made a new thumbnail (chrome 3D B, glowing orange ring / inner glow on dark gunmetal) and asked for it as the Editor icon. Converted to branding\billet-quick-editor-b.ico (16/32/48/256) + .png; installer icon, uninstall icon, DisplayIcon and the Editor Desktop / Start Menu / Startup shortcuts now use it. The approved knob-B dial (branding\billet.ico + knob-b webp) is KEPT and still ships; the Kill Switch shortcut keeps it. The editor window itself now shows the new B icon too (BilletQuickEditor.ps1 loads branding\billet-quick-editor-b.png, guarded).
; Version 1.0.20 (2026-12-10, continued): NO PLAIN LOOK (Fast: "don't give me that plain look again! make sure it's right"). Proven in the MUI2 source on this machine: MUI_TEXTCOLOR defaults to black (000000) and this script never defined it, so with MUI_BGCOLOR 0E0E12 the welcome / finish title + text and every page header were BLACK ON NEAR-BLACK (unreadable), and MUI_BGCOLOR only ever colours the Welcome / Finish pages - License / Components / Directory were default grey. FIX: MUI_TEXTCOLOR EDEDEF (light text everywhere), MUI_DIRECTORYPAGE colours, and a DarkInnerPageShow custom SHOW function on the License / Components / Directory pages (installer + uninstaller Components) that paints the inner dialog light-on-dark and recolors the components treeview dark with an orange line colour via TVM_SETBKCOLOR / TVM_SETTEXTCOLOR / TVM_SETLINECOLOR. The license text box itself stays black-on-white on purpose (NSIS gives no text-colour control for it - a dark background there would be unreadable); the dark chrome around it is Billet. The step-failure pop-up (Install-Billet-Editor.ps1) and the Antivirus Exclusions window are now dark Billet dialogs too - no default-grey WinForms / WScript pop-ups remain in the install path. What NSIS itself cannot theme: the handful of NSIS MessageBox error/confirm boxes (Abort / Retry / timeout / uninstall preset question) are Win32 system dialogs by construction - listed, not fixable in NSIS.
; Version 1.0.20 (2026-12-10, continued): DisplayVersion registry value was stale ("1.0.18") - now "1.0.20".
; Version 1.0.19 (2026-12-10): SWITCHABLE SKINS FIX - audit of v1.0.18 vs the skins-v3 renders found Bunker Dark coded orange-gold (render is purple), Blueprint panel far too dark (render is bright steel blue), Apply-Skin touching only 9 elements while waveform / Hook Score / section rules / knob indicators / pill / glows stayed orange, the dropdown buried in the left panel (renders show it top-right in the header), the choice never saved on switch, and Preview opening the old v1 renders. Fixed in BilletQuickEditor.ps1 only: full skin tables, whole-shell in-place recolor, header dropdown synced with the left one, save to registry + skin.json on switch, Preview opens skins-v3 first.
; v1.0.18 GUI LOOK REBUILD (same version, BilletQuickEditor.ps1 only): the v1.0.17 GUI was a single flat form - rebuilt to the approved Look A / look-v3 3-panel hardware UI (knob-B dial header, Footage / Preview+Timeline / Social panels, waveform, CUT/GRADE/SOUND dials, Hook Score gauge, transport footer). All control Names preserved; no installer behaviour change.
; Version 1.0.17 (2026-12-10): TRAILING-CR ABORT - same bug as Billet MCP Suite v1.3.4 (Fast's install-006): PowerShell finished exit 0 and wrote install-done.txt, DetailPrint showed "exit code 0", yet NSIS showed the "installer stopped" box and Aborted. ROOT CAUSE: the .ps1 writes its marker files WITH a trailing CRLF ("0\r\n", install-latest.txt via Out-File) and NSIS FileRead strips the \n but LEAVES the \r, so $R1 was "0\r" - it PRINTS as "0" but "0\r" != "0", so the non-zero branch fired. Same \r also poisoned the PID ("27132\r" to taskkill) and the log path ("install-001.log\r" to Notepad). FIX: every FileRead of a marker file now goes through TrimCRLF (strips trailing \r and \n); pollAfter logs the code in brackets plus its length so a hidden character is visible next time. Post-PS file checks (SecRunSetup editor file) now ASK Abort / Retry / Ignore instead of silently Aborting a successful install.
; Version 1.0.16 (2026-12-10): SHARE-PACK REBUILD (Fast: "fix the share pack" - v1.0.14 install-001.log: job-based Compress-Archive failed instantly with an EMPTY error, and v1.0.15 only fixed the logging + summary lie). PS1 now builds the pack with three independent attempts (.NET ZipArchive in-process, Compress-Archive in-process, shipped fallback pack), each logging its REAL error, zip verified before success is claimed, Retry in post-install verify REBUILDS instead of re-checking a missing file. This NSI ships the rebuilt fallback pack (Billet-Effects-Pack.zip, 50 files) as Billet-Effects-Pack-fallback.zip in SecPresets.
; Version 1.0.15 (2026-12-10): POLL-LOOP FALL-THROUGH (same bug as Billet MCP Suite v1.3.2 - NSIS aborted on the FIRST 500 ms poll, sections after the bridge step never ran).
; Version 1.0.14 (2026-12-10): SILENT START + ANTIVIRUS DETECTION + NEVER-STUCK RULE - same level as Billet MCP Suite Setup v1.3.1.
;   SILENT START: new Start-Editor-After-Install.ps1 owns the editor start (finish-page box checked by default + silent path same ON default, /NoStart to skip, /StartEditor to force). Before this, the PS1 started the editor with a bare Start-Process (no PID, no verify, no log), the finish page had no start box, and Setup.exe /S /NoStart STILL opened the editor (NSIS never read /NoStart from the command line - SecStartNow is selected by default in /S runs). Fixed: RunEditorSetup now parses $CMDLINE /NoStart + /StartEditor (a specific /StartEditor wins over a generic /NoStart, same rule as Pro), the PS1 start is verified (PID + 2-second process check), the helper never starts a second copy (already-running = reuse), everything logs to logs\finish-start.log, never hangs, always exit 0.
;   ANTIVIRUS: new Get-AntivirusBlockReason in Install-Billet-Editor.ps1 (editor GUI present but engine gone, Defender Get-MpThreatDetection for Billet / Python paths, virus / quarantine note in the install-log tail) + Get-AntivirusHint in the start helper. Quarantined files now say WHY + whitelist steps (Windows Security > Exclusions for the install folder + Billet Audio Works) instead of a bare "file missing".
;   NEVER-STUCK: share-pack Compress-Archive now runs in a job with a 300-second timeout (was unbounded - the one local step with no timeout; dep downloads already had timeouts in the shared module). Trailing space on the install folder is trimmed + logged with [markers] (Billet MCP Suite v1.2.8 parity). Uninstaller now removes every file the installer ships (BilletHelp.ps1, Run-Billet-Silent-Install.ps1, Billet-Dependencies.ps1, Start-Editor-After-Install.ps1, docs\, dependencies.json, finish-start.log, silent-result.json, manual-downloads.txt, install-done / pid / cancel markers, branding\skins-v3).
;   PITFALL AUDIT (v1.0.14, standing rule - before EVERY build). Every foreseeable Editor failure, fixed or listed plainly:
;     FIXED BEFORE: PS 5.1 parse (ASCII-only, CP1252 parse 0 errors, v1.0.4) / no log when PowerShell never starts (pre-launch log, v1.0.4) / registry key missing before Set-ItemProperty (Set-EditorReg, v1.0.5) / transcript lock (deps module told the log is transcript-locked, v1.0.6) / RunEditorSetup before file sections (SecRunSetup last, v1.0.7) / ask-on-failure + download links, never exit 1 on first failure (v1.0.8) / social-browser script-error loop (about:blank + Silent + checkbox, v1.0.9) / pop-ups behind Setup (69682/69668 + topmost, v1.0.10) / host app open to install (deferred check, v1.0.11) / Cancel greyed out (async + poll + re-enable, v1.0.12) / blank exit code (atomic write + retry read, v1.0.13).
;     FIXED THIS BUILD: silent /NoStart ignored (see SILENT START above) / AV quarantine silent death (see ANTIVIRUS above) / Compress-Archive with no timeout (300s job timeout, warn + continue) / trailing-space install folder (trim + log) / uninstall leftovers (see above).
;     LISTED, NOT FIXED (plainly): old-version stale files - File lines overwrite same names on re-run, but a file RENAMED in a future version would be left behind; no stale-file sweep was added (no renames between 1.0.13 and 1.0.14 - only ADDED file is Start-Editor-After-Install.ps1). If a future version renames a file, add an explicit Delete for the old name. / Editor crash at launch for a non-AV reason - the start helper logs "not running 2 seconds later" + the install-log path; it does not diagnose the editor's own crash (the editor's own log is the next step). / winget / MSI dependency installs can show their own elevation prompts on locked-down machines; the shared module's timeouts bound them, but the prompt itself belongs to that installer, not this one. / npm warn + token handling: N/A - the Editor uses no npm/npx and has no token of its own (the gateway token belongs to Billet MCP Gateway). / Partial-folder repair: N/A - no npx setup in the Editor; a partial install folder is overwritten by the File lines on re-run.
; Version 1.0.13 (2026-12-10): BLANK-EXIT-CODE FIX - same as Billet MCP Suite v1.2.8: install-done.txt is now written atomically and NSIS pollDone retries an empty read (was "exit code ." when read mid-write).
; Version 1.0.12 (2026-12-10): CANCEL-STAYS-ENABLED + TIMEOUT (Fast: "fix that too" - Cancel was greyed out while Setup was stuck). Same fix as Billet MCP Suite v1.2.7: PowerShell runs ASYNC (Exec) with NSIS polling install-done.txt every 500 ms, Cancel re-enabled (IDCANCEL) on every poll, WriteCancelMarker kills the PowerShell tree by install-pid.txt (taskkill /F /T). NSIS poll timeout 30 minutes asks Retry / Cancel. Source only - makensis NOT run.
; Version 1.0.11 (2026-12-10): SILENT MODE (Fast) - Setup.exe /S runs with no pages and no pop-ups; NSIS passes -NonInteractive -Silent to the .ps1, so failed steps log + auto-continue and never hang. Opt-in only. Run-Billet-Silent-Install.ps1 (shipped in the installer) runs Setup.exe /S and writes silent-result.json (exit code + log path + skipped steps) for Muse. All failure MessageBoxes + the log Notepad are suppressed in silent mode.
; Version 1.0.11 (2026-12-10): DEFERRED-CHECK RULE (Fast) - NO host app needs to be open at install time. Studio missing/closed = check deferred to first launch, never a pop-up, never a failure. Components page: all section groups expanded by default (/e) so every sub-component is visible without clicking the folder.
; Version 1.0.10 (2026-12-10): TOPMOST-FOREGROUND FIX - error pop-ups opened BEHIND the Setup window, so Fast never saw them. WScript Popup now uses vbSystemModal (4096) + vbMsgBoxSetForeground (65536), WinForms fallback uses a TopMost owner form, every NSIS MessageBox is MB_TOPMOST|MB_SETFOREGROUND, and the log Notepad is brought to front on failure.
; Version 1.0.9 (2026-12-10): SOCIAL BROWSER SCRIPT-ERROR LOOP FIX - the Social panel is the old IE WebBrowser control; TikTok script errors looped forever, Yes/No never stopped them. BilletQuickEditor.ps1 now starts blank, sets ActiveX Silent, adds Stop / Close / Show + Hide-script-errors checkbox (ON by default, saved), wires Ctrl+Shift+B to toggle the panel, detects WebView2 Runtime with the official Microsoft link. Ask-on-failure + download links from v1.0.8 kept.
; Version 1.0.8 (2026-12-10): ASK-ON-FAILURE + DOWNLOAD LINKS - a failed step now stops and asks (Retry / Continue / Abort) in a visible pop-up instead of exit 1 killing the whole install; missing items get their official download link in the prompt, the log and manual-downloads.txt; PowerShell 5.1 check with the Microsoft WMF link; Studio check also gives the Blackmagic download link.
; Version 1.0.7 (2026-12-09): SECTION-ORDER FIX - RunEditorSetup ran inside SecEditor (the FIRST section), before SecPresets/SecStyles/SecShortcuts/SecSkins/SecSchool/Sec3DParts/SecBilletMCPGateway installed their files, yet Install-Billet-Editor.ps1 post-install verify threw when School templates were missing. With School Mode ticked (Fast's runs) that was a deterministic exit 1 AFTER the mode-flags step - the likely v1.0.5 install-002 cause. The PS1 also silently skipped the Studio preset copy and built a share pack with docs only, because presets/shortcuts did not exist yet. Fix: RunEditorSetup now runs in a final SecRunSetup section AFTER all file sections, so every verify check actually runs against installed files. Transcript-lock fix from v1.0.6 kept.
; Version 1.0.6 (2026-12-09): TRANSCRIPT LOCK FIX - deps module no longer Out-Files to the transcript-locked log; registry fix from v1.0.5 kept.
; Version 1.0.5 (2026-12-09): REGISTRY FIX - mode-flags block wrote
;   Set-ItemProperty to HKCU:\Software\Billet Audio Works\Editor BEFORE
;   the key was created (fresh install = key does not exist = "Cannot
;   find path", exit 1). All registry writes now go through Set-EditorReg,
;   which New-Item -Force creates the key FIRST. Billet MCP Suite unchanged
;   (v1.2.1, no Set-ItemProperty in its installer).
; Version 1.0.4 (2026-12-09): PS 5.1 PARSER FIX + UNINSTALL BUTTON + LOG ON FAILURE.
;   Same root cause as Billet MCP Suite v1.2.0: UTF-8-no-BOM em dashes broke
;   Windows PowerShell 5.1 parsing. ALL .ps1/.nsi files are now
;   ASCII-only (CP1252-simulated parse 0 errors). nsExec retry added.
; Version 1.0.4 (2026-12-09): NO-LOG FIX (same as Billet MCP Suite v1.1.2) + no planned text.
; Version 1.0.2 (2026-12-09): v1.0.1 + SMART DEPENDENCY DOWNLOADS.
;   The installer now downloads what is missing on WHOEVER's machine
;   (Billet-Dependencies.ps1, shared by all Billet installers): Python
;   3.12 (python.org), Node, FFmpeg (winget gyan.dev), VC++ Redist +
;   .NET 8 Desktop Runtime (Microsoft), Blender (winget), ComfyUI
;   (detect + comfy.org/download - no stable direct link). Detection
;   is general (registry both views, PATH, all drives, running
;   processes); present-and-good is SKIPPED, never reinstalled. One
;   retry, signature/size check, progress in the log; offline mode
;   continues and writes manual-downloads.txt. Studio / LUNA / Pro
;   Tools / Adobe are NEVER auto-downloaded (account / licence) -
;   detect-only with the official link.
; Version 1.0.1 (2026-12-09): v1.0.0 + INSTALL / UNINSTALL MENU.
;   The Components page is now a real menu: tick what to install
;   (Editor, Effects + Grades, Character Styles, Shortcuts, Skins,
;   School, Low Graphics, 3D Parts, Billet MCP Gateway, shortcuts/startup),
;   each with its size, description, required vs optional - and the
;   uninstaller shows the SAME menu so you can remove one component
;   without removing everything. Each section only installs its own
;   files; the PowerShell installer only verifies what was selected.
;   Nothing else changed from v1.0.0 (see the full spec below).
;
;   (Full v1.0.0 spec - preserved: beat detection, best-clip picker,
;   selectable clip count 1-50, all 20 forum-hate fixes, AI features,
;   social browser, all exports, 5 styles: David Martinez / Neon
;   Overdrive, Ichigo / Moon Fang, Goku / Aura Blast (flagship),
;   Megumi / Ten Shadows, Reggie Star = JJK character (Paper Trick -
;   confirmed by Fast 2026-12-09; slope 1.08/1.06/1.00, sat 1.15).
;   SCHOOL MODE (FREE), LOW GRAPHICS MODE, 3D EXPLODED VIEW (rendered /
;   image-based, NOT a real-time 3D engine), KILL SWITCH (permanent,
;   all Billet software), 3D PARTS LIBRARY (permanent default
;   C:\Rap Tyght\AI\3D Library), SWITCHABLE SKINS (4), KEYBOARD
;   SHORTCUTS (58 actions, 7 presets: Billet / Premiere / Studio /
;   Final Cut / After Effects / Vegas / CapCut; locked: ~ fullscreen,
;   Ctrl+~ second monitor, Ctrl+Shift+K Kill Switch), BILLET MCP
;   gateway (port 8001: Studio + Blender + ComfyUI + LUNA bridge).
;   Honest limits: on Studio 21.0.2.4 the MCP bridge cannot do
;   set_speed / add_transition / set_fades / keyframes ("requires
;   21.1+"); bit rate is not exposed in Studio - never quoted;
;   Power Grades (.drx) are NOT fabricated - created in Studio via
;   a gallery grab; installer ships .cube LUTs + CDL JSON + Fusion
;   .setting templates. DO NOT DELIVER the EXE/zip until Fast
;   approves the look.)
;
; A REAL Windows installer (NSIS / Modern UI 2). NOT a .bat file.
; Build: makensis Billet-Quick-Editor-Setup.nsi   (from the editor folder)
; Output: Billet-Quick-Editor-Setup.exe
; ============================================================
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "Sections.nsh"
!include "nsDialogs.nsh"
!include "FileFunc.nsh"
!insertmacro GetOptions

Name "Billet Audio Works Quick Editor for Studio"
BrandingText "Billet Audio Works"
OutFile "Billet-Quick-Editor-Setup.exe"
InstallDir "$LOCALAPPDATA\Billet Audio Works\Editor"
RequestExecutionLevel user

; Version 1.0.18 (2026-12-10): CLOBBERED-REGISTER ABORT (see header).
VIProductVersion "1.0.27.0"
VIAddVersionKey "CompanyName" "Billet Audio Works"
VIAddVersionKey "ProductName" "Billet Audio Works Quick Editor for Studio"
VIAddVersionKey "ProductVersion" "1.0.27"
VIAddVersionKey "FileVersion" "1.0.27"
VIAddVersionKey "FileDescription" "Billet Audio Works Quick Editor for Studio"
VIAddVersionKey "LegalCopyright" "Billet Audio Works"

; v1.0.22 REVERT (Fast 2026-12-10: editor install text colours back, "looks
; goofy"): the dark MUI colour defines are REMOVED, so installer pages are
; back to the NSIS default light pages with black text, as before v1.0.20.
; Branded bitmaps + orange 3D B icon stay. The editor / tray skins are NOT
; affected - this is the installer only.
; v1.0.20 NEW ICON: Fast's new orange 3D B thumbnail (chrome B, glowing
; orange ring on dark gunmetal). The approved knob-B dial (billet.ico)
; is kept and still ships - see SecEditor.
!define MUI_ICON "branding\billet-quick-editor-b.ico"
!define MUI_UNINSTALLICON "branding\billet-quick-editor-b.ico"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "branding\header.bmp"
!define MUI_WELCOMEFINISHPAGE_BITMAP "branding\welcome.bmp"
!define MUI_ABORTWARNING
!define MUI_CUSTOMFUNCTION_ABORT "WriteCancelMarker"
!define MUI_WELCOMEPAGE_TITLE "Billet Audio Works Quick Editor v1.0.27"
!define MUI_WELCOMEPAGE_TEXT "Welcome to setup by Billet Audio Works.$\r$\n$\r$\nThis installs the Billet Quick Editor for Studio: auto-edit on the beat, TikTok-style anime cuts, clean professional cuts, power grades and effects you can reuse - and send to your son, who installs this same Setup.exe on his machine.$\r$\n$\r$\nOn the next page, CHOOSE WHAT TO INSTALL: tick only what you want - Editor, Effects + Grades, Character Styles, Shortcuts, Skins, School Edition (free), 3D Parts and the shortcuts. The Billet MCP Gateway is not part of the Editor - it comes with Billet MCP Suite Setup. Unticked parts are simply not installed, and the uninstaller later shows the same menu so you can remove one part without removing everything.$\r$\n$\r$\nYou pick how many clips you want (1 to 50, default 10) - it is not fixed at 10. Safe mode never touches Timeline 1.$\r$\n$\r$\nYou need Studio 18.5 or newer already installed. This installer does not download Studio, and it never touches your Studio projects. It DOES download whatever else is missing on your machine - Python, Blender, ComfyUI and the runtimes - from their official sources, only if they are missing. FFmpeg comes inside this installer. Already installed = skipped."
!define MUI_FINISHPAGE_TEXT "Billet Audio Works Quick Editor is installed.$\r$\n$\r$\nOpen Billet Quick Editor from the Desktop or Start Menu, pick a bin, a mode, and how many clips (1-50), then Build. Dry run is on by default - it writes the cut plan first, before touching Studio.$\r$\n$\r$\nVerified live on Studio 21.2.1.7: speed, fades, transitions, Fusion comps and animated Fusion zoom all work through the bridge; Inspector keyframes are still closed by the Studio scripting API, so animated zoom uses the Fusion path.$\r$\n$\r$\nOn the finish page below, the start box is CHECKED by default: Open Billet Quick Editor now after install. Untick it if you do not want the editor opened yet. Silent install (Setup.exe /S): the editor starts by default too - pass /NoStart to skip it, or /StartEditor to force it. See logs\finish-start.log for what was started.$\r$\n$\r$\nTo change what is installed later, run this Setup.exe again, or use Settings > Apps > Billet Audio Works Quick Editor > Uninstall and pick the parts on the menu."

; FINISH PAGE START BOX (v1.0.14, same as Billet MCP Suite Setup v1.3.0).
; MUI finish page has exactly two checkboxes: RUN and SHOWREADME. RUN =
; the editor. Default is CHECKED: do NOT define MUI_FINISHPAGE_RUN_NOTCHECKED
; (MUI sets BM_SETCHECK 1 unless that is defined - verified in MUI2 Finish.nsh).
; Unticking leaves it off. The function Execs Start-Editor-After-Install.ps1,
; which never throws / never hangs and logs to logs\finish-start.log.
; In silent mode (/S) the finish page never shows, so the finish function
; never runs - StartAfterInstallSilent runs instead (same default: start,
; unless /NoStart).
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Open Billet Quick Editor now after install"
!define MUI_FINISHPAGE_RUN_FUNCTION "StartEditorAfterInstall"

Var LatestLogPath
Var StartBtnInstall
Var StartBtnUninstall
Var StartBtnCleanup
Var PreLaunchLogPath
Var PreLaunchLogName
; v1.0.18: named var for the installer exit code. The old code kept it in
; scratch $R1, and pollAfter called GetLatestLogPath (via TrimCRLF, which
; clobbers $R0/$R1) between reading it and testing it - $R1 became "g"
; (last char of "install-001.log") and a successful exit 0 Aborted.
; Same lesson as Billet MCP Suite v1.3.2 ($BilletExitCode). Never keep the exit code
; in a scratch register across a function call again.
Var EditorExitCode
Var EditorSkippedList  ; v1.0.22 NOTIFY-ON-STOP: skipped-steps list read from logs\skipped-steps.txt
Var EditorSkippedLine  ; v1.0.22 NOTIFY-ON-STOP: one line read from skipped-steps.txt

; WritePreLaunchLog (v1.0.4 NO-LOG FIX, same as Billet MCP Suite v1.1.2): NSIS
; writes a log itself BEFORE launching PowerShell, so a log exists even
; if PowerShell never starts. Fallback: %TEMP%\Billet-Quick-Editor-logs.
Function WritePreLaunchLog
  ClearErrors
  CreateDirectory "$INSTDIR\logs"
  ${IfNot} ${FileExists} "$INSTDIR\logs"
    CreateDirectory "$TEMP\Billet-Quick-Editor-logs"
    StrCpy $PreLaunchLogPath "$TEMP\Billet-Quick-Editor-logs"
  ${Else}
    StrCpy $PreLaunchLogPath "$INSTDIR\logs"
  ${EndIf}
  StrCpy $R8 1
  preLaunchLoop:
    IntFmt $R9 "%03u" $R8
    StrCpy $PreLaunchLogName "install-$R9.log"
    ${If} ${FileExists} "$PreLaunchLogPath\$PreLaunchLogName"
      IntOp $R8 $R8 + 1
      ${If} $R8 < 1000
        Goto preLaunchLoop
      ${EndIf}
    ${EndIf}
  StrCpy $PreLaunchLogPath "$PreLaunchLogPath\$PreLaunchLogName"
  FileOpen $0 "$PreLaunchLogPath" w
  ${IfNot} ${Errors}
    FileWrite $0 "Billet Quick Editor installer v1.0.27 - NSIS pre-launch log (built ${__DATE__} ${__TIME__})$\r$\n"
    FileWrite $0 "Install folder: $INSTDIR$\r$\n"
    FileWrite $0 "Log file: $PreLaunchLogPath$\r$\n"
    FileWrite $0 "If PowerShell never starts, or dies before its own log setup, THIS file is the record. It is written by Setup.exe itself, before PowerShell is launched.$\r$\n"
    FileClose $0
  ${EndIf}
  ClearErrors
  FileOpen $0 "$INSTDIR\logs\install-latest.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "$PreLaunchLogName"
    FileClose $0
  ${EndIf}
  ClearErrors
  FileOpen $0 "$TEMP\Billet-Quick-Editor-logs\install-latest.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "$PreLaunchLogName"
    FileClose $0
  ${EndIf}
FunctionEnd

Function AppendPreLaunchLog
  Exch $R0
  Push $R1
  ClearErrors
  FileOpen $R1 "$PreLaunchLogPath" a
  ${IfNot} ${Errors}
    FileWrite $R1 "$R0$\r$\n"
    FileClose $R1
  ${EndIf}
  Pop $R1
  Pop $R0
FunctionEnd
; ShowSkippedStepsBox (v1.0.22 NOTIFY-ON-STOP, Fast hard rule 2026-12-10):
; if something stops, Fast must be told - NEVER stop/hang silently. The
; .ps1 writes logs\skipped-steps.txt (one skipped step per line) inside
; Write-InstallDone, on EVERY exit path. If that file exists after a
; successful (exit 0) install, the INSTALLER ITSELF shows the list in a
; topmost pop-up before the finish page - a hidden PowerShell window must
; never mean a silent failure. Silent mode (/S): no pop-up, DetailPrint
; only - the user chose silent. Uses $R0/$R1 only; TrimCRLF is NOT used
; here because it would clobber $R1, which holds the open file handle.
; $EditorSkippedList is also DetailPrinted, so the list is in the log too.
Function ShowSkippedStepsBox
  IfFileExists "$INSTDIR\logs\skipped-steps.txt" 0 skippedDone
  StrCpy $EditorSkippedList ""
  StrCpy $R0 0
  FileOpen $R1 "$INSTDIR\logs\skipped-steps.txt" r
  ${If} ${Errors}
    Goto skippedDone
  ${EndIf}
  skippedRead:
    FileRead $R1 $EditorSkippedLine
    ${If} ${Errors}
      Goto skippedReadDone
    ${EndIf}
    IntOp $R0 $R0 + 1
    ${If} $R0 > 15
      StrCpy $EditorSkippedList "$EditorSkippedList... (more steps in the log)$\r$\n"
      Goto skippedReadDone
    ${EndIf}
    StrCpy $EditorSkippedList "$EditorSkippedList$EditorSkippedLine$\r$\n"
    Goto skippedRead
  skippedReadDone:
  FileClose $R1
  DetailPrint "Some install steps were skipped - showing the list to you now (never silent):"
  DetailPrint "$EditorSkippedList"
  ${If} ${Silent}
    Goto skippedDone
  ${EndIf}
  MessageBox MB_ICONEXCLAMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The install finished, but some steps were skipped:$\r$\n$\r$\n$EditorSkippedList$\r$\nWhat to do: read the install log at $LatestLogPath - it names the real error and the official download link for each skipped step. Or run this Setup.exe again - it is safe to re-run, and the skipped steps will be tried again." /SD IDOK
  skippedDone:
FunctionEnd

; TrimCRLF (v1.0.17): NSIS FileRead strips the \n but LEAVES the \r of a
; CRLF line ending in the string it returns. The .ps1 writes its marker
; files (install-done.txt, install-pid.txt, install-latest.txt) WITH a
; trailing CRLF ("0\r\n" - install-latest.txt via Out-File, which adds
; CRLF by default), so FileRead returned "0\r" - which PRINTS as "0"
; but does NOT equal "0". That is exactly what killed Pro install-006,
; and the Editor has the identical pattern: PS finished exit 0,
; DetailPrint showed "exit code 0", then the ${If} $R1 != "0" test was
; TRUE ("0\r" != "0"), so NSIS showed the "installer stopped" box and
; Aborted a successful install. The same \r also poisoned the PID
; ("27132\r" to taskkill) and the log path ("install-001.log\r" to
; Notepad). Every FileRead of a marker file now goes through this trim.
; Takes the value on the stack, strips trailing \r and \n, pushes the
; clean value back. Uses $R0/$R1 only - callers must not rely on those
; across the call.
Function TrimCRLF
  Exch $R0
  trimCRLFLoop:
    StrCpy $R1 $R0 1 -1
    ${If} $R1 == "$\r"
    ${OrIf} $R1 == "$\n"
      StrCpy $R0 $R0 -1
      Goto trimCRLFLoop
    ${EndIf}
  Push $R0
FunctionEnd

Function GetLatestLogPath
  ; v1.0.18: preserve $R0/$R1 across the TrimCRLF call below. TrimCRLF
  ; uses $R0/$R1 as scratch and leaves $R1 = the last character of the
  ; string it trimmed - before this fix, pollAfter called this function
  ; between reading the exit code into $R1 and testing $R1 != "0", so
  ; $R1 became "g" (last char of "install-001.log") and a successful
  ; exit 0 Aborted. The exit code itself now lives in $EditorExitCode,
  ; but this preserve makes the function safe for every caller.
  Push $R0
  Push $R1
  FileOpen $0 "$INSTDIR\logs\install-latest.txt" r
  ${If} ${Errors}
    StrCpy $LatestLogPath "$INSTDIR\logs\install-latest.txt"
  ${Else}
    FileRead $0 $1
    FileClose $0
    Push $1
    Call TrimCRLF
    Pop $1
    StrCpy $LatestLogPath "$INSTDIR\logs\$1"
  ${EndIf}
  Pop $R1
  Pop $R0
FunctionEnd

; CANCEL-STAYS-ENABLED (v1.2.7 Pro / v1.0.12 Editor, 2026-12-10, Fast:
; "fix that too" - Cancel was GREYED OUT while Setup was stuck on bridge
; setup, so he could not stop it). ROOT CAUSE: RunBridgeSetup /
; RunEditorSetup ran PowerShell with nsExec::ExecToLog, which BLOCKS the
; NSIS UI thread until PowerShell exits, and NSIS disables the Cancel
; button on the InstFiles page while a section is running. So a hung
; npx setup meant a hung Setup with no way out except Task Manager.
; FIX, two layers:
;   1. PowerShell is now launched ASYNC with the built-in Exec command
;      (returns at once, no wait), and NSIS POLLS for the done marker
;      the .ps1 writes when it exits (install-done.txt, exit code,
;      no newline). Sleep 500 ms between polls pumps the message queue,
;      so the Cancel button stays clickable. EnableInstallCancel
;      re-enables it (IDCANCEL = 2) on every poll, because NSIS
;      re-disables it while a section runs.
;   2. If the user clicks Cancel and confirms (MUI_ABORTWARNING),
;      MUI calls WriteCancelMarker, which now KILLS the PowerShell
;      child process tree (taskkill /F /T on the PID the .ps1 wrote to
;      install-pid.txt at start) and writes install-cancel.txt, so no
;      orphaned npx / node / python keeps running after Setup quits.
;      The .ps1 also polls for install-cancel.txt during bridge setup
;      and stops itself. Cancel exits cleanly: marker + log line
;      "cancelled by you", NO exit-1 error box, NO log Notepad.
;   3. NSIS poll timeout: if the .ps1 has not written its done marker
;      after 30 minutes, NSIS kills it and asks Retry / Cancel in a
;      topmost pop-up. The bridge step itself has its own shorter
;      timeout in the .ps1 (10 minutes absolute, 5 minutes with no
;      output progress), so a hung npx is caught there first.
; SILENT MODE: no pages and no Cancel button exist in /S runs; the
; poll loop still runs (done marker + 30-minute timeout), the
; EnableInstallCancel call is skipped. NOT live-tested on Windows yet:
; this is source only, makensis deliberately NOT run (that would build
; an EXE), so the async + poll + cancel path needs a tower run before
; anyone claims Cancel works live.
Function EnableInstallCancel
  GetDlgItem $0 $HWNDPARENT 2
  ${If} $0 != 0
    System::Call 'user32::EnableWindow(i $0, i 1)'
  ${EndIf}
FunctionEnd
Function KillInstallerPowerShell
  ; Kill the PowerShell installer child (and its npx / node / python
  ; children) by the PID it wrote to install-pid.txt at start. Used
  ; by WriteCancelMarker (user clicked Cancel) and by the poll timeout.
  ; If there is no PID file, there is nothing to kill - do not fail.
  IfFileExists "$INSTDIR\logs\install-pid.txt" killPidFound 0
  Return
  killPidFound:
  FileOpen $0 "$INSTDIR\logs\install-pid.txt" r
  ${If} ${Errors}
    Return
  ${EndIf}
  FileRead $0 $R5
  FileClose $0
  Push $R5
  Call TrimCRLF
  Pop $R5
  ${If} $R5 != ""
    ; v1.0.22: taskkill via nsExec (hidden) - ExecWait flashed a console window.
    nsExec::ExecToLog '"$WINDIR\System32\taskkill.exe" /F /T /PID $R5'
    Pop $0  ; nsExec pushes taskkill's exit code - discarded.
    Push "Cancel: stopped the installer process tree (PowerShell PID $R5, with its npx / node children)."
    Call AppendPreLaunchLog
  ${EndIf}
  ClearErrors
  FileOpen $0 "$INSTDIR\logs\install-cancel.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "Install cancelled by you (Cancel clicked in Setup). The installer process was stopped. The numbered install log for this run is named in install-latest.txt in the same folder.$\r$\n"
    FileClose $0
  ${EndIf}
FunctionEnd

Function WriteCancelMarker
  ; CANCEL (v1.0.12): stop the PowerShell child process tree FIRST,
  ; so no orphaned process keeps running after Setup quits.
  Call KillInstallerPowerShell
  ClearErrors
  FileOpen $0 "$INSTDIR\logs\install-cancelled.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "Install cancelled by user. The numbered install log for this run is named in install-latest.txt in the same folder.$\r$\n"
    FileClose $0
  ${EndIf}
FunctionEnd



; StartPage (v1.0.4): first screen, with an UNINSTALL button next to
; Install. See Billet-Pro-Setup.nsi for the same pattern.
Function StartPage
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Abort
  ${EndIf}
  ; v1.0.20 NO PLAIN LOOK: this first screen was a default-grey nsDialogs
  ; page. Dark dialog + light labels to match the rest of the installer.
  ; (Themed buttons keep their Windows look - NSIS cannot recolour them
  ; with XPStyle on - but the dialog around them is Billet dark now.)
  ; v1.0.22: dialog background back to NSIS default (light) - no dark SetCtlColors.
  ${NSD_CreateLabel} 0 0 100% 24u "Billet Audio Works Quick Editor v1.0.27 - Billet Audio Works$\r$\nInstall the Editor, or uninstall it if it is already on this machine."
  Pop $R1
  ${NSD_CreateButton} 0 40u 31% 14u "Install Editor"
  Pop $StartBtnInstall
  ${NSD_OnClick} $StartBtnInstall OnClickStartInstall
  ${NSD_CreateButton} 34% 40u 31% 14u "Uninstall Editor"
  Pop $StartBtnUninstall
  ${NSD_OnClick} $StartBtnUninstall OnClickStartUninstall
  ; v1.0.26: Clean Up built into the installer (Fast's rule for every installer, same as MCP Pro v1.3.12).
  ${NSD_CreateButton} 68% 40u 31% 14u "Clean Up..."
  Pop $StartBtnCleanup
  ${NSD_OnClick} $StartBtnCleanup OnClickStartCleanup
  ${NSD_CreateLabel} 0 90u 100% 24u "Clean Up finds and removes leftovers from earlier or failed Billet Quick Editor installs (it shows the list first), or removes the Editor completely. Your other Billet apps are not touched."
  Pop $R1
  ${NSD_CreateLabel} 0 62u 100% 24u "Install continues with Welcome, License, Components and Folder. Uninstall uses the same component menu - only installed parts are pre-ticked."
  Pop $R1
  nsDialogs::Show
FunctionEnd
Function OnClickStartInstall
  SendMessage $HWNDPARENT 0x408 1 0
FunctionEnd
Function OnClickStartCleanup
  ; v1.0.26: runs from $PLUGINSDIR so it works even when nothing is installed
  ; (leftovers of a failed install) - stays on the start page afterwards.
  InitPluginsDir
  SetOutPath "$PLUGINSDIR"
  File "scripts\Billet-Editor-Cleanup.ps1"
  File "branding\billet-quick-editor-b.ico"
  ExecWait '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$PLUGINSDIR\Billet-Editor-Cleanup.ps1"'
FunctionEnd
Function OnClickStartUninstall
  IfFileExists "$INSTDIR\uninstall.exe" uninstallFound 0
  IfFileExists "$LOCALAPPDATA\Billet Audio Works\Editor\uninstall.exe" uninstallFoundLocal 0
  MessageBox MB_ICONINFORMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "Billet Quick Editor is not installed yet (no uninstall.exe found in $INSTDIR). Nothing to uninstall - use Install to install it." /SD IDOK
  Return
  uninstallFoundLocal:
    ExecWait '"$LOCALAPPDATA\Billet Audio Works\Editor\uninstall.exe"'
    Quit
  uninstallFound:
    ExecWait '"$INSTDIR\uninstall.exe"'
    Quit
FunctionEnd
; OpenInstallLog (v1.0.4): open the install log in Notepad, ONLY on
; failure. Never called on a successful install.
Function OpenInstallLog
  Call GetLatestLogPath
  IfFileExists "$LatestLogPath" logFound 0
  IfFileExists "$PreLaunchLogPath" preFound 0
  Return
  preFound:
    Exec '"$WINDIR\notepad.exe" "$PreLaunchLogPath"'
    Call BringNotepadToFront
    Return
  logFound:
    Exec '"$WINDIR\notepad.exe" "$LatestLogPath"'
    Call BringNotepadToFront
FunctionEnd
; BringNotepadToFront (v1.2.5 Pro / v1.0.10 Editor, 2026-12-10, Fast):
; the log Notepad opened BEHIND other windows, same as the pop-ups.
; Find the Notepad window, restore it, put it topmost, then set it
; foreground. Topmost is dropped again at once (HWND_NOTOPMOST) so
; it stays in front for this moment but does not pin itself forever.
Function BringNotepadToFront
  Sleep 700
  System::Call 'user32::FindWindowA(t "Notepad", i 0) i .r0'
  ${If} $0 != 0
    System::Call 'user32::ShowWindow(i $0, i 9)'
    System::Call 'user32::SetWindowPos(i $0, i -1, i 0, i 0, i 0, i 0, i 0x0043)'
    System::Call 'user32::SetForegroundWindow(i $0)'
    System::Call 'user32::SetWindowPos(i $0, i -2, i 0, i 0, i 0, i 0, i 0x0043)'
  ${EndIf}
FunctionEnd

Function .onInstFailed
  ; SILENT MODE (v1.0.11): never open Notepad on failure - a silent run
  ; has no user at the screen to read it; the log path is in the
  ; pre-launch log and in silent-result.json.
  ${IfNot} ${Silent}
    Call OpenInstallLog
  ${EndIf}
FunctionEnd

; DarkInnerPageShow (v1.0.20 NO PLAIN LOOK, v1.0.22 REVERT): the dark
; painting is REMOVED - installer pages are back to NSIS default light,
; so the inner dialog and the Components tree need no recolouring.
; What is left is the finish-page start box (1200) from the v1.0.21
; fix: BUTTON-class, unthemed + black-on-transparent. Guarded: a page
; without 1200 just skips it. The License text box is left alone, as
; always - it stays a readable black-on-white document.
; Two functions share one macro body: the uninstaller can only Call
; functions named un.*, so un.DarkInnerPageShow exists for the
; uninstaller pages.
!macro DARK_INNER_PAGE_SHOW_BODY
  FindWindow $R0 "#32770" "" $HWNDPARENT
  ${If} $R0 != 0
    ; v1.0.22: components tree back to NSIS default (white) - dark recolour removed.
    ; Finish-page start box (v1.0.21 live-test fix, 2026-12-10, same bug as
    ; Billet MCP Suite v1.3.6 Look page): the finish checkbox (1200, "Open
    ; Billet Quick Editor now after install") is BUTTON-class, so Windows
    ; visual styles draw its text black and ignore SetCtlColors.
    ; Untheme it, then black-on-transparent. Guarded: a page without
    ; 1200 just skips it.
    GetDlgItem $R1 $R0 1200
    ${If} $R1 != 0
      System::Call 'UxTheme::SetWindowTheme(i $R1, w "", w "")'
      SetCtlColors $R1 "000000" ""
    ${EndIf}
  ${EndIf}
!macroend
Function DarkInnerPageShow
  !insertmacro DARK_INNER_PAGE_SHOW_BODY
FunctionEnd
Function un.DarkInnerPageShow
  !insertmacro DARK_INNER_PAGE_SHOW_BODY
FunctionEnd

Page custom StartPage
!insertmacro MUI_PAGE_WELCOME
!define MUI_PAGE_CUSTOMFUNCTION_SHOW DarkInnerPageShow
!insertmacro MUI_PAGE_LICENSE "BilletAudioWorks-License.txt"
!define MUI_PAGE_CUSTOMFUNCTION_SHOW DarkInnerPageShow
!insertmacro MUI_PAGE_COMPONENTS
!define MUI_PAGE_CUSTOMFUNCTION_SHOW DarkInnerPageShow
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
; v1.0.21 live-test fix (2026-12-10): DarkInnerPageShow was NOT hooked for
; the finish page, so its start checkbox (1200) was never recoloured -
; same themed-black-text bug as Pro v1.3.6.
!define MUI_PAGE_CUSTOMFUNCTION_SHOW DarkInnerPageShow
!insertmacro MUI_PAGE_FINISH
!define MUI_PAGE_CUSTOMFUNCTION_SHOW un.DarkInnerPageShow
!insertmacro MUI_UNPAGE_CONFIRM
!define MUI_PAGE_CUSTOMFUNCTION_SHOW un.DarkInnerPageShow
!insertmacro MUI_UNPAGE_COMPONENTS
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "English"

; ============================================================
; INSTALLER - component menu (tick what to install)
; Sizes are AddSize in KB, so the Components page shows the
; space each part needs and the total for what you ticked.
; ============================================================
SectionGroup /e "Billet Quick Editor" SecGrpEditor
Section "Billet Quick Editor (required)" SecEditor
  SectionIn RO
  AddSize 1024
  SetOutPath "$INSTDIR"
  File "scripts\BilletQuickEditor.ps1"
  File "scripts\BilletQuickEditor-Engine.py"
  File "scripts\Billet-Kill-Switch.ps1"
  File "scripts\BilletShortcuts.ps1"
  File "scripts\BilletHelp.ps1"
  File "scripts\Install-Billet-Editor.ps1"
  File "scripts\Start-Editor-After-Install.ps1"
  File "scripts\Run-Billet-Silent-Install.ps1"
  File "scripts\Billet-Dependencies.ps1"
  File "scripts\Billet-Antivirus-Exclusions.ps1"
  File "scripts\Billet-Remove-Exclusions.ps1"
  File "scripts\Billet-Editor-Cleanup.ps1"  ; v1.0.27 Clean Up (also on the Setup start page)
  File "BilletAudioWorks-License.txt"
  ; v1.0.27: FFmpeg ships inside the installer (Billet-Dependencies.ps1 uses it before any download).
  SetOutPath "$INSTDIR\bundled"
  File "bundled\ffmpeg-release-essentials.zip"
  File "bundled\FFMPEG-LICENSE.txt"
  SetOutPath "$INSTDIR"
  File "README-Billet-Quick-Editor.md"
  File "school-mode-spec.md"
  SetOutPath "$INSTDIR\docs"
  File "docs\INSTRUCTIONS.md"
  File "docs\TOOLTIPS.md"
  File "docs\DEPENDENCIES.md"
  SetOutPath "$INSTDIR\branding"
  File "branding\welcome.bmp"
  File "branding\header.bmp"
  File "branding\hero.jpg"
  File "branding\billet.ico"
  ; v1.0.20 NEW ICON: Fast's new orange 3D B (chrome B, glowing orange
  ; ring on dark gunmetal) - installer icon, shortcuts and DisplayIcon.
  ; The knob-B dial above is KEPT (exploded-view dial reuses it).
  File "branding\billet-quick-editor-b.ico"
  File "branding\billet-quick-editor-b.png"
  File "branding\billet-quick-editor-b-512.png"
  ; Reused 3D part: the APPROVED knob-B dial (3D B in the dial) - the
  ; exploded-view dial assembly reuses this, no new dial was generated.
  SetOutPath "$INSTDIR\branding\icons"
  File "..\branding\icons\media-generation-billet-icon-knob-b-0-50464163-ef8d-4505-93f6-6dcd0c946ac5.webp"
  ; v1.0.20 NEW ICON: the new orange 3D B thumbnail itself, kept with the icons.
  File "..\branding\icons\media-generation-billet-orange-3d-b-thumbnail-0-c07c0259-9503-417b-8a46-72c7416cdb81.webp"
  SetOutPath "$INSTDIR"
  ; NOTE (v1.0.7 section-order fix): RunEditorSetup is NOT called here
  ; any more. It used to run in this FIRST section, before the Presets /
  ; Styles / Shortcuts / Skins / School / 3D Parts / Billet MCP Gateway
  ; sections installed their files - yet the .ps1 post-install verify
  ; threw when School templates were missing, a deterministic exit 1
  ; whenever School Mode was ticked. It now runs in SecRunSetup, the
  ; final section after all file sections (see below).
  IfFileExists "$INSTDIR\BilletQuickEditor.ps1" editorOk 0
    Call GetLatestLogPath
    ${IfNot} ${Silent}
      MessageBox MB_ICONSTOP|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "Install failed: the editor file is missing from $INSTDIR.$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-Quick-Editor-Setup.exe again." /SD IDOK
    ${Else}
      DetailPrint "Silent mode: editor file is missing from $INSTDIR - no pop-up shown, see $LatestLogPath."
    ${EndIf}
    Abort
  editorOk:
  ; Share-pack check + component record live in .onInstSuccess (after
  ; all sections - SecEditor cannot reference later sections here).
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "DisplayName" "Billet Audio Works Quick Editor for Studio"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "Publisher" "Billet Audio Works"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "DisplayVersion" "1.0.27"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "DisplayIcon" "$INSTDIR\branding\billet-quick-editor-b.ico"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "NoModify" "1"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor" "NoRepair" "1"
  WriteRegStr HKCU "Software\Billet Audio Works\Editor" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "Software\Billet Audio Works\Editor" "Version" "1.0.27"
  WriteRegStr HKCU "Software\Billet Audio Works\Editor" "3DPartsLibrary" "C:\Rap Tyght\AI\3D Library"
  DetailPrint "3D Parts Library (permanent): C:\Rap Tyght\AI\3D Library - exploded parts check it first, branding assets are the fallback."
  DetailPrint "Instruction Manual + Tooltips (standing rule, all Billet software): docs\INSTRUCTIONS.md - full manual with real screenshots, very simple, shortcuts right in it (Help > Instruction Manual, F1 / Ctrl+H). Tooltips ON by default, toggle in Help, saved to editor-settings.json."
  WriteUninstaller "$INSTDIR\uninstall.exe"
SectionEnd

; SMART DEPENDENCIES (2026-12-09, Fast): this section installs
; nothing by itself - it is the menu entry that says the installer
; downloads what is missing. The real work is in
; scripts\Billet-Dependencies.ps1, called by Install-Billet-Editor.ps1:
; Python 3.12 (python.org), FFmpeg (winget gyan.dev), VC++ Redist +
; .NET 8 Desktop Runtime (Microsoft), Blender (winget, only if 3D
; Parts is ticked), ComfyUI (detect + comfy.org/download, only if
; Billet MCP Gateway is ticked). Already-there-and-good is skipped, never
; reinstalled. One retry, signature/size check, progress in the
; numbered log; offline mode writes manual-downloads.txt and keeps
; going. Studio / LUNA / Pro Tools / Adobe are NEVER auto-downloaded.
Section "Required dependencies - auto-downloaded if missing" SecDeps
  SectionIn RO
  AddSize 0
  DetailPrint "Smart dependencies: this installer downloads what is missing on YOUR machine from the official source only - Python 3.12, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime, Blender (if 3D Parts is ticked), ComfyUI (only for 3D Parts, if missing). Already installed and new enough = skipped, never reinstalled. No internet? It keeps going with what is there and writes manual-downloads.txt in the logs folder with the official links."
  DetailPrint "Never auto-downloaded (account / licence): Studio, LUNA, Pro Tools, Adobe apps. The installer detects them and tells you where to get them."
SectionEnd

Section "Effects + Power Grades library" SecPresets
  AddSize 3500
  SetOutPath "$INSTDIR\presets\luts"
  File "presets\luts\Billet-Anime-Pop.cube"
  File "presets\luts\Billet-Birthday-Gentle.cube"
  File "presets\luts\Billet-Clean-Social.cube"
  File "presets\luts\Billet-Warm-Cruise.cube"
  SetOutPath "$INSTDIR\presets\cdl"
  File "presets\cdl\Billet-Anime-Pop.json"
  File "presets\cdl\Billet-Birthday-Gentle.json"
  File "presets\cdl\Billet-Clean-Social.json"
  File "presets\cdl\Billet-Flash-Impact.json"
  File "presets\cdl\Billet-Warm-Cruise.json"
  SetOutPath "$INSTDIR\presets\fusion"
  File "presets\fusion\Billet-Flash-Frame.setting"
  File "presets\fusion\Billet-Glitch-RGB.setting"
  File "presets\fusion\Billet-Shake.setting"
  File "presets\fusion\Billet-Zoom-Punch.setting"
  DetailPrint "Effects + grades: Fusion templates, .cube LUTs, CDL presets. Power Grades (.drx) are created in Studio via a gallery grab - they are not fabricated."
SectionEnd

Section "Character Styles - Goku, Ichigo, David, Megumi, Reggie" SecStyles
  AddSize 4390
  SetOutPath "$INSTDIR\presets\luts"
  File "presets\luts\Billet-David-Martinez.cube"
  File "presets\luts\Billet-Goku.cube"
  File "presets\luts\Billet-Ichigo-Kurosaki.cube"
  File "presets\luts\Billet-Megumi-Fushiguro.cube"
  File "presets\luts\Billet-Reggie-Star.cube"
  SetOutPath "$INSTDIR\presets\cdl"
  File "presets\cdl\Billet-David-Martinez.json"
  File "presets\cdl\Billet-Goku.json"
  File "presets\cdl\Billet-Ichigo-Kurosaki.json"
  File "presets\cdl\Billet-Megumi-Fushiguro.json"
  File "presets\cdl\Billet-Reggie-Star.json"
  SetOutPath "$INSTDIR\presets\fusion"
  File "presets\fusion\Billet-David-Martinez.setting"
  File "presets\fusion\Billet-Goku.setting"
  File "presets\fusion\Billet-Ichigo-Kurosaki.setting"
  File "presets\fusion\Billet-Megumi-Fushiguro.setting"
  File "presets\fusion\Billet-Reggie-Star.setting"
  SetOutPath "$INSTDIR\presets"
  File "presets\CHARACTER-STYLES.md"
  SetOutPath "$INSTDIR"
  ; v1.0.16 SHARE-PACK FALLBACK: prebuilt pack (this same source tree, rebuilt
  ; 2026-12-10, 50 files) - the installer only copies it into place if the
  ; live zip build fails; New-SharePack deletes it once a verified pack exists.
  ; OPTIONAL AT BUILD TIME (2026-12-10, GitHub prep): the GitHub repo ships
  ; source only, no zip - a checkout without Billet-Effects-Pack.zip next to
  ; this NSI still builds, and the installer builds the share pack live at
  ; install time instead (the fallback only matters if the live build fails).
  ; To include it, drop a Billet-Effects-Pack.zip beside this file before
  ; running makensis. The tower build always has it.
  !if /FileExists "Billet-Effects-Pack.zip"
  File /oname=Billet-Effects-Pack-fallback.zip Billet-Effects-Pack.zip
  !endif
  ; NOTE: presets\formats\ is intentionally EMPTY - the old Reggie TikTok-editor
  ; format preset was dropped and deleted 2026-12-09 (Reggie is the JJK Paper
  ; Trick character now). No formats File line here: NSIS errors on an empty glob.
  DetailPrint "Character styles: Neon Overdrive (David), Moon Fang (Ichigo), Aura Blast (Goku), Ten Shadows (Megumi), Paper Trick (Reggie Star, JJK character)."
SectionEnd

Section "Keyboard Shortcuts - 7 presets + map" SecShortcuts
  AddSize 128
  SetOutPath "$INSTDIR\shortcuts"
  File "shortcuts\shortcuts.json"
  File "shortcuts\shortcuts-billet.json"
  File "shortcuts\shortcuts-premiere.json"
  File "shortcuts\shortcuts-studio.json"
  File "shortcuts\shortcuts-finalcut.json"
  File "shortcuts\shortcuts-aftereffects.json"
  File "shortcuts\shortcuts-vegas.json"
  File "shortcuts\shortcuts-capcut.json"
  File "shortcuts\SHORTCUTS.md"
  DetailPrint "Keyboard shortcuts: 58 actions, 7 presets (Billet / Premiere / Studio / Final Cut / After Effects / Vegas / CapCut) + the Shortcut Map (Ctrl+,). Locked in every preset: ~ fullscreen, Ctrl+~ second monitor, Ctrl+Shift+K Kill Switch."
SectionEnd

Section "Skin 1 - Gunmetal Orange (built from 3D parts)" SecSkins
  AddSize 5300
  SetOutPath "$INSTDIR\branding\skins"
  File "branding\skins\*.webp"
  SetOutPath "$INSTDIR\branding\skins-v3"
  File "branding\skins-v3\*.webp"
  SetOutPath "$INSTDIR\branding\look-v2"
  File "branding\look-v2\*.jpg"
  SetOutPath "$INSTDIR\branding\look-v3"
  File "branding\look-v3\*.jpg"
  SetOutPath "$INSTDIR\branding\look-v4"
  File "branding\look-v4\*.webp"
  ; v1.0.22 LOOK: baked 3D skin textures (brushed gunmetal / carbon fibre /
  ; riveted blueprint steel / bunker) + 3D knob faces - the panels and dials
  ; use these, not flat colours. Generated by branding\skin-textures\
  ; generate-skin-textures.py; Blender renders replace the knob faces when
  ; the tower parts batch has run.
  ; v1.0.25: Skin 1 frames are ALWAYS installed (overwrite). The old
  ; preserve trap (skip all textures if skin1-panel.png exists) kept the
  ; HORRIBLE v1 frames on Fast's tower through every reinstall - the v1.0.25
  ; reinstall alone could never deliver the new frames. The shipped v3
  ; renders ARE the tower-quality Blender renders now (same scripts, same
  ; parts), so overwriting is correct. The old v1 frames were judged
  ; horrible by Fast, so there is nothing worth preserving.
  SetOutPath "$INSTDIR\branding\skin-textures"
  File "branding\skin-textures\*.png"
  DetailPrint "Skin textures: Skin 1 v3 frames installed (built from the 3D parts - header/left/centre/right/footer + gauge + knob)."
  ; v1.0.25: SKIN 1 ONLY - the other skins are NOT built yet, so the
  ; installer must not promise them.
  DetailPrint "Skins: Gunmetal Orange ONLY in this build (Skin 1, built from the 3D parts). Carbon Gold / Blueprint Cyan / Bunker Dark are not built yet - the Skin dropdown shows Gunmetal Orange only."
SectionEnd
SectionGroupEnd

SectionGroup /e "Modes" SecGrpModes
Section "School Edition (Free)" SecSchool
  AddSize 32
  SetOutPath "$INSTDIR\presets\school"
  File "presets\school\*.json"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Editor" "SchoolMode" 1
  DetailPrint "School Edition (Free): SchoolMode=1 written - School Mode pre-enabled at first run."
  DetailPrint "School Edition (Free): teacher dashboard, classroom mode, assignments, certificates, safe mode (no posting, social locked to teacher-approved list), Teaching Mode on by default. Free for schools, teachers and students. One installer covers a whole lab (multi-seat, no per-seat key). Pro is paid - pricing to be confirmed by Fast."
SectionEnd
Section "Low Graphics Mode" SecLowGfx
  AddSize 1
  WriteRegDWORD HKCU "Software\Billet Audio Works\Editor" "LowGraphics" 1
  DetailPrint "Low Graphics Mode: LowGraphics=1 written - flat UI, 540p preview, proxies always on."
  DetailPrint "Low Graphics Mode: flat UI (no 3D glow, no animated previews), 540p preview, proxies always on, effect previews as stills. The installer also auto-detects weak hardware (no dedicated GPU / under 8 GB RAM / no CUDA) and enables this on its own if the machine needs it."
SectionEnd
SectionGroupEnd

SectionGroup /e "3D" SecGrpMCP
Section "3D Parts scripts - Blender + ComfyUI" Sec3DParts
  AddSize 32
  SetOutPath "$INSTDIR\scripts\3d-parts"
  File "scripts\3d-parts\Billet-Parts-Blender.py"
  File "scripts\3d-parts\Billet-Parts-Render-Skins.py"
  File "scripts\3d-parts\Billet-GUI-Frames-Build.py"
  File "scripts\3d-parts\Billet-GUI-Frames-Build-v2.py"
  File "scripts\3d-parts\Billet-GUI-Frames-Build-v3.py"
  File "scripts\3d-parts\Billet-Parts-ComfyUI-Polish.py"
  File "scripts\3d-parts\Run-Billet-Parts-Render.ps1"
  File "scripts\3d-parts\Billet-Parts-ComfyUI-Workflow.json"
  File "scripts\3d-parts\Run-Billet-Parts.ps1"
  File "scripts\3d-parts\README-3D-Parts.md"
  DetailPrint "3D parts scripts (tower-local): Blender procedural parts, ComfyUI workflow (model slots CONFIRMED 2026-12-09: Qwen qwen_image_2512_fp8_e4m3fn.safetensors, ZImageTurbo z_image_turbo_int8_convrot.safetensors, Hunyuan3D v2.1 hunyuan_3d_v2.1.safetensors - never run with guessed checkpoints), tower runner, README."
SectionEnd
SectionGroupEnd

; RunEditorSetup (v1.0.7): the PowerShell installer runs HERE, after
; every file section above has installed its files - never in SecEditor
; (see the note there). That is what makes the .ps1 post-install verify
; real: presets, shortcuts, skins, school templates, 3D parts and MCP
; files all exist by now, so a missing one is a real failure, and the
; Studio preset copy + share pack are built from the full install.
Section "Run Billet Quick Editor installer (final step)" SecRunSetup
  SectionIn RO
  AddSize 0
  Call RunEditorSetup
  IfFileExists "$INSTDIR\BilletQuickEditor.ps1" runOk 0
  runMissing:
  ; v1.0.17 ASK-DON'T-ABORT (same as Billet MCP Suite v1.3.4): a missing file no longer
  ; Aborts a successful install outright. Interactive runs ask: Abort =
  ; stop now, Retry = check for the file again, Ignore = continue anyway
  ; (the choice is logged). Silent runs keep the old behaviour (log +
  ; Abort) - nobody is there to ask.
    Call GetLatestLogPath
    ${IfNot} ${Silent}
      MessageBox MB_ICONSTOP|MB_ABORTRETRYIGNORE|MB_TOPMOST|MB_SETFOREGROUND "Install failed: the editor file is missing from $INSTDIR.$\r$\n$\r$\nAbort = stop the install now. Retry = check for the file again. Ignore = continue anyway.$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-Quick-Editor-Setup.exe again." /SD IDIGNORE IDABORT runAbort IDRETRY runMissing
      ; Fall-through = Ignore (this makensis build only takes TWO return
      ; checks on MessageBox, so Ignore is the fall-through path):
      ; continue with a logged warning.
      DetailPrint "WARNING: continuing without BilletQuickEditor.ps1 in $INSTDIR (you chose Ignore)."
      Push "WARNING: editor file missing from $INSTDIR, continuing because you chose Ignore."
      Call AppendPreLaunchLog
      Goto runOk
      runAbort:
        Abort
    ${Else}
      DetailPrint "Silent mode: editor file is missing from $INSTDIR - no pop-up shown, see $LatestLogPath."
      Abort
    ${EndIf}
  runOk:
  ; SILENT MODE (v1.0.14): the finish page never shows in /S runs, so
  ; the finish-page start box never runs. Start the editor here instead,
  ; same default as interactive (ON), unless /NoStart was passed.
  ; Logs to finish-start.log, never hangs.
  ${If} ${Silent}
    Call StartAfterInstallSilent
  ${EndIf}
SectionEnd

; FINISH PAGE START FUNCTION (v1.0.14, box CHECKED by default).
; Called by MUI only when the box is ticked on the finish page.
; Execs Start-Editor-After-Install.ps1 (hidden PowerShell,
; -NonInteractive) and returns at once - Exec does not wait, so
; Finish never hangs here. The helper never throws, never shows a
; pop-up, and logs everything to logs\finish-start.log. If the editor
; is already running (the PS1 started it), the helper reuses it and
; never starts a second copy. Silent mode never reaches this page.
Function StartEditorAfterInstall
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  Exec '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Start-Editor-After-Install.ps1" -StartEditor -NonInteractive'
FunctionEnd

; SILENT START (v1.0.14, same pattern as Billet MCP Suite v1.3.1 - silent installs
; used to skip the start entirely, or start despite /NoStart).
; In /S runs this runs instead of the finish-page function, with the
; SAME default as interactive (start ON). Flags on the Setup.exe
; command line:
;   Setup.exe /S               = start the editor (default)
;   Setup.exe /S /NoStart      = start nothing
;   Setup.exe /S /StartEditor  = start the editor
;   Setup.exe /S /NoStart /StartEditor = start the editor
; (a specific /StartEditor flag wins over a generic /NoStart).
; Never hangs, never fails the install - everything is logged to
; logs\finish-start.log.
Function StartAfterInstallSilent
  StrCpy $R7 1
  ${GetOptions} $CMDLINE "/NoStart" $R9
  ${IfNot} ${Errors}
    StrCpy $R7 0
  ${EndIf}
  ${GetOptions} $CMDLINE "/StartEditor" $R9
  ${IfNot} ${Errors}
    StrCpy $R7 1
  ${EndIf}
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  ${If} $R7 == "1"
    DetailPrint "Silent mode: starting Billet Quick Editor after install (default ON - /NoStart to skip)."
    Exec '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Start-Editor-After-Install.ps1" -StartEditor -NonInteractive -Silent'
  ${Else}
    DetailPrint "Silent mode: editor start skipped (/NoStart)."
  ${EndIf}
FunctionEnd

SectionGroup /e "Shortcuts & Startup" SecGrpShortcuts
Section "Desktop Shortcut - Billet Quick Editor" SecDesktop
  AddSize 1
  ${If} ${SectionIsSelected} ${SecEditor}
    IfFileExists "$INSTDIR\BilletQuickEditor.ps1" 0 +3
      CreateShortcut "$DESKTOP\Billet Quick Editor.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\BilletQuickEditor.ps1$\"' "$INSTDIR\branding\billet-quick-editor-b.ico" 0
      Goto desktopDone
    DetailPrint "WARNING: editor file missing - Desktop shortcut NOT created."
    desktopDone:
  ${EndIf}
SectionEnd
Section "Start Menu Shortcut - Billet Quick Editor" SecStartMenu
  AddSize 1
  ${If} ${SectionIsSelected} ${SecEditor}
    CreateDirectory "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor"
    IfFileExists "$INSTDIR\BilletQuickEditor.ps1" 0 +3
      CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Billet Quick Editor.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\BilletQuickEditor.ps1$\"' "$INSTDIR\branding\billet-quick-editor-b.ico" 0
      Goto smDone
    DetailPrint "WARNING: editor file missing - Start Menu shortcut NOT created."
    smDone:
    CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Uninstall Billet Quick Editor.lnk" "$INSTDIR\uninstall.exe"
    ; KILL SWITCH (permanent rule, all Billet software): Start Menu shortcut
    ; so it is reachable even when the editor UI is frozen.
    IfFileExists "$INSTDIR\Billet-Kill-Switch.ps1" 0 +3
      CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Billet Kill Switch.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\Billet-Kill-Switch.ps1$\"' "$INSTDIR\branding\billet.ico" 0
      Goto ksDone
    DetailPrint "WARNING: kill-switch script missing - Billet Kill Switch shortcut NOT created."
    ksDone:
    ; v1.0.26: Clean Up shortcut (finds leftovers / removes the Editor completely).
    IfFileExists "$INSTDIR\Billet-Editor-Cleanup.ps1" 0 +2
      CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Clean Up Billet Quick Editor.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\Billet-Editor-Cleanup.ps1$\"' "$INSTDIR\branding\billet-quick-editor-b.ico" 0
  ${EndIf}
SectionEnd
Section "Start Billet Quick Editor with Windows" SecStartup
  AddSize 1
  ${If} ${SectionIsSelected} ${SecEditor}
    IfFileExists "$INSTDIR\BilletQuickEditor.ps1" 0 +3
      CreateShortcut "$SMSTARTUP\Billet Quick Editor.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\BilletQuickEditor.ps1$\"' "$INSTDIR\branding\billet-quick-editor-b.ico" 0
      Goto suDone
    DetailPrint "WARNING: editor file missing - Startup shortcut NOT created."
    suDone:
  ${EndIf}
SectionEnd
Section "Open Billet Quick Editor now after install" SecStartNow
  AddSize 1
  DetailPrint "Billet Quick Editor will open when setup finishes."
SectionEnd
SectionGroupEnd

; Remember which components were installed, so the uninstaller menu
; can pre-tick only those (HKCU\Software\Billet Audio Works\Editor\Components).
Function RecordComponents
  ${If} ${SectionIsSelected} ${SecPresets}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Presets" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Presets" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecStyles}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Styles" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Styles" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecShortcuts}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Shortcuts" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Shortcuts" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecSkins}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Skins" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Skins" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecSchool}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "School" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "School" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecLowGfx}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "LowGraphics" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "LowGraphics" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${Sec3DParts}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Parts3D" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Parts3D" 0
  ${EndIf}
  ; v1.0.27: the Editor is its own program - the gateway ships only in Billet MCP Suite Setup.
  WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "BilletMCPPro" 0
  ${If} ${SectionIsSelected} ${SecDesktop}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Desktop" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Desktop" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecStartMenu}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "StartMenu" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "StartMenu" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecStartup}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Startup" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Editor\Components" "Startup" 0
  ${EndIf}
FunctionEnd

Function RunEditorSetup
  StrCpy $R0 ""
  ${IfNot} ${SectionIsSelected} ${SecDesktop}
    StrCpy $R0 "$R0 -NoDesktop"
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecStartMenu}
    StrCpy $R0 "$R0 -NoStartMenu"
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecStartup}
    StrCpy $R0 "$R0 -NoStartup"
  ${EndIf}
  ; $R3 = start the editor after install (default ON, 1 = start).
  StrCpy $R3 "1"
  ${IfNot} ${SectionIsSelected} ${SecStartNow}
    StrCpy $R3 "0"
  ${EndIf}
  ; SILENT / CMDLINE OVERRIDE (v1.0.14): Setup.exe /S /NoStart must ALSO
  ; stop the PS1 start. Before this, /NoStart was only read by the
  ; silent-start helper, so a silent /NoStart install STILL opened the
  ; editor (SecStartNow is selected by default in /S runs). A specific
  ; /StartEditor wins over a generic /NoStart (same rule as Billet MCP Suite v1.3.1).
  ${GetOptions} $CMDLINE "/NoStart" $R9
  ${IfNot} ${Errors}
    StrCpy $R3 "0"
  ${EndIf}
  ${GetOptions} $CMDLINE "/StartEditor" $R9
  ${IfNot} ${Errors}
    StrCpy $R3 "1"
  ${EndIf}
  ${If} $R3 == "0"
    StrCpy $R0 "$R0 -NoStart"
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecSchool}
    StrCpy $R0 "$R0 -SchoolMode"
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecLowGfx}
    StrCpy $R0 "$R0 -LowGraphics"
  ${EndIf}
  ; SMART DEPENDENCIES: only download Blender / ComfyUI when the
  ; matching component was ticked. Python / FFmpeg / VC++ / .NET are
  ; always checked (downloaded only if missing).
  ${If} ${SectionIsSelected} ${Sec3DParts}
    StrCpy $R0 "$R0 -NeedBlender"
  ${EndIf}
  StrCpy $R0 "$R0 -FromSetupExe"
  ; SILENT MODE (v1.0.11, Fast): Setup.exe /S runs with no pages and no
  ; pop-ups. Pass -NonInteractive -Silent to the .ps1 so every failed
  ; step logs the real error + official link, auto-continues with a
  ; warning, and never hangs waiting for input. Opt-in only: a normal
  ; double-click install still asks Retry / Continue / Abort in a
  ; topmost pop-up.
  ${If} ${Silent}
    StrCpy $R0 "$R0 -NonInteractive -Silent"
  ${EndIf}
  DetailPrint "Running the Billet Quick Editor installer (checks Studio, installs presets, builds the share pack)..."
  DetailPrint "Install logs are NUMBERED: $INSTDIR\logs\install-NNN.log (install-latest.txt names the newest one)."
  DetailPrint "This step can take 2-5 minutes. It is NOT stuck - the numbered log is written live. Cancel is ENABLED: click Cancel at any time to stop - Setup stops the installer and logs that you cancelled. Cancel asks for confirmation first."
  GetDlgItem $0 $HWNDPARENT 1004
  ${If} $0 != 0
    SendMessage $0 1034 1 50
  ${EndIf}
  Call WritePreLaunchLog
  Push "PowerShell launch: powershell.exe -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $INSTDIR\Install-Billet-Editor.ps1$R0 -LogPath $PreLaunchLogPath"
  Call AppendPreLaunchLog
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
    Push "Sysnative PowerShell not found - falling back to $R2"
    Call AppendPreLaunchLog
  ${EndIf}
  ; ASYNC LAUNCH + POLL (v1.2.7, Cancel fix): the old nsExec::ExecToLog
  ; BLOCKED the NSIS UI thread until PowerShell exited, which is WHY
  ; Cancel was greyed out. Exec returns at once (no wait); the .ps1
  ; writes install-pid.txt at start and install-done.txt (exit code,
  ; no newline) when it exits, and its transcript goes to -LogPath,
  ; so no output is lost by going async. NSIS polls every 500 ms.
  ; $R4 = poll count (500 ms each, 3600 = 30 minutes), $R6 = done file.
  Delete "$INSTDIR\logs\install-done.txt"
  Delete "$INSTDIR\logs\install-cancel.txt"
  Delete "$INSTDIR\logs\install-pid.txt"
  StrCpy $R6 "$INSTDIR\logs\install-done.txt"
  ${IfNot} ${Silent}
    Call EnableInstallCancel
  ${EndIf}
  launchPs:
  Exec '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Install-Billet-Editor.ps1"$R0 -LogPath "$PreLaunchLogPath"'
  StrCpy $R4 0
  pollLoop:
    Sleep 500
    IntOp $R4 $R4 + 1
    ${IfNot} ${Silent}
      Call EnableInstallCancel
    ${EndIf}
    IfFileExists $R6 pollDone 0
  ; v1.0.22 HANG FIX: say so every 60 seconds while waiting, so the
  ; Installing page never looks silently hung.
  IntOp $R0 $R4 % 120
  ${If} $R0 == 0
    DetailPrint "Still installing - PowerShell has not finished yet. The numbered log is written live - see install-latest.txt in the logs folder."
  ${EndIf}
    ${If} $R4 == 30
      ; 15 seconds in and PowerShell never wrote its PID file - it
      ; never started. Retry once with the other PowerShell path.
      IfFileExists "$INSTDIR\logs\install-pid.txt" pollContinue 0
      Push "PowerShell did not start at $R2 (no install-pid.txt after 15 seconds) - retrying with the other PowerShell path."
      Call AppendPreLaunchLog
      DetailPrint "PowerShell did not start - retrying with the other PowerShell path (see the log if this keeps happening)."
      ${If} $R2 == "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
        StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
      ${Else}
        StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
      ${EndIf}
      Push "PowerShell launch retry: $R2"
      Call AppendPreLaunchLog
      Goto launchPs
    ${EndIf}
    pollContinue:
    ${If} $R4 >= 3600
      ; 30 minutes with no done marker - the .ps1 is hung past its
      ; own bridge timeout. Kill it, then ask Retry / Cancel.
      ; v1.0.15: NEVER kill an already-finished install - if the done
      ; marker is there now, believe it and go to pollDone. (NOTE: unlike
      ; Pro, the Editor pollDone does NOT gate on the PowerShell PID
      ; being dead - it trusts the marker + retries. Do not claim a PID
      ; gate here; if a stale-marker race ever shows up, add Pro's
      ; IsPidAlive gate.)
      IfFileExists $R6 pollDone 0
      Call KillInstallerPowerShell
      Push "PowerShell installer timed out after 30 minutes with no install-done.txt - stopped. Log: $PreLaunchLogPath"
      Call AppendPreLaunchLog
      ${If} ${Silent}
        StrCpy $EditorExitCode "1"
        Goto pollTimeoutDone
      ${EndIf}
      MessageBox MB_ICONSTOP|MB_RETRYCANCEL|MB_TOPMOST|MB_SETFOREGROUND "The Billet Quick Editor installer stopped responding (no finish after 30 minutes).$\r$\n$\r$\nIt has been stopped. Retry runs it again, Cancel stops Setup. Read the log at:$\r$\n$PreLaunchLogPath" /SD IDCANCEL IDRETRY pollRetry IDCANCEL pollTimeoutDone
      pollRetry:
        Delete "$INSTDIR\logs\install-done.txt"
        Delete "$INSTDIR\logs\install-pid.txt"
        Goto launchPs
    ${EndIf}
    ; v1.0.15 POLL-LOOP FIX (same bug as Billet MCP Suite v1.3.2): the ${EndIf}
    ; above used to fall straight through into pollTimeoutDone on
    ; EVERY poll where $R4 < 3600 - the loop never looped, and Setup
    ; aborted 0.5 s after launch with "no finish after 30 minutes".
    Goto pollLoop
    pollTimeoutDone:
    Goto pollAfter
    Goto pollLoop
  pollDone:
    ; v1.2.8 / v1.0.13 BLANK-EXIT-CODE FIX: install-done.txt is written by
    ; PowerShell while NSIS polls every 500 ms. If NSIS reads it in the
    ; instant it exists but is still empty, FileRead returns "" and the
    ; pre-launch log said "PowerShell finished with exit code ." (the "."
    ; was the sentence full stop - the code itself was blank). The .ps1
    ; now writes the file atomically (WriteAllText), and NSIS retries
    ; the read 5 times before giving up with "unknown" instead of "".
    ; v1.0.18: the exit code now lives in named Var $EditorExitCode,
    ; never in scratch $R1 (see header). pollAfter used to call
    ; GetLatestLogPath between reading $R1 and testing it, and
    ; GetLatestLogPath's TrimCRLF call clobbered $R1 to "g" (last char
    ; of "install-001.log"), so a clean exit 0 Aborted. $EditorExitCode
    ; survives every function call below.
    ; v1.0.17: FileRead strips the \n but LEAVES the \r, so the value
    ; read here is trimmed (TrimCRLF) before it is compared - "0\r"
    ; printed as "0" but failed the != "0" test in pollAfter and
    ; Aborted Pro install-006 after a successful run.
    StrCpy $R7 0
  pollReadRetry:
    FileOpen $0 $R6 r
    ${If} ${Errors}
      StrCpy $EditorExitCode "1"
    ${Else}
      FileRead $0 $EditorExitCode
      FileClose $0
      Push $EditorExitCode
      Call TrimCRLF
      Pop $EditorExitCode
    ${EndIf}
    ${If} $EditorExitCode == ""
      IntOp $R7 $R7 + 1
      ${If} $R7 < 5
        Sleep 200
        Goto pollReadRetry
      ${Else}
        StrCpy $EditorExitCode "unknown"
      ${EndIf}
    ${EndIf}
    ; User-cancelled (PS saw install-cancel.txt, or Setup wrote it):
    ; exit cleanly with NO error box and NO log Notepad.
    IfFileExists "$INSTDIR\logs\install-cancel.txt" pollCancelled 0
    Goto pollAfter
    pollCancelled:
      Push "Install cancelled by you - stopped cleanly, no error. Log: $PreLaunchLogPath"
      Call AppendPreLaunchLog
      DetailPrint "Install cancelled by you."
      Abort
  pollAfter:
  ${If} $EditorExitCode == "error"
    Push "PowerShell finished: nsExec 'error' - PowerShell could not be launched at all (both Sysnative and SysWOW64 paths tried)."
  ${Else}
    Push "PowerShell finished with exit code $EditorExitCode."
  ${EndIf}
  Call AppendPreLaunchLog
  GetDlgItem $0 $HWNDPARENT 1004
  ${If} $0 != 0
    SendMessage $0 1034 0 0
    SendMessage $0 1026 100 0
  ${EndIf}
  DetailPrint "Billet Quick Editor installer finished with exit code $EditorExitCode."
  ; v1.0.17: log the code in brackets plus its length, so a hidden
  ; character (the \r that killed Pro install-006) is visible next time:
  ; "[0] length 1" is clean, "[0] length 2" means something invisible
  ; is still attached to it.
  ; v1.0.18: the code is $EditorExitCode (named var), so the
  ; GetLatestLogPath call below can no longer clobber it - $R1 used to
  ; become "g" here and a clean exit 0 Aborted.
  StrLen $R0 $EditorExitCode
  DetailPrint "Exit code as read, in brackets (a hidden character would show here): [$EditorExitCode] length $R0."
  Call GetLatestLogPath
  DetailPrint "Install log for this run: $LatestLogPath"
  ${If} $EditorExitCode != "0"
    ${If} ${Silent}
      DetailPrint "Silent mode: installer finished with exit code [$EditorExitCode] length $R0 - no pop-up shown, no Notepad opened. See the log at $LatestLogPath."
    ${Else}
      MessageBox MB_ICONSTOP|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The Billet Quick Editor installer stopped (exit code [$EditorExitCode], length $R0).$\r$\n$\r$\nThis now only happens if you chose Abort at a failed step, or a failure you chose not to continue past. Setup will stop now instead of pretending it worked. Read the log at:$\r$\n$LatestLogPath$\r$\n$\r$\nThe log will now open in Notepad by itself so you do not have to go find it. Fix what it says, then run Billet-Quick-Editor-Setup.exe again. It is safe to re-run." /SD IDOK
      Call OpenInstallLog
    ${EndIf}
    Abort
  ${EndIf}
  ; v1.0.22 NOTIFY-ON-STOP (Fast hard rule): if something stopped, stalled
  ; or timed out, Fast must be told - NEVER silently. Skipped steps are
  ; shown by ShowSkippedStepsBox (reads logs\skipped-steps.txt, written
  ; by the .ps1 on every exit path). Skipped in silent mode.
  Call ShowSkippedStepsBox
FunctionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecEditor} "The editor itself: GUI + engine, beat detection, best-clip picker, templates, selectable clip count 1-50. Required - about 1 MB."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDeps} "Smart dependencies (no size - only downloads what is missing): Python 3.12, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime, Blender (if 3D Parts is ticked), ComfyUI (only for 3D Parts, if missing). Already installed and new enough = skipped. No internet? It keeps going and writes manual-downloads.txt with the official links. Studio / LUNA / Pro Tools / Adobe are never auto-downloaded."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecPresets} "Effects + grades library (about 3.5 MB): Fusion templates, .cube LUTs, CDL presets for Clean Social / Anime Pop / Birthday / Warm Cruise / Flash Impact, and the Billet-Effects-Pack.zip to share with your son."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStyles} "Character styles (about 4.4 MB): Goku / Aura Blast, Ichigo / Moon Fang, David Martinez / Neon Overdrive, Megumi / Ten Shadows, Reggie Star / Paper Trick (JJK character). LUT + CDL + Fusion template for each."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecShortcuts} "Keyboard shortcuts (about 128 KB): 58 actions, 7 presets - Billet, Premiere Pro, Studio, Final Cut Pro, After Effects, Vegas Pro, CapCut - plus the Shortcut Map (Ctrl+,) to rebind any key. Locked in every preset: ~ fullscreen, Ctrl+~ second monitor, Ctrl+Shift+K Kill Switch."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecSkins} "Skin 1 ONLY in this build (v1.0.25): Gunmetal Orange, built from the 3D parts - plus the look-v2/v3/v4 reference renders. Carbon Gold / Blueprint Cyan / Bunker Dark are not built yet."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecSchool} "School Edition (FREE): same editor with School Mode pre-enabled - teacher dashboard, classroom assignments, certificates, safe mode. Free for schools, teachers and students; one installer covers a whole lab, no per-seat key."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecLowGfx} "Low Graphics Mode: flat UI, 540p preview, proxies always on, effect previews as stills. Also auto-enabled when the hardware is weak (no dedicated GPU / under 8 GB RAM / no CUDA)."
  !insertmacro MUI_DESCRIPTION_TEXT ${Sec3DParts} "3D parts scripts (about 32 KB): Blender procedural parts (dial/knob/meter/panel/bolt), ComfyUI workflow, tower runner, README. Runs on the tower so the computer does the work. ComfyUI model names confirmed 2026-12-09: Qwen qwen_image_2512_fp8_e4m3fn.safetensors, ZImageTurbo z_image_turbo_int8_convrot.safetensors, Hunyuan3D v2.1 hunyuan_3d_v2.1.safetensors."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "Puts one Billet Quick Editor shortcut on your Desktop."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartMenu} "Puts Billet Audio Works > Billet Quick Editor shortcuts in the Start Menu, including Uninstall and Billet Kill Switch."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartup} "Opens Billet Quick Editor automatically when Windows starts."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartNow} "Opens Billet Quick Editor as soon as setup finishes. The finish page also has an Open Billet Quick Editor box (checked by default) - either one starts it, so untick BOTH if you do not want the editor started yet. Silent install (Setup.exe /S): the editor starts by default too - pass /NoStart to skip it."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; ============================================================
; UNINSTALLER - same menu: tick what to remove.
; Only components that were installed are pre-ticked (read from
; HKCU\Software\Billet Audio Works\Editor\Components; an old
; install with no record pre-ticks everything, as before).
; Studio projects are NEVER touched. Removing the Studio presets
; is asked separately, default No.
; ============================================================
Section "un.Billet Quick Editor (required)" unSecEditor
  SectionIn RO
  ; v1.0.27: close a running Editor first - an open Editor window keeps its icon file locked, so an uninstall
  ; left branding\billet-quick-editor-b.png behind (seen on a clean test machine).
  nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command "Get-CimInstance Win32_Process | Where-Object { $$_.CommandLine -and $$_.CommandLine -match ''BilletQuickEditor|BilletShortcuts|BilletHelp'' -and $$_.ProcessId -ne $$PID } | ForEach-Object { Stop-Process -Id $$_.ProcessId -Force -ErrorAction SilentlyContinue }; Start-Sleep -Seconds 1"'
  Pop $0
  Delete "$INSTDIR\BilletQuickEditor.ps1"
  Delete "$INSTDIR\BilletQuickEditor-Engine.py"
  Delete "$INSTDIR\Billet-Kill-Switch.ps1"
  Delete "$INSTDIR\BilletHelp.ps1"
  Delete "$INSTDIR\BilletShortcuts.ps1"
  ; Take the Defender exclusions back out if this install added them and no other Billet product still needs them.
  IfFileExists "$INSTDIR\Billet-Remove-Exclusions.ps1" 0 +3
    nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Billet-Remove-Exclusions.ps1" -Uninstalling BilletEditor'
    Pop $0
  Delete "$INSTDIR\Billet-Remove-Exclusions.ps1"
  Delete "$INSTDIR\Billet-Antivirus-Exclusions.ps1"
  Delete "$INSTDIR\Billet-Editor-Cleanup.ps1"
  Delete "$INSTDIR\Run-Billet-Silent-Install.ps1"
  Delete "$INSTDIR\Billet-Dependencies.ps1"
  Delete "$INSTDIR\Start-Editor-After-Install.ps1"
  Delete "$INSTDIR\parts-library.json"
  Delete "$INSTDIR\skin.json"
  Delete "$INSTDIR\mode-flags.json"
  Delete "$INSTDIR\editor-settings.json"
  Delete "$INSTDIR\dependencies.json"
  Delete "$INSTDIR\Install-Billet-Editor.ps1"
  Delete "$INSTDIR\docs\INSTRUCTIONS.md"
  Delete "$INSTDIR\docs\TOOLTIPS.md"
  Delete "$INSTDIR\docs\DEPENDENCIES.md"
  RMDir "$INSTDIR\docs"
  Delete "$INSTDIR\BilletAudioWorks-License.txt"
  Delete "$INSTDIR\README-Billet-Quick-Editor.md"
  Delete "$INSTDIR\school-mode-spec.md"
  Delete "$INSTDIR\branding\welcome.bmp"
  Delete "$INSTDIR\branding\header.bmp"
  Delete "$INSTDIR\branding\hero.jpg"
  Delete "$INSTDIR\branding\icons\*.webp"
  RMDir "$INSTDIR\branding\icons"
  Delete "$INSTDIR\branding\billet.ico"
  Delete "$INSTDIR\branding\billet-quick-editor-b.ico"
  Delete "$INSTDIR\branding\billet-quick-editor-b.png"
  Delete "$INSTDIR\branding\billet-quick-editor-b-512.png"
  RMDir "$INSTDIR\branding"
  Delete "$INSTDIR\logs\install-*.log"
  Delete "$INSTDIR\logs\kill-*.log"
  Delete "$INSTDIR\logs\install-latest.txt"
  Delete "$INSTDIR\logs\install-cancelled.txt"
  Delete "$INSTDIR\logs\install-done.txt"
  Delete "$INSTDIR\logs\install-pid.txt"
  Delete "$INSTDIR\logs\install-cancel.txt"
  Delete "$INSTDIR\logs\finish-start.log"
  Delete "$INSTDIR\logs\silent-result.json"
  Delete "$INSTDIR\logs\manual-downloads.txt"
  RMDir "$INSTDIR\logs"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor"
  DeleteRegKey HKCU "Software\Billet Audio Works\Editor"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd

Section "un.Effects + Power Grades library" unSecPresets
  MessageBox MB_YESNO|MB_DEFBUTTON2|MB_ICONQUESTION|MB_TOPMOST|MB_SETFOREGROUND "Also remove the Billet presets from Studio (Fusion templates + LUTs)?$\n$\nChoose No to keep them in Studio. Your Studio projects are never touched either way." /SD IDNO IDYES removePresets IDNO keepPresets
  removePresets:
    RMDir /r "$APPDATA\Blackmagic Design\DaVinci Resolve\Support\Fusion\Templates\Edit\Billet Audio Works"
    Delete "$APPDATA\Blackmagic Design\DaVinci Resolve\Support\LUT\Billet-*.cube"
  keepPresets:
  Delete "$INSTDIR\presets\luts\Billet-Anime-Pop.cube"
  Delete "$INSTDIR\presets\luts\Billet-Birthday-Gentle.cube"
  Delete "$INSTDIR\presets\luts\Billet-Clean-Social.cube"
  Delete "$INSTDIR\presets\luts\Billet-Warm-Cruise.cube"
  Delete "$INSTDIR\presets\cdl\Billet-Anime-Pop.json"
  Delete "$INSTDIR\presets\cdl\Billet-Birthday-Gentle.json"
  Delete "$INSTDIR\presets\cdl\Billet-Clean-Social.json"
  Delete "$INSTDIR\presets\cdl\Billet-Flash-Impact.json"
  Delete "$INSTDIR\presets\cdl\Billet-Warm-Cruise.json"
  Delete "$INSTDIR\presets\fusion\Billet-Flash-Frame.setting"
  Delete "$INSTDIR\presets\fusion\Billet-Glitch-RGB.setting"
  Delete "$INSTDIR\presets\fusion\Billet-Shake.setting"
  Delete "$INSTDIR\presets\fusion\Billet-Zoom-Punch.setting"
  RMDir "$INSTDIR\presets\luts"
  RMDir "$INSTDIR\presets\cdl"
  RMDir "$INSTDIR\presets\fusion"
  Delete "$INSTDIR\Billet-Effects-Pack.zip"
  Delete "$INSTDIR\Billet-Effects-Pack-fallback.zip"
  RMDir /r "$INSTDIR\bundled"  ; v1.0.27 bundled FFmpeg zip
SectionEnd

Section "un.Character Styles" unSecStyles
  Delete "$INSTDIR\presets\luts\Billet-David-Martinez.cube"
  Delete "$INSTDIR\presets\luts\Billet-Goku.cube"
  Delete "$INSTDIR\presets\luts\Billet-Ichigo-Kurosaki.cube"
  Delete "$INSTDIR\presets\luts\Billet-Megumi-Fushiguro.cube"
  Delete "$INSTDIR\presets\luts\Billet-Reggie-Star.cube"
  Delete "$INSTDIR\presets\cdl\Billet-David-Martinez.json"
  Delete "$INSTDIR\presets\cdl\Billet-Goku.json"
  Delete "$INSTDIR\presets\cdl\Billet-Ichigo-Kurosaki.json"
  Delete "$INSTDIR\presets\cdl\Billet-Megumi-Fushiguro.json"
  Delete "$INSTDIR\presets\cdl\Billet-Reggie-Star.json"
  Delete "$INSTDIR\presets\fusion\Billet-David-Martinez.setting"
  Delete "$INSTDIR\presets\fusion\Billet-Goku.setting"
  Delete "$INSTDIR\presets\fusion\Billet-Ichigo-Kurosaki.setting"
  Delete "$INSTDIR\presets\fusion\Billet-Megumi-Fushiguro.setting"
  Delete "$INSTDIR\presets\fusion\Billet-Reggie-Star.setting"
  Delete "$INSTDIR\presets\CHARACTER-STYLES.md"
  RMDir "$INSTDIR\presets\luts"
  RMDir "$INSTDIR\presets\cdl"
  RMDir "$INSTDIR\presets\fusion"
  RMDir "$INSTDIR\presets"
SectionEnd

Section "un.Keyboard Shortcuts" unSecShortcuts
  Delete "$INSTDIR\shortcuts\*.*"
  RMDir "$INSTDIR\shortcuts"
  Delete "$INSTDIR\BilletShortcuts.ps1"
SectionEnd

Section "un.Skins" unSecSkins
  Delete "$INSTDIR\branding\skins\*.webp"
  RMDir "$INSTDIR\branding\skins"
  Delete "$INSTDIR\branding\skins-v3\*.webp"
  RMDir "$INSTDIR\branding\skins-v3"
  Delete "$INSTDIR\branding\skin-textures\*.png"
  RMDir "$INSTDIR\branding\skin-textures"
  Delete "$INSTDIR\branding\look-v2\*.jpg"
  RMDir "$INSTDIR\branding\look-v2"
  Delete "$INSTDIR\branding\look-v3\*.jpg"
  RMDir "$INSTDIR\branding\look-v3"
  Delete "$INSTDIR\branding\look-v4\*.webp"
  RMDir "$INSTDIR\branding\look-v4"
SectionEnd

Section "un.School Edition" unSecSchool
  Delete "$INSTDIR\presets\school\*.json"
  RMDir "$INSTDIR\presets\school"
  RMDir "$INSTDIR\presets"
SectionEnd

Section "un.Low Graphics Mode" unSecLowGfx
  ; No files of its own - it is a registry flag. Removing it just
  ; clears the flag; the editor then auto-detects hardware again.
  DeleteRegValue HKCU "Software\Billet Audio Works\Editor" "LowGraphics"
SectionEnd

Section "un.3D Parts scripts" unSec3DParts
  Delete "$INSTDIR\scripts\3d-parts\*.*"
  RMDir "$INSTDIR\scripts\3d-parts"
  RMDir "$INSTDIR\scripts"
  ; The 3D Library itself (C:\Rap Tyght\AI\3D Library) is Fast's own
  ; folder - it is NEVER deleted by the uninstaller.
SectionEnd

Section "un.Old gateway files (from Editor 1.0.26 and older)" unSecBilletMCPGateway
  Delete "$INSTDIR\mcp\*.*"
  RMDir /r "$INSTDIR\mcp\bridges"
  RMDir "$INSTDIR\mcp"
SectionEnd

Section "un.Desktop Shortcut" unSecDesktop
  Delete "$DESKTOP\Billet Quick Editor.lnk"
SectionEnd

Section "un.Start Menu Shortcuts" unSecStartMenu
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Billet Quick Editor.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Billet Kill Switch.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Clean Up Billet Quick Editor.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor\Uninstall Billet Quick Editor.lnk"
  RMDir "$SMPROGRAMS\Billet Audio Works\Billet Quick Editor"
SectionEnd

Section "un.Start with Windows" unSecStartup
  Delete "$SMSTARTUP\Billet Quick Editor.lnk"
SectionEnd

Section "-un.Final sweep" unSecFinalSweep
  ; v1.0.27: the install script also writes copies (CDL presets into presets\, the share pack, settings) that the
  ; per-part sections above did not list, so an uninstall left ~11 files behind (seen on a clean test machine).
  ; Remove the Editor's own program folders; your edit jobs (jobs\) are kept.
  ${If} ${SectionIsSelected} ${unSecPresets}
    Delete "$INSTDIR\presets\Billet-*.json"
  ${EndIf}
  RMDir /r "$INSTDIR\bundled"
  RMDir /r "$INSTDIR\mcp"
  RMDir "$INSTDIR\presets\luts"
  RMDir "$INSTDIR\presets\cdl"
  RMDir "$INSTDIR\presets\fusion"
  RMDir "$INSTDIR\presets\school"
  RMDir "$INSTDIR\presets"
  Delete "$INSTDIR\branding\billet-quick-editor-b.png"
  RMDir "$INSTDIR\branding"
  Delete "$INSTDIR\*.json"
  Delete "$INSTDIR\*.log"
  RMDir "$INSTDIR\logs"
  RMDir "$INSTDIR"
SectionEnd

!insertmacro MUI_UNFUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecEditor} "Removes the editor itself (GUI + engine + Kill Switch). Required - this is the uninstall."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecPresets} "Removes the Effects + Grades files. Asks separately (default No) whether to also remove the Billet presets from Studio. Your Studio projects are never touched."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecStyles} "Removes the Character Styles files (Goku, Ichigo, David, Megumi, Reggie)."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecShortcuts} "Removes the keyboard shortcut presets and the Shortcut Map files."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecSkins} "Removes Skin 1 and the look reference renders."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecSchool} "Removes the School Edition assignment templates."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecLowGfx} "Clears the Low Graphics Mode flag. The editor auto-detects hardware again next run."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSec3DParts} "Removes the 3D parts scripts. Your 3D Library folder (C:\Rap Tyght\AI\3D Library) is never deleted."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecBilletMCPGateway} "Removes gateway files that Quick Editor 1.0.26 and older put inside the Editor folder. The real gateway lives in Billet MCP Suite and is not touched."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecDesktop} "Removes the Desktop shortcut."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecStartMenu} "Removes the Start Menu shortcuts (Editor, Kill Switch, Uninstall)."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecStartup} "Removes the Start with Windows shortcut."
!insertmacro MUI_UNFUNCTION_DESCRIPTION_END

Function .onInstSuccess
  ; Runs after every section, so all ${Sec...} IDs exist here.
  ; Share pack: only expected when presets and/or shortcuts were ticked.
  ${If} ${SectionIsSelected} ${SecPresets}
  ${OrIf} ${SectionIsSelected} ${SecStyles}
  ${OrIf} ${SectionIsSelected} ${SecShortcuts}
    IfFileExists "$INSTDIR\Billet-Effects-Pack.zip" packOk 0
      Call GetLatestLogPath
      ${IfNot} ${Silent}
        MessageBox MB_ICONEXCLAMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The share pack (Billet-Effects-Pack.zip) was not created. The editor still works, but send the presets folder manually. Log: $LatestLogPath" /SD IDOK
      ${Else}
        DetailPrint "Silent mode: share pack (Billet-Effects-Pack.zip) was not created - no pop-up shown, see $LatestLogPath."
      ${EndIf}
      Goto packDone
    packOk:
    DetailPrint "Verified: Billet-Effects-Pack.zip is in $INSTDIR."
    packDone:
  ${EndIf}
  Call RecordComponents
FunctionEnd

Function .onInit
  SetShellVarContext current
FunctionEnd
Function un.onInit
  SetShellVarContext current
  ; Pre-tick only the components this machine actually installed.
  ; No record (an install from before v1.0.1) = tick everything,
  ; the same as the old uninstaller did.
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "Presets"
  ${If} ${Errors}
    Goto unAll
  ${EndIf}
  SectionSetFlags ${unSecPresets} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "Styles"
  SectionSetFlags ${unSecStyles} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "Shortcuts"
  SectionSetFlags ${unSecShortcuts} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "Skins"
  SectionSetFlags ${unSecSkins} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "School"
  SectionSetFlags ${unSecSchool} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "LowGraphics"
  SectionSetFlags ${unSecLowGfx} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "Parts3D"
  SectionSetFlags ${unSec3DParts} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "BilletMCPPro"
  SectionSetFlags ${unSecBilletMCPGateway} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "Desktop"
  SectionSetFlags ${unSecDesktop} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "StartMenu"
  SectionSetFlags ${unSecStartMenu} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Editor\Components" "Startup"
  SectionSetFlags ${unSecStartup} $0
  Goto unDone
  unAll:
  SectionSetFlags ${unSecPresets} 1
  SectionSetFlags ${unSecStyles} 1
  SectionSetFlags ${unSecShortcuts} 1
  SectionSetFlags ${unSecSkins} 1
  SectionSetFlags ${unSecSchool} 1
  SectionSetFlags ${unSecLowGfx} 1
  SectionSetFlags ${unSec3DParts} 1
  SectionSetFlags ${unSecBilletMCPGateway} 1
  SectionSetFlags ${unSecDesktop} 1
  SectionSetFlags ${unSecStartMenu} 1
  SectionSetFlags ${unSecStartup} 1
  unDone:
FunctionEnd
