#include-once
#include "SkillScoreUnits.au3"

; ============================================================================
; Grille de navigation des salles (US #1160)
; ----------------------------------------------------------------------------
; Port de la lib mt.deepnight.PathFinder et de Manager.initPathFinders de
; l'original : chaque salle est une grille de cases, tous les acteurs y cherchent
; leur chemin par un A* a 4 voisins (le 3e argument du constructeur, les
; diagonales, est a false dans l'original), sans lissage (la lib en a un,
; l'original ne l'appelle jamais).
;
; La grille couvre la salle (RWID x RHEI cases) plus une marge de PF_PADDING
; cases tout autour : c'est la que passent le couloir et la rue. En classe la
; marge est libre ; hors classe, l'original bloque tout puis libere la salle
; (fillAll).
;
; Deux cartes de cout, comme l'original :
;   - James (tpf) : 8 sur la case d'un eleve assis, 1 ailleurs ;
;   - les autres acteurs (spf : eleves, assistants, livreur) : 4 sur la colonne
;     x = 1, 4 dans la zone du bureau (y >= DESK.y et x >= DESK.x - 2), 8 sur la
;     case d'un eleve assis, 1 ailleurs. L'original decale l'index du siege de
;     +PF_PADDING au lieu de -PF_PADDING et n'applique donc jamais ce 8 : le
;     bug est corrige ici.
;
; POURQUOI UN MODULE A PART : il ne depend que de lui-meme (et des unites de
; SkillScoreUnits.au3) et se teste seul (tests\test_nav_grid.au3). Ce qui lit la
; scene (tables, eleves, decor) vit dans NavClass.au3.
;
; Coordonnees : (x, y) de l'original, en cases de la salle. La case (0, 0) est
; le coin du mur ; l'index plat d'une case est (x + PAD) + (y + PAD) * largeur.
; ============================================================================

; Marge de la grille autour de la salle (Const.PF_PADDING).
Global Const $NAV_PAD = 20

; Acteurs : James (tpf) ou tous les autres (spf).
Global Const $NAV_ACTOR_TEACHER = 0
Global Const $NAV_ACTOR_OTHER = 1

; Couts de deplacement (Manager.initPathFinders).
Global Const $NAV_COST_STEP = 1
Global Const $NAV_COST_ZONE = 4
Global Const $NAV_COST_SEAT = 8
; Colonne de la porte, ecrite en dur dans le spf de l'original (tx == PAD + 1).
Global Const $NAV_DOOR_COLUMN_X = 1

; Points de la salle (Manager.updateConstants), indices de NavGrid_GetPoint.
Global Enum _
        $NAV_POINT_EXIT = 0, _
        $NAV_POINT_BOARD, _
        $NAV_POINT_ACT_SPOT, _
        $NAV_POINT_DESK, _
        $NAV_POINT_CORNER1, _
        $NAV_POINT_CORNER2, _
        $NAV_POINT_COUNT

; Position dans la case par defaut (Iso.getInCasePos).
Global Const $NAV_INCASE_DEFAULT = 0.5

; Dimensions courantes.
Global $g_iNavRwid = 0
Global $g_iNavRhei = 0
Global $g_iNavGw = 0
Global $g_iNavGh = 0
Global $g_iNavCells = 0
Global $g_aNavPointX[$NAV_POINT_COUNT]
Global $g_aNavPointY[$NAV_POINT_COUNT]

; Cartes plates (une valeur par case de la grille).
Global $g_aNavBlockAll[1]       ; bloque pour tous les acteurs
Global $g_aNavBlockTeacher[1]   ; bloque pour James seul (lit, grande table de la maison)
Global $g_aNavSeat[1]           ; un eleve est assis sur cette case
Global $g_aNavInCaseX[1]        ; position de James dans la case (Teacher.setInCasePos), -1 = defaut
Global $g_aNavInCaseY[1]

; Memoire de travail de l'A* (horodatee : rien a vider entre deux recherches).
Global $g_aNavG[1]
Global $g_aNavParent[1]
Global $g_aNavOpenStamp[1]
Global $g_aNavClosedStamp[1]
Global $g_iNavStamp = 0
Global $g_aNavHeapKey[1]
Global $g_aNavHeapCell[1]
Global $g_iNavHeapCount = 0
Global $g_iNavHeapSeq = 0
; Nombre de cases ouvertes par la derniere recherche (mesure, tests).
Global $g_iNavLastExpanded = 0

; ============================================================================
; Construction
; ============================================================================

; Prepare la grille d'une salle de $iRwid x $iRhei cases dont la porte est en
; ($iExitX, $iExitY). $bFillAll : salle hors classe, ou tout est bloque sauf la
; salle elle-meme (tpf.fillAll / spf.fillAll puis liberation des cases de la
; salle). Les murs (rangees 0 et RHEI, colonnes 0 et RWID) sont poses dans tous
; les cas, comme a la fin d'initPathFinders.
Func NavGrid_Init($iRwid, $iRhei, $iExitX, $iExitY, $bFillAll = False)
    $g_iNavRwid = Int($iRwid)
    $g_iNavRhei = Int($iRhei)
    $g_iNavGw = $g_iNavRwid + 2 * $NAV_PAD
    $g_iNavGh = $g_iNavRhei + 2 * $NAV_PAD
    $g_iNavCells = $g_iNavGw * $g_iNavGh

    Local $bFill = ($bFillAll ? True : False)
    ReDim $g_aNavBlockAll[$g_iNavCells]
    ReDim $g_aNavBlockTeacher[$g_iNavCells]
    ReDim $g_aNavSeat[$g_iNavCells]
    ReDim $g_aNavInCaseX[$g_iNavCells]
    ReDim $g_aNavInCaseY[$g_iNavCells]
    ReDim $g_aNavG[$g_iNavCells]
    ReDim $g_aNavParent[$g_iNavCells]
    ReDim $g_aNavOpenStamp[$g_iNavCells]
    ReDim $g_aNavClosedStamp[$g_iNavCells]
    ; Le tas recoit au plus une entree par relachement : 4 par case.
    ReDim $g_aNavHeapKey[$g_iNavCells * 4 + 1]
    ReDim $g_aNavHeapCell[$g_iNavCells * 4 + 1]
    For $i = 0 To $g_iNavCells - 1
        $g_aNavBlockAll[$i] = $bFill
        $g_aNavBlockTeacher[$i] = False
        $g_aNavSeat[$i] = False
        $g_aNavInCaseX[$i] = -1
        $g_aNavInCaseY[$i] = -1
        $g_aNavOpenStamp[$i] = 0
        $g_aNavClosedStamp[$i] = 0
    Next
    $g_iNavStamp = 0

    If $bFill Then
        For $x = 0 To $g_iNavRwid - 1
            For $y = 0 To $g_iNavRhei - 1
                NavGrid_SetBlocked($x, $y, False)
            Next
        Next
    EndIf

    For $i = 0 To $g_iNavRwid - 1
        NavGrid_SetBlocked($i, 0, True)
        NavGrid_SetBlocked($i, $g_iNavRhei, True)
    Next
    For $i = 0 To $g_iNavRhei - 1
        NavGrid_SetBlocked(0, $i, True)
        NavGrid_SetBlocked($g_iNavRwid, $i, True)
    Next

    ; Points nommes (Manager.updateConstants).
    $g_aNavPointX[$NAV_POINT_EXIT] = Int($iExitX)
    $g_aNavPointY[$NAV_POINT_EXIT] = Int($iExitY)
    $g_aNavPointX[$NAV_POINT_BOARD] = Int($g_iNavRwid * 0.5)
    $g_aNavPointY[$NAV_POINT_BOARD] = $g_iNavRhei - 1
    $g_aNavPointX[$NAV_POINT_ACT_SPOT] = $g_aNavPointX[$NAV_POINT_BOARD]
    $g_aNavPointY[$NAV_POINT_ACT_SPOT] = $g_aNavPointY[$NAV_POINT_BOARD] - 1
    $g_aNavPointX[$NAV_POINT_DESK] = Int($g_iNavRwid * 0.5) - 1
    $g_aNavPointY[$NAV_POINT_DESK] = $g_iNavRhei - 2
    $g_aNavPointX[$NAV_POINT_CORNER1] = $g_iNavRwid - 1
    $g_aNavPointY[$NAV_POINT_CORNER1] = $g_iNavRhei - 1
    $g_aNavPointX[$NAV_POINT_CORNER2] = $g_iNavRwid - 1
    $g_aNavPointY[$NAV_POINT_CORNER2] = 1
EndFunc

; Case d'un point nomme de la salle. False si l'indice ne designe rien.
Func NavGrid_GetPoint($iPoint, ByRef $iX, ByRef $iY)
    If $iPoint < 0 Or $iPoint >= $NAV_POINT_COUNT Then Return False
    $iX = $g_aNavPointX[$iPoint]
    $iY = $g_aNavPointY[$iPoint]
    Return True
EndFunc

; Index plat d'une case, -1 hors de la grille (marge comprise).
Func NavGrid_Index($iX, $iY)
    Local $iGx = Int($iX) + $NAV_PAD
    Local $iGy = Int($iY) + $NAV_PAD
    If $iGx < 0 Or $iGy < 0 Or $iGx >= $g_iNavGw Or $iGy >= $g_iNavGh Then Return -1
    Return $iGx + $iGy * $g_iNavGw
EndFunc

; Bloque ou libere une case. $bTeacherOnly : seulement pour James (le lit et la
; grande table de la maison ne sont poses que sur tpf).
Func NavGrid_SetBlocked($iX, $iY, $bBlocked, $bTeacherOnly = False)
    Local $i = NavGrid_Index($iX, $iY)
    If $i < 0 Then Return
    If $bTeacherOnly Then
        $g_aNavBlockTeacher[$i] = ($bBlocked ? True : False)
    Else
        $g_aNavBlockAll[$i] = ($bBlocked ? True : False)
    EndIf
EndFunc

; setSquareCollision : rectangle de $iW x $iH cases a partir de ($iX, $iY).
Func NavGrid_SetSquareBlocked($iX, $iY, $iW, $iH, $bBlocked, $bTeacherOnly = False)
    For $x = $iX To $iX + $iW - 1
        For $y = $iY To $iY + $iH - 1
            NavGrid_SetBlocked($x, $y, $bBlocked, $bTeacherOnly)
        Next
    Next
EndFunc

; Vrai si l'acteur ne peut pas entrer dans la case (hors grille = bloque).
Func NavGrid_IsBlocked($iX, $iY, $iActor = $NAV_ACTOR_OTHER)
    Local $i = NavGrid_Index($iX, $iY)
    If $i < 0 Then Return True
    If $g_aNavBlockAll[$i] Then Return True
    Return ($iActor = $NAV_ACTOR_TEACHER And $g_aNavBlockTeacher[$i])
EndFunc

; Etat des cases du rectangle pour James, un caractere par case : 1 bloquee,
; 2 siege occupe, 0 libre. Sert de cle au cache de la grille de debug (F8,
; issue #1311) : lecture directe des tableaux, sans appel par case.
Func NavGrid_TeacherStateSignature($iX0, $iY0, $iX1, $iY1)
    Local $sSig = ""
    For $y = $iY0 To $iY1
        Local $iGy = $y + $NAV_PAD
        For $x = $iX0 To $iX1
            Local $iGx = $x + $NAV_PAD
            If $iGx < 0 Or $iGy < 0 Or $iGx >= $g_iNavGw Or $iGy >= $g_iNavGh Then
                $sSig &= "1"
                ContinueLoop
            EndIf
            Local $i = $iGx + $iGy * $g_iNavGw
            If $g_aNavBlockAll[$i] Or $g_aNavBlockTeacher[$i] Then
                $sSig &= "1"
            ElseIf $g_aNavSeat[$i] Then
                $sSig &= "2"
            Else
                $sSig &= "0"
            EndIf
        Next
    Next
    Return $sSig
EndFunc

; Case occupee par un eleve assis (cout 8).
Func NavGrid_SetSeat($iX, $iY, $bOccupied)
    Local $i = NavGrid_Index($iX, $iY)
    If $i < 0 Then Return
    $g_aNavSeat[$i] = ($bOccupied ? True : False)
EndFunc

Func NavGrid_ClearSeats()
    For $i = 0 To $g_iNavCells - 1
        $g_aNavSeat[$i] = False
    Next
EndFunc

; Cout d'entree dans la case pour l'acteur (moveCost de tpf / spf).
Func NavGrid_MoveCost($iX, $iY, $iActor = $NAV_ACTOR_OTHER)
    Local $i = NavGrid_Index($iX, $iY)
    If $i < 0 Then Return $NAV_COST_STEP
    Return NavGrid_CellCost($i, Int($iX), Int($iY), $iActor)
EndFunc

Func NavGrid_CellCost($i, $iX, $iY, $iActor)
    If $iActor = $NAV_ACTOR_TEACHER Then
        If $g_aNavSeat[$i] Then Return $NAV_COST_SEAT
        Return $NAV_COST_STEP
    EndIf
    If $iX = $NAV_DOOR_COLUMN_X Then Return $NAV_COST_ZONE
    If $iY >= $g_aNavPointY[$NAV_POINT_DESK] And $iX >= $g_aNavPointX[$NAV_POINT_DESK] - 2 Then Return $NAV_COST_ZONE
    If $g_aNavSeat[$i] Then Return $NAV_COST_SEAT
    Return $NAV_COST_STEP
EndFunc

; Position de James dans une case (Teacher.setInCasePos). Les autres cases
; gardent la position par defaut (0.5, 0.5).
Func NavGrid_SetTeacherInCase($iX, $iY, $fXr, $fYr)
    Local $i = NavGrid_Index($iX, $iY)
    If $i < 0 Then Return
    $g_aNavInCaseX[$i] = $fXr
    $g_aNavInCaseY[$i] = $fYr
EndFunc

Func NavGrid_GetTeacherInCase($iX, $iY, ByRef $fXr, ByRef $fYr)
    $fXr = $NAV_INCASE_DEFAULT
    $fYr = $NAV_INCASE_DEFAULT
    Local $i = NavGrid_Index($iX, $iY)
    If $i < 0 Then Return False
    If $g_aNavInCaseX[$i] < 0 Then Return False
    $fXr = $g_aNavInCaseX[$i]
    $fYr = $g_aNavInCaseY[$i]
    Return True
EndFunc

; ============================================================================
; A*
; ============================================================================

; Chemin de ($iFromX, $iFromY) a ($iToX, $iToY) pour l'acteur, case par case,
; un seul axe a la fois. Ecrit les cases dans $aPath ([n][2] : x, y), la case de
; depart en tete comme le rend la lib de l'original, et rend leur nombre. Rend 0
; quand il n'y a rien a parcourir : meme case, case hors de la grille ou cible
; inatteignable -- l'appelant pose alors l'acteur sur la cible (Iso.goto).
;
; Comme la lib de l'original, la recherche part de la CIBLE et remonte vers le
; depart : le chemin se lit en suivant les parents depuis le depart. Le cout
; d'un chemin compte donc la case de depart et pas celle d'arrivee, ce qui ne
; change pas le choix (le depart est commun a tous les chemins). Le depart est
; accepte meme bloque : un acteur pose sur une case bloquee (marge d'une mise en
; scene) doit pouvoir en repartir ; une cible bloquee, elle, est inatteignable.
; Voisins dans l'ordre de l'original : gauche, droite, haut, bas. A egalite de
; cout, le tas prefere la case la plus proche du but, puis la premiere ouverte.
Func NavGrid_FindPath($iFromX, $iFromY, $iToX, $iToY, $iActor, ByRef $aPath)
    $g_iNavLastExpanded = 0
    Local $iStart = NavGrid_Index($iFromX, $iFromY)
    Local $iGoal = NavGrid_Index($iToX, $iToY)
    If $iStart < 0 Or $iGoal < 0 Or $iStart = $iGoal Then Return 0
    ; Une cible bloquee (table, bureau, mur) est inatteignable.
    If $g_aNavBlockAll[$iGoal] Then Return 0
    If $iActor = $NAV_ACTOR_TEACHER And $g_aNavBlockTeacher[$iGoal] Then Return 0

    Local $iGw = $g_iNavGw
    Local $iGh = $g_iNavGh
    Local $iStartGx = Mod($iStart, $iGw)
    Local $iStartGy = Int($iStart / $iGw)
    Local $bTeacher = ($iActor = $NAV_ACTOR_TEACHER)
    Local $iDeskX = $g_aNavPointX[$NAV_POINT_DESK] - 2 + $NAV_PAD
    Local $iDeskY = $g_aNavPointY[$NAV_POINT_DESK] + $NAV_PAD
    Local $iDoorGx = $NAV_DOOR_COLUMN_X + $NAV_PAD

    $g_iNavStamp += 1
    Local $iStamp = $g_iNavStamp
    $g_iNavHeapCount = 0
    $g_iNavHeapSeq = 0

    $g_aNavG[$iGoal] = 0
    $g_aNavParent[$iGoal] = -1
    $g_aNavOpenStamp[$iGoal] = $iStamp
    NavGrid_HeapPush($iGoal, Abs(Mod($iGoal, $iGw) - $iStartGx) + Abs(Int($iGoal / $iGw) - $iStartGy), _
            Abs(Mod($iGoal, $iGw) - $iStartGx) + Abs(Int($iGoal / $iGw) - $iStartGy))

    Local $bFound = False
    Local $aDx[4] = [-1, 1, 0, 0]
    Local $aDy[4] = [0, 0, -1, 1]
    While $g_iNavHeapCount > 0
        Local $iCur = NavGrid_HeapPop()
        If $g_aNavClosedStamp[$iCur] = $iStamp Then ContinueLoop
        $g_aNavClosedStamp[$iCur] = $iStamp
        $g_iNavLastExpanded += 1
        If $iCur = $iStart Then
            $bFound = True
            ExitLoop
        EndIf

        Local $iCx = Mod($iCur, $iGw)
        Local $iCy = Int($iCur / $iGw)
        Local $fCurG = $g_aNavG[$iCur]
        For $d = 0 To 3
            Local $iNx = $iCx + $aDx[$d]
            Local $iNy = $iCy + $aDy[$d]
            If $iNx < 0 Or $iNy < 0 Or $iNx >= $iGw Or $iNy >= $iGh Then ContinueLoop
            Local $iN = $iNx + $iNy * $iGw
            If $g_aNavClosedStamp[$iN] = $iStamp Then ContinueLoop
            If $iN <> $iStart Then
                If $g_aNavBlockAll[$iN] Then ContinueLoop
                If $bTeacher And $g_aNavBlockTeacher[$iN] Then ContinueLoop
            EndIf

            ; Cout d'entree (NavGrid_CellCost, deroule ici : la boucle est chaude).
            Local $iCost = $NAV_COST_STEP
            If $bTeacher Then
                If $g_aNavSeat[$iN] Then $iCost = $NAV_COST_SEAT
            ElseIf $iNx = $iDoorGx Then
                $iCost = $NAV_COST_ZONE
            ElseIf $iNy >= $iDeskY And $iNx >= $iDeskX Then
                $iCost = $NAV_COST_ZONE
            ElseIf $g_aNavSeat[$iN] Then
                $iCost = $NAV_COST_SEAT
            EndIf

            Local $fNewG = $fCurG + $iCost
            If $g_aNavOpenStamp[$iN] = $iStamp And $fNewG >= $g_aNavG[$iN] Then ContinueLoop
            $g_aNavG[$iN] = $fNewG
            $g_aNavParent[$iN] = $iCur
            $g_aNavOpenStamp[$iN] = $iStamp
            Local $iH = Abs($iNx - $iStartGx) + Abs($iNy - $iStartGy)
            NavGrid_HeapPush($iN, $fNewG + $iH, $iH)
        Next
    WEnd
    If Not $bFound Then Return 0

    ; Du depart vers la cible, en suivant les parents.
    Local $iCount = 0
    Local $iWalk = $iStart
    While $iWalk >= 0
        $iCount += 1
        $iWalk = $g_aNavParent[$iWalk]
    WEnd
    Local $aOut[$iCount][2]
    $iWalk = $iStart
    Local $k = 0
    While $iWalk >= 0
        $aOut[$k][0] = Mod($iWalk, $iGw) - $NAV_PAD
        $aOut[$k][1] = Int($iWalk / $iGw) - $NAV_PAD
        $k += 1
        $iWalk = $g_aNavParent[$iWalk]
    WEnd
    $aPath = $aOut
    Return $iCount
EndFunc

; Tas binaire minimal : cle = (f, h, ordre d'ouverture), en un seul nombre
; (f et h entiers bornes, ordre < 2^20) pour une seule comparaison par niveau.
Func NavGrid_HeapPush($iCell, $fF, $iH)
    $g_iNavHeapSeq += 1
    Local $fKey = ((Int($fF) * 4096) + Int($iH)) * 1048576 + $g_iNavHeapSeq
    Local $i = $g_iNavHeapCount
    $g_iNavHeapCount += 1
    While $i > 0
        Local $iUp = Int(($i - 1) / 2)
        If $g_aNavHeapKey[$iUp] <= $fKey Then ExitLoop
        $g_aNavHeapKey[$i] = $g_aNavHeapKey[$iUp]
        $g_aNavHeapCell[$i] = $g_aNavHeapCell[$iUp]
        $i = $iUp
    WEnd
    $g_aNavHeapKey[$i] = $fKey
    $g_aNavHeapCell[$i] = $iCell
EndFunc

Func NavGrid_HeapPop()
    Local $iTop = $g_aNavHeapCell[0]
    $g_iNavHeapCount -= 1
    Local $iN = $g_iNavHeapCount
    If $iN <= 0 Then Return $iTop
    Local $fKey = $g_aNavHeapKey[$iN]
    Local $iCell = $g_aNavHeapCell[$iN]
    Local $i = 0
    While True
        Local $iChild = $i * 2 + 1
        If $iChild >= $iN Then ExitLoop
        If $iChild + 1 < $iN And $g_aNavHeapKey[$iChild + 1] < $g_aNavHeapKey[$iChild] Then $iChild += 1
        If $g_aNavHeapKey[$iChild] >= $fKey Then ExitLoop
        $g_aNavHeapKey[$i] = $g_aNavHeapKey[$iChild]
        $g_aNavHeapCell[$i] = $g_aNavHeapCell[$iChild]
        $i = $iChild
    WEnd
    $g_aNavHeapKey[$i] = $fKey
    $g_aNavHeapCell[$i] = $iCell
    Return $iTop
EndFunc

; ============================================================================
; Repere de la salle de classe
; ============================================================================
; Une position de l'original (x, y en cases, centre de case aux entiers :
; Iso.isoToScreen prend cx - 0.5 + xr) est convertie par les unites de
; SkillScoreUnits.au3 en rangee / colonne de la grille des tables, puis en point
; monde par les pas de cette grille. Le point obtenu est celui des PIEDS de
; James ; l'ancre d'un eleve s'en deduit par un decalage fixe. Le recalage a ete
; mesure sur un calque des trois salles (US #1160) : porte, estrade, bureau,
; globe, tables et decor tombent sur les cases de l'original.

; Longueur d'une case en unites monde (le cote du losange 14 x 7) : 0.15 case
; par image a 30 images/s ~ 70 unites monde par seconde.
Global Const $NAV_CASE_WORLD_LENGTH = 15.652476

; Pas de la grille des tables, en unites monde ($SCENE_GRID_STEP_* et
; $SCENE_COLUMN_STEP_* de la scene, figes ici pour rester testables).
Global Const $NAV_LATTICE_ROW_DX = 28
Global Const $NAV_LATTICE_ROW_DY = -14
Global Const $NAV_LATTICE_COL_DX = 14
Global Const $NAV_LATTICE_COL_DY = 7
; Point de la grille des tables -> pieds de James (un siege de la grille est
; le point des pieds de l'eleve assis decale de ce vecteur).
Global Const $NAV_FEET_FROM_LATTICE_X = 2
Global Const $NAV_FEET_FROM_LATTICE_Y = -33
; Pieds -> ancre d'un eleve (coin du composite, cf. StudentWalk) : un eleve
; assis a son siege a exactement l'ancre que la scene lui donne.
Global Const $NAV_STUDENT_ANCHOR_FROM_FEET_X = -7
Global Const $NAV_STUDENT_ANCHOR_FROM_FEET_Y = -17
; Estrade de la classe (Iso.setHeightMap : x 3..8, y 9..11, hauteur 3) : un
; acteur dessus est dessine 3 unites plus haut.
Global Const $NAV_ESTRADE_X0 = 3
Global Const $NAV_ESTRADE_X1 = 8
Global Const $NAV_ESTRADE_Y0 = 9
Global Const $NAV_ESTRADE_Y1 = 11
Global Const $NAV_ESTRADE_HEIGHT = 3
; Siege d'un eleve dans sa case (Student.getInCasePos quand il est assis).
Global Const $NAV_SEAT_INCASE_X = 0.5
Global Const $NAV_SEAT_INCASE_Y = 0.95

; Case de la salle de classe ou se trouve un siege de la grille des tables.
Func NavGrid_SeatCell($iRow, $iCol, ByRef $iX, ByRef $iY)
    Local $fX = 0, $fY = 0
    NavGrid_LatticeToCase($iRow, $iCol, $fX, $fY)
    ; Le siege est en bas de sa case (0.5, 0.95) : on retire ce decalage.
    $iX = Round($fX - ($NAV_SEAT_INCASE_X - 0.5))
    $iY = Round($fY - ($NAV_SEAT_INCASE_Y - 0.5))
EndFunc

; Rangee / colonne fractionnaires de la grille des tables -> position en cases.
Func NavGrid_LatticeToCase($fRow, $fCol, ByRef $fX, ByRef $fY)
    $fX = $fCol - $SKS_UNITS_ORIG_X0_COL
    $fY = ($SKS_UNITS_ORIG_Y0_ROW - $fRow) / $SKS_UNITS_ORIG_Y_TO_ROW
EndFunc

; Hauteur d'estrade d'une case de la classe (getHeightMap).
Func NavGrid_ClassHeight($iX, $iY)
    If $iX >= $NAV_ESTRADE_X0 And $iX <= $NAV_ESTRADE_X1 And $iY >= $NAV_ESTRADE_Y0 And $iY <= $NAV_ESTRADE_Y1 Then Return $NAV_ESTRADE_HEIGHT
    Return 0
EndFunc

; Position en cases -> pieds monde, depuis l'origine de la grille des tables.
; $iHeight : hauteur d'estrade de la case courante (0 hors estrade).
Func NavGrid_CaseToFeet($fX, $fY, $iOriginX, $iOriginY, ByRef $fWorldX, ByRef $fWorldY, $iHeight = 0)
    Local $fRow = SkillScoreUnits_OrigYToRow($fY)
    Local $fCol = SkillScoreUnits_OrigXToCol($fX)
    $fWorldX = $iOriginX + $fRow * $NAV_LATTICE_ROW_DX + $fCol * $NAV_LATTICE_COL_DX + $NAV_FEET_FROM_LATTICE_X
    $fWorldY = $iOriginY + $fRow * $NAV_LATTICE_ROW_DY + $fCol * $NAV_LATTICE_COL_DY + $NAV_FEET_FROM_LATTICE_Y - $iHeight
EndFunc

; Inverse : pieds monde -> position en cases (hauteur ignoree ; cf.
; NavGrid_FeetToCaseOnFloor pour la retirer).
Func NavGrid_FeetToCase($fWorldX, $fWorldY, $iOriginX, $iOriginY, ByRef $fX, ByRef $fY)
    Local $fDx = $fWorldX - $NAV_FEET_FROM_LATTICE_X - $iOriginX
    Local $fDy = $fWorldY - $NAV_FEET_FROM_LATTICE_Y - $iOriginY
    Local $fDet = ($NAV_LATTICE_ROW_DX * $NAV_LATTICE_COL_DY) - ($NAV_LATTICE_COL_DX * $NAV_LATTICE_ROW_DY)
    Local $fRow = (($fDx * $NAV_LATTICE_COL_DY) - ($fDy * $NAV_LATTICE_COL_DX)) / $fDet
    Local $fCol = (($NAV_LATTICE_ROW_DX * $fDy) - ($NAV_LATTICE_ROW_DY * $fDx)) / $fDet
    NavGrid_LatticeToCase($fRow, $fCol, $fX, $fY)
EndFunc

; Comme NavGrid_FeetToCase, mais un point dessine sur l'estrade (3 unites plus
; haut) est ramene a sa case : sans cela, le bord de l'estrade deborderait sur
; la case de devant.
Func NavGrid_FeetToCaseOnFloor($fWorldX, $fWorldY, $iOriginX, $iOriginY, ByRef $fX, ByRef $fY)
    NavGrid_FeetToCase($fWorldX, $fWorldY, $iOriginX, $iOriginY, $fX, $fY)
    Local $fRaisedX = 0, $fRaisedY = 0
    NavGrid_FeetToCase($fWorldX, $fWorldY + $NAV_ESTRADE_HEIGHT, $iOriginX, $iOriginY, $fRaisedX, $fRaisedY)
    If NavGrid_ClassHeight(Round($fRaisedX), Round($fRaisedY)) > 0 Then
        $fX = $fRaisedX
        $fY = $fRaisedY
    EndIf
EndFunc

; Case la plus proche d'une position en cases (centre de case aux entiers).
Func NavGrid_CellOf($fPos)
    Return Floor($fPos + 0.5)
EndFunc

; ============================================================================
; Reperes nommes de la salle de classe
; ============================================================================
; Les six points de l'original, plus les reperes que l'ancien graphe de l'ecole
; nommait et que les mises en scene utilisent encore : ils deviennent des cases.
; Une position dans la case (-1 = celle de l'acteur) n'est fixee que pour les
; reperes ou rien ne marche jusqu'a eux mais ou l'on dessine (le couloir, dont
; le trace passe a 0.71 de la case x = -2, et l'assistant etranger, immobile).
Global Enum _
        $NAV_SPOT_EXIT = 0, _
        $NAV_SPOT_BOARD, _
        $NAV_SPOT_ACT_SPOT, _
        $NAV_SPOT_DESK, _
        $NAV_SPOT_CORNER1, _
        $NAV_SPOT_CORNER2, _
        $NAV_SPOT_BONJOUR, _
        $NAV_SPOT_DOOR_OUTSIDE, _
        $NAV_SPOT_CORRIDOR, _
        $NAV_SPOT_WAIT_STUDENT, _
        $NAV_SPOT_FOREIGN_ASSISTANT, _
        $NAV_SPOT_COUNT

; Le couloir de l'ecole longe la classe en x = -2 (l'original le met en
; EXIT.x - 2 = -1 : notre couloir est dessine une case plus loin du mur).
Global Const $NAV_CLASS_CORRIDOR_X = -2
Global Const $NAV_CLASS_CORRIDOR_XR = 0.71
Global Const $NAV_CLASS_CORRIDOR_YR = 0.74

; Case (et position dans la case, -1 = celle de l'acteur) d'un repere de la
; classe. False si l'indice ne designe rien.
Func NavGrid_GetClassSpot($iSpot, ByRef $iX, ByRef $iY, ByRef $fXr, ByRef $fYr)
    $fXr = -1
    $fYr = -1
    If $iSpot < 0 Or $iSpot >= $NAV_SPOT_COUNT Then Return False
    If $iSpot < $NAV_POINT_COUNT Then Return NavGrid_GetPoint($iSpot, $iX, $iY)

    Local $iExitX = $g_aNavPointX[$NAV_POINT_EXIT]
    Local $iExitY = $g_aNavPointY[$NAV_POINT_EXIT]
    Switch $iSpot
        Case $NAV_SPOT_BONJOUR
            ; Apres la porte, EXIT.x + 2 (arrivee de James en classe).
            $iX = $iExitX + 2
            $iY = $iExitY
        Case $NAV_SPOT_DOOR_OUTSIDE
            $iX = $NAV_CLASS_CORRIDOR_X
            $iY = $iExitY - 1
            $fXr = $NAV_CLASS_CORRIDOR_XR
            $fYr = $NAV_CLASS_CORRIDOR_YR
        Case $NAV_SPOT_CORRIDOR
            $iX = $NAV_CLASS_CORRIDOR_X
            $iY = $iExitY + 6
            $fXr = $NAV_CLASS_CORRIDOR_XR
            $fYr = $NAV_CLASS_CORRIDOR_YR
        Case $NAV_SPOT_WAIT_STUDENT
            ; (DESK.x - 1, DESK.y) : James au tableau avec un eleve.
            $iX = $g_aNavPointX[$NAV_POINT_DESK] - 1
            $iY = $g_aNavPointY[$NAV_POINT_DESK]
        Case $NAV_SPOT_FOREIGN_ASSISTANT
            $iX = 3
            $iY = 11
            $fXr = 0.75
            $fYr = 0.13
    EndSwitch
    Return True
EndFunc

; ============================================================================
; Salle des profs et maison (US #1165)
; ============================================================================
; Manager.updateConstants : la salle des profs (HQ) fait 7 x 11 cases, porte en
; (4, 1) ; la maison 8 x 9, porte en (1, 4). Hors classe, tout est bloque
; (fillAll), puis les cases de la salle sont liberees ; murs sur les bords.
; Obstacles de initPathFinders : le mobilier pose par addFurnMc (collides), la
; grande table de la salle des profs (2 x 4) et le lit de la maison (3 x 2) pour
; James seulement, et la salle de bain de la maison.

Global Const $NAV_STAFF_RWID = 7
Global Const $NAV_STAFF_RHEI = 11
Global Const $NAV_STAFF_EXIT_X = 4
Global Const $NAV_STAFF_EXIT_Y = 1
Global Const $NAV_HOME_RWID = 8
Global Const $NAV_HOME_RHEI = 9
Global Const $NAV_HOME_EXIT_X = 1
Global Const $NAV_HOME_EXIT_Y = 4

; Hors classe, James marche a x 0.7 et trottine (autoRun 1.5) des que son chemin
; depasse 6 cases (Manager.hx l. 822, Iso.goto l. 497).
Global Const $NAV_OFFCLASS_TEACHER_SPEED_MUL = 0.7
Global Const $NAV_AUTORUN_MUL = 1.5
Global Const $NAV_AUTORUN_MIN_CELLS = 6

; Salle des profs (Manager.hx l. 2319) : chaise du bureau (2, 1), table d'eleve
; (6, 3), chaise d'Eddy (3, 4), grande table (3, 8), chaises (5, 8), (5, 6) et
; (4, 9). Le mobilier adosse aux murs (x = 0 ou y = 0) tombe sur des murs.
Func NavGrid_BuildStaffRoom()
    NavGrid_Init($NAV_STAFF_RWID, $NAV_STAFF_RHEI, $NAV_STAFF_EXIT_X, $NAV_STAFF_EXIT_Y, True)
    Local $aFurn[7][2] = [[2, 1], [6, 3], [3, 4], [3, 8], [5, 8], [5, 6], [4, 9]]
    For $i = 0 To UBound($aFurn) - 1
        NavGrid_SetBlocked($aFurn[$i][0], $aFurn[$i][1], True)
    Next
    ; bigTable : setSquareCollision(tpf, cx, cy - 3, 2, 4).
    NavGrid_SetSquareBlocked(3, 5, 2, 4, True, True)
    ; Positions de James (setInCasePos) : machine a cafe et distributeur, canape,
    ; copies a corriger, ordinateur, Einstein.
    NavGrid_SetTeacherInCase(6, 1, 0.5, 0.8)
    NavGrid_SetTeacherInCase(5, 1, 0.5, 0.8)
    NavGrid_SetTeacherInCase(1, 6, 0.7, 0.5)
    NavGrid_SetTeacherInCase(1, 7, 0.8, 0.5)
    NavGrid_SetTeacherInCase(1, 8, 0.7, 0.5)
    NavGrid_SetTeacherInCase(3, 6, 0.5, 0.8)
    NavGrid_SetTeacherInCase(2, 1, 0.5, 0.8)
    NavGrid_SetTeacherInCase(1, 9, 0.9, 0.7)
EndFunc

; Maison (Manager.hx l. 2612) : table basse (6, 2), bureau (6, 4) et ses copies
; (6, 5), chaise du bureau de l'ordinateur (4, 1) ; lit 3 x 2 pour James ;
; salle de bain.
Func NavGrid_BuildHome()
    NavGrid_Init($NAV_HOME_RWID, $NAV_HOME_RHEI, $NAV_HOME_EXIT_X, $NAV_HOME_EXIT_Y, True)
    Local $aFurn[4][2] = [[6, 2], [6, 4], [6, 5], [4, 1]]
    For $i = 0 To UBound($aFurn) - 1
        NavGrid_SetBlocked($aFurn[$i][0], $aFurn[$i][1], True)
    Next
    ; bed : setSquareCollision(tpf, cx, cy - 1, 3, 2), lit en (0, 3).
    NavGrid_SetSquareBlocked(0, 2, 3, 2, True, True)
    ; Salle de bain : rangees RHEI - 3 a RHEI - 1 bloquees, sauf x = 4, 5, 6 sur
    ; RHEI - 2 a RHEI, et les cases (5, RHEI - 3) et (3, RHEI - 2).
    For $x = 0 To $NAV_HOME_RWID - 1
        For $y = $NAV_HOME_RHEI - 3 To $NAV_HOME_RHEI - 1
            NavGrid_SetBlocked($x, $y, True)
        Next
    Next
    For $x = 4 To 6
        For $y = $NAV_HOME_RHEI - 2 To $NAV_HOME_RHEI
            NavGrid_SetBlocked($x, $y, False)
        Next
    Next
    NavGrid_SetBlocked(5, $NAV_HOME_RHEI - 3, False)
    NavGrid_SetBlocked(3, $NAV_HOME_RHEI - 2, False)
    ; Positions de James : lavabo, table de chevet puis copies (la derniere
    ; posee l'emporte), chaise et copies du bureau, bureau de l'ordinateur,
    ; canape.
    NavGrid_SetTeacherInCase(4, $NAV_HOME_RHEI - 2, 0.3, 0.7)
    NavGrid_SetTeacherInCase(1, 1, 0.5, 0.6)
    NavGrid_SetTeacherInCase(5, 4, 0.3, 0.7)
    NavGrid_SetTeacherInCase(7, 4, 0.3, 0.5)
    NavGrid_SetTeacherInCase(4, 1, 0.5, 0.8)
    NavGrid_SetTeacherInCase(5, 1, 0.5, 0.9)
    NavGrid_SetTeacherInCase(6, 1, 0.5, 0.9)
    NavGrid_SetTeacherInCase(7, 1, 0.5, 0.7)
EndFunc

; Clic sur une case bloquee (Manager.hx l. 3820) : la premiere case libre parmi
; les 8 voisines, dans l'ordre gauche, droite, haut, bas, puis les diagonales.
; Rend False si la case et ses voisines sont toutes bloquees.
Func NavGrid_NearestFreeCell(ByRef $iX, ByRef $iY, $iActor = $NAV_ACTOR_TEACHER)
    If Not NavGrid_IsBlocked($iX, $iY, $iActor) Then Return True
    Local $aDeltas[8][2] = [[-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, 1], [1, -1], [-1, 1]]
    For $i = 0 To 7
        If Not NavGrid_IsBlocked($iX + $aDeltas[$i][0], $iY + $aDeltas[$i][1], $iActor) Then
            $iX += $aDeltas[$i][0]
            $iY += $aDeltas[$i][1]
            Return True
        EndIf
    Next
    Return False
EndFunc

; Multiplicateur d'un trajet (Iso.goto) : avec un autoRun, un chemin de plus de
; 6 cases se fait au trot (le multiplicateur du trajet est alors remplace).
; $iPathCount : cases du chemin, case de depart comprise.
Func NavGrid_TripMul($fMul, $fAutoRun, $iPathCount)
    If $fAutoRun > 0 And ($iPathCount - 1) > $NAV_AUTORUN_MIN_CELLS Then Return $fAutoRun
    Return $fMul
EndFunc
