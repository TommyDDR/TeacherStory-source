#include-once

; Cases au sol des skills a cible colonne / rangee (issue #1419).
;
; L'original (Manager.hx, l. 4090-4114) pose un sprite "cursor" par case de la
; salle (grille iso 12 x 12 en classe, Const.RWID / Const.RHEI) :
;
;   Choose_Column : pour chaque colonne x d'un eleve, y de 1 a RHEI - 5
;                   (for y in 1...Const.RHEI-4) -> 7 cases continues, allees
;                   comprises ;
;   Choose_Line   : pour chaque rangee y d'un eleve, x de 0 a RWID - 1
;                   (for x in 0...Const.RWID) -> toute la largeur de la salle.
;
; Les bandes viennent de la place de TOUS les eleves (for (s in students)
; h.set(s.data.seat.x, true)) : la liste n'est jamais videe en cours de
; mission, un eleve battu ou absent garde sa bande.
;
; Survol (getActiveTarget, l. 8570) : la case iso sous la souris (getMouseIso,
; yOffset 4) ; n'importe quelle case de la bande active toute la bande.
;
; Ce module ne connait que les cases : la scene lui donne la place des eleves
; et la position de la souris en cases.

; Taille de la salle de classe en cases (updateConstants, curPlace = Class).
Global Const $BANDSEL_ROOM_WID = 12
Global Const $BANDSEL_ROOM_HEI = 12

; Cases d'une colonne : y de 1 a RHEI - 5.
Global Const $BANDSEL_COLUMN_Y0 = 1
Global Const $BANDSEL_COLUMN_Y1 = $BANDSEL_ROOM_HEI - 5

; Cases d'une rangee : x de 0 a RWID - 1.
Global Const $BANDSEL_ROW_X0 = 0
Global Const $BANDSEL_ROW_X1 = $BANDSEL_ROOM_WID - 1

; Case sous la souris. Iso.globalToIso retire 16 px a l'ordonnee de la souris,
; getMouseIso lui en ajoute 4, et le losange du curseur est centre 21,5 px sous
; le point d'ancrage du sprite (isoToScreen, centre de sprite (0.5, 0)) : au
; centre du losange de la case n, la position vaut n + (21.5 + 4 - 16) / 14,
; tronquee ensuite (Std.int).
Global Const $BANDSEL_MOUSE_CELL_BIAS = (21.5 + 4 - 16) / 14

; Coin haut-gauche du sprite de case (selection.png = lignes 15 a 27 du "cursor"
; 28 x 32, centre de sprite (0.5, 0)) depuis le point des pieds de la case : le
; sprite part de isoToScreen + (-14, 15), les pieds d'un personnage (son ombre,
; Iso.setShadow) sont a isoToScreen + (0, 22).
Global Const $BANDSEL_SPRITE_FROM_FEET_X = -14
Global Const $BANDSEL_SPRITE_FROM_FEET_Y = 15 - 22

; Ajoute une bande a la liste si elle n'y est pas encore (IntHash de l'original).
Func BandSel_AddBand(ByRef $aBands, $iBand)
    For $i = 0 To UBound($aBands) - 1
        If $aBands[$i] = $iBand Then Return
    Next
    ReDim $aBands[UBound($aBands) + 1]
    $aBands[UBound($aBands) - 1] = Int($iBand)
EndFunc

Func BandSel_HasBand(ByRef $aBands, $iBand)
    For $i = 0 To UBound($aBands) - 1
        If $aBands[$i] = $iBand Then Return True
    Next
    Return False
EndFunc

; Premiere et derniere case d'une bande, le long de son axe.
Func BandSel_GetCellRange($bByRow, ByRef $iFirst, ByRef $iLast)
    If $bByRow Then
        $iFirst = $BANDSEL_ROW_X0
        $iLast = $BANDSEL_ROW_X1
    Else
        $iFirst = $BANDSEL_COLUMN_Y0
        $iLast = $BANDSEL_COLUMN_Y1
    EndIf
EndFunc

; Case de la souris, depuis sa position en cases (centre de case aux entiers).
Func BandSel_MouseCaseToCell($fCase)
    Return Floor($fCase + $BANDSEL_MOUSE_CELL_BIAS)
EndFunc

; Bande survolee par la case ($iCellX, $iCellY), -1 si aucune. Hors de la salle,
; getMouseIso ne renvoie aucune case.
Func BandSel_HitBand($bByRow, $iCellX, $iCellY, ByRef $aBands)
    If $iCellX < 0 Or $iCellY < 0 Or $iCellX >= $BANDSEL_ROOM_WID Or $iCellY >= $BANDSEL_ROOM_HEI Then Return -1
    Local $iFirst = 0, $iLast = 0
    BandSel_GetCellRange($bByRow, $iFirst, $iLast)
    Local $iAlong = $iCellY
    Local $iBand = $iCellX
    If $bByRow Then
        $iAlong = $iCellX
        $iBand = $iCellY
    EndIf
    If $iAlong < $iFirst Or $iAlong > $iLast Then Return -1
    If Not BandSel_HasBand($aBands, $iBand) Then Return -1
    Return $iBand
EndFunc
