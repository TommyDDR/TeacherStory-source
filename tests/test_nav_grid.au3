#include-once
#include "..\src\NavGrid.au3"
#include "_assert.au3"

; Grille de navigation de la classe (US #1160) : obstacles, couts de James et des
; autres acteurs, A* a 4 voisins, cible inatteignable, points et repere de
; l'original.

; Origine de la grille des tables dans le repere de la salle (Scene.au3 :
; salle + (114, 111)) : avec elle, les points calcules sont relatifs a la salle,
; comme les nodes (en pieds) de l'ancien graphe de l'ecole.
Global Const $_TEST_NAV_ORIGIN_X = 114
Global Const $_TEST_NAV_ORIGIN_Y = 111

; Classe vide de l'original : 12 x 12, porte en (1, 9).
Func _Test_NavInitClass()
    NavGrid_Init(12, 12, 1, 9, False)
EndFunc

; Vrai si deux cases consecutives du chemin sont voisines sur un seul axe.
Func _Test_NavPathIsFourConnected(ByRef $aPath, $iCount)
    For $i = 1 To $iCount - 1
        Local $iDx = Abs($aPath[$i][0] - $aPath[$i - 1][0])
        Local $iDy = Abs($aPath[$i][1] - $aPath[$i - 1][1])
        If $iDx + $iDy <> 1 Then Return False
    Next
    Return True
EndFunc

Func _Test_NavPathHitsBlocked(ByRef $aPath, $iCount, $iActor)
    For $i = 1 To $iCount - 1
        If NavGrid_IsBlocked($aPath[$i][0], $aPath[$i][1], $iActor) Then Return True
    Next
    Return False
EndFunc

Func _Test_NavPathHas(ByRef $aPath, $iCount, $iX, $iY)
    For $i = 0 To $iCount - 1
        If $aPath[$i][0] = $iX And $aPath[$i][1] = $iY Then Return True
    Next
    Return False
EndFunc

Func Test_NavGrid()
    _Test_Section("Grille de navigation de la classe (#1160)")

    ; --- Points de l'original (Manager.updateConstants) ----------------------
    _Test_NavInitClass()
    Local $iX = 0, $iY = 0
    NavGrid_GetPoint($NAV_POINT_EXIT, $iX, $iY)
    _eq($iX & "," & $iY, "1,9", "EXIT")
    NavGrid_GetPoint($NAV_POINT_BOARD, $iX, $iY)
    _eq($iX & "," & $iY, "6,11", "BOARD")
    NavGrid_GetPoint($NAV_POINT_ACT_SPOT, $iX, $iY)
    _eq($iX & "," & $iY, "6,10", "ACT_SPOT")
    NavGrid_GetPoint($NAV_POINT_DESK, $iX, $iY)
    _eq($iX & "," & $iY, "5,10", "DESK")
    NavGrid_GetPoint($NAV_POINT_CORNER1, $iX, $iY)
    _eq($iX & "," & $iY, "11,11", "CORNER1")
    NavGrid_GetPoint($NAV_POINT_CORNER2, $iX, $iY)
    _eq($iX & "," & $iY, "11,1", "CORNER2")
    _ok(Not NavGrid_GetPoint($NAV_POINT_COUNT, $iX, $iY), "point inconnu")

    ; --- Murs et marge -----------------------------------------------------
    _ok(NavGrid_IsBlocked(0, 5), "mur du couloir (x = 0)")
    _ok(NavGrid_IsBlocked(0, 9), "le mur bloque aussi la case de la porte")
    _ok(NavGrid_IsBlocked(5, 0), "mur du fond (y = 0)")
    _ok(NavGrid_IsBlocked(12, 3), "mur x = RWID")
    _ok(NavGrid_IsBlocked(3, 12), "mur y = RHEI")
    _ok(Not NavGrid_IsBlocked(5, 5), "la salle est libre")
    _ok(Not NavGrid_IsBlocked(-2, 8), "la marge est libre en classe (couloir)")
    _ok(NavGrid_IsBlocked(-21, 0), "hors de la grille = bloque")
    _ok(Not NavGrid_IsBlocked(31, 31), "derniere case de la marge")
    _ok(NavGrid_IsBlocked(32, 31), "au-dela de la marge")

    ; --- Signature de la grille de debug F8 (#1311) ------------------------
    ; Ligne y = 0 (mur), puis y = 1 avec une case reservee a James et un siege.
    _eq(NavGrid_TeacherStateSignature(4, 0, 6, 0), "111", "signature : mur du fond")
    _eq(NavGrid_TeacherStateSignature(4, 1, 6, 1), "000", "signature : cases libres")
    NavGrid_SetBlocked(5, 1, True, True)
    NavGrid_SetSeat(6, 1, True)
    _eq(NavGrid_TeacherStateSignature(4, 1, 6, 1), "012", "signature : bloquee pour James, siege")
    _eq(NavGrid_TeacherStateSignature(-21, 1, -21, 1), "1", "signature : hors grille")
    NavGrid_SetBlocked(5, 1, False, True)
    NavGrid_SetSeat(6, 1, False)

    ; --- Hors classe : tout est bloque sauf la salle -------------------------
    NavGrid_Init(7, 11, 4, 1, True)
    _ok(NavGrid_IsBlocked(-2, 5), "fillAll : la marge est bloquee")
    _ok(Not NavGrid_IsBlocked(3, 5), "fillAll : la salle est liberee")
    _ok(NavGrid_IsBlocked(0, 5), "fillAll : les murs restent")
    NavGrid_SetBlocked(3, 5, True, True)
    _ok(NavGrid_IsBlocked(3, 5, $NAV_ACTOR_TEACHER), "case bloquee pour James seul")
    _ok(Not NavGrid_IsBlocked(3, 5, $NAV_ACTOR_OTHER), "... libre pour les autres")

    ; --- A* : chemin a 4 voisins ---------------------------------------------
    _Test_NavInitClass()
    Local $aPath[0][2]
    Local $iCount = NavGrid_FindPath(2, 2, 6, 5, $NAV_ACTOR_TEACHER, $aPath)
    _eq($iCount, 8, "salle libre : |dx| + |dy| + 1 cases, depart compris")
    _eq($aPath[0][0] & "," & $aPath[0][1], "2,2", "le chemin commence par la case de depart")
    _eq($aPath[$iCount - 1][0] & "," & $aPath[$iCount - 1][1], "6,5", "... et finit sur la cible")
    _ok(_Test_NavPathIsFourConnected($aPath, $iCount), "un seul axe a la fois")

    _eq(NavGrid_FindPath(4, 4, 4, 4, $NAV_ACTOR_TEACHER, $aPath), 0, "meme case : rien a parcourir")
    _eq(NavGrid_FindPath(4, 4, 60, 4, $NAV_ACTOR_TEACHER, $aPath), 0, "cible hors grille : rien")

    ; Rangee de tables de x = 2 a 9 en y = 7 (les sieges en y = 6) : pour passer
    ; de devant (y = 9) au rang (y = 6), il faut contourner par x = 1 ou x = 10.
    NavGrid_SetSquareBlocked(2, 7, 8, 1, True)
    $iCount = NavGrid_FindPath(5, 9, 5, 6, $NAV_ACTOR_TEACHER, $aPath)
    _ok($iCount > 0, "le rang est atteignable en contournant les tables")
    _ok(Not _Test_NavPathHitsBlocked($aPath, $iCount, $NAV_ACTOR_TEACHER), "le chemin ne traverse aucune table")
    _ok(_Test_NavPathIsFourConnected($aPath, $iCount), "... toujours case par case")
    _ok(_Test_NavPathHas($aPath, $iCount, 1, 7) Or _Test_NavPathHas($aPath, $iCount, 10, 7), "... par une colonne libre")

    ; Une colonne qui n'a qu'une table (ici x = 6 bloque en y = 7 seulement) ne
    ; ferme pas le passage par les colonnes voisines au rang suivant.
    _Test_NavInitClass()
    NavGrid_SetBlocked(6, 7, True)
    $iCount = NavGrid_FindPath(6, 9, 6, 5, $NAV_ACTOR_TEACHER, $aPath)
    _eq($iCount, 7, "une table isolee se contourne d'une case")
    _ok(Not _Test_NavPathHitsBlocked($aPath, $iCount, $NAV_ACTOR_TEACHER), "... sans la traverser")

    ; --- Couts -------------------------------------------------------------
    _Test_NavInitClass()
    _eq(NavGrid_MoveCost(1, 5, $NAV_ACTOR_OTHER), 4, "spf : colonne x = 1 a 4")
    _eq(NavGrid_MoveCost(1, 5, $NAV_ACTOR_TEACHER), 1, "tpf : la colonne x = 1 ne coute rien de plus")
    _eq(NavGrid_MoveCost(3, 10, $NAV_ACTOR_OTHER), 4, "spf : zone du bureau (y >= DESK.y, x >= DESK.x - 2)")
    _eq(NavGrid_MoveCost(2, 10, $NAV_ACTOR_OTHER), 1, "spf : a gauche de la zone du bureau")
    _eq(NavGrid_MoveCost(5, 9, $NAV_ACTOR_OTHER), 1, "spf : devant la zone du bureau")
    NavGrid_SetSeat(5, 4, True)
    _eq(NavGrid_MoveCost(5, 4, $NAV_ACTOR_TEACHER), 8, "tpf : siege occupe a 8")
    _eq(NavGrid_MoveCost(5, 4, $NAV_ACTOR_OTHER), 8, "spf : siege occupe a 8 (bug de l'original corrige)")
    NavGrid_ClearSeats()
    _eq(NavGrid_MoveCost(5, 4, $NAV_ACTOR_OTHER), 1, "siege libere")

    ; James evite un rang de sieges occupes s'il peut le longer pour moins cher.
    _Test_NavInitClass()
    For $x = 2 To 9
        NavGrid_SetSeat($x, 6, True)
    Next
    $iCount = NavGrid_FindPath(1, 6, 10, 6, $NAV_ACTOR_TEACHER, $aPath)
    Local $bThroughSeat = False
    For $i = 1 To $iCount - 2
        If $aPath[$i][1] = 6 Then $bThroughSeat = True
    Next
    _ok(Not $bThroughSeat, "James longe les eleves assis plutot que de les enjamber")
    _eq($iCount, 12, "... pour deux cases de detour")
    ; Les eleves aussi depuis la correction du bug.
    $iCount = NavGrid_FindPath(10, 6, 2, 5, $NAV_ACTOR_OTHER, $aPath)
    _ok($iCount > 0 And Not _Test_NavPathHas($aPath, $iCount, 5, 6), "un eleve contourne les sieges occupes")

    ; Les autres acteurs evitent la colonne de la porte s'ils le peuvent.
    _Test_NavInitClass()
    $iCount = NavGrid_FindPath(1, 2, 1, 8, $NAV_ACTOR_OTHER, $aPath)
    Local $iOnDoorColumn = 0
    For $i = 1 To $iCount - 2
        If $aPath[$i][0] = 1 Then $iOnDoorColumn += 1
    Next
    _eq($iOnDoorColumn, 0, "spf : le long trajet passe a cote de la colonne de la porte")

    ; --- Cible inatteignable -----------------------------------------------
    _Test_NavInitClass()
    NavGrid_SetBlocked(5, 3, True)
    NavGrid_SetBlocked(5, 5, True)
    NavGrid_SetBlocked(4, 4, True)
    NavGrid_SetBlocked(6, 4, True)
    _eq(NavGrid_FindPath(2, 9, 5, 4, $NAV_ACTOR_TEACHER, $aPath), 0, "cible emmuree : rien (placement direct)")
    _ok(NavGrid_FindPath(5, 4, 2, 9, $NAV_ACTOR_TEACHER, $aPath) = 0, "depart emmure : rien non plus")
    _eq(NavGrid_FindPath(2, 9, 5, 3, $NAV_ACTOR_TEACHER, $aPath), 0, "cible bloquee : rien")
    NavGrid_SetBlocked(7, 7, True, True)
    _eq(NavGrid_FindPath(2, 9, 7, 7, $NAV_ACTOR_TEACHER, $aPath), 0, "cible bloquee pour James seul : rien pour lui")
    _ok(NavGrid_FindPath(2, 9, 7, 7, $NAV_ACTOR_OTHER, $aPath) > 0, "... un chemin pour les autres")
    ; Un acteur pose sur une case bloquee en repart.
    _Test_NavInitClass()
    NavGrid_SetBlocked(4, 4, True)
    _ok(NavGrid_FindPath(4, 4, 7, 4, $NAV_ACTOR_TEACHER, $aPath) = 4, "le depart peut etre une case bloquee")

    ; --- Position de James dans la case ---------------------------------------
    _Test_NavInitClass()
    Local $fXr = 0, $fYr = 0
    _ok(Not NavGrid_GetTeacherInCase(6, 11, $fXr, $fYr), "case sans reglage")
    _eq($fXr & "," & $fYr, "0.5,0.5", "... centre de la case")
    NavGrid_SetTeacherInCase(6, 11, 0.5, 0.9)
    _ok(NavGrid_GetTeacherInCase(6, 11, $fXr, $fYr), "case reglee (BOARD)")
    _eq($fXr & "," & $fYr, "0.5,0.9", "... au tableau (0.5, 0.9)")

    ; --- Repere : cases de l'original sur la salle ---------------------------
    NavGrid_SeatCell(0, 0, $iX, $iY)
    _eq($iX & "," & $iY, "2,6", "siege (rangee 0, colonne 0) -> case (2, 6)")
    NavGrid_SeatCell(2, 7, $iX, $iY)
    _eq($iX & "," & $iY, "9,2", "siege (rangee 2, colonne 7) -> case (9, 2)")
    Local $fX = 0, $fY = 0
    NavGrid_LatticeToCase(1, 3, $fX, $fY)
    _ok(Abs($fX - 5) < 0.001 And Abs($fY - 4.45) < 0.001, "un eleve assis est en (0.5, 0.95) de sa case")

    ; Les points nommes de l'original retombent sur les reperes que l'ancien
    ; graphe de l'ecole avait poses a la main (a quelques unites pres).
    Local $fWx = 0, $fWy = 0
    NavGrid_CaseToFeet(1, 9, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fWx, $fWy, NavGrid_ClassHeight(1, 9))
    _ok(Abs($fWx - 63) <= 4 And Abs($fWy - 91) <= 4, "EXIT -> node DOOR (" & Round($fWx, 1) & "," & Round($fWy, 1) & ")")
    NavGrid_CaseToFeet(6, 11.4, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fWx, $fWy, NavGrid_ClassHeight(6, 11))
    _ok(Abs($fWx - 102) <= 2 And Abs($fWy - 137) <= 2, "BOARD (0.5, 0.9) -> node BACKBOARD (" & Round($fWx, 1) & "," & Round($fWy, 1) & ")")
    NavGrid_CaseToFeet(6, 10, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fWx, $fWy, NavGrid_ClassHeight(6, 10))
    _ok(Abs($fWx - 120) <= 4 And Abs($fWy - 131) <= 4, "ACT_SPOT -> node ATTACK")
    NavGrid_CaseToFeet(5, 10, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fWx, $fWy, NavGrid_ClassHeight(5, 10))
    _ok(Abs($fWx - 110) <= 4 And Abs($fWy - 124) <= 4, "DESK -> node DESKTOP")
    _eq(NavGrid_ClassHeight(5, 10), 3, "DESK est sur l'estrade")
    _eq(NavGrid_ClassHeight(2, 10), 0, "x = 2 n'est pas sur l'estrade")

    ; Siege : l'ancre d'eleve deduite des pieds est l'ancre de la scene
    ; (grille + (-5, -50)).
    NavGrid_LatticeToCase(1, 3, $fX, $fY)
    NavGrid_CaseToFeet($fX, $fY, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fWx, $fWy)
    Local $fAnchorX = $fWx + $NAV_STUDENT_ANCHOR_FROM_FEET_X
    Local $fAnchorY = $fWy + $NAV_STUDENT_ANCHOR_FROM_FEET_Y
    _ok(Abs($fAnchorX - (114 + 28 + 42 - 5)) < 0.001 And Abs($fAnchorY - (111 - 14 + 21 - 50)) < 0.001, "ancre d'un eleve assis = ancre de son siege")

    ; Aller-retour pieds <-> cases.
    NavGrid_CaseToFeet(7.3, 4.6, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fWx, $fWy)
    NavGrid_FeetToCase($fWx, $fWy, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fX, $fY)
    _ok(Abs($fX - 7.3) < 0.0001 And Abs($fY - 4.6) < 0.0001, "pieds -> cases -> pieds")
    ; Sur l'estrade, le point dessine plus haut retombe sur sa case.
    NavGrid_FeetToCaseOnFloor(102, 137, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fX, $fY)
    _eq(NavGrid_CellOf($fX) & "," & NavGrid_CellOf($fY), "6,11", "node BACKBOARD -> case BOARD")
    NavGrid_FeetToCaseOnFloor(63, 91, $_TEST_NAV_ORIGIN_X, $_TEST_NAV_ORIGIN_Y, $fX, $fY)
    _eq(NavGrid_CellOf($fX) & "," & NavGrid_CellOf($fY), "1,9", "node DOOR -> case EXIT")
    _eq(NavGrid_CellOf(2.5) & "," & NavGrid_CellOf(2.49) & "," & NavGrid_CellOf(-1.6), "3,2,-2", "case la plus proche")
    ; --- Hors classe (#1165) --------------------------------------------------
    _Test_Section("Grilles de la salle des profs et de la maison (#1165)")
    Local $aRoomPath[0][2]
    NavGrid_BuildStaffRoom()
    Local $iEx = 0, $iEy = 0
    NavGrid_GetPoint($NAV_POINT_EXIT, $iEx, $iEy)
    _eq($iEx & "," & $iEy, "4,1", "salle des profs : porte en (4, 1)")
    _ok(NavGrid_IsBlocked(-1, 5) And NavGrid_IsBlocked(7, 5) And NavGrid_IsBlocked(3, 11) And NavGrid_IsBlocked(3, -2), _
            "fillAll : tout est bloque hors de la salle")
    _ok(NavGrid_IsBlocked(0, 5) And NavGrid_IsBlocked(3, 0), "murs sur x = 0 et y = 0")
    _ok(Not NavGrid_IsBlocked(1, 5) And Not NavGrid_IsBlocked(6, 10), "l'interieur est libre")
    _ok(NavGrid_IsBlocked(2, 1) And NavGrid_IsBlocked(6, 3) And NavGrid_IsBlocked(5, 8), "mobilier : chaise du bureau, table, chaises")
    _ok(NavGrid_IsBlocked(4, 6, $NAV_ACTOR_TEACHER) And Not NavGrid_IsBlocked(4, 6, $NAV_ACTOR_OTHER), _
            "grande table 2 x 4 : bloquee pour James seulement")
    Local $fXr = 0, $fYr = 0
    NavGrid_GetTeacherInCase(6, 1, $fXr, $fYr)
    _eq($fXr & "," & $fYr, "0.5,0.8", "devant la machine a cafe : (0.5, 0.8)")
    Local $iN = NavGrid_FindPath(4, 1, 1, 9, $NAV_ACTOR_TEACHER, $aRoomPath)
    _ok($iN > 0 And Not _Test_NavPathHitsBlocked($aRoomPath, $iN, $NAV_ACTOR_TEACHER), "de la porte a Einstein, sans traverser la grande table")

    NavGrid_BuildHome()
    NavGrid_GetPoint($NAV_POINT_EXIT, $iEx, $iEy)
    _eq($iEx & "," & $iEy, "1,4", "maison : porte en (1, 4)")
    _ok(NavGrid_IsBlocked(1, 3, $NAV_ACTOR_TEACHER) And NavGrid_IsBlocked(2, 2, $NAV_ACTOR_TEACHER) _
            And Not NavGrid_IsBlocked(1, 3, $NAV_ACTOR_OTHER), "lit 3 x 2 : bloque pour James seulement")
    _ok(Not NavGrid_IsBlocked(3, 2, $NAV_ACTOR_TEACHER), "... et pas au-dela")
    _ok(NavGrid_IsBlocked(2, 6) And NavGrid_IsBlocked(7, 8) And NavGrid_IsBlocked(4, 6), "salle de bain : rangees 6 a 8 bloquees")
    _ok(Not NavGrid_IsBlocked(5, 6) And Not NavGrid_IsBlocked(3, 7), "... sauf (5, 6) et (3, 7)")
    _ok(Not NavGrid_IsBlocked(4, 7) And Not NavGrid_IsBlocked(6, 8) And Not NavGrid_IsBlocked(5, 9), "... et x = 4 a 6 jusqu'a y = 9")
    _ok(NavGrid_IsBlocked(3, 9) And NavGrid_IsBlocked(7, 9), "le mur du fond reste ailleurs")
    _ok(NavGrid_IsBlocked(6, 2) And NavGrid_IsBlocked(6, 4) And NavGrid_IsBlocked(4, 1), "mobilier : table basse, bureau, chaise")
    $iN = NavGrid_FindPath(3, 4, 5, 8, $NAV_ACTOR_TEACHER, $aRoomPath)
    _ok($iN > 0 And _Test_NavPathHas($aRoomPath, $iN, 5, 6), "la salle de bain s'atteint par (5, 6)")

    ; Clic sur une case bloquee : premiere voisine libre (gauche, droite, haut, bas...).
    Local $iCx = 6, $iCy = 4
    _ok(NavGrid_NearestFreeCell($iCx, $iCy), "bureau clique : une voisine est libre")
    _eq($iCx & "," & $iCy, "5,4", "... la gauche d'abord")
    $iCx = 0
    $iCy = 5
    NavGrid_NearestFreeCell($iCx, $iCy)
    _eq($iCx & "," & $iCy, "1,5", "mur gauche clique : la case de droite")
    $iCx = 4
    $iCy = 4
    NavGrid_NearestFreeCell($iCx, $iCy)
    _eq($iCx & "," & $iCy, "4,4", "case libre : inchangee")
    $iCx = -5
    $iCy = -5
    _ok(Not NavGrid_NearestFreeCell($iCx, $iCy), "loin hors de la salle : aucune case")

    ; autoRun : plus de 6 cases, trot a x 1.5.
    _eq(NavGrid_TripMul(1, $NAV_AUTORUN_MUL, 7), 1, "6 cases de chemin : pas")
    _eq(NavGrid_TripMul(1, $NAV_AUTORUN_MUL, 8), 1.5, "7 cases : trot")
    _eq(NavGrid_TripMul(0.5, 0, 20), 0.5, "sans autoRun : le multiplicateur du trajet")
EndFunc
