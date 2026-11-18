#include-once

; Regles pures des assistants de cours et du bonus de rang (issue #1216), sans
; etat global : testables seules (tests\test_course_assistant_rules.au3).
; CourseAssistant.au3 et StudentLogic.au3 les appliquent a la classe.

; « Plusieurs eleves battus en meme temps » (Solver, methode 4790) : Peggy et
; M. Nuke se declenchent a la cloture d'un lot (une action de James, ou le tour
; des etats) qui a battu plus d'un eleve.
Func CourseAssistantRules_IsBatchTriggered($iDefeats)
    Return (Int($iDefeats) > 1)
EndFunc

; Rang ordinal de $iRow parmi les rangs qui portent une table, compte depuis
; l'avant (`lines` du Solver). $aRowHasTable[r] = True si le rang r porte au
; moins une table. -1 si $iRow n'en porte pas.
Func CourseAssistantRules_RowOrdinal(ByRef $aRowHasTable, $iRow)
    $iRow = Int($iRow)
    If $iRow < 0 Or $iRow >= UBound($aRowHasTable) Then Return -1
    If Not $aRowHasTable[$iRow] Then Return -1
    Local $iOrdinal = 0
    For $r = 0 To $iRow - 1
        If $aRowHasTable[$r] Then $iOrdinal += 1
    Next
    Return $iOrdinal
EndFunc

; Bonus de note de rang d'un eleve battu (Solver, methode 4771) : +2 / +1 / +0
; selon le rang ordinal, pas selon le numero de rang. Une salle dont le premier
; rang est vide donne donc +2 au deuxieme.
Func CourseAssistantRules_RowGradeBonus(ByRef $aBonusByOrdinal, ByRef $aRowHasTable, $iRow)
    Local $iOrdinal = CourseAssistantRules_RowOrdinal($aRowHasTable, $iRow)
    If $iOrdinal < 0 Or $iOrdinal >= UBound($aBonusByOrdinal) Then Return 0
    Return $aBonusByOrdinal[$iOrdinal]
EndFunc

; Mme Muzot (Solver 4791, St 4841) : un eleve est candidat s'il porte un etat
; negatif (type 0). Un critique (-1) ou un positif (1) ne compte pas.
; $aTypes = types des etats de l'eleve.
Func CourseAssistantRules_HasNegativeState(ByRef $aTypes)
    For $i = 0 To UBound($aTypes) - 1
        If Int($aTypes[$i]) = 0 Then Return True
    Next
    Return False
EndFunc
