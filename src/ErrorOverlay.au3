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

    ; Marqueur _{budget} (icone cochon) : rendu sur une ligne, texte + icone
    ; centres, gere par une passe dediee (le rendu enroule ne substitue pas les
    ; icones inline). Cf. BuyTip / popup d'objet dans le HUD.
    If StringInStr($sMsg, "_{budget}") > 0 Then
        ErrorOverlay_RenderPanelWithBudget($hGfx, $sMsg, $iViewW, $iZoneBottom, $iPanelW)
        Return
    EndIf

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

; Rend le message sur une seule ligne, texte + icone cochon (marqueur _{budget})
; centres dans le panneau. Le panneau s'elargit au besoin (borne a la vue) pour
; contenir la ligne. Les deux fragments de texte (avant / apres le marqueur) sont
; dessines alignes a gauche, l'icone entre les deux, le tout centre verticalement.
Func ErrorOverlay_RenderPanelWithBudget($hGfx, $sMsg, $iViewW, $iZoneBottom, $iPanelW)
    Local $iMarkerPos = StringInStr($sMsg, "_{budget}")
    Local $sBefore = StringLeft($sMsg, $iMarkerPos - 1)
    Local $sAfter = StringMid($sMsg, $iMarkerPos + StringLen("_{budget}"))

    Local $iBeforeW = 0, $iBeforeH = 0
    Local $iAfterW = 0, $iAfterH = 0
    ErrorOverlay_MeasureBigText($hGfx, $sBefore, $ERROR_OVERLAY_TEXT_SIZE, $iBeforeW, $iBeforeH)
    ErrorOverlay_MeasureBigText($hGfx, $sAfter, $ERROR_OVERLAY_TEXT_SIZE, $iAfterW, $iAfterH)

    Local $iPigW = Render_GetAssetWidth($ASSET_WWW_PIG_XS)
    Local $iPigH = Render_GetAssetHeight($ASSET_WWW_PIG_XS)
    If $iPigW < 0 Then $iPigW = 0
    If $iPigH < 0 Then $iPigH = 0

    Local $iTextH = ($iBeforeH > $iAfterH) ? $iBeforeH : $iAfterH
    Local $iLineH = ($iTextH > $iPigH) ? $iTextH : $iPigH
    Local $iTotalW = $iBeforeW + $iPigW + $iAfterW

    ; Panneau : au moins la largeur par defaut, elargi si la ligne deborde.
    Local $iPanelWFinal = $iPanelW
    If $iTotalW + (2 * $ERROR_OVERLAY_PANEL_PAD) > $iPanelWFinal Then
        $iPanelWFinal = $iTotalW + (2 * $ERROR_OVERLAY_PANEL_PAD)
    EndIf
    If $iPanelWFinal > $iViewW Then $iPanelWFinal = $iViewW

    Local $iPanelH = $iLineH + (2 * $ERROR_OVERLAY_PANEL_PAD)
    Local $iPanelX = Int(($iViewW - $iPanelWFinal) / 2)
    Local $iPanelY = Int(($iZoneBottom - $iPanelH) / 2)
    If $iPanelY < 0 Then $iPanelY = 0

    Local $hPanel = Render_CreateSolidBrush($COLOR_ERROR_OVERLAY_PANEL)
    _GDIPlus_GraphicsFillRect($hGfx, $iPanelX, $iPanelY, $iPanelWFinal, $iPanelH, $hPanel)
    _GDIPlus_BrushDispose($hPanel)

    Local $iStartX = $iPanelX + Int(($iPanelWFinal - $iTotalW) / 2)
    Local $iCenterY = $iPanelY + $ERROR_OVERLAY_PANEL_PAD + Int($iLineH / 2)

    ErrorOverlay_DrawLeftText($hGfx, $sBefore, $iStartX, $iCenterY - Int($iBeforeH / 2), $ERROR_OVERLAY_TEXT_SIZE, 0xFFFFFFFF)
    If $iPigW > 0 And $iPigH > 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$ASSET_WWW_PIG_XS], _
                $iStartX + $iBeforeW, $iCenterY - Int($iPigH / 2), $iPigW, $iPigH)
    EndIf
    ErrorOverlay_DrawLeftText($hGfx, $sAfter, $iStartX + $iBeforeW + $iPigW, $iCenterY - Int($iAfterH / 2), $ERROR_OVERLAY_TEXT_SIZE, 0xFFFFFFFF)
EndFunc

; Mesure d'un fragment de texte "big" sur une seule ligne (largeur/hauteur).
Func ErrorOverlay_MeasureBigText($hGfx, $sText, $iSize, ByRef $iW, ByRef $iH)
    $iW = 0
    $iH = 0
    If $g_hBigFontFamily = 0 Or $sText = "" Then Return
    Local $hFont = _GDIPlus_FontCreate($g_hBigFontFamily, $iSize, 0)
    If $hFont = 0 Then Return
    Local $hFmt = _GDIPlus_StringFormatCreate()
    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 4000, 4000)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGfx, $sText, $hFont, $tLayout, $hFmt)
    _GDIPlus_StringFormatDispose($hFmt)
    _GDIPlus_FontDispose($hFont)
    If Not IsArray($aInfo) Then Return
    $iW = Int(DllStructGetData($aInfo[0], "Width") + 0.5)
    $iH = Int(DllStructGetData($aInfo[0], "Height") + 0.5)
EndFunc

; Dessine un fragment de texte "big" aligne a gauche a partir de ($iX, $iY).
Func ErrorOverlay_DrawLeftText($hGfx, $sText, $iX, $iY, $iSize, $iColor)
    If $g_hBigFontFamily = 0 Or $sText = "" Then Return
    Local $hFont = _GDIPlus_FontCreate($g_hBigFontFamily, $iSize, 0)
    If $hFont = 0 Then Return
    Local $hFmt = _GDIPlus_StringFormatCreate()
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, 4000, 4000)
    _GDIPlus_GraphicsDrawStringEx($hGfx, $sText, $hFont, $tLayout, $hFmt, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_StringFormatDispose($hFmt)
    _GDIPlus_FontDispose($hFont)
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
