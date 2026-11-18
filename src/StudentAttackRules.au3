#include-once

; Regles pures des attaques d'eleves (issue #1214) : recharge, {life} rendus a un
; eleve, objet de « Passe un truc », tirages « k parmi n ».
;
; POURQUOI UN MODULE A PART : ces choix ne lisent aucun etat de jeu. Ils prennent
; des nombres et rendent un nombre. Isoles ici, ils sont couverts par
; tests\test_student_attack_rules.au3 -- StudentAttacksLogic.au3, qui les
; appelle, n'est pas incluable hors du jeu.
;
; Sources : St.txt methodes 4810 (vie rendue), 4849 (combien), 4852 (recharge),
; 4855 (objet) ; Solver.txt methode 4779 (tirages).

;--- Recharge -------------------------------------------------------------------

; Attaque sans recharge : elle n'a pas de champ `CN` dans les donnees de
; l'original. Une recharge de 0 (Ennui) n'est PAS une absence de recharge.
Global Const $SAR_NO_COOLDOWN = -1

; L'attaque est-elle tirable avec ce compteur ? Une attaque a recharge, meme 0,
; ne l'est que si le compteur de l'eleve vaut 0 (St 4852, l. 534).
Func StudentAttackRules_IsCooldownReady($iAttackCooldown, $iStudentCounter)
    If Int($iAttackCooldown) = $SAR_NO_COOLDOWN Then Return True
    Return (Int($iStudentCounter) = 0)
EndFunc

; Compteur de l'eleve apres avoir choisi l'attaque : il prend la recharge de
; l'attaque, s'il y en a une (St 4852, l. 781). Il ne redescend jamais : seule
; une attaque a recharge 0 (Ennui) le remet a 0.
Func StudentAttackRules_NextCooldown($iAttackCooldown, $iStudentCounter)
    If Int($iAttackCooldown) = $SAR_NO_COOLDOWN Then Return Int($iStudentCounter)
    Return Int($iAttackCooldown)
EndFunc

;--- {life} rendus a un eleve ---------------------------------------------------

; Etats qui changent ce qu'un eleve recoit (St 4810) : Débile retire 1 point au
; coup (un gain devient nul), Largué l'inverse.
Global Const $SAR_ETAT_DUMB = 3
Global Const $SAR_ETAT_DROPPED = 18

; Ce que l'attaque fait a l'eleve vise, en points de coup : negatif, il regagne
; des {life}. Par niveau de l'attaque (St 4849) : niveau 0 ou 1, 1 point ; 2 ou 3,
; 2 points ; 4, 3 points.
Func StudentAttackRules_LifeGivenByLevel($iLevel)
    Switch Int($iLevel)
        Case 0, 1
            Return -1
        Case 2, 3
            Return -2
        Case 4
            Return -3
    EndSwitch
    Return 0
EndFunc

; Le coup tel que l'eleve le recoit : ses etats, dans l'ordre ou il les porte
; ($aEtats, ids d'etats). Débile : max(0, coup - 1). Largué : coup x -1.
Func StudentAttackRules_ApplyReceiverStates($iAmount, ByRef $aEtats)
    For $i = 0 To UBound($aEtats) - 1
        Switch Int($aEtats[$i])
            Case $SAR_ETAT_DUMB
                $iAmount = $iAmount - 1
                If $iAmount < 0 Then $iAmount = 0
            Case $SAR_ETAT_DROPPED
                $iAmount = -$iAmount
        EndSwitch
    Next
    Return $iAmount
EndFunc

;--- Objet de « Passe un truc » ---------------------------------------------------

; Rarete au-dela de laquelle un objet n'est jamais passe.
Global Const $SAR_OBJECT_MAX_RARITY = 3
; Poids d'un objet selon sa rarete (Data, table d'index 0 a 5 : 50, 40, 30, 20,
; 10, 4 -- les deux derniers ne servent pas ici).
Global $g_aSarObjectRarityWeights[4] = [50, 40, 30, 20]
; Un objet de l'evenement en cours pese trois fois plus.
Global Const $SAR_OBJECT_EVENT_FACTOR = 3

; Poids de l'objet dans le tirage (St 4855). 0 : il ne peut pas sortir -- rarete
; trop haute, ou objet d'un autre evenement que celui en cours.
Func StudentAttackRules_ObjectWeight($iRarity, $sItemEvent, $sCurrentEvent)
    $iRarity = Int($iRarity)
    If $iRarity < 0 Or $iRarity > $SAR_OBJECT_MAX_RARITY Then Return 0
    Local $iWeight = $g_aSarObjectRarityWeights[$iRarity]
    If String($sItemEvent) = "" Then Return $iWeight
    If String($sItemEvent) <> String($sCurrentEvent) Then Return 0
    Return $iWeight * $SAR_OBJECT_EVENT_FACTOR
EndFunc

; Points de chute de l'objet autour de la case de sa cible, dans l'ordre ou on
; les essaie (Manager.hx, L_LaunchItem) : le premier libre l'emporte, la case de
; la cible en dernier recours.
Global Const $SAR_DROP_SPOT_COUNT = 6
Global $g_aSarDropSpots[$SAR_DROP_SPOT_COUNT][2] = [[-1, 1], [1, 1], [0, -1], [-1, -1], [1, -1], [0, 0]]

;--- Tirages ----------------------------------------------------------------------

; Retire des elements tires au hasard jusqu'a n'en garder que $iCount (Aura de
; débilité, Gaz hilarant : « while (l.length > n) l.remove(l[random]) »).
Func StudentAttackRules_TrimToCount(ByRef $aList, $iCount)
    While UBound($aList) > $iCount And UBound($aList) > 0
        Local $iDrop = Random(0, UBound($aList) - 1, 1)
        For $i = $iDrop To UBound($aList) - 2
            $aList[$i] = $aList[$i + 1]
        Next
        ReDim $aList[UBound($aList) - 1]
    WEnd
EndFunc
