#include-once

; Retours de jeu fideles a l'original (issue #1137).
;
; POURQUOI : dans l'original, tout ce qui ARRIVE a un personnage est un « log »
; rejoue par playLog (docs/client/src/Manager.hx, l. 4970) : James touche, James
; soigne, un eleve touche, son ennui qui bouge, un etat pose ou retire, l'XP
; gagnee, une main levee... Chaque log est une courte partition (cm.create), et
; les partitions passent UNE PAR UNE, dans l'ordre ou les logs arrivent. Seule la
; defaite d'un eleve (doneAnim, l. 4622) part en parallele (parallelCM).
;
; Ce module rejoue ces partitions. Elles sont ecrites en verbes $SKS_* (ceux des
; partitions de skill, SkillScore.au3) et deroulees ici :
;   - une FILE (le cm de l'original) : une partition a la fois, la suivante part
;     des que la precedente est finie, dans la meme frame ;
;   - des partitions PARALLELES (le parallelCM de doneAnim), qui ne retiennent pas
;     la file ;
;   - les « N >> x » ($SKS_AFTER) de toutes, dans une file des retards commune.
; Chaque partition porte SON eleve : $SKS_WHO_EACH le designe. Les effets eux-memes
; (sauts, clignotements, poses, pops) sont ceux de SkillScore.au3, appeles par
; SkillScore_Exec.
;
; LES PARTITIONS vivent dans GameFeedbackBook.au3 ; leurs choix purs (texte,
; couleur, son, duree) dans GameFeedbackRules.au3.
;
; ORDONNANCEMENT AVEC LE JEU. Chez nous, les degats tombent immediatement ; seuls
; leurs retours sont mis en file. Pour garder l'ordre des logs de l'original :
;   - la file sequencee des degats (SkillsLogic.au3) attend que la file des
;     retours soit vide avant de servir l'eleve suivant (GameFeedback_IsQueueBusy) ;
;   - un coup sur un eleve est un LOT (GameFeedback_BeginStudentHit / _End...) : ce
;     que le coup declenche pendant son application (defaite, XP, etat pose) est
;     mis de cote et enfile APRES la partition du coup, comme L_XP suit L_StudentHit ;
;   - les mises en scene de James (fin de cinematique de skill, attaque d'eleve,
;     riposte suivante) attendent la fin des retours (hook d'occupation du registre
;     SkillAnimKit, StudentAttacks_HasPendingAnimations).
;
; JAMES. Une partition qui change sa pose, le decale ou le fait sauter doit le
; TENIR, sans quoi Teacher_Update le remettrait a ecrire au tableau a la frame
; suivante. Il est tenu :
;   - par la mini-cinematique d'une attaque d'eleve qui le tient deja, ou par
;     l'echange d'une main levee (sa cinematique) ;
;   - sinon par une mini-cinematique propre, ouverte au premier geste et soldee
;     quand la file n'a plus rien a jouer ;
;   - jamais par-dessus une autre cinematique (skill, crise de nerfs...) : le geste
;     est alors simplement saute, les effets et les sons restent.

;--- Reglages ---------------------------------------------------------------

; Garde-fou de la mini-cinematique qui tient James.
Global Const $GFB_TEACHER_HOLD_TIMEOUT_MS = 20000

; Nom du callback de la mini-cinematique : c'est a lui qu'on la reconnait.
Global Const $GFB_TEACHER_HOLD_CALLBACK = "GameFeedback_OnTeacherHoldEnd"

; Colonnes de la file des retards : l'echeance, l'eleve, puis le pas lui-meme.
Global Const $GFB_LATER_DUE = 0
Global Const $GFB_LATER_STUDENT = 1
Global Const $GFB_LATER_STEP = 2
Global Const $GFB_LATER_COLS = $GFB_LATER_STEP + 7

; Colonnes de l'etat d'une partition parallele.
Global Enum $GFB_PAR_STUDENT = 0, $GFB_PAR_INDEX, $GFB_PAR_STEP_MS, $GFB_PAR_WAIT_MS, $GFB_PAR_ENTERED, $GFB_PAR_COLS

;--- Etat -------------------------------------------------------------------

; La file : partitions en attente et l'eleve de chacune.
Global $g_aGfbQueue[0]
Global $g_aGfbQueueStudent[0]

; La partition de la file en cours.
Global $g_bGfbRunning = False
Global $g_aGfbSteps[0][7]
Global $g_iGfbStudent = -1
Global $g_iGfbIndex = 0
Global $g_fGfbStepMs = 0
Global $g_iGfbWaitMs = 0
Global $g_bGfbEntered = False
; Vrai pendant le premier pas joue du lot de James : la vue est reprise une fois.
Global $g_bGfbTeacherPrepared = False

; Les partitions paralleles et leur etat.
Global $g_aGfbPar[0]
Global $g_aGfbParState[0][$GFB_PAR_COLS]
; Vrai pendant le deroulement des partitions paralleles (garde de reentree).
Global $g_bGfbInParallels = False

; La file des retards et son horloge.
Global $g_aGfbLater[0][$GFB_LATER_COLS]
Global $g_fGfbClockMs = 0

; Lot d'un coup d'eleve : profondeur, partitions mises de cote, nature du prochain
; coup et note gagnee a la defaite, par eleve.
Global $g_iGfbBatchDepth = 0
Global $g_aGfbDeferred[0]
Global $g_aGfbDeferredStudent[0]
Global $g_mGfbNextHitType[]
Global $g_mGfbDefeatGain[]

; Mini-cinematique qui tient James, et la vue a lui rendre.
Global $g_bGfbTeacherHeld = False
Global $g_bGfbTeacherWasBack = False
Global $g_bGfbTeacherWasFlipped = False

;--- Etat global ------------------------------------------------------------

; Hook d'occupation du registre : vrai tant qu'une partition, file ou parallele,
; ou un retard reste a jouer.
Func GameFeedback_IsBusy()
    If GameFeedback_IsQueueBusy() Then Return True
    If UBound($g_aGfbPar) > 0 Then Return True
    Return (UBound($g_aGfbLater) > 0)
EndFunc

; Vrai tant que la FILE joue ou attend : c'est elle que l'eleve suivant d'une file
; sequencee de degats attend (les logs de l'original passent un par un). Les
; partitions paralleles (doneAnim) ne retiennent rien.
Func GameFeedback_IsQueueBusy()
    Return ($g_bGfbRunning Or UBound($g_aGfbQueue) > 0 Or UBound($g_aGfbDeferred) > 0)
EndFunc

; Nouveau cours, sortie de classe : plus rien a jouer. James est rendu a sa vue.
Func GameFeedback_Reset()
    ReDim $g_aGfbQueue[0]
    ReDim $g_aGfbQueueStudent[0]
    ReDim $g_aGfbDeferred[0]
    ReDim $g_aGfbDeferredStudent[0]
    ReDim $g_aGfbPar[0]
    ReDim $g_aGfbParState[0][$GFB_PAR_COLS]
    ReDim $g_aGfbLater[0][$GFB_LATER_COLS]
    Local $mEmpty[]
    $g_mGfbNextHitType = $mEmpty
    $g_mGfbDefeatGain = $mEmpty
    $g_iGfbBatchDepth = 0
    $g_bGfbRunning = False
    $g_iGfbStudent = -1
    $g_fGfbClockMs = 0
    GameFeedback_ReleaseTeacher()
EndFunc

;--- Mise en file -----------------------------------------------------------

; Enfile une partition (cm.create). Pendant un lot de coup d'eleve, elle est mise
; de cote et suivra la partition du coup. Sinon elle part tout de suite si la file
; est libre : ses premiers pas tombent dans la frame de l'evenement.
Func GameFeedback_Enqueue($aSteps, $iStudent = -1)
    If Not IsArray($aSteps) Or UBound($aSteps) = 0 Then Return
    If $g_iGfbBatchDepth > 0 Then
        GameFeedback_PushList($g_aGfbDeferred, $g_aGfbDeferredStudent, $aSteps, $iStudent)
        Return
    EndIf
    GameFeedback_PushList($g_aGfbQueue, $g_aGfbQueueStudent, $aSteps, $iStudent)
    If Not $g_bGfbRunning Then GameFeedback_RunQueue(0)
EndFunc

; Lance une partition PARALLELE (parallelCM.create) : elle ne retient pas la file.
Func GameFeedback_StartParallel($aSteps, $iStudent = -1)
    If Not IsArray($aSteps) Or UBound($aSteps) = 0 Then Return
    Local $iRow = UBound($g_aGfbPar)
    ReDim $g_aGfbPar[$iRow + 1]
    ReDim $g_aGfbParState[$iRow + 1][$GFB_PAR_COLS]
    $g_aGfbPar[$iRow] = $aSteps
    $g_aGfbParState[$iRow][$GFB_PAR_STUDENT] = $iStudent
    $g_aGfbParState[$iRow][$GFB_PAR_INDEX] = 0
    $g_aGfbParState[$iRow][$GFB_PAR_STEP_MS] = 0
    $g_aGfbParState[$iRow][$GFB_PAR_WAIT_MS] = 0
    $g_aGfbParState[$iRow][$GFB_PAR_ENTERED] = False
    ; Lancee depuis une autre partition parallele : la boucle en cours la prendra.
    If $g_bGfbInParallels Then Return
    GameFeedback_RunParallels(0)
EndFunc

Func GameFeedback_PushList(ByRef $aList, ByRef $aStudents, ByRef $aSteps, $iStudent)
    Local $iRow = UBound($aList)
    ReDim $aList[$iRow + 1]
    ReDim $aStudents[$iRow + 1]
    $aList[$iRow] = $aSteps
    $aStudents[$iRow] = $iStudent
EndFunc

;--- Lot d'un coup d'eleve --------------------------------------------------

; Ouvre le lot : ce que l'application du coup enfile est mis de cote.
Func GameFeedback_BeginStudentHit()
    $g_iGfbBatchDepth += 1
EndFunc

; Ferme le lot : la partition du coup (L_StudentHit), puis ce qui a ete mis de
; cote pendant son application. $iLifeLoss / $iBoredomLoss : ce que l'eleve a
; REELLEMENT perdu. Un coup qui n'a rien fait, n'a pas de nature particuliere et
; n'a pas abattu l'eleve n'est pas joue : c'etait un appel sans effet.
Func GameFeedback_EndStudentHit($iStudent, $iLifeLoss, $iBoredomLoss)
    If $g_iGfbBatchDepth > 0 Then $g_iGfbBatchDepth -= 1

    Local $sKey = String($iStudent)
    Local $iType = $GFB_HIT_NORMAL
    If MapExists($g_mGfbNextHitType, $sKey) Then
        $iType = Int($g_mGfbNextHitType[$sKey])
        MapRemove($g_mGfbNextHitType, $sKey)
    EndIf
    Local $bDefeated = MapExists($g_mGfbDefeatGain, $sKey)
    Local $fGain = 0
    If $bDefeated Then
        $fGain = Number($g_mGfbDefeatGain[$sKey])
        MapRemove($g_mGfbDefeatGain, $sKey)
    EndIf

    If Int($iLifeLoss) > 0 Or Int($iBoredomLoss) > 0 Or $iType <> $GFB_HIT_NORMAL Or $bDefeated Then
        If Scene_IsSchool() And $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
            Local $aHit = GameFeedbackBook_StudentHit($iStudent, Int($iLifeLoss), Int($iBoredomLoss), $iType, _
                    GameFeedback_CurrentAttackId(), $bDefeated, $fGain)
            ; La partition du coup passe DEVANT ce que le coup a declenche.
            If $g_iGfbBatchDepth > 0 Then
                GameFeedback_PushList($g_aGfbDeferred, $g_aGfbDeferredStudent, $aHit, $iStudent)
            Else
                GameFeedback_PushList($g_aGfbQueue, $g_aGfbQueueStudent, $aHit, $iStudent)
            EndIf
        EndIf
    EndIf

    If $g_iGfbBatchDepth > 0 Then Return
    ; Lot referme : ce qui a ete mis de cote rejoint la file, dans l'ordre.
    For $i = 0 To UBound($g_aGfbDeferred) - 1
        Local $aDeferred = $g_aGfbDeferred[$i]
        GameFeedback_PushList($g_aGfbQueue, $g_aGfbQueueStudent, $aDeferred, $g_aGfbDeferredStudent[$i])
    Next
    ReDim $g_aGfbDeferred[0]
    ReDim $g_aGfbDeferredStudent[0]
    If Not $g_bGfbRunning Then GameFeedback_RunQueue(0)
EndFunc

; Un coup entierement resiste : rien n'est perdu, mais le coup a eu lieu.
Func GameFeedback_PlayStudentResist($iStudent)
    GameFeedback_SetNextHitType($iStudent, $GFB_HIT_RESIST)
    GameFeedback_BeginStudentHit()
    GameFeedback_EndStudentHit($iStudent, 0, 0)
EndFunc

; La nature du prochain coup que recevra cet eleve (le critique est tire avant
; l'application des degats, la resistance pendant).
Func GameFeedback_SetNextHitType($iStudent, $iType)
    $g_mGfbNextHitType[String($iStudent)] = Int($iType)
EndFunc

; Defaite d'un eleve et note gagnee : jouee par la partition du coup qui l'abat
; (doneAnim, en parallele). Hors d'un lot, elle part tout de suite.
Func GameFeedback_NoteDefeat($iStudent, $fGain)
    If Not Scene_IsSchool() Then Return
    ; Tutoriel (issue #1204) : premier eleve vaincu (l. 6015).
    Tutorial_OnStudentDefeated($iStudent)
    If $g_iGfbBatchDepth > 0 Then
        $g_mGfbDefeatGain[String($iStudent)] = Number($fGain)
        Return
    EndIf
    GameFeedback_StartParallel(GameFeedbackBook_Defeat($fGain, Quality_IsLow()), $iStudent)
EndFunc

; Step CALL de la partition d'un coup qui abat l'eleve : doneAnim(s, gain).
Func GameFeedback_CbStartDefeat($iStudent, $fGain, $iArg3 = 0, $iArg4 = 0)
    GameFeedback_StartParallel(GameFeedbackBook_Defeat(Number($fGain), Quality_IsLow()), Int($iStudent))
EndFunc

; Id de l'attaque d'eleve en train de s'appliquer, -1 hors attaque (le « from »
; d'un L_StudentHit).
Func GameFeedback_CurrentAttackId()
    If Not $g_bStudentAttackAnimPlaying Then Return -1
    If $g_iStudentAttackAnimIndex < 0 Or $g_iStudentAttackAnimIndex >= UBound($g_aStudentAttacks) Then Return -1
    Return Int($g_aStudentAttacks[$g_iStudentAttackAnimIndex][$STUDENT_ATTACK_DEF_ID])
EndFunc

;--- Deroulement ------------------------------------------------------------

; Hook de mise a jour du registre, dans TOUTES les scenes : l'XP s'affiche aussi
; hors de la classe.
Func GameFeedback_Update()
    If Not GameFeedback_IsBusy() Then Return
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fGfbClockMs += $fDeltaMs
    GameFeedback_RunLater()
    GameFeedback_RunQueue($fDeltaMs)
    GameFeedback_RunParallels($fDeltaMs)
EndFunc

; Fait avancer la file : la partition en cours, puis les suivantes tant qu'elles
; se terminent dans la frame.
Func GameFeedback_RunQueue($fDeltaMs)
    Local $fDelta = $fDeltaMs
    While True
        If Not $g_bGfbRunning Then
            If UBound($g_aGfbQueue) = 0 Then Return
            GameFeedback_PopQueue()
        EndIf
        If Not GameFeedback_Advance($g_aGfbSteps, $g_iGfbStudent, $g_iGfbIndex, $g_fGfbStepMs, $g_iGfbWaitMs, _
                $g_bGfbEntered, $fDelta) Then Return
        $g_bGfbRunning = False
        $g_iGfbStudent = -1
        ; Le temps de cette frame a ete consomme par la partition finie : la suivante
        ; part a zero, dans la meme frame.
        $fDelta = 0
    WEnd
EndFunc

Func GameFeedback_PopQueue()
    $g_aGfbSteps = $g_aGfbQueue[0]
    $g_iGfbStudent = Int($g_aGfbQueueStudent[0])
    Local $iCount = UBound($g_aGfbQueue)
    For $i = 1 To $iCount - 1
        $g_aGfbQueue[$i - 1] = $g_aGfbQueue[$i]
        $g_aGfbQueueStudent[$i - 1] = $g_aGfbQueueStudent[$i]
    Next
    ReDim $g_aGfbQueue[$iCount - 1]
    ReDim $g_aGfbQueueStudent[$iCount - 1]
    $g_iGfbIndex = 0
    $g_fGfbStepMs = 0
    $g_iGfbWaitMs = 0
    $g_bGfbEntered = False
    $g_bGfbTeacherPrepared = False
    $g_bGfbRunning = True
EndFunc

Func GameFeedback_RunParallels($fDeltaMs)
    If $g_bGfbInParallels Then Return
    $g_bGfbInParallels = True
    Local $i = 0
    While $i < UBound($g_aGfbPar)
        Local $aSteps = $g_aGfbPar[$i]
        Local $iStudent = Int($g_aGfbParState[$i][$GFB_PAR_STUDENT])
        Local $iIndex = Int($g_aGfbParState[$i][$GFB_PAR_INDEX])
        Local $fStepMs = Number($g_aGfbParState[$i][$GFB_PAR_STEP_MS])
        Local $iWaitMs = Int($g_aGfbParState[$i][$GFB_PAR_WAIT_MS])
        Local $bEntered = ($g_aGfbParState[$i][$GFB_PAR_ENTERED] ? True : False)
        Local $bDone = GameFeedback_Advance($aSteps, $iStudent, $iIndex, $fStepMs, $iWaitMs, $bEntered, $fDeltaMs)
        If $bDone Then
            GameFeedback_RemoveParallel($i)
            ContinueLoop
        EndIf
        $g_aGfbParState[$i][$GFB_PAR_INDEX] = $iIndex
        $g_aGfbParState[$i][$GFB_PAR_STEP_MS] = $fStepMs
        $g_aGfbParState[$i][$GFB_PAR_WAIT_MS] = $iWaitMs
        $g_aGfbParState[$i][$GFB_PAR_ENTERED] = $bEntered
        $i += 1
    WEnd
    $g_bGfbInParallels = False
EndFunc

Func GameFeedback_RemoveParallel($iRow)
    Local $iCount = UBound($g_aGfbPar)
    For $r = $iRow + 1 To $iCount - 1
        $g_aGfbPar[$r - 1] = $g_aGfbPar[$r]
        For $c = 0 To $GFB_PAR_COLS - 1
            $g_aGfbParState[$r - 1][$c] = $g_aGfbParState[$r][$c]
        Next
    Next
    ReDim $g_aGfbPar[$iCount - 1]
    ReDim $g_aGfbParState[$iCount - 1][$GFB_PAR_COLS]
EndFunc

; Fait avancer une partition de $fDeltaMs. Rend True quand elle est finie.
;   $SKS_WAIT N    retient la partition N ms ;
;   $SKS_AFTER N   confie le pas suivant a la file des retards et passe au-dela ;
;   un pas synchrone retient la partition le temps que rend son verbe ;
;   tout autre pas est instantane.
; Le temps restant d'un pas fini est reporte sur le suivant.
Func GameFeedback_Advance(ByRef $aSteps, $iStudent, ByRef $iIndex, ByRef $fStepMs, ByRef $iWaitMs, ByRef $bEntered, $fDeltaMs)
    $fStepMs += $fDeltaMs
    While True
        If $iIndex >= UBound($aSteps) Then Return True
        Local $iKind = Int($aSteps[$iIndex][$SAT_KIND])
        If $iKind = $SKS_END Then Return True

        If Not $bEntered Then
            $bEntered = True
            $iWaitMs = 0
            If $iKind = $SKS_AFTER Then
                If $iIndex + 1 < UBound($aSteps) Then
                    GameFeedback_AddLater($aSteps, $iIndex + 1, $iStudent, Number($aSteps[$iIndex][$SAT_A1]))
                EndIf
                $iIndex += 2
                $bEntered = False
                ContinueLoop
            ElseIf $iKind = $SKS_WAIT Then
                $iWaitMs = Int($aSteps[$iIndex][$SAT_A1])
            ElseIf $iKind = $SKS_WAIT_UNTIL Then
                ; Attendre un predicat (Tizoc qui rejoint James, issue #1138) :
                ; le garde-fou sert d'attente, raccourcie des que le predicat
                ; repond vrai.
                $iWaitMs = Int($aSteps[$iIndex][$SAT_A2])
            Else
                Local $iMs = GameFeedback_ExecStep($aSteps, $iIndex, $iStudent)
                If Int($aSteps[$iIndex][$SAT_SYNC]) <> 0 Then $iWaitMs = Int($iMs)
            EndIf
        EndIf

        If $iKind = $SKS_WAIT_UNTIL And $fStepMs < $iWaitMs Then
            Local $bDone = Call(String($aSteps[$iIndex][$SAT_A1]))
            If @error Then $bDone = True
            If Not $bDone Then Return False
            $iWaitMs = 0
            $fStepMs = 0
        EndIf
        If $fStepMs < $iWaitMs Then Return False
        $fStepMs -= $iWaitMs
        $iIndex += 1
        $bEntered = False
    WEnd
EndFunc

; Joue un pas. Un geste de James (pose, direction, decalage, saut) n'est joue que
; si James peut etre tenu ; sinon il est saute.
Func GameFeedback_ExecStep(ByRef $aSteps, $iIndex, $iStudent)
    Local $iKind = Int($aSteps[$iIndex][$SAT_KIND])
    If GameFeedback_IsTeacherGesture($iKind) Then
        If Not GameFeedback_TakeTeacher() Then Return 0
    EndIf
    Return SkillScore_Exec($aSteps, $iIndex, $iStudent)
EndFunc

Func GameFeedback_IsTeacherGesture($iKind)
    Switch $iKind
        Case $SKS_POSE, $SKS_FACE, $SKS_PULL, $SKS_TJUMP
            Return True
    EndSwitch
    Return False
EndFunc

;--- Retards ($SKS_AFTER) ---------------------------------------------------

; Retient une COPIE du pas : la partition a pu finir quand il echoit.
Func GameFeedback_AddLater(ByRef $aSteps, $iIndex, $iStudent, $fDelayMs)
    Local $iRow = UBound($g_aGfbLater)
    ReDim $g_aGfbLater[$iRow + 1][$GFB_LATER_COLS]
    $g_aGfbLater[$iRow][$GFB_LATER_DUE] = $g_fGfbClockMs + $fDelayMs
    $g_aGfbLater[$iRow][$GFB_LATER_STUDENT] = $iStudent
    For $c = 0 To 6
        $g_aGfbLater[$iRow][$GFB_LATER_STEP + $c] = $aSteps[$iIndex][$c]
    Next
EndFunc

; Joue les retards echus. Chaque entree est retiree AVANT d'etre jouee.
Func GameFeedback_RunLater()
    Local $i = 0
    While $i < UBound($g_aGfbLater)
        If $g_fGfbClockMs < $g_aGfbLater[$i][$GFB_LATER_DUE] Then
            $i += 1
            ContinueLoop
        EndIf
        Local $aStep[1][7]
        For $c = 0 To 6
            $aStep[0][$c] = $g_aGfbLater[$i][$GFB_LATER_STEP + $c]
        Next
        Local $iStudent = Int($g_aGfbLater[$i][$GFB_LATER_STUDENT])
        GameFeedback_RemoveLater($i)
        GameFeedback_ExecStep($aStep, 0, $iStudent)
    WEnd
EndFunc

Func GameFeedback_RemoveLater($iRow)
    Local $iCount = UBound($g_aGfbLater)
    For $r = $iRow + 1 To $iCount - 1
        For $c = 0 To $GFB_LATER_COLS - 1
            $g_aGfbLater[$r - 1][$c] = $g_aGfbLater[$r][$c]
        Next
    Next
    ReDim $g_aGfbLater[$iCount - 1][$GFB_LATER_COLS]
EndFunc

;--- James tenu -------------------------------------------------------------

; Vrai si James peut jouer un geste maintenant (cf. en-tete). La vue de depart
; de la partition est reprise au premier geste : au tableau, il ecrit de face.
Func GameFeedback_TakeTeacher()
    If GameFeedback_IsHoldingTeacher() Then Return True
    If $g_bStudentAttackTeacherHeld Then Return True
    If $g_bRaiseHandActive Then
        GameFeedback_PrepareTeacherView()
        Return True
    EndIf
    If TeacherCutscene_IsActive() Then Return False
    If Not Scene_IsSchool() Then Return False

    $g_bGfbTeacherWasBack = ($g_tScene[$SCENE_PROF_FACING_BACK] ? True : False)
    $g_bGfbTeacherWasFlipped = ($g_tScene[$SCENE_PROF_FLIP_X] ? True : False)
    Local $aSteps[2][$TCS_COLS]
    SkillAnim_SetStep($aSteps, 0, $TCS_WAIT_CALL, "GameFeedback_IsTeacherReleased", $GFB_TEACHER_HOLD_TIMEOUT_MS)
    SkillAnim_SetStep($aSteps, 1, $TCS_END)
    TeacherCutscene_Start($aSteps, $GFB_TEACHER_HOLD_CALLBACK)
    $g_bGfbTeacherHeld = True
    $g_bGfbTeacherPrepared = False
    GameFeedback_PrepareTeacherView()
    Return True
EndFunc

; La vue que montre James au debut d'un lot de gestes : ses poses s'y resolvent.
Func GameFeedback_PrepareTeacherView()
    If $g_bGfbTeacherPrepared Then Return
    $g_bGfbTeacherPrepared = True
    $g_bSkillScoreBack = ($g_tScene[$SCENE_PROF_FACING_BACK] ? True : False)
    If Teacher_IsAtSchoolBackboard() Then $g_bSkillScoreBack = False
    $g_iSkillScorePose = $SKS_POSE_STAND
    $g_iSkillScoreAppliedClip = $SKS_NO_CLIP
EndFunc

; Vrai tant que la mini-cinematique de ce module tient James.
Func GameFeedback_IsHoldingTeacher()
    If Not $g_bGfbTeacherHeld Then Return False
    If TeacherCutscene_IsActive() And $g_sTeacherCutsceneCallback = $GFB_TEACHER_HOLD_CALLBACK Then Return True
    ; Une autre cinematique l'a remplacee : James ne nous appartient plus.
    $g_bGfbTeacherHeld = False
    Return False
EndFunc

; Step WAIT_CALL de la mini-cinematique : James est rendu quand la file n'a plus
; rien a jouer.
Func GameFeedback_IsTeacherReleased()
    Return Not GameFeedback_IsQueueBusy()
EndFunc

; Callback de fin de la mini-cinematique : James reprend sa vue d'avant, et
; Teacher_Update sa pose de repos des la frame suivante.
Func GameFeedback_OnTeacherHoldEnd()
    If Not $g_bGfbTeacherHeld Then Return
    $g_bGfbTeacherHeld = False
    $g_tScene[$SCENE_PROF_FACING_BACK] = $g_bGfbTeacherWasBack
    $g_tScene[$SCENE_PROF_FLIP_X] = $g_bGfbTeacherWasFlipped
EndFunc

; Solde la mini-cinematique si elle tient encore James.
Func GameFeedback_ReleaseTeacher()
    If Not GameFeedback_IsHoldingTeacher() Then Return
    TeacherCutscene_Stop()
    GameFeedback_OnTeacherHoldEnd()
EndFunc

;--- Points d'entree : James ------------------------------------------------

; L_TeacherHit (l. 4993) : $iDamage points REELLEMENT perdus a cause d'un eleve.
Func GameFeedback_PlayTeacherHit($iDamage, $iType = $GFB_HIT_NORMAL)
    GameFeedback_Enqueue(GameFeedbackBook_TeacherHit($iDamage, $iType, StudentAttackAnim_SuppressesTeacherHitFx()))
EndFunc

; Mot d'un eleve avant le coup que porte son etat (l. 4996, issue #1196).
Func GameFeedback_PlayStudentWord($iStudent, $sKey)
    If $sKey = "" Or Not Scene_IsSchool() Then Return
    GameFeedback_Enqueue(GameFeedbackBook_StudentWord($sKey), $iStudent)
EndFunc

; L_TeacherHeal (l. 5026).
Func GameFeedback_PlayTeacherHeal($iAmount)
    GameFeedback_Enqueue(GameFeedbackBook_TeacherHeal($iAmount, GameFeedback_IsTeacherOnSofa()))
EndFunc

; L_SelfControl (l. 5894) : le « -n » du self-control perdu hors de la classe.
Func GameFeedback_PlaySelfControlChange($iDelta)
    If Not GameFeedbackRules_ShowsSelfControlPop($iDelta, Scene_IsSchool()) Then Return
    GameFeedback_Enqueue(GameFeedbackBook_SelfControlLoss($iDelta))
EndFunc

; L_XP (l. 5963) : $iStudent = l'eleve dont vient l'XP (-1 = aucun).
Func GameFeedback_PlayXp($iStudent, $iAmount)
    If Int($iAmount) <= 0 Then Return
    GameFeedback_Enqueue(GameFeedbackBook_Xp(($iStudent >= 0), $iAmount), $iStudent)
EndFunc

; James assis sur le canape de la salle des profs (TA_SitSofa).
Func GameFeedback_IsTeacherOnSofa()
    Return (Scene_IsRestRoom() And $g_tScene[$SCENE_PROF_RESTING] ? True : False)
EndFunc

;--- Points d'entree : eleves -----------------------------------------------

; L_SetBoredom (l. 6058) : l'ennui d'un eleve passe de $iOld a $iNew.
Func GameFeedback_PlayBoredomChange($iStudent, $iOld, $iNew)
    If Int($iOld) = Int($iNew) Or Not Scene_IsSchool() Then Return
    GameFeedback_Enqueue(GameFeedbackBook_BoredomChange($iOld, $iNew), $iStudent)
EndFunc

; L_AddState (l. 5496).
Func GameFeedback_PlayStateAdded($iStudent, $iEtatId, $sName, $bBuff)
    If Not Scene_IsSchool() Then Return
    ; Tutoriel (issue #1204) : premier etat positif ou negatif (l. 5548).
    Tutorial_OnStateAdded($iStudent, $bBuff)
    GameFeedback_Enqueue(GameFeedbackBook_StateAdded($iEtatId, $sName, $bBuff), $iStudent)
EndFunc

; Une demande d'eleve qui a une mise en scene apres sa replique (L_StudentSay).
Func GameFeedback_PlayRequestHeal($iStudent)
    GameFeedback_Enqueue(GameFeedbackBook_RequestHeal(), $iStudent)
EndFunc

Func GameFeedback_PlayRequestNote($iStudent)
    GameFeedback_Enqueue(GameFeedbackBook_RequestNote(), $iStudent)
EndFunc

; Reponses de James a une main levee (TAction.Answer, l. 6528).
Func GameFeedback_PlayAnswerQuestion($iStudent)
    GameFeedback_Enqueue(GameFeedbackBook_AnswerQuestion(), $iStudent)
EndFunc

Func GameFeedback_PlayAnswerDontKnow($iStudent)
    GameFeedback_Enqueue(GameFeedbackBook_AnswerDontKnow(), $iStudent)
EndFunc

Func GameFeedback_PlayAnswerDontKnowBack($iStudent)
    GameFeedback_Enqueue(GameFeedbackBook_AnswerDontKnowBack(), $iStudent)
EndFunc

Func GameFeedback_PlayAnswerAccept($iStudent)
    GameFeedback_Enqueue(GameFeedbackBook_AnswerAccept(), $iStudent)
EndFunc

; L_RemoveState (l. 5552) : seule l'invisibilite se met en scene.
Func GameFeedback_PlayStateRemoved($iStudent, $iEtatId)
    If Not Scene_IsSchool() Then Return
    Local $aSteps = GameFeedbackBook_StateRemoved($iEtatId)
    If Not IsArray($aSteps) Then Return
    GameFeedback_Enqueue($aSteps, $iStudent)
EndFunc

; L_HandUpStart (l. 6020) et L_HandUpEnd (l. 6049).
Func GameFeedback_PlayHandUpStart($iStudent, $iSayDelayMs)
    GameFeedback_Enqueue(GameFeedbackBook_HandUpStart($iSayDelayMs), $iStudent)
EndFunc

Func GameFeedback_PlayHandUpEnd($iStudent)
    GameFeedback_Enqueue(GameFeedbackBook_HandUpEnd(), $iStudent)
EndFunc
