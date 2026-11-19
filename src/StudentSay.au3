#include-once

; Bulle de replique d'un ELEVE, extraite de RaiseHand.au3 (US #893).
;
; Elle n'existait que pour l'echange « leve la main », et son locuteur etait lu
; dans les globals de cet echange. « Question vicieuse » fait parler un eleve hors
; de tout echange : la bulle vit donc ici, avec un locuteur EXPLICITE, et
; RaiseHand n'en est plus qu'un appelant parmi d'autres.
;
; REGLE GENERALE portee par ce module : le fond de la bulle suit le SEXE de
; l'eleve qui parle -- bleu pour un garcon, rose pour une fille, les deux teintes
; des noms a la correction des copies ($TCS_SAY_BG_BOY_COLOR /
; $TCS_SAY_BG_GIRL_COLOR, en-tete de main.au3). C'est la SEULE resolution de
; couleur de bulle d'eleve du jeu : tout nouveau site d'appel l'obtient sans rien
; demander. Les bulles des autres parlants (James, assistants, Einstein, Peggy,
; Eddy, le livreur) passent chacune $TCS_SAY_BG_COLOR depuis leur propre rendu et
; ne sont pas concernees.
;
; Une seule bulle a la fois, comme avant : un nouveau Show ecrase le precedent.

;--- Constantes -------------------------------------------------------------

; Plancher de duree d'affichage : une replique de deux mots resterait sinon a
; l'ecran le temps d'un clignement (la duree nominale vient du nombre de mots, cf.
; TeacherCutscene_SayDurationMs).
Global Const $STUDENT_SAY_MIN_MS = 900

;--- Etat -------------------------------------------------------------------

; La replique affichee et son horloge. La bulle « en attente » ($sPending) est le
; report d'affichage : la premiere replique d'une main levee ne doit pas se
; superposer a la popup du nom de l'attaque, ancree au meme endroit.
Global $g_iStudentSaySpeaker = -1
Global $g_sStudentSayText = ""
Global $g_fStudentSayMs = 0
Global $g_sStudentSayPending = ""
Global $g_fStudentSayDelayMs = 0

;--- API --------------------------------------------------------------------

; Pose la bulle au-dessus de $iStudent. $iDelayMs > 0 : elle n'apparait qu'apres
; ce delai, mais le locuteur est retenu des maintenant.
Func StudentSay_Show($iStudent, $sText, $iDelayMs = 0)
    If $sText = "" Then Return
    $g_iStudentSaySpeaker = Int($iStudent)
    $g_sStudentSayPending = $sText
    $g_fStudentSayDelayMs = $iDelayMs
    $g_sStudentSayText = ""
    $g_fStudentSayMs = 0
    If $iDelayMs <= 0 Then StudentSay_Commit()
EndFunc

; Fin du report : la replique passe a l'affichage et son horloge demarre.
Func StudentSay_Commit()
    $g_sStudentSayText = $g_sStudentSayPending
    $g_sStudentSayPending = ""
    $g_fStudentSayDelayMs = 0
    ; s.say : 800 ms + 50 par caractere, toujours au-dessus du plancher.
    $g_fStudentSayMs = BubbleRules_SayMs($g_sStudentSayText)
    If $g_fStudentSayMs < $STUDENT_SAY_MIN_MS Then $g_fStudentSayMs = $STUDENT_SAY_MIN_MS
EndFunc

; Vrai quand plus rien n'est affiche NI en attente : c'est le predicat des steps
; $TCS_WAIT_CALL qui rendent une replique d'eleve synchrone.
Func StudentSay_IsDone()
    Return ($g_fStudentSayDelayMs <= 0 And $g_fStudentSayMs <= 0)
EndFunc

; Duree totale restante, delai d'apparition compris.
Func StudentSay_GetRemainingMs()
    Return $g_fStudentSayDelayMs + $g_fStudentSayMs
EndFunc

Func StudentSay_Reset()
    $g_iStudentSaySpeaker = -1
    $g_sStudentSayText = ""
    $g_fStudentSayMs = 0
    $g_sStudentSayPending = ""
    $g_fStudentSayDelayMs = 0
EndFunc

;--- Mise a jour par frame --------------------------------------------------

; La bulle vit hors de toute cinematique : elle apparait des que la main se leve,
; avant tout clic, et survit a la fin des steps qui l'ont posee.
Func StudentSay_Update($fDeltaMs)
    If $g_fStudentSayDelayMs > 0 Then
        $g_fStudentSayDelayMs -= $fDeltaMs
        If $g_fStudentSayDelayMs <= 0 Then StudentSay_Commit()
    ElseIf $g_fStudentSayMs > 0 Then
        $g_fStudentSayMs -= $fDeltaMs
        If $g_fStudentSayMs <= 0 Then
            $g_fStudentSayMs = 0
            $g_sStudentSayText = ""
        EndIf
    EndIf
EndFunc

;--- Rendu ------------------------------------------------------------------

; Fond de la bulle selon le sexe du locuteur (US #893). Memes deux lignes que la
; correction des copies (cf. Teacher_SpawnCorrectCopiesNames) : le sexe est une
; colonne de l'eleve, il n'y a rien a memoriser au moment de la replique.
Func StudentSay_GetBgColor($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return $TCS_SAY_BG_COLOR
    If Int($g_aStudents[$iStudent][$STUDENT_SEX]) = $STUDENT_SEX_FEMALE Then Return $TCS_SAY_BG_GIRL_COLOR
    Return $TCS_SAY_BG_BOY_COLOR
EndFunc

; Dessinee au meme rang que les autres popups de classe (par-dessus l'overlay de
; detail), contrairement a la bulle souris de « leve la main ».
Func StudentSay_Draw($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_sStudentSayText = "" Then Return

    Local $iStudent = $g_iStudentSaySpeaker
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    Local $iAnchorX = $iScreenX + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2))
    Local $iAnchorY = $iScreenY + Render_ScaledOffset($STUDENT_COMPOSITE_TOP) - 4

    ; Meme replique au meme endroit : le calque de la bulle est repose tel quel,
    ; sans refaire son dessin a chaque frame (issue #1193).
    Local $iBgColor = StudentSay_GetBgColor($iStudent)
    Local $sKey = $g_sStudentSayText & "|" & $iAnchorX & "|" & $iAnchorY & "|" & $iBgColor
    If PopupAnim_ReuseLayer($hGraphics, "student_say", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "student_say")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $g_sStudentSayText, _
            $iBgColor, True, $TCS_SAY_BORDER_COLOR, True, $TCS_SAY_TEXT_COLOR, 2, _
            $STUDENT_ATTACK_POPUP_BELOW_EXTRA_Y)
    PopupAnim_EndLayer($hGraphics, "student_say", False, $sKey)
EndFunc
