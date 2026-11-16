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
    SceneScoreBook_Add($aSteps, $SKS_VEIL, SceneScoreRules_RingVeilRgb($bWin), SceneScoreRules_RingVeilAlpha($bWin), _
            $SCS_RING_VEIL_MS)
    SceneScoreBook_Add($aSteps, $SKS_SHAKE, 0.5, 1000)
    SceneScoreBook_Call($aSteps, "SceneScore_CbRingPop")
    SceneScoreBook_Wait($aSteps, 100)
    SceneScoreBook_Call($aSteps, "SceneScore_CbMusicStop")
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_RING, $SCS_VOL_RING, $SCS_PAN_RING)
    SceneScoreBook_Wait($aSteps, 500)
    SceneScoreBook_Add($aSteps, $SKS_BIG_TEXT, SceneScoreRules_RingBigTextKey($bWin), _
            ($bWin ? $FX_COL_BIGTEXT : $FX_COL_ORIG_TIMEOUT_RED), 2000)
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
;
; L'assistant de cours, lui, reste a son poste : il n'a pas de sortie chez nous.
Func SceneScoreBook_RingDismiss($iWin, $iArg2 = 0)
    Local $bWin = (Int($iWin) <> 0)
    Local $aSteps[0][$SAT_COLS]
    SceneScoreBook_Add($aSteps, $SKS_FACE, 0)
    SceneScoreBook_Wait($aSteps, 200)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_AllowExit", 0, "")
    SceneScoreBook_Wait($aSteps, 300)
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
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_Death2", 2000, "")
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_CRAZY)
    SceneScoreBook_Wait($aSteps, 2000)
    SceneScoreBook_Add($aSteps, $SKS_POSE, $SKS_TA_CRAZY_POSE)
    SceneScoreBook_Sfx($aSteps, $SCS_SFX_DEATH_CRY_01, $SCS_VOL_DEATH_CRY)
    SceneScoreBook_Add($aSteps, $SKS_SAY, "T_DeathCry", 2000, "")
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
    SceneScoreBook_Add($aSteps, $SKS_BIG_TEXT, "GameOver", $FX_COL_ORIG_PURE_RED, 2000)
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
