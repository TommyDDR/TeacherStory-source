#include-once

Global Const $SKILLS_UI_POPUP_WIDTH = 100
Global Const $SKILLS_UI_POPUP_NAME_COLOR = 0xFF94A6B7
Global Const $SKILLS_UI_POPUP_TEXT_COLOR = 0xFFFFFFFF
Global Const $SKILLS_UI_POPUP_BG_COLOR = 0xFF000000

Func SkillsUi_GetFocusedSkillId()
    If $g_iHudHoverType = $HUD_SLOT_SKILL Then
        Return Skills_GetHudSlotSkillId($g_iHudHoverIndex)
    EndIf
    If $g_iHudHoverType = $HUD_SLOT_ACTION Then
        Return Skills_GetHudActionSlotSkillId($g_iHudHoverIndex)
    EndIf
    If $g_iHudHoverType = $HUD_SLOT_SKILL_ADD Then
        Return Skills_GetHudAddSlotSkillId()
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_SKILL Then
        Return Skills_GetHudSlotSkillId($g_iHudSelectedIndex)
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_ACTION Then
        Return Skills_GetHudActionSlotSkillId($g_iHudSelectedIndex)
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_SKILL_ADD Then
        Return Skills_GetHudAddSlotSkillId()
    EndIf

    Return -1
EndFunc

Func SkillsUi_GetFocusedSkillSlot(ByRef $iType, ByRef $iIndex)
    If $g_iHudHoverType = $HUD_SLOT_SKILL Or $g_iHudHoverType = $HUD_SLOT_ACTION Or $g_iHudHoverType = $HUD_SLOT_SKILL_ADD Then
        $iType = $g_iHudHoverType
        $iIndex = $g_iHudHoverIndex
        Return True
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_SKILL Or $g_iHudSelectedType = $HUD_SLOT_ACTION Or $g_iHudSelectedType = $HUD_SLOT_SKILL_ADD Then
        $iType = $g_iHudSelectedType
        $iIndex = $g_iHudSelectedIndex
        Return True
    EndIf

    Return False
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
    Local $iPanelWidth = Render_HudScaled($SKILLS_UI_POPUP_WIDTH)
    Local $iTextWidth = $iPanelWidth - ($SMALL_TEXT_PADDING_X * 2)
    If $iTextWidth < Render_HudScaled(24) Then
        $iTextWidth = Render_HudScaled(24)
    EndIf

    Local $iNameHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sName, 1, $iTextWidth)
    Local $iDescHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sDesc, 1, $iTextWidth)
    Local $iPanelHeight = $iNameHeight + $iDescHeight
    Local $iSlotType = $HUD_SLOT_NONE
    Local $iSlotIndex = -1
    Local $iSlotX = 0
    Local $iSlotY = 0
    Local $iSlotWidth = 0
    Local $iSlotHeight = 0
    If Not SkillsUi_GetFocusedSkillSlot($iSlotType, $iSlotIndex) Then
        Return
    EndIf
    Hud_GetSlotRect($iSlotType, $iSlotIndex, $iSlotX, $iSlotY, $iSlotWidth, $iSlotHeight)
    $iSlotY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)

    Local $iPanelX = $iSlotX + Int(($iSlotWidth - $iPanelWidth) / 2)
    Local $iPanelY = $iSlotY - $iPanelHeight - Render_HudScaled(2)
    If $iPanelY < 0 Then
        $iPanelY = 0
    EndIf

    Local $hBrush = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    Local $iTextX = $iPanelX
    Local $iTitleY = $iPanelY
    Local $iDescY = $iTitleY + $iNameHeight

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
