#include-once

; ============================================================================
; Navigation hors classe (US #1165) : salle des profs et maison
; ----------------------------------------------------------------------------
; La grille de l'original (NavGrid_BuildStaffRoom, NavGrid_BuildHome) posee sur
; nos decors, et les reperes des mises en scene. NavClass.au3 deplace James
; dans la grille de la salle active, classe comme hors classe ; ce module lui
; donne les donnees propres aux deux pieces.
;
; Calage : centre de la case (0, 0) au sol, relatif au coin de rendu de la
; piece, releve sur le calque du mobilier (chaises, tables, porte : chaque
; meuble pose par addFurnMc tombe sur sa case de l'original). Recale de 10
; unites vers le haut dans les deux pieces (issue #1175) : la grille tombait
; trop bas sous les meubles. Controle : les points ou l'original installe James
; (case et position dans la case, plus ses pull) retombent a 2 unites pres sur
; ceux regles a la main avant la grille (ordinateur, copies), et la chaise de
; bureau (case (4, 1) de la maison, (2, 1) de la salle des profs) pose son pied
; sur le centre de sa case.
;
; Reperes : une case (le point d'arret, getStandPoint) et, pour les meubles ou
; James s'installe (chaise de correction, ordinateur, pied du lit), un point
; monde ou il glisse une fois arrive -- le pull de l'original, regle sur nos
; poses. Les canapes n'en ont pas : leurs pull sont joues par la cinematique
; (issue #1348). Les reperes ou rien ne glisse peuvent garder un point d'ancrage
; (bulles et textes poses sur le meuble).
;
; Deplacement libre (Manager.hx l. 3817) : hors arret maladie, un clic sur le
; sol envoie James sur la case visee (sa premiere voisine libre si elle est
; bloquee), avec un repere au sol (fx.moveFeedBack).
; ============================================================================

Global Const $NAV_STAFF_FLOOR_X0 = 151
Global Const $NAV_STAFF_FLOOR_Y0 = 20.25
Global Const $NAV_HOME_FLOOR_X0 = 82
Global Const $NAV_HOME_FLOOR_Y0 = -4

; Notre Einstein est dessine une case plus loin du mur que celui de l'original
; (0, 9) : sa case bloque, et James lui parle depuis sa droite.
Global Const $NAV_STAFF_EINSTEIN_X = 1
Global Const $NAV_STAFF_EINSTEIN_Y = 9
; Peggy : la position {cx:5, cy:9, f:false} de iso/Peggy.hx est celle ou son
; sprite est cale. Sa place du passage est tiree parmi cinq (issue #1286,
; StaffRoom_GetPeggyCell) : sa case bloque (collides), et son point d'arret
; suit (NavRoom_SpotRow, NavRoom_StandFacing).
Global Const $NAV_STAFF_PEGGY_X = 5
Global Const $NAV_STAFF_PEGGY_Y = 9
; Eddy : assis a l'ecran sur la case (3, 3), relevee sur la grille F8 (issue
; #1311), ou l'original le pose en (3, 4). Sa case bloque quand il est la, et
; James lui parle depuis (4, 3), tourne vers lui.
Global Const $NAV_STAFF_EDDY_X = 3
Global Const $NAV_STAFF_EDDY_Y = 3
Global Const $NAV_STAFF_EDDY_STAND_X = 4
Global Const $NAV_STAFF_EDDY_STAND_Y = 3

; Reperes de la salle des profs.
Global Enum _
        $NAV_STAFF_SPOT_SPAWN = 0, _
        $NAV_STAFF_SPOT_REST_COUCH, _
        $NAV_STAFF_SPOT_REST_EXIT, _
        $NAV_STAFF_SPOT_CORRECT_CHAIR, _
        $NAV_STAFF_SPOT_CORRECT_EXIT, _
        $NAV_STAFF_SPOT_COMPUTER, _
        $NAV_STAFF_SPOT_COMPUTER_EXIT, _
        $NAV_STAFF_SPOT_GO_TO_CLASS, _
        $NAV_STAFF_SPOT_GO_TO_CLASS_EXIT, _
        $NAV_STAFF_SPOT_COFFEE, _
        $NAV_STAFF_SPOT_RANKING, _
        $NAV_STAFF_SPOT_EINSTEIN, _
        $NAV_STAFF_SPOT_PEGGY, _
        $NAV_STAFF_SPOT_EDDY, _
        $NAV_STAFF_SPOT_LIVREUR, _
        $NAV_STAFF_SPOT_COUNT

; Reperes de la maison.
Global Enum _
        $NAV_HOME_SPOT_SPAWN = 0, _
        $NAV_HOME_SPOT_COMPUTER, _
        $NAV_HOME_SPOT_COMPUTER_EXIT, _
        $NAV_HOME_SPOT_REST_COUCH, _
        $NAV_HOME_SPOT_REST_EXIT, _
        $NAV_HOME_SPOT_CORRECT_CHAIR, _
        $NAV_HOME_SPOT_CORRECT_CHAIR_EXIT, _
        $NAV_HOME_SPOT_ENTER_BED, _
        $NAV_HOME_SPOT_INTERRUPTEUR, _
        $NAV_HOME_SPOT_LIVREUR, _
        $NAV_HOME_SPOT_COUNT

; Colonnes : case x, case y, point x, point y (relatifs au coin de rendu ; -999
; = aucun), glisse vers le point (1) ou simple ancrage (0).
; Correction des copies et lit (issue #1355) : aucun point, la cinematique y
; glisse par les pull de l'original ($TCS_PULL).
; Canapes (issue #1348) : aucun point. James s'arrete sur la case du point d'arret
; -- maison (6, 1) a (0.5, 0.9), salle des profs (1, 7) a (0.8, 0.5) -- et c'est
; la cinematique qui le fait glisser sur l'assise par les pull de l'original
; ($TCS_PULL, Room_BuildRestCutscene) : pull(0.2, -1.2) chez soi, soit la position
; (6.2, 0.2), le milieu du canape ; aucun en salle des profs.
; Ordinateurs (issue #1348) : le point de la case de la chaise, t.goto(
; chair.getPoint()) -- maison (4, 1), salle des profs (2, 1), a (0.5, 0.8). James
; s'y tient debout avant de s'asseoir ; le clip ou il tape, qui porte sa chaise,
; est remonte au rendu ($SHARE_EXPERIENCE_COMPUTER_ANIM_OFFSET_*) pour tomber sur
; la chaise de bureau poussee (Room_StartShareChairReturn).
Global Const $NAV_ROOM_NO_POINT = -999
Global $g_aNavStaffSpots[$NAV_STAFF_SPOT_COUNT][5] = [ _
        [4, 2, -999, -999, 0], _ ; SPAWN : une case sous la porte (entree)
        [1, 7, -999, -999, 0], _  ; REST_COUCH : point d'arret du canape (0, 7), ou il s'assoit
        [1, 7, -999, -999, 0], _  ; REST_EXIT : point d'arret du canape (0, 7)
        [2, 5, -999, -999, 0], _  ; CORRECT_CHAIR : gotoXY(2, 5), puis les pull de la cinematique
        [2, 5, -999, -999, 0], _  ; CORRECT_EXIT : gotoXY(2, 5) de la correction
        [3, 1, 161, 44, 1], _     ; COMPUTER : la case de la chaise (2, 1)
        [3, 1, -999, -999, 0], _  ; COMPUTER_EXIT : point d'arret de la chaise (2, 1)
        [4, 2, -999, -999, 0], _  ; GO_TO_CLASS : devant la porte
        [4, 1, -999, -999, 0], _  ; GO_TO_CLASS_EXIT : EXIT
        [6, 1, -999, -999, 0], _  ; COFFEE : point d'arret de la machine (6, 0)
        [1, 4, -999, -999, 0], _  ; RANKING : point d'arret du liege (0, 4)
        [2, 9, -999, -999, 0], _  ; EINSTEIN : a sa droite
        [6, 9, -999, -999, 0], _  ; PEGGY : point d'arret de la place (5, 9) ; remplace par celui de la place tiree
        [4, 3, -999, -999, 0], _  ; EDDY : a sa droite (issue #1311)
        [4, 3, -999, -999, 0] _   ; LIVREUR : (EXIT.x, EXIT.y + 2) de la livraison (issue #1211)
        ]
Global $g_aNavHomeSpots[$NAV_HOME_SPOT_COUNT][5] = [ _
        [3, 4, -999, -999, 0], _  ; SPAWN : gotoXY(EXIT.x + 2, EXIT.y) de l'entree
        [5, 1, 120, 33, 1], _    ; COMPUTER : la case de la chaise (4, 1)
        [5, 1, -999, -999, 0], _  ; COMPUTER_EXIT : point d'arret de la chaise (4, 1)
        [6, 1, -999, -999, 0], _  ; REST_COUCH : point d'arret du canape (5, 0), d'ou il monte
        [6, 1, -999, -999, 0], _  ; REST_EXIT : point d'arret du canape (5, 0)
        [5, 3, -999, -999, 0], _  ; CORRECT_CHAIR : gotoXY(5, 3), puis les pull de la cinematique
        [5, 3, -999, -999, 0], _  ; CORRECT_CHAIR_EXIT : gotoXY(5, 3) de la correction
        [1, 4, -999, -999, 0], _  ; ENTER_BED : gotoXY(1, 4), puis le pull du coucher
        [1, 4, 40, 25, 0], _     ; INTERRUPTEUR : point d'arret, ancre sur l'interrupteur
        [3, 4, -999, -999, 0] _  ; LIVREUR : (EXIT.x + 2, EXIT.y) de la livraison (issue #1211)
        ]

; Teacher.onArrive : sur le point d'arret d'un meuble, James se tourne vers lui
; (getStandDir). Case du point d'arret, pas vers le meuble.
; Le point d'arret de Peggy n'y est pas : il depend de sa place et de sa presence.
Global $g_aNavStaffStandDirs[6][4] = [[3, 1, -1, 0], [1, 4, -1, 0], [6, 1, 0, -1], [5, 1, 0, -1], [1, 7, -1, 0], [2, 9, -1, 0]]
Global $g_aNavHomeStandDirs[4][4] = [[3, 1, 1, 0], [5, 1, -1, 0], [6, 1, -1, 0], [1, 4, -1, 0]]

; Repere au sol du clic (fx.moveFeedBack : cercle aplati qui grossit et
; s'efface).
Global Const $NAV_ROOM_FEEDBACK_MS = 400
Global Const $NAV_ROOM_FEEDBACK_RADIUS = 5
Global Const $NAV_ROOM_FEEDBACK_GROW = 6
Global Const $NAV_ROOM_FEEDBACK_COLOR_RGB = 0x926FFB
Global $g_fNavRoomFeedbackX = 0
Global $g_fNavRoomFeedbackY = 0
Global $g_fNavRoomFeedbackMs = -1

; ============================================================================
; Grilles
; ============================================================================

Func NavRoom_HasGrid($iSceneType)
    Return ($iSceneType = $SCENE_TYPE_STAFF_ROOM Or $iSceneType = $SCENE_TYPE_HOME)
EndFunc

Func NavRoom_Build($iSceneType)
    If $iSceneType = $SCENE_TYPE_HOME Then
        NavGrid_BuildHome()
        ; Sapin de Noel : collides = true (issue #1200).
        If Xmas_IsActive() Then NavGrid_SetBlocked($XMAS_HOME_TREE_CX, $XMAS_HOME_TREE_CY, True)
        Return
    EndIf
    NavGrid_BuildStaffRoom()
    NavGrid_SetBlocked($NAV_STAFF_EINSTEIN_X, $NAV_STAFF_EINSTEIN_Y, True)
    ; Peggy n'est pas toujours la (issue #1200), ni toujours a la meme place
    ; (issue #1286).
    If StaffRoom_IsPeggyPresent() Then
        Local $iPeggyX = 0, $iPeggyY = 0, $bPeggyFlip = False
        StaffRoom_GetPeggyCell($iPeggyX, $iPeggyY, $bPeggyFlip)
        NavGrid_SetBlocked($iPeggyX, $iPeggyY, True)
    EndIf
    If StaffRoom_IsEddyPresent() Then NavGrid_SetBlocked($NAV_STAFF_EDDY_X, $NAV_STAFF_EDDY_Y, True)
EndFunc

; Coin de rendu de la piece, en monde.
Func NavRoom_GetRenderOrigin($iSceneType, ByRef $iX, ByRef $iY)
    If $iSceneType = $SCENE_TYPE_HOME Then
        $iX = $HOME_RENDER_X
        $iY = $HOME_RENDER_Y
        Return
    EndIf
    $iX = $STAFF_ROOM_RENDER_X
    $iY = $STAFF_ROOM_RENDER_Y
EndFunc

; Origine a passer a NavGrid_CaseToFeet pour que le centre de la case (0, 0)
; tombe sur le calage de la piece.
Func NavRoom_GetOrigin($iSceneType, ByRef $fX, ByRef $fY)
    Local $iRx = 0, $iRy = 0
    NavRoom_GetRenderOrigin($iSceneType, $iRx, $iRy)
    Local $fAtZeroX = 0, $fAtZeroY = 0
    NavGrid_CaseToFeet(0, 0, 0, 0, $fAtZeroX, $fAtZeroY)
    If $iSceneType = $SCENE_TYPE_HOME Then
        $fX = $iRx + $NAV_HOME_FLOOR_X0 - $fAtZeroX
        $fY = $iRy + $NAV_HOME_FLOOR_Y0 - $fAtZeroY
        Return
    EndIf
    $fX = $iRx + $NAV_STAFF_FLOOR_X0 - $fAtZeroX
    $fY = $iRy + $NAV_STAFF_FLOOR_Y0 - $fAtZeroY
EndFunc

; ============================================================================
; Reperes
; ============================================================================

; Ligne $iSpot de la table des reperes de la piece (False si hors table).
Func NavRoom_SpotRow($iSceneType, $iSpot, ByRef $aRow)
    Local $iSpotInt = Int($iSpot)
    If $iSceneType = $SCENE_TYPE_HOME Then
        If $iSpotInt < 0 Or $iSpotInt >= $NAV_HOME_SPOT_COUNT Then Return False
        Local $aHome[5] = [$g_aNavHomeSpots[$iSpotInt][0], $g_aNavHomeSpots[$iSpotInt][1], _
                $g_aNavHomeSpots[$iSpotInt][2], $g_aNavHomeSpots[$iSpotInt][3], $g_aNavHomeSpots[$iSpotInt][4]]
        $aRow = $aHome
        Return True
    EndIf
    If $iSceneType <> $SCENE_TYPE_STAFF_ROOM Then Return False
    If $iSpotInt < 0 Or $iSpotInt >= $NAV_STAFF_SPOT_COUNT Then Return False
    Local $aStaff[5] = [$g_aNavStaffSpots[$iSpotInt][0], $g_aNavStaffSpots[$iSpotInt][1], _
            $g_aNavStaffSpots[$iSpotInt][2], $g_aNavStaffSpots[$iSpotInt][3], $g_aNavStaffSpots[$iSpotInt][4]]
    ; Peggy : le point d'arret de sa place du passage (issue #1286).
    If $iSpotInt = $NAV_STAFF_SPOT_PEGGY Then
        Local $iStandX = 0, $iStandY = 0, $iFaceDx = 0, $iFaceDy = 0
        LightRules_PeggyStand(StaffRoom_GetPeggyPos(), $iStandX, $iStandY, $iFaceDx, $iFaceDy)
        $aStaff[0] = $iStandX
        $aStaff[1] = $iStandY
    EndIf
    $aRow = $aStaff
    Return True
EndFunc

; Case (point d'arret) d'un repere.
Func NavRoom_SpotCell($iSceneType, $iSpot, ByRef $iX, ByRef $iY)
    Local $aRow[5]
    If Not NavRoom_SpotRow($iSceneType, $iSpot, $aRow) Then Return False
    $iX = $aRow[0]
    $iY = $aRow[1]
    Return True
EndFunc

; Point ou James glisse une fois sur la case du repere. False : aucun.
Func NavRoom_SpotGlide($iSceneType, $iSpot, ByRef $fWorldX, ByRef $fWorldY)
    Local $aRow[5]
    If Not NavRoom_SpotRow($iSceneType, $iSpot, $aRow) Then Return False
    If $aRow[4] = 0 Or $aRow[2] = $NAV_ROOM_NO_POINT Then Return False
    Local $iRx = 0, $iRy = 0
    NavRoom_GetRenderOrigin($iSceneType, $iRx, $iRy)
    $fWorldX = $iRx + $aRow[2]
    $fWorldY = $iRy + $aRow[3]
    Return True
EndFunc

; Point monde d'un repere (ancrage des textes et des sauts) : son point s'il en
; a un, sinon le point d'arret de James dans sa case.
Func NavRoom_SpotWorld($iSceneType, $iSpot, ByRef $fWorldX, ByRef $fWorldY)
    Local $aRow[5]
    If Not NavRoom_SpotRow($iSceneType, $iSpot, $aRow) Then Return False
    If $aRow[2] <> $NAV_ROOM_NO_POINT Then
        Local $iRx = 0, $iRy = 0
        NavRoom_GetRenderOrigin($iSceneType, $iRx, $iRy)
        $fWorldX = $iRx + $aRow[2]
        $fWorldY = $iRy + $aRow[3]
        Return True
    EndIf
    NavClass_TeacherCellFeet($aRow[0], $aRow[1], $fWorldX, $fWorldY)
    Return True
EndFunc

; getStandDir : sens du regard de James arrive sur la case, s'il est le point
; d'arret d'un meuble.
Func NavRoom_StandFacing($iSceneType, $iX, $iY, ByRef $iDx, ByRef $iDy)
    If $iSceneType = $SCENE_TYPE_HOME Then Return NavRoom_FindStandDir($g_aNavHomeStandDirs, $iX, $iY, $iDx, $iDy)
    If $iSceneType <> $SCENE_TYPE_STAFF_ROOM Then Return False
    ; Point d'arret de Peggy, quand elle est la (issue #1286).
    If StaffRoom_IsPeggyPresent() Then
        Local $iStandX = 0, $iStandY = 0, $iFaceDx = 0, $iFaceDy = 0
        LightRules_PeggyStand(StaffRoom_GetPeggyPos(), $iStandX, $iStandY, $iFaceDx, $iFaceDy)
        If $iStandX = $iX And $iStandY = $iY Then
            $iDx = $iFaceDx
            $iDy = $iFaceDy
            Return True
        EndIf
    EndIf
    ; Point d'arret d'Eddy, quand il est la : tourne vers lui (issue #1311).
    If StaffRoom_IsEddyPresent() And $iX = $NAV_STAFF_EDDY_STAND_X And $iY = $NAV_STAFF_EDDY_STAND_Y Then
        $iDx = $NAV_STAFF_EDDY_X - $NAV_STAFF_EDDY_STAND_X
        $iDy = $NAV_STAFF_EDDY_Y - $NAV_STAFF_EDDY_STAND_Y
        Return True
    EndIf
    Return NavRoom_FindStandDir($g_aNavStaffStandDirs, $iX, $iY, $iDx, $iDy)
EndFunc

Func NavRoom_FindStandDir(ByRef $aDirs, $iX, $iY, ByRef $iDx, ByRef $iDy)
    For $i = 0 To UBound($aDirs) - 1
        If $aDirs[$i][0] = $iX And $aDirs[$i][1] = $iY Then
            $iDx = $aDirs[$i][2]
            $iDy = $aDirs[$i][3]
            Return True
        EndIf
    Next
    Return False
EndFunc

; ============================================================================
; Deplacement libre au clic (Manager.hx l. 3817)
; ============================================================================

; freeMove() : salle des profs, et maison hors arret maladie.
Func NavRoom_CanFreeMove()
    If Scene_IsStaffRoom() Then Return True
    If Scene_IsHome() Then Return Not Mission_IsCurrentSceneSickLeave()
    Return False
EndFunc

; Clic sur le sol (apres les objets cliquables) : James part vers la case.
; Rend True si le clic est consomme.
Func NavRoom_HandleFloorClick()
    If Not NavRoom_CanFreeMove() Then Return False
    If TeacherCutscene_IsActive() Or Teacher_HasSpecialAnimation() Then Return False
    Local $iMouseX = 0, $iMouseY = 0
    If Not Input_GetGameMousePoint($iMouseX, $iMouseY) Then Return False
    Local $fWorldX = Render_ScreenToWorldX($iMouseX)
    Local $fWorldY = Render_ScreenToWorldY($iMouseY)
    NavClass_EnsureGrid()
    Local $iX = 0, $iY = 0
    NavClass_FeetToCell($fWorldX, $fWorldY, $iX, $iY)
    If Not NavGrid_NearestFreeCell($iX, $iY, $NAV_ACTOR_TEACHER) Then Return False
    $g_fNavRoomFeedbackX = $fWorldX
    $g_fNavRoomFeedbackY = $fWorldY
    $g_fNavRoomFeedbackMs = 0
    $g_tScene[$SCENE_PROF_RESTING] = False
    NavClass_TeacherGotoCell($iX, $iY, TeacherTired_GetWalkSpeedMult())
    Return True
EndFunc

; Marche libre de James hors cinematique : une image. Appele par Teacher_Update.
; Rend True tant qu'il marche ; a l'arrivee, Teacher_Update prend la pose
; d'arret (pyjama compris).
Func NavRoom_UpdateFreeWalk()
    If Not NavRoom_HasGrid(Int($g_tScene[$SCENE_ACTIVE_TYPE])) Then Return False
    If Not NavClass_TeacherIsMoving() Then Return False
    Return Not NavClass_TeacherUpdate()
EndFunc

; Repere au sol du clic, dans la couche des effets.
Func NavRoom_DrawFeedback($hGraphics)
    If $g_fNavRoomFeedbackMs < 0 Or $hGraphics = 0 Then Return
    $g_fNavRoomFeedbackMs += NavClass_GetDeltaMs()
    If $g_fNavRoomFeedbackMs >= $NAV_ROOM_FEEDBACK_MS Or Not NavRoom_HasGrid(Int($g_tScene[$SCENE_ACTIVE_TYPE])) Then
        $g_fNavRoomFeedbackMs = -1
        Return
    EndIf
    Local $fT = $g_fNavRoomFeedbackMs / $NAV_ROOM_FEEDBACK_MS
    Local $fRadius = $NAV_ROOM_FEEDBACK_RADIUS + $NAV_ROOM_FEEDBACK_GROW * $fT
    Local $iAlpha = Int(255 * (1 - $fT))
    Local $hPen = _GDIPlus_PenCreate(BitOR(BitShift($iAlpha, -24), $NAV_ROOM_FEEDBACK_COLOR_RGB), Render_ScaledSize(1))
    Local $fW = Render_ScaledSize($fRadius * 2)
    Local $fH = $fW * 0.6
    _GDIPlus_GraphicsDrawEllipse($hGraphics, Render_WorldToScreenX($g_fNavRoomFeedbackX) - $fW / 2, _
            Render_WorldToScreenY($g_fNavRoomFeedbackY) - $fH / 2, $fW, $fH, $hPen)
    _GDIPlus_PenDispose($hPen)
EndFunc
