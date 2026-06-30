#include-once
#include "..\src\SaveSerialize.au3"
#include "_assert.au3"

; Tests des helpers de serialisation de listes d'entiers (issue #529) : pures,
; donc testees en isolation (round-trip join/parse, padding, troncature, vide).
Func Test_SaveSerialize()
    _Test_Section("Save serialization")

    ; Save_JoinIntList
    Local $a3[3] = [10, 20, 30]
    _eq(Save_JoinIntList($a3), "10,20,30", "JoinIntList [10,20,30]")
    Local $a0[0]
    _eq(Save_JoinIntList($a0), "", "JoinIntList vide -> ''")
    Local $a1[1] = [7]
    _eq(Save_JoinIntList($a1), "7", "JoinIntList [7]")

    ; Round-trip join -> parse
    Local $aSrc[4] = [3, 1, 4, 1]
    Local $aBack[0]
    Save_ParseIntList(Save_JoinIntList($aSrc), $aBack, 4, -1)
    _ok(UBound($aBack) = 4 And $aBack[0] = 3 And $aBack[2] = 4 And $aBack[3] = 1, "round-trip join/parse (4 valeurs)")

    ; Save_ParseIntList : padding au defaut si moins de valeurs que prevu
    Local $aPad[0]
    Save_ParseIntList("5,6", $aPad, 4, -1)
    _ok(UBound($aPad) = 4 And $aPad[0] = 5 And $aPad[1] = 6 And $aPad[2] = -1 And $aPad[3] = -1, "ParseIntList pad au defaut (-1)")

    ; Save_ParseIntList : troncature a la taille prevue
    Local $aTrunc[0]
    Save_ParseIntList("1,2,3,4,5", $aTrunc, 3, 0)
    _ok(UBound($aTrunc) = 3 And $aTrunc[0] = 1 And $aTrunc[2] = 3, "ParseIntList tronque a la taille prevue")

    ; Save_ParseFlexibleIntList : taille variable + cas vides
    Local $aFlex[0]
    Save_ParseFlexibleIntList("8,9,10,11", $aFlex, -1)
    _ok(UBound($aFlex) = 4 And $aFlex[0] = 8 And $aFlex[3] = 11, "ParseFlexibleIntList 4 valeurs")
    Local $aEmpty[0]
    Save_ParseFlexibleIntList("", $aEmpty, -1)
    _ok(UBound($aEmpty) = 0, "ParseFlexibleIntList '' -> vide")
    Local $aWs[0]
    Save_ParseFlexibleIntList("   ", $aWs, -1)
    _ok(UBound($aWs) = 0, "ParseFlexibleIntList espaces -> vide")
EndFunc
