#include-once
#include "SaveDb.au3"
#include "StateClassroom.au3"
#include "StateEngine.au3"

Global Enum _
    $STUDENT_ATTACK_DEF_ID = 0, _
    $STUDENT_ATTACK_DEF_NAME, _
    $STUDENT_ATTACK_DEF_LEVEL, _
    $STUDENT_ATTACK_DEF_ULTIMA, _
    $STUDENT_ATTACK_DEF_TARGET, _
    $STUDENT_ATTACK_DEF_TYPE, _
    $STUDENT_ATTACK_DEF_DAMAGES_FORMULA, _
    $STUDENT_ATTACK_DEF_DAMAGES_VALUE, _
    $STUDENT_ATTACK_DEF_BOREDOM, _
    $STUDENT_ATTACK_DEF_CONDITION_ETAT, _
    $STUDENT_ATTACK_DEF_ETAT, _
    $STUDENT_ATTACK_DEF_LOGIC_KEY, _
    $STUDENT_ATTACK_DEF_MAX

Global $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]
Global $g_aCharacterAttacks[0][2]

Global Const $STUDENT_ATTACK_CHARGE_PER_TURN = 5

Func Data_LoadStudentAttacks()
    ReDim $g_aStudentAttacks[0][$STUDENT_ATTACK_DEF_MAX]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, name, level, ultima, target, type, damages_formula, damages_value, boredom, condition_etat, etat, logic_key FROM student_attacks WHERE target <> '' ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aStudentAttacks[$iCount + 1][$STUDENT_ATTACK_DEF_MAX]
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_ID] = Int(Number($aRow[0]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_NAME] = String($aRow[1])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_LEVEL] = Int(Number($aRow[2]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_ULTIMA] = Int(Number($aRow[3]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_TARGET] = String($aRow[4])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_TYPE] = String($aRow[5])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_DAMAGES_FORMULA] = String($aRow[6])
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_DAMAGES_VALUE] = Int(Number($aRow[7]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_BOREDOM] = Int(Number($aRow[8]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_CONDITION_ETAT] = Int(Number($aRow[9]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_ETAT] = Int(Number($aRow[10]))
        $g_aStudentAttacks[$iCount][$STUDENT_ATTACK_DEF_LOGIC_KEY] = StudentAttacks_NormalizeNullableText($aRow[11], "")
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Data_LoadCharacterAttacks()
    ReDim $g_aCharacterAttacks[0][2]
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT character_id, attack_id FROM character_attacks ORDER BY character_id, attack_id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aCharacterAttacks[$iCount + 1][2]
        $g_aCharacterAttacks[$iCount][0] = Int(Number($aRow[0]))
        $g_aCharacterAttacks[$iCount][1] = Int(Number($aRow[1]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
EndFunc

Func StudentAttacks_NormalizeNullableText($vValue, $sDefault = "")
    If IsKeyword($vValue) Then Return $sDefault
    If VarGetType($vValue) = "Null" Then Return $sDefault
    Local $sValue = String($vValue)
    If StringLower($sValue) = "null" Then Return $sDefault
    Return $sValue
EndFunc

Func StudentAttacks_GetIndexById($iAttackId)
    For $i = 0 To UBound($g_aStudentAttacks) - 1
        If Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_ID]) = Int($iAttackId) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func StudentAttacks_GetNameById($iAttackId)
    Local $iIdx = StudentAttacks_GetIndexById($iAttackId)
    If $iIdx < 0 Then Return ""
    Return String($g_aStudentAttacks[$iIdx][$STUDENT_ATTACK_DEF_NAME])
EndFunc

; Pool éligible pour un élève donné :
; - attaques dont le caractère du student est dans character_attacks
; - OU attaques dont le condition_etat correspond à un état actif du student
; - filtré par ultima atteint (charge >= ultima, ou ultima = 0)
Func StudentAttacks_GetEligibleAttackIndexes($iStudent, ByRef $aOut)
    ReDim $aOut[0]
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If UBound($g_aStudentAttacks) = 0 Then Return

    Local $iCharacterId = Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID])
    Local $iCharge = Int($g_aStudents[$iStudent][$STUDENT_ATTACK_CHARGE])

    For $i = 0 To UBound($g_aStudentAttacks) - 1
        Local $iAttackId = Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_ID])
        Local $iUltima = Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_ULTIMA])
        If $iUltima > 0 And $iCharge < $iUltima Then ContinueLoop

        ; « Passe un truc » (US #745) : une seule fois par cours, quel qu'ait ete
        ; son resultat. Une fois jouee, elle sort du pool. Elle en sort aussi
        ; tant qu'aucun eleve restant ne borde un couloir : personne ne peut
        ; recevoir l'objet.
        If StringLower(String($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_LOGIC_KEY])) = "attack_pass_object" Then
            If ClassroomObject_IsAttackUsedThisCourse() Then ContinueLoop
            If Not ClassroomObject_HasEligibleTarget($iStudent) Then ContinueLoop
        EndIf

        Local $bMatchCharacter = StudentAttacks_CharacterHasAttack($iCharacterId, $iAttackId)
        Local $bMatchCondition = False
        Local $iCondEtat = Int($g_aStudentAttacks[$i][$STUDENT_ATTACK_DEF_CONDITION_ETAT])
        If $iCondEtat >= 0 Then
            $bMatchCondition = StudentAttacks_StudentHasEtat($iStudent, $iCondEtat)
        EndIf

        If Not ($bMatchCharacter Or $bMatchCondition) Then ContinueLoop

        Local $iN = UBound($aOut)
        ReDim $aOut[$iN + 1]
        $aOut[$iN] = $i
    Next
EndFunc

Func StudentAttacks_CharacterHasAttack($iCharacterId, $iAttackId)
    For $i = 0 To UBound($g_aCharacterAttacks) - 1
        If Int($g_aCharacterAttacks[$i][0]) = Int($iCharacterId) And Int($g_aCharacterAttacks[$i][1]) = Int($iAttackId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func StudentAttacks_StudentHasEtat($iStudent, $iEtatId)
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID]) <> Int($iStudent) Then ContinueLoop
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) = Int($iEtatId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func StudentAttacks_AccumulateChargeForAll()
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then ContinueLoop
        $g_aStudents[$i][$STUDENT_ATTACK_CHARGE] = Int($g_aStudents[$i][$STUDENT_ATTACK_CHARGE]) + $STUDENT_ATTACK_CHARGE_PER_TURN
    Next
EndFunc
