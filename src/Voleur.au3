#include-once
#include <GDIPlus.au3>

; ============================================================================
; Voleur.au3 -- Animation d'ambiance d'un voleur qui traverse la rue en
; courant (issue #666).
;
; Meme principe que le passant et son chien (PassantDog.au3, issue #662) et le
; skateboarder (Skater.au3, issue #664) : meme trajectoire isometrique que le
; passant, du haut-droite vers le bas-gauche, sans arret, jusqu'a sortir
; entierement du cadre. Cadence d'apparition aleatoire, se repete toute la
; duree du cours, tant qu'on est en scene ecole.
;
; Corps et tete sont deux feuilles de 3 sprites jouees en boucle (la tete plus
; lentement que le corps). L'ombre suit une trajectoire strictement lineaire
; (aucun a-coup), alors que le corps (et la tete, solidaire) montent d'un
; rebond de course cale sur la frame du corps : 0px / 1px / 2px. Le sac,
; dessine derriere le voleur, suit ce meme rebond mais decale d'une frame de
; retard.
;
; Toutes les constantes de position ci-dessous sont volontairement isolees
; pour etre recalibrees a l'oeil sans toucher a la logique.
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : meme offset que le passant et son chien (PassantDog.au3), mais recalcule
; sur la salle reellement affichee au lieu d'etre fige sur la salle 3.
Global Const $VOLEUR_LINE_OFFSET_X = 21
Global Const $VOLEUR_LINE_OFFSET_Y = 265

; Axe isometrique de la rue (identique au passant, au skateboarder et au bus) :
; k > 0 = vers le haut-droite (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $VOLEUR_AXIS_DX = 2
Global Const $VOLEUR_AXIS_DY = -1

Global Const $VOLEUR_K_SPAWN = $STREET_ACTOR_K_SPAWN                      ; k de depart, hors champ haut-droite
Global Const $VOLEUR_TRAVEL_K_DISTANCE = $STREET_ACTOR_TRAVEL_K_DISTANCE  ; distance parcourue avant sortie
Global Const $VOLEUR_K_DESPAWN = $VOLEUR_K_SPAWN - $VOLEUR_TRAVEL_K_DISTANCE ; k de fin, hors champ bas-gauche
Global Const $VOLEUR_SPEED_K = 0.03     ; vitesse le long de l'axe (unites k / ms), course rapide

; --- Cadence d'apparition (comme PassantDog / Skater) ------------------------
Global Const $VOLEUR_SPAWN_MIN_MS = 30000
Global Const $VOLEUR_SPAWN_MAX_MS = 90000

; --- Offsets des sprites, relatifs a la position courante sur l'axe (a
; recalibrer a l'oeil) -------------------------------------------------------
Global Const $VOLEUR_BODY_OFFSET_X = 0
Global Const $VOLEUR_BODY_OFFSET_Y = 2

Global Const $VOLEUR_HEAD_OFFSET_X = 2
Global Const $VOLEUR_HEAD_OFFSET_Y = -10

Global Const $VOLEUR_OMBRE_OFFSET_X = 3
Global Const $VOLEUR_OMBRE_OFFSET_Y = 15

Global Const $VOLEUR_SAC_OFFSET_X = 5
Global Const $VOLEUR_SAC_OFFSET_Y = -2

; --- Rebond de course --------------------------------------------------------
; Cale sur la frame du corps (0, 1, 2) : le voleur (corps + tete, solidaires)
; monte de VOLEUR_BOUNCE_STEP_PX par frame -- l'ombre, elle, ne bouge jamais.
; Le sac suit le meme rebond mais avec un retard d'une frame (frame precedente).
Global Const $VOLEUR_BOUNCE_STEP_PX = 1

; --- Corps : bande de 3 sprites 18x16, jouee en boucle -----------------------
Global Const $VOLEUR_BODY_FRAME_W = 18
Global Const $VOLEUR_BODY_FRAME_H = 16
Global Const $VOLEUR_BODY_FRAME_COUNT = 3
Global Const $VOLEUR_BODY_FRAME_MS = 100
Global Const $VOLEUR_BODY_SHEET_PATH = "assets/images/anim_events/voleur/voleur_corps.png"

; --- Tete : bande de 3 sprites 14x17, jouee en boucle, plus lentement --------
Global Const $VOLEUR_HEAD_FRAME_W = 14
Global Const $VOLEUR_HEAD_FRAME_H = 17
Global Const $VOLEUR_HEAD_FRAME_COUNT = 3
Global Const $VOLEUR_HEAD_FRAME_MS = 180
Global Const $VOLEUR_HEAD_SHEET_PATH = "assets/images/anim_events/voleur/voleur_tete.png"

; --- Automate ----------------------------------------------------------------
Global Enum _
        $VOLEUR_STATE_HIDDEN = 0, _
        $VOLEUR_STATE_RUNNING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iVoleurState = $VOLEUR_STATE_HIDDEN
Global $g_fVoleurK = $VOLEUR_K_SPAWN
Global $g_hVoleurSpawnTimer = 0
Global $g_iVoleurSpawnDelayMs = 0

Global $g_iVoleurBodyFrame = 0
Global $g_hVoleurBodyTimer = 0
Global $g_hVoleurBodySheet = 0

Global $g_iVoleurHeadFrame = 0
Global $g_hVoleurHeadTimer = 0
Global $g_hVoleurHeadSheet = 0

; ============================================================================
; Feuilles de sprites (chargement lazy + liberation enregistree)
; ============================================================================

Func Voleur_GetBodySheet()
    If $g_hVoleurBodySheet <> 0 Then
        Return $g_hVoleurBodySheet
    EndIf
    $g_hVoleurBodySheet = Render_LoadImage($VOLEUR_BODY_SHEET_PATH)
    If $g_hVoleurBodySheet <> 0 Then
        Render_RegisterDisposer("Voleur_Dispose")
    EndIf
    Return $g_hVoleurBodySheet
EndFunc

Func Voleur_GetHeadSheet()
    If $g_hVoleurHeadSheet <> 0 Then
        Return $g_hVoleurHeadSheet
    EndIf
    $g_hVoleurHeadSheet = Render_LoadImage($VOLEUR_HEAD_SHEET_PATH)
    If $g_hVoleurHeadSheet <> 0 Then
        Render_RegisterDisposer("Voleur_Dispose")
    EndIf
    Return $g_hVoleurHeadSheet
EndFunc

Func Voleur_Dispose()
    If $g_hVoleurBodySheet <> 0 Then
        _GDIPlus_ImageDispose($g_hVoleurBodySheet)
        $g_hVoleurBodySheet = 0
    EndIf
    If $g_hVoleurHeadSheet <> 0 Then
        _GDIPlus_ImageDispose($g_hVoleurHeadSheet)
        $g_hVoleurHeadSheet = 0
    EndIf
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func Voleur_Reset()
    $g_iVoleurState = $VOLEUR_STATE_HIDDEN
    Voleur_ArmSpawnTimer()
EndFunc

Func Voleur_ArmSpawnTimer()
    $g_hVoleurSpawnTimer = TimerInit()
    $g_iVoleurSpawnDelayMs = Random($VOLEUR_SPAWN_MIN_MS, $VOLEUR_SPAWN_MAX_MS, 1)
EndFunc

; Force un passage immediat (touche V), si aucun voleur n'est deja en cours.
Func Voleur_TriggerManualPass()
    If $g_iVoleurState = $VOLEUR_STATE_RUNNING Then
        Return
    EndIf
    Voleur_Spawn()
EndFunc

Func Voleur_Spawn()
    $g_iVoleurState = $VOLEUR_STATE_RUNNING
    $g_fVoleurK = $VOLEUR_K_SPAWN

    $g_iVoleurBodyFrame = 0
    $g_hVoleurBodyTimer = TimerInit()

    $g_iVoleurHeadFrame = 0
    $g_hVoleurHeadTimer = TimerInit()
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func Voleur_Update()
    If Not Scene_IsSchool() Then
        ; Hors ecole : on remet l'evenement au repos (rien de persiste) et on
        ; rearme la cadence pour le prochain passage en classe.
        If $g_iVoleurState <> $VOLEUR_STATE_HIDDEN Or $g_hVoleurSpawnTimer = 0 Then
            Voleur_Reset()
        EndIf
        Return
    EndIf

    Switch $g_iVoleurState
        Case $VOLEUR_STATE_HIDDEN
            If $g_hVoleurSpawnTimer = 0 Then
                Voleur_ArmSpawnTimer()
            ElseIf TimerDiff($g_hVoleurSpawnTimer) >= $g_iVoleurSpawnDelayMs Then
                Voleur_Spawn()
            EndIf

        Case $VOLEUR_STATE_RUNNING
            Voleur_AdvanceRun()
            Voleur_UpdateBodyFrame()
            Voleur_UpdateHeadFrame()
    EndSwitch
EndFunc

Func Voleur_AdvanceRun()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fVoleurK -= $VOLEUR_SPEED_K * $fDt
    If $g_fVoleurK <= $VOLEUR_K_DESPAWN Then
        $g_iVoleurState = $VOLEUR_STATE_HIDDEN
        Voleur_ArmSpawnTimer()
    EndIf
EndFunc

Func Voleur_UpdateBodyFrame()
    If $g_hVoleurBodyTimer = 0 Then
        $g_hVoleurBodyTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hVoleurBodyTimer) < $VOLEUR_BODY_FRAME_MS Then
        Return
    EndIf
    $g_hVoleurBodyTimer = TimerInit()
    $g_iVoleurBodyFrame = Mod($g_iVoleurBodyFrame + 1, $VOLEUR_BODY_FRAME_COUNT)
EndFunc

Func Voleur_UpdateHeadFrame()
    If $g_hVoleurHeadTimer = 0 Then
        $g_hVoleurHeadTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hVoleurHeadTimer) < $VOLEUR_HEAD_FRAME_MS Then
        Return
    EndIf
    $g_hVoleurHeadTimer = TimerInit()
    $g_iVoleurHeadFrame = Mod($g_iVoleurHeadFrame + 1, $VOLEUR_HEAD_FRAME_COUNT)
EndFunc

; Rebond de course pour une frame de corps donnee (0px / 1px / 2px...).
Func Voleur_GetBounceOffsetYForFrame($iFrame)
    Return -($iFrame * $VOLEUR_BOUNCE_STEP_PX)
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; le bus, le passant et le skateboarder, avant les entites de la classe)
; ============================================================================

Func Voleur_DrawToGraphics($hGraphics)
    If $g_iVoleurState <> $VOLEUR_STATE_RUNNING Then
        Return
    EndIf

    Local $fLineX = 0, $fLineY = 0
    StreetActor_GetLineOrigin($fLineX, $fLineY, $VOLEUR_LINE_OFFSET_X, $VOLEUR_LINE_OFFSET_Y)

    ; Position de reference strictement lineaire (aucun rebond) : c'est elle
    ; qui porte l'ombre au sol.
    Local $fBaseX = $fLineX + ($g_fVoleurK * $VOLEUR_AXIS_DX)
    Local $fBaseY = $fLineY + ($g_fVoleurK * $VOLEUR_AXIS_DY)

    Local $fBounceOffsetY = Voleur_GetBounceOffsetYForFrame($g_iVoleurBodyFrame)
    Local $iSacFrame = Mod($g_iVoleurBodyFrame - 1 + $VOLEUR_BODY_FRAME_COUNT, $VOLEUR_BODY_FRAME_COUNT)
    Local $fSacBounceOffsetY = Voleur_GetBounceOffsetYForFrame($iSacFrame)

    ; Ombre au sol : trajectoire fixe, aucun rebond.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_VOLEUR_OMBRE, $fBaseX + $VOLEUR_OMBRE_OFFSET_X, $fBaseY + $VOLEUR_OMBRE_OFFSET_Y)

    ; Sac, dessine derriere le voleur : meme rebond mais decale d'une frame.
    Voleur_DrawSac($hGraphics, $fBaseX + $VOLEUR_SAC_OFFSET_X, $fBaseY + $VOLEUR_SAC_OFFSET_Y + $fSacBounceOffsetY)

    ; Corps puis tete (solidaire du corps, meme rebond), par-dessus le sac.
    Voleur_DrawBody($hGraphics, $fBaseX + $VOLEUR_BODY_OFFSET_X, $fBaseY + $VOLEUR_BODY_OFFSET_Y + $fBounceOffsetY)
    Voleur_DrawHead($hGraphics, $fBaseX + $VOLEUR_HEAD_OFFSET_X, $fBaseY + $VOLEUR_HEAD_OFFSET_Y + $fBounceOffsetY)
EndFunc

Func Voleur_DrawSac($hGraphics, $fWorldX, $fWorldY)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_VOLEUR_SAC, $fWorldX, $fWorldY)
EndFunc

Func Voleur_DrawBody($hGraphics, $fWorldX, $fWorldY)
    Local $hSheet = Voleur_GetBodySheet()
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($fWorldX)
    Local $iScreenY = Render_WorldToScreenY($fWorldY)
    Local $iDstW = Render_ScaledSize($VOLEUR_BODY_FRAME_W)
    Local $iDstH = Render_ScaledSize($VOLEUR_BODY_FRAME_H)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $g_iVoleurBodyFrame * $VOLEUR_BODY_FRAME_W, 0, _
            $VOLEUR_BODY_FRAME_W, $VOLEUR_BODY_FRAME_H, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc

Func Voleur_DrawHead($hGraphics, $fWorldX, $fWorldY)
    Local $hSheet = Voleur_GetHeadSheet()
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($fWorldX)
    Local $iScreenY = Render_WorldToScreenY($fWorldY)
    Local $iDstW = Render_ScaledSize($VOLEUR_HEAD_FRAME_W)
    Local $iDstH = Render_ScaledSize($VOLEUR_HEAD_FRAME_H)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $g_iVoleurHeadFrame * $VOLEUR_HEAD_FRAME_W, 0, _
            $VOLEUR_HEAD_FRAME_W, $VOLEUR_HEAD_FRAME_H, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc
