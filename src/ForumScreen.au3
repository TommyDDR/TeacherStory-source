#include-once
#include "Forum.au3"

; ============================================================================
; Ecran « Forums » (issue #1265)
; ----------------------------------------------------------------------------
; Ouvert par le bouton « Forums » du bandeau superieur. Meme cadre que l'ecran
; « Classement » : page papier defilante, bloc XP et encart dans la colonne de
; gauche, bandeau en overlay, cache plein ecran reconstruit seulement quand sa
; cle change. Deux onglets :
;   - Salle des profs : fils generes par la partie (Forum.au3), du plus recent au
;     plus ancien ;
;   - Astuces : fils fixes debloques par la progression.
; Chaque onglet liste ses sujets ; un clic ouvre le sujet (messages des
; collegues) et le marque lu, « Retour aux sujets » revient a la liste.
; Deux onglets de plus forment le bestiaire (issue #1266, BestiaryScreen.au3) :
;   - PNJ : tous les personnages du jeu, animes ;
;   - Eleves : l'editeur de skin des eleves.
; ============================================================================

Global Enum $FORUM_TAB_THREADS = 0, $FORUM_TAB_TIPS, $FORUM_TAB_NPCS, $FORUM_TAB_STUDENTS, $FORUM_TAB_COUNT

Global Const $FORUM_TAB_H = 30
; Pas d'un cran de molette, en x1 (multiplie par le zoom de la page, #1407).
Global Const $FORUM_WHEEL_STEP = 48
Global Const $FORUM_TAB_GAP = 8
Global Const $FORUM_BOX_PAD = 10
Global Const $FORUM_EXTRA_BOTTOM_SCROLL = 100
; Lignes de la liste des sujets.
Global Const $FORUM_ROW_H = 50
Global Const $FORUM_ROW_GAP = 4
Global Const $FORUM_PORTRAIT = 40
; Lecture d'un sujet.
Global Const $FORUM_BACK_H = 22
Global Const $FORUM_POST_PAD = 8
Global Const $FORUM_POST_GAP = 6
Global Const $FORUM_POST_FONT = 10
Global Const $FORUM_POST_LINE_H = 18
; Texte d'introduction des onglets.
Global Const $FORUM_INTRO_FONT = 10
Global Const $FORUM_INTRO_LINE_H = 18
Global Const $FORUM_INTRO_GAP = 10
; Encart de la colonne de gauche.
Global Const $FORUM_SIDE_PAD = 10
Global Const $FORUM_SIDE_LINE_H = 18
Global Const $FORUM_SIDE_GAP = 18
; Pastille des sujets non lus sur le bouton « Forums » du bandeau.
Global Const $FORUM_BADGE_SIZE = 16

; Dernier onglet ouvert (app_settings).
Global Const $FORUM_SETTING_TAB = "forum_tab"

Global $g_bForumScreenActive = False
Global $g_iForumTab = $FORUM_TAB_THREADS
; Sujet ouvert : ligne de $g_aForumThreads (onglet Salle des profs) ou de
; $g_aForumTips (onglet Astuces) ; -1 = liste des sujets.
Global $g_iForumOpen = -1
Global $g_aForumTabRects[$FORUM_TAB_COUNT][4]
; Sujets de la liste affichee : x, y, w, h (ecran), ligne ouverte au clic.
Global $g_aForumRowRects[0][5]
Global $g_aForumBackRect[4] = [0, 0, 0, 0]
Global $g_iForumHoverRow = -1
Global $g_iForumScrollY = 0
Global $g_iForumMaxScrollY = 0
; Sprite de chaque ligne de $g_aRankingTeachers (0 pour James, dessine depuis
; $ASSET_WWW_ICON_JAMES_HEAD).
Global $g_aForumImages[0]
; Cache de rendu plein ecran (cf. RankingScreen_Render).
Global $g_hForumPageCache = 0
Global $g_hForumPageCacheGfx = 0
Global $g_sForumCacheKey = ""
; Bas de page memoise pour la vue $g_sForumBottomView ("" : a mesurer).
Global $g_iForumBottom = 0
; Bas (coordonnees de base, x1) de la colonne de contenu, agrandie par le zoom de
; la fenetre (issue #1340), memoise avec $g_iForumBottom.
Global $g_iForumZoneBottom = 0
Global $g_sForumBottomView = ""
Global $g_iForumCacheW = 0
Global $g_iForumCacheH = 0

Func ForumScreen_IsActive()
    Return $g_bForumScreenActive
EndFunc

; Ouvre l'ecran (en quittant les autres ecrans hors-jeu) sur la liste des sujets.
Func ForumScreen_Enter()
    ChezSoi_Exit()
    GrandesVacances_Exit()
    RankingScreen_Exit()
    If $g_bForumScreenActive Then
        ForumScreen_ShowList()
        Return
    EndIf
    Forum_RefreshUnread()
    ForumScreen_LoadImages()
    BestiaryScreen_Init()
    Local $iTab = Int(Save_GetSetting($FORUM_SETTING_TAB, String($FORUM_TAB_THREADS)))
    If $iTab < 0 Or $iTab >= $FORUM_TAB_COUNT Then $iTab = $FORUM_TAB_THREADS
    $g_iForumTab = $iTab
    $g_bForumScreenActive = True
    ForumScreen_ShowList()
EndFunc

Func ForumScreen_Exit()
    If Not $g_bForumScreenActive Then Return
    $g_bForumScreenActive = False
    ForumScreen_Dispose()
EndFunc

Func ForumScreen_SetTab($iTab)
    If $g_iForumTab = $iTab And $g_iForumOpen < 0 Then Return
    $g_iForumTab = $iTab
    Save_SetSetting($FORUM_SETTING_TAB, $iTab)
    ForumScreen_ShowList()
EndFunc

Func ForumScreen_ShowList()
    $g_iForumOpen = -1
    __ForumScreen_ResetView()
EndFunc

; Ouvre le sujet $iRow de l'onglet actif et le marque lu.
Func ForumScreen_OpenRow($iRow)
    $g_iForumOpen = $iRow
    If $g_iForumTab = $FORUM_TAB_TIPS Then
        Forum_MarkTipRead($g_aForumTips[$iRow][$FORUM_TIP_ID])
    Else
        Forum_MarkThreadRead($iRow)
    EndIf
    __ForumScreen_ResetView()
EndFunc

Func __ForumScreen_ResetView()
    $g_iForumScrollY = 0
    $g_iForumHoverRow = -1
    $g_sForumCacheKey = ""
    $g_sForumBottomView = ""
    ReDim $g_aForumRowRects[0][5]
    $g_aForumBackRect[2] = 0
EndFunc

Func ForumScreen_LoadImages()
    ForumScreen_DisposeImages()
    Local $iCount = Ranking_GetTeacherCount()
    ReDim $g_aForumImages[$iCount]
    For $i = 0 To $iCount - 1
        $g_aForumImages[$i] = 0
        If String($g_aRankingTeachers[$i][$RANKING_T_SPRITE]) <> "" Then
            ; Assistants : le buste de leur sprite (ForumScreen_DrawAuthorPortrait).
            If String($g_aRankingTeachers[$i][$RANKING_T_CHARACTER]) = "" Then $g_aForumImages[$i] = Render_LoadImage($g_aRankingTeachers[$i][$RANKING_T_SPRITE])
        EndIf
    Next
    Render_RegisterDisposer("ForumScreen_Dispose")
EndFunc

Func ForumScreen_DisposeImages()
    For $i = 0 To UBound($g_aForumImages) - 1
        If $g_aForumImages[$i] <> 0 Then _GDIPlus_ImageDispose($g_aForumImages[$i])
        $g_aForumImages[$i] = 0
    Next
    ReDim $g_aForumImages[0]
EndFunc

; Images et cache de page (sortie de l'ecran, arret du jeu).
Func ForumScreen_Dispose()
    ForumScreen_DisposeImages()
    ForumScreen_DisposePageCache()
    BestiaryScreen_Dispose()
EndFunc

Func ForumScreen_DisposePageCache()
    If $g_hForumPageCacheGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hForumPageCacheGfx)
    If $g_hForumPageCache <> 0 Then _GDIPlus_BitmapDispose($g_hForumPageCache)
    $g_hForumPageCacheGfx = 0
    $g_hForumPageCache = 0
    $g_iForumCacheW = 0
    $g_iForumCacheH = 0
    $g_sForumCacheKey = ""
EndFunc

;--- Mise en page -------------------------------------------------------------

; Meme grille que l'ecran « Classement ».
Func ForumScreen_GetLayout(ByRef $iSideX, ByRef $iSideW, ByRef $iMainX, ByRef $iMainW, ByRef $iBaseY)
    RankingScreen_GetLayout($iSideX, $iSideW, $iMainX, $iMainW, $iBaseY)
EndFunc

Func ForumScreen_GetTabsY($iBaseY)
    Return $iBaseY + 24
EndFunc

Func ForumScreen_GetContentY($iTabsY)
    Return $iTabsY + $FORUM_TAB_H + $FORUM_BOX_PAD
EndFunc

; Bas (coordonnees de base, x1) de la colonne de contenu, partie agrandie par
; le zoom de la fenetre (issue #1340).
Func ForumScreen_GetZoneBottom($hGfx)
    Local $iSideX, $iSideW, $iMainX, $iMainW, $iBaseY
    ForumScreen_GetLayout($iSideX, $iSideW, $iMainX, $iMainW, $iBaseY)
    Local $iContentY = ForumScreen_GetContentY(ForumScreen_GetTabsY($iBaseY))
    Local $iContentH = ForumScreen_LayoutView($hGfx, $iMainX + $FORUM_BOX_PAD, $iContentY, $iMainW - (2 * $FORUM_BOX_PAD), False)
    Return $iContentY + $iContentH + $FORUM_BOX_PAD + 16
EndFunc

; Bas de page (coordonnees page) : le plus bas de la colonne de gauche et de la
; vue active (agrandie).
Func ForumScreen_GetContentBottom($iZoneBottom)
    Local $iSideX, $iSideW, $iMainX, $iMainW, $iBaseY
    ForumScreen_GetLayout($iSideX, $iSideW, $iMainX, $iMainW, $iBaseY)
    Local $iBottom = ZoomedPage_ToPageY($iZoneBottom)
    Local $iSideBottom = ForumScreen_GetSideBlockY($iBaseY) + ForumScreen_GetSideBlockHeight() + 16
    If $iSideBottom > $iBottom Then $iBottom = $iSideBottom
    Return $iBottom
EndFunc

;--- Rendu --------------------------------------------------------------------

Func ForumScreen_Render()
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    Local $iSideX, $iSideW, $iMainX, $iMainW, $iBaseY
    ForumScreen_GetLayout($iSideX, $iSideW, $iMainX, $iMainW, $iBaseY)

    ; Mesure memoisee par vue (onglet + sujet ouvert) : la mesure enroule du
    ; texte, trop cher a refaire a chaque image.
    Local $sView = $g_iForumTab & "|" & $g_iForumOpen & "|z" & ZoomedPage_GetZoom()
    If $g_sForumBottomView <> $sView Then
        $g_iForumZoneBottom = ForumScreen_GetZoneBottom($hGfx)
        $g_iForumBottom = ForumScreen_GetContentBottom($g_iForumZoneBottom)
        $g_sForumBottomView = $sView
    EndIf
    Local $iContentBottom = $g_iForumBottom
    Local $iPageH = $iContentBottom + $FORUM_EXTRA_BOTTOM_SCROLL
    If $iPageH < $iLogicalH Then $iPageH = $iLogicalH
    $g_iForumMaxScrollY = $iPageH - $iLogicalH
    If $g_iForumMaxScrollY < 0 Then $g_iForumMaxScrollY = 0
    ForumScreen_ClampScroll()

    ForumScreen_EnsurePageCache($iLogicalW, $iLogicalH)
    Local $sKey = ForumScreen_BuildCacheKey()
    If $g_hForumPageCache <> 0 And $sKey == $g_sForumCacheKey Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hForumPageCache, 0, 0, $iLogicalW, $iLogicalH)
        ForumScreen_DrawAnimated($hGfx)
        RenderOutGameUi_DrawTopBar($hGfx, -$g_iForumScrollY)
        Return
    EndIf

    Local $hDst = ($g_hForumPageCacheGfx <> 0) ? $g_hForumPageCacheGfx : $hGfx
    _GDIPlus_GraphicsClear($hDst, $BG_COLOR)
    RenderOutGameUi_DrawBackground($hDst)

    ; Page defilante : bitmap en x1, dessin direct decale du defilement en zoom
    ; (issue #1340).
    Local $hPageGfx = ZoomedPage_BeginPage($hDst, $iPageH, $g_iForumScrollY)
    If $hPageGfx = 0 Then Return

    RenderOutGameUi_DrawSheet($hPageGfx, $OUT_UI_PAPER_Y, $iContentBottom - $OUT_UI_PAPER_Y)

    ; Colonne de gauche : bloc XP (zones de survol partagees) et encart du forum.
    RenderOutGameUi_DrawTopStatus($hPageGfx)
    ForumScreen_DrawSideBlock($hPageGfx, $iSideX, ForumScreen_GetSideBlockY($iBaseY), $iSideW)

    ; Colonne de contenu : agrandie par le zoom de la fenetre (issue #1340).
    Local $hZoneGfx = ZoomedPage_BeginZone($hPageGfx, $iBaseY, $g_iForumZoneBottom, $g_iForumScrollY, True)
    RenderOutGameUi_DrawText($hZoneGfx, L10n_Get("Forum_Title"), $iMainX, $iBaseY, 13, $SKILL_CHOICE_TEXT_COLOR, True, $iMainW, 20)
    Local $iTabsY = ForumScreen_GetTabsY($iBaseY)
    Local $iContentY = ForumScreen_GetContentY($iTabsY)
    Local $iInnerX = $iMainX + $FORUM_BOX_PAD
    Local $iInnerW = $iMainW - (2 * $FORUM_BOX_PAD)
    Local $iContentH = ForumScreen_LayoutView($hZoneGfx, $iInnerX, $iContentY, $iInnerW, False)
    ForumScreen_DrawTabs($hZoneGfx, $iMainX, $iTabsY, $iMainW, $iContentH)
    ReDim $g_aForumRowRects[0][5]
    $g_aForumBackRect[2] = 0
    ForumScreen_LayoutView($hZoneGfx, $iInnerX, $iContentY, $iInnerW, True)
    ZoomedPage_EndZone($hPageGfx)

    ZoomedPage_EndPage($hDst)

    ; Partie agrandie : coordonnees de base -> page (issue #1340). Les cases du
    ; bestiaire restent en base : son clic et ses personnages s'y ramenent.
    ZoomedPage_ScaleRectCols($g_aForumTabRects, 0, 1, 2, 3)
    ZoomedPage_ScaleRectCols($g_aForumRowRects, 0, 1, 2, 3)
    ZoomedPage_ScaleRect1D($g_aForumBackRect)

    ; Zones cliquables / survolables : coordonnees page -> ecran.
    For $i = 0 To $FORUM_TAB_COUNT - 1
        $g_aForumTabRects[$i][1] = Int($g_aForumTabRects[$i][1]) - $g_iForumScrollY
    Next
    For $i = 0 To UBound($g_aForumRowRects) - 1
        $g_aForumRowRects[$i][1] = Int($g_aForumRowRects[$i][1]) - $g_iForumScrollY
    Next
    $g_aForumBackRect[1] = Int($g_aForumBackRect[1]) - $g_iForumScrollY
    $g_iOutUiXpRectY = Int($g_iOutUiXpRectY) - $g_iForumScrollY
    $g_iOutUiGradeRectY = Int($g_iOutUiGradeRectY) - $g_iForumScrollY

    ForumScreen_DrawScrollBar($hDst)

    $g_sForumCacheKey = $sKey
    If $g_hForumPageCache <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hForumPageCache, 0, 0, $iLogicalW, $iLogicalH)
    EndIf
    ForumScreen_DrawAnimated($hGfx)
    RenderOutGameUi_DrawTopBar($hGfx, -$g_iForumScrollY)
EndFunc

; Personnages animes des onglets du bestiaire, par-dessus la page en cache et
; sous le bandeau.
; Zoom de la fenetre (issue #1340) : dessines en x1 dans le calque de la tranche
; visible de la zone, puis agrandis comme le reste du contenu.
Func ForumScreen_DrawAnimated($hGfx)
    If Not ForumScreen_IsBestiaryTab($g_iForumTab) Then Return
    If Not ZoomedPage_IsZoomed() Then
        BestiaryScreen_DrawAnimated($hGfx, ($g_iForumTab = $FORUM_TAB_NPCS), $g_iForumScrollY)
        Return
    EndIf
    Local $hZoneGfx = ZoomedPage_BeginZone($hGfx, $OUT_UI_TIMELINE_Y, $g_iForumZoneBottom, $g_iForumScrollY)
    BestiaryScreen_DrawAnimated($hZoneGfx, ($g_iForumTab = $FORUM_TAB_NPCS), 0, $g_iForumZoneBottom)
    ZoomedPage_EndZone($hGfx)
EndFunc

Func ForumScreen_IsBestiaryTab($iTab)
    Return ($iTab = $FORUM_TAB_NPCS Or $iTab = $FORUM_TAB_STUDENTS)
EndFunc

; Popups de survol du bloc XP, hors cache (comme RankingScreen_DrawPopups).
Func ForumScreen_DrawPopups($hGraphics)
    If Not $g_bForumScreenActive Then Return
    RenderOutGameUi_DrawXpPopup($hGraphics)
    RenderOutGameUi_DrawGradePopup($hGraphics)
EndFunc

Func ForumScreen_EnsurePageCache($iW, $iH)
    If $g_hForumPageCache <> 0 And $g_hForumPageCacheGfx <> 0 _
            And $g_iForumCacheW = $iW And $g_iForumCacheH = $iH Then Return
    ForumScreen_DisposePageCache()
    $g_hForumPageCache = Render_CreateOffscreenBitmap($iW, $iH, $g_hForumPageCacheGfx)
    If $g_hForumPageCache = 0 Then Return
    Render_ConfigurePixelArtGraphics($g_hForumPageCacheGfx, False)
    $g_iForumCacheW = $iW
    $g_iForumCacheH = $iH
    $g_sForumCacheKey = ""
    Render_RegisterDisposer("ForumScreen_Dispose")
EndFunc

; Vue, defilement, survol, non lus (un sujet ouvert passe lu) et bloc XP.
Func ForumScreen_BuildCacheKey()
    Local $sKey = "forum|t" & $g_iForumTab & "|o" & $g_iForumOpen & "|s" & $g_iForumScrollY & "|m" & $g_iForumMaxScrollY & "|z" & ZoomedPage_GetZoom()
    $sKey &= "|h" & $g_iForumHoverRow & "|u" & Forum_GetUnreadCount()
    $sKey &= "|lvl" & Int($g_tScene[$SCENE_PROF_LEVEL]) & "|xp" & Int($g_tScene[$SCENE_PROF_XP])
    $sKey &= "|gr" & Int($g_tScene[$SCENE_PROF_GRADE]) & "|bud" & Int($g_tScene[$SCENE_PROF_BUDGET])
    If ForumScreen_IsBestiaryTab($g_iForumTab) Then $sKey &= "|" & BestiaryScreen_GetCacheKey()
    Return $sKey
EndFunc

Func ForumScreen_ClampScroll()
    If $g_iForumScrollY > $g_iForumMaxScrollY Then $g_iForumScrollY = $g_iForumMaxScrollY
    If $g_iForumScrollY < 0 Then $g_iForumScrollY = 0
EndFunc

; Scrollbar a droite (calquee sur RankingScreen_DrawScrollBar).
Func ForumScreen_DrawScrollBar($hGfx)
    If $g_iForumMaxScrollY <= 0 Then Return
    Local $iTrackW = 5
    Local $iTrackX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTrackW - $OUT_UI_MISSION_CHOICE_SCROLLBAR_RIGHT_PAD
    Local $iTrackY = $OUT_UI_PAPER_Y
    Local $iTrackH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $OUT_UI_PAPER_Y
    Local $iContentH = $g_iForumMaxScrollY + $iTrackH
    Local $iThumbH = Int(($iTrackH * $iTrackH) / $iContentH)
    If $iThumbH < 28 Then $iThumbH = 28
    If $iThumbH > $iTrackH Then $iThumbH = $iTrackH
    Local $iThumbY = $iTrackY
    If $iTrackH - $iThumbH > 0 Then $iThumbY += Int((($iTrackH - $iThumbH) * $g_iForumScrollY) / $g_iForumMaxScrollY)
    RenderOutGameUi_FillRect($hGfx, $iTrackX, $iTrackY, $iTrackW, $iTrackH, $COLOR_BRAND_TEAL_FADED)
    RenderOutGameUi_FillRect($hGfx, $iTrackX, $iThumbY, $iTrackW, $iThumbH, $COLOR_BRAND_TEAL)
EndFunc

; Onglets (meme dessin que RankingScreen_DrawTabs, une colonne par onglet).
Func ForumScreen_DrawTabs($hGfx, $iX, $iY, $iW, $iContentH)
    Local $iTabW = Int(($iW - ($FORUM_TAB_GAP * ($FORUM_TAB_COUNT - 1))) / $FORUM_TAB_COUNT)
    Local $iBoxY = $iY + $FORUM_TAB_H
    Local $iBoxH = $iContentH + (2 * $FORUM_BOX_PAD)
    Local $iActiveX = $iX + ($g_iForumTab * ($iTabW + $FORUM_TAB_GAP))

    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, $iW, $iBoxH, $COLOR_WHITE)
    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, $iTabW, $FORUM_TAB_H, $COLOR_WHITE)

    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, $iTabW, 1, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, 1, $FORUM_TAB_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iActiveX + $iTabW - 1, $iY, 1, $FORUM_TAB_H, $COLOR_LIGHT_GREY)

    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, ($iActiveX - $iX) + 1, 1, $COLOR_LIGHT_GREY)
    Local $iRightSegX = $iActiveX + $iTabW - 1
    RenderOutGameUi_FillRect($hGfx, $iRightSegX, $iBoxY, ($iX + $iW) - $iRightSegX, 1, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, 1, $iBoxH, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX + $iW - 1, $iBoxY, 1, $iBoxH, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY + $iBoxH - 1, $iW, 1, $COLOR_LIGHT_GREY)

    Local $aKeys[$FORUM_TAB_COUNT] = ["Forum_TabThreads", "Forum_TabTips", "Forum_TabNpcs", "Forum_TabStudents"]
    For $i = 0 To $FORUM_TAB_COUNT - 1
        Local $iTabX = $iX + ($i * ($iTabW + $FORUM_TAB_GAP))
        Local $iFg = (($g_iForumTab = $i) ? $COLOR_BRAND_ORANGE : $COLOR_BRAND_TEAL_DARK)
        Local $sLabel = L10n_Get($aKeys[$i])
        Local $iUnread = ForumScreen_GetTabUnreadCount($i)
        If $iUnread > 0 Then $sLabel &= " (" & $iUnread & ")"
        Local $iTw = RenderOutGameUi_MeasureTextWidth($hGfx, $sLabel, 10, True)
        RenderOutGameUi_DrawText($hGfx, $sLabel, $iTabX + Int(($iTabW - $iTw) / 2), $iY + 8, 10, $iFg, True, $iTw + 8, 16)
        $g_aForumTabRects[$i][0] = $iTabX
        $g_aForumTabRects[$i][1] = $iY
        $g_aForumTabRects[$i][2] = $iTabW
        $g_aForumTabRects[$i][3] = $FORUM_TAB_H
    Next
EndFunc

; Sujets non lus d'un onglet.
Func ForumScreen_GetTabUnreadCount($iTab)
    Local $iCount = 0
    If ForumScreen_IsBestiaryTab($iTab) Then Return 0
    If $iTab = $FORUM_TAB_TIPS Then
        Local $aTips = Forum_GetUnlockedTipRows()
        For $i = 0 To UBound($aTips) - 1
            If Not Forum_IsTipRead($g_aForumTips[$aTips[$i]][$FORUM_TIP_ID]) Then $iCount += 1
        Next
        Return $iCount
    EndIf
    For $i = 0 To UBound($g_aForumThreads) - 1
        If Not $g_aForumThreads[$i][$FORUM_THREAD_READ] Then $iCount += 1
    Next
    Return $iCount
EndFunc

; Vue active : liste des sujets de l'onglet, ou sujet ouvert. Mesure ($bDraw =
; False) et dessin partagent le meme code ; renvoie la hauteur.
Func ForumScreen_LayoutView($hGfx, $iX, $iY, $iW, $bDraw)
    If $g_iForumTab = $FORUM_TAB_NPCS Then Return BestiaryScreen_LayoutNpcs($hGfx, $iX, $iY, $iW, $bDraw)
    If $g_iForumTab = $FORUM_TAB_STUDENTS Then Return BestiaryScreen_LayoutStudents($hGfx, $iX, $iY, $iW, $bDraw)
    If $g_iForumOpen >= 0 Then Return ForumScreen_LayoutOpen($hGfx, $iX, $iY, $iW, $bDraw)
    Return ForumScreen_LayoutList($hGfx, $iX, $iY, $iW, $bDraw)
EndFunc

;--- Liste des sujets ---------------------------------------------------------

Func ForumScreen_LayoutList($hGfx, $iX, $iY, $iW, $bDraw)
    Local $bTips = ($g_iForumTab = $FORUM_TAB_TIPS)
    Local $sIntro = L10n_Get(($bTips ? "Forum_TipsIntro" : "Forum_ThreadsIntro"))
    Local $iCurY = $iY + RenderOutGameUi_DrawWrappedRichText($hGfx, $sIntro, $iX, $iY, $iW, $FORUM_INTRO_FONT, _
            $COLOR_BRAND_TEAL_DARK, $FORUM_INTRO_LINE_H, $bDraw) + $FORUM_INTRO_GAP

    Local $aRows[0]
    If $bTips Then
        $aRows = Forum_GetUnlockedTipRows()
    Else
        ReDim $aRows[Forum_GetThreadCount()]
        For $i = 0 To UBound($aRows) - 1
            $aRows[$i] = $i
        Next
    EndIf
    If UBound($aRows) = 0 Then
        Local $sEmpty = L10n_Get(($bTips ? "Forum_TipsEmpty" : "Forum_ThreadsEmpty"))
        Return ($iCurY + RenderOutGameUi_DrawWrappedRichText($hGfx, $sEmpty, $iX, $iCurY, $iW, $FORUM_INTRO_FONT, _
                $COLOR_BRAND_TEAL_MUTED, $FORUM_INTRO_LINE_H, $bDraw)) - $iY
    EndIf

    For $i = 0 To UBound($aRows) - 1
        If $bDraw Then
            ForumScreen_DrawListRow($hGfx, $aRows[$i], $i, $iX, $iCurY, $iW)
            Local $n = UBound($g_aForumRowRects)
            ReDim $g_aForumRowRects[$n + 1][5]
            $g_aForumRowRects[$n][0] = $iX
            $g_aForumRowRects[$n][1] = $iCurY
            $g_aForumRowRects[$n][2] = $iW
            $g_aForumRowRects[$n][3] = $FORUM_ROW_H
            $g_aForumRowRects[$n][4] = $aRows[$i]
        EndIf
        $iCurY += $FORUM_ROW_H + $FORUM_ROW_GAP
    Next
    Return $iCurY - $FORUM_ROW_GAP - $iY
EndFunc

; Une ligne : portrait de l'auteur, titre, auteur (et mission), « new » si non lu.
Func ForumScreen_DrawListRow($hGfx, $iRow, $iIndex, $iX, $iY, $iW)
    Local $sTitle, $sMeta, $iAuthor, $bRead
    ForumScreen_GetRowInfo($iRow, $sTitle, $sMeta, $iAuthor, $bRead)

    Local $iBg = (Mod($iIndex, 2) = 0 ? $COLOR_LIGHT_GREY : $COLOR_WHITE)
    If $iIndex = $g_iForumHoverRow Then $iBg = $COLOR_HIGHLIGHT_YELLOW
    RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, $FORUM_ROW_H, $iBg)

    Local $iPortraitY = $iY + Int(($FORUM_ROW_H - $FORUM_PORTRAIT) / 2)
    ForumScreen_DrawAuthorPortrait($hGfx, $iAuthor, $iX + 6, $iPortraitY)
    Local $iTextX = $iX + 6 + $FORUM_PORTRAIT + 10
    Local $iTextW = $iW - ($iTextX - $iX) - 60
    RenderOutGameUi_DrawText($hGfx, $sTitle, $iTextX, $iY + 7, 11, ($bRead ? $SKILL_CHOICE_TEXT_COLOR : $COLOR_BRAND_ORANGE), True, $iTextW, 18)
    RenderOutGameUi_DrawText($hGfx, $sMeta, $iTextX, $iY + 27, 9, $COLOR_BRAND_TEAL_MUTED, False, $iTextW, 16)
    If Not $bRead Then
        Local $iNewW = Render_GetAssetWidth($ASSET_WWW_ICON_NEW)
        Local $iNewH = Render_GetAssetHeight($ASSET_WWW_ICON_NEW)
        Render_DrawAssetScreenToGraphics($hGfx, $ASSET_WWW_ICON_NEW, $iX + $iW - $iNewW - 8, $iY + Int(($FORUM_ROW_H - $iNewH) / 2), 1)
    EndIf
EndFunc

; Titre, ligne d'auteur, auteur et etat lu du sujet $iRow de l'onglet actif.
Func ForumScreen_GetRowInfo($iRow, ByRef $sTitle, ByRef $sMeta, ByRef $iAuthor, ByRef $bRead)
    If $g_iForumTab = $FORUM_TAB_TIPS Then
        $sTitle = L10n_Get($g_aForumTips[$iRow][$FORUM_TIP_TITLE_KEY])
        $iAuthor = $g_aForumTips[$iRow][$FORUM_TIP_AUTHOR]
        $sMeta = L10n_Get("Forum_TipMeta", __L10n_P("author", Forum_GetAuthorName($iAuthor)))
        $bRead = Forum_IsTipRead($g_aForumTips[$iRow][$FORUM_TIP_ID])
        Return
    EndIf
    $sTitle = Forum_GetThreadTitle($iRow)
    $iAuthor = Forum_GetThreadAuthor($iRow)
    Local $mMeta[]
    $mMeta["author"] = Forum_GetAuthorName($iAuthor)
    $mMeta["n"] = $g_aForumThreads[$iRow][$FORUM_THREAD_MISSION]
    $sMeta = L10n_Get("Forum_ThreadMeta", $mMeta)
    $bRead = $g_aForumThreads[$iRow][$FORUM_THREAD_READ]
EndFunc

; Portrait d'un auteur (0 = James) dans une case de $FORUM_PORTRAIT px. Un
; assistant : le buste de son sprite du jeu, comme au classement (issue #1361).
Func ForumScreen_DrawAuthorPortrait($hGfx, $iAuthor, $iX, $iY)
    If $iAuthor < 0 Then Return
    If $iAuthor = $RANKING_JAMES_ID Then
        RankingScreen_DrawImageFit($hGfx, $g_aAssets[$ASSET_WWW_ICON_JAMES_HEAD], $iX, $iY)
        Return
    EndIf
    Local $iRow = Ranking_GetRowById($iAuthor)
    If $iRow < 0 Or $iRow >= UBound($g_aRankingTeachers) Then Return
    Local $sCharacter = String($g_aRankingTeachers[$iRow][$RANKING_T_CHARACTER])
    If $sCharacter <> "" Then
        BestiaryScreen_DrawAssistantBust($hGfx, $sCharacter, $iX, $iY, $FORUM_PORTRAIT)
        Return
    EndIf
    If $iRow >= UBound($g_aForumImages) Then Return
    RankingScreen_DrawImageFit($hGfx, $g_aForumImages[$iRow], $iX, $iY)
EndFunc

;--- Sujet ouvert -------------------------------------------------------------

Func ForumScreen_LayoutOpen($hGfx, $iX, $iY, $iW, $bDraw)
    Local $iCurY = $iY
    ; Lien « Retour aux sujets ».
    Local $sBack = L10n_Get("Forum_Back")
    If $bDraw Then
        Local $iBackW = RenderOutGameUi_MeasureTextWidth($hGfx, $sBack, 10, True)
        RenderOutGameUi_DrawText($hGfx, $sBack, $iX, $iCurY + 2, 10, $COLOR_BRAND_TEAL, True, $iBackW + 8, 18)
        $g_aForumBackRect[0] = $iX
        $g_aForumBackRect[1] = $iCurY
        $g_aForumBackRect[2] = $iBackW + 8
        $g_aForumBackRect[3] = $FORUM_BACK_H
    EndIf
    $iCurY += $FORUM_BACK_H + 6

    Local $sTitle, $sMeta, $iAuthor, $bRead
    ForumScreen_GetRowInfo($g_iForumOpen, $sTitle, $sMeta, $iAuthor, $bRead)
    If $bDraw Then RenderOutGameUi_DrawText($hGfx, $sTitle, $iX, $iCurY, 13, $COLOR_BRAND_ORANGE, True, $iW, 22)
    $iCurY += 28

    ; Messages : une astuce n'en a qu'un ; un fil genere, ceux de son modele.
    If $g_iForumTab = $FORUM_TAB_TIPS Then
        $iCurY += ForumScreen_LayoutPost($hGfx, $iAuthor, L10n_Get($g_aForumTips[$g_iForumOpen][$FORUM_TIP_TEXT_KEY]), 0, $iX, $iCurY, $iW, $bDraw)
        Return $iCurY - $iY
    EndIf
    Local $mParams = ForumRules_ParseParams($g_aForumThreads[$g_iForumOpen][$FORUM_THREAD_PARAMS])
    Local $aPosts = Forum_GetTemplatePostRows($g_aForumThreads[$g_iForumOpen][$FORUM_THREAD_TEMPLATE])
    For $i = 0 To UBound($aPosts) - 1
        Local $sText = L10n_Get($g_aForumPosts[$aPosts[$i]][$FORUM_POST_TEXT_KEY], $mParams)
        $iCurY += ForumScreen_LayoutPost($hGfx, $g_aForumPosts[$aPosts[$i]][$FORUM_POST_AUTHOR], $sText, $i, $iX, $iCurY, $iW, $bDraw)
        $iCurY += $FORUM_POST_GAP
    Next
    Return $iCurY - $iY
EndFunc

; Un message : portrait et nom a gauche, texte enroule a droite. Renvoie sa
; hauteur.
Func ForumScreen_LayoutPost($hGfx, $iAuthor, $sText, $iIndex, $iX, $iY, $iW, $bDraw)
    Local $iTextX = $iX + $FORUM_POST_PAD + $FORUM_PORTRAIT + 12
    Local $iTextW = $iW - ($iTextX - $iX) - $FORUM_POST_PAD
    Local $iTextH = RenderOutGameUi_DrawWrappedRichText($hGfx, $sText, $iTextX, $iY + $FORUM_POST_PAD + 20, $iTextW, _
            $FORUM_POST_FONT, $SKILL_CHOICE_TEXT_COLOR, $FORUM_POST_LINE_H, False)
    Local $iH = $FORUM_POST_PAD + 20 + $iTextH + $FORUM_POST_PAD
    If $iH < $FORUM_PORTRAIT + (2 * $FORUM_POST_PAD) Then $iH = $FORUM_PORTRAIT + (2 * $FORUM_POST_PAD)
    If Not $bDraw Then Return $iH

    RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, $iH, (Mod($iIndex, 2) = 0 ? $COLOR_LIGHT_GREY : $COLOR_WHITE))
    RenderOutGameUi_DrawRect($hGfx, $iX, $iY, $iW - 1, $iH - 1, $COLOR_LIGHT_GREY)
    ForumScreen_DrawAuthorPortrait($hGfx, $iAuthor, $iX + $FORUM_POST_PAD, $iY + $FORUM_POST_PAD)
    RenderOutGameUi_DrawText($hGfx, Forum_GetAuthorName($iAuthor), $iTextX, $iY + $FORUM_POST_PAD, 11, $COLOR_BRAND_TEAL_DARK, True, $iTextW, 18)
    RenderOutGameUi_DrawWrappedRichText($hGfx, $sText, $iTextX, $iY + $FORUM_POST_PAD + 20, $iTextW, _
            $FORUM_POST_FONT, $SKILL_CHOICE_TEXT_COLOR, $FORUM_POST_LINE_H, True)
    Return $iH
EndFunc

;--- Colonne de gauche --------------------------------------------------------

Func ForumScreen_GetSideBlockY($iBaseY)
    Return $iBaseY + RenderOutGameUi_GetTopStatusHeight() + $FORUM_SIDE_GAP
EndFunc

; Encart jaune : sujets non lus, sujets gardes, astuces debloquees.
Func ForumScreen_GetSideLines()
    Local $aLines[3]
    Local $iUnread = Forum_GetUnreadCount()
    If $iUnread = 0 Then
        $aLines[0] = L10n_Get("Forum_SideUnreadNone")
    Else
        $aLines[0] = L10n_Get(($iUnread > 1 ? "Forum_SideUnreadPlural" : "Forum_SideUnreadSingular"), __L10n_P("n", $iUnread))
    EndIf
    Local $mThreads[]
    $mThreads["n"] = Forum_GetThreadCount()
    $mThreads["max"] = $FORUM_MAX_THREADS
    $aLines[1] = L10n_Get("Forum_SideThreads", $mThreads)
    Local $mTips[]
    $mTips["n"] = UBound(Forum_GetUnlockedTipRows())
    $mTips["total"] = UBound($g_aForumTips)
    $aLines[2] = L10n_Get("Forum_SideTips", $mTips)
    Return $aLines
EndFunc

Func ForumScreen_GetSideBlockHeight()
    Return (2 * $FORUM_SIDE_PAD) + 20 + (3 * $FORUM_SIDE_LINE_H)
EndFunc

Func ForumScreen_DrawSideBlock($hGfx, $iX, $iY, $iW)
    RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, ForumScreen_GetSideBlockHeight(), $COLOR_HIGHLIGHT_YELLOW)
    RenderOutGameUi_DrawText($hGfx, L10n_Get("Forum_SideTitle"), $iX + $FORUM_SIDE_PAD, $iY + $FORUM_SIDE_PAD, 11, _
            $SKILL_CHOICE_TEXT_COLOR, True, $iW - (2 * $FORUM_SIDE_PAD), 18)
    Local $aLines = ForumScreen_GetSideLines()
    Local $iLineY = $iY + $FORUM_SIDE_PAD + 20
    For $i = 0 To UBound($aLines) - 1
        RenderOutGameUi_DrawText($hGfx, $aLines[$i], $iX + $FORUM_SIDE_PAD, $iLineY, 9, $COLOR_BRAND_TEAL_DARK, ($i = 0), _
                $iW - (2 * $FORUM_SIDE_PAD), $FORUM_SIDE_LINE_H)
        $iLineY += $FORUM_SIDE_LINE_H
    Next
EndFunc

;--- Pastille du bandeau ------------------------------------------------------

; Pastille orange des sujets non lus, en haut a droite de l'icone « Forums »
; (RenderOutGameUi_DrawTopBar). $iIconX/$iIconY/$iIconW : case de l'icone.
Func ForumScreen_DrawUnreadBadge($hGfx, $iIconX, $iIconY, $iIconW)
    Local $iUnread = Forum_GetUnreadCount()
    If $iUnread <= 0 Then Return
    Local $sText = (($iUnread > 9) ? "9+" : String($iUnread))
    Local $iX = $iIconX + $iIconW - $FORUM_BADGE_SIZE
    Local $iY = $iIconY
    Local $hBrush = Render_CreateSolidBrush($COLOR_BRAND_ORANGE)
    If $hBrush <> 0 Then
        _GDIPlus_GraphicsFillEllipse($hGfx, $iX, $iY, $FORUM_BADGE_SIZE, $FORUM_BADGE_SIZE, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
    EndIf
    Local $iTw = RenderOutGameUi_MeasureTextWidth($hGfx, $sText, 8, True)
    RenderOutGameUi_DrawText($hGfx, $sText, $iX + Int(($FORUM_BADGE_SIZE - $iTw) / 2), $iY + 2, 8, $COLOR_WHITE, True, $iTw + 6, 14)
EndFunc

;--- Entrees ------------------------------------------------------------------

Func ForumScreen_UpdateHover($iMouseX, $iMouseY)
    If Not $g_bForumScreenActive Then
        $g_iOutUiHoveredXp = 0
        $g_iOutUiHoveredGrade = 0
        $g_iForumHoverRow = -1
        Return
    EndIf
    $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
    $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
    $g_iForumHoverRow = ForumScreen_GetRowAt($iMouseX, $iMouseY)
EndFunc

; Index (dans $g_aForumRowRects) de la ligne sous la souris, -1 sinon.
Func ForumScreen_GetRowAt($iMouseX, $iMouseY)
    If $g_iForumOpen >= 0 Then Return -1
    For $i = 0 To UBound($g_aForumRowRects) - 1
        If HitTest_PointInRectWH($iMouseX, $iMouseY, $g_aForumRowRects[$i][0], $g_aForumRowRects[$i][1], _
                $g_aForumRowRects[$i][2], $g_aForumRowRects[$i][3]) Then Return $i
    Next
    Return -1
EndFunc

; Clic : onglets, sujet de la liste, lien de retour, bestiaire. Renvoie True si
; consomme.
Func ForumScreen_HandleClick($iMouseX, $iMouseY)
    For $i = 0 To $FORUM_TAB_COUNT - 1
        Local $iW = Int($g_aForumTabRects[$i][2])
        Local $iH = Int($g_aForumTabRects[$i][3])
        If $iW <= 0 Or $iH <= 0 Then ContinueLoop
        If HitTest_PointInRectWH($iMouseX, $iMouseY, Int($g_aForumTabRects[$i][0]), Int($g_aForumTabRects[$i][1]), $iW, $iH) Then
            ForumScreen_SetTab($i)
            Return True
        EndIf
    Next
    If ForumScreen_IsBestiaryTab($g_iForumTab) Then
        ; Cases du bestiaire en coordonnees de base : la souris y est ramenee
        ; (zoom de la fenetre, issue #1340).
        Return BestiaryScreen_HandleClick(($g_iForumTab = $FORUM_TAB_NPCS), ZoomedPage_ToBaseX($iMouseX), _
                ZoomedPage_ToBaseY($iMouseY + $g_iForumScrollY), 0)
    EndIf
    If $g_iForumOpen >= 0 Then
        If $g_aForumBackRect[2] > 0 And HitTest_PointInRectWH($iMouseX, $iMouseY, $g_aForumBackRect[0], $g_aForumBackRect[1], _
                $g_aForumBackRect[2], $g_aForumBackRect[3]) Then
            ForumScreen_ShowList()
            Return True
        EndIf
        Return False
    EndIf
    Local $iHit = ForumScreen_GetRowAt($iMouseX, $iMouseY)
    If $iHit < 0 Then Return False
    ForumScreen_OpenRow($g_aForumRowRects[$iHit][4])
    Return True
EndFunc

; Retour arriere (issue #1319) : un sujet ouvert revient a la liste. Renvoie True
; si consomme ; sinon l'ecran precedent prend le relais (ScreenNav).
Func ForumScreen_HandleBack()
    If Not $g_bForumScreenActive Or $g_iForumOpen < 0 Then Return False
    ForumScreen_ShowList()
    Return True
EndFunc

; Molette : defilement de la page. Renvoie True si consomme.
Func ForumScreen_HandleScroll($iWheelDelta)
    If Not $g_bForumScreenActive Then Return False
    If $iWheelDelta > 0 Then
        $g_iForumScrollY -= $FORUM_WHEEL_STEP * ZoomedPage_GetZoom()
    Else
        $g_iForumScrollY += $FORUM_WHEEL_STEP * ZoomedPage_GetZoom()
    EndIf
    ForumScreen_ClampScroll()
    ; Les lignes ont bouge sous la souris : le survol sera recalcule au prochain
    ; mouvement.
    $g_iForumHoverRow = -1
    Return True
EndFunc
