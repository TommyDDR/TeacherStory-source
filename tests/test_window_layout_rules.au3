#include-once
#include "..\src\WindowLayoutRules.au3"
#include "_assert.au3"

; Fenetre redimensionnable et zoom de la zone de jeu (issue #1338).
Func Test_WindowLayoutRules()
    _Test_Section("WindowLayoutRules")

    ; --- Taille minimale : base + ce que gagne la zone de jeu (714 x 492) ------
    _eq(WindowLayoutRules_MinSize(1350, 714, 1), 1350, "x1 : largeur de base")
    _eq(WindowLayoutRules_MinSize(1350, 714, 2), 2064, "x2 : la zone gagne 714 px")
    _eq(WindowLayoutRules_MinSize(1350, 714, 3), 2778, "x3 : la zone gagne 2 x 714 px")
    _eq(WindowLayoutRules_MinSize(754, 492, 2), 1246, "x2 : hauteur")
    _eq(WindowLayoutRules_MinSize(754, 492, 0), 754, "zoom nul ramene a 1")

    ; --- Taille logique : la zone cliente, jamais sous le minimum ---------------
    _eq(WindowLayoutRules_LogicalSize(1600, 1350), 1600, "fenetre elargie")
    _eq(WindowLayoutRules_LogicalSize(1000, 1350), 1350, "jamais sous le minimum")

    ; --- Zoom maximal selon l'ecran (cadre 16 x 39) -----------------------------
    _eq(WindowLayoutRules_MaxZoom(1920, 1032, 16, 39, 1350, 754, 714, 492), 1, "1080p : x1 seulement")
    _eq(WindowLayoutRules_MaxZoom(5120, 1392, 16, 39, 1350, 754, 714, 492), 2, "5120 x 1440 : x2")
    _eq(WindowLayoutRules_MaxZoom(2080, 1285, 16, 39, 1350, 754, 714, 492), 2, "x2 tient tout juste")
    _eq(WindowLayoutRules_MaxZoom(2079, 1285, 16, 39, 1350, 754, 714, 492), 1, "x2 manque d'un pixel en largeur")
    _eq(WindowLayoutRules_MaxZoom(2080, 1284, 16, 39, 1350, 754, 714, 492), 1, "x2 manque d'un pixel en hauteur")
    _eq(WindowLayoutRules_MaxZoom(3840, 2112, 16, 39, 1350, 754, 714, 492), 3, "4K : x3")
    _eq(WindowLayoutRules_MaxZoom(7680, 4280, 16, 39, 1350, 754, 714, 492), 3, "plafonne a x3")
    _eq(WindowLayoutRules_MaxZoom(800, 600, 16, 39, 1350, 754, 714, 492), 1, "ecran trop petit : x1 quand meme")

    ; --- Bornage et cycle du bouton -------------------------------------------
    _eq(WindowLayoutRules_ClampZoom(3, 2), 2, "zoom retenu trop grand pour l'ecran")
    _eq(WindowLayoutRules_ClampZoom(0, 3), 1, "zoom retenu invalide")
    _eq(WindowLayoutRules_ClampZoom(2, 3), 2, "zoom retenu valide")
    _eq(WindowLayoutRules_NextZoom(1, 3), 2, "x1 puis x2")
    _eq(WindowLayoutRules_NextZoom(2, 3), 3, "x2 puis x3")
    _eq(WindowLayoutRules_NextZoom(3, 3), 1, "x3 puis retour a x1")
    _eq(WindowLayoutRules_NextZoom(2, 2), 1, "x2 max : retour a x1")
    _eq(WindowLayoutRules_NextZoom(1, 1), 1, "x1 seul possible : reste x1")

    ; --- Centrage du contenu ---------------------------------------------------
    _eq(WindowLayoutRules_OriginX(1350, 1009), 170, "largeur de base : origine historique")
    _eq(WindowLayoutRules_OriginX(1600, 1009), 295, "fenetre elargie : contenu recentre")

    ; --- Zone agrandie <-> x1 ----------------------------------------------------
    _eq(WindowLayoutRules_ZoneToBase(500, 400, 1), 500, "x1 : identite")
    _eq(WindowLayoutRules_ZoneToBase(500, 400, 2), 450, "x2 : moitie de l'ecart au coin")
    _eq(WindowLayoutRules_ZoneToBase(501, 400, 2), 450, "x2 : pixel entame arrondi en dessous")
    _eq(WindowLayoutRules_ZoneToBase(399, 400, 2), 399, "x2 : juste avant le coin")
    _eq(WindowLayoutRules_BaseToZone(450, 400, 2), 500, "x2 : retour vers l'ecran")
    _eq(WindowLayoutRules_BaseToZone(450, 400, 3), 550, "x3 : retour vers l'ecran")

    ; --- Images des bords ------------------------------------------------------
    _eq(WindowLayoutRules_BorderImageScale(170, 424), 1, "zone etroite : x1")
    _eq(WindowLayoutRules_BorderImageScale(424, 424), 1, "zone egale a l'image : x1")
    _eq(WindowLayoutRules_BorderImageScale(847, 424), 1, "pas tout a fait la place pour x2")
    _eq(WindowLayoutRules_BorderImageScale(848, 424), 2, "x2 tient tout juste")
    _eq(WindowLayoutRules_BorderImageScale(2055, 424), 4, "gauche sur 5120 : x4")
    _eq(WindowLayoutRules_BorderImageScale(2055, 386), 5, "droite sur 5120 : x5")
    _eq(WindowLayoutRules_BorderImageScale(500, 0), 1, "image absente : x1")
    _eq(WindowLayoutRules_BorderImageX(0, 170, 424), -127, "zone etroite : centree, deborde des deux cotes")
    _eq(WindowLayoutRules_BorderImageX(1179, 171, 386), 1072, "droite, zone etroite : centree")
    _eq(WindowLayoutRules_BorderImageX(0, 2055, 1696), 179, "zone large : image agrandie centree")

    ; --- Tranche x1 visible d'une page defilee (issue #1340) --------------------
    _eq(WindowLayoutRules_VisibleBaseTop(500, 100, 1), 500, "x1 : identite (haut)")
    _eq(WindowLayoutRules_VisibleBaseBottom(500, 100, 1), 500, "x1 : identite (bas)")
    _eq(WindowLayoutRules_VisibleBaseTop(301, 100, 2), 200, "x2 : ligne entamee au haut")
    _eq(WindowLayoutRules_VisibleBaseTop(0, 100, 3), 66, "x3 : haut de page au-dessus du coin")
    _eq(WindowLayoutRules_VisibleBaseBottom(301, 100, 2), 201, "x2 : ligne entamee au bas comprise")
    _eq(WindowLayoutRules_VisibleBaseBottom(300, 100, 2), 200, "x2 : bord exact")
    _eq(WindowLayoutRules_VisibleBaseBottom(400, 100, 3), 200, "x3 : bord exact")

    ; --- Fenetre remise dans la zone de travail ---------------------------------
    _eq(WindowLayoutRules_ClampWindowPos(100, 800, 0, 1920), 100, "tient : position gardee")
    _eq(WindowLayoutRules_ClampWindowPos(1500, 800, 0, 1920), 1120, "deborde a droite : ramenee")
    _eq(WindowLayoutRules_ClampWindowPos(-50, 800, 0, 1920), 0, "deborde a gauche : ramenee")
    _eq(WindowLayoutRules_ClampWindowPos(300, 2500, 0, 1920), 0, "plus grande que l'ecran : collee a gauche")
    _eq(WindowLayoutRules_ClampWindowPos(2000, 800, 1920, 4480), 2000, "second ecran : position gardee")

    ; --- Taille minimale des ecrans plein ecran : feuille entiere (979 px) -------
    _eq(WindowLayoutRules_MinSize(1350, 979, 2), 2329, "x2 : la feuille gagne 979 px")
    _eq(WindowLayoutRules_MinSize(1350, 979, 3), 3308, "x3 : la feuille gagne 2 x 979 px")
EndFunc
