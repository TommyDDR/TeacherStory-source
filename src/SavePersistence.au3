#include-once
#include "SaveSchema.au3"
#include "GameStateGlobals.au3"
#include "StateEngine.au3"

Func Save_LoadGame()
    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $bHasTeacher = Save_LoadTeacherState()
    Local $bHasClassroom = Save_LoadClassroomState()
    Save_LoadStudentActiveStates()
    Save_LoadTeacherActiveStates()

    Return ($bHasTeacher And $bHasClassroom)
EndFunc

Func Save_LoadTeacherState()
    Local $hQuery = 0
    Local $aRow
    Local $sSql = "SELECT level, grade, xp, money_spent, skill_count, hp, hp_max, drink_type, prof_glow_active, swap_action_cooldown, turn_elapsed, turn_max, class_difficulty, prof_x, prof_y, item_heal, item_eponge, item_twinoide, skill_hand, collectibles, staff_room_deadline, " & _
            "assistant_offers, selected_assistant, course_assistant_active, course_assistant_row, course_assistant_tizoc_used, course_assistant_nuke_pending, course_assistant_watched_students FROM teacher WHERE slot = 1"
    If _SQLite_Query($g_hSaveDb, $sSql, $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $iFetch = _SQLite_FetchData($hQuery, $aRow)
    _SQLite_QueryFinalize($hQuery)
    If $iFetch <> $SQLITE_OK Then
        Return False
    EndIf

    $g_tScene[$SCENE_PROF_LEVEL] = Number($aRow[0])
    $g_tScene[$SCENE_PROF_GRADE] = Number($aRow[1])
    $g_tScene[$SCENE_PROF_XP] = Number($aRow[2])
    Progression_NormalizeTeacherState()
    $g_tScene[$SCENE_PROF_MONEY_SPENT] = Number($aRow[3])
    $g_tScene[$SCENE_PROF_SKILL_COUNT] = Number($aRow[4])
    If $g_tScene[$SCENE_PROF_SKILL_COUNT] < 1 Then
        $g_tScene[$SCENE_PROF_SKILL_COUNT] = 1
    ElseIf $g_tScene[$SCENE_PROF_SKILL_COUNT] > Skills_GetPermanentHandSizeCap() Then
        $g_tScene[$SCENE_PROF_SKILL_COUNT] = Skills_GetPermanentHandSizeCap()
    EndIf
    $g_tScene[$SCENE_PROF_HP] = Number($aRow[5])
    $g_tScene[$SCENE_PROF_HP_MAX] = Number($aRow[6])
    $g_tScene[$SCENE_PROF_DRINK_TYPE] = Int(Number($aRow[7]))
    $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = (Number($aRow[8]) <> 0)
    $g_tScene[$SCENE_PROF_SWAP_COOLDOWN] = Number($aRow[9])
    $g_tScene[$SCENE_TURN_ELAPSED] = Number($aRow[10])
    $g_tScene[$SCENE_TURN_MAX] = Number($aRow[11])
    If $g_tScene[$SCENE_TURN_ELAPSED] < 0 Then
        $g_tScene[$SCENE_TURN_ELAPSED] = 0
    ElseIf $g_tScene[$SCENE_TURN_ELAPSED] > $g_tScene[$SCENE_TURN_MAX] Then
        $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
    EndIf
    $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_iSchoolTurnMaxBeforeStaffRoom = $g_tScene[$SCENE_TURN_MAX]
    $g_tScene[$SCENE_CLASS_DIFFICULTY] = Save_NormalizeClassDifficulty($aRow[12])
    $g_tScene[$SCENE_PROF_X] = Number($aRow[13])
    $g_tScene[$SCENE_PROF_Y] = Number($aRow[14])
    $g_tScene[$SCENE_PROF_DRINK_COUNT] = Number($aRow[15])
    $g_tScene[$SCENE_PROF_SPONGE_COUNT] = Number($aRow[16])
    $g_tScene[$SCENE_PROF_PILL_COUNT] = Number($aRow[17])
    Save_ParseIntList($aRow[18], $g_aProfTurnSkills, 5, -1)
    Save_ParseIntList($aRow[19], $g_aProfCollectibles, 8, 0)
    $g_sStaffRoomDeadline = String($aRow[20])
    Save_ParseIntList($aRow[21], $g_aStaffRoomAssistantSlots, 2, -1)
    $g_iStaffRoomSelectedAssistant = Int(Number($aRow[22]))
    $g_iCourseAssistantActive = Int(Number($aRow[23]))
    $g_iCourseAssistantRow = Int(Number($aRow[24]))
    $g_bCourseAssistantTizocUsed = (Int(Number($aRow[25])) <> 0)
    $g_bCourseAssistantNukeBonusPending = (Int(Number($aRow[26])) <> 0)
    Save_ParseFlexibleIntList($aRow[27], $g_aCourseAssistantWatchedStudents, -1)
    $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
    Skills_RecalculateTemporaryTurnHandBonusFromHand()

    Return True
EndFunc

Func Save_LoadClassroomState()
    Local $hQuery = 0
    Local $aRow
    Local $iFetch = 0
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT row_idx, col_idx, occupant FROM classroom_tables ORDER BY save_index", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    ReDim $g_aTables[0][$TABLE_MAX]
    While True
        $iFetch = _SQLite_FetchData($hQuery, $aRow)
        If $iFetch <> $SQLITE_OK Then
            ExitLoop
        EndIf

        ReDim $g_aTables[$iCount + 1][$TABLE_MAX]
        $g_aTables[$iCount][$TABLE_ROW] = Number($aRow[$TABLE_ROW])
        $g_aTables[$iCount][$TABLE_COL] = Number($aRow[$TABLE_COL])
        $g_aTables[$iCount][$TABLE_OCCUPANT] = Number($aRow[$TABLE_OCCUPANT])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If $iCount = 0 Then
        ReDim $g_aTables[0][$TABLE_MAX]
        Return False
    EndIf

    If _SQLite_Query($g_hSaveDb, "SELECT name, last_name, character_id, grade, hp, hp_max, boredom, boredom_max, row_idx, col_idx, seated, sprite_id, sex, head_id, bottom_id, hair_id, top_id, mouth_idle_id, eyes_id, bottom_tint, hair_tint, top_tint FROM classroom_students ORDER BY save_index", $hQuery) <> $SQLITE_OK Then
        ReDim $g_aStudents[0][$STUDENT_MAX]
        Return False
    EndIf

    ReDim $g_aStudents[0][$STUDENT_MAX]
    $iCount = 0
    While True
        $iFetch = _SQLite_FetchData($hQuery, $aRow)
        If $iFetch <> $SQLITE_OK Then
            ExitLoop
        EndIf

        ReDim $g_aStudents[$iCount + 1][$STUDENT_MAX]
        $g_aStudents[$iCount][$STUDENT_NAME] = $aRow[$STUDENT_NAME]
        $g_aStudents[$iCount][$STUDENT_LAST_NAME] = $aRow[$STUDENT_LAST_NAME]
        $g_aStudents[$iCount][$STUDENT_CHARACTER_ID] = Number($aRow[$STUDENT_CHARACTER_ID])
        $g_aStudents[$iCount][$STUDENT_GRADE] = Number($aRow[$STUDENT_GRADE])
        $g_aStudents[$iCount][$STUDENT_HP] = Number($aRow[$STUDENT_HP])
        $g_aStudents[$iCount][$STUDENT_HP_MAX] = Number($aRow[$STUDENT_HP_MAX])
        $g_aStudents[$iCount][$STUDENT_BOREDOM] = Number($aRow[$STUDENT_BOREDOM])
        If Int($g_aStudents[$iCount][$STUDENT_HP]) <= 0 Then
            $g_aStudents[$iCount][$STUDENT_BOREDOM] = 0
        EndIf
        $g_aStudents[$iCount][$STUDENT_BOREDOM_MAX] = Number($aRow[$STUDENT_BOREDOM_MAX])
        $g_aStudents[$iCount][$STUDENT_ROW] = Number($aRow[$STUDENT_ROW])
        $g_aStudents[$iCount][$STUDENT_COL] = Number($aRow[$STUDENT_COL])
        $g_aStudents[$iCount][$STUDENT_SEATED] = Number($aRow[$STUDENT_SEATED])
        $g_aStudents[$iCount][$STUDENT_SPRITE_ID] = Number($aRow[$STUDENT_SPRITE_ID])
        $g_aStudents[$iCount][$STUDENT_SEX] = Number($aRow[$STUDENT_SEX])
        $g_aStudents[$iCount][$STUDENT_HEAD_ID] = Number($aRow[$STUDENT_HEAD_ID])
        $g_aStudents[$iCount][$STUDENT_BOTTOM_ID] = Number($aRow[$STUDENT_BOTTOM_ID])
        $g_aStudents[$iCount][$STUDENT_HAIR_ID] = Number($aRow[$STUDENT_HAIR_ID])
        $g_aStudents[$iCount][$STUDENT_TOP_ID] = Number($aRow[$STUDENT_TOP_ID])
        $g_aStudents[$iCount][$STUDENT_MOUTH_IDLE_ID] = Number($aRow[$STUDENT_MOUTH_IDLE_ID])
        $g_aStudents[$iCount][$STUDENT_EYES_ID] = Number($aRow[$STUDENT_EYES_ID])
        $g_aStudents[$iCount][$STUDENT_BOTTOM_TINT] = Number($aRow[$STUDENT_BOTTOM_TINT])
        $g_aStudents[$iCount][$STUDENT_HAIR_TINT] = Number($aRow[$STUDENT_HAIR_TINT])
        $g_aStudents[$iCount][$STUDENT_TOP_TINT] = Number($aRow[$STUDENT_TOP_TINT])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    Return ($iCount > 0)
EndFunc

Func Save_LoadStudentActiveStates()
    Local $hQuery = 0
    Local $aRow

    State_ResetActiveStates()

    If _SQLite_Query($g_hSaveDb, "SELECT student_index, etat_id, source_id, remaining_turns, stacks, flags FROM classroom_student_states ORDER BY student_index, id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        State_AddActiveState(Int(Number($aRow[0])), Int(Number($aRow[1])), Int(Number($aRow[2])), $aRow[3], Int(Number($aRow[4])), String($aRow[5]))
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

Func Save_LoadTeacherActiveStates()
    Local $hQuery = 0
    Local $aRow

    If _SQLite_Query($g_hSaveDb, "SELECT etat_id, source_id, remaining_turns, stacks, flags FROM teacher_active_states ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        State_AddTeacherActiveState(Int(Number($aRow[0])), Int(Number($aRow[1])), $aRow[2], Int(Number($aRow[3])), String($aRow[4]))
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

Func Save_SaveGame()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Save_SaveTeacherState()
    Save_SaveClassroomState()
EndFunc

Func Save_SaveTeacherState()
    Local $sSkillHand = Save_JoinIntList($g_aProfTurnSkills)
    Local $sCollectibles = Save_JoinIntList($g_aProfCollectibles)
    Local $sAssistantOffers = Save_JoinIntList($g_aStaffRoomAssistantSlots)
    Local $sCourseAssistantWatchedStudents = Save_JoinIntList($g_aCourseAssistantWatchedStudents)
    Local $iTurnElapsedToSave = $g_tScene[$SCENE_TURN_ELAPSED]
    Local $iTurnMaxToSave = $g_tScene[$SCENE_TURN_MAX]
    If $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM Then
        If $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
            $iTurnElapsedToSave = $g_iSchoolTurnElapsedBeforeStaffRoom
        EndIf
        If $g_iSchoolTurnMaxBeforeStaffRoom > 0 Then
            $iTurnMaxToSave = $g_iSchoolTurnMaxBeforeStaffRoom
        EndIf
    EndIf
    Progression_NormalizeTeacherState()
    Local $sSQL = "REPLACE INTO teacher (slot, level, grade, xp, money_spent, skill_count, hp, hp_max, drink_type, prof_glow_active, swap_action_cooldown, turn_elapsed, turn_max, class_difficulty, prof_x, prof_y, item_heal, item_eponge, item_twinoide, skill_hand, collectibles, staff_room_deadline, assistant_offers, selected_assistant, course_assistant_active, course_assistant_row, course_assistant_tizoc_used, course_assistant_nuke_pending, course_assistant_watched_students) VALUES (" & _
            "1, " & Int($g_tScene[$SCENE_PROF_LEVEL]) & ", " & Int($g_tScene[$SCENE_PROF_GRADE]) & ", " & Int($g_tScene[$SCENE_PROF_XP]) & ", " & Int($g_tScene[$SCENE_PROF_MONEY_SPENT]) & ", " & Int($g_tScene[$SCENE_PROF_SKILL_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_HP]) & ", " & Int($g_tScene[$SCENE_PROF_HP_MAX]) & ", " & Int($g_tScene[$SCENE_PROF_DRINK_TYPE]) & ", " & Int($g_tScene[$SCENE_PROF_GLOW_ACTIVE] <> 0) & ", " & Int($g_tScene[$SCENE_PROF_SWAP_COOLDOWN]) & ", " & _
            Int($iTurnElapsedToSave) & ", " & Int($iTurnMaxToSave) & ", " & Int(Scene_GetClassDifficulty()) & ", " & $g_tScene[$SCENE_PROF_X] & ", " & $g_tScene[$SCENE_PROF_Y] & ", " & _
            Int($g_tScene[$SCENE_PROF_DRINK_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_SPONGE_COUNT]) & ", " & Int($g_tScene[$SCENE_PROF_PILL_COUNT]) & ", " & Save_Quote($sSkillHand) & ", " & Save_Quote($sCollectibles) & ", " & Save_Quote($g_sStaffRoomDeadline) & ", " & Save_Quote($sAssistantOffers) & ", " & Int($g_iStaffRoomSelectedAssistant) & ", " & Int($g_iCourseAssistantActive) & ", " & Int($g_iCourseAssistantRow) & ", " & Int($g_bCourseAssistantTizocUsed <> 0) & ", " & Int($g_bCourseAssistantNukeBonusPending <> 0) & ", " & Save_Quote($sCourseAssistantWatchedStudents) & ")"
    _SQLite_Exec($g_hSaveDb, $sSQL)
EndFunc

Func Save_NormalizeClassDifficulty($vDifficulty)
    Local $iDifficulty = Int(Number($vDifficulty))
    If $iDifficulty < 1 Then
        Return 1
    EndIf
    If $iDifficulty > 4 Then
        Return 4
    EndIf
    Return $iDifficulty
EndFunc

Func Save_SaveClassroomState()
    _SQLite_Exec($g_hSaveDb, "DELETE FROM classroom_tables")
    _SQLite_Exec($g_hSaveDb, "DELETE FROM classroom_students")
    _SQLite_Exec($g_hSaveDb, "DELETE FROM classroom_student_states")
    _SQLite_Exec($g_hSaveDb, "DELETE FROM teacher_active_states")

    For $i = 0 To UBound($g_aTables) - 1
        _SQLite_Exec($g_hSaveDb, "INSERT INTO classroom_tables (save_index, row_idx, col_idx, occupant) VALUES (" & _
                $i & ", " & Int($g_aTables[$i][$TABLE_ROW]) & ", " & Int($g_aTables[$i][$TABLE_COL]) & ", " & Int($g_aTables[$i][$TABLE_OCCUPANT]) & ")")
    Next

    For $i = 0 To UBound($g_aStudents) - 1
        Local $iBoredomToSave = Int($g_aStudents[$i][$STUDENT_BOREDOM])
        If Int($g_aStudents[$i][$STUDENT_HP]) <= 0 Then
            $iBoredomToSave = 0
        EndIf
        _SQLite_Exec($g_hSaveDb, "INSERT INTO classroom_students (save_index, name, last_name, character_id, grade, hp, hp_max, boredom, boredom_max, row_idx, col_idx, seated, sprite_id, sex, head_id, bottom_id, hair_id, top_id, mouth_idle_id, eyes_id, bottom_tint, hair_tint, top_tint) VALUES (" & _
                $i & ", " & Save_Quote($g_aStudents[$i][$STUDENT_NAME]) & ", " & Save_Quote($g_aStudents[$i][$STUDENT_LAST_NAME]) & ", " & Int($g_aStudents[$i][$STUDENT_CHARACTER_ID]) & ", " & _
                Number($g_aStudents[$i][$STUDENT_GRADE]) & ", " & Int($g_aStudents[$i][$STUDENT_HP]) & ", " & Int($g_aStudents[$i][$STUDENT_HP_MAX]) & ", " & $iBoredomToSave & ", " & Int($g_aStudents[$i][$STUDENT_BOREDOM_MAX]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_ROW]) & ", " & Int($g_aStudents[$i][$STUDENT_COL]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_SEATED]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_SPRITE_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_SEX]) & ", " & Int($g_aStudents[$i][$STUDENT_HEAD_ID]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_BOTTOM_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_HAIR_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_TOP_ID]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_MOUTH_IDLE_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_EYES_ID]) & ", " & Int($g_aStudents[$i][$STUDENT_BOTTOM_TINT]) & ", " & _
                Int($g_aStudents[$i][$STUDENT_HAIR_TINT]) & ", " & Int($g_aStudents[$i][$STUDENT_TOP_TINT]) & ")")
    Next

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $sRemainingTurns = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING])
        _SQLite_Exec($g_hSaveDb, "INSERT INTO classroom_student_states (student_index, etat_id, source_id, remaining_turns, stacks, flags) VALUES (" & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID]) & ", " & Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) & ", " & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_SOURCE_ID]) & ", " & $sRemainingTurns & ", " & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STACKS]) & ", " & Save_Quote($g_aStudentActiveStates[$i][$STATE_ACTIVE_FLAGS]) & ")")
    Next

    For $i = 0 To UBound($g_aTeacherActiveStates) - 1
        Local $sTeacherRemainingTurns = Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_REMAINING])
        _SQLite_Exec($g_hSaveDb, "INSERT INTO teacher_active_states (etat_id, source_id, remaining_turns, stacks, flags) VALUES (" & _
                Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) & ", " & _
                Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_SOURCE_ID]) & ", " & $sTeacherRemainingTurns & ", " & _
                Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_STACKS]) & ", " & Save_Quote($g_aTeacherActiveStates[$i][$STATE_ACTIVE_FLAGS]) & ")")
    Next
EndFunc

Func Save_Quote($vValue)
    Return "'" & StringReplace(String($vValue), "'", "''") & "'"
EndFunc

Func Save_JoinIntList(ByRef $aValues)
    Local $sValue = ""
    For $i = 0 To UBound($aValues) - 1
        If $i > 0 Then
            $sValue &= ","
        EndIf
        $sValue &= Int($aValues[$i])
    Next
    Return $sValue
EndFunc

Func Save_ParseIntList($sValue, ByRef $aTarget, $iExpectedCount, $iDefaultValue = 0)
    ReDim $aTarget[$iExpectedCount]
    For $i = 0 To $iExpectedCount - 1
        $aTarget[$i] = $iDefaultValue
    Next

    Local $aParts = StringSplit($sValue, ",", 2)
    For $i = 0 To UBound($aParts) - 1
        If $i >= UBound($aTarget) Then
            ExitLoop
        EndIf
        $aTarget[$i] = Number($aParts[$i])
    Next
EndFunc

Func Save_ParseFlexibleIntList($sValue, ByRef $aTarget, $iDefaultValue = 0)
    If StringStripWS(String($sValue), 8) = "" Then
        ReDim $aTarget[0]
        Return
    EndIf

    Local $aParts = StringSplit($sValue, ",", 2)
    ReDim $aTarget[UBound($aParts)]
    For $i = 0 To UBound($aTarget) - 1
        $aTarget[$i] = $iDefaultValue
    Next

    For $i = 0 To UBound($aParts) - 1
        $aTarget[$i] = Number($aParts[$i])
    Next
EndFunc
