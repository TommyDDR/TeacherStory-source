#include-once

; Deplacement anime des eleves entre deux places (issue #583).
;
; La logique de deplacement (ROW/COL, occupants de table, effets gameplay)
; reste resolue instantanement par Scene_MoveStudentToTable /
; Scene_SwapStudentsTables ; ce module n'anime que la position visuelle
; ($STUDENT_WORLD_X/Y) entre l'ancienne place et la nouvelle.
;
; Le trajet s'appuie sur la generation de la salle (Scene_GenerateSeatMask) :
; il existe toujours des colonnes sans table (allees). Etapes :
;   1. descendre de sa chaise en diagonale (0.25 rangee en arriere + 0.25
;      colonne vers la premiere destination laterale : allee ou colonne
;      cible), ce qui pose l'eleve sur la ligne de couloir rangee + 0.25 ;
;   2. rejoindre l'allee le long de ce couloir. L'allee retenue est la
;      colonne libre la plus proche de la place d'ARRIVEE parmi celles
;      situees entre le depart et l'arrivee ; l'eleve ne s'ecarte de son
;      trajet que si aucune allee n'existe entre les deux ;
;   3. suivre l'allee jusqu'au couloir de la rangee cible ;
;   4. suivre ce couloir jusqu'a 0.25 colonne de la chaise cible, du cote
;      d'arrivee ;
;   5. s'asseoir en diagonale (position de siege finale).
; Un deplacement dans la meme rangee reste dans son couloir (pas de detour
; par une allee) ; les segments degeneres sont dedupliques a la construction.
; Les angles droits du squelette sont ensuite arrondis : chaque coin est
; coupe en diagonale en entamant au plus 50% d'une rangee/colonne de part
; et d'autre (deplacement moins robotise, sans jamais traverser de table).
;
; Pendant la marche $STUDENT_SEATED = False : l'eleve sort du composite de
; sa table (il est dessine comme acteur mobile, pieds animes sur les 6
; frames d'ASSET_STUDENT_FOOT) et n'est plus survolable. Un eleve deja en
; marche re-deplace (ex. Tornade, swaps en chaine) est recible : son chemin
; est recalcule depuis sa position monde courante.

; Tous les waypoints sont exprimes en "espace ancre eleve" : le point
; ClassroomNav_GridToWorld(row, col) + offset siege (-5, -50), y compris
; pour des rangees/colonnes fractionnaires (le mapping grille->monde est
; lineaire, cf. Scene_ApplyStudentSeatWorldPosition pour l'offset).
Global Const $STUDENT_WALK_ANCHOR_OFF_X = -5
Global Const $STUDENT_WALK_ANCHOR_OFF_Y = -50
; Cle de profondeur du marcheur relative a son ancre : la profondeur d'une
; table vaut "ancre siege + 29" (tableY - 1 + hauteur 18), +28 place donc
; l'eleve 1 px derriere sa propre table au niveau d'un siege et intercale
; les couloirs (rangee + 0.25) entre les deux rangees de tables adjacentes.
Global Const $STUDENT_WALK_DEPTH_OFFSET = 28

; Ligne de circulation derriere une rangee : rangee + 0.25.
Global Const $STUDENT_WALK_CORRIDOR_ROW_OFFSET = 0.25
; Sortie et approche de chaise en diagonale : decalage lateral d'un quart de
; colonne vers le cote de depart/d'arrivee.
Global Const $STUDENT_WALK_DIAGONAL_COL_OFFSET = 0.25
; Arrondi des angles : longueur maximale (en unites de grille) entamee de
; part et d'autre d'un coin pour le couper en diagonale. 0.5 reste dans les
; zones libres (couloirs, allee) sans traverser de table.
Global Const $STUDENT_WALK_CORNER_CUT = 0.5

; Registre des marcheurs. Squelette borne a 6 points de grille (depart,
; sortie de chaise, couloir -> allee, allee -> couloir cible, approche,
; assise) dont les coins interieurs (4 max) sont coupes en deux waypoints :
; 4 x 2 + 1 point final = 9 waypoints max, borne a 10 par confort.
; Points stockes a plat en paires X/Y apres $SWALK_POINTS_BASE.
Global Const $STUDENT_WALK_MAX_POINTS = 10
Global Const $SWALK_STUDENT = 0
Global Const $SWALK_POINT_COUNT = 1
Global Const $SWALK_POINT_INDEX = 2
; Sens de marche horizontal courant : 1 = vers la droite (sprite flippe), 0 =
; vers la gauche (orientation par defaut). Mis a jour a chaque avance.
Global Const $SWALK_FACING_RIGHT = 3
Global Const $SWALK_POINTS_BASE = 4
Global Const $SWALK_MAX = $SWALK_POINTS_BASE + ($STUDENT_WALK_MAX_POINTS * 2)
Global $g_aStudentWalkers[0][$SWALK_MAX]

; File de deplacements differes (depart echelonne du skill Meneur, issue #632).
; L'eleve reste ASSIS a sa place d'origine (logique inchangee) jusqu'a ce que son
; delai aleatoire expire ; on applique alors Scene_MoveStudentToTable (bascule
; d'occupant + marche animee). Les places cibles sont toujours des sieges
; initialement vides et les sources des sieges occupes (ensembles disjoints) :
; differer chaque deplacement independamment ne cree donc aucun conflit.
Global Enum _
    $SMOVE_STUDENT = 0, _
    $SMOVE_TABLE, _
    $SMOVE_DELAY, _
    $SMOVE_MAX
Global $g_aStudentPendingMoves[0][$SMOVE_MAX]

Func StudentWalk_FindWalkerIndex($iStudent)
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        If Int($g_aStudentWalkers[$i][$SWALK_STUDENT]) = $iStudent Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func StudentWalk_IsWalking($iStudent)
    Return StudentWalk_FindWalkerIndex($iStudent) >= 0
EndFunc

; Programme un deplacement differe : l'eleve rejoindra $iTargetTable dans
; $fDelayMs (il reste assis a sa place actuelle d'ici la). Issue #632.
Func StudentMove_EnqueueDelayed($iStudent, $iTargetTable, $fDelayMs)
    Local $iIdx = UBound($g_aStudentPendingMoves)
    ReDim $g_aStudentPendingMoves[$iIdx + 1][$SMOVE_MAX]
    $g_aStudentPendingMoves[$iIdx][$SMOVE_STUDENT] = $iStudent
    $g_aStudentPendingMoves[$iIdx][$SMOVE_TABLE] = $iTargetTable
    $g_aStudentPendingMoves[$iIdx][$SMOVE_DELAY] = $fDelayMs
EndFunc

Func StudentMove_RemovePending($iIdx)
    Local $iLast = UBound($g_aStudentPendingMoves) - 1
    If $iIdx < 0 Or $iIdx > $iLast Then
        Return
    EndIf
    If $iIdx < $iLast Then
        For $i = 0 To $SMOVE_MAX - 1
            $g_aStudentPendingMoves[$iIdx][$i] = $g_aStudentPendingMoves[$iLast][$i]
        Next
    EndIf
    ReDim $g_aStudentPendingMoves[$iLast][$SMOVE_MAX]
EndFunc

; Decompte les delais ; declenche le deplacement reel (bascule d'occupant +
; marche animee) des qu'un delai est ecoule. Appele chaque frame en classe.
Func StudentMove_UpdatePending($fDeltaMs)
    Local $i = 0
    While $i < UBound($g_aStudentPendingMoves)
        Local $fDelay = Number($g_aStudentPendingMoves[$i][$SMOVE_DELAY]) - $fDeltaMs
        If $fDelay <= 0 Then
            Scene_MoveStudentToTable(Int($g_aStudentPendingMoves[$i][$SMOVE_STUDENT]), Int($g_aStudentPendingMoves[$i][$SMOVE_TABLE]))
            StudentMove_RemovePending($i)
        Else
            $g_aStudentPendingMoves[$i][$SMOVE_DELAY] = $fDelay
            $i += 1
        EndIf
    WEnd
EndFunc

; Applique instantanement tous les deplacements differes restants (avant
; sauvegarde / changement de scene) : l'etat logique doit etre commite.
Func StudentMove_ApplyAllPending()
    For $i = 0 To UBound($g_aStudentPendingMoves) - 1
        Scene_MoveStudentToTable(Int($g_aStudentPendingMoves[$i][$SMOVE_STUDENT]), Int($g_aStudentPendingMoves[$i][$SMOVE_TABLE]))
    Next
    ReDim $g_aStudentPendingMoves[0][$SMOVE_MAX]
EndFunc

; True quand l'eleve marche vers la droite : son sprite est alors flippe
; horizontalement au rendu (issue #583). False s'il ne marche pas.
Func StudentWalk_IsFacingRight($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then
        Return False
    EndIf
    Return Int($g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT]) <> 0
EndFunc

Func StudentWalk_GridToAnchor($fRow, $fCol, ByRef $fX, ByRef $fY)
    Local $iWorldX = 0
    Local $iWorldY = 0
    ClassroomNav_GridToWorld($fRow, $fCol, $iWorldX, $iWorldY)
    $fX = $iWorldX + $STUDENT_WALK_ANCHOR_OFF_X
    $fY = $iWorldY + $STUDENT_WALK_ANCHOR_OFF_Y
EndFunc

; Inverse du mapping ancre eleve -> (row, col) fractionnaires. Resout le
; systeme lineaire 2x2 forme par les pas de rangee et de colonne.
Func StudentWalk_AnchorToGrid($fX, $fY, ByRef $fRow, ByRef $fCol)
    Local $iOriginX = 0
    Local $iOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iOriginX, $iOriginY)

    Local $fGx = $g_tScene[$SCENE_GRID_STEP_X]
    Local $fGy = $g_tScene[$SCENE_GRID_STEP_Y]
    Local $fCx = $g_tScene[$SCENE_COLUMN_STEP_X]
    Local $fCy = $g_tScene[$SCENE_COLUMN_STEP_Y]
    Local $fDet = ($fGx * $fCy) - ($fCx * $fGy)
    If $fDet = 0 Then
        $fRow = 0
        $fCol = 0
        Return False
    EndIf

    Local $fDx = $fX - $STUDENT_WALK_ANCHOR_OFF_X - $iOriginX
    Local $fDy = $fY - $STUDENT_WALK_ANCHOR_OFF_Y - $iOriginY
    $fRow = (($fDx * $fCy) - ($fDy * $fCx)) / $fDet
    $fCol = (($fGx * $fDy) - ($fGy * $fDx)) / $fDet
    Return True
EndFunc

; Allee (colonne sans table) retenue pour un trajet : la plus proche de la
; colonne d'ARRIVEE, en preferant strictement les allees situees entre le
; depart et l'arrivee (l'eleve ne s'ecarte de son trajet que si aucune
; allee n'existe entre les deux). Retourne -1 si aucune colonne n'est libre.
Func StudentWalk_FindAisleColumn($fFromCol, $iTargetCol)
    Local $fLo = $fFromCol
    Local $fHi = $iTargetCol
    If $fLo > $fHi Then
        $fLo = $iTargetCol
        $fHi = $fFromCol
    EndIf

    Local $iBest = -1
    Local $fBestDist = 0
    Local $bBestBetween = False
    For $i = 0 To $CLASSROOM_LAYOUT_COLS - 1
        If Not ClassroomNav_IsColumnFree($i) Then
            ContinueLoop
        EndIf
        Local $bBetween = ($i >= $fLo And $i <= $fHi)
        Local $fDist = Abs($i - $iTargetCol)
        If $iBest < 0 Then
            ; premiere allee trouvee
        ElseIf $bBetween And Not $bBestBetween Then
            ; une allee entre depart et arrivee prime toujours
        ElseIf $bBetween = $bBestBetween And $fDist < $fBestDist Then
            ; a preference egale, la plus proche de l'arrivee
        Else
            ContinueLoop
        EndIf
        $iBest = $i
        $fBestDist = $fDist
        $bBestBetween = $bBetween
    Next
    Return $iBest
EndFunc

; Ajoute un point (rangee, colonne) au squelette grille, en dedupliquant les
; points consecutifs identiques (segments degeneres).
Func StudentWalk_AppendGridPoint(ByRef $aGridPath, ByRef $iCount, $fRow, $fCol)
    If $iCount > 0 And Abs($aGridPath[$iCount - 1][0] - $fRow) < 0.001 And Abs($aGridPath[$iCount - 1][1] - $fCol) < 0.001 Then
        Return
    EndIf
    $aGridPath[$iCount][0] = $fRow
    $aGridPath[$iCount][1] = $fCol
    $iCount += 1
EndFunc

Func StudentWalk_AppendPoint(ByRef $aPath, ByRef $iCount, $fX, $fY)
    If $iCount >= $STUDENT_WALK_MAX_POINTS Then
        Return
    EndIf
    ; Deduplication des waypoints consecutifs identiques (segments degeneres :
    ; meme rangee, depart deja dans l'allee, etc.).
    If $iCount > 0 And Abs($aPath[$iCount - 1][0] - $fX) < 0.01 And Abs($aPath[$iCount - 1][1] - $fY) < 0.01 Then
        Return
    EndIf
    $aPath[$iCount][0] = $fX
    $aPath[$iCount][1] = $fY
    $iCount += 1
EndFunc

; Demarre (ou recible) la marche de l'eleve vers sa place logique courante
; ($STUDENT_ROW/$STUDENT_COL deja mis a jour par l'appelant). Retourne False
; si la marche n'est pas possible (hors classe, grille invalide) : l'appelant
; retombe alors sur le placement instantane.
Func StudentWalk_Start($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If Not Scene_IsSchool() Then
        Return False
    EndIf

    Local $iTargetRow = Int($g_aStudents[$iStudent][$STUDENT_ROW])
    Local $iTargetCol = Int($g_aStudents[$iStudent][$STUDENT_COL])
    If Scene_FindTableIndex($iTargetRow, $iTargetCol) < 0 Then
        Return False
    EndIf

    ; Depart = position visuelle courante (siege d'origine, ou position en
    ; cours de marche si l'eleve est recible).
    Local $fStartX = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $fStartY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    Local $fStartRow = 0
    Local $fStartCol = 0
    If Not StudentWalk_AnchorToGrid($fStartX, $fStartY, $fStartRow, $fStartCol) Then
        Return False
    EndIf

    ; --- Squelette du trajet en coordonnees grille (rangee, colonne), la
    ; position de depart incluse en tete (elle sert a orienter la coupe du
    ; premier coin mais n'est pas emise comme waypoint). ---
    Local $aGridPath[6][2]
    Local $iGridCount = 0
    StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fStartRow, $fStartCol)

    ; Couloir de depart : la ligne "rangee + 0.25" de la bande courante. Pour
    ; un eleve assis (rangee entiere) c'est le recul derriere sa chaise ; en
    ; cours de marche c'est le couloir le plus proche atteignable dans sa
    ; propre colonne (deplacement vertical court, sans traversee de table).
    Local $fStartCorridor = Floor($fStartRow) + $STUDENT_WALK_CORRIDOR_ROW_OFFSET
    If $fStartCorridor > $CLASSROOM_LAYOUT_ROWS - 1 + $STUDENT_WALK_CORRIDOR_ROW_OFFSET Then
        $fStartCorridor = $CLASSROOM_LAYOUT_ROWS - 1 + $STUDENT_WALK_CORRIDOR_ROW_OFFSET
    EndIf
    If $fStartCorridor < $STUDENT_WALK_CORRIDOR_ROW_OFFSET Then
        $fStartCorridor = $STUDENT_WALK_CORRIDOR_ROW_OFFSET
    EndIf
    Local $fTargetCorridor = $iTargetRow + $STUDENT_WALK_CORRIDOR_ROW_OFFSET

    ; Premiere destination laterale : l'allee retenue si on change de
    ; rangee, sinon directement la colonne cible (meme couloir).
    Local $iAisleCol = -1
    Local $fFirstLateralCol = $iTargetCol
    If $fStartCorridor <> $fTargetCorridor Then
        $iAisleCol = StudentWalk_FindAisleColumn($fStartCol, $iTargetCol)
        $fFirstLateralCol = $iAisleCol
    EndIf

    If $fStartCorridor = $fTargetCorridor Or $iAisleCol >= 0 Then
        ; Descente de chaise en diagonale (eleve assis uniquement ; un
        ; marcheur recible rejoint son couloir a la verticale) : 0.25 rangee
        ; en arriere + 0.25 colonne vers la premiere destination laterale.
        Local $fExitCol = $fStartCol
        If Int($g_aStudents[$iStudent][$STUDENT_SEATED]) <> 0 Then
            If $fFirstLateralCol > $fStartCol Then
                $fExitCol = $fStartCol + $STUDENT_WALK_DIAGONAL_COL_OFFSET
            ElseIf $fFirstLateralCol < $fStartCol Then
                $fExitCol = $fStartCol - $STUDENT_WALK_DIAGONAL_COL_OFFSET
            EndIf
        EndIf
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fStartCorridor, $fExitCol)

        If $iAisleCol >= 0 Then
            StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fStartCorridor, $iAisleCol)
            StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $iAisleCol)
        EndIf

        ; Approche de la chaise en diagonale : le couloir s'arrete 0.25
        ; colonne avant la cible, du cote d'ou arrive l'eleve.
        Local $fApproachFromCol = $fStartCol
        If $iAisleCol >= 0 Then
            $fApproachFromCol = $iAisleCol
        EndIf
        Local $fApproachCol = $iTargetCol
        If $fApproachFromCol > $iTargetCol Then
            $fApproachCol = $iTargetCol + $STUDENT_WALK_DIAGONAL_COL_OFFSET
        ElseIf $fApproachFromCol < $iTargetCol Then
            $fApproachCol = $iTargetCol - $STUDENT_WALK_DIAGONAL_COL_OFFSET
        EndIf
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetCorridor, $fApproachCol)
    EndIf
    ; Pas d'allee libre : squelette reduit a depart -> place, trajet direct
    ; (meme repli que ClassroomNav_PathToStudentSide pour James).
    StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $iTargetRow, $iTargetCol)

    ; --- Emission des waypoints avec arrondi des angles : chaque coin
    ; interieur est coupe en diagonale, en entamant au plus
    ; $STUDENT_WALK_CORNER_CUT de part et d'autre et au plus la moitie du
    ; segment adjacent (les coupes des deux bouts d'un segment ne peuvent
    ; pas se croiser, et le trajet reste dans les zones libres). ---
    Local $aPath[$STUDENT_WALK_MAX_POINTS][2]
    Local $iCount = 0
    Local $fX = 0
    Local $fY = 0
    For $i = 1 To $iGridCount - 1
        If $i < $iGridCount - 1 Then
            Local $fInRow = $aGridPath[$i][0] - $aGridPath[$i - 1][0]
            Local $fInCol = $aGridPath[$i][1] - $aGridPath[$i - 1][1]
            Local $fInLen = Sqrt(($fInRow * $fInRow) + ($fInCol * $fInCol))
            Local $fOutRow = $aGridPath[$i + 1][0] - $aGridPath[$i][0]
            Local $fOutCol = $aGridPath[$i + 1][1] - $aGridPath[$i][1]
            Local $fOutLen = Sqrt(($fOutRow * $fOutRow) + ($fOutCol * $fOutCol))

            If $fInLen > 0 Then
                Local $fCutIn = $STUDENT_WALK_CORNER_CUT
                If $fCutIn > $fInLen / 2 Then
                    $fCutIn = $fInLen / 2
                EndIf
                StudentWalk_GridToAnchor($aGridPath[$i][0] - ($fInRow * $fCutIn / $fInLen), $aGridPath[$i][1] - ($fInCol * $fCutIn / $fInLen), $fX, $fY)
                StudentWalk_AppendPoint($aPath, $iCount, $fX, $fY)
            EndIf
            If $fOutLen > 0 Then
                Local $fCutOut = $STUDENT_WALK_CORNER_CUT
                If $fCutOut > $fOutLen / 2 Then
                    $fCutOut = $fOutLen / 2
                EndIf
                StudentWalk_GridToAnchor($aGridPath[$i][0] + ($fOutRow * $fCutOut / $fOutLen), $aGridPath[$i][1] + ($fOutCol * $fCutOut / $fOutLen), $fX, $fY)
                StudentWalk_AppendPoint($aPath, $iCount, $fX, $fY)
            EndIf
        Else
            StudentWalk_GridToAnchor($aGridPath[$i][0], $aGridPath[$i][1], $fX, $fY)
            StudentWalk_AppendPoint($aPath, $iCount, $fX, $fY)
        EndIf
    Next

    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then
        $iWalker = UBound($g_aStudentWalkers)
        ReDim $g_aStudentWalkers[$iWalker + 1][$SWALK_MAX]
        $g_aStudentWalkers[$iWalker][$SWALK_STUDENT] = $iStudent
        ; Orientation par defaut (gauche) ; la premiere avance la corrige selon
        ; le sens reel. Un marcheur recible garde son orientation courante.
        $g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT] = 0
    EndIf
    $g_aStudentWalkers[$iWalker][$SWALK_POINT_COUNT] = $iCount
    $g_aStudentWalkers[$iWalker][$SWALK_POINT_INDEX] = 0
    For $i = 0 To $iCount - 1
        $g_aStudentWalkers[$iWalker][$SWALK_POINTS_BASE + ($i * 2)] = $aPath[$i][0]
        $g_aStudentWalkers[$iWalker][$SWALK_POINTS_BASE + ($i * 2) + 1] = $aPath[$i][1]
    Next

    $g_aStudents[$iStudent][$STUDENT_SEATED] = False
    Return True
EndFunc

; Avance un marcheur de $fStep unites monde (le reliquat est reporte sur le
; segment suivant pour garder une vitesse constante dans les virages).
; Retourne True quand le trajet est termine (eleve assis).
Func StudentWalk_AdvanceWalker($iWalker, $fStep)
    Local $iStudent = Int($g_aStudentWalkers[$iWalker][$SWALK_STUDENT])
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return True
    EndIf

    Local $fStartX = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $fX = $fStartX
    Local $fY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    Local $iCount = Int($g_aStudentWalkers[$iWalker][$SWALK_POINT_COUNT])
    Local $iIdx = Int($g_aStudentWalkers[$iWalker][$SWALK_POINT_INDEX])

    While $fStep > 0 And $iIdx < $iCount
        Local $fTargetX = Number($g_aStudentWalkers[$iWalker][$SWALK_POINTS_BASE + ($iIdx * 2)])
        Local $fTargetY = Number($g_aStudentWalkers[$iWalker][$SWALK_POINTS_BASE + ($iIdx * 2) + 1])
        Local $fDeltaX = $fTargetX - $fX
        Local $fDeltaY = $fTargetY - $fY
        Local $fDistance = Sqrt(($fDeltaX * $fDeltaX) + ($fDeltaY * $fDeltaY))

        If $fDistance <= $fStep Then
            $fX = $fTargetX
            $fY = $fTargetY
            $fStep -= $fDistance
            $iIdx += 1
        Else
            Local $fStepRatio = $fStep / $fDistance
            $fX += $fDeltaX * $fStepRatio
            $fY += $fDeltaY * $fStepRatio
            $fStep = 0
        EndIf
    WEnd

    ; Sens de marche d'apres le deplacement horizontal net de la frame : un
    ; pas purement vertical (couloir/allee) conserve l'orientation precedente.
    If $fX > $fStartX + 0.0001 Then
        $g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT] = 1
    ElseIf $fX < $fStartX - 0.0001 Then
        $g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT] = 0
    EndIf

    $g_aStudents[$iStudent][$STUDENT_WORLD_X] = $fX
    $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $fY
    $g_aStudentWalkers[$iWalker][$SWALK_POINT_INDEX] = $iIdx

    If $iIdx >= $iCount Then
        StudentWalk_SeatStudent($iStudent)
        Return True
    EndIf
    Return False
EndFunc

Func StudentWalk_SeatStudent($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    $g_aStudents[$iStudent][$STUDENT_SEATED] = True
    Scene_ApplyStudentSeatWorldPosition($iStudent)
EndFunc

Func StudentWalk_RemoveWalker($iWalker)
    Local $iLast = UBound($g_aStudentWalkers) - 1
    If $iWalker < 0 Or $iWalker > $iLast Then
        Return
    EndIf
    If $iWalker < $iLast Then
        For $i = 0 To $SWALK_MAX - 1
            $g_aStudentWalkers[$iWalker][$i] = $g_aStudentWalkers[$iLast][$i]
        Next
    EndIf
    ReDim $g_aStudentWalkers[$iLast][$SWALK_MAX]
EndFunc

; Avance tous les marcheurs et decompte les deplacements differes ; appele
; chaque frame en classe. Meme clamp de delta que Teacher_MoveTowardTarget.
Func StudentWalk_Update()
    If UBound($g_aStudentWalkers) = 0 And UBound($g_aStudentPendingMoves) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        $fDeltaSeconds = 0.016
    ElseIf $fDeltaSeconds > 0.05 Then
        $fDeltaSeconds = 0.05
    EndIf

    ; Deplacements differes d'abord : un depart declenche ce frame est ensuite
    ; avance comme les autres marcheurs.
    StudentMove_UpdatePending($fDeltaSeconds * 1000)

    Local $fStep = $STUDENT_MOVE_SPEED * $fDeltaSeconds
    Local $i = 0
    While $i < UBound($g_aStudentWalkers)
        If StudentWalk_AdvanceWalker($i, $fStep) Then
            StudentWalk_RemoveWalker($i)
        Else
            $i += 1
        EndIf
    WEnd
EndFunc

; Termine instantanement toutes les marches en cours (chacun a sa place
; logique). Appele avant sauvegarde et au changement de scene : l'etat
; visuel doit refleter l'etat logique (le save stocke STUDENT_SEATED).
Func StudentWalk_FinishAll()
    ; Commit d'abord les deplacements differes non encore declenches (issue
    ; #632) : ils creent leurs marcheurs, tous assis juste apres.
    StudentMove_ApplyAllPending()
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        StudentWalk_SeatStudent(Int($g_aStudentWalkers[$i][$SWALK_STUDENT]))
    Next
    ReDim $g_aStudentWalkers[0][$SWALK_MAX]
EndFunc
