#include-once

; Geometrie du voisinage en classe (US #962).
;
; UN VOISIN, C'EST UNE DES 8 TABLES AUTOUR, diagonales comprises -- et LES
; ALLEES SONT TRANSPARENTES. Une allee occupe pourtant bien une colonne de la
; grille : on ne compte donc pas en colonnes, on ENJAMBE l'allee pour aller
; chercher la premiere COLONNE DE TABLES de l'autre cote.
;
;     0 1 2 3 4 5 6 7 8
;   0 X X . X T T . T X      S = table sur laquelle l'action est lancee
;   1 X X . X T S . T X      T = table voisine (touchee)
;   2 X X . X T T . T X      X = table hors de portee
;                            . = allee
;
; Colonne 4 : collee a gauche, voisine. Colonne 3 : la colonne d'apres, hors de
; portee. Colonne 6 : allee, enjambee. Colonne 7 : premiere colonne de tables a
; droite, voisine. Colonne 8 : hors de portee. Idem sur les rangees.
;
; UNE TABLE MANQUANTE NE DECALE RIEN. Les rangees et les colonnes voisines sont
; choisies sur la STRUCTURE de la salle (une allee est une colonne sans aucune
; table, tout le reste est une colonne de tables) ; un trou dans une colonne de
; tables ne rend simplement personne, et on ne va pas chercher plus loin dans
; cette direction :
;
;     0 1 2 3 4 5 6 7 8
;   0 X X . X T o . T X      o = table manquante
;   1 X X . X T S . o X
;   2 X X . X T T . T X
;
; La colonne 7 reste la voisine de droite bien qu'il n'y ait pas de table en
; (1,7) : ses diagonales (0,7) et (2,7) sont touchees, la colonne 8 non. De
; meme, la rangee 0 reste voisine malgre le trou en (0,5).
;
; A ne pas confondre avec « les eleves de la table » (Enseigner, Concentration !,
; Chut !, Transfert vital, Amoureux...) : la table est une suite contiguë de
; sieges d'une MEME rangee, arretee par les allees, et elle inclut l'eleve
; lui-meme (Skills_GetContiguousTableStudents).
;
; Module volontairement isole et SANS aucune dependance a l'etat du jeu : la
; presence d'une table est fournie par l'appelant sous forme de NOM DE FONCTION
; ($sHasTableFunc, signature ($iRow, $iCol) -> booleen), comme les testeurs de
; HitTest.au3. C'est la seule facon de couvrir la regle dans la suite de tests,
; StateEngine.au3 n'etant pas incluable hors du jeu.

; Colonnes du tableau de cellules rendu par Neighborhood_BuildNeighborCells.
Global Enum $NEIGHBORHOOD_CELL_ROW, $NEIGHBORHOOD_CELL_COL, $NEIGHBORHOOD_CELL_MAX

; Cette rangee porte-t-elle au moins une table ? Une rangee vide n'en est pas
; une : elle s'enjambe comme une allee.
Func Neighborhood_RowHasTable($iRow, $iColCount, $sHasTableFunc)
    For $iCol = 0 To $iColCount - 1
        If Call($sHasTableFunc, $iRow, $iCol) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Cette colonne porte-t-elle au moins une table ? Si non, c'est une allee.
Func Neighborhood_ColHasTable($iCol, $iRowCount, $sHasTableFunc)
    For $iRow = 0 To $iRowCount - 1
        If Call($sHasTableFunc, $iRow, $iCol) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Premiere rangee de tables a partir de $iRow (exclue), en avancant de $iStep.
; -1 si on sort de la salle.
Func Neighborhood_FindTableRow($iRow, $iStep, $iRowCount, $iColCount, $sHasTableFunc)
    Local $iScan = $iRow + $iStep
    While $iScan >= 0 And $iScan < $iRowCount
        If Neighborhood_RowHasTable($iScan, $iColCount, $sHasTableFunc) Then
            Return $iScan
        EndIf
        $iScan += $iStep
    WEnd
    Return -1
EndFunc

; Idem sur les colonnes : c'est ce balayage qui enjambe les allees.
Func Neighborhood_FindTableCol($iCol, $iStep, $iRowCount, $iColCount, $sHasTableFunc)
    Local $iScan = $iCol + $iStep
    While $iScan >= 0 And $iScan < $iColCount
        If Neighborhood_ColHasTable($iScan, $iRowCount, $sHasTableFunc) Then
            Return $iScan
        EndIf
        $iScan += $iStep
    WEnd
    Return -1
EndFunc

; Les (au plus) 8 TABLES voisines de ($iRow, $iCol). La rangee et la colonne
; voisines sont cherchees d'abord, la diagonale n'etant que leur croisement ;
; les croisements sans table sont ecartes, sans jamais reporter le voisinage sur
; la rangee ou la colonne d'apres. Une table de bord en a donc moins de 8, et
; une salle trouee moins encore.
Func Neighborhood_BuildNeighborCells($iRow, $iCol, $iRowCount, $iColCount, $sHasTableFunc, ByRef $aCells)
    ReDim $aCells[0][$NEIGHBORHOOD_CELL_MAX]

    Local $aRows[3] = [Neighborhood_FindTableRow($iRow, -1, $iRowCount, $iColCount, $sHasTableFunc), $iRow, _
            Neighborhood_FindTableRow($iRow, 1, $iRowCount, $iColCount, $sHasTableFunc)]
    Local $aCols[3] = [Neighborhood_FindTableCol($iCol, -1, $iRowCount, $iColCount, $sHasTableFunc), $iCol, _
            Neighborhood_FindTableCol($iCol, 1, $iRowCount, $iColCount, $sHasTableFunc)]

    For $r = 0 To 2
        If $aRows[$r] < 0 Then
            ContinueLoop
        EndIf
        For $c = 0 To 2
            If $aCols[$c] < 0 Then
                ContinueLoop
            EndIf
            If $aRows[$r] = $iRow And $aCols[$c] = $iCol Then
                ContinueLoop
            EndIf
            If Not Call($sHasTableFunc, $aRows[$r], $aCols[$c]) Then
                ContinueLoop
            EndIf

            ReDim $aCells[UBound($aCells) + 1][$NEIGHBORHOOD_CELL_MAX]
            $aCells[UBound($aCells) - 1][$NEIGHBORHOOD_CELL_ROW] = $aRows[$r]
            $aCells[UBound($aCells) - 1][$NEIGHBORHOOD_CELL_COL] = $aCols[$c]
        Next
    Next
EndFunc

; Rang ORDINAL de la rangee $iRow : combien de rangees de tables la precedent
; (0 = la premiere). C'est ainsi que l'original compte les distances (Solver,
; `lines`, et St methode 4851) : les allees et les rangees vides ne comptent pas.
; -1 si la rangee ne porte aucune table.
Func Neighborhood_OrdinalRow($iRow, $iRowCount, $iColCount, $sHasTableFunc)
    If Not Neighborhood_RowHasTable($iRow, $iColCount, $sHasTableFunc) Then
        Return -1
    EndIf
    Local $iOrdinal = 0
    For $iScan = 0 To $iRow - 1
        If Neighborhood_RowHasTable($iScan, $iColCount, $sHasTableFunc) Then
            $iOrdinal += 1
        EndIf
    Next
    Return $iOrdinal
EndFunc

; Idem pour la colonne : les allees s'enjambent.
Func Neighborhood_OrdinalCol($iCol, $iRowCount, $iColCount, $sHasTableFunc)
    If Not Neighborhood_ColHasTable($iCol, $iRowCount, $sHasTableFunc) Then
        Return -1
    EndIf
    Local $iOrdinal = 0
    For $iScan = 0 To $iCol - 1
        If Neighborhood_ColHasTable($iScan, $iRowCount, $sHasTableFunc) Then
            $iOrdinal += 1
        EndIf
    Next
    Return $iOrdinal
EndFunc

; Deux places a $iDist au plus, en rangs et colonnes ordinaux, diagonales
; comprises (Solver, methode 4757). A distance 1, ce sont les 8 tables autour de
; Neighborhood_BuildNeighborCells.
Func Neighborhood_IsWithinOrdinalDistance($iRankA, $iColA, $iRankB, $iColB, $iDist)
    If $iRankA < 0 Or $iColA < 0 Or $iRankB < 0 Or $iColB < 0 Then
        Return False
    EndIf
    Return (Abs($iRankA - $iRankB) <= $iDist) And (Abs($iColA - $iColB) <= $iDist)
EndFunc

; La cellule ($iRow, $iCol) est-elle dans la liste rendue ci-dessus ?
Func Neighborhood_CellsContain(ByRef $aCells, $iRow, $iCol)
    For $i = 0 To UBound($aCells) - 1
        If Int($aCells[$i][$NEIGHBORHOOD_CELL_ROW]) = $iRow And Int($aCells[$i][$NEIGHBORHOOD_CELL_COL]) = $iCol Then
            Return True
        EndIf
    Next
    Return False
EndFunc
