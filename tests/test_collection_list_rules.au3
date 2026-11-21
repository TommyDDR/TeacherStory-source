#include-once
#include "..\src\CollectionListRules.au3"
#include "_assert.au3"

; Tests de la liste des objets de l'onglet collection (issue #1394).
;
; Contrat teste :
;   1. SANS l'option, seuls les objets possedes sont listes, rares a part.
;   2. AVEC l'option, les manquants restent a leur place (ordre du catalogue)
;      et sont marques ; le cadre des rares en contient meme sans rare possede.
;   3. LA CLE de rarete est bornee a 0..max.

Func Test_CollectionListRules()
    _Test_Section("CollectionListRules")

    ; Catalogue : id 1..6, raretes 0, 3, 1, 5, 2, 4.
    Local $aIds[6] = [1, 2, 3, 4, 5, 6]
    Local $aRarities[6] = [0, 3, 1, 5, 2, 4]
    Local $mUnlocked[]
    $mUnlocked["3"] = True
    $mUnlocked["1"] = True

    Local $aRare[0][0], $aCommon[0][0]

    ; --- Option decochee --------------------------------------------------------
    CollectionListRules_Split($aIds, $aRarities, $mUnlocked, False, 3, $aRare, $aCommon)
    _eq(_Test_CollectionListJoin($aRare), "", "sans option : aucun rare possede")
    _eq(_Test_CollectionListJoin($aCommon), "1,3", "sans option : communs possedes, ordre du catalogue")

    ; --- Option cochee ----------------------------------------------------------
    CollectionListRules_Split($aIds, $aRarities, $mUnlocked, True, 3, $aRare, $aCommon)
    _eq(_Test_CollectionListJoin($aRare), "2?,4?,6?", "avec option : rares manquants en silhouette")
    _eq(_Test_CollectionListJoin($aCommon), "1,3,5?", "avec option : manquant a sa place")

    $mUnlocked["4"] = True
    CollectionListRules_Split($aIds, $aRarities, $mUnlocked, True, 3, $aRare, $aCommon)
    _eq(_Test_CollectionListJoin($aRare), "2?,4,6?", "avec option : rare possede parmi les silhouettes")

    ; --- Cle de rarete ----------------------------------------------------------
    _eq(CollectionListRules_GetRarityKey(3, 5), "ChezSoi_Rarity3", "rarete 3")
    _eq(CollectionListRules_GetRarityKey(-1, 5), "ChezSoi_Rarity0", "rarete negative bornee a 0")
    _eq(CollectionListRules_GetRarityKey(9, 5), "ChezSoi_Rarity5", "rarete bornee au max")
EndFunc

; « id » pour un objet possede, « id? » pour une silhouette, separes par des virgules.
Func _Test_CollectionListJoin(ByRef $aList)
    Local $sOut = ""
    For $i = 0 To UBound($aList) - 1
        If $i > 0 Then $sOut &= ","
        $sOut &= $aList[$i][$COLLECTION_LIST_COL_ID]
        If $aList[$i][$COLLECTION_LIST_COL_MISSING] = 1 Then $sOut &= "?"
    Next
    Return $sOut
EndFunc
