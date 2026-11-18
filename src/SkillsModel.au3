#include-once

Global Enum _
    $SKILL_DEF_ID = 0, _
    $SKILL_DEF_NAME, _
    $SKILL_DEF_DESC, _
    $SKILL_DEF_COST, _
    $SKILL_DEF_CD, _
    $SKILL_DEF_QUICK, _
    $SKILL_DEF_TARGET_TYPE, _
    $SKILL_DEF_EFFECT_MODE, _
    $SKILL_DEF_LOGIC_KEY, _
    $SKILL_DEF_ASSET_PATH, _
    $SKILL_DEF_ASSET_ID, _
    $SKILL_DEF_TARGET_RULE, _
    $SKILL_DEF_AREA_RULE, _
    $SKILL_DEF_HAND_GROUP, _
    $SKILL_DEF_MAX

Global Enum _
    $SKILL_RUNTIME_ID = 0, _
    $SKILL_RUNTIME_COOLDOWN, _
    $SKILL_RUNTIME_MAX

Global Enum _
        $SKILL_CHARACTER_NONE = 0, _
        $SKILL_CHARACTER_TEACHER

Global Enum _
    $SKILL_AVAIL_SKILL_ID = 0, _
    $SKILL_AVAIL_CONTEXT, _
    $SKILL_AVAIL_MODE, _
    $SKILL_AVAIL_SLOT_GROUP, _
    $SKILL_AVAIL_TRIGGER_KEY, _
    $SKILL_AVAIL_CONDITION_KEY, _
    $SKILL_AVAIL_PRIORITY, _
    $SKILL_AVAIL_ENABLED, _
    $SKILL_AVAIL_MAX

Global Enum _
    $SKILL_UNLOCK_SKILL_ID = 0, _
    $SKILL_UNLOCK_TYPE, _
    $SKILL_UNLOCK_VALUE, _
    $SKILL_UNLOCK_ENABLED, _
    $SKILL_UNLOCK_MAX

Global Enum _
    $SKILL_EFFECT_SKILL_ID = 0, _
    $SKILL_EFFECT_TIMING, _
    $SKILL_EFFECT_TARGET, _
    $SKILL_EFFECT_TYPE, _
    $SKILL_EFFECT_STAT, _
    $SKILL_EFFECT_OPERATOR, _
    $SKILL_EFFECT_VALUE, _
    $SKILL_EFFECT_DURATION, _
    $SKILL_EFFECT_CONDITION_KEY, _
    $SKILL_EFFECT_EXTRA, _
    $SKILL_EFFECT_MAX

Global Const $SKILL_CONTEXT_IN_CLASS = "in_class"
Global Const $SKILL_CONTEXT_EVENT = "event"
Global Const $SKILL_CONTEXT_TEACHER_LOUNGE = "teacher_lounge"
Global Const $SKILL_CONTEXT_HOME = "home"

Global Const $SKILL_MODE_RANDOM_HAND = "random_hand"
Global Const $SKILL_MODE_FIXED_EVERY_TURN = "fixed_every_turn"
Global Const $SKILL_MODE_EVENT_TRIGGERED = "event_triggered"
Global Const $SKILL_MODE_FAVORITE_GRANTED = "favorite_granted"

Global Const $SKILL_SLOT_GROUP_COURSE_SKILLS = "course_skills"
Global Const $SKILL_SLOT_GROUP_COURSE_ACTIONS = "course_actions"
Global Const $SKILL_SLOT_GROUP_EVENT_ACTIONS = "event_actions"
Global Const $SKILL_SLOT_GROUP_FAVORITE_ACTIONS = "favorite_actions"
Global Const $SKILL_SLOT_GROUP_OFFCLASS_SKILLS = "offclass_skills"

Global Const $SKILL_TARGET_NONE = "none"
Global Const $SKILL_TARGET_SELF = "self"
Global Const $SKILL_TARGET_STUDENT = "student"
Global Const $SKILL_TARGET_STUDENT_PAIR = "student_pair"
Global Const $SKILL_TARGET_TABLE = "table"
Global Const $SKILL_TARGET_COLUMN = "column"
Global Const $SKILL_TARGET_ROW = "row"
Global Const $SKILL_TARGET_ALL_STUDENTS = "all_students"
; Une place, occupee ou non (« Déménageur », issue #1212).
Global Const $SKILL_TARGET_SEAT = "seat"

; Qui un skill de James peut viser, et qui son effet de zone touche (issue #1212,
; Solver methode 4783). Colonnes `target_rule` (l'eleve clique) et `area_rule`
; (les autres eleves de la table, de la colonne, du rang ou de la classe) de la
; table `skills` :
;   active     actif : present, pas au coin, sans Endormi, Tetanise, KO,
;              Invisible ni Travail personnel (St, methode 4833) ;
;   targetable ciblable : present, pas au coin, pas Invisible (St, methode 4868) ;
;   present    present dans la classe, quel que soit son etat.
Global Const $SKILL_RULE_ACTIVE = "active"
Global Const $SKILL_RULE_TARGETABLE = "targetable"
Global Const $SKILL_RULE_PRESENT = "present"

; Colonne `hand_group` de la table `skills` (issue #1218) : famille d'une action
; de la main aleatoire pour le poids du tirage (HandDrawRules.au3).
Global Const $SKILL_HAND_GROUP_BASE = "base"
Global Const $SKILL_HAND_GROUP_LEARNED = "learned"

Global Const $SKILL_EFFECT_MODE_DIRECT = "direct"
Global Const $SKILL_EFFECT_MODE_SCRIPTED = "scripted"

Global Const $SKILL_UNLOCK_DEFAULT = "default"
Global Const $SKILL_UNLOCK_LEVEL = "level"
Global Const $SKILL_UNLOCK_CHOICE = "choice"

Global Enum _
        $SKILL_VALIDATE_OK = 0, _
        $SKILL_VALIDATE_NOT_FOUND, _
        $SKILL_VALIDATE_CONTEXT, _
        $SKILL_VALIDATE_LOCKED, _
        $SKILL_VALIDATE_COST, _
        $SKILL_VALIDATE_COOLDOWN, _
        $SKILL_VALIDATE_TARGET, _
        $SKILL_VALIDATE_TRIGGER, _
        $SKILL_VALIDATE_EFFECT

Func SkillsModel_ShouldEndTurn($iCost)
    Return (Int($iCost) > 0)
EndFunc

Func SkillsModel_TargetRequiresStudent($sTargetType)
    Return (StringLower(String($sTargetType)) = $SKILL_TARGET_STUDENT)
EndFunc

Func SkillsModel_TargetRequiresTwoStudents($sTargetType)
    Return (StringLower(String($sTargetType)) = $SKILL_TARGET_STUDENT_PAIR)
EndFunc

Func SkillsModel_GetAssetIdFromPath($sAssetPath)
    $sAssetPath = StringStripWS(String($sAssetPath), 3)
    If $sAssetPath = "" Then
        Return -1
    EndIf

    Switch $sAssetPath
        Case "images/skills/active/add.png", "images/skills/active/unlock.png"
            Return $ASSET_SKILL_ADD
        Case "images/skills/active/lock.png"
            Return $ASSET_SKILL_LOCK
        Case "images/skills/off_class/repos.png"
            Return $ASSET_SKILL_OFFCLASS_REPOS
        Case "images/skills/off_class/correct.png"
            Return $ASSET_SKILL_OFFCLASS_CORRECT
        Case "images/skills/off_class/redigerCours2.png"
            Return $ASSET_SKILL_OFFCLASS_REDIGER_COURS_2
        Case "images/skills/off_class/maladie.png"
            Return $ASSET_SKILL_OFFCLASS_MALADIE
        Case "images/skills/special_actions/swap.png", "images/special_actions/swap.png"
            Return $ASSET_HUD_ACTION_SWAP
        Case "images/skills/special_actions/ChoosePet.png", "images/special_actions/ChoosePet.png"
            Return $ASSET_HUD_ACTION_CHOOSE_PET
    EndSwitch

    If StringLeft($sAssetPath, 21) = "images/skills/active/" And StringRight($sAssetPath, 4) = ".png" Then
        Local $sIndex = StringTrimRight(StringTrimLeft($sAssetPath, 21), 4)
        If StringIsInt($sIndex) Then
            Local $iIndex = Int($sIndex)
            If $iIndex >= 0 And $iIndex <= 31 Then
                Return $ASSET_SKILL_0 + $iIndex
            EndIf
        EndIf
    EndIf

    If StringLeft($sAssetPath, 23) = "images/skills/chouchou/" And StringRight($sAssetPath, 4) = ".png" Then
        Local $sFavoriteIndex = StringTrimRight(StringTrimLeft($sAssetPath, 23), 4)
        If StringIsInt($sFavoriteIndex) Then
            Local $iFavoriteIndex = Int($sFavoriteIndex)
            If $iFavoriteIndex >= 0 And $iFavoriteIndex <= 21 Then
                Return $ASSET_SKILL_CHOUCHOU_0 + $iFavoriteIndex
            EndIf
        EndIf
    EndIf

    Return -1
EndFunc
