#include-once
#include <SQLite.au3>
#include "GameStateGlobals.au3"

Global Enum _
    $STATE_DEF_ID = 0, _
    $STATE_DEF_NAME, _
    $STATE_DEF_DESC, _
    $STATE_DEF_TYPE, _
    $STATE_DEF_LOGIC_MODE, _
    $STATE_DEF_LOGIC_KEY, _
    $STATE_DEF_MAX

Global Enum _
    $STATE_EFFECT_ID = 0, _
    $STATE_EFFECT_ETAT_ID, _
    $STATE_EFFECT_TIMING, _
    $STATE_EFFECT_TYPE, _
    $STATE_EFFECT_TARGET, _
    $STATE_EFFECT_STAT, _
    $STATE_EFFECT_OPERATOR, _
    $STATE_EFFECT_VALUE, _
    $STATE_EFFECT_DURATION, _
    $STATE_EFFECT_CONDITION_KEY, _
    $STATE_EFFECT_EXTRA, _
    $STATE_EFFECT_MAX

Global Enum _
    $STATE_ACTIVE_STUDENT_ID = 0, _
    $STATE_ACTIVE_ETAT_ID, _
    $STATE_ACTIVE_SOURCE_ID, _
    $STATE_ACTIVE_REMAINING, _
    $STATE_ACTIVE_STACKS, _
    $STATE_ACTIVE_FLAGS, _
    $STATE_ACTIVE_AGE, _
    $STATE_ACTIVE_MAX
; $STATE_ACTIVE_AGE : nombre de tours joues par l'etat depuis sa pose (issue
; #1196), 0 a la pose. C'est lui qui pese sur le tirage de chute et qui solde les
; durees fixes (StateTurn.au3). Reposer un etat deja porte ne le rajeunit pas.

Global Enum _
    $STATE_ENTITY_ID = 0, _
    $STATE_ENTITY_KIND, _
    $STATE_ENTITY_NAME, _
    $STATE_ENTITY_LIFE, _
    $STATE_ENTITY_BOREDOM, _
    $STATE_ENTITY_SELF_CONTROL, _
    $STATE_ENTITY_GRADE, _
    $STATE_ENTITY_FLAGS, _
    $STATE_ENTITY_MAX

Global Enum _
    $STATE_CONTEXT_TEACHER_STUDENT_ID = 0, _
    $STATE_CONTEXT_EVENT_VALUE, _
    $STATE_CONTEXT_FLAGS, _
    $STATE_CONTEXT_MAX

Global Const $STATE_ENTITY_KIND_STUDENT = "student"
Global Const $STATE_ENTITY_KIND_TEACHER = "teacher"
Global Const $STATE_LOGIC_SIMPLE = "simple"
Global Const $STATE_LOGIC_SCRIPTED = "scripted"
Global Const $STATE_DURATION_INFINITE = -1
; Mort de rire, et le caractere qui ne le recoit jamais (« Très sérieux »).
Global Const $STATE_ETAT_ID_LAUGHING = 1
Global Const $STATE_CHARACTER_VERY_SERIOUS = 41

; Feedback d'application d'un etat sur un eleve (US #759, fidele a l'original
; depuis l'issue #1137) : le retour de jeu L_AddState (GameFeedback.au3), a
; CHAQUE application (y compris quand l'etat etait deja actif et que seule sa
; duree / sa pile est rafraichie). Le blanc des textes « tap » des eleves reste
; ici : d'autres repliques s'en servent.
Global Const $STATE_APPLY_TAP_RGB = 0xFFFFFF ; blanc, cf. $COLOR_WHITE (les taps prennent du RGB, pas de l'ARGB)
Global Const $STATE_APPLY_TAP_OFFSET_X = 6

; Leve pendant le rechargement d'une sauvegarde : les etats y sont reposes en
; masse (Save_LoadStudentActiveStates) sans que le joueur ait rien a voir ni
; entendre.
Global $g_bStateFeedbackSuppressed = False

Global $g_aStateDefinitions[0][$STATE_DEF_MAX]
Global $g_aStateEffects[0][$STATE_EFFECT_MAX]
Global $g_aStudentActiveStates[0][$STATE_ACTIVE_MAX]
Global $g_aTeacherActiveStates[0][$STATE_ACTIVE_MAX]
Global $g_aStudentRuntimeFlags[0]

; Version des etats des eleves (issue #737). Incrementee a CHAQUE mutation de
; $g_aStudentActiveStates : toutes passent par Student_InvalidateStatusVisuals,
; plus les deux remises a zero ci-dessous. C'est l'entonnoir unique qui perime
; les memos derives de la liste (masque de types, index de presence, ligne de
; visuel d'etat -- cf. State_EnsureStudentEtatIndex et StateVfx_GetActiveRow).
; Regle : tout NOUVEAU point de mutation doit appeler
; State_BumpStudentStateVersion(), sinon ces memos restent perimes.
Global $g_iStudentStateVersion = 0

Func State_BumpStudentStateVersion()
    $g_iStudentStateVersion += 1
EndFunc

; Memos derives de la liste des etats, refaits ensemble d'UN balayage quand la
; version bouge (issue #1031). Les lecteurs par eleve et par frame du rendu de
; la classe (KO, invisible, masque des barres...) balayaient chacun toute la
; liste : a 24 eleves x ~5 lectures x N etats, le cout par frame croissait avec
; la classe et mangeait le budget des 500 fps des qu'un skill touchait tout le
; monde. Ils lisent desormais ces tableaux en O(1).
;   - index de presence [eleve][etat] : StudentEtatIndex.au3 (testable) ;
;   - masque de types par eleve (1 = bonus, 2 = malus) : tableau plat, qui
;     remplace la Map a cle chaine de #737 (String() + MapExists ~0,7 us la
;     lecture, contre ~0,1 us).
; L'effectif fait partie de la fraicheur : la classe est reconstruite sans bump
; (Scene_BuildClassroom redimensionne $g_aStudents), l'index doit suivre.
Global $g_aStudentStateMaskByStudent[0]
Global $g_iStudentEtatIndexVersion = -1
Global $g_iStudentEtatIndexStudents = -1

Func State_EnsureStudentEtatIndex()
    Local $iStudentCount = UBound($g_aStudents)
    If $g_iStudentEtatIndexVersion = $g_iStudentStateVersion And $g_iStudentEtatIndexStudents = $iStudentCount Then
        Return
    EndIf
    $g_iStudentEtatIndexVersion = $g_iStudentStateVersion
    $g_iStudentEtatIndexStudents = $iStudentCount

    EtatIndex_Rebuild($g_aStudentActiveStates, $STATE_ACTIVE_STUDENT_ID, $STATE_ACTIVE_ETAT_ID, $iStudentCount)

    Local $aMask[$iStudentCount]
    For $i = 0 To $iStudentCount - 1
        $aMask[$i] = 0
    Next
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $iStudent = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        If $iStudent < 0 Or $iStudent >= $iStudentCount Then ContinueLoop
        If State_GetDefinitionType($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) > 0 Then
            $aMask[$iStudent] = BitOR($aMask[$iStudent], 1)
        Else
            $aMask[$iStudent] = BitOR($aMask[$iStudent], 2)
        EndIf
    Next
    $g_aStudentStateMaskByStudent = $aMask
EndFunc

; L'eleve porte-t-il cet etat ? Lecture O(1) via l'index (issue #1031). A
; preferer a State_FindActiveStateIndex(...) >= 0 partout ou seul le booleen
; compte ; l'index par ligne reste necessaire pour lire ou modifier l'entree.
Func State_StudentHasEtat($iStudentId, $iEtatId)
    State_EnsureStudentEtatIndex()
    Return EtatIndex_Has(Int($iStudentId), Int($iEtatId))
EndFunc

#include "StateRuntime.au3"
#include "StateScripted.au3"
#include "StateLinks.au3"

Func State_Init()
    ReDim $g_aStateDefinitions[0][$STATE_DEF_MAX]
    ReDim $g_aStateEffects[0][$STATE_EFFECT_MAX]
    ReDim $g_aStudentActiveStates[0][$STATE_ACTIVE_MAX]
    ReDim $g_aTeacherActiveStates[0][$STATE_ACTIVE_MAX]
    ReDim $g_aStudentRuntimeFlags[0]
    State_BumpStudentStateVersion()
EndFunc

Func State_ResetActiveStates()
    ReDim $g_aStudentActiveStates[0][$STATE_ACTIVE_MAX]
    ReDim $g_aTeacherActiveStates[0][$STATE_ACTIVE_MAX]
    ReDim $g_aStudentRuntimeFlags[UBound($g_aStudents)]
    ; Bump APRES la mutation (issue #1031) : un memo refait entre les deux
    ; verrait l'ancienne liste avec la nouvelle version.
    State_BumpStudentStateVersion()
    For $i = 0 To UBound($g_aStudentRuntimeFlags) - 1
        $g_aStudentRuntimeFlags[$i] = ""
    Next
EndFunc

Func State_CreateContext($iTeacherStudentId = -1, $iEventValue = 0, $sFlags = "")
    Local $tContext[$STATE_CONTEXT_MAX]
    $tContext[$STATE_CONTEXT_TEACHER_STUDENT_ID] = $iTeacherStudentId
    $tContext[$STATE_CONTEXT_EVENT_VALUE] = $iEventValue
    $tContext[$STATE_CONTEXT_FLAGS] = $sFlags
    Return $tContext
EndFunc

Func State_IsInfiniteDuration($iDuration)
    Return (Int($iDuration) = $STATE_DURATION_INFINITE)
EndFunc

Func State_LoadDefinitions($hDb)
    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    ReDim $g_aStateDefinitions[0][$STATE_DEF_MAX]

    If _SQLite_Query($hDb, "SELECT id, name, desc, type, logic_mode, logic_key FROM etats ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aStateDefinitions[$iCount + 1][$STATE_DEF_MAX]
        $g_aStateDefinitions[$iCount][$STATE_DEF_ID] = Int(Number($aRow[0]))
        $g_aStateDefinitions[$iCount][$STATE_DEF_NAME] = String($aRow[1])
        $g_aStateDefinitions[$iCount][$STATE_DEF_DESC] = String($aRow[2])
        $g_aStateDefinitions[$iCount][$STATE_DEF_TYPE] = Int(Number($aRow[3]))
        $g_aStateDefinitions[$iCount][$STATE_DEF_LOGIC_MODE] = StringLower(String($aRow[4]))
        $g_aStateDefinitions[$iCount][$STATE_DEF_LOGIC_KEY] = StringLower(String($aRow[5]))
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

Func State_LoadEffects($hDb)
    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    ReDim $g_aStateEffects[0][$STATE_EFFECT_MAX]

    If _SQLite_Query($hDb, "SELECT id, etat_id, timing, effect_type, target, stat, operator, value, duration, condition_key, extra FROM etat_effets ORDER BY etat_id, id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aStateEffects[$iCount + 1][$STATE_EFFECT_MAX]
        $g_aStateEffects[$iCount][$STATE_EFFECT_ID] = Int(Number($aRow[0]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_ETAT_ID] = Int(Number($aRow[1]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_TIMING] = StringLower(String($aRow[2]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_TYPE] = StringLower(String($aRow[3]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_TARGET] = StringLower(String($aRow[4]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_STAT] = StringLower(String($aRow[5]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_OPERATOR] = StringLower(String($aRow[6]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_VALUE] = Number($aRow[7])
        $g_aStateEffects[$iCount][$STATE_EFFECT_DURATION] = Number($aRow[8])
        $g_aStateEffects[$iCount][$STATE_EFFECT_CONDITION_KEY] = StringLower(String($aRow[9]))
        $g_aStateEffects[$iCount][$STATE_EFFECT_EXTRA] = String($aRow[10])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return True
EndFunc

; Index id -> indice des definitions d'etats (issue #737). Le balayage lineaire
; d'origine etait appele par etat actif, par eleve et PAR FRAME depuis
; State_GetStudentStateMask (via Student_EnsureBarsBitmap sur les ~24 tables) :
; ~20 comparaisons de tableau a chaque resolution de type d'etat.
; L'index est reconstruit paresseusement des que le nombre de definitions change
; (elles ne sont qu'ajoutees au chargement ou remises a zero par State_Init).
Global $g_mStateDefinitionIndex[]
Global $g_iStateDefinitionIndexCount = -1

; Cles de Map en CHAINE, jamais en entier : AutoIt rejette un indice de Map
; negatif ou superieur a 2^31 ("Variable subscript badly formatted"), et ces
; fonctions sont appelees avec des identifiants non validees (-1 possible).
Func State_RebuildDefinitionIndex()
    Local $mIndex[]
    For $i = 0 To UBound($g_aStateDefinitions) - 1
        $mIndex[String(Int($g_aStateDefinitions[$i][$STATE_DEF_ID]))] = $i
    Next
    $g_mStateDefinitionIndex = $mIndex
    $g_iStateDefinitionIndexCount = UBound($g_aStateDefinitions)
EndFunc

Func State_FindDefinitionIndex($iEtatId)
    If $g_iStateDefinitionIndexCount <> UBound($g_aStateDefinitions) Then
        State_RebuildDefinitionIndex()
    EndIf

    Local $sKey = String(Int($iEtatId))
    If Not MapExists($g_mStateDefinitionIndex, $sKey) Then
        Return -1
    EndIf
    Return $g_mStateDefinitionIndex[$sKey]
EndFunc

Func State_GetDefinitionType($iEtatId)
    Local $iIndex = State_FindDefinitionIndex($iEtatId)
    If $iIndex < 0 Then
        Return 0
    EndIf
    Return Int($g_aStateDefinitions[$iIndex][$STATE_DEF_TYPE])
EndFunc

Func State_GetDefinitionLogicMode($iEtatId)
    Local $iIndex = State_FindDefinitionIndex($iEtatId)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Return String($g_aStateDefinitions[$iIndex][$STATE_DEF_LOGIC_MODE])
EndFunc

Func State_GetDefinitionLogicKey($iEtatId)
    Local $iIndex = State_FindDefinitionIndex($iEtatId)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Return String($g_aStateDefinitions[$iIndex][$STATE_DEF_LOGIC_KEY])
EndFunc

Func State_GetDefinitionName($iEtatId)
    Local $iIndex = State_FindDefinitionIndex($iEtatId)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Return String($g_aStateDefinitions[$iIndex][$STATE_DEF_NAME])
EndFunc

Func State_GetDefinitionDesc($iEtatId)
    Local $iIndex = State_FindDefinitionIndex($iEtatId)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Return String($g_aStateDefinitions[$iIndex][$STATE_DEF_DESC])
EndFunc

; Joue le feedback d'application d'un etat sur un eleve (cf. en-tete).
; Silencieux hors scene ecole, sur un eleve absent (retard, exclusion, toilettes)
; ou battu : son sprite n'est alors pas a l'ecran.
; $bNewState : l'etat vient d'etre POSE (et non simplement rafraichi sur un eleve
; qui le portait deja). L'original ne fait pas la difference : il n'est plus lu.
Func State_NotifyStateApplied($iStudentId, $iEtatId, $bNewState = False)
    If $g_bStateFeedbackSuppressed Then
        Return
    EndIf
    If Int($g_tScene[$SCENE_ACTIVE_TYPE]) <> $SCENE_TYPE_SCHOOL Then
        Return
    EndIf
    If Not State_IsStudentActive($iStudentId) Then
        Return
    EndIf

    Local $sStateName = State_GetDefinitionName($iEtatId)
    If $sStateName = "" Then
        Return
    EndIf

    ; L_AddState de l'original (issue #1137) : le nom de l'etat au-dessus de
    ; l'eleve, la figure propre a l'etat (chouchou, boude, enerve...), puis buff
    ; pour un etat positif, debuff02 sinon. Le visage triste de l'enerve, lui,
    ; tient tant que l'etat tient et vient de $STATE_VFX_TABLE.
    GameFeedback_PlayStateAdded($iStudentId, $iEtatId, $sStateName, (State_GetDefinitionType($iEtatId) > 0))
EndFunc

Func State_GetEffectsForTiming($iEtatId, $sTiming)
    Local $aResult[0][$STATE_EFFECT_MAX]
    Local $iCount = 0
    $sTiming = StringLower($sTiming)

    For $i = 0 To UBound($g_aStateEffects) - 1
        If $g_aStateEffects[$i][$STATE_EFFECT_ETAT_ID] <> $iEtatId Then
            ContinueLoop
        EndIf
        If $g_aStateEffects[$i][$STATE_EFFECT_TIMING] <> $sTiming Then
            ContinueLoop
        EndIf

        ReDim $aResult[$iCount + 1][$STATE_EFFECT_MAX]
        For $j = 0 To $STATE_EFFECT_MAX - 1
            $aResult[$iCount][$j] = $g_aStateEffects[$i][$j]
        Next
        $iCount += 1
    Next

    Return $aResult
EndFunc

Func State_GetDefaultDuration($iEtatId)
    Local $iDuration = $STATE_DURATION_INFINITE
    For $i = 0 To UBound($g_aStateEffects) - 1
        If $g_aStateEffects[$i][$STATE_EFFECT_ETAT_ID] <> $iEtatId Then
            ContinueLoop
        EndIf
        Local $iEffectDuration = $g_aStateEffects[$i][$STATE_EFFECT_DURATION]
        If $iEffectDuration > $iDuration Then
            $iDuration = $iEffectDuration
            ExitLoop
        EndIf
    Next
    Return $iDuration
EndFunc

Func State_AddActiveState($iStudentId, $iEtatId, $iSourceId = -1, $iDurationOverride = -2, $iStacks = 1, $sFlags = "")
    ; Le Très sérieux ne rit jamais : Mort de rire ne lui est pas pose (St,
    ; methode 4869 ; issue #1214), d'ou que vienne l'etat.
    If Int($iEtatId) = $STATE_ETAT_ID_LAUGHING And $iStudentId >= 0 And $iStudentId < UBound($g_aStudents) Then
        If Int($g_aStudents[$iStudentId][$STUDENT_CHARACTER_ID]) = $STATE_CHARACTER_VERY_SERIOUS Then Return
    EndIf

    ; Les trois etats de la bombe (US #868) ne cohabitent jamais : poser l'un
    ; retire les deux autres, que ce soit le chapelet qui descende d'un cran
    ; (State_AdvanceBombChain) ou une bombe relancee sur un eleve deja mine, qui
    ; repart alors de « Bombe 3 » au lieu de lui couter 2 points de vie par tour.
    ;
    ; Et ils sont poses SANS DUREE : le compte a rebours de la bombe est le
    ; chapelet lui-meme (trois ticks, un par etat), pas le decompte de fin de
    ; tour, qui tombe avant le tick du meme tour et couperait le dernier
    ; (cf. State_AdvanceBombChain). Vaut aussi pour la pose initiale, qui vient
    ; du pipeline de skills et prendrait sinon la duree par defaut de l'etat.
    If State_IsBombEtat($iEtatId) Then
        State_ClearOtherBombStates($iStudentId, $iEtatId)
        $iDurationOverride = $STATE_DURATION_INFINITE
    EndIf

    ; Endormi, KO, Travail personnel, Exercice : la main levee retombe, comme si
    ; on avait repondu (issue #1215).
    RaiseHand_OnStudentStateAdded($iStudentId, $iEtatId)

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] = $iStudentId And $g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID] = $iEtatId Then
            $g_aStudentActiveStates[$i][$STATE_ACTIVE_STACKS] += $iStacks
            Local $iNewDuration = $iDurationOverride
            If $iDurationOverride = -2 Then
                $iNewDuration = State_GetDefaultDuration($iEtatId)
            EndIf
            Local $iCurrentDuration = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING])
            If Not State_IsInfiniteDuration($iCurrentDuration) And $iNewDuration > $iCurrentDuration Then
                $g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING] = $iNewDuration
            EndIf
            Student_InvalidateStatusVisuals($iStudentId)
            State_NotifyStateApplied($iStudentId, $iEtatId)
            Return
        EndIf
    Next

    Local $iCount = UBound($g_aStudentActiveStates)
    ReDim $g_aStudentActiveStates[$iCount + 1][$STATE_ACTIVE_MAX]
    $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_STUDENT_ID] = $iStudentId
    $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_ETAT_ID] = $iEtatId
    $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_SOURCE_ID] = $iSourceId
    If $iDurationOverride = -2 Then
        $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_REMAINING] = State_GetDefaultDuration($iEtatId)
    Else
        $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_REMAINING] = $iDurationOverride
    EndIf
    $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_STACKS] = $iStacks
    $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_FLAGS] = String($sFlags)
    $g_aStudentActiveStates[$iCount][$STATE_ACTIVE_AGE] = 0
    ; Endormi, KO, Travail personnel : l'eleve perd les etats qu'ils font taire
    ; (issue #1217). Seulement a une nouvelle pose, comme dans l'original.
    StateLinks_OnEtatPosed($iStudentId, $iEtatId)
    Student_InvalidateStatusVisuals($iStudentId)
    State_NotifyStateApplied($iStudentId, $iEtatId, True)
EndFunc

Func State_FindTeacherActiveStateIndex($iEtatId)
    For $i = 0 To UBound($g_aTeacherActiveStates) - 1
        If Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) = Int($iEtatId) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func State_AddTeacherActiveState($iEtatId, $iSourceId = -1, $iDurationOverride = -2, $iStacks = 1, $sFlags = "")
    Local $iIndex = State_FindTeacherActiveStateIndex($iEtatId)
    If $iIndex >= 0 Then
        $g_aTeacherActiveStates[$iIndex][$STATE_ACTIVE_STACKS] += $iStacks
        Local $iNewDuration = $iDurationOverride
        If $iDurationOverride = -2 Then
            $iNewDuration = State_GetDefaultDuration($iEtatId)
        EndIf
        Local $iCurrentDuration = Int($g_aTeacherActiveStates[$iIndex][$STATE_ACTIVE_REMAINING])
        If Not State_IsInfiniteDuration($iCurrentDuration) And $iNewDuration > $iCurrentDuration Then
            $g_aTeacherActiveStates[$iIndex][$STATE_ACTIVE_REMAINING] = $iNewDuration
        EndIf
        Return
    EndIf

    Local $iCount = UBound($g_aTeacherActiveStates)
    ReDim $g_aTeacherActiveStates[$iCount + 1][$STATE_ACTIVE_MAX]
    $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_STUDENT_ID] = -1
    $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_ETAT_ID] = $iEtatId
    $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_SOURCE_ID] = $iSourceId
    If $iDurationOverride = -2 Then
        $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_REMAINING] = State_GetDefaultDuration($iEtatId)
    Else
        $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_REMAINING] = $iDurationOverride
    EndIf
    $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_STACKS] = $iStacks
    $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_FLAGS] = String($sFlags)
    $g_aTeacherActiveStates[$iCount][$STATE_ACTIVE_AGE] = 0
EndFunc

Func State_RemoveTeacherActiveState($iEtatId)
    Local $iWrite = 0
    Local $bChanged = False

    For $i = 0 To UBound($g_aTeacherActiveStates) - 1
        If Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) = Int($iEtatId) Then
            $bChanged = True
            ContinueLoop
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To $STATE_ACTIVE_MAX - 1
                $g_aTeacherActiveStates[$iWrite][$j] = $g_aTeacherActiveStates[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aTeacherActiveStates[$iWrite][$STATE_ACTIVE_MAX]
    Return $bChanged
EndFunc

; Note un etat retire, et sa source, pour State_DispatchRemovedEtats.
Func State_NoteRemovedEtat(ByRef $aRemoved, $iRow)
    Local $iCount = UBound($aRemoved)
    ReDim $aRemoved[$iCount + 1][2]
    $aRemoved[$iCount][0] = Int($g_aStudentActiveStates[$iRow][$STATE_ACTIVE_ETAT_ID])
    $aRemoved[$iCount][1] = Int($g_aStudentActiveStates[$iRow][$STATE_ACTIVE_SOURCE_ID])
EndFunc

; Suites des retraits (issue #1217, StateLinks.au3) : appele une fois la table des
; etats reecrite, puisqu'une suite peut retirer d'autres etats. $bCleanup : le
; retrait vient d'un nettoyage qui touche les critiques.
Func State_DispatchRemovedEtats($iStudentId, ByRef $aRemoved, $bCleanup)
    For $i = 0 To UBound($aRemoved) - 1
        StateLinks_OnEtatRemoved($iStudentId, $aRemoved[$i][0], $aRemoved[$i][1], $bCleanup)
    Next
EndFunc

Func State_RemoveActiveState($iStudentId, $iEtatId)
    Local $iWrite = 0
    Local $bChanged = False
    Local $aRemoved[0][2]

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] = $iStudentId And $g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID] = $iEtatId Then
            $bChanged = True
            State_NoteRemovedEtat($aRemoved, $i)
            ContinueLoop
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To $STATE_ACTIVE_MAX - 1
                $g_aStudentActiveStates[$iWrite][$j] = $g_aStudentActiveStates[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentActiveStates[$iWrite][$STATE_ACTIVE_MAX]
    If $bChanged Then
        Student_InvalidateStatusVisuals($iStudentId)
        ; Etat "Invisible" (id 9, issue #658) leve : fumee de reapparition.
        If $iEtatId = 9 Then
            Student_SpawnReappearSmoke($iStudentId)
        EndIf
        State_DispatchRemovedEtats($iStudentId, $aRemoved, False)
    EndIf
    Return $bChanged
EndFunc

; Tous les etats de l'eleve (defaite). $bLinked = False : remise a zero de la
; classe (nouveau cours), sans suite pour les autres eleves -- ils sont remis a
; zero eux aussi, un coeur brise pose en route survivrait sinon au changement.
Func State_RemoveAllStudentStates($iStudentId, $bLinked = True)
    Local $iWrite = 0
    Local $bChanged = False
    Local $aRemoved[0][2]

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] = $iStudentId Then
            $bChanged = True
            If $bLinked Then State_NoteRemovedEtat($aRemoved, $i)
            ContinueLoop
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To $STATE_ACTIVE_MAX - 1
                $g_aStudentActiveStates[$iWrite][$j] = $g_aStudentActiveStates[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentActiveStates[$iWrite][$STATE_ACTIVE_MAX]
    If $bChanged Then
        Student_InvalidateStatusVisuals($iStudentId)
        State_DispatchRemovedEtats($iStudentId, $aRemoved, True)
    EndIf
    Return $bChanged
EndFunc

; $iKeepPositive : retire les etats negatifs et critiques (un nettoyage qui touche
; les critiques, issue #1217), sinon les positifs. $bLinked = False : sans suite
; pour les autres eleves (cloche de fin de cours, toute la classe est nettoyee).
Func State_RemoveStatesByPredicate($iStudentId, $iKeepPositive, $bLinked = True)
    Local $iWrite = 0
    Local $bChanged = False
    Local $bInvisibilityEnded = False
    Local $aRemoved[0][2]

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $bKeep = True
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] = $iStudentId Then
            Local $iType = State_GetDefinitionType($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
            If $iKeepPositive Then
                $bKeep = ($iType > 0)
            Else
                $bKeep = ($iType <= 0)
            EndIf
            If Not $bKeep Then
                $bChanged = True
                If $bLinked Then State_NoteRemovedEtat($aRemoved, $i)
                ; Etat "Invisible" (id 9, issue #658) leve : fumee de reapparition.
                If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) = 9 Then
                    $bInvisibilityEnded = True
                EndIf
                ContinueLoop
            EndIf
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To $STATE_ACTIVE_MAX - 1
                $g_aStudentActiveStates[$iWrite][$j] = $g_aStudentActiveStates[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentActiveStates[$iWrite][$STATE_ACTIVE_MAX]
    If $bChanged Then
        Student_InvalidateStatusVisuals($iStudentId)
        If $bInvisibilityEnded Then
            Student_SpawnReappearSmoke($iStudentId)
        EndIf
        State_DispatchRemovedEtats($iStudentId, $aRemoved, ($iKeepPositive <> 0))
    EndIf
    Return $bChanged
EndFunc

Func State_RemoveNegativeAndCriticalStates($iStudentId, $bLinked = True)
    Return State_RemoveStatesByPredicate($iStudentId, True, $bLinked)
EndFunc

; Retrait direct des etats critiques (Electrochoc) : un Amoureux retire ainsi
; coupe seulement le lien, l'amoureux n'a pas le coeur brise (issue #1217).
Func State_RemoveCriticalStates($iStudentId)
    Local $iWrite = 0
    Local $bChanged = False
    Local $aRemoved[0][2]

    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] = $iStudentId And _
                State_GetDefinitionType($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) < 0 Then
            $bChanged = True
            State_NoteRemovedEtat($aRemoved, $i)
            ContinueLoop
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To $STATE_ACTIVE_MAX - 1
                $g_aStudentActiveStates[$iWrite][$j] = $g_aStudentActiveStates[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentActiveStates[$iWrite][$STATE_ACTIVE_MAX]
    If $bChanged Then
        Student_InvalidateStatusVisuals($iStudentId)
        State_DispatchRemovedEtats($iStudentId, $aRemoved, False)
    EndIf
    Return $bChanged
EndFunc

; « Perd un etat negatif » (St, methodes 4861 et 4863 ; issue #1212) : retire
; les $iCount etats NEGATIFS les plus recents de l'eleve, jamais un critique ni
; un positif. Chaque retrait est un retrait direct (Discute libere ses
; interlocuteurs). L'initiative de l'eleve repart a 20 a chaque appel, meme
; quand il n'avait rien a perdre. Rend True si un etat au moins est tombe.
Func State_RemoveRecentNegativeStates($iStudentId, $iCount = 1)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return False
    EndIf

    $g_aStudents[$iStudentId][$STUDENT_INITIATIVE] = $STR_INITIATIVE_START
    Local $bRemoved = False
    While $iCount > 0
        ; Etats relus a chaque tour : un retrait peut en entrainer d'autres.
        Local $aEtats = State_GetStudentEtatsInOrder($iStudentId)
        Local $aTypes[UBound($aEtats)]
        For $i = 0 To UBound($aEtats) - 1
            $aTypes[$i] = State_GetDefinitionType($aEtats[$i])
        Next
        Local $iPick = StateCleanRules_PickRecentNegative($aTypes)
        If $iPick < 0 Then ExitLoop
        State_RemoveActiveState($iStudentId, $aEtats[$iPick])
        $bRemoved = True
        $iCount -= 1
    WEnd
    Return $bRemoved
EndFunc

Func State_GetStudentStateMask($iStudentId)
    ; Memo par eleve, refait avec l'index de presence (cf. en-tete).
    State_EnsureStudentEtatIndex()
    Local $iStudent = Int($iStudentId)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudentStateMaskByStudent) Then
        Return 0
    EndIf
    Return $g_aStudentStateMaskByStudent[$iStudent]
EndFunc

Func State_BuildStudentStateKey($iStudentId)
    Local $sKey = ""
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudentId Then
            ContinueLoop
        EndIf
        If $sKey <> "" Then
            $sKey &= "|"
        EndIf
        $sKey &= Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) & ":" & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING]) & ":" & _
                Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STACKS])
    Next
    Return $sKey
EndFunc

Func State_BuildStudentEntity($iStudentId)
    Local $tEntity[$STATE_ENTITY_MAX]
    $tEntity[$STATE_ENTITY_ID] = $iStudentId
    $tEntity[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_STUDENT
    $tEntity[$STATE_ENTITY_NAME] = $g_aStudents[$iStudentId][$STUDENT_NAME]
    $tEntity[$STATE_ENTITY_LIFE] = $g_aStudents[$iStudentId][$STUDENT_HP]
    $tEntity[$STATE_ENTITY_BOREDOM] = $g_aStudents[$iStudentId][$STUDENT_BOREDOM]
    $tEntity[$STATE_ENTITY_SELF_CONTROL] = 0
    $tEntity[$STATE_ENTITY_GRADE] = $g_aStudents[$iStudentId][$STUDENT_GRADE]
    $tEntity[$STATE_ENTITY_FLAGS] = ""
    Return $tEntity
EndFunc

Func State_CommitStudentEntity(ByRef $tEntity)
    Local $iStudentId = Int($tEntity[$STATE_ENTITY_ID])
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $bChanged = False
    Local $iHpDelta = Int($tEntity[$STATE_ENTITY_LIFE]) - Int($g_aStudents[$iStudentId][$STUDENT_HP])
    Local $iBoredomDelta = Int($tEntity[$STATE_ENTITY_BOREDOM]) - Int($g_aStudents[$iStudentId][$STUDENT_BOREDOM])
    Local $fGrade = Number($tEntity[$STATE_ENTITY_GRADE])

    If $iHpDelta <> 0 Then
        Student_ApplyHpDelta($iStudentId, $iHpDelta)
        $bChanged = True
    EndIf
    If $iBoredomDelta <> 0 And Int($g_aStudents[$iStudentId][$STUDENT_HP]) > 0 Then
        Student_ApplyBoredomDelta($iStudentId, $iBoredomDelta)
        $bChanged = True
    EndIf

    If Number($g_aStudents[$iStudentId][$STUDENT_GRADE]) <> $fGrade Then
        $g_aStudents[$iStudentId][$STUDENT_GRADE] = $fGrade
        $bChanged = True
    EndIf

    If $bChanged Then
        Student_InvalidateStatusVisuals($iStudentId)
    EndIf
EndFunc

Func State_BuildTeacherEntity()
    Local $tEntity[$STATE_ENTITY_MAX]
    $tEntity[$STATE_ENTITY_ID] = -1
    $tEntity[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_TEACHER
    $tEntity[$STATE_ENTITY_NAME] = "Teacher"
    ; V1: map self_control to the current teacher HP resource until a dedicated teacher entity exists.
    $tEntity[$STATE_ENTITY_LIFE] = $g_tScene[$SCENE_PROF_HP]
    $tEntity[$STATE_ENTITY_BOREDOM] = 0
    $tEntity[$STATE_ENTITY_SELF_CONTROL] = $g_tScene[$SCENE_PROF_HP]
    $tEntity[$STATE_ENTITY_GRADE] = 0
    $tEntity[$STATE_ENTITY_FLAGS] = ""
    Return $tEntity
EndFunc

Func State_WriteTeacherEntity(ByRef $tEntity)
    Local $iTargetHp = Int($tEntity[$STATE_ENTITY_SELF_CONTROL])
    If $iTargetHp < 0 Then
        $iTargetHp = 0
    ElseIf $iTargetHp > $g_tScene[$SCENE_PROF_HP_MAX] Then
        $iTargetHp = $g_tScene[$SCENE_PROF_HP_MAX]
    EndIf

    Local $iDelta = $iTargetHp - Int($g_tScene[$SCENE_PROF_HP])
    If $iDelta <> 0 Then
        ; Point de passage unique des effets d'etats sur James : les etats
        ; negatifs qui le grignotent (type Supplice vaudou) viennent tous d'un
        ; eleve, d'ou le SFX de coup en cas de perte (issue #896).
        Scene_AdjustProfHp($iDelta, False, True)
    EndIf
EndFunc

Func State_ContextHasFlag(ByRef $tContext, $sFlag)
    If Not IsArray($tContext) Then
        Return False
    EndIf
    Return (StringInStr(String($tContext[$STATE_CONTEXT_FLAGS]), "|" & $sFlag & "|") > 0)
EndFunc

Func State_ResolveStatIndex($sStat)
    Switch StringLower($sStat)
        Case "life"
            Return $STATE_ENTITY_LIFE
        Case "boredom"
            Return $STATE_ENTITY_BOREDOM
        Case "self_control"
            Return $STATE_ENTITY_SELF_CONTROL
        Case "grade"
            Return $STATE_ENTITY_GRADE
    EndSwitch
    Return -1
EndFunc

Func State_ApplyStatOperator(ByRef $tEntity, $iStatIndex, $sOperator, $vValue)
    Switch StringLower($sOperator)
        Case "add"
            $tEntity[$iStatIndex] = Number($tEntity[$iStatIndex]) + Number($vValue)
        Case "sub"
            $tEntity[$iStatIndex] = Number($tEntity[$iStatIndex]) - Number($vValue)
        Case "set"
            $tEntity[$iStatIndex] = Number($vValue)
        Case "mul"
            $tEntity[$iStatIndex] = Number($tEntity[$iStatIndex]) * Number($vValue)
        Case "invert"
            $tEntity[$iStatIndex] = -Number($tEntity[$iStatIndex])
    EndSwitch
EndFunc

; Sonde de presence d'une table, passee par son nom aux balayages de
; ClassNeighborhood.au3 : c'est elle qui distingue une allee (aucune table, on
; l'enjambe) d'une table, occupee ou non.
Func State_CellHasTable($iRow, $iCol)
    Return (Scene_FindTableIndex($iRow, $iCol) >= 0)
EndFunc

; Les eleves des 8 tables autour, diagonales comprises et ALLEES ENJAMBEES (US
; #962, cf. ClassNeighborhood.au3 pour la carte).
;
; Les cellules voisines sont calculees d'abord, puis confrontees aux eleves :
; une table voisine peut tres bien etre vide, elle ne rend alors personne. ON NE
; VA PAS PLUS LOIN -- au-dela de la premiere table de chaque cote, rien.
;
; L'activite des eleves rendus n'est PAS filtree ici (retard, exclusion,
; toilettes, deja battu) : c'est l'appelant qui la verifie. Un retardataire pas
; encore assis n'a pas de place a lui, mais il n'est pas actif non plus.
Func State_GetNeighborStudentIndices($iStudentId)
    Local $aNeighbors[0]
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return $aNeighbors
    EndIf

    Local $aCells[0][$NEIGHBORHOOD_CELL_MAX]
    Neighborhood_BuildNeighborCells(Int($g_aStudents[$iStudentId][$STUDENT_ROW]), Int($g_aStudents[$iStudentId][$STUDENT_COL]), _
            $CLASSROOM_LAYOUT_ROWS, $CLASSROOM_LAYOUT_COLS, "State_CellHasTable", $aCells)
    If UBound($aCells) = 0 Then
        Return $aNeighbors
    EndIf

    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iStudentId Then
            ContinueLoop
        EndIf

        If Not Neighborhood_CellsContain($aCells, Int($g_aStudents[$i][$STUDENT_ROW]), Int($g_aStudents[$i][$STUDENT_COL])) Then
            ContinueLoop
        EndIf

        ReDim $aNeighbors[UBound($aNeighbors) + 1]
        $aNeighbors[UBound($aNeighbors) - 1] = $i
    Next

    Return $aNeighbors
EndFunc

; Les autres eleves a $iDist au plus de $iStudentId, en rangs et colonnes
; ORDINAUX (Solver, methode 4739) : une allee ou une rangee vide ne compte pas.
; L'eleve lui-meme n'y est jamais. Comme ci-dessus, l'activite n'est PAS filtree :
; c'est a l'appelant de le faire. Un eleve sans place (retardataire) n'y est pas.
Func State_GetStudentsWithinDistance($iStudentId, $iDist)
    Local $aStudents[0]
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return $aStudents
    EndIf

    Local $iRank = 0, $iCol = 0
    If Not State_GetStudentOrdinalPlace($iStudentId, $iRank, $iCol) Then
        Return $aStudents
    EndIf

    For $i = 0 To UBound($g_aStudents) - 1
        If $i = $iStudentId Then
            ContinueLoop
        EndIf
        Local $iOtherRank = 0, $iOtherCol = 0
        If Not State_GetStudentOrdinalPlace($i, $iOtherRank, $iOtherCol) Then
            ContinueLoop
        EndIf
        If Not Neighborhood_IsWithinOrdinalDistance($iRank, $iCol, $iOtherRank, $iOtherCol, $iDist) Then
            ContinueLoop
        EndIf
        ReDim $aStudents[UBound($aStudents) + 1]
        $aStudents[UBound($aStudents) - 1] = $i
    Next
    Return $aStudents
EndFunc

; Rang et colonne ordinaux de la place de l'eleve. False s'il n'est sur aucune
; table.
Func State_GetStudentOrdinalPlace($iStudentId, ByRef $iRank, ByRef $iCol)
    Local $iRow = Int($g_aStudents[$iStudentId][$STUDENT_ROW])
    Local $iColumn = Int($g_aStudents[$iStudentId][$STUDENT_COL])
    If Not State_CellHasTable($iRow, $iColumn) Then
        Return False
    EndIf
    $iRank = Neighborhood_OrdinalRow($iRow, $CLASSROOM_LAYOUT_ROWS, $CLASSROOM_LAYOUT_COLS, "State_CellHasTable")
    $iCol = Neighborhood_OrdinalCol($iColumn, $CLASSROOM_LAYOUT_ROWS, $CLASSROOM_LAYOUT_COLS, "State_CellHasTable")
    Return ($iRank >= 0 And $iCol >= 0)
EndFunc

Func State_ConditionMatches(ByRef $tSource, ByRef $tEffect, ByRef $tContext)
    Local $sCondition = String($tEffect[$STATE_EFFECT_CONDITION_KEY])
    If $sCondition = "" Then
        Return True
    EndIf

    Switch $sCondition
        Case "if_defeated_by_bomb"
            Return State_ContextHasFlag($tContext, "defeated_by_bomb")
        Case "if_active"
            ; L'ennui du tour (Boude, Dans la lune) ne touche qu'un eleve actif, main
            ; levee NON admise (St, methode 4803 ; issue #1217).
            If $tSource[$STATE_ENTITY_KIND] <> $STATE_ENTITY_KIND_STUDENT Then Return False
            Return StudentAttacks_IsActive(Int($tSource[$STATE_ENTITY_ID]), False)
    EndSwitch

    Return True
EndFunc

Func State_ApplyEffect(ByRef $tSource, ByRef $tTarget, ByRef $tEffect, ByRef $tContext)
    If Not State_ConditionMatches($tSource, $tEffect, $tContext) Then
        Return ""
    EndIf

    Switch $tEffect[$STATE_EFFECT_TYPE]
        Case "flag"
            If $tEffect[$STATE_EFFECT_STAT] = "remove_state" Then
                Return "remove_state"
            EndIf
            If $tTarget[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_STUDENT Then
                State_AddStudentRuntimeFlag(Int($tTarget[$STATE_ENTITY_ID]), $tEffect[$STATE_EFFECT_STAT])
            EndIf
            If StringInStr($tTarget[$STATE_ENTITY_FLAGS], "|" & $tEffect[$STATE_EFFECT_STAT] & "|") = 0 Then
                $tTarget[$STATE_ENTITY_FLAGS] &= "|" & $tEffect[$STATE_EFFECT_STAT] & "|"
            EndIf

        Case "trigger_bonus"
            If $tTarget[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_STUDENT And StringLower($tEffect[$STATE_EFFECT_STAT]) = "life" Then
                Local $sLifeOperator = $tEffect[$STATE_EFFECT_OPERATOR]
                Local $iLifeValue = Int(Number($tEffect[$STATE_EFFECT_VALUE]))
                State_ApplyLifeOperatorToStudentEntity($tTarget, $sLifeOperator, $iLifeValue)
                Return ""
            EndIf

            Local $iStatIndex = State_ResolveStatIndex($tEffect[$STATE_EFFECT_STAT])
            If $iStatIndex >= 0 Then
                Local $sOperator = $tEffect[$STATE_EFFECT_OPERATOR]
                Local $iValue = Int(Number($tEffect[$STATE_EFFECT_VALUE]))
                State_ApplyStatOperator($tTarget, $iStatIndex, $sOperator, $iValue)
            EndIf

        Case "stat_flat", "stat_mult", "periodic_stat", "redirect"
            If $tTarget[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_STUDENT And StringLower($tEffect[$STATE_EFFECT_STAT]) = "life" Then
                Local $sLifeOperator = $tEffect[$STATE_EFFECT_OPERATOR]
                Local $iLifeValue = Int(Number($tEffect[$STATE_EFFECT_VALUE]))
                ; REGLE GENERALE (#880) : un tick de tour qui RETIRE des points de vie
                ; ne tombe pas sur toute la classe dans la meme frame -- il part dans
                ; la file sequencee, un eleve toutes les $SEQUENCED_STEP_MS. C'est un
                ; coup ordinaire, tire quand il tombe (Student_TakeHit, issue #1213) :
                ; la file recoit la base brute. Un soin ('add') n'est pas concerne, et un
                ; effet PASSIF ('stat_flat', 'stat_mult', 'redirect') encore moins : il
                ; est lu a la volee et n'a rien a differer.
                If StringLower($tEffect[$STATE_EFFECT_TYPE]) = "periodic_stat" And StringLower($sLifeOperator) = "sub" Then
                    Skills_EnqueueSequencedLifeLoss(Int($tTarget[$STATE_ENTITY_ID]), $iLifeValue, _
                            Int($tEffect[$STATE_EFFECT_ETAT_ID]))
                    Return ""
                EndIf
                State_ApplyLifeOperatorToStudentEntity($tTarget, $sLifeOperator, $iLifeValue)
                Return ""
            EndIf

            Local $iStatIndex = State_ResolveStatIndex($tEffect[$STATE_EFFECT_STAT])
            If $iStatIndex >= 0 Then
                Local $sOperator = $tEffect[$STATE_EFFECT_OPERATOR]
                Local $iValue = Int(Number($tEffect[$STATE_EFFECT_VALUE]))
                State_ApplyStatOperator($tTarget, $iStatIndex, $sOperator, $iValue)
            EndIf
    EndSwitch

    Return ""
EndFunc

Func State_ApplyLifeOperatorToStudentEntity(ByRef $tEntity, $sOperator, $iValue)
    $sOperator = StringLower(String($sOperator))
    $iValue = Int($iValue)

    Switch $sOperator
        Case "sub"
            Local $iRemainingDamage = $iValue
            If $iRemainingDamage <= 0 Then
                Return
            EndIf

            Local $iBoredomDamage = Int($tEntity[$STATE_ENTITY_BOREDOM])
            If $iBoredomDamage > $iRemainingDamage Then
                $iBoredomDamage = $iRemainingDamage
            EndIf
            $tEntity[$STATE_ENTITY_BOREDOM] -= $iBoredomDamage
            $iRemainingDamage -= $iBoredomDamage

            If $iRemainingDamage > 0 Then
                $tEntity[$STATE_ENTITY_LIFE] -= $iRemainingDamage
                If $tEntity[$STATE_ENTITY_LIFE] < 0 Then
                    $tEntity[$STATE_ENTITY_LIFE] = 0
                EndIf
            EndIf

        Case "add"
            $tEntity[$STATE_ENTITY_LIFE] = Number($tEntity[$STATE_ENTITY_LIFE]) + $iValue

        Case "set"
            $tEntity[$STATE_ENTITY_LIFE] = $iValue
    EndSwitch
EndFunc

Func State_ApplyEffectToTarget(ByRef $tSource, $iTargetStudentId, ByRef $tEffect, ByRef $tContext)
    Local $tTarget = State_BuildStudentEntity($iTargetStudentId)
    Local $sResult = State_ApplyEffect($tSource, $tTarget, $tEffect, $tContext)
    State_CommitStudentEntity($tTarget)
    Return $sResult
EndFunc

Func State_ApplySimpleState(ByRef $tEntity, $iEtatId, $sTiming, ByRef $tContext)
    Local $aEffects = State_GetEffectsForTiming($iEtatId, $sTiming)

    For $i = 0 To UBound($aEffects) - 1
        Local $aEffect[$STATE_EFFECT_MAX]
        For $j = 0 To $STATE_EFFECT_MAX - 1
            $aEffect[$j] = $aEffects[$i][$j]
        Next

        Switch $aEffect[$STATE_EFFECT_TARGET]
            Case "self"
                Local $sResult = State_ApplyEffect($tEntity, $tEntity, $aEffect, $tContext)
                If $sResult = "remove_state" Then
                    If $tEntity[$STATE_ENTITY_KIND] = $STATE_ENTITY_KIND_TEACHER Then
                        State_RemoveTeacherActiveState($iEtatId)
                    Else
                        State_RemoveActiveState($tEntity[$STATE_ENTITY_ID], $iEtatId)
                    EndIf
                EndIf

            Case "teacher"
                Local $tTeacher = State_BuildTeacherEntity()
                State_ApplyEffect($tEntity, $tTeacher, $aEffect, $tContext)
                State_WriteTeacherEntity($tTeacher)

            Case "neighbors"
                Local $aNeighbors = State_GetNeighborStudentIndices($tEntity[$STATE_ENTITY_ID])
                If StringLower(String($aEffect[$STATE_EFFECT_EXTRA])) = "random_one" Then
                    Local $aEligible[0]
                    For $k = 0 To UBound($aNeighbors) - 1
                        If State_IsStudentActive($aNeighbors[$k]) Then
                            ReDim $aEligible[UBound($aEligible) + 1]
                            $aEligible[UBound($aEligible) - 1] = $aNeighbors[$k]
                        EndIf
                    Next
                    If UBound($aEligible) > 0 Then
                        Local $iPick = $aEligible[Random(0, UBound($aEligible) - 1, 1)]
                        State_ApplyEffectToTarget($tEntity, $iPick, $aEffect, $tContext)
                    EndIf
                Else
                    For $k = 0 To UBound($aNeighbors) - 1
                        State_ApplyEffectToTarget($tEntity, $aNeighbors[$k], $aEffect, $tContext)
                    Next
                EndIf
        EndSwitch
    Next
EndFunc


Func State_ShouldConsumeTiming($sTiming)
    Return (StringLeft(StringLower($sTiming), 5) = "next_")
EndFunc

Func State_ShouldConsumeStateTiming($iEtatId, $sTiming)
    If Not State_ShouldConsumeTiming($sTiming) Then
        Return False
    EndIf

    Local $aEffects = State_GetEffectsForTiming($iEtatId, $sTiming)
    Return (UBound($aEffects) > 0)
EndFunc

Func State_ProcessStudentTiming($iStudentId, $sTiming, ByRef $tContext)
    If $iStudentId < 0 Or $iStudentId >= UBound($g_aStudents) Then
        Return
    EndIf

    Local $tEntity = State_BuildStudentEntity($iStudentId)
    State_ProcessEntityTiming($tEntity, $sTiming, $tContext)
EndFunc

Func State_ProcessAllStudentsTiming($sTiming, ByRef $tContext)
    For $i = 0 To UBound($g_aStudents) - 1
        State_ProcessStudentTiming($i, $sTiming, $tContext)
    Next
EndFunc

Func State_ProcessTeacherTiming($sTiming, ByRef $tContext)
    Local $tEntity = State_BuildTeacherEntity()
    State_ProcessTeacherEntityTiming($tEntity, $sTiming, $tContext)
EndFunc

Func State_ProcessEntityTiming(ByRef $tEntity, $sTiming, ByRef $tContext)
    If UBound($g_aStudentActiveStates) = 0 Then
        Return
    EndIf

    Local $iStudentId = $tEntity[$STATE_ENTITY_ID]

    ; Instantane des etats a jouer, pris AVANT la passe (US #868). Un effet peut
    ; retirer des etats en cours de route : la bombe qui descend d'un cran
    ; (State_AdvanceBombChain), et surtout un eleve que le tick abat, dont TOUS
    ; les etats tombent d'un coup (State_RemoveAllStudentStates, appele par
    ; Student_HandleDefeat). Le tableau se raccourcit alors sous l'indice courant
    ; et un balayage par indice en sort. On note donc les etats une fois, puis on
    ; saute ceux qui ont disparu depuis.
    ;
    ; Un etat POSE pendant la passe n'est pas dans l'instantane : il ne joue pas
    ; le meme tour, ce qu'attendent le chapelet de la bombe comme les etats poses
    ; en fin de duree (« Coin » et « Reflechis un peu ! »).
    ;
    ; L'instantane est construit a l'envers puis relu a l'endroit : les etats
    ; gardent l'ordre de passage d'avant.
    Local $aEtatIds[0]
    For $i = UBound($g_aStudentActiveStates) - 1 To 0 Step -1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudentId Then
            ContinueLoop
        EndIf

        ReDim $aEtatIds[UBound($aEtatIds) + 1]
        $aEtatIds[UBound($aEtatIds) - 1] = $g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]
    Next

    For $i = 0 To UBound($aEtatIds) - 1
        Local $iEtatId = $aEtatIds[$i]
        ; Retire entre-temps par l'effet d'un autre etat de la meme passe.
        If State_FindActiveStateIndex($iStudentId, $iEtatId) < 0 Then
            ContinueLoop
        EndIf

        Local $sLogicMode = State_GetDefinitionLogicMode($iEtatId)
        If $sLogicMode = $STATE_LOGIC_SCRIPTED Then
            State_ApplyScriptedState($tEntity, $iEtatId, State_GetDefinitionLogicKey($iEtatId), $sTiming, $tContext)
        Else
            State_ApplySimpleState($tEntity, $iEtatId, $sTiming, $tContext)
        EndIf

        If State_ShouldConsumeStateTiming($iEtatId, $sTiming) Then
            State_RemoveActiveState($tEntity[$STATE_ENTITY_ID], $iEtatId)
        EndIf
    Next

    State_CommitStudentEntity($tEntity)
EndFunc

Func State_ProcessTeacherEntityTiming(ByRef $tEntity, $sTiming, ByRef $tContext)
    If UBound($g_aTeacherActiveStates) = 0 Then
        Return
    EndIf

    For $i = UBound($g_aTeacherActiveStates) - 1 To 0 Step -1
        Local $iEtatId = Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        Local $sLogicMode = State_GetDefinitionLogicMode($iEtatId)
        If $sLogicMode = $STATE_LOGIC_SCRIPTED Then
            State_ApplyScriptedState($tEntity, $iEtatId, State_GetDefinitionLogicKey($iEtatId), $sTiming, $tContext)
        Else
            State_ApplySimpleState($tEntity, $iEtatId, $sTiming, $tContext)
        EndIf

        If State_ShouldConsumeStateTiming($iEtatId, $sTiming) Then
            State_RemoveTeacherActiveState($iEtatId)
        EndIf
    Next

    State_WriteTeacherEntity($tEntity)
EndFunc

Func State_DecrementStudentDurations($iStudentId)
    Local $iWrite = 0
    Local $bChanged = False
    Local $aRemoved[0][2]

    ; Seules les durees en tours sont soldees ici. Le tirage de chute des etats,
    ; passif Crainte compris, est joue par StateTurn_ProcessTurn (issue #1196).
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        Local $bKeep = True
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] = $iStudentId Then
            If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING]) > 0 Then
                $g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING] -= 1
                If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_REMAINING]) <= 0 Then
                    $bKeep = False
                    $bChanged = True
                    State_NoteRemovedEtat($aRemoved, $i)
                    ; Etat "Invisible" (id 9, issue #658) expire : fumee de reapparition.
                    If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) = 9 Then
                        Student_SpawnReappearSmoke($iStudentId)
                    EndIf
                EndIf
            EndIf
        EndIf

        If Not $bKeep Then
            ContinueLoop
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To $STATE_ACTIVE_MAX - 1
                $g_aStudentActiveStates[$iWrite][$j] = $g_aStudentActiveStates[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aStudentActiveStates[$iWrite][$STATE_ACTIVE_MAX]
    If $bChanged Then
        Student_InvalidateStatusVisuals($iStudentId)
        State_DispatchRemovedEtats($iStudentId, $aRemoved, False)
    EndIf
EndFunc

Func State_DecrementTeacherDurations()
    Local $iWrite = 0

    For $i = 0 To UBound($g_aTeacherActiveStates) - 1
        Local $bKeep = True
        If Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_REMAINING]) > 0 Then
            $g_aTeacherActiveStates[$i][$STATE_ACTIVE_REMAINING] -= 1
            If Int($g_aTeacherActiveStates[$i][$STATE_ACTIVE_REMAINING]) <= 0 Then
                $bKeep = False
            EndIf
        EndIf

        If Not $bKeep Then
            ContinueLoop
        EndIf

        If $iWrite <> $i Then
            For $j = 0 To $STATE_ACTIVE_MAX - 1
                $g_aTeacherActiveStates[$iWrite][$j] = $g_aTeacherActiveStates[$i][$j]
            Next
        EndIf
        $iWrite += 1
    Next

    ReDim $g_aTeacherActiveStates[$iWrite][$STATE_ACTIVE_MAX]
EndFunc
