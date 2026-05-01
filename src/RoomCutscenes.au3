#include-once

; Cinematiques scriptees pour les actions de scene "room" (staff_room et
; home). Chaque action publique remplace l'ancienne logique deroulante codee
; dans Teacher_UpdateSpecialAnimation par un appel a TeacherCutscene_Start
; avec une sequence definie ici.
;
; REST/CORRECT/SHARE_EXPERIENCE sont generiques :
; Room_Start*Cutscene($iSceneType, ...) partage le meme code entre staff_room
; et home, parametre uniquement par le scene_type et les nodes specifiques.
;
; GO_TO_CLASS reste staff-only (logique de porte specifique). GO_TO_BED
; est home-only (sequence interrupteur + saut + lit + sprite override).
;
; Les wrappers TCS_CALL (Room_RestEffect, Room_CorrectEffect, etc.)
; acceptent 4 arguments par defaut et delegent aux fonctions metier
; existantes (Scene_AdjustProfHp, Student_ApplyCorrectCopiesGradeBonus,
; Teacher_AddExperience...).
;
; PILL et SPONGE restent natives : leur rendu (anim frame-perfect,
; sprite volant) est trop couple a $g_iTeacherSpecialAnim pour etre
; converti dans le scope de cette US. DRINK reste egalement nativement
; geree comme prevu par le moteur.

; Wrapper TCS_CALL : avance la phase d'action visible par le rendu (les
; hooks RenderStaffRoom et RenderTeacher s'appuient sur SCENE_PROF_ACTION_PHASE
; pour declencher des effets graphiques contextuels comme la chaise repoussee
; ou l'ecran d'ordi animes). Scene-agnostique : utilise par staff_room et home.
Func Room_SetActionPhase($iPhase = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $iPhase
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = TimerInit()
EndFunc

;--- REST (generique staff_room + home) -------------------------------------

; Demarre la cutscene REST sur la scene donnee, vers le node de canape donne.
; Comportement identique entre staff_room et home : marche jusqu'au canape,
; effet (heal HP, eventuellement arret maladie), face avant, anim RELAX
; persistante grace au flag prof_resting.
Func Room_StartRestCutscene($iSceneType, $iCouchNode)
    Local $aSteps[6][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $iSceneType, $iCouchNode, 0, 0, 0], _
            [$TCS_CALL, "Room_RestEffect", 0, 0, 0, 0], _
            [$TCS_FACE, 0, 1, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_RELAX, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "prof_resting", 1, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "Room_OnRestEnd")
EndFunc

Func Room_OnRestEnd()
    ; Termine le mode "special anim" : prof_resting = True via SET_FLAG ;
    ; Teacher_StopSpecialAnimation reset l'anim a RELAX puisque prof_resting
    ; est arme.
    Teacher_StopSpecialAnimation()
EndFunc

; Applique l'effet de REST : variante normale (heal fixe) ou arret maladie
; (heal jusqu'a la HP cible + skip du temps restant). Le drapeau
; $g_bTeacherSickLeaveAction est arme par Teacher_StartSickLeaveAction
; avant de declencher la cinematique. L'effet est independant de la scene.
Func Room_RestEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_bTeacherSickLeaveAction Then
        Local $iTargetHp = Teacher_GetSickLeaveTargetHp()
        Local $iHealAmount = $iTargetHp - Int($g_tScene[$SCENE_PROF_HP])
        If $iHealAmount > 0 Then
            Scene_AdjustProfHp($iHealAmount)
        EndIf
        Local $iRemainingTurns = Int($g_tScene[$SCENE_TURN_MAX]) - Int($g_tScene[$SCENE_TURN_ELAPSED])
        If $iRemainingTurns > 0 Then
            Scene_AdjustTurnElapsed($iRemainingTurns)
        EndIf
        $g_bTeacherSickLeaveAction = False
    Else
        Scene_AdjustProfHp($TEACHER_REST_HEAL_AMOUNT)
    EndIf
EndFunc

;--- CORRECT COPIES (generique staff_room + home) --------------------------

Func Room_StartCorrectCutscene($iSceneType, $iChairNode, $iExitNode)
    Local $aSteps[9][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $iSceneType, $iChairNode, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_STAND_FACE, 0, 0, 0, 0], _
            [$TCS_WAIT, $TEACHER_CORRECT_HOLD_MS, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_CorrectEffect", 0, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iExitNode, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "Room_OnCorrectEnd")
EndFunc

Func Room_CorrectEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Student_ApplyCorrectCopiesGradeBonus()
EndFunc

Func Room_OnCorrectEnd()
    Scene_AdjustTurnElapsed(1)
    Teacher_StopSpecialAnimation()
EndFunc

;--- SHARE EXPERIENCE (generique staff_room + home) ------------------------

Func Room_StartShareExperienceCutscene($iSceneType, $iComputerNode, $iExitNode)
    Local $aSteps[9][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $iSceneType, $iComputerNode, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_COMPUTER, 0, 0, 0, 0], _
            [$TCS_WAIT, $TEACHER_SHARE_EXPERIENCE_HOLD_MS, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_ShareExperienceEffect", 0, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iExitNode, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "Room_OnShareExperienceEnd")
EndFunc

Func Room_ShareExperienceEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Teacher_AddExperience($TEACHER_SHARE_EXPERIENCE_GAIN)
EndFunc

Func Room_OnShareExperienceEnd()
    Scene_AdjustTurnElapsed(1)
    Teacher_StopSpecialAnimation()
EndFunc

;--- GO TO CLASS ------------------------------------------------------------

Func StaffRoom_StartGoToClassCutscene()
    ; Reproduit la sequence native :
    ;  1) marche jusqu'a la porte
    ;  2) anim THROW (ouverture de la porte) + flag door_open=1 a la fin
    ;  3) marche jusqu'a la sortie en STAND_BACK
    ;  4) fade out, attente porte fermee, transition vers la classe
    Local $iThrowFrames = Teacher_GetAnimationFrameCount($JAMES_ANIM_THROW)
    If $iThrowFrames < 1 Then $iThrowFrames = 1
    Local $iLastFrameIndex = $iThrowFrames - 1
    Local $iLastFrameStartMs = $iLastFrameIndex * $JAMES_SPONGE_THROW_FRAME_MS
    Local $iThrowDoorOpenMs = $iLastFrameStartMs + $JAMES_GO_TO_CLASS_THROW_LAST_FRAME_MS

    Local $aSteps[14][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_THROW, 0, $JAMES_SPONGE_THROW_FRAME_MS, 0, 0], _
            [$TCS_WAIT, $iThrowDoorOpenMs, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "staff_room_door_open", 1, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT, 0, 0, 1], _
            [$TCS_FACE, 1, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_STAND_BACK, 0, 0, 0, 0], _
            [$TCS_FADE, $TCS_FADE_OUT, $TEACHER_GO_TO_CLASS_FADE_OUT_MS, 0, 0, 0], _
            [$TCS_SET_FLAG, "staff_room_door_open", 0, 0, 0, 0], _
            [$TCS_WAIT, $TEACHER_GO_TO_CLASS_DOOR_CLOSE_WAIT_MS, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "StaffRoom_OnGoToClassEnd")
EndFunc

Func StaffRoom_OnGoToClassEnd()
    Teacher_StopSpecialAnimation()
    Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
EndFunc

;--- GO TO BED (home only) -------------------------------------------------

; Cinematique de fin de soiree home : marche jusqu'a l'interrupteur, saute
; sur place, marche au pied du lit, se tourne, s'asseoit, puis le sprite
; James est remplace par James_dort-1 (100ms) puis James_dort-2 (persistant
; jusqu'a la fin du fade). Fade scene-wide vers 0x2B1E41 puis transition
; vers la scene school.
Global Const $HOME_GO_TO_BED_FADE_MS = 800
Global Const $HOME_GO_TO_BED_HOP_HEIGHT = 1
Global Const $HOME_GO_TO_BED_HOP_MS = 250
Global Const $HOME_GO_TO_BED_SIT_BED_MS = 500
Global Const $HOME_GO_TO_BED_DORT_1_MS = 100
Global Const $HOME_GO_TO_BED_FADE_COLOR = 0x2B1E41

Func Home_StartGoToBedCutscene()
    Local $aSteps[10][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE,        $SCENE_TYPE_HOME, $HOME_PATH_NODE_INTERRUPTEUR, 0, 0, 0], _
            [$TCS_HOP,              $HOME_GO_TO_BED_HOP_HEIGHT, $HOME_GO_TO_BED_HOP_MS, 1, 0, 0], _
            [$TCS_MOVE_NODE,        $SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, 0, 0, 0], _
            [$TCS_FACE,             1, 1, 0, 0, 0], _
            [$TCS_ANIM,             $JAMES_ANIM_SIT_BED, 0, $HOME_GO_TO_BED_SIT_BED_MS, 1, 0], _
            [$TCS_SPRITE_OVERRIDE,  $ASSET_JAMES_DORT_1, 0, 0, 0, 0], _
            [$TCS_WAIT,             $HOME_GO_TO_BED_DORT_1_MS, 0, 0, 0, 0], _
            [$TCS_SPRITE_OVERRIDE,  $ASSET_JAMES_DORT_2, 0, 0, 0, 0], _
            [$TCS_SCENE_FADE,       $TCS_FADE_OUT, $HOME_GO_TO_BED_FADE_MS, $HOME_GO_TO_BED_FADE_COLOR, 0, 0], _
            [$TCS_END,              0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "Home_OnGoToBedEnd")
EndFunc

Func Home_OnGoToBedEnd()
    Teacher_StopSpecialAnimation()
    Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
EndFunc
