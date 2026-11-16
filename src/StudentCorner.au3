#include-once
#include "CornerSpot.au3"

; L'eleve « Au coin » (etat $STUDENT_ETAT_ID_CORNER, issue #1135).
;
; La mise en scene du skill « Au coin ! » est une partition de l'original
; (SkillScore_BuildToTheCorner). Ce module joue ce que l'original met dans ses
; journaux : L_CornerStart (l'eleve marche jusqu'a un coin libre et y reste) et
; L_CornerEnd (il regagne sa place a la fin de la punition).
;
; Comme « Exercice » (ExerciseWriting.au3), c'est un RENDU D'ETAT et non une
; suite d'evenements : chaque frame, la position de l'eleve est reconciliee avec
; l'etat qu'il porte.
;   - il porte l'etat et il est assis : il part au premier coin libre ;
;   - il tient un coin et a perdu l'etat : il regagne sa place.
; Tous les chemins qui retirent l'etat (fin de la punition, nettoyage d'etats,
; changement de cours) ramenent donc l'eleve sans etre branches un par un. Une
; marche soldee d'un coup (StudentWalk_FinishAll, avant une sauvegarde) le rassoit
; a sa place : s'il porte encore l'etat, il repart au coin a la frame suivante.
;
; Le module ne prend jamais la main sur un eleve qu'un autre deplacement a deja
; pris (marche, sortie, retard, exclusion), et rien ne part pendant les
; cinematiques de classe qui placent elles-memes les eleves (arrivee, sortie de
; fin de cours, ou tous -- coin compris -- courent a la porte).

;--- Etat -------------------------------------------------------------------

; Eleve qui tient chaque coin (CornerSpot_GetGrid), -1 = libre. Un coin est tenu
; de l'instant ou l'eleve part jusqu'a celui ou il en repart.
Global $g_aStudentCornerOccupant[$CORNER_SPOT_COUNT] = [-1, -1]

;--- Cycle de vie -----------------------------------------------------------

; Nouveau cours : les eleves sont rassis par StudentWalk_FinishAll au changement
; de scene ; les coins sont oublies avec la classe qui s'en va.
Func StudentCorner_ResetForNewCourse()
    For $i = 0 To $CORNER_SPOT_COUNT - 1
        $g_aStudentCornerOccupant[$i] = -1
    Next
EndFunc

; Hook de mise a jour du registre (bloc « ecole » de Game_Update).
Func StudentCorner_Update()
    If Not Scene_IsSchool() Then Return
    StudentCorner_ReleaseCorners()
    If StudentCorner_IsClassLeaving() Then Return
    StudentCorner_SendPunishedStudents()
EndFunc

;--- Retour a la place ------------------------------------------------------

; Libere chaque coin dont l'eleve n'y est plus tenu, et renvoie a sa place celui
; qui a perdu l'etat.
Func StudentCorner_ReleaseCorners()
    For $i = 0 To $CORNER_SPOT_COUNT - 1
        Local $iStudent = Int($g_aStudentCornerOccupant[$i])
        If $iStudent < 0 Then ContinueLoop
        If Not StudentCorner_IsHeldInCorner($iStudent) Then
            ; Plus a nous : rassis d'un coup, parti a la porte, retire de la classe.
            $g_aStudentCornerOccupant[$i] = -1
            ContinueLoop
        EndIf
        If State_StudentHasEtat($iStudent, $STUDENT_ETAT_ID_CORNER) Then ContinueLoop
        ; L_CornerEnd : s.seatBack().
        $g_aStudentCornerOccupant[$i] = -1
        StudentCorner_WalkBackToSeat($iStudent, $i)
    Next
EndFunc

; Vrai tant que l'eleve marche vers son coin ou s'y tient debout : son marcheur
; est celui que ce module a cree (mode STAND_ON_ARRIVAL, puis STANDING a
; l'arrivee). Une sortie (RUN) ou une rassise (marcheur retire) le rend au jeu.
Func StudentCorner_IsHeldInCorner($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return False
    Local $iMode = Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE])
    Return ($iMode = $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL Or $iMode = $STUDENT_EXIT_MODE_STANDING)
EndFunc

Func StudentCorner_WalkBackToSeat($iStudent, $iCorner)
    Local $aGrid[0][2]
    Local $iGridCount = CornerSpot_BuildPathToSeat($iCorner, Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$iStudent][$STUDENT_COL]), $STUDENT_WALK_CORRIDOR_ROW_OFFSET, _
            $STUDENT_WALK_DIAGONAL_COL_OFFSET, $aGrid)
    ; Le chemin part de la position COURANTE (l'eleve n'est peut-etre pas encore
    ; arrive au coin), puis rejoint le squelette au long du mur.
    Local $fRow = 0, $fCol = 0
    If $iGridCount = 0 Or Not StudentWalk_AnchorToGrid(Number($g_aStudents[$iStudent][$STUDENT_WORLD_X]), _
            Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y]), $fRow, $fCol) Then
        StudentWalk_SeatStudent($iStudent)
        StudentWalk_RemoveWalker(StudentWalk_FindWalkerIndex($iStudent))
        Return
    EndIf
    $aGrid[0][0] = $fRow
    $aGrid[0][1] = $fCol
    StudentCorner_CommitGridWalk($iStudent, $aGrid, $iGridCount, $STUDENT_EXIT_MODE_NONE)
EndFunc

;--- Depart au coin ---------------------------------------------------------

; L_CornerStart : getStudent(sid).goto(c), c = premier coin libre.
Func StudentCorner_SendPunishedStudents()
    For $iStudent = 0 To UBound($g_aStudents) - 1
        If Not State_StudentHasEtat($iStudent, $STUDENT_ETAT_ID_CORNER) Then ContinueLoop
        If Not StudentCorner_CanLeaveSeat($iStudent) Then ContinueLoop
        Local $iCorner = CornerSpot_PickFree($g_aStudentCornerOccupant)
        ; Les deux coins sont pris : l'original plante, l'eleve reste a sa place.
        If $iCorner = $CORNER_SPOT_NONE Then Return
        If StudentCorner_WalkToCorner($iStudent, $iCorner) Then $g_aStudentCornerOccupant[$iCorner] = $iStudent
    Next
EndFunc

; L'eleve est a sa table, libre de tout autre deplacement, et present en classe.
Func StudentCorner_CanLeaveSeat($iStudent)
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return False
    If StudentWalk_FindWalkerIndex($iStudent) >= 0 Then Return False
    If Student_IsExcluded($iStudent) Or Student_IsAtToilet($iStudent) Or Student_IsLate($iStudent) Then Return False
    For $i = 0 To $CORNER_SPOT_COUNT - 1
        If Int($g_aStudentCornerOccupant[$i]) = $iStudent Then Return False
    Next
    Return True
EndFunc

Func StudentCorner_WalkToCorner($iStudent, $iCorner)
    Local $aGrid[0][2]
    Local $iGridCount = CornerSpot_BuildPathToCorner(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$iStudent][$STUDENT_COL]), $iCorner, $STUDENT_WALK_CORRIDOR_ROW_OFFSET, _
            $STUDENT_WALK_DIAGONAL_COL_OFFSET, $aGrid)
    If $iGridCount = 0 Then Return False
    Return StudentCorner_CommitGridWalk($iStudent, $aGrid, $iGridCount, $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL)
EndFunc

; Squelette grille -> waypoints arrondis -> marcheur, comme toute marche d'eleve.
Func StudentCorner_CommitGridWalk($iStudent, ByRef $aGrid, $iGridCount, $iExitMode)
    Local $aSkeleton[$iGridCount][2]
    Local $iCount = 0
    For $i = 0 To $iGridCount - 1
        StudentWalk_AppendGridPoint($aSkeleton, $iCount, $aGrid[$i][0], $aGrid[$i][1])
    Next
    Local $aPath[$STUDENT_WALK_MAX_POINTS][2]
    Local $iPoints = 0
    StudentWalk_EmitWaypointsFromGrid($aSkeleton, $iCount, $aPath, $iPoints)
    If $iPoints = 0 Then Return False
    StudentWalk_CommitWalkerPath($iStudent, $aPath, $iPoints, $iExitMode)
    Return True
EndFunc

; Personne ne part au coin pendant une cinematique de classe qui place elle-meme
; les eleves : sortie de fin de cours (tous courent a la porte), arrivee (tous se
; levent puis se rassoient). Seule la cinematique d'un skill le laisse partir --
; c'est pendant celle d'« Au coin ! » qu'il se met en route.
Func StudentCorner_IsClassLeaving()
    If UBound($g_aStudentPendingExits) > 0 Then Return True
    If School_IsCourseEndCutsceneRunning() Then Return True
    Return (TeacherCutscene_IsActive() And Not SkillCast_IsActive())
EndFunc
