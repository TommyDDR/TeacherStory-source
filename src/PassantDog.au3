#include-once
#include <GDIPlus.au3>

; ============================================================================
; PassantDog.au3 -- Animation d'ambiance d'un passant qui promene son chien
; dans la rue (issue #662).
;
; Meme principe que le bus (Bus.au3, issue #309) : traversee en ligne droite
; le long de l'axe isometrique de la rue, du haut-droite vers le bas-gauche,
; sans arret, jusqu'a sortir entierement du cadre. Cadence d'apparition
; aleatoire (comme CorridorProf.au3, issue #626) : se repete toute la duree
; du cours, tant qu'on est en scene ecole.
;
; Le chien suit la meme ligne que le passant mais avec un leger flottement
; (quelques px en X/Y) qui derive lentement, pour eviter qu'il semble colle
; a une trajectoire parfaitement rigide.
;
; Toutes les constantes de position ci-dessous sont volontairement isolees
; pour etre recalibrees a l'oeil sans toucher a la logique.
; ============================================================================

; --- Reference de la ligne de marche (point ou k = 0), relative a l'origine
; de la classe active (cf. StreetActor_GetActiveRoomOrigin, StreetActorCommon.au3)
; : meme convention que le bus (offset par rapport a l'origine de la salle),
; mais decale un peu plus a gauche : le passant marche sur le trottoir, pas
; sur la route. Recalculee sur la salle reellement affichee au lieu d'etre
; figee sur la salle 3.
Global Const $PASSANT_DOG_LINE_OFFSET_X = 21
Global Const $PASSANT_DOG_LINE_OFFSET_Y = 253

; Axe isometrique de la rue (identique au bus) : k > 0 = vers le haut-droite
; (apparition), k < 0 = vers le bas-gauche (sortie).
Global Const $PASSANT_DOG_AXIS_DX = 2
Global Const $PASSANT_DOG_AXIS_DY = -1

Global Const $PASSANT_DOG_K_SPAWN = $STREET_ACTOR_K_SPAWN                      ; k de depart, hors champ haut-droite
Global Const $PASSANT_DOG_TRAVEL_K_DISTANCE = $STREET_ACTOR_TRAVEL_K_DISTANCE   ; distance parcourue avant sortie
Global Const $PASSANT_DOG_K_DESPAWN = $PASSANT_DOG_K_SPAWN - $PASSANT_DOG_TRAVEL_K_DISTANCE ; k de fin, hors champ bas-gauche
Global Const $PASSANT_DOG_SPEED_K = 0.01     ; vitesse le long de l'axe (unites k / ms), marche tranquille

; --- Cadence d'apparition (comme CorridorProf, issue #626) -------------------
Global Const $PASSANT_DOG_SPAWN_MIN_MS = 30000
Global Const $PASSANT_DOG_SPAWN_MAX_MS = 90000

; --- Offsets des sprites, relatifs a la position courante sur l'axe ----------
; (coin de reference = coin haut-gauche du sprite du passant).
Global Const $PASSANT_DOG_BODY_OFFSET_X = 10
Global Const $PASSANT_DOG_BODY_OFFSET_Y = 0

Global Const $PASSANT_DOG_OMBRE_OFFSET_X = 12
Global Const $PASSANT_DOG_OMBRE_OFFSET_Y = 25

Global Const $PASSANT_DOG_FEET_OFFSET_X = 13
Global Const $PASSANT_DOG_FEET_OFFSET_Y = 21

; Laisse : part de la main du passant (haut-droite du sprite laisse) vers le
; chien (bas-gauche).
Global Const $PASSANT_DOG_LEASH_OFFSET_X = -9
Global Const $PASSANT_DOG_LEASH_OFFSET_Y = 20

; Chien : position de base (avant flottement), relative au meme point de
; reference que le passant.
Global Const $PASSANT_DOG_DOG_BASE_OFFSET_X = -8
Global Const $PASSANT_DOG_DOG_BASE_OFFSET_Y = 28

Global Const $PASSANT_DOG_DOG_OMBRE_OFFSET_X = 0
Global Const $PASSANT_DOG_DOG_OMBRE_OFFSET_Y = 6

; --- Flottement du chien autour de la ligne de direction ---------------------
; A intervalles reguliers (WOBBLE_INTERVAL_MS), on tire une nouvelle cible de
; decalage dans ces bornes ; le chien rejoint cette cible en WOBBLE_MOVE_MS
; (plus court que l'intervalle : il arrive vite, puis tient la pose jusqu'a
; la prochaine cible -- pas de saut brusque).
Global Const $PASSANT_DOG_WOBBLE_X_RANGE = 1    ; +/- px en X
Global Const $PASSANT_DOG_WOBBLE_Y_RANGE = 2    ; +/- px en Y
Global Const $PASSANT_DOG_WOBBLE_INTERVAL_MS = 120
Global Const $PASSANT_DOG_WOBBLE_MOVE_MS = 120  ; duree du deplacement vers la cible

; --- Pieds du passant : bande de 4 sprites 10x5, jouee en boucle -------------
Global Const $PASSANT_DOG_FEET_FRAME_W = 10
Global Const $PASSANT_DOG_FEET_FRAME_H = 5
Global Const $PASSANT_DOG_FEET_FRAME_COUNT = 4
Global Const $PASSANT_DOG_FEET_FRAME_MS = 150
Global Const $PASSANT_DOG_FEET_SHEET_PATH = "assets/images/anim_events/passant_dog/passant_pieds.png"

; --- Automate ----------------------------------------------------------------
Global Enum _
        $PASSANT_DOG_STATE_HIDDEN = 0, _
        $PASSANT_DOG_STATE_WALKING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iPassantDogState = $PASSANT_DOG_STATE_HIDDEN
Global $g_fPassantDogK = $PASSANT_DOG_K_SPAWN
Global $g_hPassantDogSpawnTimer = 0
Global $g_iPassantDogSpawnDelayMs = 0

Global $g_iPassantDogFeetFrame = 0
Global $g_hPassantDogFeetTimer = 0
Global $g_hPassantDogFeetSheet = 0

Global $g_hPassantDogWobbleTimer = 0
Global $g_fPassantDogWobbleFromX = 0.0
Global $g_fPassantDogWobbleFromY = 0.0
Global $g_fPassantDogWobbleToX = 0.0
Global $g_fPassantDogWobbleToY = 0.0

; ============================================================================
; Feuille de sprite des pieds (chargement lazy + liberation enregistree)
; ============================================================================

Func PassantDog_GetFeetSheet()
    If $g_hPassantDogFeetSheet <> 0 Then
        Return $g_hPassantDogFeetSheet
    EndIf
    $g_hPassantDogFeetSheet = Render_LoadImage($PASSANT_DOG_FEET_SHEET_PATH)
    If $g_hPassantDogFeetSheet <> 0 Then
        Render_RegisterDisposer("PassantDog_Dispose")
    EndIf
    Return $g_hPassantDogFeetSheet
EndFunc

Func PassantDog_Dispose()
    If $g_hPassantDogFeetSheet <> 0 Then
        _GDIPlus_ImageDispose($g_hPassantDogFeetSheet)
        $g_hPassantDogFeetSheet = 0
    EndIf
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func PassantDog_Reset()
    $g_iPassantDogState = $PASSANT_DOG_STATE_HIDDEN
    PassantDog_ArmSpawnTimer()
EndFunc

Func PassantDog_ArmSpawnTimer()
    $g_hPassantDogSpawnTimer = TimerInit()
    $g_iPassantDogSpawnDelayMs = Random($PASSANT_DOG_SPAWN_MIN_MS, $PASSANT_DOG_SPAWN_MAX_MS, 1)
EndFunc

; Force un passage immediat (touche P), si aucun passant n'est deja en cours.
Func PassantDog_TriggerManualPass()
    If $g_iPassantDogState = $PASSANT_DOG_STATE_WALKING Then
        Return
    EndIf
    PassantDog_Spawn()
EndFunc

Func PassantDog_Spawn()
    $g_iPassantDogState = $PASSANT_DOG_STATE_WALKING
    $g_fPassantDogK = $PASSANT_DOG_K_SPAWN

    $g_iPassantDogFeetFrame = 0
    $g_hPassantDogFeetTimer = TimerInit()

    $g_fPassantDogWobbleFromX = 0.0
    $g_fPassantDogWobbleFromY = 0.0
    PassantDog_PickWobbleTarget()
    $g_hPassantDogWobbleTimer = TimerInit()
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func PassantDog_Update()
    If Not Scene_IsSchool() Then
        ; Hors ecole : on remet l'evenement au repos (rien de persiste) et on
        ; rearme la cadence pour le prochain passage en classe.
        If $g_iPassantDogState <> $PASSANT_DOG_STATE_HIDDEN Or $g_hPassantDogSpawnTimer = 0 Then
            PassantDog_Reset()
        EndIf
        Return
    EndIf

    Switch $g_iPassantDogState
        Case $PASSANT_DOG_STATE_HIDDEN
            If $g_hPassantDogSpawnTimer = 0 Then
                PassantDog_ArmSpawnTimer()
            ElseIf TimerDiff($g_hPassantDogSpawnTimer) >= $g_iPassantDogSpawnDelayMs Then
                PassantDog_Spawn()
            EndIf

        Case $PASSANT_DOG_STATE_WALKING
            PassantDog_AdvanceWalk()
            PassantDog_UpdateFeetFrame()
            PassantDog_UpdateWobble()
    EndSwitch
EndFunc

Func PassantDog_AdvanceWalk()
    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fPassantDogK -= $PASSANT_DOG_SPEED_K * $fDt
    If $g_fPassantDogK <= $PASSANT_DOG_K_DESPAWN Then
        $g_iPassantDogState = $PASSANT_DOG_STATE_HIDDEN
        PassantDog_ArmSpawnTimer()
    EndIf
EndFunc

Func PassantDog_UpdateFeetFrame()
    If $g_hPassantDogFeetTimer = 0 Then
        $g_hPassantDogFeetTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hPassantDogFeetTimer) < $PASSANT_DOG_FEET_FRAME_MS Then
        Return
    EndIf
    $g_hPassantDogFeetTimer = TimerInit()
    $g_iPassantDogFeetFrame = Mod($g_iPassantDogFeetFrame + 1, $PASSANT_DOG_FEET_FRAME_COUNT)
EndFunc

; Tire une nouvelle cible de flottement pour le chien (dans les bornes
; PASSANT_DOG_WOBBLE_X_RANGE / Y_RANGE), en partant de la position courante
; (interpolee) pour eviter tout saut brusque au changement de cible.
Func PassantDog_PickWobbleTarget()
    Local $fCurrentX = 0, $fCurrentY = 0
    PassantDog_GetWobbleOffsets($fCurrentX, $fCurrentY)
    $g_fPassantDogWobbleFromX = $fCurrentX
    $g_fPassantDogWobbleFromY = $fCurrentY
    $g_fPassantDogWobbleToX = Random(-$PASSANT_DOG_WOBBLE_X_RANGE, $PASSANT_DOG_WOBBLE_X_RANGE)
    $g_fPassantDogWobbleToY = Random(-$PASSANT_DOG_WOBBLE_Y_RANGE, $PASSANT_DOG_WOBBLE_Y_RANGE)
EndFunc

Func PassantDog_UpdateWobble()
    If $g_hPassantDogWobbleTimer = 0 Then
        $g_hPassantDogWobbleTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hPassantDogWobbleTimer) < $PASSANT_DOG_WOBBLE_INTERVAL_MS Then
        Return
    EndIf
    $g_hPassantDogWobbleTimer = TimerInit()
    PassantDog_PickWobbleTarget()
EndFunc

; Decalage courant du chien (interpolation lineaire de la cible precedente
; vers la cible courante, sur PASSANT_DOG_WOBBLE_MOVE_MS -- puis il tient la
; position atteinte jusqu'a la prochaine cible).
Func PassantDog_GetWobbleOffsets(ByRef $fWobbleX, ByRef $fWobbleY)
    Local $fRatio = 1
    If $PASSANT_DOG_WOBBLE_MOVE_MS > 0 And $g_hPassantDogWobbleTimer <> 0 Then
        $fRatio = TimerDiff($g_hPassantDogWobbleTimer) / $PASSANT_DOG_WOBBLE_MOVE_MS
        If $fRatio > 1 Then $fRatio = 1
    EndIf
    $fWobbleX = $g_fPassantDogWobbleFromX + ($g_fPassantDogWobbleToX - $g_fPassantDogWobbleFromX) * $fRatio
    $fWobbleY = $g_fPassantDogWobbleFromY + ($g_fPassantDogWobbleToY - $g_fPassantDogWobbleFromY) * $fRatio
EndFunc

; ============================================================================
; Rendu (couche d'ambiance de la rue, cf. Render_DrawScene -- meme couche que
; le bus, avant les entites de la classe)
; ============================================================================

Func PassantDog_DrawToGraphics($hGraphics)
    If $g_iPassantDogState <> $PASSANT_DOG_STATE_WALKING Then
        Return
    EndIf

    Local $fLineX = 0, $fLineY = 0
    StreetActor_GetLineOrigin($fLineX, $fLineY, $PASSANT_DOG_LINE_OFFSET_X, $PASSANT_DOG_LINE_OFFSET_Y)

    Local $fBaseX = $fLineX + ($g_fPassantDogK * $PASSANT_DOG_AXIS_DX)
    Local $fBaseY = $fLineY + ($g_fPassantDogK * $PASSANT_DOG_AXIS_DY)

    ; Ancre reelle du passant (position du corps, apres son propre offset) :
    ; la laisse part de sa main, donc elle doit suivre CETTE ancre, pas la
    ; ligne de marche brute ni la position (flottante) du chien.
    Local $fPassantX = $fBaseX + $PASSANT_DOG_BODY_OFFSET_X
    Local $fPassantY = $fBaseY + $PASSANT_DOG_BODY_OFFSET_Y

    Local $fWobbleX = 0, $fWobbleY = 0
    PassantDog_GetWobbleOffsets($fWobbleX, $fWobbleY)
    Local $fDogX = $fBaseX + $PASSANT_DOG_DOG_BASE_OFFSET_X + $fWobbleX
    Local $fDogY = $fBaseY + $PASSANT_DOG_DOG_BASE_OFFSET_Y + $fWobbleY

    ; Ombres au sol (passant puis chien).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PASSANT_OMBRE, $fBaseX + $PASSANT_DOG_OMBRE_OFFSET_X, $fBaseY + $PASSANT_DOG_OMBRE_OFFSET_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CANICHE_OMBRE, $fDogX + $PASSANT_DOG_DOG_OMBRE_OFFSET_X, $fDogY + $PASSANT_DOG_DOG_OMBRE_OFFSET_Y)

    ; Corps du passant, puis pieds (cycle de marche) par-dessus, puis laisse et chien.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PASSANT, $fPassantX, $fPassantY)
    PassantDog_DrawFeet($hGraphics, $fBaseX + $PASSANT_DOG_FEET_OFFSET_X, $fBaseY + $PASSANT_DOG_FEET_OFFSET_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CANICHE, $fDogX, $fDogY)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CANICHE_LAISSE, $fPassantX + $PASSANT_DOG_LEASH_OFFSET_X, $fPassantY + $PASSANT_DOG_LEASH_OFFSET_Y)
EndFunc

Func PassantDog_DrawFeet($hGraphics, $fWorldX, $fWorldY)
    Local $hSheet = PassantDog_GetFeetSheet()
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($fWorldX)
    Local $iScreenY = Render_WorldToScreenY($fWorldY)
    Local $iDstW = Render_ScaledSize($PASSANT_DOG_FEET_FRAME_W)
    Local $iDstH = Render_ScaledSize($PASSANT_DOG_FEET_FRAME_H)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $g_iPassantDogFeetFrame * $PASSANT_DOG_FEET_FRAME_W, 0, _
            $PASSANT_DOG_FEET_FRAME_W, $PASSANT_DOG_FEET_FRAME_H, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc
