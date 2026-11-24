#include "launcher_texts_gen.au3"

; Ecrit launcher\LauncherTextsData.au3, les textes embarques dans le launcher
; (issue #1467) :
;
;   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tools\dump_launcher_texts.au3
;
; A relancer apres tout changement d'une cle Launcher_* ou BugReport_* de
; lang\<locale>\ui.txt.

Local $sPath = @ScriptDir & "\..\launcher\LauncherTextsData.au3"
Local $hFile = FileOpen($sPath, 2 + 256) ; UTF-8 sans BOM, comme les autres sources
If $hFile = -1 Then
    ConsoleWrite("Ecriture impossible : " & $sPath & @CRLF)
    Exit 1
EndIf
FileWrite($hFile, LauncherTextsGen_Build(@ScriptDir & "\..\lang"))
FileClose($hFile)
ConsoleWrite("Ecrit : " & $sPath & @CRLF)
