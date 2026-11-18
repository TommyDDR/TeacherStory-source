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
; Etats qui empechent l'eleve d'etre choisi pour agir (St, methode 4865) :
; Tetanise, KO, Mal au crane -- et Au coin, un drapeau dans l'original. Endormi
; n'en est pas : l'eleve endormi agit encore, avec les seules attaques que l'etat
; lui donne (issue #1214). Exercice et Reflexion non plus : l'eleve continue
; d'agir (issue #1212).
Global $g_aStudentTurnBlockingEtats[4] = [5, 6, 35, 37]

;--- Un eleve ---------------------------------------------------------------

; Eleve qui entre dans la classe (creation, eleve recu) : ni hostile ni presse,
; et sa recharge d'attaque a zero.
Func StudentTurn_InitStudent($iStudent)
    $g_aStudents[$iStudent][$STUDENT_HOSTILE] = False
    $g_aStudents[$iStudent][$STUDENT_INITIATIVE] = $STR_INITIATIVE_START
    $g_aStudents[$iStudent][$STUDENT_LAST_ATTACK] = -1
    $g_aStudents[$iStudent][$STUDENT_ATTACK_COOLDOWN] = 0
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

    ; Hostiles (issue #1234) : chaque eleve est tire a part, selon l'hostilite de
    ; son caractere et le niveau de James. Au-dela de la moitie de la classe, les
    ; hostiles en trop sont retires au hasard.
    Local $iLevel = Int($g_tScene[$SCENE_PROF_LEVEL])
    Local $aHostiles[0]
    For $i = 0 To $iCount - 1
        Local $iHostility = Data_GetCharacterHostilityById(Int($g_aStudents[$i][$STUDENT_CHARACTER_ID]))
        If Random(0, 99, 1) >= StudentTurnRules_HostileChancePct($iHostility, $iLevel) Then ContinueLoop
        ReDim $aHostiles[UBound($aHostiles) + 1]
        $aHostiles[UBound($aHostiles) - 1] = $i
    Next
    While UBound($aHostiles) > StudentTurnRules_MaxInitialHostiles($iCount)
        StudentTurn_RemoveAt($aHostiles, Random(0, UBound($aHostiles) - 1, 1))
    WEnd
    For $i = 0 To UBound($aHostiles) - 1
        $g_aStudents[$aHostiles[$i]][$STUDENT_HOSTILE] = True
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

; L'eleve peut-il etre choisi pour agir ce tour-ci ? (St, methode 4865.) Present,
; pas en train d'attendre, main levee, que James lui reponde, et sans etat qui
; l'en empeche. Un eleve endormi le peut : ses seules attaques possibles sont
; alors celles que l'etat lui donne (StudentAttacks_IsAttackFeasible).
Func StudentTurn_CanAct($iStudent)
    If Not State_IsStudentActive($iStudent) Then Return False
    If RaiseHand_IsStudentRaising($iStudent) Then Return False
    For $i = 0 To UBound($g_aStudentTurnBlockingEtats) - 1
        If State_StudentHasEtat($iStudent, $g_aStudentTurnBlockingEtats[$i]) Then Return False
    Next
    Return True
EndFunc

; Fait descendre le compteur de chaque eleve actif, sauf $iExcept (St, methode
; 4823) : celui d'un eleve endormi ou invisible ne bouge pas.
Func StudentTurn_TickInitiatives($iExcept = -1)
    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iExcept Then ContinueLoop
        If Not StudentAttacks_IsActive($i, True) Then ContinueLoop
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

; L'attaque que joue l'eleve, tiree dans sa liste (St, methode 4852) : une
; attaque tiree mais impossible (StudentAttacks_IsAttackFeasible) est ecartee et
; l'on retire parmi les autres. Puis elle est engagee : derniere attaque,
; recharge, cible (StudentAttacks_CommitChoice). False si rien ne sort, ou si
; l'attaque n'a pas de cible -- l'eleve ne fait alors rien.
Func StudentTurn_ChooseFromPool($iStudent, ByRef $iAttackIndex, ByRef $iVictim)
    Local $aAttackIndexes[0]
    Local $aWeights[0]
    StudentAttacks_BuildWeightedPool($iStudent, $aAttackIndexes, $aWeights)
    While UBound($aAttackIndexes) > 0
        Local $iDrawn = StudentTurnRules_DrawWeighted($aWeights)
        If $iDrawn < 0 Then Return False
        If StudentAttacks_IsAttackFeasible($iStudent, $aAttackIndexes[$iDrawn]) Then
            $iAttackIndex = $aAttackIndexes[$iDrawn]
            Return StudentAttacks_CommitChoice($iStudent, $iAttackIndex, $iVictim)
        EndIf
        StudentTurn_RemoveAt($aAttackIndexes, $iDrawn)
        StudentTurn_RemoveAt($aWeights, $iDrawn)
    WEnd
    Return False
EndFunc

Func StudentTurn_RemoveAt(ByRef $aList, $iIndex)
    For $i = $iIndex To UBound($aList) - 2
        $aList[$i] = $aList[$i + 1]
    Next
    ReDim $aList[UBound($aList) - 1]
EndFunc

; Tire l'eleve qui agit et son action (Solver, methode 4779). Un eleve qui n'a
; rien a faire laisse sa place : les autres avancent d'un pas et l'on retire.
; False si personne n'agit.
Func StudentTurn_PickAction(ByRef $iAttacker, ByRef $iAttackIndex, ByRef $iVictim)
    For $iTry = 1 To $STUDENT_TURN_MAX_TRIES
        Local $iActor = StudentTurn_PickActor()
        If $iActor < 0 Then Return False
        If StudentTurn_ChooseFromPool($iActor, $iAttackIndex, $iVictim) Then
            $iAttacker = $iActor
            Return True
        EndIf
        StudentTurn_TickInitiatives($iActor)
    Next
    Return False
EndFunc

; Action EN PLUS d'un eleve donne (Supersonique : effet « .4 » de l'original,
; Solver 4779 avec un eleve impose). Memes essais que ci-dessus, l'eleve restant
; le meme.
Func StudentTurn_PickActionFor($iStudent, ByRef $iAttackIndex, ByRef $iVictim)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    For $iTry = 1 To $STUDENT_TURN_MAX_TRIES
        If StudentTurn_ChooseFromPool($iStudent, $iAttackIndex, $iVictim) Then Return True
        StudentTurn_TickInitiatives($iStudent)
    Next
    Return False
EndFunc

;--- Ultime du cours --------------------------------------------------------

; L'eleve compte-t-il parmi les porteurs d'ultime ? Actif (main levee admise) et
; une ultime au moins (Solver 4779, l. 148). Ecart voulu (#1214) : le Gros
; dormeur endormi en est, pour Morphee seulement.
Func StudentTurn_IsUltimaHolder($iStudent)
    Local $aUltimas[0]
    If StudentAttacks_GetUltimaIndexes($iStudent, $aUltimas) = 0 Then Return False
    If StudentAttacks_IsActive($iStudent, True) Then Return True
    Return StudentTurn_CanCastMorpheeAsleep($iStudent)
EndFunc

Func StudentTurn_CanCastMorpheeAsleep($iStudent)
    If Not State_IsStudentActive($iStudent) Then Return False
    If Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID]) <> $SATK_CHARACTER_BIG_SLEEPER Then Return False
    Return State_StudentHasEtat($iStudent, $SATK_ETAT_ASLEEP)
EndFunc

; Fait descendre le compte a rebours de l'ultime -- seulement les tours ou un
; porteur est la. A zero, l'un d'eux, tire au hasard, lance une de ses ultimes
; si elle est possible ; sinon on passe au suivant. C'est la seule du cours, meme
; si elle n'a finalement pas de cible. Vrai si elle part ce tour-ci.
Func StudentTurn_TryUltima(ByRef $iAttacker, ByRef $iAttackIndex, ByRef $iVictim)
    If $g_iStudentUltimaCountdown = $STR_COUNTDOWN_NONE Then Return False

    Local $aHolders[0]
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentTurn_IsUltimaHolder($i) Then ContinueLoop
        ReDim $aHolders[UBound($aHolders) + 1]
        $aHolders[UBound($aHolders) - 1] = $i
    Next
    If UBound($aHolders) = 0 Then Return False
    If Not StudentTurnRules_TickCountdown($g_iStudentUltimaCountdown) Then Return False

    Local $iChosen = -1
    Local $iChosenIndex = -1
    While UBound($aHolders) > 0 And $iChosen < 0
        Local $iPick = Random(0, UBound($aHolders) - 1, 1)
        Local $iHolder = $aHolders[$iPick]
        StudentTurn_RemoveAt($aHolders, $iPick)
        Local $aUltimas[0]
        StudentAttacks_GetUltimaIndexes($iHolder, $aUltimas)
        Local $iUltima = $aUltimas[Random(0, UBound($aUltimas) - 1, 1)]
        If StudentAttacks_IsAttackFeasible($iHolder, $iUltima) Then
            $iChosen = $iHolder
            $iChosenIndex = $iUltima
        EndIf
    WEnd
    If $iChosen < 0 Then Return False

    $g_iStudentUltimaCountdown = $STR_COUNTDOWN_NONE
    If Not StudentAttacks_CommitChoice($iChosen, $iChosenIndex, $iVictim) Then Return False
    $iAttacker = $iChosen
    $iAttackIndex = $iChosenIndex
    Return True
EndFunc

;--- « Passe un truc » ------------------------------------------------------

; Fait descendre le compte a rebours de l'objet. A zero, un eleve actif tire au
; hasard le lance, s'il reste un autre eleve actif (Solver 4779, l. 498) ; sinon
; on reessaie au tour suivant. Vrai si l'objet part ce tour-ci.
Func StudentTurn_TryPassObject(ByRef $iAttacker, ByRef $iAttackIndex, ByRef $iVictim)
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
        If Not StudentAttacks_IsActive($i, True) Then ContinueLoop
        ReDim $aThrowers[UBound($aThrowers) + 1]
        $aThrowers[UBound($aThrowers) - 1] = $i
    Next
    If UBound($aThrowers) < 2 Then Return False

    Local $iThrower = $aThrowers[Random(0, UBound($aThrowers) - 1, 1)]
    $g_iStudentPassObjectCountdown = $STR_COUNTDOWN_NONE
    If Not StudentAttacks_IsAttackFeasible($iThrower, $iPassIndex) Then Return False
    If Not StudentAttacks_CommitChoice($iThrower, $iPassIndex, $iVictim) Then Return False
    $iAttacker = $iThrower
    $iAttackIndex = $iPassIndex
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
