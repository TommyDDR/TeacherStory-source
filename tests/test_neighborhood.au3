#include-once
#include "..\src\ClassNeighborhood.au3"
#include "_assert.au3"

; Tests de la geometrie du voisinage en classe (US #962).
;
; Contrat teste : un voisin, c'est une des 8 TABLES autour, diagonales
; comprises, LES ALLEES ETANT ENJAMBEES -- et rien au-dela de cette premiere
; colonne (ou rangee) de tables, meme si elle est trouee.
;
; Deux pieges, tous deux muets en jeu :
;   - compter en colonnes de grille : l'allee occupe une colonne, la table d'en
;     face passerait hors de portee et l'allee elle-meme deviendrait voisine ;
;   - sonder la seule cellule de la rangee de l'eleve : une table manquante en
;     face reporterait le voisinage sur la colonne d'apres.

; Salle de test 1, carte de reference de l'US ('.' = allee) :
;
;     0 1 2 3 4 5 6 7 8
;   0 X X . X T T . T X
;   1 X X . X T S . T X
;   2 X X . X T T . T X
Global Const $TEST_NB_ROWS = 3
Global Const $TEST_NB_COLS = 9
Global Const $TEST_NB_FULL = "XX.XTT.TX" & "XX.XTS.TX" & "XX.XTT.TX"

; Salle de test 2, la meme trouee ('o' = table manquante) :
;
;     0 1 2 3 4 5 6 7 8
;   0 X X . X T o . T X
;   1 X X . X T S . o X
;   2 X X . X T T . T X
Global Const $TEST_NB_HOLED = "XX.XTo.TX" & "XX.XTS.oX" & "XX.XTT.TX"

; Carte courante, choisie par le test en cours.
Global $g_sTestNbLayout = $TEST_NB_FULL

; Sonde de presence d'une table sur la carte courante : '.' (allee) et 'o'
; (table manquante) n'en portent pas.
Func _Test_NbHasTable($iRow, $iCol)
    If $iRow < 0 Or $iRow >= $TEST_NB_ROWS Or $iCol < 0 Or $iCol >= $TEST_NB_COLS Then
        Return False
    EndIf
    Local $sCell = StringMid($g_sTestNbLayout, $iRow * $TEST_NB_COLS + $iCol + 1, 1)
    Return ($sCell <> "." And $sCell <> "o")
EndFunc

; Voisins de ($iRow, $iCol) sur la carte courante.
Func _Test_NbCells($iRow, $iCol, ByRef $aCells)
    Neighborhood_BuildNeighborCells($iRow, $iCol, $TEST_NB_ROWS, $TEST_NB_COLS, "_Test_NbHasTable", $aCells)
EndFunc

Func Test_Neighborhood()
    _Test_Section("Voisinage de classe (#962)")

    Local $aCells[0][$NEIGHBORHOOD_CELL_MAX]
    Local $aOther[0][$NEIGHBORHOOD_CELL_MAX]

    ; --- Sonde de test : les cartes sont bien lues ---------------------------
    $g_sTestNbLayout = $TEST_NB_FULL
    _ok(_Test_NbHasTable(1, 5), "Carte : table en (1,5)")
    _ok(Not _Test_NbHasTable(1, 6), "Carte : allee en (1,6)")
    _ok(Not _Test_NbHasTable(1, 9), "Carte : hors grille a droite")

    ; --- Salle pleine : S en (1,5) ------------------------------------------
    _Test_NbCells(1, 5, $aCells)

    _eq(UBound($aCells), 8, "S en (1,5) : 8 tables voisines")
    _ok(Neighborhood_CellsContain($aCells, 1, 4), "S : table collee a gauche")
    _ok(Neighborhood_CellsContain($aCells, 0, 4), "S : diagonale haut-gauche")
    _ok(Neighborhood_CellsContain($aCells, 2, 4), "S : diagonale bas-gauche")
    _ok(Neighborhood_CellsContain($aCells, 0, 5), "S : table au-dessus")
    _ok(Neighborhood_CellsContain($aCells, 2, 5), "S : table en dessous")
    ; De l'autre cote de l'allee.
    _ok(Neighborhood_CellsContain($aCells, 1, 7), "S : table de l'autre cote de l'allee")
    _ok(Neighborhood_CellsContain($aCells, 0, 7), "S : diagonale par-dessus l'allee (haut)")
    _ok(Neighborhood_CellsContain($aCells, 2, 7), "S : diagonale par-dessus l'allee (bas)")
    ; Ce qui NE doit pas etre touche.
    _ok(Not Neighborhood_CellsContain($aCells, 1, 6), "S : l'allee elle-meme n'est pas une voisine")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 3), "S : la table d'apres a gauche est hors de portee")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 8), "S : la table d'apres a droite est hors de portee")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 5), "S : sa propre table n'est pas sa voisine")

    ; --- Depuis la table juste a gauche de l'allee (1,4) ---------------------
    _Test_NbCells(1, 4, $aCells)
    _eq(UBound($aCells), 8, "Table (1,4) : 8 voisines")
    _ok(Neighborhood_CellsContain($aCells, 1, 3), "Table (1,4) : table collee a gauche")
    _ok(Neighborhood_CellsContain($aCells, 1, 5), "Table (1,4) : table collee a droite")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 7), "Table (1,4) : rien au-dela de sa voisine de droite")

    ; --- Depuis l'autre bord de l'allee (1,7) -------------------------------
    _Test_NbCells(1, 7, $aCells)
    _ok(Neighborhood_CellsContain($aCells, 1, 5), "Table (1,7) : l'allee s'enjambe aussi vers la gauche")
    _ok(Neighborhood_CellsContain($aCells, 1, 8), "Table (1,7) : table collee a droite")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 4), "Table (1,7) : rien au-dela de la table d'en face")

    ; --- Bord de salle : le carre est tronque, jamais complete ---------------
    _Test_NbCells(0, 0, $aCells)
    _eq(UBound($aCells), 3, "Coin haut-gauche : 3 voisines")
    _ok(Neighborhood_CellsContain($aCells, 1, 0), "Coin : table en dessous")
    _ok(Neighborhood_CellsContain($aCells, 0, 1), "Coin : table a droite")
    _ok(Neighborhood_CellsContain($aCells, 1, 1), "Coin : diagonale")

    ; --- Une allee au bord ne cree pas de voisine imaginaire -----------------
    _Test_NbCells(1, 1, $aCells)
    _ok(Neighborhood_CellsContain($aCells, 1, 3), "Table (1,1) : la table d'en face par-dessus l'allee")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 2), "Table (1,1) : l'allee n'est pas une voisine")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 4), "Table (1,1) : rien au-dela de la table d'en face")

    ; --- Symetrie sur la salle pleine ---------------------------------------
    Local $bSymmetric = True
    For $iRow = 0 To $TEST_NB_ROWS - 1
        For $iCol = 0 To $TEST_NB_COLS - 1
            If Not _Test_NbHasTable($iRow, $iCol) Then
                ContinueLoop
            EndIf
            _Test_NbCells(1, 5, $aCells)
            _Test_NbCells($iRow, $iCol, $aOther)
            If Neighborhood_CellsContain($aCells, $iRow, $iCol) <> Neighborhood_CellsContain($aOther, 1, 5) Then
                $bSymmetric = False
            EndIf
        Next
    Next
    _ok($bSymmetric, "Symetrie : le voisinage se lit dans les deux sens")

    ; --- Salle trouee : une table manquante ne decale rien -------------------
    $g_sTestNbLayout = $TEST_NB_HOLED
    _Test_NbCells(1, 5, $aCells)

    _eq(UBound($aCells), 6, "Salle trouee : 6 voisines (deux tables manquantes)")
    ; Le trou en face (1,7) ne reporte pas le voisinage sur la colonne 8...
    _ok(Not Neighborhood_CellsContain($aCells, 1, 7), "Trou : la table manquante en face ne rend personne")
    _ok(Not Neighborhood_CellsContain($aCells, 1, 8), "Trou : on ne va pas chercher la colonne d'apres")
    ; ... et ses diagonales restent touchees.
    _ok(Neighborhood_CellsContain($aCells, 0, 7), "Trou : la diagonale au-dessus du trou reste voisine")
    _ok(Neighborhood_CellsContain($aCells, 2, 7), "Trou : la diagonale en dessous du trou reste voisine")
    ; Meme regle sur les rangees : trou en (0,5), la rangee 0 reste voisine.
    _ok(Not Neighborhood_CellsContain($aCells, 0, 5), "Trou : la table manquante au-dessus ne rend personne")
    _ok(Neighborhood_CellsContain($aCells, 0, 4), "Trou : la diagonale haut-gauche reste voisine")
    _ok(Neighborhood_CellsContain($aCells, 0, 7), "Trou : la diagonale haut-droite reste voisine")
    ; Le reste de la carte ne bouge pas.
    _ok(Neighborhood_CellsContain($aCells, 1, 4), "Trou : la table collee a gauche reste voisine")
    _ok(Neighborhood_CellsContain($aCells, 2, 5), "Trou : la table en dessous reste voisine")

    ; --- Balayages unitaires (sur la salle trouee) ---------------------------
    ; Ils portent sur la STRUCTURE : la colonne 7 est une colonne de tables meme
    ; si la cellule de la rangee de l'eleve est vide.
    _eq(Neighborhood_FindTableCol(5, 1, $TEST_NB_ROWS, $TEST_NB_COLS, "_Test_NbHasTable"), 7, "Balayage : l'allee est enjambee, le trou non contourne")
    _eq(Neighborhood_FindTableCol(5, -1, $TEST_NB_ROWS, $TEST_NB_COLS, "_Test_NbHasTable"), 4, "Balayage : colonne collee a gauche")
    _eq(Neighborhood_FindTableCol(8, 1, $TEST_NB_ROWS, $TEST_NB_COLS, "_Test_NbHasTable"), -1, "Balayage : bord droit de la salle")
    _eq(Neighborhood_FindTableRow(1, -1, $TEST_NB_ROWS, $TEST_NB_COLS, "_Test_NbHasTable"), 0, "Balayage : rangee du dessus malgre son trou")
    _eq(Neighborhood_FindTableRow(0, -1, $TEST_NB_ROWS, $TEST_NB_COLS, "_Test_NbHasTable"), -1, "Balayage : bord haut de la salle")
    _ok(Not Neighborhood_ColHasTable(6, $TEST_NB_ROWS, "_Test_NbHasTable"), "Structure : la colonne 6 est une allee")
    _ok(Neighborhood_ColHasTable(7, $TEST_NB_ROWS, "_Test_NbHasTable"), "Structure : la colonne 7 porte des tables malgre son trou")

    $g_sTestNbLayout = $TEST_NB_FULL
EndFunc
