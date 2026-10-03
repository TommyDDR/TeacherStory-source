#include-once
#include <SQLite.au3>
#include <SQLite.dll.au3>
#include "engine\GamePaths.au3"

Global $g_hSaveDb = 0

#include "SaveSchema.au3"


Func Save_Init($sDbPath)
    Local $iStartup = _SQLite_Startup(Game_SqliteDllPath(), False, 1)
    If $iStartup <> $SQLITE_OK Then
        Return
    EndIf

    $g_hSaveDb = _SQLite_Open($sDbPath)
    If @error Then
        $g_hSaveDb = 0
        _SQLite_Shutdown()
        Return
    EndIf

    ; Jeu mono-processus : on relâche la durabilité maximale de SQLite pour
    ; éliminer le fsync par instruction (défaut DELETE + FULL). WAL + NORMAL
    ; ne synchronise plus qu'aux checkpoints, ce qui supprime la latence
    ; ressentie lors des sauvegardes massives (acceptation de mission, etc.).
    _SQLite_Exec($g_hSaveDb, "PRAGMA journal_mode = WAL;")
    _SQLite_Exec($g_hSaveDb, "PRAGMA synchronous = NORMAL;")

    Save_EnsureSchema()
EndFunc

Func Save_Shutdown()
    If $g_hSaveDb <> 0 Then
        _SQLite_Close($g_hSaveDb)
        $g_hSaveDb = 0
    EndIf
    _SQLite_Shutdown()
EndFunc
