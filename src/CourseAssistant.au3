#include-once

; Assistant de cours (issue #509) : selection/activation, surveillance de tables,
; degats/soins directs, avancement de tour. Globals/constantes
; ($g_iCourseAssistant*...) declares dans main.au3 et vus au runtime.
;
; Regles (revisions #615 et #1216, Solver de l'original) :
; - les effets "plusieurs eleves battus" (Peggy, Nuke) comptent par LOT : une
;   action de James, ou le tour des etats (Solver, methode 4790). Deux actions
;   gratuites du meme tour ne se cumulent pas ;
; - le +1 de Nuke vaut pour toutes les cibles de la prochaine action qui fait
;   des degats, comme le Twinoide : les deux forment le bonus d'action ;
; - le rang des marcheurs (Muzot, Sherlock, Tippex) boucle 1 -> 2 -> 3 -> 1 en
;   sautant les rangs sans table ;
; - la table surveillee de Dwayne est tiree parmi toutes les places de la salle,
;   meme vides, et memorisee par PLACES (rang + colonne) : le bloc de tables
;   contigues (sans allee) du siege tire. Depuis l'issue #1212, une table
;   deplacee emporte sa place.

Func CourseAssistant_ResetRuntime()
    $g_iCourseAssistantActive = -1
    $g_iCourseAssistantRow = -1
    $g_bCourseAssistantTizocUsed = False
    $g_bCourseAssistantBatchSettling = False
    ReDim $g_aCourseAssistantBatchDefeated[0]
    $g_bCourseAssistantNukeBonusPending = False
    $g_bTeacherActionWindowOpen = False
    $g_bTeacherTwinoidDamageActionActive = False
    $g_bTeacherTwinoidDamageActionUsed = False
    $g_iTeacherTwinoidUsedActions = 0
    ReDim $g_aCourseAssistantWatchedStudents[0]
EndFunc

Func CourseAssistant_HasActiveAssistant()
    Return ($g_iCourseAssistantActive >= 0)
EndFunc

Func CourseAssistant_IsActive($iAssistantIndex)
    Return (Int($g_iCourseAssistantActive) = Int($iAssistantIndex))
EndFunc

Func CourseAssistant_RowHasTable($iRow)
    For $i = 0 To UBound($g_aTables) - 1
        If Int($g_aTables[$i][$TABLE_ROW]) = Int($iRow) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Colonne de la table la plus a gauche du rang (-1 si rang vide). Sert au
; placement "au bout gauche du rang" des marcheurs (issue #615).
Func CourseAssistant_RowLeftmostTableCol($iRow)
    Local $iLeft = -1
    For $i = 0 To UBound($g_aTables) - 1
        If Int($g_aTables[$i][$TABLE_ROW]) <> Int($iRow) Then
            ContinueLoop
        EndIf
        Local $iCol = Int($g_aTables[$i][$TABLE_COL])
        If $iLeft < 0 Or $iCol < $iLeft Then
            $iLeft = $iCol
        EndIf
    Next
    Return $iLeft
EndFunc

; Premier rang (depuis 0) possedant au moins une table.
Func CourseAssistant_FirstRowWithTables()
    For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
        If CourseAssistant_RowHasTable($iRow) Then
            Return $iRow
        EndIf
    Next
    Return 0
EndFunc

; Rang suivant possedant des tables, en bouclant (1 -> 2 -> 3 -> 1...). Un rang
; sans aucune table est saute ; un rang avec tables mais sans eleve compte.
Func CourseAssistant_NextRowWithTables($iFromRow)
    Local $iRow = Int($iFromRow)
    For $iStep = 1 To $CLASSROOM_LAYOUT_ROWS
        $iRow = Mod($iRow + 1, $CLASSROOM_LAYOUT_ROWS)
        If CourseAssistant_RowHasTable($iRow) Then
            Return $iRow
        EndIf
    Next
    Return Int($iFromRow)
EndFunc

Func CourseAssistant_ActivateSelectedAssistant()
    CourseAssistant_ResetRuntime()
    If $g_iStaffRoomSelectedAssistant < 0 Then
        Return
    EndIf

    $g_iCourseAssistantActive = Int($g_iStaffRoomSelectedAssistant)
    $g_iCourseAssistantRow = CourseAssistant_FirstRowWithTables()

    If CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) Then
        CourseAssistant_SelectRandomWatchedTable()
    EndIf
EndFunc

; Tire la table surveillee de Dwayne : une place au hasard parmi TOUTES celles de
; la salle, meme vides (Solver, methode 4761 ; issue #1216) ; les places du bloc
; de tables contigues (sans allee) autour d'elle sont surveillees, celle tiree en
; premier. Stocke en paires [rang, colonne...] dans
; $g_aCourseAssistantWatchedStudents (colonne de save reutilisee, issues #615 et
; #1212).
Func CourseAssistant_SelectRandomWatchedTable()
    ReDim $g_aCourseAssistantWatchedStudents[0]
    $g_bCourseAssistantWatchedLegacy = False

    If UBound($g_aTables) <= 0 Then
        Return
    EndIf

    Local $iTable = Random(0, UBound($g_aTables) - 1, 1)
    CourseAssistant_WatchSeatBlock(Int($g_aTables[$iTable][$TABLE_ROW]), Int($g_aTables[$iTable][$TABLE_COL]))
EndFunc

; Surveille le bloc de tables contigues du siege ($iRow, $iCol), ce siege en
; premier. Une allee (absence de table) coupe le bloc, cf. issue #615.
Func CourseAssistant_WatchSeatBlock($iRow, $iCol)
    ReDim $g_aCourseAssistantWatchedStudents[2]
    $g_aCourseAssistantWatchedStudents[0] = $iRow
    $g_aCourseAssistantWatchedStudents[1] = $iCol
    Local $iLo = $iCol
    While Scene_FindTableIndex($iRow, $iLo - 1) >= 0
        $iLo -= 1
    WEnd
    Local $iHi = $iCol
    While Scene_FindTableIndex($iRow, $iHi + 1) >= 0
        $iHi += 1
    WEnd
    For $iC = $iLo To $iHi
        If $iC = $iCol Then ContinueLoop
        Local $iCount = UBound($g_aCourseAssistantWatchedStudents)
        ReDim $g_aCourseAssistantWatchedStudents[$iCount + 2]
        $g_aCourseAssistantWatchedStudents[$iCount] = $iRow
        $g_aCourseAssistantWatchedStudents[$iCount + 1] = $iC
    Next
EndFunc

; Une sauvegarde d'avant l'issue #1212 ne garde que le siege tire : son bloc est
; retrouve au premier acces, une fois la classe chargee.
Func CourseAssistant_EnsureWatchedSeats()
    If Not $g_bCourseAssistantWatchedLegacy Then Return
    $g_bCourseAssistantWatchedLegacy = False
    If UBound($g_aCourseAssistantWatchedStudents) < 2 Then Return
    CourseAssistant_WatchSeatBlock(Int($g_aCourseAssistantWatchedStudents[0]), Int($g_aCourseAssistantWatchedStudents[1]))
EndFunc

; Siege tire de la table surveillee (la ou se poste Dwayne). Retourne False si
; aucune table n'est surveillee.
Func CourseAssistant_GetWatchedSeat(ByRef $iRow, ByRef $iCol)
    CourseAssistant_EnsureWatchedSeats()
    If UBound($g_aCourseAssistantWatchedStudents) < 2 Then
        Return False
    EndIf
    $iRow = Int($g_aCourseAssistantWatchedStudents[0])
    $iCol = Int($g_aCourseAssistantWatchedStudents[1])
    Return ($iRow >= 0 And $iCol >= 0)
EndFunc

; La place ($iRow, $iCol) est-elle surveillee par Dwayne ?
Func CourseAssistant_IsSeatWatched($iRow, $iCol)
    CourseAssistant_EnsureWatchedSeats()
    For $i = 0 To UBound($g_aCourseAssistantWatchedStudents) - 2 Step 2
        If Int($g_aCourseAssistantWatchedStudents[$i]) = Int($iRow) And Int($g_aCourseAssistantWatchedStudents[$i + 1]) = Int($iCol) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; « Déménageur » (Solver, methode 4783 ; issue #1212) : une table surveillee qui
; avance emporte sa place surveillee avec elle.
Func CourseAssistant_OnTableMoved($iFromRow, $iFromCol, $iToRow, $iToCol)
    CourseAssistant_EnsureWatchedSeats()
    For $i = 0 To UBound($g_aCourseAssistantWatchedStudents) - 2 Step 2
        If Int($g_aCourseAssistantWatchedStudents[$i]) = Int($iFromRow) And Int($g_aCourseAssistantWatchedStudents[$i + 1]) = Int($iFromCol) Then
            $g_aCourseAssistantWatchedStudents[$i] = Int($iToRow)
            $g_aCourseAssistantWatchedStudents[$i + 1] = Int($iToCol)
            Return
        EndIf
    Next
EndFunc

; L'eleve est-il assis a une place surveillee par Dwayne ?
Func CourseAssistant_IsStudentInWatchedTable($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    Return CourseAssistant_IsSeatWatched(Int($g_aStudents[$iStudent][$STUDENT_ROW]), Int($g_aStudents[$iStudent][$STUDENT_COL]))
EndFunc

Func CourseAssistant_IsStudentInCurrentRow($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $g_iCourseAssistantRow < 0 Then
        Return False
    EndIf
    Return (Int($g_aStudents[$iStudent][$STUDENT_ROW]) = Int($g_iCourseAssistantRow))
EndFunc

Func CourseAssistant_OnTurnAdvance($iTurnDelta)
    If Not Scene_IsSchool() Or Not CourseAssistant_HasActiveAssistant() Then
        Return
    EndIf

    ; Les eleves battus par le tour des etats forment un lot, solde a
    ; l'accalmie des animations qui suivent (CourseAssistant_UpdateTurnSettlement).
    $g_bCourseAssistantBatchSettling = True

    For $iStep = 1 To Int($iTurnDelta)
        Switch Int($g_iCourseAssistantActive)
            Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
                $g_iCourseAssistantRow = CourseAssistant_NextRowWithTables($g_iCourseAssistantRow)

                If CourseAssistant_IsActive($COURSE_ASSISTANT_MUZOT) Then
                    CourseAssistant_HandleMuzotArrival()
                EndIf
        EndSwitch
    Next
EndFunc

; Mme Muzot arrive sur un rang (Solver, methode 4791 ; issue #1216) : un eleve
; PRESENT du rang (ni sorti ni au coin, un endormi compte) qui porte un etat
; negatif est tire au hasard, et perd un seul etat : le negatif le plus recent,
; jamais un critique.
Func CourseAssistant_HandleMuzotArrival()
    Local $aCandidates[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not Skills_IsStudentPresent($i) Then
            ContinueLoop
        EndIf
        If Not CourseAssistant_IsStudentInCurrentRow($i) Then
            ContinueLoop
        EndIf
        Local $aEtats = State_GetStudentEtatsInOrder($i)
        Local $aTypes[UBound($aEtats)]
        For $e = 0 To UBound($aEtats) - 1
            $aTypes[$e] = State_GetDefinitionType($aEtats[$e])
        Next
        If Not CourseAssistantRules_HasNegativeState($aTypes) Then
            ContinueLoop
        EndIf
        ReDim $aCandidates[UBound($aCandidates) + 1]
        $aCandidates[UBound($aCandidates) - 1] = $i
    Next
    If UBound($aCandidates) = 0 Then
        Return
    EndIf

    Local $iStudent = $aCandidates[Random(0, UBound($aCandidates) - 1, 1)]
    ; L_TriggerHelper(Director) de l'original (issue #1138), puis le retrait.
    Local $aTouched[1] = [$iStudent]
    GameFeedback_Enqueue(SceneScoreBook_DirectorTriggered($aTouched))
    State_RemoveRecentNegativeStates($iStudent, 1)
EndFunc

Func CourseAssistant_BeginTeacherAction()
    $g_bTeacherActionWindowOpen = Scene_IsSchool()
    $g_bTeacherTwinoidDamageActionActive = (Scene_IsSchool() And $g_tScene[$SCENE_PROF_GLOW_ACTIVE])
    $g_bTeacherTwinoidDamageActionUsed = False
EndFunc

; Part Twinoide du bonus d'action (+2 sur la 1ere action servie, +1 ensuite ; 0
; si aucun twinoide arme).
Func CourseAssistant_GetActiveTwinoidPart()
    If Not $g_bTeacherTwinoidDamageActionActive Then
        Return 0
    EndIf
    Return ($g_iTeacherTwinoidUsedActions = 0 ? 2 : 1)
EndFunc

; Part Nuke du bonus d'action : +1 tant que le bonus est arme.
Func CourseAssistant_GetActiveNukePart()
    If Not $g_bTeacherActionWindowOpen Or Not $g_bCourseAssistantNukeBonusPending Then
        Return 0
    EndIf
    If Not CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) Then
        Return 0
    EndIf
    Return 1
EndFunc

; Bonus de degats de l'action courante (`}j0` de l'original : Twinoide + Nuke,
; Teacher methode 4904) : il s'ajoute a CHAQUE cible de l'action. Capture a
; l'enfilage d'une attaque multi-cibles sequencee pour le rejouer sur les cibles
; differees (#636).
Func CourseAssistant_GetActiveActionBonus()
    Return CourseAssistant_GetActiveTwinoidPart() + CourseAssistant_GetActiveNukePart()
EndFunc

; Marque l'action courante comme ayant porte des degats avec le bonus d'action,
; pour que CourseAssistant_EndTeacherAction le consomme. A appeler A L'ENFILAGE
; d'une attaque sequencee (#974) : depuis l'US #972 plus aucun degat ne tombe
; dans la fenetre synchrone, donc l'armement fait par
; CourseAssistant_ModifyDirectDamageToStudent n'arrivait jamais a temps. Les
; textes flottants sont annonces une seule fois par action.
Func CourseAssistant_MarkActionBonusUsed()
    If $g_bTeacherTwinoidDamageActionUsed Then
        Return
    EndIf
    Local $iTwinoid = CourseAssistant_GetActiveTwinoidPart()
    Local $iNuke = CourseAssistant_GetActiveNukePart()
    If $iTwinoid + $iNuke <= 0 Then
        Return
    EndIf
    $g_bTeacherTwinoidDamageActionUsed = True
    If $iTwinoid > 0 Then
        Teacher_ShowFloatingText("TWINOIDE +" & $iTwinoid, $COLOR_FLOAT_YELLOW)
    EndIf
    If $iNuke > 0 Then
        Teacher_ShowFloatingText("NUKE +" & $iNuke, $COLOR_FLOAT_PEACH)
    EndIf
EndFunc

; Arme/desarme le bonus d'action capture le temps de resoudre une cible
; sequencee, hors de la fenetre synchrone de l'action (#636). Consomme par
; CourseAssistant_ModifyDirectDamageToStudent.
Func CourseAssistant_BeginSequencedTwinoid($iBonus)
    $g_iTeacherTwinoidSequencedBonus = Int($iBonus)
EndFunc

Func CourseAssistant_EndSequencedTwinoid()
    $g_iTeacherTwinoidSequencedBonus = 0
EndFunc

; Fin d'une action de James. Si le bonus d'action a servi
; ($g_bTeacherTwinoidDamageActionUsed), il est consomme (resetSuperAttack,
; Teacher methodes 4915 et 4882) : le Twinoide decompte une action, le +1 de
; Nuke tombe. Les eleves battus par l'action forment un lot, solde a l'accalmie
; de ses animations (Solver, methode 4790 ; issue #1216).
Func CourseAssistant_EndTeacherAction($bActionApplied)
    If $g_bTeacherTwinoidDamageActionUsed And $bActionApplied Then
        If $g_bTeacherTwinoidDamageActionActive Then
            ; twinoid_upgrade : le twinoide sert 1 + niveau actions damageantes
            ; (+2 puis +1) avant d'etre consomme.
            $g_iTeacherTwinoidUsedActions += 1
            Local $iTwinoidMaxActions = 1 + SkillChoice_GetPassiveTotal("twinoid_upgrade")
            If $g_iTeacherTwinoidUsedActions >= $iTwinoidMaxActions Then
                $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = False
                $g_iTeacherTwinoidUsedActions = 0
            EndIf
        EndIf
        $g_bCourseAssistantNukeBonusPending = False
    EndIf
    $g_bTeacherActionWindowOpen = False
    $g_bTeacherTwinoidDamageActionActive = False
    $g_bTeacherTwinoidDamageActionUsed = False
    If Scene_IsSchool() Then
        $g_bCourseAssistantBatchSettling = True
    EndIf
EndFunc

; Solde le lot d'eleves battus (Solver, methode 4790 ; issue #1216) : plus d'un
; eleve battu, Peggy dit sa replique et James gagne X XP (X = eleves battus du
; lot ; le +1 de base par eleve est deja accorde par StudentLogic, le total fait
; bien "2 points au lieu d'un par eleve") ; M. Nuke dit la sienne et arme son +1
; s'il ne l'est pas deja. Le lot repart a zero dans tous les cas.
Func CourseAssistant_SettleDefeatBatch()
    $g_bCourseAssistantBatchSettling = False
    Local $aDefeated = $g_aCourseAssistantBatchDefeated
    ReDim $g_aCourseAssistantBatchDefeated[0]
    If Not CourseAssistantRules_IsBatchTriggered(UBound($aDefeated)) Then
        Return
    EndIf
    If CourseAssistant_IsActive($COURSE_ASSISTANT_PEGGY) Then
        ; L_TriggerHelper(Peggy) de l'original (issue #1138), puis l'XP gagnee.
        GameFeedback_Enqueue(SceneScoreBook_PeggyTriggered($aDefeated))
        Teacher_AddExperience(UBound($aDefeated))
    ElseIf CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) Then
        ; L_TriggerHelper(Skeleton) de l'original : Duke chez lui, Nuke ici
        ; (issue #1138).
        GameFeedback_Enqueue(SceneScoreBook_DukeTriggered())
        $g_bCourseAssistantNukeBonusPending = True
    EndIf
EndFunc

; Juste avant une avancee de tour : le lot de l'action precedente est clos (le
; tour n'avance qu'une fois ses animations finies), le tour des etats ouvre le
; sien.
Func CourseAssistant_BeforeTurnAdvance()
    If Not Scene_IsSchool() Or Not CourseAssistant_HasActiveAssistant() Then
        Return
    EndIf
    CourseAssistant_SettleDefeatBatch()
EndFunc

Func CourseAssistant_RegisterStudentDefeat($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    ; Effets "plusieurs eleves battus en meme temps" : compte dans le lot,
    ; solde par CourseAssistant_SettleDefeatBatch.
    Local $iDefeated = UBound($g_aCourseAssistantBatchDefeated)
    ReDim $g_aCourseAssistantBatchDefeated[$iDefeated + 1]
    $g_aCourseAssistantBatchDefeated[$iDefeated] = $iStudent

    If CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) And CourseAssistant_IsStudentInWatchedTable($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 1)
    EndIf
    If CourseAssistant_IsActive($COURSE_ASSISTANT_SHERLOCK) And CourseAssistant_IsStudentInCurrentRow($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 0.5)
    EndIf
EndFunc

; Cloture asynchrone du lot (issues #615 et #1216) : les defaites d'une action
; (ou du tour des etats) arrivent PENDANT les animations sequencees qui la
; suivent. La vraie fin du lot est donc l'accalmie de ces animations : c'est la
; que Peggy et Nuke se declenchent et que le lot repart a zero. Couvre aussi la
; fin de cours (tous les eleves battus) : bonus juste avant le bilan.
; Appele chaque frame en classe, AVANT le declenchement de la fin de mission
; en attente (Game_Update).
Func CourseAssistant_UpdateTurnSettlement()
    If Not $g_bCourseAssistantBatchSettling Then
        Return
    EndIf
    ; Meme condition d'accalmie que la fin de mission en attente (Game_Update).
    If UBound($g_aStudentLossIcons) > 0 Or UBound($g_aStudentPendingDefeatBoredomClears) > 0 Or UBound($g_aPendingSequencedAttacks) > 0 Then
        Return
    EndIf
    CourseAssistant_SettleDefeatBatch()
EndFunc

; Particules decoratives de la place surveillee par Dwayne (issue #642) : tant
; que Dwayne est actif et qu'un siege est surveille, chaque table d'une place
; surveillee (cf. CourseAssistant_IsSeatWatched) emet en continu de fines particules
; montantes, emises au centre MONDE de chaque table (positions fixes a la scene,
; converties a l'ecran au rendu -> suivent la camera). Appele chaque frame en
; classe (Game_Update).
Func CourseAssistant_UpdateDwayneSeatParticles()
    ; Emission seulement une fois Dwayne arrive a son poste, derriere le(s)
    ; eleve(s) surveille(s) (issue #642) : rien pendant son arrivee/attente.
    If Not Scene_IsSchool() Or Not CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) _
            Or Not AssistVisual_IsDwayneAtPost() Then
        $g_hDwayneSeatParticleTimer = 0
        Return
    EndIf

    Local $iRow = -1
    Local $iCol = -1
    If Not CourseAssistant_GetWatchedSeat($iRow, $iCol) Then
        Return
    EndIf

    ; Cadence : une salve (une particule par table) par intervalle.
    If $g_hDwayneSeatParticleTimer <> 0 And TimerDiff($g_hDwayneSeatParticleTimer) < $DWAYNE_SEAT_PARTICLE_SPAWN_INTERVAL_MS Then
        Return
    EndIf
    $g_hDwayneSeatParticleTimer = TimerInit()

    Local $iTableAsset = Render_GetClassroomTableAsset()
    Local $iHalfW = Int(Render_GetAssetWidth($iTableAsset) / 2)
    Local $iHalfH = Int(Render_GetAssetHeight($iTableAsset) / 2)

    ; Une salve par place surveillee (meme liste que CourseAssistant_IsSeatWatched).
    For $iSeat = 0 To UBound($g_aCourseAssistantWatchedStudents) - 2 Step 2
        Local $iTable = Scene_FindTableIndex(Int($g_aCourseAssistantWatchedStudents[$iSeat]), Int($g_aCourseAssistantWatchedStudents[$iSeat + 1]))
        If $iTable < 0 Then
            ContinueLoop
        EndIf
        Local $iCenterWorldX = Scene_GetTableWorldX($iTable) + $iHalfW
        Local $iCenterWorldY = Scene_GetTableWorldY($iTable) + $iHalfH
        Particles_SpawnDwayneSeatGlow($iCenterWorldX, $iCenterWorldY)
    Next
EndFunc

Func CourseAssistant_ModifyDirectDamageToStudent($iStudent, $iDamage)
    $iDamage = Int($iDamage)
    If $iDamage <= 0 Then
        Return 0
    EndIf
    If Not Scene_IsSchool() Then
        Return $iDamage
    EndIf
    ; Coup sans bonus (« Explications », issue #1212) : ni Twinoide ni Nuke.
    If $g_bSkillsDamageWithoutBonus Then
        Return $iDamage
    EndIf

    If $g_bTeacherActionWindowOpen Then
        ; Coup dans la fenetre synchrone : le bonus d'action (Twinoide + Nuke)
        ; s'ajoute a chaque cible ; il est consomme a la fin de l'action.
        Local $iActionBonus = CourseAssistant_GetActiveActionBonus()
        If $iActionBonus > 0 Then
            CourseAssistant_MarkActionBonusUsed()
            $iDamage += $iActionBonus
        EndIf
    ElseIf $g_iTeacherTwinoidSequencedBonus > 0 Then
        ; Cible d'une attaque multi-cibles resolue en differe (#636) : le bonus
        ; de l'action a ete capture a l'enfilage et est reapplique ici, hors de
        ; la fenetre synchrone. L'annonce et la consommation ont eu lieu a
        ; l'enfilage (CourseAssistant_MarkActionBonusUsed) : ici on ne fait
        ; qu'ajouter les points de degat.
        $iDamage += $g_iTeacherTwinoidSequencedBonus
    EndIf

    Return $iDamage
EndFunc

; Bonus de chance de critique de James sur cet eleve (issue #1197) : Tippex en
; ajoute aux eleves du rang ou il se trouve. Il n'ajoute pas de degats : le coup
; reste un critique ordinaire, tire par le jet unique de HitRules.au3.
Func CourseAssistant_GetCritBonusForStudent($iStudent)
    If Not Scene_IsSchool() Then Return 0
    If Not CourseAssistant_IsActive($COURSE_ASSISTANT_TIPPEX) Then Return 0
    If Not CourseAssistant_IsStudentInCurrentRow($iStudent) Then Return 0
    Return $COURSE_ASSISTANT_TIPPEX_CRIT_BONUS
EndFunc
