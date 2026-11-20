#include-once
#include "..\src\WindowLayoutRules.au3"
#include "_assert.au3"

; Fenetre redimensionnable et zoom entier (issue #1338).
Func Test_WindowLayoutRules()
    _Test_Section("WindowLayoutRules")

    ; --- Taille logique : zone cliente / zoom, arrondie au pixel superieur ----
    _eq(WindowLayoutRules_LogicalSize(1350, 1, 1350), 1350, "x1 : taille de base")
    _eq(WindowLayoutRules_LogicalSize(1600, 1, 1350), 1600, "x1 : fenetre elargie")
    _eq(WindowLayoutRules_LogicalSize(2700, 2, 1350), 1350, "x2 : taille de base doublee")
    _eq(WindowLayoutRules_LogicalSize(2801, 2, 1350), 1401, "x2 : pixel du jeu entame compte")
    _eq(WindowLayoutRules_LogicalSize(1000, 1, 1350), 1350, "jamais sous la taille de base")
    _eq(WindowLayoutRules_LogicalSize(1350, 0, 1350), 1350, "zoom nul ramene a 1")

    ; --- Zoom maximal selon l'ecran -------------------------------------------
    ; Base 1350 x 754, cadre 16 x 39.
    _eq(WindowLayoutRules_MaxZoom(1920, 1040, 16, 39, 1350, 754), 1, "1080p : x1 seulement")
    _eq(WindowLayoutRules_MaxZoom(2716, 1547, 16, 39, 1350, 754), 2, "x2 tient tout juste")
    _eq(WindowLayoutRules_MaxZoom(2715, 1547, 16, 39, 1350, 754), 1, "x2 manque d'un pixel en largeur")
    _eq(WindowLayoutRules_MaxZoom(2716, 1546, 16, 39, 1350, 754), 1, "x2 manque d'un pixel en hauteur")
    _eq(WindowLayoutRules_MaxZoom(5120, 2840, 16, 39, 1350, 754), 3, "5K : x3")
    _eq(WindowLayoutRules_MaxZoom(7680, 4280, 16, 39, 1350, 754), 3, "plafonne a x3")
    _eq(WindowLayoutRules_MaxZoom(800, 600, 16, 39, 1350, 754), 1, "ecran trop petit : x1 quand meme")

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

    ; --- Images des bords ------------------------------------------------------
    ; Zone plus etroite que l'image : centree (debordement egal des deux cotes).
    _eq(WindowLayoutRules_LeftBorderImageX(0, 170, 424), -127, "gauche : zone etroite, centree")
    _eq(WindowLayoutRules_RightBorderImageX(1179, 171, 386), 1072, "droite : zone etroite, centree")
    ; Zone exactement de la largeur de l'image : collee aux deux bords a la fois.
    _eq(WindowLayoutRules_LeftBorderImageX(0, 424, 424), 0, "gauche : zone egale a l'image")
    _eq(WindowLayoutRules_RightBorderImageX(1000, 386, 386), 1000, "droite : zone egale a l'image")
    ; Zone plus large : collee au bord exterieur.
    _eq(WindowLayoutRules_LeftBorderImageX(0, 600, 424), 0, "gauche : zone large, collee a gauche")
    _eq(WindowLayoutRules_RightBorderImageX(1500, 600, 386), 1714, "droite : zone large, collee a droite")
EndFunc
