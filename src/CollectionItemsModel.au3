#include-once

; Objets de collection (issue #743) : catalogue de reference charge une fois au
; demarrage depuis la table `collection_items`, puis lu en memoire (aucune
; requete SQL en cours de partie).
; `code` est le nom court unique de l'objet (phone, totoJ, gortT...), utilise
; comme cle stable par le reste du jeu ; `rarity` va de 0 (commun) a 5
; (legendaire) ; `event` vaut "" ou "xmas" pour les objets saisonniers.

Global Enum _
    $COLLECTION_ITEM_DEF_ID = 0, _
    $COLLECTION_ITEM_DEF_CODE, _
    $COLLECTION_ITEM_DEF_NAME, _
    $COLLECTION_ITEM_DEF_DESC, _
    $COLLECTION_ITEM_DEF_RARITY, _
    $COLLECTION_ITEM_DEF_EVENT, _
    $COLLECTION_ITEM_DEF_MAX

; Rarete maximale presente dans le catalogue (bornes 0..5).
Global Const $COLLECTION_ITEM_RARITY_MAX = 5

; Etiquette d'evenement saisonnier (colonne `event`).
Global Const $COLLECTION_ITEM_EVENT_NONE = ""
Global Const $COLLECTION_ITEM_EVENT_XMAS = "xmas"

Global $g_aCollectionItemDefs[0][$COLLECTION_ITEM_DEF_MAX]
; Index id -> ligne de $g_aCollectionItemDefs (-1 si id inconnu).
Global $g_aCollectionItemIdToIndex[0]
; Index code -> ligne de $g_aCollectionItemDefs. Map : les cles sont des chaines.
Global $g_mCollectionItemCodeToIndex[]

Func CollectionItems_LoadDefinitions()
    ReDim $g_aCollectionItemDefs[0][$COLLECTION_ITEM_DEF_MAX]
    ReDim $g_aCollectionItemIdToIndex[0]
    Local $mEmpty[]
    $g_mCollectionItemCodeToIndex = $mEmpty

    Local $aRows[0][$COLLECTION_ITEM_DEF_MAX]
    If Not CollectionItemsDb_LoadDefinitions($aRows) Then
        Return False
    EndIf

    ReDim $g_aCollectionItemDefs[UBound($aRows)][$COLLECTION_ITEM_DEF_MAX]
    For $i = 0 To UBound($aRows) - 1
        For $j = 0 To $COLLECTION_ITEM_DEF_MAX - 1
            $g_aCollectionItemDefs[$i][$j] = $aRows[$i][$j]
        Next
    Next

    Local $iMaxId = -1
    For $i = 0 To UBound($g_aCollectionItemDefs) - 1
        If Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID]) > $iMaxId Then
            $iMaxId = Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID])
        EndIf
    Next
    If $iMaxId >= 0 Then
        ReDim $g_aCollectionItemIdToIndex[$iMaxId + 1]
        For $i = 0 To UBound($g_aCollectionItemIdToIndex) - 1
            $g_aCollectionItemIdToIndex[$i] = -1
        Next
        For $i = 0 To UBound($g_aCollectionItemDefs) - 1
            $g_aCollectionItemIdToIndex[Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID])] = $i
        Next
    EndIf

    For $i = 0 To UBound($g_aCollectionItemDefs) - 1
        $g_mCollectionItemCodeToIndex[String($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_CODE])] = $i
    Next

    Return (UBound($g_aCollectionItemDefs) > 0)
EndFunc

; Nombre total d'objets du catalogue (denominateur de la collection du joueur).
Func CollectionItems_GetCount()
    Return UBound($g_aCollectionItemDefs)
EndFunc

Func CollectionItems_GetIndexById($iItemId)
    $iItemId = Int($iItemId)
    If $iItemId < 0 Or $iItemId >= UBound($g_aCollectionItemIdToIndex) Then
        Return -1
    EndIf
    Return Int($g_aCollectionItemIdToIndex[$iItemId])
EndFunc

Func CollectionItems_GetIndexByCode($sCode)
    $sCode = String($sCode)
    If Not MapExists($g_mCollectionItemCodeToIndex, $sCode) Then
        Return -1
    EndIf
    Return Int($g_mCollectionItemCodeToIndex[$sCode])
EndFunc

Func CollectionItems_GetValueByIndex($iIndex, $iField, $vDefault = "")
    $iIndex = Int($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aCollectionItemDefs) Then
        Return $vDefault
    EndIf
    Return $g_aCollectionItemDefs[$iIndex][$iField]
EndFunc

Func CollectionItems_GetValueById($iItemId, $iField, $vDefault = "")
    Return CollectionItems_GetValueByIndex(CollectionItems_GetIndexById($iItemId), $iField, $vDefault)
EndFunc

Func CollectionItems_GetValueByCode($sCode, $iField, $vDefault = "")
    Return CollectionItems_GetValueByIndex(CollectionItems_GetIndexByCode($sCode), $iField, $vDefault)
EndFunc

; Id de l'objet portant ce nom court, -1 si inconnu.
Func CollectionItems_GetIdByCode($sCode)
    Return Int(CollectionItems_GetValueByCode($sCode, $COLLECTION_ITEM_DEF_ID, -1))
EndFunc

Func CollectionItems_GetNameById($iItemId)
    Return String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_NAME, ""))
EndFunc

Func CollectionItems_GetDescById($iItemId)
    Return String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_DESC, ""))
EndFunc

Func CollectionItems_GetRarityById($iItemId)
    Return Int(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_RARITY, 0))
EndFunc

Func CollectionItems_GetEventById($iItemId)
    Return String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_EVENT, $COLLECTION_ITEM_EVENT_NONE))
EndFunc
