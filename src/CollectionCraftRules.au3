#include-once

; ============================================================================
; Objets de collection assembles (issue #1401).
;
; Module pur : un objet assemble (Franc Masson, Appareil photo numerique,
; Collection de Chupi Chupa) se debloque quand le joueur possede tous ses
; elements. Les recettes viennent de la table de reference
; `collection_item_parts`, chargee en tableau [n][2] : code de l'objet
; assemble, code d'un element. Les objets possedes arrivent en Map dont les
; cles sont les codes.
; ============================================================================

Global Enum _
    $COLLECTION_CRAFT_COL_ITEM = 0, _
    $COLLECTION_CRAFT_COL_PART, _
    $COLLECTION_CRAFT_COL_MAX

; Objets assembles que l'obtention de $sPartCode vient de completer : ceux dont
; c'est un element, pas encore possedes, et dont tous les elements le sont
; ($sPartCode doit deja figurer dans $mOwned). Tableau de codes, vide sinon.
Func CollectionCraftRules_CompletedBy(ByRef $aParts, ByRef $mOwned, $sPartCode)
    Local $aCandidates[0]
    For $i = 0 To UBound($aParts) - 1
        If String($aParts[$i][$COLLECTION_CRAFT_COL_PART]) <> String($sPartCode) Then ContinueLoop
        __CollectionCraftRules_AddUnique($aCandidates, String($aParts[$i][$COLLECTION_CRAFT_COL_ITEM]))
    Next
    Return __CollectionCraftRules_KeepCompleted($aParts, $mOwned, $aCandidates)
EndFunc

; Tous les objets assembles pas encore possedes dont chaque element l'est : une
; sauvegarde qui avait deja tout reuni avant l'arrivee des objets assembles.
Func CollectionCraftRules_AllCompleted(ByRef $aParts, ByRef $mOwned)
    Local $aCandidates[0]
    For $i = 0 To UBound($aParts) - 1
        __CollectionCraftRules_AddUnique($aCandidates, String($aParts[$i][$COLLECTION_CRAFT_COL_ITEM]))
    Next
    Return __CollectionCraftRules_KeepCompleted($aParts, $mOwned, $aCandidates)
EndFunc

; Objets assembles possedes dont $sPartCode est un element : ceux que perd la
; collection quand cet element disparait (outil de dev, issue #1405). Tableau
; de codes, vide sinon.
Func CollectionCraftRules_OwnedUsing(ByRef $aParts, ByRef $mOwned, $sPartCode)
    Local $aOut[0]
    For $i = 0 To UBound($aParts) - 1
        ; == : seul comparateur de chaines sensible a la casse (<> ne l'est pas).
        If Not (String($aParts[$i][$COLLECTION_CRAFT_COL_PART]) == String($sPartCode)) Then ContinueLoop
        If Not MapExists($mOwned, String($aParts[$i][$COLLECTION_CRAFT_COL_ITEM])) Then ContinueLoop
        __CollectionCraftRules_AddUnique($aOut, String($aParts[$i][$COLLECTION_CRAFT_COL_ITEM]))
    Next
    Return $aOut
EndFunc

; Tous les elements de $sItemCode sont-ils possedes ? False pour un objet sans
; element (code inconnu des recettes).
Func CollectionCraftRules_IsComplete(ByRef $aParts, ByRef $mOwned, $sItemCode)
    Local $iParts = 0
    For $i = 0 To UBound($aParts) - 1
        If String($aParts[$i][$COLLECTION_CRAFT_COL_ITEM]) <> String($sItemCode) Then ContinueLoop
        If Not MapExists($mOwned, String($aParts[$i][$COLLECTION_CRAFT_COL_PART])) Then Return False
        $iParts += 1
    Next
    Return ($iParts > 0)
EndFunc

Func __CollectionCraftRules_KeepCompleted(ByRef $aParts, ByRef $mOwned, ByRef $aCandidates)
    Local $aOut[0]
    For $i = 0 To UBound($aCandidates) - 1
        If MapExists($mOwned, $aCandidates[$i]) Then ContinueLoop
        If Not CollectionCraftRules_IsComplete($aParts, $mOwned, $aCandidates[$i]) Then ContinueLoop
        __CollectionCraftRules_AddUnique($aOut, $aCandidates[$i])
    Next
    Return $aOut
EndFunc

Func __CollectionCraftRules_AddUnique(ByRef $aList, $sValue)
    For $i = 0 To UBound($aList) - 1
        If $aList[$i] == $sValue Then Return
    Next
    ReDim $aList[UBound($aList) + 1]
    $aList[UBound($aList) - 1] = $sValue
EndFunc
