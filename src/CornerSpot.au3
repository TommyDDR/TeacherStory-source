#include-once
#include "SkillScoreUnits.au3"

; Les coins de la classe ou un eleve est envoye par « Au coin ! » (issue #1135) :
; leur case et le choix d'un coin libre. Le trajet aller-retour est celui de tout
; deplacement d'eleve : l'A* de la grille de navigation (US #1160).
;
; POURQUOI UN MODULE A PART : le cycle de vie de l'eleve au coin (StudentCorner.au3)
; lit les etats, les marcheurs et la scene, il n'est pas incluable depuis tests\.
; Ce qui suit ne depend que des unites de l'original (SkillScoreUnits.au3) et se
; teste seul.
;
; L'original (Manager.hx) :
;     Const.CORNER1 = {x:Const.RWID-1, y:Const.RHEI-1}
;     Const.CORNER2 = {x:Const.RWID-1, y:1}
;   L_CornerStart :
;     var c = getStudentAt(CORNER1) == null ? CORNER1
;             : getStudentAt(CORNER2) == null ? CORNER2
;             : throw "too many corners!";
;     getStudent(sid).goto(c) ;
; Les deux coins sont sur le mur oppose a la porte : le premier a hauteur du
; tableau, le second au fond de la classe. Quand les deux sont pris, l'original
; plante ; ici l'eleve reste a sa place (aucun coin rendu).

Global Const $CORNER_SPOT_COUNT = 2
Global Const $CORNER_SPOT_NONE = -1

; Case de l'original du coin $iCorner (0 = CORNER1, 1 = CORNER2). False si
; l'indice ne designe aucun coin.
Func CornerSpot_GetCell($iCorner, ByRef $iX, ByRef $iY)
    $iX = 0
    $iY = 0
    If $iCorner < 0 Or $iCorner >= $CORNER_SPOT_COUNT Then Return False
    $iX = $SKS_UNITS_ORIG_RWID - 1
    $iY = ($iCorner = 0) ? ($SKS_UNITS_ORIG_RHEI - 1) : 1
    Return True
EndFunc

; Premier coin libre, dans l'ordre de l'original. $aOccupant[i] = eleve qui tient
; le coin i, ou un nombre negatif s'il est libre.
Func CornerSpot_PickFree(ByRef $aOccupant)
    For $i = 0 To $CORNER_SPOT_COUNT - 1
        If $i >= UBound($aOccupant) Then Return $i
        If Int($aOccupant[$i]) < 0 Then Return $i
    Next
    Return $CORNER_SPOT_NONE
EndFunc
