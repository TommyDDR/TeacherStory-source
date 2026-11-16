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
; Eleve debout a cote de sa chaise a l'arrivee (issue #707) : trie 1 px DEVANT sa
; propre table (profondeur "ancre siege + 29") pour passer devant la chaise
; (ordre chaise -> eleve), contrairement au marcheur normal (derriere sa table).
Global Const $STUDENT_WALK_STANDING_DEPTH_OFFSET = 30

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
; Mode de sortie de classe (cinematique de fin de cours, issue #638) :
; NONE = marche normale (rassise en fin de trajet), RUN = course vers la
; porte, FADING = arrive a la porte, fondu de disparition en cours.
Global Const $SWALK_EXIT_MODE = 4
Global Const $SWALK_EXIT_FADE_MS = 5
; Ancre Y "assise" (avant le decalage visuel debout, issue #652) : seul le mode
; STANDING la renseigne, pour trier l'eleve dans la profondeur comme s'il etait
; encore a sa place (le decalage visuel casserait sinon la marge de 1px
; derriere sa propre table, cf. $STUDENT_WALK_DEPTH_OFFSET).
Global Const $SWALK_STAND_ANCHOR_Y = 6
; 1 = runner d'exclusion (skill Exclusion, US #727) : a l'arrivee a la porte, la
; porte s'ouvre, le fondu dure $STUDENT_EXCLUDE_FADE_MS (au lieu du fondu de fin
; de cours) puis la porte se referme. Les autres runners (fin de cours) valent 0.
Global Const $SWALK_EXCLUDE = 7
Global Const $SWALK_POINTS_BASE = 8
Global Const $SWALK_MAX = $SWALK_POINTS_BASE + ($STUDENT_WALK_MAX_POINTS * 2)
Global $g_aStudentWalkers[0][$SWALK_MAX]

Global Enum _
    $STUDENT_EXIT_MODE_NONE = 0, _
    $STUDENT_EXIT_MODE_RUN, _
    $STUDENT_EXIT_MODE_FADING, _
    $STUDENT_EXIT_MODE_STANDING, _ ; arrivee en classe (issue #652) : arrive au bout du trajet, reste debout (pas rassis, pas de fondu)
    $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL ; appel au tableau (US #912) : marche normale (pieds animes) puis bascule en STANDING a l'arrivee

; --- Sortie de classe (cinematique de fin de cours, issue #638) --------------
; Tous les eleves courent a la porte et disparaissent en fondu en l'atteignant.
; La course reprend la vitesse rapide partagee (issue #992) au lieu d'un
; multiplicateur maison applique a la marche.
Global Const $STUDENT_EXIT_RUN_SPEED = $SPEED_RUN
Global Const $STUDENT_EXIT_FADE_MS = 100           ; fondu de disparition a la porte
Global Const $STUDENT_EXCLUDE_FADE_MS = 150         ; fondu de l'eleve exclu (skill Exclusion, US #727)
; L'exclu ne court pas : il marche en pleurant, a 0.8 de la vitesse de marche
; (s.goto(Const.EXIT, 0.8), Manager.hx:5670, issue #1134).
Global Const $STUDENT_EXCLUDE_WALK_RATIO = 0.8
; Marcheur de sortie seul ($SWALK_EXCLUDE) : l'exclu qui pleure (pas lent), ou
; l'eleve qui sort de lui-meme, au pas presse (s.goto(EXIT, 1.8), issue #1138).
Global Const $STUDENT_EXCLUDE_RUNNER_CRYING = 1
Global Const $STUDENT_EXCLUDE_RUNNER_HURRIED = 2
; L_StudentGoOut : la porte reste ouverte 500 ms apres son arrivee, puis elle est
; claquee (openDoor() > 500; closeDoor(true), issue #1138).
Global Const $STUDENT_EXCLUDE_DOOR_HOLD_MS = 500
Global Const $STUDENT_EXIT_STAGGER_MAX_MS = 400    ; depart echelonne aleatoire
; Node porte (espace pieds, ligne du sol de James) -> ancre eleve, meme
; convention que les assistants (cf. [[project_espaces_coordonnees_classe]]).
Global Const $STUDENT_EXIT_FEET_TO_ANCHOR_X = -7
Global Const $STUDENT_EXIT_FEET_TO_ANCHOR_Y = -17
; Ligne de circulation juste devant le 1er rang de tables : le couloir du rang
; virtuel -1 (convention "rangee + 0.25"). Les eleves s'y arretent avant de
; filer vers la porte -- descendre jusqu'a la ligne de la porte leur ferait
; traverser le bureau du prof.
Global Const $STUDENT_EXIT_FRONT_ROW = -0.6 + $STUDENT_WALK_CORRIDOR_ROW_OFFSET

; File des departs echelonnes vers la porte : [eleve, delai restant en ms, pose
; $SKS_SA_* prise au depart (-1 = aucune), issue #1138].
Global Enum _
    $SEXIT_STUDENT = 0, _
    $SEXIT_DELAY, _
    $SEXIT_POSE, _
    $SEXIT_MAX
Global $g_aStudentPendingExits[0][$SEXIT_MAX]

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

; Rassise echelonnee a l'arrivee en classe (issue #652) : chaque eleve debout
; (StudentWalk_StandBeside) rejoint sa place avec un petit delai aleatoire,
; pour un depart plus organique (pas tous synchrones).
Global Const $STUDENT_SIT_STAGGER_MAX_MS = 250

; File des rassises echelonnees : [eleve, delai restant en ms].
Global Enum _
    $SSIT_STUDENT = 0, _
    $SSIT_DELAY, _
    $SSIT_MAX
Global $g_aStudentPendingSits[0][$SSIT_MAX]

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

; Enfile la rassise de TOUS les eleves actuellement debout (issue #652),
; chacun avec un petit delai aleatoire (depart plus organique, pas synchrone).
Func StudentSit_EnqueueAll()
    ReDim $g_aStudentPendingSits[0][$SSIT_MAX]
    For $i = 0 To UBound($g_aStudents) - 1
        Local $iIdx = UBound($g_aStudentPendingSits)
        ReDim $g_aStudentPendingSits[$iIdx + 1][$SSIT_MAX]
        $g_aStudentPendingSits[$iIdx][$SSIT_STUDENT] = $i
        $g_aStudentPendingSits[$iIdx][$SSIT_DELAY] = Random(0, $STUDENT_SIT_STAGGER_MAX_MS)
    Next
EndFunc

Func StudentSit_RemovePending($iIdx)
    Local $iLast = UBound($g_aStudentPendingSits) - 1
    If $iIdx < 0 Or $iIdx > $iLast Then
        Return
    EndIf
    If $iIdx < $iLast Then
        For $i = 0 To $SSIT_MAX - 1
            $g_aStudentPendingSits[$iIdx][$i] = $g_aStudentPendingSits[$iLast][$i]
        Next
    EndIf
    ReDim $g_aStudentPendingSits[$iLast][$SSIT_MAX]
EndFunc

; Decompte les delais de rassise ; declenche StudentWalk_SitBackDown (marche
; de retour animee) des qu'un delai est ecoule. Appele chaque frame en classe.
Func StudentSit_UpdatePending($fDeltaMs)
    Local $i = 0
    While $i < UBound($g_aStudentPendingSits)
        Local $fDelay = Number($g_aStudentPendingSits[$i][$SSIT_DELAY]) - $fDeltaMs
        If $fDelay <= 0 Then
            StudentWalk_SitBackDown(Int($g_aStudentPendingSits[$i][$SSIT_STUDENT]))
            StudentSit_RemovePending($i)
        Else
            $g_aStudentPendingSits[$i][$SSIT_DELAY] = $fDelay
            $i += 1
        EndIf
    WEnd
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

    Local $aPath[$STUDENT_WALK_MAX_POINTS][2]
    Local $iCount = 0
    ClassroomWalk_BuildAnchorPath($fStartRow, $fStartCol, $iTargetRow, $iTargetCol, _
            (Int($g_aStudents[$iStudent][$STUDENT_SEATED]) <> 0), $aPath, $iCount)

    StudentWalk_CommitWalkerPath($iStudent, $aPath, $iCount, $STUDENT_EXIT_MODE_NONE)
    Return True
EndFunc

; Squelette de trajet en couloirs, partage par les eleves et par James (US #745).
; Part de ($fStartRow, $fStartCol) fractionnaires, rejoint le couloir de sa
; bande, emprunte une allee libre si le trajet change de rangee, puis approche
; la cellule cible. Les waypoints sont emis en "espace ancre eleve"
; (cf. StudentWalk_GridToAnchor) ; un acteur exprime en espace pieds convertit
; avec $STUDENT_EXIT_FEET_TO_ANCHOR_X/_Y.
; $bDiagonalExit : sortie de chaise en diagonale (eleve assis). False pour un
; acteur deja debout dans un couloir.
Func ClassroomWalk_BuildAnchorPath($fStartRow, $fStartCol, $fTargetRow, $fTargetCol, $bDiagonalExit, ByRef $aPath, ByRef $iCount)
    Local $iTargetRow = $fTargetRow
    Local $iTargetCol = $fTargetCol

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
        If $bDiagonalExit Then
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

    $iCount = 0
    StudentWalk_EmitWaypointsFromGrid($aGridPath, $iGridCount, $aPath, $iCount)
    Return ($iCount > 0)
EndFunc

; Emission des waypoints monde depuis un squelette grille (le point 0, position
; de depart, oriente la coupe du premier coin mais n'est pas emis) avec arrondi
; des angles : chaque coin interieur est coupe en diagonale, en entamant au plus
; $STUDENT_WALK_CORNER_CUT de part et d'autre et au plus la moitie du segment
; adjacent (les coupes des deux bouts d'un segment ne peuvent pas se croiser,
; et le trajet reste dans les zones libres).
Func StudentWalk_EmitWaypointsFromGrid(ByRef $aGridPath, $iGridCount, ByRef $aPath, ByRef $iCount)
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
EndFunc

; Enregistre (ou recible) le marcheur de l'eleve avec le chemin donne et le
; mode de sortie voulu, et le fait sortir du composite de sa table.
Func StudentWalk_CommitWalkerPath($iStudent, ByRef $aPath, $iCount, $iExitMode)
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
    $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $iExitMode
    $g_aStudentWalkers[$iWalker][$SWALK_EXIT_FADE_MS] = 0
    $g_aStudentWalkers[$iWalker][$SWALK_STAND_ANCHOR_Y] = 0
    ; Recyclage d'un walker : le drapeau d'exclusion est rearme explicitement par
    ; StudentExclude_StartRunner apres coup ; ici on le remet a 0 par defaut.
    $g_aStudentWalkers[$iWalker][$SWALK_EXCLUDE] = 0
    For $i = 0 To $iCount - 1
        $g_aStudentWalkers[$iWalker][$SWALK_POINTS_BASE + ($i * 2)] = $aPath[$i][0]
        $g_aStudentWalkers[$iWalker][$SWALK_POINTS_BASE + ($i * 2) + 1] = $aPath[$i][1]
    Next

    $g_aStudents[$iStudent][$STUDENT_SEATED] = False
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
        ; Sortie de classe (issue #638) : arrive a la porte, l'eleve n'est pas
        ; rassis, il passe en fondu de disparition (le marcheur reste vivant le
        ; temps du fondu, gere par StudentWalk_Update).
        If Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) = $STUDENT_EXIT_MODE_RUN Then
            $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $STUDENT_EXIT_MODE_FADING
            $g_aStudentWalkers[$iWalker][$SWALK_EXIT_FADE_MS] = 0
            ; Exclusion (US #727) : arrive devant la porte, elle s'ouvre juste
            ; avant le fondu (contrairement a la fin de cours ou elle est deja
            ; ouverte). Elle se refermera a la fin du fondu (StudentWalk_Update).
            If Int($g_aStudentWalkers[$iWalker][$SWALK_EXCLUDE]) <> 0 Then
                StudentExclude_OpenDoor()
            EndIf
            Return False
        EndIf
        ; Marche vers un point de la salle (US #912, appel au tableau) : les
        ; pieds ont ete animes pendant tout le trajet (mode marcheur normal),
        ; l'eleve bascule debout SUR PLACE a l'arrivee. La profondeur de tri est
        ; celle de sa position d'arrivee -- il n'est plus a cote de sa table.
        If Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) = $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL Then
            $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $STUDENT_EXIT_MODE_STANDING
            $g_aStudentWalkers[$iWalker][$SWALK_STAND_ANCHOR_Y] = $fY
            Return False
        EndIf
        ; Arrivee en classe (issue #652) : reste debout a cote de sa chaise,
        ; pas de rassise automatique (cf. StudentWalk_SitBackDown).
        If Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) = $STUDENT_EXIT_MODE_STANDING Then
            Return False
        EndIf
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

; Leve un eleve assis et le plante debout a cote de sa chaise, decale de
; ($iOffsetX, $iOffsetY) par rapport a sa place (issue #652, cinematique
; d'arrivee en classe). Contrairement a StudentWalk_Start, aucun trajet n'est
; anime : l'eleve sort directement du composite de sa table (mode STANDING,
; jamais rassis automatiquement). No-op si l'eleve n'est pas assis (deja
; debout/marcheur).
Func StudentWalk_StandBeside($iStudent, $iOffsetX, $iOffsetY)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then
        Return
    EndIf
    Local $fSeatY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    $g_aStudents[$iStudent][$STUDENT_WORLD_X] = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X]) + $iOffsetX
    $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $fSeatY + $iOffsetY
    Local $aEmptyPath[1][2]
    StudentWalk_CommitWalkerPath($iStudent, $aEmptyPath, 0, $STUDENT_EXIT_MODE_STANDING)
    ; Profondeur de tri = celle de la place assise (avant $iOffsetY), pas de la
    ; position visuelle debout : garde l'eleve derriere sa propre table.
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker >= 0 Then
        $g_aStudentWalkers[$iWalker][$SWALK_STAND_ANCHOR_Y] = $fSeatY
    EndIf
EndFunc

; True si au moins un eleve est en train de MARCHER : trajet non termine, hors
; fondu de disparition a la porte et hors attente debout. Sert a tenir la boucle
; de pas partagee avec James (US #912) : un eleve qui traverse la salle fait du
; bruit, meme quand James est immobile.
Func StudentWalk_IsAnyWalking()
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        Local $iMode = Int($g_aStudentWalkers[$i][$SWALK_EXIT_MODE])
        If $iMode = $STUDENT_EXIT_MODE_FADING Or $iMode = $STUDENT_EXIT_MODE_STANDING Then
            ContinueLoop
        EndIf
        If Int($g_aStudentWalkers[$i][$SWALK_POINT_INDEX]) < Int($g_aStudentWalkers[$i][$SWALK_POINT_COUNT]) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; True tant qu'un deplacement reste a derouler : depart differe en file, trajet
; ou fondu de sortie en cours. Sert a l'avance acceleree des animations coupees
; (US #1075, Anim_StepStaging). Un eleve plante debout ($STUDENT_EXIT_MODE_STANDING)
; n'en fait pas partie : il attend un ordre de rassise, pas le temps qui passe.
Func StudentWalk_IsBusy()
    If UBound($g_aStudentPendingMoves) > 0 Or UBound($g_aStudentPendingExits) > 0 _
            Or UBound($g_aStudentPendingSits) > 0 Then
        Return True
    EndIf
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        If Int($g_aStudentWalkers[$i][$SWALK_EXIT_MODE]) <> $STUDENT_EXIT_MODE_STANDING Then Return True
    Next
    Return False
EndFunc

; True si l'eleve est actuellement plante debout a cote de sa chaise
; (StudentWalk_StandBeside, issue #652) : son rendu masque alors les pieds
; (cf. Student_DrawCompositeLowerToGraphics), il n'anime aucune marche.
Func StudentWalk_IsStanding($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return False
    Return Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) = $STUDENT_EXIT_MODE_STANDING
EndFunc

; Inverse de StudentWalk_StandBeside : ramene l'eleve marcher jusqu'a sa place
; (mode NONE, rassise normale a l'arrivee) au lieu de le teleporter. No-op si
; l'eleve n'est pas en mode STANDING (deja assis, ou marcheur normal/sortie en
; cours).
Func StudentWalk_SitBackDown($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then
        Return
    EndIf
    If Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) <> $STUDENT_EXIT_MODE_STANDING Then
        Return
    EndIf

    ; Cible = position de siege canonique (Scene_ApplyStudentSeatWorldPosition,
    ; source de verite unique), lue puis restauree pour ne pas teleporter avant
    ; que la marche de retour ne soit commise.
    Local $fStandX = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $fStandY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    If Not Scene_ApplyStudentSeatWorldPosition($iStudent) Then
        StudentWalk_SeatStudent($iStudent)
        StudentWalk_RemoveWalker($iWalker)
        Return
    EndIf
    Local $aPath[1][2]
    $aPath[0][0] = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    $aPath[0][1] = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    $g_aStudents[$iStudent][$STUDENT_WORLD_X] = $fStandX
    $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $fStandY

    StudentWalk_CommitWalkerPath($iStudent, $aPath, 1, $STUDENT_EXIT_MODE_NONE)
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
; chaque frame en classe.
Func StudentWalk_Update()
    If UBound($g_aStudentWalkers) = 0 And UBound($g_aStudentPendingMoves) = 0 _
            And UBound($g_aStudentPendingExits) = 0 And UBound($g_aStudentPendingSits) = 0 Then
        Return
    EndIf

    Local $fDeltaSeconds = Engine_GetMoveDeltaSeconds()

    ; Deplacements differes d'abord : un depart declenche ce frame est ensuite
    ; avance comme les autres marcheurs.
    StudentMove_UpdatePending($fDeltaSeconds * 1000)
    StudentExit_UpdatePending($fDeltaSeconds * 1000)
    StudentSit_UpdatePending($fDeltaSeconds * 1000)

    Local $fStep = $STUDENT_MOVE_SPEED * $fDeltaSeconds
    Local $fRunStep = $STUDENT_EXIT_RUN_SPEED * $fDeltaSeconds
    Local $i = 0
    While $i < UBound($g_aStudentWalkers)
        Switch Int($g_aStudentWalkers[$i][$SWALK_EXIT_MODE])
            Case $STUDENT_EXIT_MODE_FADING
                ; Fondu de disparition a la porte : a terme le marcheur est
                ; retire SANS rasseoir l'eleve ($STUDENT_SEATED reste False,
                ; il n'est plus dessine nulle part -> il a quitte la classe).
                $g_aStudentWalkers[$i][$SWALK_EXIT_FADE_MS] = Number($g_aStudentWalkers[$i][$SWALK_EXIT_FADE_MS]) + ($fDeltaSeconds * 1000)
                Local $bExcludeRunner = (Int($g_aStudentWalkers[$i][$SWALK_EXCLUDE]) <> 0)
                ; Sortie seule (exclusion, toilettes) : l'eleve s'efface, mais la
                ; porte reste ouverte $STUDENT_EXCLUDE_DOOR_HOLD_MS (issue #1138).
                Local $fFadeTarget = ($bExcludeRunner ? $STUDENT_EXCLUDE_DOOR_HOLD_MS : $STUDENT_EXIT_FADE_MS)
                If Number($g_aStudentWalkers[$i][$SWALK_EXIT_FADE_MS]) >= $fFadeTarget Then
                    StudentWalk_RemoveWalker($i)
                    ; Exclusion (US #727) : le fondu est termine, l'eleve a quitte
                    ; la classe (EXCLUDED deja pose, SEATED False) ; on claque la
                    ; porte des qu'aucun autre exclu n'est encore en sortie.
                    If $bExcludeRunner And StudentExclude_CountRunners() = 0 Then
                        StudentExclude_CloseDoor(True)
                    EndIf
                Else
                    $i += 1
                EndIf
            Case $STUDENT_EXIT_MODE_RUN
                ; L'exclu sort en pleurant, au pas lent de l'original
                ; (s.goto(EXIT, 0.8) quand forceCry est pose, l. 5670).
                Local $fExitStep = $fRunStep
                If Int($g_aStudentWalkers[$i][$SWALK_EXCLUDE]) = $STUDENT_EXCLUDE_RUNNER_CRYING Then $fExitStep = $fStep * $STUDENT_EXCLUDE_WALK_RATIO
                If StudentWalk_AdvanceWalker($i, $fExitStep) Then
                    StudentWalk_RemoveWalker($i)
                Else
                    $i += 1
                EndIf
            Case Else
                If StudentWalk_AdvanceWalker($i, $fStep) Then
                    StudentWalk_RemoveWalker($i)
                Else
                    $i += 1
                EndIf
        EndSwitch
    WEnd
EndFunc

; Termine instantanement toutes les marches en cours (chacun a sa place
; logique). Appele avant sauvegarde et au changement de scene : l'etat
; visuel doit refleter l'etat logique (le save stocke STUDENT_SEATED).
Func StudentWalk_FinishAll()
    ; Deplacement de table en cours (« Déménageur », US #775) : la table est
    ; posee a sa place logique definitive avant que l'eleve ne soit rassis
    ; ci-dessous (sinon il se rassoirait a une place que la table n'a pas
    ; encore rejointe).
    MoveTableAnim_FinishNow()
    ; Commit d'abord les deplacements differes non encore declenches (issue
    ; #632) : ils creent leurs marcheurs, tous assis juste apres.
    StudentMove_ApplyAllPending()
    ; Departs vers la porte non declenches (issue #638) : abandonnes, les
    ; eleves concernes restent assis. Les coureurs deja partis sont rassis
    ; ci-dessous comme les autres marcheurs : l'etat persiste (STUDENT_SEATED)
    ; reste ainsi coherent pour la sauvegarde / le prochain cours.
    ReDim $g_aStudentPendingExits[0][$SEXIT_MAX]
    ; Rassises echelonnees non encore declenchees (issue #652) : abandonnees,
    ; les eleves concernes sont de toute facon rassis ci-dessous (STANDING
    ; inclus, comme tout autre marcheur restant).
    ReDim $g_aStudentPendingSits[0][$SSIT_MAX]
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        Local $iSeatStudent = Int($g_aStudentWalkers[$i][$SWALK_STUDENT])
        ; Eleve exclu en cours de sortie (US #727) : il a quitte la classe, ne
        ; pas le rasseoir (il reapparaitrait a sa table) — il reste hors jeu
        ; (SEATED False, EXCLUDED conserve pour la sauvegarde / le prochain cours).
        ; Meme raisonnement pour l'absent aux toilettes (US #735) : il est sorti,
        ; sa place l'attend mais il ne doit pas y reapparaitre avant son retour.
        If Student_IsExcluded($iSeatStudent) Or Student_IsAtToilet($iSeatStudent) Then ContinueLoop
        StudentWalk_SeatStudent($iSeatStudent)
    Next
    ReDim $g_aStudentWalkers[0][$SWALK_MAX]
    ; Porte laissee ouverte par une sortie d'exclusion interrompue : refermee.
    StudentExclude_CloseDoor()
EndFunc

; ============================================================================
; Sortie de classe (cinematique de fin de cours, issue #638) : tous les eleves
; courent a la porte (depart echelonne aleatoire) et disparaissent en fondu de
; $STUDENT_EXIT_FADE_MS en l'atteignant. Rien de persiste : a la sauvegarde /
; au changement de scene, StudentWalk_FinishAll rassoit tout le monde.
; ============================================================================

; Wrapper TCS_CALL : enfile le depart des eleves PRESENTS en classe (vaincus
; compris), chacun avec un petit delai aleatoire pour une sortie naturelle.
Func StudentExit_BeginAll($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentExit_ClearQueues()
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentExit_IsInClass($i) Then ContinueLoop
        StudentExit_Enqueue($i, Random(0, $STUDENT_EXIT_STAGGER_MAX_MS), -1)
    Next
EndFunc

; Le cours est fini : les deplacements differes restants (Meneur) et les departs
; deja enfiles sont abandonnes, tout le monde part a la porte depuis sa position
; courante.
Func StudentExit_ClearQueues()
    ReDim $g_aStudentPendingMoves[0][$SMOVE_MAX]
    ReDim $g_aStudentPendingExits[0][$SEXIT_MAX]
EndFunc

; Deja hors de la classe (issue #956) : l'exclu (US #711/#727), l'absent aux
; toilettes (US #735) et le retardataire pas encore arrive ne sont plus
; dessines ; les enfiler les ferait reapparaitre a leur table pour courir a la
; porte. Meme filtre que StudentWalk_FinishAll. Les vaincus, eux, sont bien en
; classe et sortent avec les autres.
Func StudentExit_IsInClass($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    Return Not (Student_IsExcluded($iStudent) Or Student_IsAtToilet($iStudent) Or Student_IsLate($iStudent))
EndFunc

; Enfile le depart d'un eleve vers la porte, $fDelayMs plus tard. $iPose : la
; pose d'eleve ($SKS_SA_*) qu'il prend en partant (-1 = aucune), comme le
; s.setAnim(SA_Talk / SA_Laugh) de la sortie de fin de cours de l'original.
Func StudentExit_Enqueue($iStudent, $fDelayMs, $iPose)
    Local $iIdx = UBound($g_aStudentPendingExits)
    ReDim $g_aStudentPendingExits[$iIdx + 1][$SEXIT_MAX]
    $g_aStudentPendingExits[$iIdx][$SEXIT_STUDENT] = $iStudent
    $g_aStudentPendingExits[$iIdx][$SEXIT_DELAY] = $fDelayMs
    $g_aStudentPendingExits[$iIdx][$SEXIT_POSE] = $iPose
EndFunc

Func StudentExit_RemovePending($iIdx)
    Local $iLast = UBound($g_aStudentPendingExits) - 1
    If $iIdx < 0 Or $iIdx > $iLast Then
        Return
    EndIf
    If $iIdx < $iLast Then
        For $i = 0 To $SEXIT_MAX - 1
            $g_aStudentPendingExits[$iIdx][$i] = $g_aStudentPendingExits[$iLast][$i]
        Next
    EndIf
    ReDim $g_aStudentPendingExits[$iLast][$SEXIT_MAX]
EndFunc

; Decompte les delais de depart ; lance la course reelle des qu'un delai est
; ecoule. Appele chaque frame en classe (via StudentWalk_Update).
Func StudentExit_UpdatePending($fDeltaMs)
    Local $i = 0
    While $i < UBound($g_aStudentPendingExits)
        Local $fDelay = Number($g_aStudentPendingExits[$i][$SEXIT_DELAY]) - $fDeltaMs
        If $fDelay <= 0 Then
            Local $iRunner = Int($g_aStudentPendingExits[$i][$SEXIT_STUDENT])
            Local $iPose = Int($g_aStudentPendingExits[$i][$SEXIT_POSE])
            StudentExit_StartRunner($iRunner)
            If $iPose >= 0 Then SkillScore_SetStudentPose($iRunner, $iPose)
            StudentExit_RemovePending($i)
        Else
            $g_aStudentPendingExits[$i][$SEXIT_DELAY] = $fDelay
            $i += 1
        EndIf
    WEnd
EndFunc

; Allee de sortie : premiere colonne libre rencontree en partant de la colonne
; de l'eleve vers celle de la cible ("le 1er couloir sur son chemin"). A defaut
; (aucune allee entre les deux), la colonne de la cible elle-meme, hors grille,
; dans la bande libre le long du mur.
Func StudentExit_FindAisleColumnTowardDoor($fFromCol, $fDoorCol)
    If $fDoorCol < $fFromCol Then
        For $i = Floor($fFromCol) To 0 Step -1
            If $i >= $fFromCol Or $i <= $fDoorCol Then
                ContinueLoop
            EndIf
            If ClassroomNav_IsColumnFree($i) Then
                Return $i
            EndIf
        Next
    Else
        For $i = Ceiling($fFromCol) To $CLASSROOM_LAYOUT_COLS - 1
            If $i <= $fFromCol Or $i >= $fDoorCol Then
                ContinueLoop
            EndIf
            If ClassroomNav_IsColumnFree($i) Then
                Return $i
            EndIf
        Next
    EndIf
    Return $fDoorCol
EndFunc

; Demarre la course de l'eleve vers la porte depuis sa position courante
; (assis ou deja en marche : son marcheur est alors recible).
Func StudentExit_StartRunner($iStudent)
    StudentWalk_StartWalkToNode($iStudent, $SCHOOL_PATH_NODE_DOOR, $STUDENT_EXIT_MODE_RUN)
EndFunc

; Envoie l'eleve marcher jusqu'a un NODE de la scene depuis sa position courante
; (assis ou deja en marche : son marcheur est alors recible). Generalisation de
; la sortie de classe (issue #638) : meme squelette de trajet, node et mode de
; fin parametres -- $STUDENT_EXIT_MODE_RUN pour la porte (course puis fondu),
; $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL pour un appel au tableau (US #912).
; $bTargetInGrid distingue les deux familles de cibles : la porte est hors de la
; grille de tables (l'eleve descend le long du mur), le tableau est dans son
; prolongement (l'eleve doit obligatoirement emprunter une allee libre).
Func StudentWalk_StartWalkToNode($iStudent, $iNode, $iExitMode, $bTargetInGrid = False)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    If Not Scene_IsSchool() Then
        Return
    EndIf

    ; Node cible en espace ancre eleve (les nodes vivent en espace "pieds").
    Local $fTargetX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $iNode) + $STUDENT_EXIT_FEET_TO_ANCHOR_X
    Local $fTargetY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $iNode) + $STUDENT_EXIT_FEET_TO_ANCHOR_Y

    Local $fStartX = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $fStartY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    Local $fStartRow = 0
    Local $fStartCol = 0
    Local $fTargetRow = 0
    Local $fTargetCol = 0

    Local $aPath[$STUDENT_WALK_MAX_POINTS][2]
    Local $iCount = 0
    If StudentWalk_AnchorToGrid($fStartX, $fStartY, $fStartRow, $fStartCol) _
            And StudentWalk_AnchorToGrid($fTargetX, $fTargetY, $fTargetRow, $fTargetCol) Then
        ; Couloir de depart : ligne "rangee + 0.25" de la bande courante (meme
        ; clamp que StudentWalk_Start).
        Local $fCorridor = Floor($fStartRow) + $STUDENT_WALK_CORRIDOR_ROW_OFFSET
        If $fCorridor > $CLASSROOM_LAYOUT_ROWS - 1 + $STUDENT_WALK_CORRIDOR_ROW_OFFSET Then
            $fCorridor = $CLASSROOM_LAYOUT_ROWS - 1 + $STUDENT_WALK_CORRIDOR_ROW_OFFSET
        EndIf
        If $fCorridor < $STUDENT_WALK_CORRIDOR_ROW_OFFSET Then
            $fCorridor = $STUDENT_WALK_CORRIDOR_ROW_OFFSET
        EndIf

        ; L'eleve emprunte la premiere allee sur son chemin vers la cible.
        Local $fAisleCol = StudentExit_FindAisleColumnTowardDoor($fStartCol, $fTargetCol)
        If $bTargetInGrid Then
            ; Cible DANS la grille (le tableau, US #912) : quand aucune allee ne
            ; s'intercale, le repli ci-dessus rend la colonne de la cible -- qui
            ; peut porter des tables, l'eleve descendrait alors entre deux
            ; d'entre elles. On prend l'allee LIBRE la plus proche de l'arrivee
            ; (celles entre depart et arrivee d'abord), meme regle que la marche
            ; vers une place.
            Local $iFreeAisle = StudentWalk_FindAisleColumn($fStartCol, $fTargetCol)
            If $iFreeAisle >= 0 Then $fAisleCol = $iFreeAisle
        EndIf

        ; Descente de chaise en diagonale vers l'allee retenue (eleve assis
        ; uniquement, meme geste que StudentWalk_Start).
        Local $fExitCol = $fStartCol
        If Int($g_aStudents[$iStudent][$STUDENT_SEATED]) <> 0 Then
            If $fAisleCol > $fStartCol Then
                $fExitCol = $fStartCol + $STUDENT_WALK_DIAGONAL_COL_OFFSET
            ElseIf $fAisleCol < $fStartCol Then
                $fExitCol = $fStartCol - $STUDENT_WALK_DIAGONAL_COL_OFFSET
            EndIf
        EndIf

        ; Squelette grille : sortie de chaise -> couloir de sa rangee jusqu'a
        ; la 1re allee vers la cible -> l'allee jusqu'a la ligne juste devant
        ; le 1er rang (sans descendre a la ligne du node : elle traverse le
        ; bureau du prof) -> le node. Coins arrondis comme la marche normale,
        ; segments degeneres dedupliques (allee = colonne de la cible quand
        ; aucune allee ne s'intercale).
        Local $aGridPath[5][2]
        Local $iGridCount = 0
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fStartRow, $fStartCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fCorridor, $fExitCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fCorridor, $fAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $STUDENT_EXIT_FRONT_ROW, $fAisleCol)
        StudentWalk_AppendGridPoint($aGridPath, $iGridCount, $fTargetRow, $fTargetCol)
        StudentWalk_EmitWaypointsFromGrid($aGridPath, $iGridCount, $aPath, $iCount)
    EndIf
    ; Point du node exact en dernier (confondu avec la fin du squelette a la
    ; precision pres : deduplique) ; sert aussi de repli grille invalide.
    StudentWalk_AppendPoint($aPath, $iCount, $fTargetX, $fTargetY)

    StudentWalk_CommitWalkerPath($iStudent, $aPath, $iCount, $iExitMode)
EndFunc

; ============================================================================
; Exclusion (skill Exclusion, US #727) : l'eleve cible quitte la classe par la
; porte comme en fin de cours, mais seul. Reutilise le runner mono-eleve de fin
; de cours (StudentExit_StartRunner) en armant le drapeau $SWALK_EXCLUDE : la
; porte s'ouvre a l'arrivee, l'eleve disparait en fondu ($STUDENT_EXCLUDE_FADE_MS)
; puis la porte se referme (StudentWalk_AdvanceWalker / StudentWalk_Update).
; ============================================================================

; Lance la sortie d'un eleve exclu depuis sa position courante. L'appelant a
; deja pose $STUDENT_EXCLUDED = 1 (logique #711). No-op hors ecole (aucun
; walker cree) : l'appelant bascule alors sur le repli instantane.
Func StudentExclude_StartRunner($iStudent, $iMode = $STUDENT_EXCLUDE_RUNNER_CRYING)
    StudentExit_StartRunner($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return
    $g_aStudentWalkers[$iWalker][$SWALK_EXCLUDE] = $iMode
EndFunc

; Nombre de runners d'exclusion encore en sortie (course ou fondu). Sert a ne
; refermer la porte qu'apres le dernier exclu (casts multiples).
Func StudentExclude_CountRunners()
    Local $iCount = 0
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        If Int($g_aStudentWalkers[$i][$SWALK_EXCLUDE]) <> 0 Then $iCount += 1
    Next
    Return $iCount
EndFunc

; Ouvre la porte de la salle active (flag partage avec la fin de cours) + SFX.
; Idempotent : ne rejoue pas le son si la porte est deja ouverte.
Func StudentExclude_OpenDoor()
    If Not Scene_IsSchool() Then Return
    If $g_bSchoolIntroDoorOpen Then Return
    $g_bSchoolIntroDoorOpen = True
    TeacherCutscene_PlayDoorSfx(True)
    Render_InvalidateAllCaches()
EndFunc

; Referme la porte de la salle active + SFX. Idempotent. $bSlam : la porte est
; claquee (closeDoor(true) de l'original : doorSlam, tremblement, poussiere).
Func StudentExclude_CloseDoor($bSlam = False)
    If Not $g_bSchoolIntroDoorOpen Then Return
    If $bSlam Then
        SceneScore_CbDoor(0, 1)
        Return
    EndIf
    $g_bSchoolIntroDoorOpen = False
    TeacherCutscene_PlayDoorSfx(False)
    Render_InvalidateAllCaches()
EndFunc

; True tant qu'au moins un eleve n'a pas fini de quitter la classe (depart en
; attente, course ou fondu en cours). Condition d'attente de la cinematique.
Func StudentExit_AllGone()
    If UBound($g_aStudentPendingExits) > 0 Then Return False
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        If Int($g_aStudentWalkers[$i][$SWALK_EXIT_MODE]) <> $STUDENT_EXIT_MODE_NONE Then Return False
    Next
    Return True
EndFunc

; True si l'eleve est en train de quitter la classe (course ou fondu) : son
; rendu de marcheur masque alors les barres de vie/ennui.
Func StudentWalk_IsExitRunner($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return False
    Return Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) <> $STUDENT_EXIT_MODE_NONE
EndFunc

; Alpha de rendu du marcheur (1.0 hors fondu de disparition a la porte).
Func StudentWalk_GetExitDrawAlpha($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return 1.0
    If Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) <> $STUDENT_EXIT_MODE_FADING Then Return 1.0
    Local $fFadeTarget = (Int($g_aStudentWalkers[$iWalker][$SWALK_EXCLUDE]) <> 0 ? $STUDENT_EXCLUDE_FADE_MS : $STUDENT_EXIT_FADE_MS)
    Local $fAlpha = 1.0 - (Number($g_aStudentWalkers[$iWalker][$SWALK_EXIT_FADE_MS]) / $fFadeTarget)
    If $fAlpha < 0 Then $fAlpha = 0
    If $fAlpha > 1 Then $fAlpha = 1
    Return $fAlpha
EndFunc
