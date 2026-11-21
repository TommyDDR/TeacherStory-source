#include-once

; Liste des objets de l'onglet « Objets de collection » de l'ecran Chez soi
; (US #783, silhouettes des objets manquants : issue #1394). Regles pures, sans
; rendu ni base, testees par tests\test_collection_list_rules.au3.
;
; Chaque liste produite est un tableau [n][2] : id d'objet, puis 1 si l'objet
; n'est pas encore possede (dessine en silhouette) ou 0 s'il l'est.

Global Enum _
    $COLLECTION_LIST_COL_ID = 0, _
    $COLLECTION_LIST_COL_MISSING, _
    $COLLECTION_LIST_COL_MAX

; Prefixe des cles de libelle de rarete (« ChezSoi_Rarity0 » .. « ChezSoi_Rarity5 »).
Global Const $COLLECTION_LIST_RARITY_KEY_PREFIX = "ChezSoi_Rarity"

; Repartit le catalogue en deux listes, dans l'ordre du catalogue : les objets
; de rarete >= $iRareMin (cadre jaune) et les autres. Sans $bShowMissing, seuls
; les objets possedes sont gardes ; avec, les manquants restent a leur place et
; sont marques. $aIds / $aRarities : colonnes id et rarete du catalogue ;
; $mUnlocked : objets possedes (cle = id en chaine).
Func CollectionListRules_Split(ByRef $aIds, ByRef $aRarities, ByRef $mUnlocked, $bShowMissing, $iRareMin, ByRef $aRare, ByRef $aCommon)
    Local $iCount = UBound($aIds)
    Local $aRareTmp[$iCount][$COLLECTION_LIST_COL_MAX], $aCommonTmp[$iCount][$COLLECTION_LIST_COL_MAX]
    Local $iRare = 0, $iCommon = 0
    For $i = 0 To $iCount - 1
        Local $iItemId = Int($aIds[$i])
        Local $bOwned = MapExists($mUnlocked, String($iItemId))
        If Not $bOwned And Not $bShowMissing Then ContinueLoop
        If Int($aRarities[$i]) >= Int($iRareMin) Then
            $aRareTmp[$iRare][$COLLECTION_LIST_COL_ID] = $iItemId
            $aRareTmp[$iRare][$COLLECTION_LIST_COL_MISSING] = ($bOwned ? 0 : 1)
            $iRare += 1
        Else
            $aCommonTmp[$iCommon][$COLLECTION_LIST_COL_ID] = $iItemId
            $aCommonTmp[$iCommon][$COLLECTION_LIST_COL_MISSING] = ($bOwned ? 0 : 1)
            $iCommon += 1
        EndIf
    Next
    ReDim $aRareTmp[$iRare][$COLLECTION_LIST_COL_MAX]
    ReDim $aCommonTmp[$iCommon][$COLLECTION_LIST_COL_MAX]
    $aRare = $aRareTmp
    $aCommon = $aCommonTmp
EndFunc

; Cle de libelle de la rarete d'un objet (popup « ??? » d'une silhouette),
; bornee a 0..$iRarityMax.
Func CollectionListRules_GetRarityKey($iRarity, $iRarityMax)
    $iRarity = Int($iRarity)
    If $iRarity < 0 Then $iRarity = 0
    If $iRarity > Int($iRarityMax) Then $iRarity = Int($iRarityMax)
    Return $COLLECTION_LIST_RARITY_KEY_PREFIX & $iRarity
EndFunc
