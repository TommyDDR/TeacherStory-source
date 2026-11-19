#include-once
; Unites de l'original (taille d'une case, courbe TBurnIn, cadence) : module
; sans dependance lui aussi.
#include "SkillScoreUnits.au3"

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

;--- Eleves : attente debout puis assise a l'arrivee (l. 1128-1133, 1209-1213) --
;     s.canSit = false; s.pull(0.6, 0.3);                       (attente)
;     s.canSit = true; s.pull(0, 0, Std.random(700)); s.updatePose();   (assise)
; Deux mouvements s'additionnent a l'assise, et l'eleve prend sa pose assise des
; le premier instant (updatePose : atSeat() est vrai, les bras passent sur la
; table) :
;   - le pull revient de (0.6, 0.3) a (0, 0) en TBurnIn sur la duree tiree ;
;   - canSit change la place de l'eleve DANS sa case (Student.getInCasePos) : de
;     (0.5, 0.5) debout a (0.5, 0.95) assis. Iso.update l'y ramene a pas fixe,
;     recalSpd = spd x 0.6 par image, spd valant minSpeed (0.13) a l'arret, et
;     saute au but des qu'il en est a moins d'un pas : 0.578, 0.656, 0.734,
;     0.812 puis 0.95, soit cinq images.
; Les deux ne vont pas dans le meme sens a l'ecran : l'eleve ne glisse pas en
; ligne droite.
Global Const $SMR_ARRIVAL_STAND_PULL_X = 0.6
Global Const $SMR_ARRIVAL_STAND_PULL_Y = 0.3
; Ecart de place dans la case entre debout et assis : 0.95 - 0.5.
Global Const $SMR_SEAT_INCASE_DROP = 0.45
; Pas du recalage par image de l'original : minSpeed 0.13 x 0.6.
Global Const $SMR_SEAT_RECAL_STEP = 0.078
; L'original tronque la position du sprite au pixel (Iso.updateSprite :
; Std.int). Un eleve assis tombe a (0.7, 0.15) pixel de l'original apres le
; pixel de son ancre : (cx - cy - 0.45) x 14 et (cx + cy + 0.45) x 7 finissent
; toujours par .7 et .15. Ce reste decide du pixel ou tombe chaque position du
; glissement -- et il redonne, a l'instant 0, les (11, 3) de l'attente debout.
Global Const $SMR_SEAT_PIXEL_REST_X = 0.7
Global Const $SMR_SEAT_PIXEL_REST_Y = 0.15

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

; Nombre d'images de l'original que prend le recalage dans la case a l'assise :
; la premiere ou il reste au plus un pas a faire.
Func SceneMoveRules_SitRecalFrames()
    Return Ceiling($SMR_SEAT_INCASE_DROP / $SMR_SEAT_RECAL_STEP) - 1
EndFunc

; Ce qu'il reste du recalage dans la case (en cases, de 0.45 a 0) $fElapsedMs
; apres l'assise. Aux images de l'original, les valeurs de l'original ; entre
; deux, interpolees -- le jeu tourne plus vite que ses 30 images par seconde.
Func SceneMoveRules_SitRecalLeft($fElapsedMs)
    If $fElapsedMs <= 0 Then Return $SMR_SEAT_INCASE_DROP
    Local $fFrames = $fElapsedMs * $SKS_UNITS_ORIG_FPS / 1000
    Local $iLast = SceneMoveRules_SitRecalFrames()
    If $fFrames >= $iLast Then Return 0
    ; Avant la derniere image : un pas par image.
    If $fFrames <= $iLast - 1 Then Return $SMR_SEAT_INCASE_DROP - $SMR_SEAT_RECAL_STEP * $fFrames
    ; Derniere image : le saut au but, du reste de l'avant-derniere a 0.
    Local $fBeforeLast = $SMR_SEAT_INCASE_DROP - $SMR_SEAT_RECAL_STEP * ($iLast - 1)
    Return $fBeforeLast * ($iLast - $fFrames)
EndFunc

; Part du pull qu'il reste a rendre (de 1 a 0) : s.pull(0, 0, duree) en TBurnIn.
; Duree nulle : le pull est rendu d'un coup, comme dans l'original.
Func SceneMoveRules_SitPullLeft($fElapsedMs, $iDurationMs)
    If $iDurationMs <= 0 Then Return 0
    Return 1 - SkillScoreUnits_BurnIn($fElapsedMs / $iDurationMs)
EndFunc

; Decalage de l'eleve par rapport a sa place assise, en PIXELS de l'original
; (unites monde), $fElapsedMs apres le debut d'une assise de $iDurationMs. Pull
; et recalage additionnes, puis tronques au pixel comme le fait l'original.
Func SceneMoveRules_SitSlideOffset($fElapsedMs, $iDurationMs, ByRef $iWorldDx, ByRef $iWorldDy)
    Local $fPull = SceneMoveRules_SitPullLeft($fElapsedMs, $iDurationMs)
    Local $fCaseX = $SMR_ARRIVAL_STAND_PULL_X * $fPull
    Local $fCaseY = $SMR_ARRIVAL_STAND_PULL_Y * $fPull - SceneMoveRules_SitRecalLeft($fElapsedMs)
    $iWorldDx = Floor($SMR_SEAT_PIXEL_REST_X + SkillScoreUnits_CaseToWorldX($fCaseX, $fCaseY))
    $iWorldDy = Floor($SMR_SEAT_PIXEL_REST_Y + SkillScoreUnits_CaseToWorldY($fCaseX, $fCaseY))
EndFunc

; L'assise est-elle terminee ? Le pull rendu ET le recalage acheve : le plus
; long des deux decide (un pull de 0 ms laisse encore cinq images de recalage).
Func SceneMoveRules_SitSlideDone($fElapsedMs, $iDurationMs)
    If $fElapsedMs < $iDurationMs Then Return False
    Return ($fElapsedMs * $SKS_UNITS_ORIG_FPS / 1000 >= SceneMoveRules_SitRecalFrames())
EndFunc

; Vitesse effective (cases par image) d'un acteur a pleine allure :
; max(minSpeed, speed x mult), comme Iso.getSpeed une fois l'elan pris.
Func SceneMoveRules_FullSpeed($fSpeed, $fMinSpeed, $fMul)
    Local $f = $fSpeed * $fMul
    If $f < $fMinSpeed Then Return $fMinSpeed
    Return $f
EndFunc
