#include-once
#include "Ranking.au3"
#include "CareerStats.au3"

; ============================================================================
; Ecran « Classement » (issue #1264)
; ----------------------------------------------------------------------------
; Ouvert par le bouton « Classement » du bandeau superieur et au bout de la
; marche de James vers le tableau de liege de la salle des profs. Meme cadre que
; l'ecran « Chez soi » : page papier defilante, bloc XP dans la colonne de gauche,
; bandeau en overlay, cache plein ecran reconstruit seulement quand sa cle change.
; Trois onglets :
;   - Professeur du mois : James et ses collegues, sprite devant la place et le
;     score de la periode en cours ;
;   - Records personnels ;
;   - Tableau d'honneur : premiers de la classe et pires cancres.
; Lecture seule : les donnees viennent de Ranking.au3, relues a l'ouverture.
; ============================================================================

Global Enum $RANKING_TAB_TEACHERS = 0, $RANKING_TAB_RECORDS, $RANKING_TAB_HONOR, $RANKING_TAB_COUNT

Global Const $RANKING_TAB_H = 30
; Pas d'un cran de molette, en x1 (multiplie par le zoom de la page, #1407).
Global Const $RANKING_WHEEL_STEP = 48
Global Const $RANKING_TAB_GAP = 8
Global Const $RANKING_BOX_PAD = 10
Global Const $RANKING_EXTRA_BOTTOM_SCROLL = 100
; Colonne de contenu resserree (issue #1452) : largeur plancher, et largeur
; interieure d'un onglet, normale et plancher.
Global Const $RANKING_MAIN_MIN_W = $OUT_UI_PAGE_SIDE_MIN_W - $OUT_UI_SIDE_MAIN_OFFSET
Global Const $RANKING_INNER_W = $GAME_VIEW_WIDTH - (2 * $RANKING_BOX_PAD)
Global Const $RANKING_INNER_MIN_W = $RANKING_MAIN_MIN_W - (2 * $RANKING_BOX_PAD)
; Colonne « titres » d'un professeur, normale et plancher.
Global Const $RANKING_TITLES_W = 120
Global Const $RANKING_TITLES_MIN_W = 76
; Tableau d'honneur : colonnes du caractere et de la classe, normales et plancher.
Global Const $RANKING_HONOR_CHARACTER_X = 260
Global Const $RANKING_HONOR_CHARACTER_MIN_X = 224
Global Const $RANKING_HONOR_CLASS_X = 450
Global Const $RANKING_HONOR_CLASS_MIN_X = 380
; Lignes de l'onglet « Professeur du mois ».
Global Const $RANKING_ROW_H = 50
Global Const $RANKING_ROW_GAP = 4
Global Const $RANKING_PORTRAIT = 40
; Tableau final du mois precedent (issue #1319).
Global Const $RANKING_LAST_MONTH_GAP = 16
Global Const $RANKING_LAST_MONTH_TITLE_H = 24
Global Const $RANKING_LAST_MONTH_LINE_H = 20
; Lignes des records et du tableau d'honneur.
Global Const $RANKING_LINE_H = 24
Global Const $RANKING_SECTION_TITLE_H = 22
Global Const $RANKING_SECTION_GAP = 14
; Texte d'introduction des onglets.
Global Const $RANKING_INTRO_FONT = 10
Global Const $RANKING_INTRO_LINE_H = 18
Global Const $RANKING_INTRO_GAP = 10
; Encart « Professeur du mois » de la colonne de gauche.
Global Const $RANKING_SIDE_PAD = 10
Global Const $RANKING_SIDE_LINE_H = 18
Global Const $RANKING_SIDE_GAP = 18

; Fonds des deux premieres places (site de l'original, rank_bg_*.png).
Global Const $RANKING_BG_GOLD_PATH = "assets/images/www/ranking/rank_bg_gold.png"
Global Const $RANKING_BG_SILVER_PATH = "assets/images/www/ranking/rank_bg_silver.png"

; Dernier onglet ouvert (app_settings).
Global Const $RANKING_SETTING_TAB = "ranking_tab"

Global $g_bRankingScreenActive = False
Global $g_iRankingTab = $RANKING_TAB_TEACHERS
Global $g_aRankingTabRects[$RANKING_TAB_COUNT][4]
Global $g_iRankingScrollY = 0
Global $g_iRankingMaxScrollY = 0
; Images chargees a l'ouverture : sprite de chaque ligne de $g_aRankingTeachers
; (0 pour James, dessine depuis $ASSET_WWW_ICON_JAMES_HEAD), fonds or et argent.
Global $g_aRankingImages[0]
Global $g_hRankingBgGold = 0
Global $g_hRankingBgSilver = 0
; Tableau d'honneur relu a l'ouverture (prenom, nom, caractere, classe, note).
Global $g_aRankingHonorBest[0][5]
Global $g_aRankingHonorWorst[0][5]
; Cache de rendu plein ecran (cf. ChezSoi_Render).
Global $g_hRankingPageCache = 0
Global $g_hRankingPageCacheGfx = 0
Global $g_sRankingCacheKey = ""
; Bas de page (et bas de la partie agrandie) memoise pour la cle
; $g_sRankingBottomKey, onglet et zoom ("" : a mesurer).
Global $g_iRankingBottom = 0
Global $g_sRankingBottomKey = ""
Global $g_iRankingZoneBottom = 0
Global $g_iRankingCacheW = 0
Global $g_iRankingCacheH = 0

Func RankingScreen_IsActive()
    Return $g_bRankingScreenActive
EndFunc

; Ouvre l'ecran (en quittant les autres ecrans hors-jeu).
Func RankingScreen_Enter()
    ChezSoi_Exit()
    GrandesVacances_Exit()
    ForumScreen_Exit()
    If $g_bRankingScreenActive Then Return
    Ranking_LoadRecords()
    Ranking_LoadHonorRoll($g_aRankingHonorBest, $g_aRankingHonorWorst)
    RankingScreen_LoadImages()
    Local $iTab = Int(Save_GetSetting($RANKING_SETTING_TAB, String($RANKING_TAB_TEACHERS)))
    If $iTab < 0 Or $iTab >= $RANKING_TAB_COUNT Then $iTab = $RANKING_TAB_TEACHERS
    $g_iRankingTab = $iTab
    $g_iRankingScrollY = 0
    $g_sRankingCacheKey = ""
    $g_sRankingBottomKey = ""
    $g_bRankingScreenActive = True
EndFunc

Func RankingScreen_Exit()
    If Not $g_bRankingScreenActive Then Return
    $g_bRankingScreenActive = False
    RankingScreen_Dispose()
EndFunc

; Step CALL de la marche vers le tableau de liege (StaffRoom_StartRankingBoardWalk).
Func RankingScreen_OpenFromBoard($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    RankingScreen_Enter()
EndFunc

Func RankingScreen_SetTab($iTab)
    If $g_iRankingTab = $iTab Then Return
    $g_iRankingTab = $iTab
    $g_iRankingScrollY = 0
    Save_SetSetting($RANKING_SETTING_TAB, $iTab)
EndFunc

Func RankingScreen_LoadImages()
    RankingScreen_DisposeImages()
    Local $iCount = Ranking_GetTeacherCount()
    ReDim $g_aRankingImages[$iCount]
    For $i = 0 To $iCount - 1
        $g_aRankingImages[$i] = 0
        If String($g_aRankingTeachers[$i][$RANKING_T_SPRITE]) <> "" And String($g_aRankingTeachers[$i][$RANKING_T_CHARACTER]) = "" Then
            $g_aRankingImages[$i] = Render_LoadImage($g_aRankingTeachers[$i][$RANKING_T_SPRITE])
        EndIf
    Next
    $g_hRankingBgGold = Render_LoadImage($RANKING_BG_GOLD_PATH)
    $g_hRankingBgSilver = Render_LoadImage($RANKING_BG_SILVER_PATH)
    Render_RegisterDisposer("RankingScreen_Dispose")
EndFunc

Func RankingScreen_DisposeImages()
    For $i = 0 To UBound($g_aRankingImages) - 1
        If $g_aRankingImages[$i] <> 0 Then _GDIPlus_ImageDispose($g_aRankingImages[$i])
        $g_aRankingImages[$i] = 0
    Next
    ReDim $g_aRankingImages[0]
    If $g_hRankingBgGold <> 0 Then _GDIPlus_ImageDispose($g_hRankingBgGold)
    If $g_hRankingBgSilver <> 0 Then _GDIPlus_ImageDispose($g_hRankingBgSilver)
    $g_hRankingBgGold = 0
    $g_hRankingBgSilver = 0
EndFunc

; Images et cache de page (sortie de l'ecran, arret du jeu).
Func RankingScreen_Dispose()
    RankingScreen_DisposeImages()
    RankingScreen_DisposePageCache()
EndFunc

Func RankingScreen_DisposePageCache()
    If $g_hRankingPageCacheGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hRankingPageCacheGfx)
    If $g_hRankingPageCache <> 0 Then _GDIPlus_BitmapDispose($g_hRankingPageCache)
    $g_hRankingPageCacheGfx = 0
    $g_hRankingPageCache = 0
    $g_iRankingCacheW = 0
    $g_iRankingCacheH = 0
    $g_sRankingCacheKey = ""
EndFunc

;--- Mise en page -------------------------------------------------------------

; Colonne de contenu : a droite de la colonne de gauche, largeur de la zone de
; jeu (meme grille que « Chez soi »), resserree avec la zone agrandie (issue #1452).
Func RankingScreen_GetLayout(ByRef $iSideX, ByRef $iSideW, ByRef $iMainX, ByRef $iMainW, ByRef $iBaseY)
    $iSideX = $OUT_UI_LEFT_X
    $iSideW = $OUT_UI_LEFT_W
    $iMainX = $OUT_UI_ORIGIN_X + $OUT_UI_LEFT_REGION_W + $OUT_UI_SIDE_MAIN_OFFSET
    $iMainW = $GAME_VIEW_WIDTH
    If ZoomedPage_GetZoneW() > 0 Then $iMainW = WindowLayoutRules_TightSize($GAME_VIEW_WIDTH, $RANKING_MAIN_MIN_W, _
            ZoomedPage_GetZoneW() - $OUT_UI_SIDE_MAIN_OFFSET)
    $iBaseY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
EndFunc

Func RankingScreen_GetTabsY($iBaseY)
    Return $iBaseY + 24
EndFunc

Func RankingScreen_GetContentY($iTabsY)
    Return $iTabsY + $RANKING_TAB_H + $RANKING_BOX_PAD
EndFunc

; Bas (coordonnees de base, x1) de la colonne de contenu, partie agrandie par
; le zoom de la fenetre (issue #1340).
Func RankingScreen_GetZoneBottom($hGfx)
    Local $iSideX, $iSideW, $iMainX, $iMainW, $iBaseY
    RankingScreen_GetLayout($iSideX, $iSideW, $iMainX, $iMainW, $iBaseY)
    Local $iContentY = RankingScreen_GetContentY(RankingScreen_GetTabsY($iBaseY))
    Local $iContentH = RankingScreen_LayoutTab($hGfx, $iMainX + $RANKING_BOX_PAD, $iContentY, $iMainW - (2 * $RANKING_BOX_PAD), False)
    Return $iContentY + $iContentH + $RANKING_BOX_PAD + 16
EndFunc

; Bas de page (coordonnees page) : le plus bas de la colonne de gauche et de
; l'onglet actif (agrandi).
Func RankingScreen_GetContentBottom($iZoneBottom)
    Local $iSideX, $iSideW, $iMainX, $iMainW, $iBaseY
    RankingScreen_GetLayout($iSideX, $iSideW, $iMainX, $iMainW, $iBaseY)
    Local $iBottom = ZoomedPage_ToPageY($iZoneBottom)
    Local $iSideBottom = RankingScreen_GetSideBlockY($iBaseY) + RankingScreen_GetSideBlockHeight() + 16
    If $iSideBottom > $iBottom Then $iBottom = $iSideBottom
    Return $iBottom
EndFunc

;--- Rendu --------------------------------------------------------------------

Func RankingScreen_Render()
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    Local $iSideX, $iSideW, $iMainX, $iMainW, $iBaseY
    RankingScreen_GetLayout($iSideX, $iSideW, $iMainX, $iMainW, $iBaseY)

    ; Mesure memoisee par onglet : les donnees ne changent pas ecran ouvert, et la
    ; mesure enroule du texte (trop cher a refaire a chaque image).
    ; Le zoom et la largeur de la fenetre changent la hauteur de page (issues #1340,
    ; #1452).
    Local $sBottomKey = $g_iRankingTab & "|z" & ZoomedPage_GetZoom() & "w" & ZoomedPage_GetZoneW()
    If $g_sRankingBottomKey <> $sBottomKey Then
        $g_iRankingZoneBottom = RankingScreen_GetZoneBottom($hGfx)
        $g_iRankingBottom = RankingScreen_GetContentBottom($g_iRankingZoneBottom)
        $g_sRankingBottomKey = $sBottomKey
    EndIf
    Local $iContentBottom = $g_iRankingBottom
    Local $iPageH = $iContentBottom + $RANKING_EXTRA_BOTTOM_SCROLL
    If $iPageH < $iLogicalH Then $iPageH = $iLogicalH
    $g_iRankingMaxScrollY = $iPageH - $iLogicalH
    If $g_iRankingMaxScrollY < 0 Then $g_iRankingMaxScrollY = 0
    RankingScreen_ClampScroll()

    RankingScreen_EnsurePageCache($iLogicalW, $iLogicalH)
    Local $sKey = RankingScreen_BuildCacheKey()
    If $g_hRankingPageCache <> 0 And $sKey == $g_sRankingCacheKey Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hRankingPageCache, 0, 0, $iLogicalW, $iLogicalH)
        RenderOutGameUi_DrawTopBar($hGfx, -$g_iRankingScrollY)
        Return
    EndIf

    Local $hDst = ($g_hRankingPageCacheGfx <> 0) ? $g_hRankingPageCacheGfx : $hGfx
    _GDIPlus_GraphicsClear($hDst, $BG_COLOR)
    RenderOutGameUi_DrawBackground($hDst)

    ; Page defilante : bitmap en x1, dessin direct decale du defilement en zoom
    ; (issue #1340).
    Local $hPageGfx = ZoomedPage_BeginPage($hDst, $iPageH, $g_iRankingScrollY)
    If $hPageGfx = 0 Then Return

    RenderOutGameUi_DrawSheet($hPageGfx, $OUT_UI_PAPER_Y, $iContentBottom - $OUT_UI_PAPER_Y)

    ; Colonne de gauche : bloc XP (zones de survol partagees) et encart du mois.
    RenderOutGameUi_DrawTopStatus($hPageGfx)
    RankingScreen_DrawSideBlock($hPageGfx, $iSideX, RankingScreen_GetSideBlockY($iBaseY), $iSideW)

    ; Colonne de contenu : agrandie par le zoom de la fenetre (issue #1340).
    Local $hZoneGfx = ZoomedPage_BeginZone($hPageGfx, $iBaseY, $g_iRankingZoneBottom, $g_iRankingScrollY, True)
    RenderOutGameUi_DrawTextFit($hZoneGfx, L10n_Get("Ranking_Title"), $iMainX, $iBaseY, 13, $SKILL_CHOICE_TEXT_COLOR, True, $iMainW, 20)
    Local $iTabsY = RankingScreen_GetTabsY($iBaseY)
    Local $iContentY = RankingScreen_GetContentY($iTabsY)
    Local $iInnerX = $iMainX + $RANKING_BOX_PAD
    Local $iInnerW = $iMainW - (2 * $RANKING_BOX_PAD)
    Local $iContentH = RankingScreen_LayoutTab($hZoneGfx, $iInnerX, $iContentY, $iInnerW, False)
    RankingScreen_DrawTabs($hZoneGfx, $iMainX, $iTabsY, $iMainW, $iContentH)
    RankingScreen_LayoutTab($hZoneGfx, $iInnerX, $iContentY, $iInnerW, True)
    ZoomedPage_EndZone($hPageGfx)

    ZoomedPage_EndPage($hDst)

    ; Onglets de la partie agrandie : coordonnees de base -> page (issue #1340).
    ZoomedPage_ScaleRectCols($g_aRankingTabRects, 0, 1, 2, 3)

    ; Zones cliquables / survolables : coordonnees page -> ecran.
    For $i = 0 To $RANKING_TAB_COUNT - 1
        $g_aRankingTabRects[$i][1] = Int($g_aRankingTabRects[$i][1]) - $g_iRankingScrollY
    Next
    $g_iOutUiXpRectY = Int($g_iOutUiXpRectY) - $g_iRankingScrollY
    $g_iOutUiGradeRectY = Int($g_iOutUiGradeRectY) - $g_iRankingScrollY

    $g_sRankingCacheKey = $sKey
    If $g_hRankingPageCache <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hRankingPageCache, 0, 0, $iLogicalW, $iLogicalH)
    EndIf
    RenderOutGameUi_DrawTopBar($hGfx, -$g_iRankingScrollY)
EndFunc

; Popups de survol du bloc XP, hors cache (comme ChezSoi_DrawXpPopup).
Func RankingScreen_DrawPopups($hGraphics)
    If Not $g_bRankingScreenActive Then Return
    RenderOutGameUi_DrawXpPopup($hGraphics)
    RenderOutGameUi_DrawGradePopup($hGraphics)
EndFunc

Func RankingScreen_EnsurePageCache($iW, $iH)
    If $g_hRankingPageCache <> 0 And $g_hRankingPageCacheGfx <> 0 _
            And $g_iRankingCacheW = $iW And $g_iRankingCacheH = $iH Then Return
    RankingScreen_DisposePageCache()
    $g_hRankingPageCache = Render_CreateOffscreenBitmap($iW, $iH, $g_hRankingPageCacheGfx)
    If $g_hRankingPageCache = 0 Then Return
    Render_ConfigurePixelArtGraphics($g_hRankingPageCacheGfx, False)
    $g_iRankingCacheW = $iW
    $g_iRankingCacheH = $iH
    $g_sRankingCacheKey = ""
    Render_RegisterDisposer("RankingScreen_Dispose")
EndFunc

; Les donnees ne changent pas tant que l'ecran est ouvert : onglet, defilement
; et bloc XP suffisent.
Func RankingScreen_BuildCacheKey()
    Local $sKey = "ranking|t" & $g_iRankingTab & "|s" & $g_iRankingScrollY & "|m" & $g_iRankingMaxScrollY & "|z" & ZoomedPage_GetZoom() & "w" & ZoomedPage_GetZoneW()
    $sKey &= "|lvl" & Int($g_tScene[$SCENE_PROF_LEVEL]) & "|xp" & Int($g_tScene[$SCENE_PROF_XP])
    $sKey &= "|gr" & Int($g_tScene[$SCENE_PROF_GRADE]) & "|bud" & Int($g_tScene[$SCENE_PROF_BUDGET])
    ; Temps de jeu affiche a la seconde : la page se redessine une fois par
    ; seconde sur l'onglet des records (issue #1317).
    If $g_iRankingTab = $RANKING_TAB_RECORDS Then $sKey &= "|play" & Int(CareerStats_Get($CAREER_STAT_PLAY_SECONDS))
    Return $sKey
EndFunc

Func RankingScreen_ClampScroll()
    If $g_iRankingScrollY > $g_iRankingMaxScrollY Then $g_iRankingScrollY = $g_iRankingMaxScrollY
    If $g_iRankingScrollY < 0 Then $g_iRankingScrollY = 0
EndFunc

; Onglets (meme dessin que ChezSoi_DrawTabs, sur trois colonnes) : le bloc blanc
; et l'onglet actif partagent un contour continu.
Func RankingScreen_DrawTabs($hGfx, $iX, $iY, $iW, $iContentH)
    Local $iTabW = Int(($iW - ($RANKING_TAB_GAP * ($RANKING_TAB_COUNT - 1))) / $RANKING_TAB_COUNT)
    Local $iBoxY = $iY + $RANKING_TAB_H
    Local $iBoxH = $iContentH + (2 * $RANKING_BOX_PAD)
    Local $iActiveX = $iX + ($g_iRankingTab * ($iTabW + $RANKING_TAB_GAP))

    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, $iW, $iBoxH, $COLOR_WHITE)
    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, $iTabW, $RANKING_TAB_H, $COLOR_WHITE)

    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, $iTabW, 1, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, 1, $RANKING_TAB_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iActiveX + $iTabW - 1, $iY, 1, $RANKING_TAB_H, $COLOR_LIGHT_GREY)

    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, ($iActiveX - $iX) + 1, 1, $COLOR_LIGHT_GREY)
    Local $iRightSegX = $iActiveX + $iTabW - 1
    RenderOutGameUi_FillRect($hGfx, $iRightSegX, $iBoxY, ($iX + $iW) - $iRightSegX, 1, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, 1, $iBoxH, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX + $iW - 1, $iBoxY, 1, $iBoxH, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY + $iBoxH - 1, $iW, 1, $COLOR_LIGHT_GREY)

    Local $aKeys[$RANKING_TAB_COUNT] = ["Ranking_TabTeachers", "Ranking_TabRecords", "Ranking_TabHonor"]
    For $i = 0 To $RANKING_TAB_COUNT - 1
        Local $iTabX = $iX + ($i * ($iTabW + $RANKING_TAB_GAP))
        Local $iFg = (($g_iRankingTab = $i) ? $COLOR_BRAND_ORANGE : $COLOR_BRAND_TEAL_DARK)
        Local $sLabel = L10n_Get($aKeys[$i])
        Local $iTw = RenderOutGameUi_MeasureTextWidth($hGfx, $sLabel, 10, True)
        RenderOutGameUi_DrawText($hGfx, $sLabel, $iTabX + Int(($iTabW - $iTw) / 2), $iY + 8, 10, $iFg, True, $iTw + 8, 16)
        $g_aRankingTabRects[$i][0] = $iTabX
        $g_aRankingTabRects[$i][1] = $iY
        $g_aRankingTabRects[$i][2] = $iTabW
        $g_aRankingTabRects[$i][3] = $RANKING_TAB_H
    Next
EndFunc

; Contenu de l'onglet actif. Mesure ($bDraw = False) et dessin partagent le meme
; code ; renvoie la hauteur.
Func RankingScreen_LayoutTab($hGfx, $iX, $iY, $iW, $bDraw)
    Switch $g_iRankingTab
        Case $RANKING_TAB_RECORDS
            Return RankingScreen_LayoutRecords($hGfx, $iX, $iY, $iW, $bDraw)
        Case $RANKING_TAB_HONOR
            Return RankingScreen_LayoutHonor($hGfx, $iX, $iY, $iW, $bDraw)
    EndSwitch
    Return RankingScreen_LayoutTeachers($hGfx, $iX, $iY, $iW, $bDraw)
EndFunc

; Texte d'introduction enroule ; renvoie la hauteur occupee, ecart compris.
Func RankingScreen_DrawIntro($hGfx, $sText, $iX, $iY, $iW, $bDraw)
    Local $iH = RenderOutGameUi_DrawWrappedRichText($hGfx, $sText, $iX, $iY, $iW, $RANKING_INTRO_FONT, _
            $COLOR_BRAND_TEAL_DARK, $RANKING_INTRO_LINE_H, $bDraw)
    Return $iH + $RANKING_INTRO_GAP
EndFunc

;--- Onglet « Professeur du mois » --------------------------------------------

Func RankingScreen_LayoutTeachers($hGfx, $iX, $iY, $iW, $bDraw)
    Local $mIntro[]
    $mIntro["n"] = $RANKING_PERIOD_MISSIONS
    $mIntro["budget"] = RankingRules_GetMonthReward(Progression_GetEffectiveGrade())
    Local $iCurY = $iY + RankingScreen_DrawIntro($hGfx, L10n_Get("Ranking_TeachersIntro", $mIntro), $iX, $iY, $iW, $bDraw)

    Local $aOrder = Ranking_GetDisplayOrder()
    For $iRank = 0 To UBound($aOrder) - 1
        If $bDraw Then RankingScreen_DrawTeacherRow($hGfx, $aOrder[$iRank], $iRank, $iX, $iCurY, $iW)
        $iCurY += $RANKING_ROW_H + $RANKING_ROW_GAP
    Next
    $iCurY -= $RANKING_ROW_GAP

    ; Tableau final du mois precedent (issue #1319) : les scores du mois en cours
    ; repartent de zero, celui-ci reste consultable jusqu'au mois suivant.
    If Ranking_HasLastMonth() Then
        $iCurY += $RANKING_LAST_MONTH_GAP
        If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Ranking_LastMonthTitle"), $iX, $iCurY, 11, _
                $SKILL_CHOICE_TEXT_COLOR, True, $iW, 18)
        $iCurY += $RANKING_LAST_MONTH_TITLE_H
        Local $aLast = Ranking_GetLastMonthOrder()
        For $iRank = 0 To UBound($aLast) - 1
            If $bDraw Then RankingScreen_DrawLastMonthLine($hGfx, $aLast[$iRank], $iRank, $iX, $iCurY, $iW)
            $iCurY += $RANKING_LAST_MONTH_LINE_H
        Next
    EndIf
    Return $iCurY - $iY
EndFunc

; Une ligne du tableau final du mois precedent : place, nom, score. Le premier en
; orange (le professeur du mois), James en gras.
Func RankingScreen_DrawLastMonthLine($hGfx, $iRow, $iRank, $iX, $iY, $iW)
    Local $bJames = (Int($g_aRankingTeachers[$iRow][$RANKING_T_ID]) = $RANKING_JAMES_ID)
    Local $iFg = (($iRank = 0) ? $COLOR_BRAND_ORANGE : $COLOR_BRAND_TEAL_DARK)
    If Mod($iRank, 2) = 1 Then RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, $RANKING_LAST_MONTH_LINE_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_DrawText($hGfx, String($iRank + 1) & ".", $iX + 10, $iY + 2, 10, $iFg, True, 30, 16)
    RenderOutGameUi_DrawTextFit($hGfx, Ranking_GetTeacherName($iRow), $iX + 40, $iY + 2, 10, $iFg, $bJames, 260, 16)
    RenderOutGameUi_DrawTextRight($hGfx, L10n_Get("Ranking_Score", __L10n_P("n", Int($g_aRankingTeachers[$iRow][$RANKING_T_LAST_MONTH]))), _
            $iX + $iW - 12, $iY + 2, 10, $iFg, $bJames, 16)
EndFunc

Func RankingScreen_DrawTeacherRow($hGfx, $iRow, $iRank, $iX, $iY, $iW)
    ; Fond : or pour le premier, argent pour le deuxieme, gris clair sinon.
    Local $hBg = 0
    If $iRank = 0 Then $hBg = $g_hRankingBgGold
    If $iRank = 1 Then $hBg = $g_hRankingBgSilver
    If $hBg <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $hBg, $iX, $iY, $iW, $RANKING_ROW_H)
    Else
        RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, $RANKING_ROW_H, $COLOR_LIGHT_GREY)
    EndIf
    Local $bJames = (Int($g_aRankingTeachers[$iRow][$RANKING_T_ID]) = $RANKING_JAMES_ID)
    If $bJames Then
        RenderOutGameUi_DrawRect($hGfx, $iX, $iY, $iW - 1, $RANKING_ROW_H - 1, $COLOR_BRAND_ORANGE)
        RenderOutGameUi_DrawRect($hGfx, $iX + 1, $iY + 1, $iW - 3, $RANKING_ROW_H - 3, $COLOR_BRAND_ORANGE)
    EndIf

    ; Place, sprite, nom et profil.
    RenderOutGameUi_DrawText($hGfx, String($iRank + 1), $iX + 10, $iY + 14, 14, $COLOR_BRAND_TEAL_DARK, True, 30, 24)
    Local $iPortraitX = $iX + 40
    Local $iPortraitY = $iY + Int(($RANKING_ROW_H - $RANKING_PORTRAIT) / 2)
    If $bJames Then
        RankingScreen_DrawImageFit($hGfx, $g_aAssets[$ASSET_WWW_ICON_JAMES_HEAD], $iPortraitX, $iPortraitY)
    ElseIf String($g_aRankingTeachers[$iRow][$RANKING_T_CHARACTER]) <> "" Then
        ; Assistants : le buste de leur sprite du jeu, pas l'encart de
        ; convocation (issues #1319, #1361).
        BestiaryScreen_DrawAssistantBust($hGfx, String($g_aRankingTeachers[$iRow][$RANKING_T_CHARACTER]), _
                $iPortraitX, $iPortraitY, $RANKING_PORTRAIT)
    ElseIf $iRow < UBound($g_aRankingImages) Then
        RankingScreen_DrawImageFit($hGfx, $g_aRankingImages[$iRow], $iPortraitX, $iPortraitY)
    EndIf
    Local $sName = Ranking_GetTeacherName($iRow)
    Local $sProfile = ($bJames ? L10n_Get("Ranking_JamesProfile") : String($g_aRankingTeachers[$iRow][$RANKING_T_PROFILE]))
    Local $iTextX = $iPortraitX + $RANKING_PORTRAIT + 12
    RenderOutGameUi_DrawTextFit($hGfx, $sName, $iTextX, $iY + 8, 11, $SKILL_CHOICE_TEXT_COLOR, True, 260, 18)
    RenderOutGameUi_DrawTextFit($hGfx, $sProfile, $iTextX, $iY + 26, 9, $COLOR_BRAND_TEAL_MUTED, False, 260, 16)

    ; A droite : score de la periode et dernier gain, puis titres.
    Local $iTitles = Int($g_aRankingTeachers[$iRow][$RANKING_T_TITLES])
    Local $sTitles = L10n_Get(($iTitles > 1 ? "Ranking_TitlesPlural" : "Ranking_TitlesSingular"), __L10n_P("n", $iTitles))
    Local $iRight = $iX + $iW - 12
    RenderOutGameUi_DrawTextRight($hGfx, $sTitles, $iRight, $iY + 17, 9, $COLOR_BRAND_TEAL_DARK, False, 16)
    Local $iScoreRight = $iRight - WindowLayoutRules_TightColumn($RANKING_TITLES_W, $RANKING_TITLES_MIN_W, $iW, _
            $RANKING_INNER_W, $RANKING_INNER_MIN_W)
    RenderOutGameUi_DrawTextRight($hGfx, L10n_Get("Ranking_Score", __L10n_P("n", Int($g_aRankingTeachers[$iRow][$RANKING_T_SCORE]))), _
            $iScoreRight, $iY + 8, 12, $COLOR_BRAND_ORANGE, True, 20)
    Local $iGain = Int($g_aRankingTeachers[$iRow][$RANKING_T_LAST_GAIN])
    If $iGain > 0 And $g_iRankingMissionsInPeriod > 0 Then
        RenderOutGameUi_DrawTextRight($hGfx, "+" & $iGain, $iScoreRight, $iY + 28, 9, $COLOR_BONUS_REACHED, True, 16)
    EndIf
EndFunc

; Image centree dans la case du portrait, reduite si elle deborde (jamais
; agrandie : les portraits font deja 40 px).
Func RankingScreen_DrawImageFit($hGfx, $hImage, $iBoxX, $iBoxY)
    If $hImage = 0 Then Return
    Local $iW = _GDIPlus_ImageGetWidth($hImage)
    Local $iH = _GDIPlus_ImageGetHeight($hImage)
    If $iW < 1 Or $iH < 1 Then Return
    Local $fScale = 1
    If $iW > $RANKING_PORTRAIT Then $fScale = $RANKING_PORTRAIT / $iW
    If $iH * $fScale > $RANKING_PORTRAIT Then $fScale = $RANKING_PORTRAIT / $iH
    Local $iDrawW = Int($iW * $fScale)
    Local $iDrawH = Int($iH * $fScale)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $hImage, $iBoxX + Int(($RANKING_PORTRAIT - $iDrawW) / 2), _
            $iBoxY + Int(($RANKING_PORTRAIT - $iDrawH) / 2), $iDrawW, $iDrawH)
EndFunc

;--- Onglet « Records personnels » --------------------------------------------

Func RankingScreen_LayoutRecords($hGfx, $iX, $iY, $iW, $bDraw)
    Local $iCurY = $iY + RankingScreen_DrawIntro($hGfx, L10n_Get("Ranking_RecordsIntro"), $iX, $iY, $iW, $bDraw)
    Local $aKeys[7] = [$RANKING_RECORD_MISSIONS_DONE, $RANKING_RECORD_BEST_CLASS_AVERAGE, $RANKING_RECORD_SHORTEST_MISSION, _
            $RANKING_RECORD_IN_TIME_STREAK, $RANKING_RECORD_MAX_ASLEEP, $RANKING_RECORD_MAX_BEATEN, "titles"]
    If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Ranking_RecordsSection"), $iX, $iCurY, 11, $COLOR_BRAND_ORANGE, True, $iW, 18)
    $iCurY += $RANKING_SECTION_TITLE_H
    For $i = 0 To UBound($aKeys) - 1
        If $bDraw Then RankingScreen_DrawValueLine($hGfx, $i, L10n_Get("Ranking_Record_" & $aKeys[$i]), _
                RankingScreen_GetRecordText($aKeys[$i]), $iX, $iCurY, $iW)
        $iCurY += $RANKING_LINE_H
    Next

    ; Statistiques de carriere (issue #1317).
    $iCurY += $RANKING_SECTION_GAP
    If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Ranking_StatsSection"), $iX, $iCurY, 11, $COLOR_BRAND_ORANGE, True, $iW, 18)
    $iCurY += $RANKING_SECTION_TITLE_H
    Local $aStats = CareerStatsRules_GetDisplayKeys()
    For $i = 0 To UBound($aStats) - 1
        If $bDraw Then RankingScreen_DrawValueLine($hGfx, $i, L10n_Get("Ranking_Stat_" & $aStats[$i]), _
                CareerStatsRules_FormatValue($aStats[$i], CareerStats_Get($aStats[$i])), $iX, $iCurY, $iW)
        $iCurY += $RANKING_LINE_H
    Next
    Return $iCurY - $iY
EndFunc

; Ligne libelle / valeur, fond gris une ligne sur deux ($iIndex pair).
Func RankingScreen_DrawValueLine($hGfx, $iIndex, $sLabel, $sValue, $iX, $iY, $iW)
    If Mod($iIndex, 2) = 0 Then RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, $RANKING_LINE_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_DrawTextFit($hGfx, $sLabel, $iX + 8, $iY + 4, 10, $SKILL_CHOICE_TEXT_COLOR, False, $iW - 160, 18)
    RenderOutGameUi_DrawTextRight($hGfx, $sValue, $iX + $iW - 8, $iY + 4, 10, $COLOR_BRAND_ORANGE, True, 18)
EndFunc

; Valeur affichee d'un record (« - » s'il n'est pas encore etabli).
Func RankingScreen_GetRecordText($sKey)
    If $sKey = "titles" Then Return String(Int($g_aRankingTeachers[0][$RANKING_T_TITLES]))
    Local $fValue = 0
    If Not Ranking_GetRecord($sKey, $fValue) Then
        If $sKey = $RANKING_RECORD_MISSIONS_DONE Then Return "0"
        Return L10n_Get("Ranking_RecordNone")
    EndIf
    Return Ranking_FormatRecordValue($sKey, $fValue)
EndFunc

;--- Onglet « Tableau d'honneur » ---------------------------------------------

Func RankingScreen_LayoutHonor($hGfx, $iX, $iY, $iW, $bDraw)
    Local $iCurY = $iY + RankingScreen_DrawIntro($hGfx, L10n_Get("Ranking_HonorIntro"), $iX, $iY, $iW, $bDraw)
    If UBound($g_aRankingHonorBest) = 0 Then
        If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Ranking_HonorEmpty"), $iX, $iCurY, 10, $COLOR_BRAND_TEAL_MUTED, False, $iW, 18)
        Return ($iCurY + 18) - $iY
    EndIf
    $iCurY += RankingScreen_LayoutHonorSection($hGfx, "Ranking_HonorBest", $g_aRankingHonorBest, $iX, $iCurY, $iW, $bDraw)
    If UBound($g_aRankingHonorWorst) > 0 Then
        $iCurY += $RANKING_SECTION_GAP
        $iCurY += RankingScreen_LayoutHonorSection($hGfx, "Ranking_HonorWorst", $g_aRankingHonorWorst, $iX, $iCurY, $iW, $bDraw)
    EndIf
    Return $iCurY - $iY
EndFunc

; Une section : titre puis une ligne par eleve (place, nom, caractere, classe,
; note). Renvoie sa hauteur.
Func RankingScreen_LayoutHonorSection($hGfx, $sTitleKey, ByRef $aRows, $iX, $iY, $iW, $bDraw)
    Local $iCurY = $iY
    If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get($sTitleKey), $iX, $iCurY, 11, $COLOR_BRAND_ORANGE, True, $iW, 18)
    $iCurY += $RANKING_SECTION_TITLE_H
    For $i = 0 To UBound($aRows) - 1
        If $bDraw Then
            If Mod($i, 2) = 0 Then RenderOutGameUi_FillRect($hGfx, $iX, $iCurY, $iW, $RANKING_LINE_H, $COLOR_LIGHT_GREY)
            Local $sName = StringStripWS($aRows[$i][0] & " " & $aRows[$i][1], 3)
            Local $iCharacterX = WindowLayoutRules_TightColumn($RANKING_HONOR_CHARACTER_X, $RANKING_HONOR_CHARACTER_MIN_X, _
                    $iW, $RANKING_INNER_W, $RANKING_INNER_MIN_W)
            Local $iClassX = WindowLayoutRules_TightColumn($RANKING_HONOR_CLASS_X, $RANKING_HONOR_CLASS_MIN_X, _
                    $iW, $RANKING_INNER_W, $RANKING_INNER_MIN_W)
            RenderOutGameUi_DrawText($hGfx, String($i + 1), $iX + 8, $iCurY + 4, 10, $COLOR_BRAND_TEAL_DARK, True, 24, 18)
            RenderOutGameUi_DrawTextFit($hGfx, $sName, $iX + 36, $iCurY + 4, 10, $SKILL_CHOICE_TEXT_COLOR, True, $iCharacterX - 40, 18)
            RenderOutGameUi_DrawTextFit($hGfx, Data_GetCharacterNameById($aRows[$i][2]), $iX + $iCharacterX, $iCurY + 4, 10, $COLOR_BRAND_TEAL_MUTED, False, $iClassX - $iCharacterX - 10, 18)
            RenderOutGameUi_DrawTextFit($hGfx, $aRows[$i][3], $iX + $iClassX, $iCurY + 4, 10, $COLOR_BRAND_TEAL_MUTED, False, 110, 18)
            RenderOutGameUi_DrawTextRight($hGfx, L10n_Get("Ranking_GradeValue", __L10n_P("grade", RankingRules_FormatGrade($aRows[$i][4]))), _
                    $iX + $iW - 8, $iCurY + 4, 10, $COLOR_BRAND_ORANGE, True, 18)
        EndIf
        $iCurY += $RANKING_LINE_H
    Next
    Return $iCurY - $iY
EndFunc

;--- Colonne de gauche --------------------------------------------------------

Func RankingScreen_GetSideBlockY($iBaseY)
    Return $iBaseY + RenderOutGameUi_GetTopStatusHeight() + $RANKING_SIDE_GAP
EndFunc

; Encart jaune : mois en cours, missions restantes, place de James, dernier
; professeur du mois.
Func RankingScreen_GetSideLines()
    Local $aLines[4]
    $aLines[0] = L10n_Get("Ranking_SideMonth", __L10n_P("n", $g_iRankingPeriod + 1))
    Local $iLeft = Ranking_GetMissionsLeftInPeriod()
    $aLines[1] = L10n_Get(($iLeft > 1 ? "Ranking_SideLeftPlural" : "Ranking_SideLeftSingular"), __L10n_P("n", $iLeft))
    Local $mPlace[]
    $mPlace["n"] = Ranking_GetJamesPlace()
    $mPlace["total"] = Ranking_GetTeacherCount()
    $aLines[2] = L10n_Get("Ranking_SidePlace", $mPlace)
    Local $iWinnerRow = Ranking_GetRowById($g_iRankingLastWinner)
    If $iWinnerRow < 0 Then
        $aLines[3] = L10n_Get("Ranking_SideNoWinner")
    ElseIf $iWinnerRow = 0 Then
        $aLines[3] = L10n_Get("Ranking_SideWinner", __L10n_P("name", L10n_Get("Ranking_JamesName")))
    Else
        $aLines[3] = L10n_Get("Ranking_SideWinner", __L10n_P("name", $g_aRankingTeachers[$iWinnerRow][$RANKING_T_NAME]))
    EndIf
    Return $aLines
EndFunc

Func RankingScreen_GetSideBlockHeight()
    Return (2 * $RANKING_SIDE_PAD) + 20 + (4 * $RANKING_SIDE_LINE_H)
EndFunc

Func RankingScreen_DrawSideBlock($hGfx, $iX, $iY, $iW)
    RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, RankingScreen_GetSideBlockHeight(), $COLOR_HIGHLIGHT_YELLOW)
    RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Ranking_SideTitle"), $iX + $RANKING_SIDE_PAD, $iY + $RANKING_SIDE_PAD, 11, _
            $SKILL_CHOICE_TEXT_COLOR, True, $iW - (2 * $RANKING_SIDE_PAD), 18)
    Local $aLines = RankingScreen_GetSideLines()
    Local $iLineY = $iY + $RANKING_SIDE_PAD + 20
    For $i = 0 To UBound($aLines) - 1
        RenderOutGameUi_DrawTextFit($hGfx, $aLines[$i], $iX + $RANKING_SIDE_PAD, $iLineY, 9, $COLOR_BRAND_TEAL_DARK, ($i = 2), _
                $iW - (2 * $RANKING_SIDE_PAD), $RANKING_SIDE_LINE_H)
        $iLineY += $RANKING_SIDE_LINE_H
    Next
EndFunc

;--- Entrees ------------------------------------------------------------------

Func RankingScreen_UpdateHover($iMouseX, $iMouseY)
    If $g_bRankingScreenActive Then
        $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
    Else
        $g_iOutUiHoveredXp = 0
        $g_iOutUiHoveredGrade = 0
    EndIf
EndFunc

; Clic sur un onglet. Renvoie True si consomme.
Func RankingScreen_HandleClick($iMouseX, $iMouseY)
    For $i = 0 To $RANKING_TAB_COUNT - 1
        Local $iX = Int($g_aRankingTabRects[$i][0])
        Local $iY = Int($g_aRankingTabRects[$i][1])
        Local $iW = Int($g_aRankingTabRects[$i][2])
        Local $iH = Int($g_aRankingTabRects[$i][3])
        If $iW <= 0 Or $iH <= 0 Then ContinueLoop
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            RankingScreen_SetTab($i)
            Return True
        EndIf
    Next
    Return False
EndFunc

; Molette : defilement de la page. Renvoie True si consomme.
Func RankingScreen_HandleScroll($iWheelDelta)
    If Not $g_bRankingScreenActive Then Return False
    If $iWheelDelta > 0 Then
        $g_iRankingScrollY -= $RANKING_WHEEL_STEP * ZoomedPage_GetZoom()
    Else
        $g_iRankingScrollY += $RANKING_WHEEL_STEP * ZoomedPage_GetZoom()
    EndIf
    RankingScreen_ClampScroll()
    Return True
EndFunc
