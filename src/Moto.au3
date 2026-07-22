#include-once
#include <GDIPlus.au3>

; ============================================================================
; Moto.au3 -- Animation d'ambiance d'un motard qui traverse la rue (issue #676).
;
; Meme principe que le skateboarder (Skater.au3, issue #664) et le voleur
; (Voleur.au3, issue #666) : traversee en ligne droite le long de l'axe
; isometrique de la rue, du haut-droite vers le bas-gauche, sans arret,
; jusqu'a sortir entierement du cadre. Cadence d'apparition aleatoire, se
; repete toute la duree du cours, tant qu'on est en scene ecole.
;
; Deux sprites : le corps (moto.png, feuille de 2 frames jouee comme le saut
; du skateboarder -- a la frame 2, le sprite est affiche 1px plus haut) et les
; roues (moto_roues.png, ombre incluse), qui suivent la meme trajectoire
; lineaire mais sans le saut. Pendant le trajet, la moto laisse une trainee de
; petits nuages de fumee sombres a l'arriere, qui restent sur place une fois
; crees (montee courte + fondu, cf. Moto_SmokeUpdate/DrawSmokeToGraphics).
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. Moto_GetActiveRoomOrigin) : meme offset que les
; autres evenements de rue, mais recalcule sur la salle reellement affichee au
; lieu d'etre fige sur la salle 3.
Global Const $MOTO_LINE_OFFSET_X = 21
Global Const $MOTO_LINE_OFFSET_Y = 261

; Axe isometrique de la rue (identique au skateboarder, au voleur et au bus) :
; k > 0 = vers le haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $MOTO_AXIS_DX = 2
Global Const $MOTO_AXIS_DY = -1

; Point de sortie calcule par rapport au point d'entree (distance de trajet),
; et non comme une constante independante.
Global Const $MOTO_K_SPAWN = 220           ; k de depart, hors champ haut-droite
Global Const $MOTO_TRAVEL_K_DISTANCE = 150 ; distance parcourue avant sortie
Global Const $MOTO_K_DESPAWN = $MOTO_K_SPAWN - $MOTO_TRAVEL_K_DISTANCE
Global Const $MOTO_SPEED_K = 0.05          ; vitesse le long de l'axe (unites k / ms), motorisee donc rapide

; --- Cadence d'apparition (comme Skater / Voleur) ----------------------------
Global Const $MOTO_SPAWN_MIN_MS = 30000
Global Const $MOTO_SPAWN_MAX_MS = 90000

; --- Offsets des sprites, relatifs a la position courante sur l'axe (a
; recalibrer a l'oeil) -------------------------------------------------------
Global Const $MOTO_BODY_OFFSET_X = 0
Global Const $MOTO_BODY_OFFSET_Y = 0

Global Const $MOTO_ROUES_OFFSET_X = -5
Global Const $MOTO_ROUES_OFFSET_Y = 10

; --- Corps : feuille de 2 sprites 42x44, jouee comme le saut du skateboarder -
Global Const $MOTO_BODY_FRAME_W = 42
Global Const $MOTO_BODY_FRAME_H = 44

; A la frame 2 (index 1), le sprite est affiche $MOTO_HOP_HEIGHT_PX plus haut.
; Meme cadence que le hop du skateboarder (Skater.au3, issue #664).
Global Const $MOTO_HOP_HEIGHT_PX = 1
Global Const $MOTO_HOP_DURATION_MS = 100
Global Const $MOTO_HOP_MIN_MS = 250
Global Const $MOTO_HOP_MAX_MS = 750

; --- Fumee d'echappement (reutilise le systeme de nuages du passage en pyjama,
; cf. RenderEffects.au3, mais avec sa propre teinte sombre et son propre
; mouvement : montee de MOTO_SMOKE_RISE_PX sur MOTO_SMOKE_LIFE_MS en ease-in,
; en s'estompant. Independant de $g_aParticles : nuages geres localement pour
; ne pas toucher le moteur de particules partage.) -----------------------------
Global Const $MOTO_SMOKE_COLOR_RGB = 0x252525
Global Const $MOTO_SMOKE_TEXTURE_SIZE = 48
Global Const $MOTO_SMOKE_TEXTURE_COUNT = 3
Global Const $MOTO_SMOKE_PUFF_SIZE = 15      ; rayon de base (px monde)
Global Const $MOTO_SMOKE_LIFE_MS = 1250
Global Const $MOTO_SMOKE_RISE_PX = 3
Global Const $MOTO_SMOKE_EMIT_INTERVAL_MIN_MS = 25
Global Const $MOTO_SMOKE_EMIT_INTERVAL_MAX_MS = 100
Global Const $MOTO_SMOKE_COLOR_VARIATION = 3

; Point d'emission (arriere de la moto), relatif a la position courante sur
; l'axe -- a recalibrer a l'oeil.
Global Const $MOTO_SMOKE_EMIT_OFFSET_X = 34
Global Const $MOTO_SMOKE_EMIT_OFFSET_Y = 20

; Bruit aleatoire applique independamment a chaque axe a chaque bouffee, pour
; que la trainee ne soit pas parfaitement rectiligne.
Global Const $MOTO_SMOKE_EMIT_JITTER_PX = 3

; --- Automate ----------------------------------------------------------------
Global Enum _
        $MOTO_STATE_HIDDEN = 0, _
        $MOTO_STATE_RIDING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iMotoState = $MOTO_STATE_HIDDEN
Global $g_fMotoK = $MOTO_K_SPAWN
Global $g_hMotoSpawnTimer = 0
Global $g_iMotoSpawnDelayMs = 0

Global $g_hMotoHopTimer = 0
Global $g_iMotoHopDelayMs = 0
Global $g_hMotoHopActiveTimer = 0

Global $g_hMotoSmokeEmitTimer = 0
Global $g_iMotoSmokeEmitDelayMs = 0

; Nuages de fumee actifs : chaque ligne = [worldX, worldY (depart), age (ms),
; variante de texture].
Global $g_aMotoSmoke[0][4]

; Textures de fumee pre-cuites, propres a la moto (teinte sombre distincte du
; nuage de pyjama).
Global $g_ahMotoSmokeBitmaps[0]

; ============================================================================
; Cycle de vie
; ============================================================================

Func Moto_Reset()
    $g_iMotoState = $MOTO_STATE_HIDDEN
    Local $aEmpty[0][4]
    $g_aMotoSmoke = $aEmpty
    Moto_ArmSpawnTimer()
EndFunc

Func Moto_ArmSpawnTimer()
    $g_hMotoSpawnTimer = TimerInit()
    $g_iMotoSpawnDelayMs = Random($MOTO_SPAWN_MIN_MS, $MOTO_SPAWN_MAX_MS, 1)
EndFunc

; Force un passage immediat (touche M), si aucune moto n'est deja en cours.
Func Moto_TriggerManualPass()
    If $g_iMotoState = $MOTO_STATE_RIDING Then
        Return
    EndIf
    Moto_Spawn()
EndFunc

; Origine de la salle active (0 = salle 1, 1 = salle 2, 2 = salle 3), meme
; correspondance que Scene_GetActiveClassroomGridOrigin (Scene.au3).
Func Moto_GetActiveRoomOrigin(ByRef $iOriginX, ByRef $iOriginY)
    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            $iOriginX = $g_tScene[$SCENE_ROOM_2_X]
            $iOriginY = $g_tScene[$SCENE_ROOM_2_Y]
        Case 2
            $iOriginX = $g_tScene[$SCENE_ROOM_3_X]
            $iOriginY = $g_tScene[$SCENE_ROOM_3_Y]
        Case Else
            $iOriginX = $g_tScene[$SCENE_ROOM_1_X]
            $iOriginY = $g_tScene[$SCENE_ROOM_1_Y]
    EndSwitch
EndFunc

; Point d'entree (k = 0) sur l'axe, calcule par rapport a l'origine de la
; salle active.
Func Moto_GetLineOrigin(ByRef $fLineX, ByRef $fLineY)
    Local $iRoomX = 0
    Local $iRoomY = 0
    Moto_GetActiveRoomOrigin($iRoomX, $iRoomY)
    $fLineX = Int($iRoomX) + $MOTO_LINE_OFFSET_X
    $fLineY = Int($iRoomY) + $MOTO_LINE_OFFSET_Y
EndFunc

; Position de reference strictement lineaire (aucun saut) sur l'axe, a la
; position courante $g_fMotoK : c'est elle qui porte les roues et sert de
; point de depart aux offsets du corps et de la fumee.
Func Moto_GetBasePosition(ByRef $fBaseX, ByRef $fBaseY)
    Local $fLineX = 0
    Local $fLineY = 0
    Moto_GetLineOrigin($fLineX, $fLineY)
    $fBaseX = $fLineX + ($g_fMotoK * $MOTO_AXIS_DX)
    $fBaseY = $fLineY + ($g_fMotoK * $MOTO_AXIS_DY)
EndFunc

Func Moto_Spawn()
    $g_iMotoState = $MOTO_STATE_RIDING
    $g_fMotoK = $MOTO_K_SPAWN
    $g_hMotoHopActiveTimer = 0
    Moto_ArmNextHop()
    Moto_ArmNextSmokeEmit()
    Sound_PlaySfx("assets/sounds/sfx/83__SFX_moto.wav")
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Moto_Update()
    If Not Scene_IsSchool() Then
        ; Hors ecole : on remet l'evenement au repos (rien de persiste) et on
        ; rearme la cadence pour le prochain passage en classe.
        If $g_iMotoState <> $MOTO_STATE_HIDDEN Or $g_hMotoSpawnTimer = 0 Then
            Moto_Reset()
        EndIf
        Return
    EndIf

    Switch $g_iMotoState
        Case $MOTO_STATE_HIDDEN
            If $g_hMotoSpawnTimer = 0 Then
                Moto_ArmSpawnTimer()
            ElseIf TimerDiff($g_hMotoSpawnTimer) >= $g_iMotoSpawnDelayMs Then
                Moto_Spawn()
            EndIf

        Case $MOTO_STATE_RIDING
            Moto_AdvanceRide()
            Moto_UpdateHop()
    EndSwitch

    Moto_SmokeUpdate()
EndFunc

Func Moto_AdvanceRide()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fMotoK -= $MOTO_SPEED_K * $fDt

    Moto_EmitSmokeIfDue()

    If $g_fMotoK <= $MOTO_K_DESPAWN Then
        $g_iMotoState = $MOTO_STATE_HIDDEN
        Moto_ArmSpawnTimer()
    EndIf
EndFunc

; Tire le delai avant le prochain saut du corps (meme cadence que le hop du
; skateboarder).
Func Moto_ArmNextHop()
    $g_hMotoHopTimer = TimerInit()
    $g_iMotoHopDelayMs = Random($MOTO_HOP_MIN_MS, $MOTO_HOP_MAX_MS, 1)
EndFunc

Func Moto_UpdateHop()
    If $g_hMotoHopActiveTimer <> 0 Then
        If TimerDiff($g_hMotoHopActiveTimer) >= $MOTO_HOP_DURATION_MS Then
            $g_hMotoHopActiveTimer = 0
            Moto_ArmNextHop()
        EndIf
        Return
    EndIf

    If $g_hMotoHopTimer = 0 Then
        Moto_ArmNextHop()
        Return
    EndIf
    If TimerDiff($g_hMotoHopTimer) >= $g_iMotoHopDelayMs Then
        $g_hMotoHopActiveTimer = TimerInit()
    EndIf
EndFunc

; Frame de corps courante (0 ou 1) : frame 1 pendant le saut, sinon frame 0.
Func Moto_GetBodyFrame()
    If $g_hMotoHopActiveTimer = 0 Then
        Return 0
    EndIf
    Return 1
EndFunc

; Decalage vertical courant du corps du fait du saut (frame 2 = 1px plus haut).
Func Moto_GetHopOffsetY()
    If $g_hMotoHopActiveTimer = 0 Then
        Return 0
    EndIf
    Return -$MOTO_HOP_HEIGHT_PX
EndFunc

; ============================================================================
; Fumee d'echappement
; ============================================================================

; Tire le delai avant la prochaine bouffee de fumee.
Func Moto_ArmNextSmokeEmit()
    $g_hMotoSmokeEmitTimer = TimerInit()
    $g_iMotoSmokeEmitDelayMs = Random($MOTO_SMOKE_EMIT_INTERVAL_MIN_MS, $MOTO_SMOKE_EMIT_INTERVAL_MAX_MS, 1)
EndFunc

Func Moto_EmitSmokeIfDue()
    If $g_hMotoSmokeEmitTimer = 0 Then
        Moto_ArmNextSmokeEmit()
        Return
    EndIf
    If TimerDiff($g_hMotoSmokeEmitTimer) < $g_iMotoSmokeEmitDelayMs Then
        Return
    EndIf
    Moto_ArmNextSmokeEmit()

    Local $fBaseX = 0
    Local $fBaseY = 0
    Moto_GetBasePosition($fBaseX, $fBaseY)

    Local $iJitterX = Random(-$MOTO_SMOKE_EMIT_JITTER_PX, $MOTO_SMOKE_EMIT_JITTER_PX, 1)
    Local $iJitterY = Random(-$MOTO_SMOKE_EMIT_JITTER_PX, $MOTO_SMOKE_EMIT_JITTER_PX, 1)
    Moto_SpawnSmokePuff($fBaseX + $MOTO_SMOKE_EMIT_OFFSET_X + $iJitterX, $fBaseY + $MOTO_SMOKE_EMIT_OFFSET_Y + $iJitterY)
EndFunc

Func Moto_SpawnSmokePuff($fWorldX, $fWorldY)
    Moto_EnsureSmokeBitmaps()
    Local $iBase = UBound($g_aMotoSmoke)
    ReDim $g_aMotoSmoke[$iBase + 1][4]
    $g_aMotoSmoke[$iBase][0] = $fWorldX
    $g_aMotoSmoke[$iBase][1] = $fWorldY
    $g_aMotoSmoke[$iBase][2] = 0
    $g_aMotoSmoke[$iBase][3] = Random(0, $MOTO_SMOKE_TEXTURE_COUNT - 1, 1)
EndFunc

; Vieillit les nuages actifs et retire ceux arrives en fin de vie. Independant
; de l'etat de la moto : un nuage deja cree continue de vivre meme si la moto
; est repartie ou masquee.
Func Moto_SmokeUpdate()
    Local $iCount = UBound($g_aMotoSmoke)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fAge = $g_aMotoSmoke[$i][2] + $fDt
        If $fAge >= $MOTO_SMOKE_LIFE_MS Then
            ContinueLoop
        EndIf
        $g_aMotoSmoke[$i][2] = $fAge
        If $iWrite <> $i Then
            For $j = 0 To 3
                $g_aMotoSmoke[$iWrite][$j] = $g_aMotoSmoke[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aMotoSmoke[$iWrite][4]
EndFunc

; Construit une fois pour toutes les textures de fumee (teinte sombre,
; distincte du nuage de pyjama), en reutilisant le peintre de bouffees
; generique (cf. Smoke_PaintPuffTexture, RenderEffects.au3).
Func Moto_EnsureSmokeBitmaps()
    If UBound($g_ahMotoSmokeBitmaps) > 0 Then Return
    Local $iCount = $MOTO_SMOKE_TEXTURE_COUNT
    Local $iSize = $MOTO_SMOKE_TEXTURE_SIZE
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
        _GDIPlus_GraphicsSetSmoothingMode($hGfx, 2)
        _GDIPlus_GraphicsClear($hGfx, 0x00000000)
        Smoke_PaintPuffTexture($hGfx, $iSize, Particles_VarySmokeTint($MOTO_SMOKE_COLOR_RGB, $MOTO_SMOKE_COLOR_VARIATION))
        _GDIPlus_GraphicsDispose($hGfx)
        $ahBitmaps[$iBuilt] = $hBmp
        $iBuilt += 1
    Next
    If $iBuilt = 0 Then Return
    If $iBuilt < $iCount Then ReDim $ahBitmaps[$iBuilt]
    $g_ahMotoSmokeBitmaps = $ahBitmaps
    Render_RegisterDisposer("Moto_DisposeSmokeBitmaps")
EndFunc

Func Moto_DisposeSmokeBitmaps()
    For $i = 0 To UBound($g_ahMotoSmokeBitmaps) - 1
        If $g_ahMotoSmokeBitmaps[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_ahMotoSmokeBitmaps[$i])
            $g_ahMotoSmokeBitmaps[$i] = 0
        EndIf
    Next
    Local $aEmpty[0]
    $g_ahMotoSmokeBitmaps = $aEmpty
EndFunc

; Dessine les nuages actifs (couche d'ambiance de la rue, apres le corps/roues
; de la moto). Positions stockees en MONDE -> converties a l'ecran ici pour
; suivre la camera.
Func Moto_DrawSmokeToGraphics($hGraphics)
    Local $iTexCount = UBound($g_ahMotoSmokeBitmaps)
    If $iTexCount = 0 Then
        Return
    EndIf

    Local $iBaseSize = Render_ScaledOffset($MOTO_SMOKE_PUFF_SIZE)
    If $iBaseSize < 2 Then $iBaseSize = 2

    For $i = 0 To UBound($g_aMotoSmoke) - 1
        Local $fT = $g_aMotoSmoke[$i][2] / $MOTO_SMOKE_LIFE_MS
        If $fT < 0 Then
            $fT = 0
        ElseIf $fT > 1 Then
            $fT = 1
        EndIf
        Local $fEaseIn = $fT * $fT

        Local $fWorldY = $g_aMotoSmoke[$i][1] - ($MOTO_SMOKE_RISE_PX * $fEaseIn)
        Local $iScreenX = Render_WorldToScreenX($g_aMotoSmoke[$i][0])
        Local $iScreenY = Render_WorldToScreenY($fWorldY)

        Local $fVis = 1 - $fEaseIn
        If $fVis <= 0 Then
            ContinueLoop
        EndIf

        Local $iVariant = Mod($g_aMotoSmoke[$i][3], $iTexCount)
        Local $hBmp = $g_ahMotoSmokeBitmaps[$iVariant]
        Local $iDstX = $iScreenX - Int($iBaseSize / 2)
        Local $iDstY = $iScreenY - Int($iBaseSize / 2)

        If $fVis >= 0.995 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBmp, $iDstX, $iDstY, $iBaseSize, $iBaseSize)
        Else
            Local $hAttr = Render_CreateFadeImageAttributes($fVis)
            If $hAttr <> 0 Then
                _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBmp, 0, 0, $MOTO_SMOKE_TEXTURE_SIZE, $MOTO_SMOKE_TEXTURE_SIZE, $iDstX, $iDstY, $iBaseSize, $iBaseSize, $hAttr)
                _GDIPlus_ImageAttributesDispose($hAttr)
            Else
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBmp, $iDstX, $iDstY, $iBaseSize, $iBaseSize)
            EndIf
        EndIf
    Next
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; le bus, le voleur et le skateboarder, avant les entites de la classe)
; ============================================================================

Func Moto_DrawToGraphics($hGraphics)
    If $g_iMotoState <> $MOTO_STATE_RIDING Then
        Moto_DrawSmokeToGraphics($hGraphics)
        Return
    EndIf

    Local $fBaseX = 0
    Local $fBaseY = 0
    Moto_GetBasePosition($fBaseX, $fBaseY)

    ; Roues (ombre incluse dans moto_roues.png) : trajectoire strictement
    ; lineaire, aucun saut.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MOTO_ROUES, $fBaseX + $MOTO_ROUES_OFFSET_X, $fBaseY + $MOTO_ROUES_OFFSET_Y)

    ; Corps : meme trajectoire + saut occasionnel d'1 px (frame 2), dessine
    ; par-dessus les roues.
    Moto_DrawBody($hGraphics, $fBaseX + $MOTO_BODY_OFFSET_X, $fBaseY + $MOTO_BODY_OFFSET_Y)

    Moto_DrawSmokeToGraphics($hGraphics)
EndFunc

Func Moto_DrawBody($hGraphics, $fWorldX, $fWorldY)
    Local $hSheet = $g_aAssets[$ASSET_MOTO]
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iFrame = Moto_GetBodyFrame()
    Local $fHopOffsetY = Moto_GetHopOffsetY()

    Local $iScreenX = Render_WorldToScreenX($fWorldX)
    Local $iScreenY = Render_WorldToScreenY($fWorldY + $fHopOffsetY)
    Local $iDstW = Render_ScaledSize($MOTO_BODY_FRAME_W)
    Local $iDstH = Render_ScaledSize($MOTO_BODY_FRAME_H)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $iFrame * $MOTO_BODY_FRAME_W, 0, _
            $MOTO_BODY_FRAME_W, $MOTO_BODY_FRAME_H, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc
