#include-once

; ============================================================================
; Navigation en classe (US #1160) : la grille de l'original branchee sur la scene
; ----------------------------------------------------------------------------
; Depuis l'US #1165, la meme grille sert la salle des profs et la maison
; (NavRoom.au3 : leurs grilles, leur calage et leurs reperes) : les fonctions
; NavClass_* travaillent sur la salle active, classe ou hors classe. Les reperes
; $NAV_SPOT_* restent ceux de la classe.
; Un seul pathfinding (NavGrid.au3) et un seul moteur de deplacement
; (NavMover.au3) pour tous les acteurs de la classe. Ce module les relie a la
; scene : il construit la grille de la salle active (murs, tables, bureau, decor),
; tient les couts des sieges occupes, convertit les positions en cases vers le
; monde (pieds de James, ancre des eleves : les deux espaces de la classe ne se
; convertissent qu'ici), et deplace James.
;
; Grille (Manager.initPathFinders) : la salle de classe fait 12 x 12 cases, la
; porte est en (1, 9). Obstacles : la case devant chaque chaise (x, y + 1) -- la
; table --, le bureau (DESK.x, DESK.y - 1), les murs et le decor de la salle
; qui touche le sol. Les chaises restent passables.
; ============================================================================

Global Const $NAV_CLASS_RWID = 12
Global Const $NAV_CLASS_RHEI = 12
Global Const $NAV_CLASS_EXIT_X = 1
Global Const $NAV_CLASS_EXIT_Y = 9

; Vitesses de l'original, en cases par image (30 images/s ; 1 case = 15,65
; unites monde : 0.15 case/image ~ 70 unites/s).
Global Const $NAV_SPEED_TEACHER = 0.15          ; Teacher : speed
Global Const $NAV_MIN_SPEED_TEACHER = 0.05      ; Teacher : minSpeed
Global Const $NAV_SPEED_STUDENT_BASE = 0.14     ; Student : 0.14 + random x 0.09
Global Const $NAV_SPEED_STUDENT_RANGE = 0.09
Global Const $NAV_MIN_SPEED_STUDENT = 0.13      ; minSpeed d'Iso
Global Const $NAV_SPEED_HELPER = 0.15           ; Helper
Global Const $NAV_MIN_SPEED_HELPER = 0.065
Global Const $NAV_SPEED_LIVREUR = 0.3           ; Livreur
Global Const $NAV_SPEED_ISO = 0.2               ; defaut d'Iso
Global Const $NAV_MIN_SPEED_ISO = 0.13

; Positions de James dans les cases (Teacher.setInCasePos, Manager.hx l. 825).
Global Const $NAV_TEACHER_BOARD_XR = 0.5        ; au tableau
Global Const $NAV_TEACHER_BOARD_YR = 0.9
Global Const $NAV_TEACHER_TABLE_SIDE_XR = 0.7   ; a cote d'une table (x + 1, y + 1)
Global Const $NAV_TEACHER_TABLE_SIDE_YR = 0.5
Global Const $NAV_TEACHER_CHAIR_XR = 0.5        ; sur une chaise (x, y)
Global Const $NAV_TEACHER_CHAIR_YR = 0.3
Global Const $NAV_TEACHER_BIN_XR = 0.8          ; devant la corbeille (DESK.x + 1, DESK.y - 1)
Global Const $NAV_TEACHER_BIN_YR = 0.5

; Couleurs de l'affichage de debug (F8 en classe).
Global Const $NAV_DEBUG_BLOCKED_COLOR = 0x99E03030
Global Const $NAV_DEBUG_FREE_COLOR = 0x33FFFF66
Global Const $NAV_DEBUG_SEAT_COLOR = 0x8830A0FF
Global Const $NAV_DEBUG_PATH_COLOR = 0xCC40FF60
; Police des coordonnees de case (issue #1311).
Global Const $NAV_DEBUG_LABEL_FONT = 1

; Grille construite pour cette disposition (salle active + tables).
Global $g_sNavClassSignature = ""
; Cases de sieges marquees occupees a la derniere recherche (a effacer).
Global $g_aNavClassMarkedSeats[0][2]
; Mover de James.
Global $g_iNavClassTeacherMover = -1
; Affichage de debug de la grille (#if debug de l'original).
Global $g_bNavClassDebug = False
Global $g_bNavClassDebugKeyDown = False
; Calque en cache de la grille de debug (issue #1311) : bitmap, cle, point monde
; de son coin haut-gauche et taille a l'ecran.
Global $g_hNavDebugGridBmp = 0
Global $g_sNavDebugGridKey = ""
Global $g_iNavDebugGridWorldX = 0
Global $g_iNavDebugGridWorldY = 0
Global $g_iNavDebugGridW = 0
Global $g_iNavDebugGridH = 0

; ============================================================================
; Construction de la grille
; ============================================================================

; Reconstruit la grille si la salle active ou la disposition des tables a change
; depuis la derniere recherche (la cle est recalculee a chaque appel : 24
; tables au plus).
Func NavClass_EnsureGrid()
    Local $iSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    If NavRoom_HasGrid($iSceneType) Then
        Local $sRoomSig = "room:" & $iSceneType
        If $sRoomSig == $g_sNavClassSignature Then Return
        $g_sNavClassSignature = $sRoomSig
        ReDim $g_aNavClassMarkedSeats[0][2]
        NavRoom_Build($iSceneType)
        Return
    EndIf
    Local $sSig = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) & ":"
    For $i = 0 To UBound($g_aTables) - 1
        $sSig &= Int($g_aTables[$i][$TABLE_ROW]) & "," & Int($g_aTables[$i][$TABLE_COL]) & ";"
    Next
    If $sSig == $g_sNavClassSignature Then Return
    $g_sNavClassSignature = $sSig
    NavClass_Build()
EndFunc

; Force la reconstruction a la prochaine recherche.
Func NavClass_Invalidate()
    $g_sNavClassSignature = ""
EndFunc

Func NavClass_Build()
    NavGrid_Init($NAV_CLASS_RWID, $NAV_CLASS_RHEI, $NAV_CLASS_EXIT_X, $NAV_CLASS_EXIT_Y, False)
    ReDim $g_aNavClassMarkedSeats[0][2]

    Local $iBoardX = 0, $iBoardY = 0
    NavGrid_GetPoint($NAV_POINT_BOARD, $iBoardX, $iBoardY)
    NavGrid_SetTeacherInCase($iBoardX, $iBoardY, $NAV_TEACHER_BOARD_XR, $NAV_TEACHER_BOARD_YR)

    ; Tables d'eleves : la table bloque la case devant la chaise.
    Local $iSeatX = 0, $iSeatY = 0
    For $i = 0 To UBound($g_aTables) - 1
        NavGrid_SeatCell(Int($g_aTables[$i][$TABLE_ROW]), Int($g_aTables[$i][$TABLE_COL]), $iSeatX, $iSeatY)
        NavGrid_SetBlocked($iSeatX, $iSeatY + 1, True)
        NavGrid_SetTeacherInCase($iSeatX + 1, $iSeatY + 1, $NAV_TEACHER_TABLE_SIDE_XR, $NAV_TEACHER_TABLE_SIDE_YR)
        NavGrid_SetTeacherInCase($iSeatX, $iSeatY, $NAV_TEACHER_CHAIR_XR, $NAV_TEACHER_CHAIR_YR)
    Next

    ; Bureau de James et corbeille.
    Local $iDeskX = 0, $iDeskY = 0
    NavGrid_GetPoint($NAV_POINT_DESK, $iDeskX, $iDeskY)
    NavGrid_SetBlocked($iDeskX, $iDeskY - 1, True)
    NavGrid_SetTeacherInCase($iDeskX + 1, $iDeskY - 1, $NAV_TEACHER_BIN_XR, $NAV_TEACHER_BIN_YR)

    ; Decor qui touche le sol, releve sur le calque des salles : chaque salle
    ; reprend le mobilier de l'une des salles de l'original.
    Switch Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
        Case 1
            ; Maths : piles de feuilles (4, 9), projecteur et feuilles (9, 9).
            NavGrid_SetBlocked(4, 9, True)
            NavGrid_SetBlocked(9, 9, True)
        Case 2
            ; Sciences : projecteur (3, 10), table d'eleve (7, 9).
            NavGrid_SetBlocked(3, 10, True)
            NavGrid_SetBlocked(7, 9, True)
        Case Else
            ; Histoire : bureau de l'ordinateur (1, 11), globe (10, 10).
            NavGrid_SetBlocked(1, 11, True)
            NavGrid_SetBlocked(10, 10, True)
    EndSwitch
EndFunc

; Couts des sieges : 8 sur la case d'un eleve assis (getStudentBySeat).
Func NavClass_RefreshSeatCosts()
    If Not Scene_IsSchool() Then Return
    For $i = 0 To UBound($g_aNavClassMarkedSeats) - 1
        NavGrid_SetSeat($g_aNavClassMarkedSeats[$i][0], $g_aNavClassMarkedSeats[$i][1], False)
    Next
    Local $iCount = 0
    Local $aMarked[UBound($g_aStudents) + 1][2]
    Local $iX = 0, $iY = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then ContinueLoop
        If Not NavClass_GetStudentSeatCell($i, $iX, $iY) Then ContinueLoop
        NavGrid_SetSeat($iX, $iY, True)
        $aMarked[$iCount][0] = $iX
        $aMarked[$iCount][1] = $iY
        $iCount += 1
    Next
    ReDim $aMarked[$iCount][2]
    $g_aNavClassMarkedSeats = $aMarked
EndFunc

; Chemin dans la grille de la salle active (une recherche par goto, jamais par
; frame). Rend le nombre de cases, 0 si l'acteur doit etre pose directement.
Func NavClass_FindPath($iFromX, $iFromY, $iToX, $iToY, $iActor, ByRef $aPath)
    NavClass_EnsureGrid()
    NavClass_RefreshSeatCosts()
    Perf_Begin($PERF_SECTION_NAV_PATH)
    Local $iCount = NavGrid_FindPath($iFromX, $iFromY, $iToX, $iToY, $iActor, $aPath)
    Perf_End($PERF_SECTION_NAV_PATH)
    Return $iCount
EndFunc

; ============================================================================
; Reperes : cases <-> monde
; ============================================================================

Func NavClass_GetOrigin(ByRef $iX, ByRef $iY)
    Local $iSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    If NavRoom_HasGrid($iSceneType) Then
        NavRoom_GetOrigin($iSceneType, $iX, $iY)
        Return
    EndIf
    Scene_GetActiveClassroomGridOrigin($iX, $iY)
EndFunc

; Position en cases -> pieds monde (estrade comprise, en classe).
Func NavClass_CaseToFeet($fX, $fY, ByRef $fWorldX, ByRef $fWorldY)
    Local $iOx = 0, $iOy = 0
    NavClass_GetOrigin($iOx, $iOy)
    Local $iHeight = 0
    If Scene_IsSchool() Then $iHeight = NavGrid_ClassHeight(NavGrid_CellOf($fX), NavGrid_CellOf($fY))
    NavGrid_CaseToFeet($fX, $fY, $iOx, $iOy, $fWorldX, $fWorldY, $iHeight)
EndFunc

; Pieds monde -> position en cases.
Func NavClass_FeetToCase($fWorldX, $fWorldY, ByRef $fX, ByRef $fY)
    Local $iOx = 0, $iOy = 0
    NavClass_GetOrigin($iOx, $iOy)
    If Scene_IsSchool() Then
        NavGrid_FeetToCaseOnFloor($fWorldX, $fWorldY, $iOx, $iOy, $fX, $fY)
    Else
        NavGrid_FeetToCase($fWorldX, $fWorldY, $iOx, $iOy, $fX, $fY)
    EndIf
EndFunc

; Case la plus proche d'un point des pieds.
Func NavClass_FeetToCell($fWorldX, $fWorldY, ByRef $iX, ByRef $iY)
    Local $fX = 0, $fY = 0
    NavClass_FeetToCase($fWorldX, $fWorldY, $fX, $fY)
    $iX = NavGrid_CellOf($fX)
    $iY = NavGrid_CellOf($fY)
EndFunc

; Ancre d'un eleve (coin de son composite) <-> position en cases.
Func NavClass_CaseToStudentAnchor($fX, $fY, ByRef $fAnchorX, ByRef $fAnchorY)
    NavClass_CaseToFeet($fX, $fY, $fAnchorX, $fAnchorY)
    $fAnchorX += $NAV_STUDENT_ANCHOR_FROM_FEET_X
    $fAnchorY += $NAV_STUDENT_ANCHOR_FROM_FEET_Y
EndFunc

Func NavClass_StudentAnchorToCase($fAnchorX, $fAnchorY, ByRef $fX, ByRef $fY)
    NavClass_FeetToCase($fAnchorX - $NAV_STUDENT_ANCHOR_FROM_FEET_X, $fAnchorY - $NAV_STUDENT_ANCHOR_FROM_FEET_Y, $fX, $fY)
EndFunc

; Point d'arret de James dans une case (sa position dans la case comprise).
Func NavClass_TeacherCellFeet($iX, $iY, ByRef $fWorldX, ByRef $fWorldY)
    NavClass_EnsureGrid()
    Local $fXr = 0.5, $fYr = 0.5
    NavGrid_GetTeacherInCase($iX, $iY, $fXr, $fYr)
    NavClass_CaseToFeet($iX - 0.5 + $fXr, $iY - 0.5 + $fYr, $fWorldX, $fWorldY)
EndFunc

; Case d'un repere de la classe ($NAV_SPOT_*).
Func NavClass_SpotCell($iSpot, ByRef $iX, ByRef $iY)
    NavClass_EnsureInit()
    Local $fXr = 0, $fYr = 0
    Return NavGrid_GetClassSpot($iSpot, $iX, $iY, $fXr, $fYr)
EndFunc

; Grille construite au moins une fois (les reperes en dependent ; la salle de
; classe a toujours les memes dimensions). Moins cher que NavClass_EnsureGrid :
; sert aux lectures par frame (acteurs du couloir, assistant etranger).
Func NavClass_EnsureInit()
    If $g_sNavClassSignature = "" Then NavClass_EnsureGrid()
EndFunc

; Point des pieds d'un repere : sa position dans la case, ou celle de James.
Func NavClass_SpotFeet($iSpot, ByRef $fWorldX, ByRef $fWorldY)
    NavClass_EnsureInit()
    Local $iX = 0, $iY = 0, $fXr = 0, $fYr = 0
    If Not NavGrid_GetClassSpot($iSpot, $iX, $iY, $fXr, $fYr) Then
        $fWorldX = 0
        $fWorldY = 0
        Return False
    EndIf
    If $fXr < 0 Then
        NavClass_TeacherCellFeet($iX, $iY, $fWorldX, $fWorldY)
    Else
        NavClass_CaseToFeet($iX - 0.5 + $fXr, $iY - 0.5 + $fYr, $fWorldX, $fWorldY)
    EndIf
    Return True
EndFunc

Func NavClass_SpotFeetX($iSpot)
    Local $fX = 0, $fY = 0
    NavClass_SpotFeet($iSpot, $fX, $fY)
    Return Round($fX)
EndFunc

Func NavClass_SpotFeetY($iSpot)
    Local $fX = 0, $fY = 0
    NavClass_SpotFeet($iSpot, $fX, $fY)
    Return Round($fY)
EndFunc

; Ancre d'eleve posee sur un repere (centre de la case, ou sa position fixee).
Func NavClass_SpotStudentAnchor($iSpot, ByRef $fAnchorX, ByRef $fAnchorY)
    NavClass_EnsureInit()
    Local $iX = 0, $iY = 0, $fXr = 0, $fYr = 0
    If Not NavGrid_GetClassSpot($iSpot, $iX, $iY, $fXr, $fYr) Then Return False
    If $fXr < 0 Then
        $fXr = $NAV_INCASE_DEFAULT
        $fYr = $NAV_INCASE_DEFAULT
    EndIf
    NavClass_CaseToStudentAnchor($iX - 0.5 + $fXr, $iY - 0.5 + $fYr, $fAnchorX, $fAnchorY)
    Return True
EndFunc

; Case du siege d'un eleve (sa place logique).
Func NavClass_GetStudentSeatCell($iStudent, ByRef $iX, ByRef $iY)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    Local $iRow = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    Local $iCol = Int($g_aStudents[$iStudent][$STUDENT_COL])
    If Scene_FindTableIndex($iRow, $iCol) < 0 Then Return False
    NavGrid_SeatCell($iRow, $iCol, $iX, $iY)
    Return True
EndFunc

; Eleve assis sur la case (getStudentAt), -1 sinon.
Func NavClass_GetSeatedStudentAt($iX, $iY)
    Local $iSx = 0, $iSy = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then ContinueLoop
        If Not NavClass_GetStudentSeatCell($i, $iSx, $iSy) Then ContinueLoop
        If $iSx = $iX And $iSy = $iY Then Return $i
    Next
    Return -1
EndFunc

; Case « tout pres » d'un eleve (Student.getClosePoint, l. 329) : a sa gauche
; (x - 1) quand un eleve occupe sa droite et que la gauche est libre, sinon a
; sa droite (x + 1).
Func NavClass_GetClosePoint($iStudent, ByRef $iX, ByRef $iY)
    If Not NavClass_GetStudentSeatCell($iStudent, $iX, $iY) Then Return False
    NavClass_EnsureGrid()
    If NavClass_GetSeatedStudentAt($iX + 1, $iY) >= 0 And Not NavGrid_IsBlocked($iX - 1, $iY, $NAV_ACTOR_TEACHER) Then
        $iX -= 1
    Else
        $iX += 1
    EndIf
    Return True
EndFunc

; Vitesse propre d'un eleve, tiree une fois (0.14 + aleatoire x 0.09).
Global $g_aNavClassStudentSpeed[0]

Func NavClass_GetStudentSpeed($iStudent)
    If $iStudent < 0 Then Return $NAV_SPEED_STUDENT_BASE
    If $iStudent >= UBound($g_aNavClassStudentSpeed) Then
        Local $iOld = UBound($g_aNavClassStudentSpeed)
        ReDim $g_aNavClassStudentSpeed[$iStudent + 1]
        For $i = $iOld To $iStudent
            $g_aNavClassStudentSpeed[$i] = $NAV_SPEED_STUDENT_BASE + Random() * $NAV_SPEED_STUDENT_RANGE
        Next
    EndIf
    Return $g_aNavClassStudentSpeed[$iStudent]
EndFunc

; Nouvelle classe : chaque eleve retire sa vitesse.
Func NavClass_ResetStudentSpeeds()
    ReDim $g_aNavClassStudentSpeed[0]
EndFunc

; ============================================================================
; Acteurs : goto generique
; ============================================================================

; Recale un mover sur une position en cases quand elle ne colle plus a la
; sienne (acteur teleporte, deplace par une mise en scene...). Un acteur en
; marche qu'on n'a pas touche garde son elan.
Func NavClass_SyncMover($iMover, $fX, $fY)
    Local $fMx = 0, $fMy = 0
    If NavMover_GetPos($iMover, $fMx, $fMy) Then
        If Abs($fMx - $fX) < 0.02 And Abs($fMy - $fY) < 0.02 Then Return
    EndIf
    NavMover_Place($iMover, $fX, $fY)
EndFunc

; Lance le mover vers la case ($iToX, $iToY) depuis la position en cases
; ($fFromX, $fFromY) (Iso.goto). Rend False quand l'acteur est pose directement
; sur la cible : chemin vide, cible inatteignable, ou animations coupees (le
; turbo de l'original).
Func NavClass_MoverGoto($iMover, $fFromX, $fFromY, $iToX, $iToY, $iActor, $fMul = 1.0, $fAutoRun = 0)
    If Not NavMover_IsValid($iMover) Then Return False
    NavClass_SyncMover($iMover, $fFromX, $fFromY)
    If Anim_IsDisabled() Then
        NavMover_PlaceCell($iMover, $iToX, $iToY)
        Return False
    EndIf
    Local $iCx = 0, $iCy = 0
    NavMover_GetCell($iMover, $iCx, $iCy)
    Local $aPath[0][2]
    Local $iCount = NavClass_FindPath($iCx, $iCy, $iToX, $iToY, $iActor, $aPath)
    If $iCount = 0 Then
        ; Deja dans la case : il s'y recentre ; sinon (inatteignable), il y est pose.
        If $iCx = $iToX And $iCy = $iToY Then
            Local $aHere[1][2] = [[$iToX, $iToY]]
            NavMover_FollowPath($iMover, $aHere, 1, $fMul)
            Return True
        EndIf
        NavMover_PlaceCell($iMover, $iToX, $iToY)
        Return False
    EndIf
    ; autoRun (Iso.goto) : un long trajet se fait au trot.
    NavMover_FollowPath($iMover, $aPath, $iCount, NavGrid_TripMul($fMul, $fAutoRun, $iCount))
    Return True
EndFunc

; Delta de frame borne pour les deplacements (meme borne que les autres
; marcheurs : 50 ms au plus).
Func NavClass_GetDeltaMs()
    Return Engine_GetMoveDeltaSeconds() * 1000
EndFunc

; Sens d'un pas (dx, dy en cases) a l'ecran : True s'il va vers la droite.
Func NavClass_StepGoesRight($iDx, $iDy)
    Return (($iDx - $iDy) > 0)
EndFunc

; Sens d'un pas a l'ecran : True s'il monte (dos tourne).
Func NavClass_StepGoesUp($iDx, $iDy)
    Return (($iDx + $iDy) < 0)
EndFunc

; ============================================================================
; James
; ============================================================================

Func NavClass_GetTeacherMover()
    If Not NavMover_IsValid($g_iNavClassTeacherMover) Then
        $g_iNavClassTeacherMover = NavMover_Create($NAV_SPEED_TEACHER, $NAV_MIN_SPEED_TEACHER, $NAV_INCASE_MODE_TEACHER)
    EndIf
    Return $g_iNavClassTeacherMover
EndFunc

; Position courante de James en cases.
Func NavClass_GetTeacherCase(ByRef $fX, ByRef $fY)
    NavClass_FeetToCase($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y], $fX, $fY)
EndFunc

; Case ou se tient James.
Func NavClass_GetTeacherCell(ByRef $iX, ByRef $iY)
    Local $iMover = NavClass_GetTeacherMover()
    Local $fWx = 0, $fWy = 0
    Local $fX = 0, $fY = 0
    NavMover_GetPos($iMover, $fX, $fY)
    NavClass_CaseToFeet($fX, $fY, $fWx, $fWy)
    If Abs($fWx - $g_tScene[$SCENE_PROF_X]) < 0.5 And Abs($fWy - $g_tScene[$SCENE_PROF_Y]) < 0.5 Then
        NavMover_GetCell($iMover, $iX, $iY)
        Return
    EndIf
    NavClass_FeetToCell($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y], $iX, $iY)
EndFunc

; Recale le mover de James sur sa position monde si quelqu'un l'a deplace.
Func NavClass_SyncTeacher()
    Local $iMover = NavClass_GetTeacherMover()
    Local $fX = 0, $fY = 0
    NavMover_GetPos($iMover, $fX, $fY)
    Local $fWx = 0, $fWy = 0
    NavClass_CaseToFeet($fX, $fY, $fWx, $fWy)
    If Abs($fWx - $g_tScene[$SCENE_PROF_X]) < 0.5 And Abs($fWy - $g_tScene[$SCENE_PROF_Y]) < 0.5 Then Return
    NavClass_GetTeacherCase($fX, $fY)
    NavMover_Place($iMover, $fX, $fY)
EndFunc

; teacher.goto(case, mult) : rend True si James se met en marche, False s'il
; est pose directement sur la cible (chemin vide, inatteignable, turbo).
Func NavClass_TeacherGotoCell($iX, $iY, $fMul = 1.0)
    NavClass_EnsureGrid()
    NavClass_SyncTeacher()
    Local $iMover = NavClass_GetTeacherMover()
    ; Hors classe (Manager.hx l. 822) : James marche a x 0.7 et trottine sur
    ; les longs trajets (autoRun 1.5).
    Local $fSpeed = $NAV_SPEED_TEACHER
    Local $fAutoRun = 0
    If Not Scene_IsSchool() Then
        $fSpeed *= $NAV_OFFCLASS_TEACHER_SPEED_MUL
        $fAutoRun = $NAV_AUTORUN_MUL
    EndIf
    NavMover_SetSpeed($iMover, $fSpeed, $NAV_MIN_SPEED_TEACHER)
    Local $fX = 0, $fY = 0
    NavMover_GetPos($iMover, $fX, $fY)
    If NavClass_MoverGoto($iMover, $fX, $fY, $iX, $iY, $NAV_ACTOR_TEACHER, $fMul, $fAutoRun) Then Return True
    NavClass_WriteTeacherWorld()
    NavClass_TeacherOnArrive()
    Return False
EndFunc

; Pose James dans une case, a sa position dans la case (setPos + turbo).
Func NavClass_TeacherPlaceCell($iX, $iY)
    NavClass_EnsureGrid()
    Local $iMover = NavClass_GetTeacherMover()
    NavMover_PlaceCell($iMover, $iX, $iY)
    NavClass_WriteTeacherWorld()
EndFunc

Func NavClass_TeacherCancel()
    If NavMover_IsValid($g_iNavClassTeacherMover) Then NavMover_Cancel($g_iNavClassTeacherMover)
EndFunc

Func NavClass_TeacherIsMoving()
    Return NavMover_IsMoving($g_iNavClassTeacherMover)
EndFunc

; Case visee par le dernier deplacement de James.
Func NavClass_GetTeacherTarget(ByRef $iX, ByRef $iY)
    Return NavMover_GetTarget(NavClass_GetTeacherMover(), $iX, $iY)
EndFunc

; Resolveurs des steps MOVE_RESOLVED (US #1161) : la case de James decalee de
; (dx, dy) -- gotoXY(cx + dx, cy + dy) --, ou sa colonne jusqu'a la rangee y --
; gotoXY(cx, y). Rendent le point d'arret, en pieds.
Func NavClass_ResolveTeacherCellOffset($iDx = 0, $iDy = 0)
    Local $iX = 0, $iY = 0
    NavClass_GetTeacherCell($iX, $iY)
    Return NavClass_CellFeetPath($iX + Int($iDx), $iY + Int($iDy))
EndFunc

Func NavClass_ResolveTeacherCellToY($iY = 0, $iUnused = 0)
    #forceref $iUnused
    Local $iX = 0, $iCy = 0
    NavClass_GetTeacherCell($iX, $iCy)
    Return NavClass_CellFeetPath($iX, Int($iY))
EndFunc

; Chemin d'un seul point : le point d'arret de James dans la case.
Func NavClass_CellFeetPath($iX, $iY)
    Local $fWx = 0, $fWy = 0
    NavClass_TeacherCellFeet($iX, $iY, $fWx, $fWy)
    Local $aPath[1][2] = [[$fWx, $fWy]]
    Return $aPath
EndFunc

; Une image de marche de James. Rend True quand il est arrive (ou ne marchait
; pas). $bWalkAnim : pose l'animation de marche selon le sens du pas (un step
; qui garde l'animation courante passe False).
Func NavClass_TeacherUpdate($bWalkAnim = True)
    Local $iMover = NavClass_GetTeacherMover()
    If Not NavMover_IsMoving($iMover) Then Return True
    Local $fDeltaMs = NavClass_GetDeltaMs()
    Local $bArrived = NavMover_Update($iMover, $fDeltaMs)
    NavClass_WriteTeacherWorld()
    ; Cadence du clip de marche a la vitesse de l'image (US #1162).
    Teacher_AdvanceWalkCadence(NavMover_GetCurrentSpeed($iMover), $fDeltaMs)
    If NavMover_IsMoving($iMover) And Not $bArrived Then
        Local $iDx = 0, $iDy = 0
        NavMover_GetDir($iMover, $iDx, $iDy)
        If $iDx <> 0 Or $iDy <> 0 Then
            $g_tScene[$SCENE_PROF_FACING_BACK] = NavClass_StepGoesUp($iDx, $iDy)
            $g_tScene[$SCENE_PROF_FLIP_X] = Not NavClass_StepGoesRight($iDx, $iDy)
        EndIf
        If $bWalkAnim Then Teacher_ApplyWalkAnimation()
        Teacher_UpdateAnimationFrame()
        Return False
    EndIf
    NavClass_TeacherOnArrive()
    Return True
EndFunc

Func NavClass_WriteTeacherWorld()
    Local $fX = 0, $fY = 0
    NavMover_GetPos(NavClass_GetTeacherMover(), $fX, $fY)
    Local $fWx = 0, $fWy = 0
    NavClass_CaseToFeet($fX, $fY, $fWx, $fWy)
    $g_tScene[$SCENE_PROF_X] = $fWx
    $g_tScene[$SCENE_PROF_Y] = $fWy
EndFunc

; Teacher.onArrive : James se tourne vers l'eleve dont il occupe le point
; d'arret (a cote de sa table, du cote sans voisin), comme getStandDir.
Func NavClass_TeacherOnArrive()
    Local $iX = 0, $iY = 0
    NavMover_GetCell(NavClass_GetTeacherMover(), $iX, $iY)
    ; Hors classe : le meuble dont la case est le point d'arret (getStandDir).
    If Not Scene_IsSchool() Then
        Local $iDx = 0, $iDy = 0
        If NavRoom_StandFacing(Int($g_tScene[$SCENE_ACTIVE_TYPE]), $iX, $iY, $iDx, $iDy) Then
            $g_tScene[$SCENE_PROF_FACING_BACK] = NavClass_StepGoesUp($iDx, $iDy)
            $g_tScene[$SCENE_PROF_FLIP_X] = Not NavClass_StepGoesRight($iDx, $iDy)
        EndIf
        Return
    EndIf
    ; Au tableau, James ecrit tourne vers la gauche : setDir(2) de
    ; Teacher.onArrive (waitingAt(Const.BOARD)), quel que soit son dernier pas.
    If NavClass_IsTeacherAtSpot($NAV_SPOT_BOARD) Then
        $g_tScene[$SCENE_PROF_FACING_BACK] = False
        $g_tScene[$SCENE_PROF_FLIP_X] = SkillScoreUnits_DirIsFlipped(2)
        Return
    EndIf
    Local $iSx = 0, $iSy = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then ContinueLoop
        If Not NavClass_GetStudentSeatCell($i, $iSx, $iSy) Then ContinueLoop
        If $iSy <> $iY Then ContinueLoop
        ; standPoint (1, 0) si un siege est a sa gauche, (-1, 0) sinon.
        Local $iStandDx = (NavClass_FindTableAtCell($iSx - 1, $iSy) >= 0) ? 1 : -1
        If $iSx + $iStandDx <> $iX Then ContinueLoop
        ; Regard vers l'eleve : le pas qu'il ferait pour le rejoindre.
        $g_tScene[$SCENE_PROF_FACING_BACK] = NavClass_StepGoesUp(-$iStandDx, 0)
        $g_tScene[$SCENE_PROF_FLIP_X] = Not NavClass_StepGoesRight(-$iStandDx, 0)
        ExitLoop
    Next
EndFunc

; Table dont le siege est sur la case, -1 sinon.
Func NavClass_FindTableAtCell($iX, $iY)
    Local $iSx = 0, $iSy = 0
    For $i = 0 To UBound($g_aTables) - 1
        NavGrid_SeatCell(Int($g_aTables[$i][$TABLE_ROW]), Int($g_aTables[$i][$TABLE_COL]), $iSx, $iSy)
        If $iSx = $iX And $iSy = $iY Then Return $i
    Next
    Return -1
EndFunc

; Vrai si James se tient (a l'arret) sur la case.
Func NavClass_IsTeacherAtCell($iX, $iY)
    If NavClass_TeacherIsMoving() Then Return False
    Local $iCx = 0, $iCy = 0
    NavClass_GetTeacherCell($iCx, $iCy)
    Return ($iCx = $iX And $iCy = $iY)
EndFunc

Func NavClass_IsTeacherAtSpot($iSpot)
    Local $iX = 0, $iY = 0
    If Not NavClass_SpotCell($iSpot, $iX, $iY) Then Return False
    Return NavClass_IsTeacherAtCell($iX, $iY)
EndFunc

; ============================================================================
; Affichage de debug (F8 en classe) : cases bloquees en surimpression, sieges
; occupes, chemin de James -- le #if debug d'initPathFinders.
; ============================================================================

Func NavClass_ToggleDebug()
    $g_bNavClassDebug = Not $g_bNavClassDebug
EndFunc

Func NavClass_IsDebugVisible()
    Return $g_bNavClassDebug And (Scene_IsSchool() Or NavRoom_HasGrid(Int($g_tScene[$SCENE_ACTIVE_TYPE])))
EndFunc

; F8 (hors release) : bascule l'affichage de la grille de la salle active. Rend
; True sur le front d'appui.
Func NavClass_HandleDebugKey()
    Local $bDown = Input_IsKeyDown(0x77)
    Local $bEdge = ($bDown And Not $g_bNavClassDebugKeyDown)
    $g_bNavClassDebugKeyDown = $bDown
    If Not $bEdge Then Return False
    If MissionEnd_IsActive() Then Return False
    NavClass_ToggleDebug()
    Return True
EndFunc

Func NavClass_DrawDebug($hGraphics)
    If Not NavClass_IsDebugVisible() Or $hGraphics = 0 Then Return
    NavClass_EnsureGrid()
    NavClass_RefreshSeatCosts()
    ; Cases et coordonnees : un seul blit du calque en cache (issue #1311).
    NavClass_EnsureDebugGridCache()
    If $g_hNavDebugGridBmp <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hNavDebugGridBmp, _
                Render_WorldToScreenX($g_iNavDebugGridWorldX), Render_WorldToScreenY($g_iNavDebugGridWorldY), _
                $g_iNavDebugGridW, $g_iNavDebugGridH)
    EndIf
    ; Chemin restant de James.
    Local $hPathBrush = Render_CreateSolidBrush($NAV_DEBUG_PATH_COLOR)
    Local $iMover = NavClass_GetTeacherMover()
    Local $iCount = $g_aNavMovers[$iMover][$NAVM_PATH_COUNT]
    For $i = $g_aNavMovers[$iMover][$NAVM_PATH_INDEX] To $iCount - 1
        Local $aPathPts = NavClass_DebugCellPolygon($g_aNavMovers[$iMover][$NAVM_PATH_BASE + 2 * $i], $g_aNavMovers[$iMover][$NAVM_PATH_BASE + 2 * $i + 1], 0.25)
        _GDIPlus_GraphicsFillPolygon($hGraphics, $aPathPts, $hPathBrush)
    Next
    _GDIPlus_BrushDispose($hPathBrush)
EndFunc

; Calque de la grille de debug (cases et coordonnees), a l'echelle de l'ecran,
; ancre sur un point monde. Refait seulement quand la piece, son origine ou
; l'etat d'une case change : redessiner chaque frame ~400 losanges et ~250
; textes faisait tomber le jeu a 18 fps (issue #1311).
Func NavClass_EnsureDebugGridCache()
    Local $iX0 = -3, $iY0 = -3, $iX1 = $g_iNavRwid + 3, $iY1 = $g_iNavRhei + 3
    Local $iOx = 0, $iOy = 0
    NavClass_GetOrigin($iOx, $iOy)
    Local $sKey = Int($g_tScene[$SCENE_ACTIVE_TYPE]) & "|" & $iOx & "|" & $iOy & "|" & $g_iNavRwid & "|" & $g_iNavRhei & "|" & _
            NavGrid_TeacherStateSignature($iX0, $iY0, $iX1, $iY1)
    If $g_hNavDebugGridBmp <> 0 And $sKey == $g_sNavDebugGridKey Then Return
    NavClass_DisposeDebugGridCache()

    ; Emprise monde : les coins extremes de la grille, plus une marge pour le
    ; texte et l'estrade.
    Local $fMinX = 1e9, $fMinY = 1e9, $fMaxX = -1e9, $fMaxY = -1e9
    Local $aCorners[4][2] = [[$iX0 - 0.5, $iY0 - 0.5], [$iX1 + 0.5, $iY0 - 0.5], [$iX0 - 0.5, $iY1 + 0.5], [$iX1 + 0.5, $iY1 + 0.5]]
    Local $fWx = 0, $fWy = 0
    For $i = 0 To 3
        NavClass_CaseToFeet($aCorners[$i][0], $aCorners[$i][1], $fWx, $fWy)
        If $fWx < $fMinX Then $fMinX = $fWx
        If $fWy < $fMinY Then $fMinY = $fWy
        If $fWx > $fMaxX Then $fMaxX = $fWx
        If $fWy > $fMaxY Then $fMaxY = $fWy
    Next
    Local $iMargin = 16
    Local $iWorldX = Floor($fMinX) - $iMargin
    Local $iWorldY = Floor($fMinY) - $iMargin
    Local $iW = (Ceiling($fMaxX) + $iMargin - $iWorldX) * $WORLD_RENDER_SCALE
    Local $iH = (Ceiling($fMaxY) + $iMargin - $iWorldY) * $WORLD_RENDER_SCALE
    Local $hG = 0
    Local $hBmp = Render_CreateOffscreenBitmap($iW, $iH, $hG)
    If $hBmp = 0 Then Return
    Render_ConfigurePixelArtGraphics($hG)

    Local $hBlocked = Render_CreateSolidBrush($NAV_DEBUG_BLOCKED_COLOR)
    Local $hSeat = Render_CreateSolidBrush($NAV_DEBUG_SEAT_COLOR)
    Local $hFreePen = _GDIPlus_PenCreate($NAV_DEBUG_FREE_COLOR, 1)
    For $x = $iX0 To $iX1
        For $y = $iY0 To $iY1
            Local $aPts = NavClass_DebugCellPolygon($x, $y, 0.5, True, $iWorldX, $iWorldY)
            If NavGrid_IsBlocked($x, $y, $NAV_ACTOR_TEACHER) Then
                _GDIPlus_GraphicsFillPolygon($hG, $aPts, $hBlocked)
            ElseIf NavGrid_MoveCost($x, $y, $NAV_ACTOR_TEACHER) > $NAV_COST_STEP Then
                _GDIPlus_GraphicsFillPolygon($hG, $aPts, $hSeat)
            Else
                _GDIPlus_GraphicsDrawPolygon($hG, $aPts, $hFreePen)
            EndIf
        Next
    Next
    _GDIPlus_BrushDispose($hBlocked)
    _GDIPlus_BrushDispose($hSeat)
    _GDIPlus_PenDispose($hFreePen)

    ; Coordonnees "x,y" de chaque case de la piece, pour relever une case en
    ; jeu. Texte non traduit, comme le reste de la grille. Ombre noire puis
    ; texte blanc.
    For $x = 0 To $g_iNavRwid - 1
        For $y = 0 To $g_iNavRhei - 1
            Local $sLabel = $x & "," & $y
            Local $aSize = Render_MeasureSmallText($hG, $sLabel, $NAV_DEBUG_LABEL_FONT)
            If Not IsArray($aSize) Then ExitLoop 2
            NavClass_CaseToFeet($x, $y, $fWx, $fWy)
            Local $iLx = Int(($fWx - $iWorldX) * $WORLD_RENDER_SCALE) - Int($aSize[0] / 2)
            Local $iLy = Int(($fWy - $iWorldY) * $WORLD_RENDER_SCALE) - Int($aSize[1] / 2)
            Render_DrawSmallTextOnGraphics($hG, $sLabel, $iLx + 1, $iLy + 1, $NAV_DEBUG_LABEL_FONT, $COLOR_BLACK, $aSize[0], $aSize[1])
            Render_DrawSmallTextOnGraphics($hG, $sLabel, $iLx, $iLy, $NAV_DEBUG_LABEL_FONT, $COLOR_WHITE, $aSize[0], $aSize[1])
        Next
    Next
    _GDIPlus_GraphicsDispose($hG)

    $g_hNavDebugGridBmp = $hBmp
    $g_sNavDebugGridKey = $sKey
    $g_iNavDebugGridWorldX = $iWorldX
    $g_iNavDebugGridWorldY = $iWorldY
    $g_iNavDebugGridW = $iW
    $g_iNavDebugGridH = $iH
    Render_RegisterDisposer("NavClass_DisposeDebugGridCache")
EndFunc

Func NavClass_DisposeDebugGridCache()
    If $g_hNavDebugGridBmp <> 0 Then _GDIPlus_BitmapDispose($g_hNavDebugGridBmp)
    $g_hNavDebugGridBmp = 0
    $g_sNavDebugGridKey = ""
EndFunc

; Losange d'une case ($fHalf : demi-taille, 0.5 = la case entiere), a l'ecran ou,
; avec $bLocal, dans un calque ancre au point monde ($iWorldX, $iWorldY).
Func NavClass_DebugCellPolygon($iX, $iY, $fHalf = 0.5, $bLocal = False, $iWorldX = 0, $iWorldY = 0)
    Local $aPts[5][2]
    $aPts[0][0] = 4
    Local $aCorner[4][2] = [[-$fHalf, -$fHalf], [$fHalf, -$fHalf], [$fHalf, $fHalf], [-$fHalf, $fHalf]]
    Local $fWx = 0, $fWy = 0
    For $i = 0 To 3
        NavClass_CaseToFeet($iX + $aCorner[$i][0], $iY + $aCorner[$i][1], $fWx, $fWy)
        If $bLocal Then
            $aPts[$i + 1][0] = ($fWx - $iWorldX) * $WORLD_RENDER_SCALE
            $aPts[$i + 1][1] = ($fWy - $iWorldY) * $WORLD_RENDER_SCALE
        Else
            $aPts[$i + 1][0] = Render_WorldToScreenX($fWx)
            $aPts[$i + 1][1] = Render_WorldToScreenY($fWy)
        EndIf
    Next
    Return $aPts
EndFunc
