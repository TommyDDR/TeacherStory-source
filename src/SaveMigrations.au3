#include-once
#include "SaveDb.au3"

; Version du schema de savegame.db et migrations (issue #1089).
;
; La version est stockee dans l'en-tete du fichier (PRAGMA save.user_version).
; Version 1 = schema de la premiere release publique. Avant cette release, le
; schema evolue encore librement : on modifie Save_EnsureSchema, on regenere
; tests\fixtures\save_schema_v1.sql (tools\dump_save_schema.au3) et on supprime
; sa sauvegarde locale.
;
; Ensuite, tout changement de schema de la sauvegarde suit ces etapes :
;   1. incrementer $SAVE_SCHEMA_VERSION ;
;   2. ajouter dans Save_GetMigrationSql le Case de l'ANCIENNE version, avec le
;      SQL qui fait passer une sauvegarde de joueur a la nouvelle (tables
;      prefixees `save.`) ;
;   3. reporter le changement dans Save_EnsureSchema (sauvegardes neuves) ;
;   4. generer tests\fixtures\save_schema_v<nouvelle>.sql. Ne jamais modifier
;      un instantane existant : c'est l'etat reel des sauvegardes des joueurs,
;      et test_save_migrations verifie que chacun, migre, donne le schema neuf.
;
; Les donnees de reference (en memoire) ne se migrent jamais : on modifie leur
; seed, elles sont recreees a chaque lancement.

Global Const $SAVE_SCHEMA_VERSION = 2

; Remplit $aSql avec les instructions qui font passer la sauvegarde de la version
; $iFromVersion a $iFromVersion + 1. False si aucune migration n'est definie.
; Un Switch plutot que des fonctions appelees par leur nom : le renommage
; d'Au3Stripper ne peut pas le casser.
Func Save_GetMigrationSql($iFromVersion, ByRef $aSql)
    Switch $iFromVersion
        Case 0
            ; Sauvegarde jamais versionnee (developpement, avant la 1re release) :
            ; aucune migration, reset explicite (Save_ArchiveAndRecreate).
            Return False
        Case 1
            ; v1 -> v2 (issue #1187) : eleves recus et objectifs bonus.
            ; Couleur de peau des eleves (apparence de l'original) : 0 = la premiere.
            Local $aV1[2] = ["ALTER TABLE save.classroom_students ADD COLUMN skin_tint INTEGER NOT NULL DEFAULT 0;", _
                    "CREATE TABLE save.mission_bonus_students (" & _
                    "id INTEGER PRIMARY KEY AUTOINCREMENT, " & _
                    "mission_id INTEGER NOT NULL, " & _
                    "slot INTEGER NOT NULL, " & _
                    "student_index INTEGER NOT NULL, " & _
                    "target_grade INTEGER NOT NULL, " & _
                    "gift INTEGER NOT NULL DEFAULT -1, " & _
                    "entry_pending INTEGER NOT NULL DEFAULT 0, " & _
                    "status INTEGER NOT NULL DEFAULT 0, " & _
                    "reward_budget INTEGER NOT NULL DEFAULT 0, " & _
                    "reward_item_id INTEGER NOT NULL DEFAULT -1, " & _
                    "FOREIGN KEY(mission_id) REFERENCES missions(id));"]
            $aSql = $aV1
            Return True
        Case Else
            Return False
    EndSwitch
EndFunc

; Version du schema de la sauvegarde attachee (0 = jamais versionnee).
Func Save_GetSaveVersion()
    Local $aRow
    If _SQLite_QuerySingleRow($g_hSaveDb, "PRAGMA save.user_version;", $aRow) <> $SQLITE_OK Then Return -1
    Return Int($aRow[0])
EndFunc

; Nombre de tables de la sauvegarde attachee, tables internes sqlite_* exclues.
Func Save_CountSaveTables()
    Local $aRow
    If _SQLite_QuerySingleRow($g_hSaveDb, "SELECT COUNT(*) FROM save.sqlite_master" & _
            " WHERE type = 'table' AND name NOT LIKE 'sqlite_%';", $aRow) <> $SQLITE_OK Then Return -1
    Return Int($aRow[0])
EndFunc

; Chemin de la copie de securite d'une sauvegarde en version $iVersion :
; savegame.db -> savegame.v<N>.bak, dans le meme dossier.
Func Save_GetBackupPath($sSavePath, $iVersion)
    Return StringRegExpReplace($sSavePath, "(?i)\.db$", "") & ".v" & $iVersion & ".bak"
EndFunc

; Copie coherente de la sauvegarde attachee (WAL compris) avant migration.
; Une copie de la meme version laissee par un essai precedent est remplacee :
; la migration ayant echoue, la sauvegarde n'avait pas change.
Func Save_BackupSave($sSavePath, $iVersion)
    Return Save_SnapshotTo(Save_GetBackupPath($sSavePath, $iVersion))
EndFunc

; Execute $aSql puis passe la sauvegarde en version $iTargetVersion, le tout
; dans UNE transaction : au moindre echec, rollback et la sauvegarde reste
; exactement dans son etat (et sa version) d'origine. Jamais a moitie migree.
Func Save_ExecuteMigrationBatch(ByRef $aSql, $iTargetVersion)
    If _SQLite_Exec($g_hSaveDb, "BEGIN IMMEDIATE;") <> $SQLITE_OK Then Return False
    For $i = 0 To UBound($aSql) - 1
        If _SQLite_Exec($g_hSaveDb, $aSql[$i]) <> $SQLITE_OK Then
            _SQLite_Exec($g_hSaveDb, "ROLLBACK;")
            Return False
        EndIf
    Next
    If _SQLite_Exec($g_hSaveDb, "PRAGMA save.user_version = " & Int($iTargetVersion) & ";") <> $SQLITE_OK Or _
            _SQLite_Exec($g_hSaveDb, "COMMIT;") <> $SQLITE_OK Then
        _SQLite_Exec($g_hSaveDb, "ROLLBACK;")
        Return False
    EndIf
    Return True
EndFunc

; Migre la sauvegarde attachee de $iFromVersion a $SAVE_SCHEMA_VERSION, toutes
; les etapes dans une seule transaction. False si une migration manque ou echoue.
Func Save_RunMigrations($iFromVersion)
    Local $aAll[0]
    For $iVersion = $iFromVersion To $SAVE_SCHEMA_VERSION - 1
        Local $aStep[0]
        If Not Save_GetMigrationSql($iVersion, $aStep) Then Return False
        For $i = 0 To UBound($aStep) - 1
            ReDim $aAll[UBound($aAll) + 1]
            $aAll[UBound($aAll) - 1] = $aStep[$i]
        Next
    Next
    Return Save_ExecuteMigrationBatch($aAll, $SAVE_SCHEMA_VERSION)
EndFunc
