#include-once

; ============================================================================
; Bus.au3 -- Animation d'ambiance d'un bus dans la rue (issue #309, US #1166).
;
; Le bus arrive d'en haut a droite, descend le long de l'axe isometrique de la
; rue (meme direction que les wall_street) jusqu'a l'arret de bus (abri.png),
; s'arrete, puis repart tout droit et sort en bas a gauche.
;
; L'ombre et les roues suivent une trajectoire strictement lineaire ; seule la
; carrosserie ajoute des a-coups verticaux (cahots de la route).
;
; Vitesses de l'original (iso/Bus.hx, regles dans StreetRules.au3), cadence
; commune des passants (issue #1177) : passages repetes pendant tout le cours, le
; premier 45 a 90 s apres l'arrivee en classe, puis 45 a 90 s apres chaque
; passage, jamais plus de 3 passants a la fois ; arrivee a 0.13 case par image
; avec une montee en vitesse lente (0.03), arret, depart a 0.25. Le bus attend
; que la moto ait fini son passage. Notre rue est plus longue que le trajet de
; l'original (9 cases) : les freins se calent sur la distance qui reste jusqu'a
; l'arret, et l'arret dure ce que l'original laissait avant son depart a 5 s.
; Touche B : passage immediat.
; ============================================================================

; --- Phases de l'automate ---
Global Enum _
    $BUS_PHASE_OFF = 0, _   ; inactif
    $BUS_PHASE_PENDING, _   ; timer de declenchement arme
    $BUS_PHASE_ARRIVING, _  ; arrive vers l'arret
    $BUS_PHASE_STOPPED, _   ; arrete a l'abri (attente)
    $BUS_PHASE_LEAVING      ; repart et sort de l'ecran

; --- Reglages (calibrables) ---
; Position d'arret = coin haut-gauche de la carrosserie quand le bus est a
; l'arret, exprimee en offset monde par rapport a la salle 3 (meme base que
; l'abri, dessine a room3 +324 / +70).
Global Const $BUS_STOP_OFFSET_X = 331
Global Const $BUS_STOP_OFFSET_Y = 59

; Axe isometrique de la rue : pour un parametre k (unites monde le long de
; l'axe), deplacement monde = (k * DX, k * DY). k > 0 = vers le haut-droite
; (point d'apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $BUS_AXIS_DX = 2
Global Const $BUS_AXIS_DY = -1

Global Const $BUS_K_SPAWN = 220     ; k de depart (hors champ, haut-droite)
Global Const $BUS_K_DESPAWN = -140  ; k de fin (hors champ, bas-gauche)
Global Const $BUS_ARRIVE_SPEED_K = Speed_ToAxisK(StreetRules_CasesPerFrameToPxPerSec($STREET_BUS_ARRIVE_SPEED))
Global Const $BUS_LEAVE_SPEED_K = Speed_ToAxisK(StreetRules_CasesPerFrameToPxPerSec($STREET_BUS_LEAVE_SPEED))
; Premier frein : a cette distance de l'arret (en k), celle qui restait a
; l'original 2 s apres son depart.
Global Const $BUS_BRAKE1_K = StreetRules_BusBrake1RemainingCases() * $STREET_CASE_PX / $AXIS_PX_PER_K

; Freinage a l'approche de l'abri, redemarrage au depart (issue #1130).
Global Const $BUS_BRAKE_SFX = "assets/sounds/sfx/87__SFX_busBrake.wav"
Global Const $BUS_START_SFX = "assets/sounds/sfx/102__SFX_busStart.wav"

; A-coups verticaux de la carrosserie (uniquement en mouvement).
; Cahots secs : faible amplitude, frequence elevee.
Global Const $BUS_BUMP_AMPLITUDE = 1.05     ; amplitude (unites monde)
Global Const $BUS_BUMP_SPEED = 0.03        ; vitesse de phase (rad / ms)

; Offsets relatifs des 3 sprites par rapport au coin haut-gauche de la
; carrosserie (calibres a partir de la composition des 3 PNG).
Global Const $BUS_OMBRE_OFFSET_X = -4
Global Const $BUS_OMBRE_OFFSET_Y = 45
Global Const $BUS_ROUES_OFFSET_X = 63
Global Const $BUS_ROUES_OFFSET_Y = 60

; --- Etat runtime ---
Global $g_iBusPhase = $BUS_PHASE_OFF
Global $g_fBusK = $BUS_K_SPAWN
Global $g_fBusBumpPhase = 0.0
Global $g_hBusTriggerTimer = 0
Global $g_iBusTriggerDelayMs = 0
Global $g_hBusWaitTimer = 0
Global $g_fBusAccelMul = 0.0
Global $g_bBusBrake1Played = False
Global $g_bBusBrake2Played = False

; Entree en classe : premier passage 45 a 90 s plus tard.
Func Bus_ResetForCourse()
    $g_fBusK = $BUS_K_SPAWN
    $g_fBusBumpPhase = 0.0
    $g_hBusWaitTimer = 0
    Bus_ArmNextPass()
EndFunc

Func Bus_ArmNextPass()
    $g_iBusPhase = $BUS_PHASE_PENDING
    $g_iBusTriggerDelayMs = StreetRules_PassDelayMs(Random())
    $g_hBusTriggerTimer = TimerInit()
EndFunc

; Vrai pendant un passage (la moto attend qu'il soit fini).
Func Bus_IsRunning()
    Switch $g_iBusPhase
        Case $BUS_PHASE_ARRIVING, $BUS_PHASE_STOPPED, $BUS_PHASE_LEAVING
            Return True
    EndSwitch
    Return False
EndFunc

; Force un passage immediat (touche B), si aucun bus n'est deja en mouvement.
Func Bus_TriggerManualPass()
    If Bus_IsRunning() Then
        Return
    EndIf
    Bus_StartPass()
EndFunc

Func Bus_StartPass()
    $g_iBusPhase = $BUS_PHASE_ARRIVING
    $g_fBusK = $BUS_K_SPAWN
    $g_fBusBumpPhase = 0.0
    $g_fBusAccelMul = 0.0
    $g_bBusBrake1Played = False
    $g_bBusBrake2Played = False
EndFunc

; Avance de la frame a la vitesse $fSpeedK, depart arrete (accel 0.03).
Func Bus_Advance($fSpeedK, $fDt)
    $g_fBusAccelMul = StreetRules_AccelMul($g_fBusAccelMul, $STREET_VEHICLE_ACCEL, $fDt * $STREET_FPS / 1000)
    $g_fBusK -= $fSpeedK * $g_fBusAccelMul * $fDt
    $g_fBusBumpPhase += $BUS_BUMP_SPEED * $fDt
EndFunc

; Avance l'automate du bus. Appele chaque frame depuis Game_Update (ecole).
Func Bus_Update()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iBusPhase
        Case $BUS_PHASE_PENDING
            If TimerDiff($g_hBusTriggerTimer) >= $g_iBusTriggerDelayMs _
                    And StreetRules_CanStartBus(StreetActor_IsMotoRunning()) _
                    And StreetActor_HasPasserSlot() Then
                Bus_StartPass()
            EndIf

        Case $BUS_PHASE_ARRIVING
            Bus_Advance($BUS_ARRIVE_SPEED_K, $fDt)
            If Not $g_bBusBrake1Played And $g_fBusK <= $BUS_BRAKE1_K Then
                $g_bBusBrake1Played = True
                Sound_PlaySfxEx($BUS_BRAKE_SFX, $STREET_BUS_BRAKE1_VOLUME, $STREET_BUS_PAN)
            EndIf
            If $g_fBusK <= 0 Then
                $g_fBusK = 0
                $g_iBusPhase = $BUS_PHASE_STOPPED
                $g_hBusWaitTimer = TimerInit()
            EndIf

        Case $BUS_PHASE_STOPPED
            ; A l'arret, la carrosserie continue de vibrer (moteur au ralenti).
            $g_fBusBumpPhase += $BUS_BUMP_SPEED * $fDt
            Local $fStopped = TimerDiff($g_hBusWaitTimer)
            If Not $g_bBusBrake2Played And $fStopped >= StreetRules_BusBrake2AtStopMs() Then
                $g_bBusBrake2Played = True
                Sound_PlaySfxEx($BUS_BRAKE_SFX, $STREET_BUS_BRAKE2_VOLUME, $STREET_BUS_PAN)
            EndIf
            If $fStopped >= StreetRules_BusStopHoldMs() Then
                $g_iBusPhase = $BUS_PHASE_LEAVING
                $g_fBusAccelMul = 0.0
                Sound_PlaySfxEx($BUS_START_SFX, $STREET_BUS_START_VOLUME, $STREET_BUS_PAN)
                Sound_PanSfx($BUS_START_SFX, $STREET_BUS_START_PAN_TARGET, $STREET_BUS_START_PAN_MS)
            EndIf

        Case $BUS_PHASE_LEAVING
            Bus_Advance($BUS_LEAVE_SPEED_K, $fDt)
            If $g_fBusK <= $BUS_K_DESPAWN Then
                Bus_ArmNextPass()
            EndIf
    EndSwitch
EndFunc

; Dessine le bus (ombre -> roues -> carrosserie) dans la rue, par-dessus le
; decor exterieur (donc devant l'abri). Ne dessine rien hors animation.
Func Bus_DrawToGraphics($hGraphics)
    If $g_iBusPhase <> $BUS_PHASE_ARRIVING And $g_iBusPhase <> $BUS_PHASE_STOPPED _
            And $g_iBusPhase <> $BUS_PHASE_LEAVING Then
        Return
    EndIf

    Local $iStopX = Int($g_tScene[$SCENE_ROOM_3_X]) + $BUS_STOP_OFFSET_X
    Local $iStopY = Int($g_tScene[$SCENE_ROOM_3_Y]) + $BUS_STOP_OFFSET_Y

    ; Position (coin haut-gauche) de la carrosserie le long de l'axe iso.
    Local $fBusX = $iStopX + ($g_fBusK * $BUS_AXIS_DX)
    Local $fBusY = $iStopY + ($g_fBusK * $BUS_AXIS_DY)

    ; Ombre et roues : trajectoire strictement lineaire (aucun a-coup).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BUS_OMBRE, $fBusX + $BUS_OMBRE_OFFSET_X, $fBusY + $BUS_OMBRE_OFFSET_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BUS_ROUES, $fBusX + $BUS_ROUES_OFFSET_X, $fBusY + $BUS_ROUES_OFFSET_Y)

    ; Carrosserie : trajectoire lineaire + a-coups verticaux. Les cahots
    ; continuent a l'arret (vibration moteur) ; seules ombre/roues restent fixes.
    ; iso.Bus : `if( Const.LOWQ ) mc.stop()` -- carrosserie figee (issue #1297).
    Local $fBumpY = 0
    If Not Quality_IsLow() Then $fBumpY = $BUS_BUMP_AMPLITUDE * Sin($g_fBusBumpPhase)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BUS, $fBusX, $fBusY + $fBumpY)
EndFunc
