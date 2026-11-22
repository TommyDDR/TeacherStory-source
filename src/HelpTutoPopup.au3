#include-once

; ============================================================================
; Popup « Rejouer le tutoriel ? » du bouton « Aide » (issue #1435)
; ----------------------------------------------------------------------------
; Le bouton « Aide » sous la feuille de l'UI hors-jeu ouvre cette question,
; partout ou il est visible (classe comprise). Deux boutons :
;   - Oui : Tutorial_ReplayFromStart (bulles vues oubliees, en base comme en
;     memoire ; celles du debut de tour de la scene repartent) ;
;   - Non : fermeture sans effet.
; Un clic hors des boutons, un clic droit ou Echap ferment aussi sans effet.
;
; Modale : gardee dans Input_HandleMouse comme la popup d'achat. Rendue dans la
; zone de jeu (repere de la souris en zone de jeu), sous l'overlay d'erreur,
; avec le voile et le panneau de MessageOverlay. Le survol est resolu a
; l'entree (HelpTutoPopup_UpdateHover), le rendu ne fait que le lire.
; ============================================================================

Global $g_bHelpTutoPopupOpen = False
; Bouton survole : -1 aucun, sinon $HELP_TUTO_BTN_YES / $HELP_TUTO_BTN_NO.
Global $g_iHelpTutoPopupHover = -1

Global Const $HELP_TUTO_BTN_YES = 0
Global Const $HELP_TUTO_BTN_NO = 1

Global Const $HELP_TUTO_PAD = 15            ; marge interieure du panneau
Global Const $HELP_TUTO_TEXT_SIZE = 14      ; police big de MessageOverlay
Global Const $HELP_TUTO_BTN_TEXT_SIZE = 12
Global Const $HELP_TUTO_BTN_MIN_W = 80      ; largeur minimale d'un bouton
Global Const $HELP_TUTO_BTN_PAD_Y = 6       ; marge verticale du libelle d'un bouton
Global Const $HELP_TUTO_BTN_GAP = 20        ; ecart entre Oui et Non
Global Const $HELP_TUTO_TEXT_BTN_GAP = 14   ; ecart entre la question et les boutons
Global Const $HELP_TUTO_BTN_RADIUS = 4
Global Const $HELP_TUTO_Y_RATIO = 0.4       ; centre vertical, comme MessageOverlay

Func HelpTutoPopup_IsOpen()
    Return $g_bHelpTutoPopupOpen
EndFunc

Func HelpTutoPopup_Open()
    $g_bHelpTutoPopupOpen = True
    $g_iHelpTutoPopupHover = -1
    Sound_PlayUiBip()
EndFunc

Func HelpTutoPopup_Close()
    $g_bHelpTutoPopupOpen = False
    $g_iHelpTutoPopupHover = -1
EndFunc

; Geometrie en coordonnees de la zone de jeu : panneau, haut de la question,
; rects [x, y, w, h] des deux boutons. Mesures avec la police du rendu, donc
; identiques au dessin et au clic. False si rien a dessiner.
Func HelpTutoPopup_ComputeLayout($hGfx, ByRef $iPanelX, ByRef $iPanelY, ByRef $iPanelW, ByRef $iPanelH, _
        ByRef $iTextY, ByRef $aYes, ByRef $aNo)
    If $hGfx = 0 Then Return False
    Local $hFont = Render_GetBigFontRaw($HELP_TUTO_TEXT_SIZE)
    Local $hBtnFont = Render_GetBigFontRaw($HELP_TUTO_BTN_TEXT_SIZE)
    If $hFont = 0 Or $hBtnFont = 0 Then Return False
    Local $hFmt = Render_GetSharedBigStringFormat()

    Local $iTextW = 0, $iTextH = 0
    Render_MeasureBigTextWithFont($hGfx, $hFont, $hFmt, L10n_Get("HelpTuto_Question"), $iTextW, $iTextH)
    Local $iYesW = 0, $iNoW = 0, $iBtnTextH = 0
    Render_MeasureBigTextWithFont($hGfx, $hBtnFont, $hFmt, L10n_Get("Yes"), $iYesW, $iBtnTextH)
    Render_MeasureBigTextWithFont($hGfx, $hBtnFont, $hFmt, L10n_Get("No"), $iNoW, $iBtnTextH)

    ; Deux boutons de meme largeur : celle du plus long libelle, bornee en bas.
    Local $iPad = $HELP_TUTO_PAD
    Local $iBtnW = ($iYesW > $iNoW ? $iYesW : $iNoW) + 2 * $iPad
    If $iBtnW < $HELP_TUTO_BTN_MIN_W Then $iBtnW = $HELP_TUTO_BTN_MIN_W
    Local $iBtnH = $iBtnTextH + 2 * $HELP_TUTO_BTN_PAD_Y
    Local $iRowW = 2 * $iBtnW + $HELP_TUTO_BTN_GAP

    Local $iInnerW = ($iTextW > $iRowW ? $iTextW : $iRowW)
    $iPanelW = $iInnerW + 2 * $iPad
    $iPanelH = $iTextH + $HELP_TUTO_TEXT_BTN_GAP + $iBtnH + 2 * $iPad
    $iPanelX = Int(($GAME_VIEW_WIDTH - $iPanelW) / 2)
    $iPanelY = Int($GAME_VIEW_HEIGHT * $HELP_TUTO_Y_RATIO - $iPanelH / 2)
    If $iPanelY < 0 Then $iPanelY = 0
    $iTextY = $iPanelY + $iPad

    Local $iBtnX = $iPanelX + Int(($iPanelW - $iRowW) / 2)
    Local $iBtnY = $iTextY + $iTextH + $HELP_TUTO_TEXT_BTN_GAP
    $aYes[0] = $iBtnX
    $aYes[1] = $iBtnY
    $aYes[2] = $iBtnW
    $aYes[3] = $iBtnH
    $aNo[0] = $iBtnX + $iBtnW + $HELP_TUTO_BTN_GAP
    $aNo[1] = $iBtnY
    $aNo[2] = $iBtnW
    $aNo[3] = $iBtnH
    Return True
EndFunc

; Bouton sous le point ($iX, $iY) de la zone de jeu, -1 si aucun.
Func HelpTutoPopup_GetButtonAt($iX, $iY)
    If Not $g_bHelpTutoPopupOpen Then Return -1
    Local $iPanelX, $iPanelY, $iPanelW, $iPanelH, $iTextY, $aYes[4], $aNo[4]
    If Not HelpTutoPopup_ComputeLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, $iTextY, $aYes, $aNo) Then Return -1
    If HelpTutoPopup_PointInRect($iX, $iY, $aYes) Then Return $HELP_TUTO_BTN_YES
    If HelpTutoPopup_PointInRect($iX, $iY, $aNo) Then Return $HELP_TUTO_BTN_NO
    Return -1
EndFunc

Func HelpTutoPopup_PointInRect($iX, $iY, ByRef $aRect)
    Return ($iX >= $aRect[0] And $iX < $aRect[0] + $aRect[2] And $iY >= $aRect[1] And $iY < $aRect[1] + $aRect[3])
EndFunc

; $bInGameView : la souris est dans la zone de jeu ($iX, $iY dans son repere).
Func HelpTutoPopup_UpdateHover($bInGameView, $iX, $iY)
    $g_iHelpTutoPopupHover = ($bInGameView ? HelpTutoPopup_GetButtonAt($iX, $iY) : -1)
EndFunc

; Clic gauche modal : toujours consomme. Oui rejoue le tutoriel, tout autre clic
; ferme sans effet.
Func HelpTutoPopup_HandleClick($bInGameView, $iX, $iY)
    Local $iButton = ($bInGameView ? HelpTutoPopup_GetButtonAt($iX, $iY) : -1)
    HelpTutoPopup_Close()
    If $iButton = $HELP_TUTO_BTN_YES Then
        ActionLock_PlayQueryChoiceSfx()
        Tutorial_ReplayFromStart()
    Else
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
    EndIf
    Return True
EndFunc

; Annulation (clic droit, Echap).
Func HelpTutoPopup_Cancel()
    HelpTutoPopup_Close()
    Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
EndFunc

Func HelpTutoPopup_Render($hGfx)
    If Not $g_bHelpTutoPopupOpen Or $hGfx = 0 Then Return
    Local $iPanelX, $iPanelY, $iPanelW, $iPanelH, $iTextY, $aYes[4], $aNo[4]
    If Not HelpTutoPopup_ComputeLayout($hGfx, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $iTextY, $aYes, $aNo) Then Return

    ; Voile et panneau de MessageOverlay.
    Local $hBg = Render_CreateSolidBrush($COLOR_MESSAGE_OVERLAY_BG)
    _GDIPlus_GraphicsFillRect($hGfx, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hBg)
    _GDIPlus_BrushDispose($hBg)
    Local $hPanel = Render_CreateSolidBrush($COLOR_MESSAGE_OVERLAY_PANEL)
    _GDIPlus_GraphicsFillRect($hGfx, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $hPanel)
    _GDIPlus_BrushDispose($hPanel)

    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $hFont = Render_GetBigFontRaw($HELP_TUTO_TEXT_SIZE)
    Local $sQuestion = L10n_Get("HelpTuto_Question")
    Local $iTextW = 0, $iTextH = 0
    Render_MeasureBigTextWithFont($hGfx, $hFont, $hFmt, $sQuestion, $iTextW, $iTextH)
    Local $tLayout = _GDIPlus_RectFCreate($iPanelX + Int(($iPanelW - $iTextW) / 2), $iTextY, $iTextW + 8, $iTextH + 8)
    _GDIPlus_GraphicsDrawStringEx($hGfx, $sQuestion, $hFont, $tLayout, $hFmt, Render_GetSolidBrush($COLOR_WHITE))

    HelpTutoPopup_DrawButton($hGfx, L10n_Get("Yes"), $aYes, $g_iHelpTutoPopupHover = $HELP_TUTO_BTN_YES)
    HelpTutoPopup_DrawButton($hGfx, L10n_Get("No"), $aNo, $g_iHelpTutoPopupHover = $HELP_TUTO_BTN_NO)
EndFunc

; Bouton aux couleurs des lignes de la popup d'achat (fond, survol, liseré blanc).
Func HelpTutoPopup_DrawButton($hGfx, $sLabel, ByRef $aRect, $bHovered)
    Local $hBrush = Render_CreateSolidBrush($bHovered ? $BUY_POPUP_HOVER_COLOR : $BUY_POPUP_BG_COLOR)
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 2)
    Render_FillRoundedRect($hGfx, $aRect[0], $aRect[1], $aRect[2], $aRect[3], $HELP_TUTO_BTN_RADIUS, $hBrush)
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 0)
    _GDIPlus_BrushDispose($hBrush)
    Local $hPen = _GDIPlus_PenCreate($BUY_POPUP_BORDER_COLOR, 1)
    _GDIPlus_GraphicsDrawRect($hGfx, $aRect[0], $aRect[1], $aRect[2] - 1, $aRect[3] - 1, $hPen)
    _GDIPlus_PenDispose($hPen)

    Local $hFont = Render_GetBigFontRaw($HELP_TUTO_BTN_TEXT_SIZE)
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $iW = 0, $iH = 0
    Render_MeasureBigTextWithFont($hGfx, $hFont, $hFmt, $sLabel, $iW, $iH)
    Local $tLayout = _GDIPlus_RectFCreate($aRect[0] + Int(($aRect[2] - $iW) / 2), $aRect[1] + Int(($aRect[3] - $iH) / 2), $iW + 8, $iH + 8)
    _GDIPlus_GraphicsDrawStringEx($hGfx, $sLabel, $hFont, $tLayout, $hFmt, Render_GetSolidBrush($BUY_POPUP_TEXT_COLOR))
EndFunc
