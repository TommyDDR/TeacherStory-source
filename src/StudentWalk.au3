#include-once

; Deplacement anime des eleves (issue #583, grille de l'original depuis #1160).
;
; La logique de deplacement (ROW/COL, occupants de table, effets gameplay)
; reste resolue instantanement par Scene_MoveStudentToTable /
; Scene_SwapStudentsTables ; ce module n'anime que la position visuelle
; ($STUDENT_WORLD_X/Y) entre l'ancienne place et la nouvelle.
;
; Le trajet est celui de l'original : un A* a 4 voisins dans la grille de la
; salle (NavClass.au3, pathfinder des eleves spf), suivi case a case par le port
; d'Iso.update (NavMover.au3) a la vitesse propre de l'eleve (0.14 + aleatoire
; x 0.09 case/image, plancher 0.13). L'eleve se glisse sur sa chaise en (0.5,
; 0.95) de la case du siege, comme Student.getInCasePos.
;
; Pendant la marche $STUDENT_SEATED = False : l'eleve sort du composite de
; sa table (il est dessine comme acteur mobile, pieds animes sur les 6
; frames d'ASSET_STUDENT_FOOT) et n'est plus survolable. Un eleve deja en
; marche re-deplace (ex. Tornade, swaps en chaine) est recible : son chemin
; est recalcule depuis sa position courante, sans perdre son elan.

; Cle de profondeur du marcheur relative a son ancre : la profondeur d'une
; table vaut "ancre siege + 29" (tableY - 1 + hauteur 18), +28 place donc
; l'eleve 1 px derriere sa propre table au niveau d'un siege.
Global Const $STUDENT_WALK_DEPTH_OFFSET = 28
; Eleve debout a cote de sa chaise a l'arrivee (issue #707) : trie 1 px DEVANT sa
; propre table (profondeur "ancre siege + 29") pour passer devant la chaise
; (ordre chaise -> eleve), contrairement au marcheur normal (derriere sa table).
Global Const $STUDENT_WALK_STANDING_DEPTH_OFFSET = 30

; Registre des marcheurs.
Global Const $SWALK_STUDENT = 0
; Mover de la grille (NavMover.au3) qui porte la position et le chemin.
Global Const $SWALK_MOVER = 1
; Sens de marche horizontal courant : 1 = vers la droite (sprite flippe), 0 =
; vers la gauche (orientation par defaut). Mis a jour a chaque pas.
Global Const $SWALK_FACING_RIGHT = 2
; Mode de sortie de classe (cinematique de fin de cours, issue #638) :
; NONE = marche normale (rassise en fin de trajet), RUN = course vers la
; porte, FADING = arrive a la porte, fondu de disparition en cours.
Global Const $SWALK_EXIT_MODE = 3
Global Const $SWALK_EXIT_FADE_MS = 4
; Ancre Y "assise" (avant le decalage visuel debout, issue #652) : seul le mode
; STANDING la renseigne, pour trier l'eleve dans la profondeur comme s'il etait
; encore a sa place (le decalage visuel casserait sinon la marge de 1px
; derriere sa propre table, cf. $STUDENT_WALK_DEPTH_OFFSET).
Global Const $SWALK_STAND_ANCHOR_Y = 5
; 1 = runner d'exclusion (skill Exclusion, US #727) : a l'arrivee a la porte, la
; porte s'ouvre, le fondu dure $STUDENT_EXCLUDE_FADE_MS (au lieu du fondu de fin
; de cours) puis la porte se referme. Les autres runners (fin de cours) valent 0.
Global Const $SWALK_EXCLUDE = 6
; 1 = le trajet finit sur le siege de l'eleve (il s'y rassoit a l'arrivee).
Global Const $SWALK_TO_SEAT = 7
; Attente avant le premier pas (ms) : le second eleve d'un echange part 200 ms
; apres le premier (L_SwapTo : 200 >> _nextSwap(), US #1161).
Global Const $SWALK_DELAY_MS = 8
; Temps de marche depuis le debut du trajet (ms) : l'animation « walk » repart de
; sa premiere image a chaque trajet (followPath, US #1162).
Global Const $SWALK_ANIM_MS = 9
; 1 = debout DEVANT sa chaise et derriere sa table, comme l'original a l'arrivee
; en classe (issue #1199) : la chaise est retiree du groupe de sa table et
; dessinee juste avant l'eleve (Render_DrawWalkingStudent).
Global Const $SWALK_CHAIR_FRONT = 10
Global Const $SWALK_MAX = 11
Global $g_aStudentWalkers[0][$SWALK_MAX]

Global Enum _
    $STUDENT_EXIT_MODE_NONE = 0, _
    $STUDENT_EXIT_MODE_RUN, _
    $STUDENT_EXIT_MODE_FADING, _
    $STUDENT_EXIT_MODE_STANDING, _ ; arrivee en classe (issue #652) : arrive au bout du trajet, reste debout (pas rassis, pas de fondu)
    $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL ; appel au tableau (US #912) : marche normale (pieds animes) puis bascule en STANDING a l'arrivee

; --- Sortie de classe (cinematique de fin de cours, issue #638) --------------
; Tous les eleves vont a la porte (EXIT) et disparaissent en fondu en
; l'atteignant.
; Student.onArrive : arrive sur EXIT, fl_visible = false, soit le fondu lineaire
; de 250 ms de Iso.applyVisibility (issue #1355).
Global Const $STUDENT_EXIT_FADE_MS = 250           ; fondu de disparition a la porte
Global Const $STUDENT_EXCLUDE_FADE_MS = 250         ; fondu de l'eleve exclu (skill Exclusion, US #727)
; Marcheur de sortie seul ($SWALK_EXCLUDE) : l'exclu qui pleure (pas lent), ou
; l'eleve qui sort de lui-meme, au pas presse.
Global Const $STUDENT_EXCLUDE_RUNNER_CRYING = 1
Global Const $STUDENT_EXCLUDE_RUNNER_HURRIED = 2
; L_StudentGoOut : la porte reste ouverte 500 ms apres son arrivee, puis elle est
; claquee (openDoor() > 500; closeDoor(true), issue #1138).
Global Const $STUDENT_EXCLUDE_DOOR_HOLD_MS = 500
Global Const $STUDENT_EXIT_STAGGER_MAX_MS = 400    ; depart echelonne aleatoire

; Exclu encore assis (issue #1485) : le skill est applique, mais sa partition joue
; d'abord le saut et les 500 ms de L_StudentGoOut. -1 = aucun.
Global $g_iStudentExcludeLeaving = -1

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

; Assise a l'arrivee en classe (issue #652, US #1161, issue #1295) : chaque
; eleve debout (StudentWalk_StandBeside) s'assoit a l'instant -- pose assise, a
; sa table -- puis glisse jusqu'a sa place : le « s.canSit = true; s.pull(0, 0,
; Std.random(700)); s.updatePose() » de l'original (SceneMoveRules.au3 en detaille
; les deux mouvements). Le glissement est un decalage du corps de l'eleve dans le
; groupe de sa table, comme les sauts et les pulls des partitions.
; File : [eleve, temps ecoule, duree du pull] (ms).
Global Enum _
    $SSIT_STUDENT = 0, _
    $SSIT_ELAPSED, _
    $SSIT_DURATION, _
    $SSIT_MAX
Global $g_aStudentPendingSits[0][$SSIT_MAX]

; Ligne du registre de l'eleve, -1 s'il n'a pas de marcheur. Lue dans l'index
; eleve -> marcheur (StudentWalkIndex.au3, issue #1295) et non par balayage du
; registre : la question tombe plusieurs fois par eleve et par frame au rendu.
; L'index est tenu par les trois seuls gestes qui changent le registre :
; StudentWalk_EnsureWalker, StudentWalk_RemoveWalker et StudentWalk_FinishAll.
;
; GARDE : la ligne rendue par l'index est relue dans le registre. Un index
; perime -- un futur geste qui toucherait le registre sans le tenir -- pointerait
; sinon hors du tableau, et la ou le balayage ne trouvait simplement personne le
; jeu s'arreterait sur une erreur d'indice. En cas de desaccord, le balayage
; d'avant reprend la main et remet l'index d'aplomb pour cet eleve.
Func StudentWalk_FindWalkerIndex($iStudent)
    Local $iRow = WalkIndex_Get($iStudent)
    If $iRow < 0 Then Return -1
    If $iRow < UBound($g_aStudentWalkers) And Int($g_aStudentWalkers[$iRow][$SWALK_STUDENT]) = Int($iStudent) Then Return $iRow

    For $i = 0 To UBound($g_aStudentWalkers) - 1
        If Int($g_aStudentWalkers[$i][$SWALK_STUDENT]) = Int($iStudent) Then
            WalkIndex_Set($iStudent, $i)
            Return $i
        EndIf
    Next
    WalkIndex_Clear($iStudent)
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

; Assoit TOUS les eleves debout a cote de leur chaise (issue #652) : chacun
; prend sa pose assise aussitot et glisse jusqu'a sa place, le pull tire pour
; chacun (US #1161, issue #1295). Animations coupees (US #1075) : assis sur
; place, sans glissement.
Func StudentSit_EnqueueAll()
    ReDim $g_aStudentPendingSits[0][$SSIT_MAX]
    Local $bInstant = Anim_IsDisabled()
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentWalk_IsStanding($i) Then ContinueLoop
        Local $iPullMs = SceneMoveRules_SitPullMs(Random())
        StudentWalk_SitDown($i)
        If $bInstant Then ContinueLoop
        Local $iIdx = UBound($g_aStudentPendingSits)
        ReDim $g_aStudentPendingSits[$iIdx + 1][$SSIT_MAX]
        $g_aStudentPendingSits[$iIdx][$SSIT_STUDENT] = $i
        $g_aStudentPendingSits[$iIdx][$SSIT_ELAPSED] = 0
        $g_aStudentPendingSits[$iIdx][$SSIT_DURATION] = $iPullMs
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

; Fait avancer les glissements d'assise ; un eleve arrive a sa place (ou qui
; n'est plus assis : leve entre-temps par une autre mise en scene) quitte la
; file, et sa table repasse par son composite. Appele chaque frame en classe.
Func StudentSit_UpdatePending($fDeltaMs)
    Local $i = 0
    While $i < UBound($g_aStudentPendingSits)
        Local $iStudent = Int($g_aStudentPendingSits[$i][$SSIT_STUDENT])
        Local $fElapsed = Number($g_aStudentPendingSits[$i][$SSIT_ELAPSED]) + $fDeltaMs
        Local $bGone = ($iStudent < 0 Or $iStudent >= UBound($g_aStudents))
        If Not $bGone Then $bGone = Not $g_aStudents[$iStudent][$STUDENT_SEATED]
        If $bGone Or SceneMoveRules_SitSlideDone($fElapsed, Int($g_aStudentPendingSits[$i][$SSIT_DURATION])) Then
            StudentSit_RemovePending($i)
            ContinueLoop
        EndIf
        $g_aStudentPendingSits[$i][$SSIT_ELAPSED] = $fElapsed
        $i += 1
    WEnd
EndFunc

; Prefiltre du dispatch de decalage de table (SkillAnim_EnsureFrameMovers) : un
; glissement d'assise est-il en cours ?
Func StudentSit_IsTableMoveActive()
    Return (UBound($g_aStudentPendingSits) > 0)
EndFunc

; Decalage, en pixels ECRAN, du corps de l'eleve de cette table pendant son
; glissement d'assise (SceneMoveRules_SitSlideOffset). Vrai tant que l'eleve de
; la table est dans la file, MEME a zero : la table ne repasse pas par son
; composite en plein mouvement. Sorties par globals, comme les autres hooks.
Func StudentSit_GetTableMoveOffset($iTableIndex)
    $g_iSkillAnimMoveDx = 0
    $g_iSkillAnimMoveDy = 0
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then Return False
    Local $iOccupant = Int($g_aTables[$iTableIndex][$TABLE_OCCUPANT])
    If $iOccupant < 0 Then Return False
    For $i = 0 To UBound($g_aStudentPendingSits) - 1
        If Int($g_aStudentPendingSits[$i][$SSIT_STUDENT]) <> $iOccupant Then ContinueLoop
        Local $iWorldDx = 0, $iWorldDy = 0
        SceneMoveRules_SitSlideOffset(Number($g_aStudentPendingSits[$i][$SSIT_ELAPSED]), _
                Int($g_aStudentPendingSits[$i][$SSIT_DURATION]), $iWorldDx, $iWorldDy)
        $g_iSkillAnimMoveDx = $iWorldDx * $WORLD_RENDER_SCALE
        $g_iSkillAnimMoveDy = $iWorldDy * $WORLD_RENDER_SCALE
        Return True
    Next
    Return False
EndFunc

; Fin de l'assise : l'eleve debout reprend sa place, sans marcher.
Func StudentWalk_SitDown($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return
    If Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) <> $STUDENT_EXIT_MODE_STANDING Then Return
    StudentWalk_SeatStudent($iStudent)
    StudentWalk_RemoveWalker($iWalker)
EndFunc

; Image (0..7) de l'animation « walk » de l'eleve, -1 s'il ne marche pas (assis,
; debout, depart differe, fondu a la porte). Bras et jambes la jouent ensemble
; (US #1162) ; a l'arrivee l'animation s'arrete sur l'image 0.
Func StudentWalk_GetWalkStep($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return -1
    If Number($g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS]) > 0 Then Return -1
    If Not NavMover_IsMoving(Int($g_aStudentWalkers[$iWalker][$SWALK_MOVER])) Then Return -1
    Return WalkCadence_StudentStep(Number($g_aStudentWalkers[$iWalker][$SWALK_ANIM_MS]))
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

; ============================================================================
; Trajets
; ============================================================================

; Cree (ou recycle) le marcheur de l'eleve et le fait sortir du composite de
; sa table.
Func StudentWalk_EnsureWalker($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then
        $iWalker = UBound($g_aStudentWalkers)
        ReDim $g_aStudentWalkers[$iWalker + 1][$SWALK_MAX]
        $g_aStudentWalkers[$iWalker][$SWALK_STUDENT] = $iStudent
        WalkIndex_Set($iStudent, $iWalker)
        $g_aStudentWalkers[$iWalker][$SWALK_MOVER] = NavMover_Create(NavClass_GetStudentSpeed($iStudent), $NAV_MIN_SPEED_STUDENT)
        ; Orientation par defaut (gauche) ; le premier pas la corrige selon le
        ; sens reel. Un marcheur recible garde son orientation courante.
        $g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT] = 0
    EndIf
    $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $STUDENT_EXIT_MODE_NONE
    $g_aStudentWalkers[$iWalker][$SWALK_EXIT_FADE_MS] = 0
    $g_aStudentWalkers[$iWalker][$SWALK_STAND_ANCHOR_Y] = 0
    ; Recyclage d'un walker : le drapeau d'exclusion est rearme explicitement par
    ; StudentExclude_StartRunner apres coup ; ici on le remet a 0 par defaut.
    $g_aStudentWalkers[$iWalker][$SWALK_EXCLUDE] = 0
    $g_aStudentWalkers[$iWalker][$SWALK_TO_SEAT] = 0
    $g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS] = 0
    $g_aStudentWalkers[$iWalker][$SWALK_CHAIR_FRONT] = 0
    $g_aStudents[$iStudent][$STUDENT_SEATED] = False
    Return $iWalker
EndFunc

; Lance l'eleve vers la case ($iX, $iY) depuis sa position courante (assis, ou
; deja en marche : il est alors recible). $bToSeat : la case est son siege, il
; s'y glisse en (0.5, 0.95) et s'y rassoit a l'arrivee (selon le mode). Rend
; False hors classe : l'appelant retombe sur le placement instantane.
Func StudentWalk_GotoCell($iStudent, $iX, $iY, $iExitMode, $fMul = 1.0, $bToSeat = False)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If Not Scene_IsSchool() Then Return False

    ; Depart = position visuelle courante (siege d'origine, ou position en
    ; cours de marche si l'eleve est recible).
    Local $fFromX = 0, $fFromY = 0
    NavClass_StudentAnchorToCase(Number($g_aStudents[$iStudent][$STUDENT_WORLD_X]), Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y]), $fFromX, $fFromY)

    Local $iWalker = StudentWalk_EnsureWalker($iStudent)
    $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $iExitMode
    $g_aStudentWalkers[$iWalker][$SWALK_TO_SEAT] = ($bToSeat ? 1 : 0)
    $g_aStudentWalkers[$iWalker][$SWALK_ANIM_MS] = 0
    Local $iMover = Int($g_aStudentWalkers[$iWalker][$SWALK_MOVER])
    If $bToSeat Then
        NavMover_SetFinalInCase($iMover, $NAV_SEAT_INCASE_X, $NAV_SEAT_INCASE_Y)
    Else
        NavMover_SetFinalInCase($iMover, -1, -1)
    EndIf
    If Not NavClass_MoverGoto($iMover, $fFromX, $fFromY, $iX, $iY, $NAV_ACTOR_OTHER, $fMul) Then
        ; Pose directe (inatteignable, animations coupees) : l'arrivee est
        ; traitee au prochain pas.
        StudentWalk_WriteAnchor($iWalker)
    EndIf
    Return True
EndFunc

; Demarre (ou recible) la marche de l'eleve vers sa place logique courante
; ($STUDENT_ROW/$STUDENT_COL deja mis a jour par l'appelant) : s.seatBack(mult).
; $iDelayMs : attente avant le premier pas. Retourne False si la marche n'est
; pas possible (hors classe, grille invalide) : l'appelant retombe alors sur le
; placement instantane.
Func StudentWalk_Start($iStudent, $fMul = 1.0, $iDelayMs = 0)
    Local $iX = 0, $iY = 0
    If Not NavClass_GetStudentSeatCell($iStudent, $iX, $iY) Then Return False
    If Not StudentWalk_GotoCell($iStudent, $iX, $iY, $STUDENT_EXIT_MODE_NONE, $fMul, True) Then Return False
    If $iDelayMs > 0 Then
        Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
        If $iWalker >= 0 Then $g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS] = $iDelayMs
    EndIf
    Return True
EndFunc

; Changement de place (L_SwapTo, L_SwapTable) : s.goto(s.data.seat, 0.5), au
; plancher de sa vitesse. $iDelayMs : le second eleve d'un echange part 200 ms
; apres le premier.
Func StudentWalk_StartSwap($iStudent, $iDelayMs = 0)
    Return StudentWalk_Start($iStudent, $SMR_SWAP_MUL, $iDelayMs)
EndFunc

; Envoie l'eleve marcher jusqu'a un repere de la classe ($NAV_SPOT_*) depuis
; sa position courante : la porte (sortie, mode RUN), le tableau (US #912, mode
; STAND_ON_ARRIVAL)...
Func StudentWalk_StartWalkToSpot($iStudent, $iSpot, $iExitMode, $fMul = 1.0)
    Local $iX = 0, $iY = 0
    If Not NavClass_SpotCell($iSpot, $iX, $iY) Then Return False
    Return StudentWalk_GotoCell($iStudent, $iX, $iY, $iExitMode, $fMul)
EndFunc

; Ecrit l'ancre de l'eleve depuis la position de son mover.
Func StudentWalk_WriteAnchor($iWalker)
    Local $iStudent = Int($g_aStudentWalkers[$iWalker][$SWALK_STUDENT])
    Local $fX = 0, $fY = 0
    If Not NavMover_GetPos(Int($g_aStudentWalkers[$iWalker][$SWALK_MOVER]), $fX, $fY) Then Return
    Local $fAnchorX = 0, $fAnchorY = 0
    NavClass_CaseToStudentAnchor($fX, $fY, $fAnchorX, $fAnchorY)
    $g_aStudents[$iStudent][$STUDENT_WORLD_X] = $fAnchorX
    $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $fAnchorY
EndFunc

; Avance un marcheur de $fDeltaMs. Retourne True quand le trajet est termine et
; le marcheur a retirer (eleve rassis).
Func StudentWalk_AdvanceWalker($iWalker, $fDeltaMs)
    Local $iStudent = Int($g_aStudentWalkers[$iWalker][$SWALK_STUDENT])
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return True
    EndIf

    ; Depart differe (second eleve d'un echange) : il attend debout.
    If Number($g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS]) > 0 Then
        $g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS] = Number($g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS]) - $fDeltaMs
        If Number($g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS]) > 0 Then Return False
        $fDeltaMs = -Number($g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS])
        $g_aStudentWalkers[$iWalker][$SWALK_DELAY_MS] = 0
    EndIf

    Local $iMover = Int($g_aStudentWalkers[$iWalker][$SWALK_MOVER])
    If NavMover_IsMoving($iMover) Then
        $g_aStudentWalkers[$iWalker][$SWALK_ANIM_MS] = Number($g_aStudentWalkers[$iWalker][$SWALK_ANIM_MS]) + $fDeltaMs
        NavMover_Update($iMover, $fDeltaMs)
        StudentWalk_WriteAnchor($iWalker)
        ; Sens de marche d'apres le pas : un pas sur place garde l'orientation.
        Local $iDx = 0, $iDy = 0
        NavMover_GetDir($iMover, $iDx, $iDy)
        If $iDx - $iDy > 0 Then
            $g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT] = 1
        ElseIf $iDx - $iDy < 0 Then
            $g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT] = 0
        EndIf
        If NavMover_IsMoving($iMover) Then Return False
    EndIf

    ; Arrive.
    Local $iMode = Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE])
    ; Sortie de classe (issue #638) : arrive a la porte, l'eleve n'est pas
    ; rassis, il passe en fondu de disparition (le marcheur reste vivant le
    ; temps du fondu, gere par StudentWalk_Update).
    If $iMode = $STUDENT_EXIT_MODE_RUN Then
        $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $STUDENT_EXIT_MODE_FADING
        $g_aStudentWalkers[$iWalker][$SWALK_EXIT_FADE_MS] = 0
        ; Exclusion (US #727) : arrive devant la porte, elle s'ouvre juste
        ; avant le fondu (contrairement a la fin de cours ou elle est deja
        ; ouverte). Elle se refermera a la fin du fondu (StudentWalk_Update).
        If Int($g_aStudentWalkers[$iWalker][$SWALK_EXCLUDE]) <> 0 Then
            $g_aStudentWalkers[$iWalker][$SWALK_FACING_RIGHT] = 0 ; s.sprite.scaleX = 1
            StudentExclude_OpenDoor()
        EndIf
        Return False
    EndIf
    ; Marche vers un point de la salle (US #912, appel au tableau) : les pieds
    ; ont ete animes pendant tout le trajet, l'eleve bascule debout SUR PLACE a
    ; l'arrivee. La profondeur de tri est celle de sa position d'arrivee -- il
    ; n'est plus a cote de sa table.
    If $iMode = $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL Then
        $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $STUDENT_EXIT_MODE_STANDING
        $g_aStudentWalkers[$iWalker][$SWALK_STAND_ANCHOR_Y] = $g_aStudents[$iStudent][$STUDENT_WORLD_Y]
        Return False
    EndIf
    ; Arrivee en classe (issue #652) : reste debout a cote de sa chaise, pas de
    ; rassise automatique (cf. StudentWalk_SitBackDown).
    If $iMode = $STUDENT_EXIT_MODE_STANDING Then
        Return False
    EndIf
    StudentWalk_SeatStudent($iStudent)
    Return True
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
Func StudentWalk_StandBeside($iStudent, $iOffsetX, $iOffsetY, $bChairFront = False)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then
        Return
    EndIf
    Local $fSeatY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    $g_aStudents[$iStudent][$STUDENT_WORLD_X] = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X]) + $iOffsetX
    $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $fSeatY + $iOffsetY
    Local $iWalker = StudentWalk_EnsureWalker($iStudent)
    NavMover_Cancel(Int($g_aStudentWalkers[$iWalker][$SWALK_MOVER]))
    $g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE] = $STUDENT_EXIT_MODE_STANDING
    ; Profondeur de tri = celle de la place assise (avant $iOffsetY), pas de la
    ; position visuelle debout : garde l'eleve derriere sa propre table.
    $g_aStudentWalkers[$iWalker][$SWALK_STAND_ANCHOR_Y] = $fSeatY
    $g_aStudentWalkers[$iWalker][$SWALK_CHAIR_FRONT] = ($bChairFront ? 1 : 0)
EndFunc

; True si l'eleve se tient debout devant sa chaise (StandBeside avec
; $bChairFront, issue #1199) : sa chaise lui est dessinee, pas a sa table.
Func StudentWalk_IsStandingInFrontOfChair($iStudent)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return False
    If Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) <> $STUDENT_EXIT_MODE_STANDING Then Return False
    Return (Int($g_aStudentWalkers[$iWalker][$SWALK_CHAIR_FRONT]) = 1)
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
    ; Seul appelant : la table deplacee (« Déménageur », L_SwapTable) -- s.goto(
    ; s.data.seat, 0.5).
    If Not StudentWalk_StartSwap($iStudent) Then
        StudentWalk_SeatStudent($iStudent)
        StudentWalk_RemoveWalker($iWalker)
    EndIf
EndFunc

Func StudentWalk_RemoveWalker($iWalker)
    Local $iLast = UBound($g_aStudentWalkers) - 1
    If $iWalker < 0 Or $iWalker > $iLast Then
        Return
    EndIf
    NavMover_Free(Int($g_aStudentWalkers[$iWalker][$SWALK_MOVER]))
    ; Index eleve -> marcheur (issue #1295), avant le deplacement de la derniere
    ; ligne : les deux eleves sont encore a lire a leur place.
    WalkIndex_OnSwapRemove($iWalker, $iLast + 1, Int($g_aStudentWalkers[$iWalker][$SWALK_STUDENT]), _
            Int($g_aStudentWalkers[$iLast][$SWALK_STUDENT]))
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

    Local $fDeltaMs = NavClass_GetDeltaMs()

    ; Deplacements differes d'abord : un depart declenche ce frame est ensuite
    ; avance comme les autres marcheurs.
    StudentMove_UpdatePending($fDeltaMs)
    StudentExit_UpdatePending($fDeltaMs)
    StudentSit_UpdatePending($fDeltaMs)

    Local $i = 0
    While $i < UBound($g_aStudentWalkers)
        Switch Int($g_aStudentWalkers[$i][$SWALK_EXIT_MODE])
            Case $STUDENT_EXIT_MODE_FADING
                ; Fondu de disparition a la porte : a terme le marcheur est
                ; retire SANS rasseoir l'eleve ($STUDENT_SEATED reste False,
                ; il n'est plus dessine nulle part -> il a quitte la classe).
                $g_aStudentWalkers[$i][$SWALK_EXIT_FADE_MS] = Number($g_aStudentWalkers[$i][$SWALK_EXIT_FADE_MS]) + $fDeltaMs
                Local $bExcludeRunner = (Int($g_aStudentWalkers[$i][$SWALK_EXCLUDE]) <> 0)
                ; Sortie seule (exclusion, toilettes) : l'eleve s'efface, mais la
                ; porte reste ouverte $STUDENT_EXCLUDE_DOOR_HOLD_MS (issue #1138).
                Local $fFadeTarget = ($bExcludeRunner ? $STUDENT_EXCLUDE_DOOR_HOLD_MS : $STUDENT_EXIT_FADE_MS)
                If Number($g_aStudentWalkers[$i][$SWALK_EXIT_FADE_MS]) >= $fFadeTarget Then
                    StudentCry_Stop(Int($g_aStudentWalkers[$i][$SWALK_STUDENT]))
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
            Case Else
                If StudentWalk_AdvanceWalker($i, $fDeltaMs) Then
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
        NavMover_Free(Int($g_aStudentWalkers[$i][$SWALK_MOVER]))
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
    WalkIndex_Reset()
    ; Exclu pas encore leve (issue #1485) : il a quitte la classe, comme celui qui
    ; marche deja vers la porte.
    If $g_iStudentExcludeLeaving >= 0 And $g_iStudentExcludeLeaving < UBound($g_aStudents) Then
        $g_aStudents[$g_iStudentExcludeLeaving][$STUDENT_SEATED] = False
    EndIf
    $g_iStudentExcludeLeaving = -1
    StudentCry_Reset()
    ; Porte laissee ouverte par une sortie d'exclusion interrompue : refermee.
    StudentExclude_CloseDoor()
EndFunc

; ============================================================================
; Sortie de classe (cinematique de fin de cours, issue #638) : tous les eleves
; vont a la porte (depart echelonne aleatoire) et disparaissent en fondu de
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

; Demarre la course de l'eleve vers la porte depuis sa position courante
; (assis ou deja en marche : son marcheur est alors recible). $fMul : le
; multiplicateur de goto(Const.EXIT, mult).
Func StudentExit_StartRunner($iStudent, $fMul = 1.0)
    StudentWalk_StartWalkToSpot($iStudent, $NAV_SPOT_EXIT, $STUDENT_EXIT_MODE_RUN, $fMul)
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
    Local $fMul = SceneMoveRules_GoOutMul($iMode = $STUDENT_EXCLUDE_RUNNER_CRYING)
    StudentExit_StartRunner($iStudent, $fMul)
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker < 0 Then Return
    $g_aStudentWalkers[$iWalker][$SWALK_EXCLUDE] = $iMode
EndFunc

; Le depart de l'exclu est confie a la partition d'Exclusion en cours (issue #1485) :
; il reste a sa table jusqu'a StudentExclude_Leave. Faux hors partition (animations
; soldees) : l'appelant le fait partir aussitot.
Func StudentExclude_DeferLeave($iStudent)
    If Not SkillScore_IsExcluding($iStudent) Then Return False
    StudentExclude_FlushLeaving()
    $g_iStudentExcludeLeaving = Int($iStudent)
    Return True
EndFunc

Func StudentExclude_IsLeaving($iStudent)
    Return ($g_iStudentExcludeLeaving >= 0 And $g_iStudentExcludeLeaving = $iStudent)
EndFunc

; L'exclu se leve et marche vers la porte (s.goto(Const.EXIT, 0.8)). Hors ecole,
; aucun marcheur : il disparait.
Func StudentExclude_Leave($iStudent)
    If StudentExclude_IsLeaving($iStudent) Then $g_iStudentExcludeLeaving = -1
    StudentExclude_StartRunner($iStudent)
    If Not StudentWalk_IsWalking($iStudent) Then $g_aStudents[$iStudent][$STUDENT_SEATED] = False
EndFunc

; Partition coupee avant le depart : l'exclu sort quand meme.
Func StudentExclude_FlushLeaving()
    Local $iStudent = $g_iStudentExcludeLeaving
    $g_iStudentExcludeLeaving = -1
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Student_IsExcluded($iStudent) Then StudentExclude_Leave($iStudent)
EndFunc

; Step WAIT_CALL de la cinematique de James : l'exclu est dehors et la porte claquee.
; L'eleve qui sort aux toilettes ne retient pas James.
Func StudentExclude_IsOver()
    If $g_iStudentExcludeLeaving >= 0 Then Return False
    For $i = 0 To UBound($g_aStudentWalkers) - 1
        If Int($g_aStudentWalkers[$i][$SWALK_EXCLUDE]) = $STUDENT_EXCLUDE_RUNNER_CRYING Then Return False
    Next
    Return True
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
    Render_RefreshClassroomDoor()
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
    Render_RefreshClassroomDoor()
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

; L'eleve est-il visible dans la classe (fl_visible de l'original, issue #1483) ? Son
; interface -- points, fleches d'etat, aureole, effets d'etat -- suit cette reponse
; dans toutes ses marches (StudentVisibilityRules.au3).
Func StudentWalk_IsVisible($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    Local $bFading = False
    If $iWalker >= 0 Then $bFading = (Int($g_aStudentWalkers[$iWalker][$SWALK_EXIT_MODE]) = $STUDENT_EXIT_MODE_FADING)
    Return StudentVisibilityRules_IsVisible($g_aStudents[$iStudent][$STUDENT_SEATED], $iWalker >= 0, $bFading, _
            LateStudent_IsEntranceActor($iStudent))
EndFunc

; True si l'eleve a un marcheur hors marche normale (sortie, fondu, debout) : son
; rendu de marcheur le degrise alors s'il est vaincu. Son interface, elle, suit
; StudentWalk_IsVisible.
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
