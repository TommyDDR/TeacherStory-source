#include-once

Global Const $SKILLS_UI_POPUP_WIDTH = 196
Global Const $SKILLS_UI_POPUP_PADDING = 5
Global Const $SKILLS_UI_POPUP_LINE_GAP = 2
Global Const $SKILLS_UI_POPUP_NAME_COLOR = 0xFF94A6B7
Global Const $SKILLS_UI_POPUP_TEXT_COLOR = 0xFFFFFFFF
Global Const $SKILLS_UI_POPUP_BG_COLOR = 0xFF000000

Func SkillsUi_GetFocusedSkillId()
    If $g_iHudSelectedType = $HUD_SLOT_SKILL Then
        Return Skills_GetHudSlotSkillId($g_iHudSelectedIndex)
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_ACTION Then
        Return Skills_GetHudActionSlotSkillId($g_iHudSelectedIndex)
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_SKILL_ADD Then
        Return Skills_GetHudAddSlotSkillId()
    EndIf
    If $g_iHudHoverType = $HUD_SLOT_SKILL Then
        Return Skills_GetHudSlotSkillId($g_iHudHoverIndex)
    EndIf
    If $g_iHudHoverType = $HUD_SLOT_ACTION Then
        Return Skills_GetHudActionSlotSkillId($g_iHudHoverIndex)
    EndIf
    If $g_iHudHoverType = $HUD_SLOT_SKILL_ADD Then
        Return Skills_GetHudAddSlotSkillId()
    EndIf

    Return -1
EndFunc

Func SkillsUi_DrawHudDetailsToGraphics($hGraphics, $iHudY)
    Local $iSkillId = SkillsUi_GetFocusedSkillId()
    If $iSkillId < 0 Then
        Return
    EndIf

    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        Return
    EndIf

    Local $sName = String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_NAME])
    Local $sDesc = String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_DESC])
    Local $iPanelX = Render_HudScaled(72)
    Local $iPanelY = $iHudY + Render_HudScaled(4)
    Local $iPanelWidth = Render_HudScaled($SKILLS_UI_POPUP_WIDTH)
    Local $iPanelPadding = Render_HudScaled($SKILLS_UI_POPUP_PADDING)
    Local $iLineGap = Render_HudScaled($SKILLS_UI_POPUP_LINE_GAP)
    Local $iTextWidth = $iPanelWidth - ($iPanelPadding * 2) - ($SMALL_TEXT_PADDING_X * 2)
    If $iTextWidth < Render_HudScaled(24) Then
        $iTextWidth = Render_HudScaled(24)
    EndIf

    Local $iNameHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sName, 1, $iTextWidth)
    Local $iDescHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sDesc, 1, $iTextWidth)
    Local $iPanelHeight = ($iPanelPadding * 2) + $iNameHeight + $iLineGap + $iDescHeight

    Local $hBrush = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    Local $iTextX = $iPanelX + $iPanelPadding
    Local $iTitleY = $iPanelY + $iPanelPadding
    Local $iDescY = $iTitleY + $iNameHeight + $iLineGap

    Render_DrawSmallTextOnGraphics($hGraphics, $sName, $iTextX, $iTitleY, 1, $SKILLS_UI_POPUP_NAME_COLOR, $iTextWidth, $iNameHeight)
    Render_DrawSmallTextOnGraphics($hGraphics, $sDesc, $iTextX, $iDescY, 1, $SKILLS_UI_POPUP_TEXT_COLOR, $iTextWidth, $iDescHeight)
EndFunc

Func SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sText, $iSize, $iLayoutWidth)
    If $g_hStringFormat = 0 Then
        Return Render_NormalizeFontSize($iSize) + ($SMALL_TEXT_PADDING_Y * 2)
    EndIf

    Local $hFont = Render_GetSmallFont($iSize)
    If $hFont = 0 Then
        Return Render_NormalizeFontSize($iSize) + ($SMALL_TEXT_PADDING_Y * 2)
    EndIf

    Local $tLayout = _GDIPlus_RectFCreate(0, 0, $iLayoutWidth, 1000)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    If @error Or Not IsArray($aInfo) Then
        Return Render_NormalizeFontSize($iSize) + ($SMALL_TEXT_PADDING_Y * 2)
    EndIf

    Return Int(DllStructGetData($aInfo[0], "Height") + 0.5) + ($SMALL_TEXT_PADDING_Y * 2)
EndFunc
