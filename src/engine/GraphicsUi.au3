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
        Local $aPoints[5][2] = [ _
                [4, 0], _
                [$iX, $iY], _
                [$iX + $iWidth, $iY], _
                [$iX + $iWidth, $iY + $iHeight], _
                [$iX, $iY + $iHeight] _
        ]
        _GDIPlus_PathAddPolygon($hPath, $aPoints)
        Return $hPath
    EndIf

    _GDIPlus_PathAddArc($hPath, $iX, $iY, $iDiameter, $iDiameter, 180, 90)
    _GDIPlus_PathAddArc($hPath, $iX + $iWidth - $iDiameter, $iY, $iDiameter, $iDiameter, 270, 90)
    _GDIPlus_PathAddArc($hPath, $iX + $iWidth - $iDiameter, $iY + $iHeight - $iDiameter, $iDiameter, $iDiameter, 0, 90)
    _GDIPlus_PathAddArc($hPath, $iX, $iY + $iHeight - $iDiameter, $iDiameter, $iDiameter, 90, 90)
    _GDIPlus_PathCloseFigure($hPath)
    Return $hPath
EndFunc

Func Render_MeasureTextWidth($hGraphics, $sText, $iSize)
    If $g_hFontFamily = 0 Or $g_hStringFormat = 0 Then
        Return 0
    EndIf

    Local $hFont = Render_GetFont($iSize)
    If $hFont = 0 Then
        Return 0
    EndIf

    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, 1000, 100, $fW, $fH) Then
        Return 0
    EndIf

    Return Int($fW + 0.5)
EndFunc

Func Render_MeasureBigTextWidth($hGraphics, $sText, $iSize)
    If $g_hStringFormat = 0 Then
        Return 0
    EndIf

    Local $hFont = Render_GetBigFont($iSize)
    If $hFont = 0 Then
        Return 0
    EndIf

    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, 1000, 100, $fW, $fH) Then
        Return 0
    EndIf

    Return Int($fW + 0.5)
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

; $fAlpha : fondu d'apparition de l'icone (carte de survol d'un eleve, issue #1315).
Func Render_DrawMouseHintToGraphics($hGraphics, $iX, $iY, $bRightClick, $fAlpha = 1.0)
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

    If $fAlpha <= 0.004 Then Return
    Local $hAttr = 0
    If $fAlpha < 0.999 Then $hAttr = Render_ApplyFadeImageAttributes($fAlpha)
    If $hAttr <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_MOUSE], _
                $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, _
                $iX, $iY, $iFrameWidth, $iFrameHeight, $hAttr)
        Return
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_MOUSE], _
            $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, _
            $iX, $iY, $iFrameWidth, $iFrameHeight)
EndFunc
