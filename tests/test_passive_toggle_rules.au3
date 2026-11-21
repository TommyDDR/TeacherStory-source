#include-once
#include "..\src\PassiveToggleRules.au3"
#include "_assert.au3"

; Tests de l'activation / desactivation des passifs depuis « Chez soi » (issue #1392).
;
; Contrat teste :
;   1. DESACTIVER un niveau desactive aussi les niveaux superieurs de la chaine.
;   2. ACTIVER un niveau active aussi les niveaux inferieurs de la chaine.
;   3. L'ordre de la chaine passee n'importe pas (seuls les ids comptent).
;   4. LE SELF-CONTROL MAX suit la variation ; une baisse ramene le courant au
;      nouveau max, une hausse ne touche pas au courant.

Func Test_PassiveToggleRules()
    _Test_Section("PassiveToggleRules")

    ; Chaine « Self-control ameliore » niv 1..5 = ids 3..7.
    Local $aChain[5] = [3, 4, 5, 6, 7]

    ; --- Desactivation ----------------------------------------------------------
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aChain, 5, True)), "5,6,7", "desactiver niv 3 : niv 3 a 5")
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aChain, 3, True)), "3,4,5,6,7", "desactiver niv 1 : toute la chaine")
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aChain, 7, True)), "7", "desactiver le dernier niveau : lui seul")

    ; --- Activation -------------------------------------------------------------
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aChain, 5, False)), "3,4,5", "activer niv 3 : niv 1 a 3")
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aChain, 3, False)), "3", "activer niv 1 : lui seul")
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aChain, 7, False)), "3,4,5,6,7", "activer le dernier : toute la chaine")

    ; --- Ordre et passif seul ---------------------------------------------------
    Local $aShuffled[3] = [29, 27, 28]
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aShuffled, 28, True)), "29,28", "chaine non triee : ids >= clique")
    Local $aSingle[1] = [12]
    _eq(_Test_PassiveToggleJoin(PassiveToggleRules_GetTargets($aSingle, 12, True)), "12", "passif seul : lui-meme")

    ; --- Self-control max -------------------------------------------------------
    Local $iHp = 20, $iHpMax = 22
    PassiveToggleRules_ApplySelfControlMaxDelta($iHp, $iHpMax, -6)
    _eq($iHpMax, 16, "baisse : max -6")
    _eq($iHp, 16, "baisse : courant ramene au max")

    $iHp = 10
    $iHpMax = 16
    PassiveToggleRules_ApplySelfControlMaxDelta($iHp, $iHpMax, -3)
    _eq($iHp, 10, "baisse sous le courant non depassee : courant inchange")
    PassiveToggleRules_ApplySelfControlMaxDelta($iHp, $iHpMax, 9)
    _eq($iHpMax, 22, "hausse : max +9")
    _eq($iHp, 10, "hausse : courant inchange")
EndFunc

Func _Test_PassiveToggleJoin($aIds)
    Local $s = ""
    For $i = 0 To UBound($aIds) - 1
        $s &= ($i > 0 ? "," : "") & $aIds[$i]
    Next
    Return $s
EndFunc
