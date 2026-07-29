#include-once
#include <GDIPlus.au3>

; ============================================================================
; JamesScooter.au3 -- Arrivee de James en scooter a l'intro de cours (issue
; #701). Variante de la cinematique d'arrivee (School_BuildArrivalCutscene,
; RoomCutscenes.au3) : une fois sur deux (cible ; force a 100% pour l'instant),
; James debarque en scooter au lieu de l'entree classique.
;
; Reprend la trajectoire lineaire iso-axe et le systeme de fumee du motard
; d'ambiance (Moto.au3, issue #676), avec deux differences : la teinte de la
; fumee ($JAMES_SCOOTER_SMOKE_COLOR_RGB = 0xA0A0A0) et les sprites propres a
; James (ombre separee + roues + corps 1 frame). Passage UNIQUE, declenche par
; la cinematique (JamesScooter_ArrivalBegin, step TCS_CALL) et non par une
; cadence aleatoire comme le motard.
;
; Pendant le passage, le sprite pieton de James est masque (JamesScooter_IsTeacherHidden
; -> Render_DrawTeacher retourne tot) ; il reapparait a la porte comme dans
; l'intro classique une fois le scooter reparti (JamesScooter_End).
; ============================================================================

; --- Probabilite d'arriver en scooter (0-100). Lue par School_BuildArrivalCutscene.
Global Const $JAMES_SCOOTER_ARRIVAL_CHANCE = 50

; SFX du scooter (moteur) + jingle d'arrivee joue par-dessus (issue #707). Le
; jingle est coupe des que le SFX moteur se termine (JamesScooter_Reset, appele
; par JamesScooter_End une fois JamesScooter_IsSfxFinished vrai).
Global Const $JAMES_SCOOTER_SFX = "assets/sounds/sfx/62__SFX_scooter.wav"
Global Const $JAMES_SCOOTER_ARRIVAL_MUSIC_SFX = "assets/sounds/sfx/48__SFX_music_arrival.wav"

; --- Reference de la ligne de trajet (point ou k = 0), relative a l'origine de
; la salle active (cf. StreetActor_GetLineOrigin) : meme calibrage que le
; motard d'ambiance, a retoucher a l'oeil pour que le scooter traverse la
; fenetre du petit traveling bas-droite.
Global Const $JAMES_SCOOTER_LINE_OFFSET_X = 21
Global Const $JAMES_SCOOTER_LINE_OFFSET_Y = 280

; Axe isometrique de la rue (identique au motard) : k > 0 = haut-droite
; (apparition), k < 0 = bas-gauche (sortie).
Global Const $JAMES_SCOOTER_AXIS_DX = 2
Global Const $JAMES_SCOOTER_AXIS_DY = -1

; Depart hors champ haut-droite, distance parcourue avant sortie, vitesse le
; long de l'axe (unites k / ms). La duree de passage vaut donc distance/vitesse
; (~2750 ms ici) ; le step TCS_WAIT de la cinematique doit la couvrir.
Global Const $JAMES_SCOOTER_K_SPAWN = $STREET_ACTOR_K_SPAWN
Global Const $JAMES_SCOOTER_TRAVEL_K_DISTANCE = 220
Global Const $JAMES_SCOOTER_K_DESPAWN = $JAMES_SCOOTER_K_SPAWN - $JAMES_SCOOTER_TRAVEL_K_DISTANCE
Global Const $JAMES_SCOOTER_SPEED_K = 0.06

; --- Secousses du corps (comme le skater / le motard, cf. Moto.au3) : le corps
; est affiche $JAMES_SCOOTER_HOP_HEIGHT_PX plus haut pendant HOP_DURATION_MS,
; a cadence fixe. Intervalle + duree = ~250 ms par cycle (plus frequent que le
; motard, dont le hop est aleatoire 250-750 ms). Roues et ombre restent lineaires.
Global Const $JAMES_SCOOTER_HOP_HEIGHT_PX = 1
Global Const $JAMES_SCOOTER_HOP_DURATION_MS = 100
Global Const $JAMES_SCOOTER_HOP_INTERVAL_MS = 150

; --- Offsets des sprites, relatifs a la position courante sur l'axe (a caler a
; l'oeil). Ombre au sol dessinee en premier, puis roues, puis corps.
Global Const $JAMES_SCOOTER_SHADOW_OFFSET_X = 1
Global Const $JAMES_SCOOTER_SHADOW_OFFSET_Y = 30
Global Const $JAMES_SCOOTER_ROUES_OFFSET_X = 2
Global Const $JAMES_SCOOTER_ROUES_OFFSET_Y = 21
Global Const $JAMES_SCOOTER_BODY_OFFSET_X = 0
Global Const $JAMES_SCOOTER_BODY_OFFSET_Y = 0

; --- Fumee d'echappement (meme systeme que le motard, cf. Moto.au3, mais teinte
; grise claire distincte). Positions stockees en MONDE, montee courte + fondu.
Global Const $JAMES_SCOOTER_SMOKE_COLOR_RGB = 0xD0D0D0
Global Const $JAMES_SCOOTER_SMOKE_TEXTURE_SIZE = 48
Global Const $JAMES_SCOOTER_SMOKE_TEXTURE_COUNT = 3
Global Const $JAMES_SCOOTER_SMOKE_PUFF_SIZE = 15
Global Const $JAMES_SCOOTER_SMOKE_LIFE_MS = 1250
Global Const $JAMES_SCOOTER_SMOKE_RISE_PX = 3
Global Const $JAMES_SCOOTER_SMOKE_EMIT_INTERVAL_MIN_MS = 100
Global Const $JAMES_SCOOTER_SMOKE_EMIT_INTERVAL_MAX_MS = 150
Global Const $JAMES_SCOOTER_SMOKE_COLOR_VARIATION = 3
Global Const $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_X = 28
Global Const $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_Y = 20
Global Const $JAMES_SCOOTER_SMOKE_EMIT_JITTER_PX = 3

; --- Automate ----------------------------------------------------------------
Global Enum _
        $JAMES_SCOOTER_STATE_HIDDEN = 0, _
        $JAMES_SCOOTER_STATE_RIDING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iJamesScooterState = $JAMES_SCOOTER_STATE_HIDDEN
Global $g_fJamesScooterK = $JAMES_SCOOTER_K_SPAWN

; Masquage du sprite pieton de James : arme/desarme explicitement par la
; cinematique (independant de l'etat du scooter, pour ne pas re-afficher James
; si le scooter sort du champ avant la fin du WAIT).
Global $g_bJamesScooterHideTeacher = False

Global $g_hJamesScooterSmokeEmitTimer = 0
Global $g_iJamesScooterSmokeEmitDelayMs = 0

; Secousses du corps : timer d'attente avant le prochain saut + timer du saut
; en cours (0 = pas de saut actif).
Global $g_hJamesScooterHopTimer = 0
Global $g_hJamesScooterHopActiveTimer = 0

; Nuages actifs : chaque ligne = [worldX, worldY (depart), age (ms), variante].
Global $g_aJamesScooterSmoke[0][4]

; Textures de fumee pre-cuites (teinte grise, propre au scooter).
Global $g_ahJamesScooterSmokeBitmaps[0]

; ============================================================================
; Cycle de vie
; ============================================================================

Func JamesScooter_Reset()
    ; Coupe le jingle d'arrivee des la fin du passage (issue #707). Idempotent
    ; (no-op s'il ne joue pas), donc sans effet hors variante scooter.
    Sound_StopSfx($JAMES_SCOOTER_ARRIVAL_MUSIC_SFX)
    $g_iJamesScooterState = $JAMES_SCOOTER_STATE_HIDDEN
    $g_fJamesScooterK = $JAMES_SCOOTER_K_SPAWN
    $g_bJamesScooterHideTeacher = False
    Local $aEmpty[0][4]
    $g_aJamesScooterSmoke = $aEmpty
    $g_hJamesScooterSmokeEmitTimer = 0
    $g_hJamesScooterHopTimer = 0
    $g_hJamesScooterHopActiveTimer = 0
EndFunc

; Le scooter est-il en train de rouler (pour le rendu / l'update) ?
Func JamesScooter_IsRiding()
    Return ($g_iJamesScooterState = $JAMES_SCOOTER_STATE_RIDING)
EndFunc

; James (sprite pieton) doit-il etre masque cette frame ? (cf. Render_DrawTeacher)
Func JamesScooter_IsTeacherHidden()
    Return $g_bJamesScooterHideTeacher
EndFunc

; Arme/desarme le masquage du sprite pieton de James (cf. School_BuildArrivalCutscene).
Func JamesScooter_SetTeacherHidden($bHidden)
    $g_bJamesScooterHideTeacher = $bHidden
EndFunc

; --- Steps TCS de la cinematique d'arrivee ----------------------------------

; Demarre le passage du scooter + masque James + SFX. Appelee via TCS_CALL.
Func JamesScooter_ArrivalBegin($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iJamesScooterState = $JAMES_SCOOTER_STATE_RIDING
    $g_fJamesScooterK = $JAMES_SCOOTER_K_SPAWN
    $g_bJamesScooterHideTeacher = True
    $g_hJamesScooterHopActiveTimer = 0
    JamesScooter_ArmNextHop()
    Local $aEmpty[0][4]
    $g_aJamesScooterSmoke = $aEmpty
    JamesScooter_ArmNextSmokeEmit()
    Sound_PlaySfx($JAMES_SCOOTER_SFX)
    ; Jingle d'arrivee par-dessus le moteur (issue #707), coupe a la fin du SFX
    ; moteur (JamesScooter_Reset).
    Sound_PlaySfx($JAMES_SCOOTER_ARRIVAL_MUSIC_SFX)
EndFunc

; Le SFX du scooter est-il termine ? Condition d'un step TCS_WAIT_CALL : la
; cinematique attend la fin du son avant de re-afficher James dans le couloir.
Func JamesScooter_IsSfxFinished()
    Return Not Sound_IsSfxPlaying($JAMES_SCOOTER_SFX)
EndFunc

; Fin du passage : arrete le scooter et re-affiche James (il rejoint la porte
; comme dans l'intro classique). Appelee via TCS_CALL apres le WAIT.
Func JamesScooter_End($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    JamesScooter_Reset()
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func JamesScooter_Update()
    If Not Scene_IsSchool() Then
        If $g_iJamesScooterState <> $JAMES_SCOOTER_STATE_HIDDEN Or $g_bJamesScooterHideTeacher Then
            JamesScooter_Reset()
        EndIf
        Return
    EndIf

    If $g_iJamesScooterState = $JAMES_SCOOTER_STATE_RIDING Then
        JamesScooter_AdvanceRide()
    EndIf

    JamesScooter_SmokeUpdate()
EndFunc

Func JamesScooter_AdvanceRide()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fJamesScooterK -= $JAMES_SCOOTER_SPEED_K * $fDt

    JamesScooter_EmitSmokeIfDue()
    JamesScooter_UpdateHop()

    If $g_fJamesScooterK <= $JAMES_SCOOTER_K_DESPAWN Then
        $g_iJamesScooterState = $JAMES_SCOOTER_STATE_HIDDEN
    EndIf
EndFunc

; --- Secousses du corps (meme automate que le hop du motard, cf. Moto.au3) ----

Func JamesScooter_ArmNextHop()
    $g_hJamesScooterHopTimer = TimerInit()
EndFunc

Func JamesScooter_UpdateHop()
    If $g_hJamesScooterHopActiveTimer <> 0 Then
        If TimerDiff($g_hJamesScooterHopActiveTimer) >= $JAMES_SCOOTER_HOP_DURATION_MS Then
            $g_hJamesScooterHopActiveTimer = 0
            JamesScooter_ArmNextHop()
        EndIf
        Return
    EndIf

    If $g_hJamesScooterHopTimer = 0 Then
        JamesScooter_ArmNextHop()
        Return
    EndIf
    If TimerDiff($g_hJamesScooterHopTimer) >= $JAMES_SCOOTER_HOP_INTERVAL_MS Then
        $g_hJamesScooterHopActiveTimer = TimerInit()
    EndIf
EndFunc

; Decalage vertical courant du corps du fait du saut (0 = au sol).
Func JamesScooter_GetHopOffsetY()
    If $g_hJamesScooterHopActiveTimer = 0 Then
        Return 0
    EndIf
    Return -$JAMES_SCOOTER_HOP_HEIGHT_PX
EndFunc

; Position de reference lineaire sur l'axe, a la position courante $g_fJamesScooterK :
; porte l'ombre, les roues, le corps et le point d'emission de fumee.
Func JamesScooter_GetBasePosition(ByRef $fBaseX, ByRef $fBaseY)
    Local $fLineX = 0
    Local $fLineY = 0
    StreetActor_GetLineOrigin($fLineX, $fLineY, $JAMES_SCOOTER_LINE_OFFSET_X, $JAMES_SCOOTER_LINE_OFFSET_Y)
    $fBaseX = $fLineX + ($g_fJamesScooterK * $JAMES_SCOOTER_AXIS_DX)
    $fBaseY = $fLineY + ($g_fJamesScooterK * $JAMES_SCOOTER_AXIS_DY)
EndFunc

; ============================================================================
; Fumee d'echappement
; ============================================================================

Func JamesScooter_ArmNextSmokeEmit()
    $g_hJamesScooterSmokeEmitTimer = TimerInit()
    $g_iJamesScooterSmokeEmitDelayMs = Random($JAMES_SCOOTER_SMOKE_EMIT_INTERVAL_MIN_MS, $JAMES_SCOOTER_SMOKE_EMIT_INTERVAL_MAX_MS, 1)
EndFunc

Func JamesScooter_EmitSmokeIfDue()
    If $g_hJamesScooterSmokeEmitTimer = 0 Then
        JamesScooter_ArmNextSmokeEmit()
        Return
    EndIf
    If TimerDiff($g_hJamesScooterSmokeEmitTimer) < $g_iJamesScooterSmokeEmitDelayMs Then
        Return
    EndIf
    JamesScooter_ArmNextSmokeEmit()

    Local $fBaseX = 0
    Local $fBaseY = 0
    JamesScooter_GetBasePosition($fBaseX, $fBaseY)

    Local $iJitterX = Random(-$JAMES_SCOOTER_SMOKE_EMIT_JITTER_PX, $JAMES_SCOOTER_SMOKE_EMIT_JITTER_PX, 1)
    Local $iJitterY = Random(-$JAMES_SCOOTER_SMOKE_EMIT_JITTER_PX, $JAMES_SCOOTER_SMOKE_EMIT_JITTER_PX, 1)
    JamesScooter_SpawnSmokePuff($fBaseX + $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_X + $iJitterX, $fBaseY + $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_Y + $iJitterY)
EndFunc

Func JamesScooter_SpawnSmokePuff($fWorldX, $fWorldY)
    JamesScooter_EnsureSmokeBitmaps()
    Local $iBase = UBound($g_aJamesScooterSmoke)
    ReDim $g_aJamesScooterSmoke[$iBase + 1][4]
    $g_aJamesScooterSmoke[$iBase][0] = $fWorldX
    $g_aJamesScooterSmoke[$iBase][1] = $fWorldY
    $g_aJamesScooterSmoke[$iBase][2] = 0
    $g_aJamesScooterSmoke[$iBase][3] = Random(0, $JAMES_SCOOTER_SMOKE_TEXTURE_COUNT - 1, 1)
EndFunc

; Vieillit les nuages et retire ceux en fin de vie. Independant de l'etat du
; scooter : un nuage deja cree continue de vivre meme apres son depart.
Func JamesScooter_SmokeUpdate()
    Local $iCount = UBound($g_aJamesScooterSmoke)
    If $iCount = 0 Then
        Return
    EndIf

    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fAge = $g_aJamesScooterSmoke[$i][2] + $fDt
        If $fAge >= $JAMES_SCOOTER_SMOKE_LIFE_MS Then
            ContinueLoop
        EndIf
        $g_aJamesScooterSmoke[$i][2] = $fAge
        If $iWrite <> $i Then
            For $j = 0 To 3
                $g_aJamesScooterSmoke[$iWrite][$j] = $g_aJamesScooterSmoke[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aJamesScooterSmoke[$iWrite][4]
EndFunc

; Construit une fois pour toutes les textures de fumee (teinte grise, reutilise
; le peintre generique Smoke_PaintPuffTexture, cf. RenderEffects.au3).
Func JamesScooter_EnsureSmokeBitmaps()
    If UBound($g_ahJamesScooterSmokeBitmaps) > 0 Then Return
    Local $iCount = $JAMES_SCOOTER_SMOKE_TEXTURE_COUNT
    Local $iSize = $JAMES_SCOOTER_SMOKE_TEXTURE_SIZE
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
        Smoke_PaintPuffTexture($hGfx, $iSize, Particles_VarySmokeTint($JAMES_SCOOTER_SMOKE_COLOR_RGB, $JAMES_SCOOTER_SMOKE_COLOR_VARIATION))
        _GDIPlus_GraphicsDispose($hGfx)
        $ahBitmaps[$iBuilt] = $hBmp
        $iBuilt += 1
    Next
    If $iBuilt = 0 Then Return
    If $iBuilt < $iCount Then ReDim $ahBitmaps[$iBuilt]
    $g_ahJamesScooterSmokeBitmaps = $ahBitmaps
    Render_RegisterDisposer("JamesScooter_DisposeSmokeBitmaps")
EndFunc

Func JamesScooter_DisposeSmokeBitmaps()
    For $i = 0 To UBound($g_ahJamesScooterSmokeBitmaps) - 1
        If $g_ahJamesScooterSmokeBitmaps[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_ahJamesScooterSmokeBitmaps[$i])
            $g_ahJamesScooterSmokeBitmaps[$i] = 0
        EndIf
    Next
    Local $aEmpty[0]
    $g_ahJamesScooterSmokeBitmaps = $aEmpty
EndFunc

; Dessine les nuages actifs (positions MONDE -> ecran ici pour suivre la camera).
Func JamesScooter_DrawSmokeToGraphics($hGraphics)
    Local $iTexCount = UBound($g_ahJamesScooterSmokeBitmaps)
    If $iTexCount = 0 Then
        Return
    EndIf

    Local $iBaseSize = Render_ScaledOffset($JAMES_SCOOTER_SMOKE_PUFF_SIZE)
    If $iBaseSize < 2 Then $iBaseSize = 2

    For $i = 0 To UBound($g_aJamesScooterSmoke) - 1
        Local $fT = $g_aJamesScooterSmoke[$i][2] / $JAMES_SCOOTER_SMOKE_LIFE_MS
        If $fT < 0 Then
            $fT = 0
        ElseIf $fT > 1 Then
            $fT = 1
        EndIf
        Local $fEaseIn = $fT * $fT

        Local $fWorldY = $g_aJamesScooterSmoke[$i][1] - ($JAMES_SCOOTER_SMOKE_RISE_PX * $fEaseIn)
        Local $iScreenX = Render_WorldToScreenX($g_aJamesScooterSmoke[$i][0])
        Local $iScreenY = Render_WorldToScreenY($fWorldY)

        Local $fVis = 1 - $fEaseIn
        If $fVis <= 0 Then
            ContinueLoop
        EndIf

        Local $iVariant = Mod($g_aJamesScooterSmoke[$i][3], $iTexCount)
        Local $hBmp = $g_ahJamesScooterSmokeBitmaps[$iVariant]
        Local $iDstX = $iScreenX - Int($iBaseSize / 2)
        Local $iDstY = $iScreenY - Int($iBaseSize / 2)

        If $fVis >= 0.995 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBmp, $iDstX, $iDstY, $iBaseSize, $iBaseSize)
        Else
            ; Handle partage (issue #737), ne pas disposer.
            Local $hAttr = Render_ApplyFadeImageAttributes($fVis)
            If $hAttr <> 0 Then
                _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBmp, 0, 0, $JAMES_SCOOTER_SMOKE_TEXTURE_SIZE, $JAMES_SCOOTER_SMOKE_TEXTURE_SIZE, $iDstX, $iDstY, $iBaseSize, $iBaseSize, $hAttr)
            Else
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBmp, $iDstX, $iDstY, $iBaseSize, $iBaseSize)
            EndIf
        EndIf
    Next
EndFunc

; ============================================================================
; Rendu (couche foreground de la rue, cf. Render_DrawScene -- meme couche que
; le motard d'ambiance)
; ============================================================================

Func JamesScooter_DrawToGraphics($hGraphics)
    If $g_iJamesScooterState <> $JAMES_SCOOTER_STATE_RIDING Then
        JamesScooter_DrawSmokeToGraphics($hGraphics)
        Return
    EndIf

    Local $fBaseX = 0
    Local $fBaseY = 0
    JamesScooter_GetBasePosition($fBaseX, $fBaseY)

    ; Ombre au sol et roues : trajectoire strictement lineaire. Corps : meme
    ; trajectoire + secousses (affiche plus haut pendant un saut).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_JAMES_SCOOTER_SHADOW, $fBaseX + $JAMES_SCOOTER_SHADOW_OFFSET_X, $fBaseY + $JAMES_SCOOTER_SHADOW_OFFSET_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_JAMES_SCOOTER_ROUES, $fBaseX + $JAMES_SCOOTER_ROUES_OFFSET_X, $fBaseY + $JAMES_SCOOTER_ROUES_OFFSET_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_JAMES_SCOOTER, $fBaseX + $JAMES_SCOOTER_BODY_OFFSET_X, $fBaseY + $JAMES_SCOOTER_BODY_OFFSET_Y + JamesScooter_GetHopOffsetY())

    JamesScooter_DrawSmokeToGraphics($hGraphics)
EndFunc
