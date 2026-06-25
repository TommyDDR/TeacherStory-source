#include-once
#include <GDIPlus.au3>

; ============================================================================
; Texte flottant "Rejouez !" (issue #463)
; ----------------------------------------------------------------------------
; Affiche lorsqu'on utilise une action qui ne consomme PAS de tour : boire un
; verre, utiliser l'eponge, prendre une Twinoide, changer de place (swap) ou
; choisir un chouchou. Signale au joueur qu'il peut rejouer immediatement.
;
; Animation (dans l'esprit du texte d'invocation d'assistant) :
; - Texte "Rejouez !", police small taille 2, couleur 0xBEE900, centre en X.
; - Part du bas de l'ecran (hors champ) et monte en ease-out jusqu'a la cible.
; - 3 phases : montee ease-out, pause, fondu sortant.
;
; Le texte est *demande* au moment de l'action (ReplayText_Request) mais ne
; s'affiche qu'une fois l'animation de l'action terminee (ReplayText_Update,
; appele chaque frame, attend que les interactions soient de nouveau permises).
; ============================================================================

Global Const $REPLAY_TEXT_KEY = "AnnouncePlayAgain" ; cle L10n, resolue au rendu
Global Const $REPLAY_TEXT_FONT = 3
Global Const $REPLAY_TEXT_COLOR = 0xBEE900
Global Const $REPLAY_RISE_MS = 500
Global Const $REPLAY_HOLD_MS = 500
Global Const $REPLAY_FADE_MS = 500
; Y cible (haut du texte) : 60% de la hauteur depuis le haut.
Global Const $REPLAY_TARGET_Y_RATIO = 0.60

Global $g_hReplayTextTimer = 0   ; TimerInit() de l'anim, 0 = inactif
Global $g_bReplayTextPending = False ; "Rejouez !" demande, en attente de la fin de l'anim

; Demande l'affichage de "Rejouez !" : l'anim ne demarrera qu'une fois l'action
; en cours terminee (cf. ReplayText_Update).
Func ReplayText_Request()
    $g_bReplayTextPending = True
EndFunc

; A appeler chaque frame : declenche l'anim des que l'action choisie est finie
; (plus aucune animation/cinematique ne verrouille les interactions).
Func ReplayText_Update()
    If Not $g_bReplayTextPending Then Return
    If Not Scene_IsSchool() Then Return
    If Hud_AreInteractionsLocked() Then Return
    $g_bReplayTextPending = False
    ReplayText_Show()
EndFunc

; Lance (ou relance) le texte flottant "Rejouez !".
Func ReplayText_Show()
    $g_hReplayTextTimer = TimerInit()
EndFunc

; Dessine le texte "Rejouez !" (espace game view). A appeler dans le meme
; pipeline que AssistantComposit_DrawInvocation.
Func ReplayText_Draw($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_hReplayTextTimer = 0 Then Return

    Local $iElapsed = TimerDiff($g_hReplayTextTimer)
    Local $iTotal = $REPLAY_RISE_MS + $REPLAY_HOLD_MS + $REPLAY_FADE_MS
    If $iElapsed >= $iTotal Then
        $g_hReplayTextTimer = 0
        Return
    EndIf
    If Not Scene_IsSchool() Then Return

    Local $sText = L10n_Get($REPLAY_TEXT_KEY)

    ; Mesure du texte pour le centrage horizontal dans la game view.
    Local $iTextWidth = Render_NormalizeFontSize($REPLAY_TEXT_FONT)
    Local $iTextHeight = $iTextWidth
    Local $aMeasure = Render_MeasureSmallText($hGraphics, $sText, $REPLAY_TEXT_FONT)
    If IsArray($aMeasure) Then
        $iTextWidth = $aMeasure[0]
        $iTextHeight = $aMeasure[1]
    EndIf
    Local $iCenterX = Int(($GAME_VIEW_WIDTH - $iTextWidth) / 2)
    Local $iStartY = $GAME_VIEW_HEIGHT + $iTextHeight ; hors ecran, en bas
    Local $iTargetY = Int($GAME_VIEW_HEIGHT * $REPLAY_TARGET_Y_RATIO)

    Local $fY = $iTargetY
    Local $fAlpha = 1.0

    If $iElapsed < $REPLAY_RISE_MS Then
        ; Phase 1 : montee ease-out (deceleration) jusqu'a la cible.
        Local $fT = $iElapsed / $REPLAY_RISE_MS
        Local $fEase = 1.0 - (1.0 - $fT) * (1.0 - $fT)
        $fY = $iStartY + $fEase * ($iTargetY - $iStartY)
    ElseIf $iElapsed < $REPLAY_RISE_MS + $REPLAY_HOLD_MS Then
        ; Phase 2 : pause a la cible.
    Else
        ; Phase 3 : fondu sortant sur place.
        Local $fT = ($iElapsed - $REPLAY_RISE_MS - $REPLAY_HOLD_MS) / $REPLAY_FADE_MS
        $fAlpha = 1.0 - $fT
    EndIf

    Local $iAlpha255 = Int(255 * $fAlpha)
    If $iAlpha255 < 0 Then $iAlpha255 = 0
    If $iAlpha255 > 255 Then $iAlpha255 = 255
    Local $iColor = BitOR(BitShift($iAlpha255, -24), $REPLAY_TEXT_COLOR)
    Render_DrawSmallTextOnGraphics($hGraphics, $sText, $iCenterX, Int($fY), $REPLAY_TEXT_FONT, $iColor, $iTextWidth + 16, $iTextHeight + 8)
EndFunc
