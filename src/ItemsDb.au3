#include-once
#include "SaveDb.au3"
#include "ItemsModel.au3"

Func ItemsDb_LoadDefinitions(ByRef $aRows)
    ReDim $aRows[0][$ITEM_DEF_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT id, hud_slot, variant, name, desc, flavor, always_use, frame, heal_base, pack_1, pack_2, cost_1, cost_2 FROM items ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][$ITEM_DEF_MAX]
        $aRows[$iCount][$ITEM_DEF_ID] = Int(Number($aRow[0]))
        $aRows[$iCount][$ITEM_DEF_HUD_SLOT] = Int(Number($aRow[1]))
        $aRows[$iCount][$ITEM_DEF_VARIANT] = Int(Number($aRow[2]))
        $aRows[$iCount][$ITEM_DEF_NAME] = String($aRow[3])
        $aRows[$iCount][$ITEM_DEF_DESC] = String($aRow[4])
        $aRows[$iCount][$ITEM_DEF_FLAVOR] = ItemsDb_NormalizeNullableText($aRow[5], "")
        $aRows[$iCount][$ITEM_DEF_ALWAYS] = Int(Number($aRow[6]) <> 0)
        $aRows[$iCount][$ITEM_DEF_FRAME] = Int(Number($aRow[7]))
        $aRows[$iCount][$ITEM_DEF_HEAL_BASE] = Int(Number($aRow[8]))
        $aRows[$iCount][$ITEM_DEF_PACK_1] = Int(Number($aRow[9]))
        $aRows[$iCount][$ITEM_DEF_PACK_2] = Int(Number($aRow[10]))
        $aRows[$iCount][$ITEM_DEF_COST_1] = Int(Number($aRow[11]))
        $aRows[$iCount][$ITEM_DEF_COST_2] = Int(Number($aRow[12]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc

Func ItemsDb_NormalizeNullableText($vValue, $sDefault = "")
    If IsKeyword($vValue) Then
        Return $sDefault
    EndIf
    If VarGetType($vValue) = "Null" Then
        Return $sDefault
    EndIf
    Local $sValue = String($vValue)
    If StringLower($sValue) = "null" Then
        Return $sDefault
    EndIf
    Return $sValue
EndFunc
