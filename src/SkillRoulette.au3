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
;    - arret des roues une par une : l'icone reellement tiree apparait avec un
;      petit rebond d'inertie (+4 px, puis -2 px, puis position finale).
;  Timings de l'original (ActionBar.shuffleAnim, issue #1211) : toutes les roues
;  tournent 500 ms, puis s'arretent une a une toutes les 300 ms.
;
;  Son : la boucle de brassage tourne tant qu'au moins une roue tourne, un son
;  d'arret est joue a chaque roue qui s'immobilise.
;
;  Le module gere AUSSI des roues sur les slots de la rangee basse (US #906,
;  generalise a l'issue #1211), en classe comme hors classe : l'action speciale
;  du chouchou designe, les assistants d'un nouveau tirage (L_RerollHelpers),
;  l'objet livre (_onBuy de L_Bought). Meme sequence, memes timings, memes sons ;
;  animation independante de celle de la main (elles peuvent se chevaucher).
; ============================================================================

; Phase commune ou toutes les roues tournent, avant le premier arret.
Global Const $SKILL_ROULETTE_SPIN_PHASE_MS = 500
; Intervalle entre deux arrets de roue successifs.
Global Const $SKILL_ROULETTE_STOP_INTERVAL_MS = 300
; Vitesse de defilement : duree d'affichage d'une icone floutee.
Global Const $SKILL_ROULETTE_BLUR_FRAME_MS = 60
; Rebond d'inertie a l'arret : deux paliers successifs de meme duree.
Global Const $SKILL_ROULETTE_INERTIA_STEP_MS = 55
Global Const $SKILL_ROULETTE_INERTIA_DROP_PX = 4   ; descend de 4 px
Global Const $SKILL_ROULETTE_INERTIA_RISE_PX = 2   ; puis remonte de 2 px

Global Const $SKILL_ROULETTE_SFX_LOOP = "assets/sounds/sfx/32__SFX_shuffleLoop.wav"
Global Const $SKILL_ROULETTE_SFX_STOP = "assets/sounds/sfx/44__SFX_shuffleEnd.wav"
; Volumes de l'original (ActionBar.hx l. 306 a 325, issue #1342) : chaque roue
; lance SA boucle « shuffleLoop().play(0.1) », coupee a son arret, et s'arrete
; sur « shuffleEnd().play(0.4) ». Lancees dans la meme image, ces boucles
; identiques s'additionnent : le jeu n'en joue qu'une, au volume de 0.1 par roue
; qui tourne encore.
Global Const $SKILL_ROULETTE_LOOP_VOLUME_PER_REEL = 0.1
Global Const $SKILL_ROULETTE_STOP_VOLUME = 0.4

Global $g_bSkillRouletteActive = False
Global $g_hSkillRouletteTimer = 0          ; TimerInit du debut de l'animation
Global $g_iSkillRouletteFirstReel = 0      ; index (draw order) de la 1ere roue animee
Global $g_iSkillRouletteReelCount = 0      ; nombre de roues animees
Global $g_iSkillRouletteStoppedReels = 0   ; nb de roues ayant deja joue leur SFX d'arret
; Roues comptees dans le volume de la boucle en cours (0 = boucle coupee).
Global $g_iSkillRouletteLoopReels = 0
; Les roues de la main bloquent-elles les actions ? Pas celles de « Plus de
; choix » : dans l'original, les actions se degrisent des que les nouvelles
; apparaissent, avant l'arret des roues.
Global $g_bSkillRouletteLocksHud = True

; Roues des slots de la rangee basse (US #906, #1211), independantes de
; l'animation de la main ci-dessus : type de slot ($HUD_SLOT_ITEM ou
; $HUD_SLOT_ACTION) et index de chaque roue, dans l'ordre de leurs arrets.
Global $g_bSlotRouletteActive = False
Global $g_hSlotRouletteTimer = 0
Global $g_aSlotRouletteReels[0][2]
Global $g_iSlotRouletteStoppedReels = 0
; Scene ou les roues ont demarre : un changement de scene les solde.
Global $g_iSlotRouletteSceneType = -1

; Sequence fixe d'assets de skills a faire defiler (icones reellement chargees).
Global $g_aSkillRouletteSeq[0]
Global $g_bSkillRouletteSeqBuilt = False

Func SkillRoulette_IsActive()
    Return $g_bSkillRouletteActive
EndFunc

; Vrai tant que des roues de la main tournent et bloquent les actions.
Func SkillRoulette_IsLockingHud()
    Return ($g_bSkillRouletteActive And $g_bSkillRouletteLocksHud)
EndFunc

; Vrai tant qu'au moins une roue de la main n'a pas fini de tourner.
Func SkillRoulette_HasSpinningReel()
    If Not $g_bSkillRouletteActive Then
        Return False
    EndIf
    Return ($g_iSkillRouletteStoppedReels < $g_iSkillRouletteReelCount)
EndFunc

; Boucle de brassage partagee par les deux animations : l'alias MCI de
; Sound_PlaySfxLoop est unique, une animation ne doit donc jamais couper la
; boucle de l'autre. On resynchronise sur "au moins une roue tourne encore",
; toutes animations confondues, et son volume suit le nombre de roues qui
; tournent encore.
Func __SkillRoulette_SyncLoopSfx()
    Local $iReels = __SkillRoulette_CountSpinningReels()
    If $iReels = $g_iSkillRouletteLoopReels Then
        Return
    EndIf

    Local $fVolume = SkillRoulette_LoopVolume($iReels)
    If $iReels <= 0 Then
        Sound_StopSfxLoop()
    ElseIf $g_iSkillRouletteLoopReels <= 0 Then
        Sound_PlaySfxLoop($SKILL_ROULETTE_SFX_LOOP, $fVolume)
    Else
        ; Une roue s'est arretee (ou d'autres sont parties) : sa boucle se tait.
        Sound_FadeSfx($SKILL_ROULETTE_SFX_LOOP, $fVolume, 0)
    EndIf
    $g_iSkillRouletteLoopReels = $iReels
EndFunc

; Roues qui tournent encore, main et rangee basse confondues.
Func __SkillRoulette_CountSpinningReels()
    Local $iReels = 0
    If $g_bSkillRouletteActive Then
        $iReels += $g_iSkillRouletteReelCount - $g_iSkillRouletteStoppedReels
    EndIf
    If $g_bSlotRouletteActive Then
        $iReels += UBound($g_aSlotRouletteReels) - $g_iSlotRouletteStoppedReels
    EndIf
    Return ($iReels > 0 ? $iReels : 0)
EndFunc

; Volume de la boucle de brassage pour $iReels roues qui tournent.
Func SkillRoulette_LoopVolume($iReels)
    Local $fVolume = $SKILL_ROULETTE_LOOP_VOLUME_PER_REEL * Int($iReels)
    If $fVolume < 0 Then Return 0
    If $fVolume > 1 Then Return 1
    Return $fVolume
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
; $bLocksHud = False : les actions restent utilisables pendant que les roues
; tournent.
Func SkillRoulette_StartRange($iFirstReel, $iCount, $bLocksHud = True)
    If Not Scene_IsSchool() Then
        Return
    EndIf
    If $iFirstReel < 0 Or $iCount < 1 Then
        Return
    EndIf

    $g_bSkillRouletteActive = True
    $g_bSkillRouletteLocksHud = ($bLocksHud ? True : False)
    $g_hSkillRouletteTimer = TimerInit()
    $g_iSkillRouletteFirstReel = $iFirstReel
    $g_iSkillRouletteReelCount = $iCount
    $g_iSkillRouletteStoppedReels = 0

    SkillRoulette_EnsureSequence()

    ; Boucle de brassage tant qu'au moins une roue tourne.
    __SkillRoulette_SyncLoopSfx()

    ; Les icones des roues animees ne doivent plus apparaitre dans le cache HUD :
    ; on le force a se reconstruire (l'overlay dessine ces roues).
    Render_InvalidateHudCache()
EndFunc

; A appeler chaque frame : gere les SFX d'arret, la coupure de la boucle et la fin.
Func SkillRoulette_Update()
    ; Animations coupees (US #1075) : les roues s'arretent d'un coup sur la main
    ; tiree.
    If Anim_IsDisabled() Then
        SkillRoulette_FinishSlots()
        If $g_bSkillRouletteActive Then SkillRoulette_Finish()
    EndIf

    SkillRoulette_UpdateSlots()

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
            Sound_PlaySfxEx($SKILL_ROULETTE_SFX_STOP, $SKILL_ROULETTE_STOP_VOLUME)
        EndIf
        $g_iSkillRouletteStoppedReels += 1
    WEnd

    ; Coupe la boucle de brassage des que la derniere roue s'arrete (sauf si une
    ; roue de la rangee basse tourne encore : la boucle lui appartient aussi).
    __SkillRoulette_SyncLoopSfx()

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
    __SkillRoulette_SyncLoopSfx()
    ; Les icones reelles peuvent revenir dans le cache HUD.
    Render_InvalidateHudCache()
EndFunc

; ============================================================================
;  Roues des slots de la rangee basse (US #906, issue #1211)
;  L'icone d'un slot change (chouchou designe, nouveaux assistants, objet livre) :
;  les roues tournent $SKILL_ROULETTE_SPIN_PHASE_MS puis s'arretent une a une
;  sur la nouvelle icone, avec le meme rebond d'inertie et les memes sons que la
;  main. Comme ActionBar.stopshuffleAnim : la k-ieme roue s'arrete a
;  SPIN + k x INTERVAL.
; ============================================================================

Func SkillRoulette_IsSlotActive()
    Return $g_bSlotRouletteActive
EndFunc

; Vrai tant qu'au moins une roue de la rangee basse n'est pas immobilisee.
Func SkillRoulette_IsSlotSpinning()
    Return ($g_bSlotRouletteActive And $g_iSlotRouletteStoppedReels < UBound($g_aSlotRouletteReels))
EndFunc

; Rang (ordre d'arret) de la roue du slot ($iType, $iIndex), -1 si non animee.
Func SkillRoulette_GetSlotReel($iType, $iIndex)
    If Not $g_bSlotRouletteActive Then Return -1
    For $r = 0 To UBound($g_aSlotRouletteReels) - 1
        If Int($g_aSlotRouletteReels[$r][0]) = Int($iType) And Int($g_aSlotRouletteReels[$r][1]) = Int($iIndex) Then Return $r
    Next
    Return -1
EndFunc

Func SkillRoulette_IsSlotAnimated($iType, $iIndex)
    Return (SkillRoulette_GetSlotReel($iType, $iIndex) >= 0)
EndFunc

Func SkillRoulette_IsActionSlotAnimated($iSlotIndex)
    Return SkillRoulette_IsSlotAnimated($HUD_SLOT_ACTION, $iSlotIndex)
EndFunc

; Instant (ms depuis le debut) ou la roue de rang $iReel s'immobilise.
Func SkillRoulette_GetSlotReelStopMs($iReel)
    Return $SKILL_ROULETTE_SPIN_PHASE_MS + (Int($iReel) * $SKILL_ROULETTE_STOP_INTERVAL_MS)
EndFunc

; Roue de revelation du slot d'action du chouchou (US #906). Classe seulement.
Func SkillRoulette_StartActionSlot($iSlotIndex)
    If Not Scene_IsSchool() Then
        Return
    EndIf
    Local $aReels[1] = [$iSlotIndex]
    SkillRoulette_StartSlots($HUD_SLOT_ACTION, $aReels)
EndFunc

; Demarre une roue sur chaque slot de $aIndices (type $iType), arretees dans
; l'ordre du tableau. Les index invalides (slot vide, hors rangee) sont ignores.
; Une animation encore en cours est soldee avant (son icone est deja juste).
Func SkillRoulette_StartSlots($iType, ByRef $aIndices)
    If Not IsArray($aIndices) Then Return
    Local $aReels[0][2]
    For $i = 0 To UBound($aIndices) - 1
        Local $iIndex = Int($aIndices[$i])
        If Hud_GetSlotAsset($iType, $iIndex) < 0 Then ContinueLoop
        Local $iRow = UBound($aReels)
        ReDim $aReels[$iRow + 1][2]
        $aReels[$iRow][0] = Int($iType)
        $aReels[$iRow][1] = $iIndex
    Next
    If UBound($aReels) = 0 Then Return
    ; Animations coupees (touche A, US #1075) : rien a faire tourner.
    If Anim_IsDisabled() Then Return

    SkillRoulette_FinishSlots()
    $g_aSlotRouletteReels = $aReels
    $g_bSlotRouletteActive = True
    $g_hSlotRouletteTimer = TimerInit()
    $g_iSlotRouletteStoppedReels = 0
    $g_iSlotRouletteSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])

    SkillRoulette_EnsureSequence()
    __SkillRoulette_SyncLoopSfx()

    ; Les icones des slots sont desormais dessinees par l'overlay, plus par le cache.
    Render_InvalidateHudCache()
EndFunc

; A appeler chaque frame (depuis SkillRoulette_Update).
Func SkillRoulette_UpdateSlots()
    If Not $g_bSlotRouletteActive Then
        Return
    EndIf
    ; Changement de scene en cours d'animation : la rangee basse ne montre plus
    ; les memes slots, on solde les roues plutot que de vider un slot etranger.
    If Int($g_tScene[$SCENE_ACTIVE_TYPE]) <> $g_iSlotRouletteSceneType Then
        SkillRoulette_FinishSlots()
        Return
    EndIf

    Local $iElapsed = TimerDiff($g_hSlotRouletteTimer)
    Local $iCount = UBound($g_aSlotRouletteReels)

    ; Un clac d'arret par roue immobilisee, puis coupure de la boucle si plus
    ; aucune autre roue ne tourne.
    While $g_iSlotRouletteStoppedReels < $iCount And $iElapsed >= SkillRoulette_GetSlotReelStopMs($g_iSlotRouletteStoppedReels)
        $g_iSlotRouletteStoppedReels += 1
        Sound_PlaySfxEx($SKILL_ROULETTE_SFX_STOP, $SKILL_ROULETTE_STOP_VOLUME)
    WEnd
    __SkillRoulette_SyncLoopSfx()

    ; Fin : derniere roue arretee + rebond d'inertie termine.
    If $iElapsed >= (SkillRoulette_GetSlotReelStopMs($iCount - 1) + (2 * $SKILL_ROULETTE_INERTIA_STEP_MS)) Then
        SkillRoulette_FinishSlots()
    EndIf
EndFunc

Func SkillRoulette_FinishSlots()
    If Not $g_bSlotRouletteActive Then
        Return
    EndIf

    $g_bSlotRouletteActive = False
    ReDim $g_aSlotRouletteReels[0][2]
    $g_iSlotRouletteStoppedReels = 0
    __SkillRoulette_SyncLoopSfx()
    ; Les icones reelles peuvent revenir dans le cache HUD.
    Render_InvalidateHudCache()
EndFunc

; Overlay dessine par-dessus le HUD cache : icone floutee en rotation, puis
; icone reelle du slot avec rebond d'inertie a son arret.
Func Render_DrawSkillRouletteSlotOverlay($iHudY)
    If Not $g_bSlotRouletteActive Then
        Return
    EndIf

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iElapsed = TimerDiff($g_hSlotRouletteTimer)
    For $r = 0 To UBound($g_aSlotRouletteReels) - 1
        Local $iType = Int($g_aSlotRouletteReels[$r][0])
        Local $iIndex = Int($g_aSlotRouletteReels[$r][1])
        Local $iRealAsset = Hud_GetSlotAsset($iType, $iIndex)
        If $iRealAsset < 0 Then ContinueLoop

        Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
        Hud_GetSlotRect($iType, $iIndex, $iX, $iY, $iW, $iH)
        $iY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)

        Local $iStopMs = SkillRoulette_GetSlotReelStopMs($r)
        If $iElapsed < $iStopMs Then
            Local $hBlur = SkillRoulette_GetBlurredAsset(SkillRoulette_GetCurrentSequenceAsset($iElapsed))
            If $hBlur <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGfx, $hBlur, $iX, $iY, $iW, $iH)
            EndIf
            ContinueLoop
        EndIf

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
    Next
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
    Local $hgSmall = 0, $hgBlur = 0
    Local $hSmall = Render_CreateOffscreenBitmap($iSize, $iSmallH, $hgSmall)
    Local $hBlur = Render_CreateOffscreenBitmap($iSize, $iSize, $hgBlur)
    If $hSmall = 0 Or $hBlur = 0 Then
        If $hgSmall <> 0 Then _GDIPlus_GraphicsDispose($hgSmall)
        If $hgBlur <> 0 Then _GDIPlus_GraphicsDispose($hgBlur)
        If $hSmall <> 0 Then _GDIPlus_BitmapDispose($hSmall)
        If $hBlur <> 0 Then _GDIPlus_BitmapDispose($hBlur)
        _GDIPlus_BitmapDispose($hScaled)
        Return 0
    EndIf

    ; Interpolation bicubique (le flou vient du sous-echantillonnage vertical) :
    ; ce n'est pas le jeu de modes pixel art, seule l'allocation est mutualisee.
    _GDIPlus_GraphicsSetInterpolationMode($hgSmall, 7)
    _GDIPlus_GraphicsSetPixelOffsetMode($hgSmall, 2)
    _GDIPlus_GraphicsClear($hgSmall, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hgSmall, $hScaled, 0, 0, $iSize, $iSmallH)
    _GDIPlus_GraphicsDispose($hgSmall)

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
