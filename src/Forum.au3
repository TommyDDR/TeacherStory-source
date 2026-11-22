#include-once
#include "ForumRules.au3"

; ============================================================================
; Forum de l'ecole : etat du joueur et cablage (issue #1265)
; ----------------------------------------------------------------------------
; Regles : ForumRules.au3. Ecran : ForumScreen.au3. Ici :
;   - reference (Game_Init) : poids des evenements (`forum_events`), modeles de
;     fils (`forum_templates`) et leurs messages (`forum_template_posts`),
;     astuces (`forum_tips`). Les auteurs sont les collegues du classement
;     (`ranking_teachers`, cf. Ranking.au3) ;
;   - sauvegarde : save.forum_threads (fils generes, valeurs resolues, lu / non
;     lu), save.forum_tips_read (astuces deja lues) et save.forum_pending
;     (evenements notes depuis la derniere mission validee, relus au chargement) ;
;   - evenements notes pendant la mission, ecrits aussitot dans save.forum_pending
;     pour survivre a un rechargement en cours de mission :
;       Forum_OnLevelReached : Teacher_ValidateLevelUp / Teacher_RefreshPendingLevelUp ;
;       Forum_OnItemUnlocked : CollectionItems_Unlock ;
;       Forum_OnRecordBeaten : Ranking_SubmitRecord (record deja etabli et battu) ;
;       Forum_OnRankingPlace / Forum_OnMonthClosed : Ranking_OnMissionValidated ;
;   - Forum_OnMissionValidated (Mission_ValidateAndGoHome, apres le classement) :
;     tire l'evenement puis le modele, cree le fil, elague.
; Les textes sont des cles i18n resolues au rendu avec les valeurs du fil.
; ============================================================================

Global Enum $FORUM_TPL_ID = 0, $FORUM_TPL_EVENT, $FORUM_TPL_KEY, $FORUM_TPL_TITLE_KEY, $FORUM_TPL_MAX
Global Enum $FORUM_POST_TEMPLATE = 0, $FORUM_POST_AUTHOR, $FORUM_POST_TEXT_KEY, $FORUM_POST_MAX
Global Enum $FORUM_TIP_ID = 0, $FORUM_TIP_AUTHOR, $FORUM_TIP_TITLE_KEY, $FORUM_TIP_TEXT_KEY, $FORUM_TIP_MIN_LEVEL, _
        $FORUM_TIP_MIN_MISSIONS, $FORUM_TIP_MAX
Global Enum $FORUM_THREAD_ID = 0, $FORUM_THREAD_TEMPLATE, $FORUM_THREAD_MISSION, $FORUM_THREAD_PARAMS, $FORUM_THREAD_READ, _
        $FORUM_THREAD_MAX
Global Enum $FORUM_PENDING_EVENT = 0, $FORUM_PENDING_KEY, $FORUM_PENDING_PARAMS, $FORUM_PENDING_MAX

; Reference.
Global $g_aForumEvents[0][2]
Global $g_aForumTemplates[0][$FORUM_TPL_MAX]
Global $g_aForumPosts[0][$FORUM_POST_MAX]
Global $g_aForumTips[0][$FORUM_TIP_MAX]
; Sauvegarde : fils du plus recent au plus ancien, astuces lues (id -> True).
Global $g_aForumThreads[0][$FORUM_THREAD_MAX]
Global $g_mForumTipsRead[]
; Evenements notes depuis la derniere mission validee (un par type d'evenement).
Global $g_aForumPending[0][$FORUM_PENDING_MAX]
; Fils et astuces non lus (pastille du bouton « Forums »).
Global $g_iForumUnreadCount = 0

;--- Donnees -----------------------------------------------------------------

; Reference (Game_Init).
Func Forum_LoadDefinitions()
    ReDim $g_aForumEvents[0][2]
    ReDim $g_aForumTemplates[0][$FORUM_TPL_MAX]
    ReDim $g_aForumPosts[0][$FORUM_POST_MAX]
    ReDim $g_aForumTips[0][$FORUM_TIP_MAX]
    If $g_hSaveDb = 0 Then Return False

    Local $hQuery = 0, $aRow, $n = 0
    If _SQLite_Query($g_hSaveDb, "SELECT event, weight FROM forum_events ORDER BY event", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aForumEvents[$n + 1][2]
            $g_aForumEvents[$n][0] = String($aRow[0])
            $g_aForumEvents[$n][1] = Int(Number($aRow[1]))
            $n += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    $n = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, event, event_key, title_key FROM forum_templates ORDER BY id", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aForumTemplates[$n + 1][$FORUM_TPL_MAX]
            $g_aForumTemplates[$n][$FORUM_TPL_ID] = Int(Number($aRow[0]))
            $g_aForumTemplates[$n][$FORUM_TPL_EVENT] = String($aRow[1])
            $g_aForumTemplates[$n][$FORUM_TPL_KEY] = String($aRow[2])
            $g_aForumTemplates[$n][$FORUM_TPL_TITLE_KEY] = String($aRow[3])
            $n += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    $n = 0
    If _SQLite_Query($g_hSaveDb, "SELECT template_id, author_id, text_key FROM forum_template_posts ORDER BY template_id, post_order", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aForumPosts[$n + 1][$FORUM_POST_MAX]
            $g_aForumPosts[$n][$FORUM_POST_TEMPLATE] = Int(Number($aRow[0]))
            $g_aForumPosts[$n][$FORUM_POST_AUTHOR] = Int(Number($aRow[1]))
            $g_aForumPosts[$n][$FORUM_POST_TEXT_KEY] = String($aRow[2])
            $n += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    $n = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, author_id, title_key, text_key, min_level, min_missions FROM forum_tips ORDER BY sort_order, id", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aForumTips[$n + 1][$FORUM_TIP_MAX]
            $g_aForumTips[$n][$FORUM_TIP_ID] = Int(Number($aRow[0]))
            $g_aForumTips[$n][$FORUM_TIP_AUTHOR] = Int(Number($aRow[1]))
            $g_aForumTips[$n][$FORUM_TIP_TITLE_KEY] = String($aRow[2])
            $g_aForumTips[$n][$FORUM_TIP_TEXT_KEY] = String($aRow[3])
            $g_aForumTips[$n][$FORUM_TIP_MIN_LEVEL] = Int(Number($aRow[4]))
            $g_aForumTips[$n][$FORUM_TIP_MIN_MISSIONS] = Int(Number($aRow[5]))
            $n += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf
    Return (UBound($g_aForumTemplates) > 0)
EndFunc

; Fils et astuces lues de la sauvegarde (Save_LoadGame).
Func Forum_Load()
    Forum_LoadPending()
    Forum_LoadThreads()
    Local $mEmpty[]
    $g_mForumTipsRead = $mEmpty
    If $g_hSaveDb <> 0 Then
        Local $hQuery = 0, $aRow
        If _SQLite_Query($g_hSaveDb, "SELECT tip_id FROM forum_tips_read", $hQuery) = $SQLITE_OK Then
            While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
                $g_mForumTipsRead[String(Int(Number($aRow[0])))] = True
            WEnd
            _SQLite_QueryFinalize($hQuery)
        EndIf
    EndIf
    Forum_RefreshUnread()
EndFunc

; Evenements notes avant le dernier rechargement (save.forum_pending).
Func Forum_LoadPending()
    ReDim $g_aForumPending[0][$FORUM_PENDING_MAX]
    If $g_hSaveDb = 0 Then Return
    Local $hQuery = 0, $aRow, $n = 0
    If _SQLite_Query($g_hSaveDb, "SELECT event, event_key, params FROM forum_pending ORDER BY event", $hQuery) <> $SQLITE_OK Then Return
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aForumPending[$n + 1][$FORUM_PENDING_MAX]
        $g_aForumPending[$n][$FORUM_PENDING_EVENT] = String($aRow[0])
        $g_aForumPending[$n][$FORUM_PENDING_KEY] = String($aRow[1])
        $g_aForumPending[$n][$FORUM_PENDING_PARAMS] = ForumRules_ParseParams(String($aRow[2]))
        $n += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

; Apres le fil d'une mission : oublie l'evenement tire ($iPick, -1 : aucun) et
; les evenements perissables ; les durables non tires restent notes pour la
; mission suivante (issue #1319).
Func Forum_ConsumePending($iPick)
    Local $iCount = UBound($g_aForumPending)
    Local $aKept[0][$FORUM_PENDING_MAX], $n = 0
    For $i = 0 To $iCount - 1
        Local $sEvent = $g_aForumPending[$i][$FORUM_PENDING_EVENT]
        Local $bKeep = ($i <> $iPick And ForumRules_IsEventKeptPending($sEvent))
        If $bKeep Then
            ReDim $aKept[$n + 1][$FORUM_PENDING_MAX]
            For $c = 0 To $FORUM_PENDING_MAX - 1
                $aKept[$n][$c] = $g_aForumPending[$i][$c]
            Next
            $n += 1
        ElseIf $g_hSaveDb <> 0 Then
            Save_Exec("DELETE FROM forum_pending WHERE event = " & Save_Quote($sEvent))
        EndIf
    Next
    $g_aForumPending = $aKept
EndFunc

Func Forum_LoadThreads()
    ReDim $g_aForumThreads[0][$FORUM_THREAD_MAX]
    If $g_hSaveDb = 0 Then Return
    Local $hQuery = 0, $aRow, $n = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, template_id, mission_number, params, is_read FROM forum_threads ORDER BY id DESC", $hQuery) <> $SQLITE_OK Then Return
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aForumThreads[$n + 1][$FORUM_THREAD_MAX]
        $g_aForumThreads[$n][$FORUM_THREAD_ID] = Int(Number($aRow[0]))
        $g_aForumThreads[$n][$FORUM_THREAD_TEMPLATE] = Int(Number($aRow[1]))
        $g_aForumThreads[$n][$FORUM_THREAD_MISSION] = Int(Number($aRow[2]))
        $g_aForumThreads[$n][$FORUM_THREAD_PARAMS] = String($aRow[3])
        $g_aForumThreads[$n][$FORUM_THREAD_READ] = (Int(Number($aRow[4])) <> 0)
        $n += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

Func Forum_GetThreadCount()
    Return UBound($g_aForumThreads)
EndFunc

Func Forum_GetUnreadCount()
    Return $g_iForumUnreadCount
EndFunc

; Ligne de $g_aForumTemplates du modele $iId, -1 si inconnu.
Func Forum_GetTemplateRow($iId)
    For $i = 0 To UBound($g_aForumTemplates) - 1
        If $g_aForumTemplates[$i][$FORUM_TPL_ID] = Int($iId) Then Return $i
    Next
    Return -1
EndFunc

; Lignes de $g_aForumPosts du modele $iId, dans l'ordre du fil.
Func Forum_GetTemplatePostRows($iId)
    Local $aOut[0]
    For $i = 0 To UBound($g_aForumPosts) - 1
        If $g_aForumPosts[$i][$FORUM_POST_TEMPLATE] <> Int($iId) Then ContinueLoop
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $i
    Next
    Return $aOut
EndFunc

; Nom affiche d'un auteur (0 = James, sinon id de `ranking_teachers`).
Func Forum_GetAuthorName($iAuthorId)
    If Int($iAuthorId) = $RANKING_JAMES_ID Then Return L10n_Get("Ranking_JamesName")
    Local $iRow = Ranking_GetRowById($iAuthorId)
    If $iRow < 0 Then Return L10n_Get("Forum_UnknownAuthor")
    Return String($g_aRankingTeachers[$iRow][$RANKING_T_NAME])
EndFunc

; Titre d'un fil genere, resolu avec ses valeurs.
Func Forum_GetThreadTitle($iThread)
    Local $iTpl = Forum_GetTemplateRow($g_aForumThreads[$iThread][$FORUM_THREAD_TEMPLATE])
    If $iTpl < 0 Then Return L10n_Get("Forum_MissingThread")
    Local $mParams = ForumRules_ParseParams($g_aForumThreads[$iThread][$FORUM_THREAD_PARAMS])
    Return L10n_Get($g_aForumTemplates[$iTpl][$FORUM_TPL_TITLE_KEY], $mParams)
EndFunc

; Auteur du premier message d'un fil genere (-1 si le modele a disparu).
Func Forum_GetThreadAuthor($iThread)
    Local $aPosts = Forum_GetTemplatePostRows($g_aForumThreads[$iThread][$FORUM_THREAD_TEMPLATE])
    If UBound($aPosts) = 0 Then Return -1
    Return $g_aForumPosts[$aPosts[0]][$FORUM_POST_AUTHOR]
EndFunc

;--- Astuces -----------------------------------------------------------------

; Lignes de $g_aForumTips debloquees, dans l'ordre de reference.
Func Forum_GetUnlockedTipRows()
    Local $aOut[0]
    Local $iLevel = Int($g_tScene[$SCENE_PROF_LEVEL])
    Local $iMissions = Save_GetCompletedMissionCount()
    For $i = 0 To UBound($g_aForumTips) - 1
        If Not ForumRules_IsTipUnlocked($g_aForumTips[$i][$FORUM_TIP_MIN_LEVEL], $g_aForumTips[$i][$FORUM_TIP_MIN_MISSIONS], $iLevel, $iMissions) Then ContinueLoop
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $i
    Next
    Return $aOut
EndFunc

Func Forum_IsTipRead($iTipId)
    Return MapExists($g_mForumTipsRead, String(Int($iTipId)))
EndFunc

;--- Lecture -----------------------------------------------------------------

Func Forum_MarkThreadRead($iThread)
    If $iThread < 0 Or $iThread >= UBound($g_aForumThreads) Then Return
    If $g_aForumThreads[$iThread][$FORUM_THREAD_READ] Then Return
    $g_aForumThreads[$iThread][$FORUM_THREAD_READ] = True
    If $g_hSaveDb <> 0 Then Save_Exec("UPDATE forum_threads SET is_read = 1 WHERE id = " & Int($g_aForumThreads[$iThread][$FORUM_THREAD_ID]))
    Forum_RefreshUnread()
EndFunc

Func Forum_MarkTipRead($iTipId)
    If Forum_IsTipRead($iTipId) Then Return
    $g_mForumTipsRead[String(Int($iTipId))] = True
    If $g_hSaveDb <> 0 Then Save_Exec("INSERT OR IGNORE INTO forum_tips_read (tip_id) VALUES (" & Int($iTipId) & ")")
    Forum_RefreshUnread()
EndFunc

; Recompte les fils non lus et les astuces debloquees non lues.
Func Forum_RefreshUnread()
    Local $iCount = 0
    For $i = 0 To UBound($g_aForumThreads) - 1
        If Not $g_aForumThreads[$i][$FORUM_THREAD_READ] Then $iCount += 1
    Next
    Local $aTips = Forum_GetUnlockedTipRows()
    For $i = 0 To UBound($aTips) - 1
        If Not Forum_IsTipRead($g_aForumTips[$aTips[$i]][$FORUM_TIP_ID]) Then $iCount += 1
    Next
    $g_iForumUnreadCount = $iCount
EndFunc

;--- Evenements --------------------------------------------------------------

; Note un evenement de partie ; un evenement du meme type deja note est remplace
; (le plus recent l'emporte : dernier niveau atteint, dernier objet...).
Func Forum_NoteEvent($sEvent, $sKey, $mParams)
    Local $iRow = -1
    For $i = 0 To UBound($g_aForumPending) - 1
        If $g_aForumPending[$i][$FORUM_PENDING_EVENT] = $sEvent Then $iRow = $i
    Next
    If $iRow < 0 Then
        $iRow = UBound($g_aForumPending)
        ReDim $g_aForumPending[$iRow + 1][$FORUM_PENDING_MAX]
    EndIf
    $g_aForumPending[$iRow][$FORUM_PENDING_EVENT] = $sEvent
    $g_aForumPending[$iRow][$FORUM_PENDING_KEY] = $sKey
    $g_aForumPending[$iRow][$FORUM_PENDING_PARAMS] = $mParams
    ; Ecrit aussitot : un rechargement avant la validation de la mission le relit.
    If $g_hSaveDb <> 0 Then
        Save_Exec("REPLACE INTO forum_pending (event, event_key, params) VALUES (" & _
                Save_Quote($sEvent) & ", " & Save_Quote($sKey) & ", " & Save_Quote(ForumRules_SerializeParams($mParams)) & ")")
    EndIf
EndFunc

; Niveau atteint : peut aussi debloquer une astuce.
Func Forum_OnLevelReached($iLevel)
    Forum_NoteEvent($FORUM_EVENT_LEVEL_UP, "", __L10n_P("level", Int($iLevel)))
    Forum_RefreshUnread()
EndFunc

Func Forum_OnItemUnlocked($iItemId)
    Local $sName = CollectionItems_GetNameById($iItemId)
    If $sName = "" Then Return
    Forum_NoteEvent($FORUM_EVENT_ITEM_UNLOCKED, "", __L10n_P("item", $sName))
EndFunc

; Record deja etabli puis battu : $sKey = cle du record, valeur mise en forme.
Func Forum_OnRecordBeaten($sKey, $fValue)
    Forum_NoteEvent($FORUM_EVENT_RECORD_BEATEN, $sKey, __L10n_P("value", Ranking_FormatRecordValue($sKey, $fValue)))
EndFunc

; Place de James avant / apres les scores de la mission (1 = premier).
Func Forum_OnRankingPlace($iBefore, $iAfter)
    If Not ForumRules_IsPlaceGained($iBefore, $iAfter) Then Return
    Forum_NoteEvent($FORUM_EVENT_RANKING_PLACE, ForumRules_GetPlaceKey($iAfter), __L10n_P("place", Int($iAfter)))
EndFunc

; Fin de mois : $iWinnerRow = ligne de $g_aRankingTeachers du vainqueur (0 = James).
Func Forum_OnMonthClosed($iWinnerRow, $iReward)
    If $iWinnerRow < 0 Then Return
    If $iWinnerRow = 0 Then
        Forum_NoteEvent($FORUM_EVENT_MONTH_WON, "", __L10n_P("budget", Int($iReward)))
    Else
        Forum_NoteEvent($FORUM_EVENT_MONTH_LOST, "", __L10n_P("name", $g_aRankingTeachers[$iWinnerRow][$RANKING_T_NAME]))
    EndIf
EndFunc

; Mission validee (Mission_ValidateAndGoHome, apres Ranking_OnMissionValidated) :
; un seul fil, tire parmi les evenements notes et la mission elle-meme.
Func Forum_OnMissionValidated()
    If $g_hSaveDb = 0 Then Return
    Local $mNone[]
    Forum_NoteEvent((Ranking_IsMissionInTime() ? $FORUM_EVENT_MISSION_DONE : $FORUM_EVENT_MISSION_LATE), "", $mNone)

    ; Evenement tire au poids parmi les notes qui ont au moins un modele.
    Local $iCount = UBound($g_aForumPending)
    Local $aWeights[$iCount]
    For $i = 0 To $iCount - 1
        $aWeights[$i] = 0
        If UBound(__Forum_GetMatchingTemplateIds($g_aForumPending[$i][$FORUM_PENDING_EVENT], $g_aForumPending[$i][$FORUM_PENDING_KEY])) > 0 Then
            $aWeights[$i] = __Forum_GetEventWeight($g_aForumPending[$i][$FORUM_PENDING_EVENT])
        EndIf
    Next
    Local $iPick = ForumRules_PickWeighted($aWeights, Random())
    If $iPick < 0 Then
        Forum_ConsumePending(-1)
        Return
    EndIf

    Local $aIds = __Forum_GetMatchingTemplateIds($g_aForumPending[$iPick][$FORUM_PENDING_EVENT], $g_aForumPending[$iPick][$FORUM_PENDING_KEY])
    Local $iRecentCount = UBound($g_aForumThreads)
    If $iRecentCount > $FORUM_RECENT_TEMPLATES Then $iRecentCount = $FORUM_RECENT_TEMPLATES
    Local $aRecent[$iRecentCount]
    For $i = 0 To $iRecentCount - 1
        $aRecent[$i] = $g_aForumThreads[$i][$FORUM_THREAD_TEMPLATE]
    Next
    Local $iTemplate = ForumRules_PickTemplate($aIds, $aRecent, Random())

    ; Valeurs du fil : celles de l'evenement, puis celles de la mission.
    Local $mParams = __Forum_GetMissionParams()
    Local $mEvent = $g_aForumPending[$iPick][$FORUM_PENDING_PARAMS]
    If IsMap($mEvent) Then
        For $sKey In MapKeys($mEvent)
            $mParams[$sKey] = $mEvent[$sKey]
        Next
    EndIf
    Local $sEvent = $g_aForumPending[$iPick][$FORUM_PENDING_EVENT]
    ; Evenement consomme, fil ajoute et elagage : un seul lot (issue #1411).
    Save_BeginTx()
    Forum_ConsumePending($iPick)

    Save_Exec("INSERT INTO forum_threads (template_id, mission_number, params, is_read) VALUES (" & _
            $iTemplate & ", " & (Save_GetCompletedMissionCount() + 1) & ", " & Save_Quote(ForumRules_SerializeParams($mParams)) & ", 0)")
    Local $iPrune = ForumRules_GetPruneCount(UBound($g_aForumThreads) + 1, $FORUM_MAX_THREADS)
    If $iPrune > 0 Then
        Save_Exec("DELETE FROM forum_threads WHERE id IN (SELECT id FROM forum_threads ORDER BY id ASC LIMIT " & $iPrune & ")")
    EndIf
    Save_CommitTx()
    Forum_LoadThreads()
    Forum_RefreshUnread()
    Log_Info("Forum : nouveau fil (" & $sEvent & ", modele " & $iTemplate & ")")
EndFunc

;--- Interne ------------------------------------------------------------------

Func __Forum_GetEventWeight($sEvent)
    For $i = 0 To UBound($g_aForumEvents) - 1
        If $g_aForumEvents[$i][0] = $sEvent Then Return $g_aForumEvents[$i][1]
    Next
    Return 0
EndFunc

Func __Forum_GetMatchingTemplateIds($sEvent, $sKey)
    Local $aOut[0]
    For $i = 0 To UBound($g_aForumTemplates) - 1
        If Not ForumRules_TemplateMatches($g_aForumTemplates[$i][$FORUM_TPL_EVENT], $g_aForumTemplates[$i][$FORUM_TPL_KEY], $sEvent, $sKey) Then ContinueLoop
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $g_aForumTemplates[$i][$FORUM_TPL_ID]
    Next
    Return $aOut
EndFunc

; Valeurs communes a tous les fils : classe, matiere, meilleur et pire eleve de
; la mission, moyenne de la classe.
Func __Forum_GetMissionParams()
    Local $mParams[]
    $mParams["class"] = Mission_GetClassDisplayName()
    $mParams["course"] = Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE])
    $mParams["best"] = ""
    $mParams["worst"] = ""
    $mParams["average"] = ""
    Local $iStudents = UBound($g_aStudents)
    If $iStudents = 0 Then Return $mParams
    Local $iBest = 0, $iWorst = 0
    Local $aGrades[$iStudents]
    For $s = 0 To $iStudents - 1
        $aGrades[$s] = Number($g_aStudents[$s][$STUDENT_GRADE])
        If $aGrades[$s] > $aGrades[$iBest] Then $iBest = $s
        If $aGrades[$s] < $aGrades[$iWorst] Then $iWorst = $s
    Next
    $mParams["best"] = String($g_aStudents[$iBest][$STUDENT_NAME])
    $mParams["worst"] = String($g_aStudents[$iWorst][$STUDENT_NAME])
    $mParams["average"] = L10n_Get("Ranking_GradeValue", __L10n_P("grade", RankingRules_FormatGrade(RankingRules_Average($aGrades))))
    Return $mParams
EndFunc
