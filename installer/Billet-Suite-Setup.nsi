; Billet Suite Setup - per-user install, no administrator rights needed.
; Build with tools/build_installer.py (it stages build/payload first).
; Bundles its own Python, so nothing else has to be installed for the app to
; start. FFmpeg is NOT bundled: the Quick Editor needs it to render and says
; so plainly when it is missing.
Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "FileFunc.nsh"

!ifndef VERSION
  !define VERSION "0.0.0"
!endif
!define APP "Billet Suite"
!define COMPANY "Billet Audio Works"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletSuite"

Name "${APP} ${VERSION}"
OutFile "..\build\Billet-Suite-Setup.exe"
InstallDir "$LOCALAPPDATA\${COMPANY}\${APP}"
InstallDirRegKey HKCU "Software\${COMPANY}\${APP}" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails show
ShowUninstDetails show
BrandingText "${COMPANY}"
!define MUI_ICON "billet.ico"
!define MUI_UNICON "billet.ico"
!define MUI_ABORTWARNING
!define MUI_COMPONENTSPAGE_SMALLDESC
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Start Billet Suite now"
!define MUI_FINISHPAGE_RUN_FUNCTION StartApp

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "CompanyName" "${COMPANY}"
VIAddVersionKey "FileDescription" "${APP} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "${COMPANY}"

Var DataDir

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "..\build\payload\LICENSE.txt"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_COMPONENTS
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; ---------------------------------------------------------------- helpers
!macro StopRunningApp
  ; Ask a running copy to close before any file is replaced. Windowless, 15 s limit.
  ${If} ${FileExists} "$INSTDIR\python\pythonw.exe"
  ${AndIf} ${FileExists} "$INSTDIR\web\billet_launch.pyw"
    DetailPrint "Closing Billet Suite if it is running..."
    nsExec::Exec /TIMEOUT=15000 '"$INSTDIR\python\pythonw.exe" "$INSTDIR\web\billet_launch.pyw" --quit'
    Pop $0
  ${EndIf}
!macroend

!macro RemoveAppFiles
  ; Only folders this installer created, by name. Never a wildcard on $INSTDIR itself.
  RMDir /r "$INSTDIR\python"
  RMDir /r "$INSTDIR\web"
  RMDir /r "$INSTDIR\bridge"
  RMDir /r "$INSTDIR\quick-editor"
  Delete "$INSTDIR\README.txt"
  Delete "$INSTDIR\LICENSE.txt"
  Delete "$INSTDIR\CHANGELOG.txt"
  Delete "$INSTDIR\billet.ico"
!macroend

; Remove every folder in $TEMP whose name starts with the prefix on the stack.
!macro CleanTempFunc UN
Function ${UN}CleanTempPrefix
  Exch $R0   ; prefix, e.g. billet-render-
  Push $R1
  Push $R2
  StrCmp $R0 "" done          ; an empty prefix would match everything: refuse
  FindFirst $R1 $R2 "$TEMP\$R0*"
  loop:
    StrCmp $R2 "" close
    StrCmp $R2 "." next
    StrCmp $R2 ".." next
    ${If} ${FileExists} "$TEMP\$R2\*.*"
      DetailPrint "Removing leftover: $TEMP\$R2"
      RMDir /r "$TEMP\$R2"
    ${EndIf}
    next:
    FindNext $R1 $R2
    Goto loop
  close:
  FindClose $R1
  done:
  Pop $R2
  Pop $R1
  Pop $R0
FunctionEnd
!macroend
!insertmacro CleanTempFunc ""
!insertmacro CleanTempFunc "un."

!macro CleanLeftovers UN
  DetailPrint "Clean Up: looking for leftovers from earlier or failed installs..."
  ; half-written renders and stale locks in the data folder
  Delete "$DataDir\bridge\queue\.lock"
  FindFirst $R3 $R4 "$DataDir\jobs\*"
  ${DoWhile} $R4 != ""
    ${If} $R4 != "."
    ${AndIf} $R4 != ".."
      Delete "$DataDir\jobs\$R4\*.part.mp4"
      RMDir "$DataDir\jobs\$R4"        ; only goes if it is now empty
    ${EndIf}
    FindNext $R3 $R4
  ${Loop}
  FindClose $R3
  ; temp folders the tests and self-test make
  Push "billet-render-"
  Call ${UN}CleanTempPrefix
  Push "billet-web-"
  Call ${UN}CleanTempPrefix
  Push "billet-sec-"
  Call ${UN}CleanTempPrefix
  Push "billet-selftest-"
  Call ${UN}CleanTempPrefix
  Push "bridge-test-"
  Call ${UN}CleanTempPrefix
  ; shortcuts left by an install that did not finish
  ${IfNot} ${FileExists} "$INSTDIR\web\billet_launch.pyw"
    Delete "$DESKTOP\${APP}.lnk"
    Delete "$SMSTARTUP\${APP}.lnk"
    RMDir /r "$SMPROGRAMS\${COMPANY}\${APP}"
  ${EndIf}
!macroend

Function StartApp
  Exec '"$INSTDIR\python\pythonw.exe" "$INSTDIR\web\billet_launch.pyw"'
FunctionEnd

Function .onInit
  StrCpy $DataDir "$LOCALAPPDATA\${COMPANY}\${APP} Data"
FunctionEnd
Function un.onInit
  StrCpy $DataDir "$LOCALAPPDATA\${COMPANY}\${APP} Data"
FunctionEnd

; ---------------------------------------------------------------- install
Section "Clean up leftovers first" SecClean
  !insertmacro StopRunningApp
  !insertmacro CleanLeftovers ""
SectionEnd

Section "${APP} (required)" SecApp
  SectionIn RO
  !insertmacro StopRunningApp
  ; a clean slate for the program files: an old file can never survive an update
  !insertmacro RemoveAppFiles
  SetOutPath "$INSTDIR"
  File /r "..\build\payload\*.*"
  File "billet.ico"
  ${IfNot} ${FileExists} "$INSTDIR\python\pythonw.exe"
    MessageBox MB_ICONSTOP|MB_OK "Setup could not copy its files to:$\n$INSTDIR$\n$\nCheck that the folder is writable and that antivirus has not blocked it, then run Setup again." /SD IDOK
    Abort
  ${EndIf}
  CreateDirectory "$DataDir"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  WriteRegStr HKCU "Software\${COMPANY}\${APP}" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "${COMPANY}"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\billet.ico"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${UNKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKCU "${UNKEY}" "EstimatedSize" "$0"
  CreateDirectory "$SMPROGRAMS\${COMPANY}\${APP}"
  CreateShortcut "$SMPROGRAMS\${COMPANY}\${APP}\${APP}.lnk" "$INSTDIR\python\pythonw.exe" '"$INSTDIR\web\billet_launch.pyw"' "$INSTDIR\billet.ico" 0 SW_SHOWNORMAL "" "Open Billet Suite in your browser"
  CreateShortcut "$SMPROGRAMS\${COMPANY}\${APP}\Uninstall or Clean Up ${APP}.lnk" "$INSTDIR\Uninstall.exe"
SectionEnd

Section "Desktop shortcut" SecDesktop
  CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\python\pythonw.exe" '"$INSTDIR\web\billet_launch.pyw"' "$INSTDIR\billet.ico" 0 SW_SHOWNORMAL "" "Open Billet Suite in your browser"
SectionEnd

Section /o "Start with Windows (quietly, no browser)" SecStartup
  CreateShortcut "$SMSTARTUP\${APP}.lnk" "$INSTDIR\python\pythonw.exe" '"$INSTDIR\web\billet_launch.pyw" --no-browser' "$INSTDIR\billet.ico"
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecClean} "Finds and removes leftovers from earlier or failed installs: half-written renders, stale locks, test folders in Temp, dead shortcuts. Never touches your edits or task board."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecApp} "The Billet Suite browser app with its own Python. No administrator rights needed."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "A Billet Suite icon on the Desktop."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartup} "Starts Billet Suite in the background when you sign in. Off by default."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; ---------------------------------------------------------------- uninstall
Section "un.${APP} program files" UnApp
  SectionIn RO
  !insertmacro StopRunningApp
  !insertmacro RemoveAppFiles
  Delete "$DESKTOP\${APP}.lnk"
  Delete "$SMSTARTUP\${APP}.lnk"
  RMDir /r "$SMPROGRAMS\${COMPANY}\${APP}"
  RMDir "$SMPROGRAMS\${COMPANY}"
  DeleteRegKey HKCU "${UNKEY}"
  DeleteRegKey HKCU "Software\${COMPANY}\${APP}"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  RMDir "$LOCALAPPDATA\${COMPANY}"     ; only if nothing else of Billet's is in it
SectionEnd

Section "un.Clean Up leftovers" UnClean
  !insertmacro CleanLeftovers "un."
SectionEnd

Section /o "un.Also delete my data (edits, task board, approval PIN)" UnData
  ; Off by default. Only these named places; never a parent folder.
  RMDir /r "$DataDir"
  Delete "$PROFILE\.billet-bridge\approver.json"
  Delete "$PROFILE\.billet-bridge\approver.json.tries"
  RMDir "$PROFILE\.billet-bridge"
  RMDir "$LOCALAPPDATA\${COMPANY}"
SectionEnd

!insertmacro MUI_UNFUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${UnApp} "Removes the program, its shortcuts and its registry entries."
  !insertmacro MUI_DESCRIPTION_TEXT ${UnClean} "Removes half-written renders, stale locks and test folders in Temp."
  !insertmacro MUI_DESCRIPTION_TEXT ${UnData} "Deletes the edits you rendered, the task board and messages, and your approval PIN. This cannot be undone."
!insertmacro MUI_UNFUNCTION_DESCRIPTION_END
