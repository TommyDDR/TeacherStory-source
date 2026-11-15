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
Global Const $SKILL_CAST_DEFAULT_ANIM = $JAMES_ANIM_BACK_TALK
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
        [$SKILL_CAST_FOREIGN_ASSISTANT_ID, $JAMES_ANIM_BACK_FINGER_COOL, 90], _ ; Assistant étranger
        [$SKILL_CAST_SWAP_STUDENTS_ID, $JAMES_ANIM_BACK_FINGER_COOL, 90] _      ; Changement de place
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
    ; le module proprietaire de cet id construit ses propres steps. La table id ->
    ; proprietaire est alimentee par SkillAnim_RegisterAll() depuis les tableaux
    ; $g_aXSkillIds ; ajouter une mise en scene, c'est y ajouter une ligne.
    Local $sOwner = SkillAnim_FindOwner($iSkillId)
    If $sOwner <> "" Then
        Return Call($sOwner & "_BuildCutscene", $bFlipX)
    EndIf

    ; « Choisir un chouchou » (US #904) : le seul module qui ne reconnait pas
    ; son skill a un id mais a sa cle logique ('select_favorite'), d'ou ce test
    ; hors table. James avance et ne joue aucun geste : toute la mise en scene
    ; est du cote de l'eleve designe.
    If PetSelect_IsSkill($iSkillId) Then
        Return PetSelect_BuildCutscene($bFlipX)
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
    ; Mises en scene de skill (epic ouvert par l'US #785) : James tient sa pose
    ; tant qu'un module a un eleve en l'air, une tete figee ou une file en cours.
    ; Le registre les tient tous ($SKILLMOD_BUSY, cf. SkillAnimKit.au3).
    If Not SkillAnim_AreAllIdle() Then Return False
    Return True
EndFunc

Func SkillCast_OnEnd()
    SkillCast_Reset()
    ; De retour au tableau : Teacher_StopSpecialAnimation retombe sur WRITE.
    Teacher_StopSpecialAnimation()
EndFunc

Func SkillCast_Reset()
    ; Cinematique soldee en cours de route : aucune mise en scene ne doit laisser
    ; d'eleve en l'air, de tete figee, de file d'effets en train de tomber ni de
    ; son en train de sonner, et James doit se retrouver d'aplomb au sol. Le
    ; registre porte les resets de tous les modules ($SKILLMOD_RESET, et
    ; $SKILLMOD_RESET_TEACHER pour ceux qui deplacent aussi James).
    SkillAnim_ResetAll()
    $g_bSkillCastActive = False
    $g_iSkillCastSkillIndex = -1
    $g_iSkillCastSkillId = -1
    $g_iSkillCastArg1 = -1
    $g_iSkillCastArg2 = -1
EndFunc
