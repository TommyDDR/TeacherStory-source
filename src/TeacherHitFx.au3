; =====================================================================================
;  Reaction de James aux degats d'un eleve (US #1023)
;
;  Quand un eleve fait perdre du self-control a James, deux choses partent SUR LUI,
;  en plus du sursaut (#898) et du SFX de coup deja en place :
;
;    - une gerbe de Fx_Surprise rose framboise sur l'ancre haute de son sprite ;
;    - un contour d'UN anneau de la meme teinte, en fondu entrant puis sortant sur
;      $TEACHER_HIT_FX_DURATION_MS.
;
;  C'est une regle PAR DEFAUT. Une attaque qui met l'impact en scene elle-meme la
;  debraye en le declarant au registre des mises en scene ($SATKREG_OWN_HIT_FX,
;  StudentAttackAnim.au3), exactement comme l'exemption du cri d'attaque : le
;  debrayage se lit au registre, jamais pas a pas dans une partition.
;
;  AUCUN UPDATE PAR FRAME : comme le sursaut, l'etat se deduit entierement du temps
;  ecoule depuis l'armement. Timer a 0 = pas de reaction en cours.
;
;  Les bitmaps du contour sont cuits A LA DEMANDE, a la premiere frame qui les
;  demande, puis memoises : la convolution du glow n'a pas sa place dans la boucle
;  de rendu, et le cache pre-cuit de James ($g_aJamesGlowBitmap) ne couvre qu'une
;  seule couleur.
; =====================================================================================

; 750 ms au total, moitie montee moitie descente.
Global Const $TEACHER_HIT_FX_DURATION_MS = 750

Global $g_hTeacherHitFxTimer = 0
Global $g_mTeacherHitGlowCache[]

; Arme la reaction. Un second coup pendant le fondu RELANCE le compte a rebours au
; lieu d'en empiler un second -- meme regle que Teacher_TriggerHitNudge.
Func TeacherHitFx_Trigger()
    If StudentAttackAnim_SuppressesTeacherHitFx() Then Return

    $g_hTeacherHitFxTimer = TimerInit()

    Local $iWorldX = 0
    Local $iWorldY = 0
    Teacher_GetHeadAnchorWorldPoint($iWorldX, $iWorldY)
    Gfx_PlayAtWorld($TCS_GFX_SURPRISE, $iWorldX, $iWorldY, 0, $FX_COL_TEACHER_HIT)
EndFunc

; La courbe du fondu, fonction PURE du temps ecoule : montee lineaire jusqu'a la
; moitie de la duree, descente symetrique ensuite, 0 hors de la fenetre.
Func TeacherHitFx_ComputeAlpha($fElapsedMs)
    If $fElapsedMs <= 0 Or $fElapsedMs >= $TEACHER_HIT_FX_DURATION_MS Then Return 0

    Local $fHalf = $TEACHER_HIT_FX_DURATION_MS / 2
    If $fElapsedMs <= $fHalf Then Return $fElapsedMs / $fHalf
    Return ($TEACHER_HIT_FX_DURATION_MS - $fElapsedMs) / $fHalf
EndFunc

; L'opacite du contour a cette frame, 0 quand il n'y a rien a dessiner. Desarme
; l'horloge des la fin du fondu : le test de sortie reste un seul <= 0 ensuite.
Func TeacherHitFx_GetAlpha()
    If $g_hTeacherHitFxTimer = 0 Then Return 0

    Local $fAlpha = TeacherHitFx_ComputeAlpha(TimerDiff($g_hTeacherHitFxTimer))
    If $fAlpha <= 0 Then
        $g_hTeacherHitFxTimer = 0
        Return 0
    EndIf
    Return $fAlpha
EndFunc

; Le contour de cette frame de James, cuit a la demande puis memoise. Meme cle et
; meme construction que le halo evenementiel (Render_GetTeacherGlowOverrideBitmap),
; a ceci pres que la couleur et le nombre d'anneaux sont fixes : ce cache n'a
; jamais a etre jete pour changement de teinte.
Func TeacherHitFx_GetGlowBitmap($iAnim, $iFrame, $bFlipX = False)
    If $g_aAssets[$ASSET_PROF_BODY] = 0 Then Return 0

    Local $sKey = $iAnim & "|" & $iFrame & "|" & ($bFlipX ? 1 : 0)
    If MapExists($g_mTeacherHitGlowCache, $sKey) Then
        Return $g_mTeacherHitGlowCache[$sKey]
    EndIf

    Local $hFrame = Render_CreateBitmapFromImageFrame($g_aAssets[$ASSET_PROF_BODY], _
            $iFrame * $JAMES_FRAME_WIDTH, $iAnim * $JAMES_FRAME_HEIGHT, $JAMES_FRAME_WIDTH, $JAMES_FRAME_HEIGHT)
    If $hFrame = 0 Then Return 0

    Local $hGlow = Render_CreateJamesGlowBitmap($hFrame, $COLOR_TEACHER_HIT_GLOW_RGB, _
            $TEACHER_HIT_GLOW_RING_COUNT)
    _GDIPlus_BitmapDispose($hFrame)
    If $hGlow <> 0 And $bFlipX Then
        Local $hFlipped = Render_CreateMirroredBitmap($hGlow)
        _GDIPlus_BitmapDispose($hGlow)
        $hGlow = $hFlipped
    EndIf

    $g_mTeacherHitGlowCache[$sKey] = $hGlow
    Render_RegisterDisposer("TeacherHitFx_DisposeGlowCache")
    Return $hGlow
EndFunc

Func TeacherHitFx_DisposeGlowCache()
    Local $aKeys = MapKeys($g_mTeacherHitGlowCache)
    For $i = 0 To UBound($aKeys) - 1
        If $g_mTeacherHitGlowCache[$aKeys[$i]] <> 0 Then
            _GDIPlus_BitmapDispose($g_mTeacherHitGlowCache[$aKeys[$i]])
        EndIf
    Next
    Local $mEmpty[]
    $g_mTeacherHitGlowCache = $mEmpty
EndFunc
