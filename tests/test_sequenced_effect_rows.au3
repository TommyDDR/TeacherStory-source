#include-once
#include "..\src\SkillsLogic.au3"
#include "_assert.au3"

; Garde-fous des deux regressions de la file sequencee unique (US #974).
;
; Depuis l'US #972, toute ligne d'effet visant la SELECTION est enfilee : plus
; rien ne s'applique dans la fenetre synchrone de l'action. Deux comportements
; en dependaient et se sont tus.
;
; 1. La charge Twinoide se consommait dans CourseAssistant_ModifyDirectDamageToStudent,
;    donc bien apres la fermeture de la fenetre : le glow ne s'eteignait plus et
;    le bonus restait a +2 sur toutes les attaques suivantes. La decision « ce lot
;    consomme-t-il une charge ? » se prend maintenant a l'enfilage, et seules les
;    lignes de degats DIRECTS (life/life2 en soustraction) la declenchent -- une
;    competence sans degat ne doit pas entamer le twinoide.
; 2. Les effets scriptes qui savent REFUSER (table deja au premier rang, eleve
;    deja sorti) voyaient leur False perdu dans la file, trois frames plus tard,
;    sang-froid et cooldown deja payes. Leur garde est rejouee avant l'enfilage.
;
; Ces deux regressions sont muettes : rien ne plante, la competence part et ne
; fait rien. D'ou ces tests.

; Bouchons des modules non inclus dans la suite (MoveTableAnim, StateRuntime),
; pilotes par un global -- convention des dependances externes de la suite.
Global $g_bTestSerCanMoveTable = True
Global $g_bTestSerStudentActive = True

Func MoveTableAnim_CanStart($iStudent)
    Return $g_bTestSerCanMoveTable
EndFunc

Func State_IsStudentActive($iStudentId)
    Return $g_bTestSerStudentActive
EndFunc

; Remplit $g_aSkillEffects avec des lignes decrites en "type|stat|operateur",
; et retourne le tableau d'indices tel que le construit
; Skills_CollectSequencedEffectRows.
Func _Test_SerRows($sRows)
    Local $aSpecs = StringSplit($sRows, ",", 2)
    ReDim $g_aSkillEffects[UBound($aSpecs)][$SKILL_EFFECT_MAX]
    Local $aIndexes[UBound($aSpecs)]
    For $i = 0 To UBound($aSpecs) - 1
        Local $aParts = StringSplit($aSpecs[$i], "|", 2)
        $g_aSkillEffects[$i][$SKILL_EFFECT_SKILL_ID] = 1
        $g_aSkillEffects[$i][$SKILL_EFFECT_TIMING] = "on_use"
        $g_aSkillEffects[$i][$SKILL_EFFECT_TARGET] = "selected"
        $g_aSkillEffects[$i][$SKILL_EFFECT_TYPE] = $aParts[0]
        $g_aSkillEffects[$i][$SKILL_EFFECT_STAT] = (UBound($aParts) > 1 ? $aParts[1] : "")
        $g_aSkillEffects[$i][$SKILL_EFFECT_OPERATOR] = (UBound($aParts) > 2 ? $aParts[2] : "")
        $g_aSkillEffects[$i][$SKILL_EFFECT_VALUE] = 1
        $g_aSkillEffects[$i][$SKILL_EFFECT_DURATION] = -1
        $g_aSkillEffects[$i][$SKILL_EFFECT_CONDITION_KEY] = ""
        $g_aSkillEffects[$i][$SKILL_EFFECT_EXTRA] = ""
        $aIndexes[$i] = $i
    Next
    Return $aIndexes
EndFunc

Func Test_SequencedEffectRows()
    _Test_Section("Lignes d'effet sequencees (#974)")

    Local $aRows

    ; --- Quelles lignes consomment une charge de Twinoide -------------------
    ; Seules celles qui passent par Skills_ApplyTeacherDirectLife(2)Damage,
    ; donc par CourseAssistant_ModifyDirectDamageToStudent.
    $aRows = _Test_SerRows("stat|life|sub")
    _eq(Skills_SequencedRowsDealDirectDamage($aRows), True, _
            "Twinoide : une perte de vie est un degat direct")

    $aRows = _Test_SerRows("stat|life2|sub")
    _eq(Skills_SequencedRowsDealDirectDamage($aRows), True, _
            "Twinoide : une perte de betise est un degat direct")

    $aRows = _Test_SerRows("stat|life|add")
    _eq(Skills_SequencedRowsDealDirectDamage($aRows), False, _
            "Twinoide : un SOIN de vie n'est pas un degat")

    $aRows = _Test_SerRows("stat|boredom|sub")
    _eq(Skills_SequencedRowsDealDirectDamage($aRows), False, _
            "Twinoide : un retrait d'ennui n'est pas un degat direct")

    $aRows = _Test_SerRows("add_state,exclude,remove_states_by_type|negative")
    _eq(Skills_SequencedRowsDealDirectDamage($aRows), False, _
            "Twinoide : un lot sans ligne de degat ne consomme pas la charge")

    ; Un lot mixte consomme : c'est le cas courant (degats + etat pose).
    $aRows = _Test_SerRows("add_state,stat|life|sub")
    _eq(Skills_SequencedRowsDealDirectDamage($aRows), True, _
            "Twinoide : un lot mixte consomme des qu'une ligne fait des degats")

    ; --- Pre-validation des effets qui savent refuser -----------------------
    ; move_forward (competence 63 « Demenageur ») : table non deplacable.
    $aRows = _Test_SerRows("move_forward")
    $g_bTestSerCanMoveTable = True
    _eq(Skills_CanApplySequencedRow(0, 4), True, _
            "Validation : move_forward passe quand la table peut avancer")

    $g_bTestSerCanMoveTable = False
    $g_sSkillsLastError = ""
    _eq(Skills_CanApplySequencedRow(0, 4), False, _
            "Validation : move_forward refuse quand la table ne peut pas avancer")
    _ok($g_sSkillsLastError <> "", "Validation : le refus de move_forward renseigne l'erreur")
    $g_bTestSerCanMoveTable = True

    ; exclude (competence 65) : eleve deja sorti du cours.
    $aRows = _Test_SerRows("exclude")
    $g_bTestSerStudentActive = True
    _eq(Skills_CanApplySequencedRow(0, 2), True, _
            "Validation : exclude passe sur un eleve actif")

    $g_bTestSerStudentActive = False
    $g_sSkillsLastError = ""
    _eq(Skills_CanApplySequencedRow(0, 2), False, _
            "Validation : exclude refuse sur un eleve deja inactif")
    _ok($g_sSkillsLastError <> "", "Validation : le refus d'exclude renseigne l'erreur")

    ; Un effet qui ne sait pas refuser passe toujours : la garde ne doit pas
    ; devenir un filtre general (les bouchons restent au pire des cas).
    $aRows = _Test_SerRows("add_state|state_id")
    _eq(Skills_CanApplySequencedRow(0, 2), True, _
            "Validation : un effet sans garde propre n'est jamais refuse")
    $g_bTestSerStudentActive = True
EndFunc
