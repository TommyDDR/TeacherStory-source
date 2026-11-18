#include-once

Func State_FindActiveStateIndex($iStudentId, $iEtatId)
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] = $iStudentId And $g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID] = $iEtatId Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func State_GetActiveStateSourceId($iStudentId, $iEtatId)
    Local $iIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
    If $iIndex < 0 Then
        Return -1
    EndIf
    Return Int($g_aStudentActiveStates[$iIndex][$STATE_ACTIVE_SOURCE_ID])
EndFunc

Func State_SetActiveStateSourceId($iStudentId, $iEtatId, $iSourceId)
    Local $iIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
    If $iIndex < 0 Then
        Return False
    EndIf
    $g_aStudentActiveStates[$iIndex][$STATE_ACTIVE_SOURCE_ID] = $iSourceId
    Return True
EndFunc

; Anciennete d'un etat porte, en tours joues depuis sa pose (issue #1196). -1 si
; l'eleve ne le porte pas.
Func State_GetActiveStateAge($iStudentId, $iEtatId)
    Local $iIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
    If $iIndex < 0 Then
        Return -1
    EndIf
    Return Int($g_aStudentActiveStates[$iIndex][$STATE_ACTIVE_AGE])
EndFunc

Func State_SetActiveStateAge($iStudentId, $iEtatId, $iAge)
    Local $iIndex = State_FindActiveStateIndex($iStudentId, $iEtatId)
    If $iIndex < 0 Then
        Return False
    EndIf
    If $iAge < 0 Then $iAge = 0
    $g_aStudentActiveStates[$iIndex][$STATE_ACTIVE_AGE] = Int($iAge)
    Return True
EndFunc

; Un eleve est "en retard" tant que son compteur de tours de retard > 0 : il
; n'est pas encore entre en cours (aucune place, non dessine, non ciblable).
Func Student_IsLate($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf
    Return (Int($g_aStudents[$iStudentId][$STUDENT_LATE_TURNS]) > 0)
EndFunc

; Un eleve "exclu" (skill Exclusion) a quitte le cours : son cartable reste a sa
; place mais il est indisponible jusqu'au prochain cours (non ciblable, ne joue
; pas). Distinct d'un eleve battu (HP a 0).
Func Student_IsExcluded($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf
    Return (Int($g_aStudents[$iStudentId][$STUDENT_EXCLUDED]) <> 0)
EndFunc

Func State_IsStudentActive($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf
    ; Retard, exclusion, ou absence « toilettes » (US #735) : l'eleve n'est ni
    ; ciblable ni attaquant tant qu'il n'est pas (re)venu en cours.
    ;
    ; Colonnes lues en direct plutot que par Student_IsLate / Student_IsExcluded /
    ; Student_IsAtToilet (issue #1033) : ce test tombe par eleve et par frame dans
    ; le rendu de la classe, et les trois helpers ne font que refaire la garde
    ; d'indice deja passee ci-dessus. Ils restent la pour leurs autres appelants.
    If Int($g_aStudents[$iStudentId][$STUDENT_LATE_TURNS]) > 0 Then Return False
    If Int($g_aStudents[$iStudentId][$STUDENT_EXCLUDED]) <> 0 Then Return False
    If Int($g_aStudents[$iStudentId][$STUDENT_TOILET_TURNS]) > 0 Then Return False
    Return (Int($g_aStudents[$iStudentId][$STUDENT_HP]) > 0)
EndFunc

Func State_FindLinkedStudentCandidate($iStudentId, $bPreferSameTable = False)
    If $bPreferSameTable Then
        Local $aTableStudents[0]
        If Skills_GetContiguousTableStudents($iStudentId, $aTableStudents) Then
            For $i = 0 To UBound($aTableStudents) - 1
                If $aTableStudents[$i] <> $iStudentId And State_IsStudentActive($aTableStudents[$i]) Then
                    Return $aTableStudents[$i]
                EndIf
            Next
        EndIf
    EndIf

    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iStudentId Then
            ContinueLoop
        EndIf
        If State_IsStudentActive($i) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

Func State_EnsureLinkedSource($iStudentId, $iEtatId, $bPreferSameTable = False)
    Local $iSourceId = State_GetActiveStateSourceId($iStudentId, $iEtatId)
    If $iSourceId >= 0 And $iSourceId <> $iStudentId And $iSourceId < UBound($g_aStudents) And State_IsStudentActive($iSourceId) Then
        Return $iSourceId
    EndIf

    $iSourceId = State_FindLinkedStudentCandidate($iStudentId, $bPreferSameTable)
    If $iSourceId >= 0 Then
        State_SetActiveStateSourceId($iStudentId, $iEtatId, $iSourceId)
    EndIf
    Return $iSourceId
EndFunc

Func State_CopyStudentIdentity($iTargetStudentId, $iSourceStudentId)
    If $iTargetStudentId < 0 Or $iTargetStudentId >= UBound($g_aStudents) Or $iSourceStudentId < 0 Or $iSourceStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    $g_aStudents[$iTargetStudentId][$STUDENT_CHARACTER_ID] = $g_aStudents[$iSourceStudentId][$STUDENT_CHARACTER_ID]
    Student_InvalidateStatusVisuals($iTargetStudentId)
EndFunc

Func State_RefreshStudentEntity(ByRef $tEntity)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    $tEntity[$STATE_ENTITY_LIFE] = $g_aStudents[$iStudentId][$STUDENT_HP]
    $tEntity[$STATE_ENTITY_BOREDOM] = $g_aStudents[$iStudentId][$STUDENT_BOREDOM]
    $tEntity[$STATE_ENTITY_GRADE] = $g_aStudents[$iStudentId][$STUDENT_GRADE]
EndFunc

Func State_ProcessSourceSimpleStates(ByRef $tEntity, $iEtatId, $iSourceStudentId, $sTiming, ByRef $tContext)
    If $iSourceStudentId < 0 Or $iSourceStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iSourceStudentId Then
            ContinueLoop
        EndIf

        Local $iSourceEtatId = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        If $iSourceEtatId = $iEtatId Then
            ContinueLoop
        EndIf
        If State_GetDefinitionLogicMode($iSourceEtatId) <> $STATE_LOGIC_SIMPLE Then
            ContinueLoop
        EndIf

        State_ApplySimpleState($tEntity, $iSourceEtatId, $sTiming, $tContext)
    Next
EndFunc

Func State_EnsureRuntimeFlagsSized()
    If UBound($g_aStudentRuntimeFlags) = UBound($g_aStudents) Then
        Return
    EndIf

    ReDim $g_aStudentRuntimeFlags[UBound($g_aStudents)]
EndFunc

Func State_AddStudentRuntimeFlag($iStudentId, $sFlag)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf

    State_EnsureRuntimeFlagsSized()
    If StringInStr(String($g_aStudentRuntimeFlags[$iStudentId]), "|" & $sFlag & "|") > 0 Then
        Return False
    EndIf

    $g_aStudentRuntimeFlags[$iStudentId] &= "|" & $sFlag & "|"
    Student_InvalidateStatusVisuals($iStudentId)
    Return True
EndFunc

Func State_StudentHasRuntimeFlag($iStudentId, $sFlag)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf

    State_EnsureRuntimeFlagsSized()
    Return (StringInStr(String($g_aStudentRuntimeFlags[$iStudentId]), "|" & $sFlag & "|") > 0)
EndFunc

Func State_StateGrantsFlag($iEtatId, $sFlag)
    Local $sFlagLower = StringLower($sFlag)
    For $i = 0 To UBound($g_aStateEffects) - 1
        If $g_aStateEffects[$i][$STATE_EFFECT_ETAT_ID] <> $iEtatId Then
            ContinueLoop
        EndIf
        If $g_aStateEffects[$i][$STATE_EFFECT_TIMING] <> "passive" Then
            ContinueLoop
        EndIf
        If $g_aStateEffects[$i][$STATE_EFFECT_TYPE] <> "flag" Then
            ContinueLoop
        EndIf
        If $g_aStateEffects[$i][$STATE_EFFECT_TARGET] <> "self" Then
            ContinueLoop
        EndIf
        If StringLower($g_aStateEffects[$i][$STATE_EFFECT_STAT]) = $sFlagLower Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func State_ScriptedStateHasFlag($iStudentId, $iEtatId, $sLogicKey, $sFlag)
    Switch StringLower($sLogicKey)
        Case "corner"
            Switch StringLower($sFlag)
                Case "cannot_act", "untargetable"
                    Return True
            EndSwitch
        Case "reflection"
            ; Un etat scripted ne lit pas ses lignes etat_effets (voir
            ; State_StudentHasFlag) : le flag "cannot_act" de la Reflexion
            ; (US #752) doit donc etre repris ici, comme pour "corner".
            If StringLower($sFlag) = "cannot_act" Then
                Return True
            EndIf
    EndSwitch

    Return False
EndFunc

Func State_StudentHasFlag($iStudentId, $sFlag)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf
    If State_StudentHasRuntimeFlag($iStudentId, $sFlag) Then
        Return True
    EndIf

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudentId Then
            ContinueLoop
        EndIf

        Local $iEtatId = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        Local $sLogicMode = State_GetDefinitionLogicMode($iEtatId)
        If $sLogicMode = $STATE_LOGIC_SCRIPTED Then
            If State_ScriptedStateHasFlag($iStudentId, $iEtatId, State_GetDefinitionLogicKey($iEtatId), $sFlag) Then
                Return True
            EndIf
            ContinueLoop
        EndIf

        If State_StateGrantsFlag($iEtatId, $sFlag) Then
            Return True
        EndIf
    Next

    Return False
EndFunc

; Vrai si l'eleve porte au moins un etat critique (type < 0). Meme test que
; State_RemoveCriticalStates (StateEngine.au3) : « l'eleve est-il ciblable par
; Electrochoc » et « qu'est-ce que le skill retire » ne peuvent pas diverger.
Func State_HasCriticalState($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudentId Then
            ContinueLoop
        EndIf
        If State_GetDefinitionType($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) < 0 Then
            Return True
        EndIf
    Next

    Return False
EndFunc


; Les etats de l'eleve, DANS L'ORDRE OU IL LES A RECUS : c'est l'ordre de
; $g_aStudentActiveStates (un etat pose s'ajoute a la fin, un etat retire ne
; derange pas les autres). Le coup recu les lit dans cet ordre (issue #1213).
Func State_GetStudentEtatsInOrder($iStudentId)
    Local $aEtats[0]
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudentId Then ContinueLoop
        ReDim $aEtats[UBound($aEtats) + 1]
        $aEtats[UBound($aEtats) - 1] = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
    Next
    Return $aEtats
EndFunc

; L'eleve Amoureux a-t-il son amoureux tout pres ? « Tout pres » = les 8 cases
; autour, rang et colonne ordinaux (original : Solver, methode 4757, distance 1 ;
; State_GetNeighborStudentIndices). Le meme test decide de sa resistance a un
; coup et de son ennui au tour (issue #1213). Lecture seule : ne lie personne.
Func State_IsLoverNear($iStudentId)
    If Not State_StudentHasEtat($iStudentId, $HIT_ETAT_IN_LOVE) Then Return False
    Local $iLover = State_GetActiveStateSourceId($iStudentId, $HIT_ETAT_IN_LOVE)
    If $iLover < 0 Or $iLover = $iStudentId Or $iLover >= UBound($g_aStudents) Then Return False
    Local $aNeighbors = State_GetNeighborStudentIndices($iStudentId)
    For $i = 0 To UBound($aNeighbors) - 1
        If $aNeighbors[$i] = $iLover Then Return True
    Next
    Return False
EndFunc
