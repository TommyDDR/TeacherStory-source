#include-once
#include <GDIPlus.au3>

; ============================================================================
; JamesScooter.au3 -- Arrivee de James en scooter a l'intro de cours (issue
; #701). Arrivee du matin de la cinematique d'arrivee (School_BuildArrivalCutscene,
; RoomCutscenes.au3) : comme dans l'original, James arrive en scooter au premier
; cours de la journee, jamais l'apres-midi (issue #1199).
;
; Reprend la trajectoire lineaire iso-axe et le systeme de fumee du motard
; d'ambiance (Moto.au3, issue #676), avec deux differences : la teinte de la
; fumee (emetteur $STREET_SMOKE_JAMES_SCOOTER, cf. StreetSmoke.au3) et les
; sprites propres a James (ombre separee + roues + corps 1 frame). Passage
; UNIQUE, declenche par la cinematique (JamesScooter_ArrivalBegin, step
; TCS_CALL) et non par une cadence aleatoire comme le motard.
;
; Pendant le passage, le sprite pieton de James est masque (JamesScooter_IsTeacherHidden
; -> Render_DrawTeacher retourne tot) ; il reapparait a la porte comme dans
; l'intro classique une fois le scooter reparti (JamesScooter_End).
; ============================================================================

; SFX du scooter (moteur) et radio de l'arrivee du matin (issue #707). L'original
; lance la radio des le debut de la cinematique (radio.playOnChannel, volume 1)
; et le moteur au depart du scooter (engine.play(0.35, 1)) ; la radio s'eteint en
; fondu apres le passage (radio.tweenVolume(0, 2000), issue #1199). Au depart
; du scooter, moteur et radio glissent vers la gauche le temps du passage
; (tweenPanning(-0.2, 3000), Manager.hx l. 1096-1097, issue #1221).
Global Const $JAMES_SCOOTER_SFX = "assets/sounds/sfx/62__SFX_scooter.wav"
Global Const $JAMES_SCOOTER_ARRIVAL_MUSIC_SFX = "assets/sounds/sfx/48__SFX_music_arrival.wav"
Global Const $JAMES_SCOOTER_ENGINE_VOLUME = 0.35
Global Const $JAMES_SCOOTER_ENGINE_PAN = 1
Global Const $JAMES_SCOOTER_PAN_TARGET = -0.2
Global Const $JAMES_SCOOTER_PAN_MS = 3000
Global Const $JAMES_SCOOTER_RADIO_FADE_MS = 2000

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
; long de l'axe (unites k / ms). Le passage dure 3000 ms comme dans l'original
; (tw.create(scooter, "x"/"y", ..., TLinear, 3000), issue #1199) : la vitesse en
; decoule. La cinematique attend sa fin (JamesScooter_IsPassFinished).
Global Const $JAMES_SCOOTER_K_SPAWN = $STREET_ACTOR_K_SPAWN
Global Const $JAMES_SCOOTER_TRAVEL_K_DISTANCE = 220
Global Const $JAMES_SCOOTER_K_DESPAWN = $JAMES_SCOOTER_K_SPAWN - $JAMES_SCOOTER_TRAVEL_K_DISTANCE
Global Const $JAMES_SCOOTER_PASS_MS = 3000
; Vitesse en px monde / s (echelle unique, issue #992) qui couvre le trajet en
; $JAMES_SCOOTER_PASS_MS.
Global Const $JAMES_SCOOTER_PASS_PX_PER_SEC = $JAMES_SCOOTER_TRAVEL_K_DISTANCE * $AXIS_PX_PER_K * 1000 / $JAMES_SCOOTER_PASS_MS
Global Const $JAMES_SCOOTER_SPEED_K = Speed_ToAxisK($JAMES_SCOOTER_PASS_PX_PER_SEC)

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

; --- Fumee d'echappement (emetteur partage avec le motard, cf. StreetSmoke.au3 :
; teinte grise claire et cadence plus lache y sont reglees). Seul le point
; d'emission, relatif a la position courante sur l'axe, reste ici.
Global Const $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_X = 28
Global Const $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_Y = 20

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

; Secousses du corps : timer d'attente avant le prochain saut + timer du saut
; en cours (0 = pas de saut actif). Le delai est porte par une variable comme
; chez les autres acteurs (automate partage, cf. StreetActor_UpdateHop), meme
; s'il vaut ici toujours $JAMES_SCOOTER_HOP_INTERVAL_MS : cadence fixe.
Global $g_hJamesScooterHopTimer = 0
Global $g_iJamesScooterHopDelayMs = 0
Global $g_hJamesScooterHopActiveTimer = 0

; ============================================================================
; Cycle de vie
; ============================================================================

Func JamesScooter_Reset()
    ; Coupe la radio d'arrivee (filet de securite : normalement eteinte en fondu
    ; par la cinematique). Idempotent (no-op si elle ne joue pas).
    Sound_StopSfx($JAMES_SCOOTER_ARRIVAL_MUSIC_SFX)
    JamesScooter_StopRide()
EndFunc

; Le scooter quitte la scene (scooter.parent.removeChild) ; la radio continue.
Func JamesScooter_StopRide()
    $g_iJamesScooterState = $JAMES_SCOOTER_STATE_HIDDEN
    $g_fJamesScooterK = $JAMES_SCOOTER_K_SPAWN
    $g_bJamesScooterHideTeacher = False
    StreetSmoke_Clear($STREET_SMOKE_JAMES_SCOOTER)
    $g_hJamesScooterHopTimer = 0
    $g_hJamesScooterHopActiveTimer = 0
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

; radio.playOnChannel(MUSIC_CHANNEL, 1, 1) : au tout debut de l'arrivee du matin.
Func JamesScooter_StartRadio($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($JAMES_SCOOTER_ARRIVAL_MUSIC_SFX)
EndFunc

; radio.tweenVolume(0, 2000) : la radio s'eteint (puis s'arrete) en fondu.
Func JamesScooter_FadeOutRadio($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_FadeSfx($JAMES_SCOOTER_ARRIVAL_MUSIC_SFX, 0, $JAMES_SCOOTER_RADIO_FADE_MS)
EndFunc

; Demarre le passage du scooter + masque James + SFX. Appelee via TCS_CALL.
Func JamesScooter_ArrivalBegin($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iJamesScooterState = $JAMES_SCOOTER_STATE_RIDING
    $g_fJamesScooterK = $JAMES_SCOOTER_K_SPAWN
    $g_bJamesScooterHideTeacher = True
    $g_hJamesScooterHopActiveTimer = 0
    JamesScooter_ArmNextHop()
    StreetSmoke_Clear($STREET_SMOKE_JAMES_SCOOTER)
    StreetSmoke_ArmNextEmit($STREET_SMOKE_JAMES_SCOOTER)
    Sound_PlaySfxEx($JAMES_SCOOTER_SFX, $JAMES_SCOOTER_ENGINE_VOLUME, $JAMES_SCOOTER_ENGINE_PAN)
    Sound_PanSfx($JAMES_SCOOTER_SFX, $JAMES_SCOOTER_PAN_TARGET, $JAMES_SCOOTER_PAN_MS)
    Sound_PanSfx($JAMES_SCOOTER_ARRIVAL_MUSIC_SFX, $JAMES_SCOOTER_PAN_TARGET, $JAMES_SCOOTER_PAN_MS)
EndFunc

; Le scooter est-il sorti du champ ? Condition d'un step TCS_WAIT_CALL : la fin
; de son trajet (« end » du tween de l'original).
Func JamesScooter_IsPassFinished()
    ; Animations coupees (US #1075) : le passage du scooter n'est pas attendu.
    If Anim_IsDisabled() Then Return True
    Return ($g_iJamesScooterState <> $JAMES_SCOOTER_STATE_RIDING)
EndFunc

; Fin du passage : retire le scooter et re-affiche James (il rejoint la porte
; comme dans l'intro classique). La radio, elle, joue encore. Appelee via
; TCS_CALL apres le passage.
Func JamesScooter_End($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    JamesScooter_StopRide()
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

; Appelee uniquement en scene ecole (cf. le bloc Scene_IsSchool de Game_Update) :
; la remise au repos apres un depart de la classe en plein passage se fait a
; l'entree en cours suivante (School_BeginCourseArrival, issue #1021).
Func JamesScooter_Update()
    If $g_iJamesScooterState = $JAMES_SCOOTER_STATE_RIDING Then
        JamesScooter_AdvanceRide()
    EndIf
EndFunc

Func JamesScooter_AdvanceRide()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fJamesScooterK -= $JAMES_SCOOTER_SPEED_K * $fDt

    Local $fBaseX = 0
    Local $fBaseY = 0
    JamesScooter_GetBasePosition($fBaseX, $fBaseY)
    StreetSmoke_EmitIfDue($STREET_SMOKE_JAMES_SCOOTER, $fBaseX, $fBaseY, $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_X, $JAMES_SCOOTER_SMOKE_EMIT_OFFSET_Y)
    JamesScooter_UpdateHop()

    If $g_fJamesScooterK <= $JAMES_SCOOTER_K_DESPAWN Then
        $g_iJamesScooterState = $JAMES_SCOOTER_STATE_HIDDEN
    EndIf
EndFunc

; --- Secousses du corps (meme automate que le hop du motard, cf. Moto.au3) ----

Func JamesScooter_ArmNextHop()
    StreetActor_ArmTimer($g_hJamesScooterHopTimer, $g_iJamesScooterHopDelayMs, _
            $JAMES_SCOOTER_HOP_INTERVAL_MS, $JAMES_SCOOTER_HOP_INTERVAL_MS)
EndFunc

Func JamesScooter_UpdateHop()
    StreetActor_UpdateHop($g_hJamesScooterHopTimer, $g_iJamesScooterHopDelayMs, $g_hJamesScooterHopActiveTimer, _
            $JAMES_SCOOTER_HOP_DURATION_MS, $JAMES_SCOOTER_HOP_INTERVAL_MS, $JAMES_SCOOTER_HOP_INTERVAL_MS)
EndFunc

; Decalage vertical courant du corps du fait du saut (0 = au sol).
Func JamesScooter_GetHopOffsetY()
    Return StreetActor_GetHopOffsetY($g_hJamesScooterHopActiveTimer, $JAMES_SCOOTER_HOP_HEIGHT_PX)
EndFunc

; Position de reference lineaire sur l'axe, a la position courante $g_fJamesScooterK :
; porte l'ombre, les roues, le corps et le point d'emission de fumee.
Func JamesScooter_GetBasePosition(ByRef $fBaseX, ByRef $fBaseY)
    StreetActor_GetBasePosition($fBaseX, $fBaseY, $g_fJamesScooterK, $JAMES_SCOOTER_LINE_OFFSET_X, $JAMES_SCOOTER_LINE_OFFSET_Y, $JAMES_SCOOTER_AXIS_DX, $JAMES_SCOOTER_AXIS_DY)
EndFunc

; ============================================================================
; Rendu (couche foreground de la rue, cf. Render_DrawScene -- meme couche que
; le motard d'ambiance)
; ============================================================================

Func JamesScooter_DrawToGraphics($hGraphics)
    If $g_iJamesScooterState <> $JAMES_SCOOTER_STATE_RIDING Then
        StreetSmoke_DrawToGraphics($hGraphics, $STREET_SMOKE_JAMES_SCOOTER)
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

    StreetSmoke_DrawToGraphics($hGraphics, $STREET_SMOKE_JAMES_SCOOTER)
EndFunc
