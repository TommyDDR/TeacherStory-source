#include-once

Global Const $OUT_UI_CONTENT_Y = 18
Global Const $OUT_UI_PAPER_MARGIN_TOP = 50
Global Const $OUT_UI_LEFT_W = 230
Global Const $OUT_UI_FRAME_GAME_OFFSET_X = 17
Global Const $OUT_UI_FRAME_GAME_OFFSET_Y = 17
Global Const $OUT_UI_FRAME_W = $GAME_VIEW_WIDTH + ($OUT_UI_FRAME_GAME_OFFSET_X * 2)
Global Const $OUT_UI_FRAME_H = $GAME_VIEW_HEIGHT + ($OUT_UI_FRAME_GAME_OFFSET_Y * 2)
Global Const $OUT_UI_PAPER_PAD_X = 15
Global Const $OUT_UI_PAPER_BOTTOM_PAD = 15
Global Const $OUT_UI_CONTENT_W = (325 + $OUT_UI_FRAME_W + $OUT_UI_PAPER_PAD_X) - (80 - $OUT_UI_PAPER_PAD_X)
Global Const $OUT_UI_ORIGIN_X = Int(($GAME_BASE_WIDTH - $OUT_UI_CONTENT_W) / 2)
Global Const $OUT_UI_LEFT_X = $OUT_UI_ORIGIN_X + $OUT_UI_PAPER_PAD_X
Global Const $OUT_UI_TOP_Y = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 8
Global Const $OUT_UI_FRAME_X = $OUT_UI_ORIGIN_X + 260
Global Const $OUT_UI_FRAME_Y = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 68
Global Const $OUT_UI_PAPER_X = $OUT_UI_LEFT_X - $OUT_UI_PAPER_PAD_X
Global Const $OUT_UI_PAPER_Y = $OUT_UI_PAPER_MARGIN_TOP
Global Const $OUT_UI_PAPER_W = ($OUT_UI_FRAME_X + $OUT_UI_FRAME_W + $OUT_UI_PAPER_PAD_X) - $OUT_UI_PAPER_X
Global Const $OUT_UI_PAPER_H = ($OUT_UI_FRAME_Y + $OUT_UI_FRAME_H + $OUT_UI_PAPER_BOTTOM_PAD) - $OUT_UI_PAPER_Y
Global Const $OUT_UI_GAME_X = $OUT_UI_FRAME_X + $OUT_UI_FRAME_GAME_OFFSET_X
Global Const $OUT_UI_GAME_Y = $OUT_UI_FRAME_Y + $OUT_UI_FRAME_GAME_OFFSET_Y
Global Const $OUT_UI_TIMELINE_X = $OUT_UI_FRAME_X
Global Const $OUT_UI_TIMELINE_Y = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
Global Const $OUT_UI_TIMELINE_NAV_W = 32
Global Const $OUT_UI_TIMELINE_COURSE_W = 100
Global Const $OUT_UI_TIMELINE_OFFCLASS_W = $OUT_UI_TIMELINE_COURSE_W / 2
Global Const $OUT_UI_TIMELINE_H = 60
Global Const $OUT_UI_LEFT_SECTION_RIGHT_PAD = 14
Global Const $OUT_UI_BONUS_ICON_W = 20
Global Const $OUT_UI_BONUS_BOX_H = 28
Global Const $OUT_UI_BONUS_RIGHT_PAD = $OUT_UI_LEFT_SECTION_RIGHT_PAD

Global $g_iOutUiSendStudentX = 0
Global $g_iOutUiSendStudentY = 0
Global $g_iOutUiSendStudentW = 0
Global $g_iOutUiSendStudentH = 0
Global $g_hOutUiCacheBitmap = 0
Global $g_hOutUiCacheGraphics = 0
Global $g_sOutUiCacheKey = ""

Func RenderOutGameUi_UpdateLayout()
    $g_tEngine[$ENGINE_GAME_VIEW_X] = $OUT_UI_GAME_X
    $g_tEngine[$ENGINE_GAME_VIEW_Y] = $OUT_UI_GAME_Y
    $g_tEngine[$ENGINE_GAME_VIEW_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT] = $GAME_VIEW_HEIGHT
EndFunc

Func RenderOutGameUi_Draw()
    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hGraphics = 0 Then
        Return
    EndIf

    RenderOutGameUi_EnsureCache()
    If $g_hOutUiCacheBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hOutUiCacheBitmap, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
    EndIf
EndFunc

Func RenderOutGameUi_EnsureCache()
    If $g_hOutUiCacheBitmap = 0 Or $g_hOutUiCacheGraphics = 0 Then
        RenderOutGameUi_CreateCache()
    EndIf
    If $g_hOutUiCacheBitmap = 0 Or $g_hOutUiCacheGraphics = 0 Then
        Return
    EndIf

    Local $sKey = RenderOutGameUi_BuildCacheKey()
    If $sKey = $g_sOutUiCacheKey Then
        Return
    EndIf

    RenderOutGameUi_RebuildCache($sKey)
EndFunc

Func RenderOutGameUi_CreateCache()
    RenderOutGameUi_DisposeCache()

    $g_hOutUiCacheBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
    If $g_hOutUiCacheBitmap = 0 Then
        Return
    EndIf

    $g_hOutUiCacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hOutUiCacheBitmap)
    If $g_hOutUiCacheGraphics = 0 Then
        _GDIPlus_BitmapDispose($g_hOutUiCacheBitmap)
        $g_hOutUiCacheBitmap = 0
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hOutUiCacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hOutUiCacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hOutUiCacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hOutUiCacheGraphics, $TEXT_RENDER_HINT)
    $g_sOutUiCacheKey = ""
EndFunc

Func RenderOutGameUi_DisposeCache()
    If $g_hOutUiCacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hOutUiCacheGraphics)
    EndIf
    If $g_hOutUiCacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hOutUiCacheBitmap)
    EndIf
    $g_hOutUiCacheGraphics = 0
    $g_hOutUiCacheBitmap = 0
    $g_sOutUiCacheKey = ""
EndFunc

Func RenderOutGameUi_BuildCacheKey()
    Local $sKey = $g_tEngine[$ENGINE_LOGICAL_WIDTH] & "x" & $g_tEngine[$ENGINE_LOGICAL_HEIGHT] & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_GRADE]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_LEVEL]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_XP]) & "|"
    $sKey &= Int(Scene_GetClassDifficulty()) & "|"
    $sKey &= Mission_GetClassDisplayName() & "|"
    $sKey &= Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE]) & "|"
    $sKey &= Mission_GetObjectiveText() & "|"
    $sKey &= Int(Mission_GetCurrentXpReward()) & "|"
    $sKey &= Mission_GetRemainingRoundsText() & "|"
    For $i = 0 To UBound($g_aStudents) - 1
        $sKey &= String($g_aStudents[$i][$STUDENT_NAME]) & ":" & Int($g_aStudents[$i][$STUDENT_GRADE]) & "|"
    Next
    Return $sKey
EndFunc

Func RenderOutGameUi_RebuildCache($sKey)
    _GDIPlus_GraphicsClear($g_hOutUiCacheGraphics, 0x00000000)
    RenderOutGameUi_DrawBackground($g_hOutUiCacheGraphics)
    RenderOutGameUi_DrawPaper($g_hOutUiCacheGraphics)
    RenderOutGameUi_DrawTopStatus($g_hOutUiCacheGraphics)
    RenderOutGameUi_DrawTimeline($g_hOutUiCacheGraphics)
    RenderOutGameUi_DrawLeftPanel($g_hOutUiCacheGraphics)
    RenderOutGameUi_DrawFrame($g_hOutUiCacheGraphics)
    RenderOutGameUi_DrawBottomButtons($g_hOutUiCacheGraphics)
    $g_sOutUiCacheKey = $sKey
EndFunc

Func RenderOutGameUi_DrawGameView()
    If $g_tEngine[$ENGINE_GAME_VIEW_GFX] = 0 Or $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0 Then
        Return
    EndIf

    Local $hFinalGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iFinalWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iFinalHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iFinalWorldViewHeight = $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    $g_tEngine[$ENGINE_LOGICAL_GFX] = $g_tEngine[$ENGINE_GAME_VIEW_GFX]
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $GAME_VIEW_HEIGHT
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($g_tEngine[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)

    _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_LOGICAL_GFX], $BG_COLOR)
    Render_DrawScene()
    Render_DrawHud()
    Render_DrawOverlays()

    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hFinalGraphics
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iFinalWidth
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iFinalHeight
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = $iFinalWorldViewHeight

    _GDIPlus_GraphicsDrawImageRect($hFinalGraphics, $g_tEngine[$ENGINE_GAME_VIEW_BITMAP], _
            $g_tEngine[$ENGINE_GAME_VIEW_X], $g_tEngine[$ENGINE_GAME_VIEW_Y], $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
EndFunc

Func RenderOutGameUi_DrawBackground($hGraphics)
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_BG, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])

    Local $iLeftWidth = Render_GetAssetWidth($ASSET_WWW_BG_TOP_LEFT)
    If $iLeftWidth > 0 And $OUT_UI_PAPER_X > 0 Then
        Local $iLeftX = Int(($OUT_UI_PAPER_X - $iLeftWidth) / 2)
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_BG_TOP_LEFT, $iLeftX, 0, 1)
    EndIf

    Local $iRightWidth = Render_GetAssetWidth($ASSET_WWW_BG_TOP_RIGHT)
    Local $iRightFreeX = $OUT_UI_PAPER_X + $OUT_UI_PAPER_W
    Local $iRightFreeW = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iRightFreeX
    If $iRightWidth > 0 And $iRightFreeW > 0 Then
        Local $iRightX = $iRightFreeX + Int(($iRightFreeW - $iRightWidth) / 2)
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_BG_TOP_RIGHT, $iRightX, 0, 1)
    EndIf
EndFunc

Func RenderOutGameUi_DrawPaper($hGraphics)
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_PAPER, $OUT_UI_PAPER_X, $OUT_UI_PAPER_Y, $OUT_UI_PAPER_W, $OUT_UI_PAPER_H)
EndFunc

Func RenderOutGameUi_DrawTopStatus($hGraphics)
    Local $iX = $OUT_UI_LEFT_X
    Local $iY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
    Local $iW = $OUT_UI_LEFT_W
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then
        $iGrade = 1
    ElseIf $iGrade > 9 Then
        $iGrade = 9
    EndIf
    Local $iGradeAsset = $ASSET_WWW_GRADE_1 + $iGrade - 1
    Local $iGradePadY = 6
    Local $iGradeH = Render_GetAssetHeight($iGradeAsset)
    If $iGradeH <= 0 Then
        $iGradeH = 40
    EndIf
    Local $iH = $iGradeH + ($iGradePadY * 2)

    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, 0xFFFDE389)
    Render_DrawAssetScreenToGraphics($hGraphics, $iGradeAsset, $iX + 8, $iY + $iGradePadY, 1)
    Local $iTextY = $iY + Int(($iH - 18) / 2)
    Local $iXpY = $iY + Int(($iH - 11) / 2)
    RenderOutGameUi_DrawText($hGraphics, "Niveau", $iX + 42, $iTextY, 11, 0xFF258695, True, 85, 18)
    RenderOutGameUi_DrawText($hGraphics, String(Int($g_tScene[$SCENE_PROF_LEVEL])), $iX + 95, $iTextY, 11, 0xFFEF6F32, True, 28, 18)
    RenderOutGameUi_DrawXpBar($hGraphics, $iX + 112, $iXpY, $iW - 122, 11)
EndFunc

Func RenderOutGameUi_DrawXpBar($hGraphics, $iX, $iY, $iW, $iH)
    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    Local $fRatio = 0
    If $iRequired > 0 Then
        $fRatio = $g_tScene[$SCENE_PROF_XP] / $iRequired
    EndIf
    If $fRatio < 0 Then
        $fRatio = 0
    ElseIf $fRatio > 1 Then
        $fRatio = 1
    EndIf

    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, 0xFFE2BF8B)
    RenderOutGameUi_FillRect($hGraphics, $iX + 1, $iY + 1, Int(($iW - 2) * $fRatio), $iH - 2, 0xFFFFD35B)
    RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iH, 0xFF9D7F65)
EndFunc

Func RenderOutGameUi_DrawTimeline($hGraphics)
    Local $iX = $OUT_UI_TIMELINE_X
    Local $iY = $OUT_UI_TIMELINE_Y
    Local $aLabels[8] = ["Cours", "Midi", "Cours", "Soir", "Cours", "Midi", "Cours", "Soir"]
    Local $iActiveTimelineIndex = 0
    Local $iRightNavX = $OUT_UI_FRAME_X + $OUT_UI_FRAME_W - $OUT_UI_TIMELINE_NAV_W

    RenderOutGameUi_DrawTimelineNav($hGraphics, $iX, $iY, False, False)
    $iX += $OUT_UI_TIMELINE_NAV_W

    For $i = 0 To 7
        Local $bCourse = ($aLabels[$i] = "Cours")
        Local $iCellW = ($bCourse ? $OUT_UI_TIMELINE_COURSE_W : $OUT_UI_TIMELINE_OFFCLASS_W)
        Local $bActive = ($i = $iActiveTimelineIndex)
        Local $iCellY = ($bActive ? $iY - 4 : $iY)
        Local $iCellH = ($bActive ? $OUT_UI_TIMELINE_H + 8 : $OUT_UI_TIMELINE_H)
        Local $iBg = ($bCourse ? 0xFFFFD35B : 0xFFFCE389)
        RenderOutGameUi_FillRect($hGraphics, $iX, $iCellY, $iCellW, $iCellH, $iBg)
        RenderOutGameUi_DrawRect($hGraphics, $iX, $iCellY, $iCellW, $iCellH, 0xFFD8A743)
        If $bActive Then
            Local $iHeadW = Render_GetAssetWidth($ASSET_WWW_ICON_JAMES_HEAD)
            Local $iHeadH = Render_GetAssetHeight($ASSET_WWW_ICON_JAMES_HEAD)
            Local $iHeadX = $iX + Int(($iCellW - $iHeadW) / 2)
            Local $iHeadY = $iCellY + Int(($iCellH - $iHeadH) / 2)
            Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_JAMES_HEAD, $iHeadX, $iHeadY, 1)
        Else
            Local $iTextSize = ($bCourse ? 9 : 8)
            Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $aLabels[$i], $iTextSize, $bCourse)
            Local $iTextX = $iX + Int(($iCellW - $iTextW) / 2)
            Local $iTextY = $iY + Int(($OUT_UI_TIMELINE_H - 16) / 2)
            RenderOutGameUi_DrawText($hGraphics, $aLabels[$i], $iTextX, $iTextY, $iTextSize, 0xFFEF6F32, $bCourse, $iCellW, 16)
        EndIf
        $iX += $iCellW
    Next

    RenderOutGameUi_DrawTimelineNav($hGraphics, $iRightNavX, $iY, True, True)
EndFunc

Func RenderOutGameUi_DrawTimelineNav($hGraphics, $iX, $iY, $bRight, $bEnabled)
    If $g_aAssets[$ASSET_WWW_TIMELINE_NAV] = 0 Then
        Return
    EndIf
    Local $iSrcX = ($bEnabled ? 32 : 0)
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

Func RenderOutGameUi_DrawLeftPanel($hGraphics)
    Local $iX = $OUT_UI_LEFT_X
    Local $iY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60

    RenderOutGameUi_DrawText($hGraphics, "Objectifs", $iX, $iY, 13, 0xFFEF6F32, True, 150, 20)
    $iY += 28
    RenderOutGameUi_DrawMissionBox($hGraphics, $iX, $iY, $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD, 52)
    $iY += 60
    RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY)
    $iY += $OUT_UI_BONUS_BOX_H + 10
    RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY)
    $iY += 45
    RenderOutGameUi_DrawClassInfo($hGraphics, $iX, $iY)
EndFunc

Func RenderOutGameUi_DrawMissionBox($hGraphics, $iX, $iY, $iW, $iH)
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, 0xFFE8E8E8)
    RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iH, 0xFF4E787A)
    RenderOutGameUi_DrawText($hGraphics, Mission_GetObjectiveText(), $iX + 8, $iY + 9, 10, 0xFF258695, False, $iW - 16, 16)
    RenderOutGameUi_DrawText($hGraphics, String(Mission_GetCurrentXpReward()), $iX + 8, $iY + 29, 10, 0xFFEF6F32, True, 26, 16)
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_SMALL_XP, $iX + 27, $iY + 31, 1)
    RenderOutGameUi_DrawText($hGraphics, Mission_GetRemainingRoundsText(), $iX + 43, $iY + 29, 9, 0xFF258695, False, $iW - 52, 16)
EndFunc

Func RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY)
    Local $iBoxX = $iX + $OUT_UI_BONUS_ICON_W + 5
    Local $iBoxW = ($iX + $OUT_UI_LEFT_W) - $iBoxX - $OUT_UI_BONUS_RIGHT_PAD
    Local $BONUS_OBJECTIF_WIDTH = 90

    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_PLUS, $iX, $iY + ($OUT_UI_BONUS_BOX_H - $OUT_UI_BONUS_ICON_W)/2, 1)
    RenderOutGameUi_FillRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, 0xFFE8E8E8)
    RenderOutGameUi_DrawRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, 0xFFDBDBDF)
    $iY += 6
    $iX += 30
    RenderOutGameUi_DrawText($hGraphics, "Objectif bonus : ", $iX, $iY, 9, 0xFF258695, False, $BONUS_OBJECTIF_WIDTH, 14)
    $iY -= 1
    $iX += $BONUS_OBJECTIF_WIDTH
    RenderOutGameUi_DrawText($hGraphics, "en attente", $iX, $iY, 9, 0xFF258695, True, $OUT_UI_LEFT_W - 116, 14)
EndFunc

Func RenderOutGameUi_DrawClassInfo($hGraphics, $iX, $iY)
    RenderOutGameUi_DrawText($hGraphics, Mission_GetClassDisplayName(), $iX, $iY, 12, 0xFFEF6F32, True, 115, 18)
    Local $iDifficultyAsset = $ASSET_WWW_ICON_DIFF_1 + Mission_GetDifficulty() - 1
    Render_DrawAssetScreenToGraphics($hGraphics, $iDifficultyAsset, $iX + 105, $iY - 2, 1)

    $iY += 26
    RenderOutGameUi_DrawText($hGraphics, "Prenom", $iX + 7, $iY, 10, 0xFF258695, True, 115, 16)
    Local $iClassRightX = $iX + $OUT_UI_LEFT_W - 20 - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    RenderOutGameUi_DrawTextRight($hGraphics, "Note", $iClassRightX, $iY, 10, 0xFF258695, True, 55, 16)
    $iY += 20

    Local $iRows = UBound($g_aStudents)
    If $iRows > 6 Then
        $iRows = 6
    EndIf

    For $i = 0 To $iRows - 1
        RenderOutGameUi_DrawText($hGraphics, String($g_aStudents[$i][$STUDENT_NAME]), $iX + 7, $iY, 10, 0xFF258695, False, 90, 16)
        Local $iGrade = Int($g_aStudents[$i][$STUDENT_GRADE])
        Local $iGradeColor = ($iGrade < 8 ? 0xFFE22A2A : 0xFF3A8E44)
        RenderOutGameUi_DrawTextRight($hGraphics, String($iGrade) & " / 20", $iClassRightX, $iY, 10, $iGradeColor, False, 65, 16)
        $iY += 21
    Next

    $g_iOutUiSendStudentX = $iX
    $g_iOutUiSendStudentY = $iY + 4
    $g_iOutUiSendStudentW = 108
    $g_iOutUiSendStudentH = 22
    RenderOutGameUi_FillRect($hGraphics, $g_iOutUiSendStudentX, $g_iOutUiSendStudentY, $g_iOutUiSendStudentW, $g_iOutUiSendStudentH, 0xFF085663)
    RenderOutGameUi_DrawText($hGraphics, "Envoyer un eleve", $g_iOutUiSendStudentX + 5, $g_iOutUiSendStudentY + 3, 8, 0xFFFFFFFF, False, $g_iOutUiSendStudentW - 8, 12)
EndFunc

Func RenderOutGameUi_DrawFrame($hGraphics)
    If $g_aAssets[$ASSET_WWW_FRAME_2] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_FRAME_2, $OUT_UI_FRAME_X, $OUT_UI_FRAME_Y, 1)
    Else
        RenderOutGameUi_FillRect($hGraphics, $OUT_UI_FRAME_X, $OUT_UI_FRAME_Y, $OUT_UI_FRAME_W, $OUT_UI_FRAME_H, 0xFFFFD35B)
    EndIf
EndFunc

Func RenderOutGameUi_DrawBottomButtons($hGraphics)
    Local $iY = 371
    RenderOutGameUi_FillRect($hGraphics, 734, $iY, 60, 21, 0xFF085663)
    RenderOutGameUi_DrawText($hGraphics, "Musique", 740, $iY + 4, 9, 0xFFFFFFFF, False, 48, 14)
    RenderOutGameUi_FillRect($hGraphics, 798, $iY, 46, 21, 0xFF085663)
    RenderOutGameUi_DrawText($hGraphics, "Sons", 808, $iY + 4, 9, 0xFFFFFFFF, False, 32, 14)
    RenderOutGameUi_FillRect($hGraphics, 815, 398, 35, 24, 0xFFFFD35B)
    RenderOutGameUi_DrawText($hGraphics, "Aide", 823, 405, 9, 0xFF258695, False, 28, 14)
EndFunc

Func RenderOutGameUi_ScreenToGamePoint($iScreenX, $iScreenY, ByRef $iGameX, ByRef $iGameY)
    RenderOutGameUi_UpdateLayout()
    Local $iX = $g_tEngine[$ENGINE_GAME_VIEW_X]
    Local $iY = $g_tEngine[$ENGINE_GAME_VIEW_Y]
    Local $iW = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH]
    Local $iH = $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT]

    If $iScreenX < $iX Or $iScreenX >= ($iX + $iW) Or $iScreenY < $iY Or $iScreenY >= ($iY + $iH) Then
        $iGameX = $iScreenX
        $iGameY = $iScreenY
        Return False
    EndIf

    $iGameX = $iScreenX - $iX
    $iGameY = $iScreenY - $iY
    Return True
EndFunc

Func RenderOutGameUi_HandleLeftClick($iMouseX, $iMouseY)
    If $iMouseX >= $g_iOutUiSendStudentX And $iMouseX <= ($g_iOutUiSendStudentX + $g_iOutUiSendStudentW) And _
            $iMouseY >= $g_iOutUiSendStudentY And $iMouseY <= ($g_iOutUiSendStudentY + $g_iOutUiSendStudentH) Then
        Return True
    EndIf

    Return True
EndFunc

Func RenderOutGameUi_TileAsset($hGraphics, $iAsset, $iX, $iY, $iW, $iH)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iTileW = Render_GetAssetWidth($iAsset)
    Local $iTileH = Render_GetAssetHeight($iAsset)
    If $iTileW < 1 Or $iTileH < 1 Then
        Return
    EndIf

    For $iDrawY = $iY To $iY + $iH - 1 Step $iTileH
        For $iDrawX = $iX To $iX + $iW - 1 Step $iTileW
            Local $iDrawW = $iTileW
            Local $iDrawH = $iTileH
            If $iDrawX + $iDrawW > $iX + $iW Then
                $iDrawW = ($iX + $iW) - $iDrawX
            EndIf
            If $iDrawY + $iDrawH > $iY + $iH Then
                $iDrawH = ($iY + $iH) - $iDrawY
            EndIf
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iDrawW, $iDrawH, $iDrawX, $iDrawY, $iDrawW, $iDrawH)
        Next
    Next
EndFunc

Func RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hBrush = Render_CreateSolidBrush($iColor)
    If $hBrush = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY, $iW, $iH, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hPen = _GDIPlus_PenCreate($iColor, 1)
    If $hPen = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsDrawRect($hGraphics, $iX, $iY, $iW, $iH, $hPen)
    _GDIPlus_PenDispose($hPen)
EndFunc

Func RenderOutGameUi_DrawText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $bBold = False, $iLayoutW = 200, $iLayoutH = 24)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return
    EndIf
    Local $iStyle = ($bBold ? 1 : 0)
    Local $hFont = _GDIPlus_FontCreate($g_hFontFamily, $iSize, $iStyle)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutW, $iLayoutH)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_FontDispose($hFont)
EndFunc

Func RenderOutGameUi_DrawTextRight($hGraphics, $sText, $iRightX, $iY, $iSize, $iColor, $bBold = False, $iLayoutW = 80, $iLayoutH = 24)
    Local $iTextWidth = RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, $iSize, $bBold)
    RenderOutGameUi_DrawText($hGraphics, $sText, $iRightX - $iTextWidth, $iY, $iSize, $iColor, $bBold, $iLayoutW, $iLayoutH)
EndFunc

Func RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, $iSize, $bBold = False)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $iStyle = ($bBold ? 1 : 0)
    Local $hFont = _GDIPlus_FontCreate($g_hFontFamily, $iSize, $iStyle)
    If $hFont = 0 Then
        Return 0
    EndIf
    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    _GDIPlus_FontDispose($hFont)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf
    Return Int(DllStructGetData($aInfo[0], "Width") + 0.5)
EndFunc
