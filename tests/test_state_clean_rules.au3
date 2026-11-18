#include-once
#include "..\src\StateCleanRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests de « perd un etat negatif » (issue #1212, St methodes 4861 et 4863) :
; l'eleve perd son etat negatif le plus recent, jamais un critique ni un positif.
; La regression est muette en jeu : un Rappel a l'ordre qui retire tous les etats
; d'un coup, ou un KO, ne se remarque qu'en relisant l'historique d'un eleve.

Func Test_StateCleanRules()
    _Test_Section("StateCleanRules (perd un etat negatif #1212)")
    _Test_OpenSharedSeededDb()

    ; Types dans l'ordre de reception : 1 positif, 0 negatif, -1 critique.
    Local $aOne[3] = [0, 1, 0]
    _eq(StateCleanRules_PickRecentNegative($aOne), 2, "Le negatif le plus recent tombe le premier")

    Local $aCritLast[3] = [0, 0, -1]
    _eq(StateCleanRules_PickRecentNegative($aCritLast), 1, "Un critique recent ne bloque pas la recherche")

    Local $aNoNegative[3] = [1, -1, 1]
    _eq(StateCleanRules_PickRecentNegative($aNoNegative), -1, "Ni critique ni positif ne sont retires")

    Local $aEmpty[0]
    _eq(StateCleanRules_PickRecentNegative($aEmpty), -1, "Aucun etat : rien a retirer")

    ; Le type d'un etat de la base vaut son « cleanable » de l'original : Endormi
    ; est negatif (un Rappel a l'ordre reveille), KO et Invisible sont critiques.
    _eq(_Test_ScalarText("SELECT group_concat(type, ',') FROM (SELECT type FROM etats WHERE id IN (0, 6, 9, 21) ORDER BY id)"), _
            "0,-1,-1,0", "etats : Endormi et Discute negatifs, KO et Invisible critiques")

    ; Seed des skills qui nettoient (Solver, methode 4783).
    _eq(_Test_ScalarText("SELECT group_concat(skill_id, ',') FROM (SELECT skill_id FROM skill_effects WHERE effect_type = 'remove_recent_negative' ORDER BY skill_id)"), _
            "8,20,21,33,42", "skill_effects : Rappels a l'ordre, Grand nettoyage et Grand menage perdent UN etat")
    _eq(_Test_ScalarText("SELECT value || '/' || extra FROM skill_effects WHERE skill_id = 68"), "2/1", _
            "skill_effects : « Chut ! » retire 2 etats et donne 1 ennui si un etat tombe")
    _eq(_Test_ScalarText("SELECT group_concat(value, ',') FROM (SELECT value FROM skill_effects WHERE skill_id = 58 ORDER BY id)"), _
            "6,5,14,13,11", "skill_effects : « Electrochoc » retire KO, Tetanise, Coeur brise, Amoureux et Clone")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_effets WHERE etat_id IN (38, 39) AND stat = 'cannot_act'"), 0, _
            "etat_effets : Exercice et Reflexion n'empechent plus d'agir")
EndFunc
