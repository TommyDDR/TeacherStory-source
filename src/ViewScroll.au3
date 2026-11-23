#include-once

; ============================================================================
; Defilement de la fenetre (issue #1451)
; ----------------------------------------------------------------------------
; Le contenu d'un ecran peut etre plus grand que la fenetre : le zoom n'exige que
; la vue de jeu encadree. L'ecran est dessine en entier dans le buffer logique,
; comme s'il tenait, et Render_Present n'en copie que la partie visible, decalee
; du defilement.
;
; Deux reperes : la fenetre (zone cliente), et le buffer logique (celui de toute
; l'UI : dessin, rectangles de survol et de clic). Un point de la fenetre est au
; point + defilement du buffer. La conversion de la souris se fait en un seul
; endroit, PadFocus_GetCursorInfo ; le pointeur de la manette est deja dans le
; repere du buffer.
;
; Hub : il defile sur les deux axes, vue de jeu encadree centree a l'ouverture, au
; changement de zoom et de taille de fenetre ; sa position est gardee au passage
; par un autre ecran. Sa colonne de gauche accompagne le defilement vertical
; (RenderOutGameUi_GetLeftColumnOffsetY, issue #1457).
; Ecrans hors hub : defilement horizontal commun, depuis le bord gauche de leur
; feuille. En hauteur, Chez soi, classement, forums, choix de skill et choix de
; mission gardent leur defilement propre (leur page est recalculee a la hauteur
; de la fenetre) ; le bilan, le recapitulatif et les grandes vacances, qui n'en
; ont pas, prennent celui de la fenetre.
;
; Barres : une par axe qui deborde, dans la marge droite et basse de la fenetre,
; communes a tous les ecrans. Elles sont posees dans le buffer juste pour la copie
; a l'ecran puis les pixels recouverts lui sont rendus (meme principe que
; FpsOverlay). Piste et curseur se traitent avant le reste de l'interface.
; Regles pures : WindowLayoutRules.au3.
; ============================================================================

; Ecran affiche qui defile lui-meme en hauteur.
Global Enum $VIEW_SCROLL_PAGE_NONE = 0, $VIEW_SCROLL_PAGE_CHEZ_SOI, $VIEW_SCROLL_PAGE_RANKING, $VIEW_SCROLL_PAGE_FORUM, _
        $VIEW_SCROLL_PAGE_SKILL_CHOICE, $VIEW_SCROLL_PAGE_MISSION_CHOICE
Global Enum $VIEW_SCROLL_AXIS_X = 0, $VIEW_SCROLL_AXIS_Y, $VIEW_SCROLL_AXIS_COUNT
Global Const $VIEW_SCROLL_AXIS_NONE = -1

; Barre : epaisseur, ecart au bord de la fenetre, bande qui reagit a la souris et
; longueur minimale du curseur.
Global Const $VIEW_SCROLL_BAR_W = 5
Global Const $VIEW_SCROLL_BAR_PAD = 4
Global Const $VIEW_SCROLL_BAR_ZONE = $VIEW_SCROLL_BAR_W + 2 * $VIEW_SCROLL_BAR_PAD
Global Const $VIEW_SCROLL_BAR_MIN_THUMB = 28
; Cran de molette, en x1 (multiplie par le zoom, comme sur les autres ecrans).
Global Const $VIEW_SCROLL_WHEEL_STEP = 48
; Marge laissee autour d'une cible de la manette ramenee dans la fenetre.
Global Const $VIEW_SCROLL_TARGET_MARGIN = 16

; Defilement et defilement maximal, par axe.
Global $g_aViewScrollPos[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
Global $g_aViewScrollMax[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
; Derniere mise en page connue (fenetre et zoom, ecran, decalage de la zone de jeu).
Global $g_sViewScrollLayoutKey = ""
Global $g_iViewScrollPageKind = -1
Global $g_iViewScrollZoneOffsetY = 0
; Position du hub gardee pendant qu'un autre ecran est affiche.
Global $g_aViewScrollHubPos[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
Global $g_bViewScrollHubKept = False
; Barre dont le curseur est tire, et ecart de la souris au debut du curseur.
Global $g_iViewScrollDragAxis = $VIEW_SCROLL_AXIS_NONE
Global $g_iViewScrollDragGrab = 0
; Cible de la manette deja ramenee dans la fenetre.
Global $g_sViewScrollShownTarget = ""

; Sauvegarde des pixels du buffer sous chaque barre, le temps de la copie a
; l'ecran, et zones sauvees (x, y, largeur, hauteur ; largeur nulle = rien).
Global $g_aViewScrollSaveDC[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
Global $g_aViewScrollSaveBitmap[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
Global $g_aViewScrollSaveOldBitmap[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
Global $g_aViewScrollSaveW[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
Global $g_aViewScrollSaveH[$VIEW_SCROLL_AXIS_COUNT] = [0, 0]
Global $g_aViewScrollOverlayRect[$VIEW_SCROLL_AXIS_COUNT][4]

; --- Position -----------------------------------------------------------------

Func ViewScroll_GetX()
    Return $g_aViewScrollPos[$VIEW_SCROLL_AXIS_X]
EndFunc

Func ViewScroll_GetY()
    Return $g_aViewScrollPos[$VIEW_SCROLL_AXIS_Y]
EndFunc

; Vrai si l'ecran affiche depasse la fenetre (defilement propre d'une page exclu).
Func ViewScroll_IsScrollable()
    Return ($g_aViewScrollMax[$VIEW_SCROLL_AXIS_X] > 0 Or $g_aViewScrollMax[$VIEW_SCROLL_AXIS_Y] > 0)
EndFunc

; Taille de la fenetre sur un axe.
Func ViewScroll_GetClientSize($iAxis)
    If $iAxis = $VIEW_SCROLL_AXIS_X Then Return $g_tEngine[$ENGINE_WINDOW_WIDTH]
    Return $g_tEngine[$ENGINE_WINDOW_HEIGHT]
EndFunc

Func ViewScroll_SetPos($iX, $iY)
    $iX = WindowLayoutRules_ClampScroll($iX, $g_aViewScrollMax[$VIEW_SCROLL_AXIS_X])
    $iY = WindowLayoutRules_ClampScroll($iY, $g_aViewScrollMax[$VIEW_SCROLL_AXIS_Y])
    If $iX = $g_aViewScrollPos[$VIEW_SCROLL_AXIS_X] And $iY = $g_aViewScrollPos[$VIEW_SCROLL_AXIS_Y] Then Return
    $g_aViewScrollPos[$VIEW_SCROLL_AXIS_X] = $iX
    $g_aViewScrollPos[$VIEW_SCROLL_AXIS_Y] = $iY
    ViewScroll_OnMoved()
EndFunc

; La partie visible a change : le survol est a recalculer sous la souris, et les
; infobulles, bornees a la partie visible, a redessiner.
Func ViewScroll_OnMoved()
    $g_bHoverForceDirty = True
    PopupAnim_InvalidateKeys()
    $g_sOutUiBonusPopupKey = ""
    $g_sOutUiSeasonBreakPopupKey = ""
    $g_sChezSoiPopupCacheKey = ""
    $g_sMissionEndConfiscatedTipKey = ""
    RenderOutGameUi_RequestRedraw()
EndFunc

; Recale le defilement sur la taille logique courante (WindowZoom_SyncLogicalSize,
; au changement de fenetre et en debut d'image).
Func ViewScroll_Sync($iPageKind, $bSelfScroll)
    ; Geometrie de l'ecran affiche, lue ci-dessous.
    RenderOutGameUi_UpdateLayout()
    Local $sLayoutKey = $g_tEngine[$ENGINE_WINDOW_WIDTH] & "x" & $g_tEngine[$ENGINE_WINDOW_HEIGHT] & "z" & WindowZoom_GetZoom()
    Local $bLayoutChanged = ($sLayoutKey <> $g_sViewScrollLayoutKey)
    Local $bPageChanged = ($iPageKind <> $g_iViewScrollPageKind)
    Local $bHub = ($iPageKind = $OUT_UI_PAGE_HUB)
    ; Hub sans mission : la vue de jeu remonte a la place de la timeline.
    Local $iZoneOffsetY = ($bHub ? RenderOutGameUi_GetGameZoneOffsetY() : $g_iViewScrollZoneOffsetY)
    Local $bZoneMoved = ($iZoneOffsetY <> $g_iViewScrollZoneOffsetY)
    Local $iMaxX = WindowLayoutRules_MaxScroll($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_WINDOW_WIDTH])
    Local $iMaxY = WindowLayoutRules_MaxScroll($g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_WINDOW_HEIGHT])
    If $bSelfScroll Then $iMaxY = 0

    If Not $bLayoutChanged And Not $bPageChanged And Not $bZoneMoved And _
            $iMaxX = $g_aViewScrollMax[$VIEW_SCROLL_AXIS_X] And $iMaxY = $g_aViewScrollMax[$VIEW_SCROLL_AXIS_Y] Then Return

    If $bPageChanged And $g_iViewScrollPageKind = $OUT_UI_PAGE_HUB Then
        $g_aViewScrollHubPos[$VIEW_SCROLL_AXIS_X] = $g_aViewScrollPos[$VIEW_SCROLL_AXIS_X]
        $g_aViewScrollHubPos[$VIEW_SCROLL_AXIS_Y] = $g_aViewScrollPos[$VIEW_SCROLL_AXIS_Y]
        $g_bViewScrollHubKept = True
    EndIf
    If $bLayoutChanged Or $bZoneMoved Then $g_bViewScrollHubKept = False

    $g_sViewScrollLayoutKey = $sLayoutKey
    $g_iViewScrollPageKind = $iPageKind
    $g_iViewScrollZoneOffsetY = $iZoneOffsetY
    $g_aViewScrollMax[$VIEW_SCROLL_AXIS_X] = $iMaxX
    $g_aViewScrollMax[$VIEW_SCROLL_AXIS_Y] = $iMaxY
    $g_iViewScrollDragAxis = $VIEW_SCROLL_AXIS_NONE

    If Not $bHub Then
        If $bLayoutChanged Or $bPageChanged Then
            ViewScroll_SetPos(0, 0)
        Else
            ViewScroll_SetPos(ViewScroll_GetX(), ViewScroll_GetY())
        EndIf
    ElseIf $bLayoutChanged Or $bZoneMoved Then
        ViewScroll_CenterOnGameView()
    ElseIf $bPageChanged Then
        If $g_bViewScrollHubKept Then
            ViewScroll_SetPos($g_aViewScrollHubPos[$VIEW_SCROLL_AXIS_X], $g_aViewScrollHubPos[$VIEW_SCROLL_AXIS_Y])
        Else
            ViewScroll_CenterOnGameView()
        EndIf
    Else
        ViewScroll_SetPos(ViewScroll_GetX(), ViewScroll_GetY())
    EndIf
EndFunc

; Vue de jeu encadree centree dans la fenetre.
Func ViewScroll_CenterOnGameView()
    Local $iX, $iY, $iW, $iH
    ViewScroll_GetFrameRect($iX, $iY, $iW, $iH)
    ViewScroll_SetPos( _
            WindowLayoutRules_CenterScroll($iX, $iW, $g_tEngine[$ENGINE_WINDOW_WIDTH], $g_aViewScrollMax[$VIEW_SCROLL_AXIS_X]), _
            WindowLayoutRules_CenterScroll($iY, $iH, $g_tEngine[$ENGINE_WINDOW_HEIGHT], $g_aViewScrollMax[$VIEW_SCROLL_AXIS_Y]))
EndFunc

; Rectangle de la vue de jeu encadree, repere du buffer.
Func ViewScroll_GetFrameRect(ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    RenderOutGameUi_UpdateLayout()
    $iX = $OUT_UI_FRAME_X
    $iY = $OUT_UI_FRAME_Y + RenderOutGameUi_GetGameZoneOffsetY()
    $iW = $OUT_UI_FRAME_W * $g_iOutUiZoom
    $iH = $OUT_UI_FRAME_H * $g_iOutUiZoom
EndFunc

; Montre le rectangle (repere du buffer), avec le moins de defilement possible.
Func ViewScroll_EnsureVisible($iX, $iY, $iW, $iH)
    ViewScroll_SetPos( _
            WindowLayoutRules_ScrollToShow(ViewScroll_GetX(), $iX, $iW, $g_tEngine[$ENGINE_WINDOW_WIDTH], $g_aViewScrollMax[$VIEW_SCROLL_AXIS_X]), _
            WindowLayoutRules_ScrollToShow(ViewScroll_GetY(), $iY, $iH, $g_tEngine[$ENGINE_WINDOW_HEIGHT], $g_aViewScrollMax[$VIEW_SCROLL_AXIS_Y]))
EndFunc

; --- Infobulles ----------------------------------------------------------------

; Bornes d'une infobulle : la partie visible de la cible en cours de dessin. Vue
; de jeu : sa partie visible, en x1. Ecran de base des infobulles agrandies
; (ZoomedPage_BeginPopup) : la partie visible divisee par le zoom. Rien a defiler :
; toute la cible.
Func ViewScroll_GetPopupBounds(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    $iLeft = 0
    $iTop = 0
    $iRight = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    $iBottom = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    If Not ViewScroll_IsScrollable() Then Return

    ; Les barres recouvrent le bord de la fenetre.
    Local $iClientW = $g_tEngine[$ENGINE_WINDOW_WIDTH]
    Local $iClientH = $g_tEngine[$ENGINE_WINDOW_HEIGHT]
    If ViewScroll_GetMax($VIEW_SCROLL_AXIS_Y) > 0 Then $iClientW -= $VIEW_SCROLL_BAR_ZONE
    If ViewScroll_GetMax($VIEW_SCROLL_AXIS_X) > 0 Then $iClientH -= $VIEW_SCROLL_BAR_ZONE

    Local $iOriginX = 0, $iOriginY = 0, $iZoom = $g_iPopupSpaceZoom
    If $g_tEngine[$ENGINE_GAME_VIEW_GFX] <> 0 And $g_tEngine[$ENGINE_LOGICAL_GFX] = $g_tEngine[$ENGINE_GAME_VIEW_GFX] Then
        $iOriginX = $g_tEngine[$ENGINE_GAME_VIEW_X]
        $iOriginY = $g_tEngine[$ENGINE_GAME_VIEW_Y]
        $iZoom = $g_iOutUiZoom
    EndIf
    WindowLayoutRules_VisibleSpan(ViewScroll_GetX(), $iClientW, $iOriginX, $iZoom, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $iLeft, $iRight)
    WindowLayoutRules_VisibleSpan(ViewScroll_GetY(), $iClientH, $iOriginY, $iZoom, $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $iTop, $iBottom)
EndFunc

; Ramene une infobulle rectangulaire dans la partie visible.
Func ViewScroll_ClampPopup(ByRef $iX, ByRef $iY, $iW, $iH)
    Local $iLeft, $iTop, $iRight, $iBottom
    ViewScroll_GetPopupBounds($iLeft, $iTop, $iRight, $iBottom)
    $iX = WindowLayoutRules_ClampToSpan($iX, $iW, $iLeft, $iRight)
    $iY = WindowLayoutRules_ClampToSpan($iY, $iH, $iTop, $iBottom)
EndFunc

; Infobulle du HUD, au-dessus de son element : bornee en haut de la cible comme
; toujours, et a la partie visible seulement si l'ecran defile.
Func ViewScroll_ClampHudPopup(ByRef $iX, ByRef $iY, $iW, $iH)
    If ViewScroll_IsScrollable() Then
        ViewScroll_ClampPopup($iX, $iY, $iW, $iH)
    ElseIf $iY < 0 Then
        $iY = 0
    EndIf
EndFunc

; --- Defilement vertical d'une page --------------------------------------------

; Ecran affiche qui defile lui-meme en hauteur, dans l'ordre de priorite de
; RenderOutGameUi_GetPageKind.
Func ViewScroll_GetSelfPage()
    If Celebration_IsActive() Or GrandesVacances_IsActive() Then Return $VIEW_SCROLL_PAGE_NONE
    If ChezSoi_IsActive() Then Return $VIEW_SCROLL_PAGE_CHEZ_SOI
    If RankingScreen_IsActive() Then Return $VIEW_SCROLL_PAGE_RANKING
    If ForumScreen_IsActive() Then Return $VIEW_SCROLL_PAGE_FORUM
    If SkillChoice_IsActive() Then Return $VIEW_SCROLL_PAGE_SKILL_CHOICE
    If MissionEnd_IsActive() Then Return $VIEW_SCROLL_PAGE_NONE
    If Mission_ShouldChooseOffer() Then Return $VIEW_SCROLL_PAGE_MISSION_CHOICE
    Return $VIEW_SCROLL_PAGE_NONE
EndFunc

; Position et maximum d'un axe, defilement propre de la page compris.
Func ViewScroll_GetPos($iAxis)
    If $iAxis = $VIEW_SCROLL_AXIS_Y Then
        Switch ViewScroll_GetSelfPage()
            Case $VIEW_SCROLL_PAGE_CHEZ_SOI
                Return $g_iChezSoiScrollY
            Case $VIEW_SCROLL_PAGE_RANKING
                Return $g_iRankingScrollY
            Case $VIEW_SCROLL_PAGE_FORUM
                Return $g_iForumScrollY
            Case $VIEW_SCROLL_PAGE_SKILL_CHOICE
                Return $g_iSkillChoiceScrollY
            Case $VIEW_SCROLL_PAGE_MISSION_CHOICE
                Return $g_iOutUiMissionChoiceScrollY
        EndSwitch
    EndIf
    Return $g_aViewScrollPos[$iAxis]
EndFunc

Func ViewScroll_GetMax($iAxis)
    If $iAxis = $VIEW_SCROLL_AXIS_Y Then
        Switch ViewScroll_GetSelfPage()
            Case $VIEW_SCROLL_PAGE_CHEZ_SOI
                Return $g_iChezSoiMaxScrollY
            Case $VIEW_SCROLL_PAGE_RANKING
                Return $g_iRankingMaxScrollY
            Case $VIEW_SCROLL_PAGE_FORUM
                Return $g_iForumMaxScrollY
            Case $VIEW_SCROLL_PAGE_SKILL_CHOICE
                Return $g_iSkillChoiceMaxScrollY
            Case $VIEW_SCROLL_PAGE_MISSION_CHOICE
                Return $g_iOutUiMissionChoiceMaxScrollY
        EndSwitch
    EndIf
    Return $g_aViewScrollMax[$iAxis]
EndFunc

Func ViewScroll_SetAxisPos($iAxis, $iPos)
    If $iAxis = $VIEW_SCROLL_AXIS_X Then
        ViewScroll_SetPos($iPos, ViewScroll_GetY())
        Return
    EndIf
    Local $iPage = ViewScroll_GetSelfPage()
    If $iPage = $VIEW_SCROLL_PAGE_NONE Then
        ViewScroll_SetPos(ViewScroll_GetX(), $iPos)
        Return
    EndIf
    $iPos = WindowLayoutRules_ClampScroll($iPos, ViewScroll_GetMax($iAxis))
    If $iPos = ViewScroll_GetPos($iAxis) Then Return
    Switch $iPage
        Case $VIEW_SCROLL_PAGE_CHEZ_SOI
            $g_iChezSoiScrollY = $iPos
        Case $VIEW_SCROLL_PAGE_RANKING
            $g_iRankingScrollY = $iPos
        Case $VIEW_SCROLL_PAGE_FORUM
            $g_iForumScrollY = $iPos
            $g_iForumHoverRow = -1
        Case $VIEW_SCROLL_PAGE_SKILL_CHOICE
            $g_iSkillChoiceScrollY = $iPos
        Case $VIEW_SCROLL_PAGE_MISSION_CHOICE
            $g_iOutUiMissionChoiceScrollY = $iPos
    EndSwitch
    $g_bHoverForceDirty = True
EndFunc

; --- Molette et manette --------------------------------------------------------

; Cran de molette non consomme par l'ecran : defilement vertical de la fenetre.
; $iWheelDelta > 0 : vers le haut. Renvoie True si consomme.
Func ViewScroll_HandleWheel($iWheelDelta)
    Return ViewScroll_Step($VIEW_SCROLL_AXIS_Y, $iWheelDelta)
EndFunc

; Maj + molette : defilement horizontal ($iWheelDelta > 0 : vers la gauche).
Func ViewScroll_HandleWheelX($iWheelDelta)
    Return ViewScroll_Step($VIEW_SCROLL_AXIS_X, $iWheelDelta)
EndFunc

Func ViewScroll_Step($iAxis, $iWheelDelta)
    If $g_aViewScrollMax[$iAxis] <= 0 Then Return False
    Local $iStep = $VIEW_SCROLL_WHEEL_STEP * WindowZoom_GetZoom()
    If $iWheelDelta > 0 Then $iStep = -$iStep
    Local $iX = ViewScroll_GetX(), $iY = ViewScroll_GetY()
    If $iAxis = $VIEW_SCROLL_AXIS_X Then
        ViewScroll_SetPos($iX + $iStep, $iY)
    Else
        ViewScroll_SetPos($iX, $iY + $iStep)
    EndIf
    Return True
EndFunc

; Le defilement suit l'element vise a la manette (repere du buffer), une fois par
; cible : le joueur peut ensuite defiler au stick droit. Dans la vue de jeu, c'est
; toute la vue encadree qui est montree.
Func ViewScroll_FollowTarget($sTarget, $iX, $iY, $iW, $iH)
    If $sTarget = $g_sViewScrollShownTarget Then Return
    $g_sViewScrollShownTarget = $sTarget
    If Not ViewScroll_IsScrollable() Then Return
    If $g_iViewScrollPageKind = $OUT_UI_PAGE_HUB Then
        Local $iFx, $iFy, $iFw, $iFh
        ViewScroll_GetFrameRect($iFx, $iFy, $iFw, $iFh)
        If $iX >= $iFx And $iY >= $iFy And $iX + $iW <= $iFx + $iFw And $iY + $iH <= $iFy + $iFh Then
            ViewScroll_EnsureVisible($iFx, $iFy, $iFw, $iFh)
            Return
        EndIf
    EndIf
    Local $iRestY = $iY - RenderOutGameUi_GetLeftColumnOffsetY()
    ViewScroll_EnsureVisible($iX - $VIEW_SCROLL_TARGET_MARGIN, $iY - $VIEW_SCROLL_TARGET_MARGIN, _
            $iW + 2 * $VIEW_SCROLL_TARGET_MARGIN, $iH + 2 * $VIEW_SCROLL_TARGET_MARGIN)

    ; Colonne de gauche du hub plus haute que la fenetre : en descendant avec le
    ; defilement, elle peut laisser la cible sous la fenetre. Elle ne remonte alors
    ; qu'une fois la colonne a sa butee.
    If $g_iViewScrollPageKind <> $OUT_UI_PAGE_HUB Or Not RenderOutGameUi_IsInLeftColumn($iX, $iY, $iW) Then Return
    Local $iBottom = $iRestY + RenderOutGameUi_GetLeftColumnOffsetY() + $iH
    If $iBottom <= ViewScroll_GetY() + $g_tEngine[$ENGINE_WINDOW_HEIGHT] Then Return
    ViewScroll_SetPos(ViewScroll_GetX(), $iRestY + RenderOutGameUi_GetLeftColumnMaxOffsetY() + $iH + _
            $VIEW_SCROLL_TARGET_MARGIN - $g_tEngine[$ENGINE_WINDOW_HEIGHT])
EndFunc

; --- Barres : geometrie et souris ------------------------------------------------

; Piste et curseur de la barre d'un axe, le long de cet axe, repere de la fenetre.
; False si l'axe ne deborde pas.
Func ViewScroll_GetBar($iAxis, ByRef $iTrackStart, ByRef $iTrackLen, ByRef $iThumbStart, ByRef $iThumbLen)
    Local $iMax = ViewScroll_GetMax($iAxis)
    If $iMax <= 0 Then Return False
    Local $iOther = ($iAxis = $VIEW_SCROLL_AXIS_X ? $VIEW_SCROLL_AXIS_Y : $VIEW_SCROLL_AXIS_X)
    $iTrackStart = 0
    If $iAxis = $VIEW_SCROLL_AXIS_Y Then
        Switch ViewScroll_GetSelfPage()
            Case $VIEW_SCROLL_PAGE_CHEZ_SOI, $VIEW_SCROLL_PAGE_RANKING, $VIEW_SCROLL_PAGE_FORUM
                ; Sous le bandeau, au niveau de la feuille.
                $iTrackStart = $OUT_UI_PAPER_Y
        EndSwitch
    EndIf
    $iTrackLen = ViewScroll_GetClientSize($iAxis) - $iTrackStart
    ; Coin laisse libre quand les deux barres sont la.
    If ViewScroll_GetMax($iOther) > 0 Then $iTrackLen -= $VIEW_SCROLL_BAR_ZONE
    If $iTrackLen <= 0 Then Return False
    $iThumbLen = WindowLayoutRules_BarThumbSize($iTrackLen, $iMax, $VIEW_SCROLL_BAR_MIN_THUMB)
    $iThumbStart = $iTrackStart + WindowLayoutRules_BarThumbOffset($iTrackLen, $iThumbLen, ViewScroll_GetPos($iAxis), $iMax)
    Return True
EndFunc

; Souris sur les barres, avant le reste de l'interface : curseur tire, clic sur la
; piste (une fenetre plus loin). Renvoie True si la souris est aux barres.
Func ViewScroll_HandleMouse($bLeftDown, $bLeftPressed)
    ; Souris reelle seulement : la manette defile en suivant sa cible.
    Local $aMouse = PadFocus_GetWindowMouse()
    If Not IsArray($aMouse) Then
        $g_iViewScrollDragAxis = $VIEW_SCROLL_AXIS_NONE
        Return False
    EndIf
    If Not $bLeftDown Then $g_iViewScrollDragAxis = $VIEW_SCROLL_AXIS_NONE

    Local $iTrackStart = 0, $iTrackLen = 0, $iThumbStart = 0, $iThumbLen = 0
    If $g_iViewScrollDragAxis <> $VIEW_SCROLL_AXIS_NONE Then
        If ViewScroll_GetBar($g_iViewScrollDragAxis, $iTrackStart, $iTrackLen, $iThumbStart, $iThumbLen) Then
            Local $iOffset = $aMouse[$g_iViewScrollDragAxis] - $g_iViewScrollDragGrab - $iTrackStart
            ViewScroll_SetAxisPos($g_iViewScrollDragAxis, WindowLayoutRules_BarScrollFromThumb($iTrackLen, $iThumbLen, _
                    $iOffset, ViewScroll_GetMax($g_iViewScrollDragAxis)))
        EndIf
        Return True
    EndIf

    For $iAxis = 0 To $VIEW_SCROLL_AXIS_COUNT - 1
        If Not ViewScroll_GetBar($iAxis, $iTrackStart, $iTrackLen, $iThumbStart, $iThumbLen) Then ContinueLoop
        Local $iOther = ($iAxis = $VIEW_SCROLL_AXIS_X ? $VIEW_SCROLL_AXIS_Y : $VIEW_SCROLL_AXIS_X)
        Local $iAlong = $aMouse[$iAxis]
        Local $iAcross = $aMouse[$iOther]
        Local $iEdge = ViewScroll_GetClientSize($iOther)
        If $iAcross < $iEdge - $VIEW_SCROLL_BAR_ZONE Or $iAcross >= $iEdge Then ContinueLoop
        If $iAlong < $iTrackStart Or $iAlong >= $iTrackStart + $iTrackLen Then ContinueLoop
        If $bLeftPressed Then
            If $iAlong >= $iThumbStart And $iAlong < $iThumbStart + $iThumbLen Then
                $g_iViewScrollDragAxis = $iAxis
                $g_iViewScrollDragGrab = $iAlong - $iThumbStart
            ElseIf $iAlong < $iThumbStart Then
                ViewScroll_SetAxisPos($iAxis, ViewScroll_GetPos($iAxis) - ViewScroll_GetClientSize($iAxis))
            Else
                ViewScroll_SetAxisPos($iAxis, ViewScroll_GetPos($iAxis) + ViewScroll_GetClientSize($iAxis))
            EndIf
        EndIf
        Return True
    Next
    Return False
EndFunc

; --- Barres : dessin --------------------------------------------------------------

; Avant la copie a l'ecran de Render_Present : sauve les pixels du buffer sous les
; barres puis les pose. True si ViewScroll_EndPresentOverlay doit suivre.
Func ViewScroll_BeginPresentOverlay()
    Local $hMemDC = $g_tEngine[$ENGINE_PRESENT_MEM_DC]
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hMemDC = 0 Or $hGfx = 0 Then Return False

    Local $bAny = False
    Local $iTrackStart = 0, $iTrackLen = 0, $iThumbStart = 0, $iThumbLen = 0
    For $iAxis = 0 To $VIEW_SCROLL_AXIS_COUNT - 1
        $g_aViewScrollOverlayRect[$iAxis][2] = 0
        If Not ViewScroll_GetBar($iAxis, $iTrackStart, $iTrackLen, $iThumbStart, $iThumbLen) Then ContinueLoop
        Local $iX, $iY, $iW, $iH
        If $iAxis = $VIEW_SCROLL_AXIS_Y Then
            $iX = ViewScroll_GetX() + $g_tEngine[$ENGINE_WINDOW_WIDTH] - $VIEW_SCROLL_BAR_PAD - $VIEW_SCROLL_BAR_W
            $iY = ViewScroll_GetY() + $iTrackStart
            $iW = $VIEW_SCROLL_BAR_W
            $iH = $iTrackLen
        Else
            $iX = ViewScroll_GetX() + $iTrackStart
            $iY = ViewScroll_GetY() + $g_tEngine[$ENGINE_WINDOW_HEIGHT] - $VIEW_SCROLL_BAR_PAD - $VIEW_SCROLL_BAR_W
            $iW = $iTrackLen
            $iH = $VIEW_SCROLL_BAR_W
        EndIf
        If Not ViewScroll_EnsureSaveResources($iAxis, $iW, $iH) Then ContinueLoop

        ; Les dessins GDI+ de l'image doivent etre dans le buffer avant la sauvegarde.
        If Not $bAny Then
            Layer_FlushGraphics($hGfx)
            Layer_FlushGraphicsGdi()
            $bAny = True
        EndIf
        _WinAPI_BitBlt($g_aViewScrollSaveDC[$iAxis], 0, 0, $iW, $iH, $hMemDC, $iX, $iY, $SRCCOPY)
        $g_aViewScrollOverlayRect[$iAxis][0] = $iX
        $g_aViewScrollOverlayRect[$iAxis][1] = $iY
        $g_aViewScrollOverlayRect[$iAxis][2] = $iW
        $g_aViewScrollOverlayRect[$iAxis][3] = $iH
        Layer_FlushGraphicsGdi()

        RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, $iH, $COLOR_BRAND_TEAL_FADED)
        If $iAxis = $VIEW_SCROLL_AXIS_Y Then
            RenderOutGameUi_FillRect($hGfx, $iX, $iY + $iThumbStart - $iTrackStart, $iW, $iThumbLen, $COLOR_BRAND_TEAL)
        Else
            RenderOutGameUi_FillRect($hGfx, $iX + $iThumbStart - $iTrackStart, $iY, $iThumbLen, $iH, $COLOR_BRAND_TEAL)
        EndIf
        Layer_FlushGraphics($hGfx)
    Next
    Return $bAny
EndFunc

; Apres la copie a l'ecran : rend au buffer les pixels des barres.
Func ViewScroll_EndPresentOverlay()
    For $iAxis = 0 To $VIEW_SCROLL_AXIS_COUNT - 1
        If $g_aViewScrollOverlayRect[$iAxis][2] <= 0 Then ContinueLoop
        _WinAPI_BitBlt($g_tEngine[$ENGINE_PRESENT_MEM_DC], $g_aViewScrollOverlayRect[$iAxis][0], $g_aViewScrollOverlayRect[$iAxis][1], _
                $g_aViewScrollOverlayRect[$iAxis][2], $g_aViewScrollOverlayRect[$iAxis][3], $g_aViewScrollSaveDC[$iAxis], 0, 0, $SRCCOPY)
    Next
    Layer_FlushGraphicsGdi()
EndFunc

; Calque de sauvegarde d'un axe, au moins $iW x $iH, cree a la demande.
Func ViewScroll_EnsureSaveResources($iAxis, $iW, $iH)
    If $g_aViewScrollSaveDC[$iAxis] = 0 Then
        $g_aViewScrollSaveDC[$iAxis] = _WinAPI_CreateCompatibleDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
        If $g_aViewScrollSaveDC[$iAxis] = 0 Then Return False
        Render_RegisterDisposer("ViewScroll_Dispose")
    EndIf
    If $iW <= $g_aViewScrollSaveW[$iAxis] And $iH <= $g_aViewScrollSaveH[$iAxis] Then Return True

    If $g_aViewScrollSaveBitmap[$iAxis] <> 0 Then
        _WinAPI_SelectObject($g_aViewScrollSaveDC[$iAxis], $g_aViewScrollSaveOldBitmap[$iAxis])
        _WinAPI_DeleteObject($g_aViewScrollSaveBitmap[$iAxis])
        $g_aViewScrollSaveBitmap[$iAxis] = 0
    EndIf
    Local $iNewW = ($iW > $g_aViewScrollSaveW[$iAxis] ? $iW : $g_aViewScrollSaveW[$iAxis])
    Local $iNewH = ($iH > $g_aViewScrollSaveH[$iAxis] ? $iH : $g_aViewScrollSaveH[$iAxis])
    $g_aViewScrollSaveW[$iAxis] = 0
    $g_aViewScrollSaveH[$iAxis] = 0
    $g_aViewScrollSaveBitmap[$iAxis] = _WinAPI_CreateDIB($iNewW, $iNewH)
    If $g_aViewScrollSaveBitmap[$iAxis] = 0 Then Return False
    $g_aViewScrollSaveOldBitmap[$iAxis] = _WinAPI_SelectObject($g_aViewScrollSaveDC[$iAxis], $g_aViewScrollSaveBitmap[$iAxis])
    $g_aViewScrollSaveW[$iAxis] = $iNewW
    $g_aViewScrollSaveH[$iAxis] = $iNewH
    Return True
EndFunc

Func ViewScroll_Dispose()
    For $iAxis = 0 To $VIEW_SCROLL_AXIS_COUNT - 1
        If $g_aViewScrollSaveBitmap[$iAxis] <> 0 Then
            _WinAPI_SelectObject($g_aViewScrollSaveDC[$iAxis], $g_aViewScrollSaveOldBitmap[$iAxis])
            _WinAPI_DeleteObject($g_aViewScrollSaveBitmap[$iAxis])
        EndIf
        If $g_aViewScrollSaveDC[$iAxis] <> 0 Then _WinAPI_DeleteDC($g_aViewScrollSaveDC[$iAxis])
        $g_aViewScrollSaveDC[$iAxis] = 0
        $g_aViewScrollSaveBitmap[$iAxis] = 0
        $g_aViewScrollSaveOldBitmap[$iAxis] = 0
        $g_aViewScrollSaveW[$iAxis] = 0
        $g_aViewScrollSaveH[$iAxis] = 0
    Next
EndFunc
