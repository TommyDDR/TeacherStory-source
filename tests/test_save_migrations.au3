#include-once
#include "..\src\SaveDb.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests du versionnage et des migrations de savegame.db (issue #1089).
;
; Contrat teste :
;   1. LA SAUVEGARDE NEUVE est creee directement en $SAVE_SCHEMA_VERSION.
;   2. LES INSTANTANES : tests\fixtures\save_schema_v<K>.sql existe pour chaque
;      version K de 1 a la version courante, et une sauvegarde au schema vK,
;      ouverte par le jeu, donne exactement le schema neuf en version courante.
;      Pour K = courante, c'est la garde « schema modifie sans instantane » ;
;      pour K < courante, c'est la garde « migration fausse ou oubliee ».
;   3. LES REFUS sortent sans rien ecrire : sauvegarde trop recente (retour a un
;      jeu plus ancien), sauvegarde non versionnee (avant la 1re release).
;   4. LE RESET EXPLICITE archive l'ancienne sauvegarde en .v0.bak puis repart
;      d'une sauvegarde neuve.
;   5. L'ATOMICITE : un lot de migration qui echoue en cours de route laisse la
;      sauvegarde exactement dans sa version et son schema d'origine.
;   6. LA COPIE DE SECURITE contient les ecritures encore dans le journal WAL,
;      comme la copie jointe a un signalement de bug (Save_SnapshotTo, #1096),
;      qui remplace un fichier existant et accepte une apostrophe dans le chemin.

Global $g_sTestMigDir = ""

; Signature du schema $sSchema comparee entre deux sauvegardes : par table (hors
; sqlite_*), colonnes triees par nom avec type, NOT NULL, defaut et rang de cle
; primaire ; puis les index et leur SQL. L'ordre des colonnes est ignore : une
; colonne ajoutee par migration arrive en fin de table, et le jeu ne fait aucun
; INSERT positionnel.
Func _Test_MigSchemaSignature($sSchema)
    Local $aCols, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, "SELECT m.name, p.name, p.type, p.""notnull"", p.dflt_value, p.pk" & _
            " FROM " & $sSchema & ".sqlite_master m JOIN pragma_table_info(m.name, '" & $sSchema & "') p" & _
            " WHERE m.type = 'table' AND m.name NOT LIKE 'sqlite_%' ORDER BY m.name, p.name", $aCols, $iRows, $iCols) <> $SQLITE_OK Then
        Return "<erreur SQL colonnes>"
    EndIf
    Local $sOut = ""
    For $i = 1 To $iRows
        $sOut &= $aCols[$i][0] & "." & $aCols[$i][1] & ":" & $aCols[$i][2] & "|" & $aCols[$i][3] & "|" & _
                $aCols[$i][4] & "|" & $aCols[$i][5] & @LF
    Next
    Local $aIdx
    If _SQLite_GetTable2d($g_hSaveDb, "SELECT name, sql FROM " & $sSchema & ".sqlite_master" & _
            " WHERE type = 'index' AND sql IS NOT NULL ORDER BY name", $aIdx, $iRows, $iCols) <> $SQLITE_OK Then
        Return "<erreur SQL index>"
    EndIf
    For $i = 1 To $iRows
        $sOut &= "index " & $aIdx[$i][0] & ":" & $aIdx[$i][1] & @LF
    Next
    Return $sOut
EndFunc

; Cree $sPath au schema de l'instantane $sFixture, en version $iVersion, par une
; connexion dediee (hors du jeu). False si l'instantane manque ou ne s'execute pas.
Func _Test_MigBuildFromFixture($sFixture, $sPath, $iVersion)
    If Not FileExists($sFixture) Then Return False
    _Test_DeleteDbFiles($sPath)
    Local $hDb = _SQLite_Open($sPath)
    If @error Then Return False
    Local $bOk = (_SQLite_Exec($hDb, FileRead($sFixture)) = $SQLITE_OK)
    $bOk = $bOk And (_SQLite_Exec($hDb, "PRAGMA user_version = " & Int($iVersion) & ";") = $SQLITE_OK)
    _SQLite_Close($hDb)
    Return $bOk
EndFunc

; Lit une valeur scalaire dans $sPath par une connexion dediee ("" si erreur).
Func _Test_MigReadScalar($sPath, $sSql)
    Local $hDb = _SQLite_Open($sPath)
    If @error Then Return ""
    Local $aRow
    Local $sValue = ""
    If _SQLite_QuerySingleRow($hDb, $sSql, $aRow) = $SQLITE_OK Then $sValue = String($aRow[0])
    _SQLite_Close($hDb)
    Return $sValue
EndFunc

Func Test_SaveMigrations()
    _Test_Section("Migrations de sauvegarde (#1089)")

    ; Les ouvertures ci-dessous remplacent $g_hSaveDb : la base partagee des
    ; autres suites est mise de cote puis restauree.
    Local $hShared = $g_hSaveDb
    $g_sTestMigDir = @TempDir & "\TeacherStory test migrations"
    DirRemove($g_sTestMigDir, 1)
    DirCreate($g_sTestMigDir)
    Local $sSave = $g_sTestMigDir & "\savegame.db"

    ; --- 1. Sauvegarde neuve ------------------------------------------------------
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "sauvegarde neuve ouverte")
    _eq(Save_GetSaveVersion(), $SAVE_SCHEMA_VERSION, "sauvegarde neuve en version courante")
    Local $sFresh = _Test_MigSchemaSignature("save")
    _ok(StringInStr($sFresh, "teacher.xp:") > 0, "signature du schema neuf lisible")
    Save_CloseDatabases()

    ; --- 2. Instantanes : chaque version migre vers le schema neuf -----------------
    For $iVersion = 1 To $SAVE_SCHEMA_VERSION
        Local $sFixture = @ScriptDir & "\fixtures\save_schema_v" & $iVersion & ".sql"
        Local $sLabel = "instantane v" & $iVersion
        _ok(_Test_MigBuildFromFixture($sFixture, $sSave, $iVersion), $sLabel & " present et rejouable" & _
                ($iVersion = $SAVE_SCHEMA_VERSION ? " (sinon : tools\dump_save_schema.au3)" : ""))
        _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, $sLabel & " : ouvert par le jeu")
        _eq(Save_GetSaveVersion(), $SAVE_SCHEMA_VERSION, $sLabel & " : en version courante apres ouverture")
        _eq(_Test_MigSchemaSignature("save"), $sFresh, $sLabel & " : schema identique a une sauvegarde neuve")
        Save_CloseDatabases()
    Next

    ; --- 3. Refus sans ecriture ------------------------------------------------------
    Local $sCurrentFixture = @ScriptDir & "\fixtures\save_schema_v" & $SAVE_SCHEMA_VERSION & ".sql"
    _Test_MigBuildFromFixture($sCurrentFixture, $sSave, $SAVE_SCHEMA_VERSION + 1)
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_TOO_NEW, "sauvegarde d'une version plus recente refusee")
    _eq($g_hSaveDb, 0, "connexion refermee apres refus")
    _eq(_Test_MigReadScalar($sSave, "PRAGMA user_version;"), String($SAVE_SCHEMA_VERSION + 1), "version de la sauvegarde refusee inchangee")
    _eq(_Test_MigReadScalar($sSave, "PRAGMA journal_mode;"), "delete", "sauvegarde refusee non passee en WAL")

    _Test_MigBuildFromFixture($sCurrentFixture, $sSave, 0)
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_UNVERSIONED, "sauvegarde non versionnee signalee")
    _eq(_Test_MigReadScalar($sSave, "PRAGMA user_version;"), "0", "sauvegarde non versionnee inchangee")

    ; --- 4. Reset explicite ----------------------------------------------------------
    Local $hRow = _SQLite_Open($sSave)
    _SQLite_Exec($hRow, "INSERT INTO app_settings (key, value) VALUES ('test_1089', 'ancienne');")
    _SQLite_Close($hRow)
    _eq(Save_ArchiveAndRecreate($sSave, 0), $SAVE_OPEN_OK, "reset : nouvelle sauvegarde ouverte")
    _eq(Save_GetSaveVersion(), $SAVE_SCHEMA_VERSION, "reset : nouvelle sauvegarde en version courante")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM app_settings WHERE key = 'test_1089'"), 0, "reset : nouvelle sauvegarde vide")
    Save_CloseDatabases()
    Local $sArchive = Save_GetBackupPath($sSave, 0)
    _eq($sArchive, $g_sTestMigDir & "\savegame.v0.bak", "reset : archive nommee savegame.v0.bak")
    _eq(_Test_MigReadScalar($sArchive, "SELECT value FROM app_settings WHERE key = 'test_1089'"), "ancienne", _
            "reset : l'ancienne sauvegarde est conservee dans l'archive")

    ; --- 5. Atomicite d'un lot de migration -------------------------------------------
    _Test_DeleteDbFiles($sSave)
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "atomicite : sauvegarde neuve")
    Local $aBroken[2] = ["ALTER TABLE save.teacher ADD COLUMN test_1089 INTEGER NOT NULL DEFAULT 0;", "CECI N'EST PAS DU SQL;"]
    _eq(Save_ExecuteMigrationBatch($aBroken, $SAVE_SCHEMA_VERSION + 5), False, "atomicite : lot en echec signale")
    _eq(Save_GetSaveVersion(), $SAVE_SCHEMA_VERSION, "atomicite : version inchangee apres echec")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM pragma_table_info('teacher', 'save') WHERE name = 'test_1089'"), 0, _
            "atomicite : colonne du lot annulee")
    Local $aGood[1] = ["ALTER TABLE save.teacher ADD COLUMN test_1089 INTEGER NOT NULL DEFAULT 0;"]
    _eq(Save_ExecuteMigrationBatch($aGood, $SAVE_SCHEMA_VERSION + 5), True, "atomicite : lot valide applique")
    _eq(Save_GetSaveVersion(), $SAVE_SCHEMA_VERSION + 5, "atomicite : version posee avec le lot")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM pragma_table_info('teacher', 'save') WHERE name = 'test_1089'"), 1, _
            "atomicite : colonne du lot ajoutee")
    _eq(Save_RunMigrations($SAVE_SCHEMA_VERSION), True, "aucune migration a jouer depuis la version courante")
    Save_CloseDatabases()

    ; --- 6. Copie de securite --------------------------------------------------------
    _Test_DeleteDbFiles($sSave)
    _eq(Save_OpenDatabases($sSave), $SAVE_OPEN_OK, "copie : sauvegarde neuve")
    _SQLite_Exec($g_hSaveDb, "INSERT INTO app_settings (key, value) VALUES ('test_1089', 'dans le wal');")
    _ok(Save_BackupSave($sSave, 7), "copie : savegame.v7.bak ecrite")
    Local $sSnapshot = $g_sTestMigDir & "\copie d'un rapport.db"
    FileWrite($sSnapshot, "ancien contenu")
    _ok(Save_SnapshotTo($sSnapshot), "instantane : ecrit par-dessus un fichier existant, apostrophe dans le chemin")
    Save_CloseDatabases()
    _eq(_Test_MigReadScalar(Save_GetBackupPath($sSave, 7), "SELECT value FROM app_settings WHERE key = 'test_1089'"), _
            "dans le wal", "copie : contient les ecritures du journal WAL")
    _eq(_Test_MigReadScalar($sSnapshot, "SELECT value FROM app_settings WHERE key = 'test_1089'"), _
            "dans le wal", "instantane : contient les ecritures du journal WAL")

    DirRemove($g_sTestMigDir, 1)
    $g_hSaveDb = $hShared
EndFunc
