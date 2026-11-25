Func Render_GetStudentHoverGlowKernel()
    If UBound($g_aStudentHoverGlowKernel, 1) = 0 Then
        Local $iRadius = 3
        Local $aKernelOffsets[0][6]

        For $iOffsetY = -$iRadius To $iRadius
            For $iOffsetX = -$iRadius To $iRadius
                If $iOffsetX = 0 And $iOffsetY = 0 Then
                    ContinueLoop
                EndIf

                Local $fDistance = Sqrt(($iOffsetX * $iOffsetX) + ($iOffsetY * $iOffsetY))
                If $fDistance > $iRadius Then
                    ContinueLoop
                EndIf

                ReDim $aKernelOffsets[UBound($aKernelOffsets) + 1][6]
                Local $iKernelIndex = UBound($aKernelOffsets) - 1
                Local $iRing = Ceiling($fDistance)
                If $iRing < 1 Then
                    $iRing = 1
                ElseIf $iRing > $iRadius Then
                    $iRing = $iRadius
                EndIf

                $aKernelOffsets[$iKernelIndex][0] = $iOffsetX
                $aKernelOffsets[$iKernelIndex][1] = $iOffsetY

                Switch $iRing
                    Case 1
                        $aKernelOffsets[$iKernelIndex][2] = 0xFF
                        $aKernelOffsets[$iKernelIndex][3] = 0xFF
                        $aKernelOffsets[$iKernelIndex][4] = 0xFF
                        $aKernelOffsets[$iKernelIndex][5] = 0xFF
                    Case 2
                        $aKernelOffsets[$iKernelIndex][2] = 0xFF
                        $aKernelOffsets[$iKernelIndex][3] = 0xFF
                        $aKernelOffsets[$iKernelIndex][4] = 0xA0
                        $aKernelOffsets[$iKernelIndex][5] = 0xA0
                    Case Else
                        $aKernelOffsets[$iKernelIndex][2] = 0xFF
                        $aKernelOffsets[$iKernelIndex][3] = 0xFF
                        $aKernelOffsets[$iKernelIndex][4] = 0xA0
                        $aKernelOffsets[$iKernelIndex][5] = 0x10
                EndSwitch
            Next
        Next

        $g_aStudentHoverGlowKernel = $aKernelOffsets
    EndIf
    Return $g_aStudentHoverGlowKernel
EndFunc

Func Render_GetStudentSelectableGlowKernel()
    If UBound($g_aStudentSelectableGlowKernel, 1) = 0 Then
        Local $iRadius = $STUDENT_SELECTABLE_GLOW_RING_COUNT - Render_ScaledSize(1)
        If $iRadius < 1 Then
            $iRadius = 1
        EndIf
        $g_aStudentSelectableGlowKernel = Render_BuildGlowKernelOffsets($iRadius, $STUDENT_GLOW_COLOR_RGB, False)
    EndIf
    Return $g_aStudentSelectableGlowKernel
EndFunc

; Couleur de peau d'un eleve (RGB). Une sauvegarde d'avant #1187 n'en a pas : la
; premiere teinte de l'original.
Func Student_GetSkinRgb($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then Return 0
    Local $iRgb = BitAND(Int($g_aStudents[$iIndex][$STUDENT_SKIN_TINT]), 0xFFFFFF)
    If $iRgb = 0 Then Return $LOOK_SKIN_COLORS[0]
    Return $iRgb
EndFunc

; Vetements et cheveux comme l'original (paintBitmapGrays + makeNicePalette) ; les
; cheveux, enfants de la tete, prennent en plus le filtre de peau.
Func Student_BuildTintLayers()
    Student_DisposeTintLayers()
    ReDim $g_aStudentTintLayers[UBound($g_aStudents)][3]
    ReDim $g_aStudentTintWidths[UBound($g_aStudents)][3]
    ReDim $g_aStudentTintHeights[UBound($g_aStudents)][3]

    For $i = 0 To UBound($g_aStudents) - 1
        Local $iSexRow = $g_aStudents[$i][$STUDENT_SEX]
        $g_aStudentTintLayers[$i][$STUDENT_TINT_BOTTOM] = Student_CreateLookTintLayer($STUDENT_TINT_BOTTOM, $iSexRow, $g_aStudents[$i][$STUDENT_BOTTOM_ID], $g_aStudents[$i][$STUDENT_BOTTOM_TINT], 0)
        $g_aStudentTintLayers[$i][$STUDENT_TINT_TOP] = Student_CreateLookTintLayer($STUDENT_TINT_TOP, $iSexRow, $g_aStudents[$i][$STUDENT_TOP_ID], $g_aStudents[$i][$STUDENT_TOP_TINT], 0)
        $g_aStudentTintLayers[$i][$STUDENT_TINT_HAIR] = Student_CreateLookTintLayer($STUDENT_TINT_HAIR, $iSexRow, $g_aStudents[$i][$STUDENT_HAIR_ID], $g_aStudents[$i][$STUDENT_HAIR_TINT], Student_GetSkinRgb($i))
        For $j = 0 To 2
            $g_aStudentTintWidths[$i][$j] = $STUDENT_TINT_LAYER_W[$j]
            $g_aStudentTintHeights[$i][$j] = $STUDENT_TINT_LAYER_H[$j]
        Next
    Next

    Student_RebuildCompositeCache()
EndFunc

; Calque repeint d'un look (issue #1266) : $iLayer = $STUDENT_TINT_BOTTOM / TOP /
; HAIR, $iCell la case de la feuille, $iTint la couleur (RGB ou ARGB). Les cheveux,
; enfants de la tete, prennent en plus le filtre de peau $iSkinRgb. Bitmap a
; liberer par l'appelant.
Func Student_CreateLookTintLayer($iLayer, $iSex, $iCell, $iTint, $iSkinRgb)
    Local $iW = $STUDENT_TINT_LAYER_W[$iLayer]
    Local $iH = $STUDENT_TINT_LAYER_H[$iLayer]
    Switch $iLayer
        Case $STUDENT_TINT_BOTTOM
            Return Render_CreatePaletteLayer($ASSET_STUDENT_BAS, $iCell * $iW, $iSex * $iH, $iW, $iH, $iTint, 0)
        Case $STUDENT_TINT_TOP
            Return Render_CreatePaletteLayer($ASSET_STUDENT_TOPS, $iCell * $iW, $iSex * $iH, $iW, $iH, $iTint, 0)
        Case $STUDENT_TINT_HAIR
            Return Render_CreatePaletteLayer($ASSET_STUDENT_HAIR, $iCell * $iW, $iSex * $iH, $iW, $iH, $iTint, $iSkinRgb)
    EndSwitch
    Return 0
EndFunc

Func Student_DisposeTintLayers()
    For $i = 0 To UBound($g_aStudentTintLayers) - 1
        For $j = 0 To 2
            If $g_aStudentTintLayers[$i][$j] <> 0 Then
                _GDIPlus_BitmapDispose($g_aStudentTintLayers[$i][$j])
            EndIf
        Next
    Next
    ReDim $g_aStudentTintLayers[0][3]
    ReDim $g_aStudentTintWidths[0][3]
    ReDim $g_aStudentTintHeights[0][3]
EndFunc

Func Student_DisposeCompositeCache()
    ; Les composites par groupe de table referencent ces bitmaps : toute
    ; destruction/reconstruction doit invalider leurs caches.
    Render_BumpStudentVisualVersion()
    ; Composites de la pose debout (issue #1295) : cuits depuis les memes
    ; calques, ils partent avec eux.
    Student_DisposeStandingComposites()
    For $i = 0 To UBound($g_aStudentCompositeLower) - 1
        If $g_aStudentCompositeLower[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentCompositeLower[$i])
        EndIf
        If $g_aStudentCompositeUpper[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentCompositeUpper[$i])
        EndIf
        ; Contours passes par le cache des copies fondues (issue #1077) : la
        ; cohorte suivante recuit les siens aussitot, aux adresses liberees ici.
        If $i < UBound($g_aStudentGlowBitmap) And $g_aStudentGlowBitmap[$i] <> 0 Then
            Render_DisposeGlowBitmap($g_aStudentGlowBitmap[$i])
        EndIf
        If $i < UBound($g_aStudentActiveGlowBitmap) And $g_aStudentActiveGlowBitmap[$i] <> 0 Then
            Render_DisposeGlowBitmap($g_aStudentActiveGlowBitmap[$i])
        EndIf
        If $i < UBound($g_aStudentSelectableGlowBitmap) And $g_aStudentSelectableGlowBitmap[$i] <> 0 Then
            Render_DisposeGlowBitmap($g_aStudentSelectableGlowBitmap[$i])
        EndIf
        If $i < UBound($g_aStudentAttackGlowBitmap) And $g_aStudentAttackGlowBitmap[$i] <> 0 Then
            Render_DisposeGlowBitmap($g_aStudentAttackGlowBitmap[$i])
        EndIf
    Next
    ReDim $g_aStudentCompositeLower[0]
    ReDim $g_aStudentCompositeUpper[0]
    ReDim $g_aStudentCompositeLowerWidth[0]
    ReDim $g_aStudentCompositeLowerHeight[0]
    ReDim $g_aStudentCompositeUpperWidth[0]
    ReDim $g_aStudentCompositeUpperHeight[0]
    ReDim $g_aStudentCompositeMouth[0]
    ReDim $g_aStudentCompositeArms[0]
    ReDim $g_aStudentCompositeEyes[0]
    ReDim $g_aStudentCompositeHeadTurned[0]
    ReDim $g_aStudentCompositeLowerKo[0]
    ReDim $g_aStudentExprMouth[0]
    ReDim $g_aStudentExprEyes[0]
    ReDim $g_aStudentExprArms[0]
    ReDim $g_aStudentFaceShakeX[0]
    ReDim $g_aStudentCompositeFaceShakeX[0]
    ReDim $g_aStudentHeadTintStep[0]
    ReDim $g_aStudentCompositeHeadTintStep[0]
    ReDim $g_aStudentHeadTintRgb[0]
    ReDim $g_aStudentCompositeHeadTintRgb[0]
    ReDim $g_aStudentHeadBobY[0]
    ReDim $g_aStudentCompositeHeadBobY[0]
    ReDim $g_aStudentHeadOffsetX[0]
    ReDim $g_aStudentHeadOffsetY[0]
    ReDim $g_aStudentCompositeHeadOffsetX[0]
    ReDim $g_aStudentCompositeHeadOffsetY[0]
    ; Versions par eleve remises a zero avec les composites (issue #737) : le
    ; bump global ci-dessus suffit a salir les composites de table, les compteurs
    ; individuels repartent donc de zero pour la nouvelle cohorte.
    ReDim $g_aStudentVisualVersion[0]
    ReDim $g_aStudentGlowBitmap[0]
    ReDim $g_aStudentActiveGlowBitmap[0]
    ReDim $g_aStudentSelectableGlowBitmap[0]
    ReDim $g_aStudentAttackGlowBitmap[0]
    ReDim $g_aStudentGlowStale[0]
    ReDim $g_aStudentGlowActive[0]
    $g_iStudentGlowBitmapW = 0
    $g_iStudentGlowBitmapH = 0
    $g_iStudentActiveGlowBitmapW = 0
    $g_iStudentActiveGlowBitmapH = 0
    $g_iStudentSelectableGlowBitmapW = 0
    $g_iStudentSelectableGlowBitmapH = 0
    $g_iStudentAttackGlowBitmapW = 0
    $g_iStudentAttackGlowBitmapH = 0
    $g_iStudentAttackGlowBakedRgb = -1
EndFunc

Func Student_DisposeBarsCache()
    For $i = 0 To UBound($g_aStudentBarsBitmap) - 1
        If $g_aStudentBarsBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentBarsBitmap[$i])
        EndIf
    Next
    For $i = 0 To UBound($g_aStudentBarsHostileBitmap) - 1
        If $g_aStudentBarsHostileBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentBarsHostileBitmap[$i])
        EndIf
    Next
    ReDim $g_aStudentBarsHostileBitmap[0]
    ReDim $g_aStudentBarsBitmap[0]
    ReDim $g_aStudentBarsWidth[0]
    ReDim $g_aStudentBarsHeight[0]
    ReDim $g_aStudentBarsOffsetX[0]
    ReDim $g_aStudentBarsAnchorOffsetX[0]
    ReDim $g_aStudentBarsStateAreaWidth[0]
    ReDim $g_aStudentBarsValuesStartOffsetX[0]
    ReDim $g_aStudentBarsHp[0]
    ReDim $g_aStudentBarsBoredom[0]
    ReDim $g_aStudentBarsStatePacked[0]
    ReDim $g_aStudentBarsPopStateMask[0]
    ReDim $g_aStudentBarsPopShift[0]
EndFunc

Func Student_InitBarsCache()
    Student_DisposeBarsCache()
    ReDim $g_aStudentBarsBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentBarsHostileBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentBarsWidth[UBound($g_aStudents)]
    ReDim $g_aStudentBarsHeight[UBound($g_aStudents)]
    ReDim $g_aStudentBarsOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentBarsAnchorOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentBarsStateAreaWidth[UBound($g_aStudents)]
    ReDim $g_aStudentBarsValuesStartOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentBarsHp[UBound($g_aStudents)]
    ReDim $g_aStudentBarsBoredom[UBound($g_aStudents)]
    ReDim $g_aStudentBarsStatePacked[UBound($g_aStudents)]
    ReDim $g_aStudentBarsPopStateMask[UBound($g_aStudents)]
    ReDim $g_aStudentBarsPopShift[UBound($g_aStudents)]

    For $i = 0 To UBound($g_aStudents) - 1
        Local $iAsset = 0
        Local $iSpriteWidth = 0
        Local $iSpriteHeight = 0
        Local $iDrawSpriteWidth = 0
        Local $iDrawSpriteHeight = 0
        Local $iStepWidth = 0
        Local $iPadLeft = 0
        Local $iPadRight = 0
        Local $iStateWidth = 0
        Local $iTotalWidth = 0
        Local $iValuesWidth = 0
        Local $iStateMask = Student_GetStateMask($i)
        If Student_GetBarLayoutMetrics($g_aStudents[$i][$STUDENT_HP] + $g_aStudents[$i][$STUDENT_BOREDOM], $iStateMask, $iAsset, $iSpriteWidth, $iSpriteHeight, $iDrawSpriteWidth, $iDrawSpriteHeight, $iStepWidth, $iPadLeft, $iPadRight, $iStateWidth, $iTotalWidth) Then
            $iValuesWidth = ($g_aStudents[$i][$STUDENT_HP] + $g_aStudents[$i][$STUDENT_BOREDOM]) * $iStepWidth
            $g_aStudentBarsValuesStartOffsetX[$i] = Int($iValuesWidth / 2)
            $g_aStudentBarsOffsetX[$i] = $iStateWidth + $iPadLeft + $g_aStudentBarsValuesStartOffsetX[$i]
            $g_aStudentBarsAnchorOffsetX[$i] = $g_aStudentBarsOffsetX[$i]
            $g_aStudentBarsStateAreaWidth[$i] = $iStateWidth
        Else
            $g_aStudentBarsOffsetX[$i] = 0
            $g_aStudentBarsAnchorOffsetX[$i] = 0
            $g_aStudentBarsStateAreaWidth[$i] = 0
            $g_aStudentBarsValuesStartOffsetX[$i] = 0
        EndIf

        $g_aStudentBarsHp[$i] = -1
        $g_aStudentBarsBoredom[$i] = -1
        $g_aStudentBarsStatePacked[$i] = -1
    Next
EndFunc

Func Student_RebuildCompositeCache()
    ; Nouvelle cohorte : les horloges d'effets d'etat de l'ancienne n'ont plus de
    ; sens et teindraient la tete d'un remplacant (US #1000). Avant le dispose,
    ; tant que les tableaux de teinte et de bond sont encore a la taille lue par
    ; les setters du module.
    StateFx_Reset()
    Student_DisposeCompositeCache()
    ReDim $g_aStudentCompositeLower[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeUpper[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeLowerWidth[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeLowerHeight[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeUpperWidth[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeUpperHeight[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeMouth[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeArms[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeEyes[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeHeadTurned[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeLowerKo[UBound($g_aStudents)]
    ReDim $g_aStudentExprMouth[UBound($g_aStudents)]
    ReDim $g_aStudentExprEyes[UBound($g_aStudents)]
    ReDim $g_aStudentExprArms[UBound($g_aStudents)]
    ReDim $g_aStudentFaceShakeX[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeFaceShakeX[UBound($g_aStudents)]
    ReDim $g_aStudentHeadTintStep[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeHeadTintStep[UBound($g_aStudents)]
    ReDim $g_aStudentHeadTintRgb[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeHeadTintRgb[UBound($g_aStudents)]
    ReDim $g_aStudentHeadBobY[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeHeadBobY[UBound($g_aStudents)]
    ReDim $g_aStudentHeadOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentHeadOffsetY[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeHeadOffsetX[UBound($g_aStudents)]
    ReDim $g_aStudentCompositeHeadOffsetY[UBound($g_aStudents)]
    For $i = 0 To UBound($g_aStudents) - 1
        $g_aStudentExprMouth[$i] = -1
        $g_aStudentExprEyes[$i] = -1
        $g_aStudentExprArms[$i] = -1
        $g_aStudentFaceShakeX[$i] = 0
        $g_aStudentHeadTintStep[$i] = 0
        ; Couleur de repli plutot que 0 : la teinte est MULTIPLICATIVE, un 0 y
        ; serait un noir. Le palier 0 ci-dessus suffit a ne rien teinter, cette
        ; couleur n'est donc jamais lue avant qu'un effet ne pose la sienne.
        $g_aStudentHeadTintRgb[$i] = $COLOR_STUDENT_HEAD_ANGER_RGB
        $g_aStudentHeadBobY[$i] = 0
        $g_aStudentHeadOffsetX[$i] = 0
        $g_aStudentHeadOffsetY[$i] = 0
    Next
    ReDim $g_aStudentGlowBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentActiveGlowBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentSelectableGlowBitmap[UBound($g_aStudents)]
    ; Le glow magenta n'est PAS cuit ici : il ne sert qu'aux cibles d'un lancer
    ; de « Concentration », le tableau reste vide jusqu'au premier (US #796).
    ; Idem pour le glow jaune : il ne sert qu'a l'eleve designe chouchou (US #904).
    ; Idem pour le contour d'attaque : il ne sert qu'au lanceur de l'attaque en
    ; cours de mise en scene (US #1006), et sa couleur n'est connue qu'a ce
    ; moment-la.
    ReDim $g_aStudentAttackGlowBitmap[UBound($g_aStudents)]
    ReDim $g_aStudentGlowStale[UBound($g_aStudents)]
    ReDim $g_aStudentGlowActive[UBound($g_aStudents)]

    For $i = 0 To UBound($g_aStudents) - 1
        $g_aStudentCompositeLower[$i] = Student_CreateCompositeLowerBitmap($i)
        $g_aStudentCompositeUpper[$i] = Student_CreateCompositeUpperBitmap($i)
        $g_aStudentGlowBitmap[$i] = Student_CreateGlowBitmap($i)
        $g_aStudentActiveGlowBitmap[$i] = Student_CreateActiveGlowBitmap($i)
        $g_aStudentSelectableGlowBitmap[$i] = Student_CreateSelectableGlowBitmap($i)
        $g_aStudentAttackGlowBitmap[$i] = 0
        $g_aStudentGlowStale[$i] = 0
        $g_aStudentGlowActive[$i] = False
        $g_aStudentCompositeLowerWidth[$i] = Render_ScaledSize($STUDENT_SEATED_BOX_WIDTH)
        $g_aStudentCompositeLowerHeight[$i] = Render_ScaledSize($STUDENT_SEATED_BOX_HEIGHT)
        $g_aStudentCompositeUpperWidth[$i] = Render_ScaledSize($STUDENT_SEATED_BOX_WIDTH)
        $g_aStudentCompositeUpperHeight[$i] = Render_ScaledSize($STUDENT_SEATED_BOX_HEIGHT)
        $g_aStudentCompositeMouth[$i] = Student_GetCurrentMouthId($i)
        $g_aStudentCompositeArms[$i] = Student_GetCurrentArmsIndex($i)
        $g_aStudentCompositeEyes[$i] = Student_GetCurrentEyesId($i)
        $g_aStudentCompositeHeadTurned[$i] = Student_IsHeadTurned($i)
        $g_aStudentCompositeFaceShakeX[$i] = 0
        $g_aStudentCompositeHeadTintStep[$i] = 0
        $g_aStudentCompositeHeadBobY[$i] = 0
        $g_aStudentCompositeLowerKo[$i] = Student_IsKo($i)
    Next

    If UBound($g_aStudentGlowBitmap) > 0 And $g_aStudentGlowBitmap[0] <> 0 Then
        $g_iStudentGlowBitmapW = _GDIPlus_ImageGetWidth($g_aStudentGlowBitmap[0])
        $g_iStudentGlowBitmapH = _GDIPlus_ImageGetHeight($g_aStudentGlowBitmap[0])
    EndIf
    If UBound($g_aStudentActiveGlowBitmap) > 0 And $g_aStudentActiveGlowBitmap[0] <> 0 Then
        $g_iStudentActiveGlowBitmapW = _GDIPlus_ImageGetWidth($g_aStudentActiveGlowBitmap[0])
        $g_iStudentActiveGlowBitmapH = _GDIPlus_ImageGetHeight($g_aStudentActiveGlowBitmap[0])
    EndIf
    If UBound($g_aStudentSelectableGlowBitmap) > 0 And $g_aStudentSelectableGlowBitmap[0] <> 0 Then
        $g_iStudentSelectableGlowBitmapW = _GDIPlus_ImageGetWidth($g_aStudentSelectableGlowBitmap[0])
        $g_iStudentSelectableGlowBitmapH = _GDIPlus_ImageGetHeight($g_aStudentSelectableGlowBitmap[0])
    EndIf

    Student_InitBarsCache()
EndFunc

Func Student_CreateGlowSourceBitmap($iIndex)
    Local $iWidth = $STUDENT_SEATED_BOX_WIDTH
    Local $iHeight = $STUDENT_SEATED_BOX_HEIGHT
    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    Render_ConfigurePixelArtGraphics($hGraphics)

    If $g_aStudentCompositeLower[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aStudentCompositeLower[$iIndex], 0, 0, _GDIPlus_ImageGetWidth($g_aStudentCompositeLower[$iIndex]), _
                _GDIPlus_ImageGetHeight($g_aStudentCompositeLower[$iIndex]), 0, 0, $iWidth, $iHeight)
    Else
        Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, -$STUDENT_SEATED_BOX_LEFT, -$STUDENT_SEATED_BOX_TOP)
    EndIf

    If $g_aStudentCompositeUpper[$iIndex] <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aStudentCompositeUpper[$iIndex], 0, 0, _GDIPlus_ImageGetWidth($g_aStudentCompositeUpper[$iIndex]), _
                _GDIPlus_ImageGetHeight($g_aStudentCompositeUpper[$iIndex]), 0, 0, $iWidth, $iHeight)
    Else
        Student_DrawCompositeUpperToGraphics($hGraphics, $iIndex, -$STUDENT_SEATED_BOX_LEFT, -$STUDENT_SEATED_BOX_TOP)
    EndIf

    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

Func Student_CreateGlowBitmap($iIndex)
    Local $hSourceBitmap = Student_CreateGlowSourceBitmap($iIndex)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_GetStudentHoverGlowKernel()
    Local $iPadding = 5
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Student_CreateActiveGlowBitmap($iIndex)
    Local $hSourceBitmap = Student_CreateGlowSourceBitmap($iIndex)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_GetGlowKernel($JAMES_GLOW_COLOR_RGB)
    Local $iPadding = $JAMES_GLOW_PADDING
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

Func Student_CreateSelectableGlowBitmap($iIndex)
    Local $hSourceBitmap = Student_CreateGlowSourceBitmap($iIndex)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_GetStudentSelectableGlowKernel()
    Local $iPadding = $JAMES_GLOW_PADDING - 1
    If $iPadding < 1 Then
        $iPadding = 1
    EndIf
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

; Contour du lanceur d'une attaque d'eleve (US #1006). Meme geometrie que celui
; du chouchou -- un seul anneau, noyau de James, padding commun -- mais sa
; COULEUR est un parametre : elle change d'une attaque a l'autre.
Func Student_CreateAttackGlowBitmap($iIndex, $iRgb)
    Local $hSourceBitmap = Student_CreateGlowSourceBitmap($iIndex)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $aKernelOffsets = Render_GetJamesGlowKernel($iRgb, $STUDENT_ATTACK_GLOW_RING_COUNT)
    Local $hGlowBitmap = Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $JAMES_GLOW_PADDING, 24)
    _GDIPlus_BitmapDispose($hSourceBitmap)
    Return $hGlowBitmap
EndFunc

; Cuit le contour d'attaque de l'eleve s'il ne l'est pas deja. Appelee a
; l'armement de la mise en scene, jamais par frame : la convolution ne doit pas
; tomber dans la boucle de rendu.
;
; CHANGEMENT DE COULEUR : les bitmaps cuits portent une teinte, ils ne valent
; donc plus rien des qu'une attaque en reclame une autre -- tout le tableau est
; jete d'un coup. Une seule attaque etant mise en scene a la fois, cela revient
; en pratique a jeter un unique bitmap. Le noyau de convolution, lui, est
; memoise par couleur ET par nombre d'anneaux dans Render_GetJamesGlowKernel :
; alterner rouge et bleu au fil des attaques ne le recalcule pas.
Func Student_EnsureAttackGlowBitmap($iIndex, $iRgb)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentAttackGlowBitmap) Then
        Return
    EndIf

    If Int($iRgb) <> Int($g_iStudentAttackGlowBakedRgb) Then
        Student_DisposeAttackGlowBitmaps()
        $g_iStudentAttackGlowBakedRgb = Int($iRgb)
    EndIf

    ; Contour deja cuit mais perime (issue #1305) : la silhouette a change depuis
    ; sa cuisson, il est recuit plutot que repris tel quel.
    Local $bStale = ($iIndex < UBound($g_aStudentGlowStale) _
            And BitAND($g_aStudentGlowStale[$iIndex], $STUDENT_GLOW_STALE_ATTACK) <> 0)
    If $g_aStudentAttackGlowBitmap[$iIndex] <> 0 And Not $bStale Then
        Return
    EndIf

    Local $hGlow = Student_CreateAttackGlowBitmap($iIndex, $iRgb)
    If $hGlow = 0 Then
        Return
    EndIf

    If $g_aStudentAttackGlowBitmap[$iIndex] <> 0 Then Render_DisposeGlowBitmap($g_aStudentAttackGlowBitmap[$iIndex])
    $g_aStudentAttackGlowBitmap[$iIndex] = $hGlow
    Student_ClearGlowStale($iIndex, $STUDENT_GLOW_STALE_ATTACK)
    If $g_iStudentAttackGlowBitmapW < 1 Then
        $g_iStudentAttackGlowBitmapW = _GDIPlus_ImageGetWidth($hGlow)
        $g_iStudentAttackGlowBitmapH = _GDIPlus_ImageGetHeight($hGlow)
    EndIf
EndFunc

; Jette les contours d'attaque cuits, en gardant le tableau a sa taille. Les
; dimensions communes repartent a zero avec eux : elles sont relues sur le
; premier bitmap de la teinte suivante.
Func Student_DisposeAttackGlowBitmaps()
    For $i = 0 To UBound($g_aStudentAttackGlowBitmap) - 1
        If $g_aStudentAttackGlowBitmap[$i] <> 0 Then
            Render_DisposeGlowBitmap($g_aStudentAttackGlowBitmap[$i])
            $g_aStudentAttackGlowBitmap[$i] = 0
        EndIf
    Next
    $g_iStudentAttackGlowBitmapW = 0
    $g_iStudentAttackGlowBitmapH = 0
EndFunc

Func Student_ShouldGlow($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowActive) Then
        Return False
    EndIf
    If Not State_IsStudentActive($iIndex) Then
        Return False
    EndIf
    Return ($g_aStudentGlowActive[$iIndex] Or (Scene_IsStudentSelectionMode() And $iIndex = $g_tEngine[$ENGINE_HOVER_STUDENT]))
EndFunc

; Point de passage unique de la remise a zero de la 1ere selection du changement
; de place : la place VIDE eventuellement retenue (US #994) est effacee ici, donc
; Hud_ClearSelection, le changement de scene et le changement de classe la
; nettoient sans code supplementaire.
Func Student_ClearActiveGlowSelection()
    For $i = 0 To UBound($g_aStudentGlowActive) - 1
        $g_aStudentGlowActive[$i] = False
    Next
    Scene_ClearSwapEmptyTableSelection()
EndFunc

Func Student_GetActiveGlowSelectedIndex()
    For $i = 0 To UBound($g_aStudentGlowActive) - 1
        If $g_aStudentGlowActive[$i] Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Student_ToggleActiveGlowSelection($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowActive) Then
        Return False
    EndIf
    If Not State_IsStudentActive($iIndex) Then
        Return False
    EndIf

    If $g_aStudentGlowActive[$iIndex] Then
        $g_aStudentGlowActive[$iIndex] = False
        Return True
    EndIf

    Student_ClearActiveGlowSelection()
    $g_aStudentGlowActive[$iIndex] = True
    Return True
EndFunc

Func Student_ShouldShowSelectableGlow($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return False
    EndIf
    If Not State_IsStudentActive($iIndex) Then
        Return False
    EndIf
    If $g_aStudentGlowActive[$iIndex] Then
        Return False
    EndIf
    If $iIndex = $g_tEngine[$ENGINE_HOVER_STUDENT] Then
        Return False
    EndIf
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_NONE Then
        Return False
    EndIf
    Return Scene_IsStudentSelectionMode()
EndFunc

Func Student_CreateCompositeLowerBitmap($iIndex)
    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap(Render_ScaledSize($STUDENT_SEATED_BOX_WIDTH), Render_ScaledSize($STUDENT_SEATED_BOX_HEIGHT), $hGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    Render_ConfigurePixelArtGraphics($hGraphics)

    Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, Render_ScaledOffset(-$STUDENT_SEATED_BOX_LEFT), Render_ScaledOffset(-$STUDENT_SEATED_BOX_TOP))

    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

Func Student_CreateCompositeUpperBitmap($iIndex)
    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap(Render_ScaledSize($STUDENT_SEATED_BOX_WIDTH), Render_ScaledSize($STUDENT_SEATED_BOX_HEIGHT), $hGraphics)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    Render_ConfigurePixelArtGraphics($hGraphics)

    Student_DrawCompositeUpperToGraphics($hGraphics, $iIndex, Render_ScaledOffset(-$STUDENT_SEATED_BOX_LEFT), Render_ScaledOffset(-$STUDENT_SEATED_BOX_TOP))

    _GDIPlus_GraphicsDispose($hGraphics)
    Return $hBitmap
EndFunc

; --- Couches d'un look (issue #1266) -----------------------------------------
; Seul endroit ou vivent l'ordre et la place des couches du sprite eleve. Les
; fonctions par index ci-dessous resolvent l'etat de jeu de l'eleve (KO, marche,
; expression...) puis les appellent ; l'editeur de skin du forum les appelle sur
; un look libre (BestiaryScreen.au3).

; Corps : jambes et torse (peau), haut puis bas repeints.
Func Student_DrawLookBodyToGraphics($hGraphics, $iSkinRgb, $hTopLayer, $hBottomLayer, $iDstX, $iDstY)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_LEGS, 0, 0, 8, 5, $iDstX + Render_ScaledSize($STUDENT_LAYER_LEGS_OFFSET_X), $iDstY + Render_ScaledSize($STUDENT_LAYER_LEGS_OFFSET_Y), $iSkinRgb)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_TORSO, 0, 0, 10, 5, $iDstX + Render_ScaledSize($STUDENT_LAYER_TORSO_OFFSET_X), $iDstY + Render_ScaledSize($STUDENT_LAYER_TORSO_OFFSET_Y), $iSkinRgb)
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hTopLayer, $STUDENT_TINT_LAYER_W[$STUDENT_TINT_TOP], $STUDENT_TINT_LAYER_H[$STUDENT_TINT_TOP], $iDstX + Render_ScaledOffset($STUDENT_LAYER_TOP_OFFSET_X), $iDstY + Render_ScaledOffset($STUDENT_LAYER_TOP_OFFSET_Y))
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hBottomLayer, $STUDENT_TINT_LAYER_W[$STUDENT_TINT_BOTTOM], $STUDENT_TINT_LAYER_H[$STUDENT_TINT_BOTTOM], $iDstX + Render_ScaledSize($STUDENT_LAYER_BOTTOM_OFFSET_X), $iDstY + Render_ScaledSize($STUDENT_LAYER_BOTTOM_OFFSET_Y))
EndFunc

; Pieds : image $iFootFrame de foot.png.
Func Student_DrawLookFeetToGraphics($hGraphics, $iFootFrame, $iDstX, $iDstY)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_FOOT, $iFootFrame * 11, 0, 11, 5, $iDstX + Render_ScaledSize($STUDENT_LAYER_FOOT_OFFSET_X), $iDstY + Render_ScaledSize($STUDENT_LAYER_FOOT_OFFSET_Y))
EndFunc

; Bras : colonne $iArms de bras.png.
Func Student_DrawLookArmsToGraphics($hGraphics, $iSex, $iArms, $iSkinRgb, $iDstX, $iDstY)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_ARMS, $iArms * 17, $iSex * 19, 17, 19, $iDstX + Render_ScaledOffset($STUDENT_LAYER_ARMS_OFFSET_X), $iDstY + Render_ScaledOffset($STUDENT_LAYER_ARMS_OFFSET_Y), $iSkinRgb)
EndFunc

; Groupe tete : tete, yeux, bouche ($STUDENT_MOUTH_NONE : sautee), cheveux.
; $iFaceShakeX (px ecran) ne decale que les yeux et la bouche.
Func Student_DrawLookHeadToGraphics($hGraphics, $iSex, $iHeadId, $iEyesId, $iMouthId, $hHairLayer, $iSkinRgb, $iFaceShakeX, $iDstX, $iDstY)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_HEAD, $iHeadId * $STUDENT_HEAD_WIDTH, 0, $STUDENT_HEAD_WIDTH, 10, $iDstX + Render_ScaledOffset($STUDENT_LAYER_HEAD_OFFSET_X), $iDstY + Render_ScaledOffset($STUDENT_LAYER_HEAD_OFFSET_Y), $iSkinRgb)
    Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_EYES, $iEyesId * 8, 0, 8, 5, $iDstX + Render_ScaledOffset($STUDENT_LAYER_EYES_OFFSET_X) + $iFaceShakeX, $iDstY + Render_ScaledOffset($STUDENT_LAYER_EYES_OFFSET_Y), $iSkinRgb)
    If $iMouthId <> $STUDENT_MOUTH_NONE Then
        Render_DrawStudentLayerToGraphics($hGraphics, $ASSET_STUDENT_MOUTH, $iMouthId * 7, $iSex * 5, 7, 5, $iDstX + Render_ScaledOffset($STUDENT_LAYER_MOUTH_OFFSET_X) + $iFaceShakeX, $iDstY + Render_ScaledOffset($STUDENT_LAYER_MOUTH_OFFSET_Y), $iSkinRgb)
    EndIf
    Render_DrawStudentBitmapLayerSizedToGraphics($hGraphics, $hHairLayer, $STUDENT_TINT_LAYER_W[$STUDENT_TINT_HAIR], $STUDENT_TINT_LAYER_H[$STUDENT_TINT_HAIR], $iDstX + Render_ScaledOffset($STUDENT_LAYER_HAIR_OFFSET_X), $iDstY + Render_ScaledOffset($STUDENT_LAYER_HAIR_OFFSET_Y))
EndFunc

Func Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    Student_DrawLookBodyToGraphics($hGraphics, Student_GetSkinRgb($iIndex), $g_aStudentTintLayers[$iIndex][$STUDENT_TINT_TOP], _
            $g_aStudentTintLayers[$iIndex][$STUDENT_TINT_BOTTOM], $iDstX, $iDstY)

    ; Eleve KO (US #858) : ses bras sont dessines avec le BAS du sprite, donc
    ; derriere le plateau de sa table (intercale entre le bas et le haut par
    ; Render_DrawTableGroupDirect). Ils restent au-dessus du torse et des
    ; vetements, comme dans le haut du sprite. Le haut ne les dessine plus
    ; (cf. Student_DrawCompositeUpperToGraphics).
    If Student_IsKo($iIndex) Then
        Student_DrawUpperArmsToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    EndIf

    ; Debout a cote de sa chaise (issue #652) : aucune marche a animer, on
    ; n'affiche pas du tout ASSET_STUDENT_FOOT (pas meme une frame figee).
    If StudentWalk_IsStanding($iIndex) Then
        Return
    EndIf
    Local $iFootFrame = 0
    ; Animation « walk » de l'original (US #1162) : les pieds suivent l'image de
    ; marche ; sur les images 0 et 4 (pieds joints), rien a dessiner. A l'arret
    ; (acteur d'entree au fondu, depart differe...) : pieds joints aussi.
    If Not $g_aStudents[$iIndex][$STUDENT_SEATED] Then
        $iFootFrame = WalkCadence_StudentFootFrame(Student_GetWalkStep($iIndex))
        If $iFootFrame < 0 Then Return
    EndIf
    Student_DrawLookFeetToGraphics($hGraphics, $iFootFrame, $iDstX, $iDstY)
EndFunc

; $iArmsIndex = -1 : pose deduite de l'etat de l'eleve (Student_GetCurrentArmsIndex).
; Eleve KO (US #858) : les bras deduits partent dans le BAS du sprite pour passer
; derriere le plateau de sa table, le haut ne les dessine donc plus. Une pose
; imposee par l'appelant (vignette de carte, hors table) reste dessinee ici.
; Main levee (US #860) : le bras monte le long de la tete, il doit donc passer
; DEVANT elle -- ses bras sont alors dessines apres le groupe tete, et non avant.
Func Student_DrawCompositeUpperToGraphics($hGraphics, $iIndex, $iDstX, $iDstY, $iArmsIndex = -1)
    Local $iResolvedArms = ($iArmsIndex >= 0) ? $iArmsIndex : Student_GetCurrentArmsIndex($iIndex)
    Local $bArmsOverHead = ($iResolvedArms = $STUDENT_ARMS_RAISE_HAND)
    Local $bDrawArms = ($iArmsIndex >= 0 Or Not Student_IsKo($iIndex))

    If $bDrawArms And Not $bArmsOverHead Then
        Student_DrawUpperArmsToGraphics($hGraphics, $iIndex, $iDstX, $iDstY, $iResolvedArms)
    EndIf
    ; Tour de tete (US #741) : cuit dans le composite, bras et corps inchanges.
    If Student_IsHeadTurned($iIndex) Then
        Student_DrawUpperHeadGroupMirroredToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    Else
        Student_DrawUpperHeadGroupToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    EndIf
    If $bDrawArms And $bArmsOverHead Then
        Student_DrawUpperArmsToGraphics($hGraphics, $iIndex, $iDstX, $iDstY, $iResolvedArms)
    EndIf
EndFunc

; Bras seuls du haut du sprite (issue #707) : scindes du groupe tete pour que
; l'eleve debout a l'arrivee puisse flipper la seule tete sans bouger les bras.
Func Student_DrawUpperArmsToGraphics($hGraphics, $iIndex, $iDstX, $iDstY, $iArmsIndex = -1)
    If $iArmsIndex < 0 Then
        $iArmsIndex = Student_GetCurrentArmsIndex($iIndex)
    EndIf
    ; Rire debout (issue #1487) : les bras montent quand la tete descend.
    $iDstY += Render_ScaledOffset(StateFx_LaughArmsY(Student_GetHeadBobY($iIndex), $g_aStudents[$iIndex][$STUDENT_SEATED]))
    Student_DrawLookArmsToGraphics($hGraphics, $g_aStudents[$iIndex][$STUDENT_SEX], $iArmsIndex, Student_GetSkinRgb($iIndex), $iDstX, $iDstY)
EndFunc

; --- Eleve debout (issue #1295) ----------------------------------------------
; Un eleve plante debout (arrivee en classe, appel au tableau, coin) n'a ni
; table entre le bas et le haut de son sprite, ni pieds a animer : tout son
; corps tient en un seul dessin, toujours dans le meme ordre. Jusqu'a cette US
; ce dessin etait rejoue couche par couche a chaque frame -- neuf agrandissements
; par eleve, et toute la classe est debout pendant l'arrivee en cours.

; Dessin complet de l'eleve debout : bas sans les pieds (bras compris s'il est
; KO, US #858), bras, puis groupe tete -- tourne a droite quand $bLookRight
; (regard de l'attente a l'arrivee, issue #707). SEUL endroit ou vit cet ordre :
; le dessin direct et la cuisson du composite passent tous deux par ici.
Func Student_DrawStandingToGraphics($hGraphics, $iIndex, $iDstX, $iDstY, $bLookRight)
    Student_DrawCompositeLowerToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    ; Eleve KO (US #858) : ses bras ont deja ete dessines avec le bas du
    ; sprite, ne pas les repasser ici.
    If Not Student_IsKo($iIndex) Then
        Student_DrawUpperArmsToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    EndIf
    If $bLookRight Then
        Student_DrawUpperHeadGroupMirroredToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    Else
        Student_DrawUpperHeadGroupToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    EndIf
EndFunc

; Composite de l'eleve debout, a blitter en 1:1 au coin de sa boite
; ($STUDENT_STANDING_BOX_LEFT/TOP), ou 0 quand le dessin doit rester direct :
;   - tete deplacee par une animation (bond, decalage libre) : le dessin direct
;     n'est pas borne a la boite du composite, le bitmap le rognerait ;
;   - cuisson impossible.
; La cle porte tout ce que lit Student_DrawStandingToGraphics et qui peut changer
; au fil du cours ; le look lui-meme (peau, vetements, cheveux) ne change qu'avec
; la cohorte, et Student_DisposeCompositeCache jette alors ces bitmaps.
; Ni fondu ni grisage ne sont cuits : l'appelant garde le dessin direct pour un
; eleve fondu ou battu (cf. Render_DrawWalkingStudent).
Func Student_EnsureStandingComposite($iIndex, $bLookRight)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then Return 0
    If Student_GetHeadBobY($iIndex) <> 0 Or Student_GetHeadOffsetX($iIndex) <> 0 Or Student_GetHeadOffsetY($iIndex) <> 0 Then
        Return 0
    EndIf

    ; La couleur de teinte ne compte que si un palier est pose.
    Local $iTintStep = Student_GetHeadTintStep($iIndex)
    Local $iTintRgb = ($iTintStep > 0 ? Student_GetHeadTintRgb($iIndex) : 0)
    Local $sKey = (Student_IsKo($iIndex) ? 1 : 0) & "|" & Student_GetCurrentArmsIndex($iIndex) & "|" & _
            Student_GetCurrentMouthId($iIndex) & "|" & Student_GetCurrentEyesId($iIndex) & "|" & _
            Student_GetFaceShakeX($iIndex) & "|" & $iTintStep & "|" & $iTintRgb & "|" & ($bLookRight ? 1 : 0)

    If $iIndex >= UBound($g_aStudentStandingBitmap) Then
        ReDim $g_aStudentStandingBitmap[UBound($g_aStudents)]
        ReDim $g_aStudentStandingKey[UBound($g_aStudents)]
    EndIf
    If $g_aStudentStandingBitmap[$iIndex] <> 0 And $g_aStudentStandingKey[$iIndex] == $sKey Then
        Return $g_aStudentStandingBitmap[$iIndex]
    EndIf

    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap(Render_ScaledSize($STUDENT_STANDING_BOX_WIDTH), Render_ScaledSize($STUDENT_STANDING_BOX_HEIGHT), $hGraphics)
    If $hBitmap = 0 Then Return 0
    Render_ConfigurePixelArtGraphics($hGraphics)
    ; Un composite est un CACHE : il se cuit opaque et non grise, quel que soit
    ; le marcheur en cours de rendu (cf. Render_DrawStudentUpperSprite).
    Local $fWalkAlpha = $g_fStudentWalkDrawAlpha
    Local $bWalkDefeated = $g_bStudentWalkDrawDefeated
    $g_fStudentWalkDrawAlpha = 1.0
    $g_bStudentWalkDrawDefeated = False
    Student_DrawStandingToGraphics($hGraphics, $iIndex, Render_ScaledOffset(-$STUDENT_STANDING_BOX_LEFT), _
            Render_ScaledOffset(-$STUDENT_STANDING_BOX_TOP), $bLookRight)
    $g_fStudentWalkDrawAlpha = $fWalkAlpha
    $g_bStudentWalkDrawDefeated = $bWalkDefeated
    _GDIPlus_GraphicsDispose($hGraphics)

    If $g_aStudentStandingBitmap[$iIndex] <> 0 Then
        _GDIPlus_BitmapDispose($g_aStudentStandingBitmap[$iIndex])
    EndIf
    $g_aStudentStandingBitmap[$iIndex] = $hBitmap
    $g_aStudentStandingKey[$iIndex] = $sKey
    Return $hBitmap
EndFunc

Func Student_DisposeStandingComposites()
    For $i = 0 To UBound($g_aStudentStandingBitmap) - 1
        If $g_aStudentStandingBitmap[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_aStudentStandingBitmap[$i])
        EndIf
    Next
    ReDim $g_aStudentStandingBitmap[0]
    ReDim $g_aStudentStandingKey[0]
EndFunc

; Image de l'animation « walk » d'un eleve qui marche (marcheur, ou retardataire
; en cours d'entree), -1 a l'arret.
Func Student_GetWalkStep($iIndex)
    Local $iStep = StudentWalk_GetWalkStep($iIndex)
    If $iStep >= 0 Then Return $iStep
    Return LateStudent_GetEntranceWalkStep($iIndex)
EndFunc

; Colonne de bras a dessiner pour un eleve (US #733) : les poses liees a l'etat
; de jeu (ennui) ne valent qu'a sa table ; debout / en marche il garde la pose
; au repos. Point d'extension unique pour les futures poses (ecriture...).
Func Student_GetCurrentArmsIndex($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return $STUDENT_ARMS_IDLE_STAND
    EndIf
    ; Eleve KO (US #858) : pose au repos (1ere colonne de la feuille), et comme
    ; pour ses yeux et sa bouche l'etat passe avant toute surcharge d'expression.
    If Student_IsKo($iIndex) Then
        Return $STUDENT_ARMS_IDLE_STAND
    EndIf
    ; Eleve tetanise (issue #1284, Student.hx l. 783 : skin.arms.setFrame(0)) :
    ; meme pose au repos, et meme rang que le KO -- il est « insensible a tout ».
    If State_StudentHasEtat($iIndex, $STUDENT_ETAT_ID_TETANIZED) Then
        Return $STUDENT_ARMS_IDLE_STAND
    EndIf
    If $iIndex < UBound($g_aStudentExprArms) And Int($g_aStudentExprArms[$iIndex]) >= 0 Then
        Return Int($g_aStudentExprArms[$iIndex])
    EndIf

    ; Main levee (US #860) : tant que la demande attend la reponse du prof. Passe
    ; apres la surcharge d'expression, comme les poses deduites de l'ennui : une
    ; animation qui impose une pose a l'eleve reste maitresse de ses bras. Assis
    ; seulement (Student.hx l. 762, atSeat()) : debout, le bras retombe.
    If RaiseHand_IsStudentRaising($iIndex) And $g_aStudents[$iIndex][$STUDENT_SEATED] Then
        Return $STUDENT_ARMS_RAISE_HAND
    EndIf

    If Not $g_aStudents[$iIndex][$STUDENT_SEATED] Then
        ; En marche : les bras jouent l'animation « walk » (US #1162) ; a l'arret,
        ; ils retombent sur son image 0, la pose au repos.
        Local $iStep = Student_GetWalkStep($iIndex)
        If $iStep >= 0 Then Return WalkCadence_StudentArmsColumn($iStep)
        Return $STUDENT_ARMS_IDLE_STAND
    EndIf

    ; Etat « Exercice » (US #878) : tant qu'il le porte, l'eleve ECRIT -- c'est sa
    ; pose normale, pas une animation de mise en scene, et elle passe donc avant les
    ; poses d'ennui. Les cas ou il n'ecrit pas (KO, endormi, debout, ou pose imposee
    ; par une autre animation) sont deja sortis au-dessus ou traites par le drapeau
    ; lui-meme, cuit une fois par frame (cf. Exercise_UpdateWriting).
    Local $iExerciseArms = Exercise_GetStudentWriteArmsIndex($iIndex)
    If $iExerciseArms >= 0 Then
        Return $iExerciseArms
    EndIf

    Local $iBoredom = Int($g_aStudents[$iIndex][$STUDENT_BOREDOM])
    If $iBoredom >= $STUDENT_BOREDOM_HOLD_HEAD_MIN Then
        Return $STUDENT_ARMS_HOLD_HEAD
    EndIf
    If $iBoredom >= $STUDENT_BOREDOM_CROSSED_ARMS_MIN Then
        Return $STUDENT_ARMS_CROSSED
    EndIf
    Return $STUDENT_ARMS_IDLE_SEATED
EndFunc

; Groupe tete (tete, yeux, bouche, cheveux) du haut du sprite (issue #707).
; Dessine tel quel dans l'orientation par defaut ; tete tournee, il passe par
; Student_DrawUpperHeadGroupMirroredToGraphics ci-dessous.
Func Student_DrawUpperHeadGroupToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    Local $iSexRow = $g_aStudents[$iIndex][$STUDENT_SEX]
    ; Tete de l'eleve KO (US #856) : le groupe entier glisse d'1 px vers la
    ; gauche et vers le bas. Applique ici, sur l'ancre du groupe, pour que les
    ; couches restent calees les unes sur les autres.
    If Student_IsKo($iIndex) Then
        $iDstX += Render_ScaledOffset($STUDENT_KO_HEAD_OFFSET_X)
        $iDstY += Render_ScaledOffset($STUDENT_KO_HEAD_OFFSET_Y)
    EndIf
    ; Bond de la tete du mort de rire (US #1000) : meme principe que le decalage
    ; KO ci-dessus, applique sur l'ancre du GROUPE pour que les quatre couches
    ; descendent ensemble -- un visage qui glisserait seul dans sa tete est ce que
    ; fait le tremblement, pas ce que demande le rire.
    $iDstY += Render_ScaledOffset(Student_GetHeadBobY($iIndex))
    ; Decalage libre pose par une animation (US #1007) : meme ancre que les deux
    ; ci-dessus, il s'y AJOUTE au lieu de les remplacer -- une mise en scene n'a
    ; pas a savoir si sa cible est KO ou morte de rire.
    $iDstX += Render_ScaledOffset(Student_GetHeadOffsetX($iIndex))
    $iDstY += Render_ScaledOffset(Student_GetHeadOffsetY($iIndex))
    ; Teinte de la tete (US #1000, couleur libre depuis #1007) : posee autour des
    ; SEULES couches de la tete, donc ici et pas plus haut dans le rendu -- les
    ; bras du meme composite ne se teintent pas. Remise a 0 en sortie : les deux
    ; valeurs voyagent par global (cf. $g_iStudentHeadTintDrawStep), les laisser
    ; trainer teinterait le sprite suivant.
    $g_iStudentHeadTintDrawStep = Student_GetHeadTintStep($iIndex)
    $g_iStudentHeadTintDrawRgb = Student_GetHeadTintRgb($iIndex)
    ; Visage qui tremble (US #952) : les seules couches yeux et bouche glissent
    ; horizontalement, la tete et les cheveux restent ou ils sont. Sous le miroir
    ; d'un tour de tete le decalage part de l'autre cote (la transformation vaut
    ; pour tout le groupe) : aucune animation ne combine les deux aujourd'hui.
    Local $iFaceShakeX = Render_ScaledOffset(Student_GetFaceShakeX($iIndex))
    ; Bouche absente (eleve KO) : $STUDENT_MOUTH_NONE, la couche est sautee.
    Student_DrawLookHeadToGraphics($hGraphics, $iSexRow, $g_aStudents[$iIndex][$STUDENT_HEAD_ID], Student_GetCurrentEyesId($iIndex), _
            Student_GetCurrentMouthId($iIndex), $g_aStudentTintLayers[$iIndex][$STUDENT_TINT_HAIR], Student_GetSkinRgb($iIndex), _
            $iFaceShakeX, $iDstX, $iDstY)
    $g_iStudentHeadTintDrawStep = 0
    $g_iStudentHeadTintDrawRgb = 0
EndFunc

; Meme groupe tete, dessine sous un miroir horizontal autour de son propre centre
; (12 px de large, dessine en $iDstX) : la tete tourne, le corps ne bouge pas.
; Deux appelants : l'attente debout a l'arrivee, tous regards en meme temps
; (issue #707), et le tour de tete individuel d'un eleve assis (US #741).
; Le miroir est defait par son inverse exact (et non ResetTransform) pour ne pas
; ecraser un transform exterieur comme le shake de scene (#703).
Func Student_DrawUpperHeadGroupMirroredToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    Local $iHeadCenterX = $iDstX + Int(Render_ScaledSize($STUDENT_HEAD_WIDTH) / 2)
    Local $iMirrorX = $iHeadCenterX * 2
    _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorX, 0)
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    Student_DrawUpperHeadGroupToGraphics($hGraphics, $iIndex, $iDstX, $iDstY)
    _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    _GDIPlus_GraphicsTranslateTransform($hGraphics, -$iMirrorX, 0)
EndFunc

; --- Expression imposee par un evenement (US #745) ---------------------------
; Bouche, yeux et pose de bras forces sur un eleve le temps d'un effet (lancer
; d'objet, reception). Passer -1 sur un champ le laisse deduit de l'etat de jeu.
; Le composite haut est recuit par Student_EnsureCompositeUpper, qui suit ces
; trois valeurs comme les autres.
Func Student_SetExpression($iIndex, $iMouthId, $iEyesId, $iArmsIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentExprMouth) Then Return
    $g_aStudentExprMouth[$iIndex] = $iMouthId
    $g_aStudentExprEyes[$iIndex] = $iEyesId
    $g_aStudentExprArms[$iIndex] = $iArmsIndex
EndFunc

Func Student_ClearExpression($iIndex)
    Student_SetExpression($iIndex, -1, -1, -1)
EndFunc

; Surcharge de la SEULE bouche, yeux et bras laisses tels quels. Sert l'alternance
; de bouche des mises en scene d'attaque (US #1008), qui doit faire remuer la
; bouche sans JAMAIS toucher a la pose de bras : un changement de bras perime les
; contours de glow et fait recuire celui qui est affiche (cf. $bSilhouetteChanged
; dans Student_EnsureCompositeUpper), ce qui n'a pas sa place a 150 ms d'intervalle.
Func Student_SetExpressionMouth($iIndex, $iMouthId)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentExprMouth) Then Return
    $g_aStudentExprMouth[$iIndex] = $iMouthId
EndFunc

; --- Tremblement du visage (US #952) -----------------------------------------
; Decalage horizontal en px MONDE des seules couches yeux et bouche : le visage
; tremble dans une tete qui, elle, ne bouge pas. 0 = a sa place.
; Comme la bouche et les yeux, la valeur est cuite dans le composite haut : la
; poser le perime (cf. Student_EnsureCompositeUpper), au meme titre qu'un
; changement d'expression. Un basculement toutes les 50 ms sur UN eleve recuit
; donc son seul bitmap, sans toucher aux contours de glow (la silhouette ne
; change pas).
Func Student_SetFaceShakeX($iIndex, $iDx)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentFaceShakeX) Then Return
    $g_aStudentFaceShakeX[$iIndex] = Int($iDx)
EndFunc

; Le regard a gauche de l'eleve au repos (issue #1284) passe par le meme
; decalage : lookAt(x < 0) de l'original fait glisser le visage d'un pixel. Il ne
; se cumule jamais avec un tremblement, qui remet le regard au repos a 0.
Func Student_GetFaceShakeX($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentFaceShakeX) Then Return 0
    If Student_GetRestLook($iIndex) < 0 Then Return -1
    Return Int($g_aStudentFaceShakeX[$iIndex])
EndFunc

; --- Regard au repos (issue #1284) --------------------------------------------
; -1, 0 ou +1 (cf. $g_aStudentRestLook). Hors de la classe il vaut toujours 0 :
; son pilote ne tourne qu'en cours, et les ecrans qui rejouent un sprite d'eleve
; (bilan, cartes) ne doivent pas heriter du dernier regard.
Func Student_GetRestLook($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentRestLook) Then Return 0
    If Int($g_aStudentRestLook[$iIndex]) = 0 Then Return 0
    If Not Scene_IsSchool() Then Return 0
    Return Int($g_aStudentRestLook[$iIndex])
EndFunc

Func Student_SetRestLook($iIndex, $iLook)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentRestLook) Then Return
    $g_aStudentRestLook[$iIndex] = Int($iLook)
EndFunc

; Une pose (bouche, yeux ou bras) est-elle posee sur cet eleve par une animation ?
Func Student_HasExpression($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentExprMouth) Then Return False
    If Int($g_aStudentExprMouth[$iIndex]) >= 0 Or Int($g_aStudentExprMouth[$iIndex]) = $STUDENT_MOUTH_HIDE Then Return True
    Return (Int($g_aStudentExprEyes[$iIndex]) >= 0 Or Int($g_aStudentExprArms[$iIndex]) >= 0)
EndFunc

; Une animation tient-elle le visage ou le regard de cet eleve ? Expression posee
; (bouche, yeux ou bras), tete tournee, visage decale ou tete deplacee : dans
; tous ces cas le regard au repos lui cede la place, comme le currentAnim et les
; lookAt de l'original prennent le pas sur l'attente.
Func Student_IsPosedByAnimation($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentExprMouth) Then Return False
    If Student_HasExpression($iIndex) Then Return True
    If Int($g_aStudentFaceShakeX[$iIndex]) <> 0 Then Return True
    If Int($g_aStudentHeadOffsetX[$iIndex]) <> 0 Or Int($g_aStudentHeadOffsetY[$iIndex]) <> 0 Then Return True
    If $iIndex < UBound($g_aStudentHeadTurned) And $g_aStudentHeadTurned[$iIndex] Then Return True
    Return False
EndFunc

; --- Teinte et bond de la tete (US #1000) ------------------------------------
; Palier de teinte rouge (0 = aucune) et decalage vertical du groupe tete en px
; MONDE (0 = a sa place), poses par StudentStateFx.au3 tant que l'eleve porte
; l'etat « Enerve » / « Mort de rire ». Comme le tremblement ci-dessus, les deux
; valeurs sont cuites dans le composite haut et ont chacune leur colonne de cle
; (cf. Student_EnsureCompositeUpper) : la teinte change ~16 fois sur la seconde
; du flash, le bond toutes les 100 ms, soit moins souvent que le tremblement
; (50 ms) deja accepte -- et ni l'un ni l'autre ne touche la silhouette.
Func Student_SetHeadTintStep($iIndex, $iStep)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadTintStep) Then Return
    $g_aStudentHeadTintStep[$iIndex] = Int($iStep)
EndFunc

; Couleur de la teinte (US #1007). Elle ne teinte rien a elle seule : c'est le
; palier ci-dessus qui ouvre l'effet, la couleur ne dit que vers OU la tete part.
Func Student_SetHeadTintRgb($iIndex, $iRgb)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadTintRgb) Then Return
    $g_aStudentHeadTintRgb[$iIndex] = Int($iRgb)
EndFunc

Func Student_GetHeadTintRgb($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadTintRgb) Then Return $COLOR_STUDENT_HEAD_ANGER_RGB
    Return Int($g_aStudentHeadTintRgb[$iIndex])
EndFunc

Func Student_GetHeadTintStep($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadTintStep) Then Return 0
    Return Int($g_aStudentHeadTintStep[$iIndex])
EndFunc

Func Student_SetHeadBobY($iIndex, $iDy)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadBobY) Then Return
    $g_aStudentHeadBobY[$iIndex] = Int($iDy)
EndFunc

Func Student_GetHeadBobY($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadBobY) Then Return 0
    Return Int($g_aStudentHeadBobY[$iIndex])
EndFunc

; --- Decalage libre de la tete (US #1007) ------------------------------------
; dx / dy en px MONDE poses par une animation sur TOUT le groupe tete (0 au
; repos), la ou le bond ci-dessus ne sait que descendre et le tremblement ne
; bouge que le visage dans sa tete. Il se CUMULE avec le decalage de l'eleve KO
; ($STUDENT_KO_HEAD_OFFSET_X/Y) : une mise en scene n'a pas a savoir dans quel
; etat elle trouve sa cible. Meme cuisson et memes colonnes de cle que le bond.
Func Student_SetHeadOffset($iIndex, $iDx, $iDy)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadOffsetX) Then Return
    $g_aStudentHeadOffsetX[$iIndex] = Int($iDx)
    $g_aStudentHeadOffsetY[$iIndex] = Int($iDy)
EndFunc

Func Student_GetHeadOffsetX($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadOffsetX) Then Return 0
    Return Int($g_aStudentHeadOffsetX[$iIndex])
EndFunc

Func Student_GetHeadOffsetY($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentHeadOffsetY) Then Return 0
    Return Int($g_aStudentHeadOffsetY[$iIndex])
EndFunc

; Yeux a dessiner : ceux tires a la creation de l'eleve, sauf surcharge.
; Un etat porte se lit de part et d'autre de l'expression posee par une animation,
; selon sa force ($STATE_VFX_TABLE) :
;  - il l'IMPOSE (le KO est « insensible a tout ») : meme une expression ne rouvre
;    pas les yeux d'un eleve KO, endormi (US #818) ou mal au crane (US #934) ;
;  - il ne fait que remplacer le visage au REPOS (yeux vitreux de l'inoffensif,
;    US #938) : une expression reprend alors la main, et les yeux d'etat
;    reviennent des qu'elle est levee.
; Lequel gagne quand l'eleve porte plusieurs de ces etats est dans la table, dont
; l'ordre vaut priorite -- avant toute question de force.
Func Student_GetCurrentEyesId($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return 0
    EndIf
    ; Pleurs d'Exclusion (issue #1485) : l'original reecrit les yeux et la bouche a
    ; chaque image, par-dessus tout etat et toute expression.
    If UBound($g_aStudentCry) > 0 And StudentCry_IsFaceHeld($iIndex) Then Return $STUDENT_EYES_ASLEEP
    Local $iStateRow = StateVfx_GetTraitRow($iIndex, $STATE_VFX_EYES)
    Local $iForcedEyes = StateVfx_RowTrait($iStateRow, $STATE_VFX_EYES, $STATE_VFX_TIER_FORCE)
    If $iForcedEyes <> $STATE_VFX_KEEP Then
        Return $iForcedEyes
    EndIf
    If $iIndex < UBound($g_aStudentExprEyes) And Int($g_aStudentExprEyes[$iIndex]) >= 0 Then
        Return Int($g_aStudentExprEyes[$iIndex])
    EndIf
    Local $iDefaultEyes = StateVfx_RowTrait($iStateRow, $STATE_VFX_EYES, $STATE_VFX_TIER_DEFAULT)
    If $iDefaultEyes <> $STATE_VFX_KEEP Then
        Return $iDefaultEyes
    EndIf
    ; Clignement de l'attente (issue #1285). Lu ICI, quand plus rien ne dit quels
    ; yeux porter : c'est le « skin.eyes.getFrame() == 0 » de l'original, seul un
    ; eleve aux yeux au repos cligne.
    Local $iBlinkEyes = StateFx_GetBlinkEyes($iIndex)
    If $iBlinkEyes >= 0 Then
        Return $iBlinkEyes
    EndIf
    Return Int($g_aStudents[$iIndex][$STUDENT_EYES_ID])
EndFunc

; Eleve KO (US #856) : etat lu par le rendu du groupe tete (bouche masquee, tete
; decalee) et par les tours de tete. Un seul point de verite, meme source que les
; yeux KO de Student_GetCurrentEyesId.
Func Student_IsKo($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return False
    EndIf
    Return State_StudentHasEtat($iIndex, $STUDENT_ETAT_ID_KO)
EndFunc

; Colonne de bouche a dessiner pour un eleve (US #729) : la surcharge
; d'expression si elle est posee, sinon une expression liee a son etat de jeu,
; sinon sa bouche au repos tiree au hasard a sa creation.
; L'eleve KO n'a pas de bouche du tout (US #856), celui qui a mal au crane garde
; la bouche « ooh » (US #934) : comme pour les yeux, ces etats-la passent avant
; toute surcharge d'expression posee par une animation, et $STATE_VFX_TABLE dit
; lequel l'emporte quand l'eleve en porte plusieurs.
; La bouche ouverte de l'inoffensif (US #938), elle, ne s'impose pas : elle se lit
; APRES l'expression -- mais avant les deductions d'ennui ci-dessous, sinon un
; eleve drogue a l'ennui au plancher sourirait et le visuel serait invisible la
; moitie du temps.
Func Student_GetCurrentMouthId($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return $STUDENT_MOUTH_IDLE_FIRST
    EndIf
    If UBound($g_aStudentCry) > 0 And StudentCry_IsFaceHeld($iIndex) Then Return $STUDENT_MOUTH_EFFRAYE
    Local $iStateRow = StateVfx_GetTraitRow($iIndex, $STATE_VFX_MOUTH)
    Local $iForcedMouth = StateVfx_RowTrait($iStateRow, $STATE_VFX_MOUTH, $STATE_VFX_TIER_FORCE)
    ; L'eleve qui discute ou chantonne a sa table PARLE (issue #1284) : dans
    ; l'original l'animation « talk » reecrit la bouche a chaque image, donc par-
    ; dessus celle qu'un etat a posee. Elle ne cede qu'aux etats qui font taire
    ; l'eleve (KO, endormi, tetanise), deja ecartes par StateFx_IsStudentTalking.
    Local $bTalking = StateFx_IsStudentTalking($iIndex)
    If $iForcedMouth <> $STATE_VFX_KEEP And Not $bTalking Then
        Return $iForcedMouth
    EndIf
    ; Bouche cachee imposee par une animation (US #1007). Lue AVANT le test
    ; « >= 0 » ci-dessous, qui ne sait pas distinguer les deux valeurs negatives.
    ; Apres le FORCE de la table : le KO n'a de bouche dans aucun cas, cachee ou
    ; non, et une mise en scene n'a pas a le contredire.
    If $iIndex < UBound($g_aStudentExprMouth) And Int($g_aStudentExprMouth[$iIndex]) = $STUDENT_MOUTH_HIDE Then
        Return $STUDENT_MOUTH_NONE
    EndIf
    If $iIndex < UBound($g_aStudentExprMouth) And Int($g_aStudentExprMouth[$iIndex]) >= 0 Then
        Return Int($g_aStudentExprMouth[$iIndex])
    EndIf
    ; Bouche qui parle : ouverte sur l'image tiree par StateFx_UpdateTalk, fermee
    ; sur la bouche au repos de l'eleve (mouthFrame de l'original).
    If $bTalking Then
        Local $iTalkMouth = StateFx_GetTalkMouth($iIndex)
        If $iTalkMouth >= 0 Then
            Return $iTalkMouth
        EndIf
        Return Int($g_aStudents[$iIndex][$STUDENT_MOUTH_IDLE_ID])
    EndIf
    Local $iDefaultMouth = StateVfx_RowTrait($iStateRow, $STATE_VFX_MOUTH, $STATE_VFX_TIER_DEFAULT)
    If $iDefaultMouth <> $STATE_VFX_KEEP Then
        Return $iDefaultMouth
    EndIf
    ; Plus aucun point d'ennui : l'eleve sourit.
    Local $iBoredom = Int($g_aStudents[$iIndex][$STUDENT_BOREDOM])
    If $iBoredom = 0 Then
        Return $STUDENT_MOUTH_SOURIRE
    EndIf
    ; Ennui au plafond (US #733) : meme seuil que la pose "se tient la tete".
    If $iBoredom >= $STUDENT_BOREDOM_HOLD_HEAD_MIN Then
        Return $STUDENT_MOUTH_TRISTE
    EndIf
    Return Int($g_aStudents[$iIndex][$STUDENT_MOUTH_IDLE_ID])
EndFunc

; Refait le seul composite haut quand la bouche ou la pose de bras de l'eleve a
; change depuis sa cuisson (meme principe que Student_EnsureBarsBitmap). Le bas
; du corps est laisse en place : il ne depend d'aucun des deux.
; Les bitmaps de glow sont derives de la silhouette : un changement de bouche ne
; touche que des pixels interieurs et les laisse valides. Un changement de pose
; de bras (US #733), un tour de tete (US #741, ou regard au repos a droite), un
; bond ou un decalage de la tete (US #1000) les perime : comme le GlowFilter de
; l'original, le contour doit suivre la silhouette affichee (issue #1305). Ils
; sont seulement marques perimes, puis recuits au dessin, un par un : un tour de
; tete sur un eleve sans contour affiche ne coute rien.
; L'entree / la sortie de KO (US #858) fait entrer et sortir les bras de ce
; bitmap sans champ de cle dedie : la bouche passe a $STUDENT_MOUTH_NONE et les
; yeux a $STUDENT_EYES_KO au meme instant, la cle voit donc deja le changement.
; Le tremblement du visage (US #952) a SA colonne de cle : rien d'autre ne
; change quand les yeux et la bouche glissent d'1 px. Il ne touche que des
; pixels interieurs, les contours de glow restent donc valides. Meme chose pour
; la teinte (US #1000), qui ne repeint que l'interieur.
; Refait le composite BAS quand l'eleve entre ou sort de l'etat KO (US #858) :
; c'est la seule chose qui change ce bitmap, ses bras y etant dessines pour
; passer derriere le plateau de sa table. Les bitmaps de glow sont derives de
; l'union bas + haut : les bras passant de l'un a l'autre, la silhouette totale
; ne bouge pas et il n'y a rien a recuire ici.
; A appeler AVANT Student_EnsureCompositeUpper : la sortie de KO change aussi la
; pose de bras, et le glow recuit par le haut doit lire un bas deja a jour.
Func Student_EnsureCompositeLower($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentCompositeLower) Then
        Return
    EndIf

    Local $bKo = Student_IsKo($iIndex)
    If $g_aStudentCompositeLower[$iIndex] <> 0 And $g_aStudentCompositeLowerKo[$iIndex] = $bKo Then
        Return
    EndIf

    Local $hBitmap = Student_CreateCompositeLowerBitmap($iIndex)
    If $hBitmap = 0 Then
        Return
    EndIf

    If $g_aStudentCompositeLower[$iIndex] <> 0 Then
        _GDIPlus_BitmapDispose($g_aStudentCompositeLower[$iIndex])
    EndIf
    $g_aStudentCompositeLower[$iIndex] = $hBitmap
    $g_aStudentCompositeLowerWidth[$iIndex] = Render_ScaledSize($STUDENT_SEATED_BOX_WIDTH)
    $g_aStudentCompositeLowerHeight[$iIndex] = Render_ScaledSize($STUDENT_SEATED_BOX_HEIGHT)
    $g_aStudentCompositeLowerKo[$iIndex] = $bKo

    ; L'adresse du bitmap change : le composite de groupe de table qui le
    ; reference doit etre invalide (cf. Student_EnsureCompositeUpper).
    Render_BumpStudentVisualVersionFor($iIndex)
EndFunc

Func Student_EnsureCompositeUpper($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentCompositeUpper) Then
        Return
    EndIf

    Local $iMouthId = Student_GetCurrentMouthId($iIndex)
    Local $iArmsIndex = Student_GetCurrentArmsIndex($iIndex)
    Local $iEyesId = Student_GetCurrentEyesId($iIndex)

    ; Six valeurs de cle lues DIRECTEMENT dans leurs tableaux au lieu de leurs
    ; getters (issue #1033) : ces getters ne font rien d'autre qu'une garde
    ; d'indice, et cette fonction tombe par eleve et par frame sur les ~24 tables
    ; de la classe. Meme geste que la lecture directe de $g_aTableDepthY dans
    ; Render_DrawDepthSortedClassroom.
    ; Les six tableaux sont dimensionnes ENSEMBLE a l'effectif (cf.
    ; Student_RebuildCompositeCache), d'ou une seule garde ; le tour de tete a
    ; la sienne, son tableau etant dimensionne de son cote (StudentLogic.au3).
    ; Valeurs de repli identiques a celles des getters -- pour la teinte, la
    ; couleur de repli et non 0 : la teinte est MULTIPLICATIVE.
    Local $iFaceShakeX = 0
    Local $iHeadTintStep = 0
    Local $iHeadTintRgb = $COLOR_STUDENT_HEAD_ANGER_RGB
    Local $iHeadBobY = 0
    Local $iHeadOffsetX = 0
    Local $iHeadOffsetY = 0
    If $iIndex < UBound($g_aStudentFaceShakeX) Then
        $iFaceShakeX = Int($g_aStudentFaceShakeX[$iIndex])
        $iHeadTintStep = Int($g_aStudentHeadTintStep[$iIndex])
        $iHeadTintRgb = Int($g_aStudentHeadTintRgb[$iIndex])
        $iHeadBobY = Int($g_aStudentHeadBobY[$iIndex])
        $iHeadOffsetX = Int($g_aStudentHeadOffsetX[$iIndex])
        $iHeadOffsetY = Int($g_aStudentHeadOffsetY[$iIndex])
    EndIf
    Local $bHeadTurned = ($iIndex < UBound($g_aStudentHeadTurned) And $g_aStudentHeadTurned[$iIndex])
    ; Regard au repos (issue #1284) : il se lit dans les deux memes colonnes de
    ; cle que le tour de tete et le decalage du visage, dont il emprunte le rendu.
    Local $iRestLook = Student_GetRestLook($iIndex)
    If $iRestLook > 0 Then $bHeadTurned = True
    If $iRestLook < 0 Then $iFaceShakeX = -1
    If $g_aStudentCompositeUpper[$iIndex] <> 0 And $g_aStudentCompositeMouth[$iIndex] = $iMouthId _
            And $g_aStudentCompositeArms[$iIndex] = $iArmsIndex _
            And $g_aStudentCompositeEyes[$iIndex] = $iEyesId _
            And $g_aStudentCompositeHeadTurned[$iIndex] = $bHeadTurned _
            And $g_aStudentCompositeFaceShakeX[$iIndex] = $iFaceShakeX _
            And $g_aStudentCompositeHeadTintStep[$iIndex] = $iHeadTintStep _
            And $g_aStudentCompositeHeadTintRgb[$iIndex] = $iHeadTintRgb _
            And $g_aStudentCompositeHeadBobY[$iIndex] = $iHeadBobY _
            And $g_aStudentCompositeHeadOffsetX[$iIndex] = $iHeadOffsetX _
            And $g_aStudentCompositeHeadOffsetY[$iIndex] = $iHeadOffsetY Then
        Return
    EndIf
    ; Silhouette modifiee (issue #1305) : pose de bras, tour de tete (ou regard au
    ; repos a droite), bond et decalage de la tete. La bouche, les yeux, le
    ; tremblement du visage et la teinte ne repeignent que l'interieur.
    Local $bSilhouetteChanged = ($g_aStudentCompositeUpper[$iIndex] = 0 _
            Or $g_aStudentCompositeArms[$iIndex] <> $iArmsIndex _
            Or $g_aStudentCompositeHeadTurned[$iIndex] <> $bHeadTurned _
            Or $g_aStudentCompositeHeadBobY[$iIndex] <> $iHeadBobY _
            Or $g_aStudentCompositeHeadOffsetX[$iIndex] <> $iHeadOffsetX _
            Or $g_aStudentCompositeHeadOffsetY[$iIndex] <> $iHeadOffsetY)

    Local $hBitmap = Student_CreateCompositeUpperBitmap($iIndex)
    If $hBitmap = 0 Then
        Return
    EndIf

    If $g_aStudentCompositeUpper[$iIndex] <> 0 Then
        _GDIPlus_BitmapDispose($g_aStudentCompositeUpper[$iIndex])
    EndIf
    $g_aStudentCompositeUpper[$iIndex] = $hBitmap
    $g_aStudentCompositeUpperWidth[$iIndex] = Render_ScaledSize($STUDENT_SEATED_BOX_WIDTH)
    $g_aStudentCompositeUpperHeight[$iIndex] = Render_ScaledSize($STUDENT_SEATED_BOX_HEIGHT)
    $g_aStudentCompositeMouth[$iIndex] = $iMouthId
    $g_aStudentCompositeArms[$iIndex] = $iArmsIndex
    $g_aStudentCompositeEyes[$iIndex] = $iEyesId
    $g_aStudentCompositeHeadTurned[$iIndex] = $bHeadTurned
    $g_aStudentCompositeFaceShakeX[$iIndex] = $iFaceShakeX
    $g_aStudentCompositeHeadTintStep[$iIndex] = $iHeadTintStep
    $g_aStudentCompositeHeadTintRgb[$iIndex] = $iHeadTintRgb
    $g_aStudentCompositeHeadBobY[$iIndex] = $iHeadBobY
    $g_aStudentCompositeHeadOffsetX[$iIndex] = $iHeadOffsetX
    $g_aStudentCompositeHeadOffsetY[$iIndex] = $iHeadOffsetY

    ; Silhouette modifiee : les contours de glow cuits a partir du composite sont
    ; perimes. Ils ne sont que MARQUES ici (issue #1305) : chacun est recuit au
    ; moment ou il est dessine (Student_GetFreshGlowBitmap), ou a l'armement de
    ; sa mise en scene pour le contour d'attaque.
    If $bSilhouetteChanged Then
        Student_MarkGlowsStale($iIndex)
    EndIf

    ; L'adresse du bitmap change : le composite de groupe de table qui le
    ; reference doit etre invalide (cf. Render_DrawTableGroup). Version PAR
    ; ELEVE (issue #737) : un bump global salissait les ~24 tables pour un seul
    ; changement de bouche, et re-salissait celles deja dessinees cette frame.
    Render_BumpStudentVisualVersionFor($iIndex)
EndFunc

; --- Contours de glow perimes (issue #1305) -----------------------------------
; Dans l'original, le contour est un GlowFilter pose sur le sprite : il suit la
; silhouette a chaque image. Ici il est cuit ; un changement de silhouette leve
; les bits de l'eleve, et chaque contour est recuit au moment ou il est dessine.
; Les dimensions ne bougent pas (padding fixe) : les globales
; $g_iStudent*BitmapW/H restent valides.
Func Student_MarkGlowsStale($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowStale) Then Return
    $g_aStudentGlowStale[$iIndex] = $STUDENT_GLOW_STALE_ALL
EndFunc

Func Student_ClearGlowStale($iIndex, $iKind)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowStale) Then Return
    $g_aStudentGlowStale[$iIndex] = BitAND(Int($g_aStudentGlowStale[$iIndex]), BitNOT($iKind))
EndFunc

; Contour $iKind ($STUDENT_GLOW_STALE_*) de l'eleve, recuit d'abord s'il est
; perime. Le recuit reste suspendu pendant une animation de bras jouee frame par
; frame ($g_bStudentGlowRebuildSuspended, US #796) et pendant la pose d'ecriture
; de l'etat « Exercice » (US #878, suspension PAR ELEVE) : la pose change alors
; toutes les ~100 ms. Le contour cuit avant reste affiche, et le bit reste leve
; jusqu'au premier dessin hors suspension.
; Le contour d'attaque n'est jamais cuit ici quand il n'existe pas : seule
; l'armement de sa mise en scene connait sa couleur (Student_EnsureAttackGlowBitmap).
; Tous les contours partent par Render_DisposeGlowBitmap (issue #1077) : ils
; sont blittes via leur copie PARGB, mise en cache sous l'adresse du bitmap, et
; le contour cuit juste apres herite tres souvent de cette adresse. Sans retrait
; de la ligne, il s'afficherait avec la copie de l'ancien.
Func Student_GetFreshGlowBitmap($iIndex, $iKind)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentGlowBitmap) Then Return 0

    Local $bStale = ($iIndex < UBound($g_aStudentGlowStale) And BitAND(Int($g_aStudentGlowStale[$iIndex]), $iKind) <> 0)
    If $bStale And Not $g_bStudentGlowRebuildSuspended And Not Exercise_IsStudentWriting($iIndex) Then
        Switch $iKind
            Case $STUDENT_GLOW_STALE_HOVER
                Local $hHover = Student_CreateGlowBitmap($iIndex)
                If $hHover <> 0 Then
                    If $g_aStudentGlowBitmap[$iIndex] <> 0 Then Render_DisposeGlowBitmap($g_aStudentGlowBitmap[$iIndex])
                    $g_aStudentGlowBitmap[$iIndex] = $hHover
                    Student_ClearGlowStale($iIndex, $iKind)
                EndIf
            Case $STUDENT_GLOW_STALE_ACTIVE
                Local $hActive = Student_CreateActiveGlowBitmap($iIndex)
                If $hActive <> 0 Then
                    If $g_aStudentActiveGlowBitmap[$iIndex] <> 0 Then Render_DisposeGlowBitmap($g_aStudentActiveGlowBitmap[$iIndex])
                    $g_aStudentActiveGlowBitmap[$iIndex] = $hActive
                    Student_ClearGlowStale($iIndex, $iKind)
                EndIf
            Case $STUDENT_GLOW_STALE_SELECTABLE
                Local $hSelectable = Student_CreateSelectableGlowBitmap($iIndex)
                If $hSelectable <> 0 Then
                    If $g_aStudentSelectableGlowBitmap[$iIndex] <> 0 Then Render_DisposeGlowBitmap($g_aStudentSelectableGlowBitmap[$iIndex])
                    $g_aStudentSelectableGlowBitmap[$iIndex] = $hSelectable
                    Student_ClearGlowStale($iIndex, $iKind)
                EndIf
            Case $STUDENT_GLOW_STALE_ATTACK
                If $iIndex < UBound($g_aStudentAttackGlowBitmap) And $g_aStudentAttackGlowBitmap[$iIndex] <> 0 _
                        And $g_iStudentAttackGlowBakedRgb >= 0 Then
                    Student_EnsureAttackGlowBitmap($iIndex, $g_iStudentAttackGlowBakedRgb)
                EndIf
        EndSwitch
    EndIf

    Switch $iKind
        Case $STUDENT_GLOW_STALE_HOVER
            Return $g_aStudentGlowBitmap[$iIndex]
        Case $STUDENT_GLOW_STALE_ACTIVE
            Return $g_aStudentActiveGlowBitmap[$iIndex]
        Case $STUDENT_GLOW_STALE_SELECTABLE
            Return $g_aStudentSelectableGlowBitmap[$iIndex]
        Case $STUDENT_GLOW_STALE_ATTACK
            If $iIndex >= UBound($g_aStudentAttackGlowBitmap) Then Return 0
            Return $g_aStudentAttackGlowBitmap[$iIndex]
    EndSwitch
    Return 0
EndFunc

Func Student_GetBarLayoutMetrics($iTotal, $iStateMask, ByRef $iAsset, ByRef $iSpriteWidth, ByRef $iSpriteHeight, ByRef $iDrawSpriteWidth, ByRef $iDrawSpriteHeight, ByRef $iStepWidth, ByRef $iPadLeft, ByRef $iPadRight, ByRef $iStateWidth, ByRef $iTotalWidth)
    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5

    $iAsset = $ASSET_LIFE_ENNUI
    If $iTotal > 8 Then
        $iAsset = $ASSET_LIFE_ENNUI_SMALL1
    EndIf
    If $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf

    Local $bHasPositiveState = BitAND($iStateMask, 1) <> 0
    Local $bHasNegativeState = BitAND($iStateMask, 2) <> 0
    Local $iStateCount = 0
    If $bHasNegativeState Then
        $iStateCount += 1
    EndIf
    If $bHasPositiveState Then
        $iStateCount += 1
    EndIf

    Local $iSheetWidth = Render_GetAssetWidth($iAsset)
    Local $iSheetHeight = Render_GetAssetHeight($iAsset)
    $iSpriteWidth = Int($iSheetWidth / 2)
    $iSpriteHeight = $iSheetHeight
    $iDrawSpriteWidth = Render_ScaledSize($iSpriteWidth) * $multi
    $iDrawSpriteHeight = Render_ScaledSize($iSheetHeight) * $multi
    $iStepWidth = Render_ScaledSize($iSpriteWidth - 1) * $multi
    $iPadRight = $iDrawSpriteWidth - $iStepWidth
    If $iPadRight < 0 Then
        $iPadRight = 0
    EndIf

    $iStateWidth = 0
    $iPadLeft = 0
    If $iStateCount > 0 And $g_aAssets[$ASSET_ETATS] <> 0 Then
        $iStateWidth = Render_ScaledSize(Int(Render_GetAssetWidth($ASSET_ETATS) / 2)) * $multi * $iStateCount
        If $iStateWidth > 0 Then
            $iPadLeft = Render_ScaledSize(2) * $multi
        EndIf
    EndIf

    $iTotalWidth = ($iTotal * $iStepWidth) + $iStateWidth + $iPadLeft + $iPadRight
    Return True
EndFunc

; Epaisseur du contour de la jauge d'un eleve hostile, en pixels de design.
Global Const $STUDENT_BARS_HOSTILE_OUTLINE = 1

; Epaisseur du contour a l'ecran : jamais moins d'un pixel.
Func Student_GetBarsHostileOutlinePx()
    Local $iPx = Render_ScaledOffset($STUDENT_BARS_HOSTILE_OUTLINE)
    Return ($iPx < 1) ? 1 : $iPx
EndFunc

; Cuit le contour orange de la jauge d'un eleve hostile (issue #1195,
; LifeJauge.setHostile de l'original : un halo plein, colle aux barres). C'est la
; silhouette de la bitmap de barres, aplatie en orange et decalee dans les huit
; directions, sur une bitmap plus large de l'epaisseur du contour de chaque cote.
; La matrice de couleur ne sert qu'ici, a la cuisson : au rendu, la bitmap est
; posee telle quelle sous les barres.
Func Student_BakeBarsHostileOutline($iIndex, $hBarsBitmap, $iWidth, $iHeight, $bHostile)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentBarsHostileBitmap) Then Return
    If $g_aStudentBarsHostileBitmap[$iIndex] <> 0 Then
        _GDIPlus_BitmapDispose($g_aStudentBarsHostileBitmap[$iIndex])
        $g_aStudentBarsHostileBitmap[$iIndex] = 0
    EndIf
    If Not $bHostile Or $hBarsBitmap = 0 Then Return

    Local $iPx = Student_GetBarsHostileOutlinePx()
    Local $hGraphics = 0
    Local $hOutline = Render_CreateOffscreenBitmap($iWidth + 2 * $iPx, $iHeight + 2 * $iPx, $hGraphics)
    If $hOutline = 0 Then Return
    Render_ConfigurePixelArtGraphics($hGraphics)

    ; Tout pixel devient orange, son alpha est garde.
    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", 0, 1)
    DllStructSetData($tMatrix, "m", 0, 7)
    DllStructSetData($tMatrix, "m", 0, 13)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($STUDENT_HOSTILE_COLOR, 16), 0xFF) / 255, 21)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($STUDENT_HOSTILE_COLOR, 8), 0xFF) / 255, 22)
    DllStructSetData($tMatrix, "m", BitAND($STUDENT_HOSTILE_COLOR, 0xFF) / 255, 23)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)

    For $iDy = -1 To 1
        For $iDx = -1 To 1
            If $iDx = 0 And $iDy = 0 Then ContinueLoop
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBarsBitmap, 0, 0, $iWidth, $iHeight, _
                    $iPx + $iDx * $iPx, $iPx + $iDy * $iPx, $iWidth, $iHeight, $hAttributes)
        Next
    Next
    _GDIPlus_ImageAttributesDispose($hAttributes)
    _GDIPlus_GraphicsDispose($hGraphics)
    $g_aStudentBarsHostileBitmap[$iIndex] = $hOutline
EndFunc

Func Student_EnsureBarsBitmap($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $multi = $WORLD_RENDER_SCALE == 1 ? 1 : 0.5
    Local $iHp = $g_aStudents[$iIndex][$STUDENT_HP]
    Local $iBoredom = $g_aStudents[$iIndex][$STUDENT_BOREDOM]
    Local $iDrawBoredom = $iBoredom
    Local $bBoredomShiftActive = Student_IsBoredomShiftActive($iIndex)
    If $bBoredomShiftActive Then
        $iDrawBoredom = 0
    EndIf
    Local $iStateMask = Student_GetStateMask($iIndex)
    Local $iLayoutStateMask = Student_GetPendingDefeatBoredomStateMask($iIndex)
    If $iLayoutStateMask < 0 Then
        $iLayoutStateMask = $iStateMask
    EndIf
    ; L'hostilite entre dans la cle (issue #1195) : le contour orange est cuit avec
    ; les barres. Debranche comme dans l'original (issue #1232) : LifeJauge.setHostile
    ; existe, mais iso/Student.hx (l. 300) ne l'appelle pas (//bar.setHostile(v)).
    ; Pour afficher le halo, decommenter la ligne suivante et retirer le False.
    ;Local $bHostile = StudentTurn_IsHostile($iIndex)
    Local $bHostile = False
    Local $iStatePacked = $iStateMask + ($iLayoutStateMask * 4) + (Int($bBoredomShiftActive) * 16) + (Int($bHostile) * 32)
    If $iIndex < UBound($g_aStudentBarsBitmap) And $g_aStudentBarsBitmap[$iIndex] <> 0 And _
            $g_aStudentBarsHp[$iIndex] = $iHp And $g_aStudentBarsBoredom[$iIndex] = $iBoredom And $g_aStudentBarsStatePacked[$iIndex] = $iStatePacked Then
        Return
    EndIf

    ; Detection des elements qui viennent d'apparaitre pour l'animation "pop"
    ; (#648) : on compare l'etat precedent (valeurs deja stockees) a l'etat courant.
    ; On ne declenche que si une bitmap existait deja (pas au premier build de
    ; l'eleve, ou tous les pips seraient "nouveaux").
    ; L'ancien masque/shift viennent d'arrays dedies (non remis a -1 par
    ; Student_InvalidateStatusVisuals, contrairement a $g_aStudentBarsStatePacked)
    ; sinon un etat fraichement applique ne serait jamais vu comme "nouveau".
    Local $bSpawnPops = ($iIndex < UBound($g_aStudentBarsBitmap) And $g_aStudentBarsBitmap[$iIndex] <> 0)
    Local $iOldHp = 0
    Local $iOldDrawnBoredom = 0
    Local $iOldStateMask = 0
    Local $bAllowBoredomPops = False
    If $bSpawnPops Then
        $iOldHp = Int($g_aStudentBarsHp[$iIndex])
        If $iIndex < UBound($g_aStudentBarsPopStateMask) Then
            $iOldStateMask = Int($g_aStudentBarsPopStateMask[$iIndex])
        EndIf
        Local $bOldShift = ($iIndex < UBound($g_aStudentBarsPopShift) And Int($g_aStudentBarsPopShift[$iIndex]) <> 0)
        ; Hors shift, l'ennui stocke ($g_aStudentBarsBoredom) egale l'ennui dessine.
        $iOldDrawnBoredom = Int($g_aStudentBarsBoredom[$iIndex])
        ; Ennui : on evite de "popper" une revelation de fin de shift (les pips
        ; etaient deja acquis) et les phases ou l'ennui est masque par le shift.
        $bAllowBoredomPops = Not $bOldShift And Not $bBoredomShiftActive
    EndIf

    Local $iTotal = $iHp + $iDrawBoredom
    Local $iAsset = $ASSET_LIFE_ENNUI
    Local $bHasPositiveState = BitAND($iStateMask, 1) <> 0
    Local $bHasNegativeState = BitAND($iStateMask, 2) <> 0
    Local $bLayoutHasPositiveState = BitAND($iLayoutStateMask, 1) <> 0
    Local $bLayoutHasNegativeState = BitAND($iLayoutStateMask, 2) <> 0
    Local $iStateWidth = 0
    Local $iPadLeft = 0
    Local $iPadRight = 0

    If $iIndex < UBound($g_aStudentBarsBitmap) And $g_aStudentBarsBitmap[$iIndex] <> 0 Then
        _GDIPlus_BitmapDispose($g_aStudentBarsBitmap[$iIndex])
        $g_aStudentBarsBitmap[$iIndex] = 0
    EndIf

    Local $iSpriteWidth = 0
    Local $iSpriteHeight = 0
    Local $iDrawSpriteWidth = 0
    Local $iDrawSpriteHeight = 0
    Local $iStepWidth = 0
    Local $iTotalWidth = 0
    Local $iValuesWidth = 0
    If Not Student_GetBarLayoutMetrics($iTotal, $iLayoutStateMask, $iAsset, $iSpriteWidth, $iSpriteHeight, $iDrawSpriteWidth, $iDrawSpriteHeight, $iStepWidth, $iPadLeft, $iPadRight, $iStateWidth, $iTotalWidth) Then
        Return
    EndIf
    $iValuesWidth = $iTotal * $iStepWidth

    Local $hBitmapGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iTotalWidth, $iDrawSpriteHeight, $hBitmapGraphics)
    If $hBitmap = 0 Then
        Return
    EndIf
    Render_ConfigurePixelArtGraphics($hBitmapGraphics)

    ; Offset ecran (identique a $g_aStudentBarsOffsetX, cf. plus bas) servant a
    ; convertir la position d'un element dans la bitmap en offset depuis l'ancre
    ; des barres, pour les icones "pop" (#648).
    Local $iBarsOffsetX = $iStateWidth + $iPadLeft + $g_aStudentBarsValuesStartOffsetX[$iIndex]
    Local $iStateSrcWidth = Int(Render_GetAssetWidth($ASSET_ETATS) / 2)
    Local $iStateSrcHeight = Render_GetAssetHeight($ASSET_ETATS)
    Local $iStateIconHeight = Int(Render_ScaledSize(Render_GetAssetHeight($ASSET_ETATS)) * $multi)

    Local $iDrawX = 0
    Local $iStateIconWidth = Int(Render_ScaledSize(Render_GetAssetWidth($ASSET_ETATS) / 2) * $multi)
    If $bHasNegativeState Then
        _GDIPlus_GraphicsDrawImageRectRect($hBitmapGraphics, $g_aAssets[$ASSET_ETATS], Int(Render_GetAssetWidth($ASSET_ETATS) / 2), 0, Int(Render_GetAssetWidth($ASSET_ETATS) / 2), Render_GetAssetHeight($ASSET_ETATS), $iDrawX, 0, Int(Render_ScaledSize(Render_GetAssetWidth($ASSET_ETATS) / 2) * $multi), Int(Render_ScaledSize(Render_GetAssetHeight($ASSET_ETATS)) * $multi))
        If $bSpawnPops And BitAND($iOldStateMask, 2) = 0 Then
            Student_QueuePopIcon($iIndex, $ASSET_ETATS, $iStateSrcWidth, $iStateSrcWidth, $iStateSrcHeight, $iStateIconWidth, $iStateIconHeight, $iDrawX - $iBarsOffsetX, 0)
        EndIf
    EndIf
    If $bLayoutHasNegativeState And $bLayoutHasPositiveState Then
        $iDrawX += $iStateIconWidth
    EndIf
    If $bHasPositiveState Then
        _GDIPlus_GraphicsDrawImageRectRect($hBitmapGraphics, $g_aAssets[$ASSET_ETATS], 0, 0, Int(Render_GetAssetWidth($ASSET_ETATS) / 2), Render_GetAssetHeight($ASSET_ETATS), $iDrawX, 0, Int(Render_ScaledSize(Render_GetAssetWidth($ASSET_ETATS) / 2) * $multi), Int(Render_ScaledSize(Render_GetAssetHeight($ASSET_ETATS)) * $multi))
        If $bSpawnPops And BitAND($iOldStateMask, 1) = 0 Then
            Student_QueuePopIcon($iIndex, $ASSET_ETATS, 0, $iStateSrcWidth, $iStateSrcHeight, $iStateIconWidth, $iStateIconHeight, $iDrawX - $iBarsOffsetX, 0)
        EndIf
    EndIf
    If $bLayoutHasNegativeState Or $bLayoutHasPositiveState Then
        $iDrawX = $iStateWidth
    EndIf
    If $iStateWidth > 0 Then
        $iDrawX += $iPadLeft
    EndIf

    For $i = 0 To $iHp - 1
        _GDIPlus_GraphicsDrawImageRectRect($hBitmapGraphics, $g_aAssets[$iAsset], 0, 0, $iSpriteWidth, $iSpriteHeight, $iDrawX + ($i * $iStepWidth), 0, $iDrawSpriteWidth, $iDrawSpriteHeight)
        If $bSpawnPops And $i >= $iOldHp Then
            Student_QueuePopIcon($iIndex, $iAsset, 0, $iSpriteWidth, $iSpriteHeight, $iDrawSpriteWidth, $iDrawSpriteHeight, ($iDrawX + ($i * $iStepWidth)) - $iBarsOffsetX, 0)
        EndIf
    Next

    For $i = 0 To $iDrawBoredom - 1
        _GDIPlus_GraphicsDrawImageRectRect($hBitmapGraphics, $g_aAssets[$iAsset], $iSpriteWidth, 0, $iSpriteWidth, $iSpriteHeight, $iDrawX + (($iHp + $i) * $iStepWidth), 0, $iDrawSpriteWidth, $iDrawSpriteHeight)
        If $bAllowBoredomPops And $i >= $iOldDrawnBoredom Then
            Student_QueuePopIcon($iIndex, $iAsset, $iSpriteWidth, $iSpriteWidth, $iSpriteHeight, $iDrawSpriteWidth, $iDrawSpriteHeight, ($iDrawX + (($iHp + $i) * $iStepWidth)) - $iBarsOffsetX, 0)
        EndIf
    Next

    _GDIPlus_GraphicsDispose($hBitmapGraphics)

    $g_aStudentBarsBitmap[$iIndex] = $hBitmap
    Student_BakeBarsHostileOutline($iIndex, $hBitmap, $iTotalWidth, $iDrawSpriteHeight, $bHostile)
    $g_aStudentBarsWidth[$iIndex] = $iTotalWidth
    $g_aStudentBarsHeight[$iIndex] = $iDrawSpriteHeight
    $g_aStudentBarsOffsetX[$iIndex] = $iStateWidth + $iPadLeft + $g_aStudentBarsValuesStartOffsetX[$iIndex]
    $g_aStudentBarsAnchorOffsetX[$iIndex] = $g_aStudentBarsOffsetX[$iIndex]
    $g_aStudentBarsStateAreaWidth[$iIndex] = $iStateWidth
    $g_aStudentBarsHp[$iIndex] = $iHp
    $g_aStudentBarsBoredom[$iIndex] = $iBoredom
    $g_aStudentBarsStatePacked[$iIndex] = $iStatePacked
    If $iIndex < UBound($g_aStudentBarsPopStateMask) Then
        $g_aStudentBarsPopStateMask[$iIndex] = $iStateMask
    EndIf
    If $iIndex < UBound($g_aStudentBarsPopShift) Then
        $g_aStudentBarsPopShift[$iIndex] = $bBoredomShiftActive ? 1 : 0
    EndIf
EndFunc
