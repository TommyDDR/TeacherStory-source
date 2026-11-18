#include-once

; Regles pures de l'eleve remis en jeu (issue #1217, Solver methode 4788), sans
; etat global : testables seules (tests\test_state_links.au3). ClassRevive.au3
; les applique a la classe.
;
; Quand plus aucun eleve n'est actif (main levee admise) alors qu'il en reste de
; non battus (un exclu compte pour battu), l'original en remet UN en jeu, tire au
; hasard parmi les non battus. Dans l'ordre, jusqu'a ce qu'il soit actif :
;   - hors de la classe (retard, toilettes) : il rentre ;
;   - au coin : il revient a sa place ;
;   - il perd, dans cet ordre, Endormi, Tetanise, KO, Invisible et Travail
;     personnel.

; Ordre de retrait des etats qui rendent inactif (Data, liste \x08\x14Jt).
Global Const $CLASS_REVIVE_INACTIVE_ETATS[5] = [0, 5, 6, 9, 25]

; Eleves a tirer : ni battus ni actifs. Tableau vide si un eleve au moins est
; actif, ou si tous sont battus : il n'y a alors rien a faire.
Func ClassReviveRules_Candidates(ByRef $aActive, ByRef $aBeaten)
    Local $aOut[0]
    For $i = 0 To UBound($aActive) - 1
        If $aBeaten[$i] Then ContinueLoop
        If $aActive[$i] Then
            Local $aNone[0]
            Return $aNone
        EndIf
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $i
    Next
    Return $aOut
EndFunc
