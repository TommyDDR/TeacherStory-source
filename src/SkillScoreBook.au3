#include-once

; Le recueil des partitions de skill de James (issues #1133, #1134).
;
; Chaque partition transcrit le cm.create de doTeacherAction (Manager.hx) : le
; source est recopie au-dessus de sa fonction, les numeros de ligne y renvoient.
; La mecanique des verbes $SKS_* est dans SkillScore.au3 ; l'enregistrement d'une
; partition (ids du skill, approche de James) dans SkillAnim_RegisterAll.
;
; Ecarts assumes avec l'original, tous des bugs du source :
;   - Sacrifice : « SBANK.studentHit01(); » sans .play() -- le son est joue ;
;   - Pichenette et Un peu de serieux : s.lookAt(0,1) suivi de s.setAnim(...),
;     qui remet le regard droit (setAnim appelle lookAt(0,0)) -- le regard bas est
;     pose APRES la pose, pour qu'il se voie. Meme correction pour le premier coup
;     de Smite (« Contre attaque ») : s.lookAt(1,0) puis s.setAnim(SA_Surprise).

;--- Sons de l'original (SBANK) ---------------------------------------------

Global Const $SKS_SFX_BIG_HIT_01 = "assets/sounds/sfx/107__SFX_bigHit01.wav"
Global Const $SKS_SFX_BIG_HIT_02 = "assets/sounds/sfx/77__SFX_bigHit02.wav"
Global Const $SKS_SFX_BIG_HIT_03 = "assets/sounds/sfx/61__SFX_bigHit03.wav"
Global Const $SKS_SFX_BIG_HIT_04 = "assets/sounds/sfx/80__SFX_bigHit04.wav"
Global Const $SKS_SFX_POWER_UP_01 = "assets/sounds/sfx/90__SFX_powerUp01.wav"
Global Const $SKS_SFX_POWER_UP_02 = "assets/sounds/sfx/19__SFX_powerUp02.wav"
Global Const $SKS_SFX_POWER_UP_03 = "assets/sounds/sfx/63__SFX_powerUp03.wav"
Global Const $SKS_SFX_POWER_UP_04 = "assets/sounds/sfx/30__SFX_powerUp04.wav"
Global Const $SKS_SFX_POWER_UP_05 = "assets/sounds/sfx/86__SFX_powerUp05.wav"
Global Const $SKS_SFX_EXPLOSION_01 = "assets/sounds/sfx/24__SFX_explosion01.wav"
Global Const $SKS_SFX_EXPLOSION_02 = "assets/sounds/sfx/101__SFX_explosion02.wav"
Global Const $SKS_SFX_EXPLOSION_03 = "assets/sounds/sfx/103__SFX_explosion03.wav"
Global Const $SKS_SFX_EXPLOSION_LONG = "assets/sounds/sfx/18__SFX_explosionLong.wav"
Global Const $SKS_SFX_TEACHER_ATTACK_01 = "assets/sounds/sfx/26__SFX_teacherAttack01.wav"
Global Const $SKS_SFX_TEACHER_ATTACK_02 = "assets/sounds/sfx/67__SFX_teacherAttack02.wav"
Global Const $SKS_SFX_TEACHER_ATTACK_03 = "assets/sounds/sfx/57__SFX_teacherAttack03.wav"
Global Const $SKS_SFX_TEACHER_ATTACK_04 = "assets/sounds/sfx/81__SFX_teacherAttack04.wav"
Global Const $SKS_SFX_TEACHER_HIT_01 = "assets/sounds/sfx/64__SFX_teacherHit01.wav"
Global Const $SKS_SFX_STUDENT_HIT_01 = "assets/sounds/sfx/106__SFX_studentHit01.wav"
Global Const $SKS_SFX_STUDENT_HIT_02 = "assets/sounds/sfx/53__SFX_studentHit02.wav"
Global Const $SKS_SFX_STUDENT_HIT_03 = "assets/sounds/sfx/20__SFX_studentHit03.wav"
Global Const $SKS_SFX_HAND_UP_01 = "assets/sounds/sfx/47__SFX_handUp01.wav"
Global Const $SKS_SFX_HAND_UP_02 = "assets/sounds/sfx/97__SFX_handUp02.wav"
Global Const $SKS_SFX_HAND_UP_03 = "assets/sounds/sfx/84__SFX_handUp03.wav"
Global Const $SKS_SFX_LAUGH_02 = "assets/sounds/sfx/55__SFX_laugh02.wav"
Global Const $SKS_SFX_DEBUFF_03 = "assets/sounds/sfx/73__SFX_debuff03.wav"
Global Const $SKS_SFX_WIND_SHORT = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SKS_SFX_WIND_LONG = "assets/sounds/sfx/93__SFX_windLong.wav"
Global Const $SKS_SFX_PROJ_HIT = "assets/sounds/sfx/91__SFX_projHit.wav"
Global Const $SKS_SFX_GUN_02 = "assets/sounds/sfx/23__SFX_gun02.wav"
Global Const $SKS_SFX_DROP_01 = "assets/sounds/sfx/33__SFX_drop01.wav"
Global Const $SKS_SFX_ALARM = "assets/sounds/sfx/71__SFX_alarm.wav"

; Couleurs de contour de fx.blink (RGB : le contour n'est pas un emetteur, il ne
; passe pas par la palette).
Global Const $SKS_BLINK_RGB_PINK = 0xE70C9A
Global Const $SKS_BLINK_RGB_YELLOW = 0xFFFF00

; Fond de bulle de t.say(str, bgColor) (RGB, $SKS_SAY A5) : « Au coin ! ».
Global Const $SKS_SAY_RGB_CORNER = 0xB00000

;--- Enseigner / Pointe de sagesse / Apprentissage avance --------------------

; Manager.hx:6884, TAction.Teach / BigTeach.
;
;     t.setAnim(TA_Explain);
;     t.setDir(0) > 500;
;     fx.symbols(t, Tx.T_Speach, 3, true, 0,-25);
;     400;
;     fx.airWave(t, 0);
;     t.setAnim(TA_Point);
;     fx.palmLight(t, c);
;     SBANK.teacherAttack04().play();
;     t.pull(0 ,-0.3, 500);
;     shake(0.5, 200);
;     150;
;     300 >> t.setAnim();
;     for(ns in affected) { ... }
Func SkillScore_BuildTeach($iSkillId, $iTarget)
    Local $aSteps[17][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_EXPLAIN, 0, 0, 0, 0, 0], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SYMBOLS, $SKS_WHO_TEACHER, "T_Speach", 3, "0,-25", 1, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, "0", $PAL_SOURCE, 0, 0], _
            [$SKS_POSE, $SKS_TA_POINT, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "", SkillScore_TeachColor($iSkillId), 0, 0], _
            [$SKS_SFX, $SKS_SFX_TEACHER_ATTACK_04, 0, 0, 0, 0, 0], _
            [$SKS_PULL, 0, -0.3, 500, 0, 0, 0], _
            [$SKS_SHAKE, 0.5, 200, 0, 0, 0, 0], _
            [$SKS_WAIT, 150, 0, 0, 0, 0, 1], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildTeachEach", 200, $SKS_EACH_AFFECTED, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Corps de boucle d'Enseigner, pour chaque eleve touche :
;
;     ns.setAnim(SA_Surprise);
;     ns.jump(2);
;     fx.flashBang(0.1, 100);
;     SBANK.bigHit02().play();
;     fx.slices(ns, 5, c);
;     200;
;     200 >> ns.updatePose();
;
; Les 200 ms d'attente font l'ecart entre deux eleves ($SKS_EACH, A2) ; le retour
; de pose est programme APRES elles, donc 400 ms apres le tour de l'eleve.
Func SkillScore_BuildTeachEach($iSkillId, $iTarget)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_EACH, 2, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.1, 100, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_02, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_EACH, "5", SkillScore_TeachColor($iSkillId), 0, 0], _
            [$SKS_AFTER, 400, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_EACH, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; var c = a==TAction.Teach ? 0x10EFEA : 0xFF0000;
Func SkillScore_TeachColor($iSkillId)
    If Int($iSkillId) = $ADVANCED_LEARNING_SKILL_ID Then Return $FX_COL_ORIG_PURE_RED
    Return $FX_COL_ORIG_TEACH
EndFunc

;--- La bosse des maths -----------------------------------------------------

; Manager.hx:6710, TAction.MathBump.
;
;     t.setAnim(TA_DoublePalm);
;     fx.airWave(t, t.getDir());
;     300;
;     fx.smokeBomb(s, 0xB3C0CE);
;     SBANK.bigHit01().play();
;     fx.slices(s, 3, 0x8080C0);
;     shake(1, 500);
Func SkillScore_BuildMathBump($iSkillId, $iTarget)
    Local $aSteps[9][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_DOUBLE_PALM, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, String($SKS_DIR_CURRENT), $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_01, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_TARGET, "3", $FX_COL_ORIG_MATH_SLICES, 0, 0], _
            [$SKS_SHAKE, 1, 500, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Changement de place ----------------------------------------------------

; Manager.hx:6213, TAction.Swap.
;
;     fx.hit(spt1.x-5, spt1.y+20, 0x8080FF);
;     fx.risingDots(spt1.x-5, spt1.y+25, 0x8080FF);
;     100;
;     fx.hit(spt2.x-5, spt2.y+20, 0x8080FF);
;     fx.risingDots(spt2.x-5, spt2.y+25, 0x8080FF);
;     SBANK.windShort().play();
;     t.setAnim(TA_PointCool);
;     for(s in slist) { s.jump(2); SBANK.handUp02().play(); 200; }
;     200;
;     t.say(T_SwapOneStudent) ; 400  /  t.say(T_SwapTwoStudents) ; 600
;     t.setAnim(TA_Wait);
;   else
;     for( s in slist ) s.updatePose();
;     t.setAnim();
;     200;
;
; spt est le coin ecran de la case ; l'eleve assis y est dessine a (0.5, 0.95)
; case, sa tete 12 plus bas : hit tombe a (+1, -2) de cette tete, risingDots a
; (+1, +3).
Func SkillScore_BuildSwap($iSkillId, $iTarget)
    Local $bTwo = (SkillScore_GetAffectedCount() > 1)
    Local $aSteps[17][$SAT_COLS] = [ _
            [$SKS_FX_XY, $TCS_GFX_HIT, $SKS_WHO_SEAT_A, "1,-2", $FX_COL_RISINGDOTS, "", 0], _
            [$SKS_FX_XY, $TCS_GFX_RISING_DOTS, $SKS_WHO_SEAT_A, "1,3", $FX_COL_RISINGDOTS, "", 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FX_XY, $TCS_GFX_HIT, $SKS_WHO_SEAT_B, "1,-2", $FX_COL_RISINGDOTS, "", 0], _
            [$SKS_FX_XY, $TCS_GFX_RISING_DOTS, $SKS_WHO_SEAT_B, "1,3", $FX_COL_RISINGDOTS, "", 0], _
            [$SKS_SFX, $SKS_SFX_WIND_SHORT, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildSwapEach", 200, $SKS_EACH_AFFECTED, 0, 0, 1], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_SAY, ($bTwo ? "T_SwapTwoStudents" : "T_SwapOneStudent"), 0, ($bTwo ? "name1" : "name"), ($bTwo ? "name2" : ""), 0, 0], _
            [$SKS_WAIT, ($bTwo ? 600 : 400), 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_WAIT, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildClearEach", 0, $SKS_EACH_AFFECTED, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SkillScore_BuildSwapEach($iSkillId, $iTarget)
    Local $aSteps[2][$SAT_COLS] = [ _
            [$SKS_JUMP, $SKS_WHO_EACH, 2, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_HAND_UP_02, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; « for(s in ...) s.updatePose(); » : la sous-partition commune des retours de pose.
Func SkillScore_BuildClearEach($iSkillId, $iTarget)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_SPOSE_CLEAR, $SKS_WHO_EACH, 0, 0, 0, 0, 0]]
    Return $aSteps
EndFunc

;--- Concentration ! / Hyper concentration ----------------------------------

; Manager.hx:6274, TAction.MoreAttention / BestMoreAttention.
;
;     var c = 0xE70C9A;
;     t.say(Tx.T_Concentrate);
;     500;
;     t.setAnim(TA_PointCool);
;     300;
;     fx.airWave(t, 0);
;     fx.palmLight(t, c, 0, 10);
;     100;
;     fx.multiHits(s, 6, c);
;     500;
;     t.setAnim(TA_Wait);
;     for(ns in affected) fx.blink(ns, c, 5, 1000);
;     for(ns in affected) {
;         ns.setAnim(SA_Write); fx.sacredHalo(ns, c); SBANK.powerUp04().play();
;         ns.jump(2); 800;
;     }
;     200;
;     for(ns in affected) ns.updatePose();
Func SkillScore_BuildConcentration($iSkillId, $iTarget)
    Local $aSteps[18][$SAT_COLS] = [ _
            [$SKS_SAY, "T_Concentrate", 0, "", "", 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, "0", $PAL_SOURCE, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "0,10", $FX_COL_ORIG_PINK, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_MULTI_HITS, $SKS_WHO_TARGET, "6", $FX_COL_ORIG_PINK, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_WAIT, 0, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildConcentrationBlink", 0, $SKS_EACH_AFFECTED, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildConcentrationEach", 800, $SKS_EACH_AFFECTED, 0, 0, 1], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_EACH, "SkillScore_BuildClearEach", 0, $SKS_EACH_AFFECTED, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SkillScore_BuildConcentrationBlink($iSkillId, $iTarget)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_BLINK, $SKS_WHO_EACH, $SKS_BLINK_RGB_PINK, 5, 1000, 0, 0]]
    Return $aSteps
EndFunc

Func SkillScore_BuildConcentrationEach($iSkillId, $iTarget)
    Local $aSteps[4][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_WRITE, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SACRED_HALO, $SKS_WHO_EACH, "", $FX_COL_ORIG_PINK, 0, 0], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_04, 0, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_EACH, 2, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Au tableau ! -----------------------------------------------------------

; Manager.hx:6573, TAction.GoToBoard. James est deja au repere ACT_SPOT (ACT_SPOT).
;
;     t.setDir(0); 200;
;     t.setAnim(TA_PointCool); 100;
;     t.say(Tx.T_ToTheBoard({_name:s.data.firstname})) > 800;
;     _listen();     -- t.setAnim(); 200; t.goto(DESK.x-1, DESK.y) > end;
;                       t.setDir(1); 100; t.setAnim(TA_Listen);
;     500;
;     s.goto(Const.BOARD) > end("student");
;     s.setAnim(SA_Talk);
;     1200;
;   else
;     t.setAnim(TA_Good);
;     1200 >> t.setAnim();
;     100;
;     t.say(Tx.T_AllRight);
;     1000;
;     s.setAnim();
;     s.seatBack() > 200;
;     500;
;     t.back(); end("student");
;
; _listen() est une partition a part, jouee EN MEME TEMPS : la marche de James
; vers le bureau est un $SKS_GOTO asynchrone, sa pose d'ecoute part 100 ms apres
; l'arrivee. Le retour de l'eleve a sa place se poursuit pendant la fin commune
; (t.back()) ; la riposte des eleves l'attend (SkillScore_IsStudentWalkPending).
Func SkillScore_BuildToTheBoard($iSkillId, $iTarget)
    Local $aSteps[26][$SAT_COLS] = [ _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "T_ToTheBoard", 0, "name", "", 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_AFTER, 200, 0, 0, 0, 0, 0], _
            [$SKS_GOTO, $SKS_GOTO_WAIT_STUDENT, 0, 1, $SKS_TA_LISTEN, 100, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_CALL, "SkillScore_CallStudentToBoard", 0, 0, 0, 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsStudentAtBoard", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_TALK, 0, 0, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_GOOD, 0, 0, 0, 0, 0], _
            [$SKS_AFTER, 1200, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "T_AllRight", 0, "", "", 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_CALL, "SkillScore_SendStudentBack", 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Hurler le cours / Inculquer --------------------------------------------

; Manager.hx:6614, TAction.HardTeach (5, 18, 19) / BigHardTeach (38, Inculquer).
; James est deja au pied de la colonne ($SKS_APPROACH_COLUMN).
;
;     t.goto({x:x, y:Const.RHEI-2}, 1.5) > end;
;     100;
;     t.setDir(0);
;     300;
;     fx.chargeGround(teacher, 0xFF6C00);
;     SBANK.powerUp03() (BigHardTeach) / powerUp01();
;     200;
;     shake(0.3, 1000);
;     t.setAnim(TA_ChargeFloat);
;     100;
;     fx.chargeBall(t.getHead().x-10, t.getHead().y+3, 32, 0xFA2B05, 1.5);
;     fx.chargeBall(t.getHead().x+4, t.getHead().y+6, 32, 0x0393FC, 1.5);
;     t.pull(0, -0.1, 300);
;     700;
;     t.say(Tx.T_BigAttack) > 300;
;     t.pull(0, -0.4, 100);
;     t.setAnim(TA_DoublePalm);
;     SBANK.explosionLong() (BigHardTeach) / explosion03();
;     fx.palmLight(t, 0x00FFFF);
;     fx.column(x, 1, teacher.cy-1, BigHardTeach ? 0xFF8000 : 0x00FFFF);
;     fx.flashBang(0.1, 1000);
;     shake(1,600);
;     700;
;     t.pull(0, 0, 250);
;     t.setAnim();
Func SkillScore_BuildShout($iSkillId, $iTarget)
    Local $bBig = (Int($iSkillId) = $SHOUT_INCULCATE_SKILL_ID)
    Local $aSteps[28][$SAT_COLS] = [ _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_CHARGE_GROUND, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_ORANGE_DARK, 0, 0], _
            [$SKS_SFX, ($bBig ? $SKS_SFX_POWER_UP_03 : $SKS_SFX_POWER_UP_01), 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_SHAKE, 0.3, 1000, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_CHARGE_FLOAT, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FX_XY, $TCS_GFX_CHARGE_BALL, $SKS_WHO_TEACHER, "-10,3", $FX_COL_ORIG_RED, "32,1.5", 0], _
            [$SKS_FX_XY, $TCS_GFX_CHARGE_BALL, $SKS_WHO_TEACHER, "4,6", $FX_COL_ORIG_BLUE, "32,1.5", 0], _
            [$SKS_PULL, 0, -0.1, 300, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "T_BigAttack", 0, "", "", 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_PULL, 0, -0.4, 100, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_DOUBLE_PALM, 0, 0, 0, 0, 0], _
            [$SKS_SFX, ($bBig ? $SKS_SFX_EXPLOSION_LONG : $SKS_SFX_EXPLOSION_03), 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_CYAN, 0, 0], _
            [$SKS_CALL, "SkillScore_PlayColumn", ($bBig ? $FX_COL_ORIG_ORANGE : $FX_COL_ORIG_CYAN), 0, 0, 0, 0], _
            [$SKS_FLASH, 0.1, 1000, 0, 0, 0, 0], _
            [$SKS_SHAKE, 1, 600, 0, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_PULL, 0, 0, 250, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Rappel a l'ordre -------------------------------------------------------

; Manager.hx:6653, TAction.Clean / Clean_0 / Clean_1.
;
;     var c = 0x70DF00;
;     fx.chargeGround(t, c);
;     300;
;     fx.smokeNova(t.getFeet(), 0x9EADC7, 1.0, true);
;     100;
;     t.setAnim(TA_Charge);
;     100;
;     fx.flashBang(0.1, 1500);
;     fx.chargeBall(t.getHead().x+8, t.getHead().y+3, 30, c, 0.9);
;     SBANK.powerUp03().play();
;     t.pull(0, -0.1, 400);
;     1000;
;     t.pull(0, -0.5, 200);
;     t.setAnim(TA_Palm);
;     fx.flashBang(0.5, 500);
;     fx.palmLight(t, c, 20,0);
;     t.say( Tx.T_Exclamation({_word:s.data.firstname}) );
;     fx.airWave(t, 0);
;     100;
;     _launch();     -- projLaunch(t, s, 0xFFFFFF, 5,2, 0.5), speed 4, projHit
;     end("projEnd");
;     SBANK.projHit().play();
;     SBANK.studentHit03().play();
;     fx.flashBang(0.3, 200);
;     shake(1.5, 600);
;     fx.surprise(s);
;     s.pull(0, -0.2, 100);
;     s.jump(2.5);
;     s.setAnim(SA_Surprise);
;   else
;     s.updatePose();
;     400 >> s.pull(0, 0, 400);
;     600 >> t.setAnim();
;     700 >> t.pull(0,0, 200);
;     cm.create(1000);
Func SkillScore_BuildOrderRecall($iSkillId, $iTarget)
    Local $aSteps[38][$SAT_COLS] = [ _
            [$SKS_FX, $TCS_GFX_CHARGE_GROUND, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_RECALL_GREEN, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SMOKE_NOVA, $SKS_WHO_TEACHER, "1.0,1", $FX_COL_ORIG_SMOKE_GREY, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_CHARGE, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FLASH, 0.1, 1500, 0, 0, 0, 0], _
            [$SKS_FX_XY, $TCS_GFX_CHARGE_BALL, $SKS_WHO_TEACHER, "8,3", $FX_COL_ORIG_RECALL_GREEN, "30,0.9", 0], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_03, 0, 0, 0, 0, 0], _
            [$SKS_PULL, 0, -0.1, 400, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_PULL, 0, -0.5, 200, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_PALM, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.5, 500, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "20,0", $FX_COL_ORIG_RECALL_GREEN, 0, 0], _
            [$SKS_SAY, "T_Exclamation", 0, "word", "", 0, 0], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, "0", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_PROJ, $PAL_WHITE, "5,2,0.5", 4, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_PROJ_HIT, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_STUDENT_HIT_03, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.3, 200, 0, 0, 0, 0], _
            [$SKS_SHAKE, 1.5, 600, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.2, 100, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2.5, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_AFTER, 400, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0, 400, 0, 0], _
            [$SKS_AFTER, 600, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_AFTER, 700, 0, 0, 0, 0, 0], _
            [$SKS_PULL, 0, 0, 200, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Grand nettoyage / Grand menage -----------------------------------------

; Manager.hx:6722, TAction.BigClean / OtherBigClean : les deux skills partagent
; cette partition dans l'original.
;
;     t.setAnim(TA_DoublePalm);
;     fx.airWave(t, t.getDir());
;     300;
;     for(s in affected) {
;         fx.rainLines(s, 0xFF6600);
;         200;
;         SBANK.bigHit04().play(0.7);
;         fx.flashBang(0.5, 300);
;         100;
;     }
Func SkillScore_BuildBigClean($iSkillId, $iTarget)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_DOUBLE_PALM, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, String($SKS_DIR_CURRENT), $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_EACH, "SkillScore_BuildBigCleanEach", 300, $SKS_EACH_AFFECTED, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SkillScore_BuildBigCleanEach($iSkillId, $iTarget)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SKS_FX, $TCS_GFX_RAIN_LINES, $SKS_WHO_EACH, "", $FX_COL_RAINLINES, 0, 0], _
            [$SKS_AFTER, 200, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_04, 0.7, 0, 0, 0, 0], _
            [$SKS_AFTER, 200, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.5, 300, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Reflechis un peu ! -----------------------------------------------------

; Manager.hx:6738, TAction.Cogitate.
;
;     t.setDir(0) > 500;
;     s.setAnim(SA_Surprise);
;     s.jump(2);
;     500;
;     fx.projDots(t,s, Const.LEARN_TXT_COLOR, 40);
;     1000;
;     s.setAnim(SA_Write);
;     200;
;     fx.shine(s, Const.LEARN_TXT_COLOR);
;     800;
;     t.setDir(2);
Func SkillScore_BuildThink($iSkillId, $iTarget)
    Local $aSteps[14][$SAT_COLS] = [ _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_BEAM, $TCS_GFX_PROJ_DOTS, $SKS_WHO_TEACHER, $SKS_WHO_TARGET, $FX_COL_ORIG_LEARN_TXT, "40", 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_WRITE, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SHINE, $SKS_WHO_TARGET, "", $FX_COL_ORIG_LEARN_TXT, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 2, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Choisir un chouchou ----------------------------------------------------

; Manager.hx:6755, TAction.ChoosePet, puis l'arrivee de l'etat (l. 5507).
;
;     t.setAnim(TA_PointCool);
;     400;
;     s.jump(2);
;     s.setAnim(SA_Happy);
;     SBANK.handUp03().play();
;     600;
;     SBANK.powerUp02().play();
;     fx.explosion(s, 0xFFFF00, 0.5);
;     300>>fx.blink(s, 0xFFFF00, 5, 1000);
;     200;
;   L_AddState(Pet) :
;     fx.word(s, data.name) > 300;     -- le nom de l'etat, pose par le jeu
;     SBANK.laugh02().play(0.5);
;     500;
;     showPetAction(s);                -- l'ecran de deblocage
;   else
;     s.updatePose();
Func SkillScore_BuildChoosePet($iSkillId, $iTarget)
    Local $aSteps[18][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_HAPPY, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_HAND_UP_03, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 600, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_02, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_EXPLOSION, $SKS_WHO_TARGET, "0.5", $FX_COL_ORIG_YELLOW, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_BLINK, $SKS_WHO_TARGET, $SKS_BLINK_RGB_YELLOW, 5, 1000, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_LAUGH_02, 0.5, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_CALL, "SkillScore_ShowPetUnlock", 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Transfert vital --------------------------------------------------------

; Manager.hx:6772, TAction.LifeTransfer.
;
;     t.setAnim(TA_Palm);
;   else
;     fx.projDots(t, s, 0x54B87E);
;     fx.projLines(s, t, 0xDB2456);
;     1000;
Func SkillScore_BuildVitalTransfer($iSkillId, $iTarget)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_PALM, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_BEAM, $TCS_GFX_PROJ_DOTS, $SKS_WHO_TEACHER, $SKS_WHO_TARGET, $FX_COL_ORIG_VITAL_GREEN, "", 0], _
            [$SKS_BEAM, $TCS_GFX_PROJ_LINES, $SKS_WHO_TARGET, $SKS_WHO_TEACHER, $FX_COL_PROJLINES, "", 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Exercice ---------------------------------------------------------------

; Manager.hx:6782, TAction.Exercice.
;
;     t.setDir(0)>500;
;     t.say(Tx.T_Exercice);
;     for( s in students ) s.jump(2)>50;
;     1000;
;     for( s in students ) s.updatePose()>100;
;
; La pose d'ecriture de l'etat « Exercice » vit ensuite hors de la partition
; (ExerciseWriting.au3), tant que l'etat est porte.
Func SkillScore_BuildExercise($iSkillId, $iTarget)
    Local $aSteps[8][$SAT_COLS] = [ _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "T_Exercice", 0, "", "", 0, 0], _
            [$SKS_EACH, "SkillScore_BuildJumpEach", 50, $SKS_EACH_CLASS, 0, 0, 1], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_EACH, "SkillScore_BuildClearEach", 100, $SKS_EACH_CLASS, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; « for( s in students ) s.jump(2) » : la sous-partition commune des sauts de
; toute la classe (Exercice, Sonnerie).
Func SkillScore_BuildJumpEach($iSkillId, $iTarget)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_JUMP, $SKS_WHO_EACH, 2, 0, 0, 0, 0]]
    Return $aSteps
EndFunc

;--- Documentaire -----------------------------------------------------------

; Manager.hx:6795, TAction.Projector.
;
;     t.say(Tx.T_Projector1);
;     1200;
;     t.setDir(1); 100; t.setDir(2); 300;
;     t.setAnim(TA_PointCool);
;     fx.crossFade(0x0, 1200, 200);
;     1200;
;     t.say();
;     t.setAnim(TA_Listen);
;     1400;
;     t.setAnim();
;     t.setDir(1); 100; t.setDir(0);
;     t.say(Tx.T_Projector2);
;     1000;
Func SkillScore_BuildDocumentary($iSkillId, $iTarget)
    Local $aSteps[20][$SAT_COLS] = [ _
            [$SKS_SAY, "T_Projector1", 0, "", "", 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 2, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_CROSSFADE, 1200, 200, 0x000000, 0, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "", 0, "", "", 0, 0], _
            [$SKS_POSE, $SKS_TA_LISTEN, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1400, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_Projector2", 0, "", "", 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Punition generale ------------------------------------------------------

; Manager.hx:6819, TAction.Exam.
;
;     t.setDir(0)>500;
;     t.say(Tx.T_Punishment1);
;     t.setAnim(TA_ChargeStand);
;     fx.explosion(t, 0xFF0000);
;     1000;
;     t.setAnim(TA_DoublePalm);
;     t.say(Tx.T_Punishment2);
;     shake(1,500);
;     fx.flashBang(0.4, 500);
;     for( s in students ) { s.setAnim(SA_Surprise); s.jump(3); 100; }
;     1000;
;     500 >> t.setAnim();
;     for( s in students ) s.setAnim(SA_Write);
;     300;
;   else
;     300;
;     for( s in students ) s.updatePose();
Func SkillScore_BuildGeneralPunishment($iSkillId, $iTarget)
    Local $aSteps[20][$SAT_COLS] = [ _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "T_Punishment1", 0, "", "", 0, 0], _
            [$SKS_POSE, $SKS_TA_CHARGE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_EXPLOSION, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_PURE_RED, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_DOUBLE_PALM, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_Punishment2", 0, "", "", 0, 0], _
            [$SKS_SHAKE, 1, 500, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.4, 500, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildPunishmentEach", 100, $SKS_EACH_CLASS, 0, 0, 1], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_AFTER, 500, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildWriteEach", 0, $SKS_EACH_CLASS, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_EACH, "SkillScore_BuildClearEach", 0, $SKS_EACH_CLASS, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SkillScore_BuildPunishmentEach($iSkillId, $iTarget)
    Local $aSteps[2][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_EACH, 3, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SkillScore_BuildWriteEach($iSkillId, $iTarget)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_WRITE, 0, 0, 0, 0]]
    Return $aSteps
EndFunc

;--- Coup de pouce ----------------------------------------------------------

; Manager.hx:6913, TAction.BonusKill.
;
;     t.say( Tx.T_ComeOn({_name:s.data.firstname}) );
;     t.setAnim(TA_PointCool);
;     800;
;     fx.blink(t, Const.LEARN_TXT_COLOR, 1, 500);
;     500 >> fx.blink(t, Const.LEARN_TXT_COLOR, 5, 400);
;     t.setAnim(TA_Charge);
;     fx.chargeBall(t.getBodyCenter().x+8, t.getBodyCenter().y-4, 30, Const.LEARN_TXT_COLOR, 1.5);
;     SBANK.powerUp04().play().tweenVolume(0,1500);
;     900;
;     SBANK.teacherAttack01().play();
;     SBANK.explosion01().play();
;     fx.flashBang(0.5, 500);
;     t.setAnim(TA_Palm);
;     fx.palmLight(t, Const.LEARN_TXT_COLOR);
;     100;
;     s.setAnim(SA_Surprise);
;     fx.multiHits(s, 5, Const.LEARN_TXT_COLOR);
;     s.jump(2);
;     s.pull(0, -0.3, 300);
;     400 >> s.pull(0,0, 500);
;     300;
Func SkillScore_BuildHelpingHand($iSkillId, $iTarget)
    Local $aSteps[25][$SAT_COLS] = [ _
            [$SKS_SAY, "T_ComeOn", 0, "name", "", 0, 0], _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_BLINK, $SKS_WHO_TEACHER, $CFG_TS_LEARN_COLOR, 1, 500, 0, 0], _
            [$SKS_AFTER, 500, 0, 0, 0, 0, 0], _
            [$SKS_BLINK, $SKS_WHO_TEACHER, $CFG_TS_LEARN_COLOR, 5, 400, 0, 0], _
            [$SKS_POSE, $SKS_TA_CHARGE, 0, 0, 0, 0, 0], _
            [$SKS_FX_XY, $TCS_GFX_CHARGE_BALL, $SKS_WHO_TEACHER, "8,-4," & $SKS_PT_BODY, $FX_COL_ORIG_LEARN_TXT, "30,1.5", 0], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_04, 0, 0, 0, 0, 0], _
            [$SKS_SFX_FADE, $SKS_SFX_POWER_UP_04, 0, 1500, 0, 0, 0], _
            [$SKS_WAIT, 900, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_TEACHER_ATTACK_01, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_EXPLOSION_01, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.5, 500, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_PALM, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_LEARN_TXT, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_MULTI_HITS, $SKS_WHO_TARGET, "5", $FX_COL_ORIG_LEARN_TXT, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.3, 300, 0, 0], _
            [$SKS_AFTER, 400, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0, 500, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Interroger -------------------------------------------------------------

; Manager.hx:7029, TAction.TestTeach.
;
;     var c = Const.LEARN_TXT_COLOR;
;     400;
;     t.setAnim(TA_PointCool);
;     t.say(Tx.T_BeginTeach({_name : s.data.firstname}));
;     800;
;     s.jump(2);
;     fx.surprise(s);
;     300;
;     t.setAnim(TA_Wait);
;     s.setAnim(SA_Talk);
;     100;
;     fx.symbols(s, Tx.T_Speach, 5, true, 0,-14);
;     1000;
;     t.setAnim(TA_Palm);
;     t.say(Tx.T_Good);
;     150;
;     fx.palmLight(t, c, 0, 10);
;     fx.flashBang(0.05, 200);
;     SBANK.teacherAttack03().play();
;     400;
;     shake(1, 400);
;     fx.smallExplosion(s, Const.LEARN_TXT_COLOR);
;     SBANK.bigHit02().play();
;     fx.flashBang(0.3, 400);
;     t.setAnim();
;     s.updatePose();
;     100;
Func SkillScore_BuildQuestion($iSkillId, $iTarget)
    Local $aSteps[30][$SAT_COLS] = [ _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_BeginTeach", 0, "name", "", 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_WAIT, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_TALK, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SYMBOLS, $SKS_WHO_TARGET, "T_Speach", 5, "0,-14", 1, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_PALM, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_Good", 0, "", "", 0, 0], _
            [$SKS_WAIT, 150, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "0,10", $FX_COL_ORIG_LEARN_TXT, 0, 0], _
            [$SKS_FLASH, 0.05, 200, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_TEACHER_ATTACK_03, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_SHAKE, 1, 400, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMALL_EXPLOSION, $SKS_WHO_TARGET, "", $FX_COL_ORIG_LEARN_TXT, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_02, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.3, 400, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Fusil hypodermique -----------------------------------------------------

; Manager.hx:7175, TAction.Pet_Sleep.
;
;     t.setDir(1); t.setAnim(TA_Pocket); 1000;
;     t.setDir(0); t.setAnim(TA_Gun); 500;
;     for(s in students) { s.jump(2); s.setAnim(SA_Surprise2); 50; }
;     500;
;     fx.flashBang(0.5, 700);
;     fx.palmLight(t, 0xFFFF00, 10, 4);
;     SBANK.gun02().play();
;     100>>SBANK.studentHit01().play();
;     s.pull(0, -0.15);
;     fx.multiHits(s, 2, 0xFFFFFF);
;     s.setAnim(SA_Surprise);
;     180;
;     fx.flashBang(0.8, 1000);
;     fx.palmLight(t, 0xFFFF00, 10, 4);
;     SBANK.gun02().play();
;     100>>SBANK.studentHit02().play();
;     s.pull(0, -0.4);
;     fx.multiHits(s, 2, 0xFFFFFF);
;     300;
;     fx.bubbles(s);
;     800;
;     s.pull(0, -0.1, 800);
;     s.setAnim(SA_EyesClosed); 500;
;     s.setAnim(); 100;
;     s.setAnim(SA_Surprise2); 200;
;     s.setAnim(SA_EyesClosed);
;   else
;     s.pull(0,0);
;     SBANK.drop01().play();
Func SkillScore_BuildHypoGun($iSkillId, $iTarget)
    Local $aSteps[40][$SAT_COLS] = [ _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_POCKET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_GUN, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_EACH, "SkillScore_BuildHypoGunEach", 50, $SKS_EACH_CLASS, 0, 0, 1], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_FLASH, 0.5, 700, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "10,4", $FX_COL_ORIG_YELLOW, 0, 0], _
            [$SKS_SFX, $SKS_SFX_GUN_02, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_STUDENT_HIT_01, 0, 0, 100, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.15, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_MULTI_HITS, $SKS_WHO_TARGET, "2", $PAL_WHITE, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_WAIT, 180, 0, 0, 0, 0, 1], _
            [$SKS_FLASH, 0.8, 1000, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "10,4", $FX_COL_ORIG_YELLOW, 0, 0], _
            [$SKS_SFX, $SKS_SFX_GUN_02, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_STUDENT_HIT_02, 0, 0, 100, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.4, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_MULTI_HITS, $SKS_WHO_TARGET, "2", $PAL_WHITE, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_BUBBLES, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.1, 800, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_EYES_CLOSED, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE2, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_EYES_CLOSED, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_DROP_01, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SkillScore_BuildHypoGunEach($iSkillId, $iTarget)
    Local $aSteps[2][$SAT_COLS] = [ _
            [$SKS_JUMP, $SKS_WHO_EACH, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE2, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Sonnerie ---------------------------------------------------------------

; Manager.hx:7223, TAction.Pet_Dring.
;
;     t.setDir(1); t.setAnim(TA_Pocket); 1000;
;     t.setAnim(); t.setDir(0); 100;
;     t.setAnim(TA_Point);
;     SBANK.windLong().play();
;     fx.airWave(t, t.getDir(), false);
;     t.say(Tx.T_WakeUp);
;     500;
;     SBANK.alarm().playLoop(3).tweenVolume(0.5, 4000);
;     shake(1.5, 1000);
;     fx.flashBang(0.5, 1000);
;     fx.palmLight(t, 0xFFB300);
;     for(s in students) { s.jump(2); 50; }
;   else
;     2000;
;     t.setDir(1); t.setAnim(TA_Pocket); 1000;
;     t.setAnim(); 200;
Func SkillScore_BuildSonnerie($iSkillId, $iTarget)
    Local $aSteps[24][$SAT_COLS] = [ _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_POCKET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_POINT, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_WIND_LONG, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, String($SKS_DIR_CURRENT), $PAL_SOURCE, 1, 0], _
            [$SKS_SAY, "T_WakeUp", 0, "", "", 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SFX_LOOP, $SKS_SFX_ALARM, 3, 0, 0.5, 4000, 0], _
            [$SKS_SHAKE, 1.5, 1000, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.5, 1000, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_AMBER, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildJumpEach", 50, $SKS_EACH_CLASS, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 2000, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_POCKET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Coup de coude ----------------------------------------------------------

; Manager.hx:7274, TAction.Pet_ElbowHit.
;
;     s.lookAt(0,0);
;     300;
;     fx.slices(s, 1, 0xFFFF00);
;     SBANK.bigHit01().play();
;     s.lookAt(1,0);
;     s.pull(0, -0.2, 200);
;   else
;     s.pull(0,0, 500);
;     s.lookAt(0,0);
;     500;
Func SkillScore_BuildElbowNudge($iSkillId, $iTarget)
    Local $aSteps[11][$SAT_COLS] = [ _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_TARGET, "1", $FX_COL_ORIG_YELLOW, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_01, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 1, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.2, 200, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0, 500, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Pichenette educative ---------------------------------------------------

; Manager.hx:7291, TAction.TeachingFlick. James est deja tout pres de l'eleve et
; tourne vers lui ($SKS_APPROACH_CLOSE).
;
;     t.goto(s.getClosePoint()); end;
;     t.setDirTo(s);
;     600;
;     fx.slices(s, 1);
;     s.pull(0, 0.1);
;     s.lookAt(0,1);
;     s.setAnim(SA_Surprise2);
;     SBANK.bigHit01().play();
;     200;
Func SkillScore_BuildFlick($iSkillId, $iTarget)
    Local $aSteps[9][$SAT_COLS] = [ _
            [$SKS_WAIT, 600, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_TARGET, "1", $PAL_SOURCE, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0.1, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE2, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 1, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_01, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Hypnotisme -------------------------------------------------------------

; Manager.hx:7320, TAction.Hypnotism.
;
;     t.setAnim(TA_DoublePalm);
;     SBANK.powerUp05().play();
;     fx.psyAttackTeacher(t, 0x00C6FF);
;     s.lookAt(0,0);
;     500;
;     s.setAnim(SA_Surprise2);
;     s.jump(3);
;     1000;
;     fx.bubbles(s);
Func SkillScore_BuildHypnosis($iSkillId, $iTarget)
    Local $aSteps[11][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_DOUBLE_PALM, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_05, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PSY_TEACHER, $SKS_WHO_TEACHER, "", $FX_COL_PSYATTACK_T, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE2, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 3, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_BUBBLES, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Explication apaisante --------------------------------------------------

; Manager.hx:7334, TAction.CoolTeach.
;
;     t.setAnim(TA_Explain);
;     fx.words(t, [Tx.T_Speach], 10, 1);
;     500;
;     SBANK.powerUp05().play();
;     fx.psyAttackTeacher(t, 0xFE5301);
;     s.lookAt(0,0);
;     1000;
;     s.setAnim(SA_Happy);
;     s.jump(2);
;     fx.shine(s, 0xFFFF00);
;     500;
Func SkillScore_BuildSoothing($iSkillId, $iTarget)
    Local $aSteps[13][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_EXPLAIN, 0, 0, 0, 0, 0], _
            [$SKS_WORDS, $SKS_WHO_TEACHER, "T_Speach", 10, 1, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_05, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PSY_TEACHER, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_SOOTHE, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_HAPPY, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SHINE, $SKS_WHO_TARGET, "", $FX_COL_ORIG_YELLOW, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Anecdote captivante ----------------------------------------------------

; Manager.hx:7350, TAction.Anecdote.
;
;     t.setAnim(TA_Explain);
;     t.say(Tx.T_OldStory1);
;     1500;
;     fx.crossFade(0x0,700,200);
;     800;
;     t.setDir(1);
;     t.setPos(t.cx+4, t.cy-1);
;     t.setAnim(TA_Listen);
;     t.say(Tx.T_OldStory2);
;     2000;
Func SkillScore_BuildOldStory($iSkillId, $iTarget)
    Local $aSteps[12][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_EXPLAIN, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_OldStory1", 0, "", "", 0, 0], _
            [$SKS_WAIT, 1500, 0, 0, 0, 0, 1], _
            [$SKS_CROSSFADE, 700, 200, 0x000000, 0, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_TELEPORT, 4, -1, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_LISTEN, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_OldStory2", 0, "", "", 0, 0], _
            [$SKS_WAIT, 2000, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Sacrifice --------------------------------------------------------------

; Manager.hx:7370, TAction.Sacrifice.
;
;     var c = 0xE36A6A;
;     t.setAnim(TA_ChargeStand);
;     fx.charge(t, c);
;     SBANK.powerUp03().play();
;     800;
;     t.setAnim(TA_ChargeFloat);
;     400;
;     SBANK.explosion02().play();
;     200>>SBANK.teacherHit01().play();
;     fx.multiHits(t, 5, c);
;     fx.dotsExplosion(t, c);
;     t.pull(0, 0.3, 300);
;     200>>t.setAnim(TA_ChargeStand);
;     fx.flashBang(0.5, 1000);
;     fx.projDots(t, s, c);
;     600;
;     fx.slices(s, 3);
;     SBANK.studentHit01();          -- sans .play() : bug corrige, le son est joue
;     SBANK.bigHit02().play();
;     s.pull(0, -0.1, 100);
;     fx.flashBang(0.7, 1000);
;     500;
;     t.setAnim();
Func SkillScore_BuildSacrifice($iSkillId, $iTarget)
    Local $aSteps[26][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_CHARGE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_CHARGE, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_SACRIFICE, 0, 0], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_03, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_CHARGE_FLOAT, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_EXPLOSION_02, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_TEACHER_HIT_01, 0, 0, 200, 0, 0], _
            [$SKS_FX, $TCS_GFX_MULTI_HITS, $SKS_WHO_TEACHER, "5", $FX_COL_ORIG_SACRIFICE, 0, 0], _
            [$SKS_FX, $TCS_GFX_DOTS_EXPLOSION, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_SACRIFICE, 0, 0], _
            [$SKS_PULL, 0, 0.3, 300, 0, 0, 0], _
            [$SKS_AFTER, 200, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_CHARGE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.5, 1000, 0, 0, 0, 0], _
            [$SKS_BEAM, $TCS_GFX_PROJ_DOTS, $SKS_WHO_TEACHER, $SKS_WHO_TARGET, $FX_COL_ORIG_SACRIFICE, "", 0], _
            [$SKS_WAIT, 600, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_TARGET, "3", $PAL_SOURCE, 0, 0], _
            [$SKS_SFX, $SKS_SFX_STUDENT_HIT_01, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_02, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.1, 100, 0, 0], _
            [$SKS_FLASH, 0.7, 1000, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Un peu de serieux ! ----------------------------------------------------

; Manager.hx:7400, TAction.Seriously. James est deja tout pres
; ($SKS_APPROACH_CLOSE).
;
;     t.goto(s.getClosePoint()); end;
;     for(s in affected) {
;         fx.slices(s, 1, 0xFF0000);
;         s.lookAt(0,1);
;         s.pull(-0.1, 0);
;         SBANK.bigHit03().play(1, -0.5);
;         fx.hit(s.getHead().x, s.getHead().y, 0xFF0000);
;         s.setAnim(SA_Surprise2);
;         400;
;         200>>s.pull(0,0, 200);
;         300>>s.lookAt(0,0);
;     }
;   else
;     for(s in affected) { s.pull(0,0, 200); s.lookAt(0,0); }
Func SkillScore_BuildSerious($iSkillId, $iTarget)
    Local $aSteps[4][$SAT_COLS] = [ _
            [$SKS_EACH, "SkillScore_BuildSeriousEach", 400, $SKS_EACH_AFFECTED, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildSeriousBack", 0, $SKS_EACH_AFFECTED, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les deux retards sont programmes APRES les 400 ms du corps de boucle : 600 et
; 700 ms apres le tour de l'eleve.
Func SkillScore_BuildSeriousEach($iSkillId, $iTarget)
    Local $aSteps[10][$SAT_COLS] = [ _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_EACH, "1", $FX_COL_ORIG_PURE_RED, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE2, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_EACH, 0, 1, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_EACH, -0.1, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_03, 1, -0.5, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_HIT, $SKS_WHO_EACH, "", $FX_COL_ORIG_PURE_RED, 0, 0], _
            [$SKS_AFTER, 600, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_EACH, 0, 0, 200, 0, 0], _
            [$SKS_AFTER, 700, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_EACH, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SkillScore_BuildSeriousBack($iSkillId, $iTarget)
    Local $aSteps[2][$SAT_COLS] = [ _
            [$SKS_OFFSET, $SKS_WHO_EACH, 0, 0, 200, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_EACH, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Question vicieuse ------------------------------------------------------

; Manager.hx:7426, TAction.BestTestTeach.
;
;     t.say( Tx.T_Exclamation({_word:s.data.firstname}) );
;     t.setAnim(TA_Point);
;     200;
;     s.lookAt(0,0);
;     s.setAnim(SA_Surprise2);
;     500;
;     t.setAnim(TA_Explain);
;     t.event(Tx.HardQuestion);
;     fx.words(t, [Tx.T_Speach], 10, 1.5);
;     SBANK.debuff03().play();
;     1200;
;     fx.surprise(s);
;     s.jump(2);
;     s.shake(0.1,1000);
;     s.say("...");
;     500;
;     s.shake(0.4,1000);
;     s.setAnim(SA_Surprise);
;     500;
;     s.say(Tx.S_Illumination);
;     s.setAnim(SA_VeryHappy);
;     s.pull(0, -0.3);
;     fx.dotsExplosion(s, 0xFFBF00);
;     fx.smokeBomb(s, 0x3C0000, -10);
;     SBANK.explosionLong().play();
;     500;
;   else
;     s.pull(0,0, 500);
Func SkillScore_BuildTrickQuestion($iSkillId, $iTarget)
    Local $aSteps[29][$SAT_COLS] = [ _
            [$SKS_SAY, "T_Exclamation", 0, "word", "", 0, 0], _
            [$SKS_POSE, $SKS_TA_POINT, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE2, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_EXPLAIN, 0, 0, 0, 0, 0], _
            [$SKS_EVENT, "HardQuestion", 0, 0, 0, 0, 0], _
            [$SKS_WORDS, $SKS_WHO_TEACHER, "T_Speach", 10, 1.5, 0, 0], _
            [$SKS_SFX, $SKS_SFX_DEBUFF_03, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2, 0, 0, 0, 0], _
            [$SKS_SSHAKE, $SKS_WHO_TARGET, 0.1, 1000, 0, 0, 0], _
            [$SKS_SSAY, $SKS_WHO_TARGET, "...", 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SSHAKE, $SKS_WHO_TARGET, 0.4, 1000, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SSAY, $SKS_WHO_TARGET, "S_Illumination", 1, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_VERY_HAPPY, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.3, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_DOTS_EXPLOSION, $SKS_WHO_TARGET, "", $FX_COL_ROW, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_TARGET, "-10", $FX_COL_ORIG_DARK_RED, 0, 0], _
            [$SKS_SFX, $SKS_SFX_EXPLOSION_LONG, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0, 500, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Explications -----------------------------------------------------------

; Manager.hx:7462, TAction.Pet_Explication : le chouchou p explique a la cible.
;
;     fx.surprise(s);
;     s.setAnim(SA_Surprise2);
;     200;
;     p.setAnim(SA_TalkHandUp);
;     SBANK.handUp01().play();
;     200;
;     fx.words(p, [Tx.T_Speach], 10, 1.7);
;     1200;
;     p.setAnim();
;     200;
;     fx.slices(s, 2, Const.LEARN_TXT_COLOR);
;     SBANK.teacherAttack03().play();
;     100;
;   else
;     p.updatePose();
Func SkillScore_BuildExplanations($iSkillId, $iTarget)
    Local $aSteps[16][$SAT_COLS] = [ _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE2, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_PET, $SKS_SA_TALK_HAND_UP, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_HAND_UP_01, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_WORDS, $SKS_WHO_PET, "T_Speach", 10, 1.7, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_PET, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_TARGET, "2", $FX_COL_ORIG_LEARN_TXT, 0, 0], _
            [$SKS_SFX, $SKS_SFX_TEACHER_ATTACK_03, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_PET, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Exclusion --------------------------------------------------------------

; Manager.hx:7510, TAction.Pet_Exclude, puis la sortie de classe (l. 5665).
;
;     SBANK.windLong().play();
;     t.setAnim(TA_PointCool);
;     100;
;     fx.surprise(s);
;     300;
;     t.say( Tx.T_ExcludeStudent({_name:s.data.firstname}) );
;     1000;
;     t.setAnim();
;     SBANK.studentHit03().play();
;     s.say("!!");
;     s.jump(2);
;     s.setAnim(SA_SurpriseSad);
;     s.pull(0, -0.1, 200);
;     400>>s.pull(0, 0, 200);
;     1500;
;     fx.cry(s, 30);
;     s.setAnim(SA_Cry);
;     SBANK.debuff03().play();
;     700;
;     s.cd.set("forceCry", 90);          -- StudentCry.au3
;   Les etats perdus (L_RemoveState), puis L_StudentGoOut :
;     s.jump(1);
;     500;
;     s.goto(Const.EXIT, 0.8) > end;     -- SkillScore_SendTargetOut, le marcheur
;     s.sprite.scaleX = 1;                  de sortie (StudentWalk) fait le reste
;     openDoor() > 500;
;     closeDoor(true);
;
; L_EndTeacherAction vient apres (St, methode 4853) : James attend la porte claquee
; pour se redresser et rentrer (StudentExclude_IsOver, SkillScore_BuildCutscene).
Func SkillScore_BuildExclusion($iSkillId, $iTarget)
    Local $aSteps[27][$SAT_COLS] = [ _
            [$SKS_SFX, $SKS_SFX_WIND_LONG, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_POINT_COOL, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TARGET, "", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "T_ExcludeStudent", 0, "name", "", 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_STUDENT_HIT_03, 0, 0, 0, 0, 0], _
            [$SKS_SSAY, $SKS_WHO_TARGET, "!!", 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE_SAD, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, -0.1, 200, 0, 0], _
            [$SKS_AFTER, 400, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0, 200, 0, 0], _
            [$SKS_WAIT, 1500, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_CRY, $SKS_WHO_TARGET, "30", $PAL_SOURCE, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_CRY, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_DEBUFF_03, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_CALL, "SkillScore_ForceTargetCry", 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_AreFeedbacksDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 1, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_CALL, "SkillScore_SendTargetOut", 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; La partition d'Exclusion joue-t-elle sur cet eleve ? Elle le fera sortir elle-meme.
Func SkillScore_IsExcluding($iStudent)
    If $g_iSkillScoreContext <> $SKS_CTX_SKILL Or Int($iStudent) <> $g_iSkillScoreTarget Then Return False
    If Not SkillAnim_IsSkillInList($g_aExclusionSkillIds, $g_iSkillScoreSkillId) Then Return False
    Return SatTimeline_IsActive($g_aSkillScoreTimeline)
EndFunc

; s.cd.set("forceCry", 90).
Func SkillScore_ForceTargetCry($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentCry_Force($g_iSkillScoreTarget)
EndFunc

; Les retours de jeu du skill (etats perdus) sont passes : les logs de l'original se
; jouent un par un.
Func SkillScore_AreFeedbacksDone()
    Return Not GameFeedback_IsQueueBusy()
EndFunc

; s.goto(Const.EXIT, 0.8) : la pose est levee (resetPose), l'exclu part. Rien si le
; skill n'a pas pu s'appliquer.
Func SkillScore_SendTargetOut($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = Int($g_iSkillScoreTarget)
    If Not StudentExclude_IsLeaving($iStudent) Then Return
    SkillScore_ClearStudentPose($iStudent)
    StudentExclude_Leave($iStudent)
EndFunc

;--- Rafale de savoir -------------------------------------------------------

; Manager.hx:7306, TAction.ExtensiveTeach.
;
;     t.setAnim(TA_Charge);
;     500;
;     t.setAnim(TA_DoublePalm);
;     fx.palmLight(t);
;     SBANK.teacherAttack04().play();
;     500;
;     SBANK.explosion01().play();
;     fx.row(num, 0x00FFFF);
Func SkillScore_BuildExtensiveTeach($iSkillId, $iTarget)
    Local $aSteps[10][$SAT_COLS] = [ _
            [$SKS_POSE, $SKS_TA_CHARGE, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_DOUBLE_PALM, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "", $PAL_SOURCE, 0, 0], _
            [$SKS_SFX, $SKS_SFX_TEACHER_ATTACK_04, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_EXPLOSION_01, 0, 0, 0, 0, 0], _
            [$SKS_CALL, "SkillScore_PlayTargetRow", $FX_COL_ORIG_CYAN, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; fx.row(y, col) de l'original part de la case du milieu de la salle
; (x = Std.int(RWID * 0.5)) et s'etend des deux cotes sur autant de cases. Le point
; ecran d'une case (isoToScreenStatic) est son coin : l'eleve qui y est assis a la
; tete 6 a gauche et 22 plus bas (cf. « Changement de place » : hit(spt.x-5,
; spt.y+20) tombe a (+1, -2) de sa tete).
Global Const $SKS_ROW_SPT_FROM_HEAD_X = 6
Global Const $SKS_ROW_SPT_FROM_HEAD_Y = -22

; Step CALL de « Rafale de savoir » : fx.row sur la rangee de l'eleve vise. On part
; de sa tete, on remonte au coin de sa case, puis on glisse le long de la rangee
; jusqu'a la colonne du milieu de la salle.
Func SkillScore_PlayTargetRow($iColor = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    Local $iStudent = Int($g_iSkillScoreTarget)
    If Not SkillScore_IsStudent($iStudent) Then Return
    Local $iHeadX = 0, $iHeadY = 0
    If Not SkillScore_GetWhoPoint($SKS_WHO_TARGET, $SKS_PT_HEAD, -1, $iHeadX, $iHeadY) Then Return
    Local $iHalf = Int($SKS_UNITS_ORIG_RWID * 0.5)
    Local $fCols = SkillScoreUnits_OrigXToCol($iHalf) - Number($g_aStudents[$iStudent][$STUDENT_COL])
    Local $fX = $iHeadX + $SKS_ROW_SPT_FROM_HEAD_X + ($fCols * Number($g_tScene[$SCENE_COLUMN_STEP_X]))
    Local $fY = $iHeadY + $SKS_ROW_SPT_FROM_HEAD_Y + ($fCols * Number($g_tScene[$SCENE_COLUMN_STEP_Y]))
    Fx_Row(Gfx_WorldToLayerX(SkillHop_RoundSigned($fX)), Gfx_WorldToLayerY(SkillHop_RoundSigned($fY)), Int($iColor), $iHalf)
EndFunc

;--- Au coin ! --------------------------------------------------------------

; Manager.hx:7257, TAction.Pet_ToTheCorner, puis L_CornerStart (l. 5799).
;
;     t.setDir(0);
;     t.say( Tx.T_Exclamation({_word:s.data.firstname}) );
;     t.setAnim(TA_Point);
;     200;
;     s.jump(1.5);
;     700;
;     t.say(Tx.T_ToTheCorner, 0xB00000);
;     t.setDir(1);
;     t.setAnim(TA_Point);
;     fx.airWave(t, t.getDir());
;     shake(0.3, 400);
;     500;
;   L_CornerStart :
;     getStudent(sid).goto(c);
;     1000;
;
; La marche jusqu'au coin, son retour a la fin de la punition (L_CornerEnd) et le
; choix du coin ne sont pas joues ici : ils suivent l'etat « Au coin »
; (StudentCorner.au3), que le skill pose a sa resolution. La partition ne garde que
; l'attente de L_CornerStart, pendant laquelle l'eleve se met en route.
Func SkillScore_BuildToTheCorner($iSkillId, $iTarget)
    Local $aSteps[15][$SAT_COLS] = [ _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_Exclamation", 0, "word", "", 0, 0], _
            [$SKS_POSE, $SKS_TA_POINT, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_TARGET, 1.5, 0, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SAY, "T_ToTheCorner", 0, "", "", $SKS_SAY_RGB_CORNER, 0], _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_POINT, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, String($SKS_DIR_CURRENT), $PAL_SOURCE, 0, 0], _
            [$SKS_SHAKE, 0.3, 400, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Contre attaque (geste Smite) ---------------------------------------------

; Manager.hx:6850, TAction.Smite. Aucun skill de l'original ne le porte chez nous :
; il est donne a « Contre attaque » (issue #1135), la riposte de James.
;
;     s.lookAt(0,0);
;     fx.words(t, [Tx.T_Speach], 5, 1);
;     t.setAnim(TA_Explain);
;     1000;
;     t.setAnim(TA_Palm);
;     fx.airWave(t, 0);
;     fx.palmLight(t, 0x60FF00, 4, 20);
;     SBANK.teacherAttack03().play();
;     300>>SBANK.teacherAttack02().play();
;     200;
;     SBANK.bigHit01().play();
;     s.lookAt(1,0);
;     s.pull(0.2, 0);
;     fx.slices(s, 1);
;     fx.flashBang(0.25,500);
;     s.setAnim(SA_Surprise);
;     300;
;     SBANK.bigHit02().play();
;     s.lookAt(-1,0);
;     s.pull(-0.1, 0);
;     fx.slices(s, 1);
;     fx.flashBang(0.5,500);
;     t.setAnim(TA_ChargeStand);
;   else
;     s.pull(0,0, 200);
;     s.lookAt(0,0);
;     s.updatePose();
;
; Le premier regard de cote est pose apres la surprise (cf. en-tete).
Func SkillScore_BuildSmite($iSkillId, $iTarget)
    Local $aSteps[28][$SAT_COLS] = [ _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_WORDS, $SKS_WHO_TEACHER, "T_Speach", 5, 1, 0, 0], _
            [$SKS_POSE, $SKS_TA_EXPLAIN, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_PALM, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, "0", $PAL_SOURCE, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_WHO_TEACHER, "4,20", $FX_COL_ORIG_SMITE_GREEN, 0, 0], _
            [$SKS_SFX, $SKS_SFX_TEACHER_ATTACK_03, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_TEACHER_ATTACK_02, 0, 0, 300, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_01, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 1, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0.2, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_TARGET, "1", $PAL_SOURCE, 0, 0], _
            [$SKS_FLASH, 0.25, 500, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_02, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, -1, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, -0.1, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_TARGET, "1", $PAL_SOURCE, 0, 0], _
            [$SKS_FLASH, 0.5, 500, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_CHARGE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_OFFSET, $SKS_WHO_TARGET, 0, 0, 200, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_TARGET, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- L'eleve au tableau (« Au tableau ! ») ----------------------------------

; L'eleve vise s'eleve de sa chaise et marche jusqu'au tableau (s.goto(BOARD)).
Global $g_iSkillScoreBoardStudent = -1
; L'eleve qui regagne sa chaise (s.seatBack()), suivi jusqu'a ce qu'il soit assis.
Global $g_iSkillScoreReturningStudent = -1

Func SkillScore_CallStudentToBoard($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iSkillScoreBoardStudent = -1
    If Not Scene_IsSchool() Then Return
    Local $iStudent = Int($g_iSkillScoreTarget)
    If Not SkillScore_IsStudent($iStudent) Then Return
    SkillScore_ClearStudentPose($iStudent)
    StudentWalk_StartWalkToSpot($iStudent, $NAV_SPOT_BOARD, $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL)
    ; Aucun marcheur cree (cas de repli) : on n'attend pas son arrivee.
    If StudentWalk_FindWalkerIndex($iStudent) >= 0 Then $g_iSkillScoreBoardStudent = $iStudent
EndFunc

Func SkillScore_IsStudentAtBoard()
    If $g_iSkillScoreBoardStudent < 0 Then Return True
    Return StudentWalk_IsStanding($g_iSkillScoreBoardStudent)
EndFunc

Func SkillScore_SendStudentBack($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = $g_iSkillScoreBoardStudent
    $g_iSkillScoreBoardStudent = -1
    If Not SkillScore_IsStudent($iStudent) Then Return
    If Not LateStudent_StartSeatWalk($iStudent) Then
        ; Trajet incalculable (place perdue, hors classe) : rassise seche.
        StudentWalk_SeatStudent($iStudent)
        Return
    EndIf
    $g_iSkillScoreReturningStudent = $iStudent
EndFunc

; Verrou de la riposte des eleves (StudentAttacks_HasPendingAnimations) : « Au
; tableau ! » en cours, ou son eleve qui n'a pas encore regagne sa chaise
; (end("student") de l'original).
Func SkillScore_IsStudentWalkPending()
    If SkillCast_IsActive() And SkillAnim_IsSkillInList($g_aToTheBoardSkillIds, $g_iSkillCastSkillId) Then Return True
    If $g_iSkillScoreReturningStudent < 0 Then Return False
    If StudentWalk_FindWalkerIndex($g_iSkillScoreReturningStudent) >= 0 Then Return True
    $g_iSkillScoreReturningStudent = -1
    Return False
EndFunc

;--- Assistant etranger (issue #1138) ----------------------------------------

; Manager.hx:7485, TAction.LangageAid.
;
;     assistant = new Iso(); ... assistant.fl_visible = false;
;     t.setDir(3); 400;
;     t.setAnim(TA_Point);
;     t.say(Tx.T_AssistantInvocation);
;     fx.charge(assistant, 0xA99EDA, 20);
;     SBANK.powerUp05().play();
;     1000;
;     SBANK.explosion01().play();
;     fx.flashBang(0.7, 500);
;     fx.smokeBomb(assistant, 0xA99EDA);
;     assistant.fl_visible = true;
;
; Le skill est applique d'abord : l'assistant tire au sort attend, invisible,
; que la partition le revele (SceneScore_CbForeignReveal).
Func SkillScore_BuildForeignAssistant($iSkillId, $iTarget)
    Local $aSteps[13][$SAT_COLS] = [ _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_FACE, 3, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_TA_POINT, 0, 0, 0, 0, 0], _
            [$SKS_SAY, "T_AssistantInvocation", 0, "", "", 0, 0], _
            [$SKS_FX, $TCS_GFX_CHARGE, $SKS_WHO_ASSISTANT, String($SCS_FOREIGN_CHARGE_COUNT), $FX_COL_ORIG_LAVENDER, 0, 0], _
            [$SKS_SFX, $SKS_SFX_POWER_UP_05, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_EXPLOSION_01, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.7, 500, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_ASSISTANT, "", $FX_COL_ORIG_LAVENDER, 0, 0], _
            [$SKS_CALL, "SceneScore_CbForeignReveal", 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0]]
    Return $aSteps
EndFunc

;--- Repli des skills sans mise en scene --------------------------------------

; Manager.hx:7551, le « default » de doTeacherAction, puis le repli qui suit le
; switch quand l'action n'a rien mis en file :
;
;     default :
;         debug("missing anim : "+a);
;     ...
;     if( start && cm.isEmpty() )
;         cm.create({
;             t.setDir(1)>100;
;             t.setDir(0)>500;
;             t.gotoXY(t.cx, t.cy-1)>end;
;             t.event(""+a);
;             t.setAnim(TA_Palm)>500;
;         });
;
; Joue par tout skill qui n'enregistre aucune partition ($SKS_MISSING_ANIM_BUILDER,
; SkillScore_Start). L'original affiche dans la bulle le nom de l'action ; celui
; du skill en tient lieu. Le skill est applique ensuite : chez l'original, ses
; effets sont les logs qui suivent cette file.
Func SkillScore_BuildMissingAnim($iSkillId, $iTarget)
    Local $sName = String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_NAME, ""))
    Local $aSteps[10][$SAT_COLS] = [ _
            [$SKS_FACE, 1, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_STEP, 0, -1, 0, 0, 0, 1], _
            [$SKS_EVENT, $sName, 0, 1, 0, 0, 0], _
            [$SKS_POSE, $SKS_TA_PALM, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0]]
    Return $aSteps
EndFunc
