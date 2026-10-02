#include-once
#include <GDIPlus.au3>

; ============================================================================
; Texte flottant "Tour X" (issue #535)
; ----------------------------------------------------------------------------
; Au debut du tirage de la main d'actions (Skills_RollTurnHand -> SkillRoulette_Start),
; on annonce le numero du tour en cours par un texte flottant "Tour X", exactement
; de la meme facon que le texte d'invocation d'un assistant en rest room
; (AssistantComposit_ShowInvocation / _DrawInvocation) : seule change la cle de texte.
;
; Animation (identique a l'invocation d'assistant) :
; - Texte "Tour X" (cle L10n "AnnounceTurn"), police 3, blanc, centre en X.
; - Part du bas de l'ecran (hors champ) et monte en ease-out jusqu'a Y=220.
; - 3 phases : montee ease-out, pause, puis sortie glissee de +100px a droite en fondu.
;
; Declenche une seule fois au vrai passage de tour (pas sur un reroll ni sur les
; tirages supplementaires "plus de choix"), en classe uniquement.
; ============================================================================

Global Const $TURN_ANNOUNCE_KEY = "AnnounceTurn" ; cle L10n, resolue au rendu
Global Const $TURN_ANNOUNCE_FONT = 3
Global Const $TURN_ANNOUNCE_COLOR = 0xFFFFFF ; blanc (RGB, combine a l'alpha au rendu)
Global Const $TURN_ANNOUNCE_RISE_MS = 500
Global Const $TURN_ANNOUNCE_HOLD_MS = 500
Global Const $TURN_ANNOUNCE_EXIT_MS = 500
Global Const $TURN_ANNOUNCE_TARGET_Y = 220
Global Const $TURN_ANNOUNCE_EXIT_DX = 100

Global $g_hTurnAnnounceTimer = 0   ; TimerInit() de l'anim, 0 = inactif
Global $g_iTurnAnnounceNumber = 0  ; numero du tour a afficher

; Arme le texte flottant "Tour X" pour le numero de tour donne.
Func TurnAnnounce_Trigger($iTurn)
    ; Animations coupees (US #1075) : pas de texte flottant.
    If Anim_IsDisabled() Then Return
    $g_iTurnAnnounceNumber = Int($iTurn)
    $g_hTurnAnnounceTimer = TimerInit()
EndFunc

; Dessine le texte "Tour X" (espace game view). A appeler dans le meme pipeline
; que AssistantComposit_DrawInvocation.
Func TurnAnnounce_Draw($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_hTurnAnnounceTimer = 0 Then Return

    Local $iElapsed = TimerDiff($g_hTurnAnnounceTimer)
    Local $iTotal = $TURN_ANNOUNCE_RISE_MS + $TURN_ANNOUNCE_HOLD_MS + $TURN_ANNOUNCE_EXIT_MS
    If $iElapsed >= $iTotal Then
        $g_hTurnAnnounceTimer = 0
        Return
    EndIf
    If Not Scene_IsSchool() Then Return

    Local $sText = L10n_Get($TURN_ANNOUNCE_KEY, __L10n_P("n", $g_iTurnAnnounceNumber))

    ; Mesure du texte pour le centrage horizontal dans la game view.
    Local $iTextWidth = Render_NormalizeFontSize($TURN_ANNOUNCE_FONT)
    Local $iTextHeight = $iTextWidth
    Local $aMeasure = Render_MeasureSmallText($hGraphics, $sText, $TURN_ANNOUNCE_FONT)
    If IsArray($aMeasure) Then
        $iTextWidth = $aMeasure[0]
        $iTextHeight = $aMeasure[1]
    EndIf
    Local $iCenterX = Int(($GAME_VIEW_WIDTH - $iTextWidth) / 2)
    Local $iStartY = $GAME_VIEW_HEIGHT + $iTextHeight ; hors ecran, en bas

    Local $iX = $iCenterX
    Local $fY = $TURN_ANNOUNCE_TARGET_Y
    Local $fAlpha = 1.0

    If $iElapsed < $TURN_ANNOUNCE_RISE_MS Then
        ; Phase 1 : montee ease-out (deceleration) jusqu'a Y=220.
        Local $fT = $iElapsed / $TURN_ANNOUNCE_RISE_MS
        Local $fEase = 1.0 - (1.0 - $fT) * (1.0 - $fT)
        $fY = $iStartY + $fEase * ($TURN_ANNOUNCE_TARGET_Y - $iStartY)
    ElseIf $iElapsed < $TURN_ANNOUNCE_RISE_MS + $TURN_ANNOUNCE_HOLD_MS Then
        ; Phase 2 : arret a Y=220.
    Else
        ; Phase 3 : +100px vers la droite en fondu sortant.
        Local $fT = ($iElapsed - $TURN_ANNOUNCE_RISE_MS - $TURN_ANNOUNCE_HOLD_MS) / $TURN_ANNOUNCE_EXIT_MS
        $iX = $iCenterX + Int($fT * $TURN_ANNOUNCE_EXIT_DX)
        $fAlpha = 1.0 - $fT
    EndIf

    Local $iAlpha255 = Int(255 * $fAlpha)
    If $iAlpha255 < 0 Then $iAlpha255 = 0
    If $iAlpha255 > 255 Then $iAlpha255 = 255
    Local $iColor = BitOR(BitShift($iAlpha255, -24), $TURN_ANNOUNCE_COLOR) ; blanc + alpha
    ; Boite de layout dimensionnee au texte (+ marge) pour ne pas le tronquer.
    Render_DrawSmallTextOnGraphics($hGraphics, $sText, $iX, Int($fY), $TURN_ANNOUNCE_FONT, $iColor, $iTextWidth + 16, $iTextHeight + 8)
EndFunc
