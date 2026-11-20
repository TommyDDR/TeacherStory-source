#include-once

; Partitions des retours de jeu (issue #1137), jouees par GameFeedback.au3.
;
; Chacune est la transcription d'un cm.create de playLog (docs/client/src/
; Manager.hx) ou de doneAnim, pas pour pas : memes attentes, memes couleurs, memes
; sons et volumes. Notation : celle de SkillScore.au3 (« x > N » = x puis $SKS_WAIT
; N, « N >> x » = $SKS_AFTER N puis x). $SKS_WHO_EACH y designe l'eleve concerne
; par le log, porte par la partition. Les choix purs viennent de
; GameFeedbackRules.au3.

;--- Construction -----------------------------------------------------------

; Ajoute un pas en fin de partition.
Func GameFeedbackBook_Add(ByRef $aSteps, $iKind, $v1 = 0, $v2 = 0, $v3 = 0, $v4 = 0, $v5 = 0, $iSync = 0)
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

Func GameFeedbackBook_Wait(ByRef $aSteps, $iMs)
    GameFeedbackBook_Add($aSteps, $SKS_WAIT, $iMs, 0, 0, 0, 0, 1)
EndFunc

; « N >> SBANK.x().play(vol) ».
Func GameFeedbackBook_SfxAfter(ByRef $aSteps, $iDelayMs, $sSfx, $fVolume = 0)
    GameFeedbackBook_Add($aSteps, $SKS_AFTER, $iDelayMs)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $sSfx, $fVolume)
EndFunc

;--- James ------------------------------------------------------------------

; L_TeacherHit (l. 4993) :
;   if( d>0 ) {
;     pop(teacher, txt, DMG_TXT_COLOR);
;     if( !teacher.cd.has("hitSkip") ) {
;       teacher.jump(1); fx.surprise(teacher, ATK_TXT_COLOR); fx.blink(teacher, ATK_TXT_COLOR);
;       teacher.pull(0, 0.1, 150);
;       Sfx.playOne([teacherHit01, teacherHit02]); SBANK.bigHit03().play(0.5);
;       teacher.setAnim(TA_Hit) > 400; teacher.setAnim(); teacher.pull(0,0, 150); 350;
;     }
;   } else pop(teacher, txt, BASE_TXT_COLOR, false);
; fx.blink a ses defauts de Fx.hx : une pulsation en 700 ms.
Func GameFeedbackBook_TeacherHit($iDamage, $iType, $bAttackStagesHit)
    Local $aSteps[0][$SAT_COLS]
    Local $sText = GameFeedbackRules_TeacherHitText($iDamage, $iType, L10n_Get("Resist"))
    GameFeedbackBook_Add($aSteps, $SKS_POP_TEXT, $SKS_WHO_TEACHER, $sText, GameFeedbackRules_TeacherHitRgb($iDamage), 0, 0)
    If Not GameFeedbackRules_TeacherHitReacts($iDamage, $bAttackStagesHit) Then Return $aSteps

    GameFeedbackBook_Add($aSteps, $SKS_TJUMP, 1)
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_ATK_TXT)
    GameFeedbackBook_Add($aSteps, $SKS_BLINK, $SKS_WHO_TEACHER, $GFB_RGB_ATK_TXT, 1, 700)
    GameFeedbackBook_Add($aSteps, $SKS_PULL, 0, 0.1, 150)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $SFX_FAMILY_TEACHER_HIT)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $GFB_SFX_BIG_HIT, $GFB_VOL_BIG_HIT)
    GameFeedbackBook_Add($aSteps, $SKS_POSE, $SKS_TA_HIT)
    GameFeedbackBook_Wait($aSteps, 400)
    GameFeedbackBook_Add($aSteps, $SKS_POSE, $SKS_POSE_STAND)
    GameFeedbackBook_Add($aSteps, $SKS_PULL, 0, 0, 150)
    GameFeedbackBook_Wait($aSteps, 350)
    Return $aSteps
EndFunc

; Mot que l'eleve lache avant un coup porte par son etat (L_TeacherHit, l. 4996) :
;   case SAction.Event_Chewing : cm.create( fx.word(s, "*chomp chomp*") > 500 );
; $sKey : cle i18n du mot.
Func GameFeedbackBook_StudentWord($sKey)
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_WORD, $SKS_WHO_EACH, $sKey, $PAL_SOURCE)
    GameFeedbackBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; L_TeacherHeal (l. 5026) :
;   var dx = teacher.hasAnim(TA_SitSofa) ? -15 : 0;
;   200>>SBANK.heal01().play(0.4); fx.shine(teacher, HEAL_TXT_COLOR, dx); 500;
;   250>>SBANK.heal02().play(1); popAt(pt.x+dx, pt.y, addSign(v), HEAL_TXT_COLOR); 500;
Func GameFeedbackBook_TeacherHeal($iAmount, $bOnSofa)
    Local $aSteps[0][$SAT_COLS]
    Local $iDx = GameFeedbackRules_HealDx($bOnSofa)
    GameFeedbackBook_SfxAfter($aSteps, 200, $GFB_SFX_HEAL01, $GFB_VOL_HEAL01)
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_SHINE, $SKS_WHO_TEACHER, String($iDx), $FX_COL_ORIG_HEAL_TXT)
    GameFeedbackBook_Wait($aSteps, 500)
    GameFeedbackBook_SfxAfter($aSteps, 250, $GFB_SFX_HEAL02)
    GameFeedbackBook_Add($aSteps, $SKS_POP_TEXT, $SKS_WHO_TEACHER, GameFeedbackRules_AddSign(Int($iAmount)), _
            $GFB_RGB_HEAL_TXT, 0, $iDx)
    GameFeedbackBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; L_SelfControl hors de la classe (l. 5894) :
;   pop(teacher, addSign(d), HEAL_TXT_COLOR); 500;
Func GameFeedbackBook_SelfControlLoss($iDelta)
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_POP_TEXT, $SKS_WHO_TEACHER, GameFeedbackRules_AddSign(Int($iDelta)), _
            $GFB_RGB_HEAL_TXT, 0, 0)
    GameFeedbackBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; L_XP (l. 5963) :
;   if( sid!=null ) { 100 >> SBANK.flux01().play(0.2); fx.projDots(s, teacher, 0xACFF00); }
;   800; fx.xp(teacher, n); 200>>SBANK.xp().play(); 700;
Func GameFeedbackBook_Xp($bFromStudent, $iAmount)
    Local $aSteps[0][$SAT_COLS]
    If $bFromStudent Then
        GameFeedbackBook_SfxAfter($aSteps, 100, $GFB_SFX_FLUX, $GFB_VOL_FLUX_XP)
        GameFeedbackBook_Add($aSteps, $SKS_BEAM, $TCS_GFX_PROJ_DOTS, $SKS_WHO_EACH, $SKS_WHO_TEACHER, $FX_COL_ORIG_XP_GREEN, "")
    EndIf
    GameFeedbackBook_Wait($aSteps, 800)
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_XP, $SKS_WHO_TEACHER, String(Int($iAmount)), $PAL_SOURCE)
    GameFeedbackBook_SfxAfter($aSteps, 200, $GFB_SFX_XP)
    GameFeedbackBook_Wait($aSteps, 700)
    Return $aSteps
EndFunc

;--- Eleves -----------------------------------------------------------------

; L_StudentHit (l. 5978) :
;   if( from!=null ) switch( from ) {
;     case Atk_Ps_6 : fx.teint(s, 0x93B54A, 0.7, 1500) > 700;   // joue par la partition de l'attaque
;     default : fx.blink(s, ATK_TXT_COLOR, 1, 500);
;   }
;   if( dl>0 ) { fx.illuminate(s, LEARN_TXT_COLOR); Sfx.playOne([studentHit01, 02, 03]); }
;   if( type!=null ) Resist : fx.wordEvent(s, Tx.Resist, 0xFF9300) / Critic : (Tx.Critic, 0x0AD2F5)
;   if( dl!=0 || db!=0 ) 350; else 150;
;   if( newNote!=null ) { doneAnim(s, gain); 500; }
; $iAttackId : l'attaque d'eleve qui porte le coup (« from »), -1 sinon.
Func GameFeedbackBook_StudentHit($iStudent, $iLifeLoss, $iBoredomLoss, $iType, $iAttackId, $bDefeated, $fGain)
    Local $aSteps[0][$SAT_COLS]
    If GameFeedbackRules_StudentHitBlinks($iAttackId) Then
        GameFeedbackBook_Add($aSteps, $SKS_BLINK, $SKS_WHO_EACH, $GFB_RGB_ATK_TXT, 1, 500)
    EndIf
    If $iLifeLoss > 0 Then
        GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_ILLUMINATE, $SKS_WHO_EACH, "", $FX_COL_ORIG_LEARN_TXT)
        GameFeedbackBook_Add($aSteps, $SKS_SFX, $SFX_FAMILY_STUDENT_HIT)
    EndIf
    Local $sWord = GameFeedbackRules_StudentHitWordKey($iType)
    If $sWord <> "" Then
        GameFeedbackBook_Add($aSteps, $SKS_WORD_EVENT, $SKS_WHO_EACH, $sWord, _
                ($iType = $GFB_HIT_CRITIC) ? $FX_COL_ORIG_CRITIC_CYAN : $FX_COL_ORIG_RESIST_ORANGE)
    EndIf
    GameFeedbackBook_Wait($aSteps, GameFeedbackRules_StudentHitHoldMs($iLifeLoss, $iBoredomLoss))
    If $bDefeated Then
        GameFeedbackBook_Add($aSteps, $SKS_CALL, "GameFeedback_CbStartDefeat", $iStudent, $fGain)
        GameFeedbackBook_Wait($aSteps, 500)
    EndIf
    Return $aSteps
EndFunc

; doneAnim (l. 4622), jouee en PARALLELE :
;   300; s.setAnim(SA_Happy); s.jump(2); fx.done(s, LEARN_TXT_COLOR);
;   SBANK.levelUp().play(); fx.grade(s, noteDiv(gain));
;   if( !Const.LOWQ ) { fx.explosion(s, 0xFFAD33) > 150; fx.flashBang(0.35, 600); }
;   1100; s.setDone(); s.updatePose();
; La note s'affiche deja a l'echelle du jeu : pas de noteDiv. En qualite reduite
; (issue #1297), ni explosion, ni flash, ni les 150 ms qui les separent.
Func GameFeedbackBook_Defeat($fGain, $bLowQuality = False)
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Wait($aSteps, 300)
    GameFeedbackBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_HAPPY)
    GameFeedbackBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_EACH, 2)
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_DONE, $SKS_WHO_EACH, "", $FX_COL_ORIG_LEARN_TXT)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $GFB_SFX_LEVEL_UP)
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_GRADE, $SKS_WHO_EACH, String(Number($fGain)), $PAL_SOURCE)
    If Not $bLowQuality Then
        GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_EXPLOSION, $SKS_WHO_EACH, "", $FX_COL_ORIG_DONE_BLAST)
        GameFeedbackBook_Wait($aSteps, 150)
        GameFeedbackBook_Add($aSteps, $SKS_FLASH, 0.35, 600)
    EndIf
    GameFeedbackBook_Wait($aSteps, 1100)
    GameFeedbackBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
    Return $aSteps
EndFunc

; L_SetBoredom (l. 6058) :
;   if( v<s.data.boredom ) Sfx.playOne([studentHit01, 02, 03]) else SBANK.debuff03().play();
;   350;
Func GameFeedbackBook_BoredomChange($iOld, $iNew)
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_SFX, GameFeedbackRules_BoredomSfx($iOld, $iNew))
    GameFeedbackBook_Wait($aSteps, 350)
    Return $aSteps
EndFunc

; L_AddState (l. 5496) :
;   fx.word(s, data.name, 0xffffff) > 300;
;   Pet : SBANK.laugh02().play(0.5); 500;
;   Invisibility : s.updatePose(); 600;
;   Sulk : fx.word(s, "..."); 600;
;   Angry : fx.cloud(s, 0x111317); fx.teint(s, 0xAC1313, 0.5, 1000); 200; s.updatePose();
;           fx.cloud(s, 0x111317); 1000; fx.papers(s, 6); s.jump(2);
;   s.updatePose(); if( buff ) SBANK.buff().play(0.8) else SBANK.debuff02().play(0.5);
; s.updatePose() n'est rejoue que la ou il change quelque chose a l'ecran (la tete
; rouge de l'enerve) : chez nous la pose de jeu se recalcule seule, et l'effacer ici
; couperait la pose qu'une attaque d'eleve tient encore.
Func GameFeedbackBook_StateAdded($iEtatId, $sName, $bBuff)
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_WORD, $SKS_WHO_EACH, $sName, $PAL_SOURCE, 0, 1)
    GameFeedbackBook_Wait($aSteps, 300)
    Switch Int($iEtatId)
        Case $STUDENT_ETAT_ID_FAVORITE
            GameFeedbackBook_Add($aSteps, $SKS_SFX, $GFB_SFX_LAUGH02, $GFB_VOL_LAUGH)
            GameFeedbackBook_Wait($aSteps, 500)
        Case $GFB_ETAT_INVISIBLE
            GameFeedbackBook_Wait($aSteps, 600)
        Case $GFB_ETAT_SULK
            GameFeedbackBook_Add($aSteps, $SKS_WORD, $SKS_WHO_EACH, "...", $PAL_SOURCE, 0, 1)
            GameFeedbackBook_Wait($aSteps, 600)
        Case $STUDENT_ETAT_ID_ANGRY
            GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_CLOUD, $SKS_WHO_EACH, "", $FX_COL_ORIG_ANGRY_CLOUD)
            GameFeedbackBook_Add($aSteps, $SKS_TEINT, $SKS_WHO_EACH, $GFB_RGB_ANGRY_TEINT, 0.5, 1000)
            GameFeedbackBook_Wait($aSteps, 200)
            GameFeedbackBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
            GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_CLOUD, $SKS_WHO_EACH, "", $FX_COL_ORIG_ANGRY_CLOUD)
            GameFeedbackBook_Wait($aSteps, 1000)
            GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_PAPERS, $SKS_WHO_EACH, "6", $PAL_SOURCE)
            GameFeedbackBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_EACH, 2)
    EndSwitch
    GameFeedbackBook_Add($aSteps, $SKS_SFX, GameFeedbackRules_StateSfx($bBuff), GameFeedbackRules_StateSfxVolume($bBuff))
    Return $aSteps
EndFunc

; L_RemoveState (l. 5552) : seule l'invisibilite a une mise en scene.
;   fx.smokeBomb(s, 0xE5E5E5); s.alpha = 1; s.jump(1.5); s.updatePose(); 600;
; Rend "" (pas un tableau) pour un etat qui n'en a pas.
Func GameFeedbackBook_StateRemoved($iEtatId)
    If Int($iEtatId) <> $GFB_ETAT_INVISIBLE Then Return ""
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_EACH, "", $FX_COL_ORIG_INVISIBLE_SMOKE)
    GameFeedbackBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_EACH, 1.5)
    GameFeedbackBook_Wait($aSteps, 600)
    Return $aSteps
EndFunc

; L_HandUpStart (l. 6020) :
;   s.data.handUp = {...}; s.updatePose(); s.jump(2);
;   Sfx.playOne([handUp01, handUp02, handUp03]); fx.airWaveVertical(s); 400;
;   s.say( tg.m_mister() );
; La main levee elle-meme est la pose de jeu (RaiseHand_IsStudentRaising). Le
; souffle reprend le point cale par l'US #860. La replique attend en plus ce qui
; reste de la bulle du nom de l'attaque, posee au meme endroit.
Func GameFeedbackBook_HandUpStart($iSayDelayMs)
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_JUMP, $SKS_WHO_EACH, 2)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $SFX_FAMILY_HAND_UP)
    GameFeedbackBook_Add($aSteps, $SKS_FX_XY, $TCS_GFX_AIRWAVE_VERT, $SKS_WHO_EACH, "0," & $RAISE_HAND_FX_OFFSET_Y, $PAL_SOURCE, "")
    GameFeedbackBook_Wait($aSteps, 400)
    GameFeedbackBook_Add($aSteps, $SKS_CALL, "RaiseHand_CbSayMister", $iSayDelayMs)
    Return $aSteps
EndFunc

; L_HandUpEnd (l. 6049) : s.updatePose(); 350;
Func GameFeedbackBook_HandUpEnd()
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Wait($aSteps, 350)
    Return $aSteps
EndFunc

; L_StudentSay HW_Heal (l. 5466), apres la replique :
;   1500; SBANK.flux01().play(0.4); fx.projDots(s, teacher, HEAL_TXT_COLOR); 500;
; Les 1500 ms sont ceux de la bulle de l'eleve, deja attendue par la cinematique.
Func GameFeedbackBook_RequestHeal()
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $GFB_SFX_FLUX, $GFB_VOL_FLUX_REQUEST)
    GameFeedbackBook_Add($aSteps, $SKS_BEAM, $TCS_GFX_PROJ_DOTS, $SKS_WHO_EACH, $SKS_WHO_TEACHER, $FX_COL_ORIG_HEAL_TXT, "")
    GameFeedbackBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; L_StudentSay HW_Note (l. 5485), apres la replique :
;   500; fx.illuminate(s, 0x00FFFF); 1500;
Func GameFeedbackBook_RequestNote()
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_ILLUMINATE, $SKS_WHO_EACH, "", $FX_COL_ORIG_CYAN)
    GameFeedbackBook_Wait($aSteps, 1500)
    Return $aSteps
EndFunc

;--- Reponses de James (TAction.Answer, l. 6528) ----------------------------

; Question, reponse qui a un effet :
;   t.setAnim(TA_Explain); SBANK.powerUp05().play(0.3);
;   fx.words(t, [Tx.T_Speach], 5, 1) > 800; s.setAnim(SA_Write) > 1200;
;   fx.smallExplosion(s, LEARN_TXT_COLOR); SBANK.teacherAttack02().play(); s.updatePose();
; Les retours de l'effet de la reponse suivent dans la file, comme les logs qui
; suivent dans l'original.
Func GameFeedbackBook_AnswerQuestion()
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_POSE, $SKS_TA_EXPLAIN)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $GFB_SFX_POWER_UP05, $GFB_VOL_POWER_UP05)
    GameFeedbackBook_Add($aSteps, $SKS_WORDS, $SKS_WHO_TEACHER, "T_Speach", 5, 1)
    GameFeedbackBook_Wait($aSteps, 800)
    GameFeedbackBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_WRITE)
    GameFeedbackBook_Wait($aSteps, 1200)
    GameFeedbackBook_Add($aSteps, $SKS_FX, $TCS_GFX_SMALL_EXPLOSION, $SKS_WHO_EACH, "", $FX_COL_ORIG_LEARN_TXT)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $GFB_SFX_TEACHER_ATTACK02)
    GameFeedbackBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
    Return $aSteps
EndFunc

; Question, reponse sans effet -- avant le retour de James au tableau :
;   t.say(Tx.T_DontKnow) > 500; s.updatePose() > 500; t.back() > end;
Func GameFeedbackBook_AnswerDontKnow()
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_SAY, "T_DontKnow", 0, "")
    GameFeedbackBook_Wait($aSteps, 500)
    GameFeedbackBook_Add($aSteps, $SKS_SPOSE_CLEAR, $SKS_WHO_EACH)
    GameFeedbackBook_Wait($aSteps, 500)
    Return $aSteps
EndFunc

; ... puis, James revenu au tableau :
;   t.setAnim(TA_WriteBoard); 400; s.say("..."); 1000;
Func GameFeedbackBook_AnswerDontKnowBack()
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_POSE, $SKS_TA_WRITE_BOARD)
    GameFeedbackBook_Wait($aSteps, 400)
    GameFeedbackBook_Add($aSteps, $SKS_SSAY, $SKS_WHO_EACH, "...", 0)
    GameFeedbackBook_Wait($aSteps, 1000)
    Return $aSteps
EndFunc

; Sortie acceptee, apres la replique de James :
;   700; s.setAnim(SA_Happy); SBANK.laugh03().play(0.5);
Func GameFeedbackBook_AnswerAccept()
    Local $aSteps[0][$SAT_COLS]
    GameFeedbackBook_Add($aSteps, $SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_HAPPY)
    GameFeedbackBook_Add($aSteps, $SKS_SFX, $GFB_SFX_LAUGH03, $GFB_VOL_LAUGH)
    Return $aSteps
EndFunc
