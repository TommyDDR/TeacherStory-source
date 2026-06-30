#include-once

; Assistant de cours (issue #509) : selection/activation, surveillance de tables,
; degats/soins directs, avancement de tour. Fonctions CourseAssistant_* extraites
; de main.au3 sans modification. Globals/constantes ($g_iCourseAssistant*...)
; restent declares dans main.au3 et sont vus au runtime.

Func CourseAssistant_ResetRuntime()
    $g_iCourseAssistantActive = -1
    $g_iCourseAssistantRow = -1
    $g_bCourseAssistantTizocUsed = False
    $g_bCourseAssistantTrackTeacherAction = False
    $g_iCourseAssistantTeacherActionDefeats = 0
    $g_bCourseAssistantNukeBonusPending = False
    $g_bTeacherTwinoidDamageActionActive = False
    $g_bTeacherTwinoidDamageActionUsed = False
    $g_iTeacherTwinoidUsedActions = 0
    ReDim $g_aCourseAssistantWatchedStudents[0]
EndFunc

Func CourseAssistant_HasActiveAssistant()
    Return ($g_iCourseAssistantActive >= 0)
EndFunc

Func CourseAssistant_IsActive($iAssistantIndex)
    Return (Int($g_iCourseAssistantActive) = Int($iAssistantIndex))
EndFunc

Func CourseAssistant_GetMaxRow()
    Local $iMaxRow = -1
    For $i = 0 To UBound($g_aTables) - 1
        Local $iRow = Int($g_aTables[$i][$TABLE_ROW])
        If $iRow > $iMaxRow Then
            $iMaxRow = $iRow
        EndIf
    Next
    Return $iMaxRow
EndFunc

Func CourseAssistant_ActivateSelectedAssistant()
    CourseAssistant_ResetRuntime()
    If $g_iStaffRoomSelectedAssistant < 0 Then
        Return
    EndIf

    $g_iCourseAssistantActive = Int($g_iStaffRoomSelectedAssistant)
    $g_iCourseAssistantRow = 0

    If CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) Then
        CourseAssistant_SelectRandomWatchedTable()
    EndIf
EndFunc

Func CourseAssistant_SelectRandomWatchedTable()
    ReDim $g_aCourseAssistantWatchedStudents[0]

    Local $aEligibleStudents[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf
        ReDim $aEligibleStudents[UBound($aEligibleStudents) + 1]
        $aEligibleStudents[UBound($aEligibleStudents) - 1] = $i
    Next

    If UBound($aEligibleStudents) <= 0 Then
        Return
    EndIf

    Local $iAnchorStudent = $aEligibleStudents[Random(0, UBound($aEligibleStudents) - 1, 1)]
    Skills_GetContiguousTableStudents($iAnchorStudent, $g_aCourseAssistantWatchedStudents)
EndFunc

Func CourseAssistant_IsStudentInWatchedTable($iStudent)
    For $i = 0 To UBound($g_aCourseAssistantWatchedStudents) - 1
        If Int($g_aCourseAssistantWatchedStudents[$i]) = Int($iStudent) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func CourseAssistant_IsStudentInCurrentRow($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $g_iCourseAssistantRow < 0 Then
        Return False
    EndIf
    Return (Int($g_aStudents[$iStudent][$STUDENT_ROW]) = Int($g_iCourseAssistantRow))
EndFunc

Func CourseAssistant_OnTurnAdvance($iTurnDelta)
    If Not Scene_IsSchool() Or Not CourseAssistant_HasActiveAssistant() Then
        Return
    EndIf

    For $iStep = 1 To Int($iTurnDelta)
        Switch Int($g_iCourseAssistantActive)
            Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
                Local $iMaxRow = CourseAssistant_GetMaxRow()
                If $iMaxRow < 0 Then
                    Return
                EndIf

                If $g_iCourseAssistantRow < $iMaxRow Then
                    $g_iCourseAssistantRow += 1
                EndIf

                If CourseAssistant_IsActive($COURSE_ASSISTANT_MUZOT) Then
                    CourseAssistant_HandleMuzotArrival()
                EndIf
        EndSwitch
    Next
EndFunc

Func CourseAssistant_HandleMuzotArrival()
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf
        If Not CourseAssistant_IsStudentInCurrentRow($i) Then
            ContinueLoop
        EndIf
        If Not Skills_StudentHasNegativeState($i) Then
            ContinueLoop
        EndIf
        Skills_RemoveStateTypeFromStudent($i, "negative")
        Teacher_ShowFloatingText("MUZOT", $COLOR_FLOAT_BLUE)
        ExitLoop
    Next
EndFunc

Func CourseAssistant_BeginTeacherAction()
    $g_bCourseAssistantTrackTeacherAction = True
    $g_iCourseAssistantTeacherActionDefeats = 0
    $g_bTeacherTwinoidDamageActionActive = (Scene_IsSchool() And $g_tScene[$SCENE_PROF_GLOW_ACTIVE])
    $g_bTeacherTwinoidDamageActionUsed = False
EndFunc

Func CourseAssistant_EndTeacherAction($bActionApplied)
    If $g_bTeacherTwinoidDamageActionUsed Then
        ; twinoid_upgrade : le twinoide sert 1 + niveau actions damageantes
        ; (+2 puis +1) avant d'etre consomme.
        $g_iTeacherTwinoidUsedActions += 1
        Local $iTwinoidMaxActions = 1 + SkillChoice_GetPassiveTotal("twinoid_upgrade")
        If $g_iTeacherTwinoidUsedActions >= $iTwinoidMaxActions Then
            $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = False
            $g_iTeacherTwinoidUsedActions = 0
        EndIf
    EndIf
    $g_bTeacherTwinoidDamageActionActive = False
    $g_bTeacherTwinoidDamageActionUsed = False

    If Not $g_bCourseAssistantTrackTeacherAction Then
        Return
    EndIf

    $g_bCourseAssistantTrackTeacherAction = False
    If Not $bActionApplied Then
        $g_iCourseAssistantTeacherActionDefeats = 0
        Return
    EndIf

    If $g_iCourseAssistantTeacherActionDefeats >= 2 Then
        If CourseAssistant_IsActive($COURSE_ASSISTANT_PEGGY) Then
            Teacher_AddExperience($g_iCourseAssistantTeacherActionDefeats * 2)
        EndIf
        If CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) Then
            $g_bCourseAssistantNukeBonusPending = True
            Teacher_ShowFloatingText("NUKE", $COLOR_FLOAT_PEACH)
        EndIf
    EndIf

    $g_iCourseAssistantTeacherActionDefeats = 0
EndFunc

Func CourseAssistant_RegisterStudentDefeat($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    If $g_bCourseAssistantTrackTeacherAction Then
        $g_iCourseAssistantTeacherActionDefeats += 1
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) And CourseAssistant_IsStudentInWatchedTable($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 1)
    EndIf
    If CourseAssistant_IsActive($COURSE_ASSISTANT_SHERLOCK) And CourseAssistant_IsStudentInCurrentRow($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 0.5)
    EndIf
EndFunc

Func CourseAssistant_ModifyDirectDamageToStudent($iStudent, $iDamage)
    $iDamage = Int($iDamage)
    If $iDamage <= 0 Then
        Return 0
    EndIf
    If Not Scene_IsSchool() Then
        Return $iDamage
    EndIf

    If $g_bTeacherTwinoidDamageActionActive Then
        ; twinoid_upgrade : +2 sur la premiere action servie, +1 sur la seconde.
        Local $iTwinoidBonus = ($g_iTeacherTwinoidUsedActions = 0 ? 2 : 1)
        $iDamage += $iTwinoidBonus
        If Not $g_bTeacherTwinoidDamageActionUsed Then
            $g_bTeacherTwinoidDamageActionUsed = True
            Teacher_ShowFloatingText("TWINOIDE +" & $iTwinoidBonus, $COLOR_FLOAT_YELLOW)
        EndIf
    EndIf

    If Not CourseAssistant_HasActiveAssistant() Then
        Return $iDamage
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_TIPPEX) And CourseAssistant_IsStudentInCurrentRow($iStudent) Then
        If Random(1, 100, 1) <= $COURSE_ASSISTANT_TIPPEX_CRIT_CHANCE Then
            $iDamage += 1
            Teacher_ShowFloatingText("TIPPEX", $COLOR_FLOAT_YELLOW)
        EndIf
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) And $g_bCourseAssistantNukeBonusPending Then
        $iDamage += 1
        $g_bCourseAssistantNukeBonusPending = False
        Teacher_ShowFloatingText("NUKE +1", $COLOR_FLOAT_PEACH)
    EndIf

    Return $iDamage
EndFunc
