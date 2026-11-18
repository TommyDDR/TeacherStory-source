#include-once
#include "StateLinkRules.au3"

; Etats qui en entrainent d'autres (issue #1217) :
;   - a la POSE, Endormi, KO et Travail personnel retirent a l'eleve les etats de
;     la table etat_pose_removes (St, methode 4869) ;
;   - au RETRAIT, quelle que soit la cause, Discute libere ses interlocuteurs
;     (St, methodes 4817 et 4818), et Amoureux, retire par un nettoyage qui touche
;     les critiques (defaite, Eponge, exclusion...), brise le coeur de l'amoureux
;     (St, methode 4861). Un retrait direct d'Amoureux (Electrochoc, Rupture)
;     coupe seulement le lien : l'amoureux reste amoureux.
;
; Tous les chemins qui retirent un etat passent par StateLinks_OnEtatRemoved
; (StateEngine.au3), qui recoit la source de l'etat lue AVANT le retrait.

Global Const $STATE_LINK_ETAT_IN_LOVE = 13
Global Const $STATE_LINK_ETAT_BROKEN_HEART = 14
Global Const $STATE_LINK_ETAT_CHAT = 21

; Etats retires a la pose, par etat pose (cles en CHAINE) : tableau d'ids.
Global $g_mStateLinkPoseRemoves[]
; Vrai pendant le rechargement des etats d'une sauvegarde : ni retrait a la pose,
; ni suite aux retraits.
Global $g_bStateLinksSuppressed = False

;--- Donnees ----------------------------------------------------------------

Func StateLinks_LoadPoseRemoves($hDb)
    Local $hQuery = 0
    Local $aRow
    Local $mRemoves[]
    $g_mStateLinkPoseRemoves = $mRemoves

    If _SQLite_Query($hDb, "SELECT etat_id, removed_etat_id FROM etat_pose_removes ORDER BY etat_id, rowid", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        Local $sKey = String(Int(Number($aRow[0])))
        Local $aList[0]
        If MapExists($mRemoves, $sKey) Then $aList = $mRemoves[$sKey]
        ReDim $aList[UBound($aList) + 1]
        $aList[UBound($aList) - 1] = Int(Number($aRow[1]))
        $mRemoves[$sKey] = $aList
    WEnd
    _SQLite_QueryFinalize($hQuery)
    $g_mStateLinkPoseRemoves = $mRemoves
    Return True
EndFunc

;--- Pose -------------------------------------------------------------------

; Appele quand $iEtatId vient d'etre POSE sur l'eleve (pas sur un simple
; rafraichissement : l'original ne fait alors rien).
Func StateLinks_OnEtatPosed($iStudent, $iEtatId)
    If $g_bStateLinksSuppressed Then Return
    Local $sKey = String(Int($iEtatId))
    If Not MapExists($g_mStateLinkPoseRemoves, $sKey) Then Return
    Local $aList = $g_mStateLinkPoseRemoves[$sKey]
    For $i = 0 To UBound($aList) - 1
        If State_StudentHasEtat($iStudent, $aList[$i]) Then State_RemoveActiveState($iStudent, $aList[$i])
    Next
EndFunc

;--- Retrait ----------------------------------------------------------------

; Appele apres le retrait de $iEtatId a l'eleve. $iSource : la source qu'avait
; l'etat ; $bCleanup : le retrait vient d'un nettoyage qui touche les critiques.
Func StateLinks_OnEtatRemoved($iStudent, $iEtatId, $iSource, $bCleanup)
    If $g_bStateLinksSuppressed Then Return
    Switch Int($iEtatId)
        Case $STATE_LINK_ETAT_CHAT
            StateLinks_ReleaseChatPartners($iStudent, $iSource)
        Case $STATE_LINK_ETAT_IN_LOVE
            If $bCleanup Then StateLinks_BreakLoverHeart($iStudent, $iSource)
    EndSwitch
EndFunc

; Photo de la classe pour StateLinkRules : qui discute, et avec quelle source.
Func StateLinks_ReadChatTable(ByRef $aHasChat, ByRef $aSource)
    Local $iCount = UBound($g_aStudents)
    ReDim $aHasChat[$iCount]
    ReDim $aSource[$iCount]
    For $i = 0 To $iCount - 1
        $aHasChat[$i] = False
        $aSource[$i] = -1
    Next
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) <> $STATE_LINK_ETAT_CHAT Then ContinueLoop
        Local $iWho = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        If $iWho < 0 Or $iWho >= $iCount Then ContinueLoop
        $aHasChat[$iWho] = True
        $aSource[$iWho] = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_SOURCE_ID])
    Next
EndFunc

; $iGone ne discute plus : chacun de ceux qui discutaient avec lui perd Discute
; s'il n'a plus d'autre interlocuteur. Celui qui en garde un, et dont la source
; etait $iGone, prend cet interlocuteur pour source.
Func StateLinks_ReleaseChatPartners($iGone, $iGoneSource)
    Local $aHasChat[0], $aSource[0]
    StateLinks_ReadChatTable($aHasChat, $aSource)
    Local $aPartners = StateLinkRules_ChatInterlocutors($iGone, $iGoneSource, $aHasChat, $aSource)

    For $i = 0 To UBound($aPartners) - 1
        Local $iPartner = $aPartners[$i]
        ; Un retrait en chaine a pu passer par lui entre-temps.
        If Not State_StudentHasEtat($iPartner, $STATE_LINK_ETAT_CHAT) Then ContinueLoop
        StateLinks_ReadChatTable($aHasChat, $aSource)
        Local $aLeft = StateLinkRules_ChatInterlocutors($iPartner, $aSource[$iPartner], $aHasChat, $aSource)
        If UBound($aLeft) = 0 Then
            State_RemoveActiveState($iPartner, $STATE_LINK_ETAT_CHAT)
        ElseIf Int($aSource[$iPartner]) = Int($iGone) Then
            State_SetActiveStateSourceId($iPartner, $STATE_LINK_ETAT_CHAT, $aLeft[0])
        EndIf
    Next
EndFunc

; Amoureux nettoye : son amoureux perd Amoureux (retrait direct) et a le coeur
; brise -- meme absent (toilettes, retard) : il rentre le coeur brise. Un
; amoureux deja battu ou exclu n'a plus d'etats a porter.
Func StateLinks_BreakLoverHeart($iStudent, $iLover)
    $iLover = Int($iLover)
    If $iLover < 0 Or $iLover >= UBound($g_aStudents) Or $iLover = $iStudent Then Return
    If Int($g_aStudents[$iLover][$STUDENT_HP]) <= 0 Or Int($g_aStudents[$iLover][$STUDENT_EXCLUDED]) <> 0 Then Return
    If State_StudentHasEtat($iLover, $STATE_LINK_ETAT_IN_LOVE) Then State_RemoveActiveState($iLover, $STATE_LINK_ETAT_IN_LOVE)
    State_AddActiveState($iLover, $STATE_LINK_ETAT_BROKEN_HEART, $iStudent)
EndFunc
