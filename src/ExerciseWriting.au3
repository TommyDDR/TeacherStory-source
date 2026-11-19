#include-once

; Pose d'ecriture de l'etat « Exercice » ($STUDENT_ETAT_ID_EXERCISE, US #878).
; L'eleve en « Travail personnel » ecrit de la meme facon (issue #1284,
; Student.hx l. 733 : atSeat() && is(SState.Book) -> setAnim(SA_Write)) ; ses
; etincelles sont semees par StudentStateFx.au3.
;
; La mise en scene du skill est une partition de l'original
; (SkillScore_BuildExercise, issue #1134). Ce qui reste ici n'est pas une mise en
; scene mais un RENDU D'ETAT : tout eleve qui porte « Exercice » ecrit, tant qu'il
; le porte (2 tours). La pose est deduite de l'etat de jeu comme les poses
; d'ennui, dans Student_GetCurrentArmsIndex, et non posee en surcharge
; d'expression. Trois consequences, toutes voulues :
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
;     s'etalent a $SEQUENCED_STEP_MS (US #880). L'etat expire donc AVANT que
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
;     toute la classe c'est le poste le plus cher : le recuit de glow est donc
;     saute pour l'eleve qui ecrit (cf. Student_EnsureCompositeUpper) et la
;     cadence est lente ($EXERCISE_WRITE_FRAME_MS).
;
; Le module est enregistre dans SkillAnimKit (sans ids) pour son update par frame,
; tenu HORS du bloc "ecole" : le drapeau doit retomber en quittant la classe.

;--- Constantes -------------------------------------------------------------

; Cadence de la pose d'ecriture ($STUDENT_ARMS_WRITE_FIRST, 6 frames en boucle),
; bien plus lente que celle des partitions ($SKS_WRITE_FRAME_MS) : elle dure deux
; tours entiers et sur toute la classe.
Global Const $EXERCISE_WRITE_FRAME_MS = 160

;--- Etat -------------------------------------------------------------------

; Drapeau par eleve, cuit une fois par frame, et la frame courante, commune a
; toute la classe.
Global $g_aExerciseWriting[0]
Global $g_iExerciseWriteFrame = 0
Global $g_fExerciseWriteMs = 0

;--- Avancee par frame ------------------------------------------------------

; Nouveau cours : les poses d'ecriture tombent avec les etats de l'ancienne classe.
Func Exercise_ResetForNewCourse()
    ReDim $g_aExerciseWriting[0]
    $g_iExerciseWriteFrame = 0
    $g_fExerciseWriteMs = 0
EndFunc

Func Exercise_Update()
    Exercise_UpdateWriting()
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
            Case $STUDENT_ETAT_ID_EXERCISE, $STUDENT_ETAT_ID_PERSONAL_WORK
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
