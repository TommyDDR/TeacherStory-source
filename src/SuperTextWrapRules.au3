#include-once

; ============================================================================
; Retour a la ligne du texte « big » (issue #1325)
; ----------------------------------------------------------------------------
; Regles de mt.deepnight.SuperText._set (bytecode, methode 5317), sans GDI+ :
; SuperText.au3 mesure les morceaux, ce module les place.
;
;   - Un espace ET un tiret sont des points de coupure. Le caractere de coupure
;     est remplace par le retour a la ligne : un tiret qui coupe la ligne
;     disparait (« Alexandre-Prosper-Hubert » s'affiche « Alexandre-Prosper »
;     puis « Hubert » quand la coupure tombe sur le second tiret).
;   - « ! », « ? » et « : » precedes d'un espace : cet espace est insecable
;     (l'original le remplace par « _ » le temps de la mise en page).
;   - La ligne est coupee des qu'un caractere atteint la largeur
;     (x + largeur >= width), au dernier point de coupure de la ligne.
;   - Un mot sans espace ni tiret plus large que la zone deborde : il n'y a pas
;     de point de coupure ou le couper.
; ============================================================================

; Colonnes d'un element mis en page : [ligne, x, couleur ARGB, texte, est une
; icone, largeur affichee, largeur sans le tiret final].
Global Enum $STXT_LINE = 0, $STXT_X, $STXT_COLOR, $STXT_TEXT, $STXT_ICON, $STXT_W, $STXT_W_CUT, $STXT_COLS

; Colonnes d'un morceau a placer : texte, largeur, largeur sans le tiret final,
; est un blanc, est une icone, ligne source, couleur ARGB.
Global Enum $STW_TEXT = 0, $STW_W, $STW_W_CUT, $STW_SPACE, $STW_ICON, $STW_SRC_LINE, $STW_COLOR, $STW_COLS

; Marque de l'espace insecable pendant le decoupage (le « _ » de l'original).
Global Const $STW_NBSP_MARK = Chr(1)

; Decoupe un segment de texte en morceaux : blancs, mots termines par un tiret,
; mots. Chaque frontiere entre deux morceaux est un point de coupure possible.
Func SuperTextWrap_SplitWords($sSeg)
    Local $aEmpty[0]
    If $sSeg = "" Then Return $aEmpty
    Local $aMarks[3] = ["!", "?", ":"]
    For $i = 0 To UBound($aMarks) - 1
        $sSeg = StringReplace($sSeg, " " & $aMarks[$i], $STW_NBSP_MARK & $aMarks[$i], 0, 1)
    Next
    Local $aWords = StringRegExp($sSeg, "\s+|[^\s-]*-|[^\s-]+", 3)
    If Not IsArray($aWords) Then Return $aEmpty
    For $i = 0 To UBound($aWords) - 1
        $aWords[$i] = StringReplace($aWords[$i], $STW_NBSP_MARK, " ", 0, 1)
    Next
    Return $aWords
EndFunc

; True si le morceau est un mot termine par un tiret (point de coupure).
Func SuperTextWrap_EndsWithHyphen($sWord)
    Return StringRight($sWord, 1) == "-"
EndFunc

; Place les morceaux $aTokens ($STW_COLS colonnes) sur des lignes de $fMaxW
; (0 : jamais de retour a la ligne automatique). Remplit $aItems ($STXT_COLS
; colonnes), $fTextW (ligne la plus longue) et $iLines (nombre de lignes).
Func SuperTextWrap_Place(ByRef $aTokens, $fMaxW, ByRef $aItems, ByRef $fTextW, ByRef $iLines)
    Local $aEmpty[0][$STXT_COLS]
    $aItems = $aEmpty
    $fTextW = 0
    $iLines = 0
    Local $iLine = 0, $fCurX = 0, $iSrcLine = -1, $iCount = 0
    ; Premier element de la ligne courante.
    Local $iLineStart = 0
    For $t = 0 To UBound($aTokens) - 1
        If Int($aTokens[$t][$STW_SRC_LINE]) <> $iSrcLine Then
            If $iSrcLine >= 0 Then
                $iLine += 1
                $fCurX = 0
                $iLineStart = $iCount
            EndIf
            $iSrcLine = Int($aTokens[$t][$STW_SRC_LINE])
        EndIf
        Local $sText = String($aTokens[$t][$STW_TEXT])
        If $sText = "" Then ContinueLoop
        Local $bSpace = $aTokens[$t][$STW_SPACE]
        Local $bIcon = $aTokens[$t][$STW_ICON]
        ; Un blanc en debut de ligne : c'est lui que le retour a la ligne a remplace.
        If $bSpace And $fCurX = 0 Then ContinueLoop

        If Not $bSpace And $fMaxW > 0 And $fCurX > 0 And $fCurX + $aTokens[$t][$STW_W_CUT] >= $fMaxW Then
            ; Le mot atteint la largeur : coupure au dernier point de la ligne. Si
            ; c'est le tiret du mot precedent, le tiret disparait.
            If $iCount > $iLineStart Then SuperTextWrap__DropTrailingHyphen($aItems, $iCount - 1)
            $iLine += 1
            $fCurX = 0
            $iLineStart = $iCount
        EndIf

        ReDim $aItems[$iCount + 1][$STXT_COLS]
        $aItems[$iCount][$STXT_LINE] = $iLine
        $aItems[$iCount][$STXT_X] = $fCurX
        $aItems[$iCount][$STXT_COLOR] = $aTokens[$t][$STW_COLOR]
        $aItems[$iCount][$STXT_TEXT] = $sText
        $aItems[$iCount][$STXT_ICON] = $bIcon
        $aItems[$iCount][$STXT_W] = $aTokens[$t][$STW_W]
        $aItems[$iCount][$STXT_W_CUT] = $aTokens[$t][$STW_W_CUT]
        $iCount += 1
        $fCurX += $aTokens[$t][$STW_W]

        If Not $bSpace And Not $bIcon And $fMaxW > 0 And $fCurX >= $fMaxW And SuperTextWrap_EndsWithHyphen($sText) Then
            ; Le tiret lui-meme atteint la largeur : la ligne se coupe sur lui.
            SuperTextWrap__DropTrailingHyphen($aItems, $iCount - 1)
            $iLine += 1
            $fCurX = 0
            $iLineStart = $iCount
        EndIf
    Next

    ; textWidth : la ligne la plus longue, blancs de fin exclus.
    For $i = 0 To $iCount - 1
        If Not $aItems[$i][$STXT_ICON] And StringStripWS($aItems[$i][$STXT_TEXT], 8) = "" Then ContinueLoop
        Local $fRight = $aItems[$i][$STXT_X] + $aItems[$i][$STXT_W]
        If $fRight > $fTextW Then $fTextW = $fRight
    Next
    If $iCount > 0 Then $iLines = $iLine + 1
EndFunc

; Retire le tiret final de l'element $i (coupure de ligne sur ce tiret). Sa
; largeur devient celle du mot sans tiret ; un tiret seul devient un blanc.
Func SuperTextWrap__DropTrailingHyphen(ByRef $aItems, $i)
    If $aItems[$i][$STXT_ICON] Then Return
    Local $sText = $aItems[$i][$STXT_TEXT]
    If Not SuperTextWrap_EndsWithHyphen($sText) Then Return
    $aItems[$i][$STXT_TEXT] = StringTrimRight($sText, 1)
    $aItems[$i][$STXT_W] = $aItems[$i][$STXT_W_CUT]
EndFunc
