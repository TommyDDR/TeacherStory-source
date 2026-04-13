#include-once

Global Enum _
    $SKILL_DEF_ID = 0, _
    $SKILL_DEF_NAME, _
    $SKILL_DEF_DESC, _
    $SKILL_DEF_COST, _
    $SKILL_DEF_CD, _
    $SKILL_DEF_QUICK, _
    $SKILL_DEF_TARGET_MODE, _
    $SKILL_DEF_EFFECT_MODE, _
    $SKILL_DEF_ICON_ASSET, _
    $SKILL_DEF_MAX

Global Enum _
    $SKILL_RUNTIME_ID = 0, _
    $SKILL_RUNTIME_COOLDOWN, _
    $SKILL_RUNTIME_MAX

Global Const $SKILL_CHARACTER_NONE = 0
Global Const $SKILL_CHARACTER_TEACHER = 1

Global Const $SKILL_TARGET_NONE = 0
Global Const $SKILL_TARGET_STUDENT = 1

Global Const $SKILL_EFFECT_NONE = 0
Global Const $SKILL_EFFECT_DAMAGE_HP = 1
Global Const $SKILL_EFFECT_CLEAR_NEGATIVE_AND_BOREDOM = 2
Global Const $SKILL_EFFECT_CLEAR_BOREDOM_AND_DAMAGE_HP = 3
Global Const $SKILL_EFFECT_DAMAGE_BOREDOM_AND_STATE = 4
Global Const $SKILL_EFFECT_DAMAGE_HP_AND_HEAL_TEACHER = 5

Global Const $SKILL_VALIDATE_OK = 0
Global Const $SKILL_VALIDATE_NOT_FOUND = 1
Global Const $SKILL_VALIDATE_COST = 2
Global Const $SKILL_VALIDATE_COOLDOWN = 3
Global Const $SKILL_VALIDATE_TARGET = 4
Global Const $SKILL_VALIDATE_EFFECT = 5

Func SkillsModel_GetTeacherLoadout()
    Local $aSkillIds[7] = [4, 8, 9, 20, 22, 40, 41]
    Return $aSkillIds
EndFunc

Func SkillsModel_GetTargetMode($iSkillId)
    Switch $iSkillId
        Case 4, 8, 9, 20, 22, 40, 41
            Return $SKILL_TARGET_STUDENT
    EndSwitch

    Return $SKILL_TARGET_NONE
EndFunc

Func SkillsModel_GetEffectMode($iSkillId)
    Switch $iSkillId
        Case 4, 9
            Return $SKILL_EFFECT_DAMAGE_HP
        Case 8, 20
            Return $SKILL_EFFECT_CLEAR_NEGATIVE_AND_BOREDOM
        Case 22
            Return $SKILL_EFFECT_CLEAR_BOREDOM_AND_DAMAGE_HP
        Case 40
            Return $SKILL_EFFECT_DAMAGE_BOREDOM_AND_STATE
        Case 41
            Return $SKILL_EFFECT_DAMAGE_HP_AND_HEAL_TEACHER
    EndSwitch

    Return $SKILL_EFFECT_NONE
EndFunc

Func SkillsModel_GetTeacherIconAsset($iSkillId)
    Local $aLoadout = SkillsModel_GetTeacherLoadout()
    For $i = 0 To UBound($aLoadout) - 1
        If $aLoadout[$i] = $iSkillId Then
            Return $ASSET_SKILL_0 + $i
        EndIf
    Next

    Return -1
EndFunc

Func SkillsModel_ShouldEndTurn($iCost)
    Return (Int($iCost) > 0)
EndFunc

Func SkillsModel_GetEffectPrimaryValue($iSkillId)
    Switch $iSkillId
        Case 4
            Return 2
        Case 8
            Return 1
        Case 9
            Return 4
        Case 20
            Return 1
        Case 22
            Return 2
        Case 40
            Return 4
        Case 41
            Return 3
    EndSwitch

    Return 0
EndFunc

Func SkillsModel_GetEffectSecondaryValue($iSkillId)
    Switch $iSkillId
        Case 20
            Return 3
        Case 40
            Return 23 ; Tres attentif
    EndSwitch

    Return 0
EndFunc
