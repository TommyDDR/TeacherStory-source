#include-once

; ============================================================================
; Poids des objets de collection dans un tirage (issue #1272).
;
; Module pur, seul endroit ou vit la regle : tout tirage d'objet de collection
; (« Passe un truc », recompense des objectifs bonus, cadeaux de Noel a venir)
; donne a chaque objet du catalogue le poids rendu par
; CollectionItemWeights_Get, avec ses propres bornes de rarete.
;
; Source : logic/Data.as (table des poids par rarete, index 0 a 5) et St 4855
; (_St.as l. 2008-2014) : un objet de l'evenement en cours pese trois fois plus,
; un objet d'un autre evenement ne sort jamais.
; ============================================================================

; Etiquette d'evenement saisonnier (colonne `event` du catalogue).
Global Const $COLLECTION_ITEM_EVENT_NONE = ""
Global Const $COLLECTION_ITEM_EVENT_XMAS = "xmas"
; Objet assemble (issue #1401) : jamais l'evenement en cours, donc poids nul dans
; tout tirage. Il se debloque en reunissant ses elements (CollectionCraftRules).
Global Const $COLLECTION_ITEM_EVENT_CRAFT = "craft"

; Poids d'un objet selon sa rarete, de 0 (commun) a 5 (legendaire).
Global $g_aCollectionItemRarityWeights[6] = [50, 40, 30, 20, 10, 4]
; Facteur d'un objet de l'evenement en cours.
Global Const $COLLECTION_ITEM_EVENT_FACTOR = 3

; Evenement en cours : « xmas » quand Noel est actif (decembre, ou force par la
; touche N), aucun sinon.
Func CollectionItemWeights_CurrentEvent($bXmas)
    If $bXmas Then Return $COLLECTION_ITEM_EVENT_XMAS
    Return $COLLECTION_ITEM_EVENT_NONE
EndFunc

; Poids de l'objet dans un tirage borne a [$iMinRarity, $iMaxRarity]. 0 : il ne
; peut pas sortir -- rarete hors des bornes ou de la table, ou objet d'un autre
; evenement que celui en cours.
Func CollectionItemWeights_Get($iRarity, $sItemEvent, $sCurrentEvent, $iMinRarity, $iMaxRarity)
    $iRarity = Int($iRarity)
    If $iRarity < Int($iMinRarity) Or $iRarity > Int($iMaxRarity) Then Return 0
    If $iRarity < 0 Or $iRarity >= UBound($g_aCollectionItemRarityWeights) Then Return 0
    Local $iWeight = $g_aCollectionItemRarityWeights[$iRarity]
    If String($sItemEvent) = $COLLECTION_ITEM_EVENT_NONE Then Return $iWeight
    If String($sItemEvent) <> String($sCurrentEvent) Then Return 0
    Return $iWeight * $COLLECTION_ITEM_EVENT_FACTOR
EndFunc

; Somme des poids (les negatifs comptent pour 0).
Func CollectionItemWeights_Total(ByRef $aWeights)
    Local $iTotal = 0
    For $i = 0 To UBound($aWeights) - 1
        If Int($aWeights[$i]) > 0 Then $iTotal += Int($aWeights[$i])
    Next
    Return $iTotal
EndFunc

; Index retenu pour un jet $iRoll dans [0, total - 1] : chaque index couvre une
; tranche de la largeur de son poids, dans l'ordre. -1 si le jet tombe hors de
; toutes les tranches (total nul).
Func CollectionItemWeights_PickIndex(ByRef $aWeights, $iRoll)
    Local $iCumul = 0
    For $i = 0 To UBound($aWeights) - 1
        If Int($aWeights[$i]) <= 0 Then ContinueLoop
        $iCumul += Int($aWeights[$i])
        If Int($iRoll) < $iCumul Then Return $i
    Next
    Return -1
EndFunc

; Tirage pondere : index tire, -1 si aucun poids.
Func CollectionItemWeights_Draw(ByRef $aWeights)
    Local $iTotal = CollectionItemWeights_Total($aWeights)
    If $iTotal <= 0 Then Return -1
    Return CollectionItemWeights_PickIndex($aWeights, Random(0, $iTotal - 1, 1))
EndFunc
