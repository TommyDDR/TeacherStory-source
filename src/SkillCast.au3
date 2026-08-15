#include-once

; Lancement "mis en scene" d'un skill en classe (issue #684).
;
; Au lieu d'appliquer l'effet du skill immediatement, James quitte le tableau
; (node BACKBOARD), marche jusqu'au node ATTACK, joue son animation d'attaque,
; l'effet est applique, puis il attend la fin de TOUTES les animations
; declenchees (icones de perte, attaques sequencees, notes flottantes,
; animation de gain d'XP si un eleve est battu) avant de revenir au tableau.
;
; Le HUD reste verrouille pendant tout l'aller-retour : la mise en scene passe
; par le moteur de cutscene, et Hud_AreInteractionsLocked verrouille des que
; Teacher_HasSpecialAnimation est vrai.
;
; Animation par skill : table $g_aSkillCastAnims ci-dessous, une ligne par
; skill (id, anim James, duree de frame en ms). Les skills absents de la table
; utilisent $SKILL_CAST_DEFAULT_ANIM.

;--- Constantes -------------------------------------------------------------

; Les natures d'usage differe ($SKILL_CAST_KIND_*) sont declarees dans la
; section d'en-tete de main.au3 : SkillsLogic.au3 (inclus avant ce module) y
; fait reference dans ses points d'accroche.

; Skill « Assistant étranger » : mise en scene particuliere (James regarde a
; gauche vers le node d'apparition, sans cible eleve). Issue #686.
Global Const $SKILL_CAST_FOREIGN_ASSISTANT_ID = 30

; Skill « Changement de place » : James designe les deux places du doigt (US #902).
Global Const $SKILL_CAST_SWAP_STUDENTS_ID = 7

; Duree d'affichage de la replique lancee pendant la pose d'invocation : couvre
; toute la sequence traits + fumee.
Global Const $SKILL_CAST_SAY_MS = 2000

; Animation jouee par les skills absents de $g_aSkillCastAnims.
Global Const $SKILL_CAST_DEFAULT_ANIM = $JAMES_ANIM_TALK
Global Const $SKILL_CAST_DEFAULT_FRAME_MS = 90

; Filet de securite : si la condition de fin d'animations n'est jamais
; satisfaite (etat de jeu inattendu), James repart quand meme au tableau.
Global Const $SKILL_CAST_WAIT_TIMEOUT_MS = 15000

; Table d'animation par skill : [skill_id, anim James, duree de frame en ms].
; Ajouter une ligne par skill a mettre en scene ; les autres retombent sur
; $SKILL_CAST_DEFAULT_ANIM.
; « Hurler le cours » (ids 5 / 18 / 19) n'y figure plus : il a sa propre mise en
; scene depuis l'US #800 (ShoutAttackAnim.au3), qui construit ses steps et donc
; ses animations elle-meme. Idem pour « Interroger » (ids 9 / 14 / 15) depuis
; l'US #804 (QuestionAttackAnim.au3).
Global $g_aSkillCastAnims[2][3] = [ _
        [$SKILL_CAST_FOREIGN_ASSISTANT_ID, $JAMES_ANIM_FINGER, 90], _ ; Assistant étranger
        [$SKILL_CAST_SWAP_STUDENTS_ID, $JAMES_ANIM_FINGER, 90] _      ; Changement de place
        ]

; Skills exclus de la mise en scene : ceux qui ouvrent une UI (le menu doit
; s'ouvrir au clic, sans deplacement prealable) et les actions hors classe.
; Point d'entree unique pour ajouter des exceptions unitaires (cf.
; SkillCast_ShouldWalkForSkill).
; « Choisir un chouchou » (select_favorite) en est SORTI a l'US #904 : il ouvre
; bien une UI (l'overlay de deblocage), mais celle-ci est desormais affichee a la
; fin de la mise en scene et non plus au clic.
Global $g_aSkillCastExcludedLogicKeys[5] = [ _
        "use_item_menu", _
        "buy", _
        "pick_up", _
        "more_choices", _
        "add_actions" _
        ]

;--- Etat -------------------------------------------------------------------

Global $g_bSkillCastActive = False
Global $g_iSkillCastKind = $SKILL_CAST_KIND_SINGLE
Global $g_iSkillCastSkillIndex = -1
Global $g_iSkillCastSkillId = -1
Global $g_iSkillCastArg1 = -1
Global $g_iSkillCastArg2 = -1

;--- API --------------------------------------------------------------------

Func SkillCast_IsActive()
    Return $g_bSkillCastActive
EndFunc

; True si le skill doit declencher l'aller-retour vers le node ATTACK.
Func SkillCast_ShouldWalkForSkill($iSkillId)
    Local $sLogicKey = StringLower(String(Skills_GetSkillLogicKey($iSkillId)))
    If StringLeft($sLogicKey, 9) = "offclass_" Then Return False

    For $i = 0 To UBound($g_aSkillCastExcludedLogicKeys) - 1
        If $sLogicKey = $g_aSkillCastExcludedLogicKeys[$i] Then Return False
    Next

    Return True
EndFunc

; Animation d'attaque du skill (defaut si le skill n'est pas dans la table).
Func SkillCast_GetAnimForSkill($iSkillId, ByRef $iFrameMs)
    For $i = 0 To UBound($g_aSkillCastAnims) - 1
        If Int($g_aSkillCastAnims[$i][0]) = Int($iSkillId) Then
            $iFrameMs = Int($g_aSkillCastAnims[$i][2])
            If $iFrameMs <= 0 Then $iFrameMs = $SKILL_CAST_DEFAULT_FRAME_MS
            Return Int($g_aSkillCastAnims[$i][1])
        EndIf
    Next

    $iFrameMs = $SKILL_CAST_DEFAULT_FRAME_MS
    Return $SKILL_CAST_DEFAULT_ANIM
EndFunc

; Tente de differer l'application du skill derriere la cinematique d'attaque.
; Retourne True si la mise en scene a demarre (l'appelant ne doit alors PAS
; appliquer l'effet : il sera rejoue par SkillCast_ApplyPending).
; $iArg1/$iArg2 : cible unique (SINGLE) ou eleve source + cible/table (PAIR).
Func SkillCast_TryStart($iKind, $iSkillIndex, $iSkillId, $iArg1 = -1, $iArg2 = -1)
    ; Cinematique d'attaque ecrasee par une autre (crise de nerfs declenchee par
    ; la riposte d'un eleve pendant le retour au tableau...) : son callback de
    ; fin n'a pas tourne, on solde l'etat ici pour ne pas rester bloque.
    If $g_bSkillCastActive And Not TeacherCutscene_IsActive() Then SkillCast_Reset()

    If Not Scene_IsSchool() Then Return False
    If $g_bSkillCastActive Then Return False
    If Teacher_HasSpecialAnimation() Then Return False
    If Not SkillCast_ShouldWalkForSkill($iSkillId) Then Return False

    $g_iSkillCastKind = $iKind
    $g_iSkillCastSkillIndex = $iSkillIndex
    $g_iSkillCastSkillId = $iSkillId
    $g_iSkillCastArg1 = $iArg1
    $g_iSkillCastArg2 = $iArg2
    $g_bSkillCastActive = True

    ; La selection HUD est soldee des le clic : elle serait sinon encore
    ; surlignee pendant tout l'aller-retour (Finalize ne passe qu'a l'arrivee).
    Hud_ClearSelection()

    Local $aSteps = SkillCast_BuildCutscene($iSkillId, $iArg1)
    TeacherCutscene_Start($aSteps, "SkillCast_OnEnd")
    Return True
EndFunc

Func SkillCast_BuildCutscene($iSkillId, $iTargetStudent)
    Local $iFrameMs = $SKILL_CAST_DEFAULT_FRAME_MS
    Local $iAnim = SkillCast_GetAnimForSkill($iSkillId, $iFrameMs)
    ; Assistant étranger : pas de cible eleve, James se tourne vers le node
    ; d'apparition, a sa gauche.
    Local $bFlipX = 0
    If Int($iSkillId) = $SKILL_CAST_FOREIGN_ASSISTANT_ID Then
        $bFlipX = 1
    Else
        $bFlipX = SkillCast_ShouldFlipTowardStudent($iTargetStudent)
    EndIf

    ; Mise en scene dediee au skill (epic « animations des attaques de James ») :
    ; un skill qui a la sienne construit ses propres steps ; ajouter un Case ici
    ; par attaque mise en scene.
    ; « Enseigner » et « Pointe de sagesse » partagent la meme (US #785, #798).
    If TeachAttack_IsSkill($iSkillId) Then
        Return TeachAttack_BuildCutscene($bFlipX)
    EndIf
    ; « Concentration » couvre quatre ids : le test passe par son module (US #796).
    If Concentration_IsSkill($iSkillId) Then
        Return Concentration_BuildCutscene($bFlipX)
    EndIf
    ; « Hurler le cours », ses trois niveaux (US #800), et « Inculquer » (US #852),
    ; qui vise la meme chose -- une colonne -- et joue donc la meme mise en scene.
    If ShoutAttack_IsSkill($iSkillId) Then
        Return ShoutAttack_BuildCutscene($bFlipX)
    EndIf
    ; « Rappel a l'ordre », ses trois niveaux (US #802).
    If OrderRecall_IsSkill($iSkillId) Then
        Return OrderRecall_BuildCutscene($bFlipX)
    EndIf
    ; « Interroger », ses trois niveaux (US #804).
    If QuestionAttack_IsSkill($iSkillId) Then
        Return QuestionAttack_BuildCutscene($bFlipX)
    EndIf
    ; « Punition generale », son id unique (US #806). Il vise toute la classe : sans
    ; eleve cible, $bFlipX vaut 0 et James reste face aux tables.
    If GeneralPunishment_IsSkill($iSkillId) Then
        Return GeneralPunishment_BuildCutscene($bFlipX)
    EndIf
    ; « Coup de pouce », son id unique (US #840).
    If HelpingHand_IsSkill($iSkillId) Then
        Return HelpingHand_BuildCutscene($bFlipX)
    EndIf
    ; « Debout là-dedans ! », son id unique (US #842). La plus courte de l'epic :
    ; James avance au node ATTACK et ne joue aucun geste d'attaque.
    If WakeUp_IsSkill($iSkillId) Then
        Return WakeUp_BuildCutscene($bFlipX)
    EndIf
    ; « Grand nettoyage », son id unique (US #850). Il vise une COLONNE : $bFlipX
    ; est calcule sur l'ancre de la colonne, le 1er rang.
    If BigCleanup_IsSkill($iSkillId) Then
        Return BigCleanup_BuildCutscene($bFlipX)
    EndIf
    ; « La bosse des maths », son id unique (US #854).
    If MathWhiz_IsSkill($iSkillId) Then
        Return MathWhiz_BuildCutscene($bFlipX)
    EndIf
    ; « Reflechis un peu ! », son id unique (US #862). James ne joue aucun geste
    ; d'attaque : il avance, se tourne, et tout se passe du cote de l'eleve.
    If Think_IsSkill($iSkillId) Then
        Return Think_BuildCutscene($bFlipX)
    EndIf
    ; « Transfert vital », son id unique (US #864). Deux volees croisees entre
    ; James et l'eleve, dans les deux sens.
    If VitalTransfer_IsSkill($iSkillId) Then
        Return VitalTransfer_BuildCutscene($bFlipX)
    EndIf
    ; « Bombe académique », son id unique (US #868). Comme « Debout là-dedans ! »,
    ; aucun geste d'attaque : James amorce la bombe et tient sa place le temps que
    ; l'etat « Bombe 3 » se lise.
    If AcademicBomb_IsSkill($iSkillId) Then
        Return AcademicBomb_BuildCutscene($bFlipX)
    EndIf
    ; « Contre attaque », son id unique (US #870). Memes steps que « Debout
    ; là-dedans ! » : aucun geste d'attaque, la riposte ne se lit que dans les
    ; icones de perte de points de vie de l'eleve.
    If CounterAttack_IsSkill($iSkillId) Then
        Return CounterAttack_BuildCutscene($bFlipX)
    EndIf
    ; « Documentaire », son id unique (US #876). Il vise 'all_students' : sans eleve
    ; cible $bFlipX vaut 0, et James pilote ses regards lui-meme, pose par pose. Le
    ; fondu au noir couvre la projection des diapositives, qui n'est pas montree.
    If Documentary_IsSkill($iSkillId) Then
        Return Documentary_BuildCutscene($bFlipX)
    EndIf
    ; « Exercice », son id unique (US #878). Il vise 'all_students' : sans eleve
    ; cible $bFlipX vaut 0 et James reste face aux tables. La classe sursaute
    ; pendant sa replique, puis se met a ecrire -- pour deux tours, l'ecriture etant
    ; portee par l'etat et non par la mise en scene.
    If Exercise_IsSkill($iSkillId) Then
        Return Exercise_BuildCutscene($bFlipX)
    EndIf
    ; « Explication apaisante », son id unique (US #883). Tout part sur la meme
    ; frame et en asynchrone -- rafale de repliques, bla-bla laisse en boucle et
    ; anneau psy --, puis l'eleve reagit un battement plus tard.
    If Soothing_IsSkill($iSkillId) Then
        Return Soothing_BuildCutscene($bFlipX)
    EndIf
    ; « Grand menage », son id unique (US #885). Meme souffle que « Grand
    ; nettoyage » mais sur une RANGEE, et l'averse y est jaune et flashee.
    If SpringCleaning_IsSkill($iSkillId) Then
        Return SpringCleaning_BuildCutscene($bFlipX)
    EndIf
    ; « Hypnotisme », son id unique (US #891). James tient une pose de tir figee et
    ; la SEULE veste au vent hors charge de tout le jeu ; l'eleve decroche deux
    ; battements plus tard, sans que la cinematique l'attende.
    If Hypnosis_IsSkill($iSkillId) Then
        Return Hypnosis_BuildCutscene($bFlipX)
    EndIf
    ; « Question vicieuse », son id unique (US #893). La seule mise en scene de
    ; l'epic ou l'ELEVE a la parole : ses deux repliques sont des bulles
    ; StudentSay, attendues par un $TCS_WAIT_CALL comme celles de James.
    If TrickQuestion_IsSkill($iSkillId) Then
        Return TrickQuestion_BuildCutscene($bFlipX)
    EndIf
    ; « Choisir un chouchou » (US #904). Comme « Debout là-dedans ! », James
    ; avance et ne joue aucun geste : toute la mise en scene est du cote de
    ; l'eleve designe.
    If PetSelect_IsSkill($iSkillId) Then
        Return PetSelect_BuildCutscene($bFlipX)
    EndIf
    ; « Sacrifice » (US #908). Deux charges enchainees, la seconde James decolle du
    ; sol, puis il se vide sur l'eleve : aucune reaction du cote de la cible, rien
    ; qu'un offset de rendu sur James.
    If Sacrifice_IsSkill($iSkillId) Then
        Return Sacrifice_BuildCutscene($bFlipX)
    EndIf
    ; « Au tableau ! » (US #912). L'eleve quitte sa place et vient au tableau
    ; pendant que James rejoint le node d'attente : la seule mise en scene ou la
    ; cible se deplace a l'aller comme au retour.
    If ToTheBoard_IsSkill($iSkillId) Then
        Return ToTheBoard_BuildCutscene($bFlipX)
    EndIf
    ; « Travail personnel », son id unique (US #914). Memes steps que « Debout
    ; là-dedans ! » et « Contre attaque » : James avance, se tourne, et aucun geste
    ; n'est joue -- le skill ne se lit que dans l'etat pose sur l'eleve.
    If PersonalWork_IsSkill($iSkillId) Then
        Return PersonalWork_BuildCutscene($bFlipX)
    EndIf
    ; « Un peu de sérieux ! » (US #916) et « Pichenette éducative » (US #918).
    ; La seule mise en scene ou JAMES descend dans la classe : il quitte la ligne
    ; de circulation, prend l'allee libre la plus proche de l'eleve et vient au
    ; niveau de sa rangee. Meme sequence pour les deux skills, seule la teinte de
    ; l'entaille change (rouge / orange, cf. Serious_GetFxColor).
    If Serious_IsSkill($iSkillId) Then
        Return Serious_BuildCutscene($bFlipX)
    EndIf
    ; « Coup de coude », son id unique (US #922), la premiere action de CHOUCHOU
    ; mise en scene. Comme « Debout là-dedans ! », James avance et ne joue aucun
    ; geste : tout tient dans l'entaille jaune posee sur l'eleve a son arrivee.
    If ElbowNudge_IsSkill($iSkillId) Then
        Return ElbowNudge_BuildCutscene($bFlipX)
    EndIf
    ; « Volonté de fer », son id unique (US #924), deuxieme action de CHOUCHOU mise
    ; en scene et premier skill de l'epic a viser JAMES (target_type 'self') : sans
    ; cible eleve $bFlipX vaut 0 et il reste face aux tables. Aucun geste, aucun Fx
    ; -- le soin ne se lit que dans le « +1 » et le son que l'effet joue lui-meme --,
    ; puis il tient sa place le temps que ce « +1 » soit lu.
    If IronWill_IsSkill($iSkillId) Then
        Return IronWill_BuildCutscene($bFlipX)
    EndIf
    ; « Méditation », son id unique (US #928), troisieme action de CHOUCHOU mise en
    ; scene. Memes steps que « Volonté de fer », mais a cible unique : $bFlipX est
    ; calcule et James se tourne vers l'eleve. Aucun geste, aucun Fx -- la meditation
    ; ne se lit que dans l'ennui pose sur l'eleve et dans le « +2 » que le soin joue
    ; lui-meme --, puis il tient sa place le temps que ce « +2 » soit lu.
    If Meditation_IsSkill($iSkillId) Then
        Return Meditation_BuildCutscene($bFlipX)
    EndIf
    ; « Explications », son id unique (US #930), quatrieme action de CHOUCHOU mise
    ; en scene et la seule ou le chouchou AGIT : James se contente de designer
    ; l'eleve vise (Fx_Surprise), c'est le chouchou qui leve la main et explique,
    ; et c'est son explication qui porte l'entaille blanche sur la cible. Le coup
    ; part $EXPLANATIONS_TALK_MS apres le debut de la tirade, sans en attendre la
    ; fin : les derniers « bla » montent par-dessus.
    If Explanations_IsSkill($iSkillId) Then
        Return Explanations_BuildCutscene($bFlipX)
    EndIf
    ; « Valium », son id unique (US #938), cinquieme action de CHOUCHOU mise en
    ; scene. Memes steps que « Méditation », cible unique comprise : $bFlipX est
    ; calcule et James se tourne vers l'eleve. Aucun geste, aucun Fx -- le valium
    ; ne se lit que dans le visage de l'eleve, qui bascule d'un coup en yeux
    ; vitreux et bouche ouverte --, puis il tient sa place le temps qu'il soit lu.
    If Valium_IsSkill($iSkillId) Then
        Return Valium_BuildCutscene($bFlipX)
    EndIf
    ; « Fusil hypodermique », son id unique (US #940), sixieme action de CHOUCHOU
    ; mise en scene, et la premiere ou James SORT UN OBJET : il fouille sa poche
    ; ($JAMES_ANIM_POCKET), se redresse, puis braque le fusil ($JAMES_ANIM_FUSIL,
    ; une pose figee). La classe entiere sursaute en desordre, tete etonnee, et il
    ; tire DEUX fois sur sa cible -- glow au canon, coup de feu, flash, impact, et
    ; un recul cumulatif de l'eleve, resorbe avant qu'il ne reparte.
    If HypoGun_IsSkill($iSkillId) Then
        Return HypoGun_BuildCutscene($bFlipX)
    EndIf
    ; « Sonnerie », son id unique (US #942), septieme action de CHOUCHOU mise en
    ; scene et la premiere de l'epic ou les eleves BATTUS reagissent. James leve le
    ; doigt ($JAMES_ANIM_FINGER, fige sur sa derniere frame) en lancant [T_WakeUp]
    ; et un souffle, puis la sonnerie retentit : voile de flash, trois coups
    ; d'alarme enchaines bout a bout, et toute la classe qui sursaute en desordre.
    ; Cible multiple ('all_students') : $bFlipX vaut 0, il reste face aux tables.
    If Sonnerie_IsSkill($iSkillId) Then
        Return Sonnerie_BuildCutscene($bFlipX)
    EndIf
    ; « Anecdote captivante », son id unique (US #968). La seule mise en scene ou
    ; James CHANGE DE PLACE sous le noir : il lance son anecdote au node ATTACK, la
    ; salle s'eteint, et le fondu retour le revele au videoprojecteur, a l'autre
    ; bout de la classe, en train de la conclure. Le noir ne cache rien -- il
    ; raconte le temps qui a passe.
    If OldStory_IsSkill($iSkillId) Then
        Return OldStory_BuildCutscene($bFlipX)
    EndIf
    ; Onze actions de CHOUCHOU d'un coup (US #954) : Alzheimer (54), Gourdin (55),
    ; Gros cerveau (57), Electrochoc (58), Antiseche (60), Synergie (61),
    ; Chatouilles (62), Réconfort (64), Transfert (66), Même pas drôle (67) et
    ; Chut ! (68). Rien ne les distingue a la mise en scene -- James avance, se
    ; tourne, l'effet tombe, il repart, sans le moindre geste --, elles partagent
    ; donc un seul module au lieu de onze fichiers identiques. Ce test vient en
    ; DERNIER : un skill qui gagnerait plus tard sa propre mise en scene sort de
    ; $g_aPlainCastSkillIds et prend son If plus haut, sans toucher aux autres.
    If PlainCast_IsSkill($iSkillId) Then
        Return PlainCast_BuildCutscene($bFlipX)
    EndIf

    ; Assistant étranger : James lance son incantation (popup asynchrone) une
    ; fois fige sur la derniere frame de FINGER, le temps de l'invocation.
    Local $sSayLine = ""
    If Int($iSkillId) = $SKILL_CAST_FOREIGN_ASSISTANT_ID Then
        $sSayLine = L10n_Get("T_AssistantInvocation")
    EndIf

    If $sSayLine <> "" Then
        Local $aSaySteps[8][$TCS_COLS] = [ _
                [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0], _
                [$TCS_FACE, 0, $bFlipX, 0, 0, 0], _
                [$TCS_ANIM_ONCE, $iAnim, 0, $iFrameMs, 0, $bFlipX], _
                [$TCS_SAY, $sSayLine, $SKILL_CAST_SAY_MS, 1, 0, 0], _
                [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0], _
                [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0], _
                [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0], _
                [$TCS_END, 0, 0, 0, 0, 0] _
                ]
        Return $aSaySteps
    EndIf

    Local $aSteps[7][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0], _
            [$TCS_ANIM_ONCE, $iAnim, 0, $iFrameMs, 0, $bFlipX], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; James se tourne vers l'eleve vise depuis le node ATTACK (pas de cible : il
; garde son orientation par defaut, face a la classe).
Func SkillCast_ShouldFlipTowardStudent($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return 0
    Local $iAttackX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK)
    Return ((Int($g_aStudents[$iStudent][$STUDENT_WORLD_X]) < $iAttackX) ? 1 : 0)
EndFunc

; Step CALL : application reelle de l'effet, une fois James en position et son
; animation d'attaque jouee.
Func SkillCast_ApplyPending($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bSkillCastActive Then Return

    Switch $g_iSkillCastKind
        Case $SKILL_CAST_KIND_PAIR
            Skills_ApplyPairSkillNow($g_iSkillCastSkillIndex, $g_iSkillCastArg1, $g_iSkillCastArg2)

        Case $SKILL_CAST_KIND_PAIR_TABLE
            Skills_ApplyPairTableSkillNow($g_iSkillCastSkillIndex, $g_iSkillCastArg1, $g_iSkillCastArg2)

        Case Else
            If Skills_ApplySkillByIndex($g_iSkillCastSkillIndex, $g_iSkillCastArg1) Then
                Skills_FinalizeAppliedSkillByIndex($g_iSkillCastSkillIndex)
            EndIf
    EndSwitch
EndFunc

; « Changement de place » (US #902) : les deux emplacements s'allument ensemble,
; au moment ou James les designe du doigt -- anneau au sol qui s'ouvre + points
; montants sur chacun, dans la meme frame. Couleur laissee a la SOURCE des
; effets, comme partout ailleurs. Les places sont relevees par l'appelant AVANT
; la mutation, qui ecrase les ROW/COL des eleves deplaces. Ce module heberge
; l'emetteur (et non SkillsLogic.au3, inclus avant Gfx.au3).
Func SkillCast_PlaySwapSeatFx($iRowA, $iColA, $iRowB, $iColB)
    Gfx_PlayAtSeat($TCS_GFX_MOVE_FEEDBACK, $iRowA, $iColA)
    Gfx_PlayAtSeat($TCS_GFX_RISING_DOTS, $iRowA, $iColA)
    Gfx_PlayAtSeat($TCS_GFX_MOVE_FEEDBACK, $iRowB, $iColB)
    Gfx_PlayAtSeat($TCS_GFX_RISING_DOTS, $iRowB, $iColB)
EndFunc

; Step WAIT_CALL : vrai quand plus aucune animation declenchee par le skill
; n'est en cours. Meme jeu de files que le check de fin de mission de main.au3,
; XP comprise : si un eleve est battu, James ne repart qu'apres avoir fini de
; recevoir son XP.
Func SkillCast_ArePostAnimationsDone()
    If UBound($g_aStudentLossIcons) > 0 Then Return False
    If UBound($g_aStudentBoredomShiftIcons) > 0 Then Return False
    If UBound($g_aStudentPendingDefeatBoredomClears) > 0 Then Return False
    If UBound($g_aPendingSequencedAttacks) > 0 Then Return False
    If UBound($g_aStudentGradeFloats) > 0 Then Return False
    If UBound($g_aXpGainVfxEvents) > 0 Then Return False
    ; Particules en vol vers James + anneau d'arrivee : James ne repart qu'une
    ; fois l'XP entierement recue.
    If UBound($g_aXpGainVfxSparks) > 0 Then Return False
    If UBound($g_aXpGainVfxRings) > 0 Then Return False
    ; Invocation d'assistant etranger : James tient sa pose (derniere frame de
    ; FINGER) jusqu'a l'apparition de l'assistant derriere les nuages (#686).
    If ForeignAssistant_IsSummonVfxActive() Then Return False
    ; Deplacement de table (« Déménageur », US #775) : James attend la fin de la
    ; glisse et de la rassise de l'eleve avant de repartir au tableau (le HUD
    ; reste verrouille pendant toute la sequence).
    If MoveTableAnim_IsActive() Then Return False
    ; Attaque « Enseigner » (US #785) : James tient sa pose doigt pointe tant que
    ; les eleves de la table n'ont pas tous joue leur reaction.
    If TeachAttack_IsReactionActive() Then Return False
    ; « Concentration » (US #796) : meme regle, James tient sa pose tant que les
    ; eleves cibles n'ont pas fini leur sequence.
    If Concentration_IsActive() Then Return False
    ; « Rappel a l'ordre » (US #802) : les craies en vol et le hop des eleves
    ; touches.
    If OrderRecall_IsActive() Then Return False
    ; « Interroger » (US #804) : le hop et la reponse de l'eleve interpelle.
    If QuestionAttack_IsActive() Then Return False
    ; « Punition generale » (US #806) : la vague de hops, puis la classe qui ecrit.
    If GeneralPunishment_IsActive() Then Return False
    ; « Coup de pouce » (US #840) : le hop et la tete surprise de l'eleve pousse.
    If HelpingHand_IsActive() Then Return False
    ; « Grand nettoyage » (US #850) : l'averse qui balaye la colonne, eleve par
    ; eleve.
    If BigCleanup_IsActive() Then Return False
    ; « Reflechis un peu ! » (US #862) : le hop, puis l'eleve qui ecrit.
    If Think_IsActive() Then Return False
    ; « Exercice » (US #878) : la vague de hops seulement. L'ecriture qui suit dure
    ; deux tours, elle n'est pas attendue -- James la laisse tourner et repart.
    If Exercise_IsActive() Then Return False
    ; « Explication apaisante » (US #883) : le hop de l'eleve, puis sa tete
    ; surprise -- tenue le temps des etincelles.
    If Soothing_IsActive() Then Return False
    ; « Grand menage » (US #885) : l'averse qui balaye la rangee, eleve par eleve.
    If SpringCleaning_IsActive() Then Return False
    ; « Hypnotisme » (US #891) : le hop de l'eleve, puis sa tete etonnee -- tenue le
    ; temps des bulles.
    If Hypnosis_IsActive() Then Return False
    ; « Question vicieuse » (US #893) : le hop, le tremblement, puis la tete de
    ; l'illumination -- tenue le temps des points et de la fumee.
    If TrickQuestion_IsActive() Then Return False
    ; « Choisir un chouchou » (US #904) : le hop, la charge, puis le temps de
    ; lecture avant l'overlay de deblocage.
    If PetSelect_IsActive() Then Return False
    ; « Un peu de sérieux ! » (US #916) : les entailles de la table, une par
    ; eleve, puis les tetes etonnees -- tenues le temps de la phase HOLD.
    If Serious_IsActive() Then Return False
    Return True
EndFunc

Func SkillCast_OnEnd()
    SkillCast_Reset()
    ; De retour au tableau : Teacher_StopSpecialAnimation retombe sur WRITE.
    Teacher_StopSpecialAnimation()
EndFunc

Func SkillCast_Reset()
    ; Cinematique soldee en cours de route : la reaction des eleves ne doit pas
    ; leur laisser d'expression figee (US #785).
    TeachAttack_ResetReaction()
    Concentration_Reset()
    ; « Hurler le cours » (US #800) : James ne doit pas rester decolle du sol ou
    ; decale de son recul de tir.
    ShoutAttack_Reset()
    ; « Rappel a l'ordre » (US #802) : meme regle pour le recul du tir, et les
    ; eleves ne doivent pas rester en l'air.
    OrderRecall_ResetTeacher()
    OrderRecall_Reset()
    ; « Interroger » (US #804) : l'eleve ne doit pas rester en l'air ni garder la
    ; bouche figee en pleine parole.
    QuestionAttack_Reset()
    ; « Explications » (US #930) : meme regle pour la tirade du chouchou, qui lui
    ; laisserait en plus la main en l'air.
    Explanations_Reset()
    ; « Fusil hypodermique » (US #940) : c'est ICI que la classe recupere ses
    ; visages -- l'US les veut tenus jusqu'a la fin de la sequence, pas jusqu'a la
    ; retombee du hop. La cible retrouve au passage sa place, si le recul n'a pas
    ; eu le temps d'etre resorbe.
    HypoGun_Reset()
    ; « Sonnerie » (US #942) : la classe ne doit pas rester en l'air, et surtout la
    ; sonnerie ne doit pas continuer a retentir sans la mise en scene qui l'a armee.
    Sonnerie_Reset()
    ; « Punition generale » (US #806) : la classe ne doit pas rester figee en pose
    ; d'ecriture.
    GeneralPunishment_Reset()
    ; « Coup de pouce » (US #840) : James ne doit pas rester avec le glow de la
    ; charge, et l'eleve ne doit pas rester en l'air ni garder sa tete surprise.
    HelpingHand_ResetTeacher()
    HelpingHand_Reset()
    ; « Grand nettoyage » (US #850) : la file d'averses vise la colonne de cette
    ; mise en scene, elle ne doit pas continuer a tomber sans elle.
    BigCleanup_Reset()
    ; « Reflechis un peu ! » (US #862) : l'eleve ne doit rester ni en l'air, ni
    ; avec sa tete surprise, ni fige en pose d'ecriture.
    Think_Reset()
    ; « Exercice » (US #878) : les eleves ne doivent pas rester en l'air. Seule la
    ; vague de hops est soldee -- la pose d'ecriture suit l'etat, pas la mise en
    ; scene, et doit survivre a la fin de la cinematique.
    Exercise_Reset()
    ; « Explication apaisante » (US #883) : l'eleve ne doit rester ni en l'air, ni
    ; avec sa tete surprise.
    Soothing_Reset()
    ; « Grand menage » (US #885) : la file d'averses vise la rangee de cette mise
    ; en scene, elle ne doit pas continuer a tomber sans elle.
    SpringCleaning_Reset()
    ; « Hypnotisme » (US #891) : l'eleve ne doit rester ni en l'air ni avec sa tete
    ; etonnee, et James ne doit pas repartir au tableau la veste au vent.
    Hypnosis_Reset()
    ; « Question vicieuse » (US #893) : l'eleve ne doit rester ni decale, ni avec
    ; sa tete de l'illumination.
    TrickQuestion_Reset()
    ; « Choisir un chouchou » (US #904) : l'eleve ne doit rester ni en l'air ni
    ; avec son sourire fige. Soldee ainsi, la sequence n'ouvre PAS l'overlay de
    ; deblocage -- il n'a de sens qu'au bout de la mise en scene complete.
    PetSelect_Reset()
    ; « Sacrifice » (US #908) : James ne doit pas rester decolle du sol.
    Sacrifice_Reset()
    ; « Au tableau ! » (US #912) : l'eleve ne doit pas rester avec sa bouche de
    ; bredouillement. Son marcheur, lui, poursuit sa route (StudentWalk_FinishAll
    ; le rassoit au changement de scene / a la sauvegarde).
    ToTheBoard_Reset()
    ; « Un peu de sérieux ! » (US #916) : la table ne doit pas rester avec sa
    ; bouche O et ses yeux etonnes.
    Serious_Reset()
    $g_bSkillCastActive = False
    $g_iSkillCastSkillIndex = -1
    $g_iSkillCastSkillId = -1
    $g_iSkillCastArg1 = -1
    $g_iSkillCastArg2 = -1
EndFunc
