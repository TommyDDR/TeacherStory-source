#include-once
#include "SaveDb.au3"

; ============================================================================
; Deblocage progressif des assistants par points de confiscation (issue #367).
;
; Par defaut aucun assistant n'est disponible. Les paliers de la table
; `assistant_unlocks` debloquent des assistants au fur et a mesure que le total
; de points augmente :
;   - palier a roster_index >= 0 : debloque cet assistant precis (paliers fixes)
;   - palier a roster_index = -1 : tire au hasard UN assistant encore verrouille
;     parmi le pool aleatoire, et le fige definitivement en sauvegarde.
;
; Les points (gagnes en confisquant des objets, non implemente pour le moment)
; et la liste des assistants debloques sont persistes dans la table `teacher`
; (colonnes `points` et `unlocked_assistants`).
; ============================================================================

Global $g_iAssistantPoints = 0
Global $g_aAssistantUnlocked[0]
; Assistants debloques depuis le dernier AssistantUnlock_BeginUnlockBatch (debut
; de cours) : permet au bilan de fin de cours d'annoncer les nouveaux assistants.
Global $g_aAssistantNewlyUnlocked[0]

; Reinitialise l'etat runtime (nouvelle partie / avant chargement).
Func AssistantUnlock_ResetRuntime()
    $g_iAssistantPoints = 0
    ReDim $g_aAssistantUnlocked[0]
    ReDim $g_aAssistantNewlyUnlocked[0]
EndFunc

; Ouvre une nouvelle "fenetre" de suivi des deblocages : vide la liste des
; nouveaux assistants. Appele au debut de chaque cours pour que le bilan
; n'annonce que les paliers franchis pendant ce cours.
Func AssistantUnlock_BeginUnlockBatch()
    ReDim $g_aAssistantNewlyUnlocked[0]
EndFunc

; Renvoie une copie des roster_index debloques depuis le dernier
; AssistantUnlock_BeginUnlockBatch.
Func AssistantUnlock_GetNewlyUnlocked()
    Local $aResult[UBound($g_aAssistantNewlyUnlocked)]
    For $i = 0 To UBound($g_aAssistantNewlyUnlocked) - 1
        $aResult[$i] = Int($g_aAssistantNewlyUnlocked[$i])
    Next
    Return $aResult
EndFunc

Func AssistantUnlock_GetPoints()
    Return Int($g_iAssistantPoints)
EndFunc

; Definit le total de points puis reevalue les paliers atteints. Les
; deblocages deja acquis ne sont jamais repris (figes definitivement).
Func AssistantUnlock_SetPoints($iPoints)
    $g_iAssistantPoints = Int($iPoints)
    If $g_iAssistantPoints < 0 Then
        $g_iAssistantPoints = 0
    EndIf
    AssistantUnlock_Evaluate()
EndFunc

; Ajoute (ou retire si negatif) des points puis reevalue. Point d'entree pour
; la future confiscation d'objets.
Func AssistantUnlock_AddPoints($iDelta)
    AssistantUnlock_SetPoints($g_iAssistantPoints + Int($iDelta))
EndFunc

; Touche de debug (Shift + Numpad +/-) : ajuste les points et affiche un retour
; visuel avec le total courant et le nombre d'assistants debloques.
Func AssistantUnlock_DebugAddPoints($iDelta)
    Local $iBefore = AssistantUnlock_GetUnlockedCount()
    AssistantUnlock_AddPoints($iDelta)
    Local $iAfter = AssistantUnlock_GetUnlockedCount()
    Teacher_ShowFloatingText("Points : " & AssistantUnlock_GetPoints() & " (" & $iAfter & " assistant(s))", $COLOR_FLOAT_BLUE)
    If $iAfter > $iBefore Then
        Render_InvalidateAllCaches()
    EndIf
EndFunc

Func AssistantUnlock_IsUnlocked($iRoster)
    For $i = 0 To UBound($g_aAssistantUnlocked) - 1
        If Int($g_aAssistantUnlocked[$i]) = Int($iRoster) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func AssistantUnlock_GetUnlockedCount()
    Return UBound($g_aAssistantUnlocked)
EndFunc

; Renvoie une copie de la liste des roster_index debloques (pour le tirage des
; offres en inter-cours).
Func AssistantUnlock_GetUnlockedRoster()
    Local $aResult[UBound($g_aAssistantUnlocked)]
    For $i = 0 To UBound($g_aAssistantUnlocked) - 1
        $aResult[$i] = Int($g_aAssistantUnlocked[$i])
    Next
    Return $aResult
EndFunc

; Charge la liste depuis une chaine persistee (CSV de roster_index).
Func AssistantUnlock_DeserializeUnlocked($sValue)
    Save_ParseFlexibleIntList($sValue, $g_aAssistantUnlocked, -1)
EndFunc

Func AssistantUnlock_SerializeUnlocked()
    Return Save_JoinIntList($g_aAssistantUnlocked)
EndFunc

; Ajoute un roster a la liste debloquee (sans doublon).
Func _AssistantUnlock_MarkUnlocked($iRoster)
    If AssistantUnlock_IsUnlocked($iRoster) Then
        Return
    EndIf
    Local $iCount = UBound($g_aAssistantUnlocked)
    ReDim $g_aAssistantUnlocked[$iCount + 1]
    $g_aAssistantUnlocked[$iCount] = Int($iRoster)

    ; Trace ce deblocage dans la fenetre courante (annonce au bilan de cours).
    Local $iNewCount = UBound($g_aAssistantNewlyUnlocked)
    ReDim $g_aAssistantNewlyUnlocked[$iNewCount + 1]
    $g_aAssistantNewlyUnlocked[$iNewCount] = Int($iRoster)
EndFunc

; Construit le pool des assistants encore verrouilles eligibles au tirage
; aleatoire : tout le roster connu (table `assistants`) prive des roster fixes
; explicitement listes dans `assistant_unlocks` et des deja debloques.
Func _AssistantUnlock_BuildRandomPool(ByRef $aFixedRosters)
    Local $aPool[0]
    If $g_hSaveDb = 0 Then
        Return $aPool
    EndIf

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT roster_index FROM assistants ORDER BY roster_index", $hQuery) <> $SQLITE_OK Then
        Return $aPool
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        Local $iRoster = Int(Number($aRow[0]))
        If AssistantUnlock_IsUnlocked($iRoster) Then
            ContinueLoop
        EndIf
        ; Exclut les assistants reserves a un palier fixe.
        Local $bFixed = False
        For $f = 0 To UBound($aFixedRosters) - 1
            If Int($aFixedRosters[$f]) = $iRoster Then
                $bFixed = True
                ExitLoop
            EndIf
        Next
        If $bFixed Then
            ContinueLoop
        EndIf
        ReDim $aPool[$iCount + 1]
        $aPool[$iCount] = $iRoster
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
    Return $aPool
EndFunc

; Liste les roster_index reserves a un palier fixe (roster_index >= 0).
Func _AssistantUnlock_BuildFixedRosters()
    Local $aFixed[0]
    If $g_hSaveDb = 0 Then
        Return $aFixed
    EndIf

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT DISTINCT roster_index FROM assistant_unlocks WHERE roster_index >= 0", $hQuery) <> $SQLITE_OK Then
        Return $aFixed
    EndIf

    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aFixed[$iCount + 1]
        $aFixed[$iCount] = Int(Number($aRow[0]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
    Return $aFixed
EndFunc

; Reevalue tous les paliers atteints par le total de points courant et debloque
; les assistants manquants. Tire et fige les paliers aleatoires.
Func AssistantUnlock_Evaluate()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $aFixedRosters = _AssistantUnlock_BuildFixedRosters()

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT threshold, roster_index FROM assistant_unlocks WHERE threshold <= " & Int($g_iAssistantPoints) & " ORDER BY threshold ASC, roster_index ASC", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    ; On collecte d'abord les paliers atteints pour les traiter dans l'ordre :
    ; les fixes d'abord, puis les aleatoires (qui consomment le pool restant).
    Local $aThresholds[0][2]
    Local $aRow
    Local $iCount = 0
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aThresholds[$iCount + 1][2]
        $aThresholds[$iCount][0] = Int(Number($aRow[0]))
        $aThresholds[$iCount][1] = Int(Number($aRow[1]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    ; Passe 1 : paliers fixes.
    For $i = 0 To $iCount - 1
        If $aThresholds[$i][1] >= 0 Then
            _AssistantUnlock_MarkUnlocked($aThresholds[$i][1])
        EndIf
    Next

    ; Passe 2 : paliers aleatoires. Chaque palier non encore "honore" tire un
    ; assistant verrouille restant. Le nombre d'aleatoires deja debloques sert
    ; de compteur pour savoir combien de paliers aleatoires restent a honorer.
    Local $iRandomThresholdsReached = 0
    For $i = 0 To $iCount - 1
        If $aThresholds[$i][1] < 0 Then
            $iRandomThresholdsReached += 1
        EndIf
    Next

    ; Combien d'assistants "aleatoires" sont deja figes ? = total debloques moins
    ; ceux qui correspondent a un palier fixe.
    Local $iRandomAlreadyUnlocked = 0
    For $u = 0 To UBound($g_aAssistantUnlocked) - 1
        Local $bIsFixed = False
        For $f = 0 To UBound($aFixedRosters) - 1
            If Int($aFixedRosters[$f]) = Int($g_aAssistantUnlocked[$u]) Then
                $bIsFixed = True
                ExitLoop
            EndIf
        Next
        If Not $bIsFixed Then
            $iRandomAlreadyUnlocked += 1
        EndIf
    Next

    Local $iRandomToDraw = $iRandomThresholdsReached - $iRandomAlreadyUnlocked
    For $d = 1 To $iRandomToDraw
        Local $aPool = _AssistantUnlock_BuildRandomPool($aFixedRosters)
        If UBound($aPool) = 0 Then
            ExitLoop
        EndIf
        Local $iPick = $aPool[Random(0, UBound($aPool) - 1, 1)]
        _AssistantUnlock_MarkUnlocked($iPick)
    Next
EndFunc

; Renvoie le palier de points qui borne l'avancement courant, par reference :
;   - $iPrev : plus grand seuil deja atteint (<= points), 0 si aucun.
;   - $iNext : plus petit seuil non encore atteint (> points), 0 si tout est
;     debloque (plus de palier au-dela).
Func _AssistantUnlock_GetSurroundingThresholds(ByRef $iPrev, ByRef $iNext)
    $iPrev = 0
    $iNext = 0
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT DISTINCT threshold FROM assistant_unlocks ORDER BY threshold ASC", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    Local $aRow
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        Local $iThreshold = Int(Number($aRow[0]))
        If $iThreshold <= $g_iAssistantPoints Then
            $iPrev = $iThreshold
        ElseIf $iNext = 0 Then
            $iNext = $iThreshold
        EndIf
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

; Avancement (0.0 a 1.0) dans le palier courant vers le prochain deblocage.
; Renvoie 1.0 quand il n'y a plus de palier au-dela (tout est debloque).
Func AssistantUnlock_GetNextUnlockProgress()
    Local $iPrev = 0, $iNext = 0
    _AssistantUnlock_GetSurroundingThresholds($iPrev, $iNext)
    If $iNext <= 0 Then
        Return 1.0
    EndIf
    If $iNext <= $iPrev Then
        Return 0.0
    EndIf
    Local $fProgress = ($g_iAssistantPoints - $iPrev) / ($iNext - $iPrev)
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf
    Return $fProgress
EndFunc

; Points restants avant d'atteindre le prochain palier. Renvoie 0 quand tout est
; deja debloque.
Func AssistantUnlock_GetPointsToNextUnlock()
    Local $iPrev = 0, $iNext = 0
    _AssistantUnlock_GetSurroundingThresholds($iPrev, $iNext)
    If $iNext <= 0 Then
        Return 0
    EndIf
    Local $iRemaining = $iNext - $g_iAssistantPoints
    If $iRemaining < 0 Then
        $iRemaining = 0
    EndIf
    Return $iRemaining
EndFunc
