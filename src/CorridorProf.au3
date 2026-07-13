#include-once
#include <GDIPlus.au3>

; ============================================================================
; Prof d'ambiance dans le couloir de la classe (issue #626)
; ----------------------------------------------------------------------------
; Evenement purement decoratif de la scene ecole : toutes les 30 a 90 s
; (delai aleatoire), un autre prof traverse le couloir a cote de la classe --
; le meme emplacement que James lors de la cinematique d'entree en cours
; (School_BuildArrivalCutscene, node JAMES_COULOIR -> porte), mais dans le
; SENS INVERSE : de haut en bas (une seule traversee, puis il disparait et le
; timer se rearme).
;
; Feuille : assets/images/anim_events/prof/prof.png, grille de cellules 26x37
; (meme convention que les assistants). Ligne 0 = corps qui marche (3 frames,
; de face) ; ligne 1 = tete regardant a gauche / au milieu / a droite (3
; frames). Rendu COMPOSITE : la cellule de corps (animee) puis la cellule de
; tete (posee par-dessus a la meme position) -- la tete de la ligne 1 se cale
; sur la tete du corps et la remplace. La tete reste au milieu la plupart du
; temps ; de temps en temps elle se tourne (gauche ou droite) pendant 2 s puis
; revient au milieu.
;
; Etat purement runtime (rien de persiste). Le marcheur est dessine en couche
; d'arriere-plan (apres le decor du couloir, avant les entites de la classe),
; comme un figurant de couloir.
; ============================================================================

; --- Geometrie de la feuille -------------------------------------------------
Global Const $CORRIDOR_PROF_FRAME_W = 26
Global Const $CORRIDOR_PROF_FRAME_H = 37
Global Const $CORRIDOR_PROF_SHEET_PATH = "assets/images/anim_events/prof/prof.png"

; Lignes de la feuille.
Global Const $CORRIDOR_PROF_ROW_BODY = 0    ; corps qui marche
Global Const $CORRIDOR_PROF_ROW_HEAD = 1    ; tete gauche / milieu / droite

; Cellules de tete (colonnes de la ligne 1).
Global Const $CORRIDOR_PROF_HEAD_LEFT = 0
Global Const $CORRIDOR_PROF_HEAD_MIDDLE = 1
Global Const $CORRIDOR_PROF_HEAD_RIGHT = 2

; --- Reglages ----------------------------------------------------------------
; Cadence de l'evenement : delai aleatoire entre deux passages.
Global Const $CORRIDOR_PROF_SPAWN_MIN_MS = 30000
Global Const $CORRIDOR_PROF_SPAWN_MAX_MS = 90000

Global Const $CORRIDOR_PROF_MOVE_SPEED = 20         ; px monde/s (marche tranquille)
Global Const $CORRIDOR_PROF_WALK_FRAME_MS = 150     ; cadence des frames de marche

; Tete : temps passe au milieu avant de tourner (aleatoire), et duree d'un
; regard tourne (fixe a 2 s par l'US).
Global Const $CORRIDOR_PROF_HEAD_MIDDLE_MIN_MS = 1500
Global Const $CORRIDOR_PROF_HEAD_MIDDLE_MAX_MS = 4500
Global Const $CORRIDOR_PROF_HEAD_TURN_MS = 2000

; Cycle de marche (index dans la ligne corps) : neutre, pas gauche, neutre,
; pas droit -> demarche alternee.
Global $g_aCorridorProfWalkCycle[4] = [0, 1, 0, 2]

; Conversion espace pieds (nodes ScenePath, ligne du sol de James) -> espace
; ancre, comme les assistants (bas du sprite sur la ligne des pieds). Cf.
; [[project_espaces_coordonnees_classe]].
Global Const $CORRIDOR_PROF_FEET_TO_ANCHOR_X = -7
Global Const $CORRIDOR_PROF_FEET_TO_ANCHOR_Y = -17

; Trajet du prof : EXACTEMENT la ligne que James parcourt en marchant dans la
; cinematique d'entree (School_BuildArrivalCutscene), juste avant de remettre sa
; cravate au node DOOR_EXT. James monte JAMES_COULOIR -> DOOR_EXT ; le prof fait
; l'inverse (de haut en bas) : il part de DOOR_EXT (haut, cote porte) et descend
; jusqu'a JAMES_COULOIR (bas). Les deux points sont resolus depuis les nodes
; ScenePath a chaque apparition (aucune coord en dur, suit la ligne de James).
;
; Apparition : PAS a la porte, mais dans la PROLONGATION de la ligne au-dela de
; DOOR_EXT (hors ecran, cote porte), de facon a ce que le prof entre dans le
; champ en marchant. Distance de recul le long de la ligne, en px monde.
Global Const $CORRIDOR_PROF_ENTRY_EXTEND = 55

; --- Automate ----------------------------------------------------------------
Global Enum _
        $CORRIDOR_PROF_STATE_HIDDEN = 0, _
        $CORRIDOR_PROF_STATE_WALKING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iCorridorProfState = $CORRIDOR_PROF_STATE_HIDDEN
Global $g_fCorridorProfX = 0.0                 ; position courante, espace ancre monde
Global $g_fCorridorProfY = 0.0
Global $g_fCorridorProfTargetX = 0.0           ; point bas, espace ancre monde
Global $g_fCorridorProfTargetY = 0.0
Global $g_hCorridorProfSpawnTimer = 0          ; TimerInit() du delai avant apparition
Global $g_iCorridorProfSpawnDelayMs = 0
Global $g_iCorridorProfBodyStep = 0            ; index dans le cycle de marche
Global $g_hCorridorProfWalkTimer = 0
Global $g_iCorridorProfHead = $CORRIDOR_PROF_HEAD_MIDDLE
Global $g_hCorridorProfHeadTimer = 0           ; TimerInit() de la phase de tete courante
Global $g_iCorridorProfHeadPhaseMs = 0         ; duree de la phase de tete courante
Global $g_hCorridorProfSheet = 0               ; feuille de sprite (lazy, dispose enregistre)

; ============================================================================
; Feuille de sprite (chargement lazy + liberation enregistree)
; ============================================================================

Func CorridorProf_GetSheet()
    If $g_hCorridorProfSheet <> 0 Then
        Return $g_hCorridorProfSheet
    EndIf
    $g_hCorridorProfSheet = Render_LoadImage($CORRIDOR_PROF_SHEET_PATH)
    If $g_hCorridorProfSheet <> 0 Then
        Render_RegisterDisposer("CorridorProf_Dispose")
    EndIf
    Return $g_hCorridorProfSheet
EndFunc

Func CorridorProf_Dispose()
    If $g_hCorridorProfSheet <> 0 Then
        _GDIPlus_ImageDispose($g_hCorridorProfSheet)
        $g_hCorridorProfSheet = 0
    EndIf
EndFunc

; ============================================================================
; Geometrie
; ============================================================================

; Node ScenePath de l'ecole (espace pieds, ligne du sol de James) -> ancre monde.
Func CorridorProf_NodeToAnchor($iNodeId, ByRef $fX, ByRef $fY)
    $fX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $iNodeId) + $CORRIDOR_PROF_FEET_TO_ANCHOR_X
    $fY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $iNodeId) + $CORRIDOR_PROF_FEET_TO_ANCHOR_Y
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func CorridorProf_Reset()
    $g_iCorridorProfState = $CORRIDOR_PROF_STATE_HIDDEN
    CorridorProf_ArmSpawnTimer()
EndFunc

Func CorridorProf_ArmSpawnTimer()
    $g_hCorridorProfSpawnTimer = TimerInit()
    $g_iCorridorProfSpawnDelayMs = Random($CORRIDOR_PROF_SPAWN_MIN_MS, $CORRIDOR_PROF_SPAWN_MAX_MS, 1)
EndFunc

; Fait apparaitre le prof dans le prolongement de la ligne au-dela de DOOR_EXT
; (hors ecran) et lance sa descente le long de la ligne de marche de James
; jusqu'a JAMES_COULOIR (bas) : il entre dans le champ en marchant.
Func CorridorProf_Spawn()
    Local $fTopX = 0, $fTopY = 0
    CorridorProf_NodeToAnchor($SCHOOL_PATH_NODE_DOOR_EXT, $fTopX, $fTopY)
    CorridorProf_NodeToAnchor($SCHOOL_PATH_NODE_JAMES_COULOIR, $g_fCorridorProfTargetX, $g_fCorridorProfTargetY)

    ; Vecteur unitaire de marche (haut -> bas) pour reculer le point de depart
    ; dans la prolongation de la ligne, au-dela de DOOR_EXT.
    Local $fDx = $g_fCorridorProfTargetX - $fTopX
    Local $fDy = $g_fCorridorProfTargetY - $fTopY
    Local $fLen = Sqrt(($fDx * $fDx) + ($fDy * $fDy))
    Local $fUx = 0, $fUy = 0
    If $fLen > 0.001 Then
        $fUx = $fDx / $fLen
        $fUy = $fDy / $fLen
    EndIf
    $g_fCorridorProfX = $fTopX - $fUx * $CORRIDOR_PROF_ENTRY_EXTEND
    $g_fCorridorProfY = $fTopY - $fUy * $CORRIDOR_PROF_ENTRY_EXTEND

    $g_iCorridorProfState = $CORRIDOR_PROF_STATE_WALKING
    $g_iCorridorProfBodyStep = 0
    $g_hCorridorProfWalkTimer = TimerInit()
    ; La tete demarre au milieu, premiere phase "milieu".
    $g_iCorridorProfHead = $CORRIDOR_PROF_HEAD_MIDDLE
    $g_iCorridorProfHeadPhaseMs = Random($CORRIDOR_PROF_HEAD_MIDDLE_MIN_MS, $CORRIDOR_PROF_HEAD_MIDDLE_MAX_MS, 1)
    $g_hCorridorProfHeadTimer = TimerInit()
EndFunc

; ============================================================================
; Update (appele chaque frame en scene ecole, cf. Game_Update)
; ============================================================================

Func CorridorProf_Update()
    If Not Scene_IsSchool() Then
        ; Hors ecole : on remet l'evenement au repos (rien de persiste) et on
        ; rearme la cadence pour le prochain passage en classe.
        If $g_iCorridorProfState <> $CORRIDOR_PROF_STATE_HIDDEN Or $g_hCorridorProfSpawnTimer = 0 Then
            CorridorProf_Reset()
        EndIf
        Return
    EndIf

    Switch $g_iCorridorProfState
        Case $CORRIDOR_PROF_STATE_HIDDEN
            If $g_hCorridorProfSpawnTimer = 0 Then
                CorridorProf_ArmSpawnTimer()
            ElseIf TimerDiff($g_hCorridorProfSpawnTimer) >= $g_iCorridorProfSpawnDelayMs Then
                CorridorProf_Spawn()
            EndIf

        Case $CORRIDOR_PROF_STATE_WALKING
            CorridorProf_AdvanceWalk()
            CorridorProf_UpdateWalkFrame()
            CorridorProf_UpdateHead()
    EndSwitch
EndFunc

; Delta de la frame en secondes (meme clamp que StudentWalk / AssistVisual).
Func CorridorProf_GetDeltaSeconds()
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        $fDeltaSeconds = 0.016
    ElseIf $fDeltaSeconds > 0.05 Then
        $fDeltaSeconds = 0.05
    EndIf
    Return $fDeltaSeconds
EndFunc

; Avance vers le point bas ; a l'arrivee, le prof disparait et le timer se rearme.
Func CorridorProf_AdvanceWalk()
    Local $fStep = $CORRIDOR_PROF_MOVE_SPEED * CorridorProf_GetDeltaSeconds()
    Local $fDeltaX = $g_fCorridorProfTargetX - $g_fCorridorProfX
    Local $fDeltaY = $g_fCorridorProfTargetY - $g_fCorridorProfY
    Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))

    If $fDistance <= $fStep Or $fDistance <= 0.001 Then
        ; Arrive en bas : fin de la traversee.
        $g_iCorridorProfState = $CORRIDOR_PROF_STATE_HIDDEN
        CorridorProf_ArmSpawnTimer()
        Return
    EndIf

    Local $fRatio = $fStep / $fDistance
    $g_fCorridorProfX += $fDeltaX * $fRatio
    $g_fCorridorProfY += $fDeltaY * $fRatio
EndFunc

Func CorridorProf_UpdateWalkFrame()
    If $g_hCorridorProfWalkTimer = 0 Then
        $g_hCorridorProfWalkTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hCorridorProfWalkTimer) < $CORRIDOR_PROF_WALK_FRAME_MS Then
        Return
    EndIf
    $g_hCorridorProfWalkTimer = TimerInit()
    $g_iCorridorProfBodyStep = Mod($g_iCorridorProfBodyStep + 1, UBound($g_aCorridorProfWalkCycle))
EndFunc

; Alterne "milieu" (duree aleatoire) et "tourne a gauche/droite" (2 s).
Func CorridorProf_UpdateHead()
    If $g_hCorridorProfHeadTimer = 0 Then
        $g_hCorridorProfHeadTimer = TimerInit()
        Return
    EndIf
    If TimerDiff($g_hCorridorProfHeadTimer) < $g_iCorridorProfHeadPhaseMs Then
        Return
    EndIf

    $g_hCorridorProfHeadTimer = TimerInit()
    If $g_iCorridorProfHead = $CORRIDOR_PROF_HEAD_MIDDLE Then
        ; Regarde a gauche ou a droite pendant 2 s.
        $g_iCorridorProfHead = (Random(0, 1, 1) = 0 ? $CORRIDOR_PROF_HEAD_LEFT : $CORRIDOR_PROF_HEAD_RIGHT)
        $g_iCorridorProfHeadPhaseMs = $CORRIDOR_PROF_HEAD_TURN_MS
    Else
        ; Revient devant lui pour une duree aleatoire.
        $g_iCorridorProfHead = $CORRIDOR_PROF_HEAD_MIDDLE
        $g_iCorridorProfHeadPhaseMs = Random($CORRIDOR_PROF_HEAD_MIDDLE_MIN_MS, $CORRIDOR_PROF_HEAD_MIDDLE_MAX_MS, 1)
    EndIf
EndFunc

; ============================================================================
; Rendu (couche d'arriere-plan du couloir, cf. Render_DrawScene)
; ============================================================================

Func CorridorProf_Draw($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf
    If $g_iCorridorProfState <> $CORRIDOR_PROF_STATE_WALKING Then
        Return
    EndIf
    Local $hSheet = CorridorProf_GetSheet()
    If $hSheet = 0 Then
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($g_fCorridorProfX)
    Local $iScreenY = Render_WorldToScreenY($g_fCorridorProfY)
    Local $iDstX = $iScreenX + Render_ScaledOffset(7 - Int($CORRIDOR_PROF_FRAME_W / 2))
    Local $iDstY = $iScreenY + Render_ScaledOffset(21 - $CORRIDOR_PROF_FRAME_H)
    Local $iDstW = Render_ScaledSize($CORRIDOR_PROF_FRAME_W)
    Local $iDstH = Render_ScaledSize($CORRIDOR_PROF_FRAME_H)

    ; Corps (frame de marche) puis tete (posee par-dessus, meme position).
    Local $iBodyFrame = $g_aCorridorProfWalkCycle[$g_iCorridorProfBodyStep]
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $iBodyFrame * $CORRIDOR_PROF_FRAME_W, $CORRIDOR_PROF_ROW_BODY * $CORRIDOR_PROF_FRAME_H, _
            $CORRIDOR_PROF_FRAME_W, $CORRIDOR_PROF_FRAME_H, _
            $iDstX, $iDstY, $iDstW, $iDstH)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, _
            $g_iCorridorProfHead * $CORRIDOR_PROF_FRAME_W, $CORRIDOR_PROF_ROW_HEAD * $CORRIDOR_PROF_FRAME_H, _
            $CORRIDOR_PROF_FRAME_W, $CORRIDOR_PROF_FRAME_H, _
            $iDstX, $iDstY, $iDstW, $iDstH)
EndFunc
