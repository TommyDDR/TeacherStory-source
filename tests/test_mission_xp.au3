#include-once
#include "..\src\MissionXp.au3"
#include "_assert.au3"

; Tests de la formule d'XP des missions (issue #1069).
;
; Contrat teste :
;   1. LE BAREME valide : 16 objectifs x 4 difficultes, multiples de 10 bornes
;      entre 40 et 120.
;   2. L'ARRONDI au demi superieur, calcule en entiers : 5 mentions AB en
;      difficulte 1 valent 65, qui doit donner 70 (en flottant, 64,999...
;      tomberait a 60).
;   3. L'EFFECTIF CONCERNE : -1 ou un requis couvrant la classe = toute la
;      classe, meme regle que Mission_IsObjectiveReached.
;   4. LES HEURES SUP : exactement la moitie, sans arrondi a la dizaine.
;   5. LE PLAFOND DE NIVEAU (issue #1071) : jamais plus que l'XP requise pour
;      passer le niveau courant, arrondie a la dizaine inferieure, avant le
;      plancher de 40 ; pas de plafond sans XP requise (niveau maximum).
;
; Le module est sans dependance a l'etat du jeu, ce qui permet de l'inclure seul
; ici -- MissionModel.au3, lui, n'est pas incluable hors du jeu.

Func Test_MissionXp()
    _Test_Section("MissionXp")

    ; --- Bareme : note visee, eleves concernes, XP en difficulte 1 a 4 -------
    Local $aGrid[16][6] = [ _
            [10, 5, 50, 60, 70, 80], _
            [10, 6, 60, 70, 80, 100], _
            [10, 7, 70, 80, 100, 110], _
            [10, 8, 80, 100, 110, 120], _
            [12, 2, 40, 40, 40, 40], _
            [12, 3, 40, 50, 50, 60], _
            [12, 4, 50, 60, 70, 80], _
            [12, 5, 70, 80, 90, 100], _
            [14, 2, 40, 40, 50, 60], _
            [14, 3, 50, 60, 80, 90], _
            [14, 4, 70, 90, 100, 120], _
            [14, 5, 90, 110, 120, 120], _
            [16, 2, 50, 60, 70, 80], _
            [16, 3, 80, 90, 110, 120], _
            [16, 4, 100, 120, 120, 120], _
            [16, 5, 120, 120, 120, 120]]
    For $i = 0 To UBound($aGrid) - 1
        For $iDifficulty = 1 To 4
            _eq(MissionXp_Compute($aGrid[$i][1], $aGrid[$i][0], $iDifficulty), $aGrid[$i][1 + $iDifficulty], _
                    "bareme note " & $aGrid[$i][0] & ", " & $aGrid[$i][1] & " eleves, diff " & $iDifficulty)
        Next
    Next

    ; --- Arrondi au demi superieur (calcul entier) ----------------------------
    _eq(MissionXp_Compute(5, 12, 1), 70, "65 arrondi a 70")
    _eq(MissionXp_Compute(6, 10, 4), 100, "96 arrondi a 100")
    _eq(MissionXp_Compute(3, 12, 3), 50, "54,6 arrondi a 50")

    ; --- Bornes ----------------------------------------------------------------
    _eq(MissionXp_Compute(0, 10, 1), $MISSION_XP_MIN, "aucun eleve : plancher 40")
    _eq(MissionXp_Compute(-3, 10, 1), $MISSION_XP_MIN, "effectif negatif : plancher 40")
    _eq(MissionXp_Compute(8, 16, 4), $MISSION_XP_MAX, "8 mentions TB diff 4 : plafond 120")

    ; --- Coefficients hors plage -----------------------------------------------
    _eq(MissionXp_GetDifficultyCoef(0), 10, "difficulte 0 ramenee a 1")
    _eq(MissionXp_GetDifficultyCoef(7), 16, "difficulte 7 ramenee a 4")
    _eq(MissionXp_GetGradeCoef(8), 10, "note 8 au palier 10")
    _eq(MissionXp_GetGradeCoef(11), 13, "note 11 au palier 12")
    _eq(MissionXp_GetGradeCoef(18), 25, "note 18 au palier 16")

    ; --- Eleves concernes ------------------------------------------------------
    _eq(MissionXp_GetConcernedStudentCount(-1, 6), 6, "aucun redoublant : toute la classe")
    _eq(MissionXp_GetConcernedStudentCount(3, 6), 3, "3 requis sur 6")
    _eq(MissionXp_GetConcernedStudentCount(5, 5), 5, "requis = effectif")
    _eq(MissionXp_GetConcernedStudentCount(5, 4), 4, "requis > effectif : toute la classe")
    _eq(MissionXp_GetConcernedStudentCount(3, -2), 0, "effectif negatif ramene a 0")

    ; --- Heures sup -------------------------------------------------------------
    _eq(MissionXp_GetOvertimeReward(40), 20, "heures sup 40 -> 20")
    _eq(MissionXp_GetOvertimeReward(50), 25, "heures sup 50 -> 25")
    _eq(MissionXp_GetOvertimeReward(70), 35, "heures sup 70 -> 35")
    _eq(MissionXp_GetOvertimeReward(120), 60, "heures sup 120 -> 60")
    _eq(MissionXp_GetOvertimeReward(0), 0, "heures sup 0 -> 0")

    ; --- Plafond de niveau (XP requise de teacher_progression) -----------------
    _eq(MissionXp_ApplyLevelCap(50, 10), 10, "niveau 1 (10 requis) : 50 -> 10, sous le plancher")
    _eq(MissionXp_ApplyLevelCap(70, 40), 40, "niveau 2 (40 requis) : 70 -> 40")
    _eq(MissionXp_ApplyLevelCap(40, 40), 40, "niveau 2 (40 requis) : 40 inchange")
    _eq(MissionXp_ApplyLevelCap(70, 52), 50, "niveau 3 (52 requis) : plafond arrondi a 50")
    _eq(MissionXp_ApplyLevelCap(40, 52), 40, "niveau 3 (52 requis) : 40 sous le plafond")
    _eq(MissionXp_ApplyLevelCap(120, 114), 110, "niveau 6 (114 requis) : plafond arrondi a 110")
    _eq(MissionXp_ApplyLevelCap(120, 148), 120, "niveau 7 (148 requis) : plafond sans effet")
    _eq(MissionXp_ApplyLevelCap(120, -1), 120, "niveau maximum (-1) : pas de plafond")
    _eq(MissionXp_ApplyLevelCap(120, 0), 120, "requis nul : pas de plafond")
    _eq(MissionXp_ApplyLevelCap(50, 7), 7, "requis sous la dizaine : jamais 0 XP")
    _eq(MissionXp_GetOvertimeReward(MissionXp_ApplyLevelCap(70, 52)), 25, "heures sup sur XP plafonnee : 50 -> 25")
EndFunc
