#include-once
#include "RankingRules.au3"

; ============================================================================
; Classement : etat du joueur et cablage (issue #1264)
; ----------------------------------------------------------------------------
; Regles : RankingRules.au3. Ecran : RankingScreen.au3. Ici :
;   - reference : collegues de `ranking_teachers` (Game_Init) ; James occupe la
;     ligne 0 du tableau $g_aRankingTeachers ;
;   - sauvegarde : save.ranking_scores (score de la periode, titres, dernier
;     gain), save.ranking_state (periode, missions de la periode, serie dans les
;     temps, dernier vainqueur), save.records et save.honor_roll ;
;   - evenements :
;       Ranking_OnMissionValidated : Mission_ValidateAndGoHome, seul point de
;         cloture d'une mission (scores, fin de mois, records, tableau d'honneur) ;
;       Ranking_OnCourseEnded : MissionEnd_Trigger (eleves battus en un cours) ;
;       Ranking_OnStudentEtatPosed : State_AddActiveState (eleves endormis en
;         meme temps).
; Les records et le tableau d'honneur ne sont relus qu'a l'ouverture de l'ecran.
; ============================================================================

Global Enum $RANKING_T_ID = 0, $RANKING_T_ORDER, $RANKING_T_NAME, $RANKING_T_PROFILE, $RANKING_T_SPRITE, _
        $RANKING_T_CHARACTER, $RANKING_T_MIN, $RANKING_T_MAX_FACTOR, $RANKING_T_TREND, $RANKING_T_FLOOR, $RANKING_T_CEIL, _
        $RANKING_T_JACKPOT_PCT, $RANKING_T_JACKPOT_MULT, $RANKING_T_SCORE, $RANKING_T_TITLES, $RANKING_T_LAST_GAIN, _
        $RANKING_T_LAST_MONTH, $RANKING_T_MAX

; Id de James dans save.ranking_scores (les collegues partent de 1).
Global Const $RANKING_JAMES_ID = 0

; Ligne 0 = James, puis les collegues dans l'ordre de reference.
Global $g_aRankingTeachers[1][$RANKING_T_MAX]
Global $g_iRankingPeriod = 0
Global $g_iRankingMissionsInPeriod = 0
Global $g_iRankingInTimeStreak = 0
; Id du dernier professeur du mois (-1 : aucune periode close).
Global $g_iRankingLastWinner = -1
; Prime du mois gagnee par James et pas encore versee : elle l'est a la fermeture
; du message de fin de mois (issue #1319). Sauvegardee : une partie quittee avant
; rouvre le message au chargement.
Global $g_iRankingPendingReward = 0
; Message de la prime deja affiche ou en file : un second chargement de la
; sauvegarde ne le redouble pas.
Global $g_bRankingRewardMessageShown = False
; Son du versement de la prime.
Global Const $RANKING_REWARD_SFX = "assets/sounds/sfx/85__SFX_grabItem.wav"
; Records relus a l'ouverture de l'ecran : cle -> valeur.
Global $g_mRankingRecords[]
; XP de mission vraiment recue par James (bornee au niveau maximum du grade,
; issue #1365), posee par le bilan au credit, lue puis remise a -1 a la
; validation. -1 : inconnue (partie rechargee entre les deux).
Global $g_iRankingJamesCreditedXp = -1

;--- Donnees -----------------------------------------------------------------

; XP de mission que James vient de recevoir (bilan, au credit de la recompense).
Func Ranking_SetJamesCreditedXp($iXp)
    $g_iRankingJamesCreditedXp = Int($iXp)
EndFunc

; Reference `ranking_teachers` (Game_Init). Les scores sont remis a zero : ceux
; de la sauvegarde arrivent par Ranking_Load.
Func Ranking_LoadDefinitions()
    ReDim $g_aRankingTeachers[1][$RANKING_T_MAX]
    __Ranking_InitRow(0, $RANKING_JAMES_ID, 0, "", "", "")
    If $g_hSaveDb = 0 Then Return False
    Local $hQuery = 0, $aRow, $iCount = 1
    If _SQLite_Query($g_hSaveDb, "SELECT id, sort_order, name, profile, sprite, factor_min, factor_max, trend, " & _
            "factor_floor, factor_ceil, jackpot_pct, jackpot_mult, character_key FROM ranking_teachers ORDER BY sort_order, id", $hQuery) <> $SQLITE_OK Then Return False
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aRankingTeachers[$iCount + 1][$RANKING_T_MAX]
        __Ranking_InitRow($iCount, Int(Number($aRow[0])), Int(Number($aRow[1])), String($aRow[2]), String($aRow[3]), String($aRow[4]))
        $g_aRankingTeachers[$iCount][$RANKING_T_MIN] = Int(Number($aRow[5]))
        $g_aRankingTeachers[$iCount][$RANKING_T_MAX_FACTOR] = Int(Number($aRow[6]))
        $g_aRankingTeachers[$iCount][$RANKING_T_TREND] = Int(Number($aRow[7]))
        $g_aRankingTeachers[$iCount][$RANKING_T_FLOOR] = Int(Number($aRow[8]))
        $g_aRankingTeachers[$iCount][$RANKING_T_CEIL] = Int(Number($aRow[9]))
        $g_aRankingTeachers[$iCount][$RANKING_T_JACKPOT_PCT] = Int(Number($aRow[10]))
        $g_aRankingTeachers[$iCount][$RANKING_T_JACKPOT_MULT] = Int(Number($aRow[11]))
        $g_aRankingTeachers[$iCount][$RANKING_T_CHARACTER] = String($aRow[12])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 1)
EndFunc

; Scores et etat de la periode (Save_LoadGame). Sauvegarde neuve : tout a zero.
Func Ranking_Load()
    For $i = 0 To UBound($g_aRankingTeachers) - 1
        $g_aRankingTeachers[$i][$RANKING_T_SCORE] = 0
        $g_aRankingTeachers[$i][$RANKING_T_TITLES] = 0
        $g_aRankingTeachers[$i][$RANKING_T_LAST_GAIN] = 0
        $g_aRankingTeachers[$i][$RANKING_T_LAST_MONTH] = 0
    Next
    $g_iRankingPeriod = 0
    $g_iRankingMissionsInPeriod = 0
    $g_iRankingInTimeStreak = 0
    $g_iRankingLastWinner = -1
    $g_iRankingPendingReward = 0
    If $g_hSaveDb = 0 Then Return

    Local $hQuery = 0, $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT teacher_id, score, titles, last_gain, last_month_score FROM ranking_scores", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            Local $iRow = Ranking_GetRowById(Int(Number($aRow[0])))
            If $iRow < 0 Then ContinueLoop
            $g_aRankingTeachers[$iRow][$RANKING_T_SCORE] = Int(Number($aRow[1]))
            $g_aRankingTeachers[$iRow][$RANKING_T_TITLES] = Int(Number($aRow[2]))
            $g_aRankingTeachers[$iRow][$RANKING_T_LAST_GAIN] = Int(Number($aRow[3]))
            $g_aRankingTeachers[$iRow][$RANKING_T_LAST_MONTH] = Int(Number($aRow[4]))
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    Local $aState
    If _SQLite_QuerySingleRow($g_hSaveDb, "SELECT period, missions_in_period, in_time_streak, last_winner, pending_reward FROM ranking_state WHERE slot = 1", $aState) = $SQLITE_OK Then
        $g_iRankingPeriod = Int(Number($aState[0]))
        $g_iRankingMissionsInPeriod = Int(Number($aState[1]))
        $g_iRankingInTimeStreak = Int(Number($aState[2]))
        $g_iRankingLastWinner = Int(Number($aState[3]))
        $g_iRankingPendingReward = Int(Number($aState[4]))
    EndIf
    ; Partie quittee avant d'avoir ferme le message de la prime : il revient, et la
    ; prime part a sa fermeture.
    If $g_iRankingPendingReward > 0 Then __Ranking_ShowMonthMessage()
EndFunc

; Ligne de $g_aRankingTeachers du professeur $iId, -1 si inconnu.
Func Ranking_GetRowById($iId)
    For $i = 0 To UBound($g_aRankingTeachers) - 1
        If Int($g_aRankingTeachers[$i][$RANKING_T_ID]) = Int($iId) Then Return $i
    Next
    Return -1
EndFunc

Func Ranking_GetTeacherCount()
    Return UBound($g_aRankingTeachers)
EndFunc

; Le mois precedent a-t-il un tableau final (au moins une periode close) ?
Func Ranking_HasLastMonth()
    Return ($g_iRankingPeriod > 0)
EndFunc

; Index des lignes dans l'ordre du tableau final du mois precedent : score final
; decroissant, ordre de reference a egalite (le meme departage que le vainqueur ;
; les titres, eux, comptent deja le titre du mois).
Func Ranking_GetLastMonthOrder()
    Local $iCount = UBound($g_aRankingTeachers)
    Local $aScores[$iCount], $aTitles[$iCount], $aOrder[$iCount]
    For $i = 0 To $iCount - 1
        $aScores[$i] = $g_aRankingTeachers[$i][$RANKING_T_LAST_MONTH]
        $aTitles[$i] = 0
        $aOrder[$i] = $g_aRankingTeachers[$i][$RANKING_T_ORDER]
    Next
    Return RankingRules_SortByScore($aScores, $aTitles, $aOrder)
EndFunc

; Nom affiche d'une ligne de $g_aRankingTeachers.
Func Ranking_GetTeacherName($iRow)
    If Int($g_aRankingTeachers[$iRow][$RANKING_T_ID]) = $RANKING_JAMES_ID Then Return L10n_Get("Ranking_JamesName")
    Return String($g_aRankingTeachers[$iRow][$RANKING_T_NAME])
EndFunc

; Index des lignes dans l'ordre d'affichage (score decroissant).
Func Ranking_GetDisplayOrder()
    Local $iCount = UBound($g_aRankingTeachers)
    Local $aScores[$iCount], $aTitles[$iCount], $aOrder[$iCount]
    For $i = 0 To $iCount - 1
        $aScores[$i] = $g_aRankingTeachers[$i][$RANKING_T_SCORE]
        $aTitles[$i] = $g_aRankingTeachers[$i][$RANKING_T_TITLES]
        $aOrder[$i] = $g_aRankingTeachers[$i][$RANKING_T_ORDER]
    Next
    Return RankingRules_SortByScore($aScores, $aTitles, $aOrder)
EndFunc

; Missions restantes avant la fin de la periode en cours.
Func Ranking_GetMissionsLeftInPeriod()
    Local $iLeft = $RANKING_PERIOD_MISSIONS - $g_iRankingMissionsInPeriod
    If $iLeft < 1 Then $iLeft = 1
    Return $iLeft
EndFunc

; Records de la sauvegarde (a l'ouverture de l'ecran).
Func Ranking_LoadRecords()
    Local $mEmpty[]
    $g_mRankingRecords = $mEmpty
    If $g_hSaveDb = 0 Then Return
    Local $hQuery = 0, $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT record_key, value FROM records", $hQuery) <> $SQLITE_OK Then Return
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        $g_mRankingRecords[String($aRow[0])] = Number($aRow[1])
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

; Record $sKey charge par Ranking_LoadRecords ; False s'il n'est pas etabli.
Func Ranking_GetRecord($sKey, ByRef $fValue)
    If Not MapExists($g_mRankingRecords, $sKey) Then Return False
    $fValue = $g_mRankingRecords[$sKey]
    Return True
EndFunc

; Tableau d'honneur de la sauvegarde. Lignes : prenom, nom, caractere, classe,
; note. $aBest dans l'ordre decroissant des notes, $aWorst croissant.
Func Ranking_LoadHonorRoll(ByRef $aBest, ByRef $aWorst)
    Local $aRows[0][5], $aGrades[0], $aIds[0]
    If $g_hSaveDb <> 0 Then
        Local $hQuery = 0, $aRow, $iCount = 0
        If _SQLite_Query($g_hSaveDb, "SELECT id, first_name, last_name, character_id, class_name, grade FROM honor_roll", $hQuery) = $SQLITE_OK Then
            While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
                ReDim $aRows[$iCount + 1][5]
                ReDim $aGrades[$iCount + 1]
                ReDim $aIds[$iCount + 1]
                $aIds[$iCount] = Int(Number($aRow[0]))
                $aRows[$iCount][0] = String($aRow[1])
                $aRows[$iCount][1] = String($aRow[2])
                $aRows[$iCount][2] = Int(Number($aRow[3]))
                $aRows[$iCount][3] = String($aRow[4])
                $aRows[$iCount][4] = Number($aRow[5])
                $aGrades[$iCount] = $aRows[$iCount][4]
                $iCount += 1
            WEnd
            _SQLite_QueryFinalize($hQuery)
        EndIf
    EndIf

    Local $aBestIdx, $aWorstIdx
    RankingRules_SelectHonorRoll($aGrades, $aIds, $RANKING_HONOR_SIZE, $aBestIdx, $aWorstIdx)
    $aBest = __Ranking_PickRows($aRows, $aBestIdx)
    $aWorst = __Ranking_PickRows($aRows, $aWorstIdx)
EndFunc

;--- Evenements --------------------------------------------------------------

; Mission validee (Mission_ValidateAndGoHome, avant la cloture) : scores du mois,
; eventuelle fin de mois (message, prime versee a sa fermeture), records et
; tableau d'honneur.
Func Ranking_OnMissionValidated()
    If $g_hSaveDb = 0 Then Return

    Local $iCoursesTaken = Ranking_GetCoursesTaken()
    Local $bInTime = Ranking_IsMissionInTime()

    ; --- Professeur du mois ---
    ; Place de James avant la mission, pour le forum (issue #1265).
    Local $iPlaceBefore = Ranking_GetJamesPlace()
    ; Recompense de reference avec le bonus de Noel (#1390), comme celle de James :
    ; le bonus ne change pas l'ecart au classement.
    Local $iRefXp = Mission_GetBoostedXpReward($g_tMission[$MISSION_XP_REWARD])
    $g_aRankingTeachers[0][$RANKING_T_LAST_GAIN] = RankingRules_GetJamesGain(Mission_GetCurrentXpReward(), _
            $g_iRankingJamesCreditedXp, Progression_IsTeacherAtGradeCap())
    $g_iRankingJamesCreditedXp = -1
    For $i = 1 To UBound($g_aRankingTeachers) - 1
        Local $iLo, $iHi
        RankingRules_GetFactorRange($g_aRankingTeachers[$i][$RANKING_T_MIN], $g_aRankingTeachers[$i][$RANKING_T_MAX_FACTOR], _
                $g_aRankingTeachers[$i][$RANKING_T_TREND], $g_aRankingTeachers[$i][$RANKING_T_FLOOR], _
                $g_aRankingTeachers[$i][$RANKING_T_CEIL], $g_iRankingPeriod, $iLo, $iHi)
        $g_aRankingTeachers[$i][$RANKING_T_LAST_GAIN] = RankingRules_ComputeGain($iRefXp, $iLo, $iHi, _
                $g_aRankingTeachers[$i][$RANKING_T_JACKPOT_PCT], $g_aRankingTeachers[$i][$RANKING_T_JACKPOT_MULT], _
                Random(), Random(0, 99, 1))
    Next
    For $i = 0 To UBound($g_aRankingTeachers) - 1
        $g_aRankingTeachers[$i][$RANKING_T_SCORE] += $g_aRankingTeachers[$i][$RANKING_T_LAST_GAIN]
    Next
    $g_iRankingMissionsInPeriod += 1
    Forum_OnRankingPlace($iPlaceBefore, Ranking_GetJamesPlace())

    Local $bMonthClosed = False
    If RankingRules_IsPeriodComplete($g_iRankingMissionsInPeriod) Then
        __Ranking_ClosePeriod()
        $bMonthClosed = True
    EndIf

    ; --- Records ---
    $g_iRankingInTimeStreak = RankingRules_NextInTimeStreak($g_iRankingInTimeStreak, $bInTime)
    Ranking_SubmitRecord($RANKING_RECORD_IN_TIME_STREAK, $g_iRankingInTimeStreak)
    Ranking_SubmitRecord($RANKING_RECORD_SHORTEST_MISSION, $iCoursesTaken)
    Local $fDone = 0
    __Ranking_ReadRecord($RANKING_RECORD_MISSIONS_DONE, $fDone)
    __Ranking_WriteRecord($RANKING_RECORD_MISSIONS_DONE, Int($fDone) + 1)

    Local $iStudents = UBound($g_aStudents)
    If $iStudents > 0 Then
        Local $aGrades[$iStudents]
        For $s = 0 To $iStudents - 1
            $aGrades[$s] = Number($g_aStudents[$s][$STUDENT_GRADE])
        Next
        Ranking_SubmitRecord($RANKING_RECORD_BEST_CLASS_AVERAGE, Round(RankingRules_Average($aGrades), 2))
        __Ranking_AddToHonorRoll()
    EndIf

    __Ranking_SaveScores()
    Log_Info("Classement : mission " & $g_iRankingMissionsInPeriod & "/" & $RANKING_PERIOD_MISSIONS & _
            " du mois " & ($g_iRankingPeriod + 1) & ", James +" & $g_aRankingTeachers[0][$RANKING_T_LAST_GAIN])

    If $bMonthClosed Then __Ranking_ShowMonthMessage()
EndFunc

; Fermeture du message de fin de mois (MessageOverlay_Close) : la prime de James
; est versee maintenant, avec son son (issue #1319).
Func Ranking_OnMonthMessageClosed()
    If $g_iRankingPendingReward <= 0 Then Return
    Local $iReward = $g_iRankingPendingReward
    $g_iRankingPendingReward = 0
    $g_bRankingRewardMessageShown = False
    Budget_Earn($iReward)
    Sound_PlaySfx($RANKING_REWARD_SFX)
    If $g_hSaveDb <> 0 Then
        __Ranking_SaveScores()
        Save_SaveTeacherState()
    EndIf
    Log_Info("Classement : prime du mois versee, +" & $iReward & " budget")
EndFunc

; Fin de cours (MissionEnd_Trigger) : record d'eleves battus en un cours.
Func Ranking_OnCourseEnded()
    If Not Mission_HasActive() Then Return
    Ranking_SubmitRecord($RANKING_RECORD_MAX_BEATEN, Mission_GetDefeatedStudentCount())
EndFunc

; Nouvel etat pose sur un eleve (State_AddActiveState) : record d'eleves endormis
; en meme temps. Aussi rejoue au chargement d'un cours, sans effet (egalite).
Func Ranking_OnStudentEtatPosed($iEtatId)
    If Int($iEtatId) <> $STUDENT_ETAT_ID_ASLEEP Then Return
    If Not Mission_HasActive() Or Not Scene_IsSchool() Then Return
    Local $mAsleep[]
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) = $STUDENT_ETAT_ID_ASLEEP Then
            $mAsleep[String(Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID]))] = True
        EndIf
    Next
    Ranking_SubmitRecord($RANKING_RECORD_MAX_ASLEEP, UBound(MapKeys($mAsleep)))
EndFunc

; Propose $fValue pour le record $sKey : ecrit seulement s'il le bat.
Func Ranking_SubmitRecord($sKey, $fValue)
    If $g_hSaveDb = 0 Then Return False
    Local $fOld = 0
    Local $bHasOld = __Ranking_ReadRecord($sKey, $fOld)
    If Not RankingRules_IsRecordBeaten($sKey, $fValue, $fOld, $bHasOld) Then Return False
    __Ranking_WriteRecord($sKey, $fValue)
    ; Le forum parle aussi d'un premier record (issue #1319), sauf d'une serie
    ; d'une seule mission dans les temps : ce n'est pas encore une serie.
    If $bHasOld Or $sKey <> $RANKING_RECORD_IN_TIME_STREAK Then Forum_OnRecordBeaten($sKey, $fValue)
    Return True
EndFunc

; Cours pris par la mission en cours, celui qui se termine compris.
Func Ranking_GetCoursesTaken()
    Local $iCoursesTaken = Int($g_tMission[$MISSION_COURSES_ELAPSED])
    If Scene_IsSchool() Then $iCoursesTaken += 1
    Return $iCoursesTaken
EndFunc

; La mission en cours finit-elle dans les temps (pas d'heures sup) ?
Func Ranking_IsMissionInTime()
    Return (Ranking_GetCoursesTaken() <= Int($g_tMission[$MISSION_MAX_ROUNDS]))
EndFunc

; Place de James dans le classement du mois (1 = premier).
Func Ranking_GetJamesPlace()
    Local $aOrder = Ranking_GetDisplayOrder()
    For $i = 0 To UBound($aOrder) - 1
        If $aOrder[$i] = 0 Then Return $i + 1
    Next
    Return UBound($aOrder)
EndFunc

; Valeur d'un record mise en forme (« 14,5/20 », « 3 cours », « 4 eleves »...).
Func Ranking_FormatRecordValue($sKey, $fValue)
    Switch $sKey
        Case $RANKING_RECORD_BEST_CLASS_AVERAGE
            Return L10n_Get("Ranking_GradeValue", __L10n_P("grade", RankingRules_FormatGrade($fValue)))
        Case $RANKING_RECORD_SHORTEST_MISSION
            Return L10n_Get((Int($fValue) > 1 ? "Ranking_CoursesPlural" : "Ranking_CoursesSingular"), __L10n_P("n", Int($fValue)))
        Case $RANKING_RECORD_IN_TIME_STREAK
            Return L10n_Get((Int($fValue) > 1 ? "Ranking_MissionsPlural" : "Ranking_MissionsSingular"), __L10n_P("n", Int($fValue)))
        Case $RANKING_RECORD_MAX_ASLEEP, $RANKING_RECORD_MAX_BEATEN
            Return L10n_Get((Int($fValue) > 1 ? "Ranking_StudentsPlural" : "Ranking_StudentsSingular"), __L10n_P("n", Int($fValue)))
    EndSwitch
    Return String(Int($fValue))
EndFunc

;--- Interne ------------------------------------------------------------------

Func __Ranking_InitRow($i, $iId, $iOrder, $sName, $sProfile, $sSprite)
    $g_aRankingTeachers[$i][$RANKING_T_ID] = $iId
    $g_aRankingTeachers[$i][$RANKING_T_ORDER] = $iOrder
    $g_aRankingTeachers[$i][$RANKING_T_NAME] = $sName
    $g_aRankingTeachers[$i][$RANKING_T_PROFILE] = $sProfile
    $g_aRankingTeachers[$i][$RANKING_T_SPRITE] = $sSprite
    $g_aRankingTeachers[$i][$RANKING_T_CHARACTER] = ""
    $g_aRankingTeachers[$i][$RANKING_T_MIN] = 100
    $g_aRankingTeachers[$i][$RANKING_T_MAX_FACTOR] = 100
    $g_aRankingTeachers[$i][$RANKING_T_TREND] = 0
    $g_aRankingTeachers[$i][$RANKING_T_FLOOR] = 100
    $g_aRankingTeachers[$i][$RANKING_T_CEIL] = 100
    $g_aRankingTeachers[$i][$RANKING_T_JACKPOT_PCT] = 0
    $g_aRankingTeachers[$i][$RANKING_T_JACKPOT_MULT] = 100
    $g_aRankingTeachers[$i][$RANKING_T_SCORE] = 0
    $g_aRankingTeachers[$i][$RANKING_T_TITLES] = 0
    $g_aRankingTeachers[$i][$RANKING_T_LAST_GAIN] = 0
    $g_aRankingTeachers[$i][$RANKING_T_LAST_MONTH] = 0
EndFunc

; Fin de mois : scores finaux gardes pour le tableau final, titre au premier,
; prime de James mise en attente s'il l'est (versee a la fermeture du message),
; scores remis a zero.
Func __Ranking_ClosePeriod()
    Local $iCount = UBound($g_aRankingTeachers)
    Local $aScores[$iCount], $aOrder[$iCount]
    For $i = 0 To $iCount - 1
        $aScores[$i] = $g_aRankingTeachers[$i][$RANKING_T_SCORE]
        $aOrder[$i] = $g_aRankingTeachers[$i][$RANKING_T_ORDER]
        $g_aRankingTeachers[$i][$RANKING_T_LAST_MONTH] = $g_aRankingTeachers[$i][$RANKING_T_SCORE]
    Next
    Local $iWinner = RankingRules_GetWinnerIndex($aScores, $aOrder)
    If $iWinner >= 0 Then
        Forum_OnMonthClosed($iWinner, RankingRules_GetMonthReward(Progression_GetEffectiveGrade()))
        $g_aRankingTeachers[$iWinner][$RANKING_T_TITLES] += 1
        $g_iRankingLastWinner = Int($g_aRankingTeachers[$iWinner][$RANKING_T_ID])
        If $iWinner = 0 Then
            $g_iRankingPendingReward += RankingRules_GetMonthReward(Progression_GetEffectiveGrade())
            Log_Info("Classement : James professeur du mois, prime de " & $g_iRankingPendingReward & " a verser")
        Else
            Log_Info("Classement : " & $g_aRankingTeachers[$iWinner][$RANKING_T_NAME] & " professeur du mois")
        EndIf
    EndIf
    For $i = 0 To $iCount - 1
        $g_aRankingTeachers[$i][$RANKING_T_SCORE] = 0
    Next
    $g_iRankingPeriod += 1
    $g_iRankingMissionsInPeriod = 0
EndFunc

; Message de fin de mois : vainqueur, place de James et tableau final. Si James a
; gagne, la prime est versee a sa fermeture.
Func __Ranking_ShowMonthMessage()
    If $g_iRankingPendingReward > 0 Then
        If $g_bRankingRewardMessageShown Then Return
        $g_bRankingRewardMessageShown = True
    EndIf
    Local $aOrder = Ranking_GetLastMonthOrder()
    Local $iCount = UBound($aOrder)
    If $iCount = 0 Then Return
    Local $iPlace = $iCount
    For $i = 0 To $iCount - 1
        If $aOrder[$i] = 0 Then $iPlace = $i + 1
    Next

    Local $sHtml
    If $iPlace = 1 Then
        Local $iReward = $g_iRankingPendingReward
        If $iReward <= 0 Then $iReward = RankingRules_GetMonthReward(Progression_GetEffectiveGrade())
        ; Prime affichee = prime creditee a la fermeture (bonus de Noel, #1390).
        $sHtml = L10n_Get("Ranking_MonthWon", __L10n_P("budget", Budget_GetEarnedAmount($iReward)))
    Else
        Local $mParams[]
        $mParams["name"] = Ranking_GetTeacherName($aOrder[0])
        $mParams["place"] = $iPlace
        $mParams["total"] = $iCount
        $sHtml = L10n_Get("Ranking_MonthLost", $mParams)
    EndIf
    $sHtml &= "<br><br>" & L10n_Get("Ranking_MonthTableTitle")
    For $i = 0 To $iCount - 1
        Local $iRow = $aOrder[$i]
        Local $mLine[]
        $mLine["place"] = $i + 1
        $mLine["name"] = Ranking_GetTeacherName($iRow)
        $mLine["score"] = Int($g_aRankingTeachers[$iRow][$RANKING_T_LAST_MONTH])
        Local $sLine = L10n_Get("Ranking_MonthTableLine", $mLine)
        ; La ligne de James ressort en blanc.
        If $iRow = 0 Then $sLine = "**" & $sLine & "**"
        $sHtml &= "<br>" & $sLine
    Next
    MessageOverlay_Show(HtmlText_ToColorMarkup($sHtml, "[0xAFBAC7]", "[0xFFFFFF]"), _
            ($g_iRankingPendingReward > 0 ? "Ranking_OnMonthMessageClosed" : ""))
EndFunc

Func __Ranking_SaveScores()
    Save_BeginTx()
    For $i = 0 To UBound($g_aRankingTeachers) - 1
        Save_Exec("REPLACE INTO ranking_scores (teacher_id, score, titles, last_gain, last_month_score) VALUES (" & _
                Int($g_aRankingTeachers[$i][$RANKING_T_ID]) & ", " & Int($g_aRankingTeachers[$i][$RANKING_T_SCORE]) & ", " & _
                Int($g_aRankingTeachers[$i][$RANKING_T_TITLES]) & ", " & Int($g_aRankingTeachers[$i][$RANKING_T_LAST_GAIN]) & ", " & _
                Int($g_aRankingTeachers[$i][$RANKING_T_LAST_MONTH]) & ")")
    Next
    Save_Exec("REPLACE INTO ranking_state (slot, period, missions_in_period, in_time_streak, last_winner, pending_reward) VALUES (1, " & _
            Int($g_iRankingPeriod) & ", " & Int($g_iRankingMissionsInPeriod) & ", " & Int($g_iRankingInTimeStreak) & ", " & _
            Int($g_iRankingLastWinner) & ", " & Int($g_iRankingPendingReward) & ")")
    Save_CommitTx()
EndFunc

Func __Ranking_ReadRecord($sKey, ByRef $fValue)
    Local $aRow
    If _SQLite_QuerySingleRow($g_hSaveDb, "SELECT value FROM records WHERE record_key = " & Save_Quote($sKey), $aRow) <> $SQLITE_OK Then Return False
    If Not IsArray($aRow) Or UBound($aRow) < 1 Or String($aRow[0]) = "" Then Return False
    $fValue = Number($aRow[0])
    Return True
EndFunc

Func __Ranking_WriteRecord($sKey, $fValue)
    Save_Exec("REPLACE INTO records (record_key, value) VALUES (" & Save_Quote($sKey) & ", " & _
            StringReplace(String(Number($fValue)), ",", ".") & ")")
EndFunc

; Eleves de la mission au tableau d'honneur, puis elagage aux meilleurs et aux
; pires (les autres ne reapparaitront jamais : on ne garde que ceux-la).
Func __Ranking_AddToHonorRoll()
    Local $iMissionId = Int($g_tMission[$MISSION_ID])
    Local $sClass = Mission_GetClassDisplayName()
    Save_BeginTx()
    For $s = 0 To UBound($g_aStudents) - 1
        Save_Exec("INSERT INTO honor_roll (mission_id, first_name, last_name, character_id, class_name, grade) VALUES (" & _
                $iMissionId & ", " & Save_Quote(String($g_aStudents[$s][$STUDENT_NAME])) & ", " & _
                Save_Quote(String($g_aStudents[$s][$STUDENT_LAST_NAME])) & ", " & Int($g_aStudents[$s][$STUDENT_CHARACTER_ID]) & ", " & _
                Save_Quote($sClass) & ", " & StringReplace(String(Number($g_aStudents[$s][$STUDENT_GRADE])), ",", ".") & ")")
    Next
    Save_CommitTx()

    Local $aGrades[0], $aIds[0], $hQuery = 0, $aRow, $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, grade FROM honor_roll", $hQuery) <> $SQLITE_OK Then Return
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aIds[$iCount + 1]
        ReDim $aGrades[$iCount + 1]
        $aIds[$iCount] = Int(Number($aRow[0]))
        $aGrades[$iCount] = Number($aRow[1])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    Local $aBest, $aWorst
    RankingRules_SelectHonorRoll($aGrades, $aIds, $RANKING_HONOR_SIZE, $aBest, $aWorst)
    If UBound($aBest) + UBound($aWorst) >= $iCount Then Return
    Local $sKeep = ""
    For $i = 0 To UBound($aBest) - 1
        $sKeep &= ($sKeep = "" ? "" : ",") & $aIds[$aBest[$i]]
    Next
    For $i = 0 To UBound($aWorst) - 1
        $sKeep &= ($sKeep = "" ? "" : ",") & $aIds[$aWorst[$i]]
    Next
    Save_Exec("DELETE FROM honor_roll WHERE id NOT IN (" & $sKeep & ")")
EndFunc

Func __Ranking_PickRows(ByRef $aRows, ByRef $aIdx)
    Local $iCount = UBound($aIdx)
    Local $aOut[$iCount][5]
    For $i = 0 To $iCount - 1
        For $c = 0 To 4
            $aOut[$i][$c] = $aRows[$aIdx[$i]][$c]
        Next
    Next
    Return $aOut
EndFunc
