' Start-Billet-MCP-Pro-Tray.vbs - hidden launcher for the Billet MCP Suite tray.
' v1.0.2: launches powershell.exe with -WindowStyle Hidden via WScript,
' so NO console window exists at all - nothing appears in Alt-Tab and
' no black/minimized window piles up. wscript returns immediately.
' The Desktop / Start Menu / Startup shortcuts do not use this file -
' they launch powershell.exe directly with -WindowStyle Hidden. This
' file is for manual double-clicks of Start-Billet-MCP-Pro-Tray.bat.
Dim fso, sh, ps1
Set fso = CreateObject("Scripting.FileSystemObject")
ps1 = fso.BuildPath(fso.GetParentFolderName(WScript.ScriptFullName), "Billet-MCP-Pro-Tray.ps1")
Set sh = CreateObject("WScript.Shell")
sh.Run "powershell.exe -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File """ & ps1 & """", 0, False
