#include-once

; ============================================================================
; Actions bloquees (issue #1200) : le lockActions de l'original
; ----------------------------------------------------------------------------
; Dans Manager.hx, lockActions passe a vrai a l'envoi d'une action (sendAction)
; et pendant les arrivees, et revient a faux au debut du tour suivant
; (onBeginTurn), une fois jouee toute la reponse du serveur : l'action de James,
; le tour des eleves, celui des etats. Deux mises en scene le suivent :
;   - les bandes cinema (setLockActions appelle setCine) ;
;   - le voile du focus, retire par onBeginTurn (setFocus()).
;
; Ici, les actions sont bloquees tant que le HUD l'est
; (Hud_AreInteractionsLocked) ou qu'un eleve joue son tour. Entre deux mises en
; scene enchainees, le blocage tombe parfois le temps d'une frame : il n'est
; leve qu'apres $LIGHT_UNLOCK_DEBOUNCE_MS sans blocage.
; ============================================================================

Global $g_bActionLockOn = False
Global $g_fActionLockFreeMs = 0

Func ActionLock_IsOn()
    Return $g_bActionLockOn
EndFunc

; Blocage du moment, sans le delai de levee. Memes causes que
; Hud_AreInteractionsLocked, moins la roulette de la main : dans l'original, les
; actions du nouveau tour s'affichent une fois le blocage leve (onBeginTurn). Le
; geste de « Plus de choix » ne bloque pas (Hud_IsTeacherLockingActions) ; la
; popup d'achat, si (query() pose lockActions = true).
Func ActionLock_IsRawLocked()
    If Hud_IsTeacherLockingActions() Then Return True
    If BuyPopup_IsOpen() Then Return True
    If $g_tScene[$SCENE_PROF_RESTING] And $g_tScene[$SCENE_PROF_REST_TIMER] <> 0 Then Return True
    If $g_tScene[$SCENE_PROF_ACTION_PHASE] <> $TEACHER_ACTION_PHASE_NONE Then Return True
    If $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Then Return True
    ; Cadre ou dessin d'enfant affiche : loadPicture pose lockActions = true, le
    ; clic qui le ferme le leve (Manager.hx l. 1716, 3756-3759).
    If ValeurTableau_IsOpen() Or KidsDrawing_IsOpen() Then Return True
    If Not Scene_IsSchool() Then Return False
    If $g_iScenePendingTurnDelta > 0 Then Return True
    If StudentAttackAnim_IsActive() Or StudentAttacks_IsTurnPending() Then Return True
    ; Main du tour pas encore tiree : le tour des eleves et des etats est en
    ; cours. Tirage differe par l'arrivee en classe : la cinematique bloque deja.
    Return Skills_IsAwaitingNextTurnHand()
EndFunc

; Chaque image (Game_Update).
Func ActionLock_Update()
    If ActionLock_IsRawLocked() Then
        $g_fActionLockFreeMs = 0
        If Not $g_bActionLockOn Then ActionLock_Set(True)
        Return
    EndIf
    If Not $g_bActionLockOn Then Return
    $g_fActionLockFreeMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fActionLockFreeMs >= $LIGHT_UNLOCK_DEBOUNCE_MS Then ActionLock_Set(False)
EndFunc

Func ActionLock_Set($bOn)
    $g_bActionLockOn = ($bOn ? True : False)
    $g_fActionLockFreeMs = 0
    ; onBeginTurn : setFocus().
    If Not $g_bActionLockOn Then FocusVeil_Clear()
    ; setLockActions : setCine(b).
    CineBands_Set($g_bActionLockOn)
EndFunc

; --- Envoi d'une action (sendAction, Manager.hx l. 4143) -------------------------
; Ce que fait l'original a CHAQUE action envoyee par le joueur, quelle qu'elle
; soit : la bulle d'alerte s'en va (hidePointer, issue #1291) et le son d'envoi
; part. Tout envoi d'action passe par ici (balayage de tests/test_game_tip_rules.au3).
Global Const $ACTION_LOCK_SEND_SFX = "assets/sounds/sfx/21__SFX_actionSend.wav"
; sendAction : SBANK.actionSend().play(0.4) (l. 4162, issue #1342).
Global Const $ACTION_LOCK_SEND_VOLUME = 0.4
; query : SBANK.actionSend().play(0.5) a la ligne choisie d'une popup dont le
; choix n'est pas une reponse a un eleve (l. 3633).
Global Const $ACTION_LOCK_QUERY_CHOICE_VOLUME = 0.5

Func ActionLock_OnActionSent()
    ActionLock_NotifyActionSent()
    Sound_PlaySfxEx($ACTION_LOCK_SEND_SFX, $ACTION_LOCK_SEND_VOLUME)
EndFunc

; Le meme, sans le son : la popup d'achat validee, dont l'action choisie joue
; ensuite le sien.
Func ActionLock_NotifyActionSent()
    GameTip_Hide()
EndFunc

; Ligne choisie dans une popup d'achat : le son de query, joue avant celui de
; l'action envoyee.
Func ActionLock_PlayQueryChoiceSfx()
    Sound_PlaySfxEx($ACTION_LOCK_SEND_SFX, $ACTION_LOCK_QUERY_CHOICE_VOLUME)
EndFunc
