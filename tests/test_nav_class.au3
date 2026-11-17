#include-once
#include "..\src\GameStateGlobals.au3"
#include "..\src\PerfProfiler.au3"
#include "..\src\NavGrid.au3"
#include "..\src\NavMover.au3"
#include "..\src\NavClass.au3"
#include "_assert.au3"

; Navigation en classe (US #1160) : la grille construite depuis la scene (tables,
; bureau, decor), les couts des eleves assis, la case « tout pres » et la marche
; de James jusqu'a son point d'arret. NavClass.au3 lit la scene : les quelques
; fonctions du jeu qu'il appelle sont bouchees ici.

Global $g_bTestNavAnimDisabled = False

; --- Bouchons du jeu --------------------------------------------------------

Func Scene_GetActiveClassroomGridOrigin(ByRef $iX, ByRef $iY)
    $iX = 114
    $iY = 111
EndFunc

Func Scene_FindTableIndex($iRow, $iCol)
    For $i = 0 To UBound($g_aTables) - 1
        If Int($g_aTables[$i][$TABLE_ROW]) = $iRow And Int($g_aTables[$i][$TABLE_COL]) = $iCol Then Return $i
    Next
    Return -1
EndFunc

Func Scene_IsSchool()
    Return True
EndFunc

Func Engine_GetMoveDeltaSeconds()
    Return 1 / 30
EndFunc

Func Anim_IsDisabled()
    Return $g_bTestNavAnimDisabled
EndFunc

Func Teacher_ApplyWalkAnimation()
EndFunc

Func Teacher_UpdateAnimationFrame()
EndFunc

Func Teacher_AdvanceWalkCadence($fSpeed, $fDeltaMs)
    #forceref $fSpeed, $fDeltaMs
EndFunc

Func Render_CreateSolidBrush($iColor)
    #forceref $iColor
    Return 0
EndFunc

Func Render_WorldToScreenX($fX)
    Return $fX
EndFunc

Func Render_WorldToScreenY($fY)
    Return $fY
EndFunc

; Hors classe (NavRoom.au3, US #1165) : la suite ne joue que la classe.
Func NavRoom_HasGrid($iSceneType)
    #forceref $iSceneType
    Return False
EndFunc

Func NavRoom_Build($iSceneType)
    #forceref $iSceneType
EndFunc

Func NavRoom_GetOrigin($iSceneType, ByRef $fX, ByRef $fY)
    #forceref $iSceneType, $fX, $fY
EndFunc

Func NavRoom_StandFacing($iSceneType, $iX, $iY, ByRef $iDx, ByRef $iDy)
    #forceref $iSceneType, $iX, $iY, $iDx, $iDy
    Return False
EndFunc

Func Input_IsKeyDown($iKey)
    #forceref $iKey
    Return False
EndFunc

Func MissionEnd_IsActive()
    Return False
EndFunc

; --- Mise en place ----------------------------------------------------------

; Classe 3 x 8 sans la colonne 3 (une allee), un eleve assis par table.
Func _Test_NavClassSetup()
    ReDim $g_aTables[0][$TABLE_MAX]
    ReDim $g_aStudents[0][$STUDENT_MAX]
    For $iRow = 0 To 2
        For $iCol = 0 To 7
            If $iCol = 3 Then ContinueLoop
            Local $iT = UBound($g_aTables)
            ReDim $g_aTables[$iT + 1][$TABLE_MAX]
            $g_aTables[$iT][$TABLE_ROW] = $iRow
            $g_aTables[$iT][$TABLE_COL] = $iCol
            ReDim $g_aStudents[$iT + 1][$STUDENT_MAX]
            $g_aStudents[$iT][$STUDENT_ROW] = $iRow
            $g_aStudents[$iT][$STUDENT_COL] = $iCol
            $g_aStudents[$iT][$STUDENT_SEATED] = True
        Next
    Next
    $g_tScene[$SCENE_ACTIVE_CLASSROOM] = 0
    NavClass_Invalidate()
    NavClass_EnsureGrid()
EndFunc

Func _Test_NavStudentAt($iRow, $iCol)
    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_ROW]) = $iRow And Int($g_aStudents[$i][$STUDENT_COL]) = $iCol Then Return $i
    Next
    Return -1
EndFunc

Func Test_NavClass()
    _Test_Section("Navigation en classe (#1160)")
    NavMover_FreeAll()
    $g_iNavClassTeacherMover = -1
    _Test_NavClassSetup()

    ; --- Grille de la salle ----------------------------------------------------
    _ok(NavGrid_IsBlocked(2, 7), "table du siege (rangee 0, colonne 0) : case (2, 7)")
    _ok(Not NavGrid_IsBlocked(2, 6), "la chaise reste passable")
    _ok(Not NavGrid_IsBlocked(5, 7), "colonne sans table (allee) libre")
    _ok(NavGrid_IsBlocked(9, 3), "table du dernier rang, derniere colonne")
    _ok(NavGrid_IsBlocked(5, 9), "bureau (DESK.x, DESK.y - 1)")
    _ok(NavGrid_IsBlocked(1, 11) And NavGrid_IsBlocked(10, 10), "salle d'histoire : bureau de l'ordinateur et globe")
    Local $fXr = 0, $fYr = 0
    NavGrid_GetTeacherInCase(3, 7, $fXr, $fYr)
    _eq($fXr & "," & $fYr, "0.7,0.5", "James a cote d'une table : (0.7, 0.5)")
    NavGrid_GetTeacherInCase(2, 6, $fXr, $fYr)
    _eq($fXr & "," & $fYr, "0.5,0.3", "James sur une chaise : (0.5, 0.3)")
    NavGrid_GetTeacherInCase(6, 11, $fXr, $fYr)
    _eq($fXr & "," & $fYr, "0.5,0.9", "James au tableau : (0.5, 0.9)")

    ; Disposition changee (table deplacee) : la grille suit.
    $g_aTables[0][$TABLE_COL] = 3
    NavClass_EnsureGrid()
    _ok(Not NavGrid_IsBlocked(2, 7) And NavGrid_IsBlocked(5, 7), "une table deplacee deplace son obstacle")
    $g_aTables[0][$TABLE_COL] = 0
    NavClass_EnsureGrid()

    ; --- Couts des eleves assis ----------------------------------------------
    NavClass_RefreshSeatCosts()
    _eq(NavGrid_MoveCost(2, 6, $NAV_ACTOR_TEACHER), 8, "eleve assis : case a 8")
    _eq(NavGrid_MoveCost(5, 6, $NAV_ACTOR_TEACHER), 1, "siege de l'allee (sans eleve) a 1")
    Local $iStanding = _Test_NavStudentAt(1, 1)
    $g_aStudents[$iStanding][$STUDENT_SEATED] = False
    NavClass_RefreshSeatCosts()
    _eq(NavGrid_MoveCost(3, 4, $NAV_ACTOR_TEACHER), 1, "eleve debout : son siege ne coute plus")
    $g_aStudents[$iStanding][$STUDENT_SEATED] = True

    ; --- Case « tout pres » (getClosePoint) ------------------------------------
    Local $iX = 0, $iY = 0
    ; (rangee 1, colonne 2) : voisin a droite (colonne 3 vide... non : l'allee),
    ; donc a droite de lui.
    _ok(NavClass_GetClosePoint(_Test_NavStudentAt(1, 2), $iX, $iY), "case tout pres de l'eleve (1, 2)")
    _eq($iX & "," & $iY, "5,4", "pas de voisin a droite : sa droite (x + 1)")
    _ok(NavClass_GetClosePoint(_Test_NavStudentAt(1, 1), $iX, $iY), "case tout pres de l'eleve (1, 1)")
    _eq($iX & "," & $iY, "2,4", "voisin a droite et gauche libre : sa gauche (x - 1)")
    NavClass_GetClosePoint(_Test_NavStudentAt(1, 0), $iX, $iY)
    _eq($iX & "," & $iY, "1,4", "premiere colonne : la colonne de la porte, a sa gauche")

    ; --- Reperes -------------------------------------------------------------
    NavClass_SpotCell($NAV_SPOT_BONJOUR, $iX, $iY)
    _eq($iX & "," & $iY, "3,9", "BONJOUR = EXIT.x + 2")
    _ok(Abs(NavClass_SpotFeetX($NAV_SPOT_DOOR_OUTSIDE) - (114 + 38 - 114)) <= 1 And Abs(NavClass_SpotFeetY($NAV_SPOT_DOOR_OUTSIDE) - 64) <= 1, _
            "le couloir passe ou passait le node DOOR_EXT (" & NavClass_SpotFeetX($NAV_SPOT_DOOR_OUTSIDE) & "," & NavClass_SpotFeetY($NAV_SPOT_DOOR_OUTSIDE) & ")")
    _ok(Abs(NavClass_SpotFeetX($NAV_SPOT_FOREIGN_ASSISTANT) - 75) <= 1 And Abs(NavClass_SpotFeetY($NAV_SPOT_FOREIGN_ASSISTANT) - 113) <= 1, _
            "l'assistant etranger reste a sa place")

    ; --- James marche jusqu'a la case tout pres -------------------------------
    NavClass_TeacherPlaceCell(6, 11)
    Local $fWx = 0, $fWy = 0
    NavClass_TeacherCellFeet(6, 11, $fWx, $fWy)
    _ok(Abs($g_tScene[$SCENE_PROF_X] - $fWx) < 0.001 And Abs($g_tScene[$SCENE_PROF_Y] - $fWy) < 0.001, "James pose au tableau")
    _ok(NavClass_IsTeacherAtSpot($NAV_SPOT_BOARD), "... il y est, a l'arret")
    NavClass_GetClosePoint(_Test_NavStudentAt(2, 4), $iX, $iY)
    _ok(NavClass_TeacherGotoCell($iX, $iY, 1.0), "James part vers le dernier rang")
    _ok(NavClass_TeacherIsMoving(), "... il marche")
    Local $iFrames = 0
    Local $bThroughTable = False
    Local $iCx = 0, $iCy = 0
    While Not NavClass_TeacherUpdate() And $iFrames < 2000
        $iFrames += 1
        NavMover_GetCell(NavClass_GetTeacherMover(), $iCx, $iCy)
        If NavGrid_IsBlocked($iCx, $iCy, $NAV_ACTOR_TEACHER) Then $bThroughTable = True
    WEnd
    _ok($iFrames > 0 And $iFrames < 2000, "il arrive (" & $iFrames & " images)")
    _ok(Not $bThroughTable, "... sans traverser de table")
    NavClass_TeacherCellFeet($iX, $iY, $fWx, $fWy)
    _ok(Abs($g_tScene[$SCENE_PROF_X] - $fWx) < 0.001 And Abs($g_tScene[$SCENE_PROF_Y] - $fWy) < 0.001, "... exactement a son point d'arret")
    _ok(NavClass_IsTeacherAtCell($iX, $iY), "... et s'y tient")

    ; Quelqu'un l'a deplace (teleportation de cinematique) : le prochain trajet
    ; repart de sa position monde.
    NavClass_TeacherCellFeet(1, 9, $fWx, $fWy)
    $g_tScene[$SCENE_PROF_X] = $fWx
    $g_tScene[$SCENE_PROF_Y] = $fWy
    NavClass_GetTeacherCell($iCx, $iCy)
    _eq($iCx & "," & $iCy, "1,9", "teleporte a la porte : sa case suit")
    NavClass_TeacherGotoCell(3, 9)
    For $i = 1 To 500
        If NavClass_TeacherUpdate() Then ExitLoop
    Next
    _ok(NavClass_IsTeacherAtSpot($NAV_SPOT_BONJOUR), "de la porte a BONJOUR")

    ; Cible emmuree : pose directe (Iso.goto).
    _ok(Not NavClass_TeacherGotoCell(5, 9), "le bureau est inatteignable")
    NavClass_GetTeacherCell($iCx, $iCy)
    _eq($iCx & "," & $iCy, "5,9", "... James y est pose directement")

    ; Animations coupees : le turbo pose James sur la cible.
    $g_bTestNavAnimDisabled = True
    _ok(Not NavClass_TeacherGotoCell(6, 10), "animations coupees : pas de marche")
    _ok(NavClass_IsTeacherAtSpot($NAV_SPOT_ACT_SPOT), "... James est deja sur ACT_SPOT")
    $g_bTestNavAnimDisabled = False

    ; --- Un eleve rejoint sa place a sa vitesse --------------------------------
    Local $fSpeed = NavClass_GetStudentSpeed(3)
    _ok($fSpeed >= 0.14 And $fSpeed <= 0.23, "vitesse propre d'un eleve dans [0.14, 0.23] (" & $fSpeed & ")")
    _eq(NavClass_GetStudentSpeed(3), $fSpeed, "... tiree une fois")
    NavMover_FreeAll()
    $g_iNavClassTeacherMover = -1
EndFunc
