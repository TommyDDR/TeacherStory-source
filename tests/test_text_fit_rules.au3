#include-once
#include "..\src\TextFitRules.au3"
#include "test_l10n_usage.au3"
#include "_assert.au3"

; Textes hors classe (issue #1476) : regles d'ajustement d'une ligne a une largeur
; bornee, et garde-fou contre un texte traduit pose dans une largeur ecrite en dur.

; Mesure factice : un px par point et par caractere.
Func _Test_TextFitMeasure($hGraphics, $sText, $iSize, $vStyle)
    #forceref $hGraphics, $vStyle
    Return StringLen($sText) * $iSize
EndFunc

; Arguments de l'appel dont la parenthese ouvrante est juste avant $iStart, ou 0
; element si l'appel n'est pas ferme. Virgules des chaines et des appels imbriques
; ignorees.
Func _Test_TextFitArgs($sSource, $iStart)
    Local $aArgs[0]
    Local $sArg = "", $sQuote = "", $iDepth = 1
    For $i = $iStart To StringLen($sSource)
        Local $c = StringMid($sSource, $i, 1)
        If $sQuote <> "" Then
            If $c = $sQuote Then $sQuote = ""
        ElseIf $c = '"' Or $c = "'" Then
            $sQuote = $c
        ElseIf $c = "(" Or $c = "[" Then
            $iDepth += 1
        ElseIf $c = ")" Or $c = "]" Then
            $iDepth -= 1
        EndIf
        If $iDepth = 0 Or ($iDepth = 1 And $c = "," And $sQuote = "") Then
            ReDim $aArgs[UBound($aArgs) + 1]
            $aArgs[UBound($aArgs) - 1] = StringStripWS($sArg, 3)
            $sArg = ""
            If $iDepth = 0 Then Return $aArgs
            ContinueLoop
        EndIf
        $sArg &= $c
    Next
    Local $aEmpty[0]
    Return $aEmpty
EndFunc

; Appels de RenderOutGameUi_DrawText dont le texte vient de L10n_Get et dont la
; largeur est un nombre ou absente : zone calee sur une langue, coupee dans une
; autre. $iCalls recoit le nombre d'appels lus.
Func _Test_TextFitFixedWidths($sSource, ByRef $iCalls)
    Local Const $sCall = "RenderOutGameUi_DrawText("
    $sSource = StringRegExpReplace($sSource, "\s_\s*\n\s*", " ")
    Local $sFound = "", $iPos = 1
    $iCalls = 0
    While 1
        $iPos = StringInStr($sSource, $sCall, 1, 1, $iPos)
        If $iPos = 0 Then ExitLoop
        $iPos += StringLen($sCall)
        $iCalls += 1
        Local $aArgs = _Test_TextFitArgs(StringMid($sSource, $iPos, 1000), 1)
        If UBound($aArgs) < 2 Or StringInStr($aArgs[1], "L10n_Get(") = 0 Then ContinueLoop
        If UBound($aArgs) < 8 Or StringRegExp($aArgs[7], "^\d+$") Then $sFound &= ($sFound = "" ? "" : ", ") & $aArgs[1]
    WEnd
    Return $sFound
EndFunc

Func Test_TextFitRules()
    _Test_Section("Textes ajustes a leur largeur")

    ; --- Police --------------------------------------------------------------
    _eq(TextFitRules_GetSize(_Test_TextFitMeasure, 0, "abcde", 10, False, 50), 10, "pile la place : police inchangee")
    _eq(TextFitRules_GetSize(_Test_TextFitMeasure, 0, "abcde", 10, False, 49), 9, "un px de trop : un point de moins")
    _eq(TextFitRules_GetSize(_Test_TextFitMeasure, 0, "abcde", 10, False, 5), $TEXT_FIT_MIN_SIZE, "jamais sous le plancher")
    _eq(TextFitRules_GetSize(_Test_TextFitMeasure, 0, "abcde", 6, False, 5), 6, "police deja sous le plancher : gardee")
    _eq(TextFitRules_GetSize(_Test_TextFitMeasure, 0, "", 10, False, 0), 10, "texte vide")

    ; --- Abreviation ---------------------------------------------------------
    _eq(TextFitRules_Abridge(_Test_TextFitMeasure, 0, "abcdefgh", 10, False, 80), "abcdefgh", "pile la place : texte entier")
    _eq(TextFitRules_Abridge(_Test_TextFitMeasure, 0, "abcdefgh", 10, False, 79), "abcd...", "le plus long debut qui tient")
    _eq(TextFitRules_Abridge(_Test_TextFitMeasure, 0, "abc defgh", 10, False, 70), "abc...", "pas d'espace avant les points")
    _eq(TextFitRules_Abridge(_Test_TextFitMeasure, 0, "abcdefgh", 10, False, 10), "...", "au moins les points")
    _eq(TextFitRules_Abridge(_Test_TextFitMeasure, 0, "a", 10, False, 5), "...", "un seul caractere")

    ; --- Garde-fou -----------------------------------------------------------
    Local $iCalls = 0
    _eq(_Test_TextFitFixedWidths('RenderOutGameUi_DrawText($h, L10n_Get("A", $m), $x, f(1, 2), 9, $c, True, 90, 14)', $iCalls), _
            'L10n_Get("A", $m)', "largeur ecrite en dur reperee")
    _eq(_Test_TextFitFixedWidths('RenderOutGameUi_DrawText($h, L10n_Get("A") & ", ", $x, _' & @LF & '$y, 9, $c)', $iCalls), _
            'L10n_Get("A") & ", "', "largeur par defaut reperee, appel sur deux lignes")
    _eq(_Test_TextFitFixedWidths('RenderOutGameUi_DrawText($h, L10n_Get("A"), $x, $y, 9, $c, True, $iW, 14)', $iCalls), "", "largeur calculee acceptee")
    Local $sFixed = _Test_TextFitFixedWidths(_Test_ReadAllSources(), $iCalls)
    _ok($iCalls >= 40, "appels RenderOutGameUi_DrawText lus (" & $iCalls & ")")
    _ok($sFixed = "", "aucun texte traduit dans une largeur ecrite en dur" & ($sFixed = "" ? "" : " (" & $sFixed & ")"))

    ; --- Changement de langue ------------------------------------------------
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\Language.au3"), "RenderOutGameUi_ClearTextWidths()") > 0, "largeurs mesurees videes au changement de langue")
EndFunc
