#include-once
#include "..\src\GameStateGlobals.au3"
#include "..\src\ProgressionModel.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests de la progression du prof (table teacher_progression prechargee, issue
; #737) : plafond de grade, gain d'XP autorise, jauge pleine (issue #1365) et
; normalisation de l'etat.
; C'est la logique qui decide si la barre d'XP peut encore monter et si un
; passage de grade est du : un plafond mal lu bloque la partie sans message.

; Positionne l'etat du prof lu par les accesseurs de progression.
Func _Test_SetTeacherState($iGrade, $iLevel, $iXp)
    $g_tScene[$SCENE_PROF_GRADE] = $iGrade
    $g_tScene[$SCENE_PROF_LEVEL] = $iLevel
    $g_tScene[$SCENE_PROF_XP] = $iXp
EndFunc

Func Test_ProgressionState()
    _Test_Section("Progression")
    _Test_OpenSharedSeededDb()

    _ok(Progression_LoadDefinitions(), "Progression_LoadDefinitions() sur la base seedee")

    ; --- Lookups par niveau -------------------------------------------------
    _eq(Progression_FindIndexByLevel(1), 0, "FindIndexByLevel(1) = premiere ligne")
    _eq(Progression_FindIndexByLevel(0), -1, "FindIndexByLevel(0) -> -1")
    _eq(Progression_FindIndexByLevel(999), -1, "FindIndexByLevel(hors table) -> -1")
    _eq(Progression_GetXpRequiredForLevel(999), $PROGRESSION_XP_MAX, "xp d'un niveau inconnu = $PROGRESSION_XP_MAX")
    _eq(Progression_GetXpRequiredForLevel(40), $PROGRESSION_XP_MAX, "niveau 40 = plafond d'XP (-1)")
    _eq(Progression_GetRewardTypeForLevel(1), "Active", "recompense du niveau 1 = Active")
    _eq(Progression_GetRewardTypeForLevel(2), "Passive", "recompense du niveau 2 = Passive")
    _eq(Progression_GetRewardTypeForLevel(999), "", "recompense d'un niveau inconnu = ''")

    ; --- Plafond de niveau par grade ----------------------------------------
    ; grade_cap = plus petit niveau portant ce grade dans la table.
    _eq(Progression_GetMaxLevelForGrade(1), 12, "plafond du grade 1 = niveau 12")
    _eq(Progression_GetMaxLevelForGrade(2), 15, "plafond du grade 2 = niveau 15")
    _eq(Progression_GetMaxLevelForGrade(8), 40, "plafond du grade 8 = niveau 40")
    ; Grade sans ligne dediee : repli sur le niveau le plus haut connu.
    _eq(Progression_GetMaxLevelForGrade(99), Progression_GetHighestLevel(), "grade inconnu -> repli sur le niveau max")
    Local $bCapsIncrease = True
    Local $iPrevCap = 0
    For $iGrade = 1 To 8
        Local $iCap = Progression_GetMaxLevelForGrade($iGrade)
        If $iCap <= $iPrevCap Then $bCapsIncrease = False
        $iPrevCap = $iCap
    Next
    _ok($bCapsIncrease, "plafonds des grades 1..8 strictement croissants")

    ; --- Plafond atteint et gain d'XP ---------------------------------------
    _Test_SetTeacherState(1, 11, 0)
    _ok(Not Progression_IsTeacherAtGradeCap(), "grade 1 niveau 11 : pas encore au plafond")
    _ok(Progression_CanTeacherGainExperience(), "grade 1 niveau 11 : gain d'XP possible")
    _Test_SetTeacherState(1, 12, 0)
    _ok(Progression_IsTeacherAtGradeCap(), "grade 1 niveau 12 : au plafond")
    ; Niveau maximum (issue #1365) : tout est fige, jauge toujours affichee pleine.
    _ok(Not Progression_CanTeacherGainExperience(), "grade 1 niveau 12 : plus de gain d'XP")
    _ok(Progression_IsTeacherXpBarShownFull(), "grade 1 niveau 12, 0 XP : jauge affichee pleine")
    _eq(Progression_GetGainableXp(50), 0, "niveau maximum : rien n'est recu")
    ; Sous le plafond, l'XP s'accumule au-dela du requis (choix de skill en attente).
    _Test_SetTeacherState(1, 5, 100)
    _ok(Progression_IsTeacherXpBarFull(), "niveau 5, 100/88 : jauge pleine (choix en attente)")
    _eq(Progression_GetGainableXp(50), 50, "sous le plafond, jauge pleine : le gain s'accumule")
    _eq(Progression_GetGainableXp(0), 0, "gain nul : rien")
    _Test_SetTeacherState(1, 5, 87)
    _ok(Not Progression_IsTeacherXpBarFull(), "niveau 5, 87/88 : jauge pas pleine")
    _ok(Not Progression_IsTeacherXpBarShownFull(), "niveau 5, 87/88 : jauge affichee pas pleine")
    ; Au-dela du plafond (sauvegarde incoherente) : toujours considere au plafond.
    _Test_SetTeacherState(1, 20, 0)
    _ok(Progression_IsTeacherAtGradeCap(), "grade 1 niveau 20 : au-dela du plafond compte comme plafond")
    ; Grade 0 (etat non initialise) : traite comme le grade 1.
    _Test_SetTeacherState(0, 11, 0)
    _ok(Not Progression_IsTeacherAtGradeCap(), "grade 0 traite comme grade 1")
    ; Dernier grade au dernier niveau : fin de progression.
    _Test_SetTeacherState(8, 40, 0)
    _ok(Progression_IsTeacherAtGradeCap(), "grade 8 niveau 40 : fin de progression")
    _ok(Not Progression_CanTeacherGainExperience(), "grade 8 niveau 40 : plus de gain d'XP")
    _ok(Progression_IsTeacherXpBarFull(), "grade 8 niveau 40 (sans requis) : jauge pleine")

    ; --- Grade rejoue en boucle (issue #1365) ---------------------------------
    _Test_SetTeacherState(5, 1, 0)
    _eq(Progression_GetEffectiveGrade(), 5, "grade effectif = grade reel jusqu'au grade 9")
    _Test_SetTeacherState(9, 1, 0)
    _eq(Progression_GetEffectiveGrade(), 9, "grade 9 : grade effectif 9")
    _Test_SetTeacherState(14, 1, 0)
    _eq(Progression_GetEffectiveGrade(), 9, "grade 14 : rejoue le grade 9")
    _eq(Progression_GetMaxLevelForGrade(14), 40, "grade 14 : niveaux 1 a 40 comme le grade 9")
    _Test_SetTeacherState(0, 1, 0)
    _eq(Progression_GetEffectiveGrade(), 1, "grade 0 : grade effectif 1")

    ; --- Progression infinie : toutes les competences (issue #1367) -----------
    Progression_SetEndless(True)
    _Test_SetTeacherState(27, 40, 0)
    _ok(Not Progression_IsTeacherAtGradeCap(), "progression infinie : plus de niveau maximum")
    _ok(Progression_CanTeacherGainExperience(), "progression infinie : l'XP compte de nouveau")
    _eq(Progression_GetXpRequiredForLevel(40), 3771, "progression infinie : niveau 40 = XP du niveau 39")
    _eq(Progression_GetXpRequiredForLevel(57), 3771, "progression infinie : niveau 57 = XP du niveau 39")
    _eq(Progression_GetXpRequiredForLevel(12), 370, "progression infinie : niveaux de la table inchanges")
    _Test_SetTeacherState(27, 45, 100)
    Progression_NormalizeTeacherState()
    _eq(Int($g_tScene[$SCENE_PROF_LEVEL]), 45, "progression infinie : niveau 45 conserve au chargement")
    _eq(Int($g_tScene[$SCENE_PROF_XP]), 100, "progression infinie : XP conservee au chargement")
    _ok(Not Progression_IsTeacherXpBarShownFull(), "progression infinie : jauge pas forcee pleine")
    Progression_SetEndless(False)
    _eq(Progression_GetXpRequiredForLevel(40), $PROGRESSION_XP_MAX, "progression finie : niveau 40 sans requis")

    ; --- Normalisation de l'etat --------------------------------------------
    ; Valeurs negatives ou nulles ramenees dans le domaine valide.
    _Test_SetTeacherState(0, -5, -3)
    Progression_NormalizeTeacherState()
    _eq(Int($g_tScene[$SCENE_PROF_GRADE]), 1, "Normalize : grade 0 -> 1")
    _eq(Int($g_tScene[$SCENE_PROF_LEVEL]), 1, "Normalize : niveau negatif -> 1")
    _eq(Int($g_tScene[$SCENE_PROF_XP]), 0, "Normalize : xp negative -> 0")

    ; Niveau au-dela du plafond du grade : ramene au plafond, XP figee a 0.
    _Test_SetTeacherState(1, 20, 500)
    Progression_NormalizeTeacherState()
    _eq(Int($g_tScene[$SCENE_PROF_LEVEL]), 12, "Normalize : niveau ramene au plafond du grade")
    _eq(Int($g_tScene[$SCENE_PROF_XP]), 0, "Normalize : XP remise a zero au plafond")

    ; Exactement au plafond : XP figee aussi.
    _Test_SetTeacherState(2, 15, 42)
    Progression_NormalizeTeacherState()
    _eq(Int($g_tScene[$SCENE_PROF_LEVEL]), 15, "Normalize : niveau au plafond conserve")
    _eq(Int($g_tScene[$SCENE_PROF_XP]), 0, "Normalize : XP figee au plafond exact")

    ; Etat valide sous le plafond : rien ne bouge.
    _Test_SetTeacherState(2, 13, 77)
    Progression_NormalizeTeacherState()
    _eq(Int($g_tScene[$SCENE_PROF_LEVEL]), 13, "Normalize : niveau valide conserve")
    _eq(Int($g_tScene[$SCENE_PROF_XP]), 77, "Normalize : XP conservee sous le plafond")

    ; --- Invalidation du cache de definitions -------------------------------
    Progression_InvalidateDefinitions()
    _eq(UBound($g_aProgressionDefs), 0, "InvalidateDefinitions vide le cache")
    ; Le prochain accesseur recharge tout seul (chargement paresseux).
    _eq(Progression_GetXpRequiredForLevel(1), 10, "accesseur apres invalidation : rechargement paresseux")
    _ok(UBound($g_aProgressionDefs) >= 40, "cache repeuple apres rechargement")

    ; --- Integrite de la table ----------------------------------------------
    _eq(_Test_Scalar("SELECT COUNT(*) FROM teacher_progression WHERE reward_type NOT IN ('Active', 'Passive')"), 0, "teacher_progression : reward_type dans l'ensemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM teacher_progression WHERE level < 1"), 0, "teacher_progression : niveaux >= 1")
    ; Niveaux contigus de 1 au dernier : un trou casse FindIndexByLevel.
    _eq(_Test_Scalar("SELECT MAX(level) - MIN(level) + 1 FROM teacher_progression"), _Test_Count("teacher_progression"), "teacher_progression : niveaux contigus")
    ; xp_required = -1 (plafond) uniquement sur le dernier niveau.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM teacher_progression WHERE xp_required = -1 AND level <> (SELECT MAX(level) FROM teacher_progression)"), 0, "teacher_progression : plafond d'XP seulement au dernier niveau")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM teacher_progression WHERE xp_required = 0 OR xp_required < -1"), 0, "teacher_progression : xp_required > 0 ou -1")
    ; Un grade ne doit pas etre plafonne a deux niveaux differents.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM (SELECT grade_cap FROM teacher_progression WHERE grade_cap > 0 GROUP BY grade_cap HAVING COUNT(*) > 1)"), 0, "teacher_progression : un seul niveau par grade_cap")
    ; Les grades 1..8 sont tous plafonnes quelque part (sinon un grade est inatteignable).
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT grade_cap) FROM teacher_progression WHERE grade_cap > 0"), 8, "teacher_progression : 8 grades plafonnes")
EndFunc
