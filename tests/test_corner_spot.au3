#include-once
#include "..\src\CornerSpot.au3"
#include "..\src\NavGrid.au3"
#include "_assert.au3"

; Les coins de « Au coin ! » (issue #1135) : leur case, le choix d'un coin libre,
; et leur place dans la grille de navigation de la classe (US #1160).

; Grille du jeu : 3 rangees x 8 colonnes de tables ($CLASSROOM_LAYOUT_ROWS/COLS).
Global Const $_TEST_CORNER_LAST_TABLE_COL = 7
Global Const $_TEST_CORNER_LAST_TABLE_ROW = 2

Func Test_CornerSpot()
    _Test_Section("Coins du skill Au coin ! (#1135)")

    ; --- Recalage des cases de l'original sur la grille des tables -----------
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
    Local $iX0 = 0, $iY0 = 0, $iX1 = 0, $iY1 = 0
    _ok(CornerSpot_GetCell(0, $iX0, $iY0), "CORNER1 existe")
    _ok(CornerSpot_GetCell(1, $iX1, $iY1), "CORNER2 existe")
    _eq($iX0 & "," & $iY0, "11,11", "CORNER1 = (RWID - 1, RHEI - 1)")
    _eq($iX1 & "," & $iY1, "11,1", "CORNER2 = (RWID - 1, 1)")
    Local $iDummyX = 0, $iDummyY = 0
    _ok(Not CornerSpot_GetCell(2, $iDummyX, $iDummyY), "il n'y a que deux coins")
    _ok(Not CornerSpot_GetCell(-1, $iDummyX, $iDummyY), "un indice negatif ne designe aucun coin")
    ; Dans la grille des tables : au-dela de la derniere colonne, l'un a hauteur
    ; du tableau, l'autre au fond.
    _ok(SkillScoreUnits_OrigXToCol($iX0) > $_TEST_CORNER_LAST_TABLE_COL, "les coins sont au-dela des tables")
    _ok(SkillScoreUnits_OrigYToRow($iY0) < 0, "CORNER1 est a hauteur du tableau")
    _ok(SkillScoreUnits_OrigYToRow($iY1) > $_TEST_CORNER_LAST_TABLE_ROW, "CORNER2 est au fond, derriere le dernier rang")

    ; --- Atteignables dans la classe -----------------------------------------
    ; Une classe pleine (3 x 8 tables) : chaque coin se rejoint depuis un siege.
    NavGrid_Init($SKS_UNITS_ORIG_RWID, $SKS_UNITS_ORIG_RHEI, 1, 9, False)
    Local $iSx = 0, $iSy = 0
    For $iRow = 0 To $_TEST_CORNER_LAST_TABLE_ROW
        For $iCol = 0 To $_TEST_CORNER_LAST_TABLE_COL
            NavGrid_SeatCell($iRow, $iCol, $iSx, $iSy)
            NavGrid_SetBlocked($iSx, $iSy + 1, True)
        Next
    Next
    _ok(Not NavGrid_IsBlocked($iX0, $iY0) And Not NavGrid_IsBlocked($iX1, $iY1), "les coins sont libres")
    Local $aPath[0][2]
    NavGrid_SeatCell(1, 3, $iSx, $iSy)
    _ok(NavGrid_FindPath($iSx, $iSy, $iX0, $iY0, $NAV_ACTOR_OTHER, $aPath) > 0, "un eleve du 2e rang rejoint CORNER1")
    _ok(NavGrid_FindPath($iSx, $iSy, $iX1, $iY1, $NAV_ACTOR_OTHER, $aPath) > 0, "... et CORNER2")

    ; --- Choix d'un coin libre (L_CornerStart) -------------------------------
    Local $aFree[2] = [-1, -1]
    _eq(CornerSpot_PickFree($aFree), 0, "deux coins libres : CORNER1")
    Local $aFirstTaken[2] = [4, -1]
    _eq(CornerSpot_PickFree($aFirstTaken), 1, "CORNER1 pris : CORNER2")
    Local $aSecondTaken[2] = [-1, 7]
    _eq(CornerSpot_PickFree($aSecondTaken), 0, "CORNER2 pris : CORNER1")
    Local $aFull[2] = [4, 0]
    _eq(CornerSpot_PickFree($aFull), $CORNER_SPOT_NONE, "les deux pris (l'eleve 0 compte) : aucun coin")
EndFunc
