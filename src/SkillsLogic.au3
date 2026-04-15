#include-once
#include "SkillsModel.au3"
#include "SkillsDb.au3"

Global $g_aSkillCache[0][$SKILL_DEF_MAX]
Global $g_aSkillRuntime[0][$SKILL_RUNTIME_MAX]
Global $g_aTeacherSkillLoadout[0]
Global $g_sSkillsLastError = ""

Func Skills_LoadCache()
    Local $aRows[0][6]
    $g_aTeacherSkillLoadout = SkillsModel_GetTeacherLoadout()
    ReDim $g_aSkillCache[0][$SKILL_DEF_MAX]
    ReDim $g_aSkillRuntime[0][$SKILL_RUNTIME_MAX]

    If Not SkillsDb_LoadRows($aRows) Then
        Return False
    EndIf

    ReDim $g_aSkillCache[UBound($aRows)][$SKILL_DEF_MAX]
    ReDim $g_aSkillRuntime[UBound($aRows)][$SKILL_RUNTIME_MAX]

    For $i = 0 To UBound($aRows) - 1
        $g_aSkillCache[$i][$SKILL_DEF_ID] = $aRows[$i][0]
        $g_aSkillCache[$i][$SKILL_DEF_NAME] = $aRows[$i][1]
        $g_aSkillCache[$i][$SKILL_DEF_DESC] = $aRows[$i][2]
        $g_aSkillCache[$i][$SKILL_DEF_COST] = $aRows[$i][3]
        $g_aSkillCache[$i][$SKILL_DEF_CD] = $aRows[$i][4]
        $g_aSkillCache[$i][$SKILL_DEF_QUICK] = $aRows[$i][5]
        $g_aSkillCache[$i][$SKILL_DEF_TARGET_MODE] = SkillsModel_GetTargetMode($aRows[$i][0])
        $g_aSkillCache[$i][$SKILL_DEF_EFFECT_MODE] = SkillsModel_GetEffectMode($aRows[$i][0])
        $g_aSkillCache[$i][$SKILL_DEF_ICON_ASSET] = SkillsModel_GetTeacherIconAsset($aRows[$i][0])

        $g_aSkillRuntime[$i][$SKILL_RUNTIME_ID] = $aRows[$i][0]
        $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = 0
    Next

    Return True
EndFunc

Func Skills_GetIndexById($iSkillId)
    For $i = 0 To UBound($g_aSkillCache) - 1
        If Int($g_aSkillCache[$i][$SKILL_DEF_ID]) = Int($iSkillId) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

Func Skills_GetById($iSkillId, ByRef $aSkillDef)
    Local $iIndex = Skills_GetIndexById($iSkillId)
    If $iIndex < 0 Then
        Return False
    EndIf

    ReDim $aSkillDef[$SKILL_DEF_MAX]
    For $i = 0 To $SKILL_DEF_MAX - 1
        $aSkillDef[$i] = $g_aSkillCache[$iIndex][$i]
    Next
    Return True
EndFunc

Func Skills_GetCooldownRemaining($iSkillId)
    Local $iIndex = Skills_GetIndexById($iSkillId)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillRuntime) Then
        Return 0
    EndIf
    Return Int($g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN])
EndFunc

Func Skills_SetCooldownRemaining($iSkillId, $iCooldown)
    Local $iIndex = Skills_GetIndexById($iSkillId)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillRuntime) Then
        Return
    EndIf

    $g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN] = Int($iCooldown)
    If $g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN] < 0 Then
        $g_aSkillRuntime[$iIndex][$SKILL_RUNTIME_COOLDOWN] = 0
    EndIf
EndFunc

Func Skills_GetTeacherSkillIdAtUnlockIndex($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aTeacherSkillLoadout) Then
        Return -1
    EndIf
    Return Int($g_aTeacherSkillLoadout[$iIndex])
EndFunc

Func Skills_IsTeacherSkillIdAllowed($iSkillId)
    For $i = 0 To UBound($g_aTeacherSkillLoadout) - 1
        If Int($g_aTeacherSkillLoadout[$i]) = Int($iSkillId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func Skills_ResetUnlockedDefaults()
    For $i = 0 To UBound($g_aProfSkillUnlocked) - 1
        $g_aProfSkillUnlocked[$i] = 0
    Next

    For $i = 0 To UBound($g_aProfSkillUnlocked) - 1
        If $i < UBound($g_aTeacherSkillLoadout) Then
            $g_aProfSkillUnlocked[$i] = 1
        EndIf
    Next
EndFunc

Func Skills_ListAvailableForCharacter($iCharacterType, ByRef $aSkillIds, $bUsableOnly = False)
    ReDim $aSkillIds[0]

    If $iCharacterType <> $SKILL_CHARACTER_TEACHER Then
        Return False
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aProfSkillUnlocked) - 1
        If $g_aProfSkillUnlocked[$i] = 0 Then
            ContinueLoop
        EndIf

        Local $iSkillId = Skills_GetTeacherSkillIdAtUnlockIndex($i)
        If $iSkillId < 0 Or Skills_GetIndexById($iSkillId) < 0 Then
            ContinueLoop
        EndIf
        If $bUsableOnly And Not Skills_CanUseSkillNow($iSkillId) Then
            ContinueLoop
        EndIf

        ReDim $aSkillIds[$iWrite + 1]
        $aSkillIds[$iWrite] = $iSkillId
        $iWrite += 1
    Next

    Return ($iWrite > 0)
EndFunc

Func Skills_CanUseSkillNow($iSkillId)
    Local $aSkillDef[0]
    If Not Skills_GetById($iSkillId, $aSkillDef) Then
        Return False
    EndIf

    If Skills_GetCooldownRemaining($iSkillId) > 0 Then
        Return False
    EndIf

    Return Skills_HasEnoughCost($aSkillDef[$SKILL_DEF_COST])
EndFunc

Func Skills_RollTurnHand()
    Local $aAvailableSkillIds[0]
    Skills_ListAvailableForCharacter($SKILL_CHARACTER_TEACHER, $aAvailableSkillIds)

    Local $aReadySkillIds[0]
    Local $iReadyCount = 0
    For $i = 0 To UBound($aAvailableSkillIds) - 1
        If Skills_GetCooldownRemaining($aAvailableSkillIds[$i]) > 0 Then
            ContinueLoop
        EndIf

        ReDim $aReadySkillIds[$iReadyCount + 1]
        $aReadySkillIds[$iReadyCount] = $aAvailableSkillIds[$i]
        $iReadyCount += 1
    Next

    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        $g_aProfTurnSkills[$i] = -1
    Next

    If UBound($aReadySkillIds) = 0 Then
        $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
        Return
    EndIf

    Local $iHandSize = $g_tScene[$SCENE_PROF_SKILL_COUNT]
    If $iHandSize < 1 Then
        $iHandSize = 1
    ElseIf $iHandSize > UBound($g_aProfTurnSkills) Then
        $iHandSize = UBound($g_aProfTurnSkills)
    EndIf

    Local $aPool = $aReadySkillIds
    For $i = 0 To $iHandSize - 1
        If UBound($aPool) = 0 Then
            ExitLoop
        EndIf

        Local $iPick = Random(0, UBound($aPool) - 1, 1)
        $g_aProfTurnSkills[$i] = $aPool[$iPick]

        For $j = $iPick To UBound($aPool) - 2
            $aPool[$j] = $aPool[$j + 1]
        Next
        ReDim $aPool[UBound($aPool) - 1]
    Next

    $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
    Hud_ValidateSelection()
EndFunc

Func Skills_EnsureTurnHand()
    If $g_iProfSkillHandTurnMarker <> $g_tScene[$SCENE_TURN_ELAPSED] Then
        Skills_RollTurnHand()
    EndIf
EndFunc

Func Skills_EnsureTeacherState()
    If UBound($g_aTeacherSkillLoadout) = 0 Then
        $g_aTeacherSkillLoadout = SkillsModel_GetTeacherLoadout()
    EndIf

    Local $bHasUnlockedSkill = False
    For $i = 0 To UBound($g_aProfSkillUnlocked) - 1
        If $g_aProfSkillUnlocked[$i] <> 0 Then
            $bHasUnlockedSkill = True
            ExitLoop
        EndIf
    Next
    If Not $bHasUnlockedSkill Then
        Skills_ResetUnlockedDefaults()
    EndIf

    Local $bNeedReroll = False
    For $i = 0 To UBound($g_aProfTurnSkills) - 1
        If $g_aProfTurnSkills[$i] < 0 Then
            ContinueLoop
        EndIf
        If Not Skills_IsTeacherSkillIdAllowed($g_aProfTurnSkills[$i]) Or Skills_GetIndexById($g_aProfTurnSkills[$i]) < 0 Then
            $g_aProfTurnSkills[$i] = -1
            $bNeedReroll = True
        EndIf
    Next

    If $bNeedReroll Or ($g_aProfTurnSkills[0] < 0 And $g_aProfTurnSkills[1] < 0 And $g_aProfTurnSkills[2] < 0) Then
        Skills_RollTurnHand()
    EndIf
EndFunc

Func Skills_GetHudSlotSkillId($iSlotIndex)
    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aProfTurnSkills) Then
        Return -1
    EndIf
    Return Int($g_aProfTurnSkills[$iSlotIndex])
EndFunc

Func Skills_GetHudSlotAsset($iSlotIndex)
    Local $iSkillId = Skills_GetHudSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return -1
    EndIf

    Local $aSkillDef[0]
    If Not Skills_GetById($iSkillId, $aSkillDef) Then
        Return -1
    EndIf
    Return Int($aSkillDef[$SKILL_DEF_ICON_ASSET])
EndFunc

Func Skills_HasEnoughCost($iCost)
    $iCost = Int($iCost)
    If $iCost <= 0 Then
        Return True
    EndIf

    Local $iTurnsRemaining = $g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]
    Return ($iTurnsRemaining >= $iCost)
EndFunc

Func Skills_IsStudentTargetRequired($iSkillId)
    Local $aSkillDef[0]
    If Not Skills_GetById($iSkillId, $aSkillDef) Then
        Return False
    EndIf
    Return (Int($aSkillDef[$SKILL_DEF_TARGET_MODE]) = $SKILL_TARGET_STUDENT)
EndFunc

Func Skills_IsTargetStudentValid($iSkillId, $iStudent)
    If Not Skills_IsStudentTargetRequired($iSkillId) Then
        Return ($iStudent < 0)
    EndIf

    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If Not State_IsStudentActive($iStudent) Then
        Return False
    EndIf
    If State_StudentHasFlag($iStudent, "untargetable") Then
        Return False
    EndIf

    Return True
EndFunc

Func Skills_ValidateUse($iSkillId, $iTargetStudent = -1)
    Local $aSkillDef[0]
    If Not Skills_GetById($iSkillId, $aSkillDef) Then
        $g_sSkillsLastError = "Skill introuvable."
        Return $SKILL_VALIDATE_NOT_FOUND
    EndIf

    If Not Skills_HasEnoughCost($aSkillDef[$SKILL_DEF_COST]) Then
        $g_sSkillsLastError = "Cout insuffisant."
        Return $SKILL_VALIDATE_COST
    EndIf

    If Skills_GetCooldownRemaining($iSkillId) > 0 Then
        $g_sSkillsLastError = "Skill en cooldown."
        Return $SKILL_VALIDATE_COOLDOWN
    EndIf

    If Not Skills_IsTargetStudentValid($iSkillId, $iTargetStudent) Then
        $g_sSkillsLastError = "Cible invalide."
        Return $SKILL_VALIDATE_TARGET
    EndIf

    If Int($aSkillDef[$SKILL_DEF_EFFECT_MODE]) = $SKILL_EFFECT_NONE Then
        $g_sSkillsLastError = "Effet de skill non implemente."
        Return $SKILL_VALIDATE_EFFECT
    EndIf

    $g_sSkillsLastError = ""
    Return $SKILL_VALIDATE_OK
EndFunc

Func Skills_ApplyEffect(ByRef $aSkillDef, $iTargetStudent)
    Local $iSkillId = Int($aSkillDef[$SKILL_DEF_ID])
    Local $iPrimaryValue = SkillsModel_GetEffectPrimaryValue($iSkillId)
    Local $iSecondaryValue = SkillsModel_GetEffectSecondaryValue($iSkillId)

    Switch Int($aSkillDef[$SKILL_DEF_EFFECT_MODE])
        Case $SKILL_EFFECT_DAMAGE_HP
            Student_ApplyHpDelta($iTargetStudent, -$iPrimaryValue)
            Return True

        Case $SKILL_EFFECT_CLEAR_NEGATIVE_AND_BOREDOM
            Student_ClearNegativeAndCriticalEffects($iTargetStudent)
            Student_ApplyBoredomDelta($iTargetStudent, -$iPrimaryValue)
            If $iSecondaryValue > 0 Then
                Scene_AdjustProfHp($iSecondaryValue)
            EndIf
            Return True

        Case $SKILL_EFFECT_CLEAR_BOREDOM_AND_DAMAGE_HP
            Local $iBoredomBefore = Int($g_aStudents[$iTargetStudent][$STUDENT_BOREDOM])
            If $iBoredomBefore > 0 Then
                Student_ApplyBoredomDelta($iTargetStudent, -$iBoredomBefore)
            EndIf
            Student_ApplyHpDelta($iTargetStudent, -$iPrimaryValue)
            Return True

        Case $SKILL_EFFECT_DAMAGE_BOREDOM_AND_STATE
            Student_ApplyBoredomDelta($iTargetStudent, -$iPrimaryValue)
            If $iSecondaryValue > 0 Then
                State_AddActiveState($iTargetStudent, $iSecondaryValue)
            EndIf
            Return True

        Case $SKILL_EFFECT_DAMAGE_HP_AND_HEAL_TEACHER
            Local $iHpBefore = Int($g_aStudents[$iTargetStudent][$STUDENT_HP])
            Student_ApplyHpDelta($iTargetStudent, -$iPrimaryValue)
            Local $iHpLost = $iHpBefore - Int($g_aStudents[$iTargetStudent][$STUDENT_HP])
            If $iHpLost > 0 Then
                Scene_AdjustProfHp($iHpLost)
            EndIf
            Return True
    EndSwitch

    Return False
EndFunc

Func Skills_UseSkill($iSkillId, $iTargetStudent = -1)
    Local $iValidation = Skills_ValidateUse($iSkillId, $iTargetStudent)
    If $iValidation <> $SKILL_VALIDATE_OK Then
        Return False
    EndIf

    Local $aSkillDef[0]
    If Not Skills_GetById($iSkillId, $aSkillDef) Then
        Return False
    EndIf

    If Not Skills_ApplyEffect($aSkillDef, $iTargetStudent) Then
        $g_sSkillsLastError = "Effet de skill non applique."
        Return False
    EndIf

    If Int($aSkillDef[$SKILL_DEF_CD]) > 0 Then
        Skills_SetCooldownRemaining($iSkillId, $aSkillDef[$SKILL_DEF_CD])
    EndIf

    Hud_ClearSelection()
    If SkillsModel_ShouldEndTurn($aSkillDef[$SKILL_DEF_COST]) Then
        Scene_AdjustTurnElapsed($aSkillDef[$SKILL_DEF_COST])
    EndIf
    Return True
EndFunc

Func Skills_OnTurnAdvance($iTurnDelta)
    $iTurnDelta = Int($iTurnDelta)
    If $iTurnDelta <= 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aSkillRuntime) - 1
        If $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] <= 0 Then
            ContinueLoop
        EndIf

        $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] -= $iTurnDelta
        If $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] < 0 Then
            $g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN] = 0
        EndIf
    Next
EndFunc

Func Skills_GetHudCacheKey()
    Local $sKey = Save_JoinIntList($g_aProfTurnSkills) & "|"
    For $i = 0 To UBound($g_aSkillRuntime) - 1
        $sKey &= Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_ID]) & ":" & Int($g_aSkillRuntime[$i][$SKILL_RUNTIME_COOLDOWN]) & ","
    Next
    Return $sKey
EndFunc

Func Skills_IsHudSlotUsable($iSlotIndex)
    Local $iSkillId = Skills_GetHudSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf
    Return Skills_CanUseSkillNow($iSkillId)
EndFunc

Func Skills_IsSelectedHudSkillAwaitingStudentTarget()
    If $g_iHudSelectedType <> $HUD_SLOT_SKILL Or Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iSkillId = Skills_GetHudSlotSkillId($g_iHudSelectedIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_IsStudentTargetRequired($iSkillId)
EndFunc

Func Skills_UseSelectedHudSkillOnStudent($iStudent)
    If Not Skills_IsSelectedHudSkillAwaitingStudentTarget() Then
        Return False
    EndIf

    Local $iSkillId = Skills_GetHudSlotSkillId($g_iHudSelectedIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_UseSkill($iSkillId, $iStudent)
EndFunc

Func Skills_TryUseHudSlot($iSlotIndex)
    Local $iSkillId = Skills_GetHudSlotSkillId($iSlotIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    If Skills_IsStudentTargetRequired($iSkillId) Then
        Return False
    EndIf

    Return Skills_UseSkill($iSkillId, -1)
EndFunc
