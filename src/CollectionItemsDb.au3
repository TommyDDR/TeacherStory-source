#include-once
#include "SaveDb.au3"
#include "CollectionItemsModel.au3"

; Lecture de la table de reference `collection_items` (issue #743).
Func CollectionItemsDb_LoadDefinitions(ByRef $aRows)
    ReDim $aRows[0][$COLLECTION_ITEM_DEF_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT id, code, name, desc, rarity, event FROM collection_items ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][$COLLECTION_ITEM_DEF_MAX]
        $aRows[$iCount][$COLLECTION_ITEM_DEF_ID] = Int(Number($aRow[0]))
        $aRows[$iCount][$COLLECTION_ITEM_DEF_CODE] = String($aRow[1])
        $aRows[$iCount][$COLLECTION_ITEM_DEF_NAME] = String($aRow[2])
        $aRows[$iCount][$COLLECTION_ITEM_DEF_DESC] = String($aRow[3])
        $aRows[$iCount][$COLLECTION_ITEM_DEF_RARITY] = Int(Number($aRow[4]))
        $aRows[$iCount][$COLLECTION_ITEM_DEF_EVENT] = String($aRow[5])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc
