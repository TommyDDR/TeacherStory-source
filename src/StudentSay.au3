#include-once

; Bulle de replique d'un ELEVE, extraite de RaiseHand.au3 (US #893).
;
; Elle n'existait que pour l'echange « leve la main », et son locuteur etait lu
; dans les globals de cet echange. « Question vicieuse » fait parler un eleve hors
; de tout echange : la bulle vit donc ici, avec un locuteur EXPLICITE, et
; RaiseHand n'en est plus qu'un appelant parmi d'autres.
;
; Une bulle PAR eleve (issue #1309) : dans l'original, chaque Iso porte la sienne,
; plusieurs eleves parlent en meme temps. Un nouveau Show pour le meme eleve
; remplace sa replique.
;
; REGLE GENERALE portee par ce module : le fond de la bulle suit le SEXE de
; l'eleve qui parle (speechColor de Student.hx l. 147 : 0xCAF3FF pour un garcon,
; 0xFFD5FF pour une fille). C'est la SEULE resolution de couleur de bulle
; d'eleve du jeu : tout nouveau site d'appel l'obtient sans rien demander.

;--- Etat -------------------------------------------------------------------

; Une ligne par eleve qui parle ou va parler : eleve, replique affichee, temps
; restant, replique en attente, delai restant, tampon de la bulle. La bulle « en
; attente » est le report d'affichage : la premiere replique d'une main levee ne
; doit pas se superposer a la popup du nom de l'attaque, ancree au meme endroit.
Global Enum $SSAY_STUDENT = 0, $SSAY_TEXT, $SSAY_MS, $SSAY_PENDING, $SSAY_DELAY, $SSAY_STAMP, $SSAY_COLS
Global $g_aStudentSays[0][$SSAY_COLS]

;--- API --------------------------------------------------------------------

; Pose la bulle au-dessus de $iStudent. $iDelayMs > 0 : elle n'apparait qu'apres
; ce delai, mais le locuteur est retenu des maintenant.
Func StudentSay_Show($iStudent, $sText, $iDelayMs = 0)
    If $sText = "" Then Return
    Local $i = StudentSay__Row(Int($iStudent), True)
    $g_aStudentSays[$i][$SSAY_PENDING] = $sText
    $g_aStudentSays[$i][$SSAY_DELAY] = $iDelayMs
    $g_aStudentSays[$i][$SSAY_TEXT] = ""
    $g_aStudentSays[$i][$SSAY_MS] = 0
    If $iDelayMs <= 0 Then StudentSay_Commit($i)
EndFunc

; Fin du report : la replique passe a l'affichage et son horloge demarre.
Func StudentSay_Commit($i)
    $g_aStudentSays[$i][$SSAY_TEXT] = $g_aStudentSays[$i][$SSAY_PENDING]
    $g_aStudentSays[$i][$SSAY_PENDING] = ""
    $g_aStudentSays[$i][$SSAY_DELAY] = 0
    ; s.say : 800 ms + 50 par caractere.
    $g_aStudentSays[$i][$SSAY_MS] = BubbleRules_SayMs($g_aStudentSays[$i][$SSAY_TEXT])
    $g_aStudentSays[$i][$SSAY_STAMP] = SpeechBubble_NewStamp()
EndFunc

; Vrai quand plus rien n'est affiche NI en attente : c'est le predicat des steps
; $TCS_WAIT_CALL qui rendent une replique d'eleve synchrone.
Func StudentSay_IsDone()
    Return (UBound($g_aStudentSays) = 0)
EndFunc

; Duree totale restante, delai d'apparition compris (la plus longue).
Func StudentSay_GetRemainingMs()
    Local $fMax = 0
    For $i = 0 To UBound($g_aStudentSays) - 1
        Local $fLeft = $g_aStudentSays[$i][$SSAY_DELAY] + $g_aStudentSays[$i][$SSAY_MS]
        If $fLeft > $fMax Then $fMax = $fLeft
    Next
    Return $fMax
EndFunc

; s.say() : toutes les bulles d'eleve s'effacent, sans fondu.
Func StudentSay_Reset()
    ReDim $g_aStudentSays[0][$SSAY_COLS]
    SpeechBubble_KillPrefix("student:")
EndFunc

;--- Mise a jour par frame --------------------------------------------------

; La bulle vit hors de toute cinematique : elle apparait des que la main se leve,
; avant tout clic, et survit a la fin des steps qui l'ont posee.
Func StudentSay_Update($fDeltaMs)
    For $i = UBound($g_aStudentSays) - 1 To 0 Step -1
        If $g_aStudentSays[$i][$SSAY_DELAY] > 0 Then
            $g_aStudentSays[$i][$SSAY_DELAY] -= $fDeltaMs
            If $g_aStudentSays[$i][$SSAY_DELAY] <= 0 Then StudentSay_Commit($i)
        ElseIf $g_aStudentSays[$i][$SSAY_MS] > 0 Then
            $g_aStudentSays[$i][$SSAY_MS] -= $fDeltaMs
            If $g_aStudentSays[$i][$SSAY_MS] <= 0 Then StudentSay__RemoveRow($i)
        Else
            StudentSay__RemoveRow($i)
        EndIf
    Next
EndFunc

;--- Rendu ------------------------------------------------------------------

; speechColor de l'eleve, selon son sexe : le sexe est une colonne de l'eleve,
; il n'y a rien a memoriser au moment de la replique.
Func StudentSay_GetSpeechRgb($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return $BUBBLE_SPEECH_DEFAULT_RGB
    If Int($g_aStudents[$iStudent][$STUDENT_SEX]) = $STUDENT_SEX_FEMALE Then Return $BUBBLE_SPEECH_GIRL_RGB
    Return $BUBBLE_SPEECH_BOY_RGB
EndFunc

; Point du sprite de l'eleve (l'Iso de l'original) en pixels de la vue : sa tete
; (Gfx_GetStudentAnchorWorldPoint, decalage de la mise en scene compris) moins
; headY = 12.
Func StudentSay_GetSpriteScreenPoint($iStudent, ByRef $iX, ByRef $iY)
    Local $iWorldX = 0, $iWorldY = 0
    If Not Gfx_GetStudentAnchorWorldPoint($iStudent, $iWorldX, $iWorldY) Then Return False
    Local $fPullX = 0, $fPullY = 0
    SkillScore_GetStudentPullWorld($iStudent, $fPullX, $fPullY)
    $iX = Render_WorldToScreenX($iWorldX + SkillHop_RoundSigned($fPullX))
    $iY = Render_WorldToScreenY($iWorldY + SkillHop_RoundSigned($fPullY) - $BUBBLE_HEAD_Y_STUDENT)
    Return True
EndFunc

; Bulles des eleves (SpeechBubble_DrawAll).
Func StudentSay_SubmitBubbles()
    For $i = 0 To UBound($g_aStudentSays) - 1
        If $g_aStudentSays[$i][$SSAY_TEXT] = "" Then ContinueLoop
        Local $iStudent = $g_aStudentSays[$i][$SSAY_STUDENT]
        Local $iX = 0, $iY = 0
        If Not StudentSay_GetSpriteScreenPoint($iStudent, $iX, $iY) Then ContinueLoop
        SpeechBubble_Submit("student:" & $iStudent, $g_aStudentSays[$i][$SSAY_STAMP], $BUBBLE_KIND_SAY, _
                $g_aStudentSays[$i][$SSAY_TEXT], StudentSay_GetSpeechRgb($iStudent), -1, False, True, _
                $iX, $iY, $BUBBLE_HEAD_Y_STUDENT)
    Next
EndFunc

;--- Interne ----------------------------------------------------------------

Func StudentSay__Row($iStudent, $bCreate)
    For $i = 0 To UBound($g_aStudentSays) - 1
        If $g_aStudentSays[$i][$SSAY_STUDENT] = $iStudent Then Return $i
    Next
    If Not $bCreate Then Return -1
    Local $iRow = UBound($g_aStudentSays)
    ReDim $g_aStudentSays[$iRow + 1][$SSAY_COLS]
    $g_aStudentSays[$iRow][$SSAY_STUDENT] = $iStudent
    $g_aStudentSays[$iRow][$SSAY_TEXT] = ""
    $g_aStudentSays[$iRow][$SSAY_MS] = 0
    $g_aStudentSays[$iRow][$SSAY_PENDING] = ""
    $g_aStudentSays[$iRow][$SSAY_DELAY] = 0
    $g_aStudentSays[$iRow][$SSAY_STAMP] = 0
    Return $iRow
EndFunc

Func StudentSay__RemoveRow($iRow)
    Local $iCount = UBound($g_aStudentSays)
    For $i = $iRow To $iCount - 2
        For $c = 0 To $SSAY_COLS - 1
            $g_aStudentSays[$i][$c] = $g_aStudentSays[$i + 1][$c]
        Next
    Next
    ReDim $g_aStudentSays[$iCount - 1][$SSAY_COLS]
EndFunc
