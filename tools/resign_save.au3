#include "..\src\SaveDb.au3"

; Re-signe une sauvegarde modifiee a la main (issue #1411).
;
;   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tools\resign_save.au3 [sauvegarde] [fichier de cle]
;
; sauvegarde      : savegame.db a re-signer ; par defaut celle du depot (dev).
; fichier de cle  : cle de release (tools\release\save_integrity.key) pour
;                   essayer la sauvegarde avec l'exe de release ; par defaut la
;                   cle de dev du jeu.
;
; Outil de developpement : il n'est jamais livre (tools\ n'est pas dans le paquet).
; Le resultat est ecrit dans tools\resign_save.log (pas de console sous AutoIt3.exe).

Global $g_sResignLog = @ScriptDir & "\resign_save.log"

Func Resign_Report($sMessage, $iExitCode)
    Local $hFile = FileOpen($g_sResignLog, 2 + 256)
    FileWrite($hFile, $sMessage & @CRLF)
    FileClose($hFile)
    ConsoleWrite($sMessage & @CRLF)
    Exit $iExitCode
EndFunc

Local $sSave = @ScriptDir & "\..\" & $GAME_SAVE_FILE_NAME
If $CmdLine[0] >= 1 Then $sSave = $CmdLine[1]
Local $sKeyHex = Default
If $CmdLine[0] >= 2 Then
    $sKeyHex = StringLower(StringStripWS(FileRead($CmdLine[2]), 3))
    If Not StringRegExp($sKeyHex, "^[0-9a-f]{64}$") Then Resign_Report("Cle invalide dans " & $CmdLine[2] & " (64 caracteres hexadecimaux attendus).", 1)
EndIf
If Not FileExists($sSave) Then Resign_Report("Sauvegarde introuvable : " & $sSave, 1)

_SQLite_Startup(Game_ResolveSqliteDllPath(@ScriptDir & "\..\src", @AutoItX64 = 1), False, 1)
; Ouverture par le jeu, sans verification : la sauvegarde est justement fausse.
If Save_OpenDatabases($sSave) <> $SAVE_OPEN_OK Then Resign_Report("Ouverture impossible : " & $sSave, 1)

Local $bOk = (_SQLite_Exec($g_hSaveDb, "BEGIN IMMEDIATE;") = $SQLITE_OK)
$bOk = $bOk And SaveIntegrity_Sign($g_hSaveDb, $sKeyHex)
$bOk = $bOk And (_SQLite_Exec($g_hSaveDb, "COMMIT;") = $SQLITE_OK)
If Not $bOk Then _SQLite_Exec($g_hSaveDb, "ROLLBACK;")
Local $bVerified = $bOk And (SaveIntegrity_GetStored($g_hSaveDb) == SaveIntegrity_Compute($g_hSaveDb, $sKeyHex))
Save_Shutdown()

If Not $bVerified Then Resign_Report("Echec de la signature de " & $sSave, 1)
Resign_Report("Sauvegarde re-signee (" & (IsKeyword($sKeyHex) ? "cle de dev" : "cle de release") & ") : " & $sSave, 0)
