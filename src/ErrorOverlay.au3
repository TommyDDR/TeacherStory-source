#include-once

; Overlay de message d'erreur fonctionnelle (issue #644).
; Assombrit toute la zone de jeu (fond $COLOR_ERROR_OVERLAY_BG) et affiche un
; panneau ($COLOR_ERROR_OVERLAY_PANEL) large de 50% de la zone de jeu, de hauteur
; dynamique (selon le message enroule), centre horizontalement et verticalement
; dans la zone comprise entre le haut de la zone de jeu et le haut des skills. Le
; message (cle i18n, resolue au rendu) s'affiche centre dans le panneau. Un clic
; n'importe ou le ferme (garde modale dans Game_HandleInput).
;
; Dessine dans l'espace de la game view (meme repere que le HUD), a cote de
; ValeurTableau (cf. RenderOutGameUi).

Global $g_sErrorOverlayKey = ""   ; "" = ferme, sinon cle i18n du message affiche

Global Const $ERROR_OVERLAY_PANEL_WIDTH_RATIO = 0.5
Global Const $ERROR_OVERLAY_PANEL_PAD = 14   ; marge interne du panneau (px game view)
Global Const $ERROR_OVERLAY_TEXT_SIZE = 14

Func ErrorOverlay_IsOpen()
    Return ($g_sErrorOverlayKey <> "")
EndFunc

Func ErrorOverlay_Show($sKey)
    $g_sErrorOverlayKey = $sKey
    Sound_PlaySfx("assets/sounds/sfx/82__SFX_error01.wav")
EndFunc

Func ErrorOverlay_Close()
    $g_sErrorOverlayKey = ""
EndFunc

Func ErrorOverlay_Render($hGfx)
    If Not ErrorOverlay_IsOpen() Then Return
    If $hGfx = 0 Then Return

    Local $iViewW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iViewH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    ; Fond assombri sur toute la zone de jeu.
    Local $hBg = Render_CreateSolidBrush($COLOR_ERROR_OVERLAY_BG)
    _GDIPlus_GraphicsFillRect($hGfx, 0, 0, $iViewW, $iViewH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Borne basse de la zone d'accueil du panneau = haut des skills.
    Local $iTopRowX = 0, $iTopRowY = 0, $iSlotW = 0, $iSlotH = 0, $iSlotStep = 0, $iSkillCount = 0
    Hud_GetSkillRowMetrics($iTopRowX, $iTopRowY, $iSlotW, $iSlotH, $iSlotStep, $iSkillCount)
    Local $iZoneBottom = $iTopRowY
    If $iZoneBottom < 1 Or $iZoneBottom > $iViewH Then $iZoneBottom = $iViewH

    ; Panneau : 50% de large, hauteur dynamique selon le message enroule.
    Local $iPanelW = Int($iViewW * $ERROR_OVERLAY_PANEL_WIDTH_RATIO)
    Local $iInnerW = $iPanelW - (2 * $ERROR_OVERLAY_PANEL_PAD)
    If $iInnerW < 8 Then Return

    Local $sMsg = L10n_Get($g_sErrorOverlayKey)
    Local $iTextH = ErrorOverlay_MeasureCenteredWrappedTextHeight($hGfx, $sMsg, $iInnerW, $ERROR_OVERLAY_TEXT_SIZE)
    Local $iPanelH = $iTextH + (2 * $ERROR_OVERLAY_PANEL_PAD)

    Local $iPanelX = Int(($iViewW - $iPanelW) / 2)
    Local $iPanelY = Int(($iZoneBottom - $iPanelH) / 2)
    If $iPanelY < 0 Then $iPanelY = 0

    Local $hPanel = Render_CreateSolidBrush($COLOR_ERROR_OVERLAY_PANEL)
    _GDIPlus_GraphicsFillRect($hGfx, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $hPanel)
    _GDIPlus_BrushDispose($hPanel)

    ErrorOverlay_DrawCenteredWrappedText($hGfx, $sMsg, $iPanelX + $ERROR_OVERLAY_PANEL_PAD, _
            $iPanelY + $ERROR_OVERLAY_PANEL_PAD, $iInnerW, $ERROR_OVERLAY_TEXT_SIZE, 0xFFFFFFFF)
EndFunc

; Hauteur du texte $sText enroule sur $iW, centre horizontalement.
Func ErrorOverlay_MeasureCenteredWrappedTextHeight($hGfx, $sText, $iW, $iSize)
    If $g_hBigFontFamily = 0 Or $sText = "" Then Return 0
    Local $hFont = _GDIPlus_FontCreate($g_hBigFontFamily, $iSize, 0)
    If $hFont = 0 Then Return 0
    Local $hFmt = _GDIPlus_StringFormatCreate()
    _GDIPlus_StringFormatSetAlign($hFmt, 1) ; centre horizontal
    Local $tLayout = _GDIPlus_RectFCreate(0, 0, $iW, 4000)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGfx, $sText, $hFont, $tLayout, $hFmt)
    _GDIPlus_StringFormatDispose($hFmt)
    _GDIPlus_FontDispose($hFont)
    If Not IsArray($aInfo) Then Return 0
    Return Int(DllStructGetData($aInfo[0], "Height") + 0.5)
EndFunc

; Dessine $sText enroule sur $iW, centre horizontalement, a partir de ($iX,$iY).
Func ErrorOverlay_DrawCenteredWrappedText($hGfx, $sText, $iX, $iY, $iW, $iSize, $iColor)
    If $g_hBigFontFamily = 0 Or $sText = "" Then Return
    Local $hFont = _GDIPlus_FontCreate($g_hBigFontFamily, $iSize, 0)
    If $hFont = 0 Then Return
    Local $hFmt = _GDIPlus_StringFormatCreate()
    _GDIPlus_StringFormatSetAlign($hFmt, 1) ; centre horizontal
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iW, 4000)
    _GDIPlus_GraphicsDrawStringEx($hGfx, $sText, $hFont, $tLayout, $hFmt, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_StringFormatDispose($hFmt)
    _GDIPlus_FontDispose($hFont)
EndFunc
