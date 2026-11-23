#include-once
#include "..\src\WindowLayoutRules.au3"
#include "_assert.au3"

; Fenetre redimensionnable et zoom de la zone de jeu (issue #1338).
Func Test_WindowLayoutRules()
    _Test_Section("WindowLayoutRules")

    ; --- Taille complete : base + ce que gagne la zone de jeu (714 x 492) ------
    _eq(WindowLayoutRules_FullSize(1350, 714, 1), 1350, "x1 : largeur de base")
    _eq(WindowLayoutRules_FullSize(1350, 714, 2), 2064, "x2 : la zone gagne 714 px")
    _eq(WindowLayoutRules_FullSize(1350, 714, 3), 2778, "x3 : la zone gagne 2 x 714 px")
    _eq(WindowLayoutRules_FullSize(754, 492, 2), 1246, "x2 : hauteur")
    _eq(WindowLayoutRules_FullSize(754, 492, 0), 754, "zoom nul ramene a 1")

    ; --- Fenetre minimale : base ou vue encadree agrandie (714 x 424) -----------
    _eq(WindowLayoutRules_MinClientSize(1350, 714, 1), 1350, "x1 : largeur de base")
    _eq(WindowLayoutRules_MinClientSize(754, 424, 1), 754, "x1 : hauteur de base")
    _eq(WindowLayoutRules_MinClientSize(1350, 714, 2), 1428, "x2 : largeur de la vue encadree")
    _eq(WindowLayoutRules_MinClientSize(754, 424, 2), 848, "x2 : hauteur de la vue encadree")
    _eq(WindowLayoutRules_MinClientSize(1350, 714, 3), 2142, "x3 : largeur de la vue encadree")
    _eq(WindowLayoutRules_MinClientSize(754, 424, 3), 1272, "x3 : hauteur de la vue encadree")
    _eq(WindowLayoutRules_MinClientSize(1350, 714, 0), 1350, "zoom nul ramene a 1")

    ; --- Fenetre prise au changement de zoom -------------------------------------
    _eq(WindowLayoutRules_PreferredClientSize(2064, 1428, 2544), 2064, "l'ecran loge tout : taille complete")
    _eq(WindowLayoutRules_PreferredClientSize(2064, 1428, 1904), 1904, "sinon la zone de travail")
    _eq(WindowLayoutRules_PreferredClientSize(1350, 1350, 1264), 1350, "jamais sous le minimum")

    ; --- Taille logique : la zone cliente, ou le contenu qui defile -------------
    _eq(WindowLayoutRules_LogicalSize(1600, 1350), 1600, "fenetre elargie")
    _eq(WindowLayoutRules_LogicalSize(1000, 1350), 1350, "fenetre plus petite : contenu entier")
    _eq(WindowLayoutRules_LogicalSize(1350, 1350), 1350, "fenetre a la taille du contenu")
    _eq(WindowLayoutRules_LogicalSize(1113, 1246, 1305), 1305, "etendu pour centrer la vue")
    _eq(WindowLayoutRules_LogicalSize(848, 1246, 1172), 1246, "centrage deja atteint")
    _eq(WindowLayoutRules_LogicalSize(1300, 1246, 1400), 1300, "le contenu tient : pas d'etendue")

    ; --- Zoom maximal selon l'ecran (cadre 16 x 39, barre des taches 48) --------
    _eq(WindowLayoutRules_MaxZoom(1920, 1032, 16, 39, 714, 424), 2, "1920 x 1080 : x2")
    _eq(WindowLayoutRules_MaxZoom(1680, 1002, 16, 39, 714, 424), 2, "1680 x 1050 : x2")
    _eq(WindowLayoutRules_MaxZoom(1444, 887, 16, 39, 714, 424), 2, "x2 tient tout juste")
    _eq(WindowLayoutRules_MaxZoom(1443, 887, 16, 39, 714, 424), 1, "x2 manque d'un pixel en largeur")
    _eq(WindowLayoutRules_MaxZoom(1444, 886, 16, 39, 714, 424), 1, "x2 manque d'un pixel en hauteur")
    _eq(WindowLayoutRules_MaxZoom(2560, 1392, 16, 39, 714, 424), 3, "2560 x 1440 : x3")
    _eq(WindowLayoutRules_MaxZoom(2158, 1311, 16, 39, 714, 424), 3, "x3 tient tout juste")
    _eq(WindowLayoutRules_MaxZoom(2157, 1311, 16, 39, 714, 424), 2, "x3 manque d'un pixel en largeur")
    _eq(WindowLayoutRules_MaxZoom(2158, 1310, 16, 39, 714, 424), 2, "x3 manque d'un pixel en hauteur")
    _eq(WindowLayoutRules_MaxZoom(7680, 4280, 16, 39, 714, 424), 3, "plafonne a x3")
    _eq(WindowLayoutRules_MaxZoom(800, 600, 16, 39, 714, 424), 1, "ecran trop petit : x1 quand meme")

    ; --- Defilement : bornes, centrage, cible montree ----------------------------
    _eq(WindowLayoutRules_MaxScroll(1350, 1350), 0, "contenu a la taille de la fenetre : rien a defiler")
    _eq(WindowLayoutRules_MaxScroll(1350, 1600), 0, "fenetre plus grande : rien a defiler")
    _eq(WindowLayoutRules_MaxScroll(1246, 848), 398, "depassement du contenu")
    _eq(WindowLayoutRules_ClampScroll(-5, 398), 0, "pas avant le debut")
    _eq(WindowLayoutRules_ClampScroll(500, 398), 398, "pas apres la fin")
    _eq(WindowLayoutRules_ClampScroll(120.7, 398), 120, "position entiere")
    ; x2 en 1428 x 848 : vue encadree de 1428 x 848 en (280, 324).
    _eq(WindowLayoutRules_CenterScroll(280, 1428, 1428, 295), 280, "vue de la largeur de la fenetre : calee dessus")
    _eq(WindowLayoutRules_CenterScroll(324, 848, 848, 398), 324, "vue de la hauteur de la fenetre : calee dessus")
    _eq(WindowLayoutRules_CenterScroll(324, 848, 993, 253), 251, "1080p : vue centree (moitie de pixel en dessous)")
    _eq(WindowLayoutRules_CenterScroll(324, 848, 1113, 192), 191, "1200 de haut : vue centree grace a l'etendue")
    _eq(WindowLayoutRules_CenterScroll(100, 50, 800, 300), 0, "centrage avant le debut : borne")
    _eq(WindowLayoutRules_ScrollToShow(100, 150, 50, 400, 600), 100, "deja visible : rien ne bouge")
    _eq(WindowLayoutRules_ScrollToShow(100, 60, 50, 400, 600), 60, "avant la fenetre : son debut")
    _eq(WindowLayoutRules_ScrollToShow(100, 480, 50, 400, 600), 130, "apres la fenetre : sa fin")
    _eq(WindowLayoutRules_ScrollToShow(100, 200, 500, 400, 600), 200, "plus grand que la fenetre : son debut")
    _eq(WindowLayoutRules_ScrollToShow(100, 980, 50, 400, 600), 600, "borne au defilement maximal")
    _eq(WindowLayoutRules_ScrollToShow(0, 900, 50, 400, 0), 0, "rien a defiler")

    ; --- Colonne qui accompagne le defilement ------------------------------------
    ; x2 : colonne de 482 en 188, cadre en 324, bas utile de la feuille en 1187.
    _eq(WindowLayoutRules_ColumnMaxOffset(188, 482, 324, 1187), 136, "colonne : butee au haut du cadre")
    _eq(WindowLayoutRules_ColumnMaxOffset(188, 482, 256, 707), 37, "colonne : butee au bas de la feuille")
    _eq(WindowLayoutRules_ColumnMaxOffset(188, 560, 256, 707), 0, "colonne plus haute que la place : immobile")
    _eq(WindowLayoutRules_ColumnMaxOffset(188, 482, 188, 1187), 0, "cadre a la hauteur de la colonne : immobile")
    _eq(WindowLayoutRules_ColumnOffset(0, 188, 136), 0, "colonne visible : en place")
    _eq(WindowLayoutRules_ColumnOffset(188, 188, 136), 0, "haut de la colonne au bord de la fenetre : en place")
    _eq(WindowLayoutRules_ColumnOffset(189, 188, 136), 1, "un pixel de plus : elle descend d'un pixel")
    _eq(WindowLayoutRules_ColumnOffset(324, 188, 136), 136, "butee atteinte")
    _eq(WindowLayoutRules_ColumnOffset(398, 188, 136), 136, "au-dela : elle ne descend plus")
    _eq(WindowLayoutRules_ColumnOffset(398, 188, 0), 0, "pas de course : immobile")

    ; --- Barres de defilement ------------------------------------------------------
    _eq(WindowLayoutRules_BarThumbSize(848, 0, 28), 848, "rien a defiler : curseur plein")
    _eq(WindowLayoutRules_BarThumbSize(848, 398, 28), 577, "curseur a l'echelle de la partie visible")
    _eq(WindowLayoutRules_BarThumbSize(400, 100000, 28), 28, "curseur minimal")
    _eq(WindowLayoutRules_BarThumbSize(20, 100000, 28), 20, "piste plus courte que le curseur minimal")
    _eq(WindowLayoutRules_BarThumbSize(0, 100, 28), 0, "piste vide")
    _eq(WindowLayoutRules_BarThumbOffset(848, 577, 0, 398), 0, "debut : curseur en haut")
    _eq(WindowLayoutRules_BarThumbOffset(848, 577, 398, 398), 271, "fin : curseur en bas")
    _eq(WindowLayoutRules_BarThumbOffset(848, 848, 10, 0), 0, "rien a defiler : curseur immobile")
    _eq(WindowLayoutRules_BarScrollFromThumb(848, 577, 271, 398), 398, "curseur en bas : fin")
    _eq(WindowLayoutRules_BarScrollFromThumb(848, 577, 300, 398), 398, "curseur tire trop loin : borne")
    _eq(WindowLayoutRules_BarScrollFromThumb(848, 577, -10, 398), 0, "curseur tire avant le debut : borne")
    _eq(WindowLayoutRules_BarScrollFromThumb(848, 577, 100, 398), 147, "curseur au tiers")
    _eq(WindowLayoutRules_BarScrollFromThumb(100, 100, 10, 0), 0, "rien a defiler")

    ; --- Partie visible d'une zone agrandie (infobulles) -------------------------
    Local $iStart = 0, $iEnd = 0
    WindowLayoutRules_VisibleSpan(0, 2000, 314, 2, 680, $iStart, $iEnd)
    _eq($iStart & "," & $iEnd, "0,680", "vue entiere visible")
    WindowLayoutRules_VisibleSpan(415, 1000, 314, 2, 680, $iStart, $iEnd)
    _eq($iStart & "," & $iEnd, "51,550", "vue coupee des deux cotes, pixels entames exclus")
    WindowLayoutRules_VisibleSpan(3000, 500, 314, 2, 680, $iStart, $iEnd)
    _eq($iStart & "," & $iEnd, "0,680", "vue hors de la fenetre : toute la zone")
    WindowLayoutRules_VisibleSpan(100, 500, 0, 1, 1350, $iStart, $iEnd)
    _eq($iStart & "," & $iEnd, "100,600", "x1 : la fenetre")

    ; --- Infobulle ramenee dans la partie visible ---------------------------------
    _eq(WindowLayoutRules_ClampToSpan(200, 100, 50, 550), 200, "tient : position gardee")
    _eq(WindowLayoutRules_ClampToSpan(500, 100, 50, 550), 450, "deborde a la fin : ramenee")
    _eq(WindowLayoutRules_ClampToSpan(10, 100, 50, 550), 50, "deborde au debut : ramenee")
    _eq(WindowLayoutRules_ClampToSpan(10, 900, 50, 550), 50, "trop grande : collee au debut")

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

    ; --- Feuille des ecrans plein ecran, entierement agrandie (979 px) -----------
    _eq(WindowLayoutRules_FullSize(1009, 979, 2), 1988, "x2 : la feuille gagne 979 px")
    _eq(WindowLayoutRules_FullSize(1009, 979, 3), 2967, "x3 : la feuille gagne 2 x 979 px")

    ; --- Ecrans resserres a la largeur de la fenetre (issue #1452) ---------------
    _eq(WindowLayoutRules_TightSize(400, 340, 500), 400, "assez de place : taille normale")
    _eq(WindowLayoutRules_TightSize(400, 340, 400), 400, "juste la place : taille normale")
    _eq(WindowLayoutRules_TightSize(400, 340, 370), 370, "resserree a la place")
    _eq(WindowLayoutRules_TightSize(400, 340, 100), 340, "jamais sous le plancher")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 1, 1350), 979, "x1 : largeur normale")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 2, 1988), 979, "x2 : la feuille entiere tient tout juste")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 2, 1904), 937, "x2 sur 1920 x 1080 : feuille de 1904 px")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 2, 1905), 937, "demi-pixel perdu")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 2, 1428), 699, "x2, fenetre minimale : le plancher tient")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 3, 2142), 704, "x3, fenetre minimale : au-dessus du plancher")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 2, 1000), 699, "plus petit : plancher, l'ecran defile")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 2, 0), 979, "sans limite : largeur normale")
    _eq(WindowLayoutRules_TightZone(979, 699, 30, 0, 800), 770, "zoom nul ramene a 1")
    ; La taille logique prise au plancher redonne la meme zone.
    _eq(WindowLayoutRules_TightZone(714, 683, 295, 2, 295 + 2 * 683), 683, "largeur du plancher : meme zone")
    _eq(WindowLayoutRules_TightZone(714, 683, 295, 2, 1664), 684, "Chez soi en x2 sur 1680 : tient sans defiler")
    _eq(WindowLayoutRules_TightColumn(320, 296, 797, 797, 699), 320, "bloc a sa largeur normale")
    _eq(WindowLayoutRules_TightColumn(320, 296, 900, 797, 699), 320, "bloc plus large : taille normale")
    _eq(WindowLayoutRules_TightColumn(320, 296, 699, 797, 699), 296, "bloc a son plancher")
    _eq(WindowLayoutRules_TightColumn(320, 296, 500, 797, 699), 296, "bloc plus etroit : plancher")
    _eq(WindowLayoutRules_TightColumn(320, 296, 748, 797, 699), 308, "a mi-chemin")
    ; Carte du choix de mission : tableau, deux ecarts, objectifs et bouton tiennent
    ; dans la carte a toute largeur.
    Local $iOverflows = 0
    For $iW = 690 To 810
        Local $iCard = ($iW < 699 ? 699 : $iW)
        Local $iSum = 24 + WindowLayoutRules_TightColumn(320, 296, $iW, 797, 699) + 205 + _
                WindowLayoutRules_TightColumn(200, 150, $iW, 797, 699) + 2 * WindowLayoutRules_TightColumn(24, 12, $iW, 797, 699)
        If $iSum > $iCard Then $iOverflows += 1
    Next
    _eq($iOverflows, 0, "les colonnes tiennent toujours dans la carte")
EndFunc
