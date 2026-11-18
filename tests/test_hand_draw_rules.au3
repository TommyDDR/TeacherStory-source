#include-once
#include "..\src\HandDrawRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests du tirage de la main d'actions de James (issue #1218) : poids par famille
; et nombre de skills appris, malus de la main precedente, tirage au poids sans
; remise, repli sur la recharge la plus courte -- et la famille de chaque action
; dans le seed.
;
; La regression attrapee est muette en jeu : un tirage redevenu uniforme ou une
; action mal classee ne se voient qu'en comptant les mains sur des dizaines de
; cours.

; Ids tires, joints par des virgules.
Func _Test_HdrJoin(ByRef $aValues)
    Local $sOut = ""
    For $i = 0 To UBound($aValues) - 1
        If $i > 0 Then $sOut &= ","
        $sOut &= $aValues[$i]
    Next
    Return $sOut
EndFunc

Func Test_HandDrawRules()
    _Test_Section("HandDrawRules (tirage de la main de James #1218)")

    ; --- Poids selon le nombre de skills appris (Teacher, methode 4894) -------
    Local $aLearned[10] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
    Local $aBase[10] = [4, 4, 4, 4, 4, 5, 5, 6, 6, 7]
    Local $aSkill[10] = [4, 4, 3, 3, 2, 2, 2, 2, 2, 2]
    For $i = 0 To UBound($aLearned) - 1
        _eq(HandDrawRules_BaseWeight($aLearned[$i]), $aBase[$i], $aLearned[$i] & " skills appris : poids d'une action de base")
        _eq(HandDrawRules_LearnedWeight($aLearned[$i]), $aSkill[$i], $aLearned[$i] & " skills appris : poids d'un skill appris")
    Next
    _eq(HandDrawRules_BaseWeight(20), 7, "20 skills appris : base plafonnee a 7")
    _eq(HandDrawRules_LearnedWeight(20), 2, "20 skills appris : skill appris plancher a 2")

    ; --- Main precedente : -1, minimum 1 -------------------------------------
    _eq(HandDrawRules_Weight(False, 0, False), 4, "action de base, hors main precedente")
    _eq(HandDrawRules_Weight(False, 9, True), 6, "action de base deja tiree : 7 - 1")
    _eq(HandDrawRules_Weight(True, 1, True), 3, "skill appris deja tire : 4 - 1")
    _eq(HandDrawRules_Weight(True, 6, True), 1, "skill appris deja tire : 2 - 1")

    ; --- Tirage au poids ------------------------------------------------------
    Local $aW[3] = [4, 2, 1]
    _eq(HandDrawRules_TotalWeight($aW), 7, "total des poids")
    _eq(HandDrawRules_PickWeighted($aW, 0), 0, "jet 0 : premiere action")
    _eq(HandDrawRules_PickWeighted($aW, 3), 0, "jet 3 : encore la premiere")
    _eq(HandDrawRules_PickWeighted($aW, 4), 1, "jet 4 : deuxieme action")
    _eq(HandDrawRules_PickWeighted($aW, 6), 2, "jet 6 : troisieme action")
    _eq(HandDrawRules_PickWeighted($aW, 7), -1, "jet hors bornes : -1")

    ; Sans remise : apres la 1re (poids 4, jet 0), le jet 0 designe la suivante.
    Local $aIds[4] = [10, 20, 30, 40]
    Local $aCd[4] = [0, 0, 0, 0]
    Local $aWts[4] = [4, 2, 1, 1]
    Local $aPicked[0], $aReset[0]
    Local $aRolls[3] = [0, 0, 2]
    _eq(HandDrawRules_DrawSlotsWithRolls($aIds, $aWts, $aCd, 3, $aPicked, $aReset, $aRolls), 3, "3 emplacements tires")
    _eq(_Test_HdrJoin($aPicked), "10,20,40", "tirage sans remise, au poids restant")
    _eq(UBound($aReset), 0, "aucune action en repli")

    ; --- Repli : recharges croissantes, ordre de la liste a egalite, remise a 0
    Local $aCd2[4] = [0, 3, 1, 1]
    Local $aRolls2[1] = [0]
    _eq(HandDrawRules_DrawSlotsWithRolls($aIds, $aWts, $aCd2, 4, $aPicked, $aReset, $aRolls2), 4, "4 emplacements : 1 pret + 3 en repli")
    _eq(_Test_HdrJoin($aPicked), "10,30,40,20", "l'action prete d'abord, puis la recharge la plus courte")
    _eq(_Test_HdrJoin($aReset), "30,40,20", "les actions en repli voient leur recharge remise a 0")

    ; Pool epuise : moins d'actions que d'emplacements.
    Local $aOne[1] = [7]
    Local $aOneW[1] = [4]
    Local $aOneCd[1] = [0]
    _eq(HandDrawRules_DrawSlots($aOne, $aOneW, $aOneCd, 3, $aPicked, $aReset), 1, "une seule action : un seul emplacement rempli")
    Local $aNone[0]
    _eq(HandDrawRules_DrawSlots($aNone, $aNone, $aNone, 3, $aPicked, $aReset), 0, "pool vide : rien")

    ; Frequences : poids 4 contre 1, 1 emplacement.
    Local $aTwo[2] = [1, 2]
    Local $aTwoW[2] = [4, 1]
    Local $aTwoCd[2] = [0, 0]
    SRandom(1218)
    Local $iFirst = 0
    For $i = 1 To 2500
        HandDrawRules_DrawSlots($aTwo, $aTwoW, $aTwoCd, 1, $aPicked, $aReset)
        If $aPicked[0] = 1 Then $iFirst += 1
    Next
    _ok($iFirst > 1850 And $iFirst < 2150, "poids 4 contre 1 : sort 4 fois sur 5 (" & $iFirst & "/2500)")

    ; --- Seed : famille de chaque action de la main aleatoire -----------------
    _Test_OpenSharedSeededDb()
    _eq(_Test_ScalarText("SELECT group_concat(id, ',') FROM (SELECT id FROM skills WHERE hand_group = 'base' ORDER BY id)"), _
            "0,3,4,5,8,9,14,15,16,17,18,19,20,21", "actions de base : rang wZP >= 2 de l'original")
    _eq(_Test_ScalarText("SELECT group_concat(id, ',') FROM (SELECT id FROM skills WHERE hand_group = 'learned' ORDER BY id)"), _
            "22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47", "skills appris : rang wZP = 1 de l'original")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_availability a JOIN skills s ON s.id = a.skill_id " & _
            "WHERE a.availability_mode = 'random_hand' AND s.hand_group IS NULL"), 0, "toute action de la main aleatoire a une famille")

    ; --- Garde : plus de tirage uniforme dans la main ------------------------
    Local $sLogic = FileRead(@ScriptDir & "\..\src\SkillsLogic.au3")
    _ok(Not StringInStr($sLogic, "Random(0, UBound($aPool) - 1, 1)"), "SkillsLogic : plus aucun tirage uniforme d'un pool d'actions")
EndFunc
