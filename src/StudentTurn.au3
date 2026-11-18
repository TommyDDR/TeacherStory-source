#include-once
#include "StudentTurnRules.au3"

; Tour des eleves : hostilite, initiative, ultime et objet du cours (issue #1195).
;
; Les REGLES (combien d'hostiles, de combien descend un compteur, quel poids pour
; quelle action) vivent dans StudentTurnRules.au3, module pur couvert par les
; tests. Ce module-ci les applique a la classe : il lit et ecrit les eleves
; ($STUDENT_HOSTILE, $STUDENT_INITIATIVE, $STUDENT_LAST_ATTACK) et porte les deux
; comptes a rebours du cours.

; Tours restants avant l'attaque ultime du cours, et avant « Passe un truc ».
; $STR_COUNTDOWN_NONE : deja parti, ou sans objet pour cette classe.
Global $g_iStudentUltimaCountdown = $STR_COUNTDOWN_NONE
Global $g_iStudentPassObjectCountdown = $STR_COUNTDOWN_NONE

; Etats qui pesent sur l'initiative.
Global Const $STUDENT_TURN_ETAT_DUMB = 3          ; « Débile » : pas divise par deux
Global Const $STUDENT_TURN_ETAT_ACCELERATED = 4   ; « Accélération » : pas augmente
; Couleur de l'eleve hostile : contour de sa jauge, nom de la ligne du detail
; (0xFF9F11, LifeJauge.setHostile de l'original).
Global Const $STUDENT_HOSTILE_COLOR = 0xFFFF9F11
; Nombre d'essais pour trouver un eleve qui a quelque chose a faire.
Global Const $STUDENT_TURN_MAX_TRIES = 30
; Seuil de charge retenu pour une ultime qui n'en declare pas.
Global Const $STUDENT_TURN_DEFAULT_ULTIMA = 50

;--- Un eleve ---------------------------------------------------------------

; Eleve qui entre dans la classe (creation, eleve recu) : ni hostile ni presse.
Func StudentTurn_InitStudent($iStudent)
    $g_aStudents[$iStudent][$STUDENT_HOSTILE] = False
    $g_aStudents[$iStudent][$STUDENT_INITIATIVE] = $STR_INITIATIVE_START
    $g_aStudents[$iStudent][$STUDENT_LAST_ATTACK] = -1
EndFunc

Func StudentTurn_IsHostile($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    Return ($g_aStudents[$iStudent][$STUDENT_HOSTILE] ? True : False)
EndFunc

; Hostile, ou Enerve : dans les deux cas l'eleve attaque avec les actions de son
; caractere, son compteur descend plus vite et il pese plus dans le tirage.
Func StudentTurn_IsAggressive($iStudent)
    If StudentTurn_IsHostile($iStudent) Then Return True
    Return State_StudentHasEtat($iStudent, $STUDENT_ETAT_ID_ANGRY)
EndFunc

Func StudentTurn_SetHostile($iStudent, $bHostile)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If StudentTurn_IsHostile($iStudent) = ($bHostile ? True : False) Then Return
    $g_aStudents[$iStudent][$STUDENT_HOSTILE] = ($bHostile ? True : False)
    ; Le contour de la jauge et la ligne « Hostile » du detail en dependent.
    Student_InvalidateStatusVisuals($iStudent)
EndFunc

; Un eleve hostile vient d'etre vaincu : son hostilite passe a un autre eleve
; encore en jeu et qui ne l'est pas, tire au hasard. Sans effet s'il ne l'etait pas.
Func StudentTurn_PassHostility($iDefeated)
    If Not StudentTurn_IsHostile($iDefeated) Then Return
    StudentTurn_SetHostile($iDefeated, False)

    Local $aPool[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iDefeated Then ContinueLoop
        If Int($g_aStudents[$i][$STUDENT_HP]) <= 0 Then ContinueLoop
        If Int($g_aStudents[$i][$STUDENT_EXCLUDED]) <> 0 Then ContinueLoop
        If StudentTurn_IsHostile($i) Then ContinueLoop
        ReDim $aPool[UBound($aPool) + 1]
        $aPool[UBound($aPool) - 1] = $i
    Next
    If UBound($aPool) = 0 Then Return
    StudentTurn_SetHostile($aPool[Random(0, UBound($aPool) - 1, 1)], True)
EndFunc

;--- Debut de cours ---------------------------------------------------------

; Nouveau cours : les compteurs repartent, les hostiles sont retires au sort et
; les deux comptes a rebours sont armes.
Func StudentTurn_ResetForNewCourse()
    Local $iCount = UBound($g_aStudents)
    For $i = 0 To $iCount - 1
        StudentTurn_InitStudent($i)
        Student_InvalidateStatusVisuals($i)
    Next

    ; Hostiles : leur nombre suit le niveau de James, chacun est tire au poids de
    ; l'hostilite de son caractere.
    Local $aWeights[$iCount]
    For $i = 0 To $iCount - 1
        $aWeights[$i] = Data_GetCharacterHostilityById(Int($g_aStudents[$i][$STUDENT_CHARACTER_ID]))
        If $aWeights[$i] < 1 Then $aWeights[$i] = 1
    Next
    For $n = 1 To StudentTurnRules_InitialHostileCount(Int($g_tScene[$SCENE_PROF_LEVEL]), $iCount)
        Local $iDrawn = StudentTurnRules_DrawWeighted($aWeights)
        If $iDrawn < 0 Then ExitLoop
        $g_aStudents[$iDrawn][$STUDENT_HOSTILE] = True
        $aWeights[$iDrawn] = 0
    Next

    ; Ultime : le plus petit seuil de charge parmi celles que porte la classe.
    Local $iLowest = 0
    For $i = 0 To $iCount - 1
        Local $iUltimaIndex = StudentAttacks_GetUltimaIndex($i)
        If $iUltimaIndex < 0 Then ContinueLoop
        Local $iThreshold = Int($g_aStudentAttacks[$iUltimaIndex][$STUDENT_ATTACK_DEF_ULTIMA])
        If $iThreshold <= 0 Then $iThreshold = $STUDENT_TURN_DEFAULT_ULTIMA
        If $iLowest = 0 Or $iThreshold < $iLowest Then $iLowest = $iThreshold
    Next
    $g_iStudentUltimaCountdown = StudentTurnRules_UltimaCountdown($iLowest)

    $g_iStudentPassObjectCountdown = StudentTurnRules_DrawPassObjectDelay()
EndFunc

;--- Initiative -------------------------------------------------------------

; L'eleve peut-il agir ce tour-ci ? Present, pas empeche par un etat, et pas en
; train d'attendre, main levee, que James lui reponde.
Func StudentTurn_CanAct($iStudent)
    If Not State_IsStudentActive($iStudent) Then Return False
    If State_StudentHasFlag($iStudent, "cannot_act") Then Return False
    Return Not RaiseHand_IsStudentRaising($iStudent)
EndFunc

; Fait descendre le compteur de chaque eleve present, sauf $iExcept.
Func StudentTurn_TickInitiatives($iExcept = -1)
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iExcept Then ContinueLoop
        If Not State_IsStudentActive($i) Then ContinueLoop
        Local $iStep = StudentTurnRules_InitiativeStep(Random($STR_INITIATIVE_STEP_MIN, $STR_INITIATIVE_STEP_MAX, 1), _
                StudentTurn_IsAggressive($i), _
                State_StudentHasEtat($i, $STUDENT_TURN_ETAT_ACCELERATED), _
                State_StudentHasEtat($i, $STUDENT_TURN_ETAT_DUMB))
        $g_aStudents[$i][$STUDENT_INITIATIVE] = StudentTurnRules_NextInitiative($g_aStudents[$i][$STUDENT_INITIATIVE], $iStep)
    Next
EndFunc

; Remplit $aOut avec les eleves qui peuvent agir. Renvoie leur nombre.
Func StudentTurn_ListActors(ByRef $aOut)
    ReDim $aOut[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentTurn_CanAct($i) Then ContinueLoop
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $i
    Next
    Return UBound($aOut)
EndFunc

; L'eleve qui agit : tire parmi ceux dont le compteur est le plus bas, un eleve
; agressif pesant cinq fois plus. -1 si personne ne peut agir.
Func StudentTurn_PickActor()
    Local $aActors[0]
    If StudentTurn_ListActors($aActors) = 0 Then Return -1

    Local $aInitiatives[UBound($g_aStudents)]
    For $i = 0 To UBound($g_aStudents) - 1
        $aInitiatives[$i] = Int($g_aStudents[$i][$STUDENT_INITIATIVE])
    Next
    Local $aGroup[0]
    Local $iGroup = StudentTurnRules_LowestInitiativeGroup($aActors, $aInitiatives, $aGroup)
    Local $aWeights[$iGroup]
    For $i = 0 To $iGroup - 1
        $aWeights[$i] = StudentTurnRules_ActorWeight(StudentTurn_IsAggressive($aGroup[$i]))
    Next
    Local $iDrawn = StudentTurnRules_DrawWeighted($aWeights)
    If $iDrawn < 0 Then Return -1
    Return $aGroup[$iDrawn]
EndFunc

; Tire l'eleve qui agit et son action. Un eleve qui n'a rien a faire laisse sa
; place : les autres avancent d'un pas et l'on retire. False si personne n'agit.
Func StudentTurn_PickAction(ByRef $iAttacker, ByRef $iAttackIndex)
    Local $aAttackIndexes[0]
    Local $aWeights[0]
    For $iTry = 1 To $STUDENT_TURN_MAX_TRIES
        Local $iActor = StudentTurn_PickActor()
        If $iActor < 0 Then Return False

        If StudentAttacks_BuildWeightedPool($iActor, $aAttackIndexes, $aWeights) > 0 Then
            Local $iDrawn = StudentTurnRules_DrawWeighted($aWeights)
            If $iDrawn >= 0 Then
                $iAttacker = $iActor
                $iAttackIndex = $aAttackIndexes[$iDrawn]
                Return True
            EndIf
        EndIf
        StudentTurn_TickInitiatives($iActor)
    Next
    Return False
EndFunc

;--- Ultime du cours --------------------------------------------------------

; Fait descendre le compte a rebours de l'ultime -- seulement les tours ou un
; eleve disponible en porte une. A zero, l'un d'eux la lance : c'est la seule du
; cours. Vrai si elle part ce tour-ci.
Func StudentTurn_TryUltima(ByRef $iAttacker, ByRef $iAttackIndex)
    If $g_iStudentUltimaCountdown = $STR_COUNTDOWN_NONE Then Return False

    Local $aHolders[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentTurn_CanAct($i) Then ContinueLoop
        If StudentAttacks_GetUltimaIndex($i) < 0 Then ContinueLoop
        ReDim $aHolders[UBound($aHolders) + 1]
        $aHolders[UBound($aHolders) - 1] = $i
    Next
    If UBound($aHolders) = 0 Then Return False
    If Not StudentTurnRules_TickCountdown($g_iStudentUltimaCountdown) Then Return False

    $iAttacker = $aHolders[Random(0, UBound($aHolders) - 1, 1)]
    $iAttackIndex = StudentAttacks_GetUltimaIndex($iAttacker)
    $g_iStudentUltimaCountdown = $STR_COUNTDOWN_NONE
    Return True
EndFunc

;--- « Passe un truc » ------------------------------------------------------

; Fait descendre le compte a rebours de l'objet. A zero, un eleve disponible tire
; au hasard le lance a un camarade ; si personne ne peut, on reessaie au tour
; suivant. Vrai si l'objet part ce tour-ci.
Func StudentTurn_TryPassObject(ByRef $iAttacker, ByRef $iAttackIndex)
    If $g_iStudentPassObjectCountdown = $STR_COUNTDOWN_NONE Then Return False
    If ClassroomObject_IsAttackUsedThisCourse() Then
        $g_iStudentPassObjectCountdown = $STR_COUNTDOWN_NONE
        Return False
    EndIf
    If Not StudentTurnRules_TickCountdown($g_iStudentPassObjectCountdown) Then Return False

    Local $iPassIndex = StudentAttacks_GetIndexByLogicKey("attack_pass_object")
    If $iPassIndex < 0 Then Return False
    Local $aThrowers[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentTurn_CanAct($i) Then ContinueLoop
        If Not ClassroomObject_HasEligibleTarget($i) Then ContinueLoop
        ReDim $aThrowers[UBound($aThrowers) + 1]
        $aThrowers[UBound($aThrowers) - 1] = $i
    Next
    If UBound($aThrowers) = 0 Then Return False

    $iAttacker = $aThrowers[Random(0, UBound($aThrowers) - 1, 1)]
    $iAttackIndex = $iPassIndex
    $g_iStudentPassObjectCountdown = $STR_COUNTDOWN_NONE
    Return True
EndFunc

;--- Sauvegarde -------------------------------------------------------------

; Les deux comptes a rebours du cours : « ultime|objet ».
Func StudentTurn_Serialize()
    Return Int($g_iStudentUltimaCountdown) & "|" & Int($g_iStudentPassObjectCountdown)
EndFunc

Func StudentTurn_Deserialize($sData)
    $g_iStudentUltimaCountdown = $STR_COUNTDOWN_NONE
    $g_iStudentPassObjectCountdown = $STR_COUNTDOWN_NONE
    Local $aFields = StringSplit(String($sData), "|", 2)
    If UBound($aFields) < 2 Then Return False
    $g_iStudentUltimaCountdown = Int(Number($aFields[0]))
    $g_iStudentPassObjectCountdown = Int(Number($aFields[1]))
    If $g_iStudentUltimaCountdown < 0 Then $g_iStudentUltimaCountdown = $STR_COUNTDOWN_NONE
    If $g_iStudentPassObjectCountdown < 0 Then $g_iStudentPassObjectCountdown = $STR_COUNTDOWN_NONE
    Return True
EndFunc
