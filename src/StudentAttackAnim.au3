#include-once
#include "StudentAnimTimeline.au3"

; Mises en scene des attaques d'eleves (US #1006).
;
; AVANT : une attaque d'eleve ne se voyait pas. StudentAttacks_ApplyAttack posait
; la popup du nom, puis retirait les points DANS LA MEME FRAME. Deux attaques sur
; 83 avaient une mise en scene (« Leve la main », « Passe un truc »), chacune
; cablee en dur dans le Switch des cles logiques.
;
; MAINTENANT : chaque attaque joue une PARTITION -- une liste d'etapes deroulee
; par StudentAnimTimeline.au3 -- et les degats ne tombent qu'au pas $SATK_RESOLVE
; de cette partition. C'est ce qui permet a l'avion en papier de blesser le prof
; QUAND IL LE TOUCHE (#1008) et non au moment ou l'eleve le lance.
;
; AJOUTER UNE MISE EN SCENE = une ligne dans StudentAttackAnim_RegisterAll(),
; plus la fonction qui construit sa partition. Meme convention que le registre
; des animations de skill (SkillAnim_RegisterAll, US #978), et meme filet :
; tests\test_student_attack_registry.au3 verifie que tout nom enregistre existe
; -- Call() sur un nom inexistant rend "" avec @error = 0xDEAD sans rien lever,
; et Au3Check ne voit qu'une chaine.
;
; Une attaque sans entree au registre joue la partition GENERIQUE. Elle couvre
; donc les 83 attaques du jour et toutes celles a venir : aucune ne peut se
; retrouver sans mise en scene, ni -- consequence directe -- sans effets.
;
; ORDONNANCEMENT : tant qu'une partition tourne, StudentAttacks_HasPendingAnimations
; retient la phase des eleves. Le tour suivant ne peut donc pas partir par-dessus,
; et la main de skills du tour d'apres n'est pas tiree (regle de l'issue #448).

;--- Reglages ---------------------------------------------------------------

; Duree de la partition generique. UNE SEULE constante : c'est le rythme de la
; riposte des eleves pour la quasi-totalite des attaques, elle se rabaisse ici et
; nulle part ailleurs.
Global Const $SATK_GENERIC_HOLD_MS = 2500

; Contour clignotant du lanceur. Trois pulsations d'un trait d'UN pixel, cadence
; reprise du glow du chouchou (US #904) qui joue exactement la meme figure.
Global Const $SATK_GLOW_BLINK_MS = 100
Global Const $SATK_GENERIC_GLOW_BLINKS = 3

; Cri d'attaque commun a toutes les attaques d'eleve.
Global Const $SATK_ATTACK_SFX = "assets/sounds/sfx/25__SFX_studentAttack.wav"

; Phase du slot de saut mutualise. Le slot n'en a besoin que d'une : la partition
; porte l'enchainement, pas la machine a phases.
Global Const $SATK_HOP_PHASE = 1

; Cible par defaut d'un verbe qui sait viser : le lanceur de l'attaque. Les
; partitions d'aujourd'hui ne mettent en scene que lui ; les suivantes pourront
; teinter la tete d'un voisin sans nouveau verbe (US #1007).
Global Const $SATK_TARGET_SELF = -1

; Styles de replique du verbe $SATK_SAY.
;   BUBBLE : bulle de dialogue ancree sur l'eleve (StudentSay.au3)
;   TAP    : onomatopee flottante qui monte et s'efface (Teacher_SpawnTapText)
Global Enum $SATK_SAY_BUBBLE = 0, $SATK_SAY_TAP

; Verbes d'une partition. Leur sens est ici, la timeline ne les interprete pas.
;   $SATK_END      arrete la partition -- les lignes suivantes sont ignorees.
;                  Sert de terminateur aux partitions construites dans un tableau
;                  de taille fixe et rempli partiellement.
;   $SATK_WAIT     A1 = ms a attendre
;   $SATK_POSE     A1 = bouche, A2 = yeux, A3 = bras (-1 = ne rien forcer ;
;                  $STUDENT_MOUTH_HIDE en A1 = pas de bouche du tout)
;   $SATK_SFX      A1 = chemin du wav
;   $SATK_GLOW     A1 = couleur RGB, A2 = pulsations, A3 = ms par demi-pulsation
;   $SATK_FX       A1 = nom d'effet $TCS_GFX_*, A2/A3 = decalage, A4 = param,
;                  A5 = couleur (index de palette, -1 = couleur source de l'effet)
;   $SATK_SAY      A1 = cle i18n, A2 = style, A3 = repetitions (style TAP)
;   $SATK_HOP      A1 = hauteur en pixels MONDE, A2 = duree en ms
;   $SATK_SHAKE    A1/A2 = amplitude, A3 = duree, A4 = oscillations
;   $SATK_RESOLVE  applique degats, ennui et etats de l'attaque
;
; Primitives de tete (US #1007). Les trois posent quelque chose qui SURVIT au pas
; -- c'est tout leur interet -- et sont donc rangees par StudentAttackAnim_Stop.
;   $SATK_HEAD_OFFSET A1 = dx, A2 = dy, en px MONDE sur tout le groupe tete.
;                     Tient jusqu'a la fin de la partition (jamais synchrone).
;   $SATK_HEAD_BOB    A1 = nombre de bonds, A2 = ms par bond. Synchrone = attendre
;                     la fin des bonds.
;   $SATK_HEAD_TINT   A1 = couleur RGB, A2 = ms de montee, A3 = ms de descente,
;                     A4 = eleve a teinter ($SATK_TARGET_SELF = le lanceur).
;                     Synchrone = attendre montee + descente.
Global Enum $SATK_END = 0, $SATK_WAIT, $SATK_POSE, $SATK_SFX, $SATK_GLOW, _
        $SATK_FX, $SATK_SAY, $SATK_HOP, $SATK_SHAKE, $SATK_RESOLVE, _
        $SATK_HEAD_OFFSET, $SATK_HEAD_BOB, $SATK_HEAD_TINT

;--- Etat -------------------------------------------------------------------

Global $g_aStudentAttackAnimTimeline[$SATL_STATE_COLS]
Global $g_aStudentAttackAnimSteps[0][$SAT_COLS]
Global $g_bStudentAttackAnimInit = False

; Contexte de l'attaque en cours de mise en scene. $g_sStudentAttackAnimLogicKey
; est la cle logique a rejouer au pas $SATK_RESOLVE : c'est elle qui aiguille
; vers le gestionnaire scripte de l'attaque, ou vers les effets simples.
Global $g_iStudentAttackAnimStudent = -1
Global $g_iStudentAttackAnimIndex = -1
Global $g_sStudentAttackAnimLogicKey = ""
Global $g_bStudentAttackAnimResolved = False

; Contour clignotant en cours. Son horloge est independante de celle de la
; partition : le glow demarre sur un pas instantane puis continue de clignoter
; pendant que les pas suivants se jouent.
Global $g_iStudentAttackGlowStudent = -1
Global $g_iStudentAttackGlowBlinks = 0
Global $g_iStudentAttackGlowBlinkMs = 0
Global $g_fStudentAttackGlowMs = 0

; Bond de tete en cours (US #1007), meme montage que le contour ci-dessus :
; horloge independante de la partition, pour que la tete continue de pomper
; pendant les pas suivants.
Global $g_iStudentAttackBobStudent = -1
Global $g_iStudentAttackBobCycles = 0
Global $g_iStudentAttackBobCycleMs = 0
Global $g_fStudentAttackBobMs = 0

; Registre : id d'attaque -> nom de la fonction qui construit sa partition.
Global Enum $SATKREG_ID = 0, $SATKREG_BUILDER, $SATKREG_COLS
Global $g_aStudentAttackAnimRegistry[0][$SATKREG_COLS]
Global $g_bStudentAttackAnimRegistered = False

;--- Registre ---------------------------------------------------------------

; Enregistrement paresseux, au premier usage : pas de point d'init a ne pas
; oublier au demarrage (meme choix que SkillAnim_EnsureRegistered, #978).
Func StudentAttackAnim_EnsureRegistered()
    If $g_bStudentAttackAnimRegistered Then Return
    $g_bStudentAttackAnimRegistered = True
    StudentAttackAnim_RegisterAll()
EndFunc

Func StudentAttackAnim_Register($iAttackId, $sBuilder)
    Local $iRow = UBound($g_aStudentAttackAnimRegistry)
    ReDim $g_aStudentAttackAnimRegistry[$iRow + 1][$SATKREG_COLS]
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_ID] = Int($iAttackId)
    $g_aStudentAttackAnimRegistry[$iRow][$SATKREG_BUILDER] = $sBuilder
EndFunc

; LES MISES EN SCENE DEDIEES SE DECLARENT ICI, une ligne chacune. Les ids sont
; ceux de la table `student_attacks` (cf. Save_EnsureStudentAttacks).
;
; Vide a ce stade : l'US #1006 ne pose que le socle et la partition generique.
; Les mises en scene dediees arrivent avec les US #1008 (projectiles), #1009
; (voix et mimiques) et #1010 (grosses mises en scene).
Func StudentAttackAnim_RegisterAll()
EndFunc

; Nom de la fonction qui construit la partition de cette attaque, "" si aucune.
Func StudentAttackAnim_FindBuilder($iAttackId)
    StudentAttackAnim_EnsureRegistered()
    For $i = 0 To UBound($g_aStudentAttackAnimRegistry) - 1
        If Int($g_aStudentAttackAnimRegistry[$i][$SATKREG_ID]) = Int($iAttackId) Then
            Return $g_aStudentAttackAnimRegistry[$i][$SATKREG_BUILDER]
        EndIf
    Next
    Return ""
EndFunc

;--- Partition generique ----------------------------------------------------

; Le lanceur se raidit, crie, et son contour pulse trois fois. Les degats
; tombent au bout de $SATK_GENERIC_HOLD_MS, bien au-dela du delai minimal entre
; un effet et la perte qu'il annonce ($ATTACK_FX_TO_LOSS_MS).
;
; Le glow et le cri sont ASYNCHRONES : ils partent et la partition enchaine, si
; bien que les trois pulsations se jouent pendant l'attente. Seule celle-ci est
; synchrone.
Func StudentAttackAnim_BuildGeneric($iStudent = -1, $iAttackIndex = -1)
    Local $aSteps[5][$SAT_COLS] = [ _
            [$SATK_SFX, $SATK_ATTACK_SFX, 0, 0, 0, 0, 0], _
            [$SATK_GLOW, $COLOR_STUDENT_ATTACK_GLOW_RED_RGB, $SATK_GENERIC_GLOW_BLINKS, $SATK_GLOW_BLINK_MS, 0, 0, 0], _
            [$SATK_POSE, $STUDENT_MOUTH_DENTS, -1, $STUDENT_ARMS_CROSSED, 0, 0, 0], _
            [$SATK_WAIT, $SATK_GENERIC_HOLD_MS, 0, 0, 0, 0, 1], _
            [$SATK_RESOLVE, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

;--- Cycle de vie -----------------------------------------------------------

Func StudentAttackAnim_EnsureInit()
    If $g_bStudentAttackAnimInit Then Return
    $g_bStudentAttackAnimInit = True
    SatTimeline_Init($g_aStudentAttackAnimTimeline)
EndFunc

Func StudentAttackAnim_IsActive()
    StudentAttackAnim_EnsureInit()
    Return SatTimeline_IsActive($g_aStudentAttackAnimTimeline)
EndFunc

; Arme la mise en scene de $iAttackIndex pour $iStudent. La cle logique est
; retenue telle quelle : c'est le pas $SATK_RESOLVE qui la rejouera.
;
; Une partition deja en cours est SOLDEE avant (ses effets appliques) plutot
; qu'abandonnee : une attaque ne doit jamais disparaitre sans avoir eu lieu. En
; pratique le verrou de StudentAttacks_HasPendingAnimations rend le cas
; impossible -- c'est une ceinture, pas un chemin nominal.
Func StudentAttackAnim_Start($iStudent, $iAttackIndex, $sLogicKey)
    StudentAttackAnim_EnsureInit()
    If StudentAttackAnim_IsActive() Then StudentAttackAnim_SkipToEnd()

    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        StudentAttacks_ResolveEffects($iStudent, $iAttackIndex, $sLogicKey)
        Return
    EndIf

    $g_iStudentAttackAnimStudent = Int($iStudent)
    $g_iStudentAttackAnimIndex = Int($iAttackIndex)
    $g_sStudentAttackAnimLogicKey = $sLogicKey
    $g_bStudentAttackAnimResolved = False

    Local $iAttackId = -1
    If $iAttackIndex >= 0 And $iAttackIndex < UBound($g_aStudentAttacks) Then
        $iAttackId = Int($g_aStudentAttacks[$iAttackIndex][$STUDENT_ATTACK_DEF_ID])
    EndIf

    Local $sBuilder = StudentAttackAnim_FindBuilder($iAttackId)
    If $sBuilder = "" Then $sBuilder = "StudentAttackAnim_BuildGeneric"

    Local $aSteps = Call($sBuilder, $g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex)
    ; Un constructeur introuvable ou muet ne doit pas avaler l'attaque : on
    ; retombe sur la partition generique plutot que de ne rien jouer.
    If @error Or Not IsArray($aSteps) Then
        $aSteps = StudentAttackAnim_BuildGeneric($g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex)
    EndIf

    $g_aStudentAttackAnimSteps = $aSteps
    SatTimeline_Start($g_aStudentAttackAnimTimeline)
EndFunc

; Range tout ce que la partition a pose et rend la main. Les effets non encore
; appliques le sont ici : c'est le filet qui garantit qu'AUCUNE attaque ne passe
; sans consequence, quelle que soit la partition ou la facon dont elle se termine.
Func StudentAttackAnim_Stop()
    StudentAttackAnim_EnsureInit()
    SatTimeline_Stop($g_aStudentAttackAnimTimeline)

    If Not $g_bStudentAttackAnimResolved And $g_iStudentAttackAnimIndex >= 0 Then
        StudentAttackAnim_Resolve()
    EndIf

    SkillAnim_HopClear($SKILLHOP_SLOT_STUDENT_ATTACK)
    If $g_iStudentAttackAnimStudent >= 0 And $g_iStudentAttackAnimStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iStudentAttackAnimStudent)
        ; Decalage de tete pose par $SATK_HEAD_OFFSET (US #1007) : il tient tout le
        ; reste de la partition, c'est donc ici et nulle part ailleurs qu'il se
        ; range -- sinon la tete de l'eleve reste de travers pour le cours.
        Student_SetHeadOffset($g_iStudentAttackAnimStudent, 0, 0)
    EndIf
    StudentAttackAnim_ClearGlow()
    StudentAttackAnim_ClearBob()

    $g_iStudentAttackAnimStudent = -1
    $g_iStudentAttackAnimIndex = -1
    $g_sStudentAttackAnimLogicKey = ""
    $g_bStudentAttackAnimResolved = False
    ReDim $g_aStudentAttackAnimSteps[0][$SAT_COLS]
EndFunc

; Fermeture du jeu et changement de scene : la partition n'a plus de spectateur,
; ses effets sont appliques sur-le-champ. Meme role que TeacherCutscene_SkipToEnd
; pour les cinematiques de James.
Func StudentAttackAnim_SkipToEnd()
    If Not StudentAttackAnim_IsActive() Then Return
    StudentAttackAnim_Stop()
EndFunc

; Sortie de classe (issue #577 pour la popup, meme raison ici) : l'horloge de la
; partition n'avance qu'en classe, elle gelerait et la mise en scene ressurgirait
; au retour. Les effets sont donc soldes avant de partir.
Func StudentAttackAnim_Reset()
    StudentAttackAnim_SkipToEnd()
EndFunc

; Nouveau cours : la classe qui s'en va emporte sa riposte.
Func StudentAttackAnim_ResetForNewCourse()
    StudentAttackAnim_SkipToEnd()
EndFunc

;--- Deroulement ------------------------------------------------------------

Func StudentAttackAnim_Update()
    StudentAttackAnim_EnsureInit()

    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    StudentAttackAnim_UpdateGlow($fDeltaMs)
    StudentAttackAnim_UpdateBob($fDeltaMs)

    If Not SatTimeline_IsActive($g_aStudentAttackAnimTimeline) Then Return

    ; Une seule fois par frame, avant la partition : le decalage vertical lu par
    ; le rendu doit valoir la meme chose du debut a la fin de la frame.
    SkillAnim_HopAdvance($SKILLHOP_SLOT_STUDENT_ATTACK, $fDeltaMs)

    SatTimeline_Update($g_aStudentAttackAnimTimeline, $g_aStudentAttackAnimSteps, $fDeltaMs, _
            "StudentAttackAnim_EnterStep", "StudentAttackAnim_TickStep")

    ; La partition s'est deroulee jusqu'au bout pendant l'appel ci-dessus : on
    ; range dans la foulee, sans laisser une frame de plus a l'eleve fige dans
    ; sa derniere pose.
    If Not SatTimeline_IsActive($g_aStudentAttackAnimTimeline) Then StudentAttackAnim_Stop()
EndFunc

; Effet instantane d'un pas, joue une fois a l'entree.
Func StudentAttackAnim_EnterStep($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentAttackAnimSteps) Then Return

    Local $iStudent = $g_iStudentAttackAnimStudent
    Switch Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_KIND])
        Case $SATK_END
            SatTimeline_Stop($g_aStudentAttackAnimTimeline)

        Case $SATK_POSE
            Student_SetExpression($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_SFX
            Sound_PlaySfx(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_GLOW
            StudentAttackAnim_BeginGlow($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_FX
            Gfx_PlayAtStudent(String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), $iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A5]))

        Case $SATK_SAY
            StudentAttackAnim_Say($iStudent, String($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_HOP
            SkillAnim_HopBegin($SKILLHOP_SLOT_STUDENT_ATTACK, $iStudent, $SATK_HOP_PHASE, $SATK_HOP_PHASE, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))

        Case $SATK_SHAKE
            TeacherCutscene_StartScreenShake(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4]))

        Case $SATK_RESOLVE
            StudentAttackAnim_Resolve()

        Case $SATK_HEAD_OFFSET
            Student_SetHeadOffset($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]))

        Case $SATK_HEAD_BOB
            StudentAttackAnim_LaughBob($iStudent, _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]))

        Case $SATK_HEAD_TINT
            StateFx_BeginHeadTint(StudentAttackAnim_ResolveTarget(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A4])), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))
    EndSwitch
EndFunc

; Eleve vise par un pas : celui que la partition nomme, ou le lanceur.
Func StudentAttackAnim_ResolveTarget($iTarget)
    If $iTarget < 0 Then
        Return $g_iStudentAttackAnimStudent
    EndIf
    Return $iTarget
EndFunc

; Vrai quand le pas est termine. Un pas ASYNCHRONE ($SAT_SYNC a 0) l'est
; toujours d'emblee : il a agi a l'entree, la partition n'a pas a l'attendre.
Func StudentAttackAnim_TickStep($iIndex, $fStepMs)
    If $iIndex < 0 Or $iIndex >= UBound($g_aStudentAttackAnimSteps) Then Return True

    Local $iKind = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_KIND])
    Local $bSync = (Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_SYNC]) <> 0)

    ; L'attente EST le pas : elle ne se declare pas synchrone, elle l'est.
    If $iKind = $SATK_WAIT Then
        Return ($fStepMs >= Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A1]))
    EndIf

    If Not $bSync Then Return True

    Switch $iKind
        Case $SATK_GLOW
            Return StudentAttackAnim_IsGlowDone()

        Case $SATK_SAY
            ; Bulle : on attend qu'elle se soit effacee. Tap : la volee dure le
            ; temps de son etalement, plus la vie du dernier exemplaire.
            If Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]) = $SATK_SAY_TAP Then
                Local $iRepeat = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3])
                If $iRepeat < 1 Then $iRepeat = 1
                Return ($fStepMs >= (($iRepeat - 1) * $TCS_TAP_TEXT_STAGGER_MS) + $STUDENT_TAP_TEXT_LIFE_MS)
            EndIf
            Return StudentSay_IsDone()

        Case $SATK_HOP
            Local $iHopMs = Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2])
            If $fStepMs < $iHopMs Then Return False
            ; Fin du saut : l'eleve retrouve son pixel de depart et sa table
            ; repasse par le cache de composite. On repasse en phase IDLE plutot
            ; que d'appeler SkillAnim_HopClear, qui effacerait au passage la pose
            ; posee par la partition.
            SkillAnim_HopSetPhase($SKILLHOP_SLOT_STUDENT_ATTACK, $SKILLHOP_PHASE_IDLE)
            Return True

        Case $SATK_SHAKE
            Return ($fStepMs >= Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3]))

        Case $SATK_HEAD_BOB
            Return StudentAttackAnim_IsBobDone()

        Case $SATK_HEAD_TINT
            ; La courbe de teinte est la meme pour tout le monde : on l'attend a la
            ; duree annoncee plutot qu'en interrogeant le pilote, qui ne suit qu'une
            ; teinte par eleve et pourrait deja en jouer une autre.
            Return ($fStepMs >= StateFx_TintDurationMs(Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A2]), _
                    Int($g_aStudentAttackAnimSteps[$iIndex][$SAT_A3])))
    EndSwitch

    Return True
EndFunc

; Application des degats, de l'ennui et des etats. Idempotente : le drapeau
; empeche un second passage si une partition posait deux fois le verbe.
Func StudentAttackAnim_Resolve()
    If $g_bStudentAttackAnimResolved Then Return
    $g_bStudentAttackAnimResolved = True
    StudentAttacks_ResolveEffects($g_iStudentAttackAnimStudent, $g_iStudentAttackAnimIndex, _
            $g_sStudentAttackAnimLogicKey)
EndFunc

;--- Repliques --------------------------------------------------------------

Func StudentAttackAnim_Say($iStudent, $sKey, $iStyle, $iRepeat)
    Local $sText = L10n_Get($sKey)
    If $sText = "" Then Return

    If $iStyle <> $SATK_SAY_TAP Then
        StudentSay_Show($iStudent, $sText)
        Return
    EndIf

    If $iRepeat < 1 Then $iRepeat = 1
    For $i = 0 To $iRepeat - 1
        StudentAttackAnim_SpawnTap($iStudent, $sText, $i * ($TCS_TAP_TEXT_STAGGER_MS / 1000))
    Next
EndFunc

; Onomatopee au-dessus de la tete d'un eleve. Meme ancrage et memes reglages que
; le nom d'un etat qui vient d'etre pose (State_NotifyStateApplied).
Func StudentAttackAnim_SpawnTap($iStudent, $sText, $fDelaySeconds)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X]) + Render_ScaledSize($STATE_APPLY_TAP_OFFSET_X)
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) + Render_ScaledOffset($STUDENT_COMPOSITE_TOP)
    Teacher_SpawnTapText($iScreenX, $iScreenY, $sText, $STATE_APPLY_TAP_RGB, $fDelaySeconds, -1, _
            $TCS_TAP_TEXT_FONT_SIZE, $STUDENT_TAP_TEXT_RISE_PX, $STUDENT_TAP_TEXT_LIFE_MS)
EndFunc

;--- Contour clignotant -----------------------------------------------------

; Arme le contour. Le bitmap est cuit ICI, a l'armement : la convolution ne doit
; jamais tomber dans la boucle de rendu.
Func StudentAttackAnim_BeginGlow($iStudent, $iRgb, $iBlinks, $iBlinkMs)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iBlinks < 1 Or $iBlinkMs < 1 Then Return

    Student_EnsureAttackGlowBitmap($iStudent, $iRgb)
    $g_iStudentAttackGlowStudent = Int($iStudent)
    $g_iStudentAttackGlowBlinks = Int($iBlinks)
    $g_iStudentAttackGlowBlinkMs = Int($iBlinkMs)
    $g_fStudentAttackGlowMs = 0
EndFunc

Func StudentAttackAnim_ClearGlow()
    $g_iStudentAttackGlowStudent = -1
    $g_iStudentAttackGlowBlinks = 0
    $g_iStudentAttackGlowBlinkMs = 0
    $g_fStudentAttackGlowMs = 0
EndFunc

Func StudentAttackAnim_UpdateGlow($fDeltaMs)
    If $g_iStudentAttackGlowStudent < 0 Then Return
    $g_fStudentAttackGlowMs += $fDeltaMs
    If StudentAttackAnim_IsGlowDone() Then StudentAttackAnim_ClearGlow()
EndFunc

Func StudentAttackAnim_IsGlowDone()
    If $g_iStudentAttackGlowStudent < 0 Then Return True
    Return (Int($g_fStudentAttackGlowMs / $g_iStudentAttackGlowBlinkMs) >= ($g_iStudentAttackGlowBlinks * 2))
EndFunc

; Vrai quand le contour doit etre dessine autour de cet eleve. Appelee par frame
; et par eleve (Render_GetStudentGlowKind) : le test de locuteur sort tout de
; suite hors mise en scene, et un seul eleve est concerne.
Func StudentAttackAnim_IsStudentGlowing($iIndex)
    If $g_iStudentAttackGlowStudent < 0 Or $iIndex <> $g_iStudentAttackGlowStudent Then Return False

    Local $iState = Int($g_fStudentAttackGlowMs / $g_iStudentAttackGlowBlinkMs)
    If $iState >= ($g_iStudentAttackGlowBlinks * 2) Then Return False
    Return (Mod($iState, 2) = 0)
EndFunc

;--- Bond de tete -----------------------------------------------------------

; Fait pomper la tete de l'eleve $iCycles fois, $iCycleMs par bond, sur la courbe
; du mort de rire (StateFx_LoopBobY). La main est PRISE sur le bond de cet eleve :
; sans ca, la passe des etats remettrait le bond a 0 des la frame suivante s'il ne
; porte pas « Mort de rire », et la mise en scene ne se verrait jamais.
Func StudentAttackAnim_LaughBob($iStudent, $iCycles, $iCycleMs = $STATE_FX_LAUGH_CYCLE_MS)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If $iCycles < 1 Or $iCycleMs < 1 Then Return

    StudentAttackAnim_ClearBob()
    $g_iStudentAttackBobStudent = Int($iStudent)
    $g_iStudentAttackBobCycles = Int($iCycles)
    $g_iStudentAttackBobCycleMs = Int($iCycleMs)
    $g_fStudentAttackBobMs = 0
    StateFx_SetBobOwnedByAnim($iStudent, True)
EndFunc

; Rend la tete a sa place PUIS la main a la passe des etats : dans l'autre ordre,
; le 0 serait pose alors que le rire peut deja reecrire le bond.
Func StudentAttackAnim_ClearBob()
    If $g_iStudentAttackBobStudent >= 0 Then
        Student_SetHeadBobY($g_iStudentAttackBobStudent, 0)
        StateFx_SetBobOwnedByAnim($g_iStudentAttackBobStudent, False)
    EndIf
    $g_iStudentAttackBobStudent = -1
    $g_iStudentAttackBobCycles = 0
    $g_iStudentAttackBobCycleMs = 0
    $g_fStudentAttackBobMs = 0
EndFunc

Func StudentAttackAnim_UpdateBob($fDeltaMs)
    If $g_iStudentAttackBobStudent < 0 Then Return

    $g_fStudentAttackBobMs += $fDeltaMs
    If StudentAttackAnim_IsBobDone() Then
        StudentAttackAnim_ClearBob()
        Return
    EndIf
    Student_SetHeadBobY($g_iStudentAttackBobStudent, _
            StateFx_LoopBobY($g_fStudentAttackBobMs, $g_iStudentAttackBobCycleMs, $STATE_FX_LAUGH_BOB_PX))
EndFunc

Func StudentAttackAnim_IsBobDone()
    If $g_iStudentAttackBobStudent < 0 Then Return True
    Return ($g_fStudentAttackBobMs >= StateFx_BobCyclesDurationMs($g_iStudentAttackBobCycles, $g_iStudentAttackBobCycleMs))
EndFunc

;--- Saut : sortie vers le rendu --------------------------------------------

Func StudentAttackAnim_IsHoppingTable($iTableIndex)
    Return SkillAnim_HopIsHoppingTable($SKILLHOP_SLOT_STUDENT_ATTACK, $iTableIndex)
EndFunc

Func StudentAttackAnim_GetTableHopOffsetY($iTableIndex)
    Return SkillAnim_HopGetTableOffsetY($SKILLHOP_SLOT_STUDENT_ATTACK, $iTableIndex)
EndFunc
