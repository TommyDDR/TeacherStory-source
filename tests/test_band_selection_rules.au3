#include-once
#include "..\src\BandSelectionRules.au3"
#include "..\src\NavGrid.au3"
#include "_assert.au3"

; Cases au sol des skills a cible colonne / rangee (issue #1419).
;
; Contrat teste :
;   1. LES CASES D'UNE BANDE suivent l'original : colonne y = 1..RHEI-5 (7 cases),
;      rangee x = 0..RWID-1 (12 cases).
;   2. LES BANDES sont uniques (IntHash de l'original).
;   3. LA CASE DE LA SOURIS : biais de getMouseIso, tronque.
;   4. LE SURVOL : une case de la bande, n'importe laquelle, la designe ; hors
;      bande ou hors salle, rien.
;   5. LES PLACES de la grille des tables tombent dans les bandes.

Func Test_BandSelectionRules()
    _Test_Section("BandSelectionRules")

    ; --- Cases d'une bande -------------------------------------------------------
    Local $iFirst = -1, $iLast = -1
    BandSel_GetCellRange(False, $iFirst, $iLast)
    _eq($iFirst & ".." & $iLast, "1..7", "colonne : y de 1 a RHEI - 5")
    BandSel_GetCellRange(True, $iFirst, $iLast)
    _eq($iFirst & ".." & $iLast, "0..11", "rangee : toute la largeur de la salle")

    ; --- Bandes uniques ----------------------------------------------------------
    Local $aBands[0]
    BandSel_AddBand($aBands, 3)
    BandSel_AddBand($aBands, 5)
    BandSel_AddBand($aBands, 3)
    _eq(UBound($aBands), 2, "une bande ajoutee deux fois n'apparait qu'une fois")
    _ok(BandSel_HasBand($aBands, 5) And Not BandSel_HasBand($aBands, 4), "HasBand")

    ; --- Case de la souris -------------------------------------------------------
    _eq(BandSel_MouseCaseToCell(4), 4, "centre de la case 4 : case 4")
    _eq(BandSel_MouseCaseToCell(4.32), 4, "un peu apres le centre : encore la case 4")
    _eq(BandSel_MouseCaseToCell(4.33), 5, "au-dela : case 5")
    _eq(BandSel_MouseCaseToCell(3.33), 4, "avant le centre : case 4")
    _eq(BandSel_MouseCaseToCell(3.3), 3, "plus loin avant : case 3")

    ; --- Survol d'une colonne ----------------------------------------------------
    _eq(BandSel_HitBand(False, 3, 1, $aBands), 3, "colonne : premiere case")
    _eq(BandSel_HitBand(False, 3, 7, $aBands), 3, "colonne : derniere case")
    _eq(BandSel_HitBand(False, 5, 4, $aBands), 5, "colonne : case d'allee")
    _eq(BandSel_HitBand(False, 3, 0, $aBands), -1, "colonne : avant la premiere case")
    _eq(BandSel_HitBand(False, 3, 8, $aBands), -1, "colonne : apres la derniere case")
    _eq(BandSel_HitBand(False, 4, 4, $aBands), -1, "colonne sans eleve")

    ; --- Survol d'une rangee -----------------------------------------------------
    Local $aRows[0]
    BandSel_AddBand($aRows, 2)
    BandSel_AddBand($aRows, 6)
    _eq(BandSel_HitBand(True, 0, 2, $aRows), 2, "rangee : case du bord gauche")
    _eq(BandSel_HitBand(True, 11, 6, $aRows), 6, "rangee : case du bord droit")
    _eq(BandSel_HitBand(True, 5, 3, $aRows), -1, "rangee sans eleve")
    _eq(BandSel_HitBand(True, 12, 6, $aRows), -1, "hors de la salle")
    _eq(BandSel_HitBand(True, -1, 2, $aRows), -1, "hors de la salle (x negatif)")

    ; --- Places de la grille des tables ------------------------------------------
    ; 3 rangs x 8 colonnes : chaque place doit etre une case de sa colonne et de
    ; sa rangee.
    Local $iX = 0, $iY = 0, $bAllIn = True
    For $iRow = 0 To 2
        For $iCol = 0 To 7
            NavGrid_SeatCell($iRow, $iCol, $iX, $iY)
            Local $aCol[1] = [$iX], $aRow[1] = [$iY]
            If BandSel_HitBand(False, $iX, $iY, $aCol) <> $iX Or BandSel_HitBand(True, $iX, $iY, $aRow) <> $iY Then $bAllIn = False
        Next
    Next
    _ok($bAllIn, "chaque place est dans sa colonne et dans sa rangee")
    NavGrid_SeatCell(0, 0, $iX, $iY)
    _eq($iX & "," & $iY, "2,6", "place du 1er rang, 1re colonne : case (2, 6)")
EndFunc
