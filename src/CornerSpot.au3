#include-once
#include "SkillScoreUnits.au3"

; Les coins de la classe ou un eleve est envoye par « Au coin ! » (issue #1135) :
; leur place, le choix d'un coin libre et le trajet aller-retour, en coordonnees de
; grille (rangee, colonne fractionnaires, cf. StudentWalk_GridToAnchor).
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
; Les deux coins sont sur le mur oppose a la porte : le premier a hauteur du
; tableau, le second au fond de la classe. Quand les deux sont pris, l'original
; plante ; ici l'eleve reste a sa place (aucun coin rendu).

Global Const $CORNER_SPOT_COUNT = 2
Global Const $CORNER_SPOT_NONE = -1

; Case de l'original du coin $iCorner (0 = CORNER1, 1 = CORNER2), convertie en
; grille. False si l'indice ne designe aucun coin.
Func CornerSpot_GetGrid($iCorner, ByRef $fRow, ByRef $fCol)
    $fRow = 0
    $fCol = 0
    If $iCorner < 0 Or $iCorner >= $CORNER_SPOT_COUNT Then Return False
    $fCol = SkillScoreUnits_OrigXToCol($SKS_UNITS_ORIG_RWID - 1)
    If $iCorner = 0 Then
        $fRow = SkillScoreUnits_OrigYToRow($SKS_UNITS_ORIG_RHEI - 1)
    Else
        $fRow = SkillScoreUnits_OrigYToRow(1)
    EndIf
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

; Squelette de l'aller, de la place ($iSeatRow, $iSeatCol) au coin $iCorner :
;   1. descendre de sa chaise en diagonale sur le couloir de sa rangee (rangee +
;      $fCorridorOffset, $fDiagonalOffset colonne vers le coin) -- le geste de
;      toute marche d'eleve (StudentWalk.au3) ;
;   2. suivre ce couloir jusqu'a la colonne du coin, au-dela des tables ;
;   3. longer le mur jusqu'au coin.
; Le point 0 est la place de depart. Rend le nombre de points ecrits dans $aGrid
; ([n][2] : rangee, colonne), 0 si le coin n'existe pas.
Func CornerSpot_BuildPathToCorner($iSeatRow, $iSeatCol, $iCorner, $fCorridorOffset, $fDiagonalOffset, ByRef $aGrid)
    Local $fCornerRow = 0, $fCornerCol = 0
    If Not CornerSpot_GetGrid($iCorner, $fCornerRow, $fCornerCol) Then Return 0
    Local $fCorridor = $iSeatRow + $fCorridorOffset
    Local $fExitCol = $iSeatCol + CornerSpot_Sign($fCornerCol - $iSeatCol) * $fDiagonalOffset

    Local $aPath[4][2] = [[$iSeatRow, $iSeatCol], [$fCorridor, $fExitCol], _
            [$fCorridor, $fCornerCol], [$fCornerRow, $fCornerCol]]
    $aGrid = $aPath
    Return 4
EndFunc

; Squelette du retour, du coin $iCorner a la place ($iSeatRow, $iSeatCol) : le
; chemin de l'aller a rebours (la place a pu changer entre-temps, le trajet est
; donc recalcule vers la place courante).
Func CornerSpot_BuildPathToSeat($iCorner, $iSeatRow, $iSeatCol, $fCorridorOffset, $fDiagonalOffset, ByRef $aGrid)
    Local $aOut[0][2]
    Local $iCount = CornerSpot_BuildPathToCorner($iSeatRow, $iSeatCol, $iCorner, $fCorridorOffset, $fDiagonalOffset, $aOut)
    If $iCount = 0 Then Return 0
    Local $aBack[$iCount][2]
    For $i = 0 To $iCount - 1
        $aBack[$i][0] = $aOut[$iCount - 1 - $i][0]
        $aBack[$i][1] = $aOut[$iCount - 1 - $i][1]
    Next
    $aGrid = $aBack
    Return $iCount
EndFunc

Func CornerSpot_Sign($f)
    If $f > 0 Then Return 1
    If $f < 0 Then Return -1
    Return 0
EndFunc
