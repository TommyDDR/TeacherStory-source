#include-once
#include "StudentTurnRules.au3"

; Regles pures des reponses a une question d'eleve (issue #1215) : quelles
; lignes la popup propose, a quel cout, avec quel effet.
;
; POURQUOI UN MODULE A PART : ces choix ne lisent aucun etat de jeu. Ils prennent
; des nombres (cout tire, Orateur, eleve agressif) et rendent des lignes. Isoles
; ici, ils sont couverts par tests\test_question_answer_rules.au3 -- RaiseHand.au3,
; qui les appelle, n'est pas incluable hors du jeu.
;
; L'ORIGINAL (St, methode 4814, cas 64 ; Teacher, methode 4904, « Donner la
; parole ») :
;   - un cout plein c est tire de 2 a 5, et les degats pleins d en dependent ;
;   - reponse complete : cout c, degats d ;
;   - reponse courte : cout c / 2, degats d / 2, arrondis ; absente quand son
;     cout egale celui de la complete ;
;   - Orateur : -1 sur les deux couts, jamais sous 1 ;
;   - un tirage sur 10 : 6 fois rien, 2 fois UNE reponse payante echange ses
;     degats contre un etat, 1 fois les DEUX, 1 fois l'une d'elles echange ses
;     degats contre « retire un etat negatif » ;
;   - 1 fois sur 4, une reponse gratuite rend 2 a 4 points a James ;
;   - « ne pas repondre » (0 degat, gratuit) toujours en tete.
; Ordre de la popup : ne pas repondre, gratuite, courte, complete.

;--- Lignes ---------------------------------------------------------------------

; Effet d'une ligne (meme ordre que l'enum de l'original).
Global Enum _
        $QAR_EFFECT_HIT = 0, _  ; degats a l'eleve (0 = ne pas repondre)
        $QAR_EFFECT_STATE, _    ; pose un etat a l'eleve
        $QAR_EFFECT_CLEAN, _    ; retire un etat negatif a l'eleve
        $QAR_EFFECT_HEAL        ; rend du self-control a James

; Colonnes d'une ligne.
Global Enum _
        $QAR_COL_COST = 0, _
        $QAR_COL_EFFECT, _
        $QAR_COL_VALUE, _       ; degats / id d'etat / soin selon l'effet
        $QAR_COLS

;--- Cout et degats -------------------------------------------------------------

Global Const $QAR_COST_MIN = 2
Global Const $QAR_COST_MAX = 5
; Reduction d'Orateur sur les deux couts (TComp « Orateur » : -1, sans niveau).
Global Const $QAR_ORATOR_REDUCTION = 1
; Reponse gratuite : 1 fois sur 4, 2 a 4 points rendus.
Global Const $QAR_FREE_SIDES = 4
Global Const $QAR_FREE_HEAL_MIN = 2
Global Const $QAR_FREE_HEAL_MAX = 4

; Math.round de Haxe : la moitie monte (0,5 -> 1, -0,5 -> 0).
Func QuestionAnswerRules_Round($fValue)
    Return Int(Floor($fValue + 0.5))
EndFunc

Func QuestionAnswerRules_DrawCost()
    Return Random($QAR_COST_MIN, $QAR_COST_MAX, 1)
EndFunc

; Bornes des degats pleins pour un cout plein (Teacher, methode 4904) :
; 2 -> 2 ou 3, 3 -> 2 a 4, 4 -> 3 a 5, 5 et plus -> 3 a 6.
Func QuestionAnswerRules_DamageMin($iCost)
    Switch Int($iCost)
        Case 0
            Return 0
        Case 1
            Return 1
        Case 2, 3
            Return 2
    EndSwitch
    Return 3
EndFunc

Func QuestionAnswerRules_DamageMax($iCost)
    Switch Int($iCost)
        Case 0
            Return 0
        Case 1
            Return 1
        Case 2
            Return 3
        Case 3
            Return 4
        Case 4
            Return 5
    EndSwitch
    Return 6
EndFunc

Func QuestionAnswerRules_DrawDamage($iCost)
    Return Random(QuestionAnswerRules_DamageMin($iCost), QuestionAnswerRules_DamageMax($iCost), 1)
EndFunc

Func QuestionAnswerRules_OratorReduction($bOrator)
    Return $bOrator ? $QAR_ORATOR_REDUCTION : 0
EndFunc

; Cout de la reponse complete : max(1, c - Orateur).
Func QuestionAnswerRules_FullCost($iCost, $bOrator)
    Local $iValue = Int($iCost) - QuestionAnswerRules_OratorReduction($bOrator)
    If $iValue < 1 Then $iValue = 1
    Return $iValue
EndFunc

; Cout de la reponse courte : max(1, arrondi(c / 2 - Orateur)).
Func QuestionAnswerRules_ShortCost($iCost, $bOrator)
    Local $iValue = QuestionAnswerRules_Round((Int($iCost) / 2) - QuestionAnswerRules_OratorReduction($bOrator))
    If $iValue < 1 Then $iValue = 1
    Return $iValue
EndFunc

Func QuestionAnswerRules_ShortDamage($iDamage)
    Return QuestionAnswerRules_Round(Int($iDamage) / 2)
EndFunc

;--- Echanges contre un etat ----------------------------------------------------

; Tirage sur 10 : nombre de reponses payantes qui echangent leurs degats contre
; un etat (1 ou 2), ou $QAR_SWAP_CLEAN pour « retire un etat negatif ».
Global Const $QAR_SWAP_CLEAN = 3
Global Const $QAR_SWAP_TABLE[10] = [0, 0, 0, 0, 0, 0, 1, 1, 2, $QAR_SWAP_CLEAN]

Func QuestionAnswerRules_SwapOutcome($iRoll)
    If $iRoll < 0 Or $iRoll >= UBound($QAR_SWAP_TABLE) Then Return 0
    Return $QAR_SWAP_TABLE[$iRoll]
EndFunc

; Etats proposes (ids de la table etats) et leurs poids.
Global Const $QAR_ETAT_INOFFENSIF = 17
Global Const $QAR_ETAT_ILLUMINATION = 20
Global Const $QAR_ETAT_ATTENTIF = 22
Global Const $QAR_ETAT_TRES_ATTENTIF = 23
Global Const $QAR_ETAT_MAL_AU_CRANE = 35
Global Const $QAR_ETAT_RAMOLLO = 36

; Remplit le pot d'etats : Illumination 8, Attentif 15, Ramollo 8, Tres attentif
; 1 ; plus Inoffensif 3 et Mal au crane 3 si l'eleve est hostile ou Enerve.
Func QuestionAnswerRules_StatePool($bAggressive, ByRef $aIds, ByRef $aWeights)
    Local $iCount = $bAggressive ? 6 : 4
    Local $aI[$iCount], $aW[$iCount]
    $aI[0] = $QAR_ETAT_ILLUMINATION
    $aW[0] = 8
    $aI[1] = $QAR_ETAT_ATTENTIF
    $aW[1] = 15
    $aI[2] = $QAR_ETAT_RAMOLLO
    $aW[2] = 8
    $aI[3] = $QAR_ETAT_TRES_ATTENTIF
    $aW[3] = 1
    If $bAggressive Then
        $aI[4] = $QAR_ETAT_INOFFENSIF
        $aW[4] = 3
        $aI[5] = $QAR_ETAT_MAL_AU_CRANE
        $aW[5] = 3
    EndIf
    $aIds = $aI
    $aWeights = $aW
    Return $iCount
EndFunc

;--- Construction ---------------------------------------------------------------

; Ajoute une ligne en TETE de $aRows (unshift de l'original).
Func QuestionAnswerRules_Unshift(ByRef $aRows, $iCost, $iEffect, $iValue)
    Local $iCount = UBound($aRows)
    Local $aNew[$iCount + 1][$QAR_COLS]
    $aNew[0][$QAR_COL_COST] = Int($iCost)
    $aNew[0][$QAR_COL_EFFECT] = Int($iEffect)
    $aNew[0][$QAR_COL_VALUE] = Int($iValue)
    For $i = 0 To $iCount - 1
        For $c = 0 To $QAR_COLS - 1
            $aNew[$i + 1][$c] = $aRows[$i][$c]
        Next
    Next
    $aRows = $aNew
EndFunc

; Construit les lignes pour un cout plein $iCost et des degats pleins $iDamage.
; $iSwapRoll : jet sur 10 des echanges (-1 = tire ici). $iFreeRoll : jet sur 4 de
; la reponse gratuite, 0 = presente (-1 = tire ici). Renvoie le nombre de lignes.
Func QuestionAnswerRules_Build(ByRef $aRows, $iCost, $iDamage, $bOrator, $bAggressive, $iSwapRoll = -1, $iFreeRoll = -1)
    Local $aOut[1][$QAR_COLS]
    $aOut[0][$QAR_COL_COST] = QuestionAnswerRules_FullCost($iCost, $bOrator)
    $aOut[0][$QAR_COL_EFFECT] = $QAR_EFFECT_HIT
    $aOut[0][$QAR_COL_VALUE] = Int($iDamage)

    Local $iShortCost = QuestionAnswerRules_ShortCost($iCost, $bOrator)
    If $iShortCost <> $aOut[0][$QAR_COL_COST] Then
        QuestionAnswerRules_Unshift($aOut, $iShortCost, $QAR_EFFECT_HIT, QuestionAnswerRules_ShortDamage($iDamage))
    EndIf

    If $iSwapRoll < 0 Then $iSwapRoll = Random(0, UBound($QAR_SWAP_TABLE) - 1, 1)
    Local $iSwap = QuestionAnswerRules_SwapOutcome($iSwapRoll)
    Local $iPaid = UBound($aOut)
    If $iSwap = $QAR_SWAP_CLEAN Then
        Local $iRow = Random(0, $iPaid - 1, 1)
        $aOut[$iRow][$QAR_COL_EFFECT] = $QAR_EFFECT_CLEAN
        $aOut[$iRow][$QAR_COL_VALUE] = 0
    ElseIf $iSwap > 0 Then
        ; Chaque etat et chaque reponse ne sortent qu'une fois.
        Local $aIds[0], $aWeights[0]
        QuestionAnswerRules_StatePool($bAggressive, $aIds, $aWeights)
        Local $aFree[$iPaid]
        For $i = 0 To $iPaid - 1
            $aFree[$i] = $i
        Next
        Local $iFreeCount = $iPaid
        For $n = 1 To $iSwap
            If $iFreeCount = 0 Then ExitLoop
            Local $iPick = StudentTurnRules_DrawWeighted($aWeights)
            If $iPick < 0 Then ExitLoop
            Local $iEtat = $aIds[$iPick]
            $aWeights[$iPick] = 0
            Local $iSlot = Random(0, $iFreeCount - 1, 1)
            Local $iTarget = $aFree[$iSlot]
            $aFree[$iSlot] = $aFree[$iFreeCount - 1]
            $iFreeCount -= 1
            $aOut[$iTarget][$QAR_COL_EFFECT] = $QAR_EFFECT_STATE
            $aOut[$iTarget][$QAR_COL_VALUE] = $iEtat
        Next
    EndIf

    If $iFreeRoll < 0 Then $iFreeRoll = Random(0, $QAR_FREE_SIDES - 1, 1)
    If $iFreeRoll = 0 Then
        QuestionAnswerRules_Unshift($aOut, 0, $QAR_EFFECT_HEAL, Random($QAR_FREE_HEAL_MIN, $QAR_FREE_HEAL_MAX, 1))
    EndIf

    ; Ne pas repondre : gratuit, sans degat, sans penalite.
    QuestionAnswerRules_Unshift($aOut, 0, $QAR_EFFECT_HIT, 0)

    $aRows = $aOut
    Return UBound($aOut)
EndFunc

;--- Demandes simples -----------------------------------------------------------

; Soin rendu par la demande « soin » (Solver, methode 4783) : 3 ou 4 a 40 %
; chacun, 5 ou 6 a 10 %.
Global Const $QAR_HEAL_REQUEST_TABLE[10] = [3, 3, 3, 3, 4, 4, 4, 4, 5, 6]

Func QuestionAnswerRules_HealRequestAmount($iRoll)
    If $iRoll < 0 Or $iRoll >= UBound($QAR_HEAL_REQUEST_TABLE) Then Return $QAR_HEAL_REQUEST_TABLE[0]
    Return $QAR_HEAL_REQUEST_TABLE[$iRoll]
EndFunc

Func QuestionAnswerRules_DrawHealRequest()
    Return QuestionAnswerRules_HealRequestAmount(Random(0, UBound($QAR_HEAL_REQUEST_TABLE) - 1, 1))
EndFunc
