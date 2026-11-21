#include-once

; Partitions des scenes hors skills (issue #1138), jouees par SceneScore.au3.
;
; Chacune transcrit un morceau de cm.create de Manager.hx (docs/client/src/), pas
; pour pas : memes attentes, memes couleurs, memes sons, volumes et
; panoramiques. Le source est recopie au-dessus de sa fonction. Notation : celle
; de SkillScore.au3 (« x > N » = x puis $SKS_WAIT N, « N >> x » = $SKS_AFTER N
; puis x). Les deplacements de James (« t.goto(...) > end ») sont joues par la
; cinematique de la scene, entre deux morceaux. Les choix purs viennent de
; SceneScoreRules.au3.

;--- Construction -----------------------------------------------------------

; Ajoute un pas en fin de partition.
Func SceneScoreBook_Add(ByRef $aSteps, $iKind, $v1 = 0, $v2 = 0, $v3 = 0, $v4 = 0, $v5 = 0, $iSync = 0)
    Local $iRow = UBound($aSteps)
    ReDim $aSteps[$iRow + 1][$SAT_COLS]
    $aSteps[$iRow][$SAT_KIND] = $iKind
    $aSteps[$iRow][$SAT_A1] = $v1
    $aSteps[$iRow][$SAT_A2] = $v2
    $aSteps[$iRow][$SAT_A3] = $v3
    $aSteps[$iRow][$SAT_A4] = $v4
    $aSteps[$iRow][$SAT_A5] = $v5
    $aSteps[$iRow][$SAT_SYNC] = $iSync
EndFunc

Func SceneScoreBook_Wait(ByRef $aSteps, $iMs)
    SceneScoreBook_Add($aSteps, $SKS_WAIT, $iMs, 0, 0, 0, 0, 1)
EndFunc

; SBANK.x().play(vol, pan) ; un volume nul joue a plein volume.
Func SceneScoreBook_Sfx(ByRef $aSteps, $sSfx, $fVolume = 0, $fPan = 0)
    SceneScoreBook_Add($aSteps, $SKS_SFX, $sSfx, $fVolume, $fPan)
EndFunc

; « N >> x » : le pas suivant ajoute part N ms plus tard.
Func SceneScoreBook_After(ByRef $aSteps, $iDelayMs)
    SceneScoreBook_Add($aSteps, $SKS_AFTER, $iDelayMs)
EndFunc

Func SceneScoreBook_Call(ByRef $aSteps, $sFunc, $v1 = 0, $v2 = 0, $v3 = 0)
    SceneScoreBook_Add($aSteps, $SKS_CALL, $sFunc, $v1, $v2, $v3)
EndFunc

; Une partition vide (un morceau qui n'a rien a jouer).
Func SceneScoreBook_Empty()
    Local $aSteps[0][$SAT_COLS]
    Return $aSteps
EndFunc

;--- Fin de cours (ring, l. 4654) -------------------------------------------

; Premier morceau, jusqu'au depart de James vers son bureau :
;
;     s.graphics.beginFill( win ? 0xFFFF84 : 0xFF0000, win ? 0.4 : 0.7 ) ;
;     s.blendMode = ADD ; tw.create(s, "alpha", 0, 3000) ;
;     setFocus(); shake(0.5, 1000);
;     popAt(pt.x, pt.y, Tx.RingSound, 0xFFFF00, false) > 100;
;     music.stop();
;     SBANK.ring().play(0.9, -0.7);
;     if( win ) { 500; fx.bigText(Tx.Win, 0xFFDF00, 2000);
;                 200>>SBANK.explosion02().play(); SBANK.applause().play(); }
;     else      { 500; fx.bigText(Tx.TimeOut, 0xDE0748, 2000);
;                 200>>SBANK.explosionLong().play(); }
;     fx.surprise(teacher); teacher.jump(2);
;     teacher.setDir(3); 900; teacher.setDir(0); 100;
;
; La cloche dissipe d'abord les malus de la classe (regle du jeu, issue #889).
Func SceneScoreBook_RingStart($iWin, $iArg2 = 0)
    Local $bWin = (Int($iWin) <> 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "SceneScore_CbRingClearStates")
    ; setFocus() : le voile du focus s'en va avec la cloche (issue #1200).
    SceneScoreBook_Call($aSteps, "FocusVeil_CbClear")
    SceneScoreBook_Add($aSteps, $SKS_VEIL, SceneScoreRules_RingVeilRgb($bWin), SceneScoreRules_RingVeilAlpha($bWin), _
            $SCS_RING_VEIL_MS)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 0.5, 1000)
    SceneScoreBook_Call($aSteps, "SceneScore_CbRingPop")
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Call($aSteps, "SceneScore_CbMusicStop")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_RING, $SCS_VOL_RING, $SCS_PAN_RING)
    SceneScoreBook_Wait($aSteps, 500)
    ; Le bandeau : le splash du jeu au lieu du bigText (issue #1175).
    SceneScoreBook_Add($aSteps, $SKS_SPLASH, SceneScoreRules_RingBigTextKey($bWin), _
            ($bWin ? $SCS_SPLASH_WIN_COLOR : $SCS_SPLASH_TIMEOUT_COLOR), _
            ($bWin ? $SCS_SPLASH_WIN_OUTLINE_COLOR : $SCS_SPLASH_TIMEOUT_OUTLINE_COLOR), _
            $SCS_SPLASH_RING_MS, $TCS_SPLASH_EDGE_LEFT)
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Sfx($aSteps, SceneScoreRules_RingBlastSfx($bWin))
    If $bWin Then SceneScoreBook_Sfx($aSteps, $SCS_SFX_APPLAUSE)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TEACHER, "", $PAL_SOURCE)
    SceneScoreBook_Add($aSteps, $SKS_TJUMP, 2)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 3)
    SceneScoreBook_Wait($aSteps, 900)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 100)
    Return $aSteps
EndFunc

; Deuxieme morceau, James a son bureau :
;
;     teacher.setDir(0); 200;
;     teacher.say(Tx.T_AllowExit); 300;
;     if( helper!=null ) helper.leave();
;     openDoor(); ringRun();
;     200 >> SBANK.crowd().play(0.4);
;     600; shake(1, 2000); 1000;
;     teacher.setDir(3); 800; teacher.setDir(0); 500;
;     teacher.say( win ? tg.m_endGameWin() : tg.m_endGameLose() ); 500;
Func SceneScoreBook_RingDismiss($iWin, $iArg2 = 0)
    Local $bWin = (Int($iWin) <> 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_AllowExit", 0, "")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperLeave")
    SceneScoreBook_Call($aSteps, "SceneScore_CbDoor", 1)
    SceneScoreBook_Call($aSteps, "SceneScore_CbRingRun")
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_CROWD, $SCS_VOL_CROWD)
    SceneScoreBook_Wait($aSteps, 600)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 1, 2000)
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 3)
    SceneScoreBook_Wait($aSteps, 800)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayRandom", SceneScoreRules_RingFinalGroup($bWin))
    SceneScoreBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

;--- Crise de nerfs (death, l. 4753) ----------------------------------------

; Premier morceau, James au poste d'attaque :
;
;     t.setDir(0);
;     SBANK.explosion03().play(); music.stop(); SBANK.death02().play(); 100;
;     SBANK.death01().play(0.7); t.setAnim(TA_ChargeStand); shake(1, 500); 1300;
;     t.setDir(2); shake(0.3, 4000); fx.dustCeil(200,100,200);
;     100 >> fx.charge(t, 0x0);
;     t.say(Tx.T_Death2); t.setAnim(TA_Crazy); 2000;
;     t.setAnim(TA_CrazyPose); SBANK.deathCry01().play(0.2); t.say(Tx.T_DeathCry); 300;
;     fx.smokeNova(t.getFeet(), 0x0, 0.7, 0.7);
;     SBANK.death03().play(0.4); fx.flashBang(1, 2000);
;     for(s in students) { s.setAnim(SA_Surprise); s.pull(0, -rnd(0.1,0.3), irnd(100,300)); }
;     800>>SBANK.explosionLong().play(); 1700;
;     for(s in students) s.pull(0, 0, 400);
;     800 >> fx.bigText(Tx.GameOver, 0xFF0000, 2000);
;     1000 >> SBANK.explosion02().play();
;     1000 >> fx.flashBang(0.7, 2000);
;     fx.smokeBomb(t, 0x0, -10);
;
; Le noir de l'original passe par la couche sombre du moteur
; ($FX_COL_ATTACK_BLACK). smokeNova recoit 0.7 comme « shrink » : une valeur non
; nulle, la fumee converge.
Func SceneScoreBook_DeathBreakdown($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_03)
    SceneScoreBook_Call($aSteps, "SceneScore_CbMusicStop")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DEATH_02)
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DEATH_01, $SCS_VOL_DEATH_01)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_CHARGE_STAND)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 1, 500)
    SceneScoreBook_Wait($aSteps, 1300)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 2)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 0.3, 4000)
    SceneScoreBook_Call($aSteps, "SceneScore_CbDustCeil", $SCS_DEATH_DUST_X, $SCS_DEATH_DUST_Y, $SCS_DEATH_DUST_RADIUS)
    SceneScoreBook_After($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_CHARGE, $SKS_WHO_TEACHER, "", $FX_COL_ATTACK_BLACK)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_Death2", 0, "")
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_CRAZY)
    SceneScoreBook_Wait($aSteps, 2000)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_CRAZY_POSE)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DEATH_CRY_01, $SCS_VOL_DEATH_CRY)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_DeathCry", 0, "")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMOKE_NOVA, $SKS_WHO_TEACHER, "0.7,1", $FX_COL_ATTACK_BLACK)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DEATH_03, $SCS_VOL_DEATH_03)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 1, 2000)
    SceneScoreBook_Add($aSteps, $SKS_EACH, "SceneScoreBook_DeathLiftEach", 0, $SKS_EACH_CLASS)
    SceneScoreBook_After($aSteps, 800)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_LONG)
    SceneScoreBook_Wait($aSteps, 1700)
    SceneScoreBook_Add($aSteps, $SKS_EACH, "SceneScoreBook_DeathDropEach", 0, $SKS_EACH_CLASS)
    SceneScoreBook_After($aSteps, 800)
    ; Le bandeau : le splash du jeu au lieu du bigText (issue #1175).
    SceneScoreBook_Add($aSteps, $SKS_SPLASH, "GameOver", $SCS_SPLASH_GAMEOVER_COLOR, $SCS_SPLASH_GAMEOVER_OUTLINE_COLOR, _
            $SCS_SPLASH_GAMEOVER_MS, $TCS_SPLASH_EDGE_NONE)
    SceneScoreBook_After($aSteps, 1000)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_02)
    SceneScoreBook_After($aSteps, 1000)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.7, 2000)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_TEACHER, "-10", $FX_COL_ATTACK_BLACK)
    Return $aSteps
EndFunc

; s.setAnim(SA_Surprise); s.pull(0, -Lib.rnd(0.1,0.3), Lib.irnd(100,300));
Func SceneScoreBook_DeathLiftEach($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE)
    SceneScoreBook_Call($aSteps, "SceneScore_CbDeathLift")
    Return $aSteps
EndFunc

; s.pull(0, 0, 400);
Func SceneScoreBook_DeathDropEach($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_OFFSET, $SKS_WHO_EACH, 0, 0, 400)
    Return $aSteps
EndFunc

; James a la porte :
;
;     t.fl_visible = false; t.say(); openDoor();
;     for(s in students) s.lookAt(-1,0);
;     400;
Func SceneScoreBook_DeathAtDoor($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_SAY, "", 0, "")
    SceneScoreBook_Call($aSteps, "SceneScore_CbDoor", 1)
    SceneScoreBook_Add($aSteps, $SKS_EACH, "SceneScoreBook_LookAwayEach", 0, $SKS_EACH_CLASS)
    SceneScoreBook_Wait($aSteps, 400)
    Return $aSteps
EndFunc

; Fin de la course dans le couloir :
;
;     t.say(); 400;
;     600 >> _allLook(1);
Func SceneScoreBook_DeathCorridorEnd($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_SAY, "", 0, "")
    SceneScoreBook_Wait($aSteps, 400)
    SceneScoreBook_After($aSteps, 600)
    SceneScoreBook_Add($aSteps, $SKS_EACH, "SceneScoreBook_LookTowardEach", 0, $SKS_EACH_CLASS)
    Return $aSteps
EndFunc

; Fin de la course dans la rue :
;
;     for(s in students) { 100; s.lookAt(-1,0); }
;     500;
;     for(s in students) { 100; s.lookAt(1,0); }
;     1000;
;
; La boucle $SKS_EACH sert le premier eleve tout de suite et attend 100 ms apres
; le dernier : meme duree totale que les « 100; » places en tete de boucle.
Func SceneScoreBook_DeathStreetEnd($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_EACH, "SceneScoreBook_LookAwayEach", 100, $SKS_EACH_CLASS, 0, 0, 1)
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_EACH, "SceneScoreBook_LookTowardEach", 100, $SKS_EACH_CLASS, 0, 0, 1)
    SceneScoreBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

; s.lookAt(-1, 0)
Func SceneScoreBook_LookAwayEach($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_LOOK, $SKS_WHO_EACH, -1, 0)
    Return $aSteps
EndFunc

; s.lookAt(1, 0)
Func SceneScoreBook_LookTowardEach($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_LOOK, $SKS_WHO_EACH, 1, 0)
    Return $aSteps
EndFunc

;--- Objets (UseObject, l. 7066) --------------------------------------------

; Eponge (TObject.Sponge) :
;
;     t.setDir(0) > 200;
;     t.setAnim(TA_Point);
;     SBANK.windShort().play();
;     launch();            // projLaunch(t, s, 0xFFD900, 5,4, 0.2), vitesse 8.5, projHit
;     end("projEnd");
;     SBANK.splash().play(0.3);
;     fx.dotsExplosion(s, 0x53A6AC);
;     s.setAnim(SA_Surprise);
;     300>>SBANK.studentHit02().play();
;     t.setAnim();
;     s.jump(2);
;     fx.hit(s.getHead().x, s.getHead().y);
;     fx.surprise(s);
;
; L'effet de jeu (malus dissipes, ennui) tombe a l'impact.
Func SceneScoreBook_Sponge($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_SHORT)
    SceneScoreBook_Add($aSteps, $SKS_PROJ, $FX_COL_ORIG_GOLD, $SCS_SPONGE_BOX, $SCS_SPONGE_SPEED, 0, 0, 1)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_SPLASH, $SCS_VOL_SPLASH)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_DOTS_EXPLOSION, $SKS_WHO_TARGET, "", $FX_COL_ORIG_SPONGE_WATER)
    SceneScoreBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_SURPRISE)
    SceneScoreBook_After($aSteps, 300)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_STUDENT_HIT_02)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_TARGET, 2)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_HIT, $SKS_WHO_TARGET, "", $FX_COL_HIT)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TARGET, "", $PAL_SOURCE)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSpongeHit")
    Return $aSteps
EndFunc

; Twinoide (TObject.SuperAttack_0/1), au lancer :
;
;     t.setDir(1);
;     t.setAnim(TA_Twinoid);
;     650>>SBANK.windShort().play(0.4);
;     1800;
;     t.setBuff(true);
;     SBANK.explosion03().play();
;     fx.nova(t.getFeet(), 0xFFD900, 1.5, BlendMode.ADD);
;     fx.flashBang(0.5, 1000);
;     shake(0.5, 1000);
;     600;
Func SceneScoreBook_TwinoidStart($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_TWINOID)
    SceneScoreBook_After($aSteps, 650)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_SHORT, $SCS_VOL_TWINOID_WIND)
    SceneScoreBook_Wait($aSteps, 1800)
    SceneScoreBook_Call($aSteps, "SceneScore_CbTwinoidBuff")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_03)
    SceneScoreBook_Add($aSteps, $SKS_FX_XY, $TCS_GFX_NOVA, $SKS_WHO_TEACHER, "0,0," & $SKS_PT_FEET, $FX_COL_ORIG_GOLD, "1.5")
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.5, 1000)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 0.5, 1000)
    SceneScoreBook_Wait($aSteps, 600)
    Return $aSteps
EndFunc

; Twinoide, a la fin de l'action :
;
;     SBANK.buff().play();
;     pop(t, odata.name, 0xFFFF00, false);
;     t.setAnim();
;     200;
Func SceneScoreBook_TwinoidEnd($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_BUFF)
    SceneScoreBook_Add($aSteps, $SKS_POP_TEXT, $SKS_WHO_TEACHER, SceneScoreBook_TwinoidName(), $SCS_TWINOID_NAME_RGB, 0, 0)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Wait($aSteps, 200)
    Return $aSteps
EndFunc

; odata.name : le nom de l'objet, tel que le HUD le montre.
Func SceneScoreBook_TwinoidName()
    Local $sName = Items_GetPopupNameByHudIndex(2)
    If $sName = "" Then $sName = "Twinoïde"
    Return $sName
EndFunc

; Boissons (TObject.Heal_0/1/2), au lancer :
;
;     if( t.hasPyjama() ) { t.setDir(3); 300; }
;     else { t.setDir(1); t.setAnim(TA_DrinkHeal1 | 2 | 3); 1700; }
;
; L'original ne regarde le pyjama que pour le verre ; chez nous aucune boisson n'a
; de clip en pyjama, la regle vaut pour les trois.
Func SceneScoreBook_DrinkStart($iPose, $iPyjama = 0)
    Local $aSteps[0][$SAT_COLS]
    If Int($iPyjama) <> 0 Then
        SceneScoreBook_Add($aSteps, $SKS_FACE, 3)
        SceneScoreBook_Wait($aSteps, $SCS_DRINK_PYJAMA_MS)
        Return $aSteps
    EndIf
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_POSE, Int($iPose))
    SceneScoreBook_Wait($aSteps, $SCS_DRINK_MS)
    Return $aSteps
EndFunc

; Boissons, a la fin de l'action : t.setAnim(); 200;
Func SceneScoreBook_DrinkEnd($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Wait($aSteps, 200)
    Return $aSteps
EndFunc

;--- Assistant etranger (l. 5039) -------------------------------------------

; L_TriggerObject(LangageAid, v, kill) : l'assistant encaisse un coup a la place
; de James. Retour de jeu, joue par la file de GameFeedback.au3.
;
;     fx.slices(assistant, 3, Const.ATK_TXT_COLOR);
;     100;
;     pop(assistant, "-"+v, Const.ATK_TXT_COLOR);
;     SBANK.bigHit01().play();
;     assistant.jump(2);
;     500;
;     if( kill ) {
;         fx.smokeBomb(assistant, 0x0, 8);
;         100>>fx.smokeBomb(assistant, 0x0, 0);
;         100>>fx.dotsExplosion(assistant, 0xFF0000, 1);
;         SBANK.explosion02().play();
;         assistant.destroy();
;     }
Func SceneScoreBook_ForeignAssistantHit($iDamage, $iKill)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SLICES, $SKS_WHO_ASSISTANT, String($SCS_FOREIGN_HIT_SLICES), $FX_COL_ORIG_ATK_TXT)
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_POP_TEXT, $SKS_WHO_ASSISTANT, SceneScoreRules_ForeignHitText($iDamage), $SCS_RGB_ATK_TXT, 0, 0)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_BIG_HIT_01)
    SceneScoreBook_Call($aSteps, "SceneScore_CbForeignJump", 2)
    SceneScoreBook_Wait($aSteps, 500)
    If Int($iKill) = 0 Then Return $aSteps
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_ASSISTANT, "8", $FX_COL_ATTACK_BLACK)
    SceneScoreBook_After($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_ASSISTANT, "0", $FX_COL_ATTACK_BLACK)
    SceneScoreBook_After($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_DOTS_EXPLOSION, $SKS_WHO_ASSISTANT, "1", $FX_COL_ORIG_PURE_RED)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_02)
    SceneScoreBook_Call($aSteps, "SceneScore_CbForeignDestroy")
    Return $aSteps
EndFunc

;--- Assistants de cours (l. 5146, l. 5205) ---------------------------------

; L'appel d'un assistant (L_ChooseHelper) :
;
;     teacher.setDir(2); teacher.setAnim(TA_Phone);
;     200>>SBANK.windShort(0.2);
;     700>>_phone();          // fx.words(teacher, ["Bip"], 6, 2) + six bip02
;     1600;
;     teacher.say( call[0] ); 1000;
;     teacher.setDir(1); 400;
;     fx.flashBang(0.5, 1400);
;     teacher.say( call[1] ); 1000;
;     SBANK.windLong().play(0.3, -0.5);
;     tw.create(photo, "x", tx, TBurnOut, 400).onEnd = {
;         SBANK.explosion02(0.5); shake(1,400); cm.signal(); }
;     end; 300;
;     100>>SBANK.handUp01(1);
;     announce( Tx.HelperCalled({_name:...}) );
;     600;
;     teacher.setAnim(TA_PhoneOff); 500;
;
; La photo est la carte de l'assistant (AssistantComposit), qui glisse en
; $ASSIST_SLIDE_DURATION_MS ; l'annonce est son texte « Invocation : ... ! ».
; Bug de l'original corrige : il ne lit que call[0] et call[1], alors que l'appel
; de Tizoc a trois repliques dans ses textes (« Oui, c'est ca, salle 42. » ne
; s'affichait jamais). Les repliques au-dela de la deuxieme suivent, une seconde
; chacune.
Func SceneScoreBook_HelperCall($iRoster, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    Local $aCall = SceneScoreRules_SplitCall(L10n_Get(AssistantInvocation_GetHelperCallKey(Int($iRoster))))
    SceneScoreBook_Add($aSteps, $SKS_FACE, 2)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_PHONE)
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_SHORT, $SCS_VOL_PHONE_WIND_SHORT)
    SceneScoreBook_After($aSteps, 700)
    SceneScoreBook_Add($aSteps, $SKS_WORDS, $SKS_WHO_TEACHER, "PhoneDialNoise", $SCS_PHONE_BIPS, $SCS_PHONE_WORDS_SPEED)
    SceneScoreBook_After($aSteps, 700)
    SceneScoreBook_Call($aSteps, "SceneScore_CbPhoneBips")
    SceneScoreBook_Wait($aSteps, 1600)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayText", $aCall[0])
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Wait($aSteps, 400)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.5, 1400)
    For $i = 1 To UBound($aCall) - 1
        SceneScoreBook_Call($aSteps, "SceneScore_CbSayText", $aCall[$i])
        SceneScoreBook_Wait($aSteps, 1000)
    Next
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_LONG, $SCS_VOL_PHONE_WIND_LONG, $SCS_PAN_PHONE_WIND_LONG)
    SceneScoreBook_Call($aSteps, "AssistantInvocation_ShowComposit")
    SceneScoreBook_Wait($aSteps, $ASSIST_SLIDE_DURATION_MS)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_02, $SCS_VOL_PHONE_BLAST)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 1, 400)
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_After($aSteps, 100)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_HAND_UP_01)
    SceneScoreBook_Call($aSteps, "AssistantInvocation_ShowText")
    SceneScoreBook_Wait($aSteps, 600)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_PHONE_OFF)
    SceneScoreBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; Peggy, deux eleves battus ou plus dans le tour (L_TriggerHelper(Peggy)) :
;
;     fx.smallExplosion(helper, 0xFFFF00);
;     helper.jump(2);
;     helper.say(Tx.PeggyTriggered);
;     500;
;     for(sid in p) fx.rainDots(getStudent(sid), 0xFFFF00);
;     1000;
Func SceneScoreBook_PeggyTriggered($aDefeated)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMALL_EXPLOSION, $SKS_WHO_HELPER, "", $FX_COL_ORIG_YELLOW)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperJump", 2)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperSay", "PeggyTriggered")
    SceneScoreBook_Wait($aSteps, 500)
    For $i = 0 To UBound($aDefeated) - 1
        SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_RAIN_DOTS, Int($aDefeated[$i]), "", $FX_COL_ORIG_YELLOW)
    Next
    SceneScoreBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

; Mme Muzot, la directrice, dissipe un malus a son arrivee dans un rang
; (L_TriggerHelper(Director)) :
;
;     helper.say(Tx.DirectorTriggered);
;     shake(1.5, 600);
;     500;
;     for(s in slist) { fx.slices(s, 3, 0xFF0000); SBANK.studentHit01(0.7); 200; }
Func SceneScoreBook_DirectorTriggered($aStudents)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperSay", "DirectorTriggered")
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 1.5, 600)
    SceneScoreBook_Wait($aSteps, 500)
    For $i = 0 To UBound($aStudents) - 1
        SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SLICES, Int($aStudents[$i]), "3", $FX_COL_ORIG_PURE_RED)
        SceneScoreBook_Sfx($aSteps, $SCS_SFX_STUDENT_HIT_01, $SCS_VOL_DIRECTOR_HIT)
        SceneScoreBook_Wait($aSteps, 200)
    Next
    Return $aSteps
EndFunc

; Monsieur Nuke (Duke chez l'original), deux eleves battus dans le tour
; (L_TriggerHelper(Skeleton)) :
;
;     fx.chargeGround(helper, 0x62B0FF);
;     500>>helper.say(Tx.DukeTriggered1);
;     200>>SBANK.powerUp01(0.5);
;     fx.blink(helper, 0xFFFF00, 4, 700);
;     1200;
;     shake(0.5, 800);
;     fx.flashBang(0.2, 1000);
;     fx.explosion(helper, 0x62B0FF);
;     SBANK.explosion01(1);
;     1000;
;     helper.event(Tx.DukeTriggered2);
;     1000;
Func SceneScoreBook_DukeTriggered()
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_CHARGE_GROUND, $SKS_WHO_HELPER, "", $FX_COL_CHARGEGND)
    SceneScoreBook_After($aSteps, 500)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperSay", "DukeTriggered1")
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_POWER_UP_01, $SCS_VOL_DUKE_POWER)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperBlink", $SCS_BLINK_RGB_YELLOW, 4, 700)
    SceneScoreBook_Wait($aSteps, 1200)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 0.5, 800)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.2, 1000)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_EXPLOSION, $SKS_WHO_HELPER, "", $FX_COL_CHARGEGND)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_01)
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperSay", "DukeTriggered2", 1)
    SceneScoreBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

; Eddy bloque un coup d'eleve (L_TriggerHelper(Eddy)) :
;
;     helper.say(Tx.EddyTriggered);
;     500;
;     fx.blink(teacher, 0xFFFFFF, 3, 800);
;     800;
Func SceneScoreBook_EddyTriggered()
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperSay", "EddyTriggered")
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_BLINK, $SKS_WHO_TEACHER, $SCS_BLINK_RGB_WHITE, 3, 800)
    SceneScoreBook_Wait($aSteps, 800)
    Return $aSteps
EndFunc

; Tizoc sauve James de la crise de nerfs (L_TriggerHelper(Einstein)) :
;
;     var c = 0x80FF00;
;     200;
;     helper.gotoXY(teacher.cx-1, teacher.cy); end;
;     teacher.setAnim(); teacher.setDir(3);
;     helper.say(Tx.TizocTriggered);
;     fx.flashBang(0.3, 1000);
;     100;
;     fx.charge(helper, c);
;     400>>teacher.setAnim(TA_PointCool);
;     SBANK.powerUp03(1);
;     1300;
;     teacher.setAnim();
;     fx.dotsExplosion(teacher, c, 0.5);
;     SBANK.heal01(1);
;     pop(teacher, "+3", c, false);
;     fx.flashBang(0.3, 1000);
;     1500;
;     helper.leave();
;     400;
;     teacher.say(Tx.ThanksTizoc);
;     800;
;     teacher.setDir(2);
;     200;
Func SceneScoreBook_TizocTriggered($iHp)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperGoToTeacher")
    SceneScoreBook_Add($aSteps, $SKS_WAIT_UNTIL, "SceneScore_IsHelperArrived", 4000, 0, 0, 0, 1)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 3)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperSay", "TizocTriggered")
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.3, 1000)
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_CHARGE, $SKS_WHO_HELPER, "", $FX_COL_ORIG_TIZOC_GREEN)
    SceneScoreBook_After($aSteps, 400)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT_COOL)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_POWER_UP_03)
    SceneScoreBook_Wait($aSteps, 1300)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_DOTS_EXPLOSION, $SKS_WHO_TEACHER, "0.5", $FX_COL_ORIG_TIZOC_GREEN)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_HEAL_01)
    SceneScoreBook_Add($aSteps, $SKS_POP_TEXT, $SKS_WHO_TEACHER, SceneScoreRules_PlusText($iHp), $SCS_TIZOC_RGB, 0, 0)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.3, 1000)
    SceneScoreBook_Wait($aSteps, 1500)
    SceneScoreBook_Call($aSteps, "SceneScore_CbHelperLeave")
    SceneScoreBook_Wait($aSteps, 400)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "ThanksTizoc", 0, "")
    SceneScoreBook_Wait($aSteps, 800)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 2)
    SceneScoreBook_Wait($aSteps, 200)
    Return $aSteps
EndFunc

;--- Classe et couloir ------------------------------------------------------

; Un eleve sort de la classe (L_StudentGoOut, l. 5665), retour de jeu :
;
;     s.jump(1); 500;
;     s.goto(Const.EXIT, forceCry ? 0.8 : 1.8) > end;
;     openDoor() > 500; closeDoor(true);
;
; La marche jusqu'a la porte, son ouverture et la porte claquee sont celles du
; marcheur de sortie (StudentWalk, StudentExclude_*).
Func SceneScoreBook_StudentGoOut()
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_EACH, 1)
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Call($aSteps, "SceneScore_CbStudentGoOut")
    Return $aSteps
EndFunc

; On frappe a la porte (L_StudentGoBack, l. 5676) :
;
;     SBANK.knock().play(0.6, -0.7);
;     fx.symbols(door.iso, Tx.DoorKnockSound, 3, true);
;     300;
;     t.setAnim(); t.setDir(3);
;     1000;
;     openDoor() > 300;
Func SceneScoreBook_StudentKnock($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_KNOCK, $SCS_VOL_KNOCK, $SCS_PAN_KNOCK)
    SceneScoreBook_Call($aSteps, "SceneScore_CbDoorSymbols")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 3)
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Call($aSteps, "SceneScore_CbDoor", 1)
    SceneScoreBook_Wait($aSteps, 300)
    Return $aSteps
EndFunc

; Le retardataire est arrive devant James : teacher.setDir(0); 200;
Func SceneScoreBook_LateFaceStudent($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 200)
    Return $aSteps
EndFunc

; James l'attend, bras croises : teacher.setAnim(TA_Wait); 600;
Func SceneScoreBook_LateWait($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_WAIT)
    SceneScoreBook_Wait($aSteps, 600)
    Return $aSteps
EndFunc

; Le mot de retard lu (end("message")) :
;
;     SBANK.actionSelect().play();
;     s.setAnim(); 200;
;     teacher.say("..."); 200;
;     s.say("..."); 600;
;     teacher.setAnim(TA_PointCool); teacher.say(); 300;
;     s.say();
Func SceneScoreBook_LateTalk($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_ACTION_SELECT)
    SceneScoreBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_TARGET)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayText", "...")
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Add($aSteps, $SKS_SSAY, $SKS_WHO_TARGET, "...", 0)
    SceneScoreBook_Wait($aSteps, 600)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT_COOL)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "", 0, "")
    SceneScoreBook_Wait($aSteps, 300)
    Return $aSteps
EndFunc

; L'eleve recu s'annonce (L_StudentGoBack, branche newbie, l. 5737, issue #1187) :
;
;     s.event(s.male() ? NewStudentAnnounceMale : NewStudentAnnounceFemale, 0x697D1A);
;     s.updateDir(1,0);
;     fx.charge(s, 0xB0D12C);
;     1000 >> fx.blink(s, 0xCFFF9F, 8, 3000);
;     SBANK.powerUp02().play(1, -0.6);
;     1600;
Func SceneScoreBook_NewbieAnnounce($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "BonusStudent_CbAnnounce")
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_CHARGE, $SKS_WHO_TARGET, "", $FX_COL_CHARGE)
    SceneScoreBook_After($aSteps, $SCS_NEWBIE_BLINK_DELAY_MS)
    SceneScoreBook_Add($aSteps, $SKS_BLINK, $SKS_WHO_TARGET, $SCS_NEWBIE_BLINK_RGB, $SCS_NEWBIE_BLINK_COUNT, $SCS_NEWBIE_BLINK_MS)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_POWER_UP_02, 1, $SCS_PAN_NEWBIE_POWER_UP)
    SceneScoreBook_Wait($aSteps, $SCS_NEWBIE_ANNOUNCE_MS)
    Return $aSteps
EndFunc

; ... devant James : s.updateDir(-1,0); s.setAnim(SA_Grin); teacher.setDir(0); 200;
Func SceneScoreBook_NewbieFaceTeacher($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_TARGET, $SKS_SA_GRIN)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 200)
    Return $aSteps
EndFunc

; Sans cadeau, le message lu (end("message")) :
;
;     teacher.say(Tx.T_WelcomeNewStudent({_name:s.data.firstname}));
;     1500; teacher.say();
;     teacher.setAnim(TA_PointCool); 100;
;     s.jump(2); fx.surprise(s); SBANK.studentHit01().play(0.5);
;     300;
Func SceneScoreBook_NewbieWelcome($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_WelcomeNewStudent", 0, "name", "")
    SceneScoreBook_Wait($aSteps, $SCS_NEWBIE_WELCOME_MS)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "", 0, "")
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT_COOL)
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_TARGET, 2)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TARGET, "", $PAL_SOURCE)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_STUDENT_HIT_01, $SCS_VOL_NEWBIE_HIT)
    SceneScoreBook_Wait($aSteps, 300)
    Return $aSteps
EndFunc

; Avec cadeau ($iGift = index HUD du consommable), le message lu :
;
;     400; s.say(Tx.GiveGift); 1500; s.say();
;     t.event(nom de l'objet, 0x3D2C5C);
;     fx.blink(t, 0xFFD900, 4, 1000);
;     _onGift();
;     500;
;     teacher.setDir(1); teacher.setAnim(TA_Pocket);
;     800 >> teacher.setAnim(); 900 >> teacher.setDir(0);
;     1000;
; L'objet rejoint la barre a _onGift (BonusStudent_CbGiftShown, issue #1336).
Func SceneScoreBook_NewbieGift($iGift = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Wait($aSteps, 400)
    SceneScoreBook_Add($aSteps, $SKS_SSAY, $SKS_WHO_TARGET, "GiveGift", 1)
    SceneScoreBook_Wait($aSteps, $SCS_NEWBIE_WELCOME_MS)
    SceneScoreBook_Call($aSteps, "BonusStudent_CbStudentSayClear")
    SceneScoreBook_Add($aSteps, $SKS_EVENT, Items_GetPopupNameByHudIndex(Int($iGift)), 0, 1, $SCS_ITEM_EVENT_RGB)
    SceneScoreBook_Add($aSteps, $SKS_BLINK, $SKS_WHO_TEACHER, $SCS_ITEM_BLINK_RGB, $SCS_ITEM_BLINK_COUNT, $SCS_ITEM_BLINK_MS)
    SceneScoreBook_Call($aSteps, "BonusStudent_CbGiftShown")
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POCKET)
    SceneScoreBook_After($aSteps, 800)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_After($aSteps, 900)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

; James repart au tableau : teacher.setAnim();
Func SceneScoreBook_TeacherRest($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    Return $aSteps
EndFunc

; Le livreur remet le colis (L_Bought en classe, l. 5333) :
;
;     l.sayDelivered(); 900;
;     teacher.setAnim(TA_PointCool); 200;
;     l.setPackage(false); _onBuy(); 300;
;     teacher.setDir(1); teacher.setAnim(TA_Pocket);
;     800 >> teacher.setAnim();
;     900 >> teacher.setDir(0);
;     400;
;     l.ambiant(); l.goto(Const.EXIT, 0.8);
;
; James attend la fin de ses deux gestes differes ; il reste a sa place.
Func SceneScoreBook_LivreurDeliver($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "Livreur_CbSay")
    SceneScoreBook_Wait($aSteps, 900)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT_COOL)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Call($aSteps, "Livreur_CbDropParcel")
    SceneScoreBook_Call($aSteps, "Livreur_CbOnBuy")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POCKET)
    SceneScoreBook_After($aSteps, 800)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_After($aSteps, 900)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 400)
    SceneScoreBook_Call($aSteps, "Livreur_CbLeave")
    SceneScoreBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; Plus de choix (TAction.MoreSlots, l. 6257), sur place :
;
;     if( start )
;         t.setDir(1); t.setAnim(TA_Pocket); 500;
;         t.setAnim(TA_Listen);
;     else
;         1000;
Func SceneScoreBook_MoreSlots($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POCKET)
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_LISTEN)
    SceneScoreBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

; Geste d'achat de James (TAction.Buy, l. 6344), sur place :
;
;     if( at(Class) || at(Home) ) {
;         t.setDir(3); 300;
;         if( !t.hasPyjama() ) { t.pull(-0.2, 0); t.setAnim(TA_Point); fx.airWave(t, teacher.getDir()); }
;     } else {
;         t.setDir(0); 300;
;         t.pull(0, -0.2); t.setAnim(TA_Point); fx.airWave(t, teacher.getDir());
;     }
;     200;
;     t.say(Tx.T_Exclamation({_word:odata.name}));
;     600;
;     t.pull(0, 0, 200); 100;
;     t.setAnim();
;
; $iPlace : $LIVREUR_PLACE_* ; $iPyjama : James est en pyjama (maison).
Func SceneScoreBook_Buy($iPlace = 0, $iPyjama = 0)
    Local $iDir = 0, $fPullX = 0, $fPullY = 0, $bPoint = False
    LivreurRules_BuyGesture(Int($iPlace), (Int($iPyjama) <> 0), $iDir, $fPullX, $fPullY, $bPoint)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, $iDir)
    SceneScoreBook_Wait($aSteps, $LIVREUR_BUY_TURN_MS)
    If $bPoint Then
        SceneScoreBook_Add($aSteps, $SKS_PULL, $fPullX, $fPullY, 0)
        SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT)
        SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, String($SKS_DIR_CURRENT), $PAL_SOURCE, 0)
    EndIf
    SceneScoreBook_Wait($aSteps, $LIVREUR_BUY_POINT_MS)
    SceneScoreBook_Call($aSteps, "Livreur_CbSayBuy")
    SceneScoreBook_Wait($aSteps, $LIVREUR_BUY_SAY_MS)
    SceneScoreBook_Add($aSteps, $SKS_PULL, 0, 0, $LIVREUR_BUY_PULL_BACK_MS)
    SceneScoreBook_Wait($aSteps, $LIVREUR_BUY_END_MS)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    Return $aSteps
EndFunc

; Remise du colis hors classe, commune a la maison et a la salle des profs
; (L_Bought, l. 5370 et 5400), une fois le livreur parti de la porte :
;
;     l.gotoXY(...) > end; 100;
;     l.sayDelivered(); 800;
;     teacher.setAnim(TA_PointCool); 300;     (pas en pyjama)
;     l.setPackage(false);
;     teacher.setDir(1);
;     teacher.setAnim(TA_Pocket);              (pas en pyjama)
;     500 >> _onBuy();
;     1000;
Func SceneScoreBook_AddLivreurRoomHandOver(ByRef $aSteps, $bPyjama)
    SceneScoreBook_Call($aSteps, "Livreur_CbBeginRoom")
    SceneScoreBook_Add($aSteps, $SKS_WAIT_UNTIL, "Livreur_HasReachedJames", $SCS_PART_TIMEOUT_MS, 0, 0, 0, 1)
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Call($aSteps, "Livreur_CbSay")
    SceneScoreBook_Wait($aSteps, 800)
    If Not $bPyjama Then SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT_COOL)
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Call($aSteps, "Livreur_CbDropParcel")
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    If Not $bPyjama Then SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POCKET)
    SceneScoreBook_After($aSteps, 500)
    SceneScoreBook_Call($aSteps, "Livreur_CbOnBuy")
    SceneScoreBook_Wait($aSteps, 1000)
EndFunc

; Livraison a la maison (L_Bought Home, l. 5370), James sur sa case :
;
;     teacher.setDir(3);
;     l.setPos(Const.EXIT); ... (remise, SceneScoreBook_AddLivreurRoomHandOver)
;     SBANK.doorOpen().play();
;     l.ambiant(); l.goto(Const.EXIT) > end;
;     l.fl_visible = false; 300;
;     SBANK.doorClose().play(0.5);
;     l.destroy(); 300;
Func SceneScoreBook_LivreurHome($iPyjama = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 3)
    SceneScoreBook_AddLivreurRoomHandOver($aSteps, (Int($iPyjama) <> 0))
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DOOR_OPEN)
    SceneScoreBook_Call($aSteps, "Livreur_CbLeave")
    SceneScoreBook_Add($aSteps, $SKS_WAIT_UNTIL, "Livreur_IsAtExit", $SCS_PART_TIMEOUT_MS, 0, 0, 0, 1)
    SceneScoreBook_Call($aSteps, "Livreur_CbHide")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DOOR_CLOSE, $SCS_VOL_DOOR_CLOSE)
    SceneScoreBook_Wait($aSteps, 300)
    Return $aSteps
EndFunc

; Livraison en salle des profs (L_Bought HQ, l. 5400), James sur sa case :
;
;     teacher.setDir(0);
;     openDoor();
;     l.setPos(Const.EXIT); ... (remise, SceneScoreBook_AddLivreurRoomHandOver)
;     l.ambiant(); l.goto(Const.EXIT) > end;
;     l.destroy(); 100;
;     closeDoor(); 300;
Func SceneScoreBook_LivreurStaff($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Call($aSteps, "SceneScore_CbStaffDoor", 1)
    SceneScoreBook_AddLivreurRoomHandOver($aSteps, False)
    SceneScoreBook_Call($aSteps, "Livreur_CbLeave")
    SceneScoreBook_Add($aSteps, $SKS_WAIT_UNTIL, "Livreur_IsAtExit", $SCS_PART_TIMEOUT_MS, 0, 0, 0, 1)
    SceneScoreBook_Call($aSteps, "Livreur_CbHide")
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Call($aSteps, "SceneScore_CbStaffDoor", 0)
    SceneScoreBook_Wait($aSteps, 300)
    Return $aSteps
EndFunc

; Un eleve passe un objet de collection (L_LaunchItem, l. 5593), le lanceur :
;
;     500;
;     from.jump(2);
;     if( !success ) { 100 >> from.setAnim(SA_Surprise); 500 >> fx.word(from, "Oops!"); }
;     SBANK.windShort().play(0.5);
;     _launch(); ...
;
; Le lancer est arme par l'attaque d'eleve qui l'a decide, juste apres son
; annonce (doStudentAction : « Passe un truc » n'a que l'annonce, bytecode
; SAction.70 -> cas vide) : les 500 ms partent de l'annonce, puis _launch()
; fait partir l'objet (issue #1355). $bCaught : la cible l'attrape au vol
; (branche « success », jamais jouee par l'original, essai #1357) : le lanceur
; saute seulement, sans mine surprise ni « Oops! ».
Func SceneScoreBook_PassObjectThrow($bCaught = False)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_EACH, 2)
    If Not $bCaught Then
        SceneScoreBook_After($aSteps, 100)
        SceneScoreBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE)
        SceneScoreBook_After($aSteps, 500)
        SceneScoreBook_Add($aSteps, $SKS_WORD, $SKS_WHO_EACH, "S_Oops", $PAL_SOURCE, 0)
    EndIf
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_SHORT, $SCS_VOL_PASS_WIND)
    SceneScoreBook_Call($aSteps, "ClassroomObject_CbLaunch")
    Return $aSteps
EndFunc

; ... l'objet touche le sol (end("projEnd"), SBANK.drop01 joue a l'impact) :
;
;     ts.setAnim(SA_Surprise); fx.surprise(ts); 600 >> ts.setAnim();
;     from.setAnim();
Func SceneScoreBook_PassObjectLand($iThrower)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_EACH, "", $PAL_SOURCE)
    SceneScoreBook_After($aSteps, 600)
    SceneScoreBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
    If Int($iThrower) >= 0 Then SceneScoreBook_Add($aSteps, $SKS_SPOSE_CLEAR, Int($iThrower))
    Return $aSteps
EndFunc

; ... ou la cible l'attrape au vol (branche « success » de L_LaunchItem, essai
; #1357 ; drop01 joue a l'impact comme dans l'original) :
;
;     fx.surprise(ts); ts.setAnim(SA_Happy); ts.jump(2); 600 >> ts.setAnim();
;     from.setAnim();
Func SceneScoreBook_PassObjectCatch($iThrower)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_EACH, "", $PAL_SOURCE)
    SceneScoreBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_HAPPY)
    SceneScoreBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_EACH, 2)
    SceneScoreBook_After($aSteps, 600)
    SceneScoreBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
    If Int($iThrower) >= 0 Then SceneScoreBook_Add($aSteps, $SKS_SPOSE_CLEAR, Int($iThrower))
    Return $aSteps
EndFunc

; L'eleve vise ramasse l'objet (L_GrabItem, l. 5577) :
;
;     s.lookAt(0,1); 500;
;     s.goto(obj.getPoint(), 1.5) > end; s.updateDir(1,0); 300;
;     fx.word(s, Tx.S_PickUpCollectionItem);
;     obj.destroy(); 300;
;     s.seatBack();
;
; L'objet git sur la case voisine de sa place : il s'y rend a x 1.5 dans la
; grille de la classe, puis regagne sa chaise (US #1161).
Func SceneScoreBook_StudentGrabItem()
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_LOOK, $SKS_WHO_EACH, 0, 1)
    SceneScoreBook_Wait($aSteps, $SMR_GRAB_ITEM_LOOK_MS)
    SceneScoreBook_Call($aSteps, "SceneScore_CbStudentGoToObject")
    SceneScoreBook_Add($aSteps, $SKS_WAIT_UNTIL, "SceneScore_IsStudentAtObject", $SCS_PART_TIMEOUT_MS, 0, 0, 0, 1)
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Add($aSteps, $SKS_WORD, $SKS_WHO_EACH, "S_PickUpCollectionItem", $PAL_SOURCE, 0)
    SceneScoreBook_Call($aSteps, "SceneScore_CbGrabObject")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
    SceneScoreBook_Call($aSteps, "SceneScore_CbStudentSeatBack")
    Return $aSteps
EndFunc

; James ramasse l'objet (TAction.Grab, l. 6319), une fois sur sa case :
;
;     t.goto(obj.getPoint(), 1.5); end;
;     t.setDir(1); 200;
;     t.setAnim(TA_PickUp); 200;
;     obj.destroy();
;     SBANK.grabItem().play();
;     t.event(obj.getObjectName(), 0x3D2C5C);
;     fx.blink(t, 0xFFD900, 4, 1000);
;     1000;
;     t.setAnim(); 100;
;     t.setDir(2); 1000;
;     t.say(tg.m_pickUpObject());
;     1000;
;
; $iItemId : l'objet de collection ramasse. Le son, la bulle de son nom et le
; clignotement partent a l'instant ou l'objet quitte le sol, James baisse : le
; clip « ramasse » en est a sa troisieme case. Il est coupe 1200 ms apres son
; depart, avant sa fin.
Func SceneScoreBook_TeacherGrab($iItemId = -1, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_PICK_UP)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Call($aSteps, "ClassroomObject_CbGrab")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_GRAB_ITEM)
    SceneScoreBook_Add($aSteps, $SKS_EVENT, CollectionItems_GetNameById(Int($iItemId)), 0, 1, $SCS_ITEM_EVENT_RGB)
    SceneScoreBook_Add($aSteps, $SKS_BLINK, $SKS_WHO_TEACHER, $SCS_ITEM_BLINK_RGB, $SCS_ITEM_BLINK_COUNT, $SCS_ITEM_BLINK_MS)
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 2)
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayRandom", "m_pickUpObject")
    SceneScoreBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

;--- Chez soi ----------------------------------------------------------------

; Passage en pyjama (setPyjama, l. 4842) :
;
;     100; t.setDir(1); 200;
;     t.setAnim(TA_PickUp);
;     200>>SBANK.windTriple().play(0.3);
;     500;
;     fx.smokeBomb(t, 0xCED6E3);
;     SBANK.explosion01().play();
;     t.setAnim(); t.setPyjama(true);
;     900;
Func SceneScoreBook_Pyjama($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_PICK_UP)
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_TRIPLE, $SCS_VOL_PYJAMA_WIND)
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_TEACHER, "", $FX_COL_SMOKE)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_01)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSetPyjama")
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Wait($aSteps, 900)
    Return $aSteps
EndFunc

; Fin de soiree, lumiere allumee, James sur la case de l'interrupteur
; (skipChrono, l. 1517, issue #1355) :
;
;     SBANK.click().play(0.6);
;     fx.word(t, Tx.LightSwitchNoise);
;     t.jump(2);
;     setHomeLight(false);
;     400;
Func SceneScoreBook_GoToBedLight($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "HomeLight_CbClick")
    SceneScoreBook_Add($aSteps, $SKS_WORD, $SKS_WHO_TEACHER, "LightSwitchNoise", $PAL_SOURCE, 0)
    SceneScoreBook_Add($aSteps, $SKS_TJUMP, 2)
    SceneScoreBook_Call($aSteps, "HomeLight_CbSet", 0)
    SceneScoreBook_Wait($aSteps, 400)
    Return $aSteps
EndFunc

; Arret maladie (L_GoToIll, l. 5916) :
;
;     teacher.setDir(1); teacher.jump(2); fx.surprise(teacher);
;     teacher.setTired(true); 1000;
;     teacher.say(Tx.T_GoToIll); 2000;
;
; Puis, chez soi, le pyjama et le lit ; ailleurs, la sortie par la porte.
Func SceneScoreBook_GoToIll($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_TJUMP, 2)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TEACHER, "", $PAL_SOURCE)
    SceneScoreBook_Call($aSteps, "TeacherTired_CbSet", 1)
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_GoToIll", 0, "")
    SceneScoreBook_Wait($aSteps, 2000)
    Return $aSteps
EndFunc

;--- Fin de pause (skipChrono, l. 1442, issue #1354) --------------------------

; Reveil de l'arret maladie (l. 1450), James alite au pied de son lit, de face
; (t.setDir(2), pose a l'alitement, l. 1279) :
;
;     fx.flashBang(0.8, 1000);
;     shake(2,500);
;     t.setPyjama(true);
;     music.stop();
;     ambiantLoop.stop();
;     SBANK.jingle().playOnChannel(Const.MUSIC_CHANNEL, 0.5);
;     t.setAnim();
;     t.jump(5);
;     t.pull(0,-1);
;     t.pull(0,0, 400);
;     400>>SBANK.explosion03().play();
;     t.setTired(false);
;     200 >> t.setShadow(true);
;     700;
;     t.say( tg.m_superjames() );
;     4000;
;
; puis, sauf si sickInfos.auto (l. 1458) :
;
;     500 >> fx.illuminate(t, 0x00FFFF);
;     500 >> fx.flashBang(0.3, 3000);
;     500 >> SBANK.explosion02().play();
;     SBANK.powerUp04().play();
;     t.setAnim(TA_SuperWakeUp);
;     setLife(t.data.maxSelfControl);
;     1300;
;     fx.fadeOut(Const.SHADOW_COLOR, 2000); 2000;
;
; Les deux pull (un bond d'une case vers le pied du lit) et le fondu final sont
; des pas de la cinematique (SickLeave_BuildGetUpCutscene). Alite, James n'a pas
; d'ombre : elle revient 200 ms apres le bond.
;
; $iAuto : arret maladie pris volontairement, le sickInfos.auto de l'original
; (Mission_IsCurrentSceneVoluntarySickLeave, issue #1321). James part alors en
; cours sitot sa replique dite, sans arracher son pyjama. Le client de
; l'original ne le soigne pas dans cette branche (son serveur, absent, tenait
; la jauge) : le soin complet du jeu est garde, sans mise en scene.
Func SceneScoreBook_SickWakeUp($iAuto = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.8, 1000)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 2, 500)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSetPyjama")
    SceneScoreBook_Call($aSteps, "SceneScore_CbMusicStop")
    SceneScoreBook_Call($aSteps, "HomeMedic_CbStopSickLoop")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_JINGLE, $SCS_VOL_JINGLE)
    SceneScoreBook_Call($aSteps, "Room_SetTeacherShadow", 0)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 2)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Add($aSteps, $SKS_TJUMP, 5)
    SceneScoreBook_After($aSteps, 400)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_03)
    SceneScoreBook_Call($aSteps, "TeacherTired_CbSet", 0)
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Call($aSteps, "Room_SetTeacherShadow", 1)
    SceneScoreBook_Wait($aSteps, 700)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayRandom", "m_superjames")
    SceneScoreBook_Wait($aSteps, 4000)
    If Int($iAuto) <> 0 Then
        SceneScoreBook_Call($aSteps, "SickLeave_FullHeal")
        Return $aSteps
    EndIf
    SceneScoreBook_After($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_ILLUMINATE, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_CYAN)
    SceneScoreBook_After($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.3, 3000)
    SceneScoreBook_After($aSteps, 500)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_EXPLOSION_02)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_POWER_UP_04)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_SUPER_WAKE_UP)
    SceneScoreBook_Call($aSteps, "SickLeave_FullHeal")
    SceneScoreBook_Wait($aSteps, 1300)
    Return $aSteps
EndFunc

; Depart en cours depuis la salle des profs (l. 1537), James arrive devant la
; porte (t.gotoXY(Const.EXIT.x, Const.EXIT.y+1) > end) :
;
;     t.setDir(0);
;     100;
;     t.setAnim(TA_Point);
;     fx.airWave(t, t.getDir());
;     fx.flashBang(0.3, 1000);
;     music.stop();
;     SBANK.jingle().playOnChannel(Const.MUSIC_CHANNEL, 0.5);
;     300;
;     t.say(tg.m_skipStaffRoom());
;     1500;
Func SceneScoreBook_GoToClassPoint($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_POINT)
    SceneScoreBook_Add($aSteps, $SKS_FX, $TCS_GFX_AIRWAVE, $SKS_WHO_TEACHER, String($SKS_DIR_CURRENT), $PAL_SOURCE, 0)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, 0.3, 1000)
    SceneScoreBook_Call($aSteps, "SceneScore_CbMusicStop")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_JINGLE, $SCS_VOL_JINGLE)
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayRandom", "m_skipStaffRoom")
    SceneScoreBook_Wait($aSteps, 1500)
    Return $aSteps
EndFunc

; ... puis, James arrive sur la porte (t.goto(Const.EXIT) > end) :
;
;     t.setDir(0);
;     openDoor();
;     t.fl_visible = false;
;     t.say();
;     700;
;     closeDoor();
;     fx.fadeOut(Const.SHADOW_COLOR, 2000); 2000;
;
; Le fondu final est un pas de la cinematique (StaffRoom_BuildGoToClassCutscene).
Func SceneScoreBook_GoToClassExit($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Call($aSteps, "SceneScore_CbStaffDoor", 1)
    SceneScoreBook_Call($aSteps, "SceneScore_CbTeacherVisible", 0)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "", 0, "")
    SceneScoreBook_Wait($aSteps, 700)
    SceneScoreBook_Call($aSteps, "SceneScore_CbStaffDoor", 0)
    Return $aSteps
EndFunc

;--- Machine a cafe de la salle des profs (l. 2473, issue #1177) ------------

; Le cafe, une fois James devant la machine (gotoAndDo) :
;
;     t.setDir(0); t.setAnim(TA_Coffee1);
;     150 >> SBANK.click().play();
;     1200 >> SBANK.windShort().play(0.3);
;     1400;
;     t.setDir(1); t.setAnim(TA_Coffee2);
;     3300 >> fx.word(t, Tx.T_Swallow);
;     3300 >> SBANK.swallow().play();
;     4400 >> t.say(tg.m_cafejames());
;     4400;
;     t.setAnim(TA_Throw); SBANK.windLong().play(0.2);
;     500 >> fall.play(0.2);
;     150; _launch(); 250;
;     t.setAnim(); t.setDir(1);
;     end("projEnd");
;     fall.stop(); SBANK.drop01().play(); fx.papers(trash, 3);
;     trash.pull(-0.02, 0.02); 50; trash.pull(0, 0); 500;
;
; Le pull de la corbeille la decale d'un pixel vers la gauche pendant 50 ms
; (SceneScoreRules_TrashPullPx).
Func SceneScoreBook_StaffCoffee($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_COFFEE1)
    SceneScoreBook_After($aSteps, 150)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_CLICK)
    SceneScoreBook_After($aSteps, 1200)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_SHORT, $SCS_VOL_COFFEE_WIND_SHORT)
    SceneScoreBook_Wait($aSteps, 1400)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_COFFEE2)
    SceneScoreBook_After($aSteps, 3300)
    SceneScoreBook_Add($aSteps, $SKS_WORD, $SKS_WHO_TEACHER, "T_Swallow", $PAL_SOURCE, 0)
    SceneScoreBook_After($aSteps, 3300)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_SWALLOW)
    SceneScoreBook_After($aSteps, 4400)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayRandom", "m_cafejames")
    SceneScoreBook_Wait($aSteps, 4400)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_THROW)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_WIND_LONG, $SCS_VOL_COFFEE_WIND_LONG)
    SceneScoreBook_After($aSteps, 500)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_FALL_01, $SCS_VOL_COFFEE_FALL)
    SceneScoreBook_Wait($aSteps, 150)
    SceneScoreBook_Call($aSteps, "StaffRoom_CbLaunchCoffeeCup")
    SceneScoreBook_Wait($aSteps, 250)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    SceneScoreBook_Add($aSteps, $SKS_FACE, 1)
    SceneScoreBook_Add($aSteps, $SKS_WAIT_UNTIL, "StaffRoom_IsCoffeeCupLanded")
    SceneScoreBook_Add($aSteps, $SKS_SFX_STOP, $SCS_SFX_FALL_01)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DROP_01)
    SceneScoreBook_Call($aSteps, "StaffRoom_CbCoffeePapers")
    SceneScoreBook_Call($aSteps, "StaffRoom_CbTrashPull", $SCS_TRASH_PULL_X, $SCS_TRASH_PULL_Y)
    SceneScoreBook_Wait($aSteps, 50)
    SceneScoreBook_Call($aSteps, "StaffRoom_CbTrashPull", 0, 0)
    SceneScoreBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; Plus de cafe pour cette visite : t.say(tg.m_noMoreCoffee()); SBANK.error01().play().
Func SceneScoreBook_StaffNoMoreCoffee($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayRandom", "m_noMoreCoffee")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_ERROR_01)
    SceneScoreBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

;--- Visite de l'infirmiere en arret maladie (l. 1277, issue #1151) ---------

; Toute la visite, une fois l'infirmiere posee pres du lit (HomeMedic_StartVisit) :
;
;     ambiantLoop.playLoop();
;     m.setAnim("temp2"); SBANK.studentAttack().play(0.3); 3000;
;     m.setAnim("temp");
;     200 >> t.setThermometer(false);
;     200 >> SBANK.handUp01().play(0.5);
;     1500;
;     m.ambiant(tg.m_medic1()); 4500; m.ambiant(); 300;
;     m.ambiant(tg.m_medic2()); 4000; m.ambiant(); 300;
;     t.say(tg.m_agony()); 2900;
;     m.ambiant("..."); 1300;
;     m.ambiant(tg.m_medicbye()); 1100;
;     m.pull(0.4,-0.3, 500); m.setAnim("case"); SBANK.drop02().play(0.3); 1000;
;     SBANK.footstep01().play();
;     300 >> SBANK.footstep02().play();
;     500 >> SBANK.footstep01().play();
;     m.setAnim("walk"); m.pull(-0.5,0, 1000); 500;
;     m.fl_visible = false; 500;      (fondu de 250 ms, Iso.setVisible)
;     m.destroy();
;     gameStarted = true; music.playLoop();
;     SBANK.doorClose().play(0.5);
;     lockActions = false;   (fin de la cinematique)
Func SceneScoreBook_MedicVisit($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Call($aSteps, "HomeMedic_CbSickLoop")
    SceneScoreBook_Call($aSteps, "HomeMedic_CbAnim", $MEDIC_ANIM_TEMP2)
    SceneScoreBook_Sfx($aSteps, $MEDIC_SFX_STUDENT_ATTACK, $MEDIC_VOL_STUDENT_ATTACK)
    SceneScoreBook_Wait($aSteps, 3000)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbAnim", $MEDIC_ANIM_TEMP)
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbThermometer", 0)
    SceneScoreBook_After($aSteps, 200)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_HAND_UP_01, $MEDIC_VOL_HAND_UP)
    SceneScoreBook_Wait($aSteps, 1500)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbSayRandom", "m_medic1")
    SceneScoreBook_Wait($aSteps, 4500)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbSayRandom", "")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbSayRandom", "m_medic2")
    SceneScoreBook_Wait($aSteps, 4000)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbSayRandom", "")
    SceneScoreBook_Wait($aSteps, 300)
    SceneScoreBook_Call($aSteps, "SceneScore_CbSayRandom", "m_agony")
    SceneScoreBook_Wait($aSteps, 2900)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbSayText", "...")
    SceneScoreBook_Wait($aSteps, 1300)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbSayRandom", "m_medicbye")
    SceneScoreBook_Wait($aSteps, 1100)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbPull", 0.4, -0.3, 500)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbAnim", $MEDIC_ANIM_CASE)
    SceneScoreBook_Sfx($aSteps, $MEDIC_SFX_DROP_02, $MEDIC_VOL_DROP)
    SceneScoreBook_Wait($aSteps, 1000)
    SceneScoreBook_Sfx($aSteps, $MEDIC_SFX_FOOTSTEP_01)
    SceneScoreBook_After($aSteps, 300)
    SceneScoreBook_Sfx($aSteps, $MEDIC_SFX_FOOTSTEP_02)
    SceneScoreBook_After($aSteps, 500)
    SceneScoreBook_Sfx($aSteps, $MEDIC_SFX_FOOTSTEP_01)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbAnim", $MEDIC_ANIM_WALK)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbPull", -0.5, 0, 1000)
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbHide")
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Call($aSteps, "HomeMedic_CbDestroy")
    SceneScoreBook_Call($aSteps, "HomeMedic_CbMusicStart")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DOOR_CLOSE, $MEDIC_VOL_DOOR_CLOSE)
    Return $aSteps
EndFunc

;--- Arrivee en classe (Manager.hx l. 1085, issue #1199) ---------------------

; Les « N >> x » de l'arrivee, joues pendant que James continue
; (School_BuildArrivalCutscene, RoomCutscenes.au3).

; James vient de passer la porte : 800 >> closeDoor(); 400 >> centerScroll(1000);
Func SceneScoreBook_ArrivalInside($iCameraX = 0, $iCameraY = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_After($aSteps, 400)
    SceneScoreBook_Call($aSteps, "School_ArrivalCenterCamera", $iCameraX, $iCameraY)
    SceneScoreBook_After($aSteps, 800)
    SceneScoreBook_Call($aSteps, "SceneScore_CbDoor", 0)
    Return $aSteps
EndFunc

; Reponse des eleves au « Bonjour » :
;     for(s in students) { s.setAnim(SA_Talk); 700 >> s.setAnim(); }
Func SceneScoreBook_ArrivalHello($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_EACH, "SceneScoreBook_ArrivalHelloEach", 0, $SKS_EACH_CLASS)
    Return $aSteps
EndFunc

Func SceneScoreBook_ArrivalHelloEach($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_TALK)
    SceneScoreBook_After($aSteps, 700)
    SceneScoreBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
    Return $aSteps
EndFunc

; « Fight » : 200 >> fx.flashBang(0.5, 1700); 200 >> shake(0.6, 500);
; 200 >> SBANK.explosion02().play();
Func SceneScoreBook_ArrivalFight($iArg1 = 0, $iArg2 = 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_After($aSteps, $ARRIVAL_FIGHT_DELAY_MS)
    SceneScoreBook_Add($aSteps, $SKS_FLASH, $ARRIVAL_FIGHT_FLASH_ALPHA, $ARRIVAL_FIGHT_FLASH_MS)
    SceneScoreBook_After($aSteps, $ARRIVAL_FIGHT_DELAY_MS)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, $SCHOOL_FIGHT_SHAKE_POW, $SCHOOL_FIGHT_SHAKE_MS)
    SceneScoreBook_After($aSteps, $ARRIVAL_FIGHT_DELAY_MS)
    SceneScoreBook_Sfx($aSteps, $ARRIVAL_SFX_FIGHT_BLAST)
    Return $aSteps
EndFunc
