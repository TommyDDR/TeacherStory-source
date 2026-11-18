#include-once

; Assistant de cours (issue #509) : selection/activation, surveillance de tables,
; degats/soins directs, avancement de tour. Globals/constantes
; ($g_iCourseAssistant*...) declares dans main.au3 et vus au runtime.
;
; Revision #615 :
; - les effets "plusieurs eleves battus" (Peggy, Nuke) comptent par TOUR et non
;   plus par action ;
; - le rang des marcheurs (Muzot, Sherlock, Tippex) boucle 1 -> 2 -> 3 -> 1 en
;   sautant les rangs sans table ;
; - la table surveillee de Dwayne est memorisee par PLACES (rang + colonne) : le
;   bloc de tables contigues (sans allee) du siege tire. Depuis l'issue #1212,
;   une table deplacee emporte sa place.

Func CourseAssistant_ResetRuntime()
    $g_iCourseAssistantActive = -1
    $g_iCourseAssistantRow = -1
    $g_bCourseAssistantTizocUsed = False
    $g_iCourseAssistantTurnDefeats = 0
    $g_bCourseAssistantTurnSettling = False
    $g_bCourseAssistantPeggyPending = False
    $g_iCourseAssistantPeggyDefeats = 0
    ReDim $g_aCourseAssistantTurnDefeated[0]
    ReDim $g_aCourseAssistantPeggyDefeated[0]
    $g_bCourseAssistantNukeBonusPending = False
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

; Tire la table surveillee de Dwayne : un eleve actif au hasard ; les places du
; bloc de tables contigues (sans allee) autour de son siege sont surveillees,
; celle du siege tire en premier. Stocke en paires [rang, colonne...] dans
; $g_aCourseAssistantWatchedStudents (colonne de save reutilisee, issues #615 et
; #1212).
Func CourseAssistant_SelectRandomWatchedTable()
    ReDim $g_aCourseAssistantWatchedStudents[0]
    $g_bCourseAssistantWatchedLegacy = False

    Local $aEligibleStudents[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf
        ReDim $aEligibleStudents[UBound($aEligibleStudents) + 1]
        $aEligibleStudents[UBound($aEligibleStudents) - 1] = $i
    Next

    If UBound($aEligibleStudents) <= 0 Then
        Return
    EndIf

    Local $iAnchorStudent = $aEligibleStudents[Random(0, UBound($aEligibleStudents) - 1, 1)]
    CourseAssistant_WatchSeatBlock(Int($g_aStudents[$iAnchorStudent][$STUDENT_ROW]), Int($g_aStudents[$iAnchorStudent][$STUDENT_COL]))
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

    For $iStep = 1 To Int($iTurnDelta)
        ; Le tour avance des la fin de l'action (Skills_FinalizeAppliedSkill),
        ; AVANT les pertes de vie sequencees (#609) : la cloture du tour
        ; (bonus Peggy + remise a zero du compteur de vaincus) est differee a
        ; l'accalmie des animations, cf. CourseAssistant_UpdateTurnSettlement.
        $g_bCourseAssistantTurnSettling = True

        Switch Int($g_iCourseAssistantActive)
            Case $COURSE_ASSISTANT_MUZOT, $COURSE_ASSISTANT_SHERLOCK, $COURSE_ASSISTANT_TIPPEX
                $g_iCourseAssistantRow = CourseAssistant_NextRowWithTables($g_iCourseAssistantRow)

                If CourseAssistant_IsActive($COURSE_ASSISTANT_MUZOT) Then
                    CourseAssistant_HandleMuzotArrival()
                EndIf
        EndSwitch
    Next
EndFunc

Func CourseAssistant_HandleMuzotArrival()
    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf
        If Not CourseAssistant_IsStudentInCurrentRow($i) Then
            ContinueLoop
        EndIf
        If Not Skills_StudentHasNegativeState($i) Then
            ContinueLoop
        EndIf
        Skills_RemoveStateTypeFromStudent($i, "negative")
        ; L_TriggerHelper(Director) de l'original (issue #1138).
        Local $aTouched[1] = [$i]
        GameFeedback_Enqueue(SceneScoreBook_DirectorTriggered($aTouched))
        ExitLoop
    Next
EndFunc

Func CourseAssistant_BeginTeacherAction()
    $g_bTeacherTwinoidDamageActionActive = (Scene_IsSchool() And $g_tScene[$SCENE_PROF_GLOW_ACTIVE])
    $g_bTeacherTwinoidDamageActionUsed = False
EndFunc

; Bonus de degats Twinoide de l'action courante (+2 sur la 1ere action servie,
; +1 ensuite ; 0 si aucun twinoide arme). Capture a l'enfilage d'une attaque
; multi-cibles sequencee pour le rejouer sur les cibles differees (#636).
Func CourseAssistant_GetActiveTwinoidBonus()
    If Not $g_bTeacherTwinoidDamageActionActive Then
        Return 0
    EndIf
    Return ($g_iTeacherTwinoidUsedActions = 0 ? 2 : 1)
EndFunc

; Marque l'action courante comme ayant porte des degats avec le twinoide, pour
; que CourseAssistant_EndTeacherAction la decompte. A appeler A L'ENFILAGE d'une
; attaque sequencee (#974) : depuis l'US #972 plus aucun degat ne tombe dans la
; fenetre synchrone, donc l'armement fait par CourseAssistant_ModifyDirectDamageToStudent
; n'arrivait jamais a temps -- le glow ne s'eteignait plus et le bonus restait a
; +2 sur toutes les attaques suivantes. Le texte flottant reste annonce une seule
; fois par action, comme dans la branche synchrone.
Func CourseAssistant_MarkTwinoidActionUsed($iBonus)
    If Not $g_bTeacherTwinoidDamageActionActive Then
        Return
    EndIf
    If $g_bTeacherTwinoidDamageActionUsed Then
        Return
    EndIf
    $g_bTeacherTwinoidDamageActionUsed = True
    Teacher_ShowFloatingText("TWINOIDE +" & Int($iBonus), $COLOR_FLOAT_YELLOW)
EndFunc

; Arme/desarme le bonus Twinoide capture le temps de resoudre une cible
; sequencee, hors de la fenetre synchrone de l'action (#636). Consomme par
; CourseAssistant_ModifyDirectDamageToStudent.
Func CourseAssistant_BeginSequencedTwinoid($iBonus)
    $g_iTeacherTwinoidSequencedBonus = Int($iBonus)
EndFunc

Func CourseAssistant_EndSequencedTwinoid()
    $g_iTeacherTwinoidSequencedBonus = 0
EndFunc

; $bActionApplied conserve pour les appelants (SkillsLogic) ; depuis le passage
; des effets Peggy/Nuke au comptage par tour (issue #615), seule la logique du
; twinoide vit encore ici ($g_bTeacherTwinoidDamageActionUsed n'est arme que si
; l'action a effectivement porte des degats).
Func CourseAssistant_EndTeacherAction($bActionApplied)
    If $g_bTeacherTwinoidDamageActionUsed And $bActionApplied Then
        ; twinoid_upgrade : le twinoide sert 1 + niveau actions damageantes
        ; (+2 puis +1) avant d'etre consomme.
        $g_iTeacherTwinoidUsedActions += 1
        Local $iTwinoidMaxActions = 1 + SkillChoice_GetPassiveTotal("twinoid_upgrade")
        If $g_iTeacherTwinoidUsedActions >= $iTwinoidMaxActions Then
            $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = False
            $g_iTeacherTwinoidUsedActions = 0
        EndIf
    EndIf
    $g_bTeacherTwinoidDamageActionActive = False
    $g_bTeacherTwinoidDamageActionUsed = False
EndFunc

Func CourseAssistant_RegisterStudentDefeat($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return
    EndIf

    ; Effets "plusieurs eleves battus dans le meme tour" (issue #615).
    $g_iCourseAssistantTurnDefeats += 1
    Local $iDefeated = UBound($g_aCourseAssistantTurnDefeated)
    ReDim $g_aCourseAssistantTurnDefeated[$iDefeated + 1]
    $g_aCourseAssistantTurnDefeated[$iDefeated] = $iStudent
    If $g_iCourseAssistantTurnDefeats >= 2 Then
        If CourseAssistant_IsActive($COURSE_ASSISTANT_PEGGY) Then
            ; L'annonce (+X XP) est differee apres les animations de perte de
            ; vie / gains d'XP, cf. CourseAssistant_UpdatePendingPeggy.
            $g_bCourseAssistantPeggyPending = True
            $g_iCourseAssistantPeggyDefeats = $g_iCourseAssistantTurnDefeats
            $g_aCourseAssistantPeggyDefeated = $g_aCourseAssistantTurnDefeated
        EndIf
        If CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) And $g_iCourseAssistantTurnDefeats = 2 Then
            $g_bCourseAssistantNukeBonusPending = True
            ; L_TriggerHelper(Skeleton) de l'original : Duke chez lui, Nuke ici
            ; (issue #1138).
            GameFeedback_Enqueue(SceneScoreBook_DukeTriggered())
        EndIf
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_DWAYNE) And CourseAssistant_IsStudentInWatchedTable($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 1)
    EndIf
    If CourseAssistant_IsActive($COURSE_ASSISTANT_SHERLOCK) And CourseAssistant_IsStudentInCurrentRow($iStudent) Then
        Student_ApplyGradeDelta($iStudent, 0.5)
    EndIf
EndFunc

; Bonus de Peggy (issue #615) : quand 2 eleves ou plus sont battus dans le
; MEME tour, Peggy dit sa replique puis James gagne X XP (X = eleves battus du
; tour ; le +1 de base par eleve est deja accorde par StudentLogic, le total
; fait bien "2 points au lieu d'un par eleve"). Tombe a la FIN du tour :
; declenche par CourseAssistant_OnTurnAdvance juste avant le tour suivant, ou
; par CourseAssistant_UpdatePendingPeggy juste avant de quitter la classe si le
; cours s'acheve sans nouveau tour (tous les eleves battus).
Func CourseAssistant_FirePendingPeggy()
    If Not $g_bCourseAssistantPeggyPending Then
        Return
    EndIf
    $g_bCourseAssistantPeggyPending = False
    Local $iBonus = Int($g_iCourseAssistantPeggyDefeats)
    Local $aDefeated = $g_aCourseAssistantPeggyDefeated
    $g_iCourseAssistantPeggyDefeats = 0
    ReDim $g_aCourseAssistantPeggyDefeated[0]
    If $iBonus <= 0 Or Not CourseAssistant_IsActive($COURSE_ASSISTANT_PEGGY) Then
        Return
    EndIf
    ; L_TriggerHelper(Peggy) de l'original (issue #1138), puis l'XP gagnee.
    GameFeedback_Enqueue(SceneScoreBook_PeggyTriggered($aDefeated))
    Teacher_AddExperience($iBonus)
EndFunc

; Cloture asynchrone du tour (issue #615) : le compteur de tours a deja avance
; a la fin de l'action, mais les defaites de cette action arrivent PENDANT les
; animations sequencees qui suivent. La vraie « fin du tour » est donc
; l'accalmie de ces animations : c'est la que tombe le bonus de Peggy et que
; le compteur de vaincus du tour repart a zero. Couvre aussi la fin de cours
; sans nouveau tour (tous les eleves battus) : bonus juste avant le bilan.
; Appele chaque frame en classe, AVANT le declenchement de la fin de mission
; en attente (Game_Update).
Func CourseAssistant_UpdateTurnSettlement()
    If Not $g_bCourseAssistantTurnSettling And Not $g_bCourseAssistantPeggyPending Then
        Return
    EndIf
    ; Meme condition d'accalmie que la fin de mission en attente (Game_Update).
    If UBound($g_aStudentLossIcons) > 0 Or UBound($g_aStudentPendingDefeatBoredomClears) > 0 Or UBound($g_aPendingSequencedAttacks) > 0 Then
        Return
    EndIf

    If $g_bCourseAssistantTurnSettling Then
        $g_bCourseAssistantTurnSettling = False
        CourseAssistant_FirePendingPeggy()
        $g_iCourseAssistantTurnDefeats = 0
        ReDim $g_aCourseAssistantTurnDefeated[0]
        Return
    EndIf

    ; Bonus encore en attente sans avancee de tour : uniquement si le cours se
    ; termine (le bonus tombe juste avant de quitter la classe).
    If $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE And Not MissionEnd_IsActive() Then
        CourseAssistant_FirePendingPeggy()
    EndIf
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

    If $g_bTeacherTwinoidDamageActionActive Then
        ; twinoid_upgrade : +2 sur la premiere action servie, +1 sur la seconde.
        Local $iTwinoidBonus = ($g_iTeacherTwinoidUsedActions = 0 ? 2 : 1)
        $iDamage += $iTwinoidBonus
        If Not $g_bTeacherTwinoidDamageActionUsed Then
            $g_bTeacherTwinoidDamageActionUsed = True
            Teacher_ShowFloatingText("TWINOIDE +" & $iTwinoidBonus, $COLOR_FLOAT_YELLOW)
        EndIf
    ElseIf $g_iTeacherTwinoidSequencedBonus > 0 Then
        ; Cible d'une attaque multi-cibles resolue en differe (#636) : le bonus
        ; Twinoide de l'action a ete capture a l'enfilage et est reapplique ici,
        ; hors de la fenetre synchrone. L'annonce et la consommation de la charge
        ; ont eu lieu a l'enfilage (CourseAssistant_MarkTwinoidActionUsed) : ici
        ; on ne fait qu'ajouter les points de degat.
        $iDamage += $g_iTeacherTwinoidSequencedBonus
    EndIf

    If Not CourseAssistant_HasActiveAssistant() Then
        Return $iDamage
    EndIf

    If CourseAssistant_IsActive($COURSE_ASSISTANT_NUKE) And $g_bCourseAssistantNukeBonusPending Then
        $iDamage += 1
        $g_bCourseAssistantNukeBonusPending = False
        Teacher_ShowFloatingText("NUKE +1", $COLOR_FLOAT_PEACH)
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
