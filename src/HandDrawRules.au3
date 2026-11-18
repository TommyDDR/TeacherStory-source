#include-once

; Regles pures du tirage de la main d'actions de James (issue #1218).
;
; POURQUOI UN MODULE A PART : le tirage ne lit aucun etat de jeu. Il prend des
; listes (ids, poids, recharges) et rend les actions tirees. Isole ici, sans
; dependance au jeu, il est couvert par tests\test_hand_draw_rules.au3 --
; SkillsLogic.au3, qui l'appelle, n'est pas incluable hors du jeu.
;
; LE TIRAGE DE L'ORIGINAL (Teacher, methode 4894)
;   - Chaque action de la main aleatoire a un poids. Il depend du nombre de skills
;     appris par James (les skills choisis au passage de niveau, rang 1 du champ
;     `wZP` des TAction) : plus James en connait, plus les actions de base
;     ressortent et moins chaque skill appris sort.
;   - Une action deja dans la main du tour precedent pese 1 de moins (minimum 1).
;   - Tirage au poids, sans remise, parmi les actions hors recharge.
;   - Plus aucune action hors recharge : on prend l'action en recharge la plus
;     proche d'etre prete (recharge croissante, ordre de la liste a egalite) et
;     sa recharge est remise a 0.
;   - « Plus de choix » ajoute 2 emplacements tires de la meme facon, parmi les
;     actions qui ne sont pas deja dans la main (l'appelant les retire du pool).

;--- Poids ---------------------------------------------------------------------

; Poids de depart des deux familles, avant les paliers.
Global Const $HDR_BASE_WEIGHT = 4
Global Const $HDR_LEARNED_WEIGHT = 4
; Ce que pese en moins une action deja tiree au tour precedent, et le plancher.
Global Const $HDR_PREVIOUS_HAND_MALUS = 1
Global Const $HDR_MIN_WEIGHT = 1

; Poids d'une action de base quand James connait $iLearnedCount skills appris :
; 4 jusqu'a 4 skills, puis +1 a 5, 7 et 9 skills.
Func HandDrawRules_BaseWeight($iLearnedCount)
    Local $iCount = Int($iLearnedCount)
    Local $iWeight = $HDR_BASE_WEIGHT
    If $iCount >= 5 Then $iWeight += 1
    If $iCount >= 7 Then $iWeight += 1
    If $iCount >= 9 Then $iWeight += 1
    Return $iWeight
EndFunc

; Poids d'un skill appris quand James en connait $iLearnedCount : 4 jusqu'a 1
; skill, puis -1 a 2 et a 4 skills.
Func HandDrawRules_LearnedWeight($iLearnedCount)
    Local $iCount = Int($iLearnedCount)
    Local $iWeight = $HDR_LEARNED_WEIGHT
    If $iCount >= 2 Then $iWeight -= 1
    If $iCount >= 4 Then $iWeight -= 1
    Return $iWeight
EndFunc

; Poids d'une action au tirage : sa famille ($bLearned), le nombre de skills
; appris de James, et sa presence dans la main du tour precedent.
Func HandDrawRules_Weight($bLearned, $iLearnedCount, $bInPreviousHand)
    Local $iWeight
    If $bLearned Then
        $iWeight = HandDrawRules_LearnedWeight($iLearnedCount)
    Else
        $iWeight = HandDrawRules_BaseWeight($iLearnedCount)
    EndIf
    If $bInPreviousHand Then
        $iWeight -= $HDR_PREVIOUS_HAND_MALUS
        If $iWeight < $HDR_MIN_WEIGHT Then $iWeight = $HDR_MIN_WEIGHT
    EndIf
    Return $iWeight
EndFunc

;--- Tirage au poids -----------------------------------------------------------

; Somme des poids strictement positifs : le nombre de jets possibles.
Func HandDrawRules_TotalWeight(ByRef $aWeights)
    Local $iTotal = 0
    For $i = 0 To UBound($aWeights) - 1
        If $aWeights[$i] > 0 Then $iTotal += Int($aWeights[$i])
    Next
    Return $iTotal
EndFunc

; Index designe par le jet $iRoll (0 a TotalWeight - 1), les jets etant
; distribues dans l'ordre de la liste (xU~, methode 4749). Une entree de poids nul
; ou negatif ne sort jamais. -1 si rien ne peut sortir ou si le jet est hors
; bornes.
Func HandDrawRules_PickWeighted(ByRef $aWeights, $iRoll)
    If $iRoll < 0 Then Return -1
    For $i = 0 To UBound($aWeights) - 1
        If $aWeights[$i] <= 0 Then ContinueLoop
        If $iRoll < $aWeights[$i] Then Return $i
        $iRoll -= Int($aWeights[$i])
    Next
    Return -1
EndFunc

;--- Tirage de la main ---------------------------------------------------------

; Tire $iSlots actions parmi $aIds (poids $aWeights, recharges $aCooldowns, trois
; listes alignees). $aPicked recoit les ids tires dans l'ordre du tirage (moins de
; $iSlots si le pool s'epuise), $aResetIds ceux pris en repli, dont la recharge
; doit repasser a 0. Rend le nombre d'actions tirees.
Func HandDrawRules_DrawSlots(ByRef $aIds, ByRef $aWeights, ByRef $aCooldowns, $iSlots, ByRef $aPicked, ByRef $aResetIds)
    Local $aNoRolls[0]
    Return __HandDrawRules_Draw($aIds, $aWeights, $aCooldowns, $iSlots, $aPicked, $aResetIds, $aNoRolls, False)
EndFunc

; Meme tirage, jets imposes : le N-ieme tirage au poids utilise $aRolls[N]
; (ramene dans les bornes du total restant). Sert aux tests.
Func HandDrawRules_DrawSlotsWithRolls(ByRef $aIds, ByRef $aWeights, ByRef $aCooldowns, $iSlots, ByRef $aPicked, ByRef $aResetIds, ByRef $aRolls)
    Return __HandDrawRules_Draw($aIds, $aWeights, $aCooldowns, $iSlots, $aPicked, $aResetIds, $aRolls, True)
EndFunc

Func __HandDrawRules_Draw(ByRef $aIds, ByRef $aWeights, ByRef $aCooldowns, $iSlots, ByRef $aPicked, ByRef $aResetIds, ByRef $aRolls, $bUseRolls)
    ReDim $aPicked[0]
    ReDim $aResetIds[0]

    ; Deux pools, comme l'original : hors recharge (tire au poids) et en recharge
    ; (repli, trie par recharge croissante, ordre de la liste a egalite).
    Local $aReadyIds[0], $aReadyWeights[0]
    Local $aCoolIds[0], $aCoolValues[0]
    For $i = 0 To UBound($aIds) - 1
        Local $iCooldown = Int($aCooldowns[$i])
        If $iCooldown > 0 Then
            Local $iAt = UBound($aCoolIds)
            ReDim $aCoolIds[$iAt + 1]
            ReDim $aCoolValues[$iAt + 1]
            ; Insertion stable : apres toutes les recharges inferieures ou egales.
            While $iAt > 0 And $aCoolValues[$iAt - 1] > $iCooldown
                $aCoolIds[$iAt] = $aCoolIds[$iAt - 1]
                $aCoolValues[$iAt] = $aCoolValues[$iAt - 1]
                $iAt -= 1
            WEnd
            $aCoolIds[$iAt] = $aIds[$i]
            $aCoolValues[$iAt] = $iCooldown
        Else
            Local $iReady = UBound($aReadyIds)
            ReDim $aReadyIds[$iReady + 1]
            ReDim $aReadyWeights[$iReady + 1]
            $aReadyIds[$iReady] = $aIds[$i]
            $aReadyWeights[$iReady] = Int($aWeights[$i])
            If $aReadyWeights[$iReady] < $HDR_MIN_WEIGHT Then $aReadyWeights[$iReady] = $HDR_MIN_WEIGHT
        EndIf
    Next

    Local $iRollIndex = 0
    For $iSlot = 0 To Int($iSlots) - 1
        Local $iCount = UBound($aPicked)
        If UBound($aReadyIds) > 0 Then
            Local $iTotal = HandDrawRules_TotalWeight($aReadyWeights)
            Local $iRoll
            If $bUseRolls Then
                $iRoll = 0
                If $iRollIndex < UBound($aRolls) Then $iRoll = Int($aRolls[$iRollIndex])
                $iRollIndex += 1
            Else
                $iRoll = Random(0, $iTotal - 1, 1)
            EndIf
            If $iRoll < 0 Then $iRoll = 0
            If $iRoll > $iTotal - 1 Then $iRoll = $iTotal - 1
            Local $iPick = HandDrawRules_PickWeighted($aReadyWeights, $iRoll)
            ReDim $aPicked[$iCount + 1]
            $aPicked[$iCount] = $aReadyIds[$iPick]
            __HandDrawRules_RemoveAt($aReadyIds, $iPick)
            __HandDrawRules_RemoveAt($aReadyWeights, $iPick)
        ElseIf UBound($aCoolIds) > 0 Then
            ReDim $aPicked[$iCount + 1]
            $aPicked[$iCount] = $aCoolIds[0]
            Local $iReset = UBound($aResetIds)
            ReDim $aResetIds[$iReset + 1]
            $aResetIds[$iReset] = $aCoolIds[0]
            __HandDrawRules_RemoveAt($aCoolIds, 0)
            __HandDrawRules_RemoveAt($aCoolValues, 0)
        Else
            ExitLoop
        EndIf
    Next

    Return UBound($aPicked)
EndFunc

Func __HandDrawRules_RemoveAt(ByRef $aList, $iIndex)
    Local $iCount = UBound($aList)
    If $iIndex < 0 Or $iIndex >= $iCount Then Return
    For $i = $iIndex To $iCount - 2
        $aList[$i] = $aList[$i + 1]
    Next
    If $iCount = 1 Then
        ReDim $aList[0]
    Else
        ReDim $aList[$iCount - 1]
    EndIf
EndFunc
