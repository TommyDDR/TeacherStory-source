#include-once
#include "SaveDb.au3"
#include "StateScene.au3"

Global Const $PROGRESSION_XP_MAX = -1

Func Progression_GetXpRequiredForLevel($iLevel)
    Local $hQuery = 0
    Local $aRow
    Local $sSql = "SELECT xp_required FROM teacher_progression WHERE level = " & Int($iLevel)

    If $g_hSaveDb = 0 Then
        Return $PROGRESSION_XP_MAX
    EndIf

    If _SQLite_Query($g_hSaveDb, $sSql, $hQuery) <> $SQLITE_OK Then
        Return $PROGRESSION_XP_MAX
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return $PROGRESSION_XP_MAX
    EndIf

    Return Int(Number($aRow[0]))
EndFunc

Func Progression_GetRewardTypeForLevel($iLevel)
    Local $hQuery = 0
    Local $aRow
    Local $sSql = "SELECT reward_type FROM teacher_progression WHERE level = " & Int($iLevel)

    If $g_hSaveDb = 0 Then
        Return ""
    EndIf

    If _SQLite_Query($g_hSaveDb, $sSql, $hQuery) <> $SQLITE_OK Then
        Return ""
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return ""
    EndIf

    Return String($aRow[0])
EndFunc

Func Progression_GetMaxLevelForGrade($iGrade)
    Local $hQuery = 0
    Local $aRow
    Local $sSql = "SELECT level FROM teacher_progression WHERE grade_cap = " & Int($iGrade) & " ORDER BY level LIMIT 1"

    If $g_hSaveDb = 0 Then
        Return 1
    EndIf

    If _SQLite_Query($g_hSaveDb, $sSql, $hQuery) <> $SQLITE_OK Then
        Return 1
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch = $SQLITE_OK Then
        Return Int(Number($aRow[0]))
    EndIf

    Return Progression_GetHighestLevel()
EndFunc

Func Progression_GetHighestLevel()
    Local $hQuery = 0
    Local $aRow

    If $g_hSaveDb = 0 Then
        Return 1
    EndIf

    If _SQLite_Query($g_hSaveDb, "SELECT MAX(level) FROM teacher_progression", $hQuery) <> $SQLITE_OK Then
        Return 1
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return 1
    EndIf

    Local $iLevel = Int(Number($aRow[0]))
    If $iLevel < 1 Then Return 1
    Return $iLevel
EndFunc

Func Progression_IsTeacherAtGradeCap()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then $iGrade = 1

    Return (Int($g_tScene[$SCENE_PROF_LEVEL]) >= Progression_GetMaxLevelForGrade($iGrade))
EndFunc

Func Progression_CanTeacherGainExperience()
    If Progression_IsTeacherAtGradeCap() Then
        Return False
    EndIf

    Return (Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL])) > 0)
EndFunc

Func Progression_NormalizeTeacherState()
    If Int($g_tScene[$SCENE_PROF_GRADE]) < 1 Then
        $g_tScene[$SCENE_PROF_GRADE] = 1
    EndIf

    If Int($g_tScene[$SCENE_PROF_LEVEL]) < 1 Then
        $g_tScene[$SCENE_PROF_LEVEL] = 1
    EndIf

    If Int($g_tScene[$SCENE_PROF_XP]) < 0 Then
        $g_tScene[$SCENE_PROF_XP] = 0
    EndIf

    Local $iMaxLevel = Progression_GetMaxLevelForGrade(Int($g_tScene[$SCENE_PROF_GRADE]))
    If Int($g_tScene[$SCENE_PROF_LEVEL]) >= $iMaxLevel Then
        $g_tScene[$SCENE_PROF_LEVEL] = $iMaxLevel
        $g_tScene[$SCENE_PROF_XP] = 0
    EndIf
EndFunc
