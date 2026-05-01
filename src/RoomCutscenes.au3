#include-once

; Cinematiques scriptees pour les actions de scene "room" (staff_room et
; home). Chaque action publique remplace l'ancienne logique deroulante codee
; dans Teacher_UpdateSpecialAnimation par un appel a TeacherCutscene_Start
; avec une sequence definie ici.
;
; REST est generique : Room_StartRestCutscene($iSceneType, $iCouchNode)
; partage le meme code entre staff_room et home, parametre uniquement par
; le scene_type et le node du canape ou se reposer.
;
; Les actions staff-only (CORRECT, SHARE_EXPERIENCE, GO_TO_CLASS) gardent
; le prefixe StaffRoom_ et leurs node ids dedies.
;
; Les wrappers TCS_CALL (Room_RestEffect, StaffRoom_CorrectEffect, etc.)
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
; ou l'ecran d'ordi animes).
Func StaffRoom_SetActionPhase($iPhase = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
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

;--- CORRECT COPIES ---------------------------------------------------------

Func StaffRoom_StartCorrectCutscene()
    Local $aSteps[9][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_CHAIR, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_STAND_FACE, 0, 0, 0, 0], _
            [$TCS_WAIT, $TEACHER_CORRECT_HOLD_MS, 0, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_CorrectEffect", 0, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_CORRECT_EXIT, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "StaffRoom_OnCorrectEnd")
EndFunc

Func StaffRoom_CorrectEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Student_ApplyCorrectCopiesGradeBonus()
EndFunc

Func StaffRoom_OnCorrectEnd()
    Scene_AdjustTurnElapsed(1)
    Teacher_StopSpecialAnimation()
EndFunc

;--- SHARE EXPERIENCE -------------------------------------------------------

Func StaffRoom_StartShareExperienceCutscene()
    Local $aSteps[9][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COMPUTER, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_COMPUTER, 0, 0, 0, 0], _
            [$TCS_WAIT, $TEACHER_SHARE_EXPERIENCE_HOLD_MS, 0, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_ShareExperienceEffect", 0, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_SHARE_EXIT, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps, "StaffRoom_OnShareExperienceEnd")
EndFunc

Func StaffRoom_ShareExperienceEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Teacher_AddExperience($TEACHER_SHARE_EXPERIENCE_GAIN)
EndFunc

Func StaffRoom_OnShareExperienceEnd()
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
            [$TCS_CALL, "StaffRoom_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_THROW, 0, $JAMES_SPONGE_THROW_FRAME_MS, 0, 0], _
            [$TCS_WAIT, $iThrowDoorOpenMs, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "staff_room_door_open", 1, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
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
