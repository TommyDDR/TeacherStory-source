#include-once

; Timeline de l'UI hors-jeu (issue #521) : geometrie des cellules, scroll,
; rendu de la frise et de sa navigation. Fonctions extraites de RenderOutGameUi
; sans modification ; globals/constantes/primitives restent dans RenderOutGameUi
; (inclus avant ce fichier) et sont vus au runtime.

Func RenderOutGameUi_GetTimelineCellSpriteAsset($iCellIndex)
    If Mission_IsSickLeaveRestCell($iCellIndex) Then
        Return $ASSET_WWW_TIMELINE_CELL_ARRET_MALADIE
    EndIf
    Return ((Mod($iCellIndex, 2) = 0) ? $ASSET_WWW_TIMELINE_CELL_COURS : $ASSET_WWW_TIMELINE_CELL_MIDISOIR)
EndFunc

Func RenderOutGameUi_GetTimelineCellWidth($iCellIndex)
    Local $iAssetW = Render_GetAssetWidth(RenderOutGameUi_GetTimelineCellSpriteAsset($iCellIndex))
    If $iAssetW <= 0 Then Return 0
    ; La cellule "arret maladie" ne contient que 2 sprites (active / passee),
    ; les autres en contiennent 4 (active / future / passee / defaite).
    Local $iSpriteCount = (Mission_IsSickLeaveRestCell($iCellIndex) ? 2 : 4)
    Return Int($iAssetW / $iSpriteCount)
EndFunc

Func RenderOutGameUi_GetTimelineCellSpriteHeight()
    Local $iH = Render_GetAssetHeight($ASSET_WWW_TIMELINE_CELL_COURS)
    If $iH <= 0 Then $iH = $OUT_UI_TIMELINE_H
    Return $iH
EndFunc

Func RenderOutGameUi_GetTimelineCellSpriteOffsetY()
    Return Int((RenderOutGameUi_GetTimelineCellSpriteHeight() - $OUT_UI_TIMELINE_H) / 2)
EndFunc

Func RenderOutGameUi_GetTimelineCellAbsX($iCellIndex)
    Local $iAbsX = 0
    For $i = 0 To $iCellIndex - 1
        $iAbsX += RenderOutGameUi_GetTimelineCellWidth($i)
    Next
    Return $iAbsX
EndFunc

Func RenderOutGameUi_GetTimelineTotalCells()
    ; La timeline affiche MAX_ROUNDS * 2 rounds (un round = un lot
    ; "cours + scene de pause", soit cours+staff_room ou cours+home),
    ; ce qui donne MAX_ROUNDS * 4 cellules au total.
    Local $iRounds = Int($g_tMission[$MISSION_MAX_ROUNDS])
    If $iRounds < 1 Then $iRounds = 1
    Return $iRounds * 4
EndFunc

Func RenderOutGameUi_GetTimelineCellsWidth()
    Return RenderOutGameUi_GetTimelineCellAbsX(RenderOutGameUi_GetTimelineTotalCells())
EndFunc

Func RenderOutGameUi_GetTimelineInnerX()
    Return $OUT_UI_TIMELINE_X + $OUT_UI_TIMELINE_NAV_W
EndFunc

Func RenderOutGameUi_GetTimelineInnerW()
    Local $iRightNavX = $OUT_UI_FRAME_X + $OUT_UI_FRAME_W - $OUT_UI_TIMELINE_NAV_W
    Return $iRightNavX - RenderOutGameUi_GetTimelineInnerX()
EndFunc

Func RenderOutGameUi_GetTimelineMaxScrollPx()
    Local $iInnerW = RenderOutGameUi_GetTimelineInnerW()
    Local $iCellsW = RenderOutGameUi_GetTimelineCellsWidth()
    Local $iMaxScroll = $iCellsW - $iInnerW
    If $iMaxScroll < 0 Then $iMaxScroll = 0
    Return $iMaxScroll
EndFunc

Func RenderOutGameUi_GetTimelineEndBonusBoundaryAbsX()
    Local $iCourses = Int($g_tMission[$MISSION_MAX_ROUNDS])
    If $iCourses < 1 Then $iCourses = 1
    Return RenderOutGameUi_GetTimelineCellAbsX($iCourses * 2)
EndFunc

Func RenderOutGameUi_ComputeAutoCenterScrollPx($iActiveCell)
    Local $iInnerW = RenderOutGameUi_GetTimelineInnerW()
    Local $iActiveAbsX = RenderOutGameUi_GetTimelineCellAbsX($iActiveCell)
    Local $iActiveCellW = RenderOutGameUi_GetTimelineCellWidth($iActiveCell)
    Local $iActiveCenter = $iActiveAbsX + Int($iActiveCellW / 2)

    Local $iScrollPx = $iActiveCenter - Int($iInnerW / 2)
    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()
    If $iScrollPx < 0 Then $iScrollPx = 0
    If $iScrollPx > $iMaxScroll Then $iScrollPx = $iMaxScroll
    Return $iScrollPx
EndFunc

Func RenderOutGameUi_GetTimelineScrollPx()
    Local $iActiveCell = RenderOutGameUi_GetActiveTimelineCell()
    If $iActiveCell <> $g_iOutUiTimelineLastCenteredCell Then
        $g_iOutUiTimelineScrollPx = RenderOutGameUi_ComputeAutoCenterScrollPx($iActiveCell)
        $g_iOutUiTimelineLastCenteredCell = $iActiveCell
    EndIf

    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()
    If $g_iOutUiTimelineScrollPx < 0 Then $g_iOutUiTimelineScrollPx = 0
    If $g_iOutUiTimelineScrollPx > $iMaxScroll Then $g_iOutUiTimelineScrollPx = $iMaxScroll
    Return $g_iOutUiTimelineScrollPx
EndFunc

Func RenderOutGameUi_DrawTimelineCellSprite($hGraphics, $iCellIndex, $iActiveCell, $iCellW, $iScreenX, $iY)
    Local $iAsset = RenderOutGameUi_GetTimelineCellSpriteAsset($iCellIndex)
    If $g_aAssets[$iAsset] = 0 Then Return

    Local $bCourse = (Mod($iCellIndex, 2) = 0)
    Local $iSpriteIndex
    If Mission_IsSickLeaveRestCell($iCellIndex) Then
        ; Cellule "arret maladie" : 2 sprites seulement, pas de cas "future"
        ; (la cellule n'existe qu'apres le game over, elle est donc active ou passee).
        $iSpriteIndex = ($iCellIndex = $iActiveCell ? 0 : 1)
    ElseIf $bCourse And Mission_IsDefeatedCourseCell($iCellIndex) Then
        $iSpriteIndex = 3
    ElseIf Not $bCourse And Mission_IsSickLeaveTriggerCell($iCellIndex) Then
        ; Pause d'ou un arret-maladie volontaire a ete declenche : 4e sprite
        ; de cell_midisoir.png, comme un cours defaite pour cell_cours.png.
        $iSpriteIndex = 3
    ElseIf $iCellIndex = $iActiveCell Then
        $iSpriteIndex = 0
    ElseIf $iCellIndex < $iActiveCell Then
        $iSpriteIndex = 2
    Else
        $iSpriteIndex = 1
    EndIf

    Local $iAssetH = RenderOutGameUi_GetTimelineCellSpriteHeight()
    Local $iOffsetY = RenderOutGameUi_GetTimelineCellSpriteOffsetY()
    Local $iSrcX = $iSpriteIndex * $iCellW
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], _
            $iSrcX, 0, $iCellW, $iAssetH, _
            $iScreenX, $iY - $iOffsetY, $iCellW, $iAssetH)
EndFunc

Func RenderOutGameUi_DrawTimeline($hGraphics)
    Local $iY = $OUT_UI_TIMELINE_Y
    Local $iLeftNavX = $OUT_UI_TIMELINE_X
    Local $iRightNavX = $OUT_UI_FRAME_X + $OUT_UI_FRAME_W - $OUT_UI_TIMELINE_NAV_W
    Local $iInnerX = RenderOutGameUi_GetTimelineInnerX()
    Local $iInnerW = RenderOutGameUi_GetTimelineInnerW()

    ; Cles des libelles, resolues a chaque rendu (changement de langue a chaud).
    ; Cases paires = cours, impaires = midi / soir.
    Local $aLabelKeys[4] = ["OutUi_TimelineCourse", "OutUi_TimelineNoon", "OutUi_TimelineCourse", "OutUi_TimelineEvening"]
    Local $iActiveCell = RenderOutGameUi_GetActiveTimelineCell()
    Local $iTotalCells = RenderOutGameUi_GetTimelineTotalCells()
    Local $iCellsW = RenderOutGameUi_GetTimelineCellsWidth()
    Local $iEndBonusW = Render_GetAssetWidth($ASSET_WWW_TIMELINE_END_BONUS)
    Local $iEndBonusH = Render_GetAssetHeight($ASSET_WWW_TIMELINE_END_BONUS)
    Local $iScrollPx = RenderOutGameUi_GetTimelineScrollPx()
    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()

    _GDIPlus_GraphicsSetClipRect($hGraphics, $iInnerX, $iY - 8, $iInnerW, $OUT_UI_TIMELINE_H + 16)

    RenderOutGameUi_FillRect($hGraphics, $iInnerX, $iY, $iInnerW, $OUT_UI_TIMELINE_H, $COLOR_WHITE)

    ; Cours ajoutes par les objectifs bonus (issue #1187) : une bande rose derriere
    ; leurs cases, du marqueur de fin d'origine au nouveau (fin_bonus_avecobjectifbonus).
    Local $iBonusCount = Mission_GetBonusObjectiveCount()
    If $iBonusCount > 0 Then
        Local $iBaseCourses = BonusStudentRules_BaseCourses(Int($g_tMission[$MISSION_MAX_ROUNDS]), $iBonusCount)
        Local $iBandX = $iInnerX + RenderOutGameUi_GetTimelineCellAbsX($iBaseCourses * 2) - $iScrollPx
        Local $iBandW = RenderOutGameUi_GetTimelineEndBonusBoundaryAbsX() - RenderOutGameUi_GetTimelineCellAbsX($iBaseCourses * 2)
        ; Sur toute la hauteur des sprites de case : la bande se voit dans leurs
        ; marges transparentes, comme un cadre autour des cours ajoutes.
        If $iBandW > 0 Then
            RenderOutGameUi_FillRect($hGraphics, $iBandX, $iY - RenderOutGameUi_GetTimelineCellSpriteOffsetY(), $iBandW, _
                    RenderOutGameUi_GetTimelineCellSpriteHeight(), $COLOR_TIMELINE_BONUS_BAND)
        EndIf
    EndIf

    ; Une mission courte ne remplit pas la frise (8 cases pour 2 cours) : les
    ; cases suivantes continuent le calendrier jusqu'au bord droit (issue
    ; #1175). Elles ne comptent pas dans le defilement, borne aux cases de la
    ; mission : des que la frise deborde, elles restent hors champ.
    Local $iAbsX = 0
    Local $i = 0
    While $i < $iTotalCells Or ($iAbsX - $iScrollPx) < $iInnerW
        Local $sLabel = L10n_Get($aLabelKeys[Mod($i, 4)])
        Local $bCourse = (Mod($i, 2) = 0)
        Local $iCellW = RenderOutGameUi_GetTimelineCellWidth($i)
        Local $iScreenX = $iInnerX + $iAbsX - $iScrollPx
        If ($iScreenX + $iCellW) > $iInnerX And $iScreenX < ($iInnerX + $iInnerW) Then
            Local $bActive = ($i = $iActiveCell)
            RenderOutGameUi_DrawTimelineCellSprite($hGraphics, $i, $iActiveCell, $iCellW, $iScreenX, $iY)
            If $bActive Then
                Local $iHeadW = Render_GetAssetWidth($ASSET_WWW_ICON_JAMES_HEAD)
                Local $iHeadH = Render_GetAssetHeight($ASSET_WWW_ICON_JAMES_HEAD)
                Local $iSpriteH = RenderOutGameUi_GetTimelineCellSpriteHeight()
                Local $iSpriteOffsetY = RenderOutGameUi_GetTimelineCellSpriteOffsetY()
                Local $iHeadX = $iScreenX + Int(($iCellW - $iHeadW) / 2)
                Local $iHeadY = ($iY - $iSpriteOffsetY) + Int(($iSpriteH - $iHeadH) / 2)
                Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_JAMES_HEAD, $iHeadX, $iHeadY, 1)
            ElseIf Mission_IsSickLeaveRestCell($i) Then
                ; Cellule "arret maladie" non active (passee) : libelle blanc.
                Local $sSickLabel = L10n_Get("OutUi_SickLeave")
                Local $iTextY = $iY + Int(($OUT_UI_TIMELINE_H - 16) / 2) + 1
                RenderOutGameUi_DrawTextCentered($hGraphics, $sSickLabel, $iScreenX, $iTextY, $iCellW, 16, 8, $COLOR_WHITE, False)
            ElseIf Not ($bCourse And Mission_IsDefeatedCourseCell($i)) And Not (Not $bCourse And Mission_IsSickLeaveTriggerCell($i)) Then
                Local $iTextSize = ($bCourse ? 9 : 8)
                Local $iTextY = $iY + Int(($OUT_UI_TIMELINE_H - 16) / 2) + 1
                Local $iTextColor = ($i < $iActiveCell ? 0xFF948669 : $COLOR_BRAND_ORANGE)
                RenderOutGameUi_DrawTextCentered($hGraphics, $sLabel, $iScreenX, $iTextY, $iCellW, 16, $iTextSize, $iTextColor, $bCourse)
            EndIf
        EndIf
        $iAbsX += $iCellW
        ; Garde-fou : sans sprite de case (largeur nulle), pas de remplissage.
        If $iCellW <= 0 And $i >= $iTotalCells Then ExitLoop
        $i += 1
    WEnd

    If $iEndBonusW > 0 And $g_aAssets[$ASSET_WWW_TIMELINE_END_BONUS] <> 0 Then
        Local $iBonusBoundaryAbsX = RenderOutGameUi_GetTimelineEndBonusBoundaryAbsX()
        Local $iBonusScreenX = $iInnerX + $iBonusBoundaryAbsX - $iScrollPx - Int($iEndBonusW / 2)
        If ($iBonusScreenX + $iEndBonusW) > $iInnerX And $iBonusScreenX < ($iInnerX + $iInnerW) Then
            Local $iBonusY = $iY + Int(($OUT_UI_TIMELINE_H - $iEndBonusH) / 2)
            Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_TIMELINE_END_BONUS, $iBonusScreenX, $iBonusY, 1)
        EndIf
    EndIf

    _GDIPlus_GraphicsResetClip($hGraphics)

    Local $bLeftEnabled = ($iScrollPx > 0)
    Local $bRightEnabled = ($iScrollPx < $iMaxScroll)
    RenderOutGameUi_DrawTimelineNav($hGraphics, $iLeftNavX, $iY, False, $bLeftEnabled)
    RenderOutGameUi_DrawTimelineNav($hGraphics, $iRightNavX, $iY, True, $bRightEnabled)
EndFunc

Func RenderOutGameUi_DrawTimelineNav($hGraphics, $iX, $iY, $bRight, $bEnabled)
    If $g_aAssets[$ASSET_WWW_TIMELINE_NAV] = 0 Then
        Return
    EndIf
    Local $iSrcX = ($bEnabled ? 0 : 32)
    Local $iNavFrameW = $OUT_UI_TIMELINE_NAV_W
    Local $iNavFrameH = $OUT_UI_TIMELINE_H
    If $bRight Then
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iX + $iNavFrameW, $iY)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_WWW_TIMELINE_NAV], $iSrcX, 0, $iNavFrameW, $iNavFrameH, 0, 0, $iNavFrameW, $iNavFrameH)
        _GDIPlus_GraphicsResetTransform($hGraphics)
    Else
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_WWW_TIMELINE_NAV], $iSrcX, 0, $iNavFrameW, $iNavFrameH, $iX, $iY, $iNavFrameW, $iNavFrameH)
    EndIf
EndFunc

; --- Popup au survol d'une case (issue #1431) ---------------------------------

; Index de la case de la timeline sous le curseur (coordonnees ecran), -1 hors
; des cases (fleches comprises) ou sans mission active. Meme geometrie que le
; dessin : zoom de la zone ramene en x1, defilement, cases du calendrier qui
; prolongent une mission courte jusqu'au bord droit.
Func RenderOutGameUi_GetTimelineCellAt($iMouseX, $iMouseY)
    If Not Mission_HasActive() Or Mission_ShouldChooseOffer() Then Return -1
    $iMouseX = WindowLayoutRules_ZoneToBase($iMouseX, $OUT_UI_TIMELINE_X, $g_iOutUiZoom)
    $iMouseY = WindowLayoutRules_ZoneToBase($iMouseY, $OUT_UI_TIMELINE_Y, $g_iOutUiZoom)
    If $iMouseY < $OUT_UI_TIMELINE_Y Or $iMouseY >= ($OUT_UI_TIMELINE_Y + $OUT_UI_TIMELINE_H) Then Return -1
    Local $iInnerX = RenderOutGameUi_GetTimelineInnerX()
    If $iMouseX < $iInnerX Or $iMouseX >= ($iInnerX + RenderOutGameUi_GetTimelineInnerW()) Then Return -1

    Local $iRelX = $iMouseX - $iInnerX + RenderOutGameUi_GetTimelineScrollPx()
    Local $iAbsX = 0
    Local $i = 0
    While True
        Local $iCellW = RenderOutGameUi_GetTimelineCellWidth($i)
        ; Garde-fou : sans sprite de case (largeur nulle), aucune case.
        If $iCellW <= 0 Then Return -1
        If $iRelX < $iAbsX + $iCellW Then Return $i
        $iAbsX += $iCellW
        $i += 1
    WEnd
    Return -1
EndFunc

; Case survolee : toutes ont une popup, la case active comprise.
Func RenderOutGameUi_GetHoveredTimelineCell($iMouseX, $iMouseY)
    Return RenderOutGameUi_GetTimelineCellAt($iMouseX, $iMouseY)
EndFunc

; Rectangle ecran de la partie visible d'une case (zoom de la zone compris).
; Renvoie False si la case est hors champ.
Func RenderOutGameUi_GetTimelineCellScreenRect($iCell, ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    Local $iCellW = RenderOutGameUi_GetTimelineCellWidth($iCell)
    If $iCellW <= 0 Then Return False
    Local $iInnerX = RenderOutGameUi_GetTimelineInnerX()
    Local $iInnerR = $iInnerX + RenderOutGameUi_GetTimelineInnerW()
    Local $iLeft = $iInnerX + RenderOutGameUi_GetTimelineCellAbsX($iCell) - RenderOutGameUi_GetTimelineScrollPx()
    Local $iRight = $iLeft + $iCellW
    If $iLeft < $iInnerX Then $iLeft = $iInnerX
    If $iRight > $iInnerR Then $iRight = $iInnerR
    If $iRight <= $iLeft Then Return False
    Local $iZoom = $g_iOutUiZoom
    $iX = WindowLayoutRules_BaseToZone($iLeft, $OUT_UI_TIMELINE_X, $iZoom)
    $iY = WindowLayoutRules_BaseToZone($OUT_UI_TIMELINE_Y, $OUT_UI_TIMELINE_Y, $iZoom)
    $iW = ($iRight - $iLeft) * ($iZoom > 1 ? $iZoom : 1)
    $iH = $OUT_UI_TIMELINE_H * ($iZoom > 1 ? $iZoom : 1)
    Return True
EndFunc

; Texte de la popup d'une case, resolu au rendu (changement de langue a chaud).
; Titre en jaune orange : la matiere de la mission pour un cours, le lieu pour
; une pause (salle des profs a midi, maison le soir, arret maladie sur sa
; case). Dessous, en blanc : « Vous etes ici » (italique, cf.
; RenderOutGameUi_DrawTimelinePopup) sur la case active, sinon « Cours
; parfait ! » pour un cours ou tous les eleves ont ete battus et « Un peu de
; repos. » pour une pause. Un cours perdu (crise de nerf) ou saute (arret
; maladie declenche par le joueur) dit pourquoi puis « Cours perdu. » ; la
; pause d'arret maladie qui suit n'a que « Arret maladie » en blanc, sans titre.
Func RenderOutGameUi_GetTimelineCellPopupText($iCell)
    Local $sTitle = "[0xFFC400]" & RenderOutGameUi_GetTimelineCellPopupTitle($iCell)
    If $iCell = RenderOutGameUi_GetActiveTimelineCell() Then
        Return $sTitle & @LF & "[0xFFFFFF]" & L10n_Get("OutUi_TimelineHerePopup")
    EndIf
    If Mod($iCell, 2) = 0 Then
        If Mission_IsPerfectCourseCell($iCell) Then Return $sTitle & @LF & "[0xFFFFFF]" & L10n_Get("MissionEnd_PerfectTitle")
        ; Cours saute et cours perdu partagent la liste des cours defaits : le
        ; saut se reconnait a la pause d'avant, d'ou l'arret a ete declenche
        ; (SickLeave_OnVoluntaryFadeOutEnd).
        If Mission_IsDefeatedCourseCell($iCell) Then
            Local $sCauseKey = "OutUi_TimelineCourseBreakdown"
            If $iCell > 0 And Mission_IsSickLeaveTriggerCell($iCell - 1) Then $sCauseKey = "OutUi_TimelineCourseSickLeave"
            Return $sTitle & @LF & "[0xFFFFFF]" & L10n_Get($sCauseKey) & @LF & "[0xFFFFFF]" & L10n_Get("OutUi_TimelineCourseLost")
        EndIf
        Return $sTitle
    EndIf
    If Mission_IsSickLeaveRestCell($iCell) Then Return "[0xFFFFFF]" & L10n_Get("OutUi_SickLeave")
    Return $sTitle & @LF & "[0xFFFFFF]" & L10n_Get("OutUi_TimelineRestPopup")
EndFunc

Func RenderOutGameUi_GetTimelineCellPopupTitle($iCell)
    If Mod($iCell, 2) = 0 Then Return Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE])
    Local $sTitle
    If Mission_IsSickLeaveRestCell($iCell) Then
        $sTitle = L10n_Get("OutUi_SickLeave")
    ElseIf Mod($iCell, 4) = 1 Then
        $sTitle = L10n_Get("OutUi_TimelineNoonPopup")
    Else
        $sTitle = L10n_Get("OutUi_TimelineEveningPopup")
    EndIf
    Return $sTitle
EndFunc

; Popups de la timeline, agrandies comme elle par le zoom de la zone de jeu. A
; appeler chaque frame apres la vue de jeu : sur un hub defile, elles passent sous
; le haut de la fenetre et debordent sur elle.
Func RenderOutGameUi_DrawTimelinePopups($hGraphics)
    ZoomedPage_BeginPopup($g_iOutUiZoom)
    RenderOutGameUi_DrawTimelinePopup($hGraphics)
    RenderOutGameUi_DrawTimelineLimitPopup($hGraphics)
    ZoomedPage_EndPopup()
EndFunc

; Popup au survol d'une case, au-dessus de son centre visible, dans le style de
; la popup d'experience. Sur la case active, la 2e ligne est en italique.
Func RenderOutGameUi_DrawTimelinePopup($hGraphics)
    Local $iCell = $g_iOutUiHoveredTimelineCell
    If $iCell < 0 Or Not Mission_HasActive() Or Mission_ShouldChooseOffer() Then Return
    Local $bActive = ($iCell = RenderOutGameUi_GetActiveTimelineCell())
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    If Not RenderOutGameUi_GetTimelineCellScreenRect($iCell, $iX, $iY, $iW, $iH) Then Return

    Local $iAnchorX = $iX + Int($iW / 2)
    Local $iAnchorY = $iY
    Local $sText = RenderOutGameUi_GetTimelineCellPopupText($iCell)
    ; Meme contenu au meme endroit : calque repose tel quel (issue #1193).
    Local $sKey = $sText & "|" & $iAnchorX & "|" & $iAnchorY & "|" & Int($bActive)
    If PopupAnim_ReuseLayer($hGraphics, "timeline", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "timeline")
    Render_DrawCenteredHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sText, ($bActive ? 1 : -1))
    PopupAnim_EndLayer($hGraphics, "timeline", False, $sKey)
EndFunc

; --- Popup au survol de la limite d'objectif (issue #1431) --------------------

; Rectangle (coords x1) du marqueur de limite d'objectif, rogne a la zone des
; cases comme son dessin. False s'il est hors champ ou sans image.
Func RenderOutGameUi_GetTimelineLimitBaseRect(ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    If Not Mission_HasActive() Or Mission_ShouldChooseOffer() Then Return False
    If $g_aAssets[$ASSET_WWW_TIMELINE_END_BONUS] = 0 Then Return False
    Local $iMarkW = Render_GetAssetWidth($ASSET_WWW_TIMELINE_END_BONUS)
    Local $iMarkH = Render_GetAssetHeight($ASSET_WWW_TIMELINE_END_BONUS)
    If $iMarkW <= 0 Or $iMarkH <= 0 Then Return False
    Local $iInnerX = RenderOutGameUi_GetTimelineInnerX()
    Local $iInnerR = $iInnerX + RenderOutGameUi_GetTimelineInnerW()
    Local $iLeft = $iInnerX + RenderOutGameUi_GetTimelineEndBonusBoundaryAbsX() - RenderOutGameUi_GetTimelineScrollPx() - Int($iMarkW / 2)
    Local $iRight = $iLeft + $iMarkW
    If $iLeft < $iInnerX Then $iLeft = $iInnerX
    If $iRight > $iInnerR Then $iRight = $iInnerR
    If $iRight <= $iLeft Then Return False
    $iX = $iLeft
    $iY = $OUT_UI_TIMELINE_Y + Int(($OUT_UI_TIMELINE_H - $iMarkH) / 2)
    $iW = $iRight - $iLeft
    $iH = $iMarkH
    Return True
EndFunc

; Meme rectangle en coords ecran (zoom de la zone compris).
Func RenderOutGameUi_GetTimelineLimitScreenRect(ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    If Not RenderOutGameUi_GetTimelineLimitBaseRect($iX, $iY, $iW, $iH) Then Return False
    Local $iZoom = ($g_iOutUiZoom > 1 ? $g_iOutUiZoom : 1)
    $iX = WindowLayoutRules_BaseToZone($iX, $OUT_UI_TIMELINE_X, $iZoom)
    $iY = WindowLayoutRules_BaseToZone($iY, $OUT_UI_TIMELINE_Y, $iZoom)
    $iW *= $iZoom
    $iH *= $iZoom
    Return True
EndFunc

Func RenderOutGameUi_IsTimelineLimitAt($iMouseX, $iMouseY)
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    If Not RenderOutGameUi_GetTimelineLimitScreenRect($iX, $iY, $iW, $iH) Then Return False
    Return HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH)
EndFunc

; Cours restants avant la limite d'objectif, celui en cours compris.
Func RenderOutGameUi_GetTimelineRemainingCourses()
    Local $iRemaining = Mission_GetTotalCoursesPlayed() - Int($g_tMission[$MISSION_COURSES_ELAPSED])
    If $iRemaining < 0 Then $iRemaining = 0
    Return $iRemaining
EndFunc

; Limite d'objectif depassee : la case active est au-dela du marqueur, donc un
; cours joue apres le dernier. La pause qui suit le dernier cours (case juste
; avant le marqueur) reste dans les temps.
Func RenderOutGameUi_IsTimelineLimitPassed()
    Return RenderOutGameUi_GetActiveTimelineCell() >= Mission_GetTotalCoursesPlayed() * 2
EndFunc

; « Limite d'objectif » en jaune orange, puis en blanc « Il vous reste X
; cours. », ou « Bonus perdu » une fois la limite depassee.
Func RenderOutGameUi_DrawTimelineLimitPopup($hGraphics)
    If Not $g_iOutUiHoveredTimelineLimit Then Return
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    If Not RenderOutGameUi_GetTimelineLimitScreenRect($iX, $iY, $iW, $iH) Then Return
    Local $iAnchorX = $iX + Int($iW / 2)
    Local $iAnchorY = $iY
    Local $sBody
    If RenderOutGameUi_IsTimelineLimitPassed() Then
        $sBody = L10n_Get("OutUi_TimelineLimitPopupLost")
    Else
        Local $iRemaining = RenderOutGameUi_GetTimelineRemainingCourses()
        $sBody = L10n_Get(($iRemaining = 1 ? "OutUi_TimelineLimitPopupSingular" : "OutUi_TimelineLimitPopupPlural"), __L10n_P("n", $iRemaining))
    EndIf
    Local $sText = "[0xFFC400]" & L10n_Get("OutUi_TimelineLimitPopupTitle") & @LF & "[0xFFFFFF]" & $sBody
    ; Meme contenu au meme endroit : calque repose tel quel (issue #1193).
    Local $sKey = $sText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "timeline_limit", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "timeline_limit")
    Render_DrawCenteredHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sText)
    PopupAnim_EndLayer($hGraphics, "timeline_limit", False, $sKey)
EndFunc
