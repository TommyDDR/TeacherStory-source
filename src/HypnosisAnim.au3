#include-once

; Mise en scene du skill « Hypnotisme » ($g_aHypnosisSkillIds, US #891).
; Vingt-et-unieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854), « Reflechis un peu ! » (#862),
; « Transfert vital » (#864), « Apprentissage avancé » (#866),
; « Bombe académique » (#868), « Contre attaque » (#870), « Documentaire » (#876),
; « Exercice » (#878), « Explication apaisante » (#883) et « Grand menage » (#885),
; dont ce module reprend la structure : une cinematique branchee sur le pipeline
; SkillCast d'un cote, une machine a etats avancee par frame de l'autre.
;
; James fixe l'eleve, l'eleve decroche :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers l'eleve vise.
;
;   2. Tout part sur la MEME frame, et tout est ASYNCHRONE :
;        - $JAMES_ANIM_BACK_SHOOT figee sur sa PREMIERE frame ($TCS_ANIM_FRAME) ;
;        - la bande de veste au vent, armee par ce module (cf. le pave plus bas) ;
;        - un Fx_PsyAttackTeacher sur sa tete, et son son avec lui.
;
;   3. $HYPNOSIS_PSY_TO_REACT_MS plus tard, l'eleve reagit, et la cinematique ne
;      l'attend PAS : un hop sur place, bouche $STUDENT_MOUTH_OH et yeux
;      $STUDENT_EYES_ETONNE.
;
;   4. $HYPNOSIS_REACT_TO_BUBBLES_MS plus tard encore, les bulles montent de sa
;      tete -- il est parti ailleurs.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies -- la tete etonnee comprise, tenue
; $HYPNOSIS_HOLD_MS apres la retombee de l'eleve.
;
; L'id unique du skill vise un eleve UNIQUE (target_type 'student') : la reaction
; n'en tient donc qu'un, celui que le joueur a clique.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps du saut (meme echappatoire que les US
; precedentes, cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas.
;
; VESTE AU VENT -- LA SEULE EXCEPTION A LA REGLE #848. La bande souffle
; normalement des que James affiche $JAMES_ANIM_BACK_CHARGE, et aucun module d'attaque
; ne l'allume lui-meme. « Hypnotisme » tient sa pose sur $JAMES_ANIM_BACK_SHOOT : il
; arme donc $g_bJamesVesteVentForced le temps de la pose, et le desarme juste
; avant le retour au tableau. L'exception est BORNEE a ce module : les cinq
; autres mises en scene qui jouent $JAMES_ANIM_BACK_SHOOT (« Hurler le cours » #800,
; « Rappel a l'ordre » #802, « Interroger » #804, « Punition generale » #806,
; « Coup de pouce » #840) ne gagnent pas la veste au vent au passage -- c'est
; pourquoi la regle generale n'est PAS elargie a cette animation.

;--- Constantes -------------------------------------------------------------

; $g_aHypnosisSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Hypnosis_BuildCutscene.

; La pose : $JAMES_ANIM_BACK_SHOOT figee sur sa PREMIERE frame. C'est un step
; $TCS_ANIM_FRAME (une frame statique, instantane), pas un $TCS_ANIM_RANGE : il
; n'y a aucune frame a jouer, seulement une a tenir.
Global Const $HYPNOSIS_SHOOT_FRAME = 0

; Teinte de l'anneau psy de James. Le moteur de particules ne prend pas d'ARGB
; libre mais un index de sa palette : la couleur demandee par l'US (0x5FFAF6)
; n'y figure pas, et c'est la couleur SOURCE de l'effet qui est retenue
; ($FX_COL_PSYATTACK_T, le cyan 0x00C6FF de psyAttackTeacher). Elle est nommee
; ici plutot que laissee implicite : l'appel dit alors quelle teinte il joue.
Global Const $HYPNOSIS_PSY_COLOR = $FX_COL_PSYATTACK_T

; Le son de l'hypnose, joue avec l'anneau psy. Le meme que « Explication
; apaisante », qui joue le meme anneau.
Global Const $HYPNOSIS_PSY_SFX = "assets/sounds/sfx/86__SFX_powerUp05.wav"

; Temps entre l'anneau psy de James et la reaction de l'eleve.
Global Const $HYPNOSIS_PSY_TO_REACT_MS = 500

; Temps entre la reaction de l'eleve et les bulles qui montent de sa tete.
Global Const $HYPNOSIS_REACT_TO_BUBBLES_MS = 500

; Hop de l'eleve : hauteur en px monde et duree d'un aller-retour complet (courbe
; sinus, pic a mi-parcours). Memes valeurs que « Explication apaisante », c'est la
; meme surprise. Pas de composante horizontale, il est souleve sur place.
Global Const $HYPNOSIS_HOP_PX = 3
Global Const $HYPNOSIS_HOP_MS = 220

; Temps pendant lequel l'eleve garde sa tete etonnee une fois retombe : il couvre
; les bulles, qui ne partent que $HYPNOSIS_REACT_TO_BUBBLES_MS apres le debut du
; hop, et les laisse respirer avant que la tete ne soit rendue au jeu.
Global Const $HYPNOSIS_HOLD_MS = 600

Global Enum _
        $HYPNOSIS_PHASE_IDLE = 0, _
        $HYPNOSIS_PHASE_HOP, _
        $HYPNOSIS_PHASE_HOLD

;--- Etat -------------------------------------------------------------------

; L'eleve vise, la phase de sa reaction et son horloge vivent dans le slot
; $SKILLHOP_SLOT_HYPNOSIS de la table partagee (US #978, cf. SkillAnimKit.au3).

;--- Cinematique de James ---------------------------------------------------

Func Hypnosis_IsSkill($iSkillId)
    Return SkillAnim_IsSkillInList($g_aHypnosisSkillIds, $iSkillId)
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
;
; Les steps 3 et 4 sont tous deux INSTANTANES -- $TCS_ANIM_FRAME pose une frame
; statique et rend la main, le step CALL aussi : ils tombent donc sur la meme
; frame et se lisent comme un seul temps.
;
; La reaction de l'eleve (step 6) n'est PAS suivie d'un $TCS_WAIT_CALL sur la fin
; du hop, contrairement a « Explication apaisante » : elle est asynchrone, et
; l'attente du step 7 la couvre deja. James l'attend quand meme avant de repartir
; au tableau, mais par SkillCast_ArePostAnimationsDone, tout a la fin.
Func Hypnosis_BuildCutscene($bFlipX)
    Local $aSteps[14][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_BACK_SHOOT, $HYPNOSIS_SHOOT_FRAME, 0, 0, $bFlipX, 0, 0], _
            [$TCS_CALL, "Hypnosis_OnPsy", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $HYPNOSIS_PSY_TO_REACT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Hypnosis_OnReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $HYPNOSIS_REACT_TO_BUBBLES_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Hypnosis_OnBubbles", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Hypnosis_OnPoseEnd", 0, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; L'anneau psy sur la tete de James, et la veste au vent avec lui : les deux
; accompagnent la pose de tir, qui vient d'etre posee par le step precedent.
Func Hypnosis_OnPsy($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bJamesVesteVentForced = True
    SkillAnim_PlayPsyOnTeacherHead($HYPNOSIS_PSY_COLOR, $HYPNOSIS_PSY_SFX)
EndFunc

; La reaction de l'eleve : hop et tete etonnee, ensemble.
Func Hypnosis_OnReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Hypnosis_StartReaction($g_iSkillCastArg1)
EndFunc

; Les bulles au-dessus de l'eleve, un battement apres sa reaction.
Func Hypnosis_OnBubbles($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Hypnosis_PlayBubbles()
EndFunc

; Fin de la pose, juste avant le retour au tableau : la veste au vent est
; desarmee ICI et non au $TCS_END. Le step de marche qui suit rend son animation
; a James, et la bande souffle sinon pendant tout le trajet retour.
Func Hypnosis_OnPoseEnd($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bJamesVesteVentForced = False
EndFunc

;--- Effets -----------------------------------------------------------------

; Les bulles sur l'eleve. L'ancre d'un eleve est deja sa tete, celle que bubbles
; attend : aucun offset a regler. Le contour des anneaux est blanc CABLE dans
; l'emetteur, il n'y a donc pas non plus de couleur a passer.
Func Hypnosis_PlayBubbles()
    If Not Scene_IsSchool() Then Return
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_HYPNOSIS)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Gfx_PlayAtStudent($TCS_GFX_BUBBLES, $iStudent)
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

; Vrai tant que la reaction joue, hop ET tete etonnee : lu par
; SkillCast_ArePostAnimationsDone, James ne repart donc pas au tableau avant que
; l'eleve n'ait retrouve sa tete.
Func Hypnosis_IsActive()
    Return SkillAnim_HopIsActive($SKILLHOP_SLOT_HYPNOSIS)
EndFunc

; Arme la reaction. Cible unique : « Hypnotisme » est un target_type 'student'.
; Sans cible valide rien n'est joue -- l'effet, lui, reste applique.
Func Hypnosis_StartReaction($iStudent)
    Hypnosis_ResetStudent()
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    SkillAnim_HopBegin($SKILLHOP_SLOT_HYPNOSIS, $iStudent, $HYPNOSIS_PHASE_HOP, $HYPNOSIS_PHASE_HOP, _
            $HYPNOSIS_HOP_MS, $HYPNOSIS_HOP_PX)
    Student_SetExpression(SkillAnim_HopGetStudent($SKILLHOP_SLOT_HYPNOSIS), _
            $STUDENT_MOUTH_OH, $STUDENT_EYES_ETONNE, -1)
EndFunc

Func Hypnosis_Update()
    If Not SkillAnim_HopIsActive($SKILLHOP_SLOT_HYPNOSIS) Then Return
    If Not Scene_IsSchool() Then
        Hypnosis_Reset()
        Return
    EndIf

    SkillAnim_HopAdvance($SKILLHOP_SLOT_HYPNOSIS, $g_tEngine[$ENGINE_DELTA_MS])

    Switch SkillAnim_HopGetPhase($SKILLHOP_SLOT_HYPNOSIS)
        Case $HYPNOSIS_PHASE_HOP
            If SkillAnim_HopGetMs($SKILLHOP_SLOT_HYPNOSIS) < $HYPNOSIS_HOP_MS Then Return
            ; Retombe sur sa chaise : il garde sa tete etonnee le temps que les
            ; bulles partent et finissent.
            SkillAnim_HopSetPhase($SKILLHOP_SLOT_HYPNOSIS, $HYPNOSIS_PHASE_HOLD)

        Case $HYPNOSIS_PHASE_HOLD
            If SkillAnim_HopGetMs($SKILLHOP_SLOT_HYPNOSIS) < $HYPNOSIS_HOLD_MS Then Return
            Hypnosis_ResetStudent()
    EndSwitch
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas sa tete
; etonnee figee, et James ne garde pas la veste au vent. Le desarmement est
; refait ici alors que Hypnosis_OnPoseEnd l'a deja fait sur le chemin nominal :
; c'est le filet d'une cinematique ecrasee avant ce step-la.
Func Hypnosis_Reset()
    Hypnosis_ResetStudent()
    $g_bJamesVesteVentForced = False
EndFunc

; La seule partie eleve de l'etat, celle que la fin du HOLD solde. La veste au
; vent, elle, tient jusqu'au retour au tableau : la pose de tir est gardee bien
; apres que l'eleve a fini de reagir.
Func Hypnosis_ResetStudent()
    SkillAnim_HopClear($SKILLHOP_SLOT_HYPNOSIS)
EndFunc

; Nouveau cours : la reaction vise l'ancienne classe, on la jette sans jouer.
Func Hypnosis_ResetForNewCourse()
    Hypnosis_Reset()
EndFunc

;--- Rendu du hop de l'eleve ------------------------------------------------

; Hooks de rendu du registre. La mecanique est celle du slot partage : la table
; sort du cache de composite le temps du hop, et le decalage est le demi-sinus de
; SkillHopCurve.au3.
; Prefiltre du dispatch de decalage de table (issue #1032) : la moitie du test
; ci-dessous qui ne depend pas de la table, evaluee une fois par frame.
Func Hypnosis_IsTableMoveActive()
    Return SkillAnim_HopIsSlotHopping($SKILLHOP_SLOT_HYPNOSIS)
EndFunc

Func Hypnosis_IsHoppingTable($iTableIndex)
    Return SkillAnim_HopIsHoppingTable($SKILLHOP_SLOT_HYPNOSIS, $iTableIndex)
EndFunc

Func Hypnosis_GetTableHopOffsetY($iTableIndex)
    Return SkillAnim_HopGetTableOffsetY($SKILLHOP_SLOT_HYPNOSIS, $iTableIndex)
EndFunc
