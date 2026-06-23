Func Render_NormalizeFontSize($iSize)
    $iSize = Int($iSize)
    If $iSize < 1 Then
        $iSize = 1
    EndIf
    Return 6 * 2 ^ ($iSize - 1)
EndFunc

Func Render_GetFont($iSize)
    $iSize = Int($iSize)
    If $iSize < 1 Then
        $iSize = 1
    EndIf
    If $iSize >= UBound($g_aFonts) Then
        Return _GDIPlus_FontCreate($g_hFontFamily, $iSize, 0)
    EndIf
    If $g_aFonts[$iSize] = 0 Then
        $g_aFonts[$iSize] = _GDIPlus_FontCreate($g_hFontFamily, $iSize, 0)
    EndIf
    Return $g_aFonts[$iSize]
EndFunc

Func Render_GetBigFont($iSize)
    If $g_hBigFontFamily = 0 Then
        Return Render_GetFont($iSize)
    EndIf
    $iSize = Render_NormalizeFontSize($iSize)

    If $iSize >= UBound($g_aBigFonts) Then
        Return _GDIPlus_FontCreate($g_hBigFontFamily, $iSize, 0)
    EndIf
    If $g_aBigFonts[$iSize] = 0 Then
        $g_aBigFonts[$iSize] = _GDIPlus_FontCreate($g_hBigFontFamily, $iSize, 0)
    EndIf
    Return $g_aBigFonts[$iSize]
EndFunc

Func Render_GetSmallFont($iSize)
    If $g_hSmallFontFamily = 0 Then
        Return Render_GetFont($iSize)
    EndIf
    $iSize = Render_NormalizeFontSize($iSize)
    If $iSize >= UBound($g_aSmallFonts) Then
        Return _GDIPlus_FontCreate($g_hSmallFontFamily, $iSize, 0)
    EndIf
    If $g_aSmallFonts[$iSize] = 0 Then
        $g_aSmallFonts[$iSize] = _GDIPlus_FontCreate($g_hSmallFontFamily, $iSize, 0)
    EndIf
    Return $g_aSmallFonts[$iSize]
EndFunc

Func Render_GetDigitalFont($iSize)
    If $g_hDigitalFontFamily = 0 Then
        Return Render_GetFont($iSize)
    EndIf
    $iSize = Int($iSize)
    If $iSize < 1 Then
        $iSize = 1
    EndIf
    If $iSize >= UBound($g_aDigitalFonts) Then
        Return _GDIPlus_FontCreate($g_hDigitalFontFamily, $iSize, 0)
    EndIf
    If $g_aDigitalFonts[$iSize] = 0 Then
        $g_aDigitalFonts[$iSize] = _GDIPlus_FontCreate($g_hDigitalFontFamily, $iSize, 0)
    EndIf
    Return $g_aDigitalFonts[$iSize]
EndFunc

Func Render_CreatePrivateFontFamily($sRelativeFontPath, ByRef $hFontCollection, ByRef $sFontInternalName, $sFallbackFamilyName = "")
    If $hFontCollection <> 0 Then
        _GDIPlus_FontPrivateCollectionDispose($hFontCollection)
        $hFontCollection = 0
    EndIf

    $sFontInternalName = ""

    Local $sFontPath = Game_ProjectPath($sRelativeFontPath)
    If Not FileExists($sFontPath) Then
        Return 0
    EndIf

    $sFontInternalName = _WinAPI_GetFontResourceInfo($sFontPath, Default, 1)
    If $sFontInternalName = "" Then
        $sFontInternalName = $sFallbackFamilyName
    EndIf

    $hFontCollection = _GDIPlus_FontPrivateCreateCollection()
    If $hFontCollection = 0 Then
        Return 0
    EndIf

    _GDIPlus_FontPrivateAddFont($hFontCollection, $sFontPath)

    Local $hFontFamily = 0
    If $sFontInternalName <> "" Then
        $hFontFamily = _GDIPlus_FontFamilyCreateFromCollection($sFontInternalName, $hFontCollection)
    EndIf
    If $hFontFamily = 0 And $sFallbackFamilyName <> "" And $sFallbackFamilyName <> $sFontInternalName Then
        $hFontFamily = _GDIPlus_FontFamilyCreateFromCollection($sFallbackFamilyName, $hFontCollection)
    EndIf
    Return $hFontFamily
EndFunc

Func Render_MeasureSmallText($hGraphics, $sText, $iSize)
    If $g_hStringFormat = 0 Then
        Return SetError(1, 0, 0)
    EndIf
    Local $hFont = Render_GetSmallFont($iSize)
    If $hFont = 0 Then
        Return SetError(2, 0, 0)
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return SetError(3, 0, 0)
    EndIf

    Local $aMeasure[2]
    $aMeasure[0] = Int(DllStructGetData($aInfo[0], "Width") + 0.5) + ($SMALL_TEXT_PADDING_X * 2)
    $aMeasure[1] = Int(DllStructGetData($aInfo[0], "Height") + 0.5) + ($SMALL_TEXT_PADDING_Y * 2)
    Return $aMeasure
EndFunc

Func Render_DrawSmallTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetSmallFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX + $SMALL_TEXT_PADDING_X, $iY + $SMALL_TEXT_PADDING_Y, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)

    _GDIPlus_BrushDispose($hBrush)
EndFunc

; Construit un bitmap autonome (PARGB) contenant le texte "small" avec sa bordure,
; dimensionne au plus juste, et remonte sa taille via ByRef. Renvoie 0 en cas
; d'echec ; l'appelant doit disposer le bitmap. Sert au rendu direct
; (Render_DrawSmallOutlinedTextOnGraphics) comme aux caches qui conservent le
; bitmap entre les frames (cf. titre de ciblage, US #437).
Func Render_CreateSmallOutlinedTextBitmap($hMeasureGraphics, $sText, $iSize, $iColor, $iOutlineColor, $iOutlineOffset, ByRef $iBitmapWidth, ByRef $iBitmapHeight)
    $iBitmapWidth = 0
    $iBitmapHeight = 0
    If $hMeasureGraphics = 0 Or $sText = "" Then
        Return 0
    EndIf
    If $iOutlineOffset < 0 Then
        $iOutlineOffset = 0
    EndIf

    Local $aMeasure = Render_MeasureSmallText($hMeasureGraphics, $sText, $iSize)
    If Not IsArray($aMeasure) Then
        Return 0
    EndIf

    Local $iTextWidth = $aMeasure[0]
    Local $iTextHeight = $aMeasure[1]
    If $iTextWidth < 1 Then
        $iTextWidth = Render_NormalizeFontSize($iSize)
    EndIf
    If $iTextHeight < 1 Then
        $iTextHeight = Render_NormalizeFontSize($iSize)
    EndIf

    Local $iW = $iTextWidth + ($iOutlineOffset * 2)
    Local $iH = $iTextHeight + ($iOutlineOffset * 2)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    Local $hBitmapGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hBitmapGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hBitmapGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hBitmapGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hBitmapGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hBitmapGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hBitmapGraphics, 0x00000000)

    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, 0, $iOutlineOffset, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset * 2, $iOutlineOffset, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset, 0, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset, $iOutlineOffset * 2, $iSize, $iOutlineColor, $iTextWidth, $iTextHeight)
    Render_DrawSmallTextOnGraphics($hBitmapGraphics, $sText, $iOutlineOffset, $iOutlineOffset, $iSize, $iColor, $iTextWidth, $iTextHeight)

    _GDIPlus_GraphicsDispose($hBitmapGraphics)
    $iBitmapWidth = $iW
    $iBitmapHeight = $iH
    Return $hBitmap
EndFunc

Func Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iOutlineColor, $fAlpha = 1.0, $iOutlineOffset = 1)
    If $hGraphics = 0 Or $sText = "" Then
        Return
    EndIf
    If $iOutlineOffset < 0 Then
        $iOutlineOffset = 0
    EndIf

    Local $iBitmapWidth = 0
    Local $iBitmapHeight = 0
    Local $hBitmap = Render_CreateSmallOutlinedTextBitmap($hGraphics, $sText, $iSize, $iColor, $iOutlineColor, $iOutlineOffset, $iBitmapWidth, $iBitmapHeight)
    If $hBitmap = 0 Then
        Return
    EndIf

    Local $iDrawX = $iX - $iOutlineOffset
    Local $iDrawY = $iY - $iOutlineOffset
    If $fAlpha >= 0.999 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight)
    Else
        Local $hAttributes = Render_CreateFadeImageAttributes($fAlpha)
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight, $hAttributes)
            _GDIPlus_ImageAttributesDispose($hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight)
        EndIf
    EndIf

    _GDIPlus_BitmapDispose($hBitmap)
EndFunc

Func Render_DrawDigitalTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetDigitalFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)

    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_DrawDigitalTextRightAlignedOnGraphics($hGraphics, $sText, $iRightX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    Local $iTextWidth = Render_MeasureDigitalTextWidth($hGraphics, $sText, $iSize)
    Local $iDrawX = $iRightX - $iTextWidth
    If $iLayoutWidth < $iTextWidth Then
        $iLayoutWidth = $iTextWidth
    EndIf
    Render_DrawDigitalTextOnGraphics($hGraphics, $sText, $iDrawX, $iY, $iSize, $iColor, $iLayoutWidth, $iLayoutHeight)
EndFunc

Func Render_MeasureDigitalTextWidth($hGraphics, $sText, $iSize)
    If $g_hStringFormat = 0 Then
        Return 0
    EndIf
    Local $hFont = Render_GetDigitalFont($iSize)
    If $hFont = 0 Then
        Return 0
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf

    Return Int(DllStructGetData($aInfo[0], "Width"))
EndFunc
