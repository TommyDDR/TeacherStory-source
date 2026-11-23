#include-once

; Mise en page des textes « small » a icones inline (issue #1459) : decoupe en
; mots et icones, placement avec retour a la ligne, largeur naturelle. Fonctions
; pures : les largeurs sont fournies par l'appelant, seul SkillsUi.au3 mesure et
; dessine.
;
; La largeur naturelle est ici LA SOMME DES ELEMENTS, telle que le placement la
; consomme, et non la largeur de la ligne mesuree d'un bloc : GDI+ ajoute ses
; marges a chaque mesure, donc les deux different, dans un sens qui depend du
; moteur (Windows ou Wine). Une popup taillee sur la ligne mesuree d'un bloc
; voyait sa derniere icone ou son dernier mot replie sous Wine.

; Colonnes d'un element (mot suivi de ses espaces, blanc isole ou icone).
; LINE = -1 : element non dessine (blanc en tete de ligne).
Global Enum $TOKEN_TEXT_TEXT = 0, $TOKEN_TEXT_WIDTH, $TOKEN_TEXT_IS_ICON, $TOKEN_TEXT_X, $TOKEN_TEXT_LINE, $TOKEN_TEXT_COLS

Global Const $TOKEN_TEXT_PART_PATTERN = "(\{life2\}|\{life\}|\{boredom\}|\{budget\}|[^{}]+)"

; Lignes explicites du texte (tableau 1D, base 0).
Func TokenTextRules_SplitLines($sText)
    Local $sNormalized = StringReplace(StringReplace(String($sText), @CRLF, @LF), @CR, @LF)
    Return StringSplit($sNormalized, @LF, 3)
EndFunc

; Morceaux d'une ligne : icones et textes entre les icones. Tableau vide si la
; ligne l'est.
Func TokenTextRules_SplitParts($sLine)
    Local $aParts = StringRegExp($sLine, $TOKEN_TEXT_PART_PATTERN, 3)
    If Not IsArray($aParts) Then
        Local $aEmpty[0]
        Return $aEmpty
    EndIf
    Return $aParts
EndFunc

; Elements d'une ligne, largeurs a remplir par l'appelant.
Func TokenTextRules_SplitItems($sLine)
    Local $aParts = TokenTextRules_SplitParts($sLine)
    Local $aItems[0][$TOKEN_TEXT_COLS]
    For $i = 0 To UBound($aParts) - 1
        Local $aWords = 0
        If StringLeft($aParts[$i], 1) <> "{" Then $aWords = StringRegExp($aParts[$i], "\S+\h*|\h+", 3)
        If Not IsArray($aWords) Then
            Local $aSingle[1] = [$aParts[$i]]
            $aWords = $aSingle
        EndIf
        For $j = 0 To UBound($aWords) - 1
            Local $iRow = UBound($aItems)
            ReDim $aItems[$iRow + 1][$TOKEN_TEXT_COLS]
            $aItems[$iRow][$TOKEN_TEXT_TEXT] = $aWords[$j]
            $aItems[$iRow][$TOKEN_TEXT_WIDTH] = 0
            $aItems[$iRow][$TOKEN_TEXT_IS_ICON] = (StringLeft($aWords[$j], 1) = "{")
            $aItems[$iRow][$TOKEN_TEXT_X] = 0
            $aItems[$iRow][$TOKEN_TEXT_LINE] = -1
        Next
    Next
    Return $aItems
EndFunc

Func TokenTextRules_IsBlank($sText)
    Return StringStripWS($sText, 8) = ""
EndFunc

; Place les elements d'une ligne dans $iLayoutWidth et renvoie le nombre de lignes
; occupees. Un mot ne se replie jamais en tete de ligne ; un blanc n'y est pas
; dessine et ne provoque pas de retour.
Func TokenTextRules_Place(ByRef $aItems, $iLayoutWidth)
    Local $iX = 0, $iLine = 0
    For $i = 0 To UBound($aItems) - 1
        Local $iWidth = $aItems[$i][$TOKEN_TEXT_WIDTH]
        Local $bIcon = $aItems[$i][$TOKEN_TEXT_IS_ICON]
        If Not $bIcon And TokenTextRules_IsBlank($aItems[$i][$TOKEN_TEXT_TEXT]) Then
            If $iX = 0 Then
                $aItems[$i][$TOKEN_TEXT_LINE] = -1
                ContinueLoop
            EndIf
        ElseIf ($bIcon Or $iX > 0) And $iX + $iWidth > $iLayoutWidth Then
            $iX = 0
            $iLine += 1
        EndIf
        $aItems[$i][$TOKEN_TEXT_X] = $iX
        $aItems[$i][$TOKEN_TEXT_LINE] = $iLine
        $iX += $iWidth
    Next
    Return $iLine + 1
EndFunc

; Largeur qui suffit exactement a placer les elements sur une seule ligne.
Func TokenTextRules_GetNaturalWidth(Const ByRef $aItems)
    Local $iX = 0
    For $i = 0 To UBound($aItems) - 1
        If $iX = 0 And Not $aItems[$i][$TOKEN_TEXT_IS_ICON] And TokenTextRules_IsBlank($aItems[$i][$TOKEN_TEXT_TEXT]) Then ContinueLoop
        $iX += $aItems[$i][$TOKEN_TEXT_WIDTH]
    Next
    Return $iX
EndFunc
