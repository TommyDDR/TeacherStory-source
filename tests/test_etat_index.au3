#include-once
#include "..\src\StudentEtatIndex.au3"
#include "_assert.au3"

; Tests de l'index de presence des etats par eleve (issue #1031).
;
; Contrat teste : la grille refaite d'un balayage repond exactement comme le
; balayage qu'elle remplace (StudentAttacks_StudentHasEtat), y compris sur les
; bords que ce dernier ignorait en silence -- eleve hors effectif, id d'etat
; jamais porte, liste vide. Et surtout : une reconstruction OUBLIE ce qu'elle
; savait. Un ReDim conserverait les cellules, et un etat retire resterait vrai
; pour le reste du cours : c'est la regression qui ne se voit pas dans le code.

; Colonnes de la source de test, choisies differentes de 0/1 pour verifier que
; le module ne suppose rien sur leur position.
Global Const $TEST_EI_COL_STUDENT = 2
Global Const $TEST_EI_COL_ETAT = 1
Global Const $TEST_EI_COLS = 3

Func _Test_EiSource(ByRef $aActive, $aPairs)
    Local $iCount = UBound($aPairs)
    ReDim $aActive[$iCount][$TEST_EI_COLS]
    For $i = 0 To $iCount - 1
        $aActive[$i][0] = 999 ; colonne parasite
        $aActive[$i][$TEST_EI_COL_STUDENT] = $aPairs[$i][0]
        $aActive[$i][$TEST_EI_COL_ETAT] = $aPairs[$i][1]
    Next
EndFunc

Func Test_EtatIndex()
    _Test_Section("EtatIndex")

    Local $aActive[0][$TEST_EI_COLS]

    ; --- Liste vide ------------------------------------------------------------
    EtatIndex_Rebuild($aActive, $TEST_EI_COL_STUDENT, $TEST_EI_COL_ETAT, 3)
    _eq(EtatIndex_StudentCount(), 3, "liste vide : la grille a l'effectif")
    _ok(EtatIndex_EtatCount() >= 1, "liste vide : largeur d'au moins 1")
    _ok(Not EtatIndex_Has(0, 0), "liste vide : personne ne porte rien")
    _ok(Not EtatIndex_Has(2, 6), "liste vide : ni le KO")

    ; --- Presence -------------------------------------------------------------
    ; Eleve 0 : etats 6 (KO) et 9 ; eleve 2 : etat 38 ; eleve 1 : rien.
    Local $aPairs[3][2] = [[0, 6], [2, 38], [0, 9]]
    _Test_EiSource($aActive, $aPairs)
    EtatIndex_Rebuild($aActive, $TEST_EI_COL_STUDENT, $TEST_EI_COL_ETAT, 3)
    _eq(EtatIndex_EtatCount(), 39, "largeur = plus grand id present + 1")
    _ok(EtatIndex_Has(0, 6), "eleve 0 porte 6")
    _ok(EtatIndex_Has(0, 9), "eleve 0 porte 9")
    _ok(EtatIndex_Has(2, 38), "eleve 2 porte 38")
    _ok(Not EtatIndex_Has(1, 6), "eleve 1 ne porte pas 6")
    _ok(Not EtatIndex_Has(0, 38), "eleve 0 ne porte pas 38")
    _ok(Not EtatIndex_Has(2, 6), "eleve 2 ne porte pas 6")
    _ok(Not EtatIndex_Has(0, 7), "un id jamais porte, dans la largeur : faux")

    ; --- Bords ----------------------------------------------------------------
    _ok(Not EtatIndex_Has(-1, 6), "eleve -1 : faux, sans erreur")
    _ok(Not EtatIndex_Has(3, 6), "eleve au-dela de l'effectif : faux")
    _ok(Not EtatIndex_Has(0, 39), "id au-dela de la largeur : faux")
    _ok(Not EtatIndex_Has(0, 500), "id tres au-dela de la largeur : faux")
    _ok(Not EtatIndex_Has(0, -1), "id negatif : faux")

    ; --- Lignes hors bornes de la source ----------------------------------------
    ; Un eleve au-dela de l'effectif ou un id negatif dans la source sont ignores,
    ; comme les balayages les ignoraient (ils ne matchaient personne).
    Local $aPairsOut[3][2] = [[5, 6], [1, -3], [1, 2]]
    _Test_EiSource($aActive, $aPairsOut)
    EtatIndex_Rebuild($aActive, $TEST_EI_COL_STUDENT, $TEST_EI_COL_ETAT, 3)
    _eq(EtatIndex_StudentCount(), 3, "source hors bornes : effectif inchange")
    _ok(EtatIndex_Has(1, 2), "la ligne valide est indexee")
    _ok(Not EtatIndex_Has(5, 6), "eleve hors effectif dans la source : ignore")

    ; --- Oubli a la reconstruction ------------------------------------------------
    ; L'assertion qui compte : l'etat 6 de l'eleve 0 a disparu de la source, la
    ; grille ne doit plus le connaitre. Meme largeur (38 toujours present) pour
    ; qu'un ReDim silencieux ne soit pas masque par un changement de dimension.
    Local $aPairsAfter[2][2] = [[2, 38], [0, 9]]
    _Test_EiSource($aActive, $aPairsAfter)
    EtatIndex_Rebuild($aActive, $TEST_EI_COL_STUDENT, $TEST_EI_COL_ETAT, 3)
    _eq(EtatIndex_EtatCount(), 39, "meme largeur qu'avant le retrait")
    _ok(Not EtatIndex_Has(0, 6), "etat retire : oublie a la reconstruction")
    _ok(EtatIndex_Has(0, 9), "etat conserve : toujours la")
    _ok(EtatIndex_Has(2, 38), "autre eleve : toujours la")

    ; Retrecissement : le plus grand id disparait, la grille suit.
    Local $aPairsSmall[1][2] = [[0, 9]]
    _Test_EiSource($aActive, $aPairsSmall)
    EtatIndex_Rebuild($aActive, $TEST_EI_COL_STUDENT, $TEST_EI_COL_ETAT, 3)
    _eq(EtatIndex_EtatCount(), 10, "largeur retrecie au plus grand id restant")
    _ok(Not EtatIndex_Has(2, 38), "id au-dela de la nouvelle largeur : faux")
    _ok(EtatIndex_Has(0, 9), "etat restant : vrai")

    ; --- Effectif qui change ------------------------------------------------------
    EtatIndex_Rebuild($aActive, $TEST_EI_COL_STUDENT, $TEST_EI_COL_ETAT, 1)
    _eq(EtatIndex_StudentCount(), 1, "effectif reduit : grille reduite")
    _ok(EtatIndex_Has(0, 9), "eleve 0 toujours indexe")
    EtatIndex_Rebuild($aActive, $TEST_EI_COL_STUDENT, $TEST_EI_COL_ETAT, 0)
    _eq(EtatIndex_StudentCount(), 0, "effectif nul : grille vide, sans erreur")
    _ok(Not EtatIndex_Has(0, 9), "effectif nul : faux")
EndFunc
