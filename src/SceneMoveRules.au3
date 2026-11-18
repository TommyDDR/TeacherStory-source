#include-once

; Vitesses et enchainements des deplacements mis en scene en classe (US #1161).
;
; POURQUOI UN MODULE A PART : les mises en scene de Manager.hx (docs/client/src/)
; passent un multiplicateur a goto(pt, mult) et enchainent leurs deplacements
; avec des delais precis. Ces nombres -- multiplicateurs, longueurs de couloir,
; delais, case visee par rapport a James -- ne lisent aucun etat de jeu : ils
; vivent ici, a cote de SceneScoreRules.au3, incluables seuls depuis tests\
; (tests/test_scene_move_rules.au3). Les mises en scene (RoomCutscenes,
; LateStudent, StudentWalk, Livreur, ClassroomObject...) les lisent.
;
; Le moteur (NavMover.au3) applique vitesse = max(minSpeed, speed x mult x
; accelMul) : un multiplicateur nul ou petit laisse l'acteur au plancher
; (seatBack(0), goto(seat, 0.5)).

;--- James : arrivee en classe (Manager.hx l. 1162-1236) ----------------------
;     teacher.gotoXY(EXIT.x - 2, EXIT.y, 1.2) > end;   (couloir, jusqu'a la porte)
;     [porte] teacher.setPos(EXIT) ;
;     teacher.gotoXY(EXIT.x + 2, EXIT.y, 2) > end;      (bonjour)
;     teacher.goto(DESK) > end; teacher.setDir(0); teacher.pull(0, -0.2, 400);
;     for(s in students) { s.canSit = true; s.pull(0, 0, Std.random(700)); }
Global Const $SMR_ARRIVAL_CORRIDOR_MUL = 1.2
Global Const $SMR_ARRIVAL_AFTER_DOOR_MUL = 2.0
Global Const $SMR_ARRIVAL_DESK_PULL_DY = -0.2
Global Const $SMR_ARRIVAL_DESK_PULL_MS = 400
; Il se redresse en repartant au tableau (comme la fin commune des skills,
; t.pull(0, 0, 300)).
Global Const $SMR_ARRIVAL_BACK_PULL_MS = 300
; Std.random(700) : de 0 a 699 ms.
Global Const $SMR_ARRIVAL_SIT_PULL_MAX_MS = 700

;--- James : fin de cours (ring, l. 4707-4741) ----------------------------------
;     teacher.goto(DESK) > end; ... teacher.goto(EXIT, 0.6) > end; [porte]
;     teacher.setPos(cx - 2, cy); ... teacher.gotoXY(cx, cy + 8);
Global Const $SMR_COURSE_END_EXIT_MUL = 0.6
Global Const $SMR_COURSE_END_CORRIDOR_CELLS = 8

;--- James : defaite (death, l. 4795-4825) --------------------------------------
;     t.goto(EXIT) > end; [porte] t.gotoXY(t.cx, t.cy + 5, 1.5) > end;
; En mode « crazy », Teacher.goto double encore le multiplicateur.
Global Const $SMR_DEFEAT_EXIT_MUL = 1.0
Global Const $SMR_DEFEAT_CORRIDOR_CELLS = 5
Global Const $SMR_DEFEAT_CORRIDOR_MUL = 1.5
;     t.setPos(RWID + 2, RHEI + 3); t.gotoXY(t.cx, -6) > end;   (la rue)
Global Const $SMR_DEFEAT_STREET_Y = -6
Global Const $SMR_CRAZY_MUL = 2.0

;--- James : ramasser un objet (TAction.Grab, l. 6324) --------------------------
Global Const $SMR_TEACHER_GRAB_MUL = 1.5

;--- James : « Hurler le cours » (TAction.HardTeach, l. 6614) ---------------------
;     t.goto({x : x, y : RHEI - 2}, 1.5) > end;
Global Const $SMR_HARD_TEACH_MUL = 1.5

;--- Retardataire (L_StudentGoBack, l. 5705-5729) -------------------------------
;     s.gotoXY(teacher.cx, teacher.cy - 3) > end;      (a sa vitesse propre)
;     teacher.gotoXY(teacher.cx, teacher.cy - 1); end;
;     ... s.seatBack(0) > end;                          (au plancher)
;     teacher.goto(BOARD) > end; 500;
Global Const $SMR_LATE_STUDENT_DY = -3
Global Const $SMR_LATE_TEACHER_DY = -1
Global Const $SMR_SEAT_BACK_FLOOR_MUL = 0

;--- Eleves : sortie seule (L_StudentGoOut, l. 5665-5674) -----------------------
;     s.jump(1); 500; s.goto(EXIT, forceCry ? 0.8 : 1.8) > end;
Global Const $SMR_GO_OUT_MUL = 1.8
Global Const $SMR_GO_OUT_CRYING_MUL = 0.8

;--- Eleves : echanges de place (L_SwapTo, l. 5815 ; L_SwapTable, l. 5838) ------
;     200 >> _nextSwap(); s.goto(s.data.seat, 0.5) > end;
Global Const $SMR_SWAP_MUL = 0.5
Global Const $SMR_SWAP_NEXT_DELAY_MS = 200

;--- Eleves : au tableau (l. 6573-6612) et ramassage d'objet (L_GrabItem) -------
;     s.seatBack() ; 200 ;
;     s.lookAt(0, 1); 500; s.goto(obj.getPoint(), 1.5) > end; ... s.seatBack();
Global Const $SMR_BOARD_RETURN_DELAY_MS = 200
Global Const $SMR_GRAB_ITEM_LOOK_MS = 500
Global Const $SMR_GRAB_ITEM_MUL = 1.5

;--- Livreur en classe (l. 5330-5365) -------------------------------------------
;     l.gotoXY(teacher.cx - 1, teacher.cy, 0.6); ... l.goto(EXIT, 0.8);
;     [porte] l.setPos(EXIT.x - 2, EXIT.y); l.gotoXY(l.cx, l.cy - 6);
Global Const $SMR_LIVREUR_DELIVER_DX = -1
Global Const $SMR_LIVREUR_DELIVER_MUL = 0.6
Global Const $SMR_LIVREUR_EXIT_MUL = 0.8
Global Const $SMR_LIVREUR_CORRIDOR_OUT_CELLS = 6

; Case du retardataire : trois cases devant James (vers le fond de la classe).
Func SceneMoveRules_LateStudentCell($iTeacherX, $iTeacherY, ByRef $iX, ByRef $iY)
    $iX = $iTeacherX
    $iY = $iTeacherY + $SMR_LATE_STUDENT_DY
EndFunc

; Case ou James s'avance vers le retardataire : une case devant lui.
Func SceneMoveRules_LateTeacherCell($iTeacherX, $iTeacherY, ByRef $iX, ByRef $iY)
    $iX = $iTeacherX
    $iY = $iTeacherY + $SMR_LATE_TEACHER_DY
EndFunc

; Case de remise du livreur : celle a gauche de James (x - 1).
Func SceneMoveRules_LivreurDeliverCell($iTeacherX, $iTeacherY, ByRef $iX, ByRef $iY)
    $iX = $iTeacherX + $SMR_LIVREUR_DELIVER_DX
    $iY = $iTeacherY
EndFunc

;--- Livreur hors classe (L_Bought, l. 5370 et l. 5400, issue #1211) -----------
;     Home : teacher.gotoXY(EXIT.x + 2, EXIT.y) ; l.gotoXY(EXIT.x + 1, EXIT.y)
;     HQ   : teacher.gotoXY(EXIT.x, EXIT.y + 2) ; l.gotoXY(EXIT.x, EXIT.y + 1)
; Le livreur marche a vitesse normale (goto sans multiplicateur).
Global Const $SMR_LIVREUR_ROOM_TEACHER_STEPS = 2
Global Const $SMR_LIVREUR_ROOM_LIVREUR_STEPS = 1

; Cases de James et du livreur pour la remise hors classe : sur l'axe x a la
; maison, sur l'axe y en salle des profs, depuis la porte (EXIT).
Func SceneMoveRules_LivreurRoomCells($bHome, $iExitX, $iExitY, ByRef $iTeacherX, ByRef $iTeacherY, _
        ByRef $iLivreurX, ByRef $iLivreurY)
    Local $iDx = ($bHome ? 1 : 0)
    Local $iDy = ($bHome ? 0 : 1)
    $iTeacherX = $iExitX + ($iDx * $SMR_LIVREUR_ROOM_TEACHER_STEPS)
    $iTeacherY = $iExitY + ($iDy * $SMR_LIVREUR_ROOM_TEACHER_STEPS)
    $iLivreurX = $iExitX + ($iDx * $SMR_LIVREUR_ROOM_LIVREUR_STEPS)
    $iLivreurY = $iExitY + ($iDy * $SMR_LIVREUR_ROOM_LIVREUR_STEPS)
EndFunc

; Multiplicateur de la sortie seule d'un eleve (forceCry : il pleure).
Func SceneMoveRules_GoOutMul($bCrying)
    Return ($bCrying ? $SMR_GO_OUT_CRYING_MUL : $SMR_GO_OUT_MUL)
EndFunc

; Multiplicateur effectif d'un goto de James : celui de la mise en scene, double
; en mode « crazy » (Teacher.goto).
Func SceneMoveRules_TeacherMul($fMul, $bCrazy)
    Return ($bCrazy ? $fMul * $SMR_CRAZY_MUL : $fMul)
EndFunc

; Duree de l'assise d'un eleve a l'arrivee en classe : s.pull(0, 0,
; Std.random(700)), tiree a part pour chaque eleve. $fRandom dans [0, 1[.
Func SceneMoveRules_SitPullMs($fRandom)
    Local $iMs = Int($fRandom * $SMR_ARRIVAL_SIT_PULL_MAX_MS)
    If $iMs < 0 Then $iMs = 0
    If $iMs >= $SMR_ARRIVAL_SIT_PULL_MAX_MS Then $iMs = $SMR_ARRIVAL_SIT_PULL_MAX_MS - 1
    Return $iMs
EndFunc

; Vitesse effective (cases par image) d'un acteur a pleine allure :
; max(minSpeed, speed x mult), comme Iso.getSpeed une fois l'elan pris.
Func SceneMoveRules_FullSpeed($fSpeed, $fMinSpeed, $fMul)
    Local $f = $fSpeed * $fMul
    If $f < $fMinSpeed Then Return $fMinSpeed
    Return $f
EndFunc
