#include-once
#include <GDIPlus.au3>

; ============================================================================
; Vieux.au3 -- Animation d'ambiance d'un vieux monsieur qui traverse la rue
; (issue #680).
;
; Meme principe que le passant et son chien (PassantDog.au3, issue #662), le
; skateboarder (Skater.au3, issue #664), le voleur (Voleur.au3, issue #666) et
; le motard (Moto.au3, issue #676) : traversee en ligne droite le long de
; l'axe isometrique de la rue, du haut-droite vers le bas-gauche, sans arret,
; jusqu'a sortir entierement du cadre. Cadence d'apparition aleatoire : se
; repete toute la duree du cours, tant qu'on est en scene ecole.
;
; Contrairement au passant (corps fixe + feuille de pieds animee), c'est ici
; le corps entier (jambes + sac qui se balance) qui est anime sur une feuille
; de 3 frames ; la tete est un sprite unique, statique, pose par-dessus.
;
; Toutes les constantes de position ci-dessous sont volontairement isolees
; pour etre recalibrees a l'oeil sans toucher a la logique.
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : propre ligne, decalee de celles du passant (253) et du skateboarder (260)
; pour eviter que les acteurs de rue se superposent systematiquement.
Global Const $VIEUX_LINE_OFFSET_X = 21
Global Const $VIEUX_LINE_OFFSET_Y = 267

; Axe isometrique de la rue (identique aux autres acteurs) : k > 0 = vers le
; haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $VIEUX_AXIS_DX = 2
Global Const $VIEUX_AXIS_DY = -1

Global Const $VIEUX_K_SPAWN = $STREET_ACTOR_K_SPAWN                      ; k de depart, hors champ haut-droite
Global Const $VIEUX_TRAVEL_K_DISTANCE = $STREET_ACTOR_TRAVEL_K_DISTANCE   ; distance parcourue avant sortie
Global Const $VIEUX_K_DESPAWN = $VIEUX_K_SPAWN - $VIEUX_TRAVEL_K_DISTANCE ; k de fin, hors champ bas-gauche
Global Const $VIEUX_SPEED_K = 0.007     ; vitesse le long de l'axe (unites k / ms), pas de vieux monsieur

; --- Cadence d'apparition (comme les autres acteurs de rue) ------------------
Global Const $VIEUX_SPAWN_MIN_MS = 30000
Global Const $VIEUX_SPAWN_MAX_MS = 90000

; --- Offsets des sprites, relatifs a la position courante sur l'axe (coin de
; reference = coin haut-gauche du sprite du corps) ----------------------------
Global Const $VIEUX_BODY_OFFSET_X = 1
Global Const $VIEUX_BODY_OFFSET_Y = 1

Global Const $VIEUX_OMBRE_OFFSET_X = 0
Global Const $VIEUX_OMBRE_OFFSET_Y = 14

; Tete : posee au-dessus du corps, relative au meme coin de reference.
Global Const $VIEUX_TETE_OFFSET_X = 1
Global Const $VIEUX_TETE_OFFSET_Y = -10

; --- Corps : bande de 3 sprites 14x15 (jambes + sac qui se balance), jouee en
; boucle -----------------------------------------------------------------
Global Const $VIEUX_BODY_FRAME_W = 14
Global Const $VIEUX_BODY_FRAME_H = 15
Global Const $VIEUX_BODY_FRAME_COUNT = 3
Global Const $VIEUX_BODY_FRAME_MS = 220
Global Const $VIEUX_BODY_SHEET_PATH = "assets/images/anim_events/vieux/vieux-walk.png"

; --- Automate ----------------------------------------------------------------
Global Enum _
        $VIEUX_STATE_HIDDEN = 0, _
        $VIEUX_STATE_WALKING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iVieuxState = $VIEUX_STATE_HIDDEN
Global $g_fVieuxK = $VIEUX_K_SPAWN
Global $g_hVieuxSpawnTimer = 0
Global $g_iVieuxSpawnDelayMs = 0

Global $g_iVieuxBodyFrame = 0
Global $g_hVieuxBodyTimer = 0
Global $g_hVieuxBodySheet = 0

; ============================================================================
; Feuille de sprite du corps (chargement lazy + liberation enregistree)
; ============================================================================

Func Vieux_GetBodySheet()
    If $g_hVieuxBodySheet <> 0 Then
        Return $g_hVieuxBodySheet
    EndIf
    $g_hVieuxBodySheet = Render_LoadImage($VIEUX_BODY_SHEET_PATH)
    If $g_hVieuxBodySheet <> 0 Then
        Render_RegisterDisposer("Vieux_Dispose")
    EndIf
    Return $g_hVieuxBodySheet
EndFunc

Func Vieux_Dispose()
    If $g_hVieuxBodySheet <> 0 Then
        _GDIPlus_ImageDispose($g_hVieuxBodySheet)
        $g_hVieuxBodySheet = 0
    EndIf
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func Vieux_Reset()
    $g_iVieuxState = $VIEUX_STATE_HIDDEN
    Vieux_ArmSpawnTimer()
EndFunc

Func Vieux_ArmSpawnTimer()
    $g_hVieuxSpawnTimer = TimerInit()
    $g_iVieuxSpawnDelayMs = Random($VIEUX_SPAWN_MIN_MS, $VIEUX_SPAWN_MAX_MS, 1)
EndFunc

; Force un passage immediat (touche X), si aucun vieux n'est deja en cours.
Func Vieux_TriggerManualPass()
    If $g_iVieuxState = $VIEUX_STATE_WALKING Then
        Return
    EndIf
    Vieux_Spawn()
EndFunc

Func Vieux_Spawn()
    $g_iVieuxState = $VIEUX_STATE_WALKING
    $g_fVieuxK = $VIEUX_K_SPAWN

    $g_iVieuxBodyFrame = 0
    $g_hVieuxBodyTimer = TimerInit()
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Vieux_Update()
    If Not Scene_IsSchool() Then
        ; Hors ecole : on remet l'evenement au repos (rien de persiste) et on
        ; rearme la cadence pour le prochain passage en classe.
        If $g_iVieuxState <> $VIEUX_STATE_HIDDEN Or $g_hVieuxSpawnTimer = 0 Then
            Vieux_Reset()
        EndIf
        Return
    EndIf

    Switch $g_iVieuxState
        Case $VIEUX_STATE_HIDDEN
            If $g_hVieuxSpawnTimer = 0 Then
                Vieux_ArmSpawnTimer()
            ElseIf TimerDiff($g_hVieuxSpawnTimer) >= $g_iVieuxSpawnDelayMs Then
                Vieux_Spawn()
            EndIf

        Case $VIEUX_STATE_WALKING
            Vieux_AdvanceWalk()
            Vieux_UpdateBodyFrame()
    EndSwitch
EndFunc

Func Vieux_AdvanceWalk()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fVieuxK -= $VIEUX_SPEED_K * $fDt
    If $g_fVieuxK <= $VIEUX_K_DESPAWN Then
        $g_iVieuxState = $VIEUX_STATE_HIDDEN
        Vieux_ArmSpawnTimer()
    EndIf
EndFunc

Func Vieux_UpdateBodyFrame()
    If $g_hVieuxBodyTimer = 0 Then
        $g_hVieuxBodyTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hVieuxBodyTimer) < $VIEUX_BODY_FRAME_MS Then
        Return
    EndIf
    $g_hVieuxBodyTimer = TimerInit()
    $g_iVieuxBodyFrame = Mod($g_iVieuxBodyFrame + 1, $VIEUX_BODY_FRAME_COUNT)
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; les autres acteurs de rue)
; ============================================================================

Func Vieux_DrawToGraphics($hGraphics)
    If $g_iVieuxState <> $VIEUX_STATE_WALKING Then
        Return
    EndIf

    Local $fLineX = 0, $fLineY = 0
    StreetActor_GetLineOrigin($fLineX, $fLineY, $VIEUX_LINE_OFFSET_X, $VIEUX_LINE_OFFSET_Y)

    Local $fBaseX = $fLineX + ($g_fVieuxK * $VIEUX_AXIS_DX)
    Local $fBaseY = $fLineY + ($g_fVieuxK * $VIEUX_AXIS_DY)

    ; Ombre au sol (reutilise l'ombre generique du passant : aucun sprite
    ; dedie fourni pour le vieux).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PASSANT_OMBRE, $fBaseX + $VIEUX_OMBRE_OFFSET_X, $fBaseY + $VIEUX_OMBRE_OFFSET_Y)

    ; Corps (cycle de marche), puis tete statique par-dessus.
    Vieux_DrawBody($hGraphics, $fBaseX + $VIEUX_BODY_OFFSET_X, $fBaseY + $VIEUX_BODY_OFFSET_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_VIEUX_TETE, $fBaseX + $VIEUX_TETE_OFFSET_X, $fBaseY + $VIEUX_TETE_OFFSET_Y)
EndFunc

Func Vieux_DrawBody($hGraphics, $fWorldX, $fWorldY)
    Local $hSheet = Vieux_GetBodySheet()
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($fWorldX)
    Local $iScreenY = Render_WorldToScreenY($fWorldY)
    Local $iDstW = Render_ScaledSize($VIEUX_BODY_FRAME_W)
    Local $iDstH = Render_ScaledSize($VIEUX_BODY_FRAME_H)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $g_iVieuxBodyFrame * $VIEUX_BODY_FRAME_W, 0, _
            $VIEUX_BODY_FRAME_W, $VIEUX_BODY_FRAME_H, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc
