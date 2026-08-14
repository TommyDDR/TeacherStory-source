#include-once

; Mise en scene du skill « Au tableau ! » (ids $g_aToTheBoardSkillIds, US #912).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Sacrifice » (#908), dont ce module reprend la structure : une cinematique
; branchee sur le pipeline SkillCast d'un cote, une machine a etats avancee par
; frame de l'autre.
;
; C'est la premiere mise en scene ou l'eleve QUITTE sa place : James l'appelle
; au tableau, il traverse la classe, bafouille, prend l'illumination, puis
; retourne s'asseoir.
;
;   1. James marche jusqu'au node ATTACK et pointe du doigt ($JAMES_ANIM_FINGER,
;      ses 3 frames, figee sur la derniere).
;
;   2. Il lance [T_ToTheBoard] (dont le ::name:: est le PRENOM de l'eleve vise)
;      en asynchrone.
;
;   3. James rejoint le node WAIT_STUDENT et, AU MEME MOMENT, l'eleve quitte sa
;      chaise et marche jusqu'au node BACKBOARD. Le step MOVE_NODE de James etant
;      bloquant, les deux trajets se jouent en parallele ; l'eleve, lui, marche
;      hors cinematique (StudentWalk_Update), on attend son arrivee ensuite.
;      Arrive, James prend sa pose de tableau : $JAMES_ANIM_BACKBOARD, frames 0 a
;      $TO_THE_BOARD_BACKBOARD_FRAME_LAST, figee sur la derniere, en REGARDANT A
;      DROITE (le sprite non retourne, cf. $TO_THE_BOARD_LOOK_RIGHT).
;
;   4. Plante au tableau, l'eleve bredouille : sa bouche alterne
;      $STUDENT_MOUTH_SOURIRE / $STUDENT_MOUTH_OOH, $TO_THE_BOARD_MOUTH_STEPS
;      fois, toutes les $TO_THE_BOARD_MOUTH_MS.
;
;   5. Fx_Illuminate sur l'eleve, bouche ouverte, et perte des points DANS LA
;      MEME FRAME. C'est la seule mise en scene de l'epic qui deroge a la regle
;      generale du delai $ATTACK_FX_TO_LOSS_MS : l'US demande explicitement que
;      l'illumination et les degats tombent ensemble, au tableau.
;
;   6. L'eleve repart s'asseoir. AU MOMENT DE SON DEPART James lance [T_AllRight],
;      attend $TO_THE_BOARD_AFTER_SAY_MS puis regagne le tableau -- les deux
;      marchent donc en parallele, comme a l'aller.
;
;   7. La cinematique ne rend la main qu'une fois l'eleve RASSIS : le tour ne
;      doit pas enchainer sur les attaques des eleves pendant qu'il traverse
;      encore la classe.
;
; Skill a cible unique (target_type 'student') : la sequence ne suit qu'un eleve,
; celui que le joueur a clique. Ses effets (ennui remis a 0 puis perte de savoir)
; restent entierement data-driven, appliques par SkillCast_ApplyPending.

;--- Constantes -------------------------------------------------------------

; $g_aToTheBoardSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; ToTheBoard_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $TO_THE_BOARD_FRAME_MS = 90

; Le doigt pointe : les 3 frames de $JAMES_ANIM_FINGER, figee sur la derniere.
Global Const $TO_THE_BOARD_FINGER_FRAME_FIRST = 0
Global Const $TO_THE_BOARD_FINGER_FRAME_LAST = 2

; La pose de tableau : les 4 premieres frames de $JAMES_ANIM_BACKBOARD (8 au
; total), figee sur la 4eme -- soit l'indice 3 en base 0.
Global Const $TO_THE_BOARD_BACKBOARD_FRAME_FIRST = 0
Global Const $TO_THE_BOARD_BACKBOARD_FRAME_LAST = 3

; flip_x des poses : le sprite non retourne regarde vers la DROITE (meme
; convention que « Documentaire »). James attend l'eleve tourne vers la classe.
Global Const $TO_THE_BOARD_LOOK_RIGHT = 0

; Repliques lancees en asynchrone : elles restent affichees par-dessus la suite.
Global Const $TO_THE_BOARD_SAY_MS = 2000
; Temps que James laisse passer apres [T_AllRight] avant de regagner le tableau.
Global Const $TO_THE_BOARD_AFTER_SAY_MS = 500

; L'eleve bredouille au tableau : nombre de bascules de bouche et cadence. La
; premiere expression est le sourire, on termine donc sur $STUDENT_MOUTH_OOH.
Global Const $TO_THE_BOARD_MOUTH_STEPS = 6
Global Const $TO_THE_BOARD_MOUTH_MS = 100
Global Const $TO_THE_BOARD_TALK_MS = $TO_THE_BOARD_MOUTH_STEPS * $TO_THE_BOARD_MOUTH_MS

Global Enum _
        $TO_THE_BOARD_PHASE_IDLE = 0, _
        $TO_THE_BOARD_PHASE_TALK

;--- Etat -------------------------------------------------------------------

; L'eleve appele au tableau, la phase de sa reaction et son horloge.
Global $g_iToTheBoardPhase = $TO_THE_BOARD_PHASE_IDLE
Global $g_fToTheBoardPhaseMs = 0
Global $g_iToTheBoardStudent = -1

; L'eleve en train de regagner sa chaise. Suivi a part de $g_iToTheBoardStudent :
; la reaction est soldee des le depart du retour, mais la cinematique doit encore
; attendre qu'il soit rassis avant de rendre la main au tour (sinon les attaques
; des eleves s'enchainent pendant qu'il marche encore).
Global $g_iToTheBoardReturningStudent = -1

;--- Cinematique de James ---------------------------------------------------

Func ToTheBoard_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aToTheBoardSkillIds) - 1
        If Int($g_aToTheBoardSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique -- a ceci pres que l'application
; de l'effet suit immediatement l'illumination, sans le delai habituel.
Func ToTheBoard_BuildCutscene($bFlipX)
    ; [T_ToTheBoard] porte le PRENOM de l'eleve vise. Sans cible resolvable (ce
    ; que SkillCast n'interdit pas), la replique tombe sur un nom vide plutot que
    ; de faire echouer la mise en scene.
    Local $sCallLine = L10n_Get("T_ToTheBoard", __L10n_P("name", ToTheBoard_GetTargetName($g_iSkillCastArg1)))

    Local $aSteps[19][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FINGER, $TO_THE_BOARD_FINGER_FRAME_FIRST, $TO_THE_BOARD_FINGER_FRAME_LAST, _
                    $TO_THE_BOARD_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_SAY, $sCallLine, $TO_THE_BOARD_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_CALL, "ToTheBoard_OnCallStudent", 0, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_WAIT_STUDENT, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_BACKBOARD, $TO_THE_BOARD_BACKBOARD_FRAME_FIRST, $TO_THE_BOARD_BACKBOARD_FRAME_LAST, _
                    $TO_THE_BOARD_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $TO_THE_BOARD_LOOK_RIGHT], _
            [$TCS_WAIT_CALL, "ToTheBoard_IsStudentAtBoard", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ToTheBoard_OnTalkStart", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "ToTheBoard_IsTalkDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ToTheBoard_OnIlluminate", 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ToTheBoard_OnStudentReturn", 0, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_AllRight"), $TO_THE_BOARD_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_WAIT, $TO_THE_BOARD_AFTER_SAY_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "ToTheBoard_IsReturnDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Prenom de l'eleve vise, tel que l'attend le ::name:: de [T_ToTheBoard].
Func ToTheBoard_GetTargetName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return ""
    Return Render_GetStudentFirstName($iStudent)
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; L'eleve est appele : il quitte sa chaise et part vers le tableau. Il marche
; pendant que James rejoint son propre node (step MOVE_NODE suivant).
Func ToTheBoard_OnCallStudent($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ToTheBoard_Reset()
    If Not Scene_IsSchool() Then Return

    Local $iStudent = Int($g_iSkillCastArg1)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iToTheBoardStudent = $iStudent
    ; Cible dans le prolongement de la grille de tables : l'eleve doit passer par
    ; une allee libre pour descendre vers le tableau (cf. $bTargetInGrid).
    StudentWalk_StartWalkToNode($iStudent, $SCHOOL_PATH_NODE_BACKBOARD, $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL, True)
    ; Aucun marcheur cree (cas de repli de StudentWalk_StartWalkToNode) : on
    ; lache la cible tout de suite, sinon l'attente de son arrivee au tableau
    ; brulerait tout son timeout pour rien.
    If StudentWalk_FindWalkerIndex($iStudent) < 0 Then
        $g_iToTheBoardStudent = -1
    EndIf
EndFunc

; True des que l'eleve est plante au tableau : le marcheur bascule debout a
; l'arrivee ($STUDENT_EXIT_MODE_STAND_ON_ARRIVAL). Sans cible valide la
; sequence ne doit pas rester bloquee sur son timeout : on passe tout de suite.
Func ToTheBoard_IsStudentAtBoard()
    If $g_iToTheBoardStudent < 0 Then Return True
    Return StudentWalk_IsStanding($g_iToTheBoardStudent)
EndFunc

; Il bredouille : la phase de bouche demarre.
Func ToTheBoard_OnTalkStart($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iToTheBoardStudent < 0 Then Return
    $g_iToTheBoardPhase = $TO_THE_BOARD_PHASE_TALK
    $g_fToTheBoardPhaseMs = 0
    ToTheBoard_UpdateMouth()
EndFunc

Func ToTheBoard_IsTalkDone()
    Return ($g_iToTheBoardPhase = $TO_THE_BOARD_PHASE_IDLE)
EndFunc

; L'illumination, bouche ouverte. Le step suivant (SkillCast_ApplyPending) est
; instantane : il est draine dans la MEME frame, les degats tombent donc avec
; l'effet (derogation assumee a $ATTACK_FX_TO_LOSS_MS, cf. en-tete).
Func ToTheBoard_OnIlluminate($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iToTheBoardStudent < 0 Then Return
    Student_SetExpression($g_iToTheBoardStudent, $STUDENT_MOUTH_OUVERTE, -1, -1)
    Gfx_PlayAtStudent($TCS_GFX_ILLUMINATE, $g_iToTheBoardStudent)
EndFunc

; Retour a sa place : il reprend son visage normal et remarche jusqu'a sa
; chaise (rassise automatique a l'arrivee). Meme trajet que l'eleve en retard
; qui rejoint sa place depuis l'avant de la classe -- on reutilise le sien
; plutot que d'en ecrire un second.
Func ToTheBoard_OnStudentReturn($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = $g_iToTheBoardStudent
    ToTheBoard_Reset()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    If Not LateStudent_StartSeatWalk($iStudent) Then
        ; Trajet incalculable (place perdue, hors classe) : rassise seche.
        StudentWalk_SeatStudent($iStudent)
        Return
    EndIf
    $g_iToTheBoardReturningStudent = $iStudent
EndFunc

; True tant que l'eleve appele marche vers sa chaise : son marcheur vit jusqu'au
; bout du trajet (mode NONE), il est retire a la rassise. Predicat du dernier
; WAIT_CALL de la cinematique -- il ne doit donc PAS dependre de l'etat de la
; cinematique elle-meme, sous peine de ne jamais etre satisfait.
Func ToTheBoard_IsWalkingBack()
    If $g_iToTheBoardReturningStudent < 0 Then Return False
    Return (StudentWalk_FindWalkerIndex($g_iToTheBoardReturningStudent) >= 0)
EndFunc

Func ToTheBoard_IsReturnDone()
    Return (Not ToTheBoard_IsWalkingBack())
EndFunc

; Verrou de la riposte des eleves (StudentAttacks_HasPendingAnimations). Il
; couvre la mise en scene ENTIERE, pas seulement le trajet de retour : dans
; Game_Update, Teacher_Update (donc la cinematique) passe AVANT
; Student_UpdateLossIcons, qui passe lui-meme avant
; StudentAttacks_DispatchPendingTurn. La frame ou la derniere icone de perte
; expire, le dispatch la voit vide alors que la cinematique ne le saura qu'a la
; frame suivante -- la riposte se glissait dans cet interstice, avant meme que
; l'eleve ne se soit mis en route.
Func ToTheBoard_IsReturnPending()
    If SkillCast_IsActive() And ToTheBoard_IsSkill($g_iSkillCastSkillId) Then Return True
    Return ToTheBoard_IsWalkingBack()
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

Func ToTheBoard_IsActive()
    Return ($g_iToTheBoardPhase <> $TO_THE_BOARD_PHASE_IDLE)
EndFunc

Func ToTheBoard_Update()
    If $g_iToTheBoardPhase = $TO_THE_BOARD_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        ToTheBoard_Reset()
        Return
    EndIf

    $g_fToTheBoardPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fToTheBoardPhaseMs >= $TO_THE_BOARD_TALK_MS Then
        ; Fin du bredouillement : la bouche est rendue au jeu, l'illumination
        ; qui suit lui reposera sa bouche ouverte.
        If $g_iToTheBoardStudent >= 0 And $g_iToTheBoardStudent < UBound($g_aStudents) Then
            Student_ClearExpression($g_iToTheBoardStudent)
        EndIf
        $g_iToTheBoardPhase = $TO_THE_BOARD_PHASE_IDLE
        $g_fToTheBoardPhaseMs = 0
        Return
    EndIf

    ToTheBoard_UpdateMouth()
EndFunc

; La bouche bascule entre les deux expressions toutes les
; $TO_THE_BOARD_MOUTH_MS, en commencant par le sourire. Les yeux et les bras
; sont laisses au jeu (-1) : le seul detournement est celui de la bouche.
Func ToTheBoard_UpdateMouth()
    If $g_iToTheBoardStudent < 0 Or $g_iToTheBoardStudent >= UBound($g_aStudents) Then Return

    Local $iMouth = $STUDENT_MOUTH_SOURIRE
    If Mod(Int($g_fToTheBoardPhaseMs / $TO_THE_BOARD_MOUTH_MS), 2) = 1 Then
        $iMouth = $STUDENT_MOUTH_OOH
    EndIf
    Student_SetExpression($g_iToTheBoardStudent, $iMouth, -1, -1)
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas une bouche
; figee. L'eleve, lui, n'est PAS rassis ici -- son marcheur vit sa vie et
; StudentWalk_FinishAll le remet a sa place au changement de scene / a la
; sauvegarde.
Func ToTheBoard_Reset()
    If $g_iToTheBoardStudent >= 0 And $g_iToTheBoardStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iToTheBoardStudent)
    EndIf

    $g_iToTheBoardStudent = -1
    $g_iToTheBoardPhase = $TO_THE_BOARD_PHASE_IDLE
    $g_fToTheBoardPhaseMs = 0
    ; Le suivi du retour est solde ici aussi : la marche, elle, continue toute
    ; seule (StudentWalk_Update la menera jusqu'a la chaise).
    $g_iToTheBoardReturningStudent = -1
EndFunc

; Nouveau cours : la reaction vise l'ancienne classe, on la jette sans jouer.
Func ToTheBoard_ResetForNewCourse()
    ToTheBoard_Reset()
EndFunc
