#include-once
#include "..\src\HitTest.au3"
#include "_assert.au3"

; Tests du module de hit-test (issue #721) : geometrie pure et resolveur
; d'occlusion. Ces trois fonctions decident de TOUS les survols, glows et clics
; des scenes (salle des profs, home, classe) ; une regression y est invisible
; jusqu'a ce qu'on joue. HitTest_PointOnBitmapOpaque n'est pas couverte ici :
; elle a besoin d'un bitmap GDI+ reel (donc de la couche graphique).
;
; Rappel du contrat teste : les candidats sont ordonnes ARRIERE -> AVANT et
; HitTest_ResolveTopmost parcourt la liste a l'envers, donc l'objet dessine en
; dernier (le plus en avant) gagne.

; Colonnes user des candidats de test : un drapeau "le testeur accepte" et une
; etiquette libre (verifie que le contexte voyage bien dans la ligne).
Global Const $TEST_HT_COL_ACCEPT = $HT_COL_USER0
Global Const $TEST_HT_COL_TAG = $HT_COL_USER0 + 1

; Testeur qui suit le drapeau range dans la ligne du candidat.
Func _Test_HtTesterFlag($iMouseX, $iMouseY, $aCandidates, $iIndex)
    Return (Int($aCandidates[$iIndex][$TEST_HT_COL_ACCEPT]) <> 0)
EndFunc

; Testeur qui n'accepte que la moitie GAUCHE de la boite du candidat : verifie
; qu'un testeur peut refuser un point pourtant dans la boite de pre-filtre.
Func _Test_HtTesterLeftHalf($iMouseX, $iMouseY, $aCandidates, $iIndex)
    Local $iLeft = Int($aCandidates[$iIndex][$HT_COL_L])
    Local $iRight = Int($aCandidates[$iIndex][$HT_COL_R])
    Return ($iMouseX <= ($iLeft + $iRight) / 2)
EndFunc

; Construit une ligne de candidat.
Func _Test_HtSetCandidate(ByRef $aCandidates, $iRow, $sTester, $iLeft, $iTop, $iRight, $iBottom, $iId, $bAccept = True, $sTag = "")
    $aCandidates[$iRow][$HT_COL_TESTER] = $sTester
    $aCandidates[$iRow][$HT_COL_L] = $iLeft
    $aCandidates[$iRow][$HT_COL_T] = $iTop
    $aCandidates[$iRow][$HT_COL_R] = $iRight
    $aCandidates[$iRow][$HT_COL_B] = $iBottom
    $aCandidates[$iRow][$HT_COL_ID] = $iId
    $aCandidates[$iRow][$TEST_HT_COL_ACCEPT] = ($bAccept ? 1 : 0)
    $aCandidates[$iRow][$TEST_HT_COL_TAG] = $sTag
EndFunc

Func Test_HitTest()
    _Test_Section("HitTest")

    ; --- Geometrie : point dans un rectangle --------------------------------
    _ok(HitTest_PointInRect(50, 50, 10, 10, 100, 100), "PointInRect : point interieur")
    _ok(HitTest_PointInRect(10, 10, 10, 10, 100, 100), "PointInRect : coin haut-gauche inclus")
    _ok(HitTest_PointInRect(100, 100, 10, 10, 100, 100), "PointInRect : coin bas-droit inclus")
    _ok(Not HitTest_PointInRect(9, 50, 10, 10, 100, 100), "PointInRect : 1 px a gauche exclu")
    _ok(Not HitTest_PointInRect(101, 50, 10, 10, 100, 100), "PointInRect : 1 px a droite exclu")
    _ok(Not HitTest_PointInRect(50, 9, 10, 10, 100, 100), "PointInRect : 1 px au-dessus exclu")
    _ok(Not HitTest_PointInRect(50, 101, 10, 10, 100, 100), "PointInRect : 1 px en dessous exclu")
    ; Boite degeneree = objet absent / hors-vue : ne contient rien, meme son coin.
    _ok(Not HitTest_PointInRect(10, 10, 10, 10, 10, 100), "PointInRect : rect de largeur nulle ne contient rien")
    _ok(Not HitTest_PointInRect(10, 10, 10, 10, 100, 10), "PointInRect : rect de hauteur nulle ne contient rien")
    _ok(Not HitTest_PointInRect(0, 0, 0, 0, 0, 0), "PointInRect : rect entierement nul ne contient rien")
    ; Coordonnees negatives (ecran vers la gauche apres transformee camera).
    _ok(HitTest_PointInRect(-5, -5, -10, -10, 10, 10), "PointInRect : coordonnees negatives")

    ; --- Geometrie : point dans un rectangle (x, y, w, h) -------------------
    ; Convention OPPOSEE a PointInRect : gauche/haut inclusifs, droite/bas
    ; EXCLUSIFS. Deux rectangles jointifs ne se recouvrent donc jamais d'un pixel
    ; (c'est ce qui evite un survol capte par deux lignes de liste a la fois).
    _ok(HitTest_PointInRectWH(50, 50, 10, 10, 90, 90), "PointInRectWH : point interieur")
    _ok(HitTest_PointInRectWH(10, 10, 10, 10, 90, 90), "PointInRectWH : coin haut-gauche inclus")
    _ok(HitTest_PointInRectWH(99, 99, 10, 10, 90, 90), "PointInRectWH : dernier pixel interieur inclus")
    _ok(Not HitTest_PointInRectWH(100, 50, 10, 10, 90, 90), "PointInRectWH : bord droit exclu")
    _ok(Not HitTest_PointInRectWH(50, 100, 10, 10, 90, 90), "PointInRectWH : bord bas exclu")
    _ok(Not HitTest_PointInRectWH(9, 50, 10, 10, 90, 90), "PointInRectWH : 1 px a gauche exclu")
    _ok(Not HitTest_PointInRectWH(50, 9, 10, 10, 90, 90), "PointInRectWH : 1 px au-dessus exclu")
    ; Rectangle replie (liste vide, panneau ferme) : ne contient rien, meme son coin.
    _ok(Not HitTest_PointInRectWH(10, 10, 10, 10, 0, 90), "PointInRectWH : largeur nulle ne contient rien")
    _ok(Not HitTest_PointInRectWH(10, 10, 10, 10, 90, 0), "PointInRectWH : hauteur nulle ne contient rien")
    _ok(Not HitTest_PointInRectWH(10, 10, 10, 10, -5, -5), "PointInRectWH : dimensions negatives ne contiennent rien")
    ; Rectangle de 1 px : seul son coin est dedans.
    _ok(HitTest_PointInRectWH(10, 10, 10, 10, 1, 1), "PointInRectWH : rect 1x1 contient son coin")
    _ok(Not HitTest_PointInRectWH(11, 10, 10, 10, 1, 1), "PointInRectWH : rect 1x1 s'arrete au pixel suivant")
    ; Coordonnees negatives (ecran vers la gauche apres transformee camera).
    _ok(HitTest_PointInRectWH(-5, -5, -10, -10, 20, 20), "PointInRectWH : coordonnees negatives")
    ; Deux rectangles jointifs : le pixel de jonction n'appartient qu'au second.
    _ok(Not HitTest_PointInRectWH(20, 5, 0, 0, 20, 10), "PointInRectWH : rects jointifs, la jonction sort du premier")
    _ok(HitTest_PointInRectWH(20, 5, 20, 0, 20, 10), "PointInRectWH : rects jointifs, la jonction entre dans le second")

    ; --- Geometrie : chevauchement de rectangles ----------------------------
    _ok(HitTest_RectsOverlap(0, 0, 10, 10, 5, 5, 15, 15), "RectsOverlap : coins qui se recouvrent")
    _ok(HitTest_RectsOverlap(0, 0, 10, 10, 2, 2, 8, 8), "RectsOverlap : rect inclus")
    _ok(HitTest_RectsOverlap(0, 0, 10, 10, 10, 10, 20, 20), "RectsOverlap : bords qui se touchent (inclusif)")
    _ok(Not HitTest_RectsOverlap(0, 0, 10, 10, 11, 0, 20, 10), "RectsOverlap : disjoints en X")
    _ok(Not HitTest_RectsOverlap(0, 0, 10, 10, 0, 11, 10, 20), "RectsOverlap : disjoints en Y")
    _ok(HitTest_RectsOverlap(0, 0, 10, 10, 0, 0, 10, 10), "RectsOverlap : rects identiques")

    ; --- Resolveur : entrees invalides --------------------------------------
    _eq(HitTest_ResolveTopmost("pas un tableau", 5, 5), -1, "ResolveTopmost : entree non tableau -> -1")
    Local $aEmpty[0][$HT_COL_USER0]
    _eq(HitTest_ResolveTopmost($aEmpty, 5, 5), -1, "ResolveTopmost : liste vide -> -1")
    _eq(HitTest_ResolveTopmostId("pas un tableau", 5, 5, -7), -7, "ResolveTopmostId : entree invalide -> valeur $iNone")

    ; --- Resolveur : l'objet devant gagne -----------------------------------
    ; Deux boites superposees : la ligne 1 est dessinee APRES la ligne 0, donc
    ; c'est elle qui doit repondre sur la zone commune.
    Local $aOverlap[2][$TEST_HT_COL_TAG + 1]
    _Test_HtSetCandidate($aOverlap, 0, "", 0, 0, 100, 100, 10)
    _Test_HtSetCandidate($aOverlap, 1, "", 50, 50, 150, 150, 20)
    _eq(HitTest_ResolveTopmost($aOverlap, 75, 75), 1, "ResolveTopmost : zone commune -> candidat de devant")
    _eq(HitTest_ResolveTopmostId($aOverlap, 75, 75), 20, "ResolveTopmostId : identifiant du candidat de devant")
    _eq(HitTest_ResolveTopmost($aOverlap, 25, 25), 0, "ResolveTopmost : zone exclusive de l'arriere -> arriere")
    _eq(HitTest_ResolveTopmost($aOverlap, 140, 140), 1, "ResolveTopmost : zone exclusive du devant -> devant")
    _eq(HitTest_ResolveTopmost($aOverlap, 200, 200), -1, "ResolveTopmost : hors de toutes les boites -> -1")
    _eq(HitTest_ResolveTopmostId($aOverlap, 200, 200), -1, "ResolveTopmostId : aucun hit -> -1 par defaut")
    _eq(HitTest_ResolveTopmostId($aOverlap, 200, 200, 99), 99, "ResolveTopmostId : aucun hit -> valeur $iNone")

    ; --- Resolveur : boite degeneree ----------------------------------------
    ; Candidat rectangulaire (sans testeur) avec une boite invalide : l'objet est
    ; absent de la scene, il ne doit jamais capter le curseur et l'arriere passe.
    Local $aDegen[2][$TEST_HT_COL_TAG + 1]
    _Test_HtSetCandidate($aDegen, 0, "", 0, 0, 100, 100, 10)
    _Test_HtSetCandidate($aDegen, 1, "", 0, 0, 0, 0, 20)
    _eq(HitTest_ResolveTopmost($aDegen, 50, 50), 0, "ResolveTopmost : boite degeneree ignoree, l'arriere repond")
    _eq(HitTest_ResolveTopmost($aDegen, 0, 0), 0, "ResolveTopmost : boite degeneree ne capte pas son propre coin")

    ; --- Resolveur : testeurs -----------------------------------------------
    ; Le testeur du candidat de devant refuse : c'est l'arriere qui gagne, sans
    ; garde d'occlusion ad-hoc.
    Local $aTester[2][$TEST_HT_COL_TAG + 1]
    _Test_HtSetCandidate($aTester, 0, "_Test_HtTesterFlag", 0, 0, 100, 100, 10, True)
    _Test_HtSetCandidate($aTester, 1, "_Test_HtTesterFlag", 0, 0, 100, 100, 20, False)
    _eq(HitTest_ResolveTopmostId($aTester, 50, 50), 10, "ResolveTopmost : testeur du devant qui refuse -> l'arriere gagne")

    ; Les deux refusent : aucun hit.
    $aTester[0][$TEST_HT_COL_ACCEPT] = 0
    _eq(HitTest_ResolveTopmost($aTester, 50, 50), -1, "ResolveTopmost : tous les testeurs refusent -> -1")

    ; La boite reste un pre-filtre : hors boite, le testeur n'est meme pas appele
    ; (un testeur qui accepte tout ne doit pas repondre hors de sa boite).
    Local $aFilter[1][$TEST_HT_COL_TAG + 1]
    _Test_HtSetCandidate($aFilter, 0, "_Test_HtTesterFlag", 0, 0, 10, 10, 30, True)
    _eq(HitTest_ResolveTopmost($aFilter, 500, 500), -1, "ResolveTopmost : hors boite, le testeur n'est pas consulte")
    _eq(HitTest_ResolveTopmost($aFilter, 5, 5), 0, "ResolveTopmost : dans la boite, le testeur decide")

    ; Testeur qui refuse une partie de sa boite (equivalent d'un pixel transparent).
    Local $aHalf[1][$TEST_HT_COL_TAG + 1]
    _Test_HtSetCandidate($aHalf, 0, "_Test_HtTesterLeftHalf", 0, 0, 100, 100, 40)
    _eq(HitTest_ResolveTopmost($aHalf, 10, 50), 0, "ResolveTopmost : moitie acceptee par le testeur")
    _eq(HitTest_ResolveTopmost($aHalf, 90, 50), -1, "ResolveTopmost : moitie refusee par le testeur")

    ; Candidat sans boite valide MAIS avec testeur (cas iso : pas de boite
    ; englobante calculable) : le testeur est appele directement.
    Local $aNoBox[1][$TEST_HT_COL_TAG + 1]
    _Test_HtSetCandidate($aNoBox, 0, "_Test_HtTesterFlag", 0, 0, 0, 0, 50, True)
    _eq(HitTest_ResolveTopmostId($aNoBox, 999, 999), 50, "ResolveTopmost : sans boite, le testeur est appele directement")

    ; Les colonnes user voyagent bien dans la ligne (AutoIt n'a pas de closure) :
    ; le testeur lit le drapeau de SA ligne, pas celui d'une autre.
    Local $aUser[3][$TEST_HT_COL_TAG + 1]
    _Test_HtSetCandidate($aUser, 0, "_Test_HtTesterFlag", 0, 0, 100, 100, 10, True, "arriere")
    _Test_HtSetCandidate($aUser, 1, "_Test_HtTesterFlag", 0, 0, 100, 100, 20, False, "milieu")
    _Test_HtSetCandidate($aUser, 2, "_Test_HtTesterFlag", 0, 0, 100, 100, 30, False, "avant")
    Local $iRow = HitTest_ResolveTopmost($aUser, 50, 50)
    _eq($iRow, 0, "ResolveTopmost : deux refus de suite -> l'arriere gagne")
    _eq($aUser[$iRow][$TEST_HT_COL_TAG], "arriere", "ResolveTopmost : colonnes user lisibles sur la ligne trouvee")
EndFunc
