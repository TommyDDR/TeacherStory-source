#include "..\src\SaveDb.au3"

; Ecrit l'instantane du schema de savegame.db pour la version courante
; ($SAVE_SCHEMA_VERSION) dans tests\fixtures\save_schema_v<N>.sql (issue #1089).
;
;   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tools\dump_save_schema.au3
;
; A lancer apres chaque changement de schema de la sauvegarde : avant la 1re
; release pour mettre a jour v1, ensuite pour creer l'instantane de la nouvelle
; version (cf. SaveMigrations.au3). Ne jamais regenerer l'instantane d'une
; version deja publiee : il decrit les sauvegardes reelles des joueurs.
;
; Le SQL est celui que SQLite stocke dans sqlite_master (prefixe `save.` et
; IF NOT EXISTS retires) : une instruction par ligne, rejouable telle quelle.

_SQLite_Startup(Game_ResolveSqliteDllPath(@ScriptDir & "\..\src", @AutoItX64 = 1), False, 1)

Local $sTemp = @TempDir & "\teacherstory_dump_schema.db"
FileDelete($sTemp)
If Save_OpenDatabases($sTemp) <> $SAVE_OPEN_OK Then
    ConsoleWrite("Echec d'ouverture d'une sauvegarde neuve." & @CRLF)
    Exit 1
EndIf

Local $aRes, $iRows, $iCols
_SQLite_GetTable2d($g_hSaveDb, "SELECT sql FROM save.sqlite_master WHERE sql IS NOT NULL" & _
        " AND name NOT LIKE 'sqlite_%' ORDER BY type DESC, name;", $aRes, $iRows, $iCols)

Local $sOut = "-- Schema de savegame.db, version " & $SAVE_SCHEMA_VERSION & @CRLF & _
        "-- Genere par tools\dump_save_schema.au3 : ne pas editer a la main." & @CRLF
For $i = 1 To $iRows
    $sOut &= $aRes[$i][0] & ";" & @CRLF
Next

Save_Shutdown()
FileDelete($sTemp)

Local $sFixture = @ScriptDir & "\..\tests\fixtures\save_schema_v" & $SAVE_SCHEMA_VERSION & ".sql"
Local $hFile = FileOpen($sFixture, 2 + 8 + 256) ; ecrasement + cree dir + UTF-8 sans BOM
FileWrite($hFile, $sOut)
FileClose($hFile)
ConsoleWrite($iRows & " objets ecrits dans " & $sFixture & @CRLF)
