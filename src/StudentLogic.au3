Func Student_CaptureBeatenLastCourse()
    ReDim $g_aStudentsBeatenLastCourse[0]

    For $i = 0 To UBound($g_aStudents) - 1
        ; In staff room context, consider a student beaten if both visible resources reached zero.
        If ($g_aStudents[$i][$STUDENT_HP] + $g_aStudents[$i][$STUDENT_BOREDOM]) > 0 Then
            ContinueLoop
        EndIf

        Local $iCount = UBound($g_aStudentsBeatenLastCourse)
        ReDim $g_aStudentsBeatenLastCourse[$iCount + 1]
        $g_aStudentsBeatenLastCourse[$iCount] = $i
    Next
EndFunc

Func Student_BuildEffectRecord($sType, $sCategory, $sTitle, $sDescription, $iDuration)
    Return $sType & $STUDENT_EFFECT_FIELD_SEP & $sCategory & $STUDENT_EFFECT_FIELD_SEP & $sTitle & $STUDENT_EFFECT_FIELD_SEP & $sDescription & $STUDENT_EFFECT_FIELD_SEP & Int($iDuration)
EndFunc

Func Student_BuildEffectsString($aValues)
    If UBound($aValues) < 5 Then
        Return ""
    EndIf

    Local $sResult = ""
    For $i = 0 To UBound($aValues) - 5 Step 5
        If $sResult <> "" Then
            $sResult &= $STUDENT_EFFECT_RECORD_SEP
        EndIf
        $sResult &= Student_BuildEffectRecord($aValues[$i], $aValues[$i + 1], $aValues[$i + 2], $aValues[$i + 3], $aValues[$i + 4])
    Next
    Return $sResult
EndFunc

Func Student_EffectTypeMask($sEffects)
    If $sEffects = "" Then
        Return 0
    EndIf

    Local $aRecords = StringSplit($sEffects, $STUDENT_EFFECT_RECORD_SEP, 2)
    Local $iMask = 0
    For $i = 0 To UBound($aRecords) - 1
        If $aRecords[$i] = "" Then
            ContinueLoop
        EndIf
        Local $aFields = StringSplit($aRecords[$i], $STUDENT_EFFECT_FIELD_SEP, 2)
        If UBound($aFields) < 5 Then
            ContinueLoop
        EndIf
        Switch StringLower($aFields[0])
            Case $STUDENT_EFFECT_TYPE_POSITIVE
                $iMask = BitOR($iMask, 1)
            Case $STUDENT_EFFECT_TYPE_NEGATIVE, $STUDENT_EFFECT_TYPE_CRITICAL
                $iMask = BitOR($iMask, 2)
        EndSwitch
    Next
    Return $iMask
EndFunc

Func Student_InvalidateStatusVisuals($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    If $iStudent < UBound($g_aStudentBarsState) Then
        $g_aStudentBarsState[$iStudent] = -999
    EndIf
    If $g_tEngine[$ENGINE_HOVER_STUDENT] = $iStudent Then
        $g_sHoverCardCacheKey = ""
    EndIf
    If $g_tEngine[$ENGINE_DETAIL_STUDENT] = $iStudent Then
        $g_sDetailOverlayCacheKey = ""
    EndIf
EndFunc

Func Student_SetEffects($iStudent, $sEffects)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    $sEffects = String($sEffects)
    If String($g_aStudents[$iStudent][$STUDENT_EFFECTS]) = $sEffects Then
        Return False
    EndIf

    $g_aStudents[$iStudent][$STUDENT_EFFECTS] = $sEffects
    Student_InvalidateStatusVisuals($iStudent)
    Return True
EndFunc

Func Student_ClearNegativeAndCriticalEffects($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $sEffects = String($g_aStudents[$iStudent][$STUDENT_EFFECTS])
    If $sEffects = "" Then
        Return
    EndIf

    Local $aRecords = StringSplit($sEffects, $STUDENT_EFFECT_RECORD_SEP, 2)
    Local $sKept = ""
    For $i = 0 To UBound($aRecords) - 1
        If $aRecords[$i] = "" Then
            ContinueLoop
        EndIf
        Local $aFields = StringSplit($aRecords[$i], $STUDENT_EFFECT_FIELD_SEP, 2)
        If UBound($aFields) < 5 Then
            ContinueLoop
        EndIf

        ; Be tolerant with legacy or malformed effect records: keep only explicit positives.
        Local $sType = StringLower(StringStripWS(String($aFields[0]), 3))
        Local $sCategory = StringLower(StringStripWS(String($aFields[1]), 3))
        Local $bIsPositive = ($sType = $STUDENT_EFFECT_TYPE_POSITIVE Or $sCategory = $STUDENT_EFFECT_CATEGORY_POSITIVE)
        If Not $bIsPositive Then
            ContinueLoop
        EndIf
        If $sKept <> "" Then
            $sKept &= $STUDENT_EFFECT_RECORD_SEP
        EndIf
        $sKept &= $aRecords[$i]
    Next

    Student_SetEffects($iStudent, $sKept)
EndFunc

Func Student_FormatGrade($fGrade)
    Local $fRounded = Round(Number($fGrade) * 10) / 10
    If Abs($fRounded - Round($fRounded)) < 0.001 Then
        Return String(Int(Round($fRounded)))
    EndIf
    Return $fRounded
EndFunc

Func Student_ApplyGradeDelta($iStudent, $fDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $fDelta = 0 Then
        Return
    EndIf

    $g_aStudents[$iStudent][$STUDENT_GRADE] = Round((Number($g_aStudents[$iStudent][$STUDENT_GRADE]) + $fDelta) * 10) / 10
    If $g_aStudents[$iStudent][$STUDENT_GRADE] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_GRADE] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_GRADE] > 20 Then
        $g_aStudents[$iStudent][$STUDENT_GRADE] = 20
    EndIf
EndFunc

Func Student_ApplyCorrectCopiesGradeBonus()
    Local $iAppliedCount = 1
    For $i = 0 To UBound($g_aStudentsBeatenLastCourse) - 1
        Local $iStudent = $g_aStudentsBeatenLastCourse[$i]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        Student_ApplyGradeDelta($iStudent, $GRADE_BONUS_PER_CORRECTED_COPY)
        $iAppliedCount += 1
    Next

    If $iAppliedCount > 0 Then
        Teacher_AnimateGradeGain($GRADE_BONUS_PER_CORRECTED_COPY)
    EndIf
    Return $iAppliedCount
EndFunc

Func Student_UpdateLossIcons()
    If UBound($g_aStudentLossIcons) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aStudentLossIcons) - 1
        Local $fLife = $g_aStudentLossIcons[$i][3] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        $g_aStudentLossIcons[$i][3] = $fLife
        If $iWrite <> $i Then
            For $j = 0 To 13
                $g_aStudentLossIcons[$iWrite][$j] = $g_aStudentLossIcons[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentLossIcons[$iWrite][14]
EndFunc

Func Student_AnimateLossIcons($iStudent, $iType, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iAmount <= 0 Then
        Return
    EndIf

    Local $iAsset = $ASSET_LIFE_ENNUI
    If $iTotalBeforeLoss > 8 Then
        $iAsset = $ASSET_LIFE_ENNUI_SMALL1
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($iAsset)
    Local $iSheetHeight = Render_GetAssetHeight($iAsset)
    Local $iSpriteWidth = Int($iSheetWidth / 2)
    Local $iSrcX = 0
    If $iType = $STUDENT_LOSS_ICON_TYPE_BOREDOM Then
        $iSrcX = $iSpriteWidth
    EndIf

    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
    Local $iDrawSpriteWidth = Render_ScaledSize($iSpriteWidth) * $multi
    Local $iStepWidth = Render_ScaledSize($iSpriteWidth - 1) * $multi
    Local $iTotalWidth = ($iAmount * $iStepWidth) + ($iDrawSpriteWidth - $iStepWidth)
    Local $iOldAsset = 0
    Local $iOldSpriteWidth = 0
    Local $iOldSpriteHeight = 0
    Local $iOldDrawSpriteWidth = 0
    Local $iOldDrawSpriteHeight = 0
    Local $iOldStepWidth = 0
    Local $iOldPadLeft = 0
    Local $iOldPadRight = 0
    Local $iOldStateWidth = 0
    Local $iOldTotalWidth = 0
    If Not Student_GetBarLayoutMetrics($iOldHp + $iOldBoredom, $iOldStateMask, $iOldAsset, $iOldSpriteWidth, $iOldSpriteHeight, $iOldDrawSpriteWidth, $iOldDrawSpriteHeight, $iOldStepWidth, $iOldPadLeft, $iOldPadRight, $iOldStateWidth, $iOldTotalWidth) Then
        Return
    EndIf
    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iBarX = $iBaseX + Render_ScaledSize(6)
    Local $iBarLeftX = $iBarX - $g_aStudentBarsOffsetX[$iStudent]
    Local $iStartX = $iBarLeftX + $iOldStateWidth + $iOldPadLeft
    If $iType = $STUDENT_LOSS_ICON_TYPE_HP Then
        $iStartX += (($iOldHp - $iAmount) * $iOldStepWidth)
    Else
        $iStartX += (($iOldHp + $iOldBoredom - $iAmount) * $iOldStepWidth)
    EndIf

    Local $iBase = UBound($g_aStudentLossIcons)
    ReDim $g_aStudentLossIcons[$iBase + 1][14]
    $g_aStudentLossIcons[$iBase][0] = $iStudent
    $g_aStudentLossIcons[$iBase][1] = $iType
    $g_aStudentLossIcons[$iBase][2] = $iAmount
    $g_aStudentLossIcons[$iBase][3] = ($STUDENT_LOSS_ICON_MOVE_MS + $STUDENT_LOSS_ICON_FADE_MS) / 1000
    $g_aStudentLossIcons[$iBase][4] = $g_aStudentLossIcons[$iBase][3]
    $g_aStudentLossIcons[$iBase][5] = $iAsset
    $g_aStudentLossIcons[$iBase][6] = $iSrcX
    $g_aStudentLossIcons[$iBase][7] = $iSpriteWidth
    $g_aStudentLossIcons[$iBase][8] = $iSheetHeight
    $g_aStudentLossIcons[$iBase][9] = $iTotalWidth
    $g_aStudentLossIcons[$iBase][10] = $iOldHp
    $g_aStudentLossIcons[$iBase][11] = $iOldBoredom
    $g_aStudentLossIcons[$iBase][12] = $iOldStateMask
    $g_aStudentLossIcons[$iBase][13] = $iStartX
EndFunc

Func Student_AnimateHpLoss($iStudent, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
    Student_AnimateLossIcons($iStudent, $STUDENT_LOSS_ICON_TYPE_HP, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
EndFunc

Func Student_AnimateBoredomLoss($iStudent, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
    Student_AnimateLossIcons($iStudent, $STUDENT_LOSS_ICON_TYPE_BOREDOM, $iAmount, $iTotalBeforeLoss, $iOldHp, $iOldBoredom, $iOldStateMask)
EndFunc

Func Student_ApplyHpDelta($iStudent, $iDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return
    EndIf

    Local $iOldHp = $g_aStudents[$iStudent][$STUDENT_HP]
    Local $iOldTotal = $iOldHp + $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldBoredom = $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldStateMask = Student_EffectTypeMask(String($g_aStudents[$iStudent][$STUDENT_EFFECTS]))
    $g_aStudents[$iStudent][$STUDENT_HP] += $iDelta
    If $g_aStudents[$iStudent][$STUDENT_HP] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_HP] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_HP] > $g_aStudents[$iStudent][$STUDENT_HP_MAX] Then
        $g_aStudents[$iStudent][$STUDENT_HP] = $g_aStudents[$iStudent][$STUDENT_HP_MAX]
    EndIf

    If $g_aStudents[$iStudent][$STUDENT_HP] < $iOldHp Then
        Student_AnimateHpLoss($iStudent, $iOldHp - $g_aStudents[$iStudent][$STUDENT_HP], $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask)
    EndIf
EndFunc

Func Student_ApplyBoredomDelta($iStudent, $iDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or $iDelta = 0 Then
        Return
    EndIf

    Local $iOldBoredom = $g_aStudents[$iStudent][$STUDENT_BOREDOM]
    Local $iOldTotal = $g_aStudents[$iStudent][$STUDENT_HP] + $iOldBoredom
    Local $iOldHp = $g_aStudents[$iStudent][$STUDENT_HP]
    Local $iOldStateMask = Student_EffectTypeMask(String($g_aStudents[$iStudent][$STUDENT_EFFECTS]))
    $g_aStudents[$iStudent][$STUDENT_BOREDOM] += $iDelta
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] < 0 Then
        $g_aStudents[$iStudent][$STUDENT_BOREDOM] = 0
    ElseIf $g_aStudents[$iStudent][$STUDENT_BOREDOM] > $g_aStudents[$iStudent][$STUDENT_BOREDOM_MAX] Then
        $g_aStudents[$iStudent][$STUDENT_BOREDOM] = $g_aStudents[$iStudent][$STUDENT_BOREDOM_MAX]
    EndIf

    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] < $iOldBoredom Then
        Student_AnimateBoredomLoss($iStudent, $iOldBoredom - $g_aStudents[$iStudent][$STUDENT_BOREDOM], $iOldTotal, $iOldHp, $iOldBoredom, $iOldStateMask)
    EndIf
EndFunc

Func Student_ApplySpongeEffect($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Student_ApplyBoredomDelta($iStudent, -2)
    Student_ClearNegativeAndCriticalEffects($iStudent)
EndFunc
