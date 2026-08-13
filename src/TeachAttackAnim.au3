#include-once

; Mise en scene des attaques « Enseigner » (US #785), « Pointe de sagesse »
; (US #798) et « Apprentissage avancé » (US #866), qui la partagent a
; l'identique. Premiere US de l'epic « animations des attaques de James ».
;
; Les trois skills sont listes dans $g_aTeachAttackSkillIds. Ils ne different que
; par deux choses, toutes deux deduites du skill joue :
;
;   - leur portee -- « Enseigner » et « Apprentissage avancé » visent une table,
;     « Pointe de sagesse » un seul eleve -- et la file de reaction s'y adapte
;     seule, en lisant le target_type du skill (cf. TeachAttack_StartReaction) ;
;   - leur teinte -- les deux premiers jouent les couleurs source des effets,
;     « Apprentissage avancé » les passe au rouge (cf. TeachAttack_GetFxColor).
;
; Deux moities independantes :
;
;   1. La cinematique de James (TeachAttack_BuildCutscene), branchee sur le
;      pipeline generique SkillCast : marche jusqu'au node ATTACK, rafale de
;      trois « bla » flottants au-dessus de sa tete (asynchrone), boucle de
;      bla-bla (frames 2-3 de $JAMES_ANIM_TALK, deux fois), doigt pointe
;      ($JAMES_ANIM_FINGER) puis eclair de lumiere au bout de la main.
;
;   2. La reaction des eleves vises, armee
;      $TEACH_ATTACK_PALM_TO_SLICES_MS ms plus tard (le temps de vol de la
;      lumiere) et jouee un eleve apres l'autre par la machine a etats ci-dessous
;      (avancee par frame, comme MoveTableAnim) : yeux etonnes + bouche OH, petit
;      hop de $TEACH_REACT_HOP_PX px vers le haut, et un eventail de traits
;      (Fx_Slices) sur l'eleve. La bouche revient a la normale a la fin du hop de
;      CHAQUE eleve ; les yeux etonnes, eux, tiennent jusqu'a la fin de la
;      sequence complete ($TEACH_REACT_EYES_HOLD_MS apres le dernier eleve) --
;      sans quoi rien ne les remettrait jamais.
;
; Les degats, eux, restent appliques par SkillCast_ApplyPending, mais PAS en meme
; temps que les Fx : la cinematique attend que TOUS les eleves vises aient recu leur
; eventail (TeachAttack_AreFxDone) puis laisse passer $ATTACK_FX_TO_LOSS_MS avant
; de lancer le flux de perte habituel. Trois eleves touches = les trois
; eventails, puis les trois pertes de vie. James ne repart au tableau qu'une fois
; tout fini (SkillCast_ArePostAnimationsDone).
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps de la sequence (meme echappatoire que
; « Déménageur » US #775, cf. Render_DrawTableGroup) et n'est applique qu'aux
; couches de l'eleve : chaise, plateau et sac ne bougent pas.

;--- Constantes -------------------------------------------------------------

; $TEACH_SKILL_ID, $WISDOM_SKILL_ID et $g_aTeachAttackSkillIds sont declares
; dans la section d'en-tete de main.au3 : SkillCast.au3, inclus avant ce module,
; y fait reference pour aiguiller vers TeachAttack_BuildCutscene.

; Duree d'une frame des deux animations de James, alignee sur le reste de la
; table $g_aSkillCastAnims.
Global Const $TEACH_ATTACK_FRAME_MS = 90

; Bla-bla : sous-plage bouclee de $JAMES_ANIM_TALK (5 frames au total depuis
; l'US #883, la plage 2-3 reste inchangee) et
; nombre de passages.
Global Const $TEACH_ATTACK_TALK_FRAME_FIRST = 2
Global Const $TEACH_ATTACK_TALK_FRAME_LAST = 3
Global Const $TEACH_ATTACK_TALK_LOOPS = 2

; Rafale de « bla » flottants au-dessus de James, semee au node ATTACK. Meme
; habillage et meme calage que le « bla » de « leve la main » (RaiseHand), qui
; part du meme node : l'offset Y est compte depuis les PIEDS de James.
Global Const $TEACH_ATTACK_TAP_TEXT_COUNT = 3
Global Const $TEACH_ATTACK_TAP_TEXT_SCATTER = 5
Global Const $TEACH_ATTACK_TAP_TEXT_RGB = 0xFFFFFF
Global Const $TEACH_ATTACK_TAP_TEXT_OFFSET_X = 0
Global Const $TEACH_ATTACK_TAP_TEXT_OFFSET_Y = -34

; $TCS_GFX_PALM_LIGHT n'a pas d'offset a lui : l'emetteur attend la TETE du prof
; et pose lui-meme le decalage vers la main tendue ($CFG_PALMLIGHT_OFFSET_X/_Y,
; cf. Fx_PalmLight). Il n'y a donc que le miroir a gerer ici.

; Temps de vol de la lumiere : delai entre l'eclair a la main de James et le
; premier eventail de traits sur un eleve. James tient sa pose pendant.
Global Const $TEACH_ATTACK_PALM_TO_SLICES_MS = 250

; Teinte des deux effets de la sequence, par skill. Le moteur de particules ne
; prend pas d'ARGB libre mais un index de sa palette : $FX_COL_DOTSEXPL est son
; entree ROUGE (0xFF0000 pile, la couleur source de dotsExplosion), la plus
; proche du rouge demande pour « Apprentissage avancé ». $PAL_SOURCE laisse
; « Enseigner » et « Pointe de sagesse » sur les couleurs source des emetteurs
; (l'orange 0xFFAC00 de palmLight et de slices), les seules fideles au SWF.
Global Const $ADVANCED_LEARNING_FX_COLOR = $FX_COL_DOTSEXPL

; Le coup part (lumiere a la main) et le coup porte (entailles sur un eleve) :
; un son par effet, joue avec lui.
Global Const $TEACH_ATTACK_PALM_SFX = "assets/sounds/sfx/81__SFX_teacherAttack04.wav"
Global Const $TEACH_ATTACK_SLICES_SFX = "assets/sounds/sfx/77__SFX_bigHit02.wav"

; Hop de l'eleve : hauteur en px monde et duree d'un aller-retour complet
; (courbe sinus, pic a mi-parcours).
Global Const $TEACH_REACT_HOP_PX = 2
Global Const $TEACH_REACT_HOP_MS = 220
; Silence entre deux eleves.
Global Const $TEACH_REACT_GAP_MS = 120
; Duree pendant laquelle les yeux etonnes tiennent une fois le dernier eleve
; retombe, avant remise a zero de toutes les expressions.
Global Const $TEACH_REACT_EYES_HOLD_MS = 600

Global Enum _
        $TEACH_REACT_PHASE_IDLE = 0, _
        $TEACH_REACT_PHASE_HOP, _
        $TEACH_REACT_PHASE_GAP, _
        $TEACH_REACT_PHASE_HOLD

;--- Etat -------------------------------------------------------------------

Global $g_iTeachReactPhase = $TEACH_REACT_PHASE_IDLE
Global $g_fTeachReactPhaseMs = 0
; File des eleves vises, dans l'ordre geometrique, et index de celui qui joue sa
; reaction.
Global $g_aTeachReactStudents[0]
Global $g_iTeachReactCursor = -1
; Teinte des eventails de traits, resolue une fois a l'armement de la file : la
; reaction court sur plusieurs secondes et ne doit pas dependre de l'etat du
; pipeline de cast au moment ou chaque eleve joue son tour.
Global $g_iTeachReactFxColor = $PAL_SOURCE

;--- Cinematique de James ---------------------------------------------------

; Vrai pour les skills qui jouent cette mise en scene (« Enseigner », « Pointe
; de sagesse »).
Func TeachAttack_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aTeachAttackSkillIds) - 1
        If Int($g_aTeachAttackSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Teinte a imposer aux effets de la sequence pour ce skill : le rouge de la
; palette pour « Apprentissage avancé », $PAL_SOURCE (chaque effet garde SA
; couleur) pour les deux autres.
Func TeachAttack_GetFxColor($iSkillId)
    If Int($iSkillId) = $ADVANCED_LEARNING_SKILL_ID Then Return $ADVANCED_LEARNING_FX_COLOR
    Return $PAL_SOURCE
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au
; tableau) sont les memes que la cinematique generique.
Func TeachAttack_BuildCutscene($bFlipX)
    Local $aSteps[14][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_TAP_TEXT, L10n_Get("T_Speach"), $TEACH_ATTACK_TAP_TEXT_RGB, $SCHOOL_PATH_NODE_ATTACK, _
                    $TEACH_ATTACK_TAP_TEXT_OFFSET_X, $TEACH_ATTACK_TAP_TEXT_OFFSET_Y, _
                    $TEACH_ATTACK_TAP_TEXT_COUNT, $TEACH_ATTACK_TAP_TEXT_SCATTER], _
            [$TCS_ANIM_LOOP, $JAMES_ANIM_TALK, $TEACH_ATTACK_TALK_FRAME_FIRST, $TEACH_ATTACK_TALK_FRAME_LAST, _
                    $TEACH_ATTACK_FRAME_MS, $TEACH_ATTACK_TALK_LOOPS, "", ""], _
            [$TCS_ANIM_ONCE, $JAMES_ANIM_FINGER, 0, $TEACH_ATTACK_FRAME_MS, 0, $bFlipX, 0, 0], _
            [$TCS_CALL, "TeachAttack_OnPalmLight", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $TEACH_ATTACK_PALM_TO_SLICES_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "TeachAttack_OnStudentsReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "TeachAttack_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les deux points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces deux fonctions les portent meme si elles n'en lisent aucun.

; Lumiere au bout de la main tendue.
Func TeachAttack_OnPalmLight($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TeachAttack_PlayPalmLight()
EndFunc

; Un $TCS_WAIT plus tard : les eleves vises reagissent, un apres l'autre. James,
; lui, tient sa pose (derniere frame de FINGER, figee) jusqu'au bout. Les degats
; ne partent qu'une fois TOUS les eventails joues, $ATTACK_FX_TO_LOSS_MS plus
; tard (steps suivants).
Func TeachAttack_OnStudentsReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TeachAttack_StartReaction($g_iSkillCastSkillId, $g_iSkillCastArg1)
EndFunc

; L'emetteur decale la tete de +$CFG_PALMLIGHT_OFFSET_X vers la droite pour
; tomber sur la main tendue. James retourne tend la main de l'AUTRE cote : on
; recule alors l'ancre de deux fois cet offset pour que le decalage interne la
; ramene a la meme distance, a gauche de sa tete.
Func TeachAttack_PlayPalmLight()
    Local $iHeadX = 0
    Local $iHeadY = 0
    Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY)
    If $g_tScene[$SCENE_PROF_FLIP_X] Then
        $iHeadX -= (2 * $CFG_PALMLIGHT_OFFSET_X)
    EndIf

    Gfx_PlayAtWorld($TCS_GFX_PALM_LIGHT, $iHeadX, $iHeadY, 0, TeachAttack_GetFxColor($g_iSkillCastSkillId))
    Sound_PlaySfx($TEACH_ATTACK_PALM_SFX)
EndFunc

;--- Reaction des eleves ----------------------------------------------------

Func TeachAttack_IsReactionActive()
    Return ($g_iTeachReactPhase <> $TEACH_REACT_PHASE_IDLE)
EndFunc

; Step WAIT_CALL : vrai quand TOUS les eleves vises ont recu leur eventail
; de traits. C'est ce qui separe les deux moities de la sequence -- les Fx
; d'abord, tous, puis $ATTACK_FX_TO_LOSS_MS plus tard le flux de perte habituel.
; La phase HOLD (les yeux etonnes qui tiennent) court en parallele de la perte
; de points : elle n'a plus de Fx a jouer.
Func TeachAttack_AreFxDone()
    Return ($g_iTeachReactPhase = $TEACH_REACT_PHASE_HOLD Or $g_iTeachReactPhase = $TEACH_REACT_PHASE_IDLE)
EndFunc

; Arme la file. Elle rejoue EXACTEMENT la resolution de cibles du pipeline de
; degats : la portee vient du target_type du skill -- tout le groupe de tables
; contigu (Skills_GetContiguousTableStudents) pour « Enseigner », le seul eleve
; clique pour « Pointe de sagesse » --, puis meme ordonnancement
; (Skills_OrderSequencedTargets : l'eleve vise d'abord, le reste de la table
; ensuite dans l'ordre geometrique ; sans effet sur une cible unique). Les
; entailles tombent donc dans l'ordre ou les points seront perdus, et non dans un
; ordre a part. Sans cible valide la sequence ne demarre pas -- les degats, eux,
; restent appliques.
Func TeachAttack_StartReaction($iSkillId, $iTargetStudent)
    TeachAttack_ResetReaction()
    If Not Scene_IsSchool() Then Return

    Local $aStudents[0]
    If Skills_IsTableTargetRequired($iSkillId) Then
        If Not Skills_GetContiguousTableStudents($iTargetStudent, $aStudents) Then Return
    Else
        If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then Return
        ReDim $aStudents[1]
        $aStudents[0] = Int($iTargetStudent)
    EndIf
    If UBound($aStudents) = 0 Then Return
    Skills_OrderSequencedTargets($iSkillId, $iTargetStudent, $aStudents)

    $g_aTeachReactStudents = $aStudents
    $g_iTeachReactCursor = -1
    $g_iTeachReactFxColor = TeachAttack_GetFxColor($iSkillId)
    TeachAttack_BeginNextStudent()
EndFunc

Func TeachAttack_Update()
    If $g_iTeachReactPhase = $TEACH_REACT_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        TeachAttack_ResetReaction()
        Return
    EndIf

    $g_fTeachReactPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iTeachReactPhase
        Case $TEACH_REACT_PHASE_HOP
            If $g_fTeachReactPhaseMs < $TEACH_REACT_HOP_MS Then Return
            ; Retombe : la bouche redevient normale, les yeux restent etonnes.
            TeachAttack_RestoreMouth(TeachAttack_GetCurrentStudent())
            ; Dernier eleve : pas de silence de fin. Il retarderait pour rien les
            ; degats, qui attendent la fin des Fx (TeachAttack_AreFxDone).
            If TeachAttack_FindNextStudentIndex() < 0 Then
                $g_iTeachReactPhase = $TEACH_REACT_PHASE_HOLD
            Else
                $g_iTeachReactPhase = $TEACH_REACT_PHASE_GAP
            EndIf
            $g_fTeachReactPhaseMs = 0

        Case $TEACH_REACT_PHASE_GAP
            If $g_fTeachReactPhaseMs < $TEACH_REACT_GAP_MS Then Return
            If Not TeachAttack_BeginNextStudent() Then
                $g_iTeachReactPhase = $TEACH_REACT_PHASE_HOLD
                $g_fTeachReactPhaseMs = 0
            EndIf

        Case $TEACH_REACT_PHASE_HOLD
            If $g_fTeachReactPhaseMs < $TEACH_REACT_EYES_HOLD_MS Then Return
            TeachAttack_ResetReaction()
    EndSwitch
EndFunc

; Index de file du prochain eleve capable de jouer sa reaction, -1 si la file est
; epuisee. Un eleve peut avoir quitte la classe (exclusion, toilettes) entre
; l'armement de la file et son tour : il est saute.
Func TeachAttack_FindNextStudentIndex()
    For $i = $g_iTeachReactCursor + 1 To UBound($g_aTeachReactStudents) - 1
        Local $iStudent = Int($g_aTeachReactStudents[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) And $g_aStudents[$iStudent][$STUDENT_SEATED] Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Passe a l'eleve suivant de la file. False quand elle est epuisee.
Func TeachAttack_BeginNextStudent()
    Local $iNext = TeachAttack_FindNextStudentIndex()
    If $iNext < 0 Then
        $g_iTeachReactCursor = UBound($g_aTeachReactStudents)
        Return False
    EndIf

    $g_iTeachReactCursor = $iNext
    Local $iStudent = Int($g_aTeachReactStudents[$iNext])
    Student_SetExpression($iStudent, $STUDENT_MOUTH_OH, $STUDENT_EYES_ETONNE, -1)
    Gfx_PlayAtStudent($TCS_GFX_SLICES, $iStudent, 0, 0, 0, $g_iTeachReactFxColor)
    Sound_PlaySfx($TEACH_ATTACK_SLICES_SFX)
    $g_iTeachReactPhase = $TEACH_REACT_PHASE_HOP
    $g_fTeachReactPhaseMs = 0
    Return True
EndFunc

Func TeachAttack_GetCurrentStudent()
    If $g_iTeachReactCursor < 0 Or $g_iTeachReactCursor >= UBound($g_aTeachReactStudents) Then Return -1
    Return Int($g_aTeachReactStudents[$g_iTeachReactCursor])
EndFunc

; Bouche rendue a l'etat de jeu, yeux etonnes conserves.
Func TeachAttack_RestoreMouth($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    Student_SetExpression($iStudent, -1, $STUDENT_EYES_ETONNE, -1)
EndFunc

Func TeachAttack_ResetReaction()
    For $i = 0 To UBound($g_aTeachReactStudents) - 1
        Local $iStudent = Int($g_aTeachReactStudents[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
            Student_ClearExpression($iStudent)
        EndIf
    Next

    ReDim $g_aTeachReactStudents[0]
    $g_iTeachReactCursor = -1
    $g_iTeachReactFxColor = $PAL_SOURCE
    $g_iTeachReactPhase = $TEACH_REACT_PHASE_IDLE
    $g_fTeachReactPhaseMs = 0
EndFunc

; Nouveau cours : la file vise l'ancienne classe, on la jette sans jouer.
Func TeachAttack_ResetForNewCourse()
    TeachAttack_ResetReaction()
EndFunc

;--- Rendu du hop -----------------------------------------------------------

; True tant que la table porte l'eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps du hop seulement.
Func TeachAttack_IsHoppingTable($iTableIndex)
    If $g_iTeachReactPhase <> $TEACH_REACT_PHASE_HOP Then Return False
    If $iTableIndex < 0 Then Return False
    Return ($iTableIndex = TeachAttack_GetHoppingTableIndex())
EndFunc

Func TeachAttack_GetHoppingTableIndex()
    Local $iStudent = TeachAttack_GetCurrentStudent()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return -1
    Return Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), Int($g_aStudents[$iStudent][$STUDENT_COL]))
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de
; cette table (0 quand elle ne saute pas). Arrondi signe : Int() tronque vers
; zero et ecraserait la moitie basse de la courbe (cf. issue #591).
Func TeachAttack_GetTableHopOffsetY($iTableIndex)
    If Not TeachAttack_IsHoppingTable($iTableIndex) Then Return 0

    Local $fProgress = $g_fTeachReactPhaseMs / $TEACH_REACT_HOP_MS
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf

    Local $fScaled = -$TEACH_REACT_HOP_PX * Sin(3.14159265 * $fProgress) * $WORLD_RENDER_SCALE
    If $fScaled >= 0 Then Return Int($fScaled + 0.5)
    Return -Int(-$fScaled + 0.5)
EndFunc
