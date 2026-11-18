#include-once
#include "StateDecayRules.au3"

; Tour des etats d'eleve (issue #1196) : a chaque tour, chaque etat porte par un
; eleve est joue une fois -- son effet du tour, son tirage de chute, puis il
; vieillit d'un tour.
;
; Les REGLES (poids, issues, durees) vivent dans StateDecayRules.au3, module pur
; couvert par les tests, et les poids par etat dans la table etat_turn_rules. Ce
; module-ci les applique a la classe.
;
; CE QU'UN ETAT PEUT FAIRE A SON TOUR
;   - porter un coup sur James (Mort de rire, Mastication, Critérium, Chantonne,
;     Supplice vaudou). Ce n'est pas un retrait fixe : le coup passe par le jet
;     d'un coup d'eleve (StudentAttacks_DealTeacherDamage), James peut y resister
;     et l'eleve faire un critique. Il n'a pas de bulle de nom : seul le coup
;     s'affiche ;
;   - tomber par tirage, d'autant plus surement qu'il est ancien ;
;   - tomber au bout de sa duree fixe ;
;   - suivre sa regle particuliere (Invisible, Coeur brisé, Discute, Démotivant,
;     Enragé).
; « Dissipé » ne coute rien a son tour : il renvoie sur James ce que l'eleve perd,
; au moment ou il le perd (StateTurn_OnStudentLoss).
;
; ORDRE : la passe est jouee par Scene_ProcessTurnAdvance apres les effets de
; debut de tour, donc une fois par tour de James et avant l'action des eleves.
; Un etat pose pendant la passe ne joue pas le tour ou il est pose.

Global Enum _
        $STATE_TURN_ETAT_ID = 0, _
        $STATE_TURN_RULE, _
        $STATE_TURN_STAY, _
        $STATE_TURN_STAY_FEAR, _
        $STATE_TURN_FIXED, _
        $STATE_TURN_ATTACK, _
        $STATE_TURN_DAMAGE, _
        $STATE_TURN_WORD, _
        $STATE_TURN_INACTIVE, _
        $STATE_TURN_MAX

; Une ligne par etat qui a quelque chose a jouer, et son index par id d'etat
; (cles en CHAINE, cf. State_RebuildDefinitionIndex).
Global $g_aStateTurnRules[0][$STATE_TURN_MAX]
Global $g_mStateTurnRuleIndex[]

; Places deja prises pendant la passe en cours : un deplacement est differe
; (StudentMove_EnqueueDelayed), $g_aTables n'est donc pas a jour entre deux
; eleves invisibles qui bougent le meme tour.
Global $g_aStateTurnOccupied[0]

; Passif « Crainte » : il abaisse le poids « rester » de certains etats.
Global Const $STATE_TURN_PASSIVE_FEAR = "negative_state_fade_up"

; Etats que les regles posent ou retirent.
Global Const $STATE_TURN_ETAT_DISSIPATED = 2
Global Const $STATE_TURN_ETAT_TETANIZED = 5
Global Const $STATE_TURN_ETAT_SULK = 8
Global Const $STATE_TURN_ETAT_LOST = 18
Global Const $STATE_TURN_ETAT_CHAT = 21

;--- Donnees ----------------------------------------------------------------

Func StateTurn_LoadRules($hDb)
    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0
    Local $mIndex[]

    ReDim $g_aStateTurnRules[0][$STATE_TURN_MAX]
    $g_mStateTurnRuleIndex = $mIndex

    If _SQLite_Query($hDb, "SELECT etat_id, rule, stay, stay_fear, fixed_turns, turn_attack, turn_damage, turn_word, inactive " & _
            "FROM etat_turn_rules ORDER BY etat_id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aStateTurnRules[$iCount + 1][$STATE_TURN_MAX]
        $g_aStateTurnRules[$iCount][$STATE_TURN_ETAT_ID] = Int(Number($aRow[0]))
        $g_aStateTurnRules[$iCount][$STATE_TURN_RULE] = StringLower(String($aRow[1]))
        $g_aStateTurnRules[$iCount][$STATE_TURN_STAY] = Int(Number($aRow[2]))
        $g_aStateTurnRules[$iCount][$STATE_TURN_STAY_FEAR] = Int(Number($aRow[3]))
        $g_aStateTurnRules[$iCount][$STATE_TURN_FIXED] = Int(Number($aRow[4]))
        $g_aStateTurnRules[$iCount][$STATE_TURN_ATTACK] = Int(Number($aRow[5]))
        $g_aStateTurnRules[$iCount][$STATE_TURN_DAMAGE] = Int(Number($aRow[6]))
        $g_aStateTurnRules[$iCount][$STATE_TURN_WORD] = String($aRow[7])
        $g_aStateTurnRules[$iCount][$STATE_TURN_INACTIVE] = (Int(Number($aRow[8])) <> 0)
        $mIndex[String(Int(Number($aRow[0])))] = $iCount
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    $g_mStateTurnRuleIndex = $mIndex
    Return True
EndFunc

; Index de la ligne de regles de l'etat, -1 s'il n'en a pas.
Func StateTurn_FindRule($iEtatId)
    Local $sKey = String(Int($iEtatId))
    If Not MapExists($g_mStateTurnRuleIndex, $sKey) Then Return -1
    Return $g_mStateTurnRuleIndex[$sKey]
EndFunc

;--- Lectures ---------------------------------------------------------------

; L'eleve est-il en etat d'agir ? Present, pas battu, et sans etat qui l'en
; empeche (endormi, tetanise, KO, invisible, pris par son travail, au coin).
Func StateTurn_IsStudentAwake($iStudent)
    If Not State_IsStudentActive($iStudent) Then Return False
    For $i = 0 To UBound($g_aStateTurnRules) - 1
        If Not $g_aStateTurnRules[$i][$STATE_TURN_INACTIVE] Then ContinueLoop
        If State_StudentHasEtat($iStudent, $g_aStateTurnRules[$i][$STATE_TURN_ETAT_ID]) Then Return False
    Next
    Return True
EndFunc

; James a-t-il le passif Crainte ? Un seul niveau suffit, les suivants n'ajoutent
; rien.
Func StateTurn_HasFear()
    Return (SkillChoice_GetPassiveTotal($STATE_TURN_PASSIVE_FEAR) > 0)
EndFunc

; Ligne de regles de l'etat « qui renvoie » que porte l'eleve, -1 s'il n'en porte
; pas.
Func StateTurn_FindReflectRule($iStudent)
    For $i = 0 To UBound($g_aStateTurnRules) - 1
        If $g_aStateTurnRules[$i][$STATE_TURN_RULE] <> $SDR_RULE_REFLECT Then ContinueLoop
        If State_StudentHasEtat($iStudent, $g_aStateTurnRules[$i][$STATE_TURN_ETAT_ID]) Then Return $i
    Next
    Return -1
EndFunc

;--- La passe ---------------------------------------------------------------

Func StateTurn_ProcessTurn()
    If Not Scene_IsSchool() Then Return
    Local $iCount = UBound($g_aStudentActiveStates)
    If $iCount = 0 Then Return

    ; Instantane des etats a jouer, pris AVANT la passe : un etat peut en retirer
    ; d'autres en route (un eleve abattu perd tous les siens, une discussion close
    ; retire l'etat des deux bavards) et la liste se raccourcit alors sous
    ; l'indice courant. Un etat pose pendant la passe n'y est pas : il ne joue
    ; pas le tour ou il est pose.
    Local $aSnapshot[$iCount][2]
    For $i = 0 To $iCount - 1
        $aSnapshot[$i][0] = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        $aSnapshot[$i][1] = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
    Next

    ReDim $g_aStateTurnOccupied[UBound($g_aTables)]
    For $i = 0 To UBound($g_aTables) - 1
        $g_aStateTurnOccupied[$i] = (Int($g_aTables[$i][$TABLE_OCCUPANT]) >= 0)
    Next

    Local $bFear = StateTurn_HasFear()
    For $i = 0 To $iCount - 1
        ; James a craque sous un coup de la passe : le cours est fini.
        If Int($g_tScene[$SCENE_PROF_HP]) <= 0 Then ExitLoop
        StateTurn_ProcessState($aSnapshot[$i][0], $aSnapshot[$i][1], $bFear)
    Next
EndFunc

; Joue le tour d'UN etat : son effet, son tirage, puis son anciennete.
Func StateTurn_ProcessState($iStudent, $iEtatId, $bFear)
    Local $iStateIndex = State_FindActiveStateIndex($iStudent, $iEtatId)
    ; Retire entre-temps par un autre etat de la meme passe.
    If $iStateIndex < 0 Then Return

    Local $iAge = Int($g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_AGE])
    Local $iRule = StateTurn_FindRule($iEtatId)
    If $iRule < 0 Then
        ; Rien a jouer : l'etat vieillit, c'est tout.
        $g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_AGE] = StateDecayRules_NextAge($iAge)
        Return
    EndIf

    Local $sRule = String($g_aStateTurnRules[$iRule][$STATE_TURN_RULE])
    Local $iStay = StateDecayRules_StayWeight($g_aStateTurnRules[$iRule][$STATE_TURN_STAY], _
            $g_aStateTurnRules[$iRule][$STATE_TURN_STAY_FEAR], $bFear)
    Local $bAwake = StateTurn_IsStudentAwake($iStudent)
    Local $bGone = False

    Switch $sRule
        Case $SDR_RULE_INVISIBLE
            Switch StateDecayRules_DrawInvisible($iStay, $iAge)
                Case $SDR_OUT_MOVE
                    StateTurn_MoveToFreeSeat($iStudent)
                Case $SDR_OUT_FALL
                    $bGone = True
            EndSwitch

        Case $SDR_RULE_HEARTBREAK
            ; Tant qu'il n'est pas tetanise, le tirage peut le tetaniser -- le
            ; coeur brise, lui, reste, et son anciennete repart de zero.
            If Not State_StudentHasEtat($iStudent, $STATE_TURN_ETAT_TETANIZED) Then
                If StateDecayRules_DrawDecay($iStay, $iAge) = $SDR_OUT_FALL Then
                    State_AddActiveState($iStudent, $STATE_TURN_ETAT_TETANIZED, $iStudent)
                    $iAge = 0
                EndIf
            EndIf

        Case $SDR_RULE_CHAT
            StateTurn_PlayChat($iStudent)

        Case $SDR_RULE_DEMOTIVATE
            StateTurn_PlayDemotivate($iStudent)

        Case $SDR_RULE_RAGE
            If StateDecayRules_RageFires($iAge, $bAwake) Then
                $bGone = True
                StudentAttacks_QueueForcedAttack($iStudent, Int($g_aStateTurnRules[$iRule][$STATE_TURN_ATTACK]))
            EndIf

        Case Else
            ; Regle generale : le tirage d'abord ; les tours ou l'etat reste, son
            ; coup sur James, si l'eleve est en etat d'agir.
            Local $bRolls = ($iStay > 0)
            If $sRule = $SDR_RULE_LAUGH And Not $bAwake Then $bRolls = False
            If $bRolls And StateDecayRules_DrawDecay($iStay, $iAge) = $SDR_OUT_FALL Then
                $bGone = True
            ElseIf $bAwake And $sRule <> $SDR_RULE_REFLECT Then
                StateTurn_PlayTurnAttack($iStudent, $iRule)
            EndIf
            If StateDecayRules_IsExpired($g_aStateTurnRules[$iRule][$STATE_TURN_FIXED], $iAge) Then $bGone = True
    EndSwitch

    If $bGone Then
        State_RemoveActiveState($iStudent, $iEtatId)
        Return
    EndIf

    ; L'etat a pu tomber pendant son propre tour (discussion close).
    $iStateIndex = State_FindActiveStateIndex($iStudent, $iEtatId)
    If $iStateIndex < 0 Then Return
    $g_aStudentActiveStates[$iStateIndex][$STATE_ACTIVE_AGE] = StateDecayRules_NextAge($iAge)
EndFunc

;--- Coups sur James --------------------------------------------------------

; Le coup du tour que porte l'etat de la ligne $iRule.
Func StateTurn_PlayTurnAttack($iStudent, $iRule)
    If Int($g_aStateTurnRules[$iRule][$STATE_TURN_ATTACK]) < 0 Then Return
    StateTurn_HitTeacher($iStudent, Int($g_aStateTurnRules[$iRule][$STATE_TURN_DAMAGE]), _
            String($g_aStateTurnRules[$iRule][$STATE_TURN_WORD]))
EndFunc

; Coup d'un eleve sur James du fait d'un etat. Les etats de l'eleve qui pesent
; sur ses degats (Enervé, Ramollo, Inoffensif) s'y appliquent comme sur ses
; attaques (St, methode 4850) ; un coup ramene a rien n'a pas lieu.
Func StateTurn_HitTeacher($iStudent, $iDamage, $sWordKey = "")
    If $iDamage <= 0 Then Return
    Local $iCritPct = $HIT_STUDENT_CRIT_PCT
    StudentAttacks_ApplyAttackerStates($iStudent, $iDamage, $iCritPct)
    If $iDamage <= 0 Then Return

    GameFeedback_PlayStudentWord($iStudent, $sWordKey)
    StudentAttacks_DealTeacherDamage($iStudent, $iDamage, $iCritPct)
EndFunc

; Un eleve vient de perdre $iLost points (ennui et betise confondus) sous un coup.
; S'il portait un etat « qui renvoie » ($iRule : sa ligne, lue AVANT le coup --
; l'eleve abattu a deja perdu ses etats), il renvoie la perte sur James.
Func StateTurn_OnStudentLoss($iStudent, $iRule, $iLost)
    If $iRule < 0 Or $iLost <= 0 Then Return
    If Not Scene_IsSchool() Then Return
    StateTurn_HitTeacher($iStudent, StateDecayRules_ReflectDamage($iLost))
EndFunc

;--- Regles particulieres ---------------------------------------------------

; Invisible : l'eleve rejoint une place libre tiree au hasard, s'il en reste une.
Func StateTurn_MoveToFreeSeat($iStudent)
    If Not State_IsStudentActive($iStudent) Then Return
    Local $iTargetTable = Scene_FindRandomFreeTableIndex($g_aStateTurnOccupied)
    If $iTargetTable < 0 Then Return
    $g_aStateTurnOccupied[$iTargetTable] = True
    StudentMove_EnqueueDelayed($iStudent, $iTargetTable, 0)
EndFunc

; L'autre bavard de la discussion de $iStudent : celui qui l'a lancee, ou celui
; qu'il a entraine. -1 si personne ne discute plus avec lui.
Func StateTurn_FindChatPartner($iStudent)
    Local $iSource = State_GetActiveStateSourceId($iStudent, $STATE_TURN_ETAT_CHAT)
    If $iSource >= 0 And $iSource <> $iStudent And State_StudentHasEtat($iSource, $STATE_TURN_ETAT_CHAT) Then
        Return $iSource
    EndIf

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) <> $STATE_TURN_ETAT_CHAT Then ContinueLoop
        Local $iOther = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        If $iOther = $iStudent Then ContinueLoop
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_SOURCE_ID]) = $iStudent Then Return $iOther
    Next
    Return -1
EndFunc

; Discute : la discussion peut s'arreter, ou faire basculer les deux bavards
; ensemble dans un autre etat.
Func StateTurn_PlayChat($iStudent)
    Local $iNewEtat = -1
    Switch StateDecayRules_DrawChat()
        Case $SDR_CHAT_NOTHING
            Return
        Case $SDR_CHAT_LAUGH
            $iNewEtat = $STUDENT_ETAT_ID_LAUGHING
        Case $SDR_CHAT_SULK
            $iNewEtat = $STATE_TURN_ETAT_SULK
        Case $SDR_CHAT_DISSIPATED
            $iNewEtat = $STATE_TURN_ETAT_DISSIPATED
        Case $SDR_CHAT_LOST
            $iNewEtat = $STATE_TURN_ETAT_LOST
    EndSwitch

    Local $aPair[2] = [$iStudent, StateTurn_FindChatPartner($iStudent)]
    For $i = 0 To 1
        Local $iWho = $aPair[$i]
        If $iWho < 0 Then ContinueLoop
        State_RemoveActiveState($iWho, $STATE_TURN_ETAT_CHAT)
        If $iNewEtat < 0 Or Not State_IsStudentActive($iWho) Then ContinueLoop
        If Not State_StudentHasEtat($iWho, $iNewEtat) Then State_AddActiveState($iWho, $iNewEtat, $iStudent)
    Next
EndFunc

; Démotivant : un point d'ennui a un camarade en etat d'agir, tire dans TOUTE la
; classe, parmi ceux dont l'ennui n'est pas deja au plafond. Personne a ennuyer :
; rien ne se passe, l'etat reste et retentera au tour suivant.
Func StateTurn_PlayDemotivate($iStudent)
    Local $aPool[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iStudent Then ContinueLoop
        If Not StateTurn_IsStudentAwake($i) Then ContinueLoop
        If Int($g_aStudents[$i][$STUDENT_BOREDOM]) >= Int($g_aStudents[$i][$STUDENT_BOREDOM_MAX]) Then ContinueLoop
        ReDim $aPool[UBound($aPool) + 1]
        $aPool[UBound($aPool) - 1] = $i
    Next
    If UBound($aPool) = 0 Then Return
    Student_ApplyBoredomDelta($aPool[Random(0, UBound($aPool) - 1, 1)], 1)
EndFunc
