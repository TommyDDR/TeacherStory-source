#include-once

; Generation de launcher\LauncherTextsData.au3 (issue #1467), partagee par
; tools\dump_launcher_texts.au3 (qui l'ecrit) et tests\test_launcher_texts.au3
; (qui verifie qu'il est a jour).

Global Const $LAUNCHERTEXTSGEN_LOCALES = "fr|en|es"
Global Const $LAUNCHERTEXTSGEN_KEYS = "^(?:Launcher|BugReport)_\w+$"

; Source complete du module genere, depuis $sLangDir\<locale>\ui.txt.
Func LauncherTextsGen_Build($sLangDir)
    Local $sOut = "#include-once" & @CRLF & @CRLF & _
            "; GENERE par tools\dump_launcher_texts.au3 depuis lang\<locale>\ui.txt (cles" & @CRLF & _
            "; Launcher_* et BugReport_*) : ne pas modifier a la main (issue #1467)." & @CRLF & @CRLF & _
            "Func LauncherTextsData_Fill(ByRef $mTexts, $sLocale)" & @CRLF & _
            "    Switch $sLocale" & @CRLF
    Local $aLocales = StringSplit($LAUNCHERTEXTSGEN_LOCALES, "|", 2)
    For $l = 0 To UBound($aLocales) - 1
        $sOut &= '        Case "' & $aLocales[$l] & '"' & @CRLF
        Local $hFile = FileOpen($sLangDir & "\" & $aLocales[$l] & "\ui.txt", 128)
        Local $sData = FileRead($hFile)
        FileClose($hFile)
        Local $aLines = StringSplit(StringReplace($sData, @CRLF, @LF), @LF, 2)
        For $i = 0 To UBound($aLines) - 1
            Local $iEq = StringInStr($aLines[$i], "=")
            If $iEq <= 1 Then ContinueLoop
            Local $sKey = StringLeft($aLines[$i], $iEq - 1)
            If Not StringRegExp($sKey, $LAUNCHERTEXTSGEN_KEYS) Then ContinueLoop
            Local $sValue = StringMid($aLines[$i], $iEq + 1)
            If $sValue = "" Then ContinueLoop
            $sOut &= '            $mTexts["' & $sKey & '"] = "' & StringReplace($sValue, '"', '""') & '"' & @CRLF
        Next
    Next
    Return $sOut & "    EndSwitch" & @CRLF & "EndFunc" & @CRLF
EndFunc
