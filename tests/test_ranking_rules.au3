#include-once
#include "..\src\RankingRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Classement : professeur du mois, records, tableau d'honneur (issue #1264).
;
; Contrat teste :
;
;   1. LE PROFIL : bornes du facteur decalees de la tendance par periode close,
;      tenues dans [plancher, plafond] ; tirage uniforme entre les bornes
;      (incluses) ; jackpot multiplicateur sous son pourcentage.
;   2. LE MOIS : periode close apres 3 missions ; vainqueur au meilleur score,
;      James devant a egalite ; affichage par score, puis titres, puis ordre ;
;      prime de 20 x le grade.
;   3. LES RECORDS : plus grand = meilleur, sauf la mission la plus courte ;
;      serie dans les temps remise a zero aux heures sup ; note affichee.
;   4. LE TABLEAU D'HONNEUR : meilleurs puis pires parmi les autres, jamais un
;      eleve dans les deux listes, departage par anciennete.
;   5. LA BASE : cinq collegues de reference avec leur sprite, tables du
;      classement dans la sauvegarde.
;   6. L'EQUILIBRAGE (issue #1319) : aucun collegue n'a un facteur moyen
;      au-dessus de 100 % ; James a XP pleine gagne un peu plus d'un mois sur
;      deux, M. Nuke environ un sur six (simulation a graine fixe).

Func Test_RankingRules()
    _Test_Section("Classement (#1264)")

    ; --- 1. Profil ------------------------------------------------------------
    Local $iLo, $iHi
    RankingRules_GetFactorRange(110, 130, -10, 50, 130, 0, $iLo, $iHi)
    _eq($iLo & "-" & $iHi, "110-130", "fin de carriere, 1re periode : bornes de reference")
    RankingRules_GetFactorRange(110, 130, -10, 50, 130, 3, $iLo, $iHi)
    _eq($iLo & "-" & $iHi, "80-100", "fin de carriere, 4e periode : -10 par periode close")
    RankingRules_GetFactorRange(110, 130, -10, 50, 130, 20, $iLo, $iHi)
    _eq($iLo & "-" & $iHi, "50-50", "fin de carriere : tenue au plancher")
    RankingRules_GetFactorRange(50, 70, 10, 50, 130, 10, $iLo, $iHi)
    _eq($iLo & "-" & $iHi, "130-130", "jeune ambitieuse : tenue au plafond")

    _eq(RankingRules_ComputeGain(100, 40, 160, 0, 100, 0, 0), 40, "tirage au plus bas : borne basse")

    ; Gain de James (issue #1365) : l'XP de mission, bornee a celle vraiment
    ; recue ; jauge pleine au niveau maximum, plus de points.
    _eq(RankingRules_GetJamesGain(70, 70, False), 70, "James : XP de mission entierement recue")
    _eq(RankingRules_GetJamesGain(70, 20, True), 20, "James : jauge remplie en route, seul le recu compte")
    _eq(RankingRules_GetJamesGain(70, 0, True), 0, "James : jauge deja pleine au niveau maximum, 0 point")
    _eq(RankingRules_GetJamesGain(70, -1, True), 0, "James : recu inconnu, jauge pleine au niveau maximum, 0 point")
    _eq(RankingRules_GetJamesGain(70, -1, False), 70, "James : recu inconnu, jauge pas pleine, XP de mission")
    _eq(RankingRules_ComputeGain(100, 40, 160, 0, 100, 0.9999, 0), 160, "tirage au plus haut : borne haute incluse")
    _eq(RankingRules_ComputeGain(80, 90, 110, 0, 100, 0.5, 0), 80, "facteur 100 % : l'XP de la mission")
    _eq(RankingRules_ComputeGain(70, 30, 90, 10, 200, 0, 9), 42, "jackpot sous son pourcentage : facteur double")
    _eq(RankingRules_ComputeGain(70, 30, 90, 10, 200, 0, 10), 21, "jackpot rate a 10 sur 10 %")
    _eq(RankingRules_ComputeGain(45, 50, 50, 0, 100, 0, 0), 23, "arrondi au plus proche (22,5 -> 23)")

    ; --- 2. Mois --------------------------------------------------------------
    _ok(Not RankingRules_IsPeriodComplete(2), "2 missions : le mois continue")
    _ok(RankingRules_IsPeriodComplete(3), "3 missions : fin du mois")
    _eq(RankingRules_GetMonthReward(4), 80, "prime : 20 x le grade")
    _eq(RankingRules_GetMonthReward(0), 20, "prime : grade au moins 1")

    Local $aScores[4] = [90, 120, 120, 30]
    Local $aTitles[4] = [0, 0, 2, 5]
    Local $aOrder[4] = [0, 1, 2, 3]
    _eq(RankingRules_GetWinnerIndex($aScores, $aOrder), 1, "vainqueur : meilleur score, ordre de reference a egalite")
    _eq(_Test_Ranking_Join(RankingRules_SortByScore($aScores, $aTitles, $aOrder)), "2,1,0,3", "affichage : score puis titres")
    Local $aTie[3] = [50, 50, 10]
    Local $aTieTitles[3] = [0, 0, 0]
    Local $aTieOrder[3] = [0, 1, 2]
    _eq(RankingRules_GetWinnerIndex($aTie, $aTieOrder), 0, "egalite parfaite : James l'emporte")

    ; --- 3. Records -----------------------------------------------------------
    _ok(RankingRules_IsRecordBeaten($RANKING_RECORD_MAX_ASLEEP, 3, 0, False), "premier record : toujours etabli")
    _ok(RankingRules_IsRecordBeaten($RANKING_RECORD_MAX_ASLEEP, 4, 3, True), "endormis : plus grand = meilleur")
    _ok(Not RankingRules_IsRecordBeaten($RANKING_RECORD_MAX_ASLEEP, 3, 3, True), "egalite : record inchange")
    _ok(RankingRules_IsRecordBeaten($RANKING_RECORD_SHORTEST_MISSION, 2, 3, True), "mission la plus courte : plus petit = meilleur")
    _ok(Not RankingRules_IsRecordBeaten($RANKING_RECORD_SHORTEST_MISSION, 4, 3, True), "mission plus longue : record inchange")
    _eq(RankingRules_NextInTimeStreak(2, True), 3, "serie : +1 dans les temps")
    _eq(RankingRules_NextInTimeStreak(5, False), 0, "serie : heures sup, retour a zero")
    _eq(RankingRules_FormatGrade(12), "12", "note entiere")
    _eq(RankingRules_FormatGrade(12.5), "12,5", "note decimale a la francaise")
    _eq(RankingRules_FormatGrade(12.04), "12", "note arrondie au dixieme")
    Local $aAvg[3] = [10, 12, 14.5]
    _eq(Round(RankingRules_Average($aAvg), 2), 12.17, "moyenne de classe")

    ; --- 4. Tableau d'honneur -------------------------------------------------
    Local $aGrades[6] = [12, 18, 5, 18, 9, 14]
    Local $aIds[6] = [10, 11, 12, 13, 14, 15]
    Local $aBest, $aWorst
    RankingRules_SelectHonorRoll($aGrades, $aIds, 2, $aBest, $aWorst)
    _eq(_Test_Ranking_Join($aBest), "1,3", "meilleurs : 18 puis 18, le plus ancien d'abord")
    _eq(_Test_Ranking_Join($aWorst), "2,4", "pires : 5 puis 9")
    RankingRules_SelectHonorRoll($aGrades, $aIds, 4, $aBest, $aWorst)
    _eq(_Test_Ranking_Join($aBest), "1,3,5,0", "4 meilleurs")
    _eq(_Test_Ranking_Join($aWorst), "2,4", "pires : seulement ceux hors des meilleurs")
    Local $aNone[0], $aNoIds[0]
    RankingRules_SelectHonorRoll($aNone, $aNoIds, 10, $aBest, $aWorst)
    _eq(UBound($aBest) + UBound($aWorst), 0, "aucun eleve : tableau vide")

    ; --- 5. Base --------------------------------------------------------------
    _Test_OpenSharedSeededDb()
    _eq(_Test_Count("ranking_teachers"), 5, "cinq collegues de reference")
    Local $aSprites[0]
    _Test_ColumnValues("SELECT sprite FROM ranking_teachers", $aSprites)
    _eq(UBound($aSprites), 5, "un sprite par collegue")
    _eq(_Test_CountMissingFiles($aSprites), 0, "sprite de chaque collegue present")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM ranking_teachers WHERE factor_min > factor_max OR factor_floor > factor_ceil"), 0, _
            "bornes des profils coherentes")
    _eq(_Test_Count("save.ranking_scores"), 0, "sauvegarde neuve : aucun score")
    _eq(_Test_Count("save.honor_roll"), 0, "sauvegarde neuve : tableau d'honneur vide")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM ranking_teachers WHERE character_key <> ''"), 3, _
            "trois assistants dessines avec leur sprite du jeu")

    ; --- 6. Equilibrage -------------------------------------------------------
    Local $aRes, $iRows, $iCols
    _SQLite_GetTable2d($g_hSaveDb, "SELECT name, factor_min, factor_max, trend, factor_floor, factor_ceil, " & _
            "jackpot_pct, jackpot_mult FROM ranking_teachers ORDER BY sort_order, id", $aRes, $iRows, $iCols)
    Local $iAbove = 0
    For $r = 1 To $iRows
        For $iPeriod = 0 To 30
            RankingRules_GetFactorRange($aRes[$r][1], $aRes[$r][2], $aRes[$r][3], $aRes[$r][4], $aRes[$r][5], $iPeriod, $iLo, $iHi)
            If ($iLo + $iHi) / 2 > 100 Then $iAbove += 1
        Next
    Next
    _eq($iAbove, 0, "aucun collegue au-dessus de 100 % en moyenne, a aucun mois")

    Local $iJamesWins = 0, $iNukeWins = 0, $iMonths = 0
    _Test_Ranking_SimulateMonths($aRes, $iRows, 3, 24, 40, $iJamesWins, $iNukeWins, $iMonths)
    Local $fJames = 100 * $iJamesWins / $iMonths
    Local $fNuke = 100 * $iNukeWins / $iMonths
    _ok($fJames >= 45 And $fJames <= 70, "James a XP pleine gagne environ un mois sur deux (" & Round($fJames) & " %)")
    _ok($fNuke >= 8 And $fNuke <= 25, "M. Nuke gagne environ un mois sur six (" & Round($fNuke) & " %)")
EndFunc

; Simule $iPerPeriod mois a chacune des periodes $iFrom..$iTo : James marque l'XP
; pleine de chaque mission, chaque collegue son tirage. Graine fixe.
Func _Test_Ranking_SimulateMonths(ByRef $aRes, $iRows, $iFrom, $iTo, $iPerPeriod, ByRef $iJamesWins, ByRef $iNukeWins, ByRef $iMonths)
    SRandom(1319)
    Local $iLo, $iHi
    Local $iNukeIdx = -1
    For $r = 1 To $iRows
        If $aRes[$r][0] = "Monsieur Nuke" Then $iNukeIdx = $r
    Next
    For $iPeriod = $iFrom To $iTo
        For $m = 1 To $iPerPeriod
            Local $aScores[$iRows + 1], $aOrder[$iRows + 1]
            For $i = 0 To $iRows
                $aScores[$i] = 0
                $aOrder[$i] = $i
            Next
            For $iMission = 1 To $RANKING_PERIOD_MISSIONS
                Local $iRefXp = 10 * Random(4, 12, 1)
                $aScores[0] += $iRefXp
                For $r = 1 To $iRows
                    RankingRules_GetFactorRange($aRes[$r][1], $aRes[$r][2], $aRes[$r][3], $aRes[$r][4], $aRes[$r][5], $iPeriod, $iLo, $iHi)
                    $aScores[$r] += RankingRules_ComputeGain($iRefXp, $iLo, $iHi, $aRes[$r][6], $aRes[$r][7], Random(), Random(0, 99, 1))
                Next
            Next
            Local $iWinner = RankingRules_GetWinnerIndex($aScores, $aOrder)
            If $iWinner = 0 Then $iJamesWins += 1
            If $iWinner = $iNukeIdx Then $iNukeWins += 1
            $iMonths += 1
        Next
    Next
EndFunc

Func _Test_Ranking_Join($aValues)
    Local $s = ""
    For $i = 0 To UBound($aValues) - 1
        $s &= ($i = 0 ? "" : ",") & $aValues[$i]
    Next
    Return $s
EndFunc
