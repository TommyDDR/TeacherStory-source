#include-once

; Cinematique de crise de nerfs : declenchee des que le self-control de James
; tombe a 0 en classe, quelle que soit la source des degats (check centralise
; dans Scene_AdjustProfHp : attaque directe, etat par tour type Supplice
; vaudou, cout d'un skill). Elle prend la main jusqu'a la fin, puis declenche
; la resolution GAMEOVER de la mission via son callback de fin.

; Crise declenchee alors qu'une autre cinematique tient James : elle est mise en
; attente ici et demarre des qu'il est libre (cf. CrisisCutscene_UpdatePending).
Global $g_bCrisisCutscenePending = False

Func CrisisCutscene_Trigger()
    If MissionEnd_IsActive() Then Return
    ; Lancer de skill, echange avec un eleve qui leve la main... : la crise ne
    ; peut pas demarrer par-dessus, mais elle ne doit pas etre perdue pour
    ; autant (issue #749). Sans cette mise en attente, la cause de fin GAMEOVER
    ; posee dans la foulee ouvrait le bilan directement, sans craquage nerveux.
    If TeacherCutscene_IsActive() Then
        $g_bCrisisCutscenePending = True
        Return
    EndIf

    $g_bCrisisCutscenePending = False
    CrisisCutscene_Start()
EndFunc

; Demarre la crise mise en attente des que plus aucune cinematique ne tient
; James. Appelee chaque frame en classe (Game_Update), AVANT la consommation de
; la cause de fin de cours et le tirage de la main du tour suivant.
Func CrisisCutscene_UpdatePending()
    If Not $g_bCrisisCutscenePending Then Return
    If MissionEnd_IsActive() Or Not Scene_IsSchool() Or Not Mission_HasActive() Then
        $g_bCrisisCutscenePending = False
        Return
    EndIf
    If TeacherCutscene_IsActive() Then Return
    ; Self-control remonte entre-temps (soin, sauvegarde Tizoc) : plus de crise.
    If Int($g_tScene[$SCENE_PROF_HP]) > 0 Then
        $g_bCrisisCutscenePending = False
        Return
    EndIf

    $g_bCrisisCutscenePending = False
    CrisisCutscene_Start()
EndFunc

Func CrisisCutscene_IsPending()
    Return $g_bCrisisCutscenePending
EndFunc

Func CrisisCutscene_Reset()
    $g_bCrisisCutscenePending = False
    Teacher_SetInStreet(False)
EndFunc

; La crise de nerfs : death() de l'original (Manager.hx l. 4753, issue #1138).
; Les gestes, sons et effets sont des morceaux de partition (SceneScoreBook_Death*) ;
; la cinematique garde les deplacements de James, calibres sur la salle :
;   t.setCrazy(true); t.say(Tx.T_Death1); t.goto(Const.ACT_SPOT) > end;
;   [la crise : SceneScoreBook_DeathBreakdown]
;   t.goto(Const.EXIT) > end; [SceneScoreBook_DeathAtDoor]
;   t.setPos(EXIT.x-2, EXIT.y); visible; 100; t.say(Tx.T_DeathCry);
;   t.gotoXY(t.cx, t.cy+5, 1.5) > end; [SceneScoreBook_DeathCorridorEnd]
;   t.setPos(RWID+2, RHEI+3); t.say(Tx.T_DeathCry); t.gotoXY(t.cx, -6) > end;
;   [SceneScoreBook_DeathStreetEnd]
;   fx.fadeOut(Const.SHADOW_COLOR, 1000); 1000;
; En mode « crazy », James court deux fois plus vite (Teacher.goto) et souleve
; la poussiere (SceneScore_CbSetCrazy). Les deplacements suivent la grille de la
; classe, aux multiplicateurs de l'original (US #1161) : ACT_SPOT et EXIT a x 1,
; le couloir (5 cases) a x 1.5, doubles en mode « crazy ».
Func CrisisCutscene_Start()
    ; Les points de teleportation ci-dessous (couloir, rue) ont ete cales pour la
    ; classe 3 (coin de salle $SCENE_ROOM_3_X/Y) : ils sont translates vers la
    ; salle du cours en cours.
    Local $iDx = Int($g_tScene[$SCENE_ACTIVE_ROOM_X]) - Int($g_tScene[$SCENE_ROOM_3_X])
    Local $iDy = Int($g_tScene[$SCENE_ACTIVE_ROOM_Y]) - Int($g_tScene[$SCENE_ROOM_3_Y])
    Local $fRunMul = SceneMoveRules_TeacherMul($SMR_DEFEAT_EXIT_MUL, True)
    Local $fCorridorMul = SceneMoveRules_TeacherMul($SMR_DEFEAT_CORRIDOR_MUL, True)

    Local $aSteps[40][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbSetCrazy", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SAY, L10n_Get("T_Death1"), TeacherCutscene_SayDurationMs(L10n_Get("T_Death1")), 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_FURAX_RUN, 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_ACT_SPOT, 0, $fRunMul, 1)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_DeathBreakdown")
    ; La fuite par la porte.
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_FURAX_RUN, 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_EXIT, 0, $fRunMul, 1)
    ; fl_visible : fondus de 250 ms qui ne retiennent pas la scene (issue #1355).
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherVisible", 0)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_DeathAtDoor")
    ; La course dans le couloir.
    SceneScore_AddStep($aSteps, $iRow, $TCS_TELEPORT, 74 + $iDx, 357 + $iDy)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherVisible", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 100)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SAY, L10n_Get("T_DeathCry"), TeacherCutscene_SayDurationMs(L10n_Get("T_DeathCry")), 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_FURAX_RUN, 0, 0, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_RESOLVED, "NavClass_ResolveTeacherCellOffset", 0, $SMR_DEFEAT_CORRIDOR_CELLS, $fCorridorMul, 1)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_DeathCorridorEnd")
    ; La course dans la rue.
    SceneScore_AddStep($aSteps, $iRow, $TCS_TELEPORT, 168 + $iDx, 529 + $iDy)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherInStreet", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SAY, L10n_Get("T_DeathCry"), TeacherCutscene_SayDurationMs(L10n_Get("T_DeathCry")), 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_FURAX_RUN, 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_RESOLVED, "NavClass_ResolveTeacherCellToY", $SMR_DEFEAT_STREET_Y, 0, $fRunMul, 1)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_DeathStreetEnd")
    SceneScore_AddStep($aSteps, $iRow, $TCS_SCENE_FADE, $TCS_FADE_OUT, 1000, $SCS_SHADOW_RGB)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 1000)
    SceneScore_AddEnd($aSteps, $iRow)

    TeacherCutscene_Start($aSteps, "CrisisCutscene_OnEnd")
EndFunc

Func CrisisCutscene_OnEnd()
    Teacher_SetInStreet(False)
    SceneScore_End()
    If MissionEnd_IsActive() Then Return
    MissionEnd_Trigger($MISSION_END_CAUSE_GAMEOVER)
EndFunc
