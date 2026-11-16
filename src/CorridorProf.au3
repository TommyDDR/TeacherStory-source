#include-once
#include <GDIPlus.au3>

; ============================================================================
; Prof d'ambiance dans le couloir de la classe (issue #626)
; ----------------------------------------------------------------------------
; Evenement purement decoratif de la scene ecole : le dirlo de l'original
; (Director.hx, US #1166) -- 10 a 20 s apres l'entree en classe, puis 1 a 2 s
; apres chaque traversee, un autre prof traverse le couloir a cote de la classe --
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
;
; Trajet (issue #774) : meme modele que les acteurs d'ambiance de la rue
; (passant, skateboarder, voleur, motard, vieux) -- un seul scalaire k le long
; d'un axe isometrique fixe, de $CORRIDOR_PROF_K_SPAWN (hors champ) a
; $CORRIDOR_PROF_K_DESPAWN (hors champ). Cf. le bloc de constantes plus bas.
; ============================================================================

; --- Geometrie de la feuille -------------------------------------------------
Global Const $CORRIDOR_PROF_FRAME_W = 26
Global Const $CORRIDOR_PROF_FRAME_H = 37

; Lignes de la feuille.
Global Const $CORRIDOR_PROF_ROW_BODY = 0    ; corps qui marche
Global Const $CORRIDOR_PROF_ROW_HEAD = 1    ; tete gauche / milieu / droite

; Cellules de tete (colonnes de la ligne 1).
Global Const $CORRIDOR_PROF_HEAD_LEFT = 0
Global Const $CORRIDOR_PROF_HEAD_MIDDLE = 1
Global Const $CORRIDOR_PROF_HEAD_RIGHT = 2

; --- Reglages ----------------------------------------------------------------
; Cadence : celle du dirlo de l'original (Director.hx, US #1166), 10 a 20 s
; apres l'entree en classe, puis 1 a 2 s apres chaque traversee.
Global Const $CORRIDOR_PROF_FIRST_MIN_MS = $STREET_DIRLO_FIRST_MIN_S * 1000
Global Const $CORRIDOR_PROF_FIRST_MAX_MS = $STREET_DIRLO_FIRST_MAX_S * 1000
Global Const $CORRIDOR_PROF_SPAWN_MIN_MS = $STREET_DIRLO_NEXT_MIN_S * 1000
Global Const $CORRIDOR_PROF_SPAWN_MAX_MS = $STREET_DIRLO_NEXT_MAX_S * 1000

Global Const $CORRIDOR_PROF_WALK_FRAME_MS = $WALK_FRAME_DEFAULT_MS     ; cadence des frames de marche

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

; --- Trajet : scalaire k sur un axe iso, comme les acteurs de rue -------------
; Le prof suit EXACTEMENT la ligne que James parcourt dans la cinematique
; d'entree (School_BuildArrivalCutscene), mais dans le SENS INVERSE : James
; monte JAMES_COULOIR -> DOOR_EXT, le prof descend. Cette ligne est parallele a
; l'axe isometrique de la rue -- les nodes ScenePath DOOR_EXT (38, 64) et
; JAMES_COULOIR (-60, 113) sont a exactement 49 unites k l'un de l'autre sur
; l'axe (2, -1). Le prof reprend donc le modele des acteurs de rue (passant,
; skateboarder, voleur, motard, vieux, cf. StreetActorCommon.au3) : une seule
; position scalaire k, decroissante, sur un axe fixe.
;
; Origine k = 0 : le repere DOOR_OUTSIDE, resolu depuis ScenePath a chaque frame
; (aucune coord en dur, la ligne suit celle de James). k > 0 = au-dela de la
; porte (cote apparition), k < 0 = descente vers la classe et au-dela.
Global Const $CORRIDOR_PROF_AXIS_DX = 2
Global Const $CORRIDOR_PROF_AXIS_DY = -1

; k de depart : hors champ cote porte, le prof entre dans le cadre en marchant
; (25 unites k ~ 56 px monde le long de la ligne).
Global Const $CORRIDOR_PROF_K_SPAWN = 50

; Distance parcourue avant la sortie. Elle doit couvrir la marge d'entree
; (25 k), les 49 k qui separent DOOR_EXT de JAMES_COULOIR, puis une marge de
; sortie au-dela de JAMES_COULOIR pour que le prof quitte le cadre au lieu de
; s'evaporer sur place (26 k ~ 58 px, comparable a la marge d'entree).
Global Const $CORRIDOR_PROF_TRAVEL_K_DISTANCE = 80
Global Const $CORRIDOR_PROF_K_DESPAWN = $CORRIDOR_PROF_K_SPAWN - $CORRIDOR_PROF_TRAVEL_K_DISTANCE

; Vitesse le long de l'axe (unites k / ms) : 0.028 case par image (Director.hx).
Global Const $CORRIDOR_PROF_SPEED_K = Speed_ToAxisK(StreetRules_CasesPerFrameToPxPerSec($STREET_DIRLO_SPEED))

; --- Automate ----------------------------------------------------------------
Global Enum _
        $CORRIDOR_PROF_STATE_HIDDEN = 0, _
        $CORRIDOR_PROF_STATE_WALKING

; --- Etat runtime (rien de persiste) -----------------------------------------
Global $g_iCorridorProfState = $CORRIDOR_PROF_STATE_HIDDEN
Global $g_fCorridorProfK = $CORRIDOR_PROF_K_SPAWN ; position courante sur l'axe
Global $g_hCorridorProfSpawnTimer = 0          ; TimerInit() du delai avant apparition
Global $g_iCorridorProfSpawnDelayMs = 0
Global $g_iCorridorProfBodyStep = 0            ; index dans le cycle de marche
Global $g_hCorridorProfWalkTimer = 0
Global $g_iCorridorProfHead = $CORRIDOR_PROF_HEAD_MIDDLE
Global $g_hCorridorProfHeadTimer = 0           ; TimerInit() de la phase de tete courante
Global $g_iCorridorProfHeadPhaseMs = 0         ; duree de la phase de tete courante

; ============================================================================
; Feuille de sprite : chargee avec les autres anim_events dans
; Render_LoadAssets (main.au3, issue #772), liberee avec le reste de
; $g_aAssets -- plus de chargement lazy ni de disposer dedie ici.
; ============================================================================

Func CorridorProf_GetSheet()
    Return $g_aAssets[$ASSET_CORRIDOR_PROF]
EndFunc

; ============================================================================
; Geometrie
; ============================================================================

; Repere de la classe ($NAV_SPOT_*, espace pieds, US #1160) -> ancre monde.
Func CorridorProf_NodeToAnchor($iSpot, ByRef $fX, ByRef $fY)
    $fX = NavClass_SpotFeetX($iSpot) + $CORRIDOR_PROF_FEET_TO_ANCHOR_X
    $fY = NavClass_SpotFeetY($iSpot) + $CORRIDOR_PROF_FEET_TO_ANCHOR_Y
EndFunc

; ============================================================================
; Cycle de vie
; ============================================================================

Func CorridorProf_Reset()
    $g_iCorridorProfState = $CORRIDOR_PROF_STATE_HIDDEN
    CorridorProf_ArmSpawnTimer(True)
EndFunc

; $bFirst : premier depart du cours.
Func CorridorProf_ArmSpawnTimer($bFirst = False)
    $g_hCorridorProfSpawnTimer = TimerInit()
    If $bFirst Then
        $g_iCorridorProfSpawnDelayMs = Random($CORRIDOR_PROF_FIRST_MIN_MS, $CORRIDOR_PROF_FIRST_MAX_MS, 1)
    Else
        $g_iCorridorProfSpawnDelayMs = Random($CORRIDOR_PROF_SPAWN_MIN_MS, $CORRIDOR_PROF_SPAWN_MAX_MS, 1)
    EndIf
EndFunc

; Force une traversee immediate (touche T, issue #772), si aucun prof n'est
; deja dans le couloir.
Func CorridorProf_TriggerManualPass()
    If $g_iCorridorProfState = $CORRIDOR_PROF_STATE_WALKING Then
        Return
    EndIf
    CorridorProf_Spawn()
EndFunc

; Fait apparaitre le prof hors champ au-dela de DOOR_EXT et lance sa descente
; le long de la ligne de marche de James : il entre dans le champ en marchant.
Func CorridorProf_Spawn()
    $g_fCorridorProfK = $CORRIDOR_PROF_K_SPAWN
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
                CorridorProf_ArmSpawnTimer(True)
            ElseIf TimerDiff($g_hCorridorProfSpawnTimer) >= $g_iCorridorProfSpawnDelayMs Then
                CorridorProf_Spawn()
            EndIf

        Case $CORRIDOR_PROF_STATE_WALKING
            CorridorProf_AdvanceWalk()
            CorridorProf_UpdateWalkFrame()
            CorridorProf_UpdateHead()
    EndSwitch
EndFunc

; Descend le long de l'axe ; une fois hors champ, le prof disparait et le timer
; se rearme (meme forme que StreetActor_Advance, StreetActorCommon.au3).
Func CorridorProf_AdvanceWalk()
    $g_fCorridorProfK -= $CORRIDOR_PROF_SPEED_K * $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fCorridorProfK <= $CORRIDOR_PROF_K_DESPAWN Then
        $g_iCorridorProfState = $CORRIDOR_PROF_STATE_HIDDEN
        CorridorProf_ArmSpawnTimer()
    EndIf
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

    ; Origine de la ligne (k = 0) = repere DOOR_OUTSIDE, resolu a chaque frame, puis
    ; deplacement de k unites le long de l'axe iso.
    Local $fLineX = 0, $fLineY = 0
    CorridorProf_NodeToAnchor($NAV_SPOT_DOOR_OUTSIDE, $fLineX, $fLineY)
    Local $fWorldX = $fLineX + ($g_fCorridorProfK * $CORRIDOR_PROF_AXIS_DX)
    Local $fWorldY = $fLineY + ($g_fCorridorProfK * $CORRIDOR_PROF_AXIS_DY)

    Local $iScreenX = Render_WorldToScreenX($fWorldX)
    Local $iScreenY = Render_WorldToScreenY($fWorldY)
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
