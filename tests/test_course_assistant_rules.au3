#include-once
#include "..\src\CourseAssistantRules.au3"
#include "_assert.au3"

; Tests des regles des assistants de cours et du bonus de rang (issue #1216,
; Solver methodes 4771, 4790 et 4791). Regressions muettes en jeu : un bonus de
; Peggy accorde sur deux actions gratuites, ou un +2 perdu dans une salle sans
; table au premier rang, ne se voient qu'en recomptant les points.

Func Test_CourseAssistantRules()
    _Test_Section("CourseAssistantRules (assistants et bonus de rang #1216)")

    ; --- Lot d'eleves battus (Peggy, Nuke) -----------------------------------
    _ok(Not CourseAssistantRules_IsBatchTriggered(0), "Lot vide : ni Peggy ni Nuke")
    _ok(Not CourseAssistantRules_IsBatchTriggered(1), "Un seul eleve battu : ni Peggy ni Nuke")
    _ok(CourseAssistantRules_IsBatchTriggered(2), "Deux eleves battus dans le lot : declenche")
    _ok(CourseAssistantRules_IsBatchTriggered(5), "Cinq eleves battus dans le lot : declenche")

    ; --- Rang ordinal parmi les rangs qui portent des tables -----------------
    Local $aFull[3] = [True, True, True]
    Local $aNoFront[3] = [False, True, True]
    Local $aMiddleEmpty[3] = [True, False, True]
    Local $aBonus[3] = [2, 1, 0]

    _eq(CourseAssistantRules_RowOrdinal($aFull, 2), 2, "Salle pleine : le 3e rang est le 3e")
    _eq(CourseAssistantRules_RowOrdinal($aNoFront, 1), 0, "Premier rang vide : le 2e rang passe devant")
    _eq(CourseAssistantRules_RowOrdinal($aNoFront, 0), -1, "Un rang sans table n'a pas de rang ordinal")
    _eq(CourseAssistantRules_RowOrdinal($aMiddleEmpty, 2), 1, "Rang du milieu vide : le 3e rang est le 2e")
    _eq(CourseAssistantRules_RowOrdinal($aFull, 5), -1, "Rang hors salle : aucun")

    _eq(CourseAssistantRules_RowGradeBonus($aBonus, $aFull, 0), 2, "Salle pleine : +2 au premier rang")
    _eq(CourseAssistantRules_RowGradeBonus($aBonus, $aFull, 1), 1, "Salle pleine : +1 au deuxieme")
    _eq(CourseAssistantRules_RowGradeBonus($aBonus, $aFull, 2), 0, "Salle pleine : +0 au troisieme")
    _eq(CourseAssistantRules_RowGradeBonus($aBonus, $aNoFront, 1), 2, "Premier rang vide : +2 au deuxieme rang")
    _eq(CourseAssistantRules_RowGradeBonus($aBonus, $aNoFront, 2), 1, "Premier rang vide : +1 au troisieme rang")
    _eq(CourseAssistantRules_RowGradeBonus($aBonus, $aMiddleEmpty, 2), 1, "Rang du milieu vide : +1 au troisieme rang")

    ; --- Mme Muzot : candidat = porte un etat negatif (type 0) ---------------
    Local $aNegative[3] = [1, 0, -1]
    Local $aCriticalOnly[2] = [-1, 1]
    Local $aNone[0]
    _ok(CourseAssistantRules_HasNegativeState($aNegative), "Muzot : un etat negatif rend l'eleve candidat")
    _ok(Not CourseAssistantRules_HasNegativeState($aCriticalOnly), "Muzot : un critique seul ne compte pas")
    _ok(Not CourseAssistantRules_HasNegativeState($aNone), "Muzot : sans etat, pas candidat")
EndFunc
