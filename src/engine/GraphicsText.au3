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

; --- Polices a taille BRUTE (issue #979) ------------------------------------
; ATTENTION : ces trois getters n'appliquent PAS Render_NormalizeFontSize. Ils
; existent pour les appelants qui creaient leur police a la taille brute a
; chaque appel (texte "big" enroule, bandeau de l'UI hors-jeu...) : passer par
; Render_GetBigFont a leur place multiplierait la taille rendue par 6 au moins.
; Les handles appartiennent au cache : NE PAS les disposer chez l'appelant.

; Police big.ttf a la taille GDI+ brute (style normal).
Func Render_GetBigFontRaw($iSize)
    $iSize = Int($iSize)
    If $g_hBigFontFamily = 0 Or $iSize < 1 Then
        Return 0
    EndIf
    If $iSize >= UBound($g_aBigFontsRaw) Then
        ReDim $g_aBigFontsRaw[$iSize + 1]
    EndIf
    If $g_aBigFontsRaw[$iSize] = 0 Then
        $g_aBigFontsRaw[$iSize] = _GDIPlus_FontCreate($g_hBigFontFamily, $iSize, 0)
        Render_RegisterDisposer("Render_DisposeRawFontCaches")
    EndIf
    Return $g_aBigFontsRaw[$iSize]
EndFunc

; Police de l'UI a la taille GDI+ brute, en normal ($iStyle = 0) ou gras (1).
Func Render_GetStyledFont($iSize, $iStyle)
    $iSize = Int($iSize)
    ; Booleen = gras ou non ; entier = style GDI+ (1 gras, 2 italique, 3 les deux).
    If IsBool($iStyle) Then
        $iStyle = ($iStyle ? 1 : 0)
    Else
        $iStyle = BitAND(Int($iStyle), 3)
    EndIf
    If $g_hFontFamily = 0 Or $iSize < 1 Then
        Return 0
    EndIf
    If $iSize >= UBound($g_aStyledFonts, 1) Then
        ReDim $g_aStyledFonts[$iSize + 1][4]
    EndIf
    If $g_aStyledFonts[$iSize][$iStyle] = 0 Then
        $g_aStyledFonts[$iSize][$iStyle] = _GDIPlus_FontCreate($g_hFontFamily, $iSize, $iStyle)
        Render_RegisterDisposer("Render_DisposeRawFontCaches")
    EndIf
    Return $g_aStyledFonts[$iSize][$iStyle]
EndFunc

; StringFormat par defaut partage par les textes "big" (ils en creaient un par
; appel). Distinct de $g_hStringFormat, qui porte les reglages du texte de jeu.
Func Render_GetSharedBigStringFormat()
    If $g_hSharedBigStringFormat = 0 Then
        $g_hSharedBigStringFormat = _GDIPlus_StringFormatCreate()
        Render_RegisterDisposer("Render_DisposeRawFontCaches")
    EndIf
    Return $g_hSharedBigStringFormat
EndFunc

; StringFormat typographique (sans marge GDI+) centre horizontalement, sans
; retour a la ligne (issue #1427). Centrer a la main avec la largeur mesuree par
; le format par defaut decalait le texte vers la gauche : ses marges ne
; correspondent pas au trace en TextRenderingHint 1, et un mot plus large que le
; rectangle de layout etait tronque. Repli : format partage si l'API echoue.
Func Render_GetCenteredTypoStringFormat()
    If $g_hCenteredTypoStringFormat <> 0 Then Return $g_hCenteredTypoStringFormat
    Local $aGeneric = DllCall($__g_hGDIPDll, "int", "GdipStringFormatGetGenericTypographic", "handle*", 0)
    If @error Or $aGeneric[0] <> 0 Then Return Render_GetSharedBigStringFormat()
    Local $aClone = DllCall($__g_hGDIPDll, "int", "GdipCloneStringFormat", "handle", $aGeneric[1], "handle*", 0)
    If @error Or $aClone[0] <> 0 Then Return Render_GetSharedBigStringFormat()
    $g_hCenteredTypoStringFormat = $aClone[2]
    _GDIPlus_StringFormatSetAlign($g_hCenteredTypoStringFormat, 1)
    ; NoWrap (0x1000).
    DllCall($__g_hGDIPDll, "int", "GdipSetStringFormatFlags", "handle", $g_hCenteredTypoStringFormat, "int", 0x1000)
    Render_RegisterDisposer("Render_DisposeRawFontCaches")
    Return $g_hCenteredTypoStringFormat
EndFunc

Func Render_DisposeRawFontCaches()
    For $i = 0 To UBound($g_aBigFontsRaw) - 1
        If $g_aBigFontsRaw[$i] <> 0 Then
            _GDIPlus_FontDispose($g_aBigFontsRaw[$i])
            $g_aBigFontsRaw[$i] = 0
        EndIf
    Next
    For $i = 0 To UBound($g_aStyledFonts, 1) - 1
        For $j = 0 To UBound($g_aStyledFonts, 2) - 1
            If $g_aStyledFonts[$i][$j] <> 0 Then
                _GDIPlus_FontDispose($g_aStyledFonts[$i][$j])
                $g_aStyledFonts[$i][$j] = 0
            EndIf
        Next
    Next
    If $g_hSharedBigStringFormat <> 0 Then
        _GDIPlus_StringFormatDispose($g_hSharedBigStringFormat)
        $g_hSharedBigStringFormat = 0
    EndIf
    If $g_hCenteredTypoStringFormat <> 0 Then
        _GDIPlus_StringFormatDispose($g_hCenteredTypoStringFormat)
        $g_hCenteredTypoStringFormat = 0
    EndIf
EndFunc

; --- Mesure de chaine : primitive unique (issue #979) -----------------------
; Renvoie True et remonte la largeur / hauteur BRUTES (flottants GDI+) via ByRef.
; Ni police ni StringFormat ne sont crees ici : les six mesureurs du jeu
; different par la famille, la normalisation de taille, le rectangle de layout
; et le StringFormat, donc chacun reste maitre des siens et applique SON propre
; arrondi (Render_MeasureDigitalTextWidth tronque, tous les autres arrondissent
; a l'entier le plus proche) — d'ou des flottants en sortie et pas des entiers.
Func Render_MeasureStringWH($hGraphics, $sText, $hFont, $hFmt, $iLayoutW, $iLayoutH, ByRef $fW, ByRef $fH)
    $fW = 0
    $fH = 0
    If $hGraphics = 0 Or $hFont = 0 Or $hFmt = 0 Then
        Return False
    EndIf
    Local $tLayout = _GDIPlus_RectFCreate(0, 0, $iLayoutW, $iLayoutH)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $hFmt)
    If @error Or Not IsArray($aInfo) Then
        Return False
    EndIf
    $fW = DllStructGetData($aInfo[0], "Width")
    $fH = DllStructGetData($aInfo[0], "Height")
    Return True
EndFunc

; Famille de repli quand une police manque (issue #1425). Tahoma plutot qu'Arial :
; elle est livree avec Wine, alors qu'Arial manque d'un prefixe sans corefonts, et
; elle est presente sur tout Windows. 0 si introuvable.
Global Const $RENDER_FALLBACK_FONT_NAME = "Tahoma"

Func Render_CreateFallbackFontFamily()
    Local $hFamily = _GDIPlus_FontFamilyCreate($RENDER_FALLBACK_FONT_NAME)
    If @error Then
        Return 0
    EndIf
    Return $hFamily
EndFunc

Func Render_CreatePrivateFontFamily($sRelativeFontPath, ByRef $hFontCollection, ByRef $sFontInternalName, $sFallbackFamilyName = "")
    If $hFontCollection <> 0 Then
        _GDIPlus_FontPrivateCollectionDispose($hFontCollection)
        $hFontCollection = 0
    EndIf

    $sFontInternalName = ""

    Local $sFontPath = Game_ProjectPath($sRelativeFontPath)
    If Not FileExists($sFontPath) Then
        Log_Warn("Police introuvable : " & $sRelativeFontPath)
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

    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, 1000, 100, $fW, $fH) Then
        Return SetError(3, 0, 0)
    EndIf

    Local $aMeasure[2]
    $aMeasure[0] = Int($fW + 0.5) + ($SMALL_TEXT_PADDING_X * 2)
    $aMeasure[1] = Int($fH + 0.5) + ($SMALL_TEXT_PADDING_Y * 2)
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
    ; Brosse partagee (issue #737) : le texte borde appelle cette fonction 5 fois
    ; de suite, soit 5 create + 5 dispose GDI+ par texte dessine.
    Local $hBrush = Render_GetSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX + $SMALL_TEXT_PADDING_X, $iY + $SMALL_TEXT_PADDING_Y, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)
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
    Local $hBitmapGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iW, $iH, $hBitmapGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    Render_ConfigurePixelArtGraphics($hBitmapGraphics)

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

; Cache des bitmaps de texte borde (issue #737). Le rendu d'un texte borde coute
; un BitmapCreateFromScan0, un contexte graphique, CINQ DrawString et autant de
; disposes — et il etait refait a CHAQUE frame par les notes flottantes des
; eleves, les variations de PV / onomatopees de James et la banniere d'arrivee
; en cours (deux textes par frame pendant toute la banniere).
; Generalise le cache deja ecrit pour le titre de ciblage (US #437).
; L'alpha ne fait PAS partie de la cle : il est applique au blit, pas cuit dans
; le bitmap. Table bornee, videe en bloc au-dela (le vocabulaire des textes
; flottants est petit mais pas fini : notes, prenoms, onomatopees).
Global $g_mOutlinedTextBitmaps[]
Global $g_mOutlinedTextWidths[]
Global $g_mOutlinedTextHeights[]
Global Const $OUTLINED_TEXT_CACHE_MAX = 64

Func Render_DisposeOutlinedTextCache()
    Local $aKeys = MapKeys($g_mOutlinedTextBitmaps)
    For $i = 0 To UBound($aKeys) - 1
        If $g_mOutlinedTextBitmaps[$aKeys[$i]] <> 0 Then
            _GDIPlus_BitmapDispose($g_mOutlinedTextBitmaps[$aKeys[$i]])
        EndIf
    Next
    Local $mEmptyBmp[], $mEmptyW[], $mEmptyH[]
    $g_mOutlinedTextBitmaps = $mEmptyBmp
    $g_mOutlinedTextWidths = $mEmptyW
    $g_mOutlinedTextHeights = $mEmptyH
EndFunc

; Renvoie le bitmap en cache pour ce texte, ou le construit. 0 si echec.
; Le bitmap appartient au cache : NE PAS le disposer.
Func Render_GetOutlinedTextBitmap($hMeasureGraphics, $sText, $iSize, $iColor, $iOutlineColor, $iOutlineOffset, ByRef $iBitmapWidth, ByRef $iBitmapHeight)
    Local $sKey = $sText & "|" & Int($iSize) & "|" & Int($iColor) & "|" & Int($iOutlineColor) & "|" & Int($iOutlineOffset)
    If MapExists($g_mOutlinedTextBitmaps, $sKey) Then
        $iBitmapWidth = $g_mOutlinedTextWidths[$sKey]
        $iBitmapHeight = $g_mOutlinedTextHeights[$sKey]
        Return $g_mOutlinedTextBitmaps[$sKey]
    EndIf

    Local $hBitmap = Render_CreateSmallOutlinedTextBitmap($hMeasureGraphics, $sText, $iSize, $iColor, $iOutlineColor, $iOutlineOffset, $iBitmapWidth, $iBitmapHeight)
    If $hBitmap = 0 Then
        Return 0
    EndIf

    If UBound($g_mOutlinedTextBitmaps) >= $OUTLINED_TEXT_CACHE_MAX Then
        Render_DisposeOutlinedTextCache()
    EndIf
    $g_mOutlinedTextBitmaps[$sKey] = $hBitmap
    $g_mOutlinedTextWidths[$sKey] = $iBitmapWidth
    $g_mOutlinedTextHeights[$sKey] = $iBitmapHeight
    Render_RegisterDisposer("Render_DisposeOutlinedTextCache")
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
    Local $hBitmap = Render_GetOutlinedTextBitmap($hGraphics, $sText, $iSize, $iColor, $iOutlineColor, $iOutlineOffset, $iBitmapWidth, $iBitmapHeight)
    If $hBitmap = 0 Then
        Return
    EndIf

    Local $iDrawX = $iX - $iOutlineOffset
    Local $iDrawY = $iY - $iOutlineOffset
    If $fAlpha >= 0.999 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight)
    Else
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight, $hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iBitmapWidth, $iBitmapHeight, $iDrawX, $iDrawY, $iBitmapWidth, $iBitmapHeight)
        EndIf
    EndIf
EndFunc

Func Render_DrawDigitalTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth = 320, $iLayoutHeight = 40)
    If $g_hStringFormat = 0 Then
        Return
    EndIf
    Local $hFont = Render_GetDigitalFont($iSize)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_GetSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutWidth, $iLayoutHeight)

    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)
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

    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, 1000, 100, $fW, $fH) Then
        Return 0
    EndIf

    ; Troncature (et non arrondi) : specifique a la police digitale, conservee telle quelle.
    Return Int($fW)
EndFunc
