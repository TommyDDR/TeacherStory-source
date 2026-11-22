#include-once
#include <SQLite.au3>
#include <SQLite.dll.au3>
#include "engine\GamePaths.au3"
#include "Log.au3"
#include "SaveIntegrity.au3"

Global $g_hSaveDb = 0

; Issue de l'ouverture de la sauvegarde (Save_Init / Save_OpenDatabases).
Global Enum _
        $SAVE_OPEN_OK, _
        $SAVE_OPEN_FAILED, _            ; SQLite, ouverture ou attache en echec
        $SAVE_OPEN_TOO_NEW, _           ; creee par une version plus recente du jeu
        $SAVE_OPEN_MIGRATION_FAILED, _  ; copie ou migration en echec (sauvegarde intacte)
        $SAVE_OPEN_UNVERSIONED, _       ; anterieure au versionnage : a archiver (Save_ArchiveAndRecreate)
        $SAVE_OPEN_TAMPERED             ; modifiee hors du jeu : signature fausse ou absente (issue #1411)

; Compteur d'imbrication des transactions : SQLite ne supporte pas les
; BEGIN imbriqués. On n'ouvre une vraie transaction qu'au niveau 0, ce qui
; permet d'encadrer une fonction isolée comme un bloc plus large sans risque.
Global $g_iSaveTxDepth = 0
; Drapeau d'echec de la transaction de sauvegarde courante (issue #491). Mis a
; True par Save_Exec si une ecriture echoue dans une transaction ; Save_CommitTx
; fait alors un ROLLBACK au lieu d'un COMMIT. Remis a False a l'ouverture (depth 0).
Global $g_bSaveTxError = False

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
; $bVerifyIntegrity : refuser une sauvegarde modifiee hors du jeu (release
; seulement, issue #1411).
Func Save_Init($sDbPath, $bVerifyIntegrity = False)
    If _SQLite_Startup(Game_SqliteDllPath(), False, 1) <> $SQLITE_OK Then
        Return $SAVE_OPEN_FAILED
    EndIf
    Return Save_OpenDatabases($sDbPath, $bVerifyIntegrity)
EndFunc

; Ouvre la base de reference en memoire et la seme, attache la sauvegarde
; $sSavePath (creee si absente) puis la cree, la verifie ou la migre selon sa
; version. SQLite doit etre demarre. Hors $SAVE_OPEN_OK, la connexion est
; refermee ($g_hSaveDb = 0) et le fichier n'a pas ete modifie.
Func Save_OpenDatabases($sSavePath, $bVerifyIntegrity = False)
    SaveIntegrity_Reset()
    $g_iSaveTxDepth = 0
    $g_hSaveDb = _SQLite_Open(":memory:")
    If @error Then
        $g_hSaveDb = 0
        Return $SAVE_OPEN_FAILED
    EndIf

    Save_EnsureBasicDatas()
    ; Nouvelle base de reference : le releve du francais du seed est a refaire
    ; avant d'y poser une traduction (issue #1415).
    Save_ResetReferenceTranslations()

    ; Chemin en litteral SQL : une apostrophe (nom d'utilisateur Windows) doit
    ; etre doublee.
    Local $sAttach = "ATTACH DATABASE '" & StringReplace($sSavePath, "'", "''") & "' AS save;"
    If _SQLite_Exec($g_hSaveDb, $sAttach) <> $SQLITE_OK Then
        Save_CloseDatabases()
        Return $SAVE_OPEN_FAILED
    EndIf

    Local $iStatus = Save_PrepareSave($sSavePath, $bVerifyIntegrity)
    If $iStatus <> $SAVE_OPEN_OK Then Save_CloseDatabases()
    Return $iStatus
EndFunc

; Amene la sauvegarde attachee au schema courant. Les cas qui refusent la
; sauvegarde (trop recente, non versionnee, modifiee) sortent AVANT toute
; ecriture, y compris le passage en WAL qui modifie l'en-tete du fichier.
Func Save_PrepareSave($sSavePath, $bVerifyIntegrity = False)
    Local $iTables = Save_CountSaveTables()
    Local $iVersion = Save_GetSaveVersion()
    If $iTables < 0 Or $iVersion < 0 Then Return $SAVE_OPEN_FAILED

    If $iTables > 0 Then
        If $iVersion = 0 Then Return $SAVE_OPEN_UNVERSIONED
        If $iVersion > $SAVE_SCHEMA_VERSION Then
            Log_Error("Sauvegarde en schema v" & $iVersion & ", plus recent que le jeu (v" & $SAVE_SCHEMA_VERSION & ")")
            Return $SAVE_OPEN_TOO_NEW
        EndIf
        ; Signature verifiee sur le schema d'origine, avant toute migration :
        ; elle couvre le contenu tel que le jeu l'a ecrit (issue #1411).
        If $bVerifyIntegrity And Not SaveIntegrity_Verify($g_hSaveDb) Then
            Log_Error("Sauvegarde modifiee hors du jeu : signature absente ou fausse")
            Return $SAVE_OPEN_TAMPERED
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
        ; Signee des sa creation : une sauvegarde neuve est deja valide.
        SaveIntegrity_Reset()
        If Not SaveIntegrity_Sign($g_hSaveDb) Or _
                _SQLite_Exec($g_hSaveDb, "PRAGMA save.user_version = " & $SAVE_SCHEMA_VERSION & ";") <> $SQLITE_OK Or _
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
    Return Save_ArchiveToAndRecreate($sSavePath, Save_GetBackupPath($sSavePath, $iVersion))
EndFunc

; Meme reset, l'ancienne sauvegarde archivee sous $sBackup (journal WAL
; eventuel compris), une archive precedente du meme nom remplacee.
Func Save_ArchiveToAndRecreate($sSavePath, $sBackup)
    Local $aSuffixes[3] = ["", "-wal", "-shm"]
    For $sSuffix In $aSuffixes
        FileDelete($sBackup & $sSuffix)
        If FileExists($sSavePath & $sSuffix) And Not FileMove($sSavePath & $sSuffix, $sBackup & $sSuffix) Then
            Return $SAVE_OPEN_FAILED
        EndIf
    Next
    Return Save_OpenDatabases($sSavePath)
EndFunc

; Archive d'une sauvegarde refusee car modifiee hors du jeu (issue #1411) :
; savegame.db -> savegame.modified.bak, dans le meme dossier.
Func Save_GetTamperedBackupPath($sSavePath)
    Return StringRegExpReplace($sSavePath, "(?i)\.db$", "") & ".modified.bak"
EndFunc

Func Save_BeginTx()
    If $g_hSaveDb = 0 Then
        Return
    EndIf
    If $g_iSaveTxDepth = 0 Then
        $g_bSaveTxError = False
        _SQLite_Exec($g_hSaveDb, "BEGIN TRANSACTION;")
    EndIf
    $g_iSaveTxDepth += 1
EndFunc

; Ferme un niveau de transaction. Au niveau 0, signe la sauvegarde (issue
; #1411) puis committe ; une ecriture en echec ou une signature impossible
; annule tout (ROLLBACK) plutot que de laisser une sauvegarde partielle ou mal
; signee (issue #491). False si la transaction a ete annulee.
Func Save_CommitTx()
    If $g_hSaveDb = 0 Then
        Return False
    EndIf
    If $g_iSaveTxDepth <= 0 Then
        Return False
    EndIf
    $g_iSaveTxDepth -= 1
    If $g_iSaveTxDepth > 0 Then Return True

    If Not $g_bSaveTxError And Not SaveIntegrity_Sign($g_hSaveDb) Then
        Log_Error("Signature de la sauvegarde impossible : transaction annulee")
        $g_bSaveTxError = True
    EndIf
    If $g_bSaveTxError Then
        _SQLite_Exec($g_hSaveDb, "ROLLBACK;")
        ConsoleWrite("[Save] Transaction annulee (ROLLBACK) suite a une erreur SQLite." & @CRLF)
        Return False
    EndIf
    Return (_SQLite_Exec($g_hSaveDb, "COMMIT;") = $SQLITE_OK)
EndFunc

; Seul point d'ecriture de la sauvegarde (issues #491, #1411) : logue un echec
; et, dans une transaction, la marque pour ROLLBACK au commit. Hors transaction,
; l'ecriture ouvre la sienne, pour etre signee dans le meme COMMIT. Les
; ecritures multi-instructions s'encadrent de Save_BeginTx / Save_CommitTx (une
; seule signature pour tout le lot). Garde : tests\test_save_integrity.au3.
Func Save_Exec($sSql)
    If $g_hSaveDb = 0 Then
        Return $SQLITE_ERROR
    EndIf
    If $g_iSaveTxDepth = 0 Then
        Save_BeginTx()
        Local $iOwnRet = Save_Exec($sSql)
        If Not Save_CommitTx() And $iOwnRet = $SQLITE_OK Then $iOwnRet = $SQLITE_ERROR
        Return $iOwnRet
    EndIf
    Local $iRet = _SQLite_Exec($g_hSaveDb, $sSql)
    If $iRet <> $SQLITE_OK Then
        $g_bSaveTxError = True
        ConsoleWrite("[Save] Echec SQLite (code " & $iRet & ") : " & StringLeft($sSql, 120) & @CRLF)
    EndIf
    Return $iRet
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
    SaveIntegrity_Reset()
    $g_iSaveTxDepth = 0
EndFunc

Func Save_Shutdown()
    Save_CloseDatabases()
    _SQLite_Shutdown()
EndFunc
