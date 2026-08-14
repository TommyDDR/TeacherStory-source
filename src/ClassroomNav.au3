#include-once

; Resolveurs de navigation utilises par le moteur de cinematiques (TeacherCutscene)
; pour deplacer James a des positions dependant de la disposition courante des
; tables d'eleves.
;
; Une "rangee libre" (allee) est une colonne logique de la grille classroom
; entierement depourvue de tables. Le pattern de cols vides est tire par
; Scene_GenerateSeatMask au debut du cours.
;
; Une "table de 2" designe deux eleves voisins en (row, col-1)+(row, col) ou
; (row, col)+(row, col+1) : le voisin de gauche est le "left one", celui de
; droite est le "right one". James s'approche par l'allee adjacente du bon cote
; pour eviter de traverser visuellement la table.

Func ClassroomNav_GridToWorld($iRow, $iCol, ByRef $iWorldX, ByRef $iWorldY)
    Local $iOriginX = 0
    Local $iOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iOriginX, $iOriginY)
    $iWorldX = $iOriginX + ($iRow * $g_tScene[$SCENE_GRID_STEP_X]) + ($iCol * $g_tScene[$SCENE_COLUMN_STEP_X])
    $iWorldY = $iOriginY + ($iRow * $g_tScene[$SCENE_GRID_STEP_Y]) + ($iCol * $g_tScene[$SCENE_COLUMN_STEP_Y])
EndFunc

Func ClassroomNav_IsColumnFree($iCol)
    If $iCol < 0 Or $iCol >= $CLASSROOM_LAYOUT_COLS Then Return False
    For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
        If Scene_FindTableIndex($iRow, $iCol) >= 0 Then Return False
    Next
    Return True
EndFunc

; Cherche l'allee libre la plus proche du cote demande.
; $iPreferredSide : -1 = a gauche du col cible, +1 = a droite.
; Retourne -1 si aucune allee libre n'est trouvable.
Func ClassroomNav_FindAisleColumn($iAnchorCol, $iPreferredSide)
    Local $iCol = -1

    If $iPreferredSide < 0 Then
        For $i = $iAnchorCol - 1 To 0 Step -1
            If ClassroomNav_IsColumnFree($i) Then
                $iCol = $i
                ExitLoop
            EndIf
        Next
        If $iCol < 0 Then
            For $i = $iAnchorCol + 1 To $CLASSROOM_LAYOUT_COLS - 1
                If ClassroomNav_IsColumnFree($i) Then
                    $iCol = $i
                    ExitLoop
                EndIf
            Next
        EndIf
    Else
        For $i = $iAnchorCol + 1 To $CLASSROOM_LAYOUT_COLS - 1
            If ClassroomNav_IsColumnFree($i) Then
                $iCol = $i
                ExitLoop
            EndIf
        Next
        If $iCol < 0 Then
            For $i = $iAnchorCol - 1 To 0 Step -1
                If ClassroomNav_IsColumnFree($i) Then
                    $iCol = $i
                    ExitLoop
                EndIf
            Next
        EndIf
    EndIf

    Return $iCol
EndFunc

; Allee libre la plus proche d'une colonne, SANS notion de cote -- c'est ce que
; demande un eleve au MILIEU d'une table de 3, dont aucun des deux cotes n'est
; libre : on ne cherche pas a le contourner par sa gauche ou par sa droite, on
; prend le couloir de passage le plus court. A egale distance la gauche gagne
; (arbitraire, mais deterministe : deux appels rendent la meme allee).
; Retourne -1 si la salle n'a aucune colonne libre.
Func ClassroomNav_FindNearestAisleColumn($iAnchorCol)
    For $iDist = 0 To $CLASSROOM_LAYOUT_COLS - 1
        If ClassroomNav_IsColumnFree($iAnchorCol - $iDist) Then Return $iAnchorCol - $iDist
        If ClassroomNav_IsColumnFree($iAnchorCol + $iDist) Then Return $iAnchorCol + $iDist
    Next
    Return -1
EndFunc

; Determine de quel cote l'eleve se trouve sur sa table de 2.
; Retourne -1 (left one : voisin a droite) ou +1 (right one : voisin a gauche)
; ou 0 (table seule).
Func ClassroomNav_GetStudentSideOnTable($iStudent)
    Local $iRow = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    Local $iCol = Int($g_aStudents[$iStudent][$STUDENT_COL])

    Local $bLeftNeighbor = False
    Local $bRightNeighbor = False

    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iStudent Then ContinueLoop
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then ContinueLoop
        If Int($g_aStudents[$i][$STUDENT_ROW]) <> $iRow Then ContinueLoop
        Local $iOtherCol = Int($g_aStudents[$i][$STUDENT_COL])
        If $iOtherCol = $iCol - 1 Then $bLeftNeighbor = True
        If $iOtherCol = $iCol + 1 Then $bRightNeighbor = True
    Next

    If $bLeftNeighbor And Not $bRightNeighbor Then Return 1
    If $bRightNeighbor And Not $bLeftNeighbor Then Return -1
    Return 0
EndFunc

; Resolveur principal pour le moteur de cutscene.
; Construit un chemin qui amene James dans la rangee libre adjacente a la table
; de l'eleve cible, du cote correspondant a sa place sur la table de 2.
;
; Signature standard d'un resolveur : ($iArg1, $iArg2)
;     $iArg1 = index de l'eleve cible
;     $iArg2 = inutilise (le cote est deduit du voisinage de l'eleve)
; Retourne : tableau Nx2 de points (worldX, worldY).
Func ClassroomNav_PathToStudentSide($iStudent, $iUnused)
    Local $aEmpty[0][2]

    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return $aEmpty
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return $aEmpty

    Local $iRow = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    Local $iCol = Int($g_aStudents[$iStudent][$STUDENT_COL])

    Local $iSide = ClassroomNav_GetStudentSideOnTable($iStudent)
    Local $iPreferredSide = $iSide
    If $iPreferredSide = 0 Then
        ; Table seule : prendre le cote de l'allee la plus proche.
        Local $iLeftDist = $iCol
        Local $iRightDist = ($CLASSROOM_LAYOUT_COLS - 1) - $iCol
        If $iRightDist < $iLeftDist Then
            $iPreferredSide = 1
        Else
            $iPreferredSide = -1
        EndIf
    EndIf

    Local $iAisleCol = ClassroomNav_FindAisleColumn($iCol, $iPreferredSide)
    If $iAisleCol < 0 Then
        ; Pas d'allee libre : fallback direct vers la position de l'eleve.
        Local $aFallback[1][2] = [[Int($g_aStudents[$iStudent][$STUDENT_WORLD_X]), Int($g_aStudents[$iStudent][$STUDENT_WORLD_Y])]]
        Return $aFallback
    EndIf

    Local $iEntryX = 0
    Local $iEntryY = 0
    ClassroomNav_GridToWorld(0, $iAisleCol, $iEntryX, $iEntryY)

    Local $iSideX = 0
    Local $iSideY = 0
    ClassroomNav_GridToWorld($iRow, $iAisleCol, $iSideX, $iSideY)

    If $iRow = 0 Then
        Local $aPath1[1][2] = [[$iSideX, $iSideY]]
        Return $aPath1
    EndIf
    Local $aPath2[2][2] = [[$iEntryX, $iEntryY], [$iSideX, $iSideY]]
    Return $aPath2
EndFunc
