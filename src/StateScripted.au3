#include-once

Func State_ScriptClone(ByRef $tEntity, $iEtatId, $sTiming, ByRef $tContext)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    Local $iSourceId = State_EnsureLinkedSource($iStudentId, $iEtatId)
    If $iSourceId < 0 Then
        Return
    EndIf

    If $sTiming = "passive" Or $sTiming = "turn_start" Then
        State_CopyStudentIdentity($iStudentId, $iSourceId)
    EndIf

    State_ProcessSourceSimpleStates($tEntity, $iEtatId, $iSourceId, $sTiming, $tContext)
EndFunc

Func State_ScriptCopiage(ByRef $tEntity, $iEtatId, $sTiming)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    Local $iSourceId = State_EnsureLinkedSource($iStudentId, $iEtatId)
    If $iSourceId < 0 Then
        Return
    EndIf

    If $sTiming = "passive" Or $sTiming = "turn_start" Then
        State_CopyStudentIdentity($iStudentId, $iSourceId)
    EndIf
EndFunc

Func State_ScriptAmoureux(ByRef $tEntity, $iEtatId, $sTiming, ByRef $tContext)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    Local $iSourceId = State_EnsureLinkedSource($iStudentId, $iEtatId, True)
    If $iSourceId < 0 Then
        Return
    EndIf

    Local $bAdjacent = State_AreStudentsNeighbors($iStudentId, $iSourceId)
    Switch $sTiming
        Case "turn_start"
            If Not $bAdjacent Then
                $tEntity[$STATE_ENTITY_BOREDOM] += 1
            ElseIf StringInStr($tEntity[$STATE_ENTITY_FLAGS], "|insensible|") = 0 Then
                $tEntity[$STATE_ENTITY_FLAGS] &= "|insensible|"
            EndIf

        Case "next_knowledge_gain"
            If $bAdjacent And IsArray($tContext) Then
                $tContext[$STATE_CONTEXT_EVENT_VALUE] = 0
            EndIf
    EndSwitch
EndFunc

Func State_ScriptBombe(ByRef $tEntity, $iEtatId, $sTiming, ByRef $tContext)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])

    Switch $sTiming
        Case "turn_start"
            Local $iOldTotal = $g_aStudents[$iStudentId][$STUDENT_HP] + $g_aStudents[$iStudentId][$STUDENT_BOREDOM]
            Student_ApplyLifeDelta($iStudentId, -1)
            State_RefreshStudentEntity($tEntity)

            If $iOldTotal > 0 And ($g_aStudents[$iStudentId][$STUDENT_HP] + $g_aStudents[$iStudentId][$STUDENT_BOREDOM]) <= 0 Then
                Local $sFlags = "|defeated_by_bomb|"
                If IsArray($tContext) Then
                    $sFlags = String($tContext[$STATE_CONTEXT_FLAGS]) & "|defeated_by_bomb|"
                EndIf
                Local $tBombContext = State_CreateContext(-1, 1, $sFlags)
                State_ApplySimpleState($tEntity, $iEtatId, "on_defeat", $tBombContext)
                State_RefreshStudentEntity($tEntity)
            EndIf
    EndSwitch
EndFunc

Func State_ScriptTransfertVital(ByRef $tEntity, $sTiming)
    If $sTiming <> "turn_start" Then
        Return
    EndIf

    Local $iGain = State_CountActiveNeighbors(Int($tEntity[$STATE_ENTITY_ID]))
    If $iGain > 0 Then
        Scene_AdjustProfHp($iGain)
    EndIf
EndFunc

Func State_ScriptCorner(ByRef $tEntity, $iEtatId, $sTiming)
    If $sTiming <> "turn_end" Then
        Return
    EndIf

    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    Local $iStateIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
    If $iStateIndex < 0 Then
        Return
    EndIf

    If Int($g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_REMAINING]) = 1 Then
        State_AddActiveState($iStudentId, 17)
    EndIf
EndFunc

Func State_ScriptReflection(ByRef $tEntity, $iEtatId, $sTiming)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    Switch $sTiming
        Case "turn_start"
            Student_ApplyBoredomDelta($iStudentId, -1)
            State_RefreshStudentEntity($tEntity)

        Case "turn_end"
            Local $iStateIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
            If $iStateIndex < 0 Then
                Return
            EndIf
            If Int($g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_REMAINING]) = 1 Then
                State_AddActiveState($iStudentId, 23)
            EndIf
    EndSwitch
EndFunc

Func State_ApplyScriptedState(ByRef $tEntity, $iEtatId, $sLogicKey, $sTiming, ByRef $tContext)
    Switch StringLower($sLogicKey)
        Case "clone"
            State_ScriptClone($tEntity, $iEtatId, $sTiming, $tContext)
        Case "copiage"
            State_ScriptCopiage($tEntity, $iEtatId, $sTiming)
        Case "amoureux"
            State_ScriptAmoureux($tEntity, $iEtatId, $sTiming, $tContext)
        Case "bombe"
            State_ScriptBombe($tEntity, $iEtatId, $sTiming, $tContext)
        Case "transfert_vital"
            State_ScriptTransfertVital($tEntity, $sTiming)
        Case "corner"
            State_ScriptCorner($tEntity, $iEtatId, $sTiming)
        Case "reflection"
            State_ScriptReflection($tEntity, $iEtatId, $sTiming)
    EndSwitch
EndFunc
