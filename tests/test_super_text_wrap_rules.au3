#include-once
#include "..\src\SuperTextWrapRules.au3"
#include "_assert.au3"

; Retour a la ligne du texte « big » (issue #1325) : regles de
; mt.deepnight.SuperText._set. Largeurs factices : 10 px par caractere.
Func Test_SuperTextWrapRules()
    _Test_Section("SuperTextWrapRules")

    ; --- Decoupage ---------------------------------------------------------------
    _eq(_Test_StwJoin(SuperTextWrap_SplitWords("Alexandre-Prosper-Hubert a")), "Alexandre-|Prosper-|Hubert| |a", "tirets : points de coupure")
    _eq(_Test_StwJoin(SuperTextWrap_SplitWords("Lactee ! Oui ? Non : si")), "Lactee !| |Oui ?| |Non :| |si", "espace insecable devant ! ? :")
    _eq(_Test_StwJoin(SuperTextWrap_SplitWords("a - b")), "a| |-| |b", "tiret isole")
    _eq(_Test_StwJoin(SuperTextWrap_SplitWords("a  !")), "a| | !", "seul l'espace colle au signe est insecable")

    ; --- Placement ---------------------------------------------------------------
    Local $aItems, $fW = 0, $iLines = 0

    ; Mots courts : coupure sur l'espace.
    _Test_StwPlace("aa bb cc", 60, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "aa bb|cc", "coupure sur l'espace")
    _eq($fW, 50, "textWidth : ligne la plus longue")
    _eq($iLines, 2, "deux lignes")

    ; x + largeur >= width : la ligne se coupe deja a l'egalite.
    _Test_StwPlace("aa bb", 51, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "aa bb", "51 px : tient")
    _Test_StwPlace("aa bb", 50, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "aa|bb", "50 px : atteint la largeur, coupe")

    ; Mot compose : coupure sur le tiret, qui disparait.
    _Test_StwPlace("ab Alex-Hubertxx", 100, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "ab Alex|Hubertxx", "coupure au tiret du mot precedent")
    _Test_StwPlace("ab Alex-Pros-Hub", 140, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "ab Alex-Pros|Hub", "coupure au dernier tiret de la ligne")
    _eq($fW, 120, "le tiret retire ne compte plus dans la largeur")

    ; Le tiret lui-meme atteint la largeur : la ligne se coupe sur lui.
    _Test_StwPlace("abcd-ef", 50, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "abcd|ef", "tiret sur la largeur : coupe sur lui")

    ; Mot sans point de coupure plus large que la zone : deborde.
    _Test_StwPlace("ab abcdefghij cd", 50, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "ab|abcdefghij|cd", "mot trop long : seul sur sa ligne")
    _eq($fW, 100, "il deborde de la zone")

    ; Espace insecable : « Lactee ! » ne se separe pas.
    _Test_StwPlace("ab Lactee !", 90, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "ab|Lactee !", "le signe reste avec son mot")

    ; Sans largeur : jamais de coupure automatique.
    _Test_StwPlace("Alex-Pros-Hub aa bb", 0, $aItems, $fW, $iLines)
    _eq(_Test_StwLines($aItems), "Alex-Pros-Hub aa bb", "largeur 0 : une ligne")

    ; Lignes sources : retour a la ligne force, ligne vide comprise.
    Local $aTokens[4][$STW_COLS]
    _Test_StwSetToken($aTokens, 0, "aa", 0)
    _Test_StwSetToken($aTokens, 1, "", 1)
    _Test_StwSetToken($aTokens, 2, "bb", 2)
    _Test_StwSetToken($aTokens, 3, "cc", 2)
    SuperTextWrap_Place($aTokens, 0, $aItems, $fW, $iLines)
    _eq($iLines, 3, "ligne source vide conservee")
    _eq(_Test_StwLines($aItems), "aa||bbcc", "lignes sources")
EndFunc

Func _Test_StwJoin($aWords)
    Local $s = ""
    For $i = 0 To UBound($aWords) - 1
        $s &= ($i > 0 ? "|" : "") & $aWords[$i]
    Next
    Return $s
EndFunc

Func _Test_StwSetToken(ByRef $aTokens, $i, $sWord, $iSrcLine)
    $aTokens[$i][$STW_TEXT] = $sWord
    $aTokens[$i][$STW_W] = StringLen($sWord) * 10
    $aTokens[$i][$STW_W_CUT] = StringLen($sWord) * 10
    If SuperTextWrap_EndsWithHyphen($sWord) Then $aTokens[$i][$STW_W_CUT] = (StringLen($sWord) - 1) * 10
    $aTokens[$i][$STW_SPACE] = (StringStripWS($sWord, 8) = "")
    $aTokens[$i][$STW_ICON] = False
    $aTokens[$i][$STW_SRC_LINE] = $iSrcLine
    $aTokens[$i][$STW_COLOR] = 0
EndFunc

Func _Test_StwPlace($sText, $fMaxW, ByRef $aItems, ByRef $fW, ByRef $iLines)
    Local $aWords = SuperTextWrap_SplitWords($sText)
    Local $aTokens[UBound($aWords)][$STW_COLS]
    For $i = 0 To UBound($aWords) - 1
        _Test_StwSetToken($aTokens, $i, $aWords[$i], 0)
    Next
    SuperTextWrap_Place($aTokens, $fMaxW, $aItems, $fW, $iLines)
EndFunc

; Texte des lignes, separees par « | » (blancs de fin retires).
Func _Test_StwLines(ByRef $aItems)
    Local $s = "", $iLine = 0, $sLine = ""
    For $i = 0 To UBound($aItems) - 1
        While $aItems[$i][$STXT_LINE] > $iLine
            $s &= StringStripWS($sLine, 2) & "|"
            $sLine = ""
            $iLine += 1
        WEnd
        $sLine &= $aItems[$i][$STXT_TEXT]
    Next
    Return $s & StringStripWS($sLine, 2)
EndFunc
