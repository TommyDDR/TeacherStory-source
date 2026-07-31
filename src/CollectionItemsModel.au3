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

; Poids de tirage d'une rarete au ramassage d'un objet en classe (US #745),
; indices 0..$COLLECTION_ITEM_RARITY_MAX, exprimes en pourcents (total 100).
Global Const $COLLECTION_ITEM_RARITY_WEIGHT_TOTAL = 100
Global $g_aCollectionItemRarityWeights[$COLLECTION_ITEM_RARITY_MAX + 1] = [50, 25, 13, 7, 4, 1]

Global $g_aCollectionItemDefs[0][$COLLECTION_ITEM_DEF_MAX]
; Index id -> ligne de $g_aCollectionItemDefs (-1 si id inconnu).
Global $g_aCollectionItemIdToIndex[0]
; Index code -> ligne de $g_aCollectionItemDefs. Map : les cles sont des chaines.
Global $g_mCollectionItemCodeToIndex[]
; Objets debloques par le joueur (US #745), miroir memoire de la table
; `collection_items_unlocked`. Cle = id d'objet en chaine (cf. regle des cles de
; Map AutoIt), valeur = True.
Global $g_mCollectionItemUnlocked[]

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

; --- Collection du joueur (US #745) -----------------------------------------

; Charge la liste des objets deja debloques. Une collection vide est un etat
; normal (nouvelle partie) : pas d'echec.
Func CollectionItems_LoadUnlocked()
    Local $mEmpty[]
    $g_mCollectionItemUnlocked = $mEmpty

    Local $aIds[0]
    If Not CollectionItemsDb_LoadUnlocked($aIds) Then
        Return False
    EndIf

    For $i = 0 To UBound($aIds) - 1
        $g_mCollectionItemUnlocked[String(Int($aIds[$i]))] = True
    Next
    Return True
EndFunc

Func CollectionItems_IsUnlocked($iItemId)
    Return MapExists($g_mCollectionItemUnlocked, String(Int($iItemId)))
EndFunc

; Debloque l'objet et le persiste immediatement (le deblocage ne doit pas
; dependre d'une sauvegarde ulterieure).
Func CollectionItems_Unlock($iItemId)
    $iItemId = Int($iItemId)
    If CollectionItems_GetIndexById($iItemId) < 0 Then
        Return False
    EndIf
    If CollectionItems_IsUnlocked($iItemId) Then
        Return False
    EndIf

    $g_mCollectionItemUnlocked[String($iItemId)] = True
    CollectionItemsDb_InsertUnlocked($iItemId)
    Return True
EndFunc

; Tire une rarete selon les poids du catalogue (50/25/13/7/4/1 %).
Func CollectionItems_RollRarity()
    Local $iRoll = Random(1, $COLLECTION_ITEM_RARITY_WEIGHT_TOTAL, 1)
    Local $iCumul = 0
    For $iRarity = 0 To UBound($g_aCollectionItemRarityWeights) - 1
        $iCumul += Int($g_aCollectionItemRarityWeights[$iRarity])
        If $iRoll <= $iCumul Then
            Return $iRarity
        EndIf
    Next
    Return 0
EndFunc

; Id d'un objet au hasard dans la rarete demandee, -1 si aucun ne convient.
; $bLockedOnly : ne retenir que les objets pas encore debloques.
; Les objets saisonniers (event <> '') sont exclus du tirage en cours : ils sont
; reserves a leur evenement.
Func CollectionItems_PickRandomInRarity($iRarity, $bLockedOnly)
    Local $aPool[0]
    For $i = 0 To UBound($g_aCollectionItemDefs) - 1
        If Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_RARITY]) <> Int($iRarity) Then ContinueLoop
        If String($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_EVENT]) <> $COLLECTION_ITEM_EVENT_NONE Then ContinueLoop
        Local $iItemId = Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID])
        If $bLockedOnly And CollectionItems_IsUnlocked($iItemId) Then ContinueLoop
        ReDim $aPool[UBound($aPool) + 1]
        $aPool[UBound($aPool) - 1] = $iItemId
    Next
    If UBound($aPool) = 0 Then
        Return -1
    EndIf
    Return $aPool[Random(0, UBound($aPool) - 1, 1)]
EndFunc

; Objet obtenu en ramassant un objet lance en classe (US #745) : rarete tiree
; aux poids, puis un objet non debloque de cette rarete. Si elle est epuisee, on
; redescend de rarete en rarete ; en dernier recours (tout debloque), on renvoie
; un objet quelconque de la rarete d'origine (doublon). -1 si le catalogue ne
; fournit rien.
Func CollectionItems_RollRewardItemId()
    Local $iRarity = CollectionItems_RollRarity()

    Local $iItemId = CollectionItems_PickRandomInRarity($iRarity, True)
    If $iItemId >= 0 Then
        Return $iItemId
    EndIf

    For $iLower = $iRarity - 1 To 0 Step -1
        $iItemId = CollectionItems_PickRandomInRarity($iLower, True)
        If $iItemId >= 0 Then
            Return $iItemId
        EndIf
    Next

    Return CollectionItems_PickRandomInRarity($iRarity, False)
EndFunc
