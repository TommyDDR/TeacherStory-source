#include-once
#include "ClassReviveRules.au3"

; Eleve remis en jeu quand la classe est inactive (issue #1217, Solver methode
; 4788). Regles : ClassReviveRules.au3.
;
; Le test est fait aux trois moments de l'original : apres l'action de James
; (debut de Scene_ProcessTurnAdvance), apres le tour des etats (fin de la meme
; fonction) et apres le tour des eleves (Skills_EnsureTurnHand, avant de tirer la
; main suivante). Une classe entierement endormie ne reste donc pas bloquee
; jusqu'a la sonnerie : Endormi ne tombe jamais seul.
;
; Un eleve hors de la classe rentre par sa mise en scene (billet de retard, retour
; des toilettes) : il ne redevient actif qu'une fois assis. Tant qu'une entree ou
; un retour est en route, il n'y a donc rien de plus a faire.

; Battu au sens de l'original : abattu, ou exclu.
Func ClassRevive_IsBeaten($iStudent)
    If Int($g_aStudents[$iStudent][$STUDENT_EXCLUDED]) <> 0 Then Return True
    Return (Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0)
EndFunc

; Une entree en classe ou un retour des toilettes est-il deja en route ?
Func ClassRevive_IsArrivalUnderway()
    If LateStudent_IsEntranceBusy() Then Return True
    For $i = 0 To UBound($g_aStudents) - 1
        If BonusStudent_IsEntryPending($i) Then Return True
        If Student_IsAtToilet($i) And RaiseHand_IsReturnQueued($i) Then Return True
    Next
    Return False
EndFunc

Func ClassRevive_Check()
    If Not Scene_IsSchool() Then Return
    If Int($g_tScene[$SCENE_PROF_HP]) <= 0 Then Return
    Local $iCount = UBound($g_aStudents)
    If $iCount = 0 Then Return

    Local $aActive[$iCount], $aBeaten[$iCount]
    For $i = 0 To $iCount - 1
        $aActive[$i] = StudentAttacks_IsActive($i, True)
        $aBeaten[$i] = ClassRevive_IsBeaten($i)
    Next
    Local $aCandidates = ClassReviveRules_Candidates($aActive, $aBeaten)
    If UBound($aCandidates) = 0 Then Return
    If ClassRevive_IsArrivalUnderway() Then Return

    ClassRevive_Revive($aCandidates[Random(0, UBound($aCandidates) - 1, 1)])
EndFunc

; Remet l'eleve en jeu, une etape apres l'autre, jusqu'a ce qu'il soit actif.
Func ClassRevive_Revive($iStudent)
    ; Hors de la classe : il rentre, et sera actif une fois assis.
    If Student_IsLate($iStudent) Then
        LateStudent_TriggerArrival($iStudent)
        Return
    EndIf
    If Student_IsAtToilet($iStudent) Then
        RaiseHand_QueueReturn($iStudent)
        Return
    EndIf

    ; Au coin : il regagne sa place (StudentCorner, a la perte de l'etat).
    If State_StudentHasEtat($iStudent, $STUDENT_ETAT_ID_CORNER) Then
        State_RemoveActiveState($iStudent, $STUDENT_ETAT_ID_CORNER)
        If StudentAttacks_IsActive($iStudent, True) Then Return
    EndIf

    For $i = 0 To UBound($CLASS_REVIVE_INACTIVE_ETATS) - 1
        Local $iEtat = $CLASS_REVIVE_INACTIVE_ETATS[$i]
        If Not State_StudentHasEtat($iStudent, $iEtat) Then ContinueLoop
        State_RemoveActiveState($iStudent, $iEtat)
        If StudentAttacks_IsActive($iStudent, True) Then Return
    Next
EndFunc
