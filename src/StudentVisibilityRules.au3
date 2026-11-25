#include-once

; Visibilite d'un eleve dans la classe (issue #1483) : le fl_visible de l'original
; (iso/Student.hx, Iso.hx).
;
; Un eleve est visible partout ou il va -- a sa table, en marche, debout, en route
; vers la porte -- et son interface avec lui : points de betise et d'ennui, fleches
; d'etat, aureole, effets d'etat. Arrive devant la porte il cesse de l'etre
; (Student.onArrive : if( waitingAt(Const.EXIT) ) fl_visible = false) : seul son
; sprite s'efface en fondu (Iso.applyVisibility), l'interface s'eteint aussitot et ne
; revient qu'a son retour.
;
; Module sans dependance au jeu : couvert par tests/test_student_visibility_rules.au3.

; $bSeated : assis a sa table. $bWalker : il a un marcheur (en marche ou debout).
; $bFading : ce marcheur est arrive a la porte et s'efface. $bEntranceActor : il
; entre en classe (retard, eleve recu, retour des toilettes).
; Ni assis, ni marcheur, ni entrant : il n'est pas dans la salle, quoi que dise sa
; position, restee la ou on l'a vu pour la derniere fois.
Func StudentVisibilityRules_IsVisible($bSeated, $bWalker, $bFading, $bEntranceActor)
    If $bEntranceActor Then Return True
    If $bWalker Then Return Not $bFading
    ; La colonne vient aussi de la sauvegarde, ou le booleen est un 0 / 1.
    Return (Int($bSeated) <> 0)
EndFunc
