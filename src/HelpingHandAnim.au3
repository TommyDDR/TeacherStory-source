#include-once

; Mise en scene de l'attaque « Coup de pouce » (ids $g_aHelpingHandSkillIds,
; US #840). Huitieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804)
; et « Punition generale » (#806), dont ce module reprend la structure : une
; cinematique branchee sur le pipeline SkillCast d'un cote, une machine a etats
; avancee par frame de l'autre.
;
; James encourage, puis pousse :
;
;   1. Il marche jusqu'au node ATTACK et pointe du doigt : les deux premieres
;      frames de $JAMES_ANIM_FINGER, figee sur la seconde, avec [T_ComeOn] (dont
;      le ::name:: est le PRENOM de l'eleve vise) lance en asynchrone.
;
;   2. $HELPING_HAND_FINGER_HOLD_MS plus tard il charge : $JAMES_ANIM_CHARGE en
;      entier (5 frames, figee sur la derniere), une Fx_ChargeBall au niveau de sa
;      main (la meme que « Rappel a l'ordre »), un son de charge, et un glow d'UN
;      anneau ($HELPING_HAND_GLOW_COLOR_RGB) qui clignote trois fois sur son corps
;      -- de plus en plus vite, et toujours plus longtemps allume qu'eteint.
;
;   3. $HELPING_HAND_CHARGE_HOLD_MS apres le debut de la charge il pousse :
;      $JAMES_ANIM_SHOOT en entier (2 frames, figee sur la derniere), deux sons
;      joues ensemble, un Fx_MultiHits sur l'eleve cible, son hop et sa tete
;      surprise (bouche $STUDENT_MOUTH_OOH, yeux $STUDENT_EYES_ETONNE).
;
; Comme toute attaque mise en scene, la perte de points ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; L'id unique du skill vise un eleve UNIQUE (target_type 'student') : la reaction
; n'en tient donc qu'un, celui que le joueur a clique.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps de la sequence (meme echappatoire que
; « Enseigner », cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas.
;
; Le glow, lui, passe par l'override de couleur du corps de James (US #745), le
; meme chemin que le halo de ramassage d'un objet de collection. Il est le premier
; a demander un nombre d'anneaux different du glow permanent : le noyau de James
; (Render_GetJamesGlowKernel) est donc memoise par couleur ET par nombre
; d'anneaux depuis cette US.

;--- Constantes -------------------------------------------------------------

; $g_aHelpingHandSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; HelpingHand_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $HELPING_HAND_FRAME_MS = 90

; Le doigt pointe : les deux premieres frames de $JAMES_ANIM_FINGER (3 au total),
; figee sur la seconde.
Global Const $HELPING_HAND_FINGER_FRAME_FIRST = 0
Global Const $HELPING_HAND_FINGER_FRAME_LAST = 1

; Replique lancee en asynchrone avec le doigt : elle reste affichee pendant la
; charge.
Global Const $HELPING_HAND_SAY_MS = 2000

; Temps tenu doigt pointe, compte depuis le DEBUT du geste : les frames
; d'animation sont deja consommees par le step $TCS_ANIM_RANGE, on n'attend
; ensuite que le reste (cf. HelpingHand_BuildCutscene).
Global Const $HELPING_HAND_FINGER_HOLD_MS = 1000

; La charge : $JAMES_ANIM_CHARGE en entier (5 frames), figee sur la derniere.
Global Const $HELPING_HAND_CHARGE_FRAME_FIRST = 0
Global Const $HELPING_HAND_CHARGE_FRAME_LAST = 4
; Temps total de la charge, compte depuis son DEBUT (meme calcul que ci-dessus).
Global Const $HELPING_HAND_CHARGE_HOLD_MS = 500
Global Const $HELPING_HAND_CHARGE_SFX = "assets/sounds/sfx/30__SFX_powerUp04.wav"

; La boule de charge, comptee depuis les pieds de James, au niveau de sa main :
; memes offsets que celle de « Rappel a l'ordre », c'est le meme geste.
Global Const $HELPING_HAND_BALL_OFFSET_X = 7
Global Const $HELPING_HAND_BALL_OFFSET_Y = -8
; chargeBall est une charge qu'on TIENT : sa duree vient de l'appelant, en frames
; de simulation ($CFG_SIM_FPS). Elle couvre la charge entiere.
Global Const $HELPING_HAND_BALL_FRAMES = _
        Int($HELPING_HAND_CHARGE_HOLD_MS * $CFG_SIM_FPS / 1000)

; Glow du corps de James pendant la charge : UN anneau, la ou le glow permanent
; en a deux ($JAMES_GLOW_RING_COUNT).
Global Const $HELPING_HAND_GLOW_COLOR_RGB = 0x406090
Global Const $HELPING_HAND_GLOW_RING_COUNT = 1

; La pousse : $JAMES_ANIM_SHOOT en entier (2 frames), figee sur la derniere. Les
; deux sons partent ensemble -- ce sont deux fichiers differents, donc deux alias
; MCI distincts, ils ne se coupent pas l'un l'autre.
Global Const $HELPING_HAND_SHOOT_FRAME_FIRST = 0
Global Const $HELPING_HAND_SHOOT_FRAME_LAST = 1
Global Const $HELPING_HAND_SHOOT_SFX_1 = "assets/sounds/sfx/24__SFX_explosion01.wav"
Global Const $HELPING_HAND_SHOOT_SFX_2 = "assets/sounds/sfx/26__SFX_teacherAttack01.wav"
; Temps tenu en pose de tir, compte depuis le DEBUT de la pose : il couvre toute
; la reaction de l'eleve ($HELPING_HAND_REACTION_MS).
Global Const $HELPING_HAND_SHOOT_HOLD_MS = 1000

; Hop de l'eleve pousse : hauteur en px monde et duree d'un aller-retour complet
; (courbe sinus, pic a mi-parcours). Pas de composante horizontale, il est
; souleve sur place.
Global Const $HELPING_HAND_HOP_PX = 3
Global Const $HELPING_HAND_HOP_MS = 220
; Duree totale de la reaction : le hop, puis la tete surprise tenue jusqu'au bout
; de la pose de tir de James.
Global Const $HELPING_HAND_REACTION_MS = $HELPING_HAND_SHOOT_HOLD_MS

Global Const $HELPING_HAND_PI = 3.14159265358979

Global Enum _
        $HELPING_HAND_PHASE_IDLE = 0, _
        $HELPING_HAND_PHASE_HOP, _
        $HELPING_HAND_PHASE_HOLD

;--- Etat -------------------------------------------------------------------

; L'eleve pousse, la phase de sa reaction et son horloge.
Global $g_iHelpingHandPhase = $HELPING_HAND_PHASE_IDLE
Global $g_fHelpingHandPhaseMs = 0
Global $g_iHelpingHandStudent = -1

; Clignotement du glow : durees successives en ms, allume aux index PAIRS et
; eteint aux impairs. Trois battements de plus en plus rapproches, chacun tenu
; plus longtemps qu'il n'est eteint -- l'oeil lit une montee en tension, pas un
; stroboscope. La somme (445 ms) tient dans la charge ($HELPING_HAND_CHARGE_HOLD_MS).
Global $g_aHelpingHandGlowSteps[6] = [140, 60, 100, 45, 70, 30]
; Timer de la sequence de clignotement (0 = glow eteint, hors mise en scene).
Global $g_hHelpingHandGlowTimer = 0

;--- Cinematique de James ---------------------------------------------------

Func HelpingHand_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aHelpingHandSkillIds) - 1
        If Int($g_aHelpingHandSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func HelpingHand_BuildCutscene($bFlipX)
    ; Les steps d'animation tiennent deja les frames de leur plage : on ne fait
    ; patienter James que du reste, pour que chaque temps soit bien compte depuis
    ; le DEBUT du geste qui le precede.
    Local $iFingerWaitMs = $HELPING_HAND_FINGER_HOLD_MS _
            - (($HELPING_HAND_FINGER_FRAME_LAST - $HELPING_HAND_FINGER_FRAME_FIRST) * $HELPING_HAND_FRAME_MS)
    If $iFingerWaitMs < 0 Then $iFingerWaitMs = 0

    Local $iChargeWaitMs = $HELPING_HAND_CHARGE_HOLD_MS _
            - (($HELPING_HAND_CHARGE_FRAME_LAST - $HELPING_HAND_CHARGE_FRAME_FIRST) * $HELPING_HAND_FRAME_MS)
    If $iChargeWaitMs < 0 Then $iChargeWaitMs = 0

    Local $iShootWaitMs = $HELPING_HAND_SHOOT_HOLD_MS _
            - (($HELPING_HAND_SHOOT_FRAME_LAST - $HELPING_HAND_SHOOT_FRAME_FIRST) * $HELPING_HAND_FRAME_MS)
    If $iShootWaitMs < 0 Then $iShootWaitMs = 0

    ; [T_ComeOn] porte le PRENOM de l'eleve vise. Sans cible resolvable (ce que
    ; SkillCast n'interdit pas), la replique tombe sur un nom vide plutot que de
    ; faire echouer la mise en scene.
    Local $sSayLine = L10n_Get("T_ComeOn", __L10n_P("name", HelpingHand_GetTargetName($g_iSkillCastArg1)))

    Local $aSteps[17][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_SAY, $sSayLine, $HELPING_HAND_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FINGER, $HELPING_HAND_FINGER_FRAME_FIRST, $HELPING_HAND_FINGER_FRAME_LAST, _
                    $HELPING_HAND_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iFingerWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "HelpingHand_OnCharge", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE, $HELPING_HAND_CHARGE_FRAME_FIRST, $HELPING_HAND_CHARGE_FRAME_LAST, _
                    $HELPING_HAND_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "HelpingHand_OnShoot", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_SHOOT, $HELPING_HAND_SHOOT_FRAME_FIRST, $HELPING_HAND_SHOOT_FRAME_LAST, _
                    $HELPING_HAND_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iShootWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "HelpingHand_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Prenom de l'eleve vise, tel que l'attend le ::name:: de [T_ComeOn].
Func HelpingHand_GetTargetName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return ""
    Return Render_GetStudentFirstName($iStudent)
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; Debut de la charge : la boule, le son et le clignotement du glow partent
; ensemble.
Func HelpingHand_OnCharge($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($HELPING_HAND_CHARGE_SFX)
    HelpingHand_PlayChargeBall()
    HelpingHand_StartGlow()
EndFunc

; La pousse : les deux sons, les impacts sur l'eleve et sa reaction. Le glow est
; coupe net (sa sequence se termine d'elle-meme un peu avant, ceci n'est qu'un
; filet).
Func HelpingHand_OnShoot($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    HelpingHand_StopGlow()
    Sound_PlaySfx($HELPING_HAND_SHOOT_SFX_1)
    Sound_PlaySfx($HELPING_HAND_SHOOT_SFX_2)
    HelpingHand_StartReaction($g_iSkillCastArg1)
EndFunc

; La boule de charge est posee sur la main de James, comptee depuis ses PIEDS (sa
; position MONDE). Son offset X est compte dans le sens ou il regarde. Couleur
; laissee a la SOURCE de l'effet, comme partout ailleurs.
Func HelpingHand_PlayChargeBall()
    Local $iBallX = $HELPING_HAND_BALL_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iBallX = -$iBallX

    Gfx_PlayAtWorld($TCS_GFX_CHARGE_BALL, Int($g_tScene[$SCENE_PROF_X]) + $iBallX, _
            Int($g_tScene[$SCENE_PROF_Y]) + $HELPING_HAND_BALL_OFFSET_Y, $HELPING_HAND_BALL_FRAMES)
EndFunc

;--- Glow clignotant de James -----------------------------------------------

Func HelpingHand_StartGlow()
    $g_hHelpingHandGlowTimer = TimerInit()
    Teacher_SetGlowOverrideColor($HELPING_HAND_GLOW_COLOR_RGB, $HELPING_HAND_GLOW_RING_COUNT)
EndFunc

Func HelpingHand_StopGlow()
    If $g_hHelpingHandGlowTimer = 0 Then Return
    $g_hHelpingHandGlowTimer = 0
    Teacher_SetGlowOverrideColor(0)
EndFunc

; Avance le clignotement. L'override de couleur n'est repose que sur CHANGEMENT
; d'etat : les bitmaps de glow sont caches par couleur, mais autant ne pas
; retraverser le chemin d'override a chaque frame pour rien.
Func HelpingHand_UpdateGlow()
    If $g_hHelpingHandGlowTimer = 0 Then Return
    ; Filet : une cinematique peut etre coupee net sans passer par son callback de
    ; fin (RaiseHand, editeur de cinematiques...). Le glow ne survit alors pas a la
    ; mise en scene qui l'a arme.
    If Not TeacherCutscene_IsActive() Then
        HelpingHand_StopGlow()
        Return
    EndIf

    Local $fElapsed = TimerDiff($g_hHelpingHandGlowTimer)
    Local $bOn = False
    Local $bDone = True
    For $i = 0 To UBound($g_aHelpingHandGlowSteps) - 1
        Local $iStepMs = Int($g_aHelpingHandGlowSteps[$i])
        If $fElapsed < $iStepMs Then
            $bOn = (Mod($i, 2) = 0)
            $bDone = False
            ExitLoop
        EndIf
        $fElapsed -= $iStepMs
    Next

    ; Sequence finie : les trois battements sont joues, le glow s'eteint sans
    ; attendre la pousse.
    If $bDone Then
        HelpingHand_StopGlow()
        Return
    EndIf

    Local $iColor = ($bOn ? $HELPING_HAND_GLOW_COLOR_RGB : 0)
    If Teacher_GetGlowOverrideColor() <> $iColor Then
        Teacher_SetGlowOverrideColor($iColor, $HELPING_HAND_GLOW_RING_COUNT)
    EndIf
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

Func HelpingHand_IsActive()
    Return ($g_iHelpingHandPhase <> $HELPING_HAND_PHASE_IDLE)
EndFunc

; Step WAIT_CALL : vrai quand l'eleve est retombe et a rendu sa tete surprise.
; C'est ce qui separe les deux moities de la sequence -- les Fx d'abord, puis
; $ATTACK_FX_TO_LOSS_MS plus tard le flux de perte habituel.
Func HelpingHand_AreFxDone()
    Return Not HelpingHand_IsActive()
EndFunc

; Arme la reaction. Cible unique : « Coup de pouce » est un target_type
; 'student'. Sans cible valide rien n'est joue -- les degats, eux, restent
; appliques.
Func HelpingHand_StartReaction($iStudent)
    HelpingHand_Reset()
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iHelpingHandStudent = Int($iStudent)
    ; multiHits disperse deja ses impacts autour du point vise
    ; ($CFG_MULTIHITS_SPREAD_X/_Y) et les etale dans le temps : rien a regler ici.
    ; Aucun offset non plus, l'ancre d'un eleve est deja sa tete. Couleur laissee a
    ; la SOURCE de l'effet.
    Gfx_PlayAtStudent($TCS_GFX_MULTI_HITS, $g_iHelpingHandStudent)
    HelpingHand_ApplyStudentFace()

    $g_iHelpingHandPhase = $HELPING_HAND_PHASE_HOP
    $g_fHelpingHandPhaseMs = 0
EndFunc

Func HelpingHand_Update()
    ; Le clignotement demarre a la charge, bien avant la reaction de l'eleve : il
    ; est avance hors de la machine a etats.
    HelpingHand_UpdateGlow()

    If $g_iHelpingHandPhase = $HELPING_HAND_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        HelpingHand_Reset()
        Return
    EndIf

    $g_fHelpingHandPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iHelpingHandPhase
        Case $HELPING_HAND_PHASE_HOP
            If $g_fHelpingHandPhaseMs < $HELPING_HAND_HOP_MS Then Return
            ; Retombe sur sa chaise : il garde sa tete surprise le temps que James
            ; tienne sa pose.
            $g_iHelpingHandPhase = $HELPING_HAND_PHASE_HOLD

        Case $HELPING_HAND_PHASE_HOLD
            If $g_fHelpingHandPhaseMs < $HELPING_HAND_REACTION_MS Then Return
            HelpingHand_Reset()
    EndSwitch
EndFunc

; Bouche surprise et yeux etonnes. Les bras sont laisses au jeu (-1).
Func HelpingHand_ApplyStudentFace()
    If $g_iHelpingHandStudent < 0 Or $g_iHelpingHandStudent >= UBound($g_aStudents) Then Return
    Student_SetExpression($g_iHelpingHandStudent, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, -1)
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas une tete
; surprise figee.
Func HelpingHand_Reset()
    If $g_iHelpingHandStudent >= 0 And $g_iHelpingHandStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iHelpingHandStudent)
    EndIf

    $g_iHelpingHandStudent = -1
    $g_iHelpingHandPhase = $HELPING_HAND_PHASE_IDLE
    $g_fHelpingHandPhaseMs = 0
EndFunc

; Cinematique finie ou soldee en cours de route : James ne doit pas rester avec
; le glow de la charge sur le dos.
Func HelpingHand_ResetTeacher()
    HelpingHand_StopGlow()
EndFunc

; Nouveau cours : la reaction vise l'ancienne classe, on la jette sans jouer.
Func HelpingHand_ResetForNewCourse()
    HelpingHand_Reset()
EndFunc

;--- Rendu du hop de l'eleve ------------------------------------------------

; True tant que la table porte l'eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps du hop seulement.
Func HelpingHand_IsHoppingTable($iTableIndex)
    If $g_iHelpingHandPhase <> $HELPING_HAND_PHASE_HOP Then Return False
    If $iTableIndex < 0 Then Return False
    If $g_iHelpingHandStudent < 0 Or $g_iHelpingHandStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$g_iHelpingHandStudent][$STUDENT_SEATED] Then Return False

    Return (Scene_FindTableIndex(Int($g_aStudents[$g_iHelpingHandStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$g_iHelpingHandStudent][$STUDENT_COL])) = $iTableIndex)
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de cette
; table (0 quand elle ne saute pas). Demi-sinus, sans composante horizontale :
; l'eleve est souleve sur place. Arrondi signe : Int() tronque vers zero et
; ecraserait la moitie basse de la courbe (cf. issue #591).
Func HelpingHand_GetTableHopOffsetY($iTableIndex)
    If Not HelpingHand_IsHoppingTable($iTableIndex) Then Return 0

    Local $fProgress = $g_fHelpingHandPhaseMs / $HELPING_HAND_HOP_MS
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf

    Local $fScaled = -$HELPING_HAND_HOP_PX * Sin($HELPING_HAND_PI * $fProgress) * $WORLD_RENDER_SCALE
    If $fScaled >= 0 Then Return Int($fScaled + 0.5)
    Return -Int(-$fScaled + 0.5)
EndFunc
