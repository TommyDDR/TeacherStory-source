#include-once
#include "..\src\StudentAttackRules.au3"
#include "..\src\ClassNeighborhood.au3"
#include "_assert.au3"
#include "_db.au3"

; Regles des attaques d'eleves (issue #1214) : recharge, {life} rendus a un
; eleve, objet de « Passe un truc », distances ordinales, et le seed qui les
; porte. Sources : St 4810, 4849, 4852, 4855, 4866 ; Solver 4739, 4757, 4779 ;
; Data 4721, 4723.

; Salle de test ('.' = allee, rangee 1 vide) :
;
;     0 1 2 3 4
;   0 X X . X X
;   1 . . . . .
;   2 X X . X X
Global Const $TEST_SAR_ROWS = 3
Global Const $TEST_SAR_COLS = 5
Global Const $TEST_SAR_LAYOUT = "XX.XX" & "....." & "XX.XX"

Func _Test_SarHasTable($iRow, $iCol)
    If $iRow < 0 Or $iRow >= $TEST_SAR_ROWS Or $iCol < 0 Or $iCol >= $TEST_SAR_COLS Then Return False
    Return (StringMid($TEST_SAR_LAYOUT, $iRow * $TEST_SAR_COLS + $iCol + 1, 1) = "X")
EndFunc

Func _Test_SarOrdinal($iRow, $iCol, ByRef $iRank, ByRef $iOrdCol)
    $iRank = Neighborhood_OrdinalRow($iRow, $TEST_SAR_ROWS, $TEST_SAR_COLS, "_Test_SarHasTable")
    $iOrdCol = Neighborhood_OrdinalCol($iCol, $TEST_SAR_ROWS, $TEST_SAR_COLS, "_Test_SarHasTable")
EndFunc

Func Test_StudentAttackRules()
    _Test_Section("Attaques d'eleves : regles (#1214)")

    ; --- Recharge (St 4852) --------------------------------------------------
    _ok(StudentAttackRules_IsCooldownReady($SAR_NO_COOLDOWN, 3), "sans recharge : toujours tirable")
    _ok(StudentAttackRules_IsCooldownReady(2, 0), "recharge 2, compteur a 0 : tirable")
    _ok(Not StudentAttackRules_IsCooldownReady(2, 2), "recharge 2, compteur a 2 : pas tirable")
    _ok(Not StudentAttackRules_IsCooldownReady(0, 2), "Ennui (recharge 0) n'est pas tirable avec un compteur non nul")
    _eq(StudentAttackRules_NextCooldown(3, 0), 3, "le compteur prend la recharge de l'attaque")
    _eq(StudentAttackRules_NextCooldown($SAR_NO_COOLDOWN, 2), 2, "une attaque sans recharge ne touche pas au compteur")
    _eq(StudentAttackRules_NextCooldown(0, 2), 0, "Ennui remet le compteur a 0")

    ; --- {life} rendus (St 4849, 4810) ---------------------------------------
    _eq(StudentAttackRules_LifeGivenByLevel(1), -1, "niveau 1 : 1 point rendu (Punaises)")
    _eq(StudentAttackRules_LifeGivenByLevel(3), -2, "niveau 3 : 2 points rendus")
    _eq(StudentAttackRules_LifeGivenByLevel(4), -3, "niveau 4 : 3 points rendus (Tu m'expliques ?)")
    Local $aNone[0]
    _eq(StudentAttackRules_ApplyReceiverStates(-1, $aNone), -1, "sans etat : le gain reste un gain")
    Local $aDumb[1] = [$SAR_ETAT_DUMB]
    _eq(StudentAttackRules_ApplyReceiverStates(-1, $aDumb), 0, "Débile : le gain devient nul")
    _eq(StudentAttackRules_ApplyReceiverStates(2, $aDumb), 1, "Débile : une perte baisse d'un point")
    Local $aDropped[1] = [$SAR_ETAT_DROPPED]
    _eq(StudentAttackRules_ApplyReceiverStates(-1, $aDropped), 1, "Largué : le gain devient une perte")
    Local $aBoth[2] = [$SAR_ETAT_DROPPED, $SAR_ETAT_DUMB]
    _eq(StudentAttackRules_ApplyReceiverStates(-3, $aBoth), 2, "Largué puis Débile : dans l'ordre de pose")

    ; --- Objet de « Passe un truc » (St 4855) ---------------------------------
    ; Poids : regle commune des objets de collection (test_collection_item_weights).
    _eq($SAR_OBJECT_MIN_RARITY & ".." & $SAR_OBJECT_MAX_RARITY, "0..3", "raretes passees : 0 a 3")
    ; Objet attrape au vol (issue #1357).
    _eq($SAR_PASS_CATCH_PERCENT, 0, "attrape au vol desactive : toujours rate, comme l'original")
    _ok(StudentAttackRules_IsPassCaught(True, $SAR_PASS_CATCH_PERCENT - 1), "attrape au vol : tirage sous la chance")
    _ok(Not StudentAttackRules_IsPassCaught(True, $SAR_PASS_CATCH_PERCENT), "rate : tirage egal a la chance")
    _ok(Not StudentAttackRules_IsPassCaught(True, 99), "rate : tirage le plus haut")
    _ok(Not StudentAttackRules_IsPassCaught(False, 0), "une cible inactive n'attrape jamais l'objet")
    _eq($g_aSarDropSpots[0][0] & "," & $g_aSarDropSpots[0][1], "-1,1", "point de chute : d'abord en bas a gauche")
    _eq($g_aSarDropSpots[$SAR_DROP_SPOT_COUNT - 1][0] & "," & $g_aSarDropSpots[$SAR_DROP_SPOT_COUNT - 1][1], "0,0", _
            "point de chute : la case de la cible en dernier")

    ; --- Tirages ---------------------------------------------------------------
    Local $aList[5] = [1, 2, 3, 4, 5]
    StudentAttackRules_TrimToCount($aList, 3)
    _eq(UBound($aList), 3, "il en reste 3")
    Local $aShort[2] = [1, 2]
    StudentAttackRules_TrimToCount($aShort, 3)
    _eq(UBound($aShort), 2, "une liste plus courte reste entiere")

    ; --- Distances ordinales (Solver 4739, 4757) ------------------------------
    Local $iRankA = 0, $iColA = 0, $iRankB = 0, $iColB = 0
    _Test_SarOrdinal(0, 1, $iRankA, $iColA)
    _Test_SarOrdinal(2, 3, $iRankB, $iColB)
    _eq($iRankA & "," & $iColA, "0,1", "(0,1) : rang 0, colonne 1")
    _eq($iRankB & "," & $iColB, "1,2", "(2,3) : la rangee vide et l'allee ne comptent pas")
    _ok(Neighborhood_IsWithinOrdinalDistance($iRankA, $iColA, $iRankB, $iColB, 1), "(0,1) et (2,3) sont voisins, en diagonale")
    _Test_SarOrdinal(2, 4, $iRankB, $iColB)
    _ok(Not Neighborhood_IsWithinOrdinalDistance($iRankA, $iColA, $iRankB, $iColB, 1), "(0,1) et (2,4) : distance 2")
    _ok(Neighborhood_IsWithinOrdinalDistance($iRankA, $iColA, $iRankB, $iColB, 2), "(0,1) et (2,4) : dans l'anneau 2")
    _eq(Neighborhood_OrdinalRow(1, $TEST_SAR_ROWS, $TEST_SAR_COLS, "_Test_SarHasTable"), -1, "une rangee sans table n'a pas de rang")

    ; --- Seed ------------------------------------------------------------------
    _Test_OpenSharedSeededDb()
    _eq(_Test_ScalarText("SELECT group_concat(name || '=' || cooldown, ',') FROM (SELECT name, cooldown FROM student_attacks WHERE id IN (33, 23, 86, 41, 17, 73, 56, 45) ORDER BY id)"), _
            "Coup de foudre=1,Débile=3,Ennui=0,La barbe...=3,Lève la main=2,Passe un truc=2,Rupture=1,Débile=3", _
            "recharges de l'original (CN) : Ennui 0, Débile et La barbe 3, Coup de foudre et Rupture 1, main levee et objet 2")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE target = 'teacher' AND cooldown <> -1"), 0, _
            "les attaques qui ne visent que James n'ont pas de recharge")
    _eq(_Test_ScalarText("SELECT group_concat(e.etat_id || ':' || a.name || '(' || e.weight || ')', ',') FROM etat_attacks e JOIN student_attacks a ON a.id = e.attack_id"), _
            "0:Ronflement(16),21:Papote(14)", "Endormi donne Ronflement (16), Discute donne Papote (14)")
    _eq(_Test_ScalarText("SELECT group_concat(name, ',') FROM (SELECT name FROM student_attacks WHERE cast_condition = 'asleep' ORDER BY id)"), _
            "Berceuse,Morphée,Ronflement", "attaques d'un eleve endormi : Berceuse, Morphee, Ronflement")
    _eq(_Test_ScalarText("SELECT group_concat(name, ',') FROM (SELECT name FROM student_attacks WHERE cast_condition = 'several_active' ORDER BY id)"), _
            "Cape d'invisibilité,Endormi,Lève la main,Malaise vagal", "plus d'un eleve actif : Cape, Endormi, sortir, Malaise vagal")
    _eq(_Test_ScalarText("SELECT target || ':' || etat || ':' || target_not_etat FROM student_attacks WHERE id = 86"), "self:3:3", _
            "Débile sur soi (n° 49), pas deja Débile")
    _eq(_Test_ScalarText("SELECT target || ':' || etat || ':' || target_not_etat FROM student_attacks WHERE id = 87"), "self:24:24", _
            "Dans la lune sur soi (n° 53), pas deja dans la lune")
    _eq(_Test_ScalarText("SELECT target FROM student_attacks WHERE id = 42"), "neighbour_any", "Lancé de voisin vise un voisin")
    _eq(_Test_ScalarText("SELECT group_concat(name, ',') FROM (SELECT name FROM student_attacks WHERE target = 'closest' ORDER BY id)"), _
            "Bonne blague,Clonage,Dans la lune,Prendre exemple,Prête son goûter", "cible « le plus proche »")
    ; Formules des groupes de St 4850.
    _eq(_Test_ScalarText("SELECT group_concat(name || '=' || damages_formula, ',') FROM (SELECT name, damages_formula FROM student_attacks WHERE id IN (69, 73, 79, 80, 72) ORDER BY id)"), _
            "Redoublants tourmenteurs=,Ronflement=x,Rupture=x,Tornade=x,Tu m'expliques ?=", _
            "Rupture, Tornade et Ronflement par niveau ; Tu m'expliques ? et Redoublants a 0")

    ; --- Cablage (lecture de src\) ----------------------------------------------
    Local $sTurn = FileRead(@ScriptDir & "\..\src\StudentTurn.au3")
    _ok(StringRegExp($sTurn, "(?s)Func StudentTurn_CanAct\(.*?g_aStudentTurnBlockingEtats.*?EndFunc") = 1 And _
            StringRegExp($sTurn, "(?s)Func StudentTurn_CanAct\(.*?cannot_act.*?EndFunc") = 0, _
            "un eleve endormi peut etre choisi pour agir (St 4865)")
    Local $sEngine = FileRead(@ScriptDir & "\..\src\StateEngine.au3")
    _ok(StringRegExp($sEngine, "(?s)Func State_AddActiveState\(.*?STATE_CHARACTER_VERY_SERIOUS.*?EndFunc") = 1, _
            "le Très sérieux ne recoit jamais Mort de rire (St 4869)")
    Local $sLogic = FileRead(@ScriptDir & "\..\src\StudentAttacksLogic.au3")
    _ok(StringRegExp($sLogic, "(?s)Func StudentAttacks_Launch\(.*?StudentAttacks_QueueCloneReplays\(.*?EndFunc") = 1, _
            "les clones rejouent l'attaque de leur source")
    _ok(StringRegExp($sLogic, "(?s)Func StudentAttacks_KnockOut\(.*?SATK_ETAT_ASLEEP.*?SATK_ETAT_LAUGHING.*?SATK_ETAT_TETANIZED.*?SATK_ETAT_CHATTING.*?EndFunc") = 1, _
            "un KO d'attaque retire Endormi, Mort de rire, Tétanisé et Discute (St 4812)")
    Local $sScripted = FileRead(@ScriptDir & "\..\src\StateScripted.au3")
    _ok(StringInStr($sScripted, "State_CopyStudentIdentity") = 0, "Clone et Copiage ne changent plus le caractere de l'eleve")
EndFunc
