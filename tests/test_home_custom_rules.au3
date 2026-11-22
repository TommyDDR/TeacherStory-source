#include-once
#include "..\src\HomeCustomRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Personnalisation de l'appartement fidele a l'original (issue #1378).
;
; Contrat teste, sur les tables de reference seedees :
;
;   1. LES PALIERS : missions par niveau relevees dans le jeu original (spec
;      #301) ; murs SdB (13) et murs exterieurs (14) au meme palier de 48.
;   2. LES FRAMES : chaque element ne propose que les frames du XML, dans son
;      ordre, au niveau qui les donne (mur chambre 1-7 puis 9, jamais 8 ; sol
;      chambre 1-3 ; canape 1-4).
;   3. LA COULEUR : ligne « > Couleur » seulement une fois colors atteint ;
;      canape (16) et murs exterieurs (14) compris.
;   4. LES FRAMES TEINTABLES : celles qui portent un `_colorize` dans le SWF.
;   5. LE DEFILEMENT ET LA TEINTE : frame suivante avec retour au debut, frame
;      hors liste ramenee a la premiere ; couleur memorisee non appliquee sur
;      une frame non teintable.
;   6. LES TEXTES : un texte par niveau ; a 48 missions, ceux des niveaux 13
;      et 14 s'affichent ensemble.
;   7. LE NUANCIER ET LA TEINTE (#1379) : palette HSV de l'original (30 x 4,
;      Math.round), coefficients de getColorizeMatrixFilter(c, 0.8, 0.2).
;   8. LA CAMERA DU MENU (#1380) : tweenScroll(4, 2) depuis centerScroll de
;      la maison, avec les Std.int de Iso.isoToScreenStatic.

Func Test_HomeCustomRules()
    _Test_Section("Personnalisation de l'appartement (#1378)")
    _Test_OpenSharedSeededDb()

    Local $aLevels = _Test_HomeCustom_Query("SELECT niveau, missions FROM home_levels ORDER BY niveau", 2)
    Local $aCustom = _Test_HomeCustom_Query("SELECT niveau, element, frame, couleur, texte FROM home_custom ORDER BY id", 5)
    Local $aColorable = _Test_HomeCustom_Query("SELECT element, frame FROM home_custom_frames", 2)

    ; --- 1. Paliers ---------------------------------------------------------
    _eq(UBound($aLevels), 30, "30 niveaux d'appartement")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 0), 1, "aucune mission : niveau 1")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 1), 2, "1 mission : niveau 2")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 47), 12, "47 missions : niveau 12")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 48), 14, "48 missions : niveaux 13 et 14 (mur SdB, murs exterieurs)")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 55), 15, "55 missions : niveau 15")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 223), 29, "223 missions : niveau 29")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 224), 30, "224 missions : niveau 30")
    _eq(HomeCustomRules_LevelForMissions($aLevels, 9999), 30, "au-dela : niveau 30")
    _eq(_Test_HomeCustom_Join(_Test_HomeCustom_Thresholds($aLevels)), _
            "0,1,3,5,8,11,15,19,24,29,35,41,48,48,55,63,71,80,89,99,109,120,131,143,155,168,181,195,209,224", _
            "paliers releves dans le jeu original")

    ; --- 2. Frames ----------------------------------------------------------
    _eq(_Test_HomeCustom_Frames($aCustom, "roomWall", 1), "1", "mur chambre niveau 1 : frame 1")
    _eq(_Test_HomeCustom_Frames($aCustom, "roomWall", 7), "1,2", "mur chambre niveau 6 : platre")
    _eq(_Test_HomeCustom_Frames($aCustom, "roomWall", 8), "1,2,3", "mur chambre niveau 8 : platre peint distinct")
    _eq(_Test_HomeCustom_Frames($aCustom, "roomWall", 30), "1,2,3,4,5,6,7,9", "mur chambre : jamais la frame 8")
    _eq(_Test_HomeCustom_Frames($aCustom, "roomGround", 30), "1,2,3,4", "sol chambre : 4 frames (parquet fonce ajoute)")
    _eq(_Test_HomeCustom_Frames($aCustom, "roomGround", 20), "1,2", "sol chambre niveau 20 : pas encore le plancher")
    _eq(_Test_HomeCustom_Frames($aCustom, "roomGround", 21), "1,2,3,4", "sol chambre niveau 21 : parquets clair et fonce ensemble")
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeys($aCustom, 21)), "CustUnlock_roomGround_2", "niveau 21 : un seul texte")
    _eq(_Test_HomeCustom_Frames($aCustom, "sofa", 24), "1,2,3", "canape niveau 24 : 3 frames")
    _eq(_Test_HomeCustom_Frames($aCustom, "sofa", 25), "1,2,3,4", "canape niveau 25 : une seule frame de plus")
    _eq(_Test_HomeCustom_Frames($aCustom, "bathWall", 12), "1", "mur SdB niveau 12 : rien")
    _eq(_Test_HomeCustom_Frames($aCustom, "bathWall", 13), "1,2", "mur SdB niveau 13")
    _eq(_Test_HomeCustom_Frames($aCustom, "base", 13), "1", "murs exterieurs niveau 13 : rien")
    _eq(_Test_HomeCustom_Frames($aCustom, "base", 14), "1,2", "murs exterieurs niveau 14")
    _eq(_Test_HomeCustom_Frames($aCustom, "desk", 30), "1", "bureau : frame 1 seule, jamais de ligne")

    ; --- 3. Couleur ---------------------------------------------------------
    _ok(Not HomeCustomRules_AllowColors($aCustom, "roomWall", 7), "mur chambre niveau 7 : pas de couleur")
    _ok(HomeCustomRules_AllowColors($aCustom, "roomWall", 8), "mur chambre niveau 8 : couleur")
    _ok(HomeCustomRules_AllowColors($aCustom, "roomGround", 5), "sol chambre niveau 5 : couleur")
    _ok(Not HomeCustomRules_AllowColors($aCustom, "sofa", 15), "canape niveau 15 : pas de couleur")
    _ok(HomeCustomRules_AllowColors($aCustom, "sofa", 16), "canape niveau 16 : couleur")
    _ok(Not HomeCustomRules_AllowColors($aCustom, "base", 13), "murs exterieurs niveau 13 : pas de couleur")
    _ok(HomeCustomRules_AllowColors($aCustom, "base", 14), "murs exterieurs niveau 14 : couleur")
    _ok(Not HomeCustomRules_AllowColors($aCustom, "bed", 30), "lit : jamais de couleur")

    ; --- 4. Frames teintables -----------------------------------------------
    _eq(_Test_HomeCustom_Colorable($aColorable, "roomWall", 9), "3,4,5,6,7,8", "mur chambre : frames 3 a 8 teintables")
    _eq(_Test_HomeCustom_Colorable($aColorable, "roomGround", 4), "2,3,4", "sol chambre : frames 2 a 4 teintables")
    _eq(_Test_HomeCustom_Colorable($aColorable, "bathGround", 3), "2", "sol SdB : frame 2 teintable")
    _eq(_Test_HomeCustom_Colorable($aColorable, "bathWall", 2), "2", "mur SdB : frame 2 teintable")
    _eq(_Test_HomeCustom_Colorable($aColorable, "base", 2), "2", "murs exterieurs : frame 2 teintable")
    _eq(_Test_HomeCustom_Colorable($aColorable, "sofa", 4), "3,4", "canape : frames 3 et 4 teintables")
    _eq(_Test_HomeCustom_Colorable($aColorable, "bed", 6), "", "lit : aucune frame teintable")

    ; --- 5. Defilement et teinte --------------------------------------------
    Local $aWall = HomeCustomRules_Frames($aCustom, "roomWall", 30)
    _eq(HomeCustomRules_NextFrame($aWall, 1), 2, "frame 1 -> 2")
    _eq(HomeCustomRules_NextFrame($aWall, 7), 9, "frame 7 -> 9 (8 sautee)")
    _eq(HomeCustomRules_NextFrame($aWall, 9), 1, "derniere -> premiere")
    _eq(HomeCustomRules_NextFrame($aWall, 8), 1, "frame hors liste -> premiere")
    _eq(HomeCustomRules_ValidFrame($aWall, 9), 9, "frame disponible gardee au chargement")
    _eq(HomeCustomRules_ValidFrame($aWall, 8), 1, "frame indisponible ramenee a 1")
    Local $aNone[0]
    _eq(HomeCustomRules_NextFrame($aNone, 3), 1, "aucune frame : 1")
    _eq(HomeCustomRules_AppliedColor(0x336699, True), 0x336699, "frame teintable : couleur appliquee")
    _eq(HomeCustomRules_AppliedColor(0x336699, False), -1, "frame non teintable : couleur retiree")
    _eq(HomeCustomRules_AppliedColor(-1, True), -1, "aucune couleur memorisee")

    ; --- 6. Textes ----------------------------------------------------------
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeys($aCustom, 13)), "CustUnlock_bathWall_1", "niveau 13 : texte du mur SdB")
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeys($aCustom, 14)), "CustUnlock_base_1", "niveau 14 : texte des murs exterieurs")
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeys($aCustom, 1)), "", "niveau 1 : aucun texte")
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeysAtMissions($aLevels, $aCustom, 48)), "CustUnlock_bathWall_1,CustUnlock_base_1", _
            "48 missions : textes des niveaux 13 et 14 ensemble")
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeysAtMissions($aLevels, $aCustom, 55)), "CustUnlock_roomWall_3", "55 missions : papier peint fleurs")
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeysAtMissions($aLevels, $aCustom, 54)), "", "54 n'est pas un palier")
    _eq(_Test_HomeCustom_Join(HomeCustomRules_TextKeysAtMissions($aLevels, $aCustom, 0)), "", "le niveau 1 n'annonce rien")
    Local $iLevelsWithText = 0
    For $iLevel = 2 To 30
        If UBound(HomeCustomRules_TextKeys($aCustom, $iLevel)) = 1 Then $iLevelsWithText += 1
    Next
    _eq($iLevelsWithText, 29, "un texte par niveau de 2 a 30")

    ; --- 7. Nuancier et teinte (#1379) --------------------------------------
    _eq(HomeCustomRules_FlashRound(0.5), 1, "Math.round : 0.5 -> 1")
    _eq(HomeCustomRules_FlashRound(2.5), 3, "Math.round : 2.5 -> 3")
    _eq(HomeCustomRules_FlashRound(-0.5), 0, "Math.round : -0.5 -> 0")
    _eq(HomeCustomRules_HsvToRgb(0.3, 0, 0.6), 0x999999, "HSV sans saturation : gris de valeur v")

    Local $aPalette = HomeCustomRules_PaletteColors()
    _eq(UBound($aPalette), 120, "120 couleurs : 30 teintes x 4 valeurs")
    _eq(Hex($aPalette[0], 6), "991F1F", "1re case : h 0, s 0.8, v 0.6")
    _eq(Hex($aPalette[7], 6), "68991F", "case 8 : h 7/30 (secteur 1)")
    _eq(Hex($aPalette[10], 6), "1F991F", "case 11 : h 1/3 (vert)")
    _eq(Hex($aPalette[15], 6), "1F9999", "case 16 : h 1/2 (cyan)")
    _eq(Hex($aPalette[30], 6), "731717", "2e rangee : v 0.45")
    _eq(Hex($aPalette[119], 6), "26080E", "derniere case : h 29/30, v 0.15")
    Local $bAllPositive = True
    For $i = 0 To UBound($aPalette) - 1
        If $aPalette[$i] <= 0 Then $bAllPositive = False
    Next
    _ok($bAllPositive, "aucune couleur de la palette ne vaut 0 (reserve au retrait)")

    Local $aCoefs = HomeCustomRules_ColorizeCoefs(0xFF8000)
    _ok(Abs($aCoefs[0] - 0.8) < 1e-9, "teinte : r = 0.8 x 255/255")
    _ok(Abs($aCoefs[1] - 0.8 * 128 / 255) < 1e-9, "teinte : g = 0.8 x 128/255")
    _ok(Abs($aCoefs[2]) < 1e-9, "teinte : b = 0")
    _eq($HCR_COLORIZE_RATIO_OLD, 0.2, "teinte : 20 % de la texture conservee")

    ; --- 8. Camera du menu ---------------------------------------------------
    Local $iSx = 0, $iSy = 0
    HomeCustomRules_ScrollToScreen(2.2, 2.6, $iSx, $iSy)
    _eq($iSx & "," & $iSy, "148,3", "scroll centre de la maison : decor a (148, 3)")
    HomeCustomRules_ScrollToScreen(4, 2, $iSx, $iSy)
    _eq($iSx & "," & $iSy, "115,-5", "scroll du menu (4, 2) : decor a (115, -5)")
    Local $iDx = 0, $iDy = 0
    HomeCustomRules_MenuScrollOffset($iDx, $iDy)
    _eq($iDx & "," & $iDy, "33,8", "menu ouvert : camera decalee de (33, 8)")
EndFunc

; Requete -> tableau 2D [n][$iCols].
Func _Test_HomeCustom_Query($sSql, $iCols)
    Local $aRes, $iRows, $iColsOut
    Local $aOut[0][$iCols]
    If _SQLite_GetTable2d($g_hSaveDb, $sSql, $aRes, $iRows, $iColsOut) <> $SQLITE_OK Then Return $aOut
    ReDim $aOut[$iRows][$iCols]
    For $i = 1 To $iRows
        For $c = 0 To $iCols - 1
            $aOut[$i - 1][$c] = $aRes[$i][$c]
        Next
    Next
    Return $aOut
EndFunc

Func _Test_HomeCustom_Thresholds(ByRef $aLevels)
    Local $aOut[UBound($aLevels)]
    For $i = 0 To UBound($aLevels) - 1
        $aOut[$i] = $aLevels[$i][$HCR_LEVEL_MISSIONS]
    Next
    Return $aOut
EndFunc

Func _Test_HomeCustom_Frames(ByRef $aCustom, $sElement, $iLevel)
    Return _Test_HomeCustom_Join(HomeCustomRules_Frames($aCustom, $sElement, $iLevel))
EndFunc

Func _Test_HomeCustom_Colorable(ByRef $aColorable, $sElement, $iMaxFrame)
    Local $aFrames[0]
    For $f = 1 To $iMaxFrame
        If HomeCustomRules_IsColorable($aColorable, $sElement, $f) Then
            ReDim $aFrames[UBound($aFrames) + 1]
            $aFrames[UBound($aFrames) - 1] = $f
        EndIf
    Next
    Return _Test_HomeCustom_Join($aFrames)
EndFunc

Func _Test_HomeCustom_Join($aValues)
    Local $sOut = ""
    For $i = 0 To UBound($aValues) - 1
        If $i > 0 Then $sOut &= ","
        $sOut &= $aValues[$i]
    Next
    Return $sOut
EndFunc
