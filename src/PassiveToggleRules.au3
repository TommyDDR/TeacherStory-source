#include-once

; Bascule des compétences passives depuis « Chez soi » (issue #1392). Règles
; pures, sans DB ni état global : testées par tests/test_passive_toggle_rules.au3.
;
; Une chaîne = les passifs d'un même logic_key, ordonnés par id (niv 1, niv 2...).
; Désactiver un niveau désactive aussi les niveaux supérieurs ; activer un niveau
; active aussi les niveaux inférieurs. Un passif seul de son logic_key forme une
; chaîne d'un élément.

; Ids de la chaîne $aChainIds (ordre quelconque) dont l'état change quand le
; joueur clique $iClickedId pour le désactiver ($bDisable) ou l'activer.
Func PassiveToggleRules_GetTargets($aChainIds, $iClickedId, $bDisable)
    Local $aOut[0]
    Local $iClicked = Int($iClickedId)
    For $i = 0 To UBound($aChainIds) - 1
        Local $iId = Int($aChainIds[$i])
        Local $bHit = False
        If $bDisable Then
            $bHit = ($iId >= $iClicked)
        Else
            $bHit = ($iId <= $iClicked)
        EndIf
        If $bHit Then
            ReDim $aOut[UBound($aOut) + 1]
            $aOut[UBound($aOut) - 1] = $iId
        EndIf
    Next
    Return $aOut
EndFunc

; Report d'une variation du self-control max due à la bascule (passifs
; self_control_max_add). Une baisse ramène le self-control courant au nouveau max
; s'il le dépasse ; une hausse ne touche pas au courant, comme au choix du passif
; (SkillChoice_ApplyImmediatePassiveEffect).
Func PassiveToggleRules_ApplySelfControlMaxDelta(ByRef $iHp, ByRef $iHpMax, $iDelta)
    $iHpMax = Int($iHpMax) + Int($iDelta)
    If $iHpMax < 0 Then
        $iHpMax = 0
    EndIf
    If Int($iHp) > $iHpMax Then
        $iHp = $iHpMax
    EndIf
EndFunc
