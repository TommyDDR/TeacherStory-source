#include-once
#include "..\src\StudentTurnRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests du tour des eleves (issue #1195) : hostiles de depart, initiative, tirage
; au poids, ultime, mains levees -- et les tables d'actions du seed.
;
; La regression attrapee est muette en jeu : un tirage redevenu uniforme, un
; compteur qui ne tient plus compte de l'hostilite ou une table decalee ne se
; voient qu'en comptant les attaques sur des dizaines de cours.

Func _Test_StrReadSrc($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Nombre de jets qui designent $iIndex dans la liste de poids $aWeights.
Func _Test_StrRolls(ByRef $aWeights, $iIndex)
    Local $iHits = 0
    For $iRoll = 0 To StudentTurnRules_TotalWeight($aWeights) - 1
        If StudentTurnRules_PickWeighted($aWeights, $iRoll) = $iIndex Then $iHits += 1
    Next
    Return $iHits
EndFunc

; Actions d'un caractere dans l'ordre de sa liste : « nom(poids),nom(poids) ».
Func _Test_StrCharacterTable($iCharacterId)
    Return _Test_ScalarText("SELECT group_concat(label, ',') FROM (SELECT a.name || '(' || c.weight || ')' AS label " & _
            "FROM character_attacks c JOIN student_attacks a ON a.id = c.attack_id WHERE c.character_id = " & Int($iCharacterId) & _
            " ORDER BY c.rowid)")
EndFunc

Func Test_StudentTurnRules()
    _Test_Section("StudentTurnRules (tour des eleves #1195)")

    ; --- Hostiles au debut d'un cours (issue #1234) ---------------------------
    ; Chance = hostilite du caractere x (2 + niveau) %, plafonnee a 75 %.
    _eq(StudentTurnRules_HostileChancePct(1, 1), 3, "niveau 1, caractere calme : 3 %")
    _eq(StudentTurnRules_HostileChancePct(5, 1), 15, "niveau 1, caractere dur : 15 %")
    _eq(StudentTurnRules_HostileChancePct(3, 14), 48, "niveau 14, hostilite 3 : 48 %")
    _eq(StudentTurnRules_HostileChancePct(5, 40), 75, "jamais plus de 75 %")
    _eq(StudentTurnRules_HostileChancePct(0, 0), 3, "valeurs invalides : hostilite 1, niveau 1")
    _eq(StudentTurnRules_MaxInitialHostiles(8), 4, "jamais plus de la moitie de la classe")
    _eq(StudentTurnRules_MaxInitialHostiles(5), 2, "moitie arrondie en dessous")
    _eq(StudentTurnRules_MaxInitialHostiles(0), 0, "classe vide : personne")

    ; --- Tirage au poids -----------------------------------------------------
    Local $aWeights[4] = [10, -1, 0, 5]
    _eq(StudentTurnRules_TotalWeight($aWeights), 15, "les poids nuls ou negatifs ne comptent pas")
    _eq(_Test_StrRolls($aWeights, 0), 10, "poids 10 : 10 jets")
    _eq(_Test_StrRolls($aWeights, 1), 0, "poids -1 (ultime) : ne sort jamais")
    _eq(_Test_StrRolls($aWeights, 2), 0, "poids 0 : ne sort jamais")
    _eq(_Test_StrRolls($aWeights, 3), 5, "poids 5 : 5 jets")
    _eq(StudentTurnRules_PickWeighted($aWeights, 15), -1, "jet hors bornes : -1")
    _eq(StudentTurnRules_PickWeighted($aWeights, -1), -1, "jet negatif : -1")
    Local $aNone[2] = [0, -1]
    _eq(StudentTurnRules_DrawWeighted($aNone), -1, "rien ne peut sortir : -1")
    Local $aEmpty[0]
    _eq(StudentTurnRules_DrawWeighted($aEmpty), -1, "liste vide : -1")
    SRandom(1195)
    Local $aSeen[4] = [0, 0, 0, 0]
    For $i = 1 To 3000
        $aSeen[StudentTurnRules_DrawWeighted($aWeights)] += 1
    Next
    _ok($aSeen[1] = 0 And $aSeen[2] = 0, "tirage : ni l'ultime ni le poids nul ne sortent")
    _ok($aSeen[0] > 1800 And $aSeen[0] < 2200, "tirage : le poids 10 sort deux fois sur trois (" & $aSeen[0] & "/3000)")

    ; --- Initiative ----------------------------------------------------------
    _eq($STR_INITIATIVE_START, 20, "le compteur part de 20")
    _eq(StudentTurnRules_InitiativeStep(1, False, False, False), 1, "eleve calme : pas de 1")
    _eq(StudentTurnRules_InitiativeStep(2, False, False, False), 2, "eleve calme : pas de 2")
    _eq(StudentTurnRules_InitiativeStep(2, True, False, False), 6, "hostile : 4 de plus")
    _eq(StudentTurnRules_InitiativeStep(2, False, True, False), 6, "Acceleration : 4 de plus")
    _eq(StudentTurnRules_InitiativeStep(2, True, True, False), 10, "hostile sous Acceleration : 8 de plus")
    _eq(StudentTurnRules_InitiativeStep(1, True, False, True), 2, "Debile : pas divise par deux (5 -> 2)")
    _eq(StudentTurnRules_InitiativeStep(1, False, False, True), 0, "Debile et calme : un pas de 1 ne compte pas")
    _eq(StudentTurnRules_NextInitiative(20, 6), 14, "le compteur descend du pas")
    _eq(StudentTurnRules_NextInitiative(3, 6), 0, "le compteur ne passe pas sous zero")
    _eq(StudentTurnRules_ActorWeight(True), 5, "un hostile pese 5 dans le tirage de celui qui agit")
    _eq(StudentTurnRules_ActorWeight(False), 1, "un eleve calme pese 1")

    ; Celui qui agit est tire dans le groupe au compteur le plus bas.
    Local $aInitiatives[6] = [12, 4, 9, 4, 0, 4]
    Local $aCandidates[4] = [0, 1, 3, 5]    ; l'eleve 4 (compteur 0) ne peut pas agir
    Local $aGroup[0]
    _eq(StudentTurnRules_LowestInitiativeGroup($aCandidates, $aInitiatives, $aGroup), 3, "trois eleves au compteur le plus bas")
    _eq($aGroup[0] & "," & $aGroup[1] & "," & $aGroup[2], "1,3,5", "le groupe garde l'ordre des candidats")
    Local $aNoCandidate[0]
    _eq(StudentTurnRules_LowestInitiativeGroup($aNoCandidate, $aInitiatives, $aGroup), 0, "aucun candidat : groupe vide")

    ; --- Poids d'une action --------------------------------------------------
    _eq(StudentTurnRules_AttackWeight(16, False), 16, "action nouvelle : son poids de table")
    _eq(StudentTurnRules_AttackWeight(16, True), 8, "action repetee : moitie moins")
    _eq(StudentTurnRules_AttackWeight(3, True), 2, "action repetee : 1,5 arrondi a 2")
    _eq(StudentTurnRules_AttackWeight(1, True), 1, "action repetee : 0,5 arrondi a 1, elle reste possible")
    _eq(StudentTurnRules_AttackWeight(-1, False), 0, "une ultime n'a pas de poids")

    ; --- Ultime et comptes a rebours -----------------------------------------
    _eq(StudentTurnRules_UltimaCountdown(50), 10, "seuil 50 : 10 tours")
    _eq(StudentTurnRules_UltimaCountdown(35), 7, "seuil 35 : 7 tours")
    _eq(StudentTurnRules_UltimaCountdown(0), $STR_COUNTDOWN_NONE, "classe sans ultime : pas de compte a rebours")
    Local $iCountdown = 2
    _ok(Not StudentTurnRules_TickCountdown($iCountdown), "compte a rebours 2 : rien au premier tour")
    _ok(StudentTurnRules_TickCountdown($iCountdown), "compte a rebours 2 : part au deuxieme tour")
    _ok(StudentTurnRules_TickCountdown($iCountdown), "compte a zero non solde : reessaie au tour suivant")
    $iCountdown = $STR_COUNTDOWN_NONE
    _ok(Not StudentTurnRules_TickCountdown($iCountdown), "compte solde : ne repart jamais")
    _eq($iCountdown, $STR_COUNTDOWN_NONE, "compte solde : inchange")
    Local $bDelayInRange = True
    For $i = 1 To 200
        Local $iDelay = StudentTurnRules_DrawPassObjectDelay()
        If $iDelay < $STR_PASS_OBJECT_DELAY_MIN Or $iDelay > $STR_PASS_OBJECT_DELAY_MAX Then $bDelayInRange = False
    Next
    _ok($bDelayInRange, "« Passe un truc » part entre 2 et 6 tours")

    ; --- Mains levees --------------------------------------------------------
    ; Original (issue #1215) : n° 63 = sortir (random(2) = 0), n° 64 = question (random(3) > 0).
    _ok(StudentTurnRules_IsHandHostile($STR_HAND_OUT, 0) And Not StudentTurnRules_IsHandHostile($STR_HAND_OUT, 1), _
            "sortie : hostile une fois sur deux")
    _eq(StudentTurnRules_HandHostileSides($STR_HAND_OUT), 2, "sortie : de a deux faces")
    _ok(Not StudentTurnRules_IsHandHostile($STR_HAND_QUESTION, 0) And StudentTurnRules_IsHandHostile($STR_HAND_QUESTION, 1) And _
            StudentTurnRules_IsHandHostile($STR_HAND_QUESTION, 2), "question : hostile deux fois sur trois")
    _eq(StudentTurnRules_HandHostileSides($STR_HAND_QUESTION), 3, "question : de a trois faces")
    _ok(StudentTurnRules_IsHandHostile($STR_HAND_HEAL, 0) And Not StudentTurnRules_IsHandHostile($STR_HAND_HEAL, 1) And _
            Not StudentTurnRules_IsHandHostile($STR_HAND_HEAL, 2), "soin : hostile une fois sur trois")
    _ok(StudentTurnRules_IsHandHostile($STR_HAND_NOTE, 0) And Not StudentTurnRules_IsHandHostile($STR_HAND_NOTE, 2), _
            "note : hostile une fois sur trois")
    _eq(StudentTurnRules_HandHostileSides($STR_HAND_NOTE), 3, "note : de a trois faces")
    _eq(StudentTurnRules_HandMaxTurns($STR_HAND_QUESTION), 3, "question : 1 a 3 tours pour repondre")
    _eq(StudentTurnRules_HandMaxTurns($STR_HAND_OUT), 3, "sortie : 1 a 3 tours")
    _eq(StudentTurnRules_HandMaxTurns($STR_HAND_HEAL), 2, "soin : 1 a 2 tours")
    _eq(StudentTurnRules_HandMaxTurns($STR_HAND_NOTE), 2, "note : 1 a 2 tours")
    Local $bTurnsInRange = True
    For $i = 1 To 200
        Local $iTurns = StudentTurnRules_DrawHandTurns($STR_HAND_NOTE)
        If $iTurns < 1 Or $iTurns > 2 Then $bTurnsInRange = False
    Next
    _ok($bTurnsInRange, "le delai tire reste dans ses bornes")

    ; --- Tables du seed ------------------------------------------------------
    _Test_OpenSharedSeededDb()
    _eq(_Test_Scalar("SELECT COUNT(*) FROM character_attacks WHERE weight = 0 OR weight < -1 OR weight > 20"), 0, _
            "character_attacks : poids de 1 a 20, ou -1 pour une ultime")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM (SELECT character_id FROM character_attacks WHERE weight = -1 GROUP BY character_id HAVING COUNT(*) > 1)"), 0, _
            "character_attacks : une ultime au plus par caractere")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM character_attacks c JOIN student_attacks a ON a.id = c.attack_id WHERE (c.weight = -1) <> (a.ultima > 0)"), 0, _
            "character_attacks : le poids -1 designe les attaques a seuil de charge, et elles seules")
    _eq(_Test_ScalarText("SELECT group_concat(label, ',') FROM (SELECT a.name || '(' || c.weight || ')' AS label FROM common_attacks c " & _
            "JOIN student_attacks a ON a.id = c.attack_id ORDER BY a.id)"), _
            "Ennui(8),Rupture(1),Lève la main(3),Lève la main(1)", "table commune : Ennui, Rupture, question, note")
    _eq(_Test_ScalarText("SELECT group_concat(logic_key, ',') FROM (SELECT a.logic_key FROM common_attacks c JOIN student_attacks a ON a.id = c.attack_id " & _
            "WHERE a.name = 'Lève la main' ORDER BY c.rowid)"), "attack_raise_hand_question,attack_raise_hand_note", "table commune : question (poids 3) puis note")
    _eq(_Test_Orphans("common_attacks", "attack_id", "student_attacks"), 0, "common_attacks.attack_id -> student_attacks (0 orphelin)")
    ; Paires recalees sur l'original.
    _eq(_Test_StrCharacterTable(15), "Endormi(14),Berceuse(12),Bâillement(10),Morphée(-1)", "Gros dormeur : Berceuse et Morphée ajoutees")
    _eq(_Test_StrCharacterTable(13), "Ouin !(15)", "Fragile : une seule action")
    ; Les deux « Débile » de l'original sont separees (issue #1214) : sur un autre
    ; (n° 60) et sur soi (n° 49), poids 10 chacune.
    _eq(_Test_StrCharacterTable(39), "Débile(10),Débile(10),Grimace(6),Démotivation(4),Aura de débilité(-1)", "Tout mou : Débile sur un autre et sur soi")
    _eq(_Test_StrCharacterTable(5), "Coup de foudre(14),Papote(8),Boulette en papier(7),Dans la lune(2),Lève la main(4)", _
            "Coeur tendre : Dans la lune sur soi (n° 53)")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM character_attacks WHERE attack_id IN (SELECT id FROM student_attacks WHERE name IN ('Question de l''enfer', 'Passe un truc', 'Rage'))"), 0, _
            "Question de l'enfer, Passe un truc et Rage ne sont dans aucune table de caractere")
    ; Actions calmes : celles qu'un eleve non hostile peut faire.
    _eq(_Test_ScalarText("SELECT group_concat(id, ',') FROM (SELECT id FROM student_attacks WHERE calm = 1 ORDER BY id)"), "33,45,83,84,85", _
            "actions calmes : Ennui et les quatre mains levees")
    _eq(_Test_ScalarText("SELECT group_concat(logic_key, ',') FROM (SELECT logic_key FROM student_attacks WHERE name = 'Lève la main' ORDER BY id)"), _
            "attack_raise_hand_out,attack_raise_hand_question,attack_raise_hand_heal,attack_raise_hand_note", _
            "une attaque « Lève la main » par demande, rangees comme l'original (63 sortir, 64 question, 65 soin, 67 note)")
    ; Tout eleve calme a de quoi agir : la table commune porte Ennui.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM common_attacks c JOIN student_attacks a ON a.id = c.attack_id WHERE a.calm = 1 AND a.logic_key IS NULL"), 1, _
            "la table commune donne a chacun une action calme toujours jouable")

    ; --- Cablage (lecture de src\) --------------------------------------------
    Local $sLogic = _Test_StrReadSrc("StudentAttacksLogic.au3")
    _ok(StringRegExp($sLogic, "(?s)Func StudentAttacks_ProcessTurn\(\).*?StudentTurn_TickInitiatives\(\).*?StudentTurn_TryUltima\(.*?StudentTurn_TryPassObject\(.*?StudentTurn_PickAction\(.*?EndFunc") = 1, _
            "le tour des eleves : initiative, ultime, objet, puis action au poids")
    _ok(StringInStr($sLogic, "StudentAttacks_AccumulateChargeForAll") = 0, "plus de charge par eleve pour les ultimes")
    _ok(StringInStr(_Test_StrReadSrc("StudentLogic.au3"), "StudentTurn_PassHostility($iStudent)") > 0, "un hostile vaincu passe son hostilite")
    _ok(StringRegExp(_Test_StrReadSrc("RaiseHand.au3"), "(?s)Func RaiseHand_OnTurnAdvance\(.*?RaiseHand_TickTurn\(\).*?EndFunc") = 1, _
            "la main levee perd un tour a chaque tour de James")
    _ok(StringInStr(_Test_StrReadSrc("SkillsLogic.au3"), "RaiseHand_CancelPendingRequest()") = 0, _
            "jouer un skill ne fait plus retomber la main : seul son delai le fait")
    _ok(StringInStr(_Test_StrReadSrc("RaiseHand.au3"), "StudentTurn_SetHostile($iStudent, True)") > 0, "une main ignoree peut rendre l'eleve hostile")
    ; Le detail suit showStudentDetails, qui n'a pas de ligne « Hostile » (issue #1315).
    _ok(StringInStr(_Test_StrReadSrc("StudentInfoRules.au3") & _Test_StrReadSrc("StudentInfo.au3") & _Test_StrReadSrc("RenderStudents.au3"), _
            "DetailsHostileLabel") = 0, "pas de ligne « Hostile » dans le detail d'un eleve")
EndFunc
