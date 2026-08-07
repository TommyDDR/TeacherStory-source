#include-once

; Mise en scene de l'attaque « Interroger » (ids $g_aQuestionAttackSkillIds,
; US #804). Sixieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800) et « Rappel a l'ordre » (#802), dont ce module
; reprend la structure : une cinematique branchee sur le pipeline SkillCast d'un
; cote, une machine a etats avancee par frame de l'autre.
;
; James interroge, l'eleve baragouine, James tranche :
;
;   1. Il marche jusqu'au node ATTACK et pointe du doigt : $JAMES_ANIM_FINGER,
;      ses deux premieres frames seulement, figee sur la seconde.
;
;   2. Il lance [T_BeginTeach] (dont le ::name:: est le PRENOM de l'eleve vise)
;      en asynchrone. AU MEME MOMENT l'eleve prend un Fx_Surprise et fait un hop,
;      strictement VERTICAL cette fois -- il est cueilli sur place, il ne recule
;      pas comme sous la craie de « Rappel a l'ordre ».
;
;   3. L'eleve repond : $QUESTION_ATTACK_TALK_COUNT « bla » montent au-dessus de
;      sa tete, et tant qu'il parle sa bouche alterne entre $STUDENT_MOUTH_OOH et
;      $STUDENT_MOUTH_SOURIRE. James, lui, attend en tapant du pied
;      ($JAMES_ANIM_TAPE_PIED_BACK, en boucle) -- mais il COUPE la parole :
;      $QUESTION_ATTACK_TAP_FOOT_MS et il tranche, que l'eleve ait fini ou non.
;      La reponse continue alors par-dessus la suite de la sequence ; c'est
;      SkillCast_ArePostAnimationsDone qui l'attend, avant le retour au tableau.
;
;   4. Il tranche : 2eme frame de $JAMES_ANIM_SHOOT (figee), [T_AllRight] et un
;      son d'attaque, puis un Fx_PalmLight au bout de sa main -- en BLANC, et non
;      dans la couleur source de l'effet.
;
;   5. La lumiere touche : son de choc et Fx_SmallExplosion sur l'eleve.
;
; Comme toute attaque mise en scene, la perte de points ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; Les trois ids visent un eleve UNIQUE (target_type 'student') : la file de
; reaction n'en tient donc qu'un, celui que le joueur a clique.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps de la sequence (meme echappatoire que
; « Enseigner », cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas.

;--- Constantes -------------------------------------------------------------

; $g_aQuestionAttackSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; QuestionAttack_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $QUESTION_ATTACK_FRAME_MS = 90

; Le doigt pointe : les deux premieres frames de $JAMES_ANIM_FINGER (3 au total),
; figee sur la seconde.
Global Const $QUESTION_ATTACK_FINGER_FRAME_FIRST = 0
Global Const $QUESTION_ATTACK_FINGER_FRAME_LAST = 1

; L'attente en tapant du pied : les 3 DERNIERES frames de
; $JAMES_ANIM_TAPE_PIED_BACK (5 au total), bouclees tout le temps que dure la
; reaction de l'eleve. Le step entre directement sur la premiere frame de la
; plage : les deux premieres de l'anim ne sont pas jouees.
Global Const $QUESTION_ATTACK_TAP_FOOT_FRAME_FIRST = 2
Global Const $QUESTION_ATTACK_TAP_FOOT_FRAME_LAST = 4

; Repliques lancees en asynchrone : elles restent affichees par-dessus la suite.
Global Const $QUESTION_ATTACK_SAY_MS = 2000

; Hop de l'eleve interpelle : hauteur en px monde et duree d'un aller-retour
; complet (courbe sinus, pic a mi-parcours). Pas de composante horizontale.
Global Const $QUESTION_ATTACK_HOP_PX = 3
Global Const $QUESTION_ATTACK_HOP_MS = 220

; La reponse de l'eleve : une rafale de « bla » semee au-dessus de sa tete, au
; rythme commun des textes "tap" ($TCS_TAP_TEXT_STAGGER_MS).
Global Const $QUESTION_ATTACK_TALK_COUNT = 6
Global Const $QUESTION_ATTACK_TALK_SCATTER = 4
Global Const $QUESTION_ATTACK_TALK_RGB = 0xFFFFFF
; Point de depart des textes, compte depuis le HAUT du composite de l'eleve
; (meme repere que le « Oups » du lanceur d'objet).
Global Const $QUESTION_ATTACK_TALK_OFFSET_X = 0
Global Const $QUESTION_ATTACK_TALK_OFFSET_Y = -6
; Temps que dure la reponse : le dernier « bla » part a
; ($TALK_COUNT * $TCS_TAP_TEXT_STAGGER_MS) et vit $STUDENT_TAP_TEXT_LIFE_MS.
; Meme mesure que la rafale de « leve la main » (RaiseHand).
Global Const $QUESTION_ATTACK_TALK_MS = _
        ($QUESTION_ATTACK_TALK_COUNT * $TCS_TAP_TEXT_STAGGER_MS) + $STUDENT_TAP_TEXT_LIFE_MS
; Cadence a laquelle la bouche bascule entre les deux expressions de parole.
Global Const $QUESTION_ATTACK_MOUTH_MS = 140

; Temps que James laisse a l'eleve avant de trancher, hop compris. Il est plus
; COURT que la reaction ($QUESTION_ATTACK_HOP_MS + $QUESTION_ATTACK_TALK_MS) : la
; suite de la sequence part par-dessus la fin des « bla », James coupe la parole.
Global Const $QUESTION_ATTACK_TAP_FOOT_MS = 1000

; Le verdict : 2eme frame de $JAMES_ANIM_SHOOT, et elle seule (figee).
Global Const $QUESTION_ATTACK_SHOOT_FRAME = 1
Global Const $QUESTION_ATTACK_SHOOT_SFX = "assets/sounds/sfx/57__SFX_teacherAttack03.wav"
; Delai entre la pose de tir et l'eclair a la main.
Global Const $QUESTION_ATTACK_SHOOT_TO_PALM_MS = 200

; Fx_PalmLight : la seule couleur imposee de la sequence. L'effet part sinon sur
; sa teinte source ($FX_COL_PALMLIGHT) ; l'US veut un glow BLANC, soit l'entree
; $PAL_WHITE de la palette -- la meme que la craie de « Rappel a l'ordre ».
Global Const $QUESTION_ATTACK_PALM_COLOR = $PAL_WHITE
; Temps de vol de la lumiere : delai entre l'eclair a la main de James et
; l'explosion sur l'eleve. James tient sa pose pendant.
Global Const $QUESTION_ATTACK_PALM_TO_HIT_MS = 250

; Le coup porte.
Global Const $QUESTION_ATTACK_HIT_SFX = "assets/sounds/sfx/77__SFX_bigHit02.wav"

Global Const $QUESTION_ATTACK_PI = 3.14159265358979

Global Enum _
        $QUESTION_ATTACK_PHASE_IDLE = 0, _
        $QUESTION_ATTACK_PHASE_HOP, _
        $QUESTION_ATTACK_PHASE_TALK

;--- Etat -------------------------------------------------------------------

; L'eleve interpelle, la phase de sa reaction et son horloge.
Global $g_iQuestionAttackPhase = $QUESTION_ATTACK_PHASE_IDLE
Global $g_fQuestionAttackPhaseMs = 0
Global $g_iQuestionAttackStudent = -1

;--- Cinematique de James ---------------------------------------------------

Func QuestionAttack_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aQuestionAttackSkillIds) - 1
        If Int($g_aQuestionAttackSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func QuestionAttack_BuildCutscene($bFlipX)
    ; [T_BeginTeach] porte le PRENOM de l'eleve vise. Sans cible resolvable (ce
    ; que SkillCast n'interdit pas), la replique tombe sur un nom vide plutot que
    ; de faire echouer la mise en scene.
    Local $sQuestionLine = L10n_Get("T_BeginTeach", __L10n_P("name", QuestionAttack_GetTargetName($g_iSkillCastArg1)))

    Local $aSteps[18][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FINGER, $QUESTION_ATTACK_FINGER_FRAME_FIRST, $QUESTION_ATTACK_FINGER_FRAME_LAST, _
                    $QUESTION_ATTACK_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_SAY, $sQuestionLine, $QUESTION_ATTACK_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_CALL, "QuestionAttack_OnQuestion", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_TAPE_PIED_BACK, $QUESTION_ATTACK_TAP_FOOT_FRAME_FIRST, _
                    $QUESTION_ATTACK_TAP_FOOT_FRAME_LAST, $QUESTION_ATTACK_FRAME_MS, _
                    $TCS_ANIM_RANGE_LOOP, $QUESTION_ATTACK_TAP_FOOT_MS, $bFlipX], _
            [$TCS_SAY, L10n_Get("T_AllRight"), $QUESTION_ATTACK_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $QUESTION_ATTACK_SHOOT_SFX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_SHOOT, $QUESTION_ATTACK_SHOOT_FRAME, $QUESTION_ATTACK_SHOOT_FRAME, _
                    $QUESTION_ATTACK_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $QUESTION_ATTACK_SHOOT_TO_PALM_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "QuestionAttack_OnPalmLight", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $QUESTION_ATTACK_PALM_TO_HIT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "QuestionAttack_OnImpact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Prenom de l'eleve vise, tel que l'attend le ::name:: de [T_BeginTeach].
Func QuestionAttack_GetTargetName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return ""
    Return Render_GetStudentFirstName($iStudent)
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; La question part : l'eleve est cueilli sur place et enchaine sur sa reponse.
Func QuestionAttack_OnQuestion($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    QuestionAttack_StartReaction($g_iSkillCastArg1)
EndFunc

; Lumiere au bout de la main tendue, en blanc.
Func QuestionAttack_OnPalmLight($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    QuestionAttack_PlayPalmLight()
EndFunc

; La lumiere touche.
Func QuestionAttack_OnImpact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($QUESTION_ATTACK_HIT_SFX)
    If $g_iSkillCastArg1 >= 0 And $g_iSkillCastArg1 < UBound($g_aStudents) Then
        Gfx_PlayAtStudent($TCS_GFX_SMALL_EXPLOSION, Int($g_iSkillCastArg1))
    EndIf
EndFunc

; L'emetteur decale la tete de +$CFG_PALMLIGHT_OFFSET_X vers la droite pour
; tomber sur la main tendue. James retourne tend la main de l'AUTRE cote : on
; recule alors l'ancre de deux fois cet offset pour que le decalage interne la
; ramene a la meme distance, a gauche de sa tete (meme calage qu'« Enseigner »).
Func QuestionAttack_PlayPalmLight()
    Local $iHeadX = 0
    Local $iHeadY = 0
    Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY)
    If $g_tScene[$SCENE_PROF_FLIP_X] Then
        $iHeadX -= (2 * $CFG_PALMLIGHT_OFFSET_X)
    EndIf

    Gfx_PlayAtWorld($TCS_GFX_PALM_LIGHT, $iHeadX, $iHeadY, 0, $QUESTION_ATTACK_PALM_COLOR)
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

Func QuestionAttack_IsActive()
    Return ($g_iQuestionAttackPhase <> $QUESTION_ATTACK_PHASE_IDLE)
EndFunc

; Arme la reaction. Cible unique : les trois ids d'« Interroger » sont des
; target_type 'student'. Sans cible valide rien n'est joue -- les degats, eux,
; restent appliques.
Func QuestionAttack_StartReaction($iStudent)
    QuestionAttack_Reset()
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iQuestionAttackStudent = Int($iStudent)
    Gfx_PlayAtStudent($TCS_GFX_SURPRISE, $g_iQuestionAttackStudent)
    $g_iQuestionAttackPhase = $QUESTION_ATTACK_PHASE_HOP
    $g_fQuestionAttackPhaseMs = 0
EndFunc

Func QuestionAttack_Update()
    If $g_iQuestionAttackPhase = $QUESTION_ATTACK_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        QuestionAttack_Reset()
        Return
    EndIf

    $g_fQuestionAttackPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iQuestionAttackPhase
        Case $QUESTION_ATTACK_PHASE_HOP
            If $g_fQuestionAttackPhaseMs < $QUESTION_ATTACK_HOP_MS Then Return
            ; Retombe sur sa chaise : il repond.
            QuestionAttack_SpawnTalkTexts($g_iQuestionAttackStudent)
            $g_iQuestionAttackPhase = $QUESTION_ATTACK_PHASE_TALK
            $g_fQuestionAttackPhaseMs = 0
            QuestionAttack_UpdateMouth()

        Case $QUESTION_ATTACK_PHASE_TALK
            If $g_fQuestionAttackPhaseMs >= $QUESTION_ATTACK_TALK_MS Then
                QuestionAttack_Reset()
                Return
            EndIf
            QuestionAttack_UpdateMouth()
    EndSwitch
EndFunc

; La bouche bascule entre les deux expressions de parole toutes les
; $QUESTION_ATTACK_MOUTH_MS. Les yeux et les bras sont laisses au jeu (-1) : le
; seul detournement est celui de la bouche.
Func QuestionAttack_UpdateMouth()
    If $g_iQuestionAttackStudent < 0 Then Return

    Local $iMouth = $STUDENT_MOUTH_OOH
    If Mod(Int($g_fQuestionAttackPhaseMs / $QUESTION_ATTACK_MOUTH_MS), 2) = 1 Then
        $iMouth = $STUDENT_MOUTH_SOURIRE
    EndIf
    Student_SetExpression($g_iQuestionAttackStudent, $iMouth, -1, -1)
EndFunc

; La rafale de « bla ». Teacher_SpawnTapTextBurst part d'un NODE de la scene :
; l'eleve n'en est pas un, on seme donc les textes nous-memes sur son composite,
; comme le « Oups » du lanceur d'objet (ClassroomObject_ShowThrowerText). Les
; textes "tap" vivent en coordonnees ECRAN : ils sont fixes des leur ponte, ce
; qui convient a un eleve assis -- le hop est fini quand il parle.
Func QuestionAttack_SpawnTalkTexts($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X]) _
            + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2) _
            + $QUESTION_ATTACK_TALK_OFFSET_X)
    Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) _
            + Render_ScaledOffset($STUDENT_COMPOSITE_TOP + $QUESTION_ATTACK_TALK_OFFSET_Y)

    Local $sText = L10n_Get("T_Speach")
    For $i = 0 To $QUESTION_ATTACK_TALK_COUNT - 1
        Local $iSpawnX = $iBaseX
        Local $iSpawnY = $iBaseY
        If $QUESTION_ATTACK_TALK_SCATTER > 0 Then
            $iSpawnX += Render_ScaledOffset(Random(-$QUESTION_ATTACK_TALK_SCATTER, $QUESTION_ATTACK_TALK_SCATTER, 1))
            $iSpawnY += Render_ScaledOffset(Random(-$QUESTION_ATTACK_TALK_SCATTER, $QUESTION_ATTACK_TALK_SCATTER, 1))
        EndIf
        Teacher_SpawnTapText($iSpawnX, $iSpawnY, $sText, $QUESTION_ATTACK_TALK_RGB, _
                ($i * $TCS_TAP_TEXT_STAGGER_MS) / 1000, -1, $TCS_TAP_TEXT_FONT_SIZE, _
                $STUDENT_TAP_TEXT_RISE_PX, $STUDENT_TAP_TEXT_LIFE_MS)
    Next
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas une bouche
; figee en pleine parole.
Func QuestionAttack_Reset()
    If $g_iQuestionAttackStudent >= 0 And $g_iQuestionAttackStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iQuestionAttackStudent)
    EndIf

    $g_iQuestionAttackStudent = -1
    $g_iQuestionAttackPhase = $QUESTION_ATTACK_PHASE_IDLE
    $g_fQuestionAttackPhaseMs = 0
EndFunc

; Nouveau cours : la reaction vise l'ancienne classe, on la jette sans jouer.
Func QuestionAttack_ResetForNewCourse()
    QuestionAttack_Reset()
EndFunc

;--- Rendu du hop de l'eleve ------------------------------------------------

; True tant que la table porte l'eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps du hop seulement.
Func QuestionAttack_IsHoppingTable($iTableIndex)
    If $g_iQuestionAttackPhase <> $QUESTION_ATTACK_PHASE_HOP Then Return False
    If $iTableIndex < 0 Then Return False
    If $g_iQuestionAttackStudent < 0 Or $g_iQuestionAttackStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$g_iQuestionAttackStudent][$STUDENT_SEATED] Then Return False

    Return (Scene_FindTableIndex(Int($g_aStudents[$g_iQuestionAttackStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$g_iQuestionAttackStudent][$STUDENT_COL])) = $iTableIndex)
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de cette
; table (0 quand elle ne saute pas). Demi-sinus, sans composante horizontale :
; l'eleve est cueilli sur place. Arrondi signe : Int() tronque vers zero et
; ecraserait la moitie basse de la courbe (cf. issue #591).
Func QuestionAttack_GetTableHopOffsetY($iTableIndex)
    If Not QuestionAttack_IsHoppingTable($iTableIndex) Then Return 0

    Local $fProgress = $g_fQuestionAttackPhaseMs / $QUESTION_ATTACK_HOP_MS
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf

    Local $fScaled = -$QUESTION_ATTACK_HOP_PX * Sin($QUESTION_ATTACK_PI * $fProgress) * $WORLD_RENDER_SCALE
    If $fScaled >= 0 Then Return Int($fScaled + 0.5)
    Return -Int(-$fScaled + 0.5)
EndFunc
