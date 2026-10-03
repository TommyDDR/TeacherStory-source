#include-once
#include <SQLite.au3>
#include <SQLite.dll.au3>
#include "engine\GamePaths.au3"

Global $g_hSaveDb = 0

#include "SaveSchema.au3"

; Deux bases sur une seule connexion (issue #1088) :
;   - main (:memory:) : donnees de reference, semees a chaque lancement depuis
;     SaveSchema.au3 (Save_EnsureBasicDatas) ;
;   - save (savegame.db attache) : progression du joueur, seule base persistee.
; Les requetes du jeu ne nomment pas la base : SQLite cherche une table non
; qualifiee dans main puis dans les bases attachees, et aucun nom n'existe dans
; les deux (verifie par tests\test_save_databases.au3).
Func Save_Init($sDbPath)
    Local $iStartup = _SQLite_Startup(Game_SqliteDllPath(), False, 1)
    If $iStartup <> $SQLITE_OK Then
        Return
    EndIf

    If Not Save_OpenDatabases($sDbPath) Then
        _SQLite_Shutdown()
    EndIf
EndFunc

; Ouvre la base de reference en memoire et la seme, attache la sauvegarde
; $sSavePath (creee si absente) et y cree les tables de progression manquantes.
; SQLite doit etre demarre. False, avec $g_hSaveDb = 0, si l'ouverture ou
; l'attache echoue.
Func Save_OpenDatabases($sSavePath)
    $g_hSaveDb = _SQLite_Open(":memory:")
    If @error Then
        $g_hSaveDb = 0
        Return False
    EndIf

    Save_EnsureBasicDatas()

    ; Chemin en litteral SQL : une apostrophe (nom d'utilisateur Windows) doit
    ; etre doublee.
    Local $sAttach = "ATTACH DATABASE '" & StringReplace($sSavePath, "'", "''") & "' AS save;"
    If _SQLite_Exec($g_hSaveDb, $sAttach) <> $SQLITE_OK Then
        _SQLite_Close($g_hSaveDb)
        $g_hSaveDb = 0
        Return False
    EndIf

    ; Jeu mono-processus : on relâche la durabilité maximale de SQLite pour
    ; éliminer le fsync par instruction (défaut DELETE + FULL). WAL + NORMAL
    ; ne synchronise plus qu'aux checkpoints, ce qui supprime la latence
    ; ressentie lors des sauvegardes massives (acceptation de mission, etc.).
    _SQLite_Exec($g_hSaveDb, "PRAGMA save.journal_mode = WAL;")
    _SQLite_Exec($g_hSaveDb, "PRAGMA save.synchronous = NORMAL;")

    Save_EnsureSchema()
    Return True
EndFunc

Func Save_Shutdown()
    If $g_hSaveDb <> 0 Then
        _SQLite_Close($g_hSaveDb)
        $g_hSaveDb = 0
    EndIf
    _SQLite_Shutdown()
EndFunc
