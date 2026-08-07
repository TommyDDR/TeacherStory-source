#include-once

; Animation de gain d'XP a la defaite d'un eleve (issue #682) : XpGainVfx_Trigger
; demarre, sur l'eleve vaincu, 30 traits qui convergent (500ms) en une masse
; organique (tenue 100ms) puis explosent (1000-2000ms). Au moment de
; l'explosion, 40 etincelles partent vers la tete de James (spawn etale sur
; 1000ms, vol de 1000ms) ; a l'arrivee de la derniere, un anneau se forme sur
; la tete de James et le texte "+1 XP" (Teacher_AnimateXpGain) est declenche.
; Toutes les tailles sont en px MONDE, mises a l'echelle via $WORLD_RENDER_SCALE.

Func XpGainVfx_Trigger($iStudent, $iXpDelta)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $iId = $g_iXpGainVfxNextId
    $g_iXpGainVfxNextId += 1

    Local $iEventBase = UBound($g_aXpGainVfxEvents)
    ReDim $g_aXpGainVfxEvents[$iEventBase + 1][6]
    $g_aXpGainVfxEvents[$iEventBase][0] = $iId
    $g_aXpGainVfxEvents[$iEventBase][1] = $iStudent
    $g_aXpGainVfxEvents[$iEventBase][2] = 0
    $g_aXpGainVfxEvents[$iEventBase][3] = $iXpDelta
    $g_aXpGainVfxEvents[$iEventBase][4] = False
    $g_aXpGainVfxEvents[$iEventBase][5] = 0

    Local $iTraitBase = UBound($g_aXpGainVfxTraits)
    ReDim $g_aXpGainVfxTraits[$iTraitBase + $XP_GAIN_VFX_TRAIT_COUNT][7]
    For $i = 0 To $XP_GAIN_VFX_TRAIT_COUNT - 1
        $g_aXpGainVfxTraits[$iTraitBase + $i][0] = $iStudent
        $g_aXpGainVfxTraits[$iTraitBase + $i][1] = 0
        $g_aXpGainVfxTraits[$iTraitBase + $i][2] = Random(0, 6.28318530718)
        $g_aXpGainVfxTraits[$iTraitBase + $i][3] = Random($XP_GAIN_VFX_TRAIT_LEN_MIN, $XP_GAIN_VFX_TRAIT_LEN_MAX)
        $g_aXpGainVfxTraits[$iTraitBase + $i][4] = Random($XP_GAIN_VFX_EXPLODE_RADIUS_MIN, $XP_GAIN_VFX_EXPLODE_RADIUS_MAX)
        $g_aXpGainVfxTraits[$iTraitBase + $i][5] = Random($XP_GAIN_VFX_EXPLODE_MS_MIN, $XP_GAIN_VFX_EXPLODE_MS_MAX)
        $g_aXpGainVfxTraits[$iTraitBase + $i][6] = Random($XP_GAIN_VFX_SPAWN_RADIUS_MIN, $XP_GAIN_VFX_SPAWN_RADIUS_MAX)
    Next
EndFunc

; True tant qu'un gain d'XP est en vol : l'evenement n'est retire qu'a l'arrivee
; de sa derniere etincelle chez James (XpGainVfx_ResolveCompletedEvents), il
; couvre donc toute la chaine traits -> masse -> etincelles. Sert a retenir la
; cadence des attaques multi-cibles (#792) : une perte qui met un eleve KO fait
; attendre la suivante jusqu'a la fin de son animation d'XP.
Func XpGainVfx_IsBusy()
    Return (UBound($g_aXpGainVfxEvents) > 0)
EndFunc

Func XpGainVfx_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $fDeltaMs <= 0 Then
        Return
    EndIf

    XpGainVfx_UpdateTraits($fDeltaMs)
    XpGainVfx_UpdateEvents($fDeltaMs)
    XpGainVfx_UpdateSparks($fDeltaMs)
    XpGainVfx_UpdateRings($fDeltaMs)
    XpGainVfx_ResolveCompletedEvents()
EndFunc

Func XpGainVfx_UpdateTraits($fDeltaMs)
    Local $iCount = UBound($g_aXpGainVfxTraits)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iWrite = 0
    Local $fHoldEnd = $XP_GAIN_VFX_CONVERGE_MS + $XP_GAIN_VFX_MASS_HOLD_MS
    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_aXpGainVfxTraits[$i][1] + $fDeltaMs
        Local $fLifeMs = $fHoldEnd + $g_aXpGainVfxTraits[$i][5]
        If $fElapsed >= $fLifeMs Then
            ContinueLoop
        EndIf

        $g_aXpGainVfxTraits[$i][1] = $fElapsed
        If $iWrite <> $i Then
            For $j = 0 To 6
                $g_aXpGainVfxTraits[$iWrite][$j] = $g_aXpGainVfxTraits[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aXpGainVfxTraits[$iWrite][7]
EndFunc

Func XpGainVfx_UpdateEvents($fDeltaMs)
    Local $iCount = UBound($g_aXpGainVfxEvents)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fSparkStartMs = $XP_GAIN_VFX_CONVERGE_MS + $XP_GAIN_VFX_MASS_HOLD_MS
    For $i = 0 To $iCount - 1
        $g_aXpGainVfxEvents[$i][2] += $fDeltaMs
        If Not $g_aXpGainVfxEvents[$i][4] And $g_aXpGainVfxEvents[$i][2] >= $fSparkStartMs Then
            $g_aXpGainVfxEvents[$i][4] = True
            XpGainVfx_SpawnSparks(Int($g_aXpGainVfxEvents[$i][1]), Int($g_aXpGainVfxEvents[$i][0]))
        EndIf
    Next
EndFunc

Func XpGainVfx_SpawnSparks($iStudent, $iEventId)
    Local $iStartX = 0, $iStartY = 0
    Local $iEndX = 0, $iEndY = 0
    If Not Student_GetHeadScreenPoint($iStudent, $iStartX, $iStartY) Then
        Return
    EndIf
    If Not Teacher_GetHeadAnchorScreenPoint($iEndX, $iEndY) Then
        Return
    EndIf
    $iEndY += 5

    Sound_PlaySfx($XP_GAIN_VFX_SPARK_SFX)

    Local $iBase = UBound($g_aXpGainVfxSparks)
    ReDim $g_aXpGainVfxSparks[$iBase + $XP_GAIN_VFX_SPARK_COUNT][7]
    Local $fJitterScreen = $XP_GAIN_VFX_SPARK_JITTER_RADIUS * $WORLD_RENDER_SCALE
    For $i = 0 To $XP_GAIN_VFX_SPARK_COUNT - 1
        Local $fStartAngle = Random(0, 6.28318530718)
        Local $fStartDist = $fJitterScreen * Sqrt(Random(0, 1))
        Local $fEndAngle = Random(0, 6.28318530718)
        Local $fEndDist = $fJitterScreen * Sqrt(Random(0, 1))

        $g_aXpGainVfxSparks[$iBase + $i][0] = $iStartX + (Cos($fStartAngle) * $fStartDist)
        $g_aXpGainVfxSparks[$iBase + $i][1] = $iStartY + (Sin($fStartAngle) * $fStartDist)
        $g_aXpGainVfxSparks[$iBase + $i][2] = $iEndX + (Cos($fEndAngle) * $fEndDist)
        $g_aXpGainVfxSparks[$iBase + $i][3] = $iEndY + (Sin($fEndAngle) * $fEndDist)
        $g_aXpGainVfxSparks[$iBase + $i][4] = Random(0, $XP_GAIN_VFX_SPARK_SPAWN_SPREAD_MS)
        $g_aXpGainVfxSparks[$iBase + $i][5] = 0
        $g_aXpGainVfxSparks[$iBase + $i][6] = $iEventId
    Next
EndFunc

Func XpGainVfx_UpdateSparks($fDeltaMs)
    Local $iCount = UBound($g_aXpGainVfxSparks)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fSpawnDelay = $g_aXpGainVfxSparks[$i][4]
        If $fSpawnDelay > 0 Then
            $fSpawnDelay -= $fDeltaMs
            If $fSpawnDelay < 0 Then
                $fSpawnDelay = 0
            EndIf
            $g_aXpGainVfxSparks[$i][4] = $fSpawnDelay
            If $iWrite <> $i Then
                For $j = 0 To 6
                    $g_aXpGainVfxSparks[$iWrite][$j] = $g_aXpGainVfxSparks[$i][$j]
                Next
            EndIf
            $iWrite += 1
            ContinueLoop
        EndIf

        Local $fElapsed = $g_aXpGainVfxSparks[$i][5] + $fDeltaMs
        If $fElapsed >= $XP_GAIN_VFX_SPARK_TRAVEL_MS Then
            XpGainVfx_NotifySparkArrived(Int($g_aXpGainVfxSparks[$i][6]))
            ContinueLoop
        EndIf

        $g_aXpGainVfxSparks[$i][5] = $fElapsed
        If $iWrite <> $i Then
            For $j = 0 To 6
                $g_aXpGainVfxSparks[$iWrite][$j] = $g_aXpGainVfxSparks[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aXpGainVfxSparks[$iWrite][7]
EndFunc

Func XpGainVfx_NotifySparkArrived($iEventId)
    For $i = 0 To UBound($g_aXpGainVfxEvents) - 1
        If Int($g_aXpGainVfxEvents[$i][0]) = $iEventId Then
            $g_aXpGainVfxEvents[$i][5] += 1
            Return
        EndIf
    Next
EndFunc

; Detecte les evenements dont toutes les etincelles sont arrivees : declenche
; le texte "+1 XP" + l'anneau chez James, puis retire l'evenement (les traits
; eventuellement encore visibles se terminent seuls via XpGainVfx_UpdateTraits).
Func XpGainVfx_ResolveCompletedEvents()
    Local $iCount = UBound($g_aXpGainVfxEvents)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        If $g_aXpGainVfxEvents[$i][4] And Int($g_aXpGainVfxEvents[$i][5]) >= $XP_GAIN_VFX_SPARK_COUNT Then
            XpGainVfx_SpawnArrivalRing()
            Teacher_AnimateXpGain(Int($g_aXpGainVfxEvents[$i][3]))
            ContinueLoop
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To 5
                $g_aXpGainVfxEvents[$iWrite][$j] = $g_aXpGainVfxEvents[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aXpGainVfxEvents[$iWrite][6]
EndFunc

Func XpGainVfx_SpawnArrivalRing()
    Local $iX = 0, $iY = 0
    If Not Teacher_GetHeadAnchorScreenPoint($iX, $iY) Then
        Return
    EndIf

    Local $iBase = UBound($g_aXpGainVfxRings)
    ReDim $g_aXpGainVfxRings[$iBase + 1][3]
    $g_aXpGainVfxRings[$iBase][0] = $iX
    $g_aXpGainVfxRings[$iBase][1] = $iY
    $g_aXpGainVfxRings[$iBase][2] = 0
EndFunc

Func XpGainVfx_UpdateRings($fDeltaMs)
    Local $iCount = UBound($g_aXpGainVfxRings)
    If $iCount = 0 Then
        Return
    EndIf

    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_aXpGainVfxRings[$i][2] + $fDeltaMs
        If $fElapsed >= $XP_GAIN_VFX_RING_MS Then
            ContinueLoop
        EndIf

        $g_aXpGainVfxRings[$i][2] = $fElapsed
        If $iWrite <> $i Then
            For $j = 0 To 2
                $g_aXpGainVfxRings[$iWrite][$j] = $g_aXpGainVfxRings[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aXpGainVfxRings[$iWrite][3]
EndFunc

Func XpGainVfx_EaseOutQuad($fRatio)
    Return 1 - ((1 - $fRatio) * (1 - $fRatio))
EndFunc

Func XpGainVfx_Draw()
    XpGainVfx_DrawTraits()
    XpGainVfx_DrawMasses()
    XpGainVfx_DrawSparks()
    XpGainVfx_DrawRings()
EndFunc

Func XpGainVfx_DrawTraits()
    Local $iCount = UBound($g_aXpGainVfxTraits)
    If $iCount = 0 Then
        Return
    EndIf

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $fHoldEnd = $XP_GAIN_VFX_CONVERGE_MS + $XP_GAIN_VFX_MASS_HOLD_MS
    Local $iRgb = BitAND($GRADE_CHANGE_COLOR, 0x00FFFFFF)

    For $i = 0 To $iCount - 1
        Local $iStudent = Int($g_aXpGainVfxTraits[$i][0])
        Local $iCenterX = 0, $iCenterY = 0
        If Not Student_GetHeadScreenPoint($iStudent, $iCenterX, $iCenterY) Then
            ContinueLoop
        EndIf

        Local $fElapsed = $g_aXpGainVfxTraits[$i][1]
        Local $fRadiusWorld = 0
        Local $fAlpha = 0
        If $fElapsed < $XP_GAIN_VFX_CONVERGE_MS Then
            Local $fRatio = $fElapsed / $XP_GAIN_VFX_CONVERGE_MS
            Local $fEased = XpGainVfx_EaseOutQuad($fRatio)
            $fRadiusWorld = $g_aXpGainVfxTraits[$i][6] * (1 - $fEased)
            $fAlpha = $fRatio
        ElseIf $fElapsed < $fHoldEnd Then
            $fRadiusWorld = 0
            $fAlpha = 1
        Else
            Local $fExplodeDurationMs = $g_aXpGainVfxTraits[$i][5]
            If $fExplodeDurationMs <= 0 Then
                ContinueLoop
            EndIf
            Local $fExplodeElapsed = $fElapsed - $fHoldEnd
            Local $fRatio = $fExplodeElapsed / $fExplodeDurationMs
            If $fRatio > 1 Then
                $fRatio = 1
            EndIf
            $fRadiusWorld = $g_aXpGainVfxTraits[$i][4] * XpGainVfx_EaseOutQuad($fRatio)
            $fAlpha = 1 - $fRatio
        EndIf

        If $fAlpha <= 0 Then
            ContinueLoop
        EndIf

        Local $fAngle = $g_aXpGainVfxTraits[$i][2]
        Local $fDirX = Cos($fAngle)
        Local $fDirY = Sin($fAngle)
        Local $fRadiusScreen = $fRadiusWorld * $WORLD_RENDER_SCALE
        Local $fPosX = $iCenterX + ($fDirX * $fRadiusScreen)
        Local $fPosY = $iCenterY + ($fDirY * $fRadiusScreen)
        Local $fHalfLen = ($g_aXpGainVfxTraits[$i][3] * $WORLD_RENDER_SCALE) / 2
        Local $iX1 = Int($fPosX - ($fDirX * $fHalfLen))
        Local $iY1 = Int($fPosY - ($fDirY * $fHalfLen))
        Local $iX2 = Int($fPosX + ($fDirX * $fHalfLen))
        Local $iY2 = Int($fPosY + ($fDirY * $fHalfLen))

        Local $iCoreAlpha = Int(255 * $fAlpha)
        Local $iGlowAlpha = Int(255 * $fAlpha * 0.5)
        Local $iGlowWidth = Render_ScaledSize($XP_GAIN_VFX_TRAIT_WIDTH + ($XP_GAIN_VFX_TRAIT_GLOW * 2))
        Local $iCoreWidth = Render_ScaledSize($XP_GAIN_VFX_TRAIT_WIDTH)

        Local $hGlowPen = _GDIPlus_PenCreate(BitOR(BitShift($iGlowAlpha, -24), $iRgb), $iGlowWidth)
        _GDIPlus_GraphicsDrawLine($hGfx, $iX1, $iY1, $iX2, $iY2, $hGlowPen)
        _GDIPlus_PenDispose($hGlowPen)

        Local $hCorePen = _GDIPlus_PenCreate(BitOR(BitShift($iCoreAlpha, -24), $iRgb), $iCoreWidth)
        _GDIPlus_GraphicsDrawLine($hGfx, $iX1, $iY1, $iX2, $iY2, $hCorePen)
        _GDIPlus_PenDispose($hCorePen)
    Next
EndFunc

; Masse organique (issue #682) : pendant la tenue apres convergence, quelques
; lumps glow (blanc au centre, GRADE_CHANGE_COLOR sur les bords) se superposent
; sur l'eleve pour donner un aspect irregulier/organique.
Func XpGainVfx_DrawMasses()
    Local $iCount = UBound($g_aXpGainVfxEvents)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fHoldStart = $XP_GAIN_VFX_CONVERGE_MS
    Local $fHoldEnd = $XP_GAIN_VFX_CONVERGE_MS + $XP_GAIN_VFX_MASS_HOLD_MS
    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_aXpGainVfxEvents[$i][2]
        If $fElapsed < $fHoldStart Or $fElapsed >= $fHoldEnd Then
            ContinueLoop
        EndIf

        Local $iCenterX = 0, $iCenterY = 0
        If Not Student_GetHeadScreenPoint(Int($g_aXpGainVfxEvents[$i][1]), $iCenterX, $iCenterY) Then
            ContinueLoop
        EndIf

        XpGainVfx_DrawMassLumps($iCenterX, $iCenterY)
    Next
EndFunc

Func XpGainVfx_DrawMassLumps($iCenterX, $iCenterY)
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iEdgeRgb = BitAND($GRADE_CHANGE_COLOR, 0x00FFFFFF)
    Local $fOffsetScreen = $XP_GAIN_VFX_MASS_LUMP_OFFSET * $WORLD_RENDER_SCALE

    For $i = 0 To $XP_GAIN_VFX_MASS_LUMP_COUNT - 1
        Local $fAngle = Random(0, 6.28318530718)
        Local $fDist = $fOffsetScreen * Random(0, 1)
        Local $iLumpX = Int($iCenterX + (Cos($fAngle) * $fDist))
        Local $iLumpY = Int($iCenterY + (Sin($fAngle) * $fDist))
        Local $iRadius = Render_ScaledSize(Random($XP_GAIN_VFX_MASS_LUMP_RADIUS_MIN, $XP_GAIN_VFX_MASS_LUMP_RADIUS_MAX))
        Local $iDiam = $iRadius * 2

        Local $hEdgeBrush = Render_CreateSolidBrush(BitOR(BitShift(70, -24), $iEdgeRgb))
        _GDIPlus_GraphicsFillEllipse($hGfx, $iLumpX - $iRadius, $iLumpY - $iRadius, $iDiam, $iDiam, $hEdgeBrush)
        _GDIPlus_BrushDispose($hEdgeBrush)

        Local $iMidRadius = Int($iRadius * 0.7)
        Local $iMidDiam = $iMidRadius * 2
        Local $hMidBrush = Render_CreateSolidBrush(BitOR(BitShift(160, -24), $iEdgeRgb))
        _GDIPlus_GraphicsFillEllipse($hGfx, $iLumpX - $iMidRadius, $iLumpY - $iMidRadius, $iMidDiam, $iMidDiam, $hMidBrush)
        _GDIPlus_BrushDispose($hMidBrush)

        Local $iCoreRadius = Int($iRadius * 0.4)
        Local $iCoreDiam = $iCoreRadius * 2
        Local $hCoreBrush = Render_CreateSolidBrush(BitOR(BitShift(220, -24), 0x00FFFFFF))
        _GDIPlus_GraphicsFillEllipse($hGfx, $iLumpX - $iCoreRadius, $iLumpY - $iCoreRadius, $iCoreDiam, $iCoreDiam, $hCoreBrush)
        _GDIPlus_BrushDispose($hCoreBrush)
    Next
EndFunc

Func XpGainVfx_DrawSparks()
    Local $iCount = UBound($g_aXpGainVfxSparks)
    If $iCount = 0 Then
        Return
    EndIf

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iRgb = BitAND($GRADE_CHANGE_COLOR, 0x00FFFFFF)
    Local $iCoreSize = Render_ScaledSize($XP_GAIN_VFX_SPARK_SIZE)
    Local $iGlowPad = Render_ScaledSize($XP_GAIN_VFX_SPARK_GLOW)

    For $i = 0 To $iCount - 1
        If $g_aXpGainVfxSparks[$i][4] > 0 Then
            ContinueLoop
        EndIf

        Local $fRatio = $g_aXpGainVfxSparks[$i][5] / $XP_GAIN_VFX_SPARK_TRAVEL_MS
        If $fRatio < 0 Then
            $fRatio = 0
        ElseIf $fRatio > 1 Then
            $fRatio = 1
        EndIf
        Local $fEased = ($fRatio * $fRatio) * (3 - (2 * $fRatio))

        Local $fX = $g_aXpGainVfxSparks[$i][0] + (($g_aXpGainVfxSparks[$i][2] - $g_aXpGainVfxSparks[$i][0]) * $fEased)
        Local $fY = $g_aXpGainVfxSparks[$i][1] + (($g_aXpGainVfxSparks[$i][3] - $g_aXpGainVfxSparks[$i][1]) * $fEased)
        Local $iX = Int($fX)
        Local $iY = Int($fY)

        Local $hGlowBrush = Render_CreateSolidBrush(BitOR(BitShift(90, -24), $iRgb))
        _GDIPlus_GraphicsFillRect($hGfx, $iX - $iGlowPad, $iY - $iGlowPad, $iCoreSize + ($iGlowPad * 2), $iCoreSize + ($iGlowPad * 2), $hGlowBrush)
        _GDIPlus_BrushDispose($hGlowBrush)

        Local $hCoreBrush = Render_CreateSolidBrush(BitOR(BitShift(255, -24), 0x00FFFFFF))
        _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iCoreSize, $iCoreSize, $hCoreBrush)
        _GDIPlus_BrushDispose($hCoreBrush)
    Next
EndFunc

Func XpGainVfx_DrawRings()
    Local $iCount = UBound($g_aXpGainVfxRings)
    If $iCount = 0 Then
        Return
    EndIf

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iRgb = BitAND($GRADE_CHANGE_COLOR, 0x00FFFFFF)
    For $i = 0 To $iCount - 1
        Local $fRatio = $g_aXpGainVfxRings[$i][2] / $XP_GAIN_VFX_RING_MS
        If $fRatio < 0 Then
            $fRatio = 0
        ElseIf $fRatio > 1 Then
            $fRatio = 1
        EndIf

        Local $fDiameterWorld = $XP_GAIN_VFX_RING_MIN_DIAMETER + (($XP_GAIN_VFX_RING_MAX_DIAMETER - $XP_GAIN_VFX_RING_MIN_DIAMETER) * $fRatio)
        Local $iDiameter = Render_ScaledSize(Int($fDiameterWorld))
        Local $iAlpha = Int(255 * (1 - $fRatio))
        If $iAlpha <= 0 Then
            ContinueLoop
        EndIf

        Local $iCenterX = Int($g_aXpGainVfxRings[$i][0])
        Local $iCenterY = Int($g_aXpGainVfxRings[$i][1])
        Local $hPen = _GDIPlus_PenCreate(BitOR(BitShift($iAlpha, -24), $iRgb), Render_ScaledSize(1))
        _GDIPlus_GraphicsDrawEllipse($hGfx, $iCenterX - Int($iDiameter / 2), $iCenterY - Int($iDiameter / 2), $iDiameter, $iDiameter, $hPen)
        _GDIPlus_PenDispose($hPen)
    Next
EndFunc
