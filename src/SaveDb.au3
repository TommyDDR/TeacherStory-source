#include-once
#include <SQLite.au3>
#include <SQLite.dll.au3>

Global $g_hSaveDb = 0

#include "SaveSchema.au3"


Func Save_Init($sDbPath)
    Local $iStartup = _SQLite_Startup("", False, 1)
    If $iStartup <> $SQLITE_OK Then
        Return
    EndIf

    $g_hSaveDb = _SQLite_Open($sDbPath)
    If @error Then
        $g_hSaveDb = 0
        _SQLite_Shutdown()
        Return
    EndIf

    Save_EnsureSchema()
EndFunc

Func Save_Shutdown()
    If $g_hSaveDb <> 0 Then
        _SQLite_Close($g_hSaveDb)
        $g_hSaveDb = 0
    EndIf
    _SQLite_Shutdown()
EndFunc
