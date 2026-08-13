#include-once

; Mise en scene du skill « Exercice » ($g_aExerciseSkillIds, US #878).
; Dix-huitieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854), « Reflechis un peu ! » (#862),
; « Transfert vital » (#864), « Apprentissage avancé » (#866),
; « Bombe académique » (#868), « Contre attaque » (#870) et « Documentaire » (#876).
;
; James donne un exercice a faire :
;
;   1. Il marche jusqu'au node ATTACK, puis lance [T_Exercice] en ASYNCHRONE et
;      toute la classe sursaute en meme temps -- hop strictement vertical, sur
;      place, chaque eleve partant a un instant TIRE dans une fenetre de
;      $EXERCISE_HOP_WINDOW_MS. Les departs ne sont pas cadences : deux eleves
;      peuvent sauter ensemble et un autre tout seul, c'est ce que veut l'US.
;
;   2. $ATTACK_FX_TO_LOSS_MS de silence, puis l'effet est applique : l'etat
;      « Exercice » tombe eleve par eleve, $BAND_EFFECT_TO_EFFECT_MS d'ecart
;      (regle generale, cf. Skills_AddStateToAllActiveStudents), et chaque eleve
;      se met a ecrire quand SON etat atterrit. James attend que la file soit
;      videe -- donc que toute la classe ecrive -- avant de repartir au tableau.
;
;   3. A chacun des deux tours suivants, les points de vie partent eux aussi eleve
;      par eleve ($ATTACK_LOSS_TO_LOSS_MS, US #880) : la classe encaisse en vague,
;      et chaque eleve arrete d'ecrire quand SA perte tombe.
;
; L'ECRITURE N'EST PAS JOUEE PAR CE MODULE en tant qu'animation de mise en scene :
; elle est la pose NORMALE de tout eleve portant l'etat, tant qu'il le porte (2
; tours). Elle est donc deduite de l'etat de jeu comme les poses d'ennui, dans
; Student_GetCurrentArmsIndex, et non posee en surcharge d'expression. Trois
; consequences, toutes voulues :
;
;   - elle survit a la fin de la cinematique et a la sauvegarde (l'etat, lui, est
;     persiste) ;
;   - les exclusions viennent gratuitement : eleve KO, endormi, debout, main
;     levee, ou dont une autre animation impose la pose des bras -- il ne prend
;     pas la pose d'ecriture ;
;   - elle s'arrete a l'instant ou l'eleve perd son point de vie du au skill. Deux
;     regles s'y combinent : la duree de l'etat n'est consommee qu'apres
;     l'application de ses effets du tour (US #878, cf.
;     Scene_DecrementStateDurations), et les pertes de vie de plusieurs eleves
;     s'etalent a $ATTACK_LOSS_TO_LOSS_MS (US #880). L'etat expire donc AVANT que
;     le point de vie ne tombe : la pose est tenue tant que le tick est en file
;     (cf. Skills_FlagPendingLifeLossStudents), et c'est bien la perte qui l'arrete.
;
; Deux couts a garder en tete, tous deux traites ici :
;   - la pose est testee par eleve ET par frame, alors qu'elle se lit dans les
;     etats actifs : le drapeau est CUIT une fois par frame en UN seul balayage du
;     tableau ($g_aExerciseWriting, meme approche que PetAureole), et le rendu ne
;     fait plus qu'un acces indexe ;
;   - l'ecriture recuit le composite haut de chaque eleve a chaque changement de
;     frame, et avec lui ses contours de glow (3 convolutions). Sur 2 tours et
;     toute la classe c'est le poste le plus cher de l'US : le recuit de glow est
;     donc saute pour l'eleve qui ecrit (cf. Student_EnsureCompositeUpper) et la
;     cadence est lente ($EXERCISE_WRITE_FRAME_MS). La suspension est PAR ELEVE et
;     non globale comme celle de « Concentration » : elle tient deux tours, les
;     autres eleves doivent garder des contours a jour pendant ce temps.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop sort
; donc sa table du cache le temps de la sequence (meme echappatoire que les US
; precedentes, cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas.

;--- Constantes -------------------------------------------------------------

; $g_aExerciseSkillIds et $STUDENT_ETAT_ID_EXERCISE sont declares dans la section
; d'en-tete de main.au3 : SkillCast.au3 (inclus avant ce module) y fait reference
; pour aiguiller vers Exercise_BuildCutscene, et le rendu des eleves
; (StudentGraphicsCache.au3, inclus avant lui aussi) pour la pose d'ecriture.

; Duree de la replique, la meme que partout dans l'epic.
Global Const $EXERCISE_SAY_MS = 2000

; Hop d'un eleve : hauteur en px monde et duree d'un aller-retour complet (courbe
; sinus, pic a mi-parcours). Pas de composante horizontale, il est cueilli sur
; place (meme profil qu'« Interroger » et « Punition generale »).
Global Const $EXERCISE_HOP_PX = 3
Global Const $EXERCISE_HOP_MS = 220

; Fenetre dans laquelle le depart de CHAQUE eleve est tire, en ms depuis le debut
; de la phase. Pas de cadence : le tirage est independant d'un eleve a l'autre.
Global Const $EXERCISE_HOP_WINDOW_MS = 500

; Cadence de la pose d'ecriture ($STUDENT_ARMS_WRITE_FIRST, 6 frames en boucle).
; Bien plus lente que celle des mises en scene (50 ms pour « Punition generale »,
; 120 ms pour « Concentration ») : celles-ci durent une seconde, celle-ci deux
; tours entiers et sur toute la classe.
Global Const $EXERCISE_WRITE_FRAME_MS = 160

Global Const $EXERCISE_PI = 3.14159265358979

;--- Etat -------------------------------------------------------------------

; Phase des hops : instant de depart de chaque eleve (par place dans la file),
; correspondance table -> place, et fin de la phase (dernier depart + hop).
Global $g_aExerciseHopStartMs[0]
Global $g_aExerciseHopSlot[0]
Global $g_bExerciseHopsActive = False
Global $g_fExerciseHopsMs = 0
Global $g_iExerciseHopsDurationMs = 0

; Pose d'ecriture : drapeau par eleve, cuit une fois par frame, et la frame
; courante, commune a toute la classe.
Global $g_aExerciseWriting[0]
Global $g_iExerciseWriteFrame = 0
Global $g_fExerciseWriteMs = 0

;--- Cinematique de James ---------------------------------------------------

Func Exercise_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aExerciseSkillIds) - 1
        If Int($g_aExerciseSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
;
; Le skill vise 'all_students' : sans eleve cible, le $bFlipX calcule par
; SkillCast_BuildCutscene vaut 0 et James reste face aux tables (meme cas que
; « Punition generale » et « Documentaire »).
;
; La replique est ASYNCHRONE (col 3 = 1) et le step qui arme les hops est
; instantane : les deux tombent donc sur la meme frame, la classe sursaute
; pendant que la bulle est affichee. L'attente qui suit est celle des hops
; eux-memes, la bulle expirant seule.
Func Exercise_BuildCutscene($bFlipX)
    Local $aSteps[10][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_Exercice"), $EXERCISE_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_CALL, "Exercise_OnAnnounce", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Exercise_AreHopsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Point d'entree du step CALL. Un step CALL passe TOUJOURS quatre arguments :
; cette fonction les porte meme si elle n'en lit aucun.
Func Exercise_OnAnnounce($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Exercise_StartHops()
EndFunc

; Step WAIT_CALL : vrai quand toute la classe est retombee.
Func Exercise_AreHopsDone()
    Return Not $g_bExerciseHopsActive
EndFunc

; Vrai tant que la vague de hops joue. Lu par SkillCast_ArePostAnimationsDone :
; la pose d'ecriture, elle, n'y figure pas -- elle dure deux tours, James ne peut
; pas l'attendre.
Func Exercise_IsActive()
    Return $g_bExerciseHopsActive
EndFunc

;--- Vague de hops ----------------------------------------------------------

; Arme la vague. Le skill vise 'all_students' : la file rejoue la resolution du
; pipeline de degats (State_IsStudentActive). Sans eleve actif rien n'est joue --
; l'effet, lui, reste applique.
Func Exercise_StartHops()
    Exercise_Reset()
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

    ; Un tirage INDEPENDANT par eleve, sans cumul : les departs ne suivent aucune
    ; cadence. La phase dure jusqu'a la retombee du dernier parti.
    Local $aStartMs[$iCount]
    Local $iLastStartMs = 0
    For $i = 0 To $iCount - 1
        $aStartMs[$i] = Random(0, $EXERCISE_HOP_WINDOW_MS, 1)
        If Int($aStartMs[$i]) > $iLastStartMs Then $iLastStartMs = Int($aStartMs[$i])
    Next

    $g_aExerciseHopStartMs = $aStartMs
    $g_iExerciseHopsDurationMs = $iLastStartMs + $EXERCISE_HOP_MS
    Exercise_BuildHopSlots($aStudents)

    $g_bExerciseHopsActive = True
    $g_fExerciseHopsMs = 0
EndFunc

; Table de correspondance table -> place dans la file, cuite une fois pour toutes :
; le rendu teste chaque table a chaque frame, il ne doit pas parcourir la file.
; Un eleve debout (couloir, tableau) n'a pas de table : il est simplement absent de
; la correspondance et ne saute pas.
Func Exercise_BuildHopSlots(ByRef $aStudents)
    Local $iTables = UBound($g_aTables)
    ReDim $g_aExerciseHopSlot[$iTables]
    For $i = 0 To $iTables - 1
        $g_aExerciseHopSlot[$i] = -1
    Next

    For $i = 0 To UBound($aStudents) - 1
        Local $iStudent = Int($aStudents[$i])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then ContinueLoop

        Local $iTable = Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
                Int($g_aStudents[$iStudent][$STUDENT_COL]))
        If $iTable < 0 Or $iTable >= $iTables Then ContinueLoop
        $g_aExerciseHopSlot[$iTable] = $i
    Next
EndFunc

Func Exercise_Reset()
    ReDim $g_aExerciseHopStartMs[0]
    ReDim $g_aExerciseHopSlot[0]
    $g_bExerciseHopsActive = False
    $g_fExerciseHopsMs = 0
    $g_iExerciseHopsDurationMs = 0
EndFunc

; Nouveau cours : la vague vise l'ancienne classe, on la jette sans jouer. Les
; poses d'ecriture, elles, tombent avec les etats de l'ancienne classe.
Func Exercise_ResetForNewCourse()
    Exercise_Reset()
    ReDim $g_aExerciseWriting[0]
    $g_iExerciseWriteFrame = 0
    $g_fExerciseWriteMs = 0
EndFunc

;--- Avancee par frame ------------------------------------------------------

Func Exercise_Update()
    Exercise_UpdateHops()
    Exercise_UpdateWriting()
EndFunc

Func Exercise_UpdateHops()
    If Not $g_bExerciseHopsActive Then Return
    If Not Scene_IsSchool() Then
        Exercise_Reset()
        Return
    EndIf

    $g_fExerciseHopsMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fExerciseHopsMs < $g_iExerciseHopsDurationMs Then Return
    Exercise_Reset()
EndFunc

; Cuit le drapeau d'ecriture de chaque eleve pour la frame, en UN balayage des
; etats actifs, puis avance la frame commune. Hors classe il n'y a rien a cuire, et
; surtout plus personne ne doit etre marque : les ecrans qui rejouent un sprite
; d'eleve (bilan de cours, cartes) le dessineraient encore en train d'ecrire.
Func Exercise_UpdateWriting()
    If Not Scene_IsSchool() Then
        If UBound($g_aExerciseWriting) > 0 Then ReDim $g_aExerciseWriting[0]
        Return
    EndIf

    Local $iStudents = UBound($g_aStudents)
    If UBound($g_aExerciseWriting) <> $iStudents Then ReDim $g_aExerciseWriting[$iStudents]

    ; Deux marques par eleve dans le meme passage : l'etat « Exercice », et ce qui
    ; le rend insensible a tout (KO, endormi). Un eleve qui dort ne rend pas sa
    ; copie.
    Local $aBlocked[$iStudents]
    For $i = 0 To $iStudents - 1
        $g_aExerciseWriting[$i] = False
        $aBlocked[$i] = False
    Next

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $iStudent = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        If $iStudent < 0 Or $iStudent >= $iStudents Then ContinueLoop

        Local $iEtatId = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        Switch $iEtatId
            Case $STUDENT_ETAT_ID_EXERCISE
                $g_aExerciseWriting[$iStudent] = True
            Case $STUDENT_ETAT_ID_KO, $STUDENT_ETAT_ID_ASLEEP
                $aBlocked[$iStudent] = True
        EndSwitch
    Next

    ; L'eleve qui a perdu son etat mais dont le tick de perte de vie est encore en
    ; file continue d'ecrire (US #880) : depuis que les pertes s'etalent, l'etat
    ; expire des la passe de tour alors que le point de vie, lui, ne tombe que
    ; quelques centaines de ms plus tard. C'est cette perte qui arrete l'ecriture,
    ; pas la fin de l'etat.
    Skills_FlagPendingLifeLossStudents($STUDENT_ETAT_ID_EXERCISE, $g_aExerciseWriting)

    Local $iWriters = 0
    For $i = 0 To $iStudents - 1
        If Not $g_aExerciseWriting[$i] Then ContinueLoop
        ; La pose demande une table : un eleve debout (couloir, tableau, exclusion)
        ; garde la sienne.
        If $aBlocked[$i] Or Not $g_aStudents[$i][$STUDENT_SEATED] Then
            $g_aExerciseWriting[$i] = False
            ContinueLoop
        EndIf
        $iWriters += 1
    Next

    ; Plus personne n'ecrit : la frame repart de zero pour que la prochaine classe
    ; mise a l'exercice commence bien au premier trait de plume.
    If $iWriters = 0 Then
        $g_iExerciseWriteFrame = 0
        $g_fExerciseWriteMs = 0
        Return
    EndIf

    $g_fExerciseWriteMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fExerciseWriteMs < $EXERCISE_WRITE_FRAME_MS Then Return
    $g_fExerciseWriteMs -= $EXERCISE_WRITE_FRAME_MS
    $g_iExerciseWriteFrame = Mod($g_iExerciseWriteFrame + 1, $STUDENT_ARMS_WRITE_FRAME_COUNT)
EndFunc

;--- Pose d'ecriture (lue par le rendu) -------------------------------------

; Vrai si cet eleve doit etre dessine en train d'ecrire. Simple acces indexe : le
; drapeau est cuit une fois par frame par Exercise_UpdateWriting.
Func Exercise_IsStudentWriting($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aExerciseWriting) Then Return False
    Return $g_aExerciseWriting[$iStudent]
EndFunc

; Colonne de bras a dessiner pour un eleve qui ecrit, -1 s'il n'ecrit pas. La
; frame est commune a toute la classe : les copies se remplissent ensemble.
Func Exercise_GetStudentWriteArmsIndex($iStudent)
    If Not Exercise_IsStudentWriting($iStudent) Then Return -1
    Return $STUDENT_ARMS_WRITE_FIRST + $g_iExerciseWriteFrame
EndFunc

;--- Rendu du hop des eleves ------------------------------------------------

; True tant que la table porte un eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps de son hop seulement.
; Plusieurs tables sautent en meme temps, les departs etant tires dans une meme
; fenetre.
Func Exercise_IsHoppingTable($iTableIndex)
    Return (Exercise_GetHopProgress($iTableIndex) >= 0)
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de cette
; table (0 quand elle ne saute pas). Demi-sinus, sans composante horizontale :
; l'eleve est cueilli sur place. Arrondi signe : Int() tronque vers zero et
; ecraserait la moitie basse de la courbe (cf. issue #591).
Func Exercise_GetTableHopOffsetY($iTableIndex)
    Local $fProgress = Exercise_GetHopProgress($iTableIndex)
    If $fProgress < 0 Then Return 0

    Local $fScaled = -$EXERCISE_HOP_PX * Sin($EXERCISE_PI * $fProgress) * $WORLD_RENDER_SCALE
    If $fScaled >= 0 Then Return Int($fScaled + 0.5)
    Return -Int(-$fScaled + 0.5)
EndFunc

; Avancement du hop de l'eleve de cette table, dans [0, 1] -- ou -1 quand elle ne
; saute pas (hors sequence, table sans eleve de la file, ou hop pas encore commence
; / deja fini). Appelee par table ET par frame : le test de phase sort tout de
; suite hors sequence, et la file n'est jamais parcourue (correspondance cuite a
; l'armement).
Func Exercise_GetHopProgress($iTableIndex)
    If Not $g_bExerciseHopsActive Then Return -1
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aExerciseHopSlot) Then Return -1

    Local $iSlot = Int($g_aExerciseHopSlot[$iTableIndex])
    If $iSlot < 0 Then Return -1

    Local $fElapsed = $g_fExerciseHopsMs - Int($g_aExerciseHopStartMs[$iSlot])
    If $fElapsed < 0 Or $fElapsed >= $EXERCISE_HOP_MS Then Return -1
    Return ($fElapsed / $EXERCISE_HOP_MS)
EndFunc
