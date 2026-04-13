#include-once
#include "SaveDb.au3"

Func SkillsDb_LoadRows(ByRef $aRows)
    ReDim $aRows[0][6]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT id, name, desc, cost, cd, quick FROM skills ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][6]
        $aRows[$iCount][0] = Int(Number($aRow[0]))
        $aRows[$iCount][1] = String($aRow[1])
        $aRows[$iCount][2] = String($aRow[2])
        $aRows[$iCount][3] = Int(Number($aRow[3]))
        $aRows[$iCount][4] = Int(Number($aRow[4]))
        $aRows[$iCount][5] = Int(Number($aRow[5]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc
