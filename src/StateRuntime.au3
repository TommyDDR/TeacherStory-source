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

; Deux eleves partagent-ils la MEME TABLE ? « Amoureux » (etat 13) parle d'un
; eleve « a cote de son amoureux » : ce sont des tables collees, pas le
; voisinage des 8 tables autour (US #962). La table est la suite contiguë de
; sieges d'une meme rangee, arretee par les allees -- exactement ce que ciblent
; les skills « les eleves de la table ». Deux eleves separes par une allee, ou
; sur deux rangees, ne sont donc PAS a la meme table.
Func State_AreStudentsAtSameTable($iStudentA, $iStudentB)
    If $iStudentA < 0 Or $iStudentA >= UBound($g_aStudents) Or $iStudentB < 0 Or $iStudentB >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $iStudentA = $iStudentB Then
        Return False
    EndIf

    Local $aTableStudents[0]
    If Not Skills_GetContiguousTableStudents($iStudentA, $aTableStudents) Then
        Return False
    EndIf

    For $i = 0 To UBound($aTableStudents) - 1
        If $aTableStudents[$i] = $iStudentB Then
            Return True
        EndIf
    Next
    Return False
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
        Case "amoureux"
            If StringLower($sFlag) = "insensible" Then
                Local $iSourceId = State_EnsureLinkedSource($iStudentId, $iEtatId, True)
                Return ($iSourceId >= 0 And State_AreStudentsAtSameTable($iStudentId, $iSourceId))
            EndIf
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

Func State_ApplyPassiveScalarEffects($iStudentId, $sStat, ByRef $vValue)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return $vValue
    EndIf

    Local $tScalar[$STATE_ENTITY_MAX]
    $tScalar[$STATE_ENTITY_ID] = $iStudentId
    $tScalar[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_STUDENT
    $tScalar[$STATE_ENTITY_NAME] = ""
    $tScalar[$STATE_ENTITY_LIFE] = 0
    $tScalar[$STATE_ENTITY_BOREDOM] = 0
    $tScalar[$STATE_ENTITY_SELF_CONTROL] = 0
    $tScalar[$STATE_ENTITY_DAMAGE_TAKEN] = 0
    $tScalar[$STATE_ENTITY_DAMAGE_DEALT] = 0
    $tScalar[$STATE_ENTITY_KNOWLEDGE_GAIN] = 0
    $tScalar[$STATE_ENTITY_GRADE] = 0
    $tScalar[$STATE_ENTITY_FLAGS] = ""

    Local $iStatIndex = State_ResolveStatIndex($sStat)
    If $iStatIndex < 0 Then
        Return $vValue
    EndIf

    $tScalar[$iStatIndex] = Number($vValue)

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudentId Then
            ContinueLoop
        EndIf

        Local $iEtatId = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        If State_GetDefinitionLogicMode($iEtatId) <> $STATE_LOGIC_SIMPLE Then
            ContinueLoop
        EndIf

        Local $aEffects = State_GetEffectsForTiming($iEtatId, "passive")
        For $j = 0 To UBound($aEffects) - 1
            If $aEffects[$j][$STATE_EFFECT_TARGET] <> "self" Then
                ContinueLoop
            EndIf
            If $aEffects[$j][$STATE_EFFECT_STAT] <> StringLower($sStat) Then
                ContinueLoop
            EndIf
            If $aEffects[$j][$STATE_EFFECT_TYPE] <> "stat_flat" And _
                    $aEffects[$j][$STATE_EFFECT_TYPE] <> "stat_mult" And _
                    $aEffects[$j][$STATE_EFFECT_TYPE] <> "redirect" Then
                ContinueLoop
            EndIf

            State_ApplyStatOperator($tScalar, $iStatIndex, $aEffects[$j][$STATE_EFFECT_OPERATOR], $aEffects[$j][$STATE_EFFECT_VALUE])
        Next
    Next

    $vValue = Number($tScalar[$iStatIndex])
    Return $vValue
EndFunc

Func State_ModifyStudentIncomingDelta($iStudentId, $iDelta)
    If $iDelta >= 0 Then
        Return $iDelta
    EndIf

    Local $iDamage = Abs(Int($iDelta))
    State_ApplyPassiveScalarEffects($iStudentId, "damage_taken", $iDamage)
    Return -Int($iDamage)
EndFunc

Func State_GetStudentKnowledgeResistFactor($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return 1
    EndIf

    Local $iFactor = 1
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudentId Then
            ContinueLoop
        EndIf

        Local $iEtatId = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        If State_GetDefinitionLogicMode($iEtatId) <> $STATE_LOGIC_SIMPLE Then
            ContinueLoop
        EndIf

        Local $aEffects = State_GetEffectsForTiming($iEtatId, "passive")
        For $j = 0 To UBound($aEffects) - 1
            If $aEffects[$j][$STATE_EFFECT_TARGET] <> "self" Then
                ContinueLoop
            EndIf
            If $aEffects[$j][$STATE_EFFECT_STAT] <> "knowledge_resist" Then
                ContinueLoop
            EndIf
            If $aEffects[$j][$STATE_EFFECT_TYPE] <> "stat_mult" Then
                ContinueLoop
            EndIf
            If $aEffects[$j][$STATE_EFFECT_OPERATOR] <> "mul" Then
                ContinueLoop
            EndIf

            $iFactor *= Int(Number($aEffects[$j][$STATE_EFFECT_VALUE]))
        Next
    Next

    If $iFactor < 1 Then
        $iFactor = 1
    EndIf
    Return $iFactor
EndFunc

Func State_IsHarmfulEffect($sStat, $sOperator)
    $sStat = StringLower($sStat)
    $sOperator = StringLower($sOperator)

    Switch $sStat
        Case "life", "boredom", "self_control"
            Return ($sOperator = "sub")
    EndSwitch

    Return False
EndFunc

Func State_ModifyHarmfulEffectValue(ByRef $tSource, ByRef $tTarget, $sStat, $sOperator, $vValue)
    Local $iResolved = Int(Number($vValue))
    If Not State_IsHarmfulEffect($sStat, $sOperator) Then
        Return $iResolved
    EndIf

    If $tSource[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_STUDENT Then
        State_ApplyPassiveScalarEffects(Int($tSource[$STATE_ENTITY_ID]), "damage_dealt", $iResolved)
    EndIf

    If $tTarget[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_STUDENT And ($sStat = "life" Or $sStat = "boredom") Then
        State_ApplyPassiveScalarEffects(Int($tTarget[$STATE_ENTITY_ID]), "damage_taken", $iResolved)
    EndIf

    Return Int($iResolved)
EndFunc
