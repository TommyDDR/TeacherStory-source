#include-once
#include "..\src\SaveDb.au3"
#include "_assert.au3"
#include "_db.au3"
#include "test_save_migrations.au3"

; Tests de la signature de la sauvegarde (issue #1411).
;
; Contrat teste :
;   1. LE HMAC est conforme a la RFC 4231 et depend de la cle.
;   2. L'EXPORT ne depend que du contenu : meme lignes dans un autre ordre
;      d'insertion = meme signature ; une valeur changee = autre signature.
;   3. LES ECRITURES DU JEU (Save_Exec, seule ou en lot, Save_CommitTx) laissent
;      toujours une sauvegarde valide ; un lot en echec est annule, signature
;      comprise ; la migration re-signe.
;   4. LA VERIFICATION : une sauvegarde modifiee ou privee de signature hors du
;      jeu est refusee ($SAVE_OPEN_TAMPERED), sans rien ecrire ; acceptee sans
;      verification (dev) ; l'archivage repart d'une sauvegarde neuve valide.
;   5. LA GARDE STATIQUE : toute ecriture SQL du jeu passe par Save_Exec (sinon
;      elle ne serait pas signee et la sauvegarde serait refusee au relancement),
;      et la ligne de cle que tools\build_release.ps1 remplace existe telle quelle.

Global $g_sTestIntegrityDir = ""

; Ajoute a $sBad les lignes de $sFile qui ecrivent en SQL sans Save_Exec.
Func _Test_IntegrityScanFile($sPath, $sFile, ByRef $sBad, ByRef $iWrites)
    Local $aLines = StringSplit(StringReplace(FileRead($sPath), @CRLF, @LF), @LF, 2)
    For $i = 0 To UBound($aLines) - 1
        Local $sLine = StringStripWS($aLines[$i], 1)
        If StringLeft($sLine, 1) = ";" Then ContinueLoop
        If Not StringRegExp($sLine, '"[^"]*\b(?:INSERT(?:\s+OR\s+[A-Z]+)?\s+INTO|REPLACE\s+INTO|UPDATE\s+[a-z_.]+\s+SET|DELETE\s+FROM)\b') Then ContinueLoop
        $iWrites += 1
        If StringInStr($sLine, "Save_Exec(") Then ContinueLoop
        $sBad &= ($sBad = "" ? "" : ", ") & $sFile & ":" & ($i + 1)
    Next
EndFunc

; Parcourt recursivement $sDir. $sSkip : noms de fichiers ignores, entre virgules.
Func _Test_IntegrityScanDir($sDir, $sRelative, $sSkip, ByRef $sBad, ByRef $iWrites)
    Local $hSearch = FileFindFirstFile($sDir & "*")
    If $hSearch = -1 Then Return
    While 1
        Local $sName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        If @extended Then
            _Test_IntegrityScanDir($sDir & $sName & "\", $sRelative & $sName & "\", $sSkip, $sBad, $iWrites)
            ContinueLoop
        EndIf
        If StringRight($sName, 4) <> ".au3" Or StringInStr($sSkip, "," & $sName & ",") Then ContinueLoop
        _Test_IntegrityScanFile($sDir & $sName, $sRelative & $sName, $sBad, $iWrites)
    WEnd
    FileClose($hSearch)
EndFunc

; Execute $sSql dans $sPath par une connexion dediee, comme un editeur SQLite.
Func _Test_IntegrityRawExec($sPath, $sSql)
    Local $hDb = _SQLite_Open($sPath)
    If @error Then Return False
    Local $bOk = (_SQLite_Exec($hDb, $sSql) = $SQLITE_OK)
    _SQLite_Close($hDb)
    Return $bOk
EndFunc

Func Test_SaveIntegrity()
    _Test_Section("Signature de la sauvegarde (#1411)")

    ; --- 1. HMAC --------------------------------------------------------------
    ; RFC 4231, cas 2.
    _eq(StringLower(String(SaveIntegrity_Hmac(StringToBinary("Jefe"), StringToBinary("what do ya want for nothing?")))), _
            "0x5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843", "HMAC-SHA256 conforme a la RFC 4231")

    Local $hShared = $g_hSaveDb
    $g_sTestIntegrityDir = @TempDir & "\TeacherStory test integrite"
    DirRemove($g_sTestIntegrityDir, 1)
    DirCreate($g_sTestIntegrityDir)
    Local $sSave = $g_sTestIntegrityDir & "\savegame.db"

    ; --- 2. Export canonique ----------------------------------------------------
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "sauvegarde neuve ouverte")
    _ok(SaveIntegrity_Verify($g_hSaveDb), "sauvegarde neuve deja signee")
    Local $sEmpty = SaveIntegrity_Compute($g_hSaveDb)
    _eq(StringLen($sEmpty), 64, "signature de 64 caracteres hexadecimaux")
    _ok(SaveIntegrity_Compute($g_hSaveDb, "00" & StringTrimLeft($SAVE_INTEGRITY_KEY, 2)) <> $sEmpty, "une autre cle donne une autre signature")

    Save_BeginTx()
    Save_Exec("INSERT INTO app_settings (key, value) VALUES ('t_a', '1')")
    Save_Exec("INSERT INTO app_settings (key, value) VALUES ('t_b', 'l''apostrophe')")
    Save_CommitTx()
    Local $sAB = SaveIntegrity_Compute($g_hSaveDb)
    _ok($sAB <> $sEmpty, "le contenu change la signature")
    Save_BeginTx()
    Save_Exec("DELETE FROM app_settings WHERE key IN ('t_a', 't_b')")
    Save_Exec("INSERT INTO app_settings (key, value) VALUES ('t_b', 'l''apostrophe')")
    Save_Exec("INSERT INTO app_settings (key, value) VALUES ('t_a', '1')")
    Save_CommitTx()
    _eq(SaveIntegrity_Compute($g_hSaveDb), $sAB, "meme contenu, autre ordre d'insertion : meme signature")
    Save_Exec("UPDATE app_settings SET value = '2' WHERE key = 't_a'")
    _ok(SaveIntegrity_Compute($g_hSaveDb) <> $sAB, "une valeur changee change la signature")

    ; --- 3. Ecritures du jeu ------------------------------------------------------
    _ok(SaveIntegrity_Verify($g_hSaveDb), "ecriture isolee par Save_Exec : sauvegarde valide")
    Save_BeginTx()
    Save_BeginTx()
    Save_Exec("INSERT INTO tutorial_seen (tuto_key) VALUES ('t_tuto')")
    _eq(Save_CommitTx(), True, "commit imbrique : rien d'ecrit encore")
    _eq(Save_CommitTx(), True, "commit final")
    _ok(SaveIntegrity_Verify($g_hSaveDb), "lot imbrique : sauvegarde valide")

    Local $sBefore = SaveIntegrity_GetStored($g_hSaveDb)
    Save_BeginTx()
    Save_Exec("INSERT INTO tutorial_seen (tuto_key) VALUES ('t_rollback')")
    Save_Exec("INSERT INTO table_inexistante (x) VALUES (1)")
    _eq(Save_CommitTx(), False, "lot en echec : annule")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM tutorial_seen WHERE tuto_key = 't_rollback'"), 0, "lot en echec : ecritures annulees")
    _eq(SaveIntegrity_GetStored($g_hSaveDb), $sBefore, "lot en echec : signature inchangee")
    _ok(SaveIntegrity_Verify($g_hSaveDb), "lot en echec : sauvegarde toujours valide")
    _ok(Save_Exec("INSERT INTO table_inexistante (x) VALUES (1)") <> $SQLITE_OK, "ecriture isolee en echec signalee")
    _ok(SaveIntegrity_Verify($g_hSaveDb), "ecriture isolee en echec : sauvegarde toujours valide")

    Local $aMigration[1] = ["ALTER TABLE save.teacher ADD COLUMN test_1411 INTEGER NOT NULL DEFAULT 0;"]
    _eq(Save_ExecuteMigrationBatch($aMigration, $SAVE_SCHEMA_VERSION), True, "migration appliquee")
    _ok(SaveIntegrity_Verify($g_hSaveDb), "migration : sauvegarde re-signee sur le nouveau schema")
    Save_CloseDatabases()

    ; --- 4. Verification a l'ouverture ---------------------------------------------
    _Test_DeleteDbFiles($sSave)
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "verification : sauvegarde neuve")
    Save_Exec("INSERT INTO app_settings (key, value) VALUES ('t_volume', '50')")
    Save_CloseDatabases()
    _eq(Save_OpenDatabases($sSave, True), $SAVE_OPEN_OK, "sauvegarde ecrite par le jeu acceptee")
    Save_CloseDatabases()

    _ok(_Test_IntegrityRawExec($sSave, "UPDATE app_settings SET value = '100' WHERE key = 't_volume';"), "modification hors du jeu")
    _eq(Save_OpenDatabases($sSave, True), $SAVE_OPEN_TAMPERED, "sauvegarde modifiee refusee")
    _eq($g_hSaveDb, 0, "connexion refermee apres refus")
    _eq(_Test_MigReadScalar($sSave, "SELECT value FROM app_settings WHERE key = 't_volume'"), "100", "sauvegarde refusee laissee telle quelle")
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "sans verification (dev) : sauvegarde modifiee acceptee")
    Save_Exec("UPDATE app_settings SET value = '100' WHERE key = 't_volume'")
    Save_CloseDatabases()
    _eq(Save_OpenDatabases($sSave, True), $SAVE_OPEN_OK, "dev : la prochaine ecriture du jeu re-signe")
    Save_CloseDatabases()

    _ok(_Test_IntegrityRawExec($sSave, "DELETE FROM integrity;"), "signature supprimee hors du jeu")
    _eq(Save_OpenDatabases($sSave, True), $SAVE_OPEN_TAMPERED, "sauvegarde sans signature refusee")
    _ok(_Test_IntegrityRawExec($sSave, "DROP TABLE integrity;"), "table de signature supprimee hors du jeu")
    _eq(Save_OpenDatabases($sSave, True), $SAVE_OPEN_TAMPERED, "sauvegarde sans table de signature refusee")

    Local $sArchive = Save_GetTamperedBackupPath($sSave)
    _eq($sArchive, $g_sTestIntegrityDir & "\savegame.modified.bak", "archive nommee savegame.modified.bak")
    _eq(Save_ArchiveToAndRecreate($sSave, $sArchive), $SAVE_OPEN_OK, "archivage : nouvelle sauvegarde ouverte")
    _ok(SaveIntegrity_Verify($g_hSaveDb), "archivage : nouvelle sauvegarde signee")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM app_settings WHERE key = 't_volume'"), 0, "archivage : nouvelle sauvegarde vide")
    Save_CloseDatabases()
    _eq(_Test_MigReadScalar($sArchive, "SELECT value FROM app_settings WHERE key = 't_volume'"), "100", _
            "archivage : l'ancienne sauvegarde est conservee")

    DirRemove($g_sTestIntegrityDir, 1)
    $g_hSaveDb = $hShared

    ; --- 5. Gardes statiques --------------------------------------------------------
    Local $sProbeBad = "", $iProbe = 0
    Local $sProbe = @TempDir & "\teacherstory_integrity_probe.au3"
    FileDelete($sProbe)
    FileWrite($sProbe, '_SQLite_Exec($g_hSaveDb, "DELETE FROM records")' & @CRLF & 'Save_Exec("UPDATE teacher SET xp = 1")' & @CRLF & _
            '; _SQLite_Exec($g_hSaveDb, "DELETE FROM records")' & @CRLF)
    _Test_IntegrityScanFile($sProbe, "sonde", $sProbeBad, $iProbe)
    FileDelete($sProbe)
    _eq($iProbe & "|" & $sProbeBad, "2|sonde:1", "la garde detecte une ecriture hors Save_Exec")

    ; Seeds de reference (SaveSchema) et signature elle-meme (SaveIntegrity) exclus.
    Local $sBad = "", $iWrites = 0
    _Test_IntegrityScanDir(@ScriptDir & "\..\src\", "", ",SaveSchema.au3,SaveIntegrity.au3,", $sBad, $iWrites)
    _ok($iWrites > 20, "ecritures SQL du jeu trouvees (" & $iWrites & ")")
    _eq($sBad, "", "toute ecriture SQL du jeu passe par Save_Exec")

    Local $sKeyLine = 'Global Const $SAVE_INTEGRITY_KEY = "' & $SAVE_INTEGRITY_KEY & '"'
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\SaveIntegrity.au3"), $sKeyLine, 1) > 0, "ligne de cle de dev presente dans SaveIntegrity.au3")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\tools\build_release.ps1"), "'" & $sKeyLine & "'", 1) > 0, _
            "build_release.ps1 remplace exactement cette ligne")
EndFunc
