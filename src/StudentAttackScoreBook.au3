#include-once

; Le recueil des partitions d'attaques d'eleves (issue #1136).
;
; Chaque partition transcrit le cm.create de doStudentAction (Manager.hx:7594) :
; le source est recopie au-dessus de sa fonction, les numeros de ligne y
; renvoient. Elles sont jouees par le moteur des partitions de James
; (SkillScore.au3) : memes verbes $SKS_*, meme notation. $SKS_WHO_ATTACKER y
; designe l'eleve qui attaque (le « s » de l'original), $SKS_WHO_VICTIM la
; victime d'une cible 'other' (« ts(0) »).
;
; FORME D'UNE PARTITION : la branche « start » de l'original, puis $SKS_RESOLVE --
; les degats, l'ennui et les etats de l'attaque, que l'original applique entre ses
; deux appels --, puis la branche « else ». L'annonce commune (le nom en 0xDD2100
; et studentAttack a 50 %, l. 8148) et la fin commune (1000 ms, puis pose et
; regard rendus, l. 8154) sont posees par StudentAttackAnim_Start : elles ne
; figurent dans aucune partition.
;
; AJOUTER UNE PARTITION : une fonction StudentAttackScore_BuildXxx($iAttacker,
; $iAttackIndex) qui rend un tableau [n][$SAT_COLS], et une ligne dans
; StudentAttackAnim_RegisterAll.
;
; Ecarts assumes avec l'original, tous des bugs du source (meme regle que
; SkillScoreBook.au3) :
;   - « s.lookAt(...) ; s.setAnim(...) » : setAnim remet le regard droit, le
;     regard est donc pose APRES la pose (Punaises, Postillons) ;
;   - Bruit strident : « for(s2 in students) s2.updatePose() » rendait aussi au
;     lanceur sa pose, une ligne apres son rire mauvais -- seuls les AUTRES eleves
;     sont rendus a leur pose, le rire se voit ;
;   - Gaz hilarant : smokeNova(..., 1.5, 0.4) passe 0.4 au booleen « shrink »,
;     vrai en Flash : la fumee converge.

;--- Sons de l'original (SBANK) ---------------------------------------------

Global Const $SATK_SFX_STUDENT_ATTACK = "assets/sounds/sfx/25__SFX_studentAttack.wav"
Global Const $SATK_SFX_LAUGH_01 = "assets/sounds/sfx/49__SFX_laugh01.wav"
Global Const $SATK_SFX_LAUGH_03 = "assets/sounds/sfx/75__SFX_laugh03.wav"
Global Const $SATK_SFX_NOISE_01 = "assets/sounds/sfx/29__SFX_noise01.wav"
Global Const $SATK_SFX_RINGTONE = "assets/sounds/sfx/17__SFX_ringTone.wav"
Global Const $SATK_SFX_BIP_02 = "assets/sounds/sfx/95__SFX_bip02.wav"
Global Const $SATK_SFX_ELASTIC = "assets/sounds/sfx/99__SFX_elastic.wav"
Global Const $SATK_SFX_FALL_01 = "assets/sounds/sfx/59__SFX_fall01.wav"
Global Const $SATK_SFX_SPIT = "assets/sounds/sfx/105__SFX_spit.wav"
Global Const $SATK_SFX_CHAIR_DRAG = "assets/sounds/sfx/35__SFX_chairDrag.wav"

; Couleurs de contour de fx.blink (RGB : le contour n'est pas un emetteur).
Global Const $SATK_BLINK_RGB_RED = 0xFF0000
Global Const $SATK_BLINK_RGB_STARE = 0x1EA2E1
Global Const $SATK_BLINK_RGB_BLACK = 0x000000

; Couleurs RGB de pop() et de fx.teint, qui ne passent pas par la palette.
Global Const $SATK_POP_RGB_NOISE = 0xFFC600
Global Const $SATK_TEINT_RGB_SMELL = 0x93B54A
Global Const $SATK_TEINT_RGB_FAINT = 0x448127
Global Const $SATK_TEINT_RGB_ANGRY = 0xAC1313

; Garde-fou des « end("projEnd") » : un projectile ne vole jamais plus longtemps.
Global Const $SATK_PROJ_WAIT_TIMEOUT_MS = 10000

; Le petard de l'original vole en cloche de 40 px (onUpdate), a la vitesse 2 :
; une courbure de projObject de 40 / 25.
Global Const $SATK_FIRECRACKER_HEIGHT = 40
Global Const $SATK_FIRECRACKER_SPEED = 2
Global Const $SATK_FIRECRACKER_W = 5
Global Const $SATK_FIRECRACKER_H = 2

; L'avion en papier de l'original est un projObject de vitesse 2 (l. 7812).
Global Const $SATK_PAPER_PLANE_SPEED = 2

;--- Partition par defaut (l. 8139) ------------------------------------------

;     s.setAnim(SA_EvilGrin);
;     fx.blink(s, 0xFF0000, 3);
;     500;
Func StudentAttackScore_BuildDefault($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[4][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_GRIN, 0, 0, 0, 0], _
            [$SKS_BLINK, $SKS_WHO_ATTACKER, $SATK_BLINK_RGB_RED, 3, 700, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Sans branche « start » (Add_Lol, Add_Angry... l. 8137) : seule l'annonce.
Func StudentAttackScore_BuildNone($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_RESOLVE, 0, 0, 0, 0, 0, 0]]
    Return $aSteps
EndFunc

; Raclement de chaise (67) : la partition par defaut, sous le raclement de chaise
; que le jeu lui a toujours donne -- l'original n'a pas cette attaque.
Func StudentAttackScore_BuildChairScrape($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SKS_SFX, $SATK_SFX_CHAIR_DRAG, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_GRIN, 0, 0, 0, 0], _
            [$SKS_BLINK, $SKS_WHO_ATTACKER, $SATK_BLINK_RGB_RED, 3, 700, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Machouillage (46, l. 4996) : le coup de Event_Chewing s'annonce par
; « fx.word(s, "*chomp chomp*") > 500 ». Avant lui, la partition par defaut.
Func StudentAttackScore_BuildChewing($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_GRIN, 0, 0, 0, 0], _
            [$SKS_BLINK, $SKS_WHO_ATTACKER, $SATK_BLINK_RGB_RED, 3, 700, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_WORD, $SKS_WHO_ATTACKER, "S_Chomp", $PAL_SOURCE, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Voix et bruits (Atk_N_*) -------------------------------------------------

; Chuchotement (14, l. 7603).
;     s.setAnim(SA_Talk); s.lookAt(1,1);
;     fx.symbols(s, Tx.S_Whisper, 6, true, 0,-20);
;     1200; s.setAnim(); s.lookAt(0,0);
Func StudentAttackScore_BuildWhisper($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_TALK, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 1, 1, 0, 0, 0], _
            [$SKS_SYMBOLS, $SKS_WHO_ATTACKER, "S_Whisper", 6, "0,-20", 1, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Rire sardonique (71, l. 7614).
;     s.setAnim(SA_EvilLaugh);
;     fx.symbols(s, Tx.S_Snigger, 6, true, 0, -20);
;     SBANK.laugh01().play(0.6);
;     1200; s.setAnim();
Func StudentAttackScore_BuildSnigger($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_SYMBOLS, $SKS_WHO_ATTACKER, "S_Snigger", 6, "0,-20", 1, 0], _
            [$SKS_SFX, $SATK_SFX_LAUGH_01, 0.6, 0, 0, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Bruit strident (11, l. 7624).
;     400; s.setAnim(SA_EvilGrin); 700;
;     pop(s, Tx.S_HorribleNoise, 0xFFC600, 1500, true);
;     SBANK.noise01().play(0.4);
;     shake(0.5,1500);
;     for(s2 in students) if( s2!=s && s2.fl_visible ) { 200; s2.setAnim(SA_Surprise); }
;     800;
;   else
;     s.setAnim(SA_EvilLaugh);
;     SBANK.laugh03().play(0.2, 0.5);
;     for(s2 in students) if( s2.fl_visible ) s2.updatePose();
;     700; s.setAnim();
Func StudentAttackScore_BuildHorribleNoise($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[15][$SAT_COLS] = [ _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_GRIN, 0, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_POP, $SKS_WHO_ATTACKER, "S_HorribleNoise", $SATK_POP_RGB_NOISE, 1500, 0, 0], _
            [$SKS_SFX, $SATK_SFX_NOISE_01, 0.4, 0, 0, 0, 0], _
            [$SKS_SHAKE, 0.5, 1500, 0, 0, 0, 0], _
            [$SKS_EACH, "StudentAttackScore_SubSurprise", 200, $SKS_EACH_CLASS_OTHERS, 0, 0, 1], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_SFX, $SATK_SFX_LAUGH_03, 0.2, 0.5, 0, 0, 0], _
            [$SKS_EACH, "StudentAttackScore_SubClearPose", 0, $SKS_EACH_CLASS_OTHERS, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Corps de boucle : « 200; s2.setAnim(SA_Surprise); ».
Func StudentAttackScore_SubSurprise($iSkillId = -1, $iTarget = -1)
    Local $aSteps[2][$SAT_COLS] = [ _
            [$SKS_AFTER, 200, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_EACH, $SKS_SA_SURPRISE, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Corps de boucle : « s2.updatePose(); ».
Func StudentAttackScore_SubClearPose($iSkillId = -1, $iTarget = -1)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_SPOSE_CLEAR, $SKS_WHO_EACH, 0, 0, 0, 0, 0]]
    Return $aSteps
EndFunc

; Sonnerie de la mort (75, l. 7651).
;     500; s.lookAt(0,0); s.setAnim(SA_Surprise); s.jump(1);
;     fx.words(s, [Tx.S_PhoneRing, ""], 30, 1.8);
;     Sfx.setChannelVolume(MUSIC_CHANNEL, MUSIC_VOLUME*0.2);
;     ringTone.play();
;     200; s.lookAt(1,0); 600;
;     fx.word(teacher, "..."); s.lookAt(-1,0);
;     500; s.lookAt(1,0); 600; s.lookAt(-1,0); 1200;
;   else
;     teacher.setAnim(); 1200; s.setAnim(); s.lookAt(0,1);
;     ringTone.setVolume(0.4); 400; s.ambiant("..."); 300;
;     fx.word(s, Tx.S_PhoneOff); SBANK.bip02().play(0.6); ringTone.stop();
;     800; s.lookAt(0,0); applySoundState();
;
; fx.words tire chaque mot dans [S_PhoneRing, ""] : la moitie des trente sont
; vides, d'ou quinze « Bip ! ».
Func StudentAttackScore_BuildPhoneRing($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[34][$SAT_COLS] = [ _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 1, 0, 0, 0, 0], _
            [$SKS_WORDS, $SKS_WHO_ATTACKER, "S_PhoneRing", 15, 1.8, 0, 0], _
            [$SKS_MUSIC_DUCK, 0.2, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SATK_SFX_RINGTONE, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 1, 0, 0, 0, 0], _
            [$SKS_WAIT, 600, 0, 0, 0, 0, 1], _
            [$SKS_WORD, $SKS_WHO_TEACHER, "S_Silence", $PAL_SOURCE, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, -1, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 1, 0, 0, 0, 0], _
            [$SKS_WAIT, 600, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, -1, 0, 0, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_SFX_FADE, $SATK_SFX_RINGTONE, 0.4, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "S_Silence", 1, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_WORD, $SKS_WHO_ATTACKER, "S_PhoneOff", $PAL_SOURCE, 0, 0, 0], _
            [$SKS_SFX, $SATK_SFX_BIP_02, 0.6, 0, 0, 0, 0], _
            [$SKS_SFX_STOP, $SATK_SFX_RINGTONE, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_MUSIC_RESTORE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Petard super mammouth (58, l. 7690).
;     s.setAnim(SA_EvilGrin); 500; s.jump(1);
;     _launch();       // drawBox(5, 2, 0xD70000), speed 2, cloche de 40 px, bombParts
;     end;
;     shake(3,1000); fx.flashBang(0.5,500);
;     SBANK.explosionLong().play();
;     fx.bomb(target.x, target.y);
;     for(s2 in students) s2.jump(3);
;     s.setAnim(); fx.surprise(teacher); teacher.jump(3);
;     300;
;
; La cible est la porte de la classe (Const.EXIT de l'original).
Func StudentAttackScore_BuildFirecracker($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[15][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_GRIN, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 1, 0, 0, 0, 0], _
            [$SKS_CALL, "StudentAttackScore_LaunchFirecracker", 0, 0, 0, 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsProjEnded", $SATK_PROJ_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_SHAKE, 3, 1000, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.5, 500, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_EXPLOSION_LONG, 0, 0, 0, 0, 0], _
            [$SKS_CALL, "StudentAttackScore_FirecrackerBomb", 0, 0, 0, 0, 0], _
            [$SKS_EACH, "StudentAttackScore_SubJump3", 0, $SKS_EACH_CLASS, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_TEACHER, "", $PAL_SOURCE, 0, 0], _
            [$SKS_TJUMP, 3, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Corps de boucle : « s2.jump(3); ».
Func StudentAttackScore_SubJump3($iSkillId = -1, $iTarget = -1)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_JUMP, $SKS_WHO_EACH, 3, 0, 0, 0, 0]]
    Return $aSteps
EndFunc

; Point d'arrivee du petard : la porte de la classe, en coordonnees MONDE.
Func StudentAttackScore_GetDoorPoint(ByRef $iX, ByRef $iY)
    $iX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR)
    $iY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR)
EndFunc

; _launch() : le petard part de la tete de l'eleve (+6, comme projObject) vers la
; porte, en cloche, et seme ses bombParts tout le long. Step CALL : quatre
; arguments, inutilises.
Func StudentAttackScore_LaunchFirecracker($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iFx = 0, $iFy = 0
    If Not SkillScore_GetWhoPoint($SKS_WHO_ATTACKER, $SKS_PT_HEAD, -1, $iFx, $iFy) Then Return
    Local $iTx = 0, $iTy = 0
    StudentAttackScore_GetDoorPoint($iTx, $iTy)
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    $iFx = Gfx_WorldToLayerX($iFx)
    $iFy = Gfx_WorldToLayerY($iFy)
    $iTx = Gfx_WorldToLayerX($iTx)
    $iTy = Gfx_WorldToLayerY($iTy) - 1

    Local $iProj = Fx_ProjObject($iFx, $iFy, $iTx, $iTy, $FX_COL_ORIG_FIRECRACKER, $SATK_FIRECRACKER_SPEED, _
            $SATK_FIRECRACKER_HEIGHT / $CFG_PROJOBJECT_ARC_BASE, $SATK_FIRECRACKER_W, $SATK_FIRECRACKER_H)
    If $iProj < 0 Then Return
    Local $iFlightMs = Projectile_EstimateFlightMs($iFx, $iFy + $CFG_PROJOBJECT_START_DY, $iTx, $iTy, $SATK_FIRECRACKER_SPEED)
    SkillScore_MarkProjEnd($iFlightMs)
    SkillScore_BeginTrail($iFx, $iFy + $CFG_PROJOBJECT_START_DY, $iTx, $iTy, $SATK_FIRECRACKER_HEIGHT, $iFlightMs)
EndFunc

; fx.bomb(target.x, target.y), a la porte.
Func StudentAttackScore_FirecrackerBomb($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iX = 0, $iY = 0
    StudentAttackScore_GetDoorPoint($iX, $iY)
    Gfx_PlayAtWorld($TCS_GFX_BOMB, $iX, $iY, 0, $PAL_SOURCE)
EndFunc

; Baillement (5, l. 7734).
;     s.setAnim(SA_Yawn); fx.bubbles(s); 500;
;     fx.word(s, "Awwww...", Const.ATK_TXT_COLOR) > 600;
;     fx.bubbles(s);
;   else s.setAnim();
Func StudentAttackScore_BuildYawn($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[8][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_YAWN, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_BUBBLES, $SKS_WHO_ATTACKER, "", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_WORD, $SKS_WHO_ATTACKER, "S_Yawn", $FX_COL_ORIG_ATK_TXT, 0, 0, 0], _
            [$SKS_WAIT, 600, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_BUBBLES, $SKS_WHO_ATTACKER, "", $PAL_SOURCE, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Fredonne (36, l. 7746).
;     500; s.setAnim(SA_Talk); fx.notes(s, 8,1.2); 1200; s.setAnim(); 200;
Func StudentAttackScore_BuildHum($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_TALK, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_NOTES, $SKS_WHO_ATTACKER, "8,1.2", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Ouin ! (54, l. 7757).
;     500; s.setAnim(SA_Cry); 1200; s.setAnim(); 200;
Func StudentAttackScore_BuildCry($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[6][$SAT_COLS] = [ _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_CRY, 0, 0, 0, 0], _
            [$SKS_WAIT, 1200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Projectiles (Atk_Ph_*) ----------------------------------------------------
;
; Preparation commune :
;     s.setAnim(SA_EvilLaugh); 400; s.jump(2);
;     300 >> s.setAnim(SA_Evil);
;     300 >> s.lookAt(0,1);
; Les deux « 300 >> » ne retiennent pas la partition : le projectile part au saut.
; « end("projEnd") » attend l'arrivee du premier projectile lance.

; Boulette en papier (10, l. 7771).
;     <preparation> SBANK.windLong().play();
;     fx.projObject(s,teacher, 3.5, 1.0, 0xEAE8DF,3,3);
;     end("projEnd"); SBANK.projHit().play(); s.setAnim();
;   else s.lookAt(0,0);
Func StudentAttackScore_BuildPaperPellet($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[14][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_WIND_LONG, 0, 0, 0, 0, 0], _
            [$SKS_SPROJ, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $FX_COL_ORIG_PELLET, "3.5,1,3,3", 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsProjEnded", $SATK_PROJ_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_PROJ_HIT, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Elastique meurtrier (30, l. 7788).
;     <preparation> SBANK.elastic().play();
;     for(i in 0...3) {
;         i*100 >> s.jump(2);
;         i*100 >> fx.projObject(s,teacher, 5, 0, 0xFFBF00,5,2);
;     }
;     end("projEnd"); SBANK.projHit().play(); s.setAnim(); fx.flashBang(0.5, 400);
;   else s.lookAt(0,0);
Func StudentAttackScore_BuildRubberBand($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[24][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_SFX, $SATK_SFX_ELASTIC, 0, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_SPROJ, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $FX_COL_ORIG_ELASTIC, "5,0,5,2", 0, 0], _
            [$SKS_AFTER, 100, 0, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 100, 0, 0, 0, 0, 0], _
            [$SKS_SPROJ, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $FX_COL_ORIG_ELASTIC, "5,0,5,2", 0, 0], _
            [$SKS_AFTER, 200, 0, 0, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 200, 0, 0, 0, 0, 0], _
            [$SKS_SPROJ, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $FX_COL_ORIG_ELASTIC, "5,0,5,2", 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsProjEnded", $SATK_PROJ_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_PROJ_HIT, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.5, 400, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Avion en papier (3, l. 7809).
;     700; <preparation> SBANK.windLong().play(0.3);
;     _launch();      // projObject(s,teacher, 2, 0.3, ...) redessine en avion blanc, avec ombre
;     end("projEnd"); SBANK.projHit().play(); s.setAnim();
;   else s.lookAt(0,0);
;
; L'avion est le sprite du jeu (StudentPaperPlane.au3, avion et ombre cuits dans
; l'image) ; il vole le temps du projObject de l'original.
Func StudentAttackScore_BuildPaperPlane($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[15][$SAT_COLS] = [ _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_WIND_LONG, 0.3, 0, 0, 0, 0], _
            [$SKS_CALL, "StudentAttackScore_LaunchPaperPlane", 0, 0, 0, 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsProjEnded", $SATK_PROJ_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_PROJ_HIT, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; L'avion part de la tete du lanceur vers celle de James, le temps qu'aurait mis le
; projObject de l'original (vitesse 2, depart 6 px sous la tete).
Func StudentAttackScore_LaunchPaperPlane($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iFx = 0, $iFy = 0, $iTx = 0, $iTy = 0
    If Not SkillScore_GetWhoPoint($SKS_WHO_ATTACKER, $SKS_PT_HEAD, -1, $iFx, $iFy) Then Return
    If Not SkillScore_GetWhoPoint($SKS_WHO_TEACHER, $SKS_PT_HEAD, -1, $iTx, $iTy) Then Return
    If Anim_IsMuted() Then Return
    Local $iFlightMs = Projectile_EstimateFlightMs($iFx, $iFy + $CFG_PROJOBJECT_START_DY, $iTx, $iTy, $SATK_PAPER_PLANE_SPEED)
    $iFlightMs = StudentPaperPlane_Launch($g_iSkillScoreTarget, $iFlightMs)
    SkillScore_MarkProjEnd($iFlightMs)
EndFunc

; Pave de la Sorbonne (57, l. 7843).
;     <preparation> SBANK.windShort().play(); 700>>fallSfx.play();
;     fx.projObject(s,teacher, 2.5, 1, 0xC0C0C0,7,4);
;     end("projEnd");
;     fx.smokeBomb(teacher, 0x535353); fallSfx.stop();
;     SBANK.projHit().play(); SBANK.explosion02().play();
;     s.setAnim(); fx.flashBang(0.7, 1000);
;   else s.lookAt(0,0);
Func StudentAttackScore_BuildCobblestone($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[19][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_WIND_SHORT, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SATK_SFX_FALL_01, 0, 0, 700, 0, 0], _
            [$SKS_SPROJ, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $FX_COL_ORIG_COBBLE, "2.5,1,7,4", 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsProjEnded", $SATK_PROJ_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_WHO_TEACHER, "", $FX_COL_ORIG_COBBLE_SMOKE, 0, 0], _
            [$SKS_SFX_STOP, $SATK_SFX_FALL_01, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_PROJ_HIT, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_EXPLOSION_02, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.7, 1000, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Punaises (65, l. 7867). to = la victime.
;     700; s.setAnim(SA_EvilLaugh); 400; s.jump(2);
;     s.lookAt(0,1); s.setAnim(SA_Evil);
;     fx.itemRain(to, 0xD9CEB9, 10); 100;
;     to.setAnim(SA_Surprise); to.lookAt(0,-1); 300;
;     to.jump(2); to.setAnim(SA_Sneeze); shake(0.2, 500);
;     s.setAnim(); 800;
Func StudentAttackScore_BuildThumbtacks($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[18][$SAT_COLS] = [ _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_ITEM_RAIN, $SKS_WHO_VICTIM, "10", $FX_COL_ORIG_THUMBTACK, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_VICTIM, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_VICTIM, 0, -1, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_VICTIM, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_VICTIM, $SKS_SA_SNEEZE, 0, 0, 0, 0], _
            [$SKS_SHAKE, 0.2, 500, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Eclair (28, l. 7890).
;     s.setAnim(SA_EvilEyes); 400;
;     fx.flashBang(0.1, 1000); fx.charge(s, 0x00BFFF);
;     400 >> s.setAnim(SA_EvilLaugh);
;     1400;
;     fx.lightning(s,teacher, 0x00BFFF);
;     teacher.setAnim(TA_Shock);
;     fx.smallExplosion(teacher, 0x00BFFF);
;     fx.flashBang(0.2, 1500);
;     teacher.cd.set("hitSkip", 30);     // pas de reaction commune au coup
;   else
;     s.setAnim(SA_EvilLaugh); 700; s.setAnim(); 300; teacher.setAnim();
Func StudentAttackScore_BuildLightning($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[18][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_EYES, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_FLASH, 0.1, 1000, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_CHARGE, $SKS_WHO_ATTACKER, "", $FX_COL_LIGHTNING, 0, 0], _
            [$SKS_AFTER, 400, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 1400, 0, 0, 0, 0, 1], _
            [$SKS_BEAM, $TCS_GFX_LIGHTNING, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $FX_COL_LIGHTNING, "", 0], _
            [$SKS_POSE, $SKS_TA_SHOCK, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMALL_EXPLOSION, $SKS_WHO_TEACHER, "", $FX_COL_LIGHTNING, 0, 0], _
            [$SKS_FLASH, 0.2, 1500, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Postillons (62, l. 7914).
;     700; s.setAnim(SA_Surprise); 400; shake(0.5,300);
;     s.say(Tx.S_Sneeze); s.jump(2); s.lookAt(0,1); s.setAnim(SA_Sneeze);
;     SBANK.spit().play();
;     for(i in 0...10) _launch(i);   // projObject(s,teacher, rnd(6,7), rnd(0,0.1), 0xFFFFFF,1,1),
;                                     // halo blanc, pixel, delay = i*0.5
;     end("projEnd"); SBANK.projHit().play(); s.setAnim(); SBANK.bigHit02().play();
;   else s.lookAt(0,0);
Func StudentAttackScore_BuildSpit($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[18][$SAT_COLS] = [ _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_SURPRISE, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_SHAKE, 0.5, 300, 0, 0, 0, 0], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "S_Sneeze", 1, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_SNEEZE, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_SFX, $SATK_SFX_SPIT, 0, 0, 0, 0, 0], _
            [$SKS_SPROJ, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $PAL_WHITE, "6,0,1,1,7,0.1,10,0.5,1", 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsProjEnded", $SATK_PROJ_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_SFX, $SKS_SFX_PROJ_HIT, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_BIG_HIT_02, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Lance-pierre (43, l. 7945).
;     700; <preparation> SBANK.windLong().play(); sfx.play(0.4);   // fall01
;     fx.projObject(s,teacher, 4, 0.3, 0xB3B9CE,5,5);
;     end("projEnd"); sfx.stop(); SBANK.projHit().play(); s.setAnim(); fx.flashBang(0.7, 1000);
;   else s.lookAt(0,0);
Func StudentAttackScore_BuildSlingshot($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[18][$SAT_COLS] = [ _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_WIND_LONG, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SATK_SFX_FALL_01, 0.4, 0, 0, 0, 0], _
            [$SKS_SPROJ, $SKS_WHO_ATTACKER, $SKS_WHO_TEACHER, $FX_COL_ORIG_STONE, "4,0.3,5,5", 0, 0], _
            [$SKS_WAIT_UNTIL, "SkillScore_IsProjEnded", $SATK_PROJ_WAIT_TIMEOUT_MS, 0, 0, 0, 1], _
            [$SKS_SFX_STOP, $SATK_SFX_FALL_01, 0, 0, 0, 0, 0], _
            [$SKS_SFX, $SKS_SFX_PROJ_HIT, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.7, 1000, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Attaques psychologiques (Atk_Ps_*) ----------------------------------------

; Regard obsedant (70, l. 7968).
;     s.setAnim(SA_EvilEyes); fx.psyAttack(s, 0xFFFF00, 6);
;     fx.blink(s, 0x1EA2E1,3, 2000); 1000; s.lookAt(0,1); 700;
;   else
;     500; fx.word(teacher, "..."); 500; s.lookAt(0,0); 400; s.setAnim();
Func StudentAttackScore_BuildStare($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[14][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_EYES, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PSY_ATTACK, $SKS_WHO_ATTACKER, "6", $FX_COL_ORIG_YELLOW, 0, 0], _
            [$SKS_BLINK, $SKS_WHO_ATTACKER, $SATK_BLINK_RGB_STARE, 3, 2000, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_WORD, $SKS_WHO_TEACHER, "S_Silence", $PAL_SOURCE, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Insulte (40, l. 7988).
;     600; s.jump(2); s.setAnim(SA_Talk); s.say(tg.m_taunt());
;     fx.surprise(s, 0xFF9300); 1000; s.setAnim(); s.updatePose();
;   else
;     s.setAnim(SA_Laugh); 1000; s.setAnim(); s.updatePose();
Func StudentAttackScore_BuildInsult($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[11][$SAT_COLS] = [ _
            [$SKS_WAIT, 600, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_TALK, 0, 0, 0, 0], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "m_taunt", 2, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_ATTACKER, "", $FX_COL_ORIG_TAUNT_ORANGE, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Grimace (38, l. 8008).
;     s.jump(2); s.setAnim(SA_Tongue); fx.surprise(s); 1000;
;     s.setAnim(SA_EvilLaugh); 500;
Func StudentAttackScore_BuildGrimace($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_TONGUE, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SURPRISE, $SKS_WHO_ATTACKER, "", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Odeur deplaisante (52, l. 8019).
;     tw.create(s, "shakeX", 0.2, TEaseIn, 1000).onEnd = function() s.shakeX = 0;
;     1000; s.jump(2);
;     fx.smoke(s, 0x8AB53C, 0.6, 8); fx.groundSmoke(s, 0x5F7B28);
;     1000;
;   coups encaisses (l. 4997 et l. 5988) :
;     fx.teint(teacher, 0x93B54A, 0.7, 1500);
;     pour chaque eleve touche : fx.teint(s, 0x93B54A, 0.7, 1500) > 700;
;   else
;     200; teacher.setDir(0) > 100; s.say("Oops.");
Func StudentAttackScore_BuildBadSmell($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[15][$SAT_COLS] = [ _
            [$SKS_SSHAKE, $SKS_WHO_ATTACKER, 0.2, 1000, 1, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMOKE, $SKS_WHO_ATTACKER, "0.6,8", $FX_COL_ORIG_SMELL_GREEN, 0, 0], _
            [$SKS_FX, $TCS_GFX_GROUND_SMOKE, $SKS_WHO_ATTACKER, "", $FX_COL_GROUNDSMOKE, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_TEINT, $SKS_WHO_TEACHER, $SATK_TEINT_RGB_SMELL, 0.7, 1500, 0, 0], _
            [$SKS_EACH, "StudentAttackScore_SubSmellTeint", 700, $SKS_EACH_AFFECTED, 0, 0, 1], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "S_Oops", 1, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Corps de boucle : « fx.teint(s, 0x93B54A, 0.7, 1500) > 700; ».
Func StudentAttackScore_SubSmellTeint($iSkillId = -1, $iTarget = -1)
    Local $aSteps[1][$SAT_COLS] = [[$SKS_TEINT, $SKS_WHO_EACH, $SATK_TEINT_RGB_SMELL, 0.7, 1500, 0, 0]]
    Return $aSteps
EndFunc

;--- Attaques a etat --------------------------------------------------------------

; Gaz hilarant (37, l. 8036).
;     300; s.setAnim(SA_EvilGrin); 500; s.say(Tx.S_Grenade);
;     teacher.setDir(0); 1000; s.jump(3);
;     fx.smallExplosion(s, 0xFFD900);
;     fx.smokeNova(s.getFeet(), 0xFFD900, 1.5, 0.4);
;     fx.flashBang(0.5, 200); shake(1, 1000); 800;
;   else s.updatePose();
Func StudentAttackScore_BuildLaughingGas($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[15][$SAT_COLS] = [ _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_GRIN, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "S_Grenade", 1, 0, 0, 0], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 3, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMALL_EXPLOSION, $SKS_WHO_ATTACKER, "", $FX_COL_ORIG_GOLD, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMOKE_NOVA, $SKS_WHO_ATTACKER, "1.5,1", $FX_COL_ORIG_GOLD, 0, 0], _
            [$SKS_FLASH, 0.5, 200, 0, 0, 0, 0], _
            [$SKS_SHAKE, 1, 1000, 0, 0, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Malaise vagal (47, l. 8057).
;     700; s.say("!!"); s.jump(2);
;     300>>fx.teint(s, 0x448127, 0.7, 1500);
;     100>>s.setAnim(SA_Sad);
;     800; s.say(Tx.S_Faint); 1500;
;   else fx.bubbles(s);
Func StudentAttackScore_BuildFaint($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[12][$SAT_COLS] = [ _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "S_Malaise", 1, 0, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_TEINT, $SKS_WHO_ATTACKER, $SATK_TEINT_RGB_FAINT, 0.7, 1500, 0, 0], _
            [$SKS_AFTER, 100, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_SAD, 0, 0, 0, 0], _
            [$SKS_WAIT, 800, 0, 0, 0, 0, 1], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "S_Faint", 1, 0, 0, 0], _
            [$SKS_WAIT, 1500, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_BUBBLES, $SKS_WHO_ATTACKER, "", $PAL_SOURCE, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Ennui (33 et 34, l. 8075).
;     s.setAnim(SA_Bored); s.lookAt(0,1); 300;
;   else
;     500; s.say(Tx.S_Boredom); 1000; s.lookAt(0,1); 100; s.lookAt(0,0); 100;
;     s.setAnim(); s.updatePose();
Func StudentAttackScore_BuildBoredom($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[13][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_BORED, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SSAY, $SKS_WHO_ATTACKER, "S_Boredom", 1, 0, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 1, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 100, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Demotivation (25, l. 8095).
;     s.setAnim(SA_EvilGrin);
;     fx.smokeNova(s.getFeet(), 0x0, 0.5, true, 1.3);
;     100 >> fx.blink(s, 0x0, 5, 600);
;     700; s.jump(3); s.setAnim(SA_EvilLaugh);
;     fx.nova(s.getHead(), 0x0, 2);
;     300 >> fx.smokeNova(s.getFeet(), 0x0, 1.3, 1);
;     1000;
;   else s.setAnim();
;
; Le noir des effets est $FX_COL_ATTACK_BLACK, que le moteur detourne vers sa
; couche sombre (#1051) : la composition additive n'ecrirait rien.
Func StudentAttackScore_BuildDemotivation($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[13][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_GRIN, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMOKE_NOVA, $SKS_WHO_ATTACKER, "0.5,1,1.3", $FX_COL_ATTACK_BLACK, 0, 0], _
            [$SKS_AFTER, 100, 0, 0, 0, 0, 0], _
            [$SKS_BLINK, $SKS_WHO_ATTACKER, $SATK_BLINK_RGB_BLACK, 5, 600, 0, 0], _
            [$SKS_WAIT, 700, 0, 0, 0, 0, 1], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 3, 0, 0, 0, 0], _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_EVIL_LAUGH, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_NOVA, $SKS_WHO_ATTACKER, "2", $FX_COL_ATTACK_BLACK, 0, 0], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SMOKE_NOVA, $SKS_WHO_ATTACKER, "1.3,1", $FX_COL_ATTACK_BLACK, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Cape d'invisibilite (13, l. 8113).
;     fx.smoke(s, 0xE5E5E5, 0.8) > 300;
; La fin de l'etat (l. 5562 : smokeBomb, s.jump(1.5)) est jouee au retrait de
; l'etat 9 (SkillScore_PlayInvisibilityEnd).
Func StudentAttackScore_BuildInvisibility($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[3][$SAT_COLS] = [ _
            [$SKS_FX, $TCS_GFX_SMOKE, $SKS_WHO_ATTACKER, "0.8", $FX_COL_ORIG_INVISIBLE_SMOKE, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Endormi (31, l. 8121). ts(0) = l'eleve lui-meme (cible 'self').
;     s.setAnim(SA_Tired); s.lookAt(-1,0);
;     fx.bubbles(ts(0)) > 1400; s.lookAt(0,0);
;   else fx.symbols(ts(0), "z", 6, true);
Func StudentAttackScore_BuildAsleep($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[7][$SAT_COLS] = [ _
            [$SKS_SPOSE, $SKS_WHO_ATTACKER, $SKS_SA_TIRED, 0, 0, 0, 0], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, -1, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_BUBBLES, $SKS_WHO_ATTACKER, "", $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 1400, 0, 0, 0, 0, 1], _
            [$SKS_LOOK, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_SYMBOLS, $SKS_WHO_ATTACKER, "S_Zzz", 6, "", 1, 0] _
            ]
    Return $aSteps
EndFunc

; Enerve (32) : Add_Angry n'a pas de branche « start » (l. 8137) ; sa figure est
; celle de la pose de l'etat Angry (L_AddState, l. 5526), jouee une fois l'etat
; applique.
;     fx.cloud(s, 0x111317); fx.teint(s, 0xAC1313, 0.5, 1000);
;     200; s.updatePose(); fx.cloud(s, 0x111317);
;     1000; fx.papers(s, 6); s.jump(2);
Func StudentAttackScore_BuildAngry($iAttacker = -1, $iAttackIndex = -1)
    Local $aSteps[9][$SAT_COLS] = [ _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_CLOUD, $SKS_WHO_ATTACKER, "", $FX_COL_CLOUD, 0, 0], _
            [$SKS_TEINT, $SKS_WHO_ATTACKER, $SATK_TEINT_RGB_ANGRY, 0.5, 1000, 0, 0], _
            [$SKS_WAIT, 200, 0, 0, 0, 0, 1], _
            [$SKS_SPOSE_CLEAR, $SKS_WHO_ATTACKER, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_CLOUD, $SKS_WHO_ATTACKER, "", $FX_COL_CLOUD, 0, 0], _
            [$SKS_WAIT, 1000, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_PAPERS, $SKS_WHO_ATTACKER, "6", $PAL_SOURCE, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_ATTACKER, 2, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc
