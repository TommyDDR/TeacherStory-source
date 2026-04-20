Func Particles_Update()
    If UBound($g_aParticles) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    Local $fBaseGravity = Render_ScaledOffset(110)
    For $i = 0 To UBound($g_aParticles) - 1
        Local $fSpawnDelay = $g_aParticles[$i][12]
        If $fSpawnDelay > 0 Then
            $fSpawnDelay -= $fDeltaSeconds
            If $fSpawnDelay < 0 Then
                $fSpawnDelay = 0
            EndIf
            $g_aParticles[$i][12] = $fSpawnDelay
            If $iWrite <> $i Then
                For $j = 0 To 12
                    $g_aParticles[$iWrite][$j] = $g_aParticles[$i][$j]
                Next
            EndIf
            $iWrite += 1
            ContinueLoop
        EndIf

        Local $fLife = $g_aParticles[$i][4] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        Local $fLifeMax = $g_aParticles[$i][5]
        Local $fAgeRatio = 0
        If $fLifeMax > 0 Then
            $fAgeRatio = 1 - ($fLife / $fLifeMax)
            If $fAgeRatio < 0 Then
                $fAgeRatio = 0
            ElseIf $fAgeRatio > 1 Then
                $fAgeRatio = 1
            EndIf
        EndIf
        Switch $g_aParticles[$i][9]
            Case $PARTICLE_TYPE_DRINK
                Local $fMoveRatio = 1 - ($fLife / $fLifeMax)
                If $fMoveRatio < 0 Then
                    $fMoveRatio = 0
                ElseIf $fMoveRatio > 1 Then
                    $fMoveRatio = 1
                EndIf
                Local $fEasedRatio = 1 - ((1 - $fMoveRatio) * (1 - $fMoveRatio))
                $g_aParticles[$i][1] = $g_aParticles[$i][10] + (($g_aParticles[$i][11] - $g_aParticles[$i][10]) * $fEasedRatio)

            Case Else
                Local $fGravity = $fBaseGravity * (0.65 + (1.35 * $fAgeRatio))
                $g_aParticles[$i][0] += $g_aParticles[$i][2] * $fDeltaSeconds
                $g_aParticles[$i][1] += $g_aParticles[$i][3] * $fDeltaSeconds
                $g_aParticles[$i][3] += $fGravity * $fDeltaSeconds
                If $g_aParticles[$i][3] > 0 Then
                    Local $fHorizontalDamping = 1 - (($g_aParticles[$i][3] / Render_ScaledOffset(220)) * $fDeltaSeconds * 6)
                    If $fHorizontalDamping < 0.78 Then
                        $fHorizontalDamping = 0.78
                    EndIf
                    $g_aParticles[$i][2] *= $fHorizontalDamping
                EndIf
        EndSwitch
        $g_aParticles[$i][4] = $fLife

        If $iWrite <> $i Then
            For $j = 0 To 12
                $g_aParticles[$iWrite][$j] = $g_aParticles[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aParticles[$iWrite][13]
EndFunc

Func Shockwaves_Update()
    If UBound($g_aShockwaves) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To UBound($g_aShockwaves) - 1
        Local $fLife = $g_aShockwaves[$i][2] - $fDeltaSeconds
        If $fLife <= 0 Then
            ContinueLoop
        EndIf

        $g_aShockwaves[$i][2] = $fLife
        If $iWrite <> $i Then
            For $j = 0 To 3
                $g_aShockwaves[$iWrite][$j] = $g_aShockwaves[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aShockwaves[$iWrite][4]
EndFunc

Func Shockwaves_SpawnPillGroundWave($iWorldX, $iWorldY)
    Local $iBase = UBound($g_aShockwaves)
    ReDim $g_aShockwaves[$iBase + 1][4]
    $g_aShockwaves[$iBase][0] = $iWorldX
    $g_aShockwaves[$iBase][1] = $iWorldY
    $g_aShockwaves[$iBase][2] = $JAMES_PILL_SHOCKWAVE_DURATION_MS / 1000
    $g_aShockwaves[$iBase][3] = $g_aShockwaves[$iBase][2]
EndFunc

Func Particles_SpawnBurst($iX, $iY, $iGlowColorRGB = 0xA0FFFF)
    Local $iBase = UBound($g_aParticles)
    Local $iCount = 30
    Local $fSpeedMin = Render_ScaledOffset(5)
    Local $fSpeedRange = Render_ScaledOffset(60)
    Local $fHalfSpreadRadians = 1.2217304764
    ReDim $g_aParticles[$iBase + $iCount][13]

    For $i = 0 To $iCount - 1
        Local $fNormalizedIndex = ($i + 0.5) / $iCount
        Local $fAngle = (-1.57079632679 - $fHalfSpreadRadians) + ((2 * $fHalfSpreadRadians) * $fNormalizedIndex)
        $fAngle += Random(-0.04, 0.04)
        Local $fSpeed = $fSpeedMin + Random(0, $fSpeedRange)
        $g_aParticles[$iBase + $i][0] = $iX
        $g_aParticles[$iBase + $i][1] = $iY
        $g_aParticles[$iBase + $i][2] = Cos($fAngle) * $fSpeed
        $g_aParticles[$iBase + $i][3] = Sin($fAngle) * $fSpeed
        $g_aParticles[$iBase + $i][4] = 0.68 + (Random(0, 24) / 100)
        $g_aParticles[$iBase + $i][5] = $g_aParticles[$iBase + $i][4]
        $g_aParticles[$iBase + $i][6] = Render_ScaledOffset(1)
        $g_aParticles[$iBase + $i][7] = BitAND($iGlowColorRGB, 0x00FFFFFF)
        $g_aParticles[$iBase + $i][8] = Random(0, 6.28318530718)
        $g_aParticles[$iBase + $i][9] = $PARTICLE_TYPE_BURST
        $g_aParticles[$iBase + $i][10] = $iY
        $g_aParticles[$iBase + $i][11] = $iY
        $g_aParticles[$iBase + $i][12] = 0
    Next
EndFunc

Func Particles_SpawnDrinkStream($iFeetX, $iFeetY, $iHeadX, $iHeadY)
    Local $iBase = UBound($g_aParticles)
    Local $iCount = 14
    ReDim $g_aParticles[$iBase + $iCount][13]

    For $i = 0 To $iCount - 1
        Local $iX = $iFeetX + Render_ScaledOffset(Random(-8, 8, 1))
        Local $iStartY = $iFeetY + Render_ScaledOffset(Random(-1, 2, 1))
        Local $iTargetY = $iHeadY + Render_ScaledOffset(Random(-2, 2, 1))
        Local $fLife = 1.1 + (Random(0, 25) / 100)
        $g_aParticles[$iBase + $i][0] = $iX
        $g_aParticles[$iBase + $i][1] = $iStartY
        $g_aParticles[$iBase + $i][2] = 0
        $g_aParticles[$iBase + $i][3] = 0
        $g_aParticles[$iBase + $i][4] = $fLife
        $g_aParticles[$iBase + $i][5] = $fLife
        $g_aParticles[$iBase + $i][6] = Render_ScaledOffset(1)
        $g_aParticles[$iBase + $i][7] = 0xFF8080
        $g_aParticles[$iBase + $i][8] = 0
        $g_aParticles[$iBase + $i][9] = $PARTICLE_TYPE_DRINK
        $g_aParticles[$iBase + $i][10] = $iStartY
        $g_aParticles[$iBase + $i][11] = $iTargetY
        $g_aParticles[$iBase + $i][12] = (0.5 * $i) / $iCount
    Next
EndFunc

Func Render_DrawParticles()
    If UBound($g_aParticles) = 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aParticles) - 1
        If $g_aParticles[$i][12] > 0 Then
            ContinueLoop
        EndIf
        Local $fLife = $g_aParticles[$i][4]
        Local $fLifeMax = $g_aParticles[$i][5]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fAlphaRatio = $fLife / $fLifeMax
        If $fAlphaRatio < 0 Then
            $fAlphaRatio = 0
        ElseIf $fAlphaRatio > 1 Then
            $fAlphaRatio = 1
        EndIf

        Local $iSize = $g_aParticles[$i][6]
        Local $fX = $g_aParticles[$i][0]
        Local $fY = $g_aParticles[$i][1]

        Switch $g_aParticles[$i][9]
            Case $PARTICLE_TYPE_DRINK
                Local $iOuterPad = Render_ScaledOffset(2)
                Local $iInnerPad = Render_ScaledOffset(1)
                If $iOuterPad < 1 Then
                    $iOuterPad = 1
                EndIf
                If $iInnerPad < 1 Then
                    $iInnerPad = 1
                EndIf

                Local $iGlowOuterAlpha = Int(0x30 * $fAlphaRatio)
                Local $iGlowInnerAlpha = Int(0x80 * $fAlphaRatio)
                Local $iCenterAlpha = Int(255 * $fAlphaRatio)

                Local $iGlowOuterColor = BitOR(BitShift($iGlowOuterAlpha, -24), 0x00FF8080)
                Local $iGlowInnerColor = BitOR(BitShift($iGlowInnerAlpha, -24), 0x00FF8080)
                Local $iCenterColor = BitOR(BitShift($iCenterAlpha, -24), 0x00FFFFFF)

                Local $hGlowOuterBrush = Render_CreateSolidBrush($iGlowOuterColor)
                Local $hGlowInnerBrush = Render_CreateSolidBrush($iGlowInnerColor)
                Local $hCenterBrush = Render_CreateSolidBrush($iCenterColor)

                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iOuterPad), Int($fY - $iOuterPad), $iSize + ($iOuterPad * 2), $iSize + ($iOuterPad * 2), $hGlowOuterBrush)
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iInnerPad), Int($fY - $iInnerPad), $iSize + ($iInnerPad * 2), $iSize + ($iInnerPad * 2), $hGlowInnerBrush)
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX), Int($fY), $iSize, $iSize, $hCenterBrush)

                _GDIPlus_BrushDispose($hGlowOuterBrush)
                _GDIPlus_BrushDispose($hGlowInnerBrush)
                _GDIPlus_BrushDispose($hCenterBrush)

            Case Else
                Local $fBlinkProgress = (($fLifeMax - $fLife) * 24) + $g_aParticles[$i][8]
                Local $fBlinkRatio = 0.45 + (0.55 * ((Sin($fBlinkProgress) + 1) * 0.5))
                $fAlphaRatio *= $fBlinkRatio

                Local $iOuterPad = Render_ScaledOffset(2)
                Local $iInnerPad = Render_ScaledOffset(1)
                If $iOuterPad < 1 Then
                    $iOuterPad = 1
                EndIf
                If $iInnerPad < 1 Then
                    $iInnerPad = 1
                EndIf

                Local $iGlowOuterAlpha = Int(40 * $fAlphaRatio)
                Local $iGlowInnerAlpha = Int(96 * $fAlphaRatio)
                Local $iCenterAlpha = Int(255 * $fAlphaRatio)

                Local $iGlowOuterColor = BitOR(BitShift($iGlowOuterAlpha, -24), BitAND($g_aParticles[$i][7], 0x00FFFFFF))
                Local $iGlowInnerColor = BitOR(BitShift($iGlowInnerAlpha, -24), BitAND($g_aParticles[$i][7], 0x00FFFFFF))
                Local $iCenterColor = BitOR(BitShift($iCenterAlpha, -24), 0x00FFFFFF)

                Local $hGlowOuterBrush = Render_CreateSolidBrush($iGlowOuterColor)
                Local $hGlowInnerBrush = Render_CreateSolidBrush($iGlowInnerColor)
                Local $hCenterBrush = Render_CreateSolidBrush($iCenterColor)

                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iOuterPad), Int($fY - $iOuterPad), $iSize + ($iOuterPad * 2), $iSize + ($iOuterPad * 2), $hGlowOuterBrush)
                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iInnerPad), Int($fY - $iInnerPad), $iSize + ($iInnerPad * 2), $iSize + ($iInnerPad * 2), $hGlowInnerBrush)
                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX), Int($fY), $iSize, $iSize, $hCenterBrush)

                _GDIPlus_BrushDispose($hGlowOuterBrush)
                _GDIPlus_BrushDispose($hGlowInnerBrush)
                _GDIPlus_BrushDispose($hCenterBrush)
        EndSwitch
    Next
EndFunc

Func Render_DrawShockwaves()
    If UBound($g_aShockwaves) = 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aShockwaves) - 1
        Local $fLife = $g_aShockwaves[$i][2]
        Local $fLifeMax = $g_aShockwaves[$i][3]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fProgress = 1 - ($fLife / $fLifeMax)
        If $fProgress < 0 Then
            $fProgress = 0
        ElseIf $fProgress > 1 Then
            $fProgress = 1
        EndIf

        Local $iCenterX = Render_WorldToScreenX($g_aShockwaves[$i][0])
        Local $iCenterY = Render_WorldToScreenY($g_aShockwaves[$i][1])
        Local $iRadiusX = Int($JAMES_PILL_SHOCKWAVE_MAX_RADIUS * $fProgress)
        Local $iDiameterX = $iRadiusX * 2
        Local $iDiameterY = Int($iDiameterX * 0.5)
        Local $iRadiusY = Int($iDiameterY / 2)
        If $iRadiusY < 1 Then
            $iRadiusY = 1
        EndIf

        Local $iAlphaOuter = Int(150 * (1 - $fProgress))
        Local $iAlphaInner = Int(255 * (1 - $fProgress))
        Render_DrawShockwaveEllipseScaled($g_tEngine[$ENGINE_LOGICAL_GFX], $iCenterX, $iCenterY, $iRadiusX, $iRadiusY, $iAlphaOuter, $iAlphaInner)
    Next
EndFunc

Func Render_DrawShockwaveEllipseScaled($hGraphics, $iCenterX, $iCenterY, $iRadiusX, $iRadiusY, $iAlphaOuter, $iAlphaInner)
    If $hGraphics = 0 Or $iRadiusX <= 0 Or $iRadiusY <= 0 Then
        Return
    EndIf

    Local $iOffset = 1
    Local $iSrcWidth = ($iRadiusX * 2) + ($iOffset * 2)
    Local $iSrcHeight = ($iRadiusY * 2) + ($iOffset * 2)
    Local $hBitmap = _GDIPlus_BitmapCreateFromGraphics($iSrcWidth, $iSrcHeight, $hGraphics)
    If $hBitmap = 0 Then
        Return
    EndIf

    Local $hBitmapGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hBitmapGraphics = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hBitmapGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hBitmapGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hBitmapGraphics, 0)
    _GDIPlus_GraphicsClear($hBitmapGraphics, 0x00000000)

    Local $hOuterBrush = _GDIPlus_BrushCreateSolid(BitOR(BitShift($iAlphaOuter, -24), 0x00FFEF7C))
    Local $hInnerPen = _GDIPlus_PenCreate(BitOR(BitShift($iAlphaInner, -24), 0x00FFFFFF), 1)

    _GDIPlus_GraphicsFillEllipse($hBitmapGraphics, 0, 0, $iSrcWidth, $iSrcHeight, $hOuterBrush)
    _GDIPlus_GraphicsDrawEllipse($hBitmapGraphics, $iOffset, $iOffset, $iRadiusX * 2, $iRadiusY * 2, $hInnerPen)

    Local $iDstWidth = Render_ScaledSize($iSrcWidth)
    Local $iDstHeight = Render_ScaledSize($iSrcHeight)
    Local $iDstX = $iCenterX - Int($iDstWidth / 2)
    Local $iDstY = $iCenterY - Int($iDstHeight / 2)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iSrcWidth, $iSrcHeight, $iDstX, $iDstY, $iDstWidth, $iDstHeight)

    _GDIPlus_BrushDispose($hOuterBrush)
    _GDIPlus_PenDispose($hInnerPen)
    _GDIPlus_GraphicsDispose($hBitmapGraphics)
    _GDIPlus_BitmapDispose($hBitmap)
EndFunc
