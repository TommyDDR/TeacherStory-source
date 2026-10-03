#include-once
#include <SQLite.au3>
#include <SQLite.dll.au3>
#include "engine\GamePaths.au3"
#include "Log.au3"

Global $g_hSaveDb = 0

; Issue de l'ouverture de la sauvegarde (Save_Init / Save_OpenDatabases).
Global Enum _
        $SAVE_OPEN_OK, _
        $SAVE_OPEN_FAILED, _            ; SQLite, ouverture ou attache en echec
        $SAVE_OPEN_TOO_NEW, _           ; creee par une version plus recente du jeu
        $SAVE_OPEN_MIGRATION_FAILED, _  ; copie ou migration en echec (sauvegarde intacte)
        $SAVE_OPEN_UNVERSIONED          ; anterieure au versionnage : a archiver (Save_ArchiveAndRecreate)

#include "SaveSchema.au3"
#include "SaveMigrations.au3"

; Deux bases sur une seule connexion (issue #1088) :
;   - main (:memory:) : donnees de reference, semees a chaque lancement depuis
;     SaveSchema.au3 (Save_EnsureBasicDatas) ;
;   - save (savegame.db attache) : progression du joueur, seule base persistee,
;     versionnee et migree (SaveMigrations.au3, issue #1089).
; Les requetes du jeu ne nomment pas la base : SQLite cherche une table non
; qualifiee dans main puis dans les bases attachees, et aucun nom n'existe dans
; les deux (verifie par tests\test_save_databases.au3).
;
; Retourne un $SAVE_OPEN_*. Les messages au joueur sont du ressort de
; l'appelant (Game_Init) : ce module reste sans interface, donc testable.
Func Save_Init($sDbPath)
    If _SQLite_Startup(Game_SqliteDllPath(), False, 1) <> $SQLITE_OK Then
        Return $SAVE_OPEN_FAILED
    EndIf
    Return Save_OpenDatabases($sDbPath)
EndFunc

; Ouvre la base de reference en memoire et la seme, attache la sauvegarde
; $sSavePath (creee si absente) puis la cree, la verifie ou la migre selon sa
; version. SQLite doit etre demarre. Hors $SAVE_OPEN_OK, la connexion est
; refermee ($g_hSaveDb = 0) et le fichier n'a pas ete modifie.
Func Save_OpenDatabases($sSavePath)
    $g_hSaveDb = _SQLite_Open(":memory:")
    If @error Then
        $g_hSaveDb = 0
        Return $SAVE_OPEN_FAILED
    EndIf

    Save_EnsureBasicDatas()

    ; Chemin en litteral SQL : une apostrophe (nom d'utilisateur Windows) doit
    ; etre doublee.
    Local $sAttach = "ATTACH DATABASE '" & StringReplace($sSavePath, "'", "''") & "' AS save;"
    If _SQLite_Exec($g_hSaveDb, $sAttach) <> $SQLITE_OK Then
        Save_CloseDatabases()
        Return $SAVE_OPEN_FAILED
    EndIf

    Local $iStatus = Save_PrepareSave($sSavePath)
    If $iStatus <> $SAVE_OPEN_OK Then Save_CloseDatabases()
    Return $iStatus
EndFunc

; Amene la sauvegarde attachee au schema courant. Les cas qui refusent la
; sauvegarde (trop recente, non versionnee) sortent AVANT toute ecriture, y
; compris le passage en WAL qui modifie l'en-tete du fichier.
Func Save_PrepareSave($sSavePath)
    Local $iTables = Save_CountSaveTables()
    Local $iVersion = Save_GetSaveVersion()
    If $iTables < 0 Or $iVersion < 0 Then Return $SAVE_OPEN_FAILED

    If $iTables > 0 Then
        If $iVersion = 0 Then Return $SAVE_OPEN_UNVERSIONED
        If $iVersion > $SAVE_SCHEMA_VERSION Then
            Log_Error("Sauvegarde en schema v" & $iVersion & ", plus recent que le jeu (v" & $SAVE_SCHEMA_VERSION & ")")
            Return $SAVE_OPEN_TOO_NEW
        EndIf
    EndIf

    ; Jeu mono-processus : on relâche la durabilité maximale de SQLite pour
    ; éliminer le fsync par instruction (défaut DELETE + FULL). WAL + NORMAL
    ; ne synchronise plus qu'aux checkpoints, ce qui supprime la latence
    ; ressentie lors des sauvegardes massives (acceptation de mission, etc.).
    _SQLite_Exec($g_hSaveDb, "PRAGMA save.journal_mode = WAL;")
    _SQLite_Exec($g_hSaveDb, "PRAGMA save.synchronous = NORMAL;")

    If $iTables = 0 Then
        ; Sauvegarde neuve : schema courant et version posee dans la meme
        ; transaction, pour ne jamais laisser des tables sans version.
        If _SQLite_Exec($g_hSaveDb, "BEGIN IMMEDIATE;") <> $SQLITE_OK Then Return $SAVE_OPEN_FAILED
        Save_EnsureSchema()
        If _SQLite_Exec($g_hSaveDb, "PRAGMA save.user_version = " & $SAVE_SCHEMA_VERSION & ";") <> $SQLITE_OK Or _
                _SQLite_Exec($g_hSaveDb, "COMMIT;") <> $SQLITE_OK Then
            _SQLite_Exec($g_hSaveDb, "ROLLBACK;")
            Return $SAVE_OPEN_FAILED
        EndIf
        Return $SAVE_OPEN_OK
    EndIf

    ; Sauvegarde existante : son schema n'evolue QUE par migration (pas de
    ; CREATE TABLE IF NOT EXISTS qui masquerait une migration oubliee).
    If $iVersion < $SAVE_SCHEMA_VERSION Then
        Log_Info("Migration de la sauvegarde v" & $iVersion & " -> v" & $SAVE_SCHEMA_VERSION)
        If Not Save_BackupSave($sSavePath, $iVersion) Then
            Log_Error("Copie de securite avant migration impossible")
            Return $SAVE_OPEN_MIGRATION_FAILED
        EndIf
        If Not Save_RunMigrations($iVersion) Then
            Log_Error("Migration v" & $iVersion & " -> v" & $SAVE_SCHEMA_VERSION & " en echec, sauvegarde intacte")
            Return $SAVE_OPEN_MIGRATION_FAILED
        EndIf
    EndIf
    Return $SAVE_OPEN_OK
EndFunc

; Reset explicite d'une sauvegarde qu'on ne sait pas reprendre ($iVersion : sa
; version, 0 si jamais versionnee) : le fichier est renomme en
; savegame.v<N>.bak (journal WAL eventuel compris) et une sauvegarde neuve est
; creee a sa place. La connexion doit etre fermee. Retourne un $SAVE_OPEN_*.
Func Save_ArchiveAndRecreate($sSavePath, $iVersion)
    Local $sBackup = Save_GetBackupPath($sSavePath, $iVersion)
    Local $aSuffixes[3] = ["", "-wal", "-shm"]
    For $sSuffix In $aSuffixes
        FileDelete($sBackup & $sSuffix)
        If FileExists($sSavePath & $sSuffix) And Not FileMove($sSavePath & $sSuffix, $sBackup & $sSuffix) Then
            Return $SAVE_OPEN_FAILED
        EndIf
    Next
    Return Save_OpenDatabases($sSavePath)
EndFunc

; Copie coherente de la sauvegarde attachee (journal WAL compris) dans $sPath,
; remplace s'il existe. Contrairement a une copie du fichier, elle ne peut pas
; saisir une ecriture a moitie faite. Sert a la copie de securite avant
; migration et a la sauvegarde jointe a un signalement de bug (issue #1096).
Func Save_SnapshotTo($sPath)
    FileDelete($sPath)
    Local $sSql = "VACUUM save INTO '" & StringReplace($sPath, "'", "''") & "';"
    Return (_SQLite_Exec($g_hSaveDb, $sSql) = $SQLITE_OK And FileExists($sPath) = 1)
EndFunc

Func Save_CloseDatabases()
    If $g_hSaveDb <> 0 Then
        _SQLite_Close($g_hSaveDb)
        $g_hSaveDb = 0
    EndIf
EndFunc

Func Save_Shutdown()
    Save_CloseDatabases()
    _SQLite_Shutdown()
EndFunc
