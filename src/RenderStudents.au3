Func Render_DrawStudentLossIcons()
    If UBound($g_aStudentLossIcons) = 0 Then
        Return
    EndIf

    Local $iMoveMs = $STUDENT_LOSS_ICON_MOVE_MS
    Local $iFadeMs = $STUDENT_LOSS_ICON_FADE_MS

    For $i = 0 To UBound($g_aStudentLossIcons) - 1
        Local $iStudent = $g_aStudentLossIcons[$i][0]
        Local $iAsset = $g_aStudentLossIcons[$i][5]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf
        If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
            ContinueLoop
        EndIf

        Local $fLife = $g_aStudentLossIcons[$i][3]
        Local $fLifeMax = $g_aStudentLossIcons[$i][4]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $iElapsedMs = Int(($fLifeMax - $fLife) * 1000)
        Local $fMoveProgress = 1
        Local $fFadeRatio = 1
        If $iElapsedMs < $iMoveMs Then
            $fMoveProgress = $iElapsedMs / $iMoveMs
        ElseIf $iFadeMs > 0 Then
            $fFadeRatio = 1 - (($iElapsedMs - $iMoveMs) / $iFadeMs)
        EndIf

        If $fFadeRatio < 0 Then
            $fFadeRatio = 0
        ElseIf $fFadeRatio > 1 Then
            $fFadeRatio = 1
        EndIf

        Student_EnsureBarsBitmap($iStudent)

        Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
        Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
        Local $iBarX = $iBaseX + Render_ScaledSize(6)
        Local $iBarY = $iBaseY - Render_ScaledSize(5)
        Local $iSrcWidth = $g_aStudentLossIcons[$i][7]
        Local $iSrcHeight = $g_aStudentLossIcons[$i][8]
        Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
        Local $iDrawSpriteWidth = Render_ScaledSize($iSrcWidth) * $multi
        Local $iDrawSpriteHeight = Render_ScaledSize($iSrcHeight) * $multi
        Local $iStepWidth = Render_ScaledSize($iSrcWidth - 1) * $multi
        Local $iEndX = $iBarX - $g_aStudentBarsValuesStartOffsetX[$iStudent]
        If $g_aStudentLossIcons[$i][1] = $STUDENT_LOSS_ICON_TYPE_BOREDOM Then
            $iEndX += $g_aStudents[$iStudent][$STUDENT_HP] * $iStepWidth
        EndIf
        Local $iEndY = $iBarY - $iDrawSpriteHeight
        Local $iOldHp = $g_aStudentLossIcons[$i][10]
        Local $iOldBoredom = $g_aStudentLossIcons[$i][11]
        Local $iOldAsset = 0
        Local $iOldSpriteWidth = 0
        Local $iOldSpriteHeight = 0
        Local $iOldDrawSpriteWidth = 0
        Local $iOldDrawSpriteHeight = 0
        Local $iOldStepWidth = 0
        Local $iOldPadLeft = 0
        Local $iOldPadRight = 0
        Local $iOldStateWidth = 0
        Local $iOldTotalWidth = 0
        If Not Student_GetBarLayoutMetrics($iOldHp + $iOldBoredom, 3, $iOldAsset, $iOldSpriteWidth, $iOldSpriteHeight, $iOldDrawSpriteWidth, $iOldDrawSpriteHeight, $iOldStepWidth, $iOldPadLeft, $iOldPadRight, $iOldStateWidth, $iOldTotalWidth) Then
            ContinueLoop
        EndIf

        Local $iValuesStartX = $iBarX - $g_aStudentBarsValuesStartOffsetX[$iStudent]
        Local $iStartX = $iValuesStartX + ($iOldHp * $iOldStepWidth)
        If $g_aStudentLossIcons[$i][1] = $STUDENT_LOSS_ICON_TYPE_HP Then
            $iStartX -= $iOldStepWidth
        EndIf
        Local $iStartY = $iBarY
        Local $fEased = 1 - ((1 - $fMoveProgress) * (1 - $fMoveProgress))
        Local $iDrawX = Int($iStartX + (($iEndX - $iStartX) * $fEased))
        Local $iDrawY = Int($iStartY + (($iEndY - $iStartY) * $fEased))
        Local $iAlpha = Int(255 * $fFadeRatio)
        If $iAlpha <= 0 Then
            ContinueLoop
        EndIf

        Local $hAttributes = Render_CreateFadeImageAttributes($iAlpha / 255)
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], 0, 0, $iSrcWidth, $iSrcHeight, $iDrawX, $iDrawY, $iDrawSpriteWidth, $iDrawSpriteHeight, $hAttributes)
            _GDIPlus_ImageAttributesDispose($hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], 0, 0, $iSrcWidth, $iSrcHeight, $iDrawX, $iDrawY, $iDrawSpriteWidth, $iDrawSpriteHeight)
        EndIf
    Next
EndFunc

Func Render_DrawDepthSortedClassroom()
    Scene_EnsureTableLayoutCache()

    Local $bTeacherDrawn = False
    Local $iTeacherDepthY = Render_GetTeacherDepthY()
    Local $iTableAsset = Render_GetClassroomTableAsset()
    For $i = 0 To UBound($g_aTableOrder) - 1
        Local $iTableIndex = $g_aTableOrder[$i]
        If Not $bTeacherDrawn And Render_CompareDepth($iTeacherDepthY, $g_tScene[$SCENE_PROF_X], Render_GetTableGroupDepthY($iTableIndex), Scene_GetTableWorldX($iTableIndex)) <= 0 Then
            Render_DrawTeacher()
            $bTeacherDrawn = True
        EndIf

        Render_DrawTableGroup($iTableIndex, $iTableAsset)
    Next

    If Not $bTeacherDrawn Then
        Render_DrawTeacher()
    EndIf
EndFunc

Func Render_CompareDepth($iDepthYA, $iWorldXA, $iDepthYB, $iWorldXB)
    If $iDepthYA < $iDepthYB Then
        Return -1
    ElseIf $iDepthYA > $iDepthYB Then
        Return 1
    EndIf

    If $iWorldXA < $iWorldXB Then
        Return -1
    ElseIf $iWorldXA > $iWorldXB Then
        Return 1
    EndIf

    Return 0
EndFunc

Func Render_GetClassroomTableAsset()
    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            Return $ASSET_TABLE_2
        Case 2
            Return $ASSET_TABLE_3
        Case Else
            Return $ASSET_TABLE_1
    EndSwitch
EndFunc

Func Render_GetTableGroupDepthY($iTableIndex)
    Scene_EnsureTableLayoutCache()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableDepthY) Then
        Return 0
    EndIf
    Return $g_aTableDepthY[$iTableIndex]
EndFunc

Func Render_DrawTableGroup($iTableIndex, $iTableAsset)
    Local $iX = Scene_GetTableWorldX($iTableIndex)
    Local $iY = Scene_GetTableWorldY($iTableIndex)
    Local $iStudentIndex = $g_aTables[$iTableIndex][$TABLE_OCCUPANT]

    Render_DrawAssetWorldToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $ASSET_CHAIR_FLIP, $iX + 11, $iY - 7)
    If $iStudentIndex >= 0 Then
        Render_DrawStudentLower($iStudentIndex)
    EndIf

    Render_DrawAssetWorldToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iTableAsset, $iX, $iY - 1)
    If $iStudentIndex >= 0 Then
        Render_DrawStudentBagToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX + 17, $iY + 9, $iStudentIndex)
        Render_DrawStudentUpper($iStudentIndex)
    EndIf
EndFunc

Func Render_DrawChairs()
    Render_DrawChairsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawChairsToGraphics($hGraphics)
    For $i = 0 To UBound($g_aTables) - 1
        Local $iX = Scene_GetTableWorldX($i)
        Local $iY = Scene_GetTableWorldY($i)

        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iX + 11, $iY - 7)
    Next
EndFunc

Func Render_DrawTablesTop()
    Render_DrawTablesTopToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawTablesTopToGraphics($hGraphics)
    Local $iTableAsset = Render_GetClassroomTableAsset()

    For $i = 0 To UBound($g_aTables) - 1
        Local $iX = Scene_GetTableWorldX($i)
        Local $iY = Scene_GetTableWorldY($i)

        Render_DrawAssetWorldToGraphics($hGraphics, $iTableAsset, $iX, $iY - 1)
        If $g_aTables[$i][$TABLE_OCCUPANT] >= 0 Then
            Render_DrawStudentBagToGraphics($hGraphics, $iX + 15, $iY + 11, $g_aTables[$i][$TABLE_OCCUPANT])
        EndIf
    Next
EndFunc

Func Render_DrawBagMarker($iWorldX, $iWorldY)
    Render_DrawBagMarkerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iWorldX, $iWorldY)
EndFunc

Func Render_DrawBagMarkerToGraphics($hGraphics, $iWorldX, $iWorldY)
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $hBrush = Render_CreateSolidBrush(0xFF8248D2)
    _GDIPlus_GraphicsFillEllipse($hGraphics, $iScreenX, $iScreenY, Render_ScaledSize(6), Render_ScaledSize(4), $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawStudentBagToGraphics($hGraphics, $iWorldX, $iWorldY, $iStudentIndex)
    Local $aBagAssets[4] = [$ASSET_BAG_BLUE, $ASSET_BAG_MAUVE, $ASSET_BAG_RED, $ASSET_BAG_GREEN]
    Local $iAsset = $aBagAssets[Mod($iStudentIndex, 4)]

    Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
EndFunc

Func Student_GetHeadScreenPoint($iStudent, ByRef $iX, ByRef $iY)
    $iX = 0
    $iY = 0
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    $iX = $iBaseX + Render_ScaledOffset(7)
    $iY = $iBaseY + Render_ScaledOffset(1)
    Return True
EndFunc

Func Render_DrawStudent($iIndex)
    Render_DrawStudentLower($iIndex)
    Render_DrawStudentUpper($iIndex)
EndFunc

Func Render_DrawStudentGlow($iIndex, $iX, $iY)
    Local $bActiveGlow = ($iIndex >= 0 And $iIndex < UBound($g_aStudentGlowActive) And $g_aStudentGlowActive[$iIndex])
    Local $bStrongGlow = Student_ShouldGlow($iIndex)
    Local $bSelectableGlow = Student_ShouldShowSelectableGlow($iIndex)
    If Not $bActiveGlow And Not $bStrongGlow And Not $bSelectableGlow Then
        Return
    EndIf
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowBitmap) Then
        Return
    EndIf

    Local $hGlowBitmap = 0
    If $bActiveGlow Then
        If $iIndex >= UBound($g_aStudentActiveGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentActiveGlowBitmap[$iIndex]
    ElseIf $bStrongGlow Then
        $hGlowBitmap = $g_aStudentGlowBitmap[$iIndex]
    Else
        If $iIndex >= UBound($g_aStudentSelectableGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentSelectableGlowBitmap[$iIndex]
    EndIf

    If $hGlowBitmap = 0 Then
        Return
    EndIf

    Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
    Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
    If $iGlowWidth < 1 Or $iGlowHeight < 1 Then
        Return
    EndIf

    Local $iCompositeDstX = $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
    Local $iCompositeDstY = $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Local $iCompositeDstWidth = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
    Local $iCompositeDstHeight = Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT)
    Local $iGlowDstWidth = Render_ScaledSize($iGlowWidth)
    Local $iGlowDstHeight = Render_ScaledSize($iGlowHeight)
    Local $iGlowDstX = $iCompositeDstX - Int(($iGlowDstWidth - $iCompositeDstWidth) / 2)
    Local $iGlowDstY = $iCompositeDstY - Int(($iGlowDstHeight - $iCompositeDstHeight) / 2)
    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hGlowBitmap, $iGlowDstX, $iGlowDstY, $iGlowDstWidth, $iGlowDstHeight)
EndFunc

Func Render_DrawStudentLower($iIndex)
    Local $iX = Render_WorldToScreenX($g_aStudents[$iIndex][$STUDENT_WORLD_X])
    Local $iY = Render_WorldToScreenY($g_aStudents[$iIndex][$STUDENT_WORLD_Y])

    Render_DrawStudentGlow($iIndex, $iX, $iY)

    If $g_aStudentCompositeLower[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeLower[$iIndex], $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), $g_aStudentCompositeLowerWidth[$iIndex], $g_aStudentCompositeLowerHeight[$iIndex])
    Else
        Student_DrawCompositeLowerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iIndex, $iX, $iY)
    EndIf
EndFunc

Func Render_DrawStudentUpper($iIndex)
    Local $iX = Render_WorldToScreenX($g_aStudents[$iIndex][$STUDENT_WORLD_X])
    Local $iY = Render_WorldToScreenY($g_aStudents[$iIndex][$STUDENT_WORLD_Y])

    If $g_aStudentCompositeUpper[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeUpper[$iIndex], $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), $g_aStudentCompositeUpperWidth[$iIndex], $g_aStudentCompositeUpperHeight[$iIndex])
    Else
        Student_DrawCompositeUpperToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iIndex, $iX, $iY)
    EndIf

    Render_DrawStudentBars($iIndex, $iX + Render_ScaledSize(6), $iY - Render_ScaledSize(5))
EndFunc

Func Render_DrawStudentLayerToGraphics($hGraphics, $iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, Render_ScaledSize($iSrcW), Render_ScaledSize($iSrcH))
EndFunc

Func Render_DrawStudentLayer($iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
    Render_DrawStudentLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBitmapLayerToGraphics($hGraphics, $hBitmap, $iDstX, $iDstY)
    If $hBitmap = 0 Then
        Return
    EndIf

    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hBitmap, _GDIPlus_ImageGetWidth($hBitmap), _GDIPlus_ImageGetHeight($hBitmap), $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hBitmap, $iWidth, $iHeight, $iDstX, $iDstY)
    If $hBitmap = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBitmap, $iDstX, $iDstY, Render_ScaledSize($iWidth), Render_ScaledSize($iHeight))
EndFunc

Func Render_DrawStudentBitmapLayer($hBitmap, $iDstX, $iDstY)
    Render_DrawStudentBitmapLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $hBitmap, $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBars($iIndex, $iX, $iY)
    Student_EnsureBarsBitmap($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentBarsBitmap) Then
        Return
    EndIf
    If $g_aStudentBarsBitmap[$iIndex] = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentBarsBitmap[$iIndex], $iX - $g_aStudentBarsOffsetX[$iIndex], $iY, $g_aStudentBarsWidth[$iIndex], $g_aStudentBarsHeight[$iIndex])
EndFunc

Func Render_DrawHoverCard($iStudent)
    Render_EnsureHoverCardCache($iStudent)
    If $g_hHoverCardBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hHoverCardBitmap, 0, 0)
        Render_DrawMouseHintToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], 20, 55, True)
        Return
    EndIf

    Render_DrawHoverCardToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent, True)
EndFunc

Func Render_DrawHoverCardToGraphics($hGraphics, $iStudent, $bDrawMouseHint = True)
    Local $hBrushPanel = Render_CreateSolidBrush(0x55000000)
    Local $hBrushBottomBand = Render_CreateSolidBrush(0x66301812)
    Local $sFirstName = Render_GetStudentFirstName($iStudent)
    Local $sAverage = Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "/20"
    Local $sCharacter = $g_aStudents[$iStudent][$STUDENT_CHARACTER]
    Local $iCardX = 14
    Local $iCardY = 6
    Local $iCardWidth = 216
    Local $iCardHeight = 66
    Local $iAverageX = $iCardX + $iCardWidth - 2 - Render_MeasureTextWidth($hGraphics, $sAverage, 9)
    Local $iCharacterX = $iCardX + $iCardWidth - 2 - Render_MeasureTextWidth($hGraphics, $sCharacter, 7)
    Local $iMouseY = $iCardY + $iCardHeight - 17
    Local $iHintY = $iCardY + $iCardHeight - 12

    Render_DrawBlurredBackdrop($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2)
    Render_FillRoundedRect($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2, $hBrushPanel)
    Render_FillRoundedRectBottomBand($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2, 12, $hBrushBottomBand)
    Render_DrawStudentOverlaySpriteToGraphics($hGraphics, $iStudent, $iCardX + 3, $iCardY + 6)
    Render_DrawTextOnGraphics($hGraphics, $sFirstName, $iCardX + 38, $iCardY + 5, 10, 0xFFF4F2DD)
    Local $iGaugeNextX = Render_DrawHoverGaugeToGraphics($hGraphics, $iCardX + 38, $iCardY + 24, $g_aStudents[$iStudent][$STUDENT_HP], $g_aStudents[$iStudent][$STUDENT_HP_MAX], 0, 0xFFE53C61)
    Render_DrawHoverGaugeToGraphics($hGraphics, $iGaugeNextX, $iCardY + 24, $g_aStudents[$iStudent][$STUDENT_BOREDOM], $g_aStudents[$iStudent][$STUDENT_BOREDOM_MAX], 1, 0xFFF7F7F7)
    Render_DrawTextOnGraphics($hGraphics, $sAverage, $iAverageX, $iCardY + 5, 9, 0xFFF3F3F3)

    If $bDrawMouseHint Then
        Render_DrawMouseHintToGraphics($hGraphics, $iCardX + 6, $iMouseY, True)
    EndIf
    Render_DrawTextOnGraphics($hGraphics, "Clic-droit : plus d'infos", $iCardX + 22, $iHintY, 7, 0xFFD2C7AC)
    Render_DrawTextOnGraphics($hGraphics, $sCharacter, $iCharacterX, $iHintY, 7, 0xFFFFC000)

    _GDIPlus_BrushDispose($hBrushBottomBand)
    _GDIPlus_BrushDispose($hBrushPanel)
EndFunc

Func Render_GetStudentFirstName($iStudent)
    Local $aParts = StringSplit(StringStripWS($g_aStudents[$iStudent][$STUDENT_NAME], 3), " ", 2)
    If UBound($aParts) > 0 Then
        Return $aParts[0]
    EndIf
    Return $g_aStudents[$iStudent][$STUDENT_NAME]
EndFunc

Func Render_DrawStudentOverlaySprite($iStudent, $iX, $iY)
    Render_DrawStudentOverlaySpriteToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent, $iX, $iY)
EndFunc

Func Render_DrawStudentOverlaySpriteToGraphics($hGraphics, $iStudent, $iX, $iY)
    Local $iDrawX = $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
    Local $iDrawY = $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Local $iCompositeWidth = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
    Local $iMirrorTranslateX = ($iDrawX * 2) + $iCompositeWidth

    _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_LEGS, 0, 0, 8, 5, $iX + Render_ScaledSize(2), $iY + Render_ScaledSize(15))
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_TORSO, 0, 0, 10, 5, $iX + Render_ScaledSize(1), $iY + Render_ScaledSize(10))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iStudent][1], $g_aStudentTintWidths[$iStudent][1], $g_aStudentTintHeights[$iStudent][1], $iX + Render_ScaledOffset(0), $iY + Render_ScaledOffset(9))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iStudent][0], $g_aStudentTintWidths[$iStudent][0], $g_aStudentTintHeights[$iStudent][0], $iX + Render_ScaledSize(1), $iY + Render_ScaledSize(15))

    Student_DrawCompositeUpperToGraphics($hGraphics, $iStudent, $iX, $iY, 4)
    _GDIPlus_GraphicsResetTransform($hGraphics)
EndFunc

Func Render_DrawHoverGauge($iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
    Return Render_DrawHoverGaugeToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
EndFunc

Func Render_DrawHoverGaugeToGraphics($hGraphics, $iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
    Local $aIconWidths[3] = [14, 12, 14]
    Local $iSrcX = 0
    Local $iIconWidth = 0
    Local $iIconHeight = 0

    If $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iIconHeight = Render_GetAssetHeight($ASSET_LIFE_ENNUI_BIG)
        If $iIconFrame < 0 Or $iIconFrame >= UBound($aIconWidths) Then
            $iIconFrame = 0
        EndIf
        For $i = 0 To $iIconFrame - 1
            $iSrcX += $aIconWidths[$i]
        Next
        $iIconWidth = $aIconWidths[$iIconFrame]
    Else
        Return $iX
    EndIf
    If $iValue < 0 Then
        $iValue = 0
    EndIf

    For $i = 0 To $iValue - 1
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], $iSrcX, 0, $iIconWidth, $iIconHeight, $iX + ($i * $iIconWidth), $iY, $iIconWidth, $iIconHeight)
    Next

    Return $iX + ($iValue * $iIconWidth)
EndFunc

Func Render_DrawStudentFallbackPresent($iIndex, $iDstX, $iDstY)
    Local $aAccent[8] = [0xFF5E9CF5, 0xFFF28C42, 0xFFE95C89, 0xFF7DDB7A, 0xFFC968F4, 0xFFF0D14A, 0xFF55D0D6, 0xFFE06A5F]
    Local $hBrushBody = Render_CreateSolidBrush(0xFF8D5A3A)
    Local $hBrushHead = Render_CreateSolidBrush(0xFFD9A57D)
    Local $hBrushAccent = Render_CreateSolidBrush($aAccent[Mod($g_aStudents[$iIndex][$STUDENT_SPRITE_ID], 8)])

    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 3, $iDstY + 8, 6, 10, $hBrushBody)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 4, $iDstY + 18, 1, 4, $hBrushBody)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 7, $iDstY + 18, 1, 4, $hBrushBody)
    _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 2, $iDstY + 1, 8, 8, $hBrushHead)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 2, $iDstY + 10, 8, 2, $hBrushAccent)

    _GDIPlus_BrushDispose($hBrushAccent)
    _GDIPlus_BrushDispose($hBrushHead)
    _GDIPlus_BrushDispose($hBrushBody)
EndFunc

Func Render_BuildDetailOverlayCacheKey($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf

    Local $sKey = ""
    $sKey &= Int($iStudent) & "|"
    $sKey &= $g_aStudents[$iStudent][$STUDENT_NAME] & "|"
    $sKey &= Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|"
    $sKey &= $g_aStudents[$iStudent][$STUDENT_CHARACTER] & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|"
    $sKey &= String($g_aStudents[$iStudent][$STUDENT_EFFECTS]) & "|"
    $sKey &= Int(Render_GetSnappedCameraX()) & "|"
    $sKey &= Int(Render_GetSnappedCameraY())
    Return $sKey
EndFunc

Func Render_BuildHoverCardCacheKey($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf

    Local $sKey = ""
    $sKey &= Int($iStudent) & "|"
    $sKey &= Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|"
    $sKey &= String($g_aStudents[$iStudent][$STUDENT_EFFECTS]) & "|"
    $sKey &= Int(Render_GetSnappedCameraX()) & "|"
    $sKey &= Int(Render_GetSnappedCameraY())
    Return $sKey
EndFunc

Func Render_EnsureHoverCardCache($iStudent)
    If $g_hHoverCardGraphics = 0 Or $g_hHoverCardBitmap = 0 Then
        Render_CreateHoverCardCache()
    EndIf
    If $g_hHoverCardGraphics = 0 Or $g_hHoverCardBitmap = 0 Then
        Return
    EndIf

    Local $sHoverKey = Render_BuildHoverCardCacheKey($iStudent)
    If $sHoverKey = $g_sHoverCardCacheKey Then
        Return
    EndIf

    Render_RebuildHoverCardCache($iStudent, $sHoverKey)
EndFunc

Func Render_RebuildHoverCardCache($iStudent, $sHoverKey)
    _GDIPlus_GraphicsClear($g_hHoverCardGraphics, 0x00000000)
    Render_DrawHoverCardToGraphics($g_hHoverCardGraphics, $iStudent, False)
    $g_sHoverCardCacheKey = $sHoverKey
EndFunc

Func Render_EnsureDetailOverlayCache($iStudent)
    If $g_hDetailOverlayGraphics = 0 Or $g_hDetailOverlayBitmap = 0 Then
        Render_CreateDetailOverlayCache()
    EndIf
    If $g_hDetailOverlayGraphics = 0 Or $g_hDetailOverlayBitmap = 0 Then
        Return
    EndIf

    Local $sDetailKey = Render_BuildDetailOverlayCacheKey($iStudent)
    If $sDetailKey = $g_sDetailOverlayCacheKey Then
        Return
    EndIf

    Render_RebuildDetailOverlayCache($iStudent, $sDetailKey)
EndFunc

Func Render_RebuildDetailOverlayCache($iStudent, $sDetailKey)
    _GDIPlus_GraphicsClear($g_hDetailOverlayGraphics, 0x00000000)
    Render_DrawDetailOverlayToGraphics($g_hDetailOverlayGraphics, $iStudent)
    $g_sDetailOverlayCacheKey = $sDetailKey
EndFunc

Func Render_DrawDetailOverlay($iStudent)
    Render_EnsureDetailOverlayCache($iStudent)
    If $g_hDetailOverlayBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hDetailOverlayBitmap, 0, 0)
        Return
    EndIf

    Render_DrawDetailOverlayToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent)
EndFunc

Func Render_DrawDetailOverlayToGraphics($hGraphics, $iStudent)
    Local $hBrushShade = Render_CreateSolidBrush(0xB0000000)
    Local $hBrushPanel = Render_CreateSolidBrush(0xE0101014)
    Local $hBrushLine = Render_CreateSolidBrush(0x884B4E57)
    Local $iPanelX = 0
    Local $iPanelY = 8
    Local $iPanelWidth = 324
    Local $iPanelHeight = 176
    Local $iTextLeft = 16
    Local $iNameColor = 0xFF9DCCFF
    Local $iValueColor = 0xFFFF585B
    Local $iGaugeIconX = 0
    Local $iGaugeValueX = 0
    Local $iGaugeY = 0
    Local $sBoredomValue = "--"
    Local $sLifeValue = "--"
    Local $iSkillAsset = Data_GetSkillAsset($g_aStudents[$iStudent][$STUDENT_SKILL])

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBrushShade)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrushPanel)

    If $g_aStudents[$iStudent][$STUDENT_HP] > 0 Then
        $sLifeValue = String($g_aStudents[$iStudent][$STUDENT_HP])
    EndIf
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] > 0 Then
        $sBoredomValue = String($g_aStudents[$iStudent][$STUDENT_BOREDOM])
    EndIf

    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_NAME], $iTextLeft, 16, 18, $iNameColor)
    Render_DrawTextOnGraphics($hGraphics, "Note : " & Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "/20", $iTextLeft, 40, 10, $iNameColor)
    Render_DrawTextOnGraphics($hGraphics, "Caractère :", $iTextLeft, 62, 10, 0xFFF7F7F7)
    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_CHARACTER], 82, 62, 10, 0xFFB66DBA)
    Render_DrawTextOnGraphics($hGraphics, "Bêtise :", $iTextLeft, 76, 10, 0xFFF7F7F7)
    $iGaugeValueX = 64
    $iGaugeY = 76
    Render_DrawTextOnGraphics($hGraphics, $sLifeValue, $iGaugeValueX, $iGaugeY, 10, $iValueColor)
    If $sLifeValue > 0 And $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iGaugeIconX = $iGaugeValueX + Render_MeasureTextWidth($hGraphics, $sLifeValue, 10) + 4
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], 0, 0, 14, 11, _
                $iGaugeIconX, $iGaugeY + 3, 14, 11)
    EndIf

    Render_DrawTextOnGraphics($hGraphics, "Ennui :", $iTextLeft, 90, 10, 0xFFF7F7F7)
    $iGaugeValueX = 59
    $iGaugeY = 90
    Render_DrawTextOnGraphics($hGraphics, $sBoredomValue, $iGaugeValueX, $iGaugeY, 10, 0xFFF7F7F7)
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] > 0 And $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iGaugeIconX = $iGaugeValueX + Render_MeasureTextWidth($hGraphics, $sBoredomValue, 10) + 4
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], 14, 0, 12, 11, _
                $iGaugeIconX, $iGaugeY + 3, 12, 11)
    EndIf

    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX + 20, 110, $iPanelWidth - 40, 1, $hBrushLine)

    If $iSkillAsset >= 0 And $g_aAssets[$iSkillAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iSkillAsset], 16, 125, 20, 20)
    EndIf
    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_SKILL], 44, 125, 18, 0xFFF19B2C)
    Render_DrawTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_SKILL_DESC], 16, 149, 9, 0xFFDD9150, $iPanelWidth - 26, 40)

    _GDIPlus_BrushDispose($hBrushLine)
    _GDIPlus_BrushDispose($hBrushPanel)
    _GDIPlus_BrushDispose($hBrushShade)
EndFunc
