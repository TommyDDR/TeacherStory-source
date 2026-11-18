#include-once
#include "..\src\StateDecayRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests du tour des etats d'eleve (issue #1196) : tirage de chute pese par
; l'anciennete, passif Crainte, durees fixes, regles particulieres -- et la table
; etat_turn_rules du seed.
;
; La regression attrapee est muette en jeu : un etat qui tombe trop tot ou
; jamais, un poids decale d'un etat a l'autre ou un coup redevenu un retrait fixe
; ne se voient qu'en comptant les tours sur des dizaines de cours.

Func _Test_SdrReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Nombre de jets du tirage « rester / tomber » qui donnent l'issue $iOutcome.
Func _Test_SdrDecayRolls($iStay, $iAge, $iOutcome)
    Local $iHits = 0
    For $iRoll = 0 To StateDecayRules_DecayTotal($iStay, $iAge) - 1
        If StateDecayRules_DecayOutcome($iStay, $iAge, $iRoll) = $iOutcome Then $iHits += 1
    Next
    Return $iHits
EndFunc

Func _Test_SdrInvisibleRolls($iStay, $iAge, $iOutcome)
    Local $iHits = 0
    For $iRoll = 0 To StateDecayRules_InvisibleTotal($iStay, $iAge) - 1
        If StateDecayRules_InvisibleOutcome($iStay, $iAge, $iRoll) = $iOutcome Then $iHits += 1
    Next
    Return $iHits
EndFunc

Func _Test_SdrChatRolls($iOutcome)
    Local $iHits = 0
    For $iRoll = 0 To StateDecayRules_ChatTotal() - 1
        If StateDecayRules_ChatOutcome($iRoll) = $iOutcome Then $iHits += 1
    Next
    Return $iHits
EndFunc

; Ligne de regles d'un etat designe par son NOM :
; « regle|rester|rester sous Crainte|duree|attaque|degats|mot|inactif ».
Func _Test_SdrRow($sEtatName)
    Return _Test_ScalarText("SELECT r.rule || '|' || r.stay || '|' || r.stay_fear || '|' || r.fixed_turns || '|' || " & _
            "COALESCE(a.name, '') || '|' || r.turn_damage || '|' || r.turn_word || '|' || r.inactive " & _
            "FROM etat_turn_rules r JOIN etats e ON e.id = r.etat_id LEFT JOIN student_attacks a ON a.id = r.turn_attack " & _
            "WHERE e.name = '" & StringReplace($sEtatName, "'", "''") & "'")
EndFunc

Func Test_StateDecayRules()
    _Test_Section("StateDecayRules (tour des etats #1196)")

    ; --- Poids « rester » et passif Crainte ----------------------------------
    _eq(StateDecayRules_StayWeight(5, 2, False), 5, "sans Crainte : le poids de la table")
    _eq(StateDecayRules_StayWeight(5, 2, True), 2, "avec Crainte : le poids abaisse")
    _eq(StateDecayRules_StayWeight(7, 0, True), 7, "avec Crainte, etat non concerne : poids inchange")

    ; --- Tirage « rester / tomber » ------------------------------------------
    _eq(StateDecayRules_DecayTotal(5, 0), 5, "au tour de la pose : seuls les jets « rester »")
    _eq(_Test_SdrDecayRolls(5, 0, $SDR_OUT_FALL), 0, "au tour de la pose : l'etat ne peut pas tomber")
    _eq(StateDecayRules_DecayTotal(5, 3), 8, "anciennete 3 : 5 + 3 jets")
    _eq(_Test_SdrDecayRolls(5, 3, $SDR_OUT_STAY), 5, "anciennete 3 : 5 jets gardent l'etat")
    _eq(_Test_SdrDecayRolls(5, 3, $SDR_OUT_FALL), 3, "anciennete 3 : 3 jets le font tomber")
    _eq(_Test_SdrDecayRolls(2, 3, $SDR_OUT_FALL), 3, "sous Crainte (2 / 3) : la chute pese plus que le maintien")
    _eq(_Test_SdrDecayRolls(100, 4, $SDR_OUT_FALL), 4, "poids 100 : 4 jets sur 104 a l'anciennete 4")
    _eq(StateDecayRules_DecayOutcome(0, 9, 0), $SDR_OUT_STAY, "sans poids « rester » : pas de tirage, l'etat reste")
    _eq(StateDecayRules_DecayTotal(5, -2), 5, "anciennete negative : traitee comme zero")
    SRandom(1196)
    Local $bNeverFalls = True
    Local $iFalls = 0
    For $i = 1 To 2000
        If StateDecayRules_DrawDecay(5, 0) = $SDR_OUT_FALL Then $bNeverFalls = False
        If StateDecayRules_DrawDecay(0, 50) = $SDR_OUT_FALL Then $bNeverFalls = False
        If StateDecayRules_DrawDecay(5, 5) = $SDR_OUT_FALL Then $iFalls += 1
    Next
    _ok($bNeverFalls, "tirage : jamais de chute au tour de la pose ni sans poids « rester »")
    _ok($iFalls > 850 And $iFalls < 1150, "tirage 5 / 5 : une chute sur deux (" & $iFalls & "/2000)")

    ; --- Invisible -----------------------------------------------------------
    _eq(StateDecayRules_InvisibleTotal(5, 0), 8, "invisible, pose : 5 rester + 3 changer de place")
    _eq(_Test_SdrInvisibleRolls(5, 0, $SDR_OUT_FALL), 0, "invisible, pose : ne reapparait pas")
    _eq(_Test_SdrInvisibleRolls(5, 0, $SDR_OUT_MOVE), 3, "invisible, pose : 3 jets le deplacent")
    _eq(StateDecayRules_InvisibleTotal(5, 2), 12, "invisible, anciennete 2 : 5 + 3 + 4")
    _eq(_Test_SdrInvisibleRolls(5, 2, $SDR_OUT_STAY), 5, "invisible, anciennete 2 : 5 jets rester")
    _eq(_Test_SdrInvisibleRolls(5, 2, $SDR_OUT_MOVE), 3, "invisible, anciennete 2 : 3 jets changer de place")
    _eq(_Test_SdrInvisibleRolls(5, 2, $SDR_OUT_FALL), 4, "invisible, anciennete 2 : 4 jets reapparaitre (deux fois l'anciennete)")

    ; --- Discute -------------------------------------------------------------
    _eq($SDR_CHAT_SIDES, 5, "discute : rejouee un tour sur cinq")
    _ok(StateDecayRules_ChatTriggers(0) And Not StateDecayRules_ChatTriggers(1) And Not StateDecayRules_ChatTriggers(4), _
            "discute : seul le jet 0 rejoue la discussion")
    _eq(StateDecayRules_ChatTotal(), 132, "discute : 132 jets")
    _eq(_Test_SdrChatRolls($SDR_CHAT_NOTHING), 80, "discute : 80 jets sans effet")
    _eq(_Test_SdrChatRolls($SDR_CHAT_END), 6, "discute : 6 jets y mettent fin")
    _eq(_Test_SdrChatRolls($SDR_CHAT_LAUGH), 20, "discute : 20 jets Mort de rire")
    _eq(_Test_SdrChatRolls($SDR_CHAT_SULK), 12, "discute : 12 jets Boude")
    _eq(_Test_SdrChatRolls($SDR_CHAT_DISSIPATED), 8, "discute : 8 jets Dissipe")
    _eq(_Test_SdrChatRolls($SDR_CHAT_LOST), 6, "discute : 6 jets Largue")
    _eq(UBound(StateDecayRules_ChatWeights()), $SDR_CHAT_COUNT, "discute : un poids par issue")

    ; --- Durees fixes --------------------------------------------------------
    _ok(Not StateDecayRules_IsExpired(3, 0) And Not StateDecayRules_IsExpired(3, 2), "duree 3 : l'etat joue les anciennetes 0, 1 et 2")
    _ok(StateDecayRules_IsExpired(3, 3), "duree 3 : il tombe a l'anciennete 3")
    _ok(StateDecayRules_IsExpired(4, 4) And Not StateDecayRules_IsExpired(4, 3), "duree 4 : il tombe a l'anciennete 4")
    _ok(Not StateDecayRules_IsExpired(0, 99), "sans duree fixe : jamais")

    ; --- Enrage, betise renvoyee, anciennete ---------------------------------
    _ok(Not StateDecayRules_RageFires(0, True), "enrage : rien au tour de la pose")
    _ok(StateDecayRules_RageFires(1, True), "enrage : l'attaque part au tour suivant")
    _ok(Not StateDecayRules_RageFires(1, False) And StateDecayRules_RageFires(4, True), _
            "enrage : un eleve hors d'etat d'agir attend de pouvoir attaquer")
    _eq(StateDecayRules_ReflectDamage(4), 4, "betise renvoyee : autant que la perte")
    _eq(StateDecayRules_ReflectDamage(1), 1, "betise renvoyee : 1 pour 1")
    _eq(StateDecayRules_ReflectDamage(0), 1, "betise renvoyee : jamais moins d'un point")
    _eq(StateDecayRules_NextAge(0), 1, "anciennete : +1 par tour")
    _eq(StateDecayRules_NextAge(6), 7, "anciennete : 6 puis 7")
    _eq(StateDecayRules_NextAge(-1), 1, "anciennete negative : repart de zero")

    ; --- Table du seed -------------------------------------------------------
    _Test_OpenSharedSeededDb()
    _eq(_Test_Orphans("etat_turn_rules", "etat_id", "etats"), 0, "etat_turn_rules.etat_id -> etats (0 orphelin)")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_turn_rules WHERE turn_attack <> -1 AND turn_attack NOT IN (SELECT id FROM student_attacks)"), 0, _
            "etat_turn_rules.turn_attack -> student_attacks")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_turn_rules WHERE rule NOT IN ('', '" & $SDR_RULE_LAUGH & "', '" & $SDR_RULE_REFLECT & "', '" & _
            $SDR_RULE_INVISIBLE & "', '" & $SDR_RULE_HEARTBREAK & "', '" & $SDR_RULE_CHAT & "', '" & $SDR_RULE_DEMOTIVATE & "', '" & $SDR_RULE_RAGE & "')"), 0, _
            "etat_turn_rules.rule : regles connues de StateTurn")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_turn_rules WHERE stay < 0 OR stay_fear < 0 OR stay_fear > stay OR fixed_turns < 0 OR turn_damage < 0"), 0, _
            "etat_turn_rules : poids et durees positifs, Crainte jamais au-dessus du poids de base")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_turn_rules WHERE turn_damage > 0 AND turn_attack = -1"), 0, "un coup par tour porte toujours une attaque")

    ; Tirage de chute.
    _eq(_Test_SdrRow("Mort de rire"), "laugh|5|2|0|Ahahah|1||0", "Mort de rire : 5 / n, Crainte 2 / n, coup « Ahahah » de 1")
    _eq(_Test_SdrRow("Dissipé"), "reflect|8|4|0|Dissipé|0||0", "Dissipé : 8 / n, Crainte 4 / n, renvoie la betise perdue")
    _eq(_Test_SdrRow("Largué"), "|8|4|0||0||0", "Largué : 8 / n, Crainte 4 / n")
    _eq(_Test_SdrRow("Tétanisé"), "|100|0|0||0||1", "Tétanisé : 100 / n")
    _eq(_Test_SdrRow("KO"), "|5|0|0||0||1", "KO : 5 / n")
    _eq(_Test_SdrRow("Enervé"), "|7|0|0||0||0", "Enervé : 7 / n")
    _eq(_Test_SdrRow("Mastication"), "|2|0|0|Mâchouillage|1|S_Chomp|0", "Mastication : 2 / n, coup « Mâchouillage » de 1 et son mot")
    _eq(_Test_SdrRow("Clone"), "|10|0|0||0||0", "Clone : 10 / n")
    _eq(_Test_SdrRow("Invisible"), "invisible|5|0|0||0||1", "Invisible : 5 rester, regle a trois issues")
    _eq(_Test_SdrRow("Coeur brisé"), "heartbreak|8|0|0||0||0", "Coeur brisé : 8 / n vers Tétanisé")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_turn_rules WHERE stay_fear > 0"), 3, "Crainte ne pese que sur trois etats")
    ; Durees fixes.
    _eq(_Test_SdrRow("Inoffensif"), "|0|0|3||0||0", "Inoffensif : 3 tours")
    _eq(_Test_SdrRow("Transfert vital"), "|0|0|3||0||0", "Transfert vital : tombe a l'anciennete 3, apres son quatrieme soin")
    _eq(_Test_SdrRow("Mal au crâne"), "|0|0|4||0||0", "Mal au crâne : 4 tours")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_effets f JOIN etat_turn_rules r ON r.etat_id = f.etat_id WHERE r.fixed_turns > 0 AND f.duration > 0"), 0, _
            "une duree fixe n'est pas doublee d'une duree d'effet")
    ; Coups sans tirage, regles particulieres.
    _eq(_Test_SdrRow("Critérium"), "|0|0|0|Tic tic tic|1||0", "Critérium : coup « Tic tic tic » de 1")
    _eq(_Test_SdrRow("Chantonne"), "|0|0|0|Vaninahahaaah !|1||0", "Chantonne : coup « Vaninahahaaah ! » de 1, ne tombe pas seul")
    _eq(_Test_SdrRow("Supplice vaudou"), "|0|0|0|'pique'|2||0", "Supplice vaudou : coup « 'pique' » de 2")
    _eq(_Test_SdrRow("Discute"), "chat|0|0|0||0||0", "Discute : regle de la discussion")
    _eq(_Test_SdrRow("Démotivant"), "demotivate|0|0|0||0||0", "Démotivant : ne tombe pas seul")
    _eq(_Test_SdrRow("Enragé"), "rage|0|0|0|Rage|0||0", "Enragé : lance Rage")
    _eq(_Test_ScalarText("SELECT group_concat(name, ',') FROM (SELECT e.name FROM etat_turn_rules r JOIN etats e ON e.id = r.etat_id " & _
            "WHERE r.inactive = 1 ORDER BY e.id)"), "Endormi,Tétanisé,KO,Invisible,Travail personnel,Au coin", _
            "etats qui mettent l'eleve hors d'etat d'agir")

    ; Ce que la table remplace n'est plus joue ailleurs.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_effets WHERE target = 'teacher' AND stat = 'self_control' AND operator = 'sub'"), 0, _
            "plus de retrait fixe de self-control par etat : ce sont des coups")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_effets WHERE stat IN ('hidden_move', 'violent_attack')"), 0, _
            "deplacement de l'invisible et attaque de l'enrage : regles du tour des etats")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_attacks WHERE attack_id IN (SELECT id FROM student_attacks WHERE name IN ('Rage', 'Tic tic tic'))"), 0, _
            "Rage et Tic tic tic ne sont plus tirees au poids par l'eleve")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE name = 'Rage' AND target = 'teacher' AND damages_formula = 'x'"), 1, _
            "Rage reste une attaque jouable, lancee par l'etat")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM save.sqlite_master WHERE name = 'classroom_student_states' AND sql LIKE '%age INTEGER NOT NULL DEFAULT 0%'"), 1, _
            "l'anciennete des etats est sauvegardee")

    ; --- Cablage (lecture de src\) --------------------------------------------
    _ok(StringRegExp(_Test_SdrReadSrc("Scene.au3"), '(?s)Func Scene_ProcessTurnAdvance\(.*?"turn_start".*?StateTurn_ProcessTurn\(\).*?Student_ProcessTurnActions\(\).*?EndFunc') = 1, _
            "le tour des etats passe apres les effets de debut de tour et avant l'action des eleves")
    _ok(StringInStr(_Test_SdrReadSrc("StateEngine.au3"), "negative_state_fade_up") = 0, "Crainte ne retire plus rien directement")
    Local $sTurn = _Test_SdrReadSrc("StateTurn.au3")
    _ok(StringRegExp($sTurn, "(?s)Func StateTurn_HitTeacher\(.*?StudentAttacks_DealTeacherDamage\(.*?EndFunc") = 1, _
            "un coup d'etat passe par le jet d'un coup d'eleve (resistance, critique)")
    _ok(StringInStr($sTurn, "StudentAttacks_ShowPopup") = 0, "un coup d'etat n'a pas de bulle de nom")
    _ok(StringRegExp($sTurn, "(?s)Func StateTurn_PlayDemotivate\(.*?UBound\(\$g_aStudents\).*?EndFunc") = 1, "Démotivant tire dans toute la classe")
    Local $sLogic = _Test_SdrReadSrc("StudentAttacksLogic.au3")
    _ok(StringRegExp($sLogic, "(?s)Func StudentAttacks_DispatchPendingTurn\(\).*?StudentAttacks_PopQueuedAction\(.*?StudentAttacks_ProcessTurn\(\).*?EndFunc") = 1, _
            "l'attaque imposee par un etat part avant l'action du tour")
    _ok(StringRegExp($sLogic, "(?s)Func StudentAttacks_PopQueuedAction\(.*?StudentAttacks_PopForcedAttack\(.*?StudentAttacks_PopExtraAction\(.*?EndFunc") = 1, _
            "les attaques imposees passent avant les actions en plus (Supersonique)")
    _ok(StringRegExp(_Test_SdrReadSrc("StudentLogic.au3"), "(?s)Func Student_ApplyLifeDelta\(.*?StateTurn_FindReflectRule\(.*?StateTurn_OnStudentLoss\(.*?EndFunc") = 1, _
            "la betise perdue par un eleve Dissipé revient sur James")
    Local $sSave = _Test_SdrReadSrc("SavePersistence.au3")
    _ok(StringInStr($sSave, "State_SetActiveStateAge(") > 0 And StringInStr($sSave, "$STATE_ACTIVE_AGE") > 0, _
            "l'anciennete est ecrite et relue avec la sauvegarde")
EndFunc
