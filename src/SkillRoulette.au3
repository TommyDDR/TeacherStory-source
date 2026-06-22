#include-once

; ============================================================================
;  SkillRoulette.au3
;  Animation "bandit manchot" jouee au tirage de la main d'actions (issue #325).
;
;  Purement visuelle : le vrai tirage (Skills_RollTurnHand) a deja eu lieu. Tant
;  que l'animation tourne, les icones de skills ne sont PAS dessinees dans le
;  cache HUD (slots encadres mais vides) et c'est l'overlay ci-dessous qui dessine
;  tout :
;    - roue en rotation : une succession rapide d'icones de skills floutees,
;      identique pour toutes les roues et pour tous les tirages (sequence fixe) ;
;    - arret des roues une par une (toutes les 250 ms) : l'icone reellement tiree
;      apparait avec un petit rebond d'inertie (+4 px, puis -2 px, puis position
;      finale).
;
;  Son : la boucle de brassage tourne tant qu'au moins une roue tourne, un son
;  d'arret est joue a chaque roue qui s'immobilise.
; ============================================================================

; Phase commune ou toutes les roues tournent, avant le premier arret.
Global Const $SKILL_ROULETTE_SPIN_PHASE_MS = 400
; Intervalle entre deux arrets de roue successifs.
Global Const $SKILL_ROULETTE_STOP_INTERVAL_MS = 250
; Vitesse de defilement : duree d'affichage d'une icone floutee.
Global Const $SKILL_ROULETTE_BLUR_FRAME_MS = 60
; Rebond d'inertie a l'arret : deux paliers successifs de meme duree.
Global Const $SKILL_ROULETTE_INERTIA_STEP_MS = 55
Global Const $SKILL_ROULETTE_INERTIA_DROP_PX = 4   ; descend de 4 px
Global Const $SKILL_ROULETTE_INERTIA_RISE_PX = 2   ; puis remonte de 2 px

Global Const $SKILL_ROULETTE_SFX_LOOP = "assets/sounds/sfx/32__SFX_shuffleLoop.wav"
Global Const $SKILL_ROULETTE_SFX_STOP = "assets/sounds/sfx/44__SFX_shuffleEnd.wav"

Global $g_bSkillRouletteActive = False
Global $g_hSkillRouletteTimer = 0          ; TimerInit du debut de l'animation
Global $g_iSkillRouletteFirstReel = 0      ; index (draw order) de la 1ere roue animee
Global $g_iSkillRouletteReelCount = 0      ; nombre de roues animees
Global $g_iSkillRouletteStoppedReels = 0   ; nb de roues ayant deja joue leur SFX d'arret
Global $g_bSkillRouletteLoopPlaying = False

; Sequence fixe d'assets de skills a faire defiler (icones reellement chargees).
Global $g_aSkillRouletteSeq[0]
Global $g_bSkillRouletteSeqBuilt = False

Func SkillRoulette_IsActive()
    Return $g_bSkillRouletteActive
EndFunc

; Instant (ms depuis le debut) auquel la roue $iReel (index absolu / draw order)
; s'immobilise. Les arrets s'echelonnent dans l'ordre des roues animees.
Func SkillRoulette_GetReelStopMs($iReel)
    Return $SKILL_ROULETTE_SPIN_PHASE_MS + (($iReel - $g_iSkillRouletteFirstReel) * $SKILL_ROULETTE_STOP_INTERVAL_MS)
EndFunc

; Vrai si la roue $iReel (draw order) correspond au slot verrou (lock.png).
; Ce slot n'est pas un vrai tirage : il ne joue ni l'animation ni le SFX d'arret.
Func SkillRoulette_IsLockReel($iReel)
    Local $iSlotCount = Hud_GetSkillSlotCount()
    For $i = 0 To $iSlotCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) < 0 Then
            ContinueLoop
        EndIf
        If Hud_GetSkillDrawOrder($i) = $iReel Then
            Return (Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) = $ASSET_SKILL_LOCK)
        EndIf
    Next
    Return False
EndFunc

; Vrai si la roue $iReel (draw order) fait partie des roues actuellement animees.
Func SkillRoulette_IsReelAnimated($iReel)
    If Not $g_bSkillRouletteActive Then
        Return False
    EndIf
    Return ($iReel >= $g_iSkillRouletteFirstReel And $iReel < ($g_iSkillRouletteFirstReel + $g_iSkillRouletteReelCount))
EndFunc

; Demarre l'animation sur toutes les roues de la main aleatoire courante.
Func SkillRoulette_Start()
    If Not Scene_IsSchool() Then
        Return
    EndIf
    SkillRoulette_StartRange(0, Hud_GetVisibleSkillCount())
EndFunc

; Demarre l'animation sur une plage de roues [$iFirstReel ; $iFirstReel+$iCount-1].
; Utilise pour n'animer que les actions supplementaires de "plus de choix".
Func SkillRoulette_StartRange($iFirstReel, $iCount)
    If Not Scene_IsSchool() Then
        Return
    EndIf
    If $iFirstReel < 0 Or $iCount < 1 Then
        Return
    EndIf

    $g_bSkillRouletteActive = True
    $g_hSkillRouletteTimer = TimerInit()
    $g_iSkillRouletteFirstReel = $iFirstReel
    $g_iSkillRouletteReelCount = $iCount
    $g_iSkillRouletteStoppedReels = 0

    SkillRoulette_EnsureSequence()

    ; Boucle de brassage tant qu'au moins une roue tourne.
    Sound_PlaySfxLoop($SKILL_ROULETTE_SFX_LOOP)
    $g_bSkillRouletteLoopPlaying = True

    ; Les icones des roues animees ne doivent plus apparaitre dans le cache HUD :
    ; on le force a se reconstruire (l'overlay dessine ces roues).
    Render_InvalidateHudCache()
EndFunc

; A appeler chaque frame : gere les SFX d'arret, la coupure de la boucle et la fin.
Func SkillRoulette_Update()
    If Not $g_bSkillRouletteActive Then
        Return
    EndIf

    Local $iElapsed = TimerDiff($g_hSkillRouletteTimer)

    ; Un SFX d'arret par nouvelle roue immobilisee. Les roues s'arretent dans
    ; l'ordre croissant des reels : la k-eme roue a s'arreter est FirstReel + k.
    ; Le slot verrou (lock.png) ne joue pas de son d'arret.
    Local $iStoppedNow = SkillRoulette_GetStoppedReelCount($iElapsed)
    While $g_iSkillRouletteStoppedReels < $iStoppedNow
        Local $iJustStopped = $g_iSkillRouletteFirstReel + $g_iSkillRouletteStoppedReels
        If Not SkillRoulette_IsLockReel($iJustStopped) Then
            Sound_PlaySfx($SKILL_ROULETTE_SFX_STOP)
        EndIf
        $g_iSkillRouletteStoppedReels += 1
    WEnd

    ; Coupe la boucle de brassage des que la derniere roue s'arrete.
    If $g_bSkillRouletteLoopPlaying And $iStoppedNow >= $g_iSkillRouletteReelCount Then
        Sound_StopSfxLoop()
        $g_bSkillRouletteLoopPlaying = False
    EndIf

    ; Fin : derniere roue arretee + rebond d'inertie termine.
    Local $iLastReel = $g_iSkillRouletteFirstReel + $g_iSkillRouletteReelCount - 1
    Local $iTotalMs = SkillRoulette_GetReelStopMs($iLastReel) + (2 * $SKILL_ROULETTE_INERTIA_STEP_MS)
    If $iElapsed >= $iTotalMs Then
        SkillRoulette_Finish()
    EndIf
EndFunc

Func SkillRoulette_GetStoppedReelCount($iElapsed)
    Local $iCount = 0
    For $r = 0 To $g_iSkillRouletteReelCount - 1
        If $iElapsed >= SkillRoulette_GetReelStopMs($g_iSkillRouletteFirstReel + $r) Then
            $iCount += 1
        EndIf
    Next
    Return $iCount
EndFunc

Func SkillRoulette_Finish()
    $g_bSkillRouletteActive = False
    If $g_bSkillRouletteLoopPlaying Then
        Sound_StopSfxLoop()
        $g_bSkillRouletteLoopPlaying = False
    EndIf
    ; Les icones reelles peuvent revenir dans le cache HUD.
    Render_InvalidateHudCache()
EndFunc

; Construit une fois la sequence fixe : tous les assets de skills charges.
Func SkillRoulette_EnsureSequence()
    If $g_bSkillRouletteSeqBuilt Then
        Return
    EndIf
    $g_bSkillRouletteSeqBuilt = True
    ReDim $g_aSkillRouletteSeq[0]
    For $a = $ASSET_SKILL_0 To $ASSET_SKILL_29
        If $g_aAssets[$a] <> 0 Then
            ReDim $g_aSkillRouletteSeq[UBound($g_aSkillRouletteSeq) + 1]
            $g_aSkillRouletteSeq[UBound($g_aSkillRouletteSeq) - 1] = $a
        EndIf
    Next
EndFunc

; Asset de skill affiche (floute) a l'instant $iElapsed pendant la rotation.
Func SkillRoulette_GetCurrentSequenceAsset($iElapsed)
    SkillRoulette_EnsureSequence()
    Local $iCount = UBound($g_aSkillRouletteSeq)
    If $iCount < 1 Then
        Return -1
    EndIf
    Local $iIndex = Mod(Int($iElapsed / $SKILL_ROULETTE_BLUR_FRAME_MS), $iCount)
    Return $g_aSkillRouletteSeq[$iIndex]
EndFunc

; Facteur de reduction verticale du flou de mouvement : plus il est grand, plus
; l'icone est "etiree" en hauteur (effet de vitesse).
Global Const $SKILL_ROULETTE_BLUR_FACTOR_Y = 6

; Renvoie (et construit a la demande) la version floutee d'un asset, mise en cache
; dans $g_aSkillRouletteBlur. Flou de MOUVEMENT VERTICAL : on ne reduit que la
; hauteur (largeur pleine conservee), puis on re-etire en hauteur. Resultat net
; horizontalement, etire/floute en haut et en bas (effet de vitesse).
Func SkillRoulette_GetBlurredAsset($iAsset)
    If $iAsset < 0 Or $iAsset >= UBound($g_aSkillRouletteBlur) Then
        Return 0
    EndIf
    If $g_aSkillRouletteBlur[$iAsset] <> 0 Then
        Return $g_aSkillRouletteBlur[$iAsset]
    EndIf

    Local $hScaled = Render_CreateHudScaledAssetBitmap($iAsset)
    If $hScaled = 0 Then
        Return 0
    EndIf
    Local $iSize = _GDIPlus_ImageGetWidth($hScaled)
    If $iSize < 2 Then
        _GDIPlus_BitmapDispose($hScaled)
        Return 0
    EndIf

    Local $iSmallH = Int($iSize / $SKILL_ROULETTE_BLUR_FACTOR_Y)
    If $iSmallH < 1 Then
        $iSmallH = 1
    EndIf

    ; Largeur pleine, hauteur ecrasee -> seule la verticale perd en resolution.
    Local $hSmall = _GDIPlus_BitmapCreateFromScan0($iSize, $iSmallH, $GDIP_PXF32PARGB)
    Local $hBlur = _GDIPlus_BitmapCreateFromScan0($iSize, $iSize, $GDIP_PXF32PARGB)
    If $hSmall = 0 Or $hBlur = 0 Then
        If $hSmall <> 0 Then _GDIPlus_BitmapDispose($hSmall)
        If $hBlur <> 0 Then _GDIPlus_BitmapDispose($hBlur)
        _GDIPlus_BitmapDispose($hScaled)
        Return 0
    EndIf

    Local $hgSmall = _GDIPlus_ImageGetGraphicsContext($hSmall)
    _GDIPlus_GraphicsSetInterpolationMode($hgSmall, 7)
    _GDIPlus_GraphicsSetPixelOffsetMode($hgSmall, 2)
    _GDIPlus_GraphicsClear($hgSmall, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hgSmall, $hScaled, 0, 0, $iSize, $iSmallH)
    _GDIPlus_GraphicsDispose($hgSmall)

    Local $hgBlur = _GDIPlus_ImageGetGraphicsContext($hBlur)
    _GDIPlus_GraphicsSetInterpolationMode($hgBlur, 7)
    _GDIPlus_GraphicsSetPixelOffsetMode($hgBlur, 2)
    _GDIPlus_GraphicsClear($hgBlur, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hgBlur, $hSmall, 0, 0, $iSize, $iSize)
    _GDIPlus_GraphicsDispose($hgBlur)

    _GDIPlus_BitmapDispose($hSmall)
    _GDIPlus_BitmapDispose($hScaled)

    $g_aSkillRouletteBlur[$iAsset] = $hBlur
    Return $hBlur
EndFunc

; Overlay dessine par-dessus le HUD cache : icones floutees en rotation, puis
; icone reelle avec rebond d'inertie a l'arret de chaque roue.
Func Render_DrawSkillRouletteOverlay($iHudY)
    If Not SkillRoulette_IsActive() Then
        Return
    EndIf

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iElapsed = TimerDiff($g_hSkillRouletteTimer)
    Local $iSlotCount = Hud_GetSkillSlotCount()

    For $i = 0 To $iSlotCount - 1
        Local $iRealAsset = Hud_GetSlotAsset($HUD_SLOT_SKILL, $i)
        If $iRealAsset < 0 Then
            ContinueLoop
        EndIf

        Local $iReel = Hud_GetSkillDrawOrder($i)
        ; Roues non animees (ex. actions deja en place lors d'un "plus de choix") :
        ; le cache HUD les dessine deja, on ne touche pas a ces slots.
        If Not SkillRoulette_IsReelAnimated($iReel) Then
            ContinueLoop
        EndIf

        Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
        Hud_GetSlotRect($HUD_SLOT_SKILL, $i, $iX, $iY, $iW, $iH)

        ; Slot verrou (lock.png) : pas un vrai tirage -> pas d'animation. L'icone
        ; cadenas apparait directement, fixe, des le debut de la roulette.
        If $iRealAsset = $ASSET_SKILL_LOCK Then
            If $g_aAssets[$iRealAsset] <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$iRealAsset], $iX, $iY, $iW, $iH)
            EndIf
            ContinueLoop
        EndIf

        Local $iStopMs = SkillRoulette_GetReelStopMs($iReel)
        If $iElapsed < $iStopMs Then
            ; Roue en rotation : icone floutee de la sequence fixe.
            Local $hBlur = SkillRoulette_GetBlurredAsset(SkillRoulette_GetCurrentSequenceAsset($iElapsed))
            If $hBlur <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGfx, $hBlur, $iX, $iY, $iW, $iH)
            EndIf
        Else
            ; Roue arretee : icone reelle, avec rebond d'inertie a l'arret.
            Local $iSinceStop = $iElapsed - $iStopMs
            Local $iOffsetY = 0
            If $iSinceStop < $SKILL_ROULETTE_INERTIA_STEP_MS Then
                $iOffsetY = Render_HudScaledOffset($SKILL_ROULETTE_INERTIA_DROP_PX)
            ElseIf $iSinceStop < (2 * $SKILL_ROULETTE_INERTIA_STEP_MS) Then
                $iOffsetY = -Render_HudScaledOffset($SKILL_ROULETTE_INERTIA_RISE_PX)
            EndIf
            If $g_aAssets[$iRealAsset] <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$iRealAsset], $iX, $iY + $iOffsetY, $iW, $iH)
            EndIf
        EndIf
    Next
EndFunc
