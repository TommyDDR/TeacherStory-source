Global Enum _
        $DETAIL_DEBUG_HIT_NAME = 0, _
        $DETAIL_DEBUG_HIT_GRADE, _
        $DETAIL_DEBUG_HIT_CHARACTER, _
        $DETAIL_DEBUG_HIT_LIFE, _
        $DETAIL_DEBUG_HIT_BOREDOM, _
        $DETAIL_DEBUG_HIT_SPECIAL, _
        $DETAIL_DEBUG_HIT_MAX
Global $g_iDetailDebugHitStudent = -1
Global $g_aDetailDebugHitRects[$DETAIL_DEBUG_HIT_MAX][4]
Global $g_aDetailDebugStateHitRects[0][5]

Func Render_SetDetailDebugHitRect($iType, $iX, $iY, $iWidth, $iHeight)
    If $iType < 0 Or $iType >= $DETAIL_DEBUG_HIT_MAX Then
        Return
    EndIf

    $g_aDetailDebugHitRects[$iType][0] = $iX
    $g_aDetailDebugHitRects[$iType][1] = $iY
    $g_aDetailDebugHitRects[$iType][2] = $iWidth
    $g_aDetailDebugHitRects[$iType][3] = $iHeight
EndFunc

Func Render_ResetDetailDebugStateHitRects()
    ReDim $g_aDetailDebugStateHitRects[0][5]
EndFunc

Func Render_AddDetailDebugStateHitRect($iStateId, $iX, $iY, $iWidth, $iHeight)
    Local $iCount = UBound($g_aDetailDebugStateHitRects)
    ReDim $g_aDetailDebugStateHitRects[$iCount + 1][5]
    $g_aDetailDebugStateHitRects[$iCount][0] = $iStateId
    $g_aDetailDebugStateHitRects[$iCount][1] = $iX
    $g_aDetailDebugStateHitRects[$iCount][2] = $iY
    $g_aDetailDebugStateHitRects[$iCount][3] = $iWidth
    $g_aDetailDebugStateHitRects[$iCount][4] = $iHeight
EndFunc

Func Render_CreateWhiteIconImageAttributes($fAlpha)
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf

    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then
        Return 0
    EndIf

    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", 0, 1)
    DllStructSetData($tMatrix, "m", 0, 7)
    DllStructSetData($tMatrix, "m", 0, 13)
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    DllStructSetData($tMatrix, "m", 1, 21)
    DllStructSetData($tMatrix, "m", 1, 22)
    DllStructSetData($tMatrix, "m", 1, 23)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    Return $hAttributes
EndFunc

Func Render_ApplyWhiteIconImageAttributes($fAlpha)
    If $g_hWhiteIconImageAttributes = 0 Then Return 0
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", 0, 1)
    DllStructSetData($tMatrix, "m", 0, 7)
    DllStructSetData($tMatrix, "m", 0, 13)
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    DllStructSetData($tMatrix, "m", 1, 21)
    DllStructSetData($tMatrix, "m", 1, 22)
    DllStructSetData($tMatrix, "m", 1, 23)
    _GDIPlus_ImageAttributesSetColorMatrix($g_hWhiteIconImageAttributes, 0, True, $tMatrix)
    Return $g_hWhiteIconImageAttributes
EndFunc

Func Render_DrawStudentLossIconEntry($i, $bGlowOnly)
    If $i < 0 Or $i >= UBound($g_aStudentLossIcons) Then
        Return
    EndIf
    If $bGlowOnly And $g_aStudentLossIcons[$i][1] <> $STUDENT_LOSS_ICON_TYPE_BOREDOM Then
        Return
    EndIf

    Local $iMoveMs = $STUDENT_LOSS_ICON_MOVE_MS
    Local $iFadeMs = $STUDENT_LOSS_ICON_FADE_MS
    Local $iStudent = $g_aStudentLossIcons[$i][0]
    Local $iAsset = $g_aStudentLossIcons[$i][5]
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $fLife = $g_aStudentLossIcons[$i][3]
    Local $fLifeMax = $g_aStudentLossIcons[$i][4]
    If $fLifeMax <= 0 Then
        Return
    EndIf

    Local $iElapsedMs = 0
    If $fLife <= $fLifeMax Then
        $iElapsedMs = Int(($fLifeMax - $fLife) * 1000)
    EndIf
    Local $fMoveProgress = 1
    Local $fFadeRatio = 1
    If $iElapsedMs < $iMoveMs Then
        $fMoveProgress = $iElapsedMs / $iMoveMs
    ElseIf $iFadeMs > 0 Then
        $fFadeRatio = 1 - (($iElapsedMs - $iMoveMs) / $iFadeMs)
    EndIf

    If $fFadeRatio < 0 Then
        $fFadeRatio = 0
    ElseIf $fFadeRatio > 1 Then
        $fFadeRatio = 1
    EndIf

    Student_EnsureBarsBitmap($iStudent)

    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    Local $iBarX = $iBaseX + Render_ScaledSize(6)
    Local $iBarY = $iBaseY - Render_ScaledSize(5)
    Local $iSrcWidth = $g_aStudentLossIcons[$i][7]
    Local $iSrcHeight = $g_aStudentLossIcons[$i][8]
    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
    Local $iDrawSpriteWidth = Render_ScaledSize($iSrcWidth) * $multi
    Local $iDrawSpriteHeight = Render_ScaledSize($iSrcHeight) * $multi
    Local $iStepWidth = Render_ScaledSize($iSrcWidth - 1) * $multi
    Local $iEndX = 0
    Local $iEndY = $iBarY - $iDrawSpriteHeight
    Local $iStartX = $g_aStudentLossIcons[$i][13]
    $iEndX = $iStartX
    Local $iStartY = $iBarY
    Local $fEased = 1 - ((1 - $fMoveProgress) * (1 - $fMoveProgress))
    Local $iDrawX = Int($iStartX + (($iEndX - $iStartX) * $fEased))
    If $g_aStudentLossIcons[$i][1] = $STUDENT_LOSS_ICON_TYPE_BOREDOM And $g_aStudentLossIcons[$i][14] > 0 And $iElapsedMs >= $iMoveMs Then
        Local $fHorizontalShiftProgress = 1
        If $iFadeMs > 0 Then
            $fHorizontalShiftProgress = ($iElapsedMs - $iMoveMs) / $iFadeMs
        EndIf
        If $fHorizontalShiftProgress < 0 Then
            $fHorizontalShiftProgress = 0
        ElseIf $fHorizontalShiftProgress > 1 Then
            $fHorizontalShiftProgress = 1
        EndIf
        $iDrawX -= Int($g_aStudentLossIcons[$i][14] * $iStepWidth * $fHorizontalShiftProgress)
    EndIf
    Local $iDrawY = Int($iStartY + (($iEndY - $iStartY) * $fEased))
    Local $iAlpha = Int(255 * $fFadeRatio)
    If $iAlpha <= 0 Then
        Return
    EndIf

    Local $hAttributes = 0
    If $bGlowOnly Then
        $hAttributes = Render_ApplyWhiteIconImageAttributes($iAlpha / 255)
        If $hAttributes = 0 Then
            Return
        EndIf
    Else
        $hAttributes = Render_ApplyFadeImageAttributes($iAlpha / 255)
    EndIf

    Local $iOutlineOffset = 1

    For $j = 0 To $g_aStudentLossIcons[$i][2] - 1
        Local $iIconDrawX = $iDrawX + ($j * $iStepWidth)
        If $bGlowOnly Then
            For $iOffsetX = -$iOutlineOffset To $iOutlineOffset Step $iOutlineOffset
                For $iOffsetY = -$iOutlineOffset To $iOutlineOffset Step $iOutlineOffset
                    If $iOffsetX = 0 And $iOffsetY = 0 Then
                        ContinueLoop
                    EndIf
                    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $g_aStudentLossIcons[$i][6], 0, $iSrcWidth, $iSrcHeight, $iIconDrawX + $iOffsetX, $iDrawY + $iOffsetY, $iDrawSpriteWidth, $iDrawSpriteHeight, $hAttributes)
                Next
            Next
        ElseIf $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $g_aStudentLossIcons[$i][6], 0, $iSrcWidth, $iSrcHeight, $iIconDrawX, $iDrawY, $iDrawSpriteWidth, $iDrawSpriteHeight, $hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $g_aStudentLossIcons[$i][6], 0, $iSrcWidth, $iSrcHeight, $iIconDrawX, $iDrawY, $iDrawSpriteWidth, $iDrawSpriteHeight)
        EndIf
    Next
EndFunc

Func Render_DrawStudentLossIcons()
    Local $iMoveMs = $STUDENT_LOSS_ICON_MOVE_MS
    Local $iFadeMs = $STUDENT_LOSS_ICON_FADE_MS

    For $i = 0 To UBound($g_aStudentBoredomShiftIcons) - 1
        Local $iShiftStudent = $g_aStudentBoredomShiftIcons[$i][0]
        Local $iShiftAsset = $g_aStudentBoredomShiftIcons[$i][4]
        If $iShiftStudent < 0 Or $iShiftStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf
        If $iShiftAsset < 0 Or $iShiftAsset >= UBound($g_aAssets) Or $g_aAssets[$iShiftAsset] = 0 Then
            ContinueLoop
        EndIf

        Local $fShiftLife = $g_aStudentBoredomShiftIcons[$i][3]
        Local $fShiftLifeMax = $g_aStudentBoredomShiftIcons[$i][2]
        If $fShiftLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fShiftProgress = 1 - ($fShiftLife / $fShiftLifeMax)
        If $fShiftProgress < 0 Then
            $fShiftProgress = 0
        ElseIf $fShiftProgress > 1 Then
            $fShiftProgress = 1
        EndIf
        Local $fShiftEased = 1 - ((1 - $fShiftProgress) * (1 - $fShiftProgress))

        Local $iShiftBaseY = Render_WorldToScreenY($g_aStudents[$iShiftStudent][$STUDENT_WORLD_Y])
        Local $iShiftBarY = $iShiftBaseY - Render_ScaledSize(5)
        Local $iShiftSrcWidth = $g_aStudentBoredomShiftIcons[$i][5]
        Local $iShiftSrcHeight = $g_aStudentBoredomShiftIcons[$i][6]
        Local $iShiftDrawSpriteWidth = $g_aStudentBoredomShiftIcons[$i][7]
        Local $iShiftDrawSpriteHeight = $g_aStudentBoredomShiftIcons[$i][8]
        Local $iShiftOldStepWidth = $g_aStudentBoredomShiftIcons[$i][9]
        Local $iShiftNewStepWidth = $g_aStudentBoredomShiftIcons[$i][10]
        Local $iShiftStartX = $g_aStudentBoredomShiftIcons[$i][11]
        Local $iShiftEndX = $g_aStudentBoredomShiftIcons[$i][12]
        Local $iShiftSrcX = $iShiftSrcWidth

        For $j = 0 To $g_aStudentBoredomShiftIcons[$i][1] - 1
            Local $iIconStartX = $iShiftStartX + ($j * $iShiftOldStepWidth)
            Local $iIconEndX = $iShiftEndX + ($j * $iShiftNewStepWidth)
            Local $iShiftIconDrawX = Int($iIconStartX + (($iIconEndX - $iIconStartX) * $fShiftEased))
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iShiftAsset], $iShiftSrcX, 0, $iShiftSrcWidth, $iShiftSrcHeight, $iShiftIconDrawX, $iShiftBarY, $iShiftDrawSpriteWidth, $iShiftDrawSpriteHeight)
        Next
    Next

    If UBound($g_aStudentLossIcons) = 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aStudentLossIcons) - 1
        Render_DrawStudentLossIconEntry($i, True)
    Next

    For $i = 0 To UBound($g_aStudentLossIcons) - 1
        Render_DrawStudentLossIconEntry($i, False)
    Next
EndFunc

; Animation "pop" (#648) : redessine, par-dessus la bitmap de barres (cache
; statique), chaque element qui vient d'apparaitre a une echelle qui decroit
; lineairement de $STUDENT_POP_ICON_SCALE vers 1 sur $STUDENT_POP_ICON_MS ms,
; centree sur la position finale de l'element (aucune acceleration).
Func Render_DrawStudentPopIcons()
    If UBound($g_aStudentPopIcons) = 0 Then
        Return
    EndIf

    Local $fLifeMax = $STUDENT_POP_ICON_MS / 1000
    If $fLifeMax <= 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aStudentPopIcons) - 1
        Local $iStudent = $g_aStudentPopIcons[$i][0]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf
        If Render_IsStudentDefeated($iStudent) Then
            ContinueLoop
        EndIf

        Local $iAsset = $g_aStudentPopIcons[$i][1]
        If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
            ContinueLoop
        EndIf

        Local $fRemainRatio = $g_aStudentPopIcons[$i][9] / $fLifeMax
        If $fRemainRatio < 0 Then
            $fRemainRatio = 0
        ElseIf $fRemainRatio > 1 Then
            $fRemainRatio = 1
        EndIf
        Local $fFactor = 1 + (($STUDENT_POP_ICON_SCALE - 1) * $fRemainRatio)

        Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
        Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
        Local $iAnchorX = $iBaseX + Render_ScaledSize(6)
        Local $iAnchorY = $iBaseY - Render_ScaledSize(5)

        Local $iDrawW = $g_aStudentPopIcons[$i][5]
        Local $iDrawH = $g_aStudentPopIcons[$i][6]
        ; Centre de l'element a sa taille normale (superpose a la bitmap de barres).
        Local $fCenterX = $iAnchorX + $g_aStudentPopIcons[$i][7] + ($iDrawW / 2)
        Local $fCenterY = $iAnchorY + $g_aStudentPopIcons[$i][8] + ($iDrawH / 2)
        Local $fScaledW = $iDrawW * $fFactor
        Local $fScaledH = $iDrawH * $fFactor
        Local $iDstX = Int($fCenterX - ($fScaledW / 2))
        Local $iDstY = Int($fCenterY - ($fScaledH / 2))

        _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $g_aStudentPopIcons[$i][2], 0, $g_aStudentPopIcons[$i][3], $g_aStudentPopIcons[$i][4], $iDstX, $iDstY, Int($fScaledW), Int($fScaledH))
    Next
EndFunc

Func Render_DrawStudentGradeFloats()
    If UBound($g_aStudentGradeFloats) = 0 Then
        Return
    EndIf

    Local $fMoveSec = $STUDENT_LOSS_ICON_MOVE_MS / 1000
    Local $fFadeSec = $STUDENT_LOSS_ICON_FADE_MS / 1000

    For $i = 0 To UBound($g_aStudentGradeFloats) - 1
        Local $iStudent = $g_aStudentGradeFloats[$i][0]
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf

        Local $fLife = $g_aStudentGradeFloats[$i][1]
        Local $fLifeMax = $g_aStudentGradeFloats[$i][2]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fElapsed = $fLifeMax - $fLife

        ; Phase de montee (rise) avec easing, puis stabilisation pendant le fade.
        Local $fRiseRatio = 1.0
        If $fMoveSec > 0 Then
            $fRiseRatio = $fElapsed / $fMoveSec
            If $fRiseRatio < 0 Then
                $fRiseRatio = 0
            ElseIf $fRiseRatio > 1 Then
                $fRiseRatio = 1
            EndIf
        EndIf
        Local $fEasedRise = 1 - ((1 - $fRiseRatio) * (1 - $fRiseRatio))

        Local $fFadeRatio = 0
        If $fElapsed > $fMoveSec And $fFadeSec > 0 Then
            $fFadeRatio = ($fElapsed - $fMoveSec) / $fFadeSec
            If $fFadeRatio < 0 Then
                $fFadeRatio = 0
            ElseIf $fFadeRatio > 1 Then
                $fFadeRatio = 1
            EndIf
        EndIf

        Local $iAlpha = Int(255 * (1 - $fFadeRatio))
        If $iAlpha <= 0 Then
            ContinueLoop
        EndIf

        Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
        Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
        Local $iAnchorX = $iBaseX + Render_ScaledSize(6)
        Local $iAnchorY = $iBaseY - Render_ScaledSize(20)
        Local $iRiseDistance = Render_ScaledSize(12)
        Local $iDrawY = Int($iAnchorY - ($iRiseDistance * $fEasedRise))

        Local $sText = String($g_aStudentGradeFloats[$i][3])
        Local $iRgb = $g_aStudentGradeFloats[$i][4]
        Local $iOutlineRgb = Render_DarkenRgb($iRgb, 0.55)

        Local $iSmallFontSize = 2
        Local $iTextWidth = Render_NormalizeFontSize($iSmallFontSize)
        Local $aSmallTextMeasure = Render_MeasureSmallText($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iSmallFontSize)
        If IsArray($aSmallTextMeasure) Then
            $iTextWidth = $aSmallTextMeasure[0]
        EndIf
        Local $iDrawX = Int($iAnchorX - Int($iTextWidth / 2))

        Render_DrawSmallOutlinedTextOnGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iDrawX, $iDrawY, $iSmallFontSize, BitOR(0xFF000000, $iRgb), BitOR(0xFF000000, $iOutlineRgb), $iAlpha / 255, 1)
    Next
EndFunc

Func Render_DrawDepthSortedClassroom()
    Scene_EnsureTableLayoutCache()

    ; Acteurs a intercaler entre les groupes de tables : James + les eleves en
    ; deplacement (issue #583) + l'assistant de cours et les groupes de decor
    ; extraits des plans fixes (bureau, table du globe, issue #615), tries par
    ; profondeur. Indice -1 = James, -2 = assistant, -3 = bureau de la salle
    ; active, -4 = table du globe (salle 1), -5 = assistant etranger invoque
    ; (issue #686), -6 = objet lance reste au sol (US #745), -7 = livreur de
    ; packs d'objets (US #830), sinon indice d'eleve marcheur.
    Local $iWalkerCount = UBound($g_aStudentWalkers)
    Local $aActorDepthY[$iWalkerCount + 8]
    Local $aActorWorldX[$iWalkerCount + 8]
    Local $aActorStudent[$iWalkerCount + 8]
    Local $iActorCount = 0
    ; James dans le couloir (US #830) : il sort du tri de profondeur, il est
    ; dessine plus tard avec le livreur, apres le calque foreground (cf.
    ; Render_DrawSchoolCorridorActors).
    If Not Teacher_IsInCorridor() Then
        $aActorDepthY[0] = Render_GetTeacherDepthY()
        $aActorWorldX[0] = $g_tScene[$SCENE_PROF_X]
        $aActorStudent[0] = -1
        $iActorCount = 1
    EndIf
    If AssistVisual_IsVisible() Then
        $aActorDepthY[$iActorCount] = AssistVisual_GetDepthY()
        $aActorWorldX[$iActorCount] = AssistVisual_GetWorldX()
        $aActorStudent[$iActorCount] = -2
        $iActorCount += 1
    EndIf
    If ForeignAssistant_IsVisible() Then
        $aActorDepthY[$iActorCount] = ForeignAssistant_GetDepthY()
        $aActorWorldX[$iActorCount] = ForeignAssistant_GetWorldX()
        $aActorStudent[$iActorCount] = -5
        $iActorCount += 1
    EndIf
    ; Eleve en retard en cours d'entree (US #711) : marcheur dessine hors de la
    ; passe des eleves assis (SEATED = False), intercale par profondeur.
    If LateStudent_IsEntranceVisible() Then
        $aActorDepthY[$iActorCount] = LateStudent_GetEntranceDepthY()
        $aActorWorldX[$iActorCount] = LateStudent_GetEntranceWorldX()
        $aActorStudent[$iActorCount] = LateStudent_GetEntranceStudent()
        $iActorCount += 1
    EndIf
    ; Objet lance reste au sol (US #745) : trie sur son bord bas, donc juste
    ; devant la table a laquelle il est colle.
    If ClassroomObject_IsOnGround() Then
        $aActorDepthY[$iActorCount] = ClassroomObject_GetDepthY()
        $aActorWorldX[$iActorCount] = ClassroomObject_GetWorldX()
        $aActorStudent[$iActorCount] = -6
        $iActorCount += 1
    EndIf
    ; Livreur une fois entre dans la salle (US #830) : dans le couloir il est
    ; dessine bien plus tot, derriere le mur (cf. Livreur_DrawCorridor).
    If Livreur_IsInRoom() Then
        $aActorDepthY[$iActorCount] = Livreur_GetDepthY()
        $aActorWorldX[$iActorCount] = Livreur_GetWorldX()
        $aActorStudent[$iActorCount] = -7
        $iActorCount += 1
    EndIf
    $aActorDepthY[$iActorCount] = Render_GetActiveRoomDeskGroupDepthY()
    $aActorWorldX[$iActorCount] = Render_GetActiveRoomDeskGroupWorldX()
    $aActorStudent[$iActorCount] = -3
    $iActorCount += 1
    If Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) = 0 Then
        $aActorDepthY[$iActorCount] = Render_GetRoom1GlobeGroupDepthY()
        $aActorWorldX[$iActorCount] = Render_GetRoom1GlobeGroupWorldX()
        $aActorStudent[$iActorCount] = -4
        $iActorCount += 1
    EndIf
    For $i = 0 To $iWalkerCount - 1
        Local $iWalkStudent = Int($g_aStudentWalkers[$i][$SWALK_STUDENT])
        If $iWalkStudent < 0 Or $iWalkStudent >= UBound($g_aStudents) Then
            ContinueLoop
        EndIf
        ; Debout a cote de sa chaise (issue #652) : trie sur l'ancre "assise"
        ; (avant le decalage visuel) plutot que la position debout reelle, sinon
        ; le decalage casse le tri par rapport a sa propre table.
        Local $iDepthAnchorY = $g_aStudents[$iWalkStudent][$STUDENT_WORLD_Y]
        Local $iDepthOffset = $STUDENT_WALK_DEPTH_OFFSET
        If Int($g_aStudentWalkers[$i][$SWALK_EXIT_MODE]) = $STUDENT_EXIT_MODE_STANDING Then
            $iDepthAnchorY = $g_aStudentWalkers[$i][$SWALK_STAND_ANCHOR_Y]
            ; Debout : passe DEVANT sa chaise (ordre chaise -> eleve, issue #707).
            $iDepthOffset = $STUDENT_WALK_STANDING_DEPTH_OFFSET
        EndIf
        $aActorDepthY[$iActorCount] = $iDepthAnchorY + $iDepthOffset
        $aActorWorldX[$iActorCount] = $g_aStudents[$iWalkStudent][$STUDENT_WORLD_X]
        $aActorStudent[$iActorCount] = $iWalkStudent
        $iActorCount += 1
    Next
    ; Tri par insertion (au plus une dizaine d'acteurs).
    For $i = 1 To $iActorCount - 1
        Local $fKeyDepth = $aActorDepthY[$i]
        Local $fKeyX = $aActorWorldX[$i]
        Local $iKeyStudent = $aActorStudent[$i]
        Local $j = $i - 1
        While $j >= 0 And Render_CompareDepth($aActorDepthY[$j], $aActorWorldX[$j], $fKeyDepth, $fKeyX) > 0
            $aActorDepthY[$j + 1] = $aActorDepthY[$j]
            $aActorWorldX[$j + 1] = $aActorWorldX[$j]
            $aActorStudent[$j + 1] = $aActorStudent[$j]
            $j -= 1
        WEnd
        $aActorDepthY[$j + 1] = $fKeyDepth
        $aActorWorldX[$j + 1] = $fKeyX
        $aActorStudent[$j + 1] = $iKeyStudent
    Next

    Local $iNextActor = 0
    Local $iTableAsset = Render_GetClassroomTableAsset()
    ; Cache de layout garanti frais par le Scene_EnsureTableLayoutCache ci-dessus :
    ; on lit directement $g_aTableDepthY/$g_aTableWorldX au lieu de repasser par les
    ; getters (Render_GetTableGroupDepthY / Scene_GetTableWorldX), qui rappellent
    ; chacun Scene_EnsureTableLayoutCache. A ~30 tables x plusieurs appels/table et
    ; un budget de 2 ms/frame (500 FPS cibles), cet overlay d'appels est mesurable.
    For $i = 0 To UBound($g_aTableOrder) - 1
        Local $iTableIndex = $g_aTableOrder[$i]
        While $iNextActor < $iActorCount And Render_CompareDepth($aActorDepthY[$iNextActor], $aActorWorldX[$iNextActor], $g_aTableDepthY[$iTableIndex], $g_aTableWorldX[$iTableIndex]) <= 0
            Render_DrawClassroomActor($aActorStudent[$iNextActor])
            $iNextActor += 1
        WEnd

        Render_DrawTableGroup($iTableIndex, $iTableAsset)
    Next

    While $iNextActor < $iActorCount
        Render_DrawClassroomActor($aActorStudent[$iNextActor])
        $iNextActor += 1
    WEnd
EndFunc

; Acteurs qui se trouvent dans le couloir (US #830). Tant qu'ils sont du cote
; couloir de la porte, James et le livreur sortent de leur couche habituelle
; (tri de profondeur de la classe pour James, couche du couloir pour le livreur)
; et sont dessines ici, a un seul et meme endroit du pipeline : c'est la
; POSITION DE CET APPEL qui regle leur z-order vis-a-vis du decor, aucun element
; de decor n'est redessine. Les deux ne se croisent pas dans le couloir en
; pratique, mais ils restent tries entre eux par profondeur.
Func Render_DrawSchoolCorridorActors()
    Local $bTeacher = Teacher_IsInCorridor()
    Local $bLivreur = Livreur_IsInCorridor()
    If Not $bTeacher And Not $bLivreur Then
        Return
    EndIf

    If $bTeacher And $bLivreur Then
        If Render_CompareDepth(Render_GetTeacherDepthY(), $g_tScene[$SCENE_PROF_X], _
                Livreur_GetDepthY(), Livreur_GetWorldX()) <= 0 Then
            Render_DrawTeacher()
            Livreur_DrawCorridor($g_tEngine[$ENGINE_LOGICAL_GFX])
        Else
            Livreur_DrawCorridor($g_tEngine[$ENGINE_LOGICAL_GFX])
            Render_DrawTeacher()
        EndIf
        Return
    EndIf

    If $bTeacher Then
        Render_DrawTeacher()
    Else
        Livreur_DrawCorridor($g_tEngine[$ENGINE_LOGICAL_GFX])
    EndIf
EndFunc

Func Render_DrawClassroomActor($iStudent)
    Switch $iStudent
        Case -7
            Livreur_Draw()
        Case -6
            ClassroomObject_Draw()
        Case -5
            ForeignAssistant_Draw()
        Case -4
            Render_DrawRoom1GlobeGroup()
        Case -3
            Render_DrawActiveRoomDeskGroup()
        Case -2
            AssistVisual_Draw()
        Case -1
            Render_DrawTeacher()
        Case Else
            Render_DrawWalkingStudent($iStudent)
    EndSwitch
EndFunc

; Alpha applique aux couches du composite d'un eleve marcheur le temps de son
; rendu (fondu de disparition a la porte, issue #638). Consomme par les draws
; bas niveau (Render_DrawStudentLayerToGraphics & co) puis remis a 1.0.
Global $g_fStudentWalkDrawAlpha = 1.0

; Grisage « vaincu » du marcheur en cours de rendu (US #912). Le HAUT du sprite
; recoit son assombrissement par ses attributs de dessin
; (Render_DrawStudentUpperSprite), mais le BAS est dessine couche par couche,
; hors composite : sans ce drapeau, un eleve battu qui marche garde des jambes
; et des pieds a pleine luminosite. Pose autour du seul dessin direct, jamais
; pendant la cuisson d'un composite (il y serait cuit).
Global $g_bStudentWalkDrawDefeated = False

; Direction du regard des eleves debout a l'arrivee en classe (issue #707) :
; True = tete flippee (regard a droite), False = orientation par defaut (gauche).
; Tous les eleves debout suivent cette meme valeur, changee simultanement par la
; cinematique (StudentArrival_SetHeadLookRight). Sans effet hors phase d'attente
; debout (StudentWalk_IsStanding).
Global $g_bStudentArrivalHeadLookRight = False

Func StudentArrival_SetHeadLookRight($bRight)
    $g_bStudentArrivalHeadLookRight = $bRight
EndFunc

; Attributs de fondu du marcheur en sortie de classe (issue #638) : alpha
; global, combinable a l'assombrissement "vaincu" du composite haut. Handle
; statique partage, matrice re-ecrite a chaque appel.
Func Render_ApplyStudentExitFadeAttributes($fAlpha, $bDefeated = False)
    Static $hAttributes = 0
    If $hAttributes = 0 Then
        $hAttributes = _GDIPlus_ImageAttributesCreate()
        If $hAttributes = 0 Then Return 0
    EndIf
    If $fAlpha < 0 Then
        $fAlpha = 0
    ElseIf $fAlpha > 1 Then
        $fAlpha = 1
    EndIf
    ; Meme facteur d'assombrissement que Render_CreateDefeatedStudentImageAttributes.
    Local $fBrightness = ($bDefeated ? 0.5 : 1.0)
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", $fBrightness, 1)
    DllStructSetData($tMatrix, "m", $fBrightness, 7)
    DllStructSetData($tMatrix, "m", $fBrightness, 13)
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    Return $hAttributes
EndFunc

; Eleve en deplacement (issue #583) : le bas du corps est dessine en direct
; (et non via le composite cache) pour animer les pieds a chaque frame
; (ASSET_STUDENT_FOOT, 6 frames, cf. Student_DrawCompositeLowerToGraphics
; quand $STUDENT_SEATED = False). Le haut reste servi par le composite cache
; (statique), barres de vie/ennui comprises.
Func Render_DrawWalkingStudent($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iScrX = Render_WorldToScreenX($g_aStudents[$iIndex][$STUDENT_WORLD_X])
    Local $iScrY = Render_WorldToScreenY($g_aStudents[$iIndex][$STUDENT_WORLD_Y])
    Local $bDefeated = Render_IsStudentDefeated($iIndex)

    ; Sortie de classe (issue #638) : fondu de disparition a la porte, et
    ; barres de vie/ennui masquees pour un eleve en train de quitter la salle.
    ; Le cours est fini : les vaincus se levent "degrise" et retrouvent leurs
    ; teintes d'origine (le grisage n'est qu'un attribut de dessin).
    Local $bExitRunner = StudentWalk_IsExitRunner($iIndex)
    If $bExitRunner Then $bDefeated = False
    $g_fStudentWalkDrawAlpha = StudentWalk_GetExitDrawAlpha($iIndex)
    ; Eleve en retard en cours d'entree (US #711) : fondu d'apparition pilote par
    ; l'automate d'entree, jamais grise (il n'est pas battu).
    If LateStudent_IsEntranceActor($iIndex) Then
        $g_fStudentWalkDrawAlpha = LateStudent_GetEntranceAlpha()
        $bDefeated = False
    EndIf

    ; Etat "Invisible" (id 9, issue #658) : deplacement furtif, le corps anime
    ; en direct (pieds) doit rester translucide comme le reste du sprite.
    If Render_IsStudentInvisible($iIndex) Then
        $g_fStudentWalkDrawAlpha *= (0x80 / 255)
    EndIf

    ; Ombre au sol (issue #690) : dessinee hors du miroir de flip, centree sur le
    ; bas du composite, avec le meme alpha que le sprite (fondu de sortie / furtif).
    Render_DrawCharacterShadow($hGraphics, _
            $iScrX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT + $STUDENT_OMBRE_OFFSET_X) + Int(Render_ScaledSize($STUDENT_COMPOSITE_WIDTH) / 2), _
            $iScrY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP + $STUDENT_OMBRE_OFFSET_Y) + Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT), _
            $g_fStudentWalkDrawAlpha)

    ; Attente debout a l'arrivee (issue #707) : le corps (bas + bras) ne bouge
    ; pas, seule la tete (tete, yeux, bouche, cheveux) pivote, tous les eleves
    ; ensemble ($g_bStudentArrivalHeadLookRight). Chemin dedie car le flip ne
    ; porte que sur le groupe tete, mirore autour de son propre centre.
    If StudentWalk_IsStanding($iIndex) Then
        ; Battu (US #912) : tout le sprite est dessine couche par couche ici, le
        ; grisage passe donc par le drapeau et non par des attributs d'appelant.
        $g_bStudentWalkDrawDefeated = $bDefeated
        Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, $iScrX, $iScrY)
        ; Exclusion (US #727) : l'eleve exclu detache garde le layering de l'assise
        ; (bas derriere le bureau, haut devant) -- on reintercale le plateau de sa
        ; table entre son bas et son haut, y compris pendant son saut en arriere.
        If ExclusionCutscene_IsDeskInterleaveStudent($iIndex) Then
            ExclusionCutscene_DrawSeatDeskOver($iIndex)
        EndIf
        ; Eleve KO (US #858) : ses bras ont deja ete dessines avec le bas du
        ; sprite, ne pas les repasser ici.
        If Not Student_IsKo($iIndex) Then
            Student_DrawUpperArmsToGraphics($hGraphics, $iIndex, $iScrX, $iScrY)
        EndIf

        If $g_bStudentArrivalHeadLookRight Then
            Student_DrawUpperHeadGroupMirroredToGraphics($hGraphics, $iIndex, $iScrX, $iScrY)
        Else
            Student_DrawUpperHeadGroupToGraphics($hGraphics, $iIndex, $iScrX, $iScrY)
        EndIf

        $g_fStudentWalkDrawAlpha = 1.0
        $g_bStudentWalkDrawDefeated = False
        If Not $bExitRunner Then
            Render_DrawStudentBars($iIndex, $iScrX + Render_ScaledSize(6), $iScrY - Render_ScaledSize(5))
        EndIf
        Return
    EndIf

    ; Marche vers la droite (issue #583) : sprite complet (bas anime + haut)
    ; mirore horizontalement autour du centre du composite, meme patron que
    ; Render_DrawStudentOverlaySpriteToGraphics. Les barres de vie/ennui sont
    ; des jauges d'UI : dessinees hors transform, elles ne sont jamais flippees.
    Local $bFlip = StudentWalk_IsFacingRight($iIndex)
    If LateStudent_IsEntranceActor($iIndex) Then $bFlip = LateStudent_IsEntranceFacingRight()
    If $bFlip Then
        Local $iDrawX = $iScrX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
        Local $iMirrorTranslateX = ($iDrawX * 2) + Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    EndIf

    ; Le bas est dessine couche par couche : son grisage « vaincu » passe par le
    ; drapeau (US #912). Il est rendu AVANT le haut, qui recuit les composites --
    ; l'assombrissement ne doit jamais etre cuit dans un cache.
    $g_bStudentWalkDrawDefeated = $bDefeated
    Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, $iScrX, $iScrY)
    $g_bStudentWalkDrawDefeated = False
    Render_DrawStudentUpperSprite($iIndex, $iScrX, $iScrY, $bDefeated)

    If $bFlip Then
        ; Defait le miroir par son inverse exact (et non ResetTransform) pour ne pas
        ; ecraser un transform exterieur comme le shake de scene (#703) : sans ca, les
        ; entites dessinees apres cet eleve perdaient le shake, et le HUD en heritait.
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
        _GDIPlus_GraphicsTranslateTransform($hGraphics, -$iMirrorTranslateX, 0)
    EndIf

    $g_fStudentWalkDrawAlpha = 1.0

    If Not $bExitRunner Then
        Render_DrawStudentBars($iIndex, $iScrX + Render_ScaledSize(6), $iScrY - Render_ScaledSize(5))
    EndIf
EndFunc

Func Render_CompareDepth($iDepthYA, $iWorldXA, $iDepthYB, $iWorldXB)
    If $iDepthYA < $iDepthYB Then
        Return -1
    ElseIf $iDepthYA > $iDepthYB Then
        Return 1
    EndIf

    If $iWorldXA < $iWorldXB Then
        Return -1
    ElseIf $iWorldXA > $iWorldXB Then
        Return 1
    EndIf

    Return 0
EndFunc

Func Render_GetClassroomTableAsset()
    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            Return $ASSET_TABLE_2
        Case 2
            Return $ASSET_TABLE_3
        Case Else
            Return $ASSET_TABLE_1
    EndSwitch
EndFunc

Func Render_GetTableGroupDepthY($iTableIndex)
    Scene_EnsureTableLayoutCache()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableDepthY) Then
        Return 0
    EndIf
    Return $g_aTableDepthY[$iTableIndex]
EndFunc

; --- Cache composite par groupe de table (issue #226) -----------------------
; Chaque groupe (chaise + bas eleve + plateau + sac + haut eleve + barres)
; est pre-compose dans un bitmap PARGB et invalide uniquement quand son etat
; visuel change : le rendu par frame se reduit a un DrawImage par table.
; Les composites sont invariants par deplacement de camera : WorldToScreen
; est lineaire (world - cameraSnap) * scale et les positions monde des
; tables et des eleves assis sont entieres.
Global $g_aTableGroupBitmap[0]
Global $g_aTableGroupGraphics[0]
Global $g_aTableGroupOffsetX[0]
Global $g_aTableGroupOffsetY[0]
Global $g_aTableGroupWidth[0]
Global $g_aTableGroupHeight[0]
Global Enum _
        $TABLE_GROUP_STATE_ASSET = 0, _
        $TABLE_GROUP_STATE_OCCUPANT, _
        $TABLE_GROUP_STATE_DEFEATED, _
        $TABLE_GROUP_STATE_GLOW, _
        $TABLE_GROUP_STATE_BARS_HP, _
        $TABLE_GROUP_STATE_BARS_BOREDOM, _
        $TABLE_GROUP_STATE_BARS_PACKED, _
        $TABLE_GROUP_STATE_VISUAL_VERSION, _
        $TABLE_GROUP_STATE_STUDENT_VERSION, _
        $TABLE_GROUP_STATE_BAG, _
        $TABLE_GROUP_STATE_MAX
Global $g_aTableGroupState[0][$TABLE_GROUP_STATE_MAX]
; Incremente a chaque rebuild GLOBAL des composites eleves (destruction/
; reconstruction de tout le cache) : protege les composites de table contre la
; reutilisation d'une adresse de bitmap par GDI+ apres dispose.
Global $g_iStudentVisualVersion = 0
; Version PAR ELEVE (issue #737) : un changement de bouche ou de pose de bras
; d'UN eleve (US #729/#733) incrementait le compteur global, ce qui salissait
; les ~24 composites de table. Pire, le bump se produit DANS la boucle de dessin
; des tables : celles deja dessinees cette frame etaient re-salies et
; reconstruites a la frame suivante — jusqu'a deux vagues de 24 reconstructions
; pour une seule bouche, et un a-coup net en fin de tour quand plusieurs eleves
; franchissent un seuil d'ennui ensemble.
; La cle de cache d'une table combine desormais la version globale et celle de
; son seul occupant.
Global $g_aStudentVisualVersion[0]

Func Render_BumpStudentVisualVersion()
    $g_iStudentVisualVersion += 1
EndFunc

; Perime le seul eleve $iIndex. Le tableau est dimensionne paresseusement : il
; suit $g_aStudents, dont la taille ne change qu'entre deux cours.
Func Render_BumpStudentVisualVersionFor($iIndex)
    If $iIndex < 0 Then
        Return
    EndIf
    If $iIndex >= UBound($g_aStudentVisualVersion) Then
        ReDim $g_aStudentVisualVersion[$iIndex + 1]
    EndIf
    $g_aStudentVisualVersion[$iIndex] += 1
EndFunc

Func Render_GetStudentVisualVersion($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentVisualVersion) Then
        Return 0
    EndIf
    Return $g_aStudentVisualVersion[$iIndex]
EndFunc

Func Render_DisposeTableGroupCaches()
    For $i = 0 To UBound($g_aTableGroupBitmap) - 1
        If $g_aTableGroupGraphics[$i] <> 0 Then
            _GDIPlus_GraphicsDispose($g_aTableGroupGraphics[$i])
        EndIf
        If $g_aTableGroupBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aTableGroupBitmap[$i])
        EndIf
    Next
    ReDim $g_aTableGroupBitmap[0]
    ReDim $g_aTableGroupGraphics[0]
    ReDim $g_aTableGroupOffsetX[0]
    ReDim $g_aTableGroupOffsetY[0]
    ReDim $g_aTableGroupWidth[0]
    ReDim $g_aTableGroupHeight[0]
    ReDim $g_aTableGroupState[0][$TABLE_GROUP_STATE_MAX]
EndFunc

Func Render_EnsureTableGroupCacheArrays()
    Local $iCount = UBound($g_aTables)
    If UBound($g_aTableGroupBitmap) = $iCount Then
        Return
    EndIf

    Render_DisposeTableGroupCaches()
    ReDim $g_aTableGroupBitmap[$iCount]
    ReDim $g_aTableGroupGraphics[$iCount]
    ReDim $g_aTableGroupOffsetX[$iCount]
    ReDim $g_aTableGroupOffsetY[$iCount]
    ReDim $g_aTableGroupWidth[$iCount]
    ReDim $g_aTableGroupHeight[$iCount]
    ReDim $g_aTableGroupState[$iCount][$TABLE_GROUP_STATE_MAX]
    For $i = 0 To $iCount - 1
        $g_aTableGroupBitmap[$i] = 0
        $g_aTableGroupGraphics[$i] = 0
    Next
EndFunc

; Reproduit la priorite de Render_DrawStudentGlow : actif > survol > selectionnable.
; Predicats deplies (issue #737) : Student_ShouldGlow et
; Student_ShouldShowSelectableGlow appelaient CHACUN State_IsStudentActive, qui
; enchaine lui-meme Student_IsLate + Student_IsExcluded + Student_IsAtToilet.
; Appelee une fois par table et par frame, cette fonction coutait donc ~8 appels
; redondants x 24 tables. Resultat identique, un seul test d'activite.
Func Render_GetStudentGlowKind($iIndex)
    If $iIndex < 0 Then
        Return 0
    EndIf

    ; Glow magenta de « Concentration » (US #796) : il prime sur les trois
    ; autres, le temps de la sequence. Il clignote, donc la valeur rendue ici
    ; alterne entre 4 et le glow habituel -- c'est ce qui salit le composite de
    ; la table a chaque changement d'etat, et rien d'autre.
    If Concentration_IsStudentGlowing($iIndex) Then
        Return 4
    EndIf

    ; Glow jaune du nouveau chouchou (US #904) : meme mecanique, et les deux
    ; sequences ne peuvent pas se chevaucher (« Concentration » est une attaque,
    ; designer un chouchou est une action gratuite jouee seule).
    If PetSelect_IsStudentGlowing($iIndex) Then
        Return 5
    EndIf

    Local $bInGlowArray = ($iIndex < UBound($g_aStudentGlowActive))
    If $bInGlowArray And $g_aStudentGlowActive[$iIndex] Then
        Return 1
    EndIf
    If Not State_IsStudentActive($iIndex) Then
        Return 0
    EndIf
    If Not Scene_IsStudentSelectionMode() Then
        Return 0
    EndIf
    ; Eleve survole en mode selection : glow de survol (et non selectionnable).
    If $iIndex = $g_tEngine[$ENGINE_HOVER_STUDENT] Then
        Return ($bInGlowArray ? 2 : 0)
    EndIf
    If $iIndex >= UBound($g_aStudents) Then
        Return 0
    EndIf
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_NONE Then
        Return 0
    EndIf
    Return 3
EndFunc

Func Render_ExpandTableGroupBounds(ByRef $iMinX, ByRef $iMinY, ByRef $iMaxX, ByRef $iMaxY, $iX1, $iY1, $iX2, $iY2)
    If $iX1 < $iMinX Then $iMinX = $iX1
    If $iY1 < $iMinY Then $iMinY = $iY1
    If $iX2 > $iMaxX Then $iMaxX = $iX2
    If $iY2 > $iMaxY Then $iMaxY = $iY2
EndFunc

; Dessin direct du groupe (sequence historique), utilise pour remplir le
; composite et comme repli si la creation du bitmap echoue.
; $iStudentOffsetY : decalage vertical (px ecran) applique au SEUL corps de
; l'eleve, chaise/plateau/sac restant en place -- c'est le hop de la reaction a
; « Enseigner » (US #785). Laisse a 0 par le remplissage du composite : le
; decalage ne doit jamais y etre cuit.
Func Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent = -1, _
        $iStudentOffsetY = 0, $iStudentOffsetX = 0)
    Local $iX = Scene_GetTableWorldX($iTableIndex)
    Local $iY = Scene_GetTableWorldY($iTableIndex)
    Local $iScrX = 0, $iScrY = 0
    If $iStudentIndex >= 0 Then
        $iScrX = Render_WorldToScreenX($g_aStudents[$iStudentIndex][$STUDENT_WORLD_X]) + $iStudentOffsetX
        $iScrY = Render_WorldToScreenY($g_aStudents[$iStudentIndex][$STUDENT_WORLD_Y]) + $iStudentOffsetY
    EndIf

    ; Deplacement de table (« Déménageur », US #775) : la chaise disparait le
    ; temps de la glisse et reapparait a la nouvelle place a l'arrivee.
    If Not MoveTableAnim_IsMovingTable($iTableIndex) Then
        Render_DrawAssetWorldToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $ASSET_CHAIR_FLIP, $iX + 11, $iY - 7)
    EndIf
    If $iStudentIndex >= 0 Then
        Render_DrawStudentLower($iStudentIndex, $iScrX, $iScrY, $bDefeated)
    EndIf

    ; Exclusion (US #727) : la table de l'eleve exclu detache ne dessine pas son
    ; plateau ici -- il est redessine une seule fois dans la passe acteur (entre
    ; le bas et le haut du corps) pour eviter le double plateau semi-transparent.
    If Not ExclusionCutscene_IsSeatTable($iTableIndex) Then
        Render_DrawTableTopForStudent($g_tEngine[$ENGINE_LOGICAL_GFX], $iTableAsset, $iX, $iY - 1, $iStudentIndex, $bDefeated)
    EndIf
    ; Sac : dessine pour l'occupant assis, MAIS aussi pour un eleve exclu parti
    ; (US #711/#727 : le cartable reste a sa place). Decouple du corps ($iBagStudent).
    If $iBagStudent >= 0 Then
        Render_DrawStudentBagToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX + 17, $iY + 9, $iBagStudent)
    EndIf
    If $iStudentIndex >= 0 Then
        Render_DrawStudentUpper($iStudentIndex, $iScrX, $iScrY, $bDefeated)
    EndIf
EndFunc

Func Render_RebuildTableGroupComposite($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent = -1)
    Local $iScale = $WORLD_RENDER_SCALE
    Local $iTableX = Scene_GetTableWorldX($iTableIndex)
    Local $iTableY = Scene_GetTableWorldY($iTableIndex)

    ; Bounding box en pixels ecran, relative a l'origine ecran de la table.
    ; Chaise a (+11, -7).
    Local $iMinX = 11 * $iScale
    Local $iMinY = -7 * $iScale
    Local $iMaxX = (11 + Render_GetAssetWidth($ASSET_CHAIR_FLIP)) * $iScale
    Local $iMaxY = (-7 + Render_GetAssetHeight($ASSET_CHAIR_FLIP)) * $iScale
    ; Plateau a (0, -1).
    Render_ExpandTableGroupBounds($iMinX, $iMinY, $iMaxX, $iMaxY, 0, -1 * $iScale, _
            Render_GetAssetWidth($iTableAsset) * $iScale, (-1 + Render_GetAssetHeight($iTableAsset)) * $iScale)

    ; Sac a (+17, +9) : present pour l'assis comme pour l'exclu parti ($iBagStudent).
    If $iBagStudent >= 0 Then
        Local $iBagAsset = Render_GetStudentBagAsset($iBagStudent)
        Render_ExpandTableGroupBounds($iMinX, $iMinY, $iMaxX, $iMaxY, 17 * $iScale, 9 * $iScale, _
                (17 + Render_GetAssetWidth($iBagAsset)) * $iScale, (9 + Render_GetAssetHeight($iBagAsset)) * $iScale)
    EndIf

    If $iStudentIndex >= 0 Then
        ; Boite du composite eleve, elargie de la plus grande marge de glow.
        Local $iStudentRelX = (Int($g_aStudents[$iStudentIndex][$STUDENT_WORLD_X]) - $iTableX) * $iScale
        Local $iStudentRelY = (Int($g_aStudents[$iStudentIndex][$STUDENT_WORLD_Y]) - $iTableY) * $iScale
        Local $iCompX = $iStudentRelX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
        Local $iCompY = $iStudentRelY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
        Local $iCompW = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
        Local $iCompH = Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT)
        Local $iGlowSrcW = $g_iStudentGlowBitmapW
        If $g_iStudentActiveGlowBitmapW > $iGlowSrcW Then $iGlowSrcW = $g_iStudentActiveGlowBitmapW
        If $g_iStudentSelectableGlowBitmapW > $iGlowSrcW Then $iGlowSrcW = $g_iStudentSelectableGlowBitmapW
        Local $iGlowSrcH = $g_iStudentGlowBitmapH
        If $g_iStudentActiveGlowBitmapH > $iGlowSrcH Then $iGlowSrcH = $g_iStudentActiveGlowBitmapH
        If $g_iStudentSelectableGlowBitmapH > $iGlowSrcH Then $iGlowSrcH = $g_iStudentSelectableGlowBitmapH
        Local $iGlowMarginX = Int((Render_ScaledSize($iGlowSrcW) - $iCompW) / 2) + 1
        Local $iGlowMarginY = Int((Render_ScaledSize($iGlowSrcH) - $iCompH) / 2) + 1
        If $iGlowMarginX < 0 Then $iGlowMarginX = 0
        If $iGlowMarginY < 0 Then $iGlowMarginY = 0
        Render_ExpandTableGroupBounds($iMinX, $iMinY, $iMaxX, $iMaxY, $iCompX - $iGlowMarginX, $iCompY - $iGlowMarginY, _
                $iCompX + $iCompW + $iGlowMarginX, $iCompY + $iCompH + $iGlowMarginY)

        ; Barres de vie/ennui (deja en pixels ecran), dessinees par
        ; Render_DrawStudentUpper a (eleve + 6*scale - offsetX, eleve - 5*scale).
        If $iStudentIndex < UBound($g_aStudentBarsBitmap) And $g_aStudentBarsBitmap[$iStudentIndex] <> 0 Then
            Local $iBarsX = $iStudentRelX + Render_ScaledSize(6) - $g_aStudentBarsOffsetX[$iStudentIndex]
            Local $iBarsY = $iStudentRelY - Render_ScaledSize(5)
            Render_ExpandTableGroupBounds($iMinX, $iMinY, $iMaxX, $iMaxY, $iBarsX, $iBarsY, _
                    $iBarsX + $g_aStudentBarsWidth[$iStudentIndex], $iBarsY + $g_aStudentBarsHeight[$iStudentIndex])
        EndIf
    EndIf

    ; Marge de securite contre les arrondis.
    $iMinX -= 2
    $iMinY -= 2
    $iMaxX += 2
    $iMaxY += 2

    Local $iWidth = $iMaxX - $iMinX
    Local $iHeight = $iMaxY - $iMinY
    If $iWidth < 1 Or $iHeight < 1 Then
        Return False
    EndIf

    If $g_aTableGroupBitmap[$iTableIndex] <> 0 And _
            ($g_aTableGroupWidth[$iTableIndex] <> $iWidth Or $g_aTableGroupHeight[$iTableIndex] <> $iHeight) Then
        If $g_aTableGroupGraphics[$iTableIndex] <> 0 Then
            _GDIPlus_GraphicsDispose($g_aTableGroupGraphics[$iTableIndex])
            $g_aTableGroupGraphics[$iTableIndex] = 0
        EndIf
        _GDIPlus_BitmapDispose($g_aTableGroupBitmap[$iTableIndex])
        $g_aTableGroupBitmap[$iTableIndex] = 0
    EndIf

    If $g_aTableGroupBitmap[$iTableIndex] = 0 Then
        $g_aTableGroupBitmap[$iTableIndex] = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32PARGB)
        If $g_aTableGroupBitmap[$iTableIndex] = 0 Then
            Return False
        EndIf
        $g_aTableGroupGraphics[$iTableIndex] = _GDIPlus_ImageGetGraphicsContext($g_aTableGroupBitmap[$iTableIndex])
        If $g_aTableGroupGraphics[$iTableIndex] = 0 Then
            _GDIPlus_BitmapDispose($g_aTableGroupBitmap[$iTableIndex])
            $g_aTableGroupBitmap[$iTableIndex] = 0
            Return False
        EndIf
        _GDIPlus_GraphicsSetInterpolationMode($g_aTableGroupGraphics[$iTableIndex], 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($g_aTableGroupGraphics[$iTableIndex], 2)
        _GDIPlus_GraphicsSetSmoothingMode($g_aTableGroupGraphics[$iTableIndex], 0)
        $g_aTableGroupWidth[$iTableIndex] = $iWidth
        $g_aTableGroupHeight[$iTableIndex] = $iHeight
    EndIf

    Local $hGfx = $g_aTableGroupGraphics[$iTableIndex]
    _GDIPlus_GraphicsClear($hGfx, 0x00000000)

    ; Rejoue la sequence de dessin historique en remappant les coordonnees
    ; ecran courantes vers le bitmap via une translation, culling desactive
    ; (le groupe peut etre hors ecran au moment du rebuild).
    Local $iOriginScreenX = Render_WorldToScreenX($iTableX) + $iMinX
    Local $iOriginScreenY = Render_WorldToScreenY($iTableY) + $iMinY
    Local $hPrevGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hGfx
    $g_bRenderSkipWorldCulling = True
    _GDIPlus_GraphicsTranslateTransform($hGfx, -$iOriginScreenX, -$iOriginScreenY)
    Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent)
    _GDIPlus_GraphicsResetTransform($hGfx)
    $g_bRenderSkipWorldCulling = False
    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hPrevGfx

    $g_aTableGroupOffsetX[$iTableIndex] = $iMinX
    $g_aTableGroupOffsetY[$iTableIndex] = $iMinY
    Return True
EndFunc

Func Render_DrawTableGroup($iTableIndex, $iTableAsset)
    ; Exclusion (US #727) : la table de l'eleve exclu detache est rendue en direct
    ; (hors cache) et sans son plateau (chaise seule) ; le plateau est redessine
    ; une fois dans la passe acteur. Bypass le cache pour ne pas y figer un
    ; composite sans plateau qui resservirait apres la cinematique.
    If ExclusionCutscene_IsSeatTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, -1, False)
        Return
    EndIf

    Local $iOccupant = $g_aTables[$iTableIndex][$TABLE_OCCUPANT]
    Local $iStudentIndex = $iOccupant
    ; Eleve en deplacement (issue #583) : il est dessine comme acteur mobile
    ; par Render_DrawDepthSortedClassroom, sa table est rendue vide. La cle
    ; d'etat du cache voit -1 -> rebuild aux deux transitions.
    If $iStudentIndex >= 0 And $iStudentIndex < UBound($g_aStudents) And Not $g_aStudents[$iStudentIndex][$STUDENT_SEATED] Then
        $iStudentIndex = -1
    EndIf
    Local $bDefeated = Render_IsStudentDefeated($iStudentIndex)

    ; Sac : l'occupant assis, OU un eleve exclu parti (US #711/#727 : son cartable
    ; reste a sa place meme s'il n'est plus dessine). Cle de cache dediee (un siege
    ; vide et un siege d'exclu ont tous deux $iStudentIndex = -1, mais un sac different).
    Local $iBagStudent = -1
    If $iStudentIndex >= 0 Then
        $iBagStudent = $iStudentIndex
    ElseIf $iOccupant >= 0 And $iOccupant < UBound($g_aStudents) And (Student_IsExcluded($iOccupant) Or Student_IsAtToilet($iOccupant)) Then
        $iBagStudent = $iOccupant
    EndIf

    ; Deplacement de table (« Déménageur », US #775) : rendue en direct (hors
    ; cache) et sans sa chaise pendant la glisse. Bypass du cache pour ne pas y
    ; figer un composite sans chaise qui resservirait apres l'animation.
    If MoveTableAnim_IsMovingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent)
        Return
    EndIf

    ; Reaction a « Enseigner » (US #785) : l'eleve assis est cuit dans le
    ; composite de sa table, on la sort donc du cache le temps de son hop (une
    ; seule table a la fois, la sequence etant jouee eleve par eleve).
    If TeachAttack_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                TeachAttack_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Rappel a l'ordre » (US #802) : meme echappatoire, mais le hop a
    ; ici une composante horizontale (l'eleve recule) et plusieurs tables peuvent
    ; sauter en meme temps (cible = table entiere).
    Local $iRecallHopDx = 0
    Local $iRecallHopDy = 0
    If OrderRecall_GetTableHopOffset($iTableIndex, $iRecallHopDx, $iRecallHopDy) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                $iRecallHopDy, $iRecallHopDx)
        Return
    EndIf

    ; Reaction a « Interroger » (US #804) : meme echappatoire, hop strictement
    ; vertical d'un seul eleve (les trois ids visent une cible unique).
    If QuestionAttack_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                QuestionAttack_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Punition generale » (US #806) : meme echappatoire, hop vertical,
    ; mais toute la classe y passe -- les eleves partent en decale et plusieurs
    ; tables sont donc hors cache en meme temps.
    If GeneralPunishment_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                GeneralPunishment_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Coup de pouce » (US #840) : meme echappatoire, hop vertical d'un
    ; seul eleve (l'id vise une cible unique).
    If HelpingHand_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                HelpingHand_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Reflechis un peu ! » (US #862) : meme echappatoire, hop vertical
    ; d'un seul eleve (l'id vise une cible unique).
    If Think_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                Think_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Exercice » (US #878) : meme echappatoire, hop vertical, toute la
    ; classe -- les departs etant tires dans une meme fenetre, plusieurs tables sont
    ; hors cache en meme temps. Ne concerne QUE le sursaut : l'ecriture qui suit est
    ; une pose de composite comme une autre, elle reste dans le cache.
    If Exercise_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                Exercise_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Explication apaisante » (US #883) : meme echappatoire, hop
    ; vertical d'un seul eleve (l'id vise une cible unique).
    If Soothing_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                Soothing_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Hypnotisme » (US #891) : meme echappatoire, hop vertical d'un
    ; seul eleve (l'id vise une cible unique).
    If Hypnosis_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                Hypnosis_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction au choix d'un chouchou (US #904) : meme echappatoire, hop vertical
    ; d'un seul eleve (il n'y a qu'un chouchou a la fois).
    If PetSelect_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                PetSelect_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    ; Reaction a « Question vicieuse » (US #893) : meme echappatoire, mais deux
    ; mouvements successifs d'un seul eleve (l'id vise une cible unique) -- le hop
    ; vertical de la question, puis le tremblement horizontal de la reflexion.
    Local $iTrickDx = 0
    Local $iTrickDy = 0
    If TrickQuestion_GetTableMoveOffset($iTableIndex, $iTrickDx, $iTrickDy) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                $iTrickDy, $iTrickDx)
        Return
    EndIf

    ; Reaction a « Fusil hypodermique » (US #940) : meme echappatoire, deux
    ; mouvements successifs -- le hop vertical de TOUTE la classe quand James
    ; braque le fusil (plusieurs tables hors cache en meme temps, les departs
    ; etant tires dans une meme fenetre), puis le recul de la SEULE cible sous les
    ; deux tirs, qui a lui une composante horizontale.
    Local $iHypoGunDx = 0
    Local $iHypoGunDy = 0
    If HypoGun_GetTableMoveOffset($iTableIndex, $iHypoGunDx, $iHypoGunDy) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                $iHypoGunDy, $iHypoGunDx)
        Return
    EndIf

    ; Reaction a « Sonnerie » (US #942) : meme echappatoire, hop vertical, toute la
    ; classe -- les departs etant tires dans une meme fenetre, plusieurs tables sont
    ; hors cache en meme temps. Seule vague de l'epic a emporter les eleves BATTUS :
    ; le dessin direct sait deja les rendre, il recoit leur etat de defaite.
    If Sonnerie_IsHoppingTable($iTableIndex) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent, _
                Sonnerie_GetTableHopOffsetY($iTableIndex))
        Return
    EndIf

    Render_EnsureTableGroupCacheArrays()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableGroupBitmap) Then
        Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent)
        Return
    EndIf

    Local $iGlowKind = 0
    Local $iBarsHp = 0
    Local $iBarsBoredom = 0
    Local $iBarsPacked = 0
    Local $iStudentVersion = 0
    If $iStudentIndex >= 0 Then
        Student_EnsureBarsBitmap($iStudentIndex)
        ; Bouche et pose de bras liees a l'etat de jeu (US #729, #733) : refaites
        ; avant le test de fraicheur ci-dessous, qui les voit via la version de
        ; CET eleve (issue #737 : un bump global salissait toutes les tables).
        ; Le bas passe en premier (US #858, cf. Student_EnsureCompositeLower).
        Student_EnsureCompositeLower($iStudentIndex)
        Student_EnsureCompositeUpper($iStudentIndex)
        $iStudentVersion = Render_GetStudentVisualVersion($iStudentIndex)
        $iGlowKind = Render_GetStudentGlowKind($iStudentIndex)
        If $iStudentIndex < UBound($g_aStudentBarsHp) Then
            $iBarsHp = Int($g_aStudentBarsHp[$iStudentIndex])
            $iBarsBoredom = Int($g_aStudentBarsBoredom[$iStudentIndex])
            $iBarsPacked = Int($g_aStudentBarsStatePacked[$iStudentIndex])
        EndIf
    EndIf

    Local $bDirty = ($g_aTableGroupBitmap[$iTableIndex] = 0)
    If Not $bDirty Then
        $bDirty = ($g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_ASSET] <> $iTableAsset Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_OCCUPANT] <> $iStudentIndex Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_DEFEATED] <> Int($bDefeated) Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_GLOW] <> $iGlowKind Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BARS_HP] <> $iBarsHp Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BARS_BOREDOM] <> $iBarsBoredom Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BARS_PACKED] <> $iBarsPacked Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BAG] <> $iBagStudent Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_STUDENT_VERSION] <> $iStudentVersion Or _
                $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_VISUAL_VERSION] <> $g_iStudentVisualVersion)
    EndIf

    If $bDirty Then
        If Not Render_RebuildTableGroupComposite($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent) Then
            Render_DrawTableGroupDirect($iTableIndex, $iTableAsset, $iStudentIndex, $bDefeated, $iBagStudent)
            Return
        EndIf
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_ASSET] = $iTableAsset
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BAG] = $iBagStudent
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_OCCUPANT] = $iStudentIndex
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_DEFEATED] = Int($bDefeated)
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_GLOW] = $iGlowKind
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BARS_HP] = $iBarsHp
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BARS_BOREDOM] = $iBarsBoredom
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_BARS_PACKED] = $iBarsPacked
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_STUDENT_VERSION] = $iStudentVersion
        $g_aTableGroupState[$iTableIndex][$TABLE_GROUP_STATE_VISUAL_VERSION] = $g_iStudentVisualVersion
    EndIf

    ; Position monde lue directement dans le cache de layout (deja garanti frais par
    ; Render_DrawDepthSortedClassroom, unique appelant) plutot que via les getters.
    Local $iDrawX = Render_WorldToScreenX($g_aTableWorldX[$iTableIndex]) + $g_aTableGroupOffsetX[$iTableIndex]
    Local $iDrawY = Render_WorldToScreenY($g_aTableWorldY[$iTableIndex]) + $g_aTableGroupOffsetY[$iTableIndex]
    If $iDrawX + $g_aTableGroupWidth[$iTableIndex] < 0 Or $iDrawY + $g_aTableGroupHeight[$iTableIndex] < 0 Then
        Return
    EndIf
    If $iDrawX > $g_tEngine[$ENGINE_LOGICAL_WIDTH] Or $iDrawY > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aTableGroupBitmap[$iTableIndex], $iDrawX, $iDrawY)
EndFunc

Func Render_DrawChairs()
    Render_DrawChairsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawChairsToGraphics($hGraphics)
    For $i = 0 To UBound($g_aTables) - 1
        Local $iX = Scene_GetTableWorldX($i)
        Local $iY = Scene_GetTableWorldY($i)

        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iX + 11, $iY - 7)
    Next
EndFunc

Func Render_DrawTablesTop()
    Render_DrawTablesTopToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawTablesTopToGraphics($hGraphics)
    Local $iTableAsset = Render_GetClassroomTableAsset()

    For $i = 0 To UBound($g_aTables) - 1
        Local $iX = Scene_GetTableWorldX($i)
        Local $iY = Scene_GetTableWorldY($i)
        Local $iStudentIndex = $g_aTables[$i][$TABLE_OCCUPANT]

        Render_DrawTableTopForStudent($hGraphics, $iTableAsset, $iX, $iY - 1, $iStudentIndex, Render_IsStudentDefeated($iStudentIndex))
        If $iStudentIndex >= 0 Then
            Render_DrawStudentBagToGraphics($hGraphics, $iX + 15, $iY + 11, $iStudentIndex)
        EndIf
    Next
EndFunc

Func Render_IsStudentDefeated($iStudentIndex)
    If $iStudentIndex < 0 Or $iStudentIndex >= UBound($g_aStudents) Then
        Return False
    EndIf

    Return Not State_IsStudentActive($iStudentIndex)
EndFunc

; Etat "Invisible" (id 9, issue #658).
Func Render_IsStudentInvisible($iStudentIndex)
    If $iStudentIndex < 0 Or $iStudentIndex >= UBound($g_aStudents) Then
        Return False
    EndIf

    Return (State_FindActiveStateIndex($iStudentIndex, 9) >= 0)
EndFunc

; Nuage de fumee (issue #658) quand un eleve redevient visible (fin de l'etat
; Invisible), centre sur son sprite. Reutilise le systeme de particules deja
; en place pour la teleportation en pyjama de James (cf. Home_SpawnPyjamaSmoke).
Func Student_SpawnReappearSmoke($iStudentId)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $iScrX = Render_WorldToScreenX($g_aStudents[$iStudentId][$STUDENT_WORLD_X])
    Local $iScrY = Render_WorldToScreenY($g_aStudents[$iStudentId][$STUDENT_WORLD_Y])
    Local $iCenterX = $iScrX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT) + Int(Render_ScaledSize($STUDENT_COMPOSITE_WIDTH) / 2)
    Local $iCenterY = $iScrY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP) + Int(Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT) / 2)
    Particles_SpawnSmokePuff($iCenterX, $iCenterY)
EndFunc

Func Render_CreateDefeatedStudentImageAttributes()
    Static $hAttributes = 0
    If $hAttributes = 0 Then
        $hAttributes = Render_CreateBrightnessImageAttributes(0.5, 1)
    EndIf
    Return $hAttributes
EndFunc

; Etat "Invisible" (id 9, issue #658) : alpha fixe 0x80/255, sans assombrissement.
Func Render_CreateInvisibleStudentImageAttributes()
    Static $hAttributes = 0
    If $hAttributes = 0 Then
        $hAttributes = Render_CreateBrightnessImageAttributes(1, 0x80 / 255)
    EndIf
    Return $hAttributes
EndFunc

Func Render_DrawAssetWorldToGraphicsWithAttributes($hGraphics, $iAsset, $iWorldX, $iWorldY, $hAttributes)
    If $hAttributes = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iDrawWidth = Int(Render_GetAssetWidth($iAsset) * $WORLD_RENDER_SCALE)
    Local $iDrawHeight = Int(Render_GetAssetHeight($iAsset) * $WORLD_RENDER_SCALE)
    If $iDrawWidth < 1 Then
        $iDrawWidth = 1
    EndIf
    If $iDrawHeight < 1 Then
        $iDrawHeight = 1
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, Render_GetAssetWidth($iAsset), Render_GetAssetHeight($iAsset), $iScreenX, $iScreenY, $iDrawWidth, $iDrawHeight, $hAttributes)
EndFunc

Func Render_DrawTableTopForStudent($hGraphics, $iTableAsset, $iWorldX, $iWorldY, $iStudentIndex, $bDefeated)
    If Not $bDefeated Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iTableAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Local $hAttributes = Render_CreateDefeatedStudentImageAttributes()
    If $hAttributes = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iTableAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Render_DrawAssetWorldToGraphicsWithAttributes($hGraphics, $iTableAsset, $iWorldX, $iWorldY, $hAttributes)
EndFunc

Func Render_DrawBagMarker($iWorldX, $iWorldY)
    Render_DrawBagMarkerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iWorldX, $iWorldY)
EndFunc

Func Render_DrawBagMarkerToGraphics($hGraphics, $iWorldX, $iWorldY)
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $hBrush = Render_CreateSolidBrush(0xFF8248D2)
    _GDIPlus_GraphicsFillEllipse($hGraphics, $iScreenX, $iScreenY, Render_ScaledSize(6), Render_ScaledSize(4), $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func Render_GetStudentBagAsset($iStudentIndex)
    Switch Mod($iStudentIndex, 4)
        Case 1
            Return $ASSET_BAG_MAUVE
        Case 2
            Return $ASSET_BAG_RED
        Case 3
            Return $ASSET_BAG_GREEN
        Case Else
            Return $ASSET_BAG_BLUE
    EndSwitch
EndFunc

Func Render_DrawStudentBagToGraphics($hGraphics, $iWorldX, $iWorldY, $iStudentIndex)
    Render_DrawAssetWorldToGraphics($hGraphics, Render_GetStudentBagAsset($iStudentIndex), $iWorldX, $iWorldY)
EndFunc

Func Student_GetHeadScreenPoint($iStudent, ByRef $iX, ByRef $iY)
    $iX = 0
    $iY = 0
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf

    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    $iX = $iBaseX + Render_ScaledOffset(7)
    $iY = $iBaseY + Render_ScaledOffset(1)
    Return True
EndFunc

Func Render_DrawOutUiHoveredStudentArrowToGraphics($hGraphics)
    If $hGraphics = 0 Or $g_iOutUiHoveredStudent < 0 Then
        Return
    EndIf
    If $g_iOutUiHoveredStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    If $g_aAssets[$ASSET_ARROW] = 0 Then
        Return
    EndIf

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Student_GetHeadScreenPoint($g_iOutUiHoveredStudent, $iHeadX, $iHeadY) Then
        Return
    EndIf

    Local $fAngle = (($g_fOutUiHoverArrowAnimMs / $OUT_UI_HOVER_ARROW_PERIOD_MS) * 6.28318530718)
    Local $iBounceY = Int(((Sin($fAngle) + 1) * 0.5) * Render_ScaledSize($OUT_UI_HOVER_ARROW_AMPLITUDE))
    Local $iArrowW = Render_GetAssetWidth($ASSET_ARROW) * $WORLD_RENDER_SCALE
    Local $iArrowH = Render_GetAssetHeight($ASSET_ARROW) * $WORLD_RENDER_SCALE
    Local $iArrowX = $iHeadX - Int($iArrowW / 2)
    Local $iArrowY = $iHeadY - $iArrowH - Render_ScaledSize(10) + $iBounceY

    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_ARROW, $iArrowX, $iArrowY, $WORLD_RENDER_SCALE)
EndFunc

Func Render_DrawStudent($iIndex)
    Local $iScrX = Render_WorldToScreenX($g_aStudents[$iIndex][$STUDENT_WORLD_X])
    Local $iScrY = Render_WorldToScreenY($g_aStudents[$iIndex][$STUDENT_WORLD_Y])
    Local $bDefeated = Render_IsStudentDefeated($iIndex)
    Render_DrawStudentLower($iIndex, $iScrX, $iScrY, $bDefeated)
    Render_DrawStudentUpper($iIndex, $iScrX, $iScrY, $bDefeated)
EndFunc

Func Render_DrawStudentGlow($iIndex, $iX, $iY)
    ; Priorite : concentration > chouchou > actif > survol > selectionnable. Meme
    ; ordre que Render_GetStudentGlowKind, qui sert de cle de cache au composite
    ; de table.
    Local $bConcentrationGlow = Concentration_IsStudentGlowing($iIndex)
    Local $bPetGlow = PetSelect_IsStudentGlowing($iIndex)
    Local $bActiveGlow = ($iIndex >= 0 And $iIndex < UBound($g_aStudentGlowActive) And $g_aStudentGlowActive[$iIndex])
    Local $bStrongGlow = Student_ShouldGlow($iIndex)
    Local $bSelectableGlow = Student_ShouldShowSelectableGlow($iIndex)
    If Not $bConcentrationGlow And Not $bPetGlow And Not $bActiveGlow And Not $bStrongGlow And Not $bSelectableGlow Then
        Return
    EndIf
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowBitmap) Then
        Return
    EndIf

    Local $hGlowBitmap = 0
    If $bConcentrationGlow Then
        If $iIndex >= UBound($g_aStudentConcentrationGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentConcentrationGlowBitmap[$iIndex]
    ElseIf $bPetGlow Then
        If $iIndex >= UBound($g_aStudentPetGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentPetGlowBitmap[$iIndex]
    ElseIf $bActiveGlow Then
        If $iIndex >= UBound($g_aStudentActiveGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentActiveGlowBitmap[$iIndex]
    ElseIf $bStrongGlow Then
        $hGlowBitmap = $g_aStudentGlowBitmap[$iIndex]
    Else
        If $iIndex >= UBound($g_aStudentSelectableGlowBitmap) Then
            Return
        EndIf
        $hGlowBitmap = $g_aStudentSelectableGlowBitmap[$iIndex]
    EndIf

    If $hGlowBitmap = 0 Then
        Return
    EndIf

    Local $iGlowWidth = 0, $iGlowHeight = 0
    If $bConcentrationGlow Then
        $iGlowWidth = $g_iStudentConcentrationGlowBitmapW
        $iGlowHeight = $g_iStudentConcentrationGlowBitmapH
    ElseIf $bPetGlow Then
        $iGlowWidth = $g_iStudentPetGlowBitmapW
        $iGlowHeight = $g_iStudentPetGlowBitmapH
    ElseIf $bActiveGlow Then
        $iGlowWidth = $g_iStudentActiveGlowBitmapW
        $iGlowHeight = $g_iStudentActiveGlowBitmapH
    ElseIf $bStrongGlow Then
        $iGlowWidth = $g_iStudentGlowBitmapW
        $iGlowHeight = $g_iStudentGlowBitmapH
    Else
        $iGlowWidth = $g_iStudentSelectableGlowBitmapW
        $iGlowHeight = $g_iStudentSelectableGlowBitmapH
    EndIf
    If $iGlowWidth < 1 Or $iGlowHeight < 1 Then
        Return
    EndIf

    Local $iCompositeDstX = $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
    Local $iCompositeDstY = $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Local $iCompositeDstWidth = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
    Local $iCompositeDstHeight = Render_ScaledSize($STUDENT_COMPOSITE_HEIGHT)
    Local $iGlowDstWidth = Render_ScaledSize($iGlowWidth)
    Local $iGlowDstHeight = Render_ScaledSize($iGlowHeight)
    Local $iGlowDstX = $iCompositeDstX - Int(($iGlowDstWidth - $iCompositeDstWidth) / 2)
    Local $iGlowDstY = $iCompositeDstY - Int(($iGlowDstHeight - $iCompositeDstHeight) / 2)
    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hGlowBitmap, $iGlowDstX, $iGlowDstY, $iGlowDstWidth, $iGlowDstHeight)
EndFunc

Func Render_DrawStudentLower($iIndex, $iX, $iY, $bDefeated)
    Local $hAttributes = 0

    ; Bras de l'eleve KO cuits dans le bas du sprite (US #858) : meme role que
    ; Student_EnsureCompositeUpper juste en dessous, no-op quand
    ; Render_DrawTableGroup l'a deja fait avant de recomposer le groupe.
    Student_EnsureCompositeLower($iIndex)

    Render_DrawStudentGlow($iIndex, $iX, $iY)
    If Render_IsStudentInvisible($iIndex) Then
        $hAttributes = Render_CreateInvisibleStudentImageAttributes()
    ElseIf $bDefeated Then
        $hAttributes = Render_CreateDefeatedStudentImageAttributes()
    EndIf

    If $g_aStudentCompositeLower[$iIndex] <> 0 Then
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeLower[$iIndex], 0, 0, _
                    $g_aStudentCompositeLowerWidth[$iIndex], $g_aStudentCompositeLowerHeight[$iIndex], _
                    $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), _
                    $g_aStudentCompositeLowerWidth[$iIndex], $g_aStudentCompositeLowerHeight[$iIndex], $hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeLower[$iIndex], $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), $g_aStudentCompositeLowerWidth[$iIndex], $g_aStudentCompositeLowerHeight[$iIndex])
        EndIf
    Else
        Student_DrawCompositeLowerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iIndex, $iX, $iY)
    EndIf
EndFunc

Func Render_DrawStudentUpper($iIndex, $iX, $iY, $bDefeated)
    Render_DrawStudentUpperSprite($iIndex, $iX, $iY, $bDefeated)
    Render_DrawStudentBars($iIndex, $iX + Render_ScaledSize(6), $iY - Render_ScaledSize(5))
EndFunc

; Haut du sprite eleve sans les barres de vie/ennui (jauges d'UI). Scinde de
; Render_DrawStudentUpper pour que la marche vers la droite puisse flipper le
; seul sprite (issue #583) et dessiner les barres a part, non miroir.
Func Render_DrawStudentUpperSprite($iIndex, $iX, $iY, $bDefeated)
    Local $hAttributes = 0

    ; Eleve dessine hors cache de groupe (marche, arrivee en retard, exclusion) :
    ; sa bouche et sa pose de bras liees a l'etat de jeu sont rafraichies ici
    ; (US #729, #733). No-op quand Render_DrawTableGroup l'a deja fait juste
    ; avant de recomposer le groupe. Le bas d'abord (US #858) : le glow recuit
    ; par le haut est derive des deux composites.
    Student_EnsureCompositeLower($iIndex)
    Student_EnsureCompositeUpper($iIndex)

    If $g_fStudentWalkDrawAlpha < 0.995 Then
        ; Fondu de sortie de classe (issue #638), combine au grisage "vaincu".
        $hAttributes = Render_ApplyStudentExitFadeAttributes($g_fStudentWalkDrawAlpha, $bDefeated)
    ElseIf Render_IsStudentInvisible($iIndex) Then
        $hAttributes = Render_CreateInvisibleStudentImageAttributes()
    ElseIf $bDefeated Then
        $hAttributes = Render_CreateDefeatedStudentImageAttributes()
    EndIf

    If $g_aStudentCompositeUpper[$iIndex] <> 0 Then
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeUpper[$iIndex], 0, 0, _
                    $g_aStudentCompositeUpperWidth[$iIndex], $g_aStudentCompositeUpperHeight[$iIndex], _
                    $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), _
                    $g_aStudentCompositeUpperWidth[$iIndex], $g_aStudentCompositeUpperHeight[$iIndex], $hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentCompositeUpper[$iIndex], $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT), $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP), $g_aStudentCompositeUpperWidth[$iIndex], $g_aStudentCompositeUpperHeight[$iIndex])
        EndIf
    Else
        Student_DrawCompositeUpperToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iIndex, $iX, $iY)
    EndIf
EndFunc

Func Render_DrawStudentLayerToGraphics($hGraphics, $iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    ; Fondu de sortie de classe (issue #638) : alpha global du marcheur en
    ; cours de rendu (1.0 en dehors, chemin habituel sans attributs), combine
    ; au grisage « vaincu » du marcheur (US #912).
    Local $hAttributes = 0
    If $g_fStudentWalkDrawAlpha < 0.995 Then
        $hAttributes = Render_ApplyStudentExitFadeAttributes($g_fStudentWalkDrawAlpha, $g_bStudentWalkDrawDefeated)
    ElseIf $g_bStudentWalkDrawDefeated Then
        $hAttributes = Render_CreateDefeatedStudentImageAttributes()
    EndIf
    If $hAttributes <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, Render_ScaledSize($iSrcW), Render_ScaledSize($iSrcH), $hAttributes)
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY, Render_ScaledSize($iSrcW), Render_ScaledSize($iSrcH))
EndFunc

Func Render_DrawStudentLayer($iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
    Render_DrawStudentLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iAsset, $iSrcX, $iSrcY, $iSrcW, $iSrcH, $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBitmapLayerToGraphics($hGraphics, $hBitmap, $iDstX, $iDstY)
    If $hBitmap = 0 Then
        Return
    EndIf

    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hBitmap, _GDIPlus_ImageGetWidth($hBitmap), _GDIPlus_ImageGetHeight($hBitmap), $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hBitmap, $iWidth, $iHeight, $iDstX, $iDstY)
    If $hBitmap = 0 Then
        Return
    EndIf

    ; Fondu de sortie de classe (issue #638) et grisage « vaincu » du marcheur
    ; (US #912), cf. Render_DrawStudentLayerToGraphics.
    Local $hAttributes = 0
    If $g_fStudentWalkDrawAlpha < 0.995 Then
        $hAttributes = Render_ApplyStudentExitFadeAttributes($g_fStudentWalkDrawAlpha, $g_bStudentWalkDrawDefeated)
    ElseIf $g_bStudentWalkDrawDefeated Then
        $hAttributes = Render_CreateDefeatedStudentImageAttributes()
    EndIf
    If $hAttributes <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iWidth, $iHeight, $iDstX, $iDstY, Render_ScaledSize($iWidth), Render_ScaledSize($iHeight), $hAttributes)
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBitmap, $iDstX, $iDstY, Render_ScaledSize($iWidth), Render_ScaledSize($iHeight))
EndFunc

Func Render_DrawStudentBitmapLayer($hBitmap, $iDstX, $iDstY)
    Render_DrawStudentBitmapLayerToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $hBitmap, $iDstX, $iDstY)
EndFunc

Func Render_DrawStudentBars($iIndex, $iX, $iY)
    ; Entree en cours (US #900) : rien a dessiner ni a cuire avant le splash
    ; « Enseignez ! ». Point de passage unique de tous les sites d'affichage du
    ; bandeau (eleve assis, marche, aureole de chouchou, composite de table).
    If $g_bStudentBarsHiddenUntilFight Then
        Return
    EndIf

    Student_EnsureBarsBitmap($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentBarsBitmap) Then
        Return
    EndIf
    If $g_aStudentBarsBitmap[$iIndex] = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aStudentBarsBitmap[$iIndex], $iX - $g_aStudentBarsOffsetX[$iIndex], $iY, $g_aStudentBarsWidth[$iIndex], $g_aStudentBarsHeight[$iIndex])
EndFunc

Func Render_DrawHoverCard($iStudent)
    Render_EnsureHoverCardCache($iStudent)
    If $g_hHoverCardBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hHoverCardBitmap, 0, 0)
        Render_DrawMouseHintToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], 20, 55, True)
        Return
    EndIf

    Render_DrawHoverCardToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent, True)
EndFunc

Func Render_DrawHoverCardToGraphics($hGraphics, $iStudent, $bDrawMouseHint = True)
    Local $hBrushPanel = Render_CreateSolidBrush(0x55000000)
    Local $hBrushBottomBand = Render_CreateSolidBrush(0x66301812)
    Local $sFirstName = Render_GetStudentFirstName($iStudent)
    Local $sAverage = Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "/20"
    ; Caractere pas encore debloque (#761) : meme style d'affichage, texte
    ; remplace par DetailsUnknownPetTitle.
    Local $sSpecialAction = Data_GetStudentPetName($iStudent)
    Local $iCardX = 14
    Local $iCardY = 6
    Local $iCardWidth = 258
    Local $iCardHeight = 66
    Local $iAverageX = $iCardX + $iCardWidth - 2 - Render_MeasureTextWidth($hGraphics, $sAverage, 9)
    Local $iSpecialActionX = $iCardX + $iCardWidth - 2 - SkillsUi_MeasureSmallTextWidth($hGraphics, $sSpecialAction, 1)
    Local $iMouseY = $iCardY + $iCardHeight - 17
    Local $iHintY = $iCardY + $iCardHeight - 12

    Render_DrawBlurredBackdrop($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2)
    Render_FillRoundedRect($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2, $hBrushPanel)
    Render_FillRoundedRectBottomBand($hGraphics, $iCardX, $iCardY, $iCardWidth, $iCardHeight, 2, 12, $hBrushBottomBand)
    Render_DrawStudentOverlaySpriteToGraphics($hGraphics, $iStudent, $iCardX + 3, $iCardY + 6)
    Render_DrawTextOnGraphics($hGraphics, $sFirstName, $iCardX + 38, $iCardY + 5, 10, 0xFFF4F2DD)
    Local $iGaugeNextX = Render_DrawHoverGaugeToGraphics($hGraphics, $iCardX + 38, $iCardY + 24, $g_aStudents[$iStudent][$STUDENT_HP], $g_aStudents[$iStudent][$STUDENT_HP_MAX], 0, 0xFFE53C61)
    Render_DrawHoverGaugeToGraphics($hGraphics, $iGaugeNextX, $iCardY + 24, $g_aStudents[$iStudent][$STUDENT_BOREDOM], $g_aStudents[$iStudent][$STUDENT_BOREDOM_MAX], 1, 0xFFF7F7F7)
    Render_DrawTextOnGraphics($hGraphics, $sAverage, $iAverageX, $iCardY + 5, 9, 0xFFF3F3F3)
    Render_DrawHoverStateListToGraphics($hGraphics, $iStudent, $iCardX + 38, $iCardY + 37, $iCardWidth - 44, 1)

    If $bDrawMouseHint Then
        Render_DrawMouseHintToGraphics($hGraphics, $iCardX + 6, $iMouseY, True)
    EndIf
    Render_DrawSmallTextOnGraphics($hGraphics, L10n_Get("MoreInformation"), $iCardX + 22 - $SMALL_TEXT_PADDING_X, $iHintY - $SMALL_TEXT_PADDING_Y - 1, 1, 0xFFD2C7AC)
    Render_DrawSmallTextOnGraphics($hGraphics, $sSpecialAction, $iSpecialActionX - $SMALL_TEXT_PADDING_X, $iHintY - $SMALL_TEXT_PADDING_Y - 1, 1, 0xFFFFC000)

    _GDIPlus_BrushDispose($hBrushBottomBand)
    _GDIPlus_BrushDispose($hBrushPanel)
EndFunc

Func Render_DrawHoverStateListToGraphics($hGraphics, $iStudent, $iX, $iY, $iMaxWidth, $iSize, $bDraw = True)
    Local $iCursorX = $iX
    Local $iCursorY = $iY
    Local $iLineHeight = SkillsUi_GetTokenizedSmallLineHeight($hGraphics, $iSize)
    Local $iRight = $iX + $iMaxWidth
    Local $bHasState = False
    Local $sSeparator = ","
    Local $paddingRectification = 4
    Local $iSeparatorColor = 0xFFD2C7AC
    Local $iSeparatorWidth = SkillsUi_MeasureSmallTextWidth($hGraphics, $sSeparator, $iSize)

    For $iCategory = 0 To 2
        Local $aStateIds = Render_CollectStudentStateIdsByCategory($iStudent, $iCategory)
        For $i = 0 To UBound($aStateIds) - 1
            Local $iStateId = Int($aStateIds[$i])
            Local $sStateName = State_GetDefinitionName($iStateId)
            Local $iStateColor = Render_GetDetailStateNameColor(State_GetDefinitionType($iStateId))
            Local $iStateWidth = SkillsUi_MeasureSmallTextWidth($hGraphics, $sStateName, $iSize)
            Local $iTokenWidth = $iStateWidth
            Local $bDrawSeparator = $bHasState
            If $bHasState Then
                $iTokenWidth += $iSeparatorWidth
            EndIf

            If $iMaxWidth > 0 And $iCursorX > $iX And $iCursorX + $iTokenWidth > $iRight Then
                $iCursorX = $iX
                $iCursorY += $iLineHeight
                $bDrawSeparator = False
            EndIf

            If $bDrawSeparator Then
                If $bDraw Then
                    Render_DrawSmallTextOnGraphics($hGraphics, $sSeparator, $iCursorX - $SMALL_TEXT_PADDING_X, $iCursorY - $SMALL_TEXT_PADDING_Y, $iSize, $iSeparatorColor, $iSeparatorWidth + ($SMALL_TEXT_PADDING_X * 2), $iLineHeight + ($SMALL_TEXT_PADDING_Y * 2))
                EndIf
                $iCursorX += $iSeparatorWidth
            EndIf

            If $bDraw Then
                Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sStateName, $iCursorX - $SMALL_TEXT_PADDING_X, $iCursorY - $SMALL_TEXT_PADDING_Y, $iSize, $iStateColor, 0xFF000000)
            EndIf
            $iCursorX += $iStateWidth - $paddingRectification
            $bHasState = True
        Next
    Next

    If Not $bHasState Then
        Return 0
    EndIf
    Return ($iCursorY - $iY) + $iLineHeight
EndFunc

Func Render_GetStudentFirstName($iStudent)
    Local $aParts = StringSplit(StringStripWS($g_aStudents[$iStudent][$STUDENT_NAME], 3), " ", 2)
    If UBound($aParts) > 0 Then
        Return $aParts[0]
    EndIf
    Return $g_aStudents[$iStudent][$STUDENT_NAME]
EndFunc

Func Render_DrawStudentOverlaySprite($iStudent, $iX, $iY)
    Render_DrawStudentOverlaySpriteToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent, $iX, $iY)
EndFunc

Func Render_DrawStudentOverlaySpriteToGraphics($hGraphics, $iStudent, $iX, $iY)
    Local $iDrawX = $iX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT)
    Local $iDrawY = $iY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Local $iCompositeWidth = Render_ScaledSize($STUDENT_COMPOSITE_WIDTH)
    Local $iMirrorTranslateX = ($iDrawX * 2) + $iCompositeWidth

    _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorTranslateX, 0)
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_LEGS, 0, 0, 8, 5, $iX + Render_ScaledSize($STUDENT_LAYER_LEGS_OFFSET_X), $iY + Render_ScaledSize($STUDENT_LAYER_LEGS_OFFSET_Y))
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_TORSO, 0, 0, 10, 5, $iX + Render_ScaledSize($STUDENT_LAYER_TORSO_OFFSET_X), $iY + Render_ScaledSize($STUDENT_LAYER_TORSO_OFFSET_Y))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iStudent][1], $g_aStudentTintWidths[$iStudent][1], $g_aStudentTintHeights[$iStudent][1], $iX + Render_ScaledOffset($STUDENT_LAYER_TOP_OFFSET_X), $iY + Render_ScaledOffset($STUDENT_LAYER_TOP_OFFSET_Y))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $g_aStudentTintLayers[$iStudent][0], $g_aStudentTintWidths[$iStudent][0], $g_aStudentTintHeights[$iStudent][0], $iX + Render_ScaledSize($STUDENT_LAYER_BOTTOM_OFFSET_X), $iY + Render_ScaledSize($STUDENT_LAYER_BOTTOM_OFFSET_Y))

    ; Vignette de carte : toujours la pose au repos debout, quel que soit l'etat
    ; assis/debout de l'eleve en classe.
    Student_DrawCompositeUpperToGraphics($hGraphics, $iStudent, $iX, $iY, $STUDENT_ARMS_IDLE_STAND)
    ; Inverse du miroir plutot que ResetTransform (#703, cf. Render_DrawStudentWalk) :
    ; preserve un eventuel transform exterieur (shake de scene).
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    _GDIPlus_GraphicsTranslateTransform($hGraphics, -$iMirrorTranslateX, 0)
EndFunc

Func Render_DrawHoverGauge($iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
    Return Render_DrawHoverGaugeToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
EndFunc

Func Render_DrawHoverGaugeToGraphics($hGraphics, $iX, $iY, $iValue, $iMax, $iIconFrame, $iFillColor)
    Local $aIconWidths[3] = [14, 12, 14]
    Local $iSrcX = 0
    Local $iIconWidth = 0
    Local $iIconHeight = 0

    If $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iIconHeight = Render_GetAssetHeight($ASSET_LIFE_ENNUI_BIG)
        If $iIconFrame < 0 Or $iIconFrame >= UBound($aIconWidths) Then
            $iIconFrame = 0
        EndIf
        For $i = 0 To $iIconFrame - 1
            $iSrcX += $aIconWidths[$i]
        Next
        $iIconWidth = $aIconWidths[$iIconFrame]
    Else
        Return $iX
    EndIf
    If $iValue < 0 Then
        $iValue = 0
    EndIf

    For $i = 0 To $iValue - 1
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], $iSrcX, 0, $iIconWidth, $iIconHeight, $iX + ($i * $iIconWidth), $iY, $iIconWidth, $iIconHeight)
    Next

    Return $iX + ($iValue * $iIconWidth)
EndFunc

Func Render_DrawStudentFallbackPresent($iIndex, $iDstX, $iDstY)
    Local $aAccent[8] = [0xFF5E9CF5, 0xFFF28C42, 0xFFE95C89, 0xFF7DDB7A, 0xFFC968F4, 0xFFF0D14A, 0xFF55D0D6, 0xFFE06A5F]
    Local $hBrushBody = Render_CreateSolidBrush(0xFF8D5A3A)
    Local $hBrushHead = Render_CreateSolidBrush(0xFFD9A57D)
    Local $hBrushAccent = Render_CreateSolidBrush($aAccent[Mod($g_aStudents[$iIndex][$STUDENT_SPRITE_ID], 8)])

    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 3, $iDstY + 8, 6, 10, $hBrushBody)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 4, $iDstY + 18, 1, 4, $hBrushBody)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 7, $iDstY + 18, 1, 4, $hBrushBody)
    _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 2, $iDstY + 1, 8, 8, $hBrushHead)
    _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX + 2, $iDstY + 10, 8, 2, $hBrushAccent)

    _GDIPlus_BrushDispose($hBrushAccent)
    _GDIPlus_BrushDispose($hBrushHead)
    _GDIPlus_BrushDispose($hBrushBody)
EndFunc

Func Render_BuildDetailOverlayCacheKey($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf

    Local $sKey = ""
    $sKey &= Int($iStudent) & "|"
    $sKey &= $g_aStudents[$iStudent][$STUDENT_NAME] & "|"
    $sKey &= Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID]) & "|"
    ; Deblocage du caractere (#761) : un autre eleve peut porter le meme caractere
    ; que le chouchou qui vient d'etre designe, sans que son etat change. Le skill
    ; lui-meme entre dans la cle (US #822) : il est tire au sort, donc deux grades
    ; peuvent donner deux skills differents pour le meme caractere debloque.
    $sKey &= Int(Data_GetStudentSpecialActionId($iStudent)) & "|"
    $sKey &= (Data_IsStudentPetKnown($iStudent) ? "1" : "0") & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|"
    $sKey &= State_BuildStudentStateKey($iStudent) & "|"
    $sKey &= Int(Render_GetSnappedCameraX()) & "|"
    $sKey &= Int(Render_GetSnappedCameraY())
    Return $sKey
EndFunc

Func Render_BuildHoverCardCacheKey($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return ""
    EndIf

    Local $sKey = ""
    $sKey &= Int($iStudent) & "|"
    $sKey &= Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|"
    $sKey &= Int(Data_GetStudentSpecialActionId($iStudent)) & "|"
    ; Cf. Render_BuildDetailOverlayCacheKey : le deblocage du caractere (#761) ne
    ; passe pas forcement par un changement d'etat de cet eleve.
    $sKey &= (Data_IsStudentPetKnown($iStudent) ? "1" : "0") & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|"
    $sKey &= Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|"
    $sKey &= State_BuildStudentStateKey($iStudent) & "|"
    $sKey &= Int(Render_GetSnappedCameraX()) & "|"
    $sKey &= Int(Render_GetSnappedCameraY())
    Return $sKey
EndFunc

Func Render_EnsureHoverCardCache($iStudent)
    If $g_hHoverCardGraphics = 0 Or $g_hHoverCardBitmap = 0 Then
        Render_CreateHoverCardCache()
    EndIf
    If $g_hHoverCardGraphics = 0 Or $g_hHoverCardBitmap = 0 Then
        Return
    EndIf

    Local $sHoverKey = Render_BuildHoverCardCacheKey($iStudent)
    If $sHoverKey = $g_sHoverCardCacheKey Then
        Return
    EndIf

    Render_RebuildHoverCardCache($iStudent, $sHoverKey)
EndFunc

Func Render_RebuildHoverCardCache($iStudent, $sHoverKey)
    _GDIPlus_GraphicsClear($g_hHoverCardGraphics, 0x00000000)
    Render_DrawHoverCardToGraphics($g_hHoverCardGraphics, $iStudent, False)
    $g_sHoverCardCacheKey = $sHoverKey
EndFunc

Func Render_EnsureDetailOverlayCache($iStudent)
    If $g_hDetailOverlayGraphics = 0 Or $g_hDetailOverlayBitmap = 0 Then
        Render_CreateDetailOverlayCache()
    EndIf
    If $g_hDetailOverlayGraphics = 0 Or $g_hDetailOverlayBitmap = 0 Then
        Return
    EndIf

    Local $sDetailKey = Render_BuildDetailOverlayCacheKey($iStudent)
    If $sDetailKey = $g_sDetailOverlayCacheKey Then
        Return
    EndIf

    Render_RebuildDetailOverlayCache($iStudent, $sDetailKey)
EndFunc

Func Render_RebuildDetailOverlayCache($iStudent, $sDetailKey)
    _GDIPlus_GraphicsClear($g_hDetailOverlayGraphics, 0x00000000)
    Render_DrawDetailOverlayToGraphics($g_hDetailOverlayGraphics, $iStudent)
    $g_sDetailOverlayCacheKey = $sDetailKey
EndFunc

Func Render_DrawDetailOverlay($iStudent)
    Render_EnsureDetailOverlayCache($iStudent)
    If $g_hDetailOverlayBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hDetailOverlayBitmap, 0, 0)
        Return
    EndIf

    Render_DrawDetailOverlayToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iStudent)
EndFunc

Func Render_DrawStateArrowToGraphics($hGraphics, $iX, $iY, $bPositive)
    If $hGraphics = 0 Or $g_aAssets[$ASSET_ETATS] = 0 Then
        Return
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($ASSET_ETATS)
    Local $iSheetHeight = Render_GetAssetHeight($ASSET_ETATS)
    Local $iSpriteWidth = Int($iSheetWidth / 2)
    Local $iSrcX = $iSpriteWidth
    If $bPositive Then
        $iSrcX = 0
    EndIf

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ETATS], $iSrcX, 0, $iSpriteWidth, $iSheetHeight, $iX, $iY, $iSpriteWidth, $iSheetHeight)
EndFunc

Func Render_GetDetailStateCategory($iEtatType)
    If $iEtatType > 0 Then
        Return 0
    ElseIf $iEtatType < 0 Then
        Return 2
    EndIf
    Return 1
EndFunc

Func Render_GetDetailStateNameColor($iEtatType)
    Switch Render_GetDetailStateCategory($iEtatType)
        Case 0
            Return 0xFFCCD83B
        Case 2
            Return 0xFFFF8080
        Case Else
            Return 0xFFFFC000
    EndSwitch
EndFunc

; Tokens icone inline. {life}/{life2}/{boredom} sont trois zones d'une meme
; planche haute de 11 px ; {budget} (le cochon) est un asset a part, d'ou la
; hauteur variable et le helper dedie.
Func Render_GetInlineTokenIconWidth($sToken)
    Switch $sToken
        Case "{life}", "{life2}"
            Return 14
        Case "{boredom}"
            Return 12
        Case "{budget}"
            Local $iPigW = Render_GetAssetWidth($ASSET_WWW_PIG_XS)
            Return ($iPigW > 0) ? $iPigW : 0
    EndSwitch
    Return 0
EndFunc

; Les donnees de langue portent l'icone budget sous la forme historique
; "_{budget}" (le "_" fait partie du marqueur, pas du texte). Tout site qui rend
; une phrase avec icones inline la normalise en token "{budget}".
Func Render_ExpandBudgetMarker($sText)
    Return StringReplace($sText, "_{budget}", "{budget}")
EndFunc

Func Render_GetInlineTokenIconHeight($sToken)
    Switch $sToken
        Case "{life}", "{life2}", "{boredom}"
            Return 11
        Case "{budget}"
            Local $iPigH = Render_GetAssetHeight($ASSET_WWW_PIG_XS)
            Return ($iPigH > 0) ? $iPigH : 0
    EndSwitch
    Return 0
EndFunc

Func Render_DrawInlineTokenIcon($hGraphics, $sToken, $iX, $iY)
    If $hGraphics = 0 Then
        Return
    EndIf

    If $sToken = "{budget}" Then
        If $g_aAssets[$ASSET_WWW_PIG_XS] = 0 Then
            Return
        EndIf
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_WWW_PIG_XS], $iX, $iY, _
                Render_GetAssetWidth($ASSET_WWW_PIG_XS), Render_GetAssetHeight($ASSET_WWW_PIG_XS))
        Return
    EndIf

    If $g_aAssets[$ASSET_LIFE_ENNUI_BIG] = 0 Then
        Return
    EndIf

    Local $iSrcX = 0
    Local $iSrcWidth = 0
    Switch $sToken
        Case "{life2}"
            $iSrcX = 0
            $iSrcWidth = 14
        Case "{boredom}"
            $iSrcX = 14
            $iSrcWidth = 12
        Case "{life}"
            $iSrcX = 26
            $iSrcWidth = 14
        Case Else
            Return
    EndSwitch

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], $iSrcX, 0, $iSrcWidth, 11, $iX, $iY, $iSrcWidth, 11)
EndFunc

Func Render_DrawInlineTokenizedText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iMaxWidth)
    Local $aParts = StringRegExp($sText, "(\{life2\}|\{life\}|\{boredom\}|[^{}]+)", 3)
    Local $iCursorX = $iX
    Local $iCursorY = $iY
    Local $iLineHeight = 12
    Local $iContentRight = $iX + $iMaxWidth

    If Not IsArray($aParts) Then
        Render_DrawBigTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iMaxWidth, $iLineHeight + 4)
        Return $iLineHeight
    EndIf

    For $i = 0 To UBound($aParts) - 1
        Local $sPart = $aParts[$i]
        Local $iTokenWidth = Render_GetInlineTokenIconWidth($sPart)
        If $iTokenWidth > 0 Then
            If $iCursorX + $iTokenWidth > $iContentRight Then
                $iCursorX = $iX
                $iCursorY += $iLineHeight
            EndIf
            Render_DrawInlineTokenIcon($hGraphics, $sPart, $iCursorX, $iCursorY + 1)
            $iCursorX += $iTokenWidth
            ContinueLoop
        EndIf

        Local $aWords = StringRegExp($sPart, "\S+\s*|\s+", 3)
        If Not IsArray($aWords) Then
            Local $aFallbackWords[1]
            $aFallbackWords[0] = $sPart
            $aWords = $aFallbackWords
        EndIf

        For $j = 0 To UBound($aWords) - 1
            Local $sWord = $aWords[$j]
            Local $iWordWidth = Render_MeasureBigTextWidth($hGraphics, $sWord, $iSize)
            If StringStripWS($sWord, 8) = "" Then
                If $iCursorX = $iX Then
                    ContinueLoop
                EndIf
            ElseIf $iCursorX > $iX And $iCursorX + $iWordWidth > $iContentRight Then
                $iCursorX = $iX
                $iCursorY += $iLineHeight
            EndIf

            If StringStripWS($sWord, 8) = "" And $iCursorX = $iX Then
                ContinueLoop
            EndIf

            Render_DrawBigTextOnGraphics($hGraphics, $sWord, $iCursorX, $iCursorY, $iSize, $iColor, $iWordWidth + 4, $iLineHeight + 4)
            $iCursorX += $iWordWidth
        Next
    Next

    Return ($iCursorY - $iY) + $iLineHeight
EndFunc

Func Render_CollectStudentStateIdsByCategory($iStudent, $iCategory)
    Local $aStateIds[0]
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudent Then
            ContinueLoop
        EndIf

        Local $iEtatId = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        If Render_GetDetailStateCategory(State_GetDefinitionType($iEtatId)) <> $iCategory Then
            ContinueLoop
        EndIf

        ReDim $aStateIds[UBound($aStateIds) + 1]
        $aStateIds[UBound($aStateIds) - 1] = $iEtatId
    Next
    Return $aStateIds
EndFunc

Func Render_DrawDetailStateEntry($hGraphics, $iStateId, $iX, $iY, $iMaxWidth)
    Local $sStateName = State_GetDefinitionName($iStateId)
    Local $sStateDesc = State_GetDefinitionDesc($iStateId)
    Local $iStateType = State_GetDefinitionType($iStateId)
    Local $iNameColor = Render_GetDetailStateNameColor($iStateType)
    Local $iTextColor = 0xFFF0E6D2
    Local $iIconY = $iY + 2
    Local $iNameX = $iX + 10
    Local $iDescX = $iNameX + Render_MeasureBigTextWidth($hGraphics, $sStateName & ":", $FONT_MEDIUM)
    Local $iDescWidth = ($iX + $iMaxWidth) - $iDescX
    Local $iDescHeight = 12

    Render_DrawStateArrowToGraphics($hGraphics, $iX, $iIconY + 2, ($iStateType > 0))
    Render_DrawBigTextOnGraphics($hGraphics, $sStateName, $iNameX, $iY, $FONT_MEDIUM, $iNameColor, $iMaxWidth - 14, 16)
    Render_DrawBigTextOnGraphics($hGraphics, ":", $iNameX + Render_MeasureBigTextWidth($hGraphics, $sStateName, $FONT_MEDIUM) - 4, $iY, $FONT_MEDIUM, $iTextColor, 16, 16)
    If $iDescWidth > 0 Then
        $iDescHeight = Render_DrawInlineTokenizedText($hGraphics, $sStateDesc, $iDescX, $iY, $FONT_MEDIUM, $iTextColor, $iDescWidth)
    EndIf

    If $iDescHeight < 12 Then
        $iDescHeight = 12
    EndIf
    Render_AddDetailDebugStateHitRect($iStateId, $iX, $iY, $iMaxWidth, $iDescHeight)
    Return $iDescHeight
EndFunc

Func Render_DrawDetailStateSection($hGraphics, $iStudent, $iCategory, $iX, ByRef $iY, $iMaxWidth)
    Local $aStateIds = Render_CollectStudentStateIdsByCategory($iStudent, $iCategory)
    If UBound($aStateIds) = 0 Then
        Return 0
    EndIf

    Local $iSectionStartY = $iY
    For $i = 0 To UBound($aStateIds) - 1
        $iY += Render_DrawDetailStateEntry($hGraphics, $aStateIds[$i], $iX, $iY, $iMaxWidth)
        $iY += 4
    Next

    Return ($iY - $iSectionStartY)
EndFunc

Func Render_DrawDetailOverlayToGraphics($hGraphics, $iStudent)
    Local $hBrushShade = Render_CreateSolidBrush(0xB0000000)
    Local $hBrushPanel = Render_CreateSolidBrush(0xE0101014)
    Local $hBrushLine = Render_CreateSolidBrush(0x884B4E57)
    Local $iPanelX = 0
    Local $iPanelY = 8
    Local $iPanelWidth = 324
    Local $iPanelHeight = 292
    Local $iTextLeft = 16
    Local $iNameColor = 0xFF9DCCFF
    Local $iValueColor = 0xFFFF585B
    Local $iGaugeIconX = 0
    Local $iGaugeValueX = 0
    Local $iGaugeY = 0
    Local $iContentY = 120
    Local $sCharacterLabel = L10n_Get("DetailOverlay_CharacterLabel")
    Local $sCharacterValue = Data_GetStudentCharacterName($iStudent)
    Local $sLifeLabel = L10n_Get("DetailOverlay_LifeLabel")
    Local $sBoredomLabel = L10n_Get("DetailOverlay_BoredomLabel")
    Local $sBoredomValue = "--"
    Local $sLifeValue = "--"
    ; Resolve the student special skill through the skills DB so the detail overlay
    ; uses the dedicated chouchou icon declared in asset_path. Caractere pas encore
    ; debloque (#761) : What.png a la place de l'icone du skill.
    Local $iSkillAsset = Data_GetStudentPetAsset($iStudent)
    $g_iDetailDebugHitStudent = $iStudent
    Render_ResetDetailDebugStateHitRects()

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBrushShade)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrushPanel)

    If $g_aStudents[$iStudent][$STUDENT_HP] > 0 Then
        $sLifeValue = String($g_aStudents[$iStudent][$STUDENT_HP])
    EndIf
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] > 0 Then
        $sBoredomValue = String($g_aStudents[$iStudent][$STUDENT_BOREDOM])
    EndIf

    Local $iY = 16
    Render_DrawBigTextOnGraphics($hGraphics, $g_aStudents[$iStudent][$STUDENT_NAME], $iTextLeft, $iY, $FONT_LARGE, $iNameColor)
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_NAME, $iTextLeft, $iY, Render_MeasureBigTextWidth($hGraphics, $g_aStudents[$iStudent][$STUDENT_NAME], $FONT_LARGE) + 8, 24)
    $iY += 30
    Local $mNote[]
    $mNote["n"] = Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE])
    Local $sNoteLine = L10n_Get("DetailOverlay_NoteLine", $mNote)
    Render_DrawBigTextOnGraphics($hGraphics, $sNoteLine, $iTextLeft, $iY, $FONT_MEDIUM, $iNameColor)
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_GRADE, $iTextLeft, $iY, Render_MeasureBigTextWidth($hGraphics, $sNoteLine, $FONT_MEDIUM) + 8, 18)
    $iY += 20
    Render_DrawBigTextOnGraphics($hGraphics, $sCharacterLabel, $iTextLeft, $iY, $FONT_MEDIUM, 0xFFF7F7F7)
    Render_DrawBigTextOnGraphics($hGraphics, $sCharacterValue, $iTextLeft + Render_MeasureBigTextWidth($hGraphics, $sCharacterLabel, $FONT_MEDIUM), $iY, $FONT_MEDIUM, 0xFFB66DBA)
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_CHARACTER, $iTextLeft, $iY, Render_MeasureBigTextWidth($hGraphics, $sCharacterLabel & $sCharacterValue, $FONT_MEDIUM) + 8, 18)
    $iY += 16
    Render_DrawBigTextOnGraphics($hGraphics, $sLifeLabel, $iTextLeft, $iY, $FONT_MEDIUM, 0xFFF7F7F7)
    $iGaugeValueX = $iTextLeft + Render_MeasureBigTextWidth($hGraphics, $sLifeLabel, $FONT_MEDIUM)
    Render_DrawBigTextOnGraphics($hGraphics, $sLifeValue, $iGaugeValueX, $iY, $FONT_MEDIUM, $iValueColor)
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_LIFE, $iTextLeft, $iY, Render_MeasureBigTextWidth($hGraphics, $sLifeLabel & $sLifeValue, $FONT_MEDIUM) + 28, 16)
    If $sLifeValue > 0 And $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iGaugeIconX = $iGaugeValueX + Render_MeasureBigTextWidth($hGraphics, $sLifeValue, $FONT_MEDIUM) + 4
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], 0, 0, 14, 11, _
                $iGaugeIconX, $iY + 2, 14, 11)
    EndIf
    $iY += 16
    Render_DrawBigTextOnGraphics($hGraphics, $sBoredomLabel, $iTextLeft, $iY, $FONT_MEDIUM, 0xFFF7F7F7)
    $iGaugeValueX = $iTextLeft + Render_MeasureBigTextWidth($hGraphics, $sBoredomLabel, $FONT_MEDIUM)
    Render_DrawBigTextOnGraphics($hGraphics, $sBoredomValue, $iGaugeValueX, $iY, $FONT_MEDIUM, 0xFFF7F7F7)
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_BOREDOM, $iTextLeft, $iY, Render_MeasureBigTextWidth($hGraphics, $sBoredomLabel & $sBoredomValue, $FONT_MEDIUM) + 28, 16)
    If $g_aStudents[$iStudent][$STUDENT_BOREDOM] > 0 And $g_aAssets[$ASSET_LIFE_ENNUI_BIG] <> 0 Then
        $iGaugeIconX = $iGaugeValueX + Render_MeasureBigTextWidth($hGraphics, $sBoredomValue, $FONT_MEDIUM) + 4
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], 14, 0, 12, 11, _
                $iGaugeIconX, $iY + 2, 12, 11)
    EndIf
    $iY += 20

    Render_DrawDetailStateSection($hGraphics, $iStudent, 0, $iTextLeft, $iY, $iPanelWidth - 15)
    Render_DrawDetailStateSection($hGraphics, $iStudent, 1, $iTextLeft, $iY, $iPanelWidth - 15)
    Render_DrawDetailStateSection($hGraphics, $iStudent, 2, $iTextLeft, $iY, $iPanelWidth - 15)

    $iY += 10

    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX + 20, $iY, $iPanelWidth - 40, 1, $hBrushLine)

    $iY += 10

    If $iSkillAsset >= 0 And $g_aAssets[$iSkillAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $g_aAssets[$iSkillAsset], $iTextLeft, $iY)
    EndIf
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_SPECIAL, $iTextLeft, $iY, 48, 42)
    Render_DrawBigTextOnGraphics($hGraphics, Data_GetStudentPetName($iStudent), $iTextLeft + 50, $iY+5, $FONT_LARGE, 0xFFF19B2C)
    $iY += 45
    Render_DrawInlineTokenizedText($hGraphics, Data_GetStudentPetDesc($iStudent), $iTextLeft, $iY, $FONT_MEDIUM, 0xFFE75200, $iPanelWidth - 15)

    _GDIPlus_BrushDispose($hBrushLine)
    _GDIPlus_BrushDispose($hBrushPanel)
    _GDIPlus_BrushDispose($hBrushShade)
EndFunc
