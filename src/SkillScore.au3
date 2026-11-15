#include-once

; Partitions de skill de James, fideles a l'original (issue #1133).
;
; POURQUOI : dans l'original (docs/client/src/Manager.hx, doTeacherAction), chaque
; action est une courte partition (cm.create) : pose, effet, son, attente, petit
; decalage du prof (t.pull), saut de l'eleve (s.jump), flash (fx.flashBang),
; tremblement (shake). Chez nous chaque skill avait sa machine a etats, et les
; gestes fins s'y perdaient. Ce module joue ces partitions telles quelles, sur le
; moteur des attaques d'eleves (StudentAnimTimeline.au3, $SAT_*).
;
; LA CINEMATIQUE DE JAMES garde ses deplacements (SkillScore_BuildCutscene) :
; marche jusqu'au node ATTACK, $TCS_CALL SkillScore_Start, $TCS_WAIT_CALL
; SkillScore_IsDone, puis la fin commune de l'original (l. 7564 : pose de repos,
; 300 ms, James se redresse en 300 ms pendant qu'il retourne au tableau).
;
; AJOUTER UNE PARTITION : une fonction SkillScore_BuildXxx($iSkillId, $iTarget)
; qui rend un tableau [n][$SAT_COLS] de pas $SKS_*, et une ligne
; SkillAnim_RegisterScore dans SkillAnim_RegisterAll. Ecrire la partition au plus
; pres du cm.create d'origine : memes pas, memes durees, memes couleurs, memes sons.
; L'ORIGINAL PRIME sur les conventions du jeu (regle des 250 ms entre eleves,
; $ATTACK_FX_TO_LOSS_MS...) : elles ne s'appliquent pas ici.
;
; Traduction de la notation de l'original :
;   x;                 un pas (asynchrone : SYNC a 0)
;   x > N  /  N;       x puis $SKS_WAIT N
;   N >> x             $SKS_AFTER N puis x : x part N ms plus tard, sans retenir
;   for(s in affected) $SKS_EACH : la meme sous-partition pour chaque eleve touche
;   t.setAnim(TA_*)    $SKS_POSE (table des poses ci-dessous)
;   t.setDir(d)        $SKS_FACE d
;
; COUPURE DES ANIMATIONS (touche A, AnimToggle.au3) : le module est enregistre
; dans SkillAnimKit avec ses hooks d'occupation et de mise a jour, il est donc
; avance en accelere comme les autres. Toutes ses horloges suivent le delta de
; frame ; effets, sons, bulles et tremblements sont coupes pendant l'avance.

;--- Table des poses du prof ------------------------------------------------
;
; TeacherAnim de l'original (iso/Teacher.hx, updateMC) -> clip de la feuille
; regeneree depuis le .fla (#1141). Le clip de DOS sert aux directions 0 et 3, celui
; de FACE aux directions 1 et 2 ; toutes les poses d'attaque n'existent que de dos.
;
;   TA_Point        finger      $JAMES_ANIM_BACK_FINGER
;   TA_PointCool    fingerCool  $JAMES_ANIM_BACK_FINGER_COOL / FRONT_FINGER_COOL
;   TA_Palm         handBlock   $JAMES_ANIM_BACK_HAND_BLOCK
;   TA_DoublePalm   shoot       $JAMES_ANIM_BACK_SHOOT
;   TA_Explain      talk        $JAMES_ANIM_BACK_TALK
;   TA_Charge       charge      $JAMES_ANIM_BACK_CHARGE
;   TA_ChargeFloat  charge2     $JAMES_ANIM_BACK_CHARGE2
;   TA_ChargeStand  hit         $JAMES_ANIM_BACK_HIT
;   TA_Listen       wait        $JAMES_ANIM_FRONT_WAIT        (face seulement)
;   TA_Good         good        $JAMES_ANIM_FRONT_GOOD        (face seulement)
;   TA_Wait         croise      $JAMES_ANIM_BACK_CROISE / FRONT_CROISE
;   TA_Pocket       colis       $JAMES_ANIM_FRONT_COLIS       (face seulement)
;   TA_Gun          fusil       $JAMES_ANIM_BACK_FUSIL
;   TA_WriteBoard   scribe      $JAMES_ANIM_BACK_SCRIBE / FRONT_SCRIBE
;   TA_Hit          poc         $JAMES_ANIM_FRONT_POC
;   TA_WTF          goutte      $JAMES_ANIM_BACK_GOUTTE
;   TA_Slap         baffe       $JAMES_ANIM_FRONT_CLAQUE / BACK_CLAQUE (le libelle
;                               « baffe » n'existe pas dans le .fla : « claque »)
;   setAnim()       stand       $SKS_POSE_STAND : stand de la vue courante

;--- Verbes -----------------------------------------------------------------
;
; Colonnes $SAT_A1..$SAT_A5 et $SAT_SYNC (StudentAnimTimeline.au3). Un pas
; SYNCHRONE retient la partition jusqu'a sa fin ; $SKS_WAIT l'est toujours.
;
;   $SKS_END        arrete la partition.
;   $SKS_WAIT       A1 = ms.
;   $SKS_AFTER      A1 = ms. Le pas SUIVANT part A1 ms plus tard, sans retenir la
;                   partition (« N >> x » de l'original). Dans une sous-partition
;                   $SKS_EACH, le delai court depuis le tour de l'eleve.
;   $SKS_RESOLVE    applique le skill (SkillCast_ApplyPending), une seule fois.
;
;   Effets ($SKS_AT_* : ou les poser)
;   $SKS_FX         A1 = effet $TCS_GFX_*, A2 = ancre $SKS_AT_*, A3 = parametre de
;                   l'emetteur (nombre d'entailles, direction d'airWave --
;                   $SKS_DIR_CURRENT = celle de James), A4 = couleur (index de
;                   palette, $PAL_SOURCE = couleur source ; 0 vaut $PAL_WHITE),
;                   A5 = 1 pour taire le son que l'emetteur de l'original joue
;                   lui-meme (airWave : windShort a 0.4).
;   $SKS_BEAM       A1 = effet a deux points (projDots, projLines, lightning,
;                   projObject, projLaunch), A2 = ancre de depart, A3 = ancre
;                   d'arrivee, A4 = couleur, A5 = parametre (nombre de points).
;                   Synchrone = attendre l'arrivee (estimee ; projDots seulement).
;   $SKS_FLASH      A1 = opacite, A2 = ms (fx.flashBang).
;   $SKS_SHAKE      A1 = puissance, A2 = ms (shake de Manager : 5 x pow px).
;   $SKS_SYMBOLS    A1 = cle i18n, A2 = nombre, A3 = 1 = lent, A4/A5 = dx/dy
;                   (fx.symbols sur la tete de James).
;
;   James
;   $SKS_POSE       A1 = clip $JAMES_ANIM_*, ou $SKS_POSE_STAND. Joue le clip avec
;                   les durees de l'original.
;   $SKS_FACE       A1 = direction de l'original 0..3, ou $SKS_DIR_TARGET (vers la
;                   cible, le $bFlipX de la cinematique).
;   $SKS_PULL       A1/A2 = dx/dy en CASES, A3 = ms (t.pull, courbe TBurnIn).
;   $SKS_SAY        A1 = cle i18n, A2 = ms (0 = au nombre de mots), A3 = nom du
;                   placeholder a remplir avec le prenom de la cible ("" = aucun).
;   $SKS_SFX        A1 = wav ou famille "@...", A2 = volume (0 = plein), A3 =
;                   panoramique, A4 = delai en ms. Ne retient jamais la partition.
;   $SKS_SFX_STOP   A1 = wav. $SKS_SFX_FADE A1 = wav, A2 = volume vise, A3 = ms.
;
;   Eleves ($SKS_WHO_TARGET = la cible du skill, $SKS_WHO_EACH = l'eleve du tour
;   dans une sous-partition $SKS_EACH)
;   $SKS_JUMP       A1 = qui, A2 = puissance de s.jump(n). Synchrone = attendre
;                   l'atterrissage.
;   $SKS_EXPR       A1 = qui, A2 = bouche, A3 = yeux, A4 = bras (-1 = ne rien forcer).
;   $SKS_EXPR_CLEAR A1 = qui (s.updatePose : retour a la pose de jeu).
;   $SKS_LOOK       A1 = qui, A2 = ms (regard de cote).
;   $SKS_OFFSET     A1 = qui, A2/A3 = dx/dy en CASES, A4 = ms (s.pull).
;   $SKS_EACH       A1 = fonction qui construit la sous-partition, A2 = ms entre
;                   deux eleves (la somme des attentes du corps de boucle de
;                   l'original). Les eleves sont servis par SequencedQueue.au3 ;
;                   synchrone = attendre la fin du dernier tour. La sous-partition
;                   ne contient que des pas instantanes et des $SKS_AFTER.
Global Enum $SKS_END = 0, $SKS_WAIT, $SKS_AFTER, $SKS_RESOLVE, _
        $SKS_FX, $SKS_BEAM, $SKS_FLASH, $SKS_SHAKE, $SKS_SYMBOLS, _
        $SKS_POSE, $SKS_FACE, $SKS_PULL, $SKS_SAY, $SKS_SFX, $SKS_SFX_STOP, $SKS_SFX_FADE, _
        $SKS_JUMP, $SKS_EXPR, $SKS_EXPR_CLEAR, $SKS_LOOK, $SKS_OFFSET, $SKS_EACH, _
        $SKS_VERB_COUNT

; Ancres des effets.
Global Enum $SKS_AT_TEACHER = 0, $SKS_AT_TEACHER_FEET, $SKS_AT_TARGET, $SKS_AT_EACH, _
        $SKS_AT_TARGET_SEAT, $SKS_AT_EACH_SEAT

Global Const $SKS_WHO_TARGET = -1
Global Const $SKS_WHO_EACH = -2
Global Const $SKS_POSE_STAND = -1
Global Const $SKS_DIR_TARGET = -1
Global Const $SKS_DIR_CURRENT = -1

; Le son que fx.airWave joue lui-meme dans l'original (Fx.hx:116).
Global Const $SKS_AIRWAVE_SFX = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SKS_AIRWAVE_SFX_VOLUME = 0.4

; Fin commune de l'original (Manager.hx:7575) : t.setAnim() ; 300 ;
; t.pull(0, 0, 300) ; t.back().
Global Const $SKS_END_POSE_HOLD_MS = 300
Global Const $SKS_END_PULL_MS = 300

; Natures des entrees de la file des eleves ($SKS_EACH).
Global Enum $SKS_EACH_KIND_STUDENT = 1, $SKS_EACH_KIND_DONE

; Retards en attente ($SKS_AFTER) : instant d'echeance sur l'horloge de la
; partition, tableau d'origine (0 = principal, 1 = sous-partition), pas, eleve.
Global Enum $SKS_LATER_DUE = 0, $SKS_LATER_SUB, $SKS_LATER_INDEX, $SKS_LATER_STUDENT, $SKS_LATER_COLS

; Mouvements d'eleve en cours : saut et decalage, par eleve.
Global Enum $SKS_MOT_STUDENT = 0, $SKS_MOT_HOP_MS, $SKS_MOT_HOP_DUR, $SKS_MOT_HOP_PEAK, _
        $SKS_MOT_FROM_X, $SKS_MOT_FROM_Y, $SKS_MOT_TO_X, $SKS_MOT_TO_Y, $SKS_MOT_PULL_MS, _
        $SKS_MOT_PULL_DUR, $SKS_MOT_COLS

;--- Etat -------------------------------------------------------------------

Global $g_aSkillScoreTimeline[$SATL_STATE_COLS]
Global $g_bSkillScoreInit = False
Global $g_aSkillScoreSteps[0][$SAT_COLS]
Global $g_aSkillScoreSubSteps[0][$SAT_COLS]

; Contexte du skill joue, fige au demarrage.
Global $g_iSkillScoreSkillId = -1
Global $g_iSkillScoreTarget = -1
Global $g_aSkillScoreAffected[0]
Global $g_bSkillScoreResolved = False
; Vue et miroir de James pour la pose de repos et la direction d'airWave.
Global $g_bSkillScoreBack = True

; Horloge de la partition (ms depuis son demarrage) : les $SKS_AFTER s'y datent.
Global $g_fSkillScoreClockMs = 0
; Pas a sauter dans la partition principale, deja confie a la file des retards.
Global $g_iSkillScoreDeferredIndex = -1
Global $g_aSkillScoreLater[0][$SKS_LATER_COLS]

; File des eleves de $SKS_EACH (SequencedQueue.au3) et son horloge.
Global $g_aSkillScoreEachQueue[0][$SEQQ_COLS]
Global $g_fSkillScoreEachClockMs = 0
Global $g_bSkillScoreEachActive = False

; Duree a attendre par le pas synchrone en cours (saut, rayon), figee a l'entree.
Global $g_iSkillScoreStepWaitMs = 0

Global $g_aSkillScoreMotions[0][$SKS_MOT_COLS]
; Eleves dont la partition a change l'expression : rendus a leur pose a la fin.
Global $g_aSkillScoreTouched[0]

; Decalage de James (t.pull), en unites MONDE, interpole de From vers To.
Global $g_fSkillScorePullFromX = 0
Global $g_fSkillScorePullFromY = 0
Global $g_fSkillScorePullToX = 0
Global $g_fSkillScorePullToY = 0
Global $g_fSkillScorePullMs = 0
Global $g_iSkillScorePullDurMs = 0

;--- Partitions -------------------------------------------------------------

; « Enseigner », « Pointe de sagesse », « Apprentissage avancé »
; (Manager.hx:6884, TAction.Teach / BigTeach). Pointe de sagesse prend la teinte
; d'Enseigner.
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
            [$SKS_POSE, $JAMES_ANIM_BACK_TALK, 0, 0, 0, 0, 0], _
            [$SKS_FACE, 0, 0, 0, 0, 0, 0], _
            [$SKS_WAIT, 500, 0, 0, 0, 0, 1], _
            [$SKS_SYMBOLS, "T_Speach", 3, 1, 0, -25, 0], _
            [$SKS_WAIT, 400, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_AT_TEACHER, 0, $PAL_SOURCE, 0, 0], _
            [$SKS_POSE, $JAMES_ANIM_BACK_FINGER, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_PALM_LIGHT, $SKS_AT_TEACHER, 0, SkillScore_TeachColor($iSkillId), 0, 0], _
            [$SKS_SFX, "assets/sounds/sfx/81__SFX_teacherAttack04.wav", 0, 0, 0, 0, 0], _
            [$SKS_PULL, 0, -0.3, 500, 0, 0, 0], _
            [$SKS_SHAKE, 0.5, 200, 0, 0, 0, 0], _
            [$SKS_WAIT, 150, 0, 0, 0, 0, 1], _
            [$SKS_AFTER, 300, 0, 0, 0, 0, 0], _
            [$SKS_POSE, $SKS_POSE_STAND, 0, 0, 0, 0, 0], _
            [$SKS_EACH, "SkillScore_BuildTeachEach", 200, 0, 0, 0, 1], _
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
            [$SKS_EXPR, $SKS_WHO_EACH, $STUDENT_MOUTH_OH, $STUDENT_EYES_ETONNE, -1, 0, 0], _
            [$SKS_JUMP, $SKS_WHO_EACH, 2, 0, 0, 0, 0], _
            [$SKS_FLASH, 0.1, 100, 0, 0, 0, 0], _
            [$SKS_SFX, "assets/sounds/sfx/77__SFX_bigHit02.wav", 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_AT_EACH, 5, SkillScore_TeachColor($iSkillId), 0, 0], _
            [$SKS_AFTER, 400, 0, 0, 0, 0, 0], _
            [$SKS_EXPR_CLEAR, $SKS_WHO_EACH, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; var c = a==TAction.Teach ? 0x10EFEA : 0xFF0000;
Func SkillScore_TeachColor($iSkillId)
    If Int($iSkillId) = $ADVANCED_LEARNING_SKILL_ID Then Return $FX_COL_ORIG_PURE_RED
    Return $FX_COL_ORIG_TEACH
EndFunc

; « La bosse des maths » (Manager.hx:6710, TAction.MathBump).
;
;     t.setAnim(TA_DoublePalm);
;     fx.airWave(t, t.getDir());
;     300;
;     fx.smokeBomb(s, 0xB3C0CE);
;     SBANK.bigHit01().play();
;     fx.slices(s, 3, 0x8080C0);
;     shake(1, 500);
;
; James garde la direction de son arrivee : vers la cible ($bFlipX de la
; cinematique). 0xB3C0CE est la couleur source de smokeBomb ($FX_COL_SMOKEBOMB).
Func SkillScore_BuildMathBump($iSkillId, $iTarget)
    Local $aSteps[9][$SAT_COLS] = [ _
            [$SKS_POSE, $JAMES_ANIM_BACK_SHOOT, 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_AIRWAVE, $SKS_AT_TEACHER, $SKS_DIR_CURRENT, $PAL_SOURCE, 0, 0], _
            [$SKS_WAIT, 300, 0, 0, 0, 0, 1], _
            [$SKS_FX, $TCS_GFX_SMOKE_BOMB, $SKS_AT_TARGET, 0, $PAL_SOURCE, 0, 0], _
            [$SKS_SFX, "assets/sounds/sfx/107__SFX_bigHit01.wav", 0, 0, 0, 0, 0], _
            [$SKS_FX, $TCS_GFX_SLICES, $SKS_AT_TARGET, 3, $FX_COL_ORIG_MATH_SLICES, 0, 0], _
            [$SKS_SHAKE, 1, 500, 0, 0, 0, 0], _
            [$SKS_RESOLVE, 0, 0, 0, 0, 0, 0], _
            [$SKS_END, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Cinematique de James ---------------------------------------------------

; Steps de James, consommes par SkillCast_BuildCutscene pour tout skill dont le
; proprietaire est « SkillScore ». Le skill est applique PAR LA PARTITION
; ($SKS_RESOLVE) ; SkillScore_EnsureResolved, juste apres, est le filet des
; chemins ou elle n'a pas joue (cinematique soldee a la fermeture).
Func SkillScore_BuildCutscene($bFlipX)
    Local $aSteps[11][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillScore_Start", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillScore_IsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillScore_EnsureResolved", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillScore_OnEndPose", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $SKS_END_POSE_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillScore_OnEndPull", 0, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Points d'entree des steps CALL : un step CALL passe toujours quatre arguments.

; Arme la partition du skill en cours de lancement.
Func SkillScore_Start($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_EnsureInit()
    SkillScore_StopRuntime()
    $g_bSkillScoreResolved = False
    $g_iSkillScoreSkillId = Int($g_iSkillCastSkillId)
    $g_iSkillScoreTarget = Int($g_iSkillCastArg1)
    $g_bSkillScoreBack = True
    ; Fermeture du jeu : la cinematique est soldee d'un coup, rien a montrer. Le
    ; skill est applique par le CALL SkillScore_EnsureResolved qui suit.
    If TeacherCutscene_IsSkippingToEnd() Then Return
    If Not Scene_IsSchool() Then Return

    SkillScore_ResolveAffected($g_iSkillScoreSkillId, $g_iSkillScoreTarget)

    Local $sBuilder = SkillAnim_FindScoreBuilder($g_iSkillScoreSkillId)
    Local $aSteps = 0
    Local $iCallError = 0
    If $sBuilder <> "" Then
        $aSteps = Call($sBuilder, $g_iSkillScoreSkillId, $g_iSkillScoreTarget)
        $iCallError = @error
    EndIf
    ; Constructeur introuvable ou muet : le skill s'applique sans mise en scene
    ; plutot que d'etre avale.
    If $iCallError Or Not IsArray($aSteps) Then
        Local $aFallback[1][$SAT_COLS] = [[$SKS_RESOLVE, 0, 0, 0, 0, 0, 0]]
        $aSteps = $aFallback
    EndIf

    $g_aSkillScoreSteps = $aSteps
    SatTimeline_Start($g_aSkillScoreTimeline)
EndFunc

; Step WAIT_CALL : vrai quand la partition, ses eleves et ses retards sont finis.
; Les sauts et decalages d'eleves en cours, eux, sont attendus par
; SkillCast_ArePostAnimationsDone (hook d'occupation du registre).
Func SkillScore_IsDone()
    SkillScore_EnsureInit()
    If SatTimeline_IsActive($g_aSkillScoreTimeline) Then Return False
    If $g_bSkillScoreEachActive Then Return False
    Return (UBound($g_aSkillScoreLater) = 0)
EndFunc

; Le skill est applique une fois et une seule, par la partition ou ici.
Func SkillScore_EnsureResolved($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_bSkillScoreResolved Then Return
    $g_bSkillScoreResolved = True
    SkillCast_ApplyPending()
EndFunc

; Fin commune : t.setAnim() -- James reprend sa pose de repos.
Func SkillScore_OnEndPose($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_SetPose($SKS_POSE_STAND)
EndFunc

; Fin commune : t.pull(0, 0, 300) -- il se redresse pendant qu'il repart.
Func SkillScore_OnEndPull($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_StartTeacherPull(0, 0, $SKS_END_PULL_MS)
EndFunc

;--- Cycle de vie -----------------------------------------------------------

Func SkillScore_EnsureInit()
    If $g_bSkillScoreInit Then Return
    $g_bSkillScoreInit = True
    SatTimeline_Init($g_aSkillScoreTimeline)
EndFunc

; Hook d'occupation du registre : vrai tant que quelque chose bouge encore.
Func SkillScore_IsActive()
    If Not SkillScore_IsDone() Then Return True
    Return (UBound($g_aSkillScoreMotions) > 0)
EndFunc

; Hook de reset du registre, appele en fin de cast ET sur un abandon. Une
; partition encore en cours est un abandon : ses sons differes sont annules
; (issue #1132). En fin normale elle est finie depuis longtemps, et les sons
; qu'elle a programmes juste avant partent comme dans l'original.
Func SkillScore_Reset()
    SkillScore_EnsureInit()
    If Not SkillScore_IsDone() Then Sound_CancelPendingSfx($SOUND_OWNER_SKILL)
    SkillScore_StopRuntime()
    $g_iSkillScoreSkillId = -1
    $g_iSkillScoreTarget = -1
    ReDim $g_aSkillScoreAffected[0]
EndFunc

; Hook « teacher » du registre : James est repose a sa place.
Func SkillScore_ResetTeacher()
    $g_fSkillScorePullFromX = 0
    $g_fSkillScorePullFromY = 0
    $g_fSkillScorePullToX = 0
    $g_fSkillScorePullToY = 0
    $g_fSkillScorePullMs = 0
    $g_iSkillScorePullDurMs = 0
EndFunc

Func SkillScore_ResetForNewCourse()
    SkillScore_Reset()
EndFunc

; Arrete tout ce qui joue et rend les eleves a leur pose.
Func SkillScore_StopRuntime()
    SatTimeline_Stop($g_aSkillScoreTimeline)
    ReDim $g_aSkillScoreSteps[0][$SAT_COLS]
    ReDim $g_aSkillScoreSubSteps[0][$SAT_COLS]
    ReDim $g_aSkillScoreLater[0][$SKS_LATER_COLS]
    SeqQueue_Clear($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs)
    $g_bSkillScoreEachActive = False
    $g_fSkillScoreClockMs = 0
    $g_iSkillScoreDeferredIndex = -1
    $g_iSkillScoreStepWaitMs = 0
    ReDim $g_aSkillScoreMotions[0][$SKS_MOT_COLS]

    For $i = 0 To UBound($g_aSkillScoreTouched) - 1
        Local $iStudent = Int($g_aSkillScoreTouched[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then Student_ClearExpression($iStudent)
    Next
    ReDim $g_aSkillScoreTouched[0]
EndFunc

; Hook de mise a jour du registre (bloc « ecole » de Game_Update).
Func SkillScore_Update()
    SkillScore_EnsureInit()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]

    ; Le decalage de James court aussi apres la partition : la fin commune le
    ; resorbe pendant le retour au tableau.
    If $g_fSkillScorePullMs < $g_iSkillScorePullDurMs Then $g_fSkillScorePullMs += $fDeltaMs

    SkillScore_UpdateMotions($fDeltaMs)

    Local $bRunning = SatTimeline_IsActive($g_aSkillScoreTimeline) Or $g_bSkillScoreEachActive _
            Or UBound($g_aSkillScoreLater) > 0
    If Not $bRunning Then Return

    $g_fSkillScoreClockMs += $fDeltaMs
    SkillScore_UpdateLater()
    If $g_bSkillScoreEachActive Then
        SeqQueue_Update($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs, $fDeltaMs, "SkillScore_ResolveEachEntry")
    EndIf
    SatTimeline_Update($g_aSkillScoreTimeline, $g_aSkillScoreSteps, $fDeltaMs, _
            "SkillScore_EnterStep", "SkillScore_TickStep")
EndFunc

;--- Deroulement ------------------------------------------------------------

Func SkillScore_EnterStep($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillScoreSteps) Then Return
    ; Pas deja confie a la file des retards par le $SKS_AFTER qui le precede.
    If $iIndex = $g_iSkillScoreDeferredIndex Then
        $g_iSkillScoreDeferredIndex = -1
        Return
    EndIf

    Local $iKind = Int($g_aSkillScoreSteps[$iIndex][$SAT_KIND])
    Switch $iKind
        Case $SKS_END
            SatTimeline_Stop($g_aSkillScoreTimeline)

        Case $SKS_AFTER
            If $iIndex + 1 < UBound($g_aSkillScoreSteps) Then
                SkillScore_AddLater($g_fSkillScoreClockMs + Number($g_aSkillScoreSteps[$iIndex][$SAT_A1]), 0, $iIndex + 1, -1)
                $g_iSkillScoreDeferredIndex = $iIndex + 1
            EndIf

        Case $SKS_EACH
            SkillScore_BeginEach(String($g_aSkillScoreSteps[$iIndex][$SAT_A1]), Int($g_aSkillScoreSteps[$iIndex][$SAT_A2]))

        Case Else
            $g_iSkillScoreStepWaitMs = SkillScore_Exec($g_aSkillScoreSteps, $iIndex, -1)
    EndSwitch
EndFunc

Func SkillScore_TickStep($iIndex, $fStepMs)
    If $iIndex < 0 Or $iIndex >= UBound($g_aSkillScoreSteps) Then Return True
    Local $iKind = Int($g_aSkillScoreSteps[$iIndex][$SAT_KIND])
    If $iKind = $SKS_WAIT Then Return ($fStepMs >= Number($g_aSkillScoreSteps[$iIndex][$SAT_A1]))
    If Int($g_aSkillScoreSteps[$iIndex][$SAT_SYNC]) = 0 Then Return True
    If $iKind = $SKS_EACH Then Return Not $g_bSkillScoreEachActive
    Return ($fStepMs >= $g_iSkillScoreStepWaitMs)
EndFunc

; Joue un pas instantanement et rend la duree qu'un pas synchrone doit attendre
; (0 = aucune). $iEachStudent est l'eleve du tour dans une sous-partition, -1
; dans la partition principale. Les verbes de structure (AFTER, EACH, END,
; WAIT) sont traites par leurs appelants.
Func SkillScore_Exec(ByRef $aSteps, $iIndex, $iEachStudent)
    Local $iKind = Int($aSteps[$iIndex][$SAT_KIND])
    Local $v1 = $aSteps[$iIndex][$SAT_A1]
    Local $v2 = $aSteps[$iIndex][$SAT_A2]
    Local $v3 = $aSteps[$iIndex][$SAT_A3]
    Local $v4 = $aSteps[$iIndex][$SAT_A4]
    Local $v5 = $aSteps[$iIndex][$SAT_A5]

    Switch $iKind
        Case $SKS_RESOLVE
            SkillScore_EnsureResolved()

        Case $SKS_FX
            SkillScore_PlayFx(String($v1), Int($v2), Int($v3), Int($v4), (Int($v5) <> 0), $iEachStudent)

        Case $SKS_BEAM
            Return SkillScore_PlayBeam(String($v1), Int($v2), Int($v3), Int($v4), Int($v5), $iEachStudent)

        Case $SKS_FLASH
            Gfx_PlayScreen($TCS_GFX_FLASH_BANG, -1, Number($v1), Number($v2))

        Case $SKS_SHAKE
            If Not Anim_IsMuted() Then
                TeacherCutscene_StartScreenShake(0, SkillScoreUnits_ShakePx(Number($v1)), Int($v2), 0)
            EndIf
            Return Int($v2)

        Case $SKS_SYMBOLS
            Local $iHeadX = 0, $iHeadY = 0
            SkillScore_GetTeacherHead($iHeadX, $iHeadY)
            Gfx_PlaySymbolsAtWorld($iHeadX, $iHeadY, L10n_Get(String($v1)), Int($v2), (Int($v3) <> 0), Int($v4), Int($v5))

        Case $SKS_POSE
            SkillScore_SetPose(Int($v1))

        Case $SKS_FACE
            SkillScore_Face(Int($v1))

        Case $SKS_PULL
            SkillScore_StartTeacherPull(Number($v1), Number($v2), Int($v3))
            Return Int($v3)

        Case $SKS_SAY
            Return SkillScore_Say(String($v1), Int($v2), String($v3))

        Case $SKS_SFX
            Local $fVolume = Number($v2)
            If $fVolume <= 0 Then $fVolume = 1
            If Int($v4) > 0 Then
                Sound_PlaySfxAfter(String($v1), Int($v4), $fVolume, Number($v3), $SOUND_OWNER_SKILL)
            Else
                Sound_PlaySfxEx(String($v1), $fVolume, Number($v3))
            EndIf

        Case $SKS_SFX_STOP
            Sound_StopSfx(String($v1))

        Case $SKS_SFX_FADE
            Sound_FadeSfx(String($v1), Number($v2), Int($v3))

        Case $SKS_JUMP
            Local $iJumper = SkillScore_ResolveWho(Int($v1), $iEachStudent)
            SkillScore_StartJump($iJumper, Number($v2))
            Return SkillScoreUnits_JumpMs(Number($v2))

        Case $SKS_EXPR
            Local $iFace = SkillScore_ResolveWho(Int($v1), $iEachStudent)
            If SkillScore_IsStudent($iFace) Then
                Student_SetExpression($iFace, Int($v2), Int($v3), Int($v4))
                SkillScore_Touch($iFace)
            EndIf

        Case $SKS_EXPR_CLEAR
            Local $iCleared = SkillScore_ResolveWho(Int($v1), $iEachStudent)
            If SkillScore_IsStudent($iCleared) Then Student_ClearExpression($iCleared)

        Case $SKS_LOOK
            Local $iLooker = SkillScore_ResolveWho(Int($v1), $iEachStudent)
            If SkillScore_IsStudent($iLooker) Then Student_TurnHeadFor($iLooker, Int($v2))
            Return Int($v2)

        Case $SKS_OFFSET
            SkillScore_StartStudentPull(SkillScore_ResolveWho(Int($v1), $iEachStudent), Number($v2), Number($v3), Int($v4))
            Return Int($v4)
    EndSwitch
    Return 0
EndFunc

;--- Eleves touches ($SKS_EACH) ---------------------------------------------

; Les eleves touches, dans l'ordre ou le pipeline de degats les servira : la
; portee vient du target_type du skill (Skills_ResolveSelectedTargets), l'ordre
; de Skills_OrderSequencedTargets (la cible d'abord).
Func SkillScore_ResolveAffected($iSkillId, $iTarget)
    ReDim $g_aSkillScoreAffected[0]
    Local $aStudents[0]
    If Not Skills_ResolveSelectedTargets($iSkillId, $iTarget, $aStudents) Then Return
    If UBound($aStudents) = 0 Then Return
    Skills_OrderSequencedTargets($iSkillId, $iTarget, $aStudents)
    $g_aSkillScoreAffected = $aStudents
EndFunc

; Arme la file des eleves : le premier tout de suite, les suivants $iGapMs apres
; le precedent, puis une derniere entree $iGapMs apres le dernier eleve -- la
; boucle de l'original attend aussi apres son dernier tour.
Func SkillScore_BeginEach($sBuilder, $iGapMs)
    SeqQueue_Clear($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs)
    $g_bSkillScoreEachActive = False

    Local $aSub = Call($sBuilder, $g_iSkillScoreSkillId, $g_iSkillScoreTarget)
    If @error Or Not IsArray($aSub) Then Return
    $g_aSkillScoreSubSteps = $aSub

    Local $iCount = 0
    For $i = 0 To UBound($g_aSkillScoreAffected) - 1
        Local $iStudent = Int($g_aSkillScoreAffected[$i])
        If Not SkillScore_IsStudent($iStudent) Then ContinueLoop
        SeqQueue_Enqueue($g_aSkillScoreEachQueue, $SKS_EACH_KIND_STUDENT, $iStudent, ($iCount = 0 ? 0 : $iGapMs), 0)
        $iCount += 1
    Next
    If $iCount = 0 Then Return

    SeqQueue_Enqueue($g_aSkillScoreEachQueue, $SKS_EACH_KIND_DONE, -1, $iGapMs, 0)
    $g_bSkillScoreEachActive = True
    ; Le premier eleve part dans la frame du pas, comme dans l'original.
    SeqQueue_Update($g_aSkillScoreEachQueue, $g_fSkillScoreEachClockMs, 0, "SkillScore_ResolveEachEntry")
EndFunc

; Resolution d'une entree de la file (signature de SeqQueue_Update).
Func SkillScore_ResolveEachEntry($iKind, $vPayload, $iStudent, $iTwinoid = 0, $iDuration = -2, _
        $iSourceEtat = -1, $sStat = "", $sOperator = "")
    If $iKind = $SKS_EACH_KIND_DONE Then
        $g_bSkillScoreEachActive = False
        Return
    EndIf
    SkillScore_RunSubScore($iStudent)
EndFunc

; Joue la sous-partition pour un eleve : pas instantanes, et $SKS_AFTER qui
; confie le pas suivant a la file des retards.
Func SkillScore_RunSubScore($iStudent)
    Local $i = 0
    While $i < UBound($g_aSkillScoreSubSteps)
        Local $iKind = Int($g_aSkillScoreSubSteps[$i][$SAT_KIND])
        If $iKind = $SKS_END Then ExitLoop
        If $iKind = $SKS_AFTER Then
            If $i + 1 < UBound($g_aSkillScoreSubSteps) Then
                SkillScore_AddLater($g_fSkillScoreClockMs + Number($g_aSkillScoreSubSteps[$i][$SAT_A1]), 1, $i + 1, $iStudent)
            EndIf
            $i += 2
            ContinueLoop
        EndIf
        SkillScore_Exec($g_aSkillScoreSubSteps, $i, $iStudent)
        $i += 1
    WEnd
EndFunc

;--- Retards ($SKS_AFTER) ---------------------------------------------------

Func SkillScore_AddLater($fDueMs, $iSub, $iIndex, $iStudent)
    Local $iRow = UBound($g_aSkillScoreLater)
    ReDim $g_aSkillScoreLater[$iRow + 1][$SKS_LATER_COLS]
    $g_aSkillScoreLater[$iRow][$SKS_LATER_DUE] = $fDueMs
    $g_aSkillScoreLater[$iRow][$SKS_LATER_SUB] = $iSub
    $g_aSkillScoreLater[$iRow][$SKS_LATER_INDEX] = $iIndex
    $g_aSkillScoreLater[$iRow][$SKS_LATER_STUDENT] = $iStudent
EndFunc

; Joue les retards echus. Chaque entree est retiree AVANT d'etre jouee.
Func SkillScore_UpdateLater()
    Local $i = 0
    While $i < UBound($g_aSkillScoreLater)
        If $g_fSkillScoreClockMs < $g_aSkillScoreLater[$i][$SKS_LATER_DUE] Then
            $i += 1
            ContinueLoop
        EndIf

        Local $iSub = Int($g_aSkillScoreLater[$i][$SKS_LATER_SUB])
        Local $iIndex = Int($g_aSkillScoreLater[$i][$SKS_LATER_INDEX])
        Local $iStudent = Int($g_aSkillScoreLater[$i][$SKS_LATER_STUDENT])
        SkillScore_RemoveLater($i)

        If $iSub = 1 Then
            If $iIndex < UBound($g_aSkillScoreSubSteps) Then SkillScore_Exec($g_aSkillScoreSubSteps, $iIndex, $iStudent)
        Else
            If $iIndex < UBound($g_aSkillScoreSteps) Then SkillScore_Exec($g_aSkillScoreSteps, $iIndex, -1)
        EndIf
    WEnd
EndFunc

Func SkillScore_RemoveLater($iRow)
    Local $iCount = UBound($g_aSkillScoreLater)
    For $r = $iRow + 1 To $iCount - 1
        For $c = 0 To $SKS_LATER_COLS - 1
            $g_aSkillScoreLater[$r - 1][$c] = $g_aSkillScoreLater[$r][$c]
        Next
    Next
    ReDim $g_aSkillScoreLater[$iCount - 1][$SKS_LATER_COLS]
EndFunc

;--- James ------------------------------------------------------------------

; Pose de James, jouee avec les durees de l'original (#1141). Le clip repart du
; debut meme s'il etait deja pose : c'est un setAnim de l'original.
Func SkillScore_SetPose($iClip)
    If $iClip = $SKS_POSE_STAND Then
        $iClip = $g_bSkillScoreBack ? $JAMES_ANIM_BACK_STAND : $JAMES_ANIM_FRONT_STAND
    EndIf
    If Not JamesClip_IsValid($iClip) Then Return

    $g_bTeacherCutsceneAnimFrozen = False
    $g_iTeacherCutsceneAnimFrameMs = 0
    Teacher_SetAnimation($iClip)
    $g_tScene[$SCENE_PROF_FRAME] = 0
    $g_tScene[$SCENE_PROF_ANIM_TIMER] = TimerInit()
EndFunc

; t.setDir(d) : vue et miroir. La pose de repos suit la vue ; les autres poses
; sont nommees par leur vue dans la partition.
Func SkillScore_Face($iDir)
    Local $bFlip = False
    If $iDir = $SKS_DIR_TARGET Then
        $g_bSkillScoreBack = True
        $bFlip = (SkillCast_ShouldFlipTowardStudent($g_iSkillScoreTarget) <> 0)
    Else
        $g_bSkillScoreBack = SkillScoreUnits_DirIsBack($iDir)
        $bFlip = SkillScoreUnits_DirIsFlipped($iDir)
    EndIf
    $g_tScene[$SCENE_PROF_FLIP_X] = $bFlip

    Local $iAnim = Int($g_tScene[$SCENE_PROF_ANIM])
    If $iAnim = $JAMES_ANIM_BACK_STAND Or $iAnim = $JAMES_ANIM_FRONT_STAND Then SkillScore_SetPose($SKS_POSE_STAND)
EndFunc

; Direction de l'original que montre James (airWave(t, t.getDir())).
Func SkillScore_GetCurrentDir()
    Return SkillScoreUnits_DirFromView($g_bSkillScoreBack, ($g_tScene[$SCENE_PROF_FLIP_X] ? True : False))
EndFunc

; t.pull(dx, dy, ms) : interpolation du decalage affiche vers sa cible.
Func SkillScore_StartTeacherPull($fDxCase, $fDyCase, $iMs)
    Local $fCurX = 0, $fCurY = 0
    SkillScore_GetTeacherPullWorld($fCurX, $fCurY)
    $g_fSkillScorePullFromX = $fCurX
    $g_fSkillScorePullFromY = $fCurY
    $g_fSkillScorePullToX = SkillScoreUnits_CaseToWorldX($fDxCase, $fDyCase)
    $g_fSkillScorePullToY = SkillScoreUnits_CaseToWorldY($fDxCase, $fDyCase)
    $g_fSkillScorePullMs = 0
    $g_iSkillScorePullDurMs = ($iMs > 0) ? $iMs : 0
EndFunc

; Decalage courant de James, en unites MONDE (flottants).
Func SkillScore_GetTeacherPullWorld(ByRef $fX, ByRef $fY)
    Local $fP = 1
    If $g_iSkillScorePullDurMs > 0 Then $fP = SkillScoreUnits_BurnIn($g_fSkillScorePullMs / $g_iSkillScorePullDurMs)
    $fX = $g_fSkillScorePullFromX + ($g_fSkillScorePullToX - $g_fSkillScorePullFromX) * $fP
    $fY = $g_fSkillScorePullFromY + ($g_fSkillScorePullToY - $g_fSkillScorePullFromY) * $fP
EndFunc

; Decalage de rendu de James, en pixels MONDE (l'appelant l'echelonne). Filet :
; il ne survit pas a la cinematique qui l'a arme.
Func SkillScore_GetTeacherRenderOffset(ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If Not TeacherCutscene_IsActive() Then Return False
    Local $fX = 0, $fY = 0
    SkillScore_GetTeacherPullWorld($fX, $fY)
    $iDx = SkillHop_RoundSigned($fX)
    $iDy = SkillHop_RoundSigned($fY)
    Return ($iDx <> 0 Or $iDy <> 0)
EndFunc

; Tete de James en coordonnees MONDE, decalage compris : getHead() de
; l'original lit la position affichee du sprite.
Func SkillScore_GetTeacherHead(ByRef $iX, ByRef $iY)
    Teacher_GetHeadAnchorWorldPoint($iX, $iY)
    Local $iDx = 0, $iDy = 0
    SkillScore_GetTeacherRenderOffset($iDx, $iDy)
    $iX += $iDx
    $iY += $iDy
EndFunc

Func SkillScore_Say($sKey, $iMs, $sPlaceholder)
    Local $sLine = ""
    If $sPlaceholder <> "" Then
        $sLine = L10n_Get($sKey, __L10n_P($sPlaceholder, SkillAnim_GetTargetName($g_iSkillScoreTarget)))
    Else
        $sLine = L10n_Get($sKey)
    EndIf
    If $sLine = "" Then Return 0
    If $iMs <= 0 Then $iMs = TeacherCutscene_SayDurationMs($sLine)
    If Not Anim_IsMuted() Then TeacherCutscene_ShowSayBubble($sLine, $iMs)
    Return $iMs
EndFunc

;--- Effets -----------------------------------------------------------------

; Point MONDE d'une ancre. False quand elle ne designe rien (pas de cible).
Func SkillScore_GetAnchorWorld($iAnchor, $iEachStudent, ByRef $iX, ByRef $iY)
    Switch $iAnchor
        Case $SKS_AT_TEACHER
            SkillScore_GetTeacherHead($iX, $iY)
            Return True
        Case $SKS_AT_TEACHER_FEET
            Local $iDx = 0, $iDy = 0
            SkillScore_GetTeacherRenderOffset($iDx, $iDy)
            $iX = Int($g_tScene[$SCENE_PROF_X]) + $iDx
            $iY = Int($g_tScene[$SCENE_PROF_Y]) + $iDy
            Return True
        Case $SKS_AT_TARGET
            Return Gfx_GetStudentAnchorWorldPoint($g_iSkillScoreTarget, $iX, $iY)
        Case $SKS_AT_EACH
            Return Gfx_GetStudentAnchorWorldPoint($iEachStudent, $iX, $iY)
    EndSwitch
    Return False
EndFunc

Func SkillScore_PlayFx($sName, $iAnchor, $iParam, $iColor, $bMuteOwnSound, $iEachStudent)
    If $sName = $TCS_GFX_AIRWAVE Then
        If $iParam = $SKS_DIR_CURRENT Then $iParam = SkillScore_GetCurrentDir()
        If Not $bMuteOwnSound Then Sound_PlaySfxEx($SKS_AIRWAVE_SFX, $SKS_AIRWAVE_SFX_VOLUME)
    EndIf

    Switch $iAnchor
        Case $SKS_AT_TARGET_SEAT, $SKS_AT_EACH_SEAT
            Local $iSeated = ($iAnchor = $SKS_AT_TARGET_SEAT) ? $g_iSkillScoreTarget : $iEachStudent
            If Not SkillScore_IsStudent($iSeated) Then Return
            Gfx_PlayAtSeat($sName, Int($g_aStudents[$iSeated][$STUDENT_ROW]), Int($g_aStudents[$iSeated][$STUDENT_COL]), $iParam, $iColor)
            Return
    EndSwitch

    Local $iX = 0, $iY = 0
    If Not SkillScore_GetAnchorWorld($iAnchor, $iEachStudent, $iX, $iY) Then Return
    ; Les emetteurs poses sur la main tendue decalent eux-memes la tete vers la
    ; droite. James retourne tend la main de l'autre cote : on recule l'ancre de
    ; deux fois ce decalage pour qu'il la ramene a gauche de sa tete.
    If $iAnchor = $SKS_AT_TEACHER And $g_tScene[$SCENE_PROF_FLIP_X] Then
        If $sName = $TCS_GFX_PALM_LIGHT Then $iX -= 2 * $CFG_PALMLIGHT_OFFSET_X
        If $sName = $TCS_GFX_PSY_TEACHER Then $iX -= 2 * $CFG_PSYTEACH_OFFSET_X
    EndIf
    Gfx_PlayAtWorld($sName, $iX, $iY, $iParam, $iColor)
EndFunc

; Effet a deux points. Rend la duree du vol a attendre (0 si inconnue).
Func SkillScore_PlayBeam($sName, $iFrom, $iTo, $iColor, $iParam, $iEachStudent)
    Local $iFx = 0, $iFy = 0, $iTx = 0, $iTy = 0
    If Not SkillScore_GetAnchorWorld($iFrom, $iEachStudent, $iFx, $iFy) Then Return 0
    If Not SkillScore_GetAnchorWorld($iTo, $iEachStudent, $iTx, $iTy) Then Return 0
    $iFx = Gfx_WorldToLayerX($iFx)
    $iFy = Gfx_WorldToLayerY($iFy)
    $iTx = Gfx_WorldToLayerX($iTx)
    $iTy = Gfx_WorldToLayerY($iTy)
    Gfx_PlayFromTo($sName, $iFx, $iFy, $iTx, $iTy, $iColor, -1, -1, -1, -1, $iParam)
    If $sName = $TCS_GFX_PROJ_DOTS Then
        Return StudentAttackAnim_EstimateDotsFlightMs($iFx, $iFy, $iTx, $iTy, ($iParam > 0 ? $iParam : $CFG_PROJDOTS_COUNT))
    EndIf
    Return 0
EndFunc

;--- Eleves -----------------------------------------------------------------

Func SkillScore_IsStudent($iStudent)
    Return ($iStudent >= 0 And $iStudent < UBound($g_aStudents))
EndFunc

Func SkillScore_ResolveWho($iWho, $iEachStudent)
    If $iWho = $SKS_WHO_TARGET Then Return $g_iSkillScoreTarget
    If $iWho = $SKS_WHO_EACH Then Return $iEachStudent
    Return $iWho
EndFunc

; Retient un eleve dont l'expression a ete changee, pour la lui rendre a la fin.
Func SkillScore_Touch($iStudent)
    For $i = 0 To UBound($g_aSkillScoreTouched) - 1
        If Int($g_aSkillScoreTouched[$i]) = $iStudent Then Return
    Next
    Local $iRow = UBound($g_aSkillScoreTouched)
    ReDim $g_aSkillScoreTouched[$iRow + 1]
    $g_aSkillScoreTouched[$iRow] = $iStudent
EndFunc

; Ligne de mouvement d'un eleve, creee au besoin.
Func SkillScore_GetMotionRow($iStudent)
    For $i = 0 To UBound($g_aSkillScoreMotions) - 1
        If Int($g_aSkillScoreMotions[$i][$SKS_MOT_STUDENT]) = $iStudent Then Return $i
    Next
    Local $iRow = UBound($g_aSkillScoreMotions)
    ReDim $g_aSkillScoreMotions[$iRow + 1][$SKS_MOT_COLS]
    For $c = 0 To $SKS_MOT_COLS - 1
        $g_aSkillScoreMotions[$iRow][$c] = 0
    Next
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_STUDENT] = $iStudent
    Return $iRow
EndFunc

; s.jump(n). Comme dans l'original, un eleve deja en l'air ne repart pas.
Func SkillScore_StartJump($iStudent, $fPower)
    If Not SkillScore_IsStudent($iStudent) Then Return
    Local $iRow = SkillScore_GetMotionRow($iStudent)
    If $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_MS] < $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_DUR] Then Return
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_MS] = 0
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_DUR] = SkillScoreUnits_JumpMs($fPower)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_HOP_PEAK] = SkillScoreUnits_JumpPeak($fPower)
EndFunc

; s.pull(dx, dy, ms), en cases.
Func SkillScore_StartStudentPull($iStudent, $fDxCase, $fDyCase, $iMs)
    If Not SkillScore_IsStudent($iStudent) Then Return
    Local $iRow = SkillScore_GetMotionRow($iStudent)
    Local $fCurX = 0, $fCurY = 0
    SkillScore_GetMotionPull($iRow, $fCurX, $fCurY)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_X] = $fCurX
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_Y] = $fCurY
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_X] = SkillScoreUnits_CaseToWorldX($fDxCase, $fDyCase)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_Y] = SkillScoreUnits_CaseToWorldY($fDxCase, $fDyCase)
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_MS] = 0
    $g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_DUR] = ($iMs > 0) ? $iMs : 0
EndFunc

Func SkillScore_GetMotionPull($iRow, ByRef $fX, ByRef $fY)
    Local $fP = 1
    Local $iDur = $g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_DUR]
    If $iDur > 0 Then $fP = SkillScoreUnits_BurnIn($g_aSkillScoreMotions[$iRow][$SKS_MOT_PULL_MS] / $iDur)
    $fX = $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_X] + ($g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_X] - $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_X]) * $fP
    $fY = $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_Y] + ($g_aSkillScoreMotions[$iRow][$SKS_MOT_TO_Y] - $g_aSkillScoreMotions[$iRow][$SKS_MOT_FROM_Y]) * $fP
EndFunc

; Fait avancer sauts et decalages ; une ligne retombee, revenue a zero et sans
; interpolation en cours est retiree (sa table repasse par le cache de composite).
Func SkillScore_UpdateMotions($fDeltaMs)
    Local $i = 0
    While $i < UBound($g_aSkillScoreMotions)
        If $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR] Then
            $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] += $fDeltaMs
        EndIf
        If $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_DUR] Then
            $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_MS] += $fDeltaMs
        EndIf

        Local $bHopping = ($g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR])
        Local $bPulling = ($g_aSkillScoreMotions[$i][$SKS_MOT_PULL_MS] < $g_aSkillScoreMotions[$i][$SKS_MOT_PULL_DUR])
        Local $bOffset = ($g_aSkillScoreMotions[$i][$SKS_MOT_TO_X] <> 0 Or $g_aSkillScoreMotions[$i][$SKS_MOT_TO_Y] <> 0)
        If $bHopping Or $bPulling Or $bOffset Then
            $i += 1
            ContinueLoop
        EndIf

        Local $iCount = UBound($g_aSkillScoreMotions)
        For $r = $i + 1 To $iCount - 1
            For $c = 0 To $SKS_MOT_COLS - 1
                $g_aSkillScoreMotions[$r - 1][$c] = $g_aSkillScoreMotions[$r][$c]
            Next
        Next
        ReDim $g_aSkillScoreMotions[$iCount - 1][$SKS_MOT_COLS]
    WEnd
EndFunc

;--- Rendu des tables -------------------------------------------------------

; Prefiltre du dispatch de decalage de table (issue #1032).
Func SkillScore_IsTableMoveActive()
    Return (UBound($g_aSkillScoreMotions) > 0)
EndFunc

; Decalage, en pixels ECRAN, des couches de l'eleve de cette table. Vrai tant
; qu'un eleve de la table bouge, MEME a zero : la table ne repasse pas au cache
; en plein mouvement.
Func SkillScore_GetTableMoveOffset($iTableIndex)
    $g_iSkillAnimMoveDx = 0
    $g_iSkillAnimMoveDy = 0
    If $iTableIndex < 0 Then Return False

    For $i = 0 To UBound($g_aSkillScoreMotions) - 1
        Local $iStudent = Int($g_aSkillScoreMotions[$i][$SKS_MOT_STUDENT])
        If Not SkillScore_IsStudent($iStudent) Then ContinueLoop
        If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then ContinueLoop
        If Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), Int($g_aStudents[$iStudent][$STUDENT_COL])) <> $iTableIndex Then ContinueLoop

        Local $fX = 0, $fY = 0
        SkillScore_GetMotionPull($i, $fX, $fY)
        $g_iSkillAnimMoveDx = SkillHop_RoundSigned($fX * $WORLD_RENDER_SCALE)
        $g_iSkillAnimMoveDy = SkillHop_RoundSigned($fY * $WORLD_RENDER_SCALE)

        Local $iDur = $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_DUR]
        If $iDur > 0 And $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] < $iDur Then
            $g_iSkillAnimMoveDy += SkillHop_OffsetY($g_aSkillScoreMotions[$i][$SKS_MOT_HOP_MS] / $iDur, _
                    $g_aSkillScoreMotions[$i][$SKS_MOT_HOP_PEAK], $WORLD_RENDER_SCALE)
        EndIf
        Return True
    Next
    Return False
EndFunc
