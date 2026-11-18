#include-once
#include "..\src\HelperOfferRules.au3"
#include "_assert.au3"

; Nouveau tirage des assistants proposes (issue #1198) : un des assistants deja
; proposes est ecarte, deux sont tires sans remise parmi les autres, le tout par
; un generateur initialise par une graine. Les valeurs attendues du generateur
; viennent d'un portage de reference ecrit a part.

; "1,4,7" pour un tableau d'entiers, tel quel (ordre conserve).
Func _Test_HelperOffer_Join(ByRef $a)
    Local $s = ""
    For $i = 0 To UBound($a) - 1
        $s &= ($i = 0 ? "" : ",") & $a[$i]
    Next
    Return $s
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

; Les $iCount premiers tirages de 0 a $iSides - 1 pour la graine $iSeed.
Func _Test_HelperOffer_Sequence($iSeed, $iSides, $iCount)
    Local $iState = HelperOfferRules_RandInit($iSeed)
    Local $s = ""
    For $i = 1 To $iCount
        $s &= ($i = 1 ? "" : ",") & HelperOfferRules_RandNext($iState, $iSides)
    Next
    Return $s
EndFunc

Func Test_HelperOfferRules()
    _Test_Section("Nouveau tirage des assistants (#1198)")

    ; --- Generateur : etat initial -------------------------------------------
    _eq(HelperOfferRules_RandInit(0), 478422302, "graine 0 : etat initial")
    _eq(HelperOfferRules_RandInit(1), 482243996, "graine 1 : etat initial")
    _eq(HelperOfferRules_RandInit(5), 482075349, "graine 5 : etat initial")
    _eq(HelperOfferRules_RandInit(100), 478677340, "graine 100 : etat initial")
    _eq(HelperOfferRules_RandInit(123), 479300643, "graine 123 : etat initial")
    _eq(HelperOfferRules_RandInit(4242), 481999417, "graine 4242 : etat initial")
    _eq(HelperOfferRules_RandInit(1000000), 476570009, "graine 1000000 : etat initial")
    _eq(HelperOfferRules_RandInit(-100), HelperOfferRules_RandInit(100), "une graine negative vaut sa valeur absolue")

    ; --- Generateur : suite -----------------------------------------------------
    _eq(_Test_HelperOffer_Sequence(123, 8, 10), "4,5,7,5,5,6,2,1,5,1", "graine 123 : dix tirages sur 8")
    _eq(_Test_HelperOffer_Sequence(0, 1000, 6), "346,881,483,95,844,141", "graine 0 : six tirages sur 1000")
    _eq(_Test_HelperOffer_Sequence(123, 8, 10), _Test_HelperOffer_Sequence(123, 8, 10), "meme graine : meme suite")
    Local $iState = HelperOfferRules_RandInit(7)
    Local $iBefore = $iState
    _eq(HelperOfferRules_RandNext($iState, 0), 0, "un tirage sur zero valeur rend 0")
    _ok($iState <> $iBefore, "... et fait quand meme avancer le generateur")

    ; --- Graine d'un tirage ---------------------------------------------------
    Local $aShown[2] = [2, 6]
    _eq(HelperOfferRules_Seed(1000, 100, $aShown), 1108, "graine = base + budget + assistants proposes")
    Local $aWithHole[3] = [2, -1, 6]
    _eq(HelperOfferRules_Seed(1000, 100, $aWithHole), 1108, "un slot vide ne compte pas dans la graine")
    Local $aNoCurrent[0]
    _eq(HelperOfferRules_Seed(1000, 100, $aNoCurrent), 1100, "rien de propose : base + budget")
    _ok(HelperOfferRules_Seed(1000, 100, $aShown) <> HelperOfferRules_Seed(1000, 95, $aShown), _
            "le budget depense change la graine du tirage suivant")

    ; --- Retrait en gardant l'ordre -------------------------------------------
    Local $aList[4] = [3, 1, 4, 1]
    _ok(HelperOfferRules_RemoveValue($aList, 1), "retrait d'une valeur presente")
    _eq(_Test_HelperOffer_Join($aList), "3,4,1", "seule la premiere case egale part, l'ordre du reste est garde")
    _ok(Not HelperOfferRules_RemoveValue($aList, 9), "retrait d'une valeur absente : rien")
    _eq(_Test_HelperOffer_Join($aList), "3,4,1", "... et la liste est intacte")

    ; --- 3 assistants debloques, 2 proposes ------------------------------------
    ; L'ecarte parti, il reste exactement 2 tirables : le troisieme arrive a coup
    ; sur, avec celui des deux anciens qui n'a pas ete ecarte.
    Local $aPool[3] = [1, 4, 7]
    Local $aCurrent[2] = [1, 4]
    Local $aOffer = HelperOfferRules_Reroll($aPool, $aCurrent, 2, 100)
    _eq(_Test_HelperOffer_Join($aOffer), "4,7", "graine 100 : 1 est ecarte, 4 et 7 sont proposes")
    $aOffer = HelperOfferRules_Reroll($aPool, $aCurrent, 2, 95)
    _eq(_Test_HelperOffer_Join($aOffer), "4,7", "graine 95")
    Local $aCurrentB[2] = [4, 7]
    $aOffer = HelperOfferRules_Reroll($aPool, $aCurrentB, 2, 95)
    _eq(_Test_HelperOffer_Join($aOffer), "1,7", "graine 95, autre proposition de depart")
    _eq(_Test_HelperOffer_Join($aPool), "1,4,7", "le tirage ne modifie pas la liste des assistants debloques")
    _eq(_Test_HelperOffer_Join($aCurrent), "1,4", "ni la proposition precedente")

    ; --- 8 assistants debloques ---------------------------------------------------
    Local $aBig[8] = [0, 1, 2, 3, 4, 5, 6, 7]
    $aOffer = HelperOfferRules_Reroll($aBig, $aShown, 2, 0)
    _eq(_Test_HelperOffer_Join($aOffer), "6,4", "8 debloques, graine 0")
    $aOffer = HelperOfferRules_Reroll($aBig, $aShown, 2, 250)
    _eq(_Test_HelperOffer_Join($aOffer), "5,4", "8 debloques, graine 250")
    ; Meme entree : meme sortie, autant de fois qu'on recharge la partie.
    Local $aAgain = HelperOfferRules_Reroll($aBig, $aShown, 2, 250)
    _eq(_Test_HelperOffer_Join($aAgain), "5,4", "meme graine et memes proposes : meme tirage")

    ; Passif « Assistant bonus » : 3 proposes a l'arrivee, 2 apres le nouveau tirage.
    _eq($HELPER_OFFER_REROLL_COUNT, 2, "un nouveau tirage propose 2 assistants")
    Local $aThree[3] = [1, 4, 7]
    $aOffer = HelperOfferRules_Reroll($aBig, $aThree, $HELPER_OFFER_REROLL_COUNT, 250)
    _eq(_Test_HelperOffer_Join($aOffer), "4,3", "3 proposes a l'arrivee : le nouveau tirage en propose 2")

    ; --- Cas limites ---------------------------------------------------------
    Local $aPool3[3] = [0, 2, 5]
    Local $aCurrent3[3] = [0, 2, 5]
    $aOffer = HelperOfferRules_Reroll($aPool3, $aCurrent3, 2, 77)
    _eq(_Test_HelperOffer_Join($aOffer), "0,2", "tout est deja propose : l'ecarte ne revient pas")

    Local $aOnePool[1] = [3]
    Local $aOneCurrent[1] = [3]
    $aOffer = HelperOfferRules_Reroll($aOnePool, $aOneCurrent, 2, 9)
    _eq(UBound($aOffer), 0, "un seul assistant, ecarte : plus personne a proposer")

    Local $aEmptyPool[0]
    $aOffer = HelperOfferRules_Reroll($aEmptyPool, $aNoCurrent, 2, 9)
    _eq(UBound($aOffer), 0, "aucun assistant debloque : aucune proposition")

    $aOffer = HelperOfferRules_Reroll($aPool, $aNoCurrent, 2, 9)
    _eq(_Test_HelperOffer_Join($aOffer), "7,1", "rien de propose avant : personne n'est ecarte")

    ; --- Tirages successifs ------------------------------------------------------
    ; Chaque tirage coute 5 de budget : la graine change, la proposition aussi.
    Local $aCur = $aShown
    Local $iBudget = 100
    Local $sChain = ""
    For $iTry = 1 To 6
        Local $iSeed = HelperOfferRules_Seed(1000, $iBudget, $aCur)
        $aCur = HelperOfferRules_Reroll($aBig, $aCur, 2, $iSeed)
        $sChain &= ($iTry = 1 ? "" : " ") & _Test_HelperOffer_Join($aCur)
        $iBudget -= 5
    Next
    _eq($sChain, "0,6 7,4 7,5 0,6 7,4 7,5", "six tirages a la suite, budget de 100 a 75")

    ; --- Invariants sur 400 graines ---------------------------------------------
    Local $iBadSize = 0, $iDup = 0, $iOutside = 0, $iUnchanged = 0
    Local $mSeen[]
    For $iSeedTry = 0 To 399
        Local $aRoll = HelperOfferRules_Reroll($aBig, $aShown, 2, $iSeedTry)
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
    Next
    _eq($iBadSize, 0, "400 graines : toujours 2 assistants")
    _eq($iDup, 0, "400 graines : jamais deux fois le meme assistant")
    _eq($iOutside, 0, "400 graines : seulement des assistants debloques")
    _eq($iUnchanged, 0, "400 graines : la proposition change toujours")
    _eq(UBound(MapKeys($mSeen)), 8, "400 graines : chaque assistant debloque finit par sortir")
EndFunc
