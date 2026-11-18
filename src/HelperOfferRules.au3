#include-once

; Nouveau tirage des assistants proposes (issue #1198).
;
; POURQUOI UN MODULE A PART : la regle ne lit aucun etat de jeu. Elle prend les
; assistants disponibles et ceux deja proposes, et rend la nouvelle proposition.
; Isolee ici, elle est couverte par tests\test_helper_offer_rules.au3 -- alors
; que StaffRoomLogic.au3, qui l'appelle, n'est pas incluable hors du jeu.
;
; La regle : « Changer les assistants » se paie, il doit donc changer quelque
; chose. Un des assistants deja proposes, tire au hasard, est ecarte du tirage ;
; les autres peuvent revenir. On tire ensuite, sans remise, autant d'assistants
; que demande parmi ceux qui restent -- moins s'il n'en reste pas assez.
;
; Un nouveau tirage propose toujours $HELPER_OFFER_REROLL_COUNT assistants, meme
; quand l'arrivee en inter-cours en proposait davantage (passif « Assistant
; bonus ») : la proposition retombe alors a deux.

Global Const $HELPER_OFFER_REROLL_COUNT = 2

; Indice (dans $aCurrent) de l'assistant ecarte du prochain tirage, ou -1 si
; rien n'est propose.
Func HelperOfferRules_PickDropIndex(ByRef $aCurrent)
    Local $iCount = UBound($aCurrent)
    If $iCount <= 0 Then Return -1
    If $iCount = 1 Then Return 0
    Return Random(0, $iCount - 1, 1)
EndFunc

; Assistants encore tirables : $aPool prive de l'assistant $aCurrent[$iDropIndex].
; Un indice hors bornes n'ecarte personne.
Func HelperOfferRules_Candidates(ByRef $aPool, ByRef $aCurrent, $iDropIndex)
    Local $iDropped = -1
    If $iDropIndex >= 0 And $iDropIndex < UBound($aCurrent) Then
        $iDropped = Int($aCurrent[$iDropIndex])
    EndIf

    Local $aOut[UBound($aPool)]
    Local $iWrite = 0
    For $i = 0 To UBound($aPool) - 1
        If Int($aPool[$i]) = $iDropped Then ContinueLoop
        $aOut[$iWrite] = Int($aPool[$i])
        $iWrite += 1
    Next
    ReDim $aOut[$iWrite]
    Return $aOut
EndFunc

; Nombre d'assistants proposes apres le tirage : le nombre demande, borne par ce
; qu'il reste a tirer.
Func HelperOfferRules_OfferCount($iCandidateCount, $iWanted)
    Local $iCount = Int($iWanted)
    If $iCount > Int($iCandidateCount) Then $iCount = Int($iCandidateCount)
    If $iCount < 0 Then $iCount = 0
    Return $iCount
EndFunc

; Nouvelle proposition : $iWanted assistants distincts de $aPool, un des
; assistants de $aCurrent etant ecarte au hasard.
Func HelperOfferRules_Reroll(ByRef $aPool, ByRef $aCurrent, $iWanted)
    Return HelperOfferRules_RerollWithout($aPool, $aCurrent, $iWanted, HelperOfferRules_PickDropIndex($aCurrent))
EndFunc

; Le meme tirage, l'assistant ecarte etant impose : $aCurrent[$iDropIndex].
Func HelperOfferRules_RerollWithout(ByRef $aPool, ByRef $aCurrent, $iWanted, $iDropIndex)
    Local $aCandidates = HelperOfferRules_Candidates($aPool, $aCurrent, $iDropIndex)
    Local $iTotal = UBound($aCandidates)
    Local $iCount = HelperOfferRules_OfferCount($iTotal, $iWanted)

    ; Tirage sans remise : melange partiel des $iCount premieres cases.
    Local $aOut[$iCount]
    For $i = 0 To $iCount - 1
        Local $iPick = $i
        If $i < $iTotal - 1 Then $iPick = Random($i, $iTotal - 1, 1)
        Local $iTmp = $aCandidates[$i]
        $aCandidates[$i] = $aCandidates[$iPick]
        $aCandidates[$iPick] = $iTmp
        $aOut[$i] = $aCandidates[$i]
    Next
    Return $aOut
EndFunc
