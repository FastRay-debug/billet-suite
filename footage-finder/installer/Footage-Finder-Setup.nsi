; Footage Finder Setup - Billet Audio Works
; Per-user install (no admin). Clean Up is built in: on every install it first removes leftovers from earlier
; or failed installs; "Clean Up Footage Finder" (Start Menu) removes the app and every leftover.
; Your saved picks/notes/people names (%APPDATA%\Billet Audio Works\Footage Finder\saved.json) are kept unless you
; say otherwise. The footage and the scan folder are never touched.
Unicode true
!define APPNAME "Footage Finder"
!ifndef VERSION
  !define VERSION "1.0.0"
!endif
!define COMPANY "Billet Audio Works"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletFootageFinder"
Name "${APPNAME} ${VERSION}"
OutFile "Footage-Finder-Setup.exe"
InstallDir "$LOCALAPPDATA\Billet Audio Works\Footage Finder"
RequestExecutionLevel user
SetCompressor /SOLID lzma
Icon "..\..\installer\billet.ico"
UninstallIcon "..\..\installer\billet.ico"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APPNAME}"
VIAddVersionKey "CompanyName" "${COMPANY}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "FileDescription" "${APPNAME} Setup"
VIAddVersionKey "LegalCopyright" "${COMPANY}"

!include "MUI2.nsh"
!include "FileFunc.nsh"
!include "LogicLib.nsh"
!define MUI_ICON "..\..\installer\billet.ico"
!define MUI_UNICON "..\..\installer\billet.ico"
!define MUI_WELCOMEPAGE_TITLE "Footage Finder ${VERSION}"
!define MUI_WELCOMEPAGE_TEXT "Search every clip on your drives with pictures, play any camera format, tag people and pets, and pick clips for your books and films.$\r$\n$\r$\nSetup first cleans up anything left from earlier or failed installs. Your saved picks and your footage are never touched.$\r$\n$\r$\nFFmpeg is included."
!define MUI_FINISHPAGE_RUN "$INSTDIR\Footage Finder.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Open Footage Finder"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Var CLEANUPONLY

Function un.onInit
  StrCpy $CLEANUPONLY 0
  ${GetParameters} $0
  ClearErrors
  ${GetOptions} $0 "/CLEANUP" $1
  ${IfNot} ${Errors}
    StrCpy $CLEANUPONLY 1
  ${EndIf}
FunctionEnd

!macro KillApp
  nsExec::ExecToLog 'taskkill /F /IM "Footage Finder.exe"'
  Pop $0
  Sleep 800
!macroend

!macro Sweep
  ; everything an earlier or failed install could have left behind (never saved.json, never footage)
  RMDir /r "$INSTDIR"
  RMDir /r "$SMPROGRAMS\Footage Finder"
  Delete "$DESKTOP\Footage Finder.lnk"
  RMDir /r "$APPDATA\Billet Audio Works\Footage Finder\webview"
  Delete "$APPDATA\Billet Audio Works\Footage Finder\test_port.txt"
  Delete "$APPDATA\Billet Audio Works\Footage Finder\saved.json.tmp"
  DeleteRegKey HKCU "${UNKEY}"
!macroend

Section "Clean up earlier installs first (recommended)" SecClean
  !insertmacro KillApp
  !insertmacro Sweep
SectionEnd

Section "-Footage Finder" SecApp
  SetOutPath "$INSTDIR"
  File /r "..\dist\Footage Finder\*.*"
  SetOutPath "$INSTDIR\ffmpeg"
  File "..\bundled\ffmpeg.exe"
  File "..\bundled\ffprobe.exe"
  File "..\bundled\FFMPEG-LICENSE.txt"
  SetOutPath "$INSTDIR"
  File "..\README.md"
  File "..\LICENSE.txt"
  File "..\CHANGELOG.md"
  WriteUninstaller "$INSTDIR\Uninstall Footage Finder.exe"
  CreateDirectory "$SMPROGRAMS\Footage Finder"
  CreateShortcut "$SMPROGRAMS\Footage Finder\Footage Finder.lnk" "$INSTDIR\Footage Finder.exe"
  CreateShortcut "$SMPROGRAMS\Footage Finder\Clean Up Footage Finder.lnk" "$INSTDIR\Uninstall Footage Finder.exe" "/CLEANUP"
  CreateShortcut "$SMPROGRAMS\Footage Finder\Uninstall Footage Finder.lnk" "$INSTDIR\Uninstall Footage Finder.exe"
  CreateShortcut "$DESKTOP\Footage Finder.lnk" "$INSTDIR\Footage Finder.exe"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "${COMPANY}"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\Footage Finder.exe"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall Footage Finder.exe"'
  WriteRegStr HKCU "${UNKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall Footage Finder.exe" /S'
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  WriteRegDWORD HKCU "${UNKEY}" "EstimatedSize" $0
  ; WebView2 (Edge) runtime is part of Windows 11; warn on a machine without it
  ReadRegStr $0 HKLM "SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" "pv"
  ReadRegStr $1 HKCU "Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" "pv"
  ${If} $0 == ""
  ${AndIf} $1 == ""
    MessageBox MB_OK "Footage Finder needs the Microsoft Edge WebView2 Runtime (free, built into Windows 11). Get it at https://go.microsoft.com/fwlink/p/?LinkId=2124703" /SD IDOK
  ${EndIf}
SectionEnd

LangString DESC_Clean ${LANG_ENGLISH} "Removes old Footage Finder files, shortcuts and browser cache from earlier or failed installs. Your saved picks are kept."
!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecClean} $(DESC_Clean)
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Section "Uninstall"
  !insertmacro KillApp
  !insertmacro Sweep
  ${If} $CLEANUPONLY == 1
    MessageBox MB_OK "Clean Up finished: Footage Finder and every leftover are removed. Your saved picks are kept, so a fresh install picks up where you left off." /SD IDOK
    Goto keep
  ${EndIf}
  MessageBox MB_YESNO|MB_DEFBUTTON2 "Also delete your saved picks, notes and people names?$\r$\n(Choose No to keep them for a later install.)" /SD IDNO IDNO keep
    Delete "$APPDATA\Billet Audio Works\Footage Finder\saved.json"
    Delete "$APPDATA\Billet Audio Works\Footage Finder\settings.json"
    Delete "$APPDATA\Billet Audio Works\Footage Finder\hidden folders.txt"
    RMDir "$APPDATA\Billet Audio Works\Footage Finder"
  keep:
  RMDir "$LOCALAPPDATA\Billet Audio Works"
SectionEnd
