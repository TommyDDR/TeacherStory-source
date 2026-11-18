#include-once
#include "SaveDb.au3"
#include "SkillsModel.au3"

Func SkillsDb_LoadDefinitions(ByRef $aRows)
    ReDim $aRows[0][$SKILL_DEF_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT id, name, desc, cost, cd, quick, target_type, effect_mode, logic_key, asset_path, target_rule, area_rule, hand_group FROM skills ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][$SKILL_DEF_MAX]
        $aRows[$iCount][$SKILL_DEF_ID] = Int(Number($aRow[0]))
        $aRows[$iCount][$SKILL_DEF_NAME] = String($aRow[1])
        $aRows[$iCount][$SKILL_DEF_DESC] = String($aRow[2])
        $aRows[$iCount][$SKILL_DEF_COST] = Int(Number($aRow[3]))
        $aRows[$iCount][$SKILL_DEF_CD] = Int(Number($aRow[4]))
        $aRows[$iCount][$SKILL_DEF_QUICK] = Int(Number($aRow[5]))
        $aRows[$iCount][$SKILL_DEF_TARGET_TYPE] = SkillsDb_NormalizeNullableText($aRow[6], $SKILL_TARGET_NONE)
        $aRows[$iCount][$SKILL_DEF_EFFECT_MODE] = SkillsDb_NormalizeNullableText($aRow[7], $SKILL_EFFECT_MODE_DIRECT)
        $aRows[$iCount][$SKILL_DEF_LOGIC_KEY] = SkillsDb_NormalizeNullableText($aRow[8], "")
        $aRows[$iCount][$SKILL_DEF_ASSET_PATH] = SkillsDb_NormalizeNullableText($aRow[9], "")
        $aRows[$iCount][$SKILL_DEF_ASSET_ID] = SkillsModel_GetAssetIdFromPath($aRows[$iCount][$SKILL_DEF_ASSET_PATH])
        $aRows[$iCount][$SKILL_DEF_TARGET_RULE] = SkillsDb_NormalizeNullableText($aRow[10], $SKILL_RULE_ACTIVE)
        $aRows[$iCount][$SKILL_DEF_AREA_RULE] = SkillsDb_NormalizeNullableText($aRow[11], $SKILL_RULE_ACTIVE)
        $aRows[$iCount][$SKILL_DEF_HAND_GROUP] = SkillsDb_NormalizeNullableText($aRow[12], "")
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc

Func SkillsDb_LoadAvailability(ByRef $aRows)
    ReDim $aRows[0][$SKILL_AVAIL_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT skill_id, context, availability_mode, slot_group, trigger_key, condition_key, priority, enabled FROM skill_availability ORDER BY context, slot_group, priority, skill_id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][$SKILL_AVAIL_MAX]
        $aRows[$iCount][$SKILL_AVAIL_SKILL_ID] = Int(Number($aRow[0]))
        $aRows[$iCount][$SKILL_AVAIL_CONTEXT] = SkillsDb_NormalizeNullableText($aRow[1], "")
        $aRows[$iCount][$SKILL_AVAIL_MODE] = SkillsDb_NormalizeNullableText($aRow[2], "")
        $aRows[$iCount][$SKILL_AVAIL_SLOT_GROUP] = SkillsDb_NormalizeNullableText($aRow[3], "")
        $aRows[$iCount][$SKILL_AVAIL_TRIGGER_KEY] = SkillsDb_NormalizeNullableText($aRow[4], "")
        $aRows[$iCount][$SKILL_AVAIL_CONDITION_KEY] = SkillsDb_NormalizeNullableText($aRow[5], "")
        $aRows[$iCount][$SKILL_AVAIL_PRIORITY] = Int(Number($aRow[6]))
        $aRows[$iCount][$SKILL_AVAIL_ENABLED] = Int(Number($aRow[7]) <> 0)
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc

Func SkillsDb_LoadUnlocks(ByRef $aRows)
    ReDim $aRows[0][$SKILL_UNLOCK_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT skill_id, unlock_type, unlock_value, enabled FROM skill_unlocks ORDER BY skill_id, unlock_type, unlock_value", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][$SKILL_UNLOCK_MAX]
        $aRows[$iCount][$SKILL_UNLOCK_SKILL_ID] = Int(Number($aRow[0]))
        $aRows[$iCount][$SKILL_UNLOCK_TYPE] = SkillsDb_NormalizeNullableText($aRow[1], "")
        $aRows[$iCount][$SKILL_UNLOCK_VALUE] = Int(Number($aRow[2]))
        $aRows[$iCount][$SKILL_UNLOCK_ENABLED] = Int(Number($aRow[3]) <> 0)
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc

Func SkillsDb_LoadEffects(ByRef $aRows)
    ReDim $aRows[0][$SKILL_EFFECT_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT skill_id, timing, target, effect_type, stat, operator, value, duration, condition_key, extra FROM skill_effects ORDER BY skill_id, id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][$SKILL_EFFECT_MAX]
        $aRows[$iCount][$SKILL_EFFECT_SKILL_ID] = Int(Number($aRow[0]))
        $aRows[$iCount][$SKILL_EFFECT_TIMING] = SkillsDb_NormalizeNullableText($aRow[1], "")
        $aRows[$iCount][$SKILL_EFFECT_TARGET] = SkillsDb_NormalizeNullableText($aRow[2], "")
        $aRows[$iCount][$SKILL_EFFECT_TYPE] = SkillsDb_NormalizeNullableText($aRow[3], "")
        $aRows[$iCount][$SKILL_EFFECT_STAT] = SkillsDb_NormalizeNullableText($aRow[4], "")
        $aRows[$iCount][$SKILL_EFFECT_OPERATOR] = SkillsDb_NormalizeNullableText($aRow[5], "")
        $aRows[$iCount][$SKILL_EFFECT_VALUE] = Int(Number($aRow[6]))
        $aRows[$iCount][$SKILL_EFFECT_DURATION] = Int(Number($aRow[7]))
        $aRows[$iCount][$SKILL_EFFECT_CONDITION_KEY] = SkillsDb_NormalizeNullableText($aRow[8], "")
        $aRows[$iCount][$SKILL_EFFECT_EXTRA] = SkillsDb_NormalizeNullableText($aRow[9], "")
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc

Func SkillsDb_NormalizeNullableText($vValue, $sDefault = "")
    If IsString($vValue) Then
        Return String($vValue)
    EndIf
    If IsNumber($vValue) Then
        Return String($vValue)
    EndIf
    Return $sDefault
EndFunc
