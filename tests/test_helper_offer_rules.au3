#include-once
#include "..\src\HelperOfferRules.au3"
#include "_assert.au3"

; Nouveau tirage des assistants proposes (issue #1198) : un des assistants deja
; proposes est ecarte, le reste est tire sans remise.

; "1,4,7" pour un tableau d'entiers, tel quel (ordre conserve).
Func _Test_HelperOffer_Join(ByRef $a)
    Local $s = ""
    For $i = 0 To UBound($a) - 1
        $s &= ($i = 0 ? "" : ",") & $a[$i]
    Next
    Return $s
EndFunc

; Le meme, trie : pour comparer des tirages sans dependre de l'ordre.
Func _Test_HelperOffer_Sorted(ByRef $a)
    Local $aCopy = $a
    For $i = 0 To UBound($aCopy) - 2
        For $j = $i + 1 To UBound($aCopy) - 1
            If $aCopy[$j] < $aCopy[$i] Then
                Local $iTmp = $aCopy[$i]
                $aCopy[$i] = $aCopy[$j]
                $aCopy[$j] = $iTmp
            EndIf
        Next
    Next
    Return _Test_HelperOffer_Join($aCopy)
EndFunc

Func _Test_HelperOffer_Contains(ByRef $a, $iValue)
    For $i = 0 To UBound($a) - 1
        If Int($a[$i]) = Int($iValue) Then Return True
    Next
    Return False
EndFunc

Func _Test_HelperOffer_AllDistinct(ByRef $a)
    For $i = 0 To UBound($a) - 2
        For $j = $i + 1 To UBound($a) - 1
            If Int($a[$i]) = Int($a[$j]) Then Return False
        Next
    Next
    Return True
EndFunc

Func Test_HelperOfferRules()
    _Test_Section("Nouveau tirage des assistants (#1198)")

    ; --- Assistants encore tirables ----------------------------------------
    Local $aPool[3] = [1, 4, 7]
    Local $aCurrent[2] = [1, 4]
    Local $aCand = HelperOfferRules_Candidates($aPool, $aCurrent, 0)
    _eq(_Test_HelperOffer_Join($aCand), "4,7", "ecarter le 1er propose le retire des tirables")
    $aCand = HelperOfferRules_Candidates($aPool, $aCurrent, 1)
    _eq(_Test_HelperOffer_Join($aCand), "1,7", "ecarter le 2e propose le retire des tirables")
    $aCand = HelperOfferRules_Candidates($aPool, $aCurrent, -1)
    _eq(_Test_HelperOffer_Join($aCand), "1,4,7", "aucun ecarte : tous restent tirables")
    $aCand = HelperOfferRules_Candidates($aPool, $aCurrent, 5)
    _eq(_Test_HelperOffer_Join($aCand), "1,4,7", "indice hors bornes : personne n'est ecarte")

    ; --- Nombre d'assistants proposes ---------------------------------------
    _eq(HelperOfferRules_OfferCount(5, 2), 2, "assez de tirables : le nombre demande")
    _eq(HelperOfferRules_OfferCount(2, 2), 2, "juste assez")
    _eq(HelperOfferRules_OfferCount(1, 2), 1, "pas assez de tirables : ce qu'il reste")
    _eq(HelperOfferRules_OfferCount(0, 2), 0, "plus personne a tirer")
    _eq(HelperOfferRules_OfferCount(3, -1), 0, "une demande negative ne tire personne")

    ; --- 3 assistants debloques, 2 proposes ------------------------------------
    ; L'ecarte parti, il reste exactement 2 tirables : le nouveau venu arrive a
    ; coup sur, avec celui des deux anciens qui n'a pas ete ecarte.
    Local $aOffer = HelperOfferRules_RerollWithout($aPool, $aCurrent, 2, 0)
    _eq(_Test_HelperOffer_Sorted($aOffer), "4,7", "ecarte = 1 : le tirage donne 4 et 7")
    $aOffer = HelperOfferRules_RerollWithout($aPool, $aCurrent, 2, 1)
    _eq(_Test_HelperOffer_Sorted($aOffer), "1,7", "ecarte = 4 : le tirage donne 1 et 7")
    _eq(_Test_HelperOffer_Join($aPool), "1,4,7", "le tirage ne modifie pas la liste des assistants debloques")
    _eq(_Test_HelperOffer_Join($aCurrent), "1,4", "ni la proposition precedente")

    ; --- Cas limites ---------------------------------------------------------
    Local $aPool3[3] = [0, 2, 5]
    Local $aCurrent3[3] = [0, 2, 5]
    $aOffer = HelperOfferRules_RerollWithout($aPool3, $aCurrent3, 3, 2)
    _eq(_Test_HelperOffer_Sorted($aOffer), "0,2", "tout est deja propose : l'ecarte part, la proposition retrecit")

    Local $aEmptyPool[0]
    Local $aNoCurrent[0]
    $aOffer = HelperOfferRules_Reroll($aEmptyPool, $aNoCurrent, 2)
    _eq(UBound($aOffer), 0, "aucun assistant debloque : aucune proposition")
    _eq(HelperOfferRules_PickDropIndex($aNoCurrent), -1, "rien de propose : personne a ecarter")

    Local $aOnePool[1] = [3]
    Local $aOneCurrent[1] = [3]
    _eq(HelperOfferRules_PickDropIndex($aOneCurrent), 0, "un seul propose : c'est lui l'ecarte")
    $aOffer = HelperOfferRules_Reroll($aOnePool, $aOneCurrent, 2)
    _eq(UBound($aOffer), 0, "un seul assistant, ecarte : plus personne a proposer")

    ; Premiere proposition (rien d'affiche avant) : tirage sans ecarte.
    $aOffer = HelperOfferRules_Reroll($aPool, $aNoCurrent, 2)
    _eq(UBound($aOffer), 2, "sans proposition precedente : 2 assistants tires")

    ; --- Un nouveau tirage propose toujours deux assistants ---------------------
    _eq($HELPER_OFFER_REROLL_COUNT, 2, "un nouveau tirage propose 2 assistants")
    ; Passif « Assistant bonus » : 3 proposes a l'arrivee, 2 apres le nouveau tirage.
    Local $aAll[8] = [0, 1, 2, 3, 4, 5, 6, 7]
    Local $aThree[3] = [1, 4, 7]
    Local $iNotTwo = 0
    For $iTry = 1 To 100
        Local $aTwo = HelperOfferRules_Reroll($aAll, $aThree, $HELPER_OFFER_REROLL_COUNT)
        If UBound($aTwo) <> 2 Then $iNotTwo += 1
    Next
    _eq($iNotTwo, 0, "3 proposes a l'arrivee : le nouveau tirage en propose 2")

    ; --- Tirages au hasard : invariants ----------------------------------------
    Local $aBig[8] = [0, 1, 2, 3, 4, 5, 6, 7]
    Local $aShown[2] = [2, 6]
    Local $iBadSize = 0, $iDup = 0, $iOutside = 0, $iUnchanged = 0, $iBadDrop = 0
    Local $mSeen[]
    For $iTry = 1 To 300
        Local $aRoll = HelperOfferRules_Reroll($aBig, $aShown, 2)
        If UBound($aRoll) <> 2 Then
            $iBadSize += 1
            ContinueLoop
        EndIf
        If Not _Test_HelperOffer_AllDistinct($aRoll) Then $iDup += 1
        For $i = 0 To 1
            If Not _Test_HelperOffer_Contains($aBig, $aRoll[$i]) Then $iOutside += 1
            $mSeen[String($aRoll[$i])] = 1
        Next
        ; Les deux anciens ne peuvent pas revenir ensemble : l'un a ete ecarte.
        If _Test_HelperOffer_Contains($aRoll, 2) And _Test_HelperOffer_Contains($aRoll, 6) Then $iUnchanged += 1

        Local $iDrop = HelperOfferRules_PickDropIndex($aShown)
        If $iDrop < 0 Or $iDrop > 1 Then $iBadDrop += 1
    Next
    _eq($iBadSize, 0, "300 tirages : toujours 2 assistants")
    _eq($iDup, 0, "300 tirages : jamais deux fois le meme assistant")
    _eq($iOutside, 0, "300 tirages : seulement des assistants debloques")
    _eq($iUnchanged, 0, "300 tirages : la proposition change toujours")
    _eq($iBadDrop, 0, "300 tirages : l'ecarte est toujours un des proposes")
    _eq(UBound(MapKeys($mSeen)), 8, "300 tirages : chaque assistant debloque finit par sortir")

    ; 3 debloques, 2 proposes, au hasard : le troisieme arrive a chaque fois.
    Local $iMissingNew = 0
    For $iTry = 1 To 100
        Local $aRoll3 = HelperOfferRules_Reroll($aPool, $aCurrent, 2)
        If Not _Test_HelperOffer_Contains($aRoll3, 7) Then $iMissingNew += 1
    Next
    _eq($iMissingNew, 0, "3 debloques : le nouveau tirage amene toujours le troisieme")
EndFunc
