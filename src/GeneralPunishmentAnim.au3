#include-once

; Mise en scene de l'attaque « Punition generale » (id $g_aGeneralPunishmentSkillIds,
; US #806). Septieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802) et « Interroger » (#804),
; dont ce module reprend la structure : une cinematique branchee sur le pipeline
; SkillCast d'un cote, une machine a etats avancee par frame de l'autre.
;
; James explose, toute la classe encaisse :
;
;   1. Il marche jusqu'au node ATTACK, puis joue $JAMES_ANIM_CHARGE en entier
;      (5 frames, figee sur la derniere) en lancant [T_Punishment1] en asynchrone.
;      La pose est tenue jusqu'a $GENERAL_PUNISHMENT_CHARGE_HOLD_MS depuis le
;      DEBUT de la charge.
;
;   2. Une explosion ROUGE part sur lui, et c'est le seul temps SYNCHRONE de la
;      sequence : la cinematique attend $GENERAL_PUNISHMENT_EXPLOSION_HOLD_MS avant
;      d'enchainer. Contrairement au reste de l'epic la couleur est imposee
;      ($GENERAL_PUNISHMENT_EXPLOSION_COLOR) et non laissee a la source de l'effet.
;
;   3. Tout le reste part ENSEMBLE : la 2eme frame de $JAMES_ANIM_SHOOT (figee),
;      la bande de veste au vent (veste_vent.png, celle de « Rappel a l'ordre »),
;      [T_Punishment2] en asynchrone, un tremblement d'ecran vertical (haut/bas
;      trois fois) et la reaction de la classe.
;
;   4. La reaction : TOUS les eleves actifs, un par un, dans un ordre TIRE AU
;      HASARD et a $GENERAL_PUNISHMENT_STAGGER_MIN_MS..$MAX_MS d'intervalle -- hop
;      sur place (strictement vertical, comme « Interroger »), bouche
;      $STUDENT_MOUTH_OOH et yeux $STUDENT_EYES_ETONNE. Le decalage est plus court
;      que le hop : plusieurs eleves sont en l'air en meme temps, c'est voulu.
;
;   5. $GENERAL_PUNISHMENT_PAUSE_MS de silence, puis TOUS les eleves se mettent a
;      ecrire EN MEME TEMPS et vite ($GENERAL_PUNISHMENT_WRITE_FRAME_MS par frame,
;      contre 120 pour « Concentration »), pendant $GENERAL_PUNISHMENT_WRITE_MS.
;      Le regard etonne tombe avec le passage a l'ecriture : les yeux repassent a
;      l'etat de jeu (-1), seuls les bras sont detournes.
;
; Comme toute attaque mise en scene, la perte de points ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; Le skill vise 'all_students' : la file rejoue la resolution du pipeline de degats
; (State_IsStudentActive), mais elle est MELANGEE au lieu d'etre ordonnee
; geometriquement -- l'US veut un ordre au hasard.
;
; Deux couts a garder en tete, tous deux traites ici :
;   - a 25 ms par frame, l'ecriture recuit le composite haut 40 fois par seconde et
;     par eleve : le recuit des contours de glow est suspendu pendant toute la phase
;     ($g_bStudentGlowRebuildSuspended, comme « Concentration ») ;
;   - le hop est teste par table ET par frame : la file n'est pas parcourue au
;     rendu, une table de correspondance table -> place dans la file est cuite a
;     l'armement ($g_aGeneralPunishmentHopSlot).
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop sort
; donc sa table du cache le temps de la sequence (meme echappatoire que les US
; precedentes, cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas.

;--- Constantes -------------------------------------------------------------

; $g_aGeneralPunishmentSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; GeneralPunishment_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $GENERAL_PUNISHMENT_FRAME_MS = 90

; Charge : $JAMES_ANIM_CHARGE en entier (5 frames), figee sur la derniere.
Global Const $GENERAL_PUNISHMENT_CHARGE_FRAME_FIRST = 0
Global Const $GENERAL_PUNISHMENT_CHARGE_FRAME_LAST = 4

; Temps total de la charge, compte depuis son DEBUT : les frames d'animation sont
; deja consommees par le step $TCS_ANIM_RANGE, on n'attend ensuite que le reste
; (cf. GeneralPunishment_BuildCutscene).
Global Const $GENERAL_PUNISHMENT_CHARGE_HOLD_MS = 1000

; Replique de la charge, lancee en asynchrone : elle reste affichee pendant que la
; pose est tenue.
Global Const $GENERAL_PUNISHMENT_SAY_MS = 2000

; L'explosion : la seule couleur imposee de la sequence. $FX_COL_DOTSEXPL est
; l'entree ROUGE de la palette (0xFF0000, la couleur source de dotsExplosion) --
; le moteur ne prend pas d'ARGB libre mais un index de sa palette.
Global Const $GENERAL_PUNISHMENT_EXPLOSION_COLOR = $FX_COL_DOTSEXPL
Global Const $GENERAL_PUNISHMENT_EXPLOSION_SFX = "assets/sounds/sfx/101__SFX_explosion02.wav"
; Le seul temps synchrone de la sequence : la cinematique attend que l'explosion se
; voie avant d'enchainer sur la pose de tir.
Global Const $GENERAL_PUNISHMENT_EXPLOSION_HOLD_MS = 400

; Tir : 2eme frame de $JAMES_ANIM_SHOOT, et elle seule (figee).
Global Const $GENERAL_PUNISHMENT_SHOOT_FRAME = 1

; Veste au vent : cadence de la bande et temps qu'elle tient. Sa geometrie et son
; calage sur le sprite de James ($JAMES_VESTE_VENT_*) vivent dans la section
; d'en-tete de main.au3 -- le chargement de l'asset et RenderTeacher.au3 les lisent
; avant cet include.
Global Const $GENERAL_PUNISHMENT_WIND_FRAME_MS = 100
Global Const $GENERAL_PUNISHMENT_WIND_MS = 600

; Tremblement d'ecran : vertical seul, haut/bas trois fois. Arme depuis un step
; CALL et non par un step $TCS_SCREEN_SHAKE : la colonne 4 de ce step est LUE DEUX
; FOIS, comme nombre d'oscillations a l'entree et comme drapeau de synchronisation
; a la sortie -- trois oscillations le rendraient donc bloquant, alors que l'US le
; veut asynchrone.
Global Const $GENERAL_PUNISHMENT_SHAKE_DELTA_Y = 4
Global Const $GENERAL_PUNISHMENT_SHAKE_MS = 600
Global Const $GENERAL_PUNISHMENT_SHAKE_OSCILLATIONS = 3

; Hop d'un eleve : hauteur en px monde et duree d'un aller-retour complet (courbe
; sinus, pic a mi-parcours). Pas de composante horizontale, il est cueilli sur
; place (meme profil qu'« Interroger »).
Global Const $GENERAL_PUNISHMENT_HOP_PX = 3
Global Const $GENERAL_PUNISHMENT_HOP_MS = 220

; Decalage entre deux eleves, tire pour chacun. Il est plus court que le hop : les
; eleves se chevauchent a l'ecran, la vague traverse la classe.
Global Const $GENERAL_PUNISHMENT_STAGGER_MIN_MS = 100
Global Const $GENERAL_PUNISHMENT_STAGGER_MAX_MS = 250

; Silence entre la derniere retombee et la mise a l'ecriture.
Global Const $GENERAL_PUNISHMENT_PAUSE_MS = 1000

; Ecriture : cadence de $STUDENT_ARMS_WRITE_FIRST (6 frames) et duree pendant
; laquelle toute la classe ecrit.
Global Const $GENERAL_PUNISHMENT_WRITE_FRAME_MS = 50
Global Const $GENERAL_PUNISHMENT_WRITE_MS = 1000

Global Const $GENERAL_PUNISHMENT_PI = 3.14159265358979

Global Enum _
        $GENERAL_PUNISHMENT_PHASE_IDLE = 0, _
        $GENERAL_PUNISHMENT_PHASE_HOPS, _
        $GENERAL_PUNISHMENT_PHASE_PAUSE, _
        $GENERAL_PUNISHMENT_PHASE_WRITE

;--- Etat -------------------------------------------------------------------

; Veste au vent : timer de la bande (0 = bande eteinte).
Global $g_hGeneralPunishmentWindTimer = 0

; La file des eleves (ordre tire au hasard), l'instant ou chacun saute (compte
; depuis le debut de la phase des hops) et le nombre de ceux qui ont deja saute.
Global $g_aGeneralPunishmentStudents[0]
Global $g_aGeneralPunishmentStartMs[0]
Global $g_iGeneralPunishmentStartedCount = 0
; Fin de la phase des hops : depart du dernier eleve plus la duree de son saut.
Global $g_iGeneralPunishmentHopsMs = 0

; Correspondance table -> place dans la file (-1 : aucune), cuite a l'armement.
; Le rendu interroge chaque table a chaque frame : il ne doit pas parcourir la
; file pour cela.
Global $g_aGeneralPunishmentHopSlot[0]

; Phase courante et son horloge.
Global $g_iGeneralPunishmentPhase = $GENERAL_PUNISHMENT_PHASE_IDLE
Global $g_fGeneralPunishmentPhaseMs = 0

; Frame d'ecriture, commune a toute la classe : les eleves ecrivent ensemble.
Global $g_iGeneralPunishmentWriteFrame = 0
Global $g_fGeneralPunishmentWriteMs = 0

;--- Cinematique de James ---------------------------------------------------

Func GeneralPunishment_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aGeneralPunishmentSkillIds) - 1
        If Int($g_aGeneralPunishmentSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func GeneralPunishment_BuildCutscene($bFlipX)
    ; Le step d'animation tient deja les frames de la charge : on ne fait patienter
    ; James que du reste, pour que l'explosion parte bien
    ; $GENERAL_PUNISHMENT_CHARGE_HOLD_MS apres le DEBUT de la charge.
    Local $iChargeAnimMs = ($GENERAL_PUNISHMENT_CHARGE_FRAME_LAST - $GENERAL_PUNISHMENT_CHARGE_FRAME_FIRST) _
            * $GENERAL_PUNISHMENT_FRAME_MS
    Local $iChargeWaitMs = $GENERAL_PUNISHMENT_CHARGE_HOLD_MS - $iChargeAnimMs
    If $iChargeWaitMs < 0 Then $iChargeWaitMs = 0

    Local $aSteps[16][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_Punishment1"), $GENERAL_PUNISHMENT_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE, $GENERAL_PUNISHMENT_CHARGE_FRAME_FIRST, _
                    $GENERAL_PUNISHMENT_CHARGE_FRAME_LAST, $GENERAL_PUNISHMENT_FRAME_MS, _
                    $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "GeneralPunishment_OnExplode", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $GENERAL_PUNISHMENT_EXPLOSION_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_Punishment2"), $GENERAL_PUNISHMENT_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_SHOOT, $GENERAL_PUNISHMENT_SHOOT_FRAME, _
                    $GENERAL_PUNISHMENT_SHOOT_FRAME, $GENERAL_PUNISHMENT_FRAME_MS, _
                    $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_CALL, "GeneralPunishment_OnShoot", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "GeneralPunishment_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; L'explosion rouge, sur James lui-meme.
Func GeneralPunishment_OnExplode($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    GeneralPunishment_PlayExplosion()
EndFunc

; Le tir : la veste au vent, le tremblement d'ecran et la reaction de la classe
; partent ensemble, sans attente entre eux.
Func GeneralPunishment_OnShoot($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_hGeneralPunishmentWindTimer = TimerInit()
    TeacherCutscene_StartScreenShake(0, $GENERAL_PUNISHMENT_SHAKE_DELTA_Y, _
            $GENERAL_PUNISHMENT_SHAKE_MS, $GENERAL_PUNISHMENT_SHAKE_OSCILLATIONS)
    GeneralPunishment_StartReaction()
EndFunc

; L'explosion est posee sur la TETE de James -- l'ancre que prennent tous les
; effets joues sur un personnage.
Func GeneralPunishment_PlayExplosion()
    Local $iHeadX = 0
    Local $iHeadY = 0
    Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY)

    Sound_PlaySfx($GENERAL_PUNISHMENT_EXPLOSION_SFX)
    Gfx_PlayAtWorld($TCS_GFX_EXPLOSION, $iHeadX, $iHeadY, 0, $GENERAL_PUNISHMENT_EXPLOSION_COLOR)
EndFunc

;--- Reaction de la classe --------------------------------------------------

Func GeneralPunishment_IsActive()
    Return ($g_iGeneralPunishmentPhase <> $GENERAL_PUNISHMENT_PHASE_IDLE)
EndFunc

; Step WAIT_CALL : vrai quand toute la classe a saute, puis ecrit. C'est ce qui
; separe les deux moities de la sequence -- les Fx d'abord, puis
; $ATTACK_FX_TO_LOSS_MS plus tard le flux de perte habituel.
Func GeneralPunishment_AreFxDone()
    Return Not GeneralPunishment_IsActive()
EndFunc

; Arme la file. Le skill vise 'all_students' : elle rejoue la resolution du
; pipeline de degats (State_IsStudentActive), puis est MELANGEE -- l'US veut un
; ordre au hasard, pas l'ordre geometrique des attaques sequencees.
; Sans eleve actif rien n'est joue -- les degats, eux, restent appliques.
Func GeneralPunishment_StartReaction()
    GeneralPunishment_Reset()
    If Not Scene_IsSchool() Then Return

    Local $iTotal = UBound($g_aStudents)
    Local $aStudents[$iTotal]
    Local $iCount = 0
    For $i = 0 To $iTotal - 1
        If Not State_IsStudentActive($i) Then ContinueLoop
        $aStudents[$iCount] = $i
        $iCount += 1
    Next
    If $iCount = 0 Then Return
    ReDim $aStudents[$iCount]
    GeneralPunishment_Shuffle($aStudents)

    ; Instant de saut de chacun : un tirage par eleve, cumule. Le dernier fixe la
    ; duree de la phase, son hop compris.
    Local $aStartMs[$iCount]
    Local $iStartMs = 0
    For $i = 0 To $iCount - 1
        If $i > 0 Then
            $iStartMs += Random($GENERAL_PUNISHMENT_STAGGER_MIN_MS, $GENERAL_PUNISHMENT_STAGGER_MAX_MS, 1)
        EndIf
        $aStartMs[$i] = $iStartMs
    Next

    $g_aGeneralPunishmentStudents = $aStudents
    $g_aGeneralPunishmentStartMs = $aStartMs
    $g_iGeneralPunishmentHopsMs = $iStartMs + $GENERAL_PUNISHMENT_HOP_MS
    $g_iGeneralPunishmentStartedCount = 0
    GeneralPunishment_BuildHopSlots()

    $g_iGeneralPunishmentPhase = $GENERAL_PUNISHMENT_PHASE_HOPS
    $g_fGeneralPunishmentPhaseMs = 0
EndFunc

; Melange de la file (Fisher-Yates) : l'ordre des hops est tire au hasard.
Func GeneralPunishment_Shuffle(ByRef $aStudents)
    For $i = UBound($aStudents) - 1 To 1 Step -1
        Local $iJ = Random(0, $i, 1)
        If $iJ = $i Then ContinueLoop
        Local $iTmp = $aStudents[$i]
        $aStudents[$i] = $aStudents[$iJ]
        $aStudents[$iJ] = $iTmp
    Next
EndFunc

; Table de correspondance table -> place dans la file, cuite une fois pour toutes :
; le rendu teste chaque table a chaque frame, il ne doit pas parcourir la file.
; Un eleve debout (couloir, tableau) n'a pas de table : il est simplement absent de
; la correspondance, sa bouche et ses yeux changent quand meme.
Func GeneralPunishment_BuildHopSlots()
    Local $iTables = UBound($g_aTables)
    ReDim $g_aGeneralPunishmentHopSlot[$iTables]
    For $i = 0 To $iTables - 1
        $g_aGeneralPunishmentHopSlot[$i] = -1
    Next

    For $i = 0 To UBound($g_aGeneralPunishmentStudents) - 1
        Local $iStudent = Int($g_aGeneralPunishmentStudents[$i])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then ContinueLoop

        Local $iTable = Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
                Int($g_aStudents[$iStudent][$STUDENT_COL]))
        If $iTable < 0 Or $iTable >= $iTables Then ContinueLoop
        $g_aGeneralPunishmentHopSlot[$iTable] = $i
    Next
EndFunc

Func GeneralPunishment_Update()
    If $g_iGeneralPunishmentPhase = $GENERAL_PUNISHMENT_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        GeneralPunishment_Reset()
        Return
    EndIf

    $g_fGeneralPunishmentPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iGeneralPunishmentPhase
        Case $GENERAL_PUNISHMENT_PHASE_HOPS
            ; Les eleves partent l'un apres l'autre, a leur instant tire.
            While $g_iGeneralPunishmentStartedCount < UBound($g_aGeneralPunishmentStudents) _
                    And $g_fGeneralPunishmentPhaseMs >= Int($g_aGeneralPunishmentStartMs[$g_iGeneralPunishmentStartedCount])
                GeneralPunishment_BeginNextStudent()
            WEnd
            If $g_fGeneralPunishmentPhaseMs < $g_iGeneralPunishmentHopsMs Then Return
            $g_iGeneralPunishmentPhase = $GENERAL_PUNISHMENT_PHASE_PAUSE
            $g_fGeneralPunishmentPhaseMs = 0

        Case $GENERAL_PUNISHMENT_PHASE_PAUSE
            ; Les eleves gardent leur air etonne le temps du silence.
            If $g_fGeneralPunishmentPhaseMs < $GENERAL_PUNISHMENT_PAUSE_MS Then Return
            GeneralPunishment_StartWriting()

        Case $GENERAL_PUNISHMENT_PHASE_WRITE
            GeneralPunishment_UpdateWriteFrame()
            If $g_fGeneralPunishmentPhaseMs < $GENERAL_PUNISHMENT_WRITE_MS Then Return
            GeneralPunishment_Reset()
    EndSwitch
EndFunc

; Le prochain eleve de la file saute : bouche ouverte et regard etonne. Le hop
; lui-meme est purement graphique (cf. GeneralPunishment_GetTableHopOffsetY), il
; n'y a rien a armer ici.
; Un eleve peut avoir quitte la classe entre l'armement de la file et son tour
; (exclusion, toilettes) : il est saute, mais compte comme lance pour ne pas
; decaler le rythme des suivants.
Func GeneralPunishment_BeginNextStudent()
    If $g_iGeneralPunishmentStartedCount >= UBound($g_aGeneralPunishmentStudents) Then Return

    Local $iStudent = Int($g_aGeneralPunishmentStudents[$g_iGeneralPunishmentStartedCount])
    $g_iGeneralPunishmentStartedCount += 1
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not State_IsStudentActive($iStudent) Then Return

    Student_SetExpression($iStudent, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, -1)
EndFunc

; Toute la classe se met a ecrire en meme temps. Le recuit des contours de glow est
; suspendu pour toute la phase : a 25 ms par frame, le composite haut serait sinon
; recuit 40 fois par seconde et par eleve (cf. Student_EnsureCompositeUpper).
Func GeneralPunishment_StartWriting()
    $g_iGeneralPunishmentWriteFrame = 0
    $g_fGeneralPunishmentWriteMs = 0
    $g_bStudentGlowRebuildSuspended = True
    $g_iGeneralPunishmentPhase = $GENERAL_PUNISHMENT_PHASE_WRITE
    $g_fGeneralPunishmentPhaseMs = 0

    For $i = 0 To UBound($g_aGeneralPunishmentStudents) - 1
        GeneralPunishment_ApplyWritePose(Int($g_aGeneralPunishmentStudents[$i]))
    Next
EndFunc

; Avance la frame d'ecriture commune et la repose sur toute la classe. Rien n'est
; fait tant que la frame ne change pas.
Func GeneralPunishment_UpdateWriteFrame()
    $g_fGeneralPunishmentWriteMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fGeneralPunishmentWriteMs < $GENERAL_PUNISHMENT_WRITE_FRAME_MS Then Return

    $g_fGeneralPunishmentWriteMs -= $GENERAL_PUNISHMENT_WRITE_FRAME_MS
    $g_iGeneralPunishmentWriteFrame = Mod($g_iGeneralPunishmentWriteFrame + 1, $STUDENT_ARMS_WRITE_FRAME_COUNT)

    For $i = 0 To UBound($g_aGeneralPunishmentStudents) - 1
        GeneralPunishment_ApplyWritePose(Int($g_aGeneralPunishmentStudents[$i]))
    Next
EndFunc

; Frame d'ecriture courante. La bouche et les yeux sont rendus a l'etat de jeu
; (-1) : l'air etonne tombe avec la mise a l'ecriture, seuls les bras sont
; detournes.
Func GeneralPunishment_ApplyWritePose($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return
    Student_SetExpression($iStudent, -1, -1, $STUDENT_ARMS_WRITE_FIRST + $g_iGeneralPunishmentWriteFrame)
EndFunc

Func GeneralPunishment_Reset()
    ; Bouches, regards et bras rendus a l'etat de jeu. Le recuit des contours de
    ; glow est relache AVANT : le retour a la pose normale est un changement de
    ; silhouette comme un autre, il doit recuire.
    $g_bStudentGlowRebuildSuspended = False
    For $i = 0 To UBound($g_aGeneralPunishmentStudents) - 1
        Local $iStudent = Int($g_aGeneralPunishmentStudents[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
            Student_ClearExpression($iStudent)
        EndIf
    Next

    ReDim $g_aGeneralPunishmentStudents[0]
    ReDim $g_aGeneralPunishmentStartMs[0]
    ReDim $g_aGeneralPunishmentHopSlot[0]
    $g_iGeneralPunishmentStartedCount = 0
    $g_iGeneralPunishmentHopsMs = 0
    $g_iGeneralPunishmentWriteFrame = 0
    $g_fGeneralPunishmentWriteMs = 0
    $g_iGeneralPunishmentPhase = $GENERAL_PUNISHMENT_PHASE_IDLE
    $g_fGeneralPunishmentPhaseMs = 0
EndFunc

; Cinematique finie ou soldee en cours de route : la veste retombe.
Func GeneralPunishment_ResetTeacher()
    $g_hGeneralPunishmentWindTimer = 0
EndFunc

; Nouveau cours : la file vise l'ancienne classe, on la jette sans jouer.
Func GeneralPunishment_ResetForNewCourse()
    GeneralPunishment_ResetTeacher()
    GeneralPunishment_Reset()
EndFunc

;--- Rendu du hop des eleves ------------------------------------------------

; True tant que la table porte un eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps de son hop seulement.
; Plusieurs tables sautent en meme temps, les hops se chevauchant.
Func GeneralPunishment_IsHoppingTable($iTableIndex)
    Return (GeneralPunishment_GetHopProgress($iTableIndex) >= 0)
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de cette
; table (0 quand elle ne saute pas). Demi-sinus, sans composante horizontale :
; l'eleve est cueilli sur place. Arrondi signe : Int() tronque vers zero et
; ecraserait la moitie basse de la courbe (cf. issue #591).
Func GeneralPunishment_GetTableHopOffsetY($iTableIndex)
    Local $fProgress = GeneralPunishment_GetHopProgress($iTableIndex)
    If $fProgress < 0 Then Return 0

    Local $fScaled = -$GENERAL_PUNISHMENT_HOP_PX * Sin($GENERAL_PUNISHMENT_PI * $fProgress) * $WORLD_RENDER_SCALE
    If $fScaled >= 0 Then Return Int($fScaled + 0.5)
    Return -Int(-$fScaled + 0.5)
EndFunc

; Avancement du hop de l'eleve de cette table, dans [0, 1] -- ou -1 quand elle ne
; saute pas (hors sequence, table sans eleve de la file, ou hop pas encore commence
; / deja fini). Appelee par table ET par frame : le test de phase sort tout de
; suite hors sequence, et la file n'est jamais parcourue (correspondance cuite a
; l'armement).
Func GeneralPunishment_GetHopProgress($iTableIndex)
    If $g_iGeneralPunishmentPhase <> $GENERAL_PUNISHMENT_PHASE_HOPS Then Return -1
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aGeneralPunishmentHopSlot) Then Return -1

    Local $iSlot = Int($g_aGeneralPunishmentHopSlot[$iTableIndex])
    If $iSlot < 0 Then Return -1

    Local $fElapsed = $g_fGeneralPunishmentPhaseMs - Int($g_aGeneralPunishmentStartMs[$iSlot])
    If $fElapsed < 0 Or $fElapsed >= $GENERAL_PUNISHMENT_HOP_MS Then Return -1
    Return ($fElapsed / $GENERAL_PUNISHMENT_HOP_MS)
EndFunc

;--- Veste au vent ----------------------------------------------------------

; Frame courante de la bande, -1 quand elle est eteinte. Meme filet que
; « Rappel a l'ordre » : une cinematique coupee net ne doit pas laisser la veste au
; vent, et la bande s'eteint d'elle-meme au bout de $GENERAL_PUNISHMENT_WIND_MS.
Func GeneralPunishment_GetWindFrame()
    If $g_hGeneralPunishmentWindTimer = 0 Then Return -1
    If Not TeacherCutscene_IsActive() Then Return -1

    Local $iElapsed = TimerDiff($g_hGeneralPunishmentWindTimer)
    If $iElapsed >= $GENERAL_PUNISHMENT_WIND_MS Then Return -1
    Return Mod(Int($iElapsed / $GENERAL_PUNISHMENT_WIND_FRAME_MS), $JAMES_VESTE_VENT_FRAME_COUNT)
EndFunc
