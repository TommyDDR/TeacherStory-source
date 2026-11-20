#include-once

; ============================================================================
; Regles des statistiques de carriere (issue #1317)
; ----------------------------------------------------------------------------
; Compteurs cumules depuis le debut de la partie, affiches sous les records
; personnels du classement. Ecart volontaire a l'original, qui n'en avait pas.
;
;   - Chaque statistique est une cle de save.records (prefixe « stat_ »), a cote
;     des records : un compteur qui ne fait que monter, sans changement de schema.
;   - Le temps de jeu compte tout le temps ou le jeu est ouvert, en secondes, et
;     s'affiche « jjjj hh:mm:ss ».
;   - L'ennui et la betise retires ne comptent que les coups et les competences
;     de James (pas les etats, les objets ni l'ennui efface a la defaite).
;
; Module sans dependance a l'etat du jeu, couvert par tests\test_career_stats.au3.
; ============================================================================

Global Const $CAREER_STAT_PLAY_SECONDS = "stat_play_seconds"
Global Const $CAREER_STAT_COURSES_PLAYED = "stat_courses_played"
Global Const $CAREER_STAT_STUDENTS_BEATEN = "stat_students_beaten"
Global Const $CAREER_STAT_STUPIDITY_REMOVED = "stat_stupidity_removed"
Global Const $CAREER_STAT_BOREDOM_REMOVED = "stat_boredom_removed"
Global Const $CAREER_STAT_SKILLS_CAST = "stat_skills_cast"
Global Const $CAREER_STAT_CRITS = "stat_crits"
Global Const $CAREER_STAT_RESISTED = "stat_resisted"
Global Const $CAREER_STAT_QUESTIONS_ANSWERED = "stat_questions_answered"
Global Const $CAREER_STAT_SELF_CONTROL_LOST = "stat_self_control_lost"
Global Const $CAREER_STAT_SICK_LEAVES = "stat_sick_leaves"
Global Const $CAREER_STAT_ITEMS_USED = "stat_items_used"
Global Const $CAREER_STAT_XP_EARNED = "stat_xp_earned"
Global Const $CAREER_STAT_BUDGET_EARNED = "stat_budget_earned"
Global Const $CAREER_STAT_BUDGET_SPENT = "stat_budget_spent"

; Prefixe commun : distingue une statistique d'un record dans save.records.
Global Const $CAREER_STAT_PREFIX = "stat_"

Global Const $CAREER_STAT_SECONDS_PER_DAY = 86400

; Statistiques dans l'ordre d'affichage. Le libelle est la cle i18n
; « Ranking_Stat_ » & cle.
Func CareerStatsRules_GetDisplayKeys()
    Local $aKeys[15] = [$CAREER_STAT_PLAY_SECONDS, $CAREER_STAT_COURSES_PLAYED, $CAREER_STAT_STUDENTS_BEATEN, _
            $CAREER_STAT_STUPIDITY_REMOVED, $CAREER_STAT_BOREDOM_REMOVED, $CAREER_STAT_SKILLS_CAST, _
            $CAREER_STAT_CRITS, $CAREER_STAT_RESISTED, $CAREER_STAT_QUESTIONS_ANSWERED, _
            $CAREER_STAT_SELF_CONTROL_LOST, $CAREER_STAT_SICK_LEAVES, $CAREER_STAT_ITEMS_USED, _
            $CAREER_STAT_XP_EARNED, $CAREER_STAT_BUDGET_EARNED, $CAREER_STAT_BUDGET_SPENT]
    Return $aKeys
EndFunc

; La cle $sKey est-elle une statistique (et non un record) ?
Func CareerStatsRules_IsStatKey($sKey)
    Return (StringLeft($sKey, StringLen($CAREER_STAT_PREFIX)) = $CAREER_STAT_PREFIX)
EndFunc

; Nouveau total d'un compteur : seul un ajout positif compte (un compteur de
; carriere ne redescend jamais).
Func CareerStatsRules_Accumulate($fTotal, $fAmount)
    If Number($fAmount) <= 0 Then Return Number($fTotal)
    Return Number($fTotal) + Number($fAmount)
EndFunc

; Duree en secondes au format « jjjj hh:mm:ss » (jours sur 4 chiffres au moins,
; secondes tronquees). Une duree negative vaut 0.
Func CareerStatsRules_FormatDuration($fSeconds)
    Local $iTotal = Int(Number($fSeconds))
    If $iTotal < 0 Then $iTotal = 0
    Local $iDays = Int($iTotal / $CAREER_STAT_SECONDS_PER_DAY)
    Local $iRest = $iTotal - ($iDays * $CAREER_STAT_SECONDS_PER_DAY)
    Local $iHours = Int($iRest / 3600)
    $iRest -= $iHours * 3600
    Local $iMinutes = Int($iRest / 60)
    Local $iSecs = $iRest - ($iMinutes * 60)
    Return StringFormat("%04d %02d:%02d:%02d", $iDays, $iHours, $iMinutes, $iSecs)
EndFunc

; Valeur affichee d'une statistique : duree pour le temps de jeu, entier sinon.
Func CareerStatsRules_FormatValue($sKey, $fValue)
    If $sKey = $CAREER_STAT_PLAY_SECONDS Then Return CareerStatsRules_FormatDuration($fValue)
    Return String(Int(Number($fValue)))
EndFunc
