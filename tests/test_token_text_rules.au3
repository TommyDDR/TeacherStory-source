#include-once
#include "..\src\TokenTextRules.au3"
#include "_assert.au3"

; Textes a icones inline (issue #1459) : une ligne placee dans sa largeur naturelle
; n'est jamais repliee, quel que soit le moteur qui mesure les mots.
; Largeurs factices : 5 px par caractere, marge ajoutee a CHAQUE mesure, espace
; final compte ou non -- la facon dont Windows et Wine peuvent diverger.
Func Test_TokenTextRules()
    _Test_Section("TokenTextRules")

    ; --- Decoupage ---------------------------------------------------------------
    _eq(_Test_TtrJoin(TokenTextRules_SplitItems("Soigner le prof (+4)")), "Soigner |le |prof |(+4)", "mots avec leur espace")
    _eq(_Test_TtrJoin(TokenTextRules_SplitItems("perd 2 {life}")), "perd |2 |{life}", "icone isolee")
    _eq(_Test_TtrJoin(TokenTextRules_SplitItems("pour 3{budget} {boredom}")), "pour |3|{budget}| |{boredom}", "blanc entre icones")
    _eq(UBound(TokenTextRules_SplitItems("")), 0, "ligne vide : aucun element")
    _eq(UBound(TokenTextRules_SplitLines("")), 1, "texte vide : une ligne")
    _eq(UBound(TokenTextRules_SplitLines("a" & @CRLF & "b" & @CR & "c" & @LF)), 4, "fins de ligne CRLF, CR et LF")

    ; --- Placement ---------------------------------------------------------------
    Local $aItems = _Test_TtrItems("aa bb cc", 0, True)
    _eq(TokenTextRules_GetNaturalWidth($aItems), 40, "largeur naturelle : somme des mots")
    _eq(TokenTextRules_Place($aItems, 40), 1, "largeur naturelle : une ligne")
    _eq(TokenTextRules_Place($aItems, 39), 2, "1 px de moins : deux lignes")
    _eq($aItems[2][$TOKEN_TEXT_LINE] & "/" & $aItems[2][$TOKEN_TEXT_X], "1/0", "dernier mot en tete de la 2e ligne")

    $aItems = _Test_TtrItems("aaaaaaaa", 0, True)
    _eq(TokenTextRules_Place($aItems, 10), 1, "mot trop large en tete : pas de ligne vide")

    $aItems = _Test_TtrItems(" aa", 0, True)
    _eq($aItems[0][$TOKEN_TEXT_LINE], -1, "element non place par defaut")
    TokenTextRules_Place($aItems, 100)
    _eq($aItems[0][$TOKEN_TEXT_LINE] & "/" & $aItems[1][$TOKEN_TEXT_X], "-1/0", "blanc en tete de ligne ignore")
    _eq(TokenTextRules_GetNaturalWidth($aItems), 10, "et hors de la largeur naturelle")

    $aItems = _Test_TtrItems("aa {life}", 0, True)
    _eq(TokenTextRules_Place($aItems, 28), 2, "icone qui deborde : repliee")
    _eq(TokenTextRules_Place($aItems, 29), 1, "icone dans la largeur naturelle")

    ; --- Libelles de la main levee, dans les trois langues -------------------------
    Local $aLangs[3] = ["fr", "en", "es"]
    Local $aMargins[3] = [0, 3, 7]
    For $l = 0 To 2
        Local $hUi = FileOpen(@ScriptDir & "\..\lang\" & $aLangs[$l] & "\ui.txt", 256)
        Local $sUi = FileRead($hUi)
        FileClose($hUi)
        Local $aLabels = StringRegExp($sUi, "(?m)^(?:QR_\w+|Yes|No|BuyMore|BuyTip)=([^\r\n]+)", 3)
        _ok(UBound($aLabels) >= 7, $aLangs[$l] & " : libelles trouves")
        For $i = 0 To UBound($aLabels) - 1
            For $m = 0 To 2
                For $iTrailing = 0 To 1
                    $aItems = _Test_TtrItems($aLabels[$i], $aMargins[$m], $iTrailing = 1)
                    _eq(TokenTextRules_Place($aItems, TokenTextRules_GetNaturalWidth($aItems)), 1, _
                            $aLangs[$l] & " : " & $aLabels[$i] & " sur une ligne (marge " & $aMargins[$m] & ")")
                Next
            Next
        Next
    Next
EndFunc

Func _Test_TtrItems($sLine, $iMargin, $bTrailingSpaces)
    Local $aItems = TokenTextRules_SplitItems($sLine)
    For $i = 0 To UBound($aItems) - 1
        If $aItems[$i][$TOKEN_TEXT_IS_ICON] Then
            $aItems[$i][$TOKEN_TEXT_WIDTH] = 14
        Else
            Local $sText = $aItems[$i][$TOKEN_TEXT_TEXT]
            If Not $bTrailingSpaces Then $sText = StringStripWS($sText, 2)
            $aItems[$i][$TOKEN_TEXT_WIDTH] = (StringLen($sText) * 5) + $iMargin
        EndIf
    Next
    Return $aItems
EndFunc

Func _Test_TtrJoin($aItems)
    Local $sOut = ""
    For $i = 0 To UBound($aItems) - 1
        $sOut &= ($i > 0 ? "|" : "") & $aItems[$i][$TOKEN_TEXT_TEXT]
    Next
    Return $sOut
EndFunc
