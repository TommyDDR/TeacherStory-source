#include-once

Global Const $MISSION_STATUS_ACTIVE = "active"
Global Const $MISSION_STATUS_COMPLETED = "completed"
Global Const $MISSION_STATUS_FAILED = "failed"
Global Const $MISSION_STATUS_ABANDONED = "abandoned"

Global Const $COURSE_TYPE_HISTORY_GEO = 0
Global Const $COURSE_TYPE_MATHS = 1
Global Const $COURSE_TYPE_SCIENCES = 2

Global Enum _
    $MISSION_ID = 0, _
    $MISSION_CLASS_LEVEL, _
    $MISSION_CLASS_LETTER, _
    $MISSION_COURSE_TYPE, _
    $MISSION_OBJECTIVE_MIN_GRADE, _
    $MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT, _
    $MISSION_XP_REWARD, _
    $MISSION_MAX_ROUNDS, _
    $MISSION_DIFFICULTY, _
    $MISSION_STATUS, _
    $MISSION_CURRENT_ROUND, _
    $MISSION_STUDENT_COUNT, _
    $MISSION_MAX

Global Enum _
    $MISSION_STUDENT_FIRST_NAME = 0, _
    $MISSION_STUDENT_CHARACTER_ID, _
    $MISSION_STUDENT_BASE_GRADE, _
    $MISSION_STUDENT_MAX

Global $g_tMission[$MISSION_MAX]
Global $g_aMissionStudents[0][$MISSION_STUDENT_MAX]
Global $g_aMissionOffers[0][$MISSION_MAX]
Global $g_aMissionOfferStudents[0][0][$MISSION_STUDENT_MAX]

Mission_Reset()
Mission_ResetOffers()

Func Mission_Reset()
    $g_tMission[$MISSION_ID] = -1
    $g_tMission[$MISSION_CLASS_LEVEL] = "Quatrième"
    $g_tMission[$MISSION_CLASS_LETTER] = "A"
    $g_tMission[$MISSION_COURSE_TYPE] = $COURSE_TYPE_MATHS
    $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 10
    $g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = -1
    $g_tMission[$MISSION_XP_REWARD] = 70
    $g_tMission[$MISSION_MAX_ROUNDS] = 4
    $g_tMission[$MISSION_DIFFICULTY] = 1
    $g_tMission[$MISSION_STATUS] = ""
    $g_tMission[$MISSION_CURRENT_ROUND] = 0
    $g_tMission[$MISSION_STUDENT_COUNT] = 0
    ReDim $g_aMissionStudents[0][$MISSION_STUDENT_MAX]
EndFunc

Func Mission_HasActive()
    Return (String($g_tMission[$MISSION_STATUS]) = $MISSION_STATUS_ACTIVE)
EndFunc

Func Mission_ResetOffers()
    ReDim $g_aMissionOffers[0][$MISSION_MAX]
    ReDim $g_aMissionOfferStudents[0][0][$MISSION_STUDENT_MAX]
EndFunc

Func Mission_HasOffers()
    Return (UBound($g_aMissionOffers) > 0)
EndFunc

Func Mission_CreateDefaultFromClass()
    Mission_Reset()
    $g_tMission[$MISSION_CLASS_LEVEL] = Mission_GetClassLevelNameByTeacherGrade(Int($g_tScene[$SCENE_PROF_GRADE]))
    $g_tMission[$MISSION_CLASS_LETTER] = Chr(Asc("A") + Random(0, 25, 1))
    $g_tMission[$MISSION_COURSE_TYPE] = Random($COURSE_TYPE_HISTORY_GEO, $COURSE_TYPE_SCIENCES, 1)
    $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 10
    $g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = -1
    $g_tMission[$MISSION_XP_REWARD] = 70
    $g_tMission[$MISSION_MAX_ROUNDS] = 4
    $g_tMission[$MISSION_DIFFICULTY] = Scene_GetClassDifficulty()
    $g_tMission[$MISSION_STATUS] = $MISSION_STATUS_ACTIVE
    $g_tMission[$MISSION_CURRENT_ROUND] = Int($g_tScene[$SCENE_TURN_ELAPSED])
    $g_tMission[$MISSION_STUDENT_COUNT] = UBound($g_aStudents)
    Mission_Normalize()
    Mission_SyncStudentsFromClass()
EndFunc

Func Mission_GenerateDefaultOffers($iOfferCount = 2)
    If $iOfferCount < 2 Then $iOfferCount = 2
    If $iOfferCount > 3 Then $iOfferCount = 3

    ReDim $g_aMissionOffers[$iOfferCount][$MISSION_MAX]
    ReDim $g_aMissionOfferStudents[$iOfferCount][UBound($g_aStudents)][$MISSION_STUDENT_MAX]

    For $iOffer = 0 To $iOfferCount - 1
        Mission_FillDefaultOffer($iOffer)
    Next
EndFunc

Func Mission_FillDefaultOffer($iOfferIndex)
    Local $aMinGrades[3] = [12, 14, 16]

    $g_aMissionOffers[$iOfferIndex][$MISSION_ID] = -1
    $g_aMissionOffers[$iOfferIndex][$MISSION_CLASS_LEVEL] = Mission_GetClassLevelNameByTeacherGrade(Int($g_tScene[$SCENE_PROF_GRADE]))
    $g_aMissionOffers[$iOfferIndex][$MISSION_CLASS_LETTER] = Chr(Asc("A") + Random(0, 25, 1))
    $g_aMissionOffers[$iOfferIndex][$MISSION_COURSE_TYPE] = Random($COURSE_TYPE_HISTORY_GEO, $COURSE_TYPE_SCIENCES, 1)
    If Random(0, 1, 1) = 0 Then
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = -1
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE] = 10
    Else
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = Random(2, 5, 1)
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE] = $aMinGrades[Random(0, 2, 1)]
    EndIf
    $g_aMissionOffers[$iOfferIndex][$MISSION_XP_REWARD] = 70 + (Random(0, 4, 1) * 10)
    $g_aMissionOffers[$iOfferIndex][$MISSION_MAX_ROUNDS] = 4
    $g_aMissionOffers[$iOfferIndex][$MISSION_DIFFICULTY] = Scene_GetClassDifficulty()
    $g_aMissionOffers[$iOfferIndex][$MISSION_STATUS] = ""
    $g_aMissionOffers[$iOfferIndex][$MISSION_CURRENT_ROUND] = 0
    $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT] = UBound($g_aStudents)
    Mission_NormalizeOffer($iOfferIndex)
    Mission_SyncOfferStudentsFromClass($iOfferIndex)
EndFunc

Func Mission_NormalizeOffer($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then Return
    Local $tPreviousMission[$MISSION_MAX]
    For $i = 0 To $MISSION_MAX - 1
        $tPreviousMission[$i] = $g_tMission[$i]
        $g_tMission[$i] = $g_aMissionOffers[$iOfferIndex][$i]
    Next
    Mission_Normalize()
    For $i = 0 To $MISSION_MAX - 1
        $g_aMissionOffers[$iOfferIndex][$i] = $g_tMission[$i]
        $g_tMission[$i] = $tPreviousMission[$i]
    Next
EndFunc

Func Mission_SyncOfferStudentsFromClass($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then Return
    If UBound($g_aMissionOfferStudents, 2) <> UBound($g_aStudents) Then
        ReDim $g_aMissionOfferStudents[UBound($g_aMissionOffers)][UBound($g_aStudents)][$MISSION_STUDENT_MAX]
    EndIf

    For $i = 0 To UBound($g_aStudents) - 1
        $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_FIRST_NAME] = String($g_aStudents[$i][$STUDENT_NAME])
        $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_CHARACTER_ID] = Int($g_aStudents[$i][$STUDENT_CHARACTER_ID])
        $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_BASE_GRADE] = Number($g_aStudents[$i][$STUDENT_GRADE])
    Next
    $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT] = UBound($g_aStudents)
EndFunc

Func Mission_AcceptOffer($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return False
    EndIf

    Mission_Reset()
    For $i = 0 To $MISSION_MAX - 1
        $g_tMission[$i] = $g_aMissionOffers[$iOfferIndex][$i]
    Next
    $g_tMission[$MISSION_ID] = -1
    $g_tMission[$MISSION_STATUS] = $MISSION_STATUS_ACTIVE
    Mission_UpdateCurrentRoundFromScene()
    Mission_Normalize()

    Local $iStudentCount = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    If $iStudentCount < 0 Then $iStudentCount = 0
    If $iStudentCount > UBound($g_aMissionOfferStudents, 2) Then $iStudentCount = UBound($g_aMissionOfferStudents, 2)
    ReDim $g_aMissionStudents[$iStudentCount][$MISSION_STUDENT_MAX]
    For $i = 0 To UBound($g_aMissionStudents) - 1
        $g_aMissionStudents[$i][$MISSION_STUDENT_FIRST_NAME] = $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_FIRST_NAME]
        $g_aMissionStudents[$i][$MISSION_STUDENT_CHARACTER_ID] = Int($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_CHARACTER_ID])
        $g_aMissionStudents[$i][$MISSION_STUDENT_BASE_GRADE] = Number($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_BASE_GRADE])
    Next

    Mission_ResetOffers()
    Return True
EndFunc

Func Mission_Normalize()
    Local $iCourseType = Int($g_tMission[$MISSION_COURSE_TYPE])
    If $iCourseType < $COURSE_TYPE_HISTORY_GEO Or $iCourseType > $COURSE_TYPE_SCIENCES Then
        $g_tMission[$MISSION_COURSE_TYPE] = $COURSE_TYPE_MATHS
    EndIf

    Local $iRequired = Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT])
    If $iRequired <> -1 Then
        If $iRequired < 2 Then $iRequired = 2
        If $iRequired > 5 Then $iRequired = 5
        $g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = $iRequired

        Local $iMinGrade = Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE])
        If $iMinGrade <= 12 Then
            $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 12
        ElseIf $iMinGrade <= 14 Then
            $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 14
        Else
            $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 16
        EndIf
    EndIf

    Local $iReward = Int($g_tMission[$MISSION_XP_REWARD])
    If $iReward < 0 Then $iReward = 0
    If Mod($iReward, 2) <> 0 Then $iReward += 1
    $g_tMission[$MISSION_XP_REWARD] = $iReward

    If Int($g_tMission[$MISSION_MAX_ROUNDS]) < 1 Then
        $g_tMission[$MISSION_MAX_ROUNDS] = 1
    EndIf
    $g_tMission[$MISSION_DIFFICULTY] = Mission_GetDifficulty()
EndFunc

Func Mission_UpdateCurrentRoundFromScene()
    Local $iRound = Int($g_tScene[$SCENE_TURN_ELAPSED])
    If $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM And $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
        $iRound = $g_iSchoolTurnElapsedBeforeStaffRoom
    EndIf
    If $iRound < 0 Then
        $iRound = 0
    EndIf
    $g_tMission[$MISSION_CURRENT_ROUND] = $iRound
EndFunc

Func Mission_SyncStudentsFromClass()
    ReDim $g_aMissionStudents[UBound($g_aStudents)][$MISSION_STUDENT_MAX]
    For $i = 0 To UBound($g_aStudents) - 1
        $g_aMissionStudents[$i][$MISSION_STUDENT_FIRST_NAME] = String($g_aStudents[$i][$STUDENT_NAME])
        $g_aMissionStudents[$i][$MISSION_STUDENT_CHARACTER_ID] = Int($g_aStudents[$i][$STUDENT_CHARACTER_ID])
        $g_aMissionStudents[$i][$MISSION_STUDENT_BASE_GRADE] = Number($g_aStudents[$i][$STUDENT_GRADE])
    Next
    $g_tMission[$MISSION_STUDENT_COUNT] = UBound($g_aStudents)
EndFunc

Func Mission_GetClassDisplayName()
    Return String($g_tMission[$MISSION_CLASS_LEVEL]) & " " & String($g_tMission[$MISSION_CLASS_LETTER])
EndFunc

Func Mission_GetCourseTypeName($iCourseType)
    Switch Int($iCourseType)
        Case $COURSE_TYPE_HISTORY_GEO
            Return "Histoire/Géo"
        Case $COURSE_TYPE_MATHS
            Return "Maths"
        Case $COURSE_TYPE_SCIENCES
            Return "Sciences"
    EndSwitch
    Return "Cours"
EndFunc

Func Mission_GetObjectiveText()
    Local $iMinGrade = Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE])
    Local $iRequired = Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT])
    If $iRequired = -1 Then
        Return "Toute la classe >= " & $iMinGrade
    EndIf
    Return $iRequired & " élèves >= " & $iMinGrade
EndFunc

Func Mission_GetRemainingRoundsText()
    Mission_UpdateCurrentRoundFromScene()
    Local $iRemaining = Int($g_tMission[$MISSION_MAX_ROUNDS]) - Int($g_tMission[$MISSION_CURRENT_ROUND])
    If $iRemaining < 0 Then
        $iRemaining = 0
    EndIf
    If $iRemaining <= 1 Then
        Return "(reste " & $iRemaining & " cours)"
    EndIf
    Return "(reste " & $iRemaining & " cours)"
EndFunc

Func Mission_GetCurrentXpReward()
    Mission_UpdateCurrentRoundFromScene()
    If Int($g_tMission[$MISSION_CURRENT_ROUND]) > Int($g_tMission[$MISSION_MAX_ROUNDS]) Then
        Return Int(Int($g_tMission[$MISSION_XP_REWARD]) / 2)
    EndIf
    Return Int($g_tMission[$MISSION_XP_REWARD])
EndFunc

Func Mission_GetDifficulty()
    Local $iDifficulty = Int($g_tMission[$MISSION_DIFFICULTY])
    If $iDifficulty < 1 Then Return 1
    If $iDifficulty > 4 Then Return 4
    Return $iDifficulty
EndFunc

Func Mission_GetClassLevelNameByTeacherGrade($iTeacherGrade)
    Switch Int($iTeacherGrade)
        Case 1, 2
            Return "Sixième"
        Case 3, 4
            Return "Cinquième"
        Case 5, 6
            Return "Quatrième"
        Case Else
            Return "Troisième"
    EndSwitch
EndFunc
