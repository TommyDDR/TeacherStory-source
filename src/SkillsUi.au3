#include-once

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

    Local $iPanelX = Render_HudScaled(72)
    Local $iPanelY = $iHudY + Render_HudScaled(4)
    Local $iPanelWidth = Render_HudScaled(196)
    Local $iPanelHeight = Render_HudScaled(24)

    Local $hBrush = Render_CreateSolidBrush(0xB0181511)
    Local $hPen = _GDIPlus_PenCreate(0xC9E7D6A8, 1)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_GraphicsDrawRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth - 1, $iPanelHeight - 1, $hPen)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_PenDispose($hPen)

    Local $iTextX = $iPanelX + Render_HudScaled(4)
    Local $iTitleY = $iPanelY + Render_HudScaled(1)
    Local $iDescY = $iPanelY + Render_HudScaled(10)
    Local $iTextWidth = $iPanelWidth - Render_HudScaled(8)

    Local $sStatus = "Cout " & Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_COST]) & " | CD "
    Local $iCooldown = Skills_GetCooldownRemaining($iSkillId)
    If $iCooldown > 0 Then
        $sStatus &= Int($iCooldown)
    Else
        $sStatus &= "pret"
    EndIf
    If Skills_IsStudentTargetRequired($iSkillId) Then
        $sStatus &= " | cible eleve"
    ElseIf Skills_IsTableTargetRequired($iSkillId) Then
        $sStatus &= " | cible table"
    ElseIf Skills_IsRowTargetRequired($iSkillId) Then
        $sStatus &= " | cible rangee"
    ElseIf Skills_IsColumnTargetRequired($iSkillId) Then
        $sStatus &= " | cible colonne"
    ElseIf SkillsModel_TargetRequiresTwoStudents($g_aSkillCache[$iSkillIndex][$SKILL_DEF_TARGET_TYPE]) Then
        $sStatus &= " | 2 eleves"
    EndIf

    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_NAME]), $iTextX, $iTitleY, 1, 0xFFF8E8C2, 0xFF000000)
    Render_DrawSmallTextOnGraphics($hGraphics, String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_DESC]), $iTextX, $iDescY, 1, 0xFFF3F1E6, $iTextWidth, Render_HudScaled(12))
    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sStatus, $iPanelX + $iPanelWidth - Render_HudScaled(95), $iTitleY, 1, 0xFFD4E7F9, 0xFF000000)
EndFunc
