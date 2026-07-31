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

            Case $PARTICLE_TYPE_SMOKE
                ; Derive lente vers l'exterieur, sans gravite : le nuage garde sa
                ; direction (par rapport au centre de James) et ralentit peu a peu.
                $g_aParticles[$i][0] += $g_aParticles[$i][2] * $fDeltaSeconds
                $g_aParticles[$i][1] += $g_aParticles[$i][3] * $fDeltaSeconds
                Local $fSmokeDamp = 1 - (1.1 * $fDeltaSeconds)
                If $fSmokeDamp < 0 Then $fSmokeDamp = 0
                $g_aParticles[$i][2] *= $fSmokeDamp
                $g_aParticles[$i][3] *= $fSmokeDamp

            Case $PARTICLE_TYPE_DWAYNE_SEAT
                ; Particules de la place surveillee par Dwayne (issue #642) :
                ; montee lente et rectiligne de startY [10] vers targetY [11]
                ; (au plus 5 px monde vers le haut) sur toute la vie ; X fixe.
                Local $fRiseRatio = 1 - ($fLife / $fLifeMax)
                If $fRiseRatio < 0 Then
                    $fRiseRatio = 0
                ElseIf $fRiseRatio > 1 Then
                    $fRiseRatio = 1
                EndIf
                $g_aParticles[$i][1] = $g_aParticles[$i][10] + (($g_aParticles[$i][11] - $g_aParticles[$i][10]) * $fRiseRatio)

            Case $PARTICLE_TYPE_CLASS_OBJECT
                ; Objet lance reste au sol (US #745) : montee de startY [10] vers
                ; targetY [11] en ease-in-out sur toute la vie ; X fixe.
                Local $fObjRatio = 1 - ($fLife / $fLifeMax)
                If $fObjRatio < 0 Then
                    $fObjRatio = 0
                ElseIf $fObjRatio > 1 Then
                    $fObjRatio = 1
                EndIf
                Local $fObjEased
                If $fObjRatio < 0.5 Then
                    $fObjEased = 2 * $fObjRatio * $fObjRatio
                Else
                    Local $fObjInv = (-2 * $fObjRatio) + 2
                    $fObjEased = 1 - (($fObjInv * $fObjInv) / 2)
                EndIf
                $g_aParticles[$i][1] = $g_aParticles[$i][10] + (($g_aParticles[$i][11] - $g_aParticles[$i][10]) * $fObjEased)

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

; Nuage de fumee (issue #539) : $JAMES_PYJAMA_SMOKE_COUNT bouffees a bords
; irreguliers apparaissent centrees sur ($iCenterX, $iCenterY), reparties
; equitablement autour du centre (angles regulierement espaces + jitter, donc
; aucun cote privilegie) puis s'ecartent doucement en gardant leur direction.
; Le rendu reutilise des textures pre-cuites (cf. Smoke_EnsurePuffBitmaps).
Func Particles_SpawnSmokePuff($iCenterX, $iCenterY)
    Local $iCount = $JAMES_PYJAMA_SMOKE_COUNT
    If $iCount < 1 Then Return
    Sound_PlaySfx("assets/sounds/sfx/34__SFX_windTriple.wav")
    Smoke_EnsurePuffBitmaps()
    Local $iBase = UBound($g_aParticles)
    ReDim $g_aParticles[$iBase + $iCount][13]

    Local $fLifeMinS = $JAMES_PYJAMA_SMOKE_LIFE_MIN_MS / 1000
    Local $fLifeRangeS = ($JAMES_PYJAMA_SMOKE_LIFE_MAX_MS - $JAMES_PYJAMA_SMOKE_LIFE_MIN_MS) / 1000
    Local $iSpawnRadius = Render_ScaledOffset($JAMES_PYJAMA_SMOKE_SPAWN_RADIUS)
    Local $iSpeedMin = Render_ScaledOffset($JAMES_PYJAMA_SMOKE_SPEED_MIN)
    Local $iSpeedRange = Render_ScaledOffset($JAMES_PYJAMA_SMOKE_SPEED_MAX - $JAMES_PYJAMA_SMOKE_SPEED_MIN)
    Local $iBaseSize = Render_ScaledOffset($JAMES_PYJAMA_SMOKE_SIZE)
    If $iBaseSize < 2 Then $iBaseSize = 2

    For $i = 0 To $iCount - 1
        Local $fAngle = (($i + 0.5) / $iCount) * 6.28318530718
        $fAngle += Random(-0.28, 0.28)
        Local $fDirX = Cos($fAngle)
        Local $fDirY = Sin($fAngle)
        ; Position initiale : decalage le long de la direction, borne a +/- radius
        ; en x et en y (le vecteur unitaire garantit |offset| <= radius). Le
        ; minimum eleve ecarte les bouffees du centre des le depart (dispersion).
        Local $fOffset = Random(0.5, 1.0) * $iSpawnRadius
        Local $fSpeed = $iSpeedMin + Random(0, $iSpeedRange)
        Local $fLife = $fLifeMinS + Random(0, $fLifeRangeS)

        $g_aParticles[$iBase + $i][0] = $iCenterX + ($fDirX * $fOffset)
        $g_aParticles[$iBase + $i][1] = $iCenterY + ($fDirY * $fOffset)
        $g_aParticles[$iBase + $i][2] = $fDirX * $fSpeed
        $g_aParticles[$iBase + $i][3] = $fDirY * $fSpeed
        $g_aParticles[$iBase + $i][4] = $fLife
        $g_aParticles[$iBase + $i][5] = $fLife
        $g_aParticles[$iBase + $i][6] = $iBaseSize + Render_ScaledOffset(Random(-1, 2, 1))
        $g_aParticles[$iBase + $i][7] = Particles_VarySmokeTint($COLOR_SMOKE_TINT_RGB, $JAMES_PYJAMA_SMOKE_COLOR_VARIATION)
        $g_aParticles[$iBase + $i][8] = Random(0, 6.28318530718)
        $g_aParticles[$iBase + $i][9] = $PARTICLE_TYPE_SMOKE
        $g_aParticles[$iBase + $i][10] = 0
        $g_aParticles[$iBase + $i][11] = 0
        $g_aParticles[$iBase + $i][12] = 0
    Next
EndFunc

; Applique une legere variation aleatoire par canal a la teinte de base des
; nuages, pour que chaque bouffee soit legerement differente (aspect fumee).
Func Particles_VarySmokeTint($iBaseRgb, $iVar)
    Local $iR = BitAND(BitShift($iBaseRgb, 16), 0xFF) + Random(-$iVar, $iVar, 1)
    Local $iG = BitAND(BitShift($iBaseRgb, 8), 0xFF) + Random(-$iVar, $iVar, 1)
    Local $iB = BitAND($iBaseRgb, 0xFF) + Random(-$iVar, $iVar, 1)
    If $iR < 0 Then $iR = 0
    If $iR > 255 Then $iR = 255
    If $iG < 0 Then $iG = 0
    If $iG > 255 Then $iG = 255
    If $iB < 0 Then $iB = 0
    If $iB > 255 Then $iB = 255
    Return BitOR(BitShift($iR, -16), BitShift($iG, -8), $iB)
EndFunc

; Construit une fois pour toutes les $JAMES_PYJAMA_SMOKE_TEXTURE_COUNT textures de
; fumee (bords irreguliers), pour que le rendu ne fasse plus qu'un blit par
; particule (perf : evite les dizaines d'ellipses antialiasees par frame). No-op
; si deja construites. Enregistre le disposer (cf. [[project_disposers_registry]]).
Func Smoke_EnsurePuffBitmaps()
    If UBound($g_ahSmokePuffBitmaps) > 0 Then Return
    Local $iCount = $JAMES_PYJAMA_SMOKE_TEXTURE_COUNT
    Local $iSize = $JAMES_PYJAMA_SMOKE_TEXTURE_SIZE
    Local $ahBitmaps[$iCount]
    Local $iBuilt = 0
    For $iVar = 0 To $iCount - 1
        Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iSize, $iSize, $GDIP_PXF32PARGB)
        If $hBmp = 0 Then ContinueLoop
        Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBmp)
        If $hGfx = 0 Then
            _GDIPlus_BitmapDispose($hBmp)
            ContinueLoop
        EndIf
        _GDIPlus_GraphicsSetSmoothingMode($hGfx, 2)   ; antialias haute qualite
        _GDIPlus_GraphicsClear($hGfx, 0x00000000)
        Smoke_PaintPuffTexture($hGfx, $iSize, Particles_VarySmokeTint($COLOR_SMOKE_TINT_RGB, $JAMES_PYJAMA_SMOKE_COLOR_VARIATION))
        _GDIPlus_GraphicsDispose($hGfx)
        $ahBitmaps[$iBuilt] = $hBmp
        $iBuilt += 1
    Next
    If $iBuilt = 0 Then Return
    If $iBuilt < $iCount Then ReDim $ahBitmaps[$iBuilt]
    $g_ahSmokePuffBitmaps = $ahBitmaps
    Render_RegisterDisposer("Smoke_DisposePuffBitmaps")
EndFunc

; Peint une bouffee de fumee a bords IRREGULIERS dans le graphics d'une texture :
; une nuee de disques (lumps) de tailles/positions aleatoires. Un halo exterieur
; a faible alpha rend les bords lumpy et doux, un coeur plus opaque densifie le
; centre. Teinte $iTint (variee par texture -> legeres differences entre nuages).
Func Smoke_PaintPuffTexture($hGfx, $iSize, $iTint)
    Local $iTintRGB = BitAND($iTint, 0x00FFFFFF)
    Local $fCenter = $iSize / 2
    Local $fMaxR = ($iSize / 2) - 2
    If $fMaxR < 2 Then $fMaxR = 2

    ; Halo exterieur : lumps repartis en couronne, alpha faible -> silhouette
    ; irreguliere et bords qui s'estompent.
    Local $iHaloCount = 16
    For $i = 0 To $iHaloCount - 1
        Local $fA = (($i + 0.5) / $iHaloCount) * 6.28318530718 + Random(-0.30, 0.30)
        Local $fDist = $fMaxR * Random(0.45, 0.82)
        Local $fR = $fMaxR * Random(0.30, 0.55)
        Local $hBrush = Render_CreateSolidBrush(BitOR(BitShift(Random(28, 70, 1), -24), $iTintRGB))
        _GDIPlus_GraphicsFillEllipse($hGfx, ($fCenter + (Cos($fA) * $fDist)) - $fR, ($fCenter + (Sin($fA) * $fDist)) - $fR, $fR * 2, $fR * 2, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
    Next

    ; Coeur : lumps proches du centre, alpha eleve -> centre quasi opaque.
    Local $iCoreCount = 10
    For $i = 0 To $iCoreCount - 1
        Local $fA = Random(0, 6.28318530718)
        Local $fDist = $fMaxR * Random(0, 0.42)
        Local $fR = $fMaxR * Random(0.30, 0.55)
        Local $hBrush = Render_CreateSolidBrush(BitOR(BitShift(Random(150, 235, 1), -24), $iTintRGB))
        _GDIPlus_GraphicsFillEllipse($hGfx, ($fCenter + (Cos($fA) * $fDist)) - $fR, ($fCenter + (Sin($fA) * $fDist)) - $fR, $fR * 2, $fR * 2, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
    Next
EndFunc

Func Smoke_DisposePuffBitmaps()
    For $i = 0 To UBound($g_ahSmokePuffBitmaps) - 1
        If $g_ahSmokePuffBitmaps[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_ahSmokePuffBitmaps[$i])
            $g_ahSmokePuffBitmaps[$i] = 0
        EndIf
    Next
    Local $aEmpty[0]
    $g_ahSmokePuffBitmaps = $aEmpty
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

; Une particule de la place surveillee par Dwayne (issue #642), a partir du
; centre MONDE ($iCenterWorldX, $iCenterWorldY) d'une table ciblee. Les positions
; ([0],[1],[10],[11]) sont stockees en coordonnees MONDE (fixes a la scene, donc
; suivent la camera) et converties a l'ecran au rendu. Tirage uniforme dans un
; disque de rayon $DWAYNE_SEAT_PARTICLE_RADIUS px monde, montee de RISE px monde
; vers le haut, vie 1-2 s. Rendu : un pixel monde plein ($WORLD_RENDER_SCALE).
Func Particles_SpawnDwayneSeatGlow($iCenterWorldX, $iCenterWorldY)
    Local $iBase = UBound($g_aParticles)
    ReDim $g_aParticles[$iBase + 1][13]

    ; Tirage uniforme dans le disque : rayon = R * sqrt(u), angle uniforme.
    ; Offsets en px monde (arrondis pour caler sur la grille de pixels monde).
    Local $fAngle = Random(0, 6.28318530718)
    Local $fRadius = $DWAYNE_SEAT_PARTICLE_RADIUS * Sqrt(Random(0, 1))
    Local $iX = $iCenterWorldX + Int(Cos($fAngle) * $fRadius)
    Local $iY = $iCenterWorldY + Int(Sin($fAngle) * $fRadius) - 2

    Local $fLife = Random($DWAYNE_SEAT_PARTICLE_LIFE_MIN_MS, $DWAYNE_SEAT_PARTICLE_LIFE_MAX_MS, 1) / 1000
    Local $iRise = Random($DWAYNE_SEAT_PARTICLE_RISE_MIN, $DWAYNE_SEAT_PARTICLE_RISE_MAX, 1)

    $g_aParticles[$iBase][0] = $iX
    $g_aParticles[$iBase][1] = $iY
    $g_aParticles[$iBase][2] = 0
    $g_aParticles[$iBase][3] = 0
    $g_aParticles[$iBase][4] = $fLife
    $g_aParticles[$iBase][5] = $fLife
    $g_aParticles[$iBase][6] = $WORLD_RENDER_SCALE
    $g_aParticles[$iBase][7] = $DWAYNE_SEAT_PARTICLE_COLOR_RGB
    $g_aParticles[$iBase][8] = 0
    $g_aParticles[$iBase][9] = $PARTICLE_TYPE_DWAYNE_SEAT
    $g_aParticles[$iBase][10] = $iY
    $g_aParticles[$iBase][11] = $iY - $iRise
    $g_aParticles[$iBase][12] = 0
EndFunc

; Une particule de l'objet lance reste au sol (US #745), a partir d'un point
; MONDE tire par l'appelant dans la bande au-dessus de l'objet. Position stockee
; en coordonnees MONDE (converties a l'ecran au rendu -> suit la camera), montee
; de RISE px monde en ease-in-out sur toute sa vie. Le coeur part opaque ([8])
; et s'eteint jusqu'a 0 ; le glow suit cet alpha, anneau par anneau.
Func Particles_SpawnClassObjectGlow($iWorldX, $iWorldY)
    Local $iBase = UBound($g_aParticles)
    ReDim $g_aParticles[$iBase + 1][13]

    Local $fLife = Random($CLASS_OBJECT_PARTICLE_LIFE_MIN_MS, $CLASS_OBJECT_PARTICLE_LIFE_MAX_MS, 1) / 1000
    Local $iRise = Random($CLASS_OBJECT_PARTICLE_RISE_MIN, $CLASS_OBJECT_PARTICLE_RISE_MAX, 1)

    $g_aParticles[$iBase][0] = $iWorldX
    $g_aParticles[$iBase][1] = $iWorldY
    $g_aParticles[$iBase][2] = 0
    $g_aParticles[$iBase][3] = 0
    $g_aParticles[$iBase][4] = $fLife
    $g_aParticles[$iBase][5] = $fLife
    $g_aParticles[$iBase][6] = $WORLD_RENDER_SCALE
    $g_aParticles[$iBase][7] = $CLASS_OBJECT_PARTICLE_COLOR_RGB
    $g_aParticles[$iBase][8] = $CLASS_OBJECT_PARTICLE_ALPHA_START
    $g_aParticles[$iBase][9] = $PARTICLE_TYPE_CLASS_OBJECT
    $g_aParticles[$iBase][10] = $iWorldY
    $g_aParticles[$iBase][11] = $iWorldY - $iRise
    $g_aParticles[$iBase][12] = 0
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

                ; Brosses partagees (issue #737) : 3 create + 3 dispose GDI+ par
                ; particule et par frame auparavant. Ne pas disposer.
                Local $hGlowOuterBrush = Render_GetSolidBrush($iGlowOuterColor)
                Local $hGlowInnerBrush = Render_GetSolidBrush($iGlowInnerColor)
                Local $hCenterBrush = Render_GetSolidBrush($iCenterColor)

                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iOuterPad), Int($fY - $iOuterPad), $iSize + ($iOuterPad * 2), $iSize + ($iOuterPad * 2), $hGlowOuterBrush)
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iInnerPad), Int($fY - $iInnerPad), $iSize + ($iInnerPad * 2), $iSize + ($iInnerPad * 2), $hGlowInnerBrush)
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX), Int($fY), $iSize, $iSize, $hCenterBrush)

            Case $PARTICLE_TYPE_SMOKE
                ; Rendu = simple blit d'une texture de fumee pre-cuite a bords
                ; irreguliers (cf. Smoke_EnsurePuffBitmaps) -> 1 DrawImage/particule
                ; au lieu de dizaines d'ellipses antialiasees (perf). La bouffee
                ; reste opaque toute sa vie puis s'estompe seulement sur ses
                ; dernieres $JAMES_PYJAMA_SMOKE_FADE_OUT_MS ms ($fLife = vie
                ; restante, s), et grossit un peu avec l'age.
                Local $iSmokeTexCount = UBound($g_ahSmokePuffBitmaps)
                If $iSmokeTexCount = 0 Then ContinueLoop

                Local $fSmokeVis = 1.0
                Local $fSmokeFadeOutS = $JAMES_PYJAMA_SMOKE_FADE_OUT_MS / 1000
                If $fSmokeFadeOutS > 0 And $fLife < $fSmokeFadeOutS Then
                    $fSmokeVis = $fLife / $fSmokeFadeOutS
                EndIf
                If $fSmokeVis <= 0 Then ContinueLoop

                Local $fSmokeAge = 1 - $fAlphaRatio
                Local $iRadius = Int($iSize * (0.9 + (0.8 * $fSmokeAge)))
                If $iRadius < 2 Then $iRadius = 2
                Local $iDiam = $iRadius * 2
                Local $iDstX = Int($fX - $iRadius)
                Local $iDstY = Int($fY - $iRadius)

                ; Variante de texture stable par particule (via la graine [8]).
                Local $iVariant = Mod(Int($g_aParticles[$i][8] * 97), $iSmokeTexCount)
                If $iVariant < 0 Then $iVariant += $iSmokeTexCount
                Local $hSmokeBmp = $g_ahSmokePuffBitmaps[$iVariant]

                If $fSmokeVis >= 0.995 Then
                    _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hSmokeBmp, $iDstX, $iDstY, $iDiam, $iDiam)
                Else
                    ; Handle partage (issue #737) : creer/detruire un
                    ; ImageAttributes par bouffee et par frame etait le chemin
                    ; lent de GDI+. Ne pas disposer.
                    Local $hSmokeAttr = Render_ApplyFadeImageAttributes($fSmokeVis)
                    If $hSmokeAttr <> 0 Then
                        _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hSmokeBmp, 0, 0, $JAMES_PYJAMA_SMOKE_TEXTURE_SIZE, $JAMES_PYJAMA_SMOKE_TEXTURE_SIZE, $iDstX, $iDstY, $iDiam, $iDiam, $hSmokeAttr)
                    Else
                        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hSmokeBmp, $iDstX, $iDstY, $iDiam, $iDiam)
                    EndIf
                EndIf

            Case $PARTICLE_TYPE_DWAYNE_SEAT
                ; Place surveillee par Dwayne (issue #642) : un pixel monde plein
                ; ($iSize = $WORLD_RENDER_SCALE) de couleur $g_aParticles[$i][7].
                ; Apparition en court fondu, plein, puis disparition en fade out
                ; sur la fin de vie ([5] = vie totale, [4] = vie restante, s).
                Local $fSeatVis = 1.0
                Local $fSeatAgeS = $fLifeMax - $fLife
                If $fSeatAgeS < $DWAYNE_SEAT_PARTICLE_FADE_IN_S Then
                    $fSeatVis = $fSeatAgeS / $DWAYNE_SEAT_PARTICLE_FADE_IN_S
                ElseIf $fLife < $DWAYNE_SEAT_PARTICLE_FADE_OUT_S Then
                    $fSeatVis = $fLife / $DWAYNE_SEAT_PARTICLE_FADE_OUT_S
                EndIf
                If $fSeatVis <= 0 Then
                    ContinueLoop
                EndIf

                Local $iSeatAlpha = Int(255 * $fSeatVis)
                If $iSeatAlpha > 255 Then
                    $iSeatAlpha = 255
                EndIf
                Local $iSeatColor = BitOR(BitShift($iSeatAlpha, -24), BitAND($g_aParticles[$i][7], 0x00FFFFFF))
                Local $hSeatBrush = Render_GetSolidBrush($iSeatColor)
                ; Positions stockees en MONDE -> converties a l'ecran ici (fixes a
                ; la scene : suivent la camera).
                Local $iSeatScreenX = Render_WorldToScreenX($fX)
                Local $iSeatScreenY = Render_WorldToScreenY($fY)
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iSeatScreenX, $iSeatScreenY, $iSize, $iSize, $hSeatBrush)

            Case $PARTICLE_TYPE_CLASS_OBJECT
                ; Objet lance reste au sol (US #745) : un pixel monde plein qui
                ; s'eteint de $CLASS_OBJECT_PARTICLE_ALPHA_START a 0 sur sa vie,
                ; entoure d'un glow de sa propre couleur sur
                ; $CLASS_OBJECT_PARTICLE_GLOW_RADIUS px monde, dessine du plus
                ; lointain au plus proche. Chaque anneau prend une fraction de
                ; l'alpha courant du coeur : 3/4, 2/4 puis 1/4 sur 3 px.
                ; Alphas QUANTIFIES : ces particules vivent tout le cours, un
                ; alpha continu ferait varier la couleur a chaque frame et
                ; saturerait le cache de brosses partagees (256 entrees), qui
                ; serait alors vide en plein frame (cf. Render_GetSolidBrush).
                Local $iObjBaseAlpha = Int($g_aParticles[$i][8])
                Local $iObjAlpha = $CLASS_OBJECT_PARTICLE_ALPHA_STEP * Int(($iObjBaseAlpha * $fAlphaRatio) / $CLASS_OBJECT_PARTICLE_ALPHA_STEP)
                If $iObjAlpha <= 0 Then
                    ContinueLoop
                EndIf
                Local $iObjRgb = BitAND($g_aParticles[$i][7], 0x00FFFFFF)
                Local $iObjGlowRgb = BitAND($CLASS_OBJECT_PARTICLE_GLOW_COLOR_RGB, 0x00FFFFFF)

                Local $iObjScreenX = Render_WorldToScreenX($fX)
                Local $iObjScreenY = Render_WorldToScreenY($fY)

                ; Disques pleins empiles du plus large au plus petit, chacun a
                ; sa fraction de l'alpha du coeur : les recouvrements cumulent
                ; d'eux-memes, le halo s'intensifie donc vers le centre.
                For $iObjRing = $CLASS_OBJECT_PARTICLE_GLOW_RADIUS To 1 Step -1
                    Local $iObjRingAlpha = $CLASS_OBJECT_PARTICLE_ALPHA_STEP * Int(($iObjAlpha * $g_aClassObjectParticleGlowAlphaRatios[$iObjRing - 1]) / $CLASS_OBJECT_PARTICLE_ALPHA_STEP)
                    If $iObjRingAlpha <= 0 Then
                        ContinueLoop
                    EndIf
                    ; Brosse partagee (issue #737), ne pas disposer.
                    Local $hObjRingBrush = Render_GetSolidBrush(BitOR(BitShift($iObjRingAlpha, -24), $iObjGlowRgb))
                    Local $iObjRingPad = $iObjRing * $WORLD_RENDER_SCALE
                    _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], $iObjScreenX - $iObjRingPad, $iObjScreenY - $iObjRingPad, _
                            $iSize + ($iObjRingPad * 2), $iSize + ($iObjRingPad * 2), $hObjRingBrush)
                Next

                Local $hObjBrush = Render_GetSolidBrush(BitOR(BitShift($iObjAlpha, -24), $iObjRgb))
                _GDIPlus_GraphicsFillRect($g_tEngine[$ENGINE_LOGICAL_GFX], $iObjScreenX, $iObjScreenY, $iSize, $iSize, $hObjBrush)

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

                ; Brosses partagees (issue #737), ne pas disposer.
                Local $hGlowOuterBrush = Render_GetSolidBrush($iGlowOuterColor)
                Local $hGlowInnerBrush = Render_GetSolidBrush($iGlowInnerColor)
                Local $hCenterBrush = Render_GetSolidBrush($iCenterColor)

                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iOuterPad), Int($fY - $iOuterPad), $iSize + ($iOuterPad * 2), $iSize + ($iOuterPad * 2), $hGlowOuterBrush)
                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX - $iInnerPad), Int($fY - $iInnerPad), $iSize + ($iInnerPad * 2), $iSize + ($iInnerPad * 2), $hGlowInnerBrush)
                _GDIPlus_GraphicsFillEllipse($g_tEngine[$ENGINE_LOGICAL_GFX], Int($fX), Int($fY), $iSize, $iSize, $hCenterBrush)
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
