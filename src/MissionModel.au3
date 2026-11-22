#include-once
#include "MissionXp.au3"
#include "MissionCourses.au3"
#include "CourseTypes.au3"

Global Const $MISSION_STATUS_ACTIVE = "active"
Global Const $MISSION_STATUS_COMPLETED = "completed"
Global Const $MISSION_STATUS_FAILED = "failed"
Global Const $MISSION_STATUS_ABANDONED = "abandoned"

Global Enum _
        $MISSION_END_CAUSE_NONE = 0, _
        $MISSION_END_CAUSE_GAMEOVER, _
        $MISSION_END_CAUSE_VICTORY_TIMEOUT, _
        $MISSION_END_CAUSE_VICTORY_PERFECT

Global Enum _
    $MISSION_ID = 0, _
    $MISSION_CLASS_LEVEL, _
    $MISSION_CLASS_LETTER, _
    $MISSION_COURSE_TYPE, _
    $MISSION_OBJECTIVE_MIN_GRADE, _
    $MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT, _
    $MISSION_XP_REWARD, _
    $MISSION_MAX_ROUNDS, _
    $MISSION_DIFFICULTY, _
    $MISSION_STATUS, _
    $MISSION_CURRENT_ROUND, _
    $MISSION_STUDENT_COUNT, _
    $MISSION_COURSES_ELAPSED, _
    $MISSION_PSY_UNLOCKED, _
    $MISSION_MAX

Global Enum _
    $MISSION_STUDENT_FIRST_NAME = 0, _
    $MISSION_STUDENT_CHARACTER_ID, _
    $MISSION_STUDENT_BASE_GRADE, _
    $MISSION_STUDENT_MAX

Global $g_tMission[$MISSION_MAX]
Global $g_aMissionStudents[0][$MISSION_STUDENT_MAX]
Global $g_aMissionOffers[0][$MISSION_MAX]
Global $g_aMissionOfferStudents[0][0][$MISSION_STUDENT_MAX]
Global $g_aMissionClassSizeRules[0][4]
Global $g_aMissionDefeatedCourseCells[0]
; Cellules de pause "arret maladie" deja quittees (clic "Se lever !"). Une fois
; consommee, la cellule ne re-declenche plus l'etat malade meme si le home y
; revient (ex. hub post-mission rendu sur la meme cellule, cf. issue #403).
Global $g_aMissionConsumedSickLeaveCells[0]
; Cellules de pause d'ou le joueur a declenche "Se mettre en arret-maladie"
; (action volontaire). Affichee avec le 4e sprite de sa tuile normale
; (cell_midisoir.png), comme un cours defaite utilise le 4e sprite de
; cell_cours.png : ce n'est PAS la meme chose que la pause "arret maladie"
; active suivante (Mission_IsSickLeaveRestCell), qui reste alitee.
Global $g_aMissionSickLeaveTriggerCells[0]
; Cellules de cours finis avec tous les eleves battus (issue #1431) : leur popup
; de survol ajoute « Cours parfait ! » sous la matiere.
Global $g_aMissionPerfectCourseCells[0]
Global Enum _
        $BASE_GRADE_RULE_NOTE_MIN = 0, _
        $BASE_GRADE_RULE_NOTE_MAX, _
        $BASE_GRADE_RULE_WEIGHT
Global $g_aMissionBaseGradeWeights[0][3]
Global $g_bMissionOffersDirty = False

Mission_Reset()
Mission_ResetOffers()

Func Mission_Reset()
    $g_tMission[$MISSION_ID] = -1
    ; Niveau de classe = cle i18n, resolue a l'affichage (Mission_FormatClassName,
    ; issue #1415) : il suit ainsi la langue du joueur.
    $g_tMission[$MISSION_CLASS_LEVEL] = "ClassLevel_Quatrieme"
    $g_tMission[$MISSION_CLASS_LETTER] = "A"
    $g_tMission[$MISSION_COURSE_TYPE] = $COURSE_TYPE_MATHS
    $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 10
    $g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = -1
    $g_tMission[$MISSION_XP_REWARD] = $MISSION_XP_MIN
    $g_tMission[$MISSION_MAX_ROUNDS] = 4
    $g_tMission[$MISSION_DIFFICULTY] = 1
    $g_tMission[$MISSION_STATUS] = ""
    $g_tMission[$MISSION_CURRENT_ROUND] = 0
    $g_tMission[$MISSION_STUDENT_COUNT] = 0
    $g_tMission[$MISSION_COURSES_ELAPSED] = 0
    $g_tMission[$MISSION_PSY_UNLOCKED] = 0
    ReDim $g_aMissionStudents[0][$MISSION_STUDENT_MAX]
    ReDim $g_aMissionDefeatedCourseCells[0]
    ReDim $g_aMissionConsumedSickLeaveCells[0]
    ReDim $g_aMissionSickLeaveTriggerCells[0]
    ReDim $g_aMissionPerfectCourseCells[0]
EndFunc

Func Mission_RecordDefeatedCourseCell($iCellIndex)
    For $i = 0 To UBound($g_aMissionDefeatedCourseCells) - 1
        If Int($g_aMissionDefeatedCourseCells[$i]) = Int($iCellIndex) Then
            Return
        EndIf
    Next
    ReDim $g_aMissionDefeatedCourseCells[UBound($g_aMissionDefeatedCourseCells) + 1]
    $g_aMissionDefeatedCourseCells[UBound($g_aMissionDefeatedCourseCells) - 1] = Int($iCellIndex)
EndFunc

Func Mission_IsDefeatedCourseCell($iCellIndex)
    For $i = 0 To UBound($g_aMissionDefeatedCourseCells) - 1
        If Int($g_aMissionDefeatedCourseCells[$i]) = Int($iCellIndex) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Marque la cellule d'un cours fini avec tous les eleves battus (issue #1431).
Func Mission_RecordPerfectCourseCell($iCellIndex)
    If Mission_IsPerfectCourseCell($iCellIndex) Then Return
    ReDim $g_aMissionPerfectCourseCells[UBound($g_aMissionPerfectCourseCells) + 1]
    $g_aMissionPerfectCourseCells[UBound($g_aMissionPerfectCourseCells) - 1] = Int($iCellIndex)
EndFunc

Func Mission_IsPerfectCourseCell($iCellIndex)
    For $i = 0 To UBound($g_aMissionPerfectCourseCells) - 1
        If Int($g_aMissionPerfectCourseCells[$i]) = Int($iCellIndex) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Marque la cellule de pause "arret maladie" comme quittee (clic "Se lever !").
Func Mission_RecordConsumedSickLeaveCell($iCellIndex)
    For $i = 0 To UBound($g_aMissionConsumedSickLeaveCells) - 1
        If Int($g_aMissionConsumedSickLeaveCells[$i]) = Int($iCellIndex) Then
            Return
        EndIf
    Next
    ReDim $g_aMissionConsumedSickLeaveCells[UBound($g_aMissionConsumedSickLeaveCells) + 1]
    $g_aMissionConsumedSickLeaveCells[UBound($g_aMissionConsumedSickLeaveCells) - 1] = Int($iCellIndex)
EndFunc

Func Mission_IsConsumedSickLeaveCell($iCellIndex)
    For $i = 0 To UBound($g_aMissionConsumedSickLeaveCells) - 1
        If Int($g_aMissionConsumedSickLeaveCells[$i]) = Int($iCellIndex) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Marque la cellule de pause d'ou "Se mettre en arret-maladie" a ete declenche.
Func Mission_RecordSickLeaveTriggerCell($iCellIndex)
    For $i = 0 To UBound($g_aMissionSickLeaveTriggerCells) - 1
        If Int($g_aMissionSickLeaveTriggerCells[$i]) = Int($iCellIndex) Then
            Return
        EndIf
    Next
    ReDim $g_aMissionSickLeaveTriggerCells[UBound($g_aMissionSickLeaveTriggerCells) + 1]
    $g_aMissionSickLeaveTriggerCells[UBound($g_aMissionSickLeaveTriggerCells) - 1] = Int($iCellIndex)
EndFunc

Func Mission_IsSickLeaveTriggerCell($iCellIndex)
    For $i = 0 To UBound($g_aMissionSickLeaveTriggerCells) - 1
        If Int($g_aMissionSickLeaveTriggerCells[$i]) = Int($iCellIndex) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Signature des cellules de cours defaites + des pauses declenchant un arret
; maladie volontaire : utilisee dans les cles de cache de la timeline (chacune
; change le sprite affiche par la cellule, il faut invalider le bitmap mis en
; cache).
Func Mission_GetDefeatedCourseCellsSignature()
    Local $sSig = ""
    For $i = 0 To UBound($g_aMissionDefeatedCourseCells) - 1
        $sSig &= Int($g_aMissionDefeatedCourseCells[$i]) & ","
    Next
    $sSig &= "|"
    For $i = 0 To UBound($g_aMissionSickLeaveTriggerCells) - 1
        $sSig &= Int($g_aMissionSickLeaveTriggerCells[$i]) & ","
    Next
    Return $sSig
EndFunc

; Une cellule de pause (impaire) est une cellule "arret maladie" si elle suit
; directement un cours perdu ou saute (game over, ou arret-maladie volontaire
; qui saute le cours suivant des le clic : cf. SickLeave_OnVoluntaryFadeOutEnd).
; La cellule de cours defaite/sautee a ete enregistree via
; Mission_RecordDefeatedCourseCell ; la pause qui suit prend sa suite.
Func Mission_IsSickLeaveRestCell($iCellIndex)
    If Mod(Int($iCellIndex), 2) = 0 Then
        Return False
    EndIf
    Return Mission_IsDefeatedCourseCell(Int($iCellIndex) - 1)
EndFunc

; Vrai quand la scene active est la pause forcee "arret maladie" (home) qui suit
; un game over ou un arret-maladie volontaire : aucune action n'est possible,
; seul le bouton "Se lever !" agit.
Func Mission_IsCurrentSceneSickLeave()
    If Not Scene_IsHome() Then
        Return False
    EndIf
    Local $iCell = RenderOutGameUi_GetActiveTimelineCell()
    ; Une fois "Se lever !" clique, l'arret maladie est consomme : tout home
    ; rendu sur cette meme cellule (ex. hub post-mission) reste sain (issue #403).
    If Mission_IsConsumedSickLeaveCell($iCell) Then
        Return False
    EndIf
    Return Mission_IsSickLeaveRestCell($iCell)
EndFunc

; Vrai quand l'arret maladie en cours a ete pris volontairement (« Se mettre en
; arret-maladie ») : la pause alitee suit le cours saute, lui-meme precede de la
; pause d'ou l'arret est parti (SickLeave_OnVoluntaryFadeOutEnd). Pendant du
; sickInfos.auto de l'original (Manager.hx l. 646, 661, 698) : le bouton y reste
; « Aller en cours » et son infobulle SkipChrono ; seul l'arret apres une crise
; de nerfs affiche « Se lever ! » (issue #1321). Le serveur qui fixait _auto
; etant absent, cette correspondance est une hypothese validee par l'utilisateur.
Func Mission_IsCurrentSceneVoluntarySickLeave()
    If Not Mission_IsCurrentSceneSickLeave() Then
        Return False
    EndIf
    Return Mission_IsSickLeaveTriggerCell(RenderOutGameUi_GetActiveTimelineCell() - 2)
EndFunc

Func Mission_HasActive()
    Return (String($g_tMission[$MISSION_STATUS]) = $MISSION_STATUS_ACTIVE)
EndFunc

Func Mission_ResetOffers()
    ReDim $g_aMissionOffers[0][$MISSION_MAX]
    ReDim $g_aMissionOfferStudents[0][0][$MISSION_STUDENT_MAX]
    Mission_SetOffersDirty(False)
EndFunc

Func Mission_HasOffers()
    Return (UBound($g_aMissionOffers) > 0)
EndFunc

Func Mission_AreOffersDirty()
    Return $g_bMissionOffersDirty
EndFunc

Func Mission_SetOffersDirty($bDirty = True)
    $g_bMissionOffersDirty = $bDirty
EndFunc

Func Mission_ShouldChooseOffer()
    Return (Not Mission_HasActive() And Mission_HasOffers())
EndFunc

Func Mission_GenerateDefaultOffers($iOfferCount = 2)
    ; +1 classe proposée par niveau du passif extra_class_choice (max +2).
    $iOfferCount += SkillChoice_GetPassiveTotal("extra_class_choice")
    If $iOfferCount < 2 Then $iOfferCount = 2
    If $iOfferCount > 4 Then $iOfferCount = 4

    Local $iMaxStudentCount = Mission_GetMaxOfferStudentCapacity()
    ReDim $g_aMissionOffers[$iOfferCount][$MISSION_MAX]
    ReDim $g_aMissionOfferStudents[$iOfferCount][$iMaxStudentCount][$MISSION_STUDENT_MAX]

    For $iOffer = 0 To $iOfferCount - 1
        Mission_FillDefaultOffer($iOffer)
    Next
    Mission_SetOffersDirty(True)
EndFunc

Func Mission_FillDefaultOffer($iOfferIndex)
    Local $aMinGrades[3] = [12, 14, 16]

    $g_aMissionOffers[$iOfferIndex][$MISSION_ID] = -1
    $g_aMissionOffers[$iOfferIndex][$MISSION_CLASS_LEVEL] = Mission_GetClassLevelNameByTeacherGrade(Int($g_tScene[$SCENE_PROF_GRADE]))
    $g_aMissionOffers[$iOfferIndex][$MISSION_CLASS_LETTER] = Chr(Asc("A") + Random(0, 25, 1))
    $g_aMissionOffers[$iOfferIndex][$MISSION_COURSE_TYPE] = Random($COURSE_TYPE_HISTORY_GEO, $COURSE_TYPE_SCIENCES, 1)
    If Random(0, 1, 1) = 0 Then
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = -1
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE] = 10
    Else
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = Random(2, 5, 1)
        $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE] = $aMinGrades[Random(0, 2, 1)]
    EndIf
    ; Calculee apres le tirage des eleves (Mission_ComputeOfferXpReward) : elle
    ; depend de l'effectif et de la difficulte de la classe.
    $g_aMissionOffers[$iOfferIndex][$MISSION_XP_REWARD] = 0
    ; Recalcule apres le tirage des eleves (Mission_ComputeOfferCourseCount) :
    ; il depend de leurs notes de depart et de l'objectif.
    $g_aMissionOffers[$iOfferIndex][$MISSION_MAX_ROUNDS] = $MISSION_COURSES_MIN
    $g_aMissionOffers[$iOfferIndex][$MISSION_DIFFICULTY] = Scene_GetClassDifficulty()
    $g_aMissionOffers[$iOfferIndex][$MISSION_STATUS] = ""
    $g_aMissionOffers[$iOfferIndex][$MISSION_CURRENT_ROUND] = 0
    $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT] = 0
    $g_aMissionOffers[$iOfferIndex][$MISSION_PSY_UNLOCKED] = 0
    Mission_NormalizeOffer($iOfferIndex)
    Mission_GenerateOfferStudents($iOfferIndex)
    $g_aMissionOffers[$iOfferIndex][$MISSION_MAX_ROUNDS] = Mission_ComputeOfferCourseCount($iOfferIndex)
    $g_aMissionOffers[$iOfferIndex][$MISSION_XP_REWARD] = Mission_ComputeOfferXpReward($iOfferIndex)
EndFunc

; Nombre de cours de l'offre (issue #1073, cf. MissionCourses.au3) : ce qu'il
; faut pour amener les eleves concernes a la note visee en placant les plus en
; retard aux premiers rangs, d'apres les notes de depart tirees.
Func Mission_ComputeOfferCourseCount($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return $MISSION_COURSES_MIN
    EndIf

    Local $iStudentCount = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    If $iStudentCount > UBound($g_aMissionOfferStudents, 2) Then
        $iStudentCount = UBound($g_aMissionOfferStudents, 2)
    EndIf
    If $iStudentCount <= 0 Then
        Return $MISSION_COURSES_MIN
    EndIf

    Local $aBaseGrades[$iStudentCount]
    For $i = 0 To $iStudentCount - 1
        $aBaseGrades[$i] = Number($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_BASE_GRADE])
    Next
    Local $iConcerned = MissionXp_GetConcernedStudentCount( _
            $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT], $iStudentCount)
    Return MissionCourses_Compute($aBaseGrades, $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE], $iConcerned, $g_aGradeBonusByRow)
EndFunc

; XP de l'offre (issue #1069, cf. MissionXp.au3) : eleves concernes par
; l'objectif, note a atteindre et difficulte de la classe tiree, plafonnee par
; l'XP requise pour passer le niveau courant (issue #1071).
; Le plafond est fige ici, a la generation de l'offre : l'XP affichee sur la
; carte est celle qui sera creditee, meme si James monte de niveau pendant la
; mission. Home_FinalizeNewMission genere les offres apres la validation du
; choix de skill : le niveau courant y est donc deja a jour.
Func Mission_ComputeOfferXpReward($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return $MISSION_XP_MIN
    EndIf

    Local $iConcerned = MissionXp_GetConcernedStudentCount( _
            $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT], _
            $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    Local $iXp = MissionXp_Compute($iConcerned, _
            $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE], _
            $g_aMissionOffers[$iOfferIndex][$MISSION_DIFFICULTY])
    Return MissionXp_ApplyLevelCap($iXp, Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL])))
EndFunc

; Remplit $aRevealed (un booléen par élève de l'offre) : le passif
; reveal_students révèle caractère et note de N élèves tirés au hasard
; (cumul 2, +3, +3 ; la valeur -1 du niv 4 révèle tout le monde).
; Le tirage est pseudo-aléatoire mais déterministe (seed dérivée du contenu
; de l'offre) pour rester stable entre frames et après sauvegarde/chargement.
Func Mission_BuildOfferRevealedFlags($iOfferIndex, ByRef $aRevealed)
    Local $iStudentCount = 0
    If $iOfferIndex >= 0 And $iOfferIndex < UBound($g_aMissionOffers) Then
        $iStudentCount = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
        If $iStudentCount > UBound($g_aMissionOfferStudents, 2) Then
            $iStudentCount = UBound($g_aMissionOfferStudents, 2)
        EndIf
        If $iStudentCount < 0 Then
            $iStudentCount = 0
        EndIf
    EndIf

    ReDim $aRevealed[$iStudentCount]
    ; L'offre payée aux « Dossiers du psy » révèle tout le monde, comme le passif niv 4.
    Local $bPsyUnlocked = ($iOfferIndex >= 0 And $iOfferIndex < UBound($g_aMissionOffers) And Int($g_aMissionOffers[$iOfferIndex][$MISSION_PSY_UNLOCKED]) <> 0)
    Local $bRevealAll = $bPsyUnlocked Or SkillChoice_HasPassiveUnlimited("reveal_students")
    Local $iQuota = SkillChoice_GetPassiveTotal("reveal_students")
    If $bRevealAll Or $iQuota >= $iStudentCount Then
        For $i = 0 To $iStudentCount - 1
            $aRevealed[$i] = True
        Next
        Return
    EndIf

    For $i = 0 To $iStudentCount - 1
        $aRevealed[$i] = False
    Next
    If $iQuota <= 0 Then
        Return
    EndIf

    Local $iSeed = $iOfferIndex + 1
    For $i = 0 To $iStudentCount - 1
        Local $sKey = String($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_FIRST_NAME]) & _
                Int($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_CHARACTER_ID]) & _
                Int($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_BASE_GRADE])
        For $j = 1 To StringLen($sKey)
            $iSeed = Mod(($iSeed * 31) + AscW(StringMid($sKey, $j, 1)), 2147483647)
        Next
    Next
    If $iSeed <= 0 Then
        $iSeed = 1
    EndIf

    ; Tirage sans remise : $aOrder contient les indices restants.
    Local $aOrder[$iStudentCount]
    For $i = 0 To $iStudentCount - 1
        $aOrder[$i] = $i
    Next
    Local $iRemaining = $iStudentCount
    For $i = 1 To $iQuota
        $iSeed = Mod($iSeed * 48271, 2147483647)
        Local $iPick = Mod($iSeed, $iRemaining)
        $aRevealed[$aOrder[$iPick]] = True
        $aOrder[$iPick] = $aOrder[$iRemaining - 1]
        $iRemaining -= 1
    Next
EndFunc

; Nombre de lignes (élèves) encore masquées dans l'offre (ni révélées par le
; passif reveal_students ni par un paiement des Dossiers du psy).
Func Mission_GetOfferHiddenRowCount($iOfferIndex)
    Local $aRevealed[0]
    Mission_BuildOfferRevealedFlags($iOfferIndex, $aRevealed)
    Local $iHidden = 0
    For $i = 0 To UBound($aRevealed) - 1
        If Not $aRevealed[$i] Then $iHidden += 1
    Next
    Return $iHidden
EndFunc

; Coût en budget pour révéler toutes les lignes masquées de l'offre (2 par ligne).
Func Mission_GetOfferPsyCost($iOfferIndex)
    Return Mission_GetOfferHiddenRowCount($iOfferIndex) * 2
EndFunc

Func Mission_GetMaxOfferStudentCapacity()
    Local $iStudentCount = Mission_GetClassSizeRuleMax(Int($g_tScene[$SCENE_PROF_LEVEL]))
    If $iStudentCount > UBound($g_aStudentFirstNames) Then
        $iStudentCount = UBound($g_aStudentFirstNames)
    EndIf
    Return $iStudentCount
EndFunc

Func Mission_GetRandomOfferStudentCount()
    Local $iMinStudentCount = Mission_GetClassSizeRuleMin(Int($g_tScene[$SCENE_PROF_LEVEL]))
    Local $iMaxStudentCount = Mission_GetMaxOfferStudentCapacity()
    If $iMaxStudentCount <= 1 Then
        Return $iMaxStudentCount
    EndIf

    If $iMinStudentCount < 1 Then
        $iMinStudentCount = 1
    EndIf
    If $iMinStudentCount > $iMaxStudentCount Then
        $iMinStudentCount = $iMaxStudentCount
    EndIf
    Return Random($iMinStudentCount, $iMaxStudentCount, 1)
EndFunc

Func Mission_GetClassSizeRuleMin($iTeacherLevel)
    Local $iRuleIndex = Mission_GetClassSizeRuleIndex($iTeacherLevel)
    If $iRuleIndex >= 0 Then
        Return Int($g_aMissionClassSizeRules[$iRuleIndex][2])
    EndIf
    Return 0
EndFunc

Func Mission_GetClassSizeRuleMax($iTeacherLevel)
    Local $iRuleIndex = Mission_GetClassSizeRuleIndex($iTeacherLevel)
    If $iRuleIndex >= 0 Then
        Return Int($g_aMissionClassSizeRules[$iRuleIndex][3])
    EndIf
    Return 0
EndFunc

Func Mission_GetClassSizeRuleIndex($iTeacherLevel)
    If $iTeacherLevel < 1 Then
        $iTeacherLevel = 1
    EndIf

    For $i = 0 To UBound($g_aMissionClassSizeRules) - 1
        If $iTeacherLevel >= Int($g_aMissionClassSizeRules[$i][0]) And $iTeacherLevel <= Int($g_aMissionClassSizeRules[$i][1]) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func Mission_GenerateOfferStudents($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then Return

    Local $iStudentCount = Mission_GetRandomOfferStudentCount()
    If $iStudentCount > UBound($g_aMissionOfferStudents, 2) Then
        $iStudentCount = UBound($g_aMissionOfferStudents, 2)
    EndIf
    If $iStudentCount < 1 Then
        $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT] = 0
        Return
    EndIf

    Local $aFirstNamePool[0]
    Local $aCharacterIndexPool[0]
    Local $aUsedUniqueCharacterIds[0]
    Data_BuildShuffledNamePool($g_aStudentFirstNames, $aFirstNamePool)
    Data_BuildAvailableCharacterIndexPool(Int($g_tScene[$SCENE_PROF_LEVEL]), $aCharacterIndexPool)

    If $iStudentCount > UBound($aFirstNamePool) Then
        $iStudentCount = UBound($aFirstNamePool)
    EndIf
    If $iStudentCount < 1 Then
        $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT] = 0
        Return
    EndIf

    For $i = 0 To $iStudentCount - 1
        Local $iCharacterIndex = Data_GetRandomCharacterIndexFromPool($aCharacterIndexPool, $aUsedUniqueCharacterIds)
        If $iCharacterIndex < 0 Then
            Game_FatalStartupError("Le tirage des caracteres mission est impossible avec les contraintes rarete et unicite.")
        EndIf
        $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_FIRST_NAME] = String($aFirstNamePool[$i])
        $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_CHARACTER_ID] = Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_ID])
        $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_BASE_GRADE] = Data_GetRandomBaseGrade()
    Next
    $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT] = $iStudentCount
    $g_aMissionOffers[$iOfferIndex][$MISSION_DIFFICULTY] = Mission_ComputeOfferDifficultyFromStudents($iOfferIndex)
EndFunc

Func Mission_ComputeOfferDifficultyFromStudents($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return 1
    EndIf

    Local $iStudentCount = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    If $iStudentCount <= 0 Then
        Return 1
    EndIf

    Local $iHostilityTotal = 0
    For $i = 0 To $iStudentCount - 1
        $iHostilityTotal += Data_GetCharacterHostilityById($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_CHARACTER_ID])
    Next

    Local $fAverageHostility = $iHostilityTotal / $iStudentCount
    If $fAverageHostility >= 4.25 Then
        Return 4
    EndIf
    If $fAverageHostility >= 3.25 Then
        Return 3
    EndIf
    If $fAverageHostility >= 2.25 Then
        Return 2
    EndIf
    Return 1
EndFunc

Func Mission_NormalizeOffer($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then Return
    Local $tPreviousMission[$MISSION_MAX]
    For $i = 0 To $MISSION_MAX - 1
        $tPreviousMission[$i] = $g_tMission[$i]
        $g_tMission[$i] = $g_aMissionOffers[$iOfferIndex][$i]
    Next
    Mission_Normalize()
    For $i = 0 To $MISSION_MAX - 1
        $g_aMissionOffers[$iOfferIndex][$i] = $g_tMission[$i]
        $g_tMission[$i] = $tPreviousMission[$i]
    Next
EndFunc

Func Mission_AcceptOffer($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return False
    EndIf

    Mission_Reset()
    ; Nouvelle mission : aucun eleve recu (issue #1187).
    BonusStudent_Reset()
    For $i = 0 To $MISSION_MAX - 1
        $g_tMission[$i] = $g_aMissionOffers[$iOfferIndex][$i]
    Next
    $g_tMission[$MISSION_ID] = -1
    $g_tMission[$MISSION_STATUS] = $MISSION_STATUS_ACTIVE
    Mission_UpdateCurrentRoundFromScene()
    Mission_Normalize()

    Local $iStudentCount = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    If $iStudentCount < 0 Then $iStudentCount = 0
    If $iStudentCount > UBound($g_aMissionOfferStudents, 2) Then $iStudentCount = UBound($g_aMissionOfferStudents, 2)
    ReDim $g_aMissionStudents[$iStudentCount][$MISSION_STUDENT_MAX]
    For $i = 0 To UBound($g_aMissionStudents) - 1
        $g_aMissionStudents[$i][$MISSION_STUDENT_FIRST_NAME] = $g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_FIRST_NAME]
        $g_aMissionStudents[$i][$MISSION_STUDENT_CHARACTER_ID] = Int($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_CHARACTER_ID])
        $g_aMissionStudents[$i][$MISSION_STUDENT_BASE_GRADE] = Number($g_aMissionOfferStudents[$iOfferIndex][$i][$MISSION_STUDENT_BASE_GRADE])
    Next

    Mission_ResetOffers()
    Mission_ResetInClassCounters()
    Log_Info("Mission acceptee : " & Mission_GetClassDisplayName() & ", " & _
            Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE]) & _
            ", difficulte " & Int($g_tMission[$MISSION_DIFFICULTY]) & _
            ", " & Int($g_tMission[$MISSION_MAX_ROUNDS]) & " cours, " & UBound($g_aMissionStudents) & " eleves" & _
            ", " & Int($g_tMission[$MISSION_XP_REWARD]) & " XP")
    Return True
EndFunc

Func Mission_Normalize()
    Local $iCourseType = Int($g_tMission[$MISSION_COURSE_TYPE])
    If $iCourseType < $COURSE_TYPE_HISTORY_GEO Or $iCourseType > $COURSE_TYPE_SCIENCES Then
        $g_tMission[$MISSION_COURSE_TYPE] = $COURSE_TYPE_MATHS
    EndIf

    Local $iRequired = Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT])
    If $iRequired <> -1 Then
        If $iRequired < 2 Then $iRequired = 2
        If $iRequired > 5 Then $iRequired = 5
        $g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT] = $iRequired

        Local $iMinGrade = Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE])
        If $iMinGrade <= 10 Then
            $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 10
        ElseIf $iMinGrade <= 12 Then
            $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 12
        ElseIf $iMinGrade <= 14 Then
            $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 14
        Else
            $g_tMission[$MISSION_OBJECTIVE_MIN_GRADE] = 16
        EndIf
    EndIf

    If Int($g_tMission[$MISSION_MAX_ROUNDS]) < 1 Then
        $g_tMission[$MISSION_MAX_ROUNDS] = 1
    EndIf
    $g_tMission[$MISSION_DIFFICULTY] = Mission_GetDifficulty()
EndFunc

Func Mission_UpdateCurrentRoundFromScene()
    Local $iRound = Int($g_tScene[$SCENE_TURN_ELAPSED])
    If $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM And $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
        $iRound = $g_iSchoolTurnElapsedBeforeStaffRoom
    EndIf
    If $iRound < 0 Then
        $iRound = 0
    EndIf
    $g_tMission[$MISSION_CURRENT_ROUND] = $iRound
EndFunc

Func Mission_SyncStudentsFromClass()
    ReDim $g_aMissionStudents[UBound($g_aStudents)][$MISSION_STUDENT_MAX]
    For $i = 0 To UBound($g_aStudents) - 1
        $g_aMissionStudents[$i][$MISSION_STUDENT_FIRST_NAME] = String($g_aStudents[$i][$STUDENT_NAME])
        $g_aMissionStudents[$i][$MISSION_STUDENT_CHARACTER_ID] = Int($g_aStudents[$i][$STUDENT_CHARACTER_ID])
        $g_aMissionStudents[$i][$MISSION_STUDENT_BASE_GRADE] = Number($g_aStudents[$i][$STUDENT_GRADE])
    Next
    $g_tMission[$MISSION_STUDENT_COUNT] = UBound($g_aStudents)
EndFunc

Func Mission_GetClassDisplayName()
    Return Mission_FormatClassName($g_tMission[$MISSION_CLASS_LEVEL], $g_tMission[$MISSION_CLASS_LETTER])
EndFunc

; Nom affiche d'une classe (« Quatrieme B »). Le niveau est une cle i18n
; (ClassLevel_*) depuis l'issue #1415 ; une sauvegarde plus ancienne y garde le
; texte francais deja resolu, affiche tel quel.
Func Mission_FormatClassName($sLevel, $sLetter)
    $sLevel = String($sLevel)
    If StringLeft($sLevel, 11) = "ClassLevel_" And L10n_Has($sLevel) Then $sLevel = L10n_Get($sLevel)
    Return $sLevel & " " & String($sLetter)
EndFunc

Func Mission_GetCourseTypeName($iCourseType)
    Switch Int($iCourseType)
        Case $COURSE_TYPE_HISTORY_GEO
            Return L10n_Get("CourseType_HistoryGeo")
        Case $COURSE_TYPE_MATHS
            Return L10n_Get("CourseType_Maths")
        Case $COURSE_TYPE_SCIENCES
            Return L10n_Get("CourseType_Sciences")
    EndSwitch
    Return L10n_Get("CourseType_Default")
EndFunc

; Salle de cours associee a la matiere de la mission (issue #628) :
; Histoire-Geo -> salle 1 (index 0), Maths -> salle 2 (index 1),
; Sciences -> salle 3 (index 2). Mapping explicite : ne pas s'appuyer sur
; l'egalite fortuite des valeurs d'enum $COURSE_TYPE_* et des index de salle.
Func Mission_GetCourseClassroomIndex()
    Switch Int($g_tMission[$MISSION_COURSE_TYPE])
        Case $COURSE_TYPE_HISTORY_GEO
            Return 0
        Case $COURSE_TYPE_MATHS
            Return 1
        Case $COURSE_TYPE_SCIENCES
            Return 2
    EndSwitch
    Return 0
EndFunc

Func Mission_GetObjectiveText()
    Local $iMinGrade = Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE])
    Local $iRequired = Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT])
    Return Mission_FormatObjectiveText($iMinGrade, $iRequired, Mission_GetObjectiveStudentCount())
EndFunc

; Effectif de la classe de la mission en cours, tel que le lit l'objectif.
Func Mission_GetObjectiveStudentCount()
    Local $iStudentCount = Int($g_tMission[$MISSION_STUDENT_COUNT])
    If $iStudentCount <= 0 Then
        $iStudentCount = UBound($g_aMissionStudents)
    EndIf
    Return $iStudentCount
EndFunc

; Popup d'explication de l'objectif de la mission en cours (issue #1081), "" si
; cet objectif n'en a pas.
Func Mission_GetObjectivePopupText()
    Return Mission_FormatObjectivePopupText($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE], _
            $g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT], Mission_GetObjectiveStudentCount())
EndFunc

; Popup d'explication d'un objectif (issue #1081) : mention (effectif requis et
; libelle) ou aucun redoublant, puis la note visee, sur deux lignes. "" pour les
; autres objectifs (note minimale, redoublants maximum).
Func Mission_FormatObjectivePopupText($iMinGrade, $iRequired, $iStudentCount)
    Local $mP[]
    $mP["note_min"] = Int($iMinGrade)
    Local $sFirstLine = ""
    If Mission_IsMentionObjective($iMinGrade, $iRequired, $iStudentCount) Then
        $mP["n"] = Int($iRequired)
        $mP["mention"] = Mission_GetMentionName($iMinGrade)
        $sFirstLine = L10n_Get("Objective_MentionPopup", $mP)
    ElseIf Mission_IsNoRepeaterObjective($iMinGrade, $iRequired, $iStudentCount) Then
        $sFirstLine = L10n_Get("Objective_NoRepeaterPopup")
    Else
        Return ""
    EndIf
    Return $sFirstLine & @LF & L10n_Get("Objective_PopupMinNote", $mP)
EndFunc

; Objectif « aucun redoublant » (issue #1081) : toute la classe a 10 minimum.
; Meme regle que Mission_FormatObjectiveText (cle Objective_NoRepeater).
Func Mission_IsNoRepeaterObjective($iMinGrade, $iRequired, $iStudentCount)
    $iRequired = Int($iRequired)
    If $iRequired <> -1 And $iRequired < Int($iStudentCount) Then
        Return False
    EndIf
    Return (Int($iMinGrade) = 10)
EndFunc

; Objectif « mention » (issue #1081) : note visee 12 / 14 / 16 pour une partie
; seulement de la classe. Meme regle que Mission_FormatObjectiveText (cles
; Objective_MentionAB / _MentionB / _MentionTB).
Func Mission_IsMentionObjective($iMinGrade, $iRequired, $iStudentCount)
    $iRequired = Int($iRequired)
    If $iRequired = -1 Or $iRequired >= Int($iStudentCount) Then
        Return False
    EndIf
    Switch Int($iMinGrade)
        Case 12, 14, 16
            Return True
    EndSwitch
    Return False
EndFunc

; Libelle de la mention associee a une note visee, "" si aucune (issue #1081).
Func Mission_GetMentionName($iMinGrade)
    Switch Int($iMinGrade)
        Case 12
            Return L10n_Get("Mention_AB")
        Case 14
            Return L10n_Get("Mention_B")
        Case 16
            Return L10n_Get("Mention_TB")
    EndSwitch
    Return ""
EndFunc

Func Mission_FormatObjectiveText($iMinGrade, $iRequired, $iStudentCount)
    $iMinGrade = Int($iMinGrade)
    $iRequired = Int($iRequired)
    $iStudentCount = Int($iStudentCount)

    Local $mP[]
    If $iRequired = -1 Or $iRequired >= $iStudentCount Then
        If $iMinGrade = 10 Then
            Return L10n_Get("Objective_NoRepeater")
        EndIf
        $mP["n"] = $iMinGrade
        Return L10n_Get("Objective_MinNote", $mP)
    EndIf

    Switch $iMinGrade
        Case 10
            Local $iMaxFailing = $iStudentCount - $iRequired
            If $iMaxFailing < 0 Then $iMaxFailing = 0
            $mP["n"] = $iMaxFailing
            $mP["s"] = L10n_PluralMark($iMaxFailing)
            Return L10n_Get("Objective_MaxRepeaters", $mP)
        Case 12
            $mP["n"] = $iRequired
            Return L10n_Get("Objective_MentionAB", $mP)
        Case 14
            $mP["n"] = $iRequired
            Return L10n_Get("Objective_MentionB", $mP)
        Case 16
            $mP["n"] = $iRequired
            Return L10n_Get("Objective_MentionTB", $mP)
    EndSwitch

    Return ""
EndFunc

; Vrai si l'objectif courant (deja defini sur la mission) est atteint : on
; compte les eleves dont la note >= note minimale requise et on compare a
; l'effectif requis ($MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT = -1 => tous).
; Coherent avec Mission_FormatObjectiveText().
Func Mission_IsObjectiveReached()
    Local $iTotal = UBound($g_aStudents)
    If $iTotal <= 0 Then
        Return False
    EndIf

    Local $iMinGrade = Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE])
    Local $iRequired = Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT])
    If $iRequired = -1 Or $iRequired > $iTotal Then
        $iRequired = $iTotal
    EndIf

    Local $iReached = 0
    For $i = 0 To $iTotal - 1
        If Number($g_aStudents[$i][$STUDENT_GRADE]) >= $iMinGrade Then
            $iReached += 1
        EndIf
    Next
    Return ($iReached >= $iRequired)
EndFunc

Func Mission_GetTotalCoursesPlayed()
    Local $iCourses = Int($g_tMission[$MISSION_MAX_ROUNDS])
    If $iCourses < 1 Then $iCourses = 1
    Return $iCourses
EndFunc

; Un round = un cours. Les cours pairs (0, 2, ...) sont du matin, les impairs
; (1, 3, ...) sont de l'apres-midi. La parite est lue sur le compteur de
; cours deja termines : tant qu'il vaut 0, le cours en cours est celui du
; matin du jour 1.
Func Mission_IsMorningCourse()
    Return (Mod(Int($g_tMission[$MISSION_COURSES_ELAPSED]), 2) = 0)
EndFunc

; Choisit la scene de pause apres un cours selon le moment de la journee :
; matin -> salle des profs (midi), apres-midi -> home (soir).
Func Mission_GetNextSceneAfterCourse()
    If Mission_IsMorningCourse() Then
        Return $SCENE_TYPE_STAFF_ROOM
    EndIf
    Return $SCENE_TYPE_HOME
EndFunc

Func Mission_GetTotalCoursesPlayedForOffer($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return 0
    EndIf
    Local $iCourses = Int($g_aMissionOffers[$iOfferIndex][$MISSION_MAX_ROUNDS])
    If $iCourses < 1 Then $iCourses = 1
    Return $iCourses
EndFunc

Func Mission_GetRemainingRoundsText()
    Local $iRemaining = Mission_GetTotalCoursesPlayed() - Int($g_tMission[$MISSION_COURSES_ELAPSED])
    If $iRemaining < 0 Then
        $iRemaining = 0
    EndIf
    Return "(reste " & $iRemaining & " cours)"
EndFunc

; XP appliquee a James a la fin de la mission (et affichee dans l'encadre de
; mission) : 100% si l'objectif est atteint dans le nombre de cours prevus
; (MISSION_MAX_ROUNDS), exactement la moitie au-dela (heures sup, cf.
; MissionXp_GetOvertimeReward).
; Un cours ecoule = scene cours + rest qui suit ; MISSION_COURSES_ELAPSED n'est
; incremente qu'a la sortie de l'ecole. Pendant le bilan, en classe, le cours
; qui vient de se terminer n'est donc pas encore compte : on l'ajoute. Une fois
; en pause (validation depuis le hub), il l'est deja.
; Pendant Noel, la recompense est majoree de 20 % avant la moitie des heures sup
; (issue #1390, Mission_GetBoostedXpReward).
Func Mission_GetCurrentXpReward()
    Local $iXp = Mission_GetBoostedXpReward($g_tMission[$MISSION_XP_REWARD])
    Local $iCoursesTaken = Int($g_tMission[$MISSION_COURSES_ELAPSED])
    If Scene_IsSchool() Then
        $iCoursesTaken += 1
    EndIf
    If $iCoursesTaken > Int($g_tMission[$MISSION_MAX_ROUNDS]) Then
        Return MissionXp_GetOvertimeReward($iXp)
    EndIf
    Return $iXp
EndFunc

; XP de fin de mission affichee et creditee pour une recompense d'offre : le
; bonus de Noel (issue #1390) s'applique a la lecture, pas a la generation de
; l'offre, pour qu'une offre tiree avant Noel en profite aussi (et inversement).
Func Mission_GetBoostedXpReward($iXpReward)
    Return Xmas_BoostGain(Int($iXpReward))
EndFunc

Func Mission_GetDifficulty()
    Local $iDifficulty = Int($g_tMission[$MISSION_DIFFICULTY])
    If $iDifficulty < 1 Then Return 1
    If $iDifficulty > 4 Then Return 4
    Return $iDifficulty
EndFunc

; Cle i18n du niveau de classe (stockee telle quelle dans la mission et en
; sauvegarde, resolue a l'affichage par Mission_FormatClassName, issue #1415).
Func Mission_GetClassLevelNameByTeacherGrade($iTeacherGrade)
    Switch Int($iTeacherGrade)
        Case 1, 2
            Return "ClassLevel_Sixieme"
        Case 3, 4
            Return "ClassLevel_Cinquieme"
        Case 5, 6
            Return "ClassLevel_Quatrieme"
        Case Else
            Return "ClassLevel_Troisieme"
    EndSwitch
EndFunc

Func Mission_GetDefeatedStudentCount()
    Local $iCount = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_HP]) <= 0 Then
            $iCount += 1
        EndIf
    Next
    Return $iCount
EndFunc

Func Mission_AreAllStudentsDefeated()
    Local $iTotal = UBound($g_aStudents)
    If $iTotal <= 0 Then
        Return False
    EndIf
    For $i = 0 To $iTotal - 1
        ; Un exclu est hors-jeu (le cours peut se finir sans lui) : il compte
        ; comme battu. Un eleve en retard reste "a venir" et empeche la victoire
        ; parfaite tant qu'il n'est pas entre (il est tire pour entrer quand plus
        ; personne n'est actif : ClassRevive, issue #1217).
        If Student_IsExcluded($i) Then ContinueLoop
        If Student_IsLate($i) Then Return False
        ; Absent aux toilettes (US #735) : il revient, le cours n'est pas fini.
        If Student_IsAtToilet($i) Then Return False
        If Int($g_aStudents[$i][$STUDENT_HP]) > 0 Then
            Return False
        EndIf
    Next
    Return True
EndFunc

; Objectifs bonus de la mission : un par eleve recu (issue #1187).
Func Mission_GetBonusObjectiveCount()
    Return BonusStudent_GetCount()
EndFunc

; Nombre de tours d'un cours : base 10, prolongé par le passif extra_turn
; (+1 tour par niveau, cumulatif) et d'un tour par objectif bonus.
Func Mission_GetSchoolTurnMax()
    Return 10 + Mission_GetBonusObjectiveCount() + SkillChoice_GetPassiveTotal("extra_turn")
EndFunc

Func Mission_GetTurnMax()
    If $g_tScene[$SCENE_ACTIVE_TYPE] <> $SCENE_TYPE_SCHOOL Then
        Return 1
    EndIf
    Return Mission_GetSchoolTurnMax()
EndFunc

Func Mission_GetRemainingRounds()
    Local $iRemaining = Int($g_tScene[$SCENE_TURN_MAX]) - Int($g_tScene[$SCENE_TURN_ELAPSED])
    If $iRemaining < 0 Then
        $iRemaining = 0
    EndIf
    Return $iRemaining
EndFunc

Func Mission_ResolveEndOfCourse($iWillAddTurns = 1)
    If Not Mission_HasActive() Then
        Return $MISSION_END_CAUSE_NONE
    EndIf

    If Int($g_tScene[$SCENE_PROF_HP]) <= 0 Then
        Return $MISSION_END_CAUSE_GAMEOVER
    EndIf

    If Mission_AreAllStudentsDefeated() Then
        Return $MISSION_END_CAUSE_VICTORY_PERFECT
    EndIf

    Local $iNewElapsed = Int($g_tScene[$SCENE_TURN_ELAPSED]) + Int($iWillAddTurns)
    If $iNewElapsed >= Int($g_tScene[$SCENE_TURN_MAX]) Then
        Return $MISSION_END_CAUSE_VICTORY_TIMEOUT
    EndIf

    Return $MISSION_END_CAUSE_NONE
EndFunc

Func Mission_ResetInClassCounters()
    $g_tScene[$SCENE_PROF_XP_EARNED_IN_CLASS] = 0
    For $i = 0 To UBound($g_aStudents) - 1
        $g_aStudents[$i][$STUDENT_GRADE_GAINED_IN_CLASS] = 0
    Next
EndFunc

Func Mission_DeriveEndOfCourseCauseFromState()
    Local $iCause = Int($g_tScene[$SCENE_PROF_MISSION_END_CAUSE])
    If $iCause = $MISSION_END_CAUSE_GAMEOVER Or _
            $iCause = $MISSION_END_CAUSE_VICTORY_TIMEOUT Or _
            $iCause = $MISSION_END_CAUSE_VICTORY_PERFECT Then
        Return $iCause
    EndIf
    Return $MISSION_END_CAUSE_NONE
EndFunc
