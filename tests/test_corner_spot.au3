#include-once
#include "..\src\CornerSpot.au3"
#include "_assert.au3"

; Les coins de « Au coin ! » (issue #1135) : leur place dans la grille, le choix
; d'un coin libre, et les trajets aller et retour de l'eleve puni.

; Grille du jeu : 3 rangees x 8 colonnes de tables ($CLASSROOM_LAYOUT_ROWS/COLS) ;
; le sol de la salle couvre les colonnes -1.8 a 10.6 et les rangees -3.1 a 3.1.
Global Const $_TEST_CORNER_LAST_TABLE_COL = 7
Global Const $_TEST_CORNER_LAST_TABLE_ROW = 2

Func Test_CornerSpot()
    _Test_Section("Coins du skill Au coin ! (#1135)")

    ; --- Recalage des cases de l'original sur la grille ----------------------
    ; Le tableau de l'original (x = RWID/2, y = RHEI-1) tombe devant les tables, au
    ; milieu des colonnes ; la case y = 0 au fond, derriere la derniere rangee.
    Local $fBoardCol = SkillScoreUnits_OrigXToCol(Int($SKS_UNITS_ORIG_RWID * 0.5))
    Local $fBoardRow = SkillScoreUnits_OrigYToRow($SKS_UNITS_ORIG_RHEI - 1)
    _ok($fBoardCol > 3 And $fBoardCol < 6, "le tableau de l'original est au milieu des colonnes (" & $fBoardCol & ")")
    _ok($fBoardRow < -2, "le tableau de l'original est devant le premier rang (" & $fBoardRow & ")")
    _ok(SkillScoreUnits_OrigYToRow(0) > $_TEST_CORNER_LAST_TABLE_ROW, "la case y = 0 est derriere le dernier rang")
    _ok(Abs(SkillScoreUnits_OrigYToRow(1) - SkillScoreUnits_OrigYToRow(0) + 0.5) < 0.0001, "une case en y vaut un demi-pas de rangee, vers l'avant")
    _ok(Abs(SkillScoreUnits_OrigXToCol(1) - SkillScoreUnits_OrigXToCol(0) - 1) < 0.0001, "une case en x vaut une colonne")

    ; --- Les deux coins ------------------------------------------------------
    Local $fRow0 = 0, $fCol0 = 0, $fRow1 = 0, $fCol1 = 0
    _ok(CornerSpot_GetGrid(0, $fRow0, $fCol0), "CORNER1 existe")
    _ok(CornerSpot_GetGrid(1, $fRow1, $fCol1), "CORNER2 existe")
    Local $fDummyRow = 0, $fDummyCol = 0
    _ok(Not CornerSpot_GetGrid(2, $fDummyRow, $fDummyCol), "il n'y a que deux coins")
    _ok(Not CornerSpot_GetGrid(-1, $fDummyRow, $fDummyCol), "un indice negatif ne designe aucun coin")
    _ok($fCol0 > $_TEST_CORNER_LAST_TABLE_COL + 1 And $fCol0 < 10.6, "CORNER1 est au-dela des tables, dans la salle (col " & $fCol0 & ")")
    _eq($fCol1, $fCol0, "les deux coins sont sur le meme mur (x = RWID - 1)")
    _ok($fRow0 < 0 And $fRow0 > -3.1, "CORNER1 est a hauteur du tableau (rangee " & $fRow0 & ")")
    _ok($fRow1 > $_TEST_CORNER_LAST_TABLE_ROW And $fRow1 < 3.1, "CORNER2 est au fond, derriere le dernier rang (rangee " & $fRow1 & ")")

    ; --- Choix d'un coin libre (L_CornerStart) -------------------------------
    Local $aFree[2] = [-1, -1]
    _eq(CornerSpot_PickFree($aFree), 0, "deux coins libres : CORNER1")
    Local $aFirstTaken[2] = [4, -1]
    _eq(CornerSpot_PickFree($aFirstTaken), 1, "CORNER1 pris : CORNER2")
    Local $aSecondTaken[2] = [-1, 7]
    _eq(CornerSpot_PickFree($aSecondTaken), 0, "CORNER2 pris : CORNER1")
    Local $aFull[2] = [4, 0]
    _eq(CornerSpot_PickFree($aFull), $CORNER_SPOT_NONE, "les deux pris (l'eleve 0 compte) : aucun coin")

    ; --- Trajet aller ---------------------------------------------------------
    Local $aGrid[0][2]
    Local $iCount = CornerSpot_BuildPathToCorner(1, 3, 0, 0.25, 0.25, $aGrid)
    _eq($iCount, 4, "l'aller a quatre points")
    _eq(UBound($aGrid), 4, "le squelette est rendu entier")
    If UBound($aGrid) = 4 Then
        _eq($aGrid[0][0] & "," & $aGrid[0][1], "1,3", "il part de sa place")
        _eq($aGrid[1][0] & "," & $aGrid[1][1], "1.25,3.25", "il descend de sa chaise en diagonale, vers le coin")
        _eq($aGrid[2][0], 1.25, "il suit le couloir de sa rangee")
        _eq($aGrid[2][1], $fCol0, "... jusqu'a la colonne du coin")
        _eq($aGrid[3][0] & "," & $aGrid[3][1], $fRow0 & "," & $fCol0, "il finit au coin")
    EndIf
    _eq(CornerSpot_BuildPathToCorner(1, 3, 5, 0.25, 0.25, $aGrid), 0, "un coin inconnu n'a pas de trajet")

    ; --- Trajet retour : l'aller a rebours ------------------------------------
    Local $aBack[0][2]
    _eq(CornerSpot_BuildPathToSeat(1, 2, 6, 0.25, 0.25, $aBack), 4, "le retour a quatre points")
    If UBound($aBack) = 4 Then
        _eq($aBack[0][0] & "," & $aBack[0][1], $fRow1 & "," & $fCol1, "il repart du coin")
        _eq($aBack[1][0] & "," & $aBack[1][1], "2.25," & $fCol1, "il longe le mur jusqu'au couloir de sa rangee")
        _eq($aBack[2][0] & "," & $aBack[2][1], "2.25,6.25", "il approche sa chaise du cote du coin")
        _eq($aBack[3][0] & "," & $aBack[3][1], "2,6", "il se rassoit a sa place")
    EndIf
EndFunc
