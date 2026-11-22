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

    If _SQLite_Query($g_hSaveDb, "SELECT id, code, name, desc, rarity, event, asset FROM collection_items ORDER BY id", $hQuery) <> $SQLITE_OK Then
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
        $aRows[$iCount][$COLLECTION_ITEM_DEF_ASSET] = String($aRow[6])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc

; Elements des objets assembles (issue #1401) : table de reference
; `collection_item_parts`, en [n][2] (code de l'objet assemble, code d'un
; element). Une table vide n'est pas un echec : aucun objet assemble.
Func CollectionItemsDb_LoadParts(ByRef $aParts)
    ReDim $aParts[0][$COLLECTION_CRAFT_COL_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT item_code, part_code FROM collection_item_parts ORDER BY item_code, part_code", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aParts[$iCount + 1][$COLLECTION_CRAFT_COL_MAX]
        $aParts[$iCount][$COLLECTION_CRAFT_COL_ITEM] = String($aRow[0])
        $aParts[$iCount][$COLLECTION_CRAFT_COL_PART] = String($aRow[1])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

; Objets deja debloques par le joueur (US #745) : lecture de la table de
; progression `collection_items_unlocked`. Remplit $aIds (ids d'objets).
Func CollectionItemsDb_LoadUnlocked(ByRef $aIds)
    ReDim $aIds[0]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT item_id FROM collection_items_unlocked ORDER BY item_id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aIds[$iCount + 1]
        $aIds[$iCount] = Int(Number($aRow[0]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

; Marque un objet comme debloque (idempotent : INSERT OR IGNORE sur la cle).
Func CollectionItemsDb_InsertUnlocked($iItemId)
    If $g_hSaveDb = 0 Then
        Return False
    EndIf
    Return (_SQLite_Exec($g_hSaveDb, "INSERT OR IGNORE INTO collection_items_unlocked (item_id) VALUES (" & Int($iItemId) & ")") = $SQLITE_OK)
EndFunc

; Retire un objet de la collection du joueur (outil de dev, issue #1403).
Func CollectionItemsDb_DeleteUnlocked($iItemId)
    If $g_hSaveDb = 0 Then
        Return False
    EndIf
    Return (_SQLite_Exec($g_hSaveDb, "DELETE FROM collection_items_unlocked WHERE item_id = " & Int($iItemId)) = $SQLITE_OK)
EndFunc
