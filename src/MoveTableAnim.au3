#include-once

; Skill chouchou « Déménageur » (skill 63, US #775, issue #1212) : la table
; visee, occupee ou non, avance d'un rang vers le tableau, avec sa chaise et son
; occupant. Le rang de devant doit porter des tables et la case
; visee doit etre libre (MoveTableAnim_CanMoveTable ; message _Err_CantMoveTable,
; cf. Skills_UseSelectedHudActionSkillOnSeat).
;
; Sequence, en machine a etats avancee par frame (et non par une
; TeacherCutscene : la mise en scene generique du skill -- SkillCast -- en fait
; deja tourner une au moment ou l'effet est applique) :
;   1. SAUT   : l'eleve se detache du composite de sa table (mode STANDING) et
;               fait un petit saut en arriere, de ($MOVE_TABLE_HOP_X/_Y) px
;               monde (l'axe des rangees vers le fond de la classe) ; la chaise
;               disparait des cette etape ;
;   2. GLISSE : la table avance d'un rang en ease-out, sur le son de chaise
;               trainee. Le deplacement LOGIQUE (rangee de la table et de son
;               occupant) est applique des le debut de la glisse : la table
;               porte ensuite le decalage visuel restant, qui decroit vers 0 ;
;   3. ASSISE : la chaise reapparait a la nouvelle place et l'eleve marche tout
;               droit s'y rasseoir (StudentWalk_SitBackDown).
;
; Le decalage visuel est injecte dans le cache de layout des tables
; (Scene_EnsureTableLayoutCache, marque sale a chaque frame de la glisse) :
; position monde, profondeur et ordre de tri restent ainsi coherents sans cas
; particulier cote rendu. Seul le rendu de la table en mouvement est special :
; elle est dessinee en direct, sans sa chaise (cf. Render_DrawTableGroup).

;--- Constantes -------------------------------------------------------------

; L_SwapTable de l'original (Manager.hx l. 5838, issue #1138) : l'eleve se leve
; sur place (s.canSit = false), la table glisse en 1800 ms (courbe TBurnIn de
; table.pull) sur le son de chaise trainee, drop01 tombe a 1800 ms et l'eleve
; reprend sa place a 2000 ms. L'eleve ne saute plus : le « saut » se fait en
; 0 ms, sans deplacement.
Global Const $MOVE_TABLE_HOP_X = 0
Global Const $MOVE_TABLE_HOP_Y = 0
Global Const $MOVE_TABLE_HOP_RISE = 0
Global Const $MOVE_TABLE_HOP_MS = 0

Global Const $MOVE_TABLE_DRAG_SFX = $SCS_SFX_CHAIR_DRAG

Global Enum _
        $MOVE_TABLE_PHASE_IDLE = 0, _
        $MOVE_TABLE_PHASE_HOP, _
        $MOVE_TABLE_PHASE_SLIDE, _
        $MOVE_TABLE_PHASE_SIT

;--- Etat -------------------------------------------------------------------

Global $g_iMoveTablePhase = $MOVE_TABLE_PHASE_IDLE
Global $g_iMoveTableIndex = -1
Global $g_iMoveTableStudent = -1
Global $g_fMoveTablePhaseMs = 0
; Place assise de depart de l'eleve : origine de la parabole du saut.
Global $g_fMoveTableSeatX = 0
Global $g_fMoveTableSeatY = 0
; Decalage visuel de depart de la glisse : ecart entre l'ancienne place de la
; table et la nouvelle (le deplacement logique etant deja applique).
Global $g_fMoveTableFromOffsetX = 0
Global $g_fMoveTableFromOffsetY = 0
; drop01 deja joue pour cette glisse.
Global $g_bMoveTableDropped = False

;--- API --------------------------------------------------------------------

Func MoveTableAnim_IsActive()
    Return ($g_iMoveTablePhase <> $MOVE_TABLE_PHASE_IDLE)
EndFunc

; La table peut-elle avancer d'un rang (Solver, methode 4783 ; issue #1212) ?
;   - le rang suivant vers le tableau doit porter des tables : une table du 1er
;     rang, ou devant laquelle aucun rang ne porte de table, ne bouge pas ;
;   - la case visee doit etre libre de toute table ;
;   - un eleve assis dessus doit etre actif -- sauf s'il n'est pas ciblable
;     (invisible, sorti) : la table part alors avec lui.
Func MoveTableAnim_CanMoveTable($iTable)
    If $iTable < 0 Or $iTable >= UBound($g_aTables) Then
        Return False
    EndIf

    Local $iRow = Int($g_aTables[$iTable][$TABLE_ROW])
    Local $iCol = Int($g_aTables[$iTable][$TABLE_COL])
    If Not MoveTableAnim_RowHasTables($iRow - 1) Then
        Return False
    EndIf
    If Scene_FindTableIndex($iRow - 1, $iCol) >= 0 Then
        Return False
    EndIf

    Local $iOccupant = Int($g_aTables[$iTable][$TABLE_OCCUPANT])
    If $iOccupant >= 0 And $iOccupant < UBound($g_aStudents) Then
        If Skills_IsStudentTargetable($iOccupant) And Not StudentAttacks_IsActive($iOccupant, True) Then
            Return False
        EndIf
    EndIf
    Return True
EndFunc

; Le rang $iRow porte-t-il au moins une table (`lines` de l'original) ?
Func MoveTableAnim_RowHasTables($iRow)
    If $iRow < 0 Then
        Return False
    EndIf
    For $i = 0 To UBound($g_aTables) - 1
        If Int($g_aTables[$i][$TABLE_ROW]) = Int($iRow) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Predicat pur : le deplacement est-il possible tout de suite ? Teste avant de
; lancer la mise en scene : un echec ne doit rien consommer.
Func MoveTableAnim_CanStart($iTable)
    If Not Scene_IsSchool() Then
        Return False
    EndIf
    If MoveTableAnim_IsActive() Then
        Return False
    EndIf
    Return MoveTableAnim_CanMoveTable($iTable)
EndFunc

; Demarre la sequence. Retourne False si le deplacement est impossible (l'effet
; du skill echoue alors sans rien consommer) ou si une sequence tourne deja.
; Seul un eleve assis et present se leve pendant la glisse ; une table vide, ou
; dont l'eleve est sorti, glisse seule.
Func MoveTableAnim_TryStart($iTable)
    If Not MoveTableAnim_CanStart($iTable) Then
        Return False
    EndIf

    Local $iStudent = Int($g_aTables[$iTable][$TABLE_OCCUPANT])
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        $iStudent = -1
    ElseIf Not State_IsStudentActive($iStudent) Then
        $iStudent = -1
    EndIf

    $g_iMoveTableIndex = $iTable
    $g_iMoveTableStudent = $iStudent
    $g_iMoveTablePhase = $MOVE_TABLE_PHASE_HOP
    $g_fMoveTablePhaseMs = 0
    If $iStudent >= 0 Then
        MoveTableAnim_BeginHop($iStudent)
    EndIf
    Return True
EndFunc

; True tant que la table est « en mouvement » : elle est alors dessinee en
; direct et SANS sa chaise (elle disparait au saut de l'eleve et reapparait a
; la nouvelle place, une fois la glisse finie).
Func MoveTableAnim_IsMovingTable($iTableIndex)
    If Not MoveTableAnim_IsActive() Then
        Return False
    EndIf
    If $g_iMoveTablePhase = $MOVE_TABLE_PHASE_SIT Then
        Return False
    EndIf
    Return ($iTableIndex >= 0 And $iTableIndex = $g_iMoveTableIndex)
EndFunc

;--- Etapes -----------------------------------------------------------------

; Detache l'eleve du composite de sa table (mode STANDING : aucun trajet anime,
; aucune rassise automatique, pieds masques) pour pouvoir piloter sa position
; monde le temps du saut.
Func MoveTableAnim_BeginHop($iStudent)
    ; Eleve encore en marche (deplacement anime pas tout a fait solde) : on le
    ; rassoit d'abord, sinon StudentWalk_StandBeside ne detacherait rien et son
    ; marcheur lutterait contre la parabole.
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then
        StudentWalk_SeatStudent($iStudent)
    EndIf

    $g_fMoveTableSeatX = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    $g_fMoveTableSeatY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    StudentWalk_StandBeside($iStudent, 0, 0)

    ; Profondeur de tri : l'eleve reste DERRIERE sa propre table (il saute
    ; derriere sa chaise), la ou le mode STANDING le place devant par defaut
    ; (arrivee en classe, issue #707). On compense l'ecart entre les deux
    ; offsets de profondeur pour retomber sur celui d'un marcheur normal.
    Local $iWalker = StudentWalk_FindWalkerIndex($iStudent)
    If $iWalker >= 0 Then
        $g_aStudentWalkers[$iWalker][$SWALK_STAND_ANCHOR_Y] = _
                $g_fMoveTableSeatY - ($STUDENT_WALK_STANDING_DEPTH_OFFSET - $STUDENT_WALK_DEPTH_OFFSET)
    EndIf
EndFunc

; Petit saut en arriere : parabole (pic a -RISE au milieu) sur un deplacement
; horizontal lineaire, arrivee a ($MOVE_TABLE_HOP_X, $MOVE_TABLE_HOP_Y) du
; siege. Meme patron que le saut du skill Exclusion (US #727).
Func MoveTableAnim_UpdateHop()
    Local $iStudent = $g_iMoveTableStudent
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        MoveTableAnim_BeginSlide()
        Return
    EndIf

    Local $fProgress = 1
    If $MOVE_TABLE_HOP_MS > 0 Then $fProgress = $g_fMoveTablePhaseMs / $MOVE_TABLE_HOP_MS
    If $fProgress > 1 Then
        $fProgress = 1
    EndIf

    Local $fArc = 1 - ((2 * $fProgress) - 1) * ((2 * $fProgress) - 1)
    $g_aStudents[$iStudent][$STUDENT_WORLD_X] = $g_fMoveTableSeatX + ($MOVE_TABLE_HOP_X * $fProgress)
    $g_aStudents[$iStudent][$STUDENT_WORLD_Y] = $g_fMoveTableSeatY _
            - ($MOVE_TABLE_HOP_RISE * $fArc) + ($MOVE_TABLE_HOP_Y * $fProgress)

    If $fProgress >= 1 Then
        MoveTableAnim_BeginSlide()
    EndIf
EndFunc

; Applique le deplacement logique puis arme le decalage visuel de la glisse.
Func MoveTableAnim_BeginSlide()
    Local $iTable = $g_iMoveTableIndex

    ; Position monde AVANT le deplacement : le decalage de depart est l'ecart
    ; avec la nouvelle place (une rangee vers le tableau).
    Local $fFromX = Scene_GetTableWorldX($iTable)
    Local $fFromY = Scene_GetTableWorldY($iTable)
    If Not Scene_MoveTableForward($iTable) Then
        MoveTableAnim_Reset()
        Return
    EndIf
    $g_fMoveTableFromOffsetX = $fFromX - Scene_GetTableWorldX($iTable)
    $g_fMoveTableFromOffsetY = $fFromY - Scene_GetTableWorldY($iTable)

    MoveTableAnim_SetTableOffset($iTable, $g_fMoveTableFromOffsetX, $g_fMoveTableFromOffsetY)
    Sound_PlaySfx($MOVE_TABLE_DRAG_SFX)

    $g_iMoveTablePhase = $MOVE_TABLE_PHASE_SLIDE
    $g_fMoveTablePhaseMs = 0
    $g_bMoveTableDropped = False
EndFunc

Func MoveTableAnim_UpdateSlide()
    ; table.pull(0, 2, 1800) : courbe TBurnIn, depart franc, arrivee amortie.
    Local $fRemaining = 1 - SceneScoreRules_TableSlideRatio($g_fMoveTablePhaseMs)
    MoveTableAnim_SetTableOffset($g_iMoveTableIndex, _
            $g_fMoveTableFromOffsetX * $fRemaining, $g_fMoveTableFromOffsetY * $fRemaining)

    ; 1800 >> SBANK.drop01().play() : la table se pose.
    If Not $g_bMoveTableDropped And $g_fMoveTablePhaseMs >= $SCS_TABLE_SLIDE_MS Then
        $g_bMoveTableDropped = True
        Sound_PlaySfxEx($SCS_SFX_DROP_01)
    EndIf
    ; 2000 ; _finalize() : l'eleve reprend sa place.
    If $g_fMoveTablePhaseMs < $SCS_TABLE_SETTLE_MS Then
        Return
    EndIf

    ; Table arrivee : la chaise reapparait a sa nouvelle place (la table n'est
    ; plus « en mouvement ») et l'eleve marche tout droit s'y rasseoir. Une table
    ; vide a fini.
    MoveTableAnim_ClearTableOffsets()
    If $g_iMoveTableStudent < 0 Then
        MoveTableAnim_Reset()
        Return
    EndIf
    $g_iMoveTablePhase = $MOVE_TABLE_PHASE_SIT
    $g_fMoveTablePhaseMs = 0
    StudentWalk_SitBackDown($g_iMoveTableStudent)
EndFunc

;--- Mise a jour ------------------------------------------------------------

Func MoveTableAnim_Update()
    If Not MoveTableAnim_IsActive() Then
        Return
    EndIf

    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $fDeltaMs < 0 Then
        $fDeltaMs = 0
    EndIf
    $g_fMoveTablePhaseMs += $fDeltaMs

    Switch $g_iMoveTablePhase
        Case $MOVE_TABLE_PHASE_HOP
            MoveTableAnim_UpdateHop()

        Case $MOVE_TABLE_PHASE_SLIDE
            MoveTableAnim_UpdateSlide()

        Case $MOVE_TABLE_PHASE_SIT
            ; Fin de sequence quand le marcheur de l'eleve a disparu : il est
            ; rassis a sa nouvelle place.
            If Not StudentWalk_IsWalking($g_iMoveTableStudent) Then
                MoveTableAnim_Reset()
            EndIf
    EndSwitch
EndFunc

; Solde immediatement la sequence (sauvegarde, changement de scene, fin de
; cours) : le deplacement logique est applique s'il ne l'etait pas encore, la
; table reprend sa place exacte et l'eleve est rassis par l'appelant
; (StudentWalk_FinishAll rassoit tous les marcheurs restants).
Func MoveTableAnim_FinishNow()
    If Not MoveTableAnim_IsActive() Then
        Return
    EndIf
    If $g_iMoveTablePhase = $MOVE_TABLE_PHASE_HOP Then
        Scene_MoveTableForward($g_iMoveTableIndex)
    EndIf
    MoveTableAnim_ClearTableOffsets()
    MoveTableAnim_Reset()
EndFunc

Func MoveTableAnim_Reset()
    $g_iMoveTablePhase = $MOVE_TABLE_PHASE_IDLE
    $g_iMoveTableIndex = -1
    $g_iMoveTableStudent = -1
    $g_fMoveTablePhaseMs = 0
    $g_fMoveTableFromOffsetX = 0
    $g_fMoveTableFromOffsetY = 0
EndFunc

;--- Decalage visuel des tables ---------------------------------------------

Func MoveTableAnim_SetTableOffset($iTableIndex, $fOffsetX, $fOffsetY)
    Local $iCount = UBound($g_aTables)
    If UBound($g_aTableAnimOffsetX) <> $iCount Then
        ReDim $g_aTableAnimOffsetX[$iCount]
        ReDim $g_aTableAnimOffsetY[$iCount]
        For $i = 0 To $iCount - 1
            $g_aTableAnimOffsetX[$i] = 0
            $g_aTableAnimOffsetY[$i] = 0
        Next
    EndIf
    If $iTableIndex < 0 Or $iTableIndex >= $iCount Then
        Return
    EndIf

    $g_aTableAnimOffsetX[$iTableIndex] = $fOffsetX
    $g_aTableAnimOffsetY[$iTableIndex] = $fOffsetY
    ; Le cache de layout integre le decalage : il doit etre refait tant que la
    ; table glisse (position monde, profondeur, ordre de tri).
    $g_bTableCacheDirty = True
EndFunc

; Tableaux vides hors animation : Scene_EnsureTableLayoutCache saute alors
; entierement la prise en compte des decalages.
Func MoveTableAnim_ClearTableOffsets()
    If UBound($g_aTableAnimOffsetX) = 0 Then
        Return
    EndIf
    ReDim $g_aTableAnimOffsetX[0]
    ReDim $g_aTableAnimOffsetY[0]
    $g_bTableCacheDirty = True
EndFunc
