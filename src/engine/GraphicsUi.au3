Func Render_FillRoundedRect($hGraphics, $iX, $iY, $iWidth, $iHeight, $iRadius, $hBrush)
    Local $hPath = Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $hPath = 0 Then
        _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY, $iWidth, $iHeight, $hBrush)
        Return
    EndIf

    _GDIPlus_GraphicsFillPath($hGraphics, $hPath, $hBrush)
    _GDIPlus_PathDispose($hPath)
EndFunc

Func Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $iWidth <= 0 Or $iHeight <= 0 Then
        Return 0
    EndIf
    If $iRadius < 1 Then
        $iRadius = 0
    EndIf

    Local $iDiameter = $iRadius * 2
    If $iDiameter > $iWidth Then
        $iDiameter = $iWidth
    EndIf
    If $iDiameter > $iHeight Then
        $iDiameter = $iHeight
    EndIf

    Local $hPath = _GDIPlus_PathCreate()
    If $hPath = 0 Then
        Return 0
    EndIf

    If $iDiameter < 1 Then
        _GDIPlus_PathAddLine($hPath, $iX, $iY, $iX + $iWidth, $iY)
        _GDIPlus_PathAddLine($hPath, $iX + $iWidth, $iY, $iX + $iWidth, $iY + $iHeight)
        _GDIPlus_PathAddLine($hPath, $iX + $iWidth, $iY + $iHeight, $iX, $iY + $iHeight)
        _GDIPlus_PathCloseFigure($hPath)
        Return $hPath
    EndIf

    _GDIPlus_PathAddArc($hPath, $iX, $iY, $iDiameter, $iDiameter, 180, 90)
    _GDIPlus_PathAddArc($hPath, $iX + $iWidth - $iDiameter, $iY, $iDiameter, $iDiameter, 270, 90)
    _GDIPlus_PathAddArc($hPath, $iX + $iWidth - $iDiameter, $iY + $iHeight - $iDiameter, $iDiameter, $iDiameter, 0, 90)
    _GDIPlus_PathAddArc($hPath, $iX, $iY + $iHeight - $iDiameter, $iDiameter, $iDiameter, 90, 90)
    _GDIPlus_PathCloseFigure($hPath)
    Return $hPath
EndFunc

Func Render_DrawBlurredBackdrop($hGraphics, $iX, $iY, $iWidth, $iHeight, $iRadius)
    Local $hSourceBitmap = 0

    If $g_tEngine[$ENGINE_LOGICAL_GFX] = $g_tEngine[$ENGINE_GAME_VIEW_GFX] And $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] <> 0 Then
        $hSourceBitmap = _GDIPlus_BitmapCloneArea($g_tEngine[$ENGINE_GAME_VIEW_BITMAP], 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $GDIP_PXF32ARGB)
    ElseIf $g_tEngine[$ENGINE_LOGICAL_BITMAP] <> 0 Then
        $hSourceBitmap = _GDIPlus_BitmapCreateFromHBITMAP($g_tEngine[$ENGINE_LOGICAL_BITMAP])
    EndIf

    If $hSourceBitmap = 0 Then
        Return
    EndIf

    Local $hBlurBitmap = _GDIPlus_BitmapCloneArea($hSourceBitmap, $iX, $iY, $iWidth, $iHeight, $GDIP_PXF32ARGB)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    If $hBlurBitmap = 0 Then
        Return
    EndIf

    Local $hEffect = _GDIPlus_EffectCreateBlur(15.0, False)
    If $hEffect <> 0 Then
        _GDIPlus_BitmapApplyEffectEx($hBlurBitmap, $hEffect)
        _GDIPlus_EffectDispose($hEffect)
    EndIf

    Local $hPath = Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $hPath <> 0 Then
        _GDIPlus_GraphicsSetClipPath($hGraphics, $hPath)
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBlurBitmap, $iX, $iY, $iWidth, $iHeight)
        _GDIPlus_GraphicsResetClip($hGraphics)
        _GDIPlus_PathDispose($hPath)
    Else
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBlurBitmap, $iX, $iY, $iWidth, $iHeight)
    EndIf

    _GDIPlus_BitmapDispose($hBlurBitmap)
EndFunc

Func Render_FillRoundedRectBottomBand($hGraphics, $iX, $iY, $iWidth, $iHeight, $iRadius, $iBandHeight, $hBrush)
    If $iBandHeight <= 0 Then
        Return
    EndIf
    If $iBandHeight > $iHeight Then
        $iBandHeight = $iHeight
    EndIf

    Local $hPath = Render_CreateRoundedRectPath($iX, $iY, $iWidth, $iHeight, $iRadius)
    If $hPath = 0 Then
        _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY + $iHeight - $iBandHeight, $iWidth, $iBandHeight, $hBrush)
        Return
    EndIf

    _GDIPlus_GraphicsSetClipPath($hGraphics, $hPath)
    _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY + $iHeight - $iBandHeight, $iWidth, $iBandHeight, $hBrush)
    _GDIPlus_GraphicsResetClip($hGraphics)
    _GDIPlus_PathDispose($hPath)
EndFunc

Func Render_MeasureTextWidth($hGraphics, $sText, $iSize)
    If $g_hFontFamily = 0 Or $g_hStringFormat = 0 Then
        Return 0
    EndIf

    Local $hFont = Render_GetFont($iSize)
    If $hFont = 0 Then
        Return 0
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf

    Return Int(DllStructGetData($aInfo[0], "Width") + 0.5)
EndFunc

Func Render_MeasureBigTextWidth($hGraphics, $sText, $iSize)
    If $g_hStringFormat = 0 Then
        Return 0
    EndIf

    Local $hFont = Render_GetBigFont($iSize)
    If $hFont = 0 Then
        Return 0
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf

    Return Int(DllStructGetData($aInfo[0], "Width") + 0.5)
EndFunc

Func Render_DrawTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hFontFamily = 0 Or $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)

    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawBigTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetBigFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)

    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawMouseHint($iX, $iY, $bRightClick)
    Render_DrawMouseHintToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX, $iY, $bRightClick)
EndFunc

Func Render_DrawMouseHintToGraphics($hGraphics, $iX, $iY, $bRightClick)
    If $g_aAssets[$ASSET_MOUSE] = 0 Then
        Return
    EndIf

    Static $hMouseAnimTimer = 0
    Local $aFrames[4]
    If $hMouseAnimTimer = 0 Then
        $hMouseAnimTimer = TimerInit()
    EndIf

    If $bRightClick Then
        $aFrames[0] = 0
        $aFrames[1] = 1
        $aFrames[2] = 2
        $aFrames[3] = 1
    Else
        $aFrames[0] = 0
        $aFrames[1] = 3
        $aFrames[2] = 4
        $aFrames[3] = 3
    EndIf

    Local $iFrameWidth = Int(Render_GetAssetWidth($ASSET_MOUSE) / 5)
    Local $iFrameHeight = Render_GetAssetHeight($ASSET_MOUSE)
    Local $iFrameIndex = $aFrames[Mod(Int(TimerDiff($hMouseAnimTimer) / 120), 4)]

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_MOUSE], _
            $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, _
            $iX, $iY, $iFrameWidth, $iFrameHeight)
EndFunc
