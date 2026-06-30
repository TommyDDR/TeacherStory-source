#include-once
; Helpers d'assertion partages par le runner de tests (run_all.au3).
; Compteurs globaux + log ; voir _Test_Report pour la synthese.

Global $g_iTestPass = 0
Global $g_iTestFail = 0
Global $g_sTestLog = ""

; Ouvre une section dans le log (un groupe de tests).
Func _Test_Section($sName)
    $g_sTestLog &= "[" & $sName & "]" & @CRLF
EndFunc

; Assertion booleenne.
Func _ok($bCond, $sLabel)
    If $bCond Then
        $g_iTestPass += 1
    Else
        $g_iTestFail += 1
        $g_sTestLog &= "  FAIL " & $sLabel & @CRLF
    EndIf
EndFunc

; Assertion d'egalite (comparaison stricte de chaines apres String()).
; Logue attendu/obtenu en cas d'echec pour faciliter le diagnostic.
Func _eq($vActual, $vExpected, $sLabel)
    If String($vActual) == String($vExpected) Then
        $g_iTestPass += 1
    Else
        $g_iTestFail += 1
        $g_sTestLog &= "  FAIL " & $sLabel & " (attendu=[" & $vExpected & "] obtenu=[" & $vActual & "])" & @CRLF
    EndIf
EndFunc

; Synthese finale (entete + log detaille des echecs).
Func _Test_Report()
    Local $iTotal = $g_iTestPass + $g_iTestFail
    Local $sHead = ($g_iTestFail = 0 ? "TOUS LES TESTS PASSENT" : $g_iTestFail & " ECHEC(S)") & _
            "  (" & $g_iTestPass & "/" & $iTotal & " OK)" & @CRLF
    Return $sHead & $g_sTestLog
EndFunc
