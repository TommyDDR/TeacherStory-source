#include-once

; ============================================================================
; Bus.au3 -- Animation d'ambiance d'un bus dans la rue (issue #309).
;
; Le bus arrive d'en haut a droite, descend le long de l'axe isometrique de la
; rue (meme direction que les wall_street) jusqu'a l'arret de bus (abri.png),
; attend 3 secondes, puis repart tout droit et sort en bas a gauche.
;
; L'ombre et les roues suivent une trajectoire strictement lineaire ; seule la
; carrosserie ajoute des a-coups verticaux (cahots de la route).
;
; Le bus passe une seule fois par cours, declenche apres un delai aleatoire
; (30 a 60 s), ou immediatement via la touche B.
; ============================================================================

; --- Phases de l'automate ---
Global Enum _
    $BUS_PHASE_OFF = 0, _   ; inactif / deja passe pour ce cours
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
Global Const $BUS_SPEED_K = Speed_ToAxisK($SPEED_VEHICLE_SLOW)  ; vehicule lourd
Global Const $BUS_WAIT_MS = 3000    ; attente a l'arret

; Freinage a l'arrivee a l'abri, redemarrage au depart (issue #1130).
Global Const $BUS_BRAKE_SFX = "assets/sounds/sfx/87__SFX_busBrake.wav"
Global Const $BUS_START_SFX = "assets/sounds/sfx/102__SFX_busStart.wav"

Global Const $BUS_TRIGGER_MIN_MS = 30000
Global Const $BUS_TRIGGER_MAX_MS = 60000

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

; Arme un passage de bus pour le cours qui demarre : un seul passage, apres un
; delai aleatoire. Appele a chaque entree dans la scene ecole.
Func Bus_ResetForCourse()
    $g_iBusPhase = $BUS_PHASE_PENDING
    $g_fBusK = $BUS_K_SPAWN
    $g_fBusBumpPhase = 0.0
    $g_iBusTriggerDelayMs = Random($BUS_TRIGGER_MIN_MS, $BUS_TRIGGER_MAX_MS, 1)
    $g_hBusTriggerTimer = TimerInit()
    $g_hBusWaitTimer = 0
EndFunc

; Force un passage immediat (touche B), si aucun bus n'est deja en mouvement.
Func Bus_TriggerManualPass()
    If $g_iBusPhase = $BUS_PHASE_ARRIVING Or $g_iBusPhase = $BUS_PHASE_STOPPED _
            Or $g_iBusPhase = $BUS_PHASE_LEAVING Then
        Return
    EndIf
    Bus_StartPass()
EndFunc

Func Bus_StartPass()
    $g_iBusPhase = $BUS_PHASE_ARRIVING
    $g_fBusK = $BUS_K_SPAWN
    $g_fBusBumpPhase = 0.0
EndFunc

; Avance l'automate du bus. Appele chaque frame depuis Game_Update (ecole).
Func Bus_Update()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iBusPhase
        Case $BUS_PHASE_PENDING
            If TimerDiff($g_hBusTriggerTimer) >= $g_iBusTriggerDelayMs Then
                Bus_StartPass()
            EndIf

        Case $BUS_PHASE_ARRIVING
            $g_fBusK -= $BUS_SPEED_K * $fDt
            $g_fBusBumpPhase += $BUS_BUMP_SPEED * $fDt
            If $g_fBusK <= 0 Then
                $g_fBusK = 0
                $g_iBusPhase = $BUS_PHASE_STOPPED
                $g_hBusWaitTimer = TimerInit()
                Sound_PlaySfx($BUS_BRAKE_SFX)
            EndIf

        Case $BUS_PHASE_STOPPED
            ; A l'arret, la carrosserie continue de vibrer (moteur au ralenti).
            $g_fBusBumpPhase += $BUS_BUMP_SPEED * $fDt
            If TimerDiff($g_hBusWaitTimer) >= $BUS_WAIT_MS Then
                $g_iBusPhase = $BUS_PHASE_LEAVING
                Sound_PlaySfx($BUS_START_SFX)
            EndIf

        Case $BUS_PHASE_LEAVING
            $g_fBusK -= $BUS_SPEED_K * $fDt
            $g_fBusBumpPhase += $BUS_BUMP_SPEED * $fDt
            If $g_fBusK <= $BUS_K_DESPAWN Then
                $g_iBusPhase = $BUS_PHASE_OFF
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
    Local $fBumpY = $BUS_BUMP_AMPLITUDE * Sin($g_fBusBumpPhase)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BUS, $fBusX, $fBusY + $fBumpY)
EndFunc
