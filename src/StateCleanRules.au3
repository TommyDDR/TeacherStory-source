#include-once

; Regle pure de « perd un etat negatif » (St, methodes 4861 et 4863 ; issue
; #1212), sans etat global : testable seule (tests\test_state_clean_rules.au3).
; State_RemoveRecentNegativeStates (StateEngine.au3) l'applique a l'eleve.
;
; L'eleve perd l'etat NEGATIF le plus recent : on remonte ses etats depuis le
; dernier recu, et on prend le premier dont le type vaut 0. Un etat critique
; (type -1) ou positif (type 1) n'est jamais retire ; il ne bloque pas non plus
; la recherche.

; Indice, dans $aTypes (types des etats de l'eleve dans l'ordre ou il les a
; recus), de l'etat negatif le plus recent. -1 s'il n'en porte aucun.
Func StateCleanRules_PickRecentNegative(ByRef $aTypes)
    For $i = UBound($aTypes) - 1 To 0 Step -1
        If Int($aTypes[$i]) = 0 Then Return $i
    Next
    Return -1
EndFunc
