#include-once

; Serialisation de listes d'entiers pour la sauvegarde (issue #529). Fonctions
; pures (params + locals, aucun global) extraites de SavePersistence pour etre
; testables en isolation (round-trip join/parse) sans charger tout le jeu.

Func Save_JoinIntList(ByRef $aValues)
    Local $sValue = ""
    For $i = 0 To UBound($aValues) - 1
        If $i > 0 Then
            $sValue &= ","
        EndIf
        $sValue &= Int($aValues[$i])
    Next
    Return $sValue
EndFunc

Func Save_ParseIntList($sValue, ByRef $aTarget, $iExpectedCount, $iDefaultValue = 0)
    ReDim $aTarget[$iExpectedCount]
    For $i = 0 To $iExpectedCount - 1
        $aTarget[$i] = $iDefaultValue
    Next

    Local $aParts = StringSplit($sValue, ",", 2)
    For $i = 0 To UBound($aParts) - 1
        If $i >= UBound($aTarget) Then
            ExitLoop
        EndIf
        $aTarget[$i] = Number($aParts[$i])
    Next
EndFunc

Func Save_ParseFlexibleIntList($sValue, ByRef $aTarget, $iDefaultValue = 0)
    If StringStripWS(String($sValue), 8) = "" Then
        ReDim $aTarget[0]
        Return
    EndIf

    Local $aParts = StringSplit($sValue, ",", 2)
    ReDim $aTarget[UBound($aParts)]
    For $i = 0 To UBound($aTarget) - 1
        $aTarget[$i] = $iDefaultValue
    Next

    For $i = 0 To UBound($aParts) - 1
        $aTarget[$i] = Number($aParts[$i])
    Next
EndFunc
