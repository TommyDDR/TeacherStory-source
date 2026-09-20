Func Render_LoadBitmapFont()
    Render_DisposeBitmapFont()

    $g_hBitmapFontImage = Render_LoadImage("assets/fonts/teacher_story_pixel.png")
    If $g_hBitmapFontImage = 0 Then
        Return
    EndIf

    Local $sJsonPath = Game_ProjectPath("assets/fonts/teacher_story_pixel.json")
    If Not FileExists($sJsonPath) Then
        Return
    EndIf

    Local $sJson = FileRead($sJsonPath)
    If @error Or $sJson = "" Then
        Return
    EndIf

    Local $aMatch = StringRegExp($sJson, '"lineHeight"\s*:\s*(\d+)', 1)
    If IsArray($aMatch) Then
        $g_iBitmapFontLineHeight = Number($aMatch[0])
    EndIf
    $aMatch = StringRegExp($sJson, '"baselineBottomPadding"\s*:\s*(\d+)', 1)
    If IsArray($aMatch) Then
        $g_iBitmapFontBaselineBottomPadding = Number($aMatch[0])
    EndIf
    $aMatch = StringRegExp($sJson, '"defaultLetterSpacing"\s*:\s*(\d+)', 1)
    If IsArray($aMatch) Then
        $g_iBitmapFontLetterSpacing = Number($aMatch[0])
    EndIf

    Local $aGlyphMatches = StringRegExp($sJson, '(?s)"((?:[^"\\]|\\.)+)":\s*\{\s*"x":\s*(-?\d+),\s*"y":\s*(-?\d+),\s*"w":\s*(\d+),\s*"h":\s*(\d+),\s*"xAdvance":\s*(\d+),\s*"xOffset":\s*(-?\d+),\s*"yOffset":\s*(-?\d+)', 3)
    If Not IsArray($aGlyphMatches) Then
        Return
    EndIf

    Local $iGlyphCount = Int(UBound($aGlyphMatches) / 8)
    ReDim $g_aBitmapFontChars[$iGlyphCount]
    ReDim $g_aBitmapFontGlyphs[$iGlyphCount][7]

    Local $iWrite = 0
    For $i = 0 To UBound($aGlyphMatches) - 8 Step 8
        $g_aBitmapFontChars[$iWrite] = Render_DecodeJsonString($aGlyphMatches[$i])
        $g_aBitmapFontGlyphs[$iWrite][0] = Number($aGlyphMatches[$i + 1])
        $g_aBitmapFontGlyphs[$iWrite][1] = Number($aGlyphMatches[$i + 2])
        $g_aBitmapFontGlyphs[$iWrite][2] = Number($aGlyphMatches[$i + 3])
        $g_aBitmapFontGlyphs[$iWrite][3] = Number($aGlyphMatches[$i + 4])
        $g_aBitmapFontGlyphs[$iWrite][4] = Number($aGlyphMatches[$i + 5])
        $g_aBitmapFontGlyphs[$iWrite][5] = Number($aGlyphMatches[$i + 6])
        $g_aBitmapFontGlyphs[$iWrite][6] = Number($aGlyphMatches[$i + 7])
        $iWrite += 1
    Next

    Render_RebuildBitmapFontGlyphIndex()
EndFunc

; Index caractere -> indice de glyphe (issue #737) : Render_FindBitmapFontGlyphIndex
; balayait la table entiere POUR CHAQUE caractere dessine ou mesure.
Func Render_RebuildBitmapFontGlyphIndex()
    Local $mIndex[]
    For $i = 0 To UBound($g_aBitmapFontChars) - 1
        $mIndex[$g_aBitmapFontChars[$i]] = $i
    Next
    $g_mBitmapFontGlyphIndex = $mIndex
EndFunc

Func Render_DisposeBitmapFont()
    If $g_hBitmapFontImage <> 0 Then
        _GDIPlus_ImageDispose($g_hBitmapFontImage)
    EndIf
    For $i = 0 To UBound($g_aBitmapFontTintImages) - 1
        If $g_aBitmapFontTintImages[$i] <> 0 Then
            _GDIPlus_ImageDispose($g_aBitmapFontTintImages[$i])
        EndIf
    Next
    $g_hBitmapFontImage = 0
    ReDim $g_aBitmapFontChars[0]
    Local $mEmptyGlyphIndex[]
    $g_mBitmapFontGlyphIndex = $mEmptyGlyphIndex
    ReDim $g_aBitmapFontGlyphs[0][7]
    ReDim $g_aBitmapFontTintColors[0]
    ReDim $g_aBitmapFontTintImages[0]
    $g_iBitmapFontLineHeight = 0
    $g_iBitmapFontBaselineBottomPadding = 0
    $g_iBitmapFontLetterSpacing = 1
EndFunc

Func Render_DecodeJsonString($sValue)
    $sValue = StringReplace($sValue, '\"', '"')
    $sValue = StringReplace($sValue, "\\", Chr(92))
    Return $sValue
EndFunc

Func Render_FindBitmapFontGlyphIndex($sChar)
    If Not MapExists($g_mBitmapFontGlyphIndex, $sChar) Then
        Return -1
    EndIf
    Return $g_mBitmapFontGlyphIndex[$sChar]
EndFunc

Func Render_CreateTintedBitmapFontImage($iColor)
    If $g_hBitmapFontImage = 0 Then
        Return 0
    EndIf

    Local $iWidth = _GDIPlus_ImageGetWidth($g_hBitmapFontImage)
    Local $iHeight = _GDIPlus_ImageGetHeight($g_hBitmapFontImage)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    ; ARGB explicite (issue #979) : buffer de LockBits, pas cible de contexte.
    Local $hTintedBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32ARGB)
    If $hTintedBitmap = 0 Then
        Return 0
    EndIf

    ; Flags de lock explicites : la police bitmap est chargee en PARGB, le
    ; lock ARGB passe donc par une conversion — sans ILMREAD le buffer
    ; source reste vide.
    Local $tSourceData = _GDIPlus_BitmapLockBits($g_hBitmapFontImage, 0, 0, $iWidth, $iHeight, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapDispose($hTintedBitmap)
        Return 0
    EndIf

    Local $tTintedData = _GDIPlus_BitmapLockBits($hTintedBitmap, 0, 0, $iWidth, $iHeight, BitOR($GDIP_ILMREAD, $GDIP_ILMWRITE), $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($g_hBitmapFontImage, $tSourceData)
        _GDIPlus_BitmapDispose($hTintedBitmap)
        Return 0
    EndIf

    Local $iSourceStride = Abs(DllStructGetData($tSourceData, "Stride"))
    Local $iTintedStride = Abs(DllStructGetData($tTintedData, "Stride"))
    Local $tSourceBuffer = DllStructCreate("byte[" & ($iSourceStride * $iHeight) & "]", DllStructGetData($tSourceData, "Scan0"))
    Local $tTintedBuffer = DllStructCreate("byte[" & ($iTintedStride * $iHeight) & "]", DllStructGetData($tTintedData, "Scan0"))
    Local $iColorA = BitAND(BitShift($iColor, 24), 0xFF)
    Local $iColorR = BitAND(BitShift($iColor, 16), 0xFF)
    Local $iColorG = BitAND(BitShift($iColor, 8), 0xFF)
    Local $iColorB = BitAND($iColor, 0xFF)
    Local $bTinted = False

    If Render_EnsureBitmapTintProc() Then
        Local $tParams = DllStructCreate("align 1;" & _
                "ptr Source;" & _
                "dword SourceStride;" & _
                "ptr Dest;" & _
                "dword DestStride;" & _
                "dword Width;" & _
                "dword Height;" & _
                "dword Color")
        DllStructSetData($tParams, "Source", DllStructGetData($tSourceData, "Scan0"))
        DllStructSetData($tParams, "SourceStride", $iSourceStride)
        DllStructSetData($tParams, "Dest", DllStructGetData($tTintedData, "Scan0"))
        DllStructSetData($tParams, "DestStride", $iTintedStride)
        DllStructSetData($tParams, "Width", $iWidth)
        DllStructSetData($tParams, "Height", $iHeight)
        DllStructSetData($tParams, "Color", $iColor)
        Local $aResult = DllCallAddress("uint", $g_aBitmapTintProc[0], "ptr", DllStructGetPtr($tParams))
        $bTinted = (Not @error And IsArray($aResult) And $aResult[0] <> 0)
    EndIf

    If Not $bTinted Then
        For $y = 0 To $iHeight - 1
            Local $iSourceRow = ($y * $iSourceStride) + 1
            Local $iTintedRow = ($y * $iTintedStride) + 1
            For $x = 0 To $iWidth - 1
                Local $iSourcePixel = $iSourceRow + ($x * 4)
                Local $iTintedPixel = $iTintedRow + ($x * 4)
                Local $iSourceAlpha = DllStructGetData($tSourceBuffer, 1, $iSourcePixel + 3)
                Local $iFinalAlpha = Int(($iSourceAlpha * $iColorA) / 255)

                DllStructSetData($tTintedBuffer, 1, $iColorB, $iTintedPixel)
                DllStructSetData($tTintedBuffer, 1, $iColorG, $iTintedPixel + 1)
                DllStructSetData($tTintedBuffer, 1, $iColorR, $iTintedPixel + 2)
                DllStructSetData($tTintedBuffer, 1, $iFinalAlpha, $iTintedPixel + 3)
            Next
        Next
    EndIf

    _GDIPlus_BitmapUnlockBits($hTintedBitmap, $tTintedData)
    _GDIPlus_BitmapUnlockBits($g_hBitmapFontImage, $tSourceData)
    ; Planche finie : elle n'est plus que BLITTEE, un glyphe a la fois et souvent
    ; par frame (textes flottants, compteurs, debug) -- et jamais source d'une
    ; matrice de couleur. Elle passe donc en PARGB (issue #1039).
    Return Render_MakePremultipliedBitmap($hTintedBitmap)
EndFunc

Func Render_GetBitmapFontImageForColor($iColor = $COLOR_WHITE)
    If $iColor = $COLOR_WHITE Then
        Return $g_hBitmapFontImage
    EndIf

    For $i = 0 To UBound($g_aBitmapFontTintColors) - 1
        If $g_aBitmapFontTintColors[$i] = $iColor Then
            Return $g_aBitmapFontTintImages[$i]
        EndIf
    Next

    Local $hTintedBitmap = Render_CreateTintedBitmapFontImage($iColor)
    If $hTintedBitmap = 0 Then
        Return $g_hBitmapFontImage
    EndIf

    Local $iNewIndex = UBound($g_aBitmapFontTintColors)
    ReDim $g_aBitmapFontTintColors[$iNewIndex + 1]
    ReDim $g_aBitmapFontTintImages[$iNewIndex + 1]
    $g_aBitmapFontTintColors[$iNewIndex] = $iColor
    $g_aBitmapFontTintImages[$iNewIndex] = $hTintedBitmap
    Return $hTintedBitmap
EndFunc

Func Render_DrawBitmapFontTextToGraphics($hGraphics, $sText, $iX, $iY, $iScale = 1, $iLetterSpacing = -1, $iColor = $COLOR_WHITE)
    If $hGraphics = 0 Or $g_hBitmapFontImage = 0 Or StringLen($sText) = 0 Then
        Return
    EndIf
    If $iScale < 1 Then
        $iScale = 1
    EndIf
    If $iLetterSpacing < 0 Then
        $iLetterSpacing = $g_iBitmapFontLetterSpacing
    EndIf

    Local $iPenX = $iX
    Local $iPenY = $iY
    Local $iLineAdvance = $g_iBitmapFontLineHeight * $iScale
    Local $hBitmapFontImage = Render_GetBitmapFontImageForColor($iColor)
    If $iLineAdvance < 1 Then
        $iLineAdvance = 1
    EndIf

    For $i = 1 To StringLen($sText)
        Local $sChar = StringMid($sText, $i, 1)
        If $sChar = @CR Then
            ContinueLoop
        EndIf
        If $sChar = @LF Then
            $iPenX = $iX
            $iPenY += $iLineAdvance
            ContinueLoop
        EndIf

        Local $iGlyph = Render_FindBitmapFontGlyphIndex($sChar)
        If $iGlyph < 0 Then
            $iPenX += (3 + $iLetterSpacing) * $iScale
            ContinueLoop
        EndIf

        Local $iSrcX = $g_aBitmapFontGlyphs[$iGlyph][0]
        Local $iSrcY = $g_aBitmapFontGlyphs[$iGlyph][1]
        Local $iSrcW = $g_aBitmapFontGlyphs[$iGlyph][2]
        Local $iSrcH = $g_aBitmapFontGlyphs[$iGlyph][3]
        Local $iAdvance = $g_aBitmapFontGlyphs[$iGlyph][4]
        Local $iOffsetX = $g_aBitmapFontGlyphs[$iGlyph][5]
        Local $iOffsetY = $g_aBitmapFontGlyphs[$iGlyph][6]

        If $iSrcW > 0 And $iSrcH > 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmapFontImage, _
                    $iSrcX, $iSrcY, $iSrcW, $iSrcH, _
                    $iPenX + ($iOffsetX * $iScale), $iPenY + ($iOffsetY * $iScale), _
                    $iSrcW * $iScale, $iSrcH * $iScale)
        EndIf

        $iPenX += (($iAdvance - 1) + $iLetterSpacing) * $iScale
    Next
EndFunc

Func Render_MeasureBitmapFontTextWidth($sText, $iScale = 1, $iLetterSpacing = -1)
    If $iScale < 1 Then
        $iScale = 1
    EndIf
    If $iLetterSpacing < 0 Then
        $iLetterSpacing = $g_iBitmapFontLetterSpacing
    EndIf

    Local $iWidth = 0
    Local $iLineWidth = 0

    For $i = 1 To StringLen($sText)
        Local $sChar = StringMid($sText, $i, 1)
        If $sChar = @CR Then
            ContinueLoop
        EndIf
        If $sChar = @LF Then
            If $iLineWidth > $iWidth Then
                $iWidth = $iLineWidth
            EndIf
            $iLineWidth = 0
            ContinueLoop
        EndIf

        Local $iGlyph = Render_FindBitmapFontGlyphIndex($sChar)
        If $iGlyph < 0 Then
            $iLineWidth += (3 + $iLetterSpacing) * $iScale
        Else
            $iLineWidth += (($g_aBitmapFontGlyphs[$iGlyph][4] - 1) + $iLetterSpacing) * $iScale
        EndIf
    Next

    If $iLineWidth > $iWidth Then
        $iWidth = $iLineWidth
    EndIf
    Return $iWidth
EndFunc
