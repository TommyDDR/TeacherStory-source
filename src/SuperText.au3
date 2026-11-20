#include-once
#include <GDIPlus.au3>

; ============================================================================
; Texte « big » 16 de l'original (issue #1309)
; ----------------------------------------------------------------------------
; mt.deepnight.SuperText (setFont(col, "big", 16) puis setSize(w, h)) et les
; champs createField(str, FBig) : la police embarquee 1894_big.ttf a 16 px.
; Partage par la bulle du tutoriel (Tutorial.au3) et les bulles de dialogue
; (SpeechBubble.au3).
;
; Mise en page : les mots sont poses bout a bout, a leur largeur exacte (format
; typographique, sans la marge que GDI+ ajoute autour d'une chaine), et passent
; a la ligne au-dela de la largeur de setSize. textWidth est la ligne la plus
; longue, textHeight le nombre de lignes fois la hauteur d'une ligne.
; ============================================================================

; Police « big » 16 px : 12 points a 96 ppp (Render_GetBigFontRaw prend des points).
Global Const $SUPER_TEXT_FONT_SIZE_PT = 12

; Colonnes d'un element mis en page : [ligne, x, couleur ARGB, texte, est une icone].
Global Enum $STXT_LINE = 0, $STXT_X, $STXT_COLOR, $STXT_TEXT, $STXT_ICON, $STXT_COLS

Global $g_hSuperTextStringFormat = 0

; StringFormat typographique (sans marge GDI+), espaces de fin mesurees : les
; mots se posent bout a bout a leur largeur exacte.
Func SuperText_GetStringFormat()
    If $g_hSuperTextStringFormat <> 0 Then Return $g_hSuperTextStringFormat
    Local $aGeneric = DllCall($__g_hGDIPDll, "int", "GdipStringFormatGetGenericTypographic", "handle*", 0)
    If @error Or $aGeneric[0] <> 0 Then Return Render_GetSharedBigStringFormat()
    Local $aClone = DllCall($__g_hGDIPDll, "int", "GdipCloneStringFormat", "handle", $aGeneric[1], "handle*", 0)
    If @error Or $aClone[0] <> 0 Then Return Render_GetSharedBigStringFormat()
    $g_hSuperTextStringFormat = $aClone[2]
    ; MeasureTrailingSpaces (0x800) | NoWrap (0x1000).
    DllCall($__g_hGDIPDll, "int", "GdipSetStringFormatFlags", "handle", $g_hSuperTextStringFormat, "int", 0x1800)
    Render_RegisterDisposer("SuperText_DisposeStringFormat")
    Return $g_hSuperTextStringFormat
EndFunc

Func SuperText_DisposeStringFormat()
    If $g_hSuperTextStringFormat <> 0 Then _GDIPlus_StringFormatDispose($g_hSuperTextStringFormat)
    $g_hSuperTextStringFormat = 0
EndFunc

Func SuperText_GetFont()
    Return Render_GetBigFontRaw($SUPER_TEXT_FONT_SIZE_PT)
EndFunc

Func SuperText_MeasureWidth($hGfx, $hFont, $hFmt, $sText)
    Local $fW = 0, $fH = 0
    Render_MeasureStringWH($hGfx, $sText, $hFont, $hFmt, 4000, 4000, $fW, $fH)
    Return $fW
EndFunc

; Met en page le markup ($sMarkup, couleurs [0xRRGGBB] et icones {life}...) :
; mots colores et icones sur des lignes de $iMaxW px au plus (0 : jamais de
; retour a la ligne automatique, comme un createField). $iDefaultColor : ARGB du
; texte hors balise. $hFont : autre police que la big 16 (titre en 32, texte
; small de la carte de survol d'un eleve, issue #1315).
Func SuperText_Layout($hGfx, $sMarkup, $iDefaultColor, $iMaxW, ByRef $aItems, ByRef $iTextW, ByRef $iTextH, ByRef $iLineH, $hFont = 0)
    Local $aEmpty[0][$STXT_COLS]
    $aItems = $aEmpty
    $iTextW = 0
    $iTextH = 0
    $iLineH = 16
    If $hFont = 0 Then $hFont = SuperText_GetFont()
    Local $hFmt = SuperText_GetStringFormat()
    If $hFont = 0 Then Return
    Local $fW = 0, $fH = 0
    Render_MeasureStringWH($hGfx, "Ag", $hFont, $hFmt, 4000, 4000, $fW, $fH)
    $iLineH = Int($fH + 0.5)
    If $iLineH < 1 Then $iLineH = 16

    Local $aSegs = Render_SplitSegmentsOnInlineTokens(Render_ParseColorMarkup($sMarkup, $iDefaultColor))
    Local $iLine = 0, $fCurX = 0, $iSrcLine = -1, $iCount = 0, $fMaxX = 0
    For $s = 0 To UBound($aSegs) - 1
        If Int($aSegs[$s][0]) <> $iSrcLine Then
            If $iSrcLine >= 0 Then
                $iLine += 1
                $fCurX = 0
            EndIf
            $iSrcLine = Int($aSegs[$s][0])
        EndIf
        Local $sSeg = String($aSegs[$s][2])
        If $sSeg = "" Then ContinueLoop

        Local $aWords
        Local $iTokW = Render_GetInlineTokenIconWidth($sSeg)
        If $iTokW > 0 Then
            Local $aOne[1] = [$sSeg]
            $aWords = $aOne
        Else
            $aWords = StringRegExp($sSeg, "\S+|\s+", 3)
            If Not IsArray($aWords) Then ContinueLoop
        EndIf

        For $w = 0 To UBound($aWords) - 1
            Local $sWord = $aWords[$w]
            Local $bToken = ($iTokW > 0)
            Local $bSpace = (Not $bToken And StringStripWS($sWord, 8) = "")
            Local $fWordW = ($bToken ? $iTokW : SuperText_MeasureWidth($hGfx, $hFont, $hFmt, $sWord))
            If $iMaxW > 0 And Not $bSpace And $fCurX > 0 And $fCurX + $fWordW > $iMaxW Then
                $iLine += 1
                $fCurX = 0
            EndIf
            If $bSpace And $fCurX = 0 Then ContinueLoop
            ReDim $aItems[$iCount + 1][$STXT_COLS]
            $aItems[$iCount][$STXT_LINE] = $iLine
            $aItems[$iCount][$STXT_X] = $fCurX
            $aItems[$iCount][$STXT_COLOR] = $aSegs[$s][1]
            $aItems[$iCount][$STXT_TEXT] = $sWord
            $aItems[$iCount][$STXT_ICON] = $bToken
            $iCount += 1
            $fCurX += $fWordW
            If Not $bSpace And $fCurX > $fMaxX Then $fMaxX = $fCurX
        Next
    Next
    $iTextW = Int($fMaxX + 0.999)
    $iTextH = ($iCount > 0) ? ($iLine + 1) * $iLineH : 0
EndFunc

; Dessine les elements mis en page depuis ($iOriginX, $iOriginY). $iColor <> 0 :
; tout le texte dans cette couleur (une ombre), icones omises. $hFont : celle
; passee a SuperText_Layout.
Func SuperText_DrawItems($hG, ByRef $aItems, $iOriginX, $iOriginY, $iLineH, $iColor = 0, $hFont = 0)
    If $hFont = 0 Then $hFont = SuperText_GetFont()
    Local $hFmt = SuperText_GetStringFormat()
    If $hFont = 0 Then Return
    For $i = 0 To UBound($aItems) - 1
        Local $fX = $iOriginX + $aItems[$i][$STXT_X]
        Local $fY = $iOriginY + $aItems[$i][$STXT_LINE] * $iLineH
        If $aItems[$i][$STXT_ICON] Then
            If $iColor <> 0 Then ContinueLoop
            Local $sTok = $aItems[$i][$STXT_TEXT]
            Render_DrawInlineTokenIcon($hG, $sTok, Int($fX), Int($fY + ($iLineH - Render_GetInlineTokenIconHeight($sTok)) / 2))
            ContinueLoop
        EndIf
        If StringStripWS($aItems[$i][$STXT_TEXT], 8) = "" Then ContinueLoop
        Local $iItemColor = ($iColor <> 0) ? $iColor : $aItems[$i][$STXT_COLOR]
        Local $tLayout = _GDIPlus_RectFCreate($fX, $fY, 4000, $iLineH + 8)
        _GDIPlus_GraphicsDrawStringEx($hG, $aItems[$i][$STXT_TEXT], $hFont, $tLayout, $hFmt, Render_GetSolidBrush($iItemColor))
    Next
EndFunc
