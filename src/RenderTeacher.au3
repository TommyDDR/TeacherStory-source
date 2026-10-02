; Noyau de glow generique, memoise PAR COULEUR : glow de survol des objets et
; PNJ du monde, glow actif des eleves, contour magenta de « Concentration ».
; 3 anneaux dont un lisere blanc en anneau 1. Cuire une couleur differente le
; fait rebasculer : cuire les cibles d'une meme couleur d'affilee.
Func Render_GetGlowKernel($iGlowColorRGB)
    If UBound($g_aGlowKernel, 1) = 0 Or $g_iGlowKernelColorRGB <> $iGlowColorRGB Then
        $g_aGlowKernel = Render_BuildGlowKernelOffsets($GLOW_RING_COUNT, $iGlowColorRGB, True)
        $g_iGlowKernelColorRGB = $iGlowColorRGB
    EndIf
    Return $g_aGlowKernel
EndFunc

; Noyau propre au corps de James (issue #836) : $JAMES_GLOW_RING_COUNT anneaux de
; la couleur du glow, sans le lisere blanc du noyau generique. Memoise par couleur
; ET par nombre d'anneaux : le halo de ramassage d'un objet de collection (#745)
; change la couleur a la volee, et le glow de « Coup de pouce » (#840) n'en
; demande qu'UN seul anneau.
Func Render_GetJamesGlowKernel($iGlowColorRGB, $iRingCount = $JAMES_GLOW_RING_COUNT)
    If UBound($g_aJamesGlowKernel, 1) = 0 Or $g_iJamesGlowKernelColorRGB <> $iGlowColorRGB _
            Or $g_iJamesGlowKernelRingCount <> $iRingCount Then
        $g_aJamesGlowKernel = Render_BuildGlowKernelOffsets($iRingCount, $iGlowColorRGB, True, False)
        $g_iJamesGlowKernelColorRGB = $iGlowColorRGB
        $g_iJamesGlowKernelRingCount = $iRingCount
    EndIf
    Return $g_aJamesGlowKernel
EndFunc

; Le padding reste celui du noyau generique ($JAMES_GLOW_PADDING) quel que soit le
; nombre d'anneaux du noyau de James : le bitmap garde ainsi sa taille, et les
; offsets de dessin du glow (Render_DrawTeacher) restent inchanges.
Func Render_CreateJamesGlowBitmap($hSourceBitmap, $iGlowColorRGB = $JAMES_GLOW_COLOR_RGB, _
        $iRingCount = $JAMES_GLOW_RING_COUNT)
    If $hSourceBitmap = 0 Then
        Return 0
    EndIf

    Local $iPadding = $JAMES_GLOW_PADDING
    Local $aKernelOffsets = Render_GetJamesGlowKernel($iGlowColorRGB, $iRingCount)
    Return Render_CreateGlowBitmapFromSource($hSourceBitmap, $aKernelOffsets, $iPadding, 24)
EndFunc

Func Render_DisposeTeacherGlowCache()
    For $iAnim = 0 To UBound($g_aJamesGlowBitmap) - 1
        For $iFrame = 0 To UBound($g_aJamesGlowBitmap, 2) - 1
            ; Glows passes par le cache des copies fondues (issue #1077).
            If $g_aJamesGlowBitmap[$iAnim][$iFrame] <> 0 Then
                Render_DisposeGlowBitmap($g_aJamesGlowBitmap[$iAnim][$iFrame])
                $g_aJamesGlowBitmap[$iAnim][$iFrame] = 0
            EndIf
            If $g_aJamesGlowFlipBitmap[$iAnim][$iFrame] <> 0 Then
                Render_DisposeGlowBitmap($g_aJamesGlowFlipBitmap[$iAnim][$iFrame])
                $g_aJamesGlowFlipBitmap[$iAnim][$iFrame] = 0
            EndIf
        Next
    Next
EndFunc

Func Render_PrewarmTeacherGlowCache()
    Render_DisposeTeacherGlowCache()
    If $g_aAssets[$ASSET_PROF_BODY] = 0 Then
        Return
    EndIf

    For $iAnim = 0 To UBound($g_aJamesFrameCounts) - 1
        Local $iFrameCount = Teacher_GetAnimationFrameCount($iAnim)
        If $iFrameCount < 1 Then
            ContinueLoop
        EndIf
        If $iFrameCount > $JAMES_GLOW_MAX_FRAMES Then
            $iFrameCount = $JAMES_GLOW_MAX_FRAMES
        EndIf

        For $iFrame = 0 To $iFrameCount - 1
            Local $hFrameBitmap = Render_CreateBitmapFromImageFrame($g_aAssets[$ASSET_PROF_BODY], $iFrame * $JAMES_FRAME_WIDTH, $iAnim * $JAMES_FRAME_HEIGHT, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT)
            If $hFrameBitmap = 0 Then
                ContinueLoop
            EndIf

            $g_aJamesGlowBitmap[$iAnim][$iFrame] = Render_CreateJamesGlowBitmap($hFrameBitmap)
            If $g_aJamesGlowBitmap[$iAnim][$iFrame] <> 0 Then
                $g_aJamesGlowFlipBitmap[$iAnim][$iFrame] = Render_CreateMirroredBitmap($g_aJamesGlowBitmap[$iAnim][$iFrame])
            EndIf
            _GDIPlus_BitmapDispose($hFrameBitmap)
        Next
    Next
EndFunc

Func Render_GetTeacherGlowBitmap($iAnim, $iFrame, $bFlipX = False)
    If $iAnim < 0 Or $iAnim >= UBound($g_aJamesGlowBitmap) Then
        Return 0
    EndIf
    If $iFrame < 0 Or $iFrame >= UBound($g_aJamesGlowBitmap, 2) Then
        Return 0
    EndIf

    If $bFlipX Then
        Return $g_aJamesGlowFlipBitmap[$iAnim][$iFrame]
    EndIf
    Return $g_aJamesGlowBitmap[$iAnim][$iFrame]
EndFunc

; --- Glow de couleur ponctuelle (US #745) -----------------------------------
; Halo temporaire d'une AUTRE couleur que le glow permanent
; ($SCENE_PROF_GLOW_ACTIVE / $JAMES_GLOW_COLOR_RGB), pour souligner un evenement
; (James vient d'empocher un objet de collection). Il prime sur le glow
; permanent tant qu'il est arme. Les bitmaps sont construits a la demande pour
; les seules frames affichees (le cache pre-cuit ne couvre qu'une couleur), et
; jetes des que la couleur -- ou le nombre d'anneaux -- change.
Global $g_iTeacherGlowOverrideRGB = 0
Global $g_iTeacherGlowOverrideRingCount = $JAMES_GLOW_RING_COUNT
Global $g_iTeacherGlowOverrideCacheRGB = 0
Global $g_iTeacherGlowOverrideCacheRingCount = $JAMES_GLOW_RING_COUNT
Global $g_mTeacherGlowOverrideCache[]

; $iGlowColorRGB = 0 : plus d'override, retour au glow permanent. Le nombre
; d'anneaux est celui du glow permanent sauf demande contraire : « Coup de pouce »
; (#840) est le seul a en vouloir un autre, un anneau unique.
Func Teacher_SetGlowOverrideColor($iGlowColorRGB, $iRingCount = $JAMES_GLOW_RING_COUNT)
    $g_iTeacherGlowOverrideRGB = $iGlowColorRGB
    $g_iTeacherGlowOverrideRingCount = $iRingCount
EndFunc

Func Teacher_GetGlowOverrideColor()
    Return $g_iTeacherGlowOverrideRGB
EndFunc

Func Render_GetTeacherGlowOverrideBitmap($iAnim, $iFrame, $bFlipX = False)
    If $g_iTeacherGlowOverrideRGB = 0 Or $g_aAssets[$ASSET_PROF_BODY] = 0 Then
        Return 0
    EndIf

    If $g_iTeacherGlowOverrideCacheRGB <> $g_iTeacherGlowOverrideRGB _
            Or $g_iTeacherGlowOverrideCacheRingCount <> $g_iTeacherGlowOverrideRingCount Then
        Render_DisposeTeacherGlowOverrideCache()
        $g_iTeacherGlowOverrideCacheRGB = $g_iTeacherGlowOverrideRGB
        $g_iTeacherGlowOverrideCacheRingCount = $g_iTeacherGlowOverrideRingCount
    EndIf

    Local $sKey = $iAnim & "|" & $iFrame & "|" & ($bFlipX ? 1 : 0)
    If MapExists($g_mTeacherGlowOverrideCache, $sKey) Then
        Return $g_mTeacherGlowOverrideCache[$sKey]
    EndIf

    Local $hFrame = Render_CreateBitmapFromImageFrame($g_aAssets[$ASSET_PROF_BODY], _
            $iFrame * $JAMES_FRAME_WIDTH, $iAnim * $JAMES_FRAME_HEIGHT, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT)
    If $hFrame = 0 Then
        Return 0
    EndIf

    Local $hGlow = Render_CreateJamesGlowBitmap($hFrame, $g_iTeacherGlowOverrideRGB, _
            $g_iTeacherGlowOverrideRingCount)
    _GDIPlus_BitmapDispose($hFrame)
    If $hGlow <> 0 And $bFlipX Then
        Local $hFlipped = Render_CreateMirroredBitmap($hGlow)
        _GDIPlus_BitmapDispose($hGlow)
        $hGlow = $hFlipped
    EndIf

    $g_mTeacherGlowOverrideCache[$sKey] = $hGlow
    Render_RegisterDisposer("Render_DisposeTeacherGlowOverrideCache")
    Return $hGlow
EndFunc

Func Render_DisposeTeacherGlowOverrideCache()
    ; Jete a chaque changement de couleur du halo, en pleine partie : sans retrait
    ; du cache des copies fondues, l'adresse liberee pouvait ressortir sur un
    ; contour d'eleve recuit, qui s'affichait alors avec ce halo (issue #1077).
    Local $aKeys = MapKeys($g_mTeacherGlowOverrideCache)
    For $i = 0 To UBound($aKeys) - 1
        If $g_mTeacherGlowOverrideCache[$aKeys[$i]] <> 0 Then
            Render_DisposeGlowBitmap($g_mTeacherGlowOverrideCache[$aKeys[$i]])
        EndIf
    Next
    Local $mEmpty[]
    $g_mTeacherGlowOverrideCache = $mEmpty
    $g_iTeacherGlowOverrideCacheRGB = 0
    $g_iTeacherGlowOverrideCacheRingCount = $JAMES_GLOW_RING_COUNT
EndFunc

; Calcule le coin haut-gauche du sprite de James (zone de dessin) a partir
; de coords screen aux pieds. Centralise le placement vertical et le
; centrage horizontal du frame sur ses pieds.
Func Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, ByRef $iDstX, ByRef $iDstY)
    $iDstX = $iScreenX - Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    $iDstY = $iScreenY - Render_ScaledSize($JAMES_FRAME_HEIGHT) + Render_ScaledSize(4)
EndFunc

; Point d'ancrage au-dessus de la tete de James (pour les popups, les
; +/-HP flottants, etc.).
Func Teacher_GetHeadAnchorScreenPoint(ByRef $iX, ByRef $iY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = 0
    Local $iDstY = 0
    Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, $iDstX, $iDstY)

    $iX = $iDstX + Render_ScaledOffset($JAMES_HEAD_ANCHOR_OFFSET_X)
    $iY = $iDstY + Render_ScaledOffset($JAMES_HEAD_ANCHOR_OFFSET_Y)
    Return True
EndFunc

; Le meme ancrage, en coordonnees MONDE : c'est ce qu'attendent les emetteurs de
; la couche de particules (Gfx_PlayAtWorld), qui travaillent a la resolution du
; monde. Transposition directe de Teacher_ComputeSpriteOrigin, dont le placement
; vertical est un -$JAMES_FRAME_HEIGHT + 4 exact avant mise a l'echelle.
Func Teacher_GetHeadAnchorWorldPoint(ByRef $iX, ByRef $iY)
    $iX = Int($g_tScene[$SCENE_PROF_X]) - Int($JAMES_FRAME_WIDTH / 2) + $JAMES_HEAD_ANCHOR_OFFSET_X
    $iY = Int($g_tScene[$SCENE_PROF_Y]) - $JAMES_FRAME_HEIGHT + 4 + $JAMES_HEAD_ANCHOR_OFFSET_Y
    Return True
EndFunc

; Point d'ancrage au centre du corps de James (pour les effets qui l'enveloppent,
; ex. le nuage de fumee de la transition pyjama, issue #539).
Func Teacher_GetBodyCenterScreenPoint(ByRef $iX, ByRef $iY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = 0
    Local $iDstY = 0
    Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, $iDstX, $iDstY)

    $iX = $iDstX + Int(Render_ScaledSize($JAMES_FRAME_WIDTH) / 2)
    $iY = $iDstY + Int(Render_ScaledSize($JAMES_FRAME_HEIGHT) / 2)
    Return True
EndFunc

Func Render_DrawTeacherHpChanges()
    If UBound($g_aTeacherHpChanges) = 0 Then
        Return
    EndIf

    For $i = 0 To UBound($g_aTeacherHpChanges) - 1
        Local $fLife = $g_aTeacherHpChanges[$i][3]
        Local $fLifeMax = $g_aTeacherHpChanges[$i][4]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fElapsed = $fLifeMax - $fLife
        Local $fDashMs = $g_aTeacherHpChanges[$i][11] / 1000
        Local $fDashRatio = 1.0
        If $fDashMs > 0 Then
            $fDashRatio = $fElapsed / $fDashMs
            If $fDashRatio < 0 Then
                $fDashRatio = 0
            ElseIf $fDashRatio > 1 Then
                $fDashRatio = 1
            EndIf
        EndIf

        ; Dash en entree de fondu (issue #1047) : la glisse decelere (ease-out,
        ; meme courbe que la montee du fondu) et l'opacite monte de 0 a 1 sur la
        ; duree du dash. Sans le drapeau, la glisse est lineaire et opaque.
        Local $bEaseIn = ($g_aTeacherHpChanges[$i][$TEACHER_FLOAT_EASE_IN] = True)
        Local $fDriftRatio = $fDashRatio
        If $bEaseIn Then
            $fDriftRatio = 1 - ((1 - $fDashRatio) * (1 - $fDashRatio))
        EndIf

        ; Tenue entre le dash et le fondu (issue #1047) : le texte reste en place a
        ; pleine opacite. 0 pour tous les textes historiques.
        Local $fHoldMs = $g_aTeacherHpChanges[$i][$TEACHER_FLOAT_HOLD_MS] / 1000
        Local $fFadeStart = $fDashMs + $fHoldMs

        Local $fFadeElapsed = $fElapsed - $fFadeStart
        If $fFadeElapsed < 0 Then
            $fFadeElapsed = 0
        EndIf
        Local $fFadeMs = $g_aTeacherHpChanges[$i][12] / 1000
        Local $fFadeRatio = 0
        If $fFadeMs > 0 Then
            $fFadeRatio = $fFadeElapsed / $fFadeMs
            If $fFadeRatio < 0 Then
                $fFadeRatio = 0
            ElseIf $fFadeRatio > 1 Then
                $fFadeRatio = 1
            EndIf
        EndIf

        Local $fX = $g_aTeacherHpChanges[$i][0] + (($g_aTeacherHpChanges[$i][6] - $g_aTeacherHpChanges[$i][0]) * $fDriftRatio)
        Local $fY = $g_aTeacherHpChanges[$i][1]
        If $fElapsed > $fFadeStart Then
            $fY = $g_aTeacherHpChanges[$i][1] + (($g_aTeacherHpChanges[$i][7] - $g_aTeacherHpChanges[$i][1]) * (1 - ((1 - $fFadeRatio) * (1 - $fFadeRatio))))
        EndIf

        Local $iAlpha = 255
        If $fElapsed > $fFadeStart Then
            $iAlpha = Int(255 * (1 - $fFadeRatio))
        ElseIf $bEaseIn And $fElapsed < $fDashMs Then
            $iAlpha = Int(255 * $fDashRatio)
        EndIf
        If $iAlpha < 0 Then
            $iAlpha = 0
        ElseIf $iAlpha > 255 Then
            $iAlpha = 255
        EndIf

        Local $sText = String($g_aTeacherHpChanges[$i][8])
        Local $iRgb = $g_aTeacherHpChanges[$i][9]
        If $sText = "" Then
            $sText = "-" & $g_aTeacherHpChanges[$i][2]
            $iRgb = 0xFF5C5C
            If $g_aTeacherHpChanges[$i][5] = $TEACHER_HP_CHANGE_TYPE_GAIN Then
                $sText = "+" & $g_aTeacherHpChanges[$i][2]
                $iRgb = 0xFF8080
            EndIf
        EndIf
        Local $iOutlineRgb = Render_DarkenRgb($iRgb, 0.55)
        If $g_aTeacherHpChanges[$i][10] >= 0 Then
            $iOutlineRgb = $g_aTeacherHpChanges[$i][10]
        EndIf

        Local $iOutlineOffset = 1
        Local $iDrawY = Int($fY)
        Local $iSmallFontSize = 2
        Local $aSmallTextMeasure = Render_MeasureSmallText($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iSmallFontSize)
        Local $iTextWidth = Render_NormalizeFontSize($iSmallFontSize)
        If IsArray($aSmallTextMeasure) Then
            $iTextWidth = $aSmallTextMeasure[0]
        EndIf
        Local $iDrawX = Int($fX - Int($iTextWidth / 2))
        Render_DrawSmallOutlinedTextOnGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iDrawX, $iDrawY, $iSmallFontSize, BitOR(0xFF000000, $iRgb), BitOR(0xFF000000, $iOutlineRgb), $iAlpha / 255, $iOutlineOffset)
    Next
EndFunc

; Textes "tap" flottants ($TCS_TAP_TEXT) : style epure (texte simple, sans
; contour ni fond), montee verticale + fondu sur la duree de vie.
Func Render_DrawTeacherTapTexts()
    If UBound($g_aTeacherTapTexts) = 0 Then
        Return
    EndIf

    Local $iDefaultRise = Render_ScaledOffset($TCS_TAP_TEXT_RISE_PX)
    For $i = 0 To UBound($g_aTeacherTapTexts) - 1
        ; Pas encore apparu (delai de frappe en cours).
        If $g_aTeacherTapTexts[$i][6] > 0 Then
            ContinueLoop
        EndIf
        Local $fLife = $g_aTeacherTapTexts[$i][4]
        Local $fLifeMax = $g_aTeacherTapTexts[$i][5]
        If $fLifeMax <= 0 Then
            ContinueLoop
        EndIf

        Local $fT = 1 - ($fLife / $fLifeMax)   ; 0 (apparition) -> 1 (fin de vie)
        If $fT < 0 Then
            $fT = 0
        ElseIf $fT > 1 Then
            $fT = 1
        EndIf

        ; Montee avec deceleration (ease-out cubique) : rapide au depart, puis
        ; ralentit jusqu'a l'arret en fin de course.
        Local $fInv = 1 - $fT
        Local $fRise = 1 - ($fInv * $fInv * $fInv)
        Local $iRise = $iDefaultRise
        If Int($g_aTeacherTapTexts[$i][9]) >= 0 Then
            $iRise = Render_ScaledOffset(Int($g_aTeacherTapTexts[$i][9]))
        EndIf
        Local $iY = $g_aTeacherTapTexts[$i][1] - Int($iRise * $fRise)

        ; Opaque pendant la montee, puis fondu sur la fin de vie.
        Local $fFade = 1.0
        If $fT > $TCS_TAP_TEXT_FADE_START Then
            $fFade = 1 - (($fT - $TCS_TAP_TEXT_FADE_START) / (1 - $TCS_TAP_TEXT_FADE_START))
        EndIf
        Local $iAlpha = Int(255 * $fFade)
        If $iAlpha < 0 Then
            $iAlpha = 0
        ElseIf $iAlpha > 255 Then
            $iAlpha = 255
        EndIf

        Local $sText = String($g_aTeacherTapTexts[$i][2])
        Local $iFontSize = Int($g_aTeacherTapTexts[$i][8])
        If $iFontSize < 1 Then
            $iFontSize = $TCS_TAP_TEXT_FONT_SIZE
        EndIf
        Local $iOutlineRgb = Int($g_aTeacherTapTexts[$i][7])

        ; Centrage horizontal sur le point d'origine.
        Local $aMeasure = Render_MeasureSmallText($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iFontSize)
        Local $iTextWidth = Render_NormalizeFontSize($iFontSize)
        If IsArray($aMeasure) Then
            $iTextWidth = $aMeasure[0]
        EndIf
        Local $iDrawX = Int($g_aTeacherTapTexts[$i][0] - Int($iTextWidth / 2))

        Local $iRgb = BitAND(Int($g_aTeacherTapTexts[$i][3]), 0x00FFFFFF)
        If $iOutlineRgb >= 0 Then
            ; Prenom recompense : texte + contour colores selon le genre, le
            ; fondu (montee/disparition) etant porte par l'alpha image.
            Render_DrawSmallOutlinedTextOnGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iDrawX, $iY, $iFontSize, _
                    BitOR(0xFF000000, $iRgb), BitOR(0xFF000000, BitAND($iOutlineRgb, 0x00FFFFFF)), $iAlpha / 255)
        Else
            Local $iColor = BitOR(BitShift($iAlpha, -24), $iRgb)
            Render_DrawSmallTextOnGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sText, $iDrawX, $iY, $iFontSize, $iColor)
        EndIf
    Next
EndFunc

Func Render_GetTeacherDepthY()
    Return $g_tScene[$SCENE_PROF_Y] + 4
EndFunc

; Offsets de l'ombre generique de James par rapport a son point de pieds
; (SCENE_PROF_X/Y projete a l'ecran : centre horizontal, sol vertical).
Global Const $JAMES_OMBRE_OFFSET_X = 0
Global Const $JAMES_OMBRE_OFFSET_Y = 3

Func Render_DrawTeacher()
    ; Pendant l'arrivee en scooter (issue #701), James est "sur le scooter" :
    ; son sprite pieton est masque jusqu'a ce qu'il reapparaisse a la porte.
    If JamesScooter_IsTeacherHidden() Then Return
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $fAlpha = 1.0
    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS Then
        If $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_FADE_OUT And $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 Then
            $fAlpha = 1 - (TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) / $TEACHER_GO_TO_CLASS_FADE_OUT_MS)
            If $fAlpha < 0 Then
                $fAlpha = 0
            ElseIf $fAlpha > 1 Then
                $fAlpha = 1
            EndIf
        ElseIf $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_POST_EXIT_WAIT Then
            $fAlpha = 0
        EndIf
    EndIf
    ; Combine avec le fade de cutscene (multiplie les alphas).
    $fAlpha = $fAlpha * TeacherCutscene_GetCharAlpha()
    ; Ombre au sol (issue #690) : dessinee en premier pour rester sous James et
    ; sous le sprite "derriere". Suit le fondu du personnage, statique au sol
    ; (n'accompagne pas les sauts/tremblements du sprite). Pas d'ombre pendant la
    ; correction des copies (issue #814) : James est assis a une table, l'ombre au
    ; sol sous ses pieds n'a pas de sens. Le test sur l'anim courante couvre les
    ; 3 phases de la cinematique (intro / boucle / outro) et l'ombre revient des
    ; qu'il repart vers la sortie.
    If $g_tScene[$SCENE_PROF_ANIM] <> $JAMES_ANIM_CORRECT Then
        Render_DrawCharacterShadow($g_tEngine[$ENGINE_LOGICAL_GFX], _
                $iScreenX + Render_ScaledOffset($JAMES_OMBRE_OFFSET_X), _
                $iScreenY + Render_ScaledOffset($JAMES_OMBRE_OFFSET_Y), $fAlpha)
    EndIf
    ; Sprite rendu DERRIERE James (cape super-pij, etc.) pose par une cinematique.
    Render_DrawTeacherBehindSprite($iScreenX, $iScreenY, $fAlpha)
    Render_DrawTeacherSprite($iScreenX, $iScreenY, $g_tScene[$SCENE_PROF_ANIM], $g_tScene[$SCENE_PROF_FRAME], $g_tScene[$SCENE_PROF_FLIP_X], $fAlpha)
EndFunc

; Dessine l'asset "derriere James" arme par TCS_BEHIND_SPRITE, centre comme le
; sprite override (horizontalement dans le cadre James, aligne au sol) + offset.
Func Render_DrawTeacherBehindSprite($iScreenX, $iScreenY, $fAlpha = 1.0)
    Local $iAsset = TeacherCutscene_GetBehindSpriteAsset()
    If $iAsset <= 0 Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iDstX = 0
    Local $iDstY = 0
    Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, $iDstX, $iDstY)

    Local $iW = Render_GetAssetWidth($iAsset)
    Local $iH = Render_GetAssetHeight($iAsset)
    If $iW <= 0 Or $iH <= 0 Then
        Return
    EndIf
    Local $iOffX = 0
    Local $iOffY = 0
    TeacherCutscene_GetBehindSpriteOffset($iOffX, $iOffY)
    Local $iDstW = Render_ScaledSize($iW)
    Local $iDstH = Render_ScaledSize($iH)
    Local $iX = $iDstX + Render_ScaledOffset(Int(($JAMES_FRAME_WIDTH - $iW) / 2)) + Render_ScaledOffset($iOffX)
    Local $iY = $iDstY + Render_ScaledOffset($JAMES_FRAME_HEIGHT - $iH) + Render_ScaledOffset($iOffY)

    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $iX, $iY, $iDstW, $iDstH)
    Else
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttribs = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttribs <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], 0, 0, $iW, $iH, $iX, $iY, $iDstW, $iDstH, $hAttribs)
        Else
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $iX, $iY, $iDstW, $iDstH)
        EndIf
    EndIf
EndFunc

; L'assistant etranger a son propre acteur (ForeignAssistant.au3, issue #686) :
; il se tient sur le node FOREIN_ASSISTANT et n'est plus dessine avec James.

Func Render_DrawTeacherSprite($iScreenX, $iScreenY, $iAnim, $iFrame, $bFlipX = False, $fAlpha = 1.0)
    Local $iDstX = 0
    Local $iDstY = 0
    Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, $iDstX, $iDstY)
    Local $iShakeX = 0
    Local $iShakeY = 0
    If TeacherCutscene_GetCharShakeOffset($iShakeX, $iShakeY) Then
        $iDstX += Render_ScaledOffset($iShakeX)
        $iDstY += Render_ScaledOffset($iShakeY)
    EndIf
    Local $iHopY = TeacherCutscene_GetHopOffsetY()
    If $iHopY <> 0 Then
        $iDstY += Render_ScaledOffset($iHopY)
    EndIf
    ; Attaque « Hurler le cours » (US #800) : decollage pendant la charge puis
    ; recul du tir. Purement visuel -- la position monde de James, et donc son
    ; tri en profondeur, ne bougent pas.
    Local $iShoutDx = 0
    Local $iShoutDy = 0
    If ShoutAttack_GetRenderOffset($iShoutDx, $iShoutDy) Then
        $iDstX += Render_ScaledOffset($iShoutDx)
        $iDstY += Render_ScaledOffset($iShoutDy)
    EndIf
    ; Attaque « Rappel a l'ordre » (US #802) : meme recul de tir, meme nature --
    ; un decalage de rendu, pas un deplacement monde.
    Local $iRecallDx = 0
    Local $iRecallDy = 0
    If OrderRecall_GetRenderOffset($iRecallDx, $iRecallDy) Then
        $iDstX += Render_ScaledOffset($iRecallDx)
        $iDstY += Render_ScaledOffset($iRecallDy)
    EndIf
    ; Attaque « Sacrifice » (US #908) : decollage pendant la seconde charge, meme
    ; nature que le decollage ci-dessus -- un decalage de rendu, la position monde
    ; de James ne bouge pas.
    Local $iSacrificeDx = 0
    Local $iSacrificeDy = 0
    If Sacrifice_GetRenderOffset($iSacrificeDx, $iSacrificeDy) Then
        $iDstX += Render_ScaledOffset($iSacrificeDx)
        $iDstY += Render_ScaledOffset($iSacrificeDy)
    EndIf
    ; Sursaut sous les degats d'un eleve (issue #898) : meme nature que les deux
    ; reculs ci-dessus, un decalage de rendu et rien d'autre.
    Local $iHitDx = 0
    Local $iHitDy = 0
    If Teacher_GetHitNudgeOffset($iHitDx, $iHitDy) Then
        $iDstX += Render_ScaledOffset($iHitDx)
        $iDstY += Render_ScaledOffset($iHitDy)
    EndIf
    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And $iAnim = $JAMES_ANIM_COMPUTER Then
        $iDstX += Render_ScaledOffset($SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_X)
        $iDstY += Render_ScaledOffset($SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_Y)
    EndIf
    Local $iDstWidth = Render_ScaledSize($JAMES_FRAME_WIDTH)
    Local $iDstHeight = Render_ScaledSize($JAMES_FRAME_HEIGHT)

    ; Sprite override : asset statique a la place du spritesheet, centre sur
    ; l'origine du sprite puis ajuste par l'offset eventuel de cutscene.
    Local $iOverrideAsset = TeacherCutscene_GetSpriteOverrideAsset()
    Local $bCutsceneOverride = ($iOverrideAsset > 0)
    ; Arret maladie (game over) a home, tant qu'on n'a pas clique "Se lever !" :
    ; James est remplace par l'image "malade" statique (aucune cinematique active).
    If Not $bCutsceneOverride And Mission_IsCurrentSceneSickLeave() And Not Teacher_HasSpecialAnimation() Then
        $iOverrideAsset = $ASSET_JAMES_MALADE
    EndIf
    If $iOverrideAsset > 0 And $g_aAssets[$iOverrideAsset] <> 0 Then
        Local $iOverrideW = Render_GetAssetWidth($iOverrideAsset)
        Local $iOverrideH = Render_GetAssetHeight($iOverrideAsset)
        Local $iOverrideDstW = Render_ScaledSize($iOverrideW)
        Local $iOverrideDstH = Render_ScaledSize($iOverrideH)
        Local $iOverrideDstX = $iDstX + Render_ScaledOffset(Int(($JAMES_FRAME_WIDTH - $iOverrideW) / 2))
        Local $iOverrideDstY = $iDstY + Render_ScaledOffset($JAMES_FRAME_HEIGHT - $iOverrideH)
        Local $iOverrideOffsetX = 0
        Local $iOverrideOffsetY = 0
        If $bCutsceneOverride Then
            TeacherCutscene_GetSpriteOverrideOffset($iOverrideOffsetX, $iOverrideOffsetY)
        EndIf
        $iOverrideDstX += Render_ScaledOffset($iOverrideOffsetX)
        $iOverrideDstY += Render_ScaledOffset($iOverrideOffsetY)
        If $fAlpha >= 0.995 Then
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iOverrideAsset], $iOverrideDstX, $iOverrideDstY, $iOverrideDstW, $iOverrideDstH)
        Else
            ; Handle partage (issue #737), ne pas disposer.
            Local $hAttribs = Render_ApplyFadeImageAttributes($fAlpha)
            If $hAttribs <> 0 Then
                _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iOverrideAsset], 0, 0, $iOverrideW, $iOverrideH, $iOverrideDstX, $iOverrideDstY, $iOverrideDstW, $iOverrideDstH, $hAttribs)
            Else
                _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iOverrideAsset], $iOverrideDstX, $iOverrideDstY, $iOverrideDstW, $iOverrideDstH)
            EndIf
        EndIf
        Return
    EndIf

    If $g_aAssets[$ASSET_PROF_BODY] = 0 Then
        Return
    EndIf

    Local $iFrameCount = Teacher_GetAnimationFrameCount($iAnim)
    If $iFrameCount < 1 Then
        $iFrameCount = 1
    EndIf
    If $iFrame < 0 Or $iFrame >= $iFrameCount Then
        $iFrame = 0
    EndIf

    Local $iSrcX = $iFrame * $JAMES_FRAME_WIDTH
    Local $iSrcY = $iAnim * $JAMES_FRAME_HEIGHT
    Local $hTeacherImage = $g_aAssets[$ASSET_PROF_BODY]

    If $bFlipX And $g_hJamesFlip <> 0 Then
        $hTeacherImage = $g_hJamesFlip
    EndIf

    ; Halo evenementiel (US #745) prioritaire sur le glow permanent.
    Local $hGlowBitmap = 0
    If $g_iTeacherGlowOverrideRGB <> 0 Then
        $hGlowBitmap = Render_GetTeacherGlowOverrideBitmap($iAnim, $iFrame, $bFlipX)
    ElseIf $g_tScene[$SCENE_PROF_GLOW_ACTIVE] Then
        $hGlowBitmap = Render_GetTeacherGlowBitmap($iAnim, $iFrame, $bFlipX)
    EndIf
    If $hGlowBitmap <> 0 Then
        Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
        Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
        Local $iGlowDstX = $iDstX - Render_ScaledOffset($JAMES_GLOW_PADDING)
        Local $iGlowDstY = $iDstY - Render_ScaledOffset($JAMES_GLOW_PADDING)
        Local $iGlowDstWidth = Render_ScaledSize($iGlowWidth)
        Local $iGlowDstHeight = Render_ScaledSize($iGlowHeight)
        ; Copie PARGB (issue #1039).
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], Render_GetGlowBlitBitmap($hGlowBitmap), $iGlowDstX, $iGlowDstY, $iGlowDstWidth, $iGlowDstHeight)
    EndIf

    ; Contour rose des degats d'un eleve (US #1023). COUCHE PROPRE, et non une
    ; troisieme branche du bloc ci-dessus : le halo evenementiel et le glow
    ; permanent se disputent deja la place, et un coup encaisse pendant un
    ; ramassage d'objet (#745) doit se voir sans effacer le halo jaune. Seul
    ; contour de James a porter un alpha, d'ou le passage par les attributs de
    ; fondu la ou les deux autres se dessinent a plein.
    Local $fHitGlowAlpha = TeacherHitFx_GetAlpha() * $fAlpha
    If $fHitGlowAlpha > 0 Then
        Local $hHitGlow = TeacherHitFx_GetGlowBitmap($iAnim, $iFrame, $bFlipX)
        If $hHitGlow <> 0 Then
            Local $iHitGlowWidth = _GDIPlus_ImageGetWidth($hHitGlow)
            Local $iHitGlowHeight = _GDIPlus_ImageGetHeight($hHitGlow)
            Local $iHitGlowDstX = $iDstX - Render_ScaledOffset($JAMES_GLOW_PADDING)
            Local $iHitGlowDstY = $iDstY - Render_ScaledOffset($JAMES_GLOW_PADDING)
            ; Handle partage (issue #737), ne pas disposer.
            Local $hHitGlowAttribs = Render_ApplyFadeImageAttributes($fHitGlowAlpha)
            If $hHitGlowAttribs <> 0 Then
                _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hHitGlow, _
                        0, 0, $iHitGlowWidth, $iHitGlowHeight, _
                        $iHitGlowDstX, $iHitGlowDstY, _
                        Render_ScaledSize($iHitGlowWidth), Render_ScaledSize($iHitGlowHeight), $hHitGlowAttribs)
            Else
                _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hHitGlow, _
                        $iHitGlowDstX, $iHitGlowDstY, _
                        Render_ScaledSize($iHitGlowWidth), Render_ScaledSize($iHitGlowHeight))
            EndIf
        EndIf
    EndIf

    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hTeacherImage, $iSrcX, $iSrcY, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT, $iDstX, $iDstY, $iDstWidth, $iDstHeight)
    Else
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hTeacherImage, $iSrcX, $iSrcY, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT, $iDstX, $iDstY, $iDstWidth, $iDstHeight, $hAttributes)
        Else
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hTeacherImage, $iSrcX, $iSrcY, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT, $iDstX, $iDstY, $iDstWidth, $iDstHeight)
        EndIf
    EndIf
    Render_DrawTeacherJacketWind($iDstX, $iDstY, $iAnim, $bFlipX, $fAlpha)
    Render_DrawTeacherMouth($iDstX, $iDstY, $iAnim, $iFrame, $bFlipX, $fAlpha)
    Render_DrawTeacherHat($iDstX, $iDstY, $iAnim, $iFrame, $bFlipX, $fAlpha)
    Render_DrawTeacherSpecialAnimationToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iDstX, $iDstY, $iDstWidth, $iDstHeight, $bFlipX)
EndFunc

; Dessine le chapeau debloque/porte au-dessus de la tete de James (issue #444).
; Appele uniquement dans le chemin spritesheet (pas sur les sprites override :
; malade, cinematiques). Variante de dos ("-2") et miroir selon l'animation /
; le flip horizontal ; rien si tete nue ($g_sSelectedHat = "").
; Position = ancrage tete (par animation/frame) + offset propre au chapeau.
Func Render_DrawTeacherHat($iDstX, $iDstY, $iAnim, $iFrame, $bFlipX, $fAlpha = 1.0)
    Local $iIdx = Hats_GetSelectedIndex()
    If $iIdx < 0 Then Return

    ; Offset 1 : ancrage de la tete pour cette animation / frame.
    Local $bShow = True, $iHeadCx = 13, $iHeadBotY = 8, $bBack = False
    Hats_GetAnimPlacement($iAnim, $iFrame, $bShow, $iHeadCx, $iHeadBotY, $bBack)
    If Not $bShow Then Return

    ; Offset 2 : decalage additionnel propre au chapeau porte (distinct de dos).
    Local $iHatDx = 0, $iHatDy = 0
    Hats_GetHatOffset($iIdx, $bBack, $iHatDx, $iHatDy)

    Local $iVariant
    If $bBack Then
        $iVariant = $bFlipX ? $HAT_BMP_BACK_FLIP : $HAT_BMP_BACK
    Else
        $iVariant = $bFlipX ? $HAT_BMP_FRONT_FLIP : $HAT_BMP_FRONT
    EndIf

    Local $hHat = $g_aHatBitmaps[$iIdx][$iVariant]
    If $hHat = 0 Then Return

    Local $iHatW = _GDIPlus_ImageGetWidth($hHat)
    Local $iHatH = _GDIPlus_ImageGetHeight($hHat)
    If $iHatW <= 0 Or $iHatH <= 0 Then Return

    ; Combine les deux offsets puis applique le miroir horizontal sur l'axe X.
    Local $iCx = $iHeadCx + $iHatDx
    If $bFlipX Then $iCx = $JAMES_FRAME_WIDTH - $iCx
    Local $iX = $iDstX + Render_ScaledOffset($iCx - Int($iHatW / 2))
    Local $iY = $iDstY + Render_ScaledOffset(($iHeadBotY + $iHatDy) - $iHatH)
    Local $iDstW = Render_ScaledSize($iHatW)
    Local $iDstH = Render_ScaledSize($iHatH)

    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hHat, $iX, $iY, $iDstW, $iDstH)
    Else
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttribs = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttribs <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hHat, 0, 0, $iHatW, $iHatH, $iX, $iY, $iDstW, $iDstH, $hAttribs)
        Else
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $hHat, $iX, $iY, $iDstW, $iDstH)
        EndIf
    EndIf
EndFunc

; --- Veste au vent de James (US #802, generalisee #848) ------------------------
; Bande de $JAMES_VESTE_VENT_FRAME_COUNT frames posee par-dessus la veste des que
; James affiche $JAMES_ANIM_CHARGE -- REGLE GENERALE : la mise en scene qui a arme
; la charge n'a rien a declarer, et aucune ne peut plus allumer la bande seule.
; $JAMES_ANIM_CHARGE_BACK en est exclue : l'ancre ci-dessous est calee de face.
; L'UNIQUE exception (US #891) est $g_bJamesVesteVentForced, qu'une mise en scene
; arme quand elle tient sa pose sur une AUTRE animation -- cf. sa declaration.
; Le sprite n'est pas symetrique : la bande a son propre pre-miroir, et l'ancre
; est retournee sur l'axe X de la frame comme celle du chapeau et de la bouche.
Func Render_DrawTeacherJacketWind($iDstX, $iDstY, $iAnim, $bFlipX, $fAlpha = 1.0)
    ; L'horloge repart a l'ENTREE dans le souffle : deux poses qui s'enchainent
    ; repartent chacune sur la premiere frame de la bande. C'est bien l'etat
    ; d'ALLUMAGE qui est suivi, et non l'animation seule : sur le chemin force,
    ; l'animation ne change pas et la bande ne demarrerait jamais.
    Local $bWind = (($iAnim = $JAMES_ANIM_CHARGE) Or $g_bJamesVesteVentForced)
    If $bWind <> $g_bJamesVesteVentOn Then
        $g_bJamesVesteVentOn = $bWind
        $g_hJamesVesteVentTimer = ($bWind ? TimerInit() : 0)
    EndIf
    If $g_hJamesVesteVentTimer = 0 Then Return

    Local $iWindFrame = Mod(Int(TimerDiff($g_hJamesVesteVentTimer) / $JAMES_VESTE_VENT_FRAME_MS), _
            $JAMES_VESTE_VENT_FRAME_COUNT)

    Local $iAsset = ($bFlipX ? $ASSET_JAMES_VESTE_VENT_FLIP : $ASSET_JAMES_VESTE_VENT)
    If $g_aAssets[$iAsset] = 0 Then Return

    Local $iCx = $JAMES_VESTE_VENT_OFFSET_X
    If $bFlipX Then $iCx = $JAMES_FRAME_WIDTH - $iCx - $JAMES_VESTE_VENT_FRAME_WIDTH
    Local $iX = $iDstX + Render_ScaledOffset($iCx)
    Local $iY = $iDstY + Render_ScaledOffset($JAMES_VESTE_VENT_OFFSET_Y)
    Local $iDstW = Render_ScaledSize($JAMES_VESTE_VENT_FRAME_WIDTH)
    Local $iDstH = Render_ScaledSize($JAMES_VESTE_VENT_FRAME_HEIGHT)
    Local $iSrcX = $iWindFrame * $JAMES_VESTE_VENT_FRAME_WIDTH

    Local $hAttribs = 0
    If $fAlpha < 0.995 Then
        ; Handle partage (issue #737), ne pas disposer.
        $hAttribs = Render_ApplyFadeImageAttributes($fAlpha)
    EndIf
    If $hAttribs <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], _
                $iSrcX, 0, $JAMES_VESTE_VENT_FRAME_WIDTH, $JAMES_VESTE_VENT_FRAME_HEIGHT, _
                $iX, $iY, $iDstW, $iDstH, $hAttribs)
    Else
        _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], _
                $iSrcX, 0, $JAMES_VESTE_VENT_FRAME_WIDTH, $JAMES_VESTE_VENT_FRAME_HEIGHT, _
                $iX, $iY, $iDstW, $iDstH)
    EndIf
EndFunc

; --- Bouche animee de James (issue #549) --------------------------------------
; Ancre de la bouche (px frame, avant miroir) pour une animation / frame donnee.
; REGLE (issue #766) : liste blanche. La bouche ne s'anime que sur les animations
; ou le visage de James est de face et a l'ancre standard ; partout ailleurs elle
; reste masquee, meme quand il parle. $iCx = centre horizontal de la bouche ;
; $iTopY = ligne de la levre superieure (fixe), les frames plus ouvertes
; s'etirant vers le bas (machoire qui s'abaisse). Valeurs de calibrage faciles a
; retoucher, comme Hats_GetAnimPlacement.
Func Teacher_GetMouthPlacement($iAnim, $iFrame, ByRef $bShow, ByRef $iCx, ByRef $iTopY)
    $bShow = False
    $iCx = 14
    $iTopY = 20

    Switch $iAnim
        Case $JAMES_ANIM_PHONE, $JAMES_ANIM_STAND_FACE, $JAMES_ANIM_PIJAMA_WALK_FACE, _
                $JAMES_ANIM_WALK_FACE, $JAMES_ANIM_SUPERJAMES
            $bShow = True
    EndSwitch
EndFunc

; Index de frame de bouche courant : cycle 0 -> 1 -> 2 -> 3 pilote par le temps
; ($JAMES_MOUTH_FRAME_MS par frame), independant du frame du corps de James.
Func Teacher_GetMouthFrameIndex()
    Static $hTimer = 0
    If $hTimer = 0 Then $hTimer = TimerInit()
    Return Mod(Int(TimerDiff($hTimer) / $JAMES_MOUTH_FRAME_MS), $JAMES_MOUTH_FRAME_COUNT)
EndFunc

; Dessine la bouche animee par-dessus le visage de James, uniquement pendant une
; replique (bulle SAY active). Ancre miroir sur l'axe X quand James regarde a
; gauche ($bFlipX), comme le chapeau ; sprites symetriques => meme bitmap dans
; les deux sens.
Func Render_DrawTeacherMouth($iDstX, $iDstY, $iAnim, $iFrame, $bFlipX, $fAlpha = 1.0)
    If Not TeacherCutscene_IsSayingAloud() Then Return

    Local $bShow = False, $iCx, $iTopY
    Teacher_GetMouthPlacement($iAnim, $iFrame, $bShow, $iCx, $iTopY)
    If Not $bShow Then Return

    Local $iAsset = $ASSET_JAMES_MOUTH_1 + Teacher_GetMouthFrameIndex()
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then Return

    Local $iW = Render_GetAssetWidth($iAsset)
    Local $iH = Render_GetAssetHeight($iAsset)
    If $iW <= 0 Or $iH <= 0 Then Return

    ; Centrage horizontal sur $iCx puis miroir eventuel de l'ancre (axe X frame).
    If $bFlipX Then $iCx = $JAMES_FRAME_WIDTH - $iCx
    Local $iX = $iDstX + Render_ScaledOffset($iCx - Int($iW / 2))
    Local $iY = $iDstY + Render_ScaledOffset($iTopY)
    Local $iDstW = Render_ScaledSize($iW)
    Local $iDstH = Render_ScaledSize($iH)

    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $iX, $iY, $iDstW, $iDstH)
    Else
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttribs = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttribs <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], 0, 0, $iW, $iH, $iX, $iY, $iDstW, $iDstH, $hAttribs)
        Else
            _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$iAsset], $iX, $iY, $iDstW, $iDstH)
        EndIf
    EndIf
EndFunc

Func Render_DrawTeacherSpecialAnimationToGraphics($hGraphics, $iDstX, $iDstY, $iDstWidth, $iDstHeight, $bFlipX)
    Switch $g_iTeacherSpecialAnim
        Case $TEACHER_SPECIAL_ANIM_PILL
            If $g_tScene[$SCENE_PROF_ANIM] <> $JAMES_ANIM_TWINOID Or $g_tScene[$SCENE_PROF_FRAME] <> 2 Then
                Return
            EndIf
            If $g_aAssets[$ASSET_ANIM_PILL] = 0 Then
                Return
            EndIf

            Local $fProgress = Teacher_GetPillAnimationProgress()
            If $fProgress < 0 Or $fProgress > 1 Then
                Return
            EndIf

            Local $iFrameWidth = 5
            Local $iFrameHeight = 5
            Local $iFrameIndex = Mod(Int($fProgress * 12), 4)
            Local $fStartX = $JAMES_PILL_START_OFFSET_X
            Local $fStartY = $JAMES_PILL_START_OFFSET_Y
            Local $fEndX = $JAMES_PILL_END_OFFSET_X
            Local $fEndY = $JAMES_PILL_END_OFFSET_Y
            If $bFlipX Then
                $fStartX = $JAMES_FRAME_WIDTH - $JAMES_PILL_START_OFFSET_X - $iFrameWidth
                $fEndX = $JAMES_FRAME_WIDTH - $JAMES_PILL_END_OFFSET_X - $iFrameWidth
            EndIf

            Local $fLocalX = $fStartX + (($fEndX - $fStartX) * $fProgress)
            Local $fLocalY = $fStartY + (($fEndY - $fStartY) * $fProgress) - ((4 * $JAMES_PILL_ARC_HEIGHT) * $fProgress * (1 - $fProgress))
            Local $iDrawX = $iDstX + Render_ScaledOffset($fLocalX)
            Local $iDrawY = $iDstY + Render_ScaledOffset($fLocalY)
            Local $iDrawWidth = Render_ScaledSize($iFrameWidth)
            Local $iDrawHeight = Render_ScaledSize($iFrameHeight)

            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ANIM_PILL], $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, $iDrawX, $iDrawY, $iDrawWidth, $iDrawHeight)

        Case $TEACHER_SPECIAL_ANIM_SPONGE
            If $g_tScene[$SCENE_PROF_ANIM] <> $JAMES_ANIM_FINGER Or $g_tScene[$SCENE_PROF_FRAME] <> 3 Then
                Return
            EndIf
            If $g_aAssets[$ASSET_ANIM_SPONGE] = 0 Then
                Return
            EndIf

            Local $iPhaseElapsedMs = Teacher_GetSpongeAnimationProgress()
            If $iPhaseElapsedMs < 0 Then
                Return
            EndIf

            Local $iTargetX = 0
            Local $iTargetY = 0
            If Not Student_GetHeadScreenPoint($g_iTeacherSpecialTargetStudent, $iTargetX, $iTargetY) Then
                Return
            EndIf
            $iTargetX += Render_ScaledOffset($JAMES_SPONGE_IMPACT_OFFSET_X)
            $iTargetY += Render_ScaledOffset($JAMES_SPONGE_IMPACT_OFFSET_Y)

            Local $iSheetWidth = Render_GetAssetWidth($ASSET_ANIM_SPONGE)
            Local $iSheetHeight = Render_GetAssetHeight($ASSET_ANIM_SPONGE)
            Local $iFrameWidth = 9
            Local $iFrameHeight = 9
            If $iFrameWidth <= 0 Or $iFrameHeight <= 0 Then
                Return
            EndIf
            If $iSheetWidth < ($iFrameWidth * 7) Or $iSheetHeight < $iFrameHeight Then
                Return
            EndIf

            Local $iTotalTravelMs = $JAMES_SPONGE_TO_TARGET_MS + $JAMES_SPONGE_RETURN_MS
            If $iPhaseElapsedMs > $iTotalTravelMs Then
                $iPhaseElapsedMs = $iTotalTravelMs
            EndIf
            Local $fAnimProgress = $iPhaseElapsedMs / $iTotalTravelMs
            Local $iFrameIndex = Mod(Int($fAnimProgress * 21), 7)
            Local $fStartX = $iDstX + Render_ScaledOffset(15)
            Local $fStartY = $iDstY + Render_ScaledOffset(18)
            If $bFlipX Then
                $fStartX = $iDstX + Render_ScaledOffset(6)
            EndIf

            Local $fDrawX = 0
            Local $fDrawY = 0
            If $iPhaseElapsedMs < $JAMES_SPONGE_TO_TARGET_MS Then
                Local $fPhase = $iPhaseElapsedMs / $JAMES_SPONGE_TO_TARGET_MS
                $fDrawX = $fStartX + (($iTargetX - $fStartX) * $fPhase)
                $fDrawY = $fStartY + (($iTargetY - $fStartY) * $fPhase)
            Else
                Local $fPhase = ($iPhaseElapsedMs - $JAMES_SPONGE_TO_TARGET_MS) / $JAMES_SPONGE_RETURN_MS
                If $fPhase > 1 Then
                    $fPhase = 1
                EndIf
                Local $fEndX = $iTargetX + Render_ScaledOffset($JAMES_SPONGE_END_OFFSET_X)
                Local $fEndY = $iTargetY + Render_ScaledOffset($JAMES_SPONGE_END_OFFSET_Y)
                $fDrawX = $iTargetX + (($fEndX - $iTargetX) * $fPhase)
                $fDrawY = $iTargetY + (($fEndY - $iTargetY) * $fPhase) - ((4 * Render_ScaledOffset($JAMES_SPONGE_RETURN_ARC_HEIGHT)) * $fPhase * (1 - $fPhase))
            EndIf

            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_ANIM_SPONGE], $iFrameIndex * $iFrameWidth, 0, $iFrameWidth, $iFrameHeight, Int($fDrawX), Int($fDrawY), Render_ScaledSize($iFrameWidth), Render_ScaledSize($iFrameHeight))
    EndSwitch
EndFunc

Func Teacher_GetPillAnimationProgress()
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_PILL Then
        Return -1
    EndIf

    Local $iElapsedMs = Int(TimerDiff($g_hTeacherSpecialAnimTimer))
    Local $iStartMs = $JAMES_PILL_ANIM_FRAME_MS * 2
    If $iElapsedMs < $iStartMs Then
        Return -1
    EndIf

    Local $fProgress = ($iElapsedMs - $iStartMs) / $JAMES_PILL_FRAME_HOLD_MS
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf
    Return $fProgress
EndFunc

Func Teacher_GetPillBurstScreenPoint(ByRef $iX, ByRef $iY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = 0
    Local $iDstY = 0
    Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, $iDstX, $iDstY)
    Local $iFrameWidth = 5
    Local $iFrameHeight = 5
    Local $fEndX = $JAMES_PILL_END_OFFSET_X

    If $g_tScene[$SCENE_PROF_FLIP_X] Then
        $fEndX = $JAMES_FRAME_WIDTH - $JAMES_PILL_END_OFFSET_X - $iFrameWidth
    EndIf

    $iX = $iDstX + Render_ScaledOffset($fEndX + ($iFrameWidth / 2))
    $iY = $iDstY + Render_ScaledOffset($JAMES_PILL_END_OFFSET_Y + ($iFrameHeight / 2))
    Return True
EndFunc
