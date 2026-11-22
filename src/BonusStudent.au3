#include-once

; Envoi d'eleves (issue #1187) : l'eleve recu, son objectif bonus, son entree en
; classe et sa recompense. Les choix purs vivent dans BonusStudentRules.au3.
;
; Le jeu n'a pas de multijoueur : le bouton « Envoyer un eleve » fait recevoir
; aussitot un nouvel eleve a la classe de la mission. Il remplit un des deux
; emplacements « Objectif bonus », ajoute un tour a chaque cours et un cours a la
; mission (Mission_GetBonusObjectiveCount, MISSION_MAX_ROUNDS).
;
; L'eleve recu attend dehors, tenu « en retard » ($STUDENT_LATE_TURNS = 1, hors
; jeu, sans place) avec une entree en attente. Il entre des qu'aucune cinematique
; ne tourne en classe (BonusStudent_Update) : tout de suite s'il est recu en
; cours, comme un retardataire, au debut du cours suivant sinon -- le `_new` de
; l'original. L'entree reprend le circuit du retardataire (LateStudent.au3) avec
; la mise en scene « nouvel eleve » de L_StudentGoBack.
;
; L'objectif se juge quand la mission est validee (objectif principal atteint) :
; la note de l'eleve recu doit valoir au moins la note visee. Atteint, il
; rapporte du budget et un objet de collection peu commun ; sinon il est perdu.

Global Enum $BONUS_STUDENT = 0, $BONUS_TARGET, $BONUS_GIFT, $BONUS_ENTRY_PENDING, $BONUS_STATUS, _
        $BONUS_REWARD_BUDGET, $BONUS_REWARD_ITEM, $BONUS_REWARD_CRAFTED, $BONUS_COLS
; Une ligne par eleve recu, dans l'ordre des emplacements.
Global $g_aBonusStudents[0][$BONUS_COLS]
; Cadeau de l'eleve qui entre, pas encore credite (index HUD, -1 : aucun). Credite
; a _onGift, apres le message d'arrivee (issue #1336).
Global $g_iBonusGiftPending = -1

;--- Etat ---------------------------------------------------------------------

Func BonusStudent_Reset()
    ReDim $g_aBonusStudents[0][$BONUS_COLS]
    $g_iBonusGiftPending = -1
EndFunc

Func BonusStudent_AddRecord($iStudent, $iTarget, $iGift, $bEntryPending, $iStatus, $iRewardBudget, $iRewardItem)
    Local $r = UBound($g_aBonusStudents)
    ReDim $g_aBonusStudents[$r + 1][$BONUS_COLS]
    $g_aBonusStudents[$r][$BONUS_STUDENT] = Int($iStudent)
    $g_aBonusStudents[$r][$BONUS_TARGET] = Int($iTarget)
    $g_aBonusStudents[$r][$BONUS_GIFT] = Int($iGift)
    $g_aBonusStudents[$r][$BONUS_ENTRY_PENDING] = $bEntryPending ? 1 : 0
    $g_aBonusStudents[$r][$BONUS_STATUS] = Int($iStatus)
    $g_aBonusStudents[$r][$BONUS_REWARD_BUDGET] = Int($iRewardBudget)
    $g_aBonusStudents[$r][$BONUS_REWARD_ITEM] = Int($iRewardItem)
    ; Objet assemble complete par l'objet gagne (issue #1401) : en memoire
    ; seulement, un relancement en plein bilan ne le reannonce pas.
    $g_aBonusStudents[$r][$BONUS_REWARD_CRAFTED] = -1
    Return $r
EndFunc

; Nombre d'objectifs bonus de la mission : un tour par cours et un cours chacun.
Func BonusStudent_GetCount()
    If Not Mission_HasActive() Then Return 0
    Return UBound($g_aBonusStudents)
EndFunc

; Sexe d'un eleve d'apres son prenom. Les expediteurs ne sont pas dans la table
; des prenoms : TommyDDR est toujours un garcon, Seleste toujours une fille,
; quel que soit l'emplacement ou l'ordre de reception.
Func BonusStudent_SexForFirstName($sName)
    For $iSlot = 0 To $BONUS_STUDENT_MAX_SLOTS - 1
        If String($sName) == L10n_Get(BonusStudentRules_SenderKey($iSlot)) Then
            Return BonusStudentRules_SenderIsFemale($iSlot) ? $STUDENT_SEX_FEMALE : $STUDENT_SEX_MALE
        EndIf
    Next
    Return Data_GetSexForFirstName($sName)
EndFunc

; Emplacements remplis, mission active ou non (le recap suit la cloture).
Func BonusStudent_GetSlotCount()
    Return UBound($g_aBonusStudents)
EndFunc

; Emplacement de l'eleve $iStudent, -1 s'il n'a pas ete recu.
Func BonusStudent_FindSlot($iStudent)
    For $i = 0 To UBound($g_aBonusStudents) - 1
        If Int($g_aBonusStudents[$i][$BONUS_STUDENT]) = Int($iStudent) Then Return $i
    Next
    Return -1
EndFunc

; Vrai tant que l'eleve recu $iStudent attend dehors.
Func BonusStudent_IsEntryPending($iStudent)
    Local $iSlot = BonusStudent_FindSlot($iStudent)
    If $iSlot < 0 Then Return False
    Return (Int($g_aBonusStudents[$iSlot][$BONUS_ENTRY_PENDING]) <> 0)
EndFunc

Func BonusStudent_GetStudentName($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return ""
    Local $iStudent = Int($g_aBonusStudents[$iSlot][$BONUS_STUDENT])
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return ""
    Return String($g_aStudents[$iStudent][$STUDENT_NAME])
EndFunc

; « 14 /20 pour TommyDDR ».
Func BonusStudent_GetObjectiveText($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return ""
    Local $mParams[]
    $mParams["target"] = Int($g_aBonusStudents[$iSlot][$BONUS_TARGET])
    $mParams["name"] = BonusStudent_GetStudentName($iSlot)
    Return L10n_Get("BonusObjective_Text", $mParams)
EndFunc

; Vrai quand l'eleve recu, entre en classe, a deja la note visee (coche verte du
; cadre) ; une fois l'objectif juge, son resultat fait foi.
Func BonusStudent_IsTargetMet($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return False
    Local $iStatus = Int($g_aBonusStudents[$iSlot][$BONUS_STATUS])
    If $iStatus <> $BONUS_STATUS_ACTIVE Then Return ($iStatus = $BONUS_STATUS_REACHED)
    If Int($g_aBonusStudents[$iSlot][$BONUS_ENTRY_PENDING]) <> 0 Then Return False
    Local $iStudent = Int($g_aBonusStudents[$iSlot][$BONUS_STUDENT])
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    Return BonusStudentRules_IsReached($g_aStudents[$iStudent][$STUDENT_GRADE], Int($g_aBonusStudents[$iSlot][$BONUS_TARGET]))
EndFunc

; Index (dans $g_aStudents) de l'eleve recu de l'emplacement $iSlot, -1 si
; l'emplacement est vide (issue #1429).
Func BonusStudent_GetStudentIndex($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return -1
    Local $iStudent = Int($g_aBonusStudents[$iSlot][$BONUS_STUDENT])
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return -1
    Return $iStudent
EndFunc

Func BonusStudent_GetTarget($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return 0
    Return Int($g_aBonusStudents[$iSlot][$BONUS_TARGET])
EndFunc

; La note de l'objectif dans son cadre : « 14 /20 » (en gras, couleur de note),
; suivie de « pour » et du prenom en orange.
Func BonusStudent_GetObjectiveGradeText($iSlot)
    Return L10n_Get("BonusObjective_Grade", __L10n_P("target", BonusStudent_GetTarget($iSlot)))
EndFunc

; Popup au survol d'un objectif bonus rempli.
Func BonusStudent_GetPopupText($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return ""
    Local $mParams[]
    $mParams["name"] = BonusStudent_GetStudentName($iSlot)
    $mParams["target"] = Int($g_aBonusStudents[$iSlot][$BONUS_TARGET])
    $mParams["budget"] = Budget_GetEarnedAmount(BonusStudentRules_BudgetReward(Mission_GetDifficulty()))
    Return L10n_Get("BonusObjective_FilledPopup", $mParams)
EndFunc

;--- Reception ------------------------------------------------------------------

; Clic sur « Envoyer un eleve ». Les refus passent par l'overlay d'erreur.
Func BonusStudent_TryReceive()
    Local $sError = BonusStudent_GetReceiveError()
    If $sError <> "" Then
        ErrorOverlay_Show($sError)
        Return False
    EndIf
    Return BonusStudent_Receive()
EndFunc

; Cle i18n du refus, "" si l'eleve peut etre recu.
Func BonusStudent_GetReceiveError()
    If Not Mission_HasActive() Or MissionEnd_IsActive() Then Return "SendStudent_NoMission"
    If UBound($g_aBonusStudents) >= $BONUS_STUDENT_MAX_SLOTS Then Return "SendStudent_NoSlot"
    If TeacherCutscene_IsActive() Or Hud_AreInteractionsLocked() Then Return "SendStudent_Busy"
    If Scene_IsSchool() Then
        If StudentAttacks_IsTurnPending() Or LateStudent_IsEntranceBusy() Then Return "SendStudent_Busy"
        If LateStudent_FindFreeTable() < 0 Then Return "SendStudent_NoSeat"
    EndIf
    Return ""
EndFunc

; Ajoute l'eleve recu a la classe et a la mission, et lui ouvre un objectif bonus.
Func BonusStudent_Receive()
    Local $i = UBound($g_aStudents)
    ; L'eleve porte le nom de celui qui l'a envoye : dans l'original, le message
    ; d'arrivee (« envoye par **::name::** ») recoit le prenom de l'eleve.
    Local $iNewSlot = UBound($g_aBonusStudents)
    Local $sFirstName = L10n_Get(BonusStudentRules_SenderKey($iNewSlot))
    Local $iCharacterIndex = BonusStudent_PickCharacterIndex()
    If $iCharacterIndex < 0 Then
        ErrorOverlay_Show("SendStudent_NoSeat")
        Return False
    EndIf

    ReDim $g_aStudents[$i + 1][$STUDENT_MAX]
    $g_aStudents[$i][$STUDENT_NAME] = $sFirstName
    $g_aStudents[$i][$STUDENT_LAST_NAME] = BonusStudent_PickLastName()
    $g_aStudents[$i][$STUDENT_CHARACTER_ID] = Int($g_aCharacters[$iCharacterIndex][$CHARACTER_DEF_ID])
    $g_aStudents[$i][$STUDENT_GRADE] = Data_GetRandomBaseGrade()
    $g_aStudents[$i][$STUDENT_GRADE_GAINED_IN_CLASS] = 0
    $g_aStudents[$i][$STUDENT_EXCLUDED] = 0
    $g_aStudents[$i][$STUDENT_TOILET_TURNS] = 0
    ; Le sexe (et avec lui la palette des hauts) suit le prenom de l'expediteur :
    ; TommyDDR garcon, Seleste fille (BonusStudent_SexForFirstName).
    Scene_RollStudentBody($i)
    ; Eleve envoye (isSpecial() de l'original) : coiffure reservee, cheveux vifs.
    $g_aStudents[$i][$STUDENT_HAIR_ID] = BonusStudentRules_PickSpecialHair(Int($g_aStudents[$i][$STUDENT_SEX]) = $STUDENT_SEX_FEMALE, Random())
    $g_aStudents[$i][$STUDENT_HAIR_TINT] = BitOR(0xFF000000, BonusStudentRules_PickSpecialHairColor(Random()))
    ; Dehors, sans place : il n'est ni dessine ni ciblable jusqu'a son entree.
    $g_aStudents[$i][$STUDENT_ROW] = -1
    $g_aStudents[$i][$STUDENT_COL] = -1
    $g_aStudents[$i][$STUDENT_SEATED] = False
    $g_aStudents[$i][$STUDENT_LATE_TURNS] = 1

    Local $m = UBound($g_aMissionStudents)
    ReDim $g_aMissionStudents[$m + 1][$MISSION_STUDENT_MAX]
    $g_aMissionStudents[$m][$MISSION_STUDENT_FIRST_NAME] = $sFirstName
    $g_aMissionStudents[$m][$MISSION_STUDENT_CHARACTER_ID] = $g_aStudents[$i][$STUDENT_CHARACTER_ID]
    $g_aMissionStudents[$m][$MISSION_STUDENT_BASE_GRADE] = $g_aStudents[$i][$STUDENT_GRADE]
    $g_tMission[$MISSION_STUDENT_COUNT] = UBound($g_aMissionStudents)
    ; Un cours de plus pour finir la mission.
    $g_tMission[$MISSION_MAX_ROUNDS] = Int($g_tMission[$MISSION_MAX_ROUNDS]) + 1

    Local $iTarget = BonusStudentRules_PickTarget($g_aStudents[$i][$STUDENT_GRADE], Random())
    Local $iGift = BonusStudentRules_RollGift(Random(), Random())
    Local $iSlot = BonusStudent_AddRecord($i, $iTarget, $iGift, True, $BONUS_STATUS_ACTIVE, 0, -1)
    Log_Info("Eleve recu : " & $sFirstName & _
            ", note " & Student_FormatGrade($g_aStudents[$i][$STUDENT_GRADE]) & ", objectif " & $iTarget & "/20" & _
            ($iGift >= 0 ? ", cadeau " & $iGift : ""))

    ; Caches par eleve refaits pour le nouveau venu dans TOUTES les scenes, comme
    ; au chargement (Game_FinalizeLoadedState) : la classe en cours survit a la
    ; salle des profs (Scene_SetActiveScene ne regenere pas $g_aStudents), et un
    ; eleve recu la-bas faisait planter son premier dessin au retour en classe
    ; (issue #1334).
    Student_BuildTintLayers()
    State_EnsureRuntimeFlagsSized()
    If Scene_IsSchool() Then
        ; Classe en cours : un tour de plus au sablier tout de suite.
        $g_tScene[$SCENE_TURN_MAX] = Mission_GetTurnMax()
    Else
        Save_SaveGame()
    EndIf
    Render_InvalidateHudCache()
    Render_InvalidateAllCaches()
    Return True
EndFunc

Func BonusStudent_PickLastName()
    Local $aPool[0]
    Data_BuildShuffledNamePool($g_aStudentLastNames, $aPool)
    If UBound($aPool) = 0 Then Return ""
    Return String($aPool[0])
EndFunc

; Un caractere tire comme ceux de la classe, sans doubler un caractere unique deja
; present.
Func BonusStudent_PickCharacterIndex()
    Local $aPool[0]
    Local $aUsed[0]
    Data_BuildAvailableCharacterIndexPool(Int($g_tScene[$SCENE_PROF_LEVEL]), $aPool)
    For $s = 0 To UBound($g_aStudents) - 1
        Local $iIndex = Data_GetCharacterIndexById(Int($g_aStudents[$s][$STUDENT_CHARACTER_ID]))
        If $iIndex >= 0 Then Data_RegisterUniqueCharacterUse($aUsed, $iIndex)
    Next
    Return Data_GetRandomCharacterIndexFromPool($aPool, $aUsed)
EndFunc

;--- Entree en classe -------------------------------------------------------------

; Debut d'un cours : apres le replacement de la classe (Student_ResetForNewCourse
; a efface les retards), les eleves recus qui attendent dehors y retournent.
Func BonusStudent_OnCourseStart()
    For $r = 0 To UBound($g_aBonusStudents) - 1
        If Int($g_aBonusStudents[$r][$BONUS_ENTRY_PENDING]) = 0 Then ContinueLoop
        Local $iStudent = Int($g_aBonusStudents[$r][$BONUS_STUDENT])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        LateStudent_MakeLate($iStudent, 1)
    Next
EndFunc

; Par frame, en classe : le premier eleve recu qui attend entre des que la classe
; est libre (aucune cinematique, aucune entree en cours, pas de fin de cours).
Func BonusStudent_Update()
    If UBound($g_aBonusStudents) = 0 Or Not Scene_IsSchool() Or Not Mission_HasActive() Then Return
    If MissionEnd_IsActive() Or $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Then Return
    If TeacherCutscene_IsActive() Or LateStudent_IsEntranceBusy() Or MessageOverlay_IsOpen() Then Return
    For $r = 0 To UBound($g_aBonusStudents) - 1
        If Int($g_aBonusStudents[$r][$BONUS_ENTRY_PENDING]) = 0 Then ContinueLoop
        Local $iStudent = Int($g_aBonusStudents[$r][$BONUS_STUDENT])
        $g_aBonusStudents[$r][$BONUS_ENTRY_PENDING] = 0
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        ; L'original credite le stock a la lecture du log, mais la barre
        ; d'objets ne change qu'a _onGift, une fois le message valide : le cadeau
        ; attend jusque-la (issue #1336). Un reste d'une entree precedente est
        ; solde d'abord.
        BonusStudent_CreditPendingGift()
        Local $iGift = Int($g_aBonusStudents[$r][$BONUS_GIFT])
        $g_iBonusGiftPending = $iGift
        LateStudent_TriggerNewbieArrival($iStudent, $r, $iGift)
        Return
    Next
EndFunc

; s.event(NewStudentAnnounce, 0x697D1A) au-dessus de l'eleve qui entre.
Func BonusStudent_CbAnnounce($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iStudent = LateStudent_GetPendingSeatStudent()
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Or Anim_IsMuted() Then Return
    Local $sKey = BonusStudentRules_AnnounceKey(Int($g_aStudents[$iStudent][$STUDENT_SEX]) = $STUDENT_SEX_FEMALE)
    Local $sText = L10n_Get($sKey)
    StudentAttacks_ShowPopup($iStudent, $sText, BitOR(0xFF000000, $SCS_NEWBIE_EVENT_RGB), _
            $BONUS_EVENT_BASE_MS + StringLen($sText) * $BONUS_EVENT_MS_PER_CHAR)
EndFunc

; message(NewStudent / NewStudentWithGift)({_name: s.data.firstname}) : le prenom
; de l'eleve, qui est celui de son expediteur.
Func BonusStudent_CbShowArrivalMessage($iSlot = 0, $iGift = -1, $iArg3 = 0, $iArg4 = 0)
    Local $mParams[]
    $mParams["name"] = BonusStudent_GetStudentName($iSlot)
    MessageOverlay_Show(HtmlText_ToColorMarkup(L10n_Get(BonusStudentRules_MessageKey($iGift), $mParams), "[0xAFBAC7]", "[0xFFFFFF]"))
EndFunc

; s.say() : la bulle de l'eleve s'efface.
Func BonusStudent_CbStudentSayClear($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentSay_Reset()
EndFunc

; _onGift() : le cadeau rejoint la barre d'objets, apres le message d'arrivee.
Func BonusStudent_CbGiftShown($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    BonusStudent_CreditPendingGift()
EndFunc

; Credite le cadeau en attente, une seule fois : a _onGift, ou en filet a la fin
; de l'entree (cinematique coupee). Comme _onGift : la case de l'objet tourne
; (mainBar.shuffleAnim) puis reste surlignee (setHighlight), comme une livraison
; (Livreur_CreditItems).
Func BonusStudent_CreditPendingGift()
    Local $iGift = BonusStudentRules_TakePendingGift($g_iBonusGiftPending)
    If $iGift < 0 Then Return
    Scene_SetProfItemCount($iGift, Scene_GetProfItemCount($iGift) + 1)
    HudItemHighlight_Set($iGift)
    Local $aReels[1] = [$iGift]
    SkillRoulette_StartSlots($HUD_SLOT_ITEM, $aReels)
    Render_InvalidateHudCache()
EndFunc

;--- Recompense -------------------------------------------------------------------

; Mission validee : chaque objectif bonus encore ouvert est juge. Atteint, il
; rapporte du budget et un objet peu commun ; sinon il est perdu. Idempotent (seuls
; les objectifs ouverts sont juges) : appele au passage au recap, a la validation
; depuis le hub, et en filet a la cloture.
Func BonusStudent_ResolveRewards()
    For $r = 0 To UBound($g_aBonusStudents) - 1
        If Int($g_aBonusStudents[$r][$BONUS_STATUS]) <> $BONUS_STATUS_ACTIVE Then ContinueLoop
        Local $iStudent = Int($g_aBonusStudents[$r][$BONUS_STUDENT])
        Local $fGrade = 0
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then $fGrade = Number($g_aStudents[$iStudent][$STUDENT_GRADE])
        ; Un eleve qui n'est jamais entre n'a pas pu progresser.
        If Int($g_aBonusStudents[$r][$BONUS_ENTRY_PENDING]) = 0 And _
                BonusStudentRules_IsReached($fGrade, Int($g_aBonusStudents[$r][$BONUS_TARGET])) Then
            Local $iBudget = BonusStudentRules_BudgetReward(Mission_GetDifficulty())
            Budget_Earn($iBudget)
            ; Objet peu commun au poids de la regle commune (#1272) : un objet de
            ; l'evenement en cours pese trois fois plus. Un objet pas encore
            ; debloque d'abord, a defaut n'importe lequel.
            Local $sEvent = Xmas_GetCurrentItemEvent()
            Local $iItem = CollectionItems_DrawWeighted($BONUS_ITEM_RARITY, $BONUS_ITEM_RARITY, $sEvent, True)
            If $iItem < 0 Then $iItem = CollectionItems_DrawWeighted($BONUS_ITEM_RARITY, $BONUS_ITEM_RARITY, $sEvent)
            ; Comme un objet ramasse en cours : debloque, et ses points d'assistant
            ; (rarete + 1) sont credites (ClassroomObject_CbGrab).
            If $iItem >= 0 Then
                CollectionItems_Unlock($iItem)
                AssistantUnlock_AddPoints(CollectionItems_GetConfiscationPoints($iItem))
                $g_aBonusStudents[$r][$BONUS_REWARD_CRAFTED] = CollectionItems_GetLastCrafted()
            EndIf
            $g_aBonusStudents[$r][$BONUS_STATUS] = $BONUS_STATUS_REACHED
            $g_aBonusStudents[$r][$BONUS_REWARD_BUDGET] = $iBudget
            $g_aBonusStudents[$r][$BONUS_REWARD_ITEM] = $iItem
            Log_Info("Objectif bonus atteint : " & BonusStudent_GetObjectiveText($r) & ", +" & $iBudget & " budget, objet " & $iItem)
        Else
            $g_aBonusStudents[$r][$BONUS_STATUS] = $BONUS_STATUS_FAILED
            Log_Info("Objectif bonus perdu : " & BonusStudent_GetObjectiveText($r))
        EndIf
    Next
EndFunc

; Ligne de bilan sous le cadre de l'objectif bonus $iSlot, au recap (l'objet gagne
; s'affiche en image a cote du budget).
Func BonusStudent_GetRecapText($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return ""
    If Int($g_aBonusStudents[$iSlot][$BONUS_STATUS]) = $BONUS_STATUS_REACHED Then Return L10n_Get("BonusObjective_RecapReached")
    Return L10n_Get("BonusObjective_RecapFailed")
EndFunc

; Objet de collection gagne par l'objectif bonus $iSlot, -1 sans objet.
Func BonusStudent_GetRewardItem($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return -1
    If Int($g_aBonusStudents[$iSlot][$BONUS_STATUS]) <> $BONUS_STATUS_REACHED Then Return -1
    Return Int($g_aBonusStudents[$iSlot][$BONUS_REWARD_ITEM])
EndFunc

; Objet assemble complete par l'objet gagne de l'objectif bonus $iSlot (issue
; #1401), -1 : aucun.
Func BonusStudent_GetRewardCrafted($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return -1
    If Int($g_aBonusStudents[$iSlot][$BONUS_STATUS]) <> $BONUS_STATUS_REACHED Then Return -1
    Return Int($g_aBonusStudents[$iSlot][$BONUS_REWARD_CRAFTED])
EndFunc

Func BonusStudent_GetRewardBudget($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return 0
    Return Int($g_aBonusStudents[$iSlot][$BONUS_REWARD_BUDGET])
EndFunc

Func BonusStudent_IsReached($iSlot)
    If $iSlot < 0 Or $iSlot >= UBound($g_aBonusStudents) Then Return False
    Return (Int($g_aBonusStudents[$iSlot][$BONUS_STATUS]) = $BONUS_STATUS_REACHED)
EndFunc
