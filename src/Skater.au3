#include-once

; ============================================================================
; Skater.au3 -- Animation d'ambiance d'un skateboarder passant dans la rue
; (issue #664).
;
; Meme principe que le passant et son chien (PassantDog.au3, issue #662) et le
; bus (Bus.au3, issue #309) : traversee en ligne droite le long de l'axe
; isometrique de la rue, du haut-droite vers le bas-gauche, sans arret,
; jusqu'a sortir entierement du cadre. Cadence d'apparition aleatoire, se
; repete toute la duree du cours, tant qu'on est en scene ecole.
;
; Contrairement au passant, c'est un sprite unique et fixe (pas de feuille de
; pieds a animer) : l'automate se limite donc a HIDDEN / WALKING. L'ombre suit
; une trajectoire strictement lineaire (aucun a-coup) ; seul le corps, dessine
; par-dessus, saute occasionnellement d'1 px (petit a-coup de planche).
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : propre ligne, legerement decalee de celle du passant (meme trottoir, pas
; beaucoup de marge) pour eviter que les deux se superposent systematiquement.
; Recalculee sur la salle reellement affichee au lieu d'etre figee sur la
; salle 3.
Global Const $SKATER_LINE_OFFSET_X = 21
Global Const $SKATER_LINE_OFFSET_Y = 260

; Axe isometrique de la rue (identique au passant et au bus) : k > 0 = vers le
; haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $SKATER_AXIS_DX = 2
Global Const $SKATER_AXIS_DY = -1

Global Const $SKATER_K_SPAWN = $STREET_ACTOR_K_SPAWN                      ; k de depart, hors champ haut-droite
Global Const $SKATER_TRAVEL_K_DISTANCE = $STREET_ACTOR_TRAVEL_K_DISTANCE  ; distance parcourue avant sortie
Global Const $SKATER_K_DESPAWN = $SKATER_K_SPAWN - $SKATER_TRAVEL_K_DISTANCE ; k de fin, hors champ bas-gauche
Global Const $SKATER_SPEED_K = 0.025    ; vitesse le long de l'axe (unites k / ms), plus rapide que le passant a pied

; --- Cadence d'apparition (comme PassantDog / CorridorProf) -----------------
Global Const $SKATER_SPAWN_MIN_MS = 30000
Global Const $SKATER_SPAWN_MAX_MS = 90000

; --- Offsets des sprites, relatifs a la position courante sur l'axe (a
; recalibrer a l'oeil) -------------------------------------------------------
Global Const $SKATER_BODY_OFFSET_X = 0
Global Const $SKATER_BODY_OFFSET_Y = 0

Global Const $SKATER_OMBRE_OFFSET_X = 0
Global Const $SKATER_OMBRE_OFFSET_Y = 19

; --- Saut occasionnel du corps (planche qui accroche un pave, issue #664) ---
; A intervalles aleatoires, le corps saute de SKATER_HOP_HEIGHT_PX pendant
; SKATER_HOP_DURATION_MS puis retombe -- l'ombre, elle, ne bouge jamais.
Global Const $SKATER_HOP_HEIGHT_PX = 1
Global Const $SKATER_HOP_DURATION_MS = 100
Global Const $SKATER_HOP_MIN_MS = 250
Global Const $SKATER_HOP_MAX_MS = 750

; --- Automate ----------------------------------------------------------------
Global Enum _
        $SKATER_STATE_HIDDEN = 0, _
        $SKATER_STATE_WALKING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iSkaterState = $SKATER_STATE_HIDDEN
Global $g_fSkaterK = $SKATER_K_SPAWN
Global $g_hSkaterSpawnTimer = 0
Global $g_iSkaterSpawnDelayMs = 0

Global $g_hSkaterHopTimer = 0
Global $g_iSkaterHopDelayMs = 0
Global $g_hSkaterHopActiveTimer = 0

; ============================================================================
; Cycle de vie
; ============================================================================

Func Skater_Reset()
    $g_iSkaterState = $SKATER_STATE_HIDDEN
    Skater_ArmSpawnTimer()
EndFunc

Func Skater_ArmSpawnTimer()
    $g_hSkaterSpawnTimer = TimerInit()
    $g_iSkaterSpawnDelayMs = Random($SKATER_SPAWN_MIN_MS, $SKATER_SPAWN_MAX_MS, 1)
EndFunc

; Force un passage immediat (touche K), si aucun skateboarder n'est deja en cours.
Func Skater_TriggerManualPass()
    If $g_iSkaterState = $SKATER_STATE_WALKING Then
        Return
    EndIf
    Skater_Spawn()
EndFunc

Func Skater_Spawn()
    $g_iSkaterState = $SKATER_STATE_WALKING
    $g_fSkaterK = $SKATER_K_SPAWN
    $g_hSkaterHopActiveTimer = 0
    Skater_ArmNextHop()
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Skater_Update()
    If Not Scene_IsSchool() Then
        ; Hors ecole : on remet l'evenement au repos (rien de persiste) et on
        ; rearme la cadence pour le prochain passage en classe.
        If $g_iSkaterState <> $SKATER_STATE_HIDDEN Or $g_hSkaterSpawnTimer = 0 Then
            Skater_Reset()
        EndIf
        Return
    EndIf

    Switch $g_iSkaterState
        Case $SKATER_STATE_HIDDEN
            If $g_hSkaterSpawnTimer = 0 Then
                Skater_ArmSpawnTimer()
            ElseIf TimerDiff($g_hSkaterSpawnTimer) >= $g_iSkaterSpawnDelayMs Then
                Skater_Spawn()
            EndIf

        Case $SKATER_STATE_WALKING
            Skater_AdvanceWalk()
            Skater_UpdateHop()
    EndSwitch
EndFunc

Func Skater_AdvanceWalk()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fSkaterK -= $SKATER_SPEED_K * $fDt
    If $g_fSkaterK <= $SKATER_K_DESPAWN Then
        $g_iSkaterState = $SKATER_STATE_HIDDEN
        Skater_ArmSpawnTimer()
    EndIf
EndFunc

; Tire le delai avant le prochain saut du corps.
Func Skater_ArmNextHop()
    $g_hSkaterHopTimer = TimerInit()
    $g_iSkaterHopDelayMs = Random($SKATER_HOP_MIN_MS, $SKATER_HOP_MAX_MS, 1)
EndFunc

Func Skater_UpdateHop()
    If $g_hSkaterHopActiveTimer <> 0 Then
        If TimerDiff($g_hSkaterHopActiveTimer) >= $SKATER_HOP_DURATION_MS Then
            $g_hSkaterHopActiveTimer = 0
            Skater_ArmNextHop()
        EndIf
        Return
    EndIf

    If $g_hSkaterHopTimer = 0 Then
        Skater_ArmNextHop()
        Return
    EndIf
    If TimerDiff($g_hSkaterHopTimer) >= $g_iSkaterHopDelayMs Then
        $g_hSkaterHopActiveTimer = TimerInit()
    EndIf
EndFunc

; Decalage vertical courant du corps du fait du saut (0 si pas en cours de saut).
Func Skater_GetHopOffsetY()
    If $g_hSkaterHopActiveTimer = 0 Then
        Return 0
    EndIf
    Return -$SKATER_HOP_HEIGHT_PX
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; le bus et le passant, avant les entites de la classe)
; ============================================================================

Func Skater_DrawToGraphics($hGraphics)
    If $g_iSkaterState <> $SKATER_STATE_WALKING Then
        Return
    EndIf

    Local $fLineX = 0, $fLineY = 0
    StreetActor_GetLineOrigin($fLineX, $fLineY, $SKATER_LINE_OFFSET_X, $SKATER_LINE_OFFSET_Y)

    ; Position de reference strictement lineaire (aucun saut) : c'est elle qui
    ; porte l'ombre au sol.
    Local $fBaseX = $fLineX + ($g_fSkaterK * $SKATER_AXIS_DX)
    Local $fBaseY = $fLineY + ($g_fSkaterK * $SKATER_AXIS_DY)

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKATER_OMBRE, $fBaseX + $SKATER_OMBRE_OFFSET_X, $fBaseY + $SKATER_OMBRE_OFFSET_Y)

    ; Corps : meme trajectoire + saut occasionnel d'1 px, dessine par-dessus l'ombre.
    Local $fHopOffsetY = Skater_GetHopOffsetY()
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKATER, $fBaseX + $SKATER_BODY_OFFSET_X, $fBaseY + $SKATER_BODY_OFFSET_Y + $fHopOffsetY)
EndFunc
