#include-once

Global Const $SKILLS_UI_POPUP_WIDTH = 105
Global Const $SKILLS_UI_POPUP_NAME_COLOR = 0xFF94A6B7
Global Const $SKILLS_UI_POPUP_TEXT_COLOR = $COLOR_WHITE
Global Const $SKILLS_UI_POPUP_BG_COLOR = $COLOR_BLACK

; Cache des popups de detail au survol des skills. Le contenu (fond + nom +
; description tokenisee) ne depend que du skill et de la largeur, mais son rendu
; mesure chaque mot via GDI+ MeasureString — bien trop couteux a refaire chaque
; frame. On stocke donc TOUS les popups deja affiches, indexes par id de skill :
; au survol, on lit le cache et on ne le construit que s'il n'existe pas encore.
; Colonnes : skillId, bitmap, graphics, largeur, hauteur.
Global Enum $SKILLS_UI_POPUP_ID = 0, $SKILLS_UI_POPUP_BMP, $SKILLS_UI_POPUP_GFX, $SKILLS_UI_POPUP_W, $SKILLS_UI_POPUP_H, $SKILLS_UI_POPUP_FIELDS
Global $g_aSkillsUiPopupCache[0][$SKILLS_UI_POPUP_FIELDS]

Func SkillsUi_GetFocusedSkillId()
    If $g_iHudHoverType = $HUD_SLOT_SKILL Then
        Return Skills_GetHudSlotSkillId($g_iHudHoverIndex)
    EndIf
    If $g_iHudHoverType = $HUD_SLOT_ACTION Then
        ; Hors classe, seuls les boutons « Changer les assistants » et « Ouvrir
        ; un cadeau » sont des skills : les autres slots d'action sont des
        ; assistants, qui ont leur popup.
        If Scene_IsRestRoom() Then
            If XmasGift_IsSlot($g_iHudHoverIndex) Then Return XmasGift_GetSkillId()
            Return (StaffRoom_IsRerollSlot($g_iHudHoverIndex) ? StaffRoom_GetRerollSkillId() : -1)
        EndIf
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

; Vrai si un skill/action selectionne attend une cible eleve (phase de ciblage).
Func SkillsUi_IsTargetingStudent()
    Return Skills_IsSelectedHudSkillAwaitingStudentTarget() Or _
            Skills_IsSelectedHudActionSkillAwaitingStudentTarget() Or _
            Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget()
EndFunc

; Vrai si la souris survole effectivement un slot de skill/action/ajout du HUD.
Func SkillsUi_IsHoveringHudSkillSlot()
    Return $g_iHudHoverType = $HUD_SLOT_SKILL Or _
            $g_iHudHoverType = $HUD_SLOT_ACTION Or _
            $g_iHudHoverType = $HUD_SLOT_SKILL_ADD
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
    ; Pendant le ciblage d'une cible eleve (skill/action selectionne en attente),
    ; ne pas garder la popup affichee a cause de la selection : on ne l'affiche que
    ; si la souris survole effectivement un slot du HUD (issue #439). Le titre du
    ; skill suit deja le curseur dans ce cas (US #437).
    If SkillsUi_IsTargetingStudent() And Not SkillsUi_IsHoveringHudSkillSlot() Then
        Return
    EndIf

    ; Case au cadenas cliquee (issue #1269) : l'infobulle « depensez du budget »
    ; remplace la popup du skill tant que la souris reste sur la case.
    If Skills_IsLockedSlotTipShown() Then
        Local $iTipX = 0, $iTipY = 0, $iTipW = 0, $iTipH = 0
        Hud_GetSlotRect($HUD_SLOT_SKILL, $g_iHudHoverIndex, $iTipX, $iTipY, $iTipW, $iTipH)
        $iTipY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)
        Render_DrawHudTipPopupToGraphics($hGraphics, L10n_Get("LockedSlotTip"), $iTipX + Int($iTipW / 2), $iTipY, "hud_lockedslottip")
        Return
    EndIf

    Local $iSkillId = SkillsUi_GetFocusedSkillId()
    If $iSkillId < 0 Then
        Return
    EndIf

    Local $iPanelWidth = 0
    Local $iPanelHeight = 0
    Local $iEntry = SkillsUi_ResolvePopupEntry($hGraphics, $iSkillId, $iPanelWidth, $iPanelHeight)
    If $iEntry < 0 Then
        Return
    EndIf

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

    PopupAnim_BlitBitmapHud($hGraphics, "hud_skill", $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_BMP], $iPanelX, $iPanelY)
EndFunc

; Popup d'action au survol d'un objet de la rest room (issue #427) : meme contenu
; que le popup HUD, mais ancre sur la souris (centre horizontalement, 20px dessous)
; et suivant le curseur tant qu'on survole l'objet (canape/copies/ordinateur).
Func SkillsUi_DrawRestRoomWorldHoverPopupToGraphics($hGraphics)
    Local $iSkillId = $g_iRestRoomHoveredActionSkillId
    If $iSkillId < 0 Then
        Return
    EndIf

    Local $iPanelWidth = 0
    Local $iPanelHeight = 0
    Local $iEntry = SkillsUi_ResolvePopupEntry($hGraphics, $iSkillId, $iPanelWidth, $iPanelHeight)
    If $iEntry < 0 Then
        Return
    EndIf

    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iPanelX = $iMouseX - Int($iPanelWidth / 2)
    Local $iPanelY = $iMouseY + Render_HudScaled(15)

    ; Clamp dans la zone logique pour ne pas deborder sous le bord droit/bas.
    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iPanelWidth
    If $iPanelX > $iMaxX Then
        $iPanelX = $iMaxX
    EndIf
    If $iPanelX < 0 Then
        $iPanelX = 0
    EndIf
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $iPanelHeight
    If $iPanelY > $iMaxY Then
        $iPanelY = $iMaxY
    EndIf
    If $iPanelY < 0 Then
        $iPanelY = 0
    EndIf

    PopupAnim_BlitBitmapHud($hGraphics, "restroom_skill", $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_BMP], $iPanelX, $iPanelY)
EndFunc

; Resout (et construit a la demande) l'entree de cache du popup pour un skill.
; Renvoie l'index de cache (-1 si echec) et remonte largeur/hauteur du panneau.
Func SkillsUi_ResolvePopupEntry($hGraphics, $iSkillId, ByRef $iPanelWidth, ByRef $iPanelHeight)
    $iPanelWidth = 0
    $iPanelHeight = 0

    Local $iSkillIndex = Skills_GetIndexById($iSkillId)
    If $iSkillIndex < 0 Then
        Return -1
    EndIf

    $iPanelWidth = Render_HudScaled($SKILLS_UI_POPUP_WIDTH)
    Local $iTextWidth = $iPanelWidth - ($SMALL_TEXT_PADDING_X * 2)
    If $iTextWidth < Render_HudScaled(24) Then
        $iTextWidth = Render_HudScaled(24)
    EndIf

    ; Lecture du cache (un popup par skill, construit a la demande).
    Local $iEntry = SkillsUi_EnsurePopupCache($hGraphics, $iSkillIndex, $iSkillId, $iPanelWidth, $iTextWidth)
    If $iEntry < 0 Then
        Return -1
    EndIf

    $iPanelHeight = Int($g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_H])
    Return $iEntry
EndFunc

; Retourne l'index du popup en cache pour ce skill, en le construisant s'il
; n'existe pas encore (ou si la largeur a change). -1 en cas d'echec.
Func SkillsUi_EnsurePopupCache($hGraphics, $iSkillIndex, $iSkillId, $iPanelWidth, $iTextWidth)
    For $i = 0 To UBound($g_aSkillsUiPopupCache) - 1
        If Int($g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_ID]) = $iSkillId Then
            If $g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_BMP] <> 0 And Int($g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_W]) = $iPanelWidth Then
                Return $i
            EndIf
            ; Largeur changee (rescale HUD) : on reconstruit cette entree.
            SkillsUi_BuildPopupEntry($hGraphics, $i, $iSkillIndex, $iSkillId, $iPanelWidth, $iTextWidth)
            Return ($g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_BMP] <> 0 ? $i : -1)
        EndIf
    Next

    Local $iN = UBound($g_aSkillsUiPopupCache)
    ReDim $g_aSkillsUiPopupCache[$iN + 1][$SKILLS_UI_POPUP_FIELDS]
    $g_aSkillsUiPopupCache[$iN][$SKILLS_UI_POPUP_ID] = $iSkillId
    $g_aSkillsUiPopupCache[$iN][$SKILLS_UI_POPUP_BMP] = 0
    $g_aSkillsUiPopupCache[$iN][$SKILLS_UI_POPUP_GFX] = 0
    SkillsUi_BuildPopupEntry($hGraphics, $iN, $iSkillIndex, $iSkillId, $iPanelWidth, $iTextWidth)
    Return ($g_aSkillsUiPopupCache[$iN][$SKILLS_UI_POPUP_BMP] <> 0 ? $iN : -1)
EndFunc

; Rend le contenu du popup (fond + nom + description) dans le bitmap de l'entree,
; en coordonnees locales (0,0). (Re)cree le bitmap a la bonne taille.
Func SkillsUi_BuildPopupEntry($hGraphics, $iEntry, $iSkillIndex, $iSkillId, $iPanelWidth, $iTextWidth)
    Local $sName = String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_NAME])
    Local $sDesc = Skills_ResolveDescValueTokens(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_DESC]))

    Local $iNameHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sName, 1, $iTextWidth)
    Local $iDescHeight = SkillsUi_MeasureTokenizedSmallTextHeight($hGraphics, $sDesc, 1, $iTextWidth)
    Local $iPanelHeight = $iNameHeight + $iDescHeight
    If $iPanelHeight < 1 Then
        $iPanelHeight = 1
    EndIf

    ; Libere l'eventuel ancien bitmap de l'entree avant d'en recreer un.
    If $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_GFX] <> 0 Then
        _GDIPlus_GraphicsDispose($g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_GFX])
        $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_GFX] = 0
    EndIf
    If $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_BMP] <> 0 Then
        _GDIPlus_BitmapDispose($g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_BMP])
        $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_BMP] = 0
    EndIf

    Local $hGfx = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iPanelWidth, $iPanelHeight, $hGfx)
    If $hBitmap = 0 Then
        Return
    EndIf
    ; Sous-ensemble de modes (pas d'InterpolationMode) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetPixelOffsetMode($hGfx, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hGfx, $TEXT_RENDER_HINT)

    Local $hBrush = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hGfx, 0, 0, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    Local $iDescY = $iNameHeight - Render_HudScaled(2)
    Render_DrawSmallTextOnGraphics($hGfx, $sName, 0, 0, 1, $SKILLS_UI_POPUP_NAME_COLOR, $iTextWidth, $iNameHeight)
    SkillsUi_DrawTokenizedSmallText($hGfx, $sDesc, 0, $iDescY, 1, $SKILLS_UI_POPUP_TEXT_COLOR, $iTextWidth)

    $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_ID] = $iSkillId
    $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_BMP] = $hBitmap
    $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_GFX] = $hGfx
    $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_W] = $iPanelWidth
    $g_aSkillsUiPopupCache[$iEntry][$SKILLS_UI_POPUP_H] = $iPanelHeight
EndFunc

Func SkillsUi_DisposePopupCache()
    For $i = 0 To UBound($g_aSkillsUiPopupCache) - 1
        If $g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_GFX] <> 0 Then
            _GDIPlus_GraphicsDispose($g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_GFX])
            $g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_GFX] = 0
        EndIf
        If $g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_BMP] <> 0 Then
            _GDIPlus_BitmapDispose($g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_BMP])
            $g_aSkillsUiPopupCache[$i][$SKILLS_UI_POPUP_BMP] = 0
        EndIf
    Next
    ReDim $g_aSkillsUiPopupCache[0][$SKILLS_UI_POPUP_FIELDS]
EndFunc

Func SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sText, $iSize, $iLayoutWidth)
    If $g_hStringFormat = 0 Then
        Return Render_NormalizeFontSize($iSize) + ($SMALL_TEXT_PADDING_Y * 2)
    EndIf

    Local $hFont = Render_GetSmallFont($iSize)
    If $hFont = 0 Then
        Return Render_NormalizeFontSize($iSize) + ($SMALL_TEXT_PADDING_Y * 2)
    EndIf

    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, $iLayoutWidth, 1000, $fW, $fH) Then
        Return Render_NormalizeFontSize($iSize) + ($SMALL_TEXT_PADDING_Y * 2)
    EndIf

    Return Int($fH + 0.5) + ($SMALL_TEXT_PADDING_Y * 2)
EndFunc

Func SkillsUi_MeasureTokenizedSmallTextHeight($hGraphics, $sText, $iSize, $iLayoutWidth)
    Return SkillsUi_LayoutTokenizedSmallText($hGraphics, $sText, 0, 0, $iSize, 0, $iLayoutWidth, False)
EndFunc

Func SkillsUi_DrawTokenizedSmallText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth)
    SkillsUi_LayoutTokenizedSmallText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth, True)
EndFunc

Func SkillsUi_LayoutTokenizedSmallText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth, $bDraw)
    Local $iLineHeight = SkillsUi_GetTokenizedSmallLineHeight($hGraphics, $iSize)
    Local $iCursorX = $iX + $SMALL_TEXT_PADDING_X
    Local $iCursorY = $iY + $SMALL_TEXT_PADDING_Y
    Local $iLineStartX = $iCursorX
    Local $iContentRight = $iLineStartX + $iLayoutWidth
    Local $sNormalizedText = StringReplace(StringReplace(String($sText), @CRLF, @LF), @CR, @LF)
    Local $aLines = StringSplit($sNormalizedText, @LF, 1)

    If Not IsArray($aLines) Then
        If $bDraw Then
            Render_DrawSmallTextOnGraphics($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $iLayoutWidth, $iLineHeight + ($SMALL_TEXT_PADDING_Y * 2))
        EndIf
        Return $iLineHeight + ($SMALL_TEXT_PADDING_Y * 2)
    EndIf

    For $iLine = 1 To $aLines[0]
        Local $aParts = StringRegExp($aLines[$iLine], "(\{life2\}|\{life\}|\{boredom\}|\{budget\}|[^{}]+)", 3)
        If IsArray($aParts) Then
            For $i = 0 To UBound($aParts) - 1
                Local $sPart = $aParts[$i]
                Local $iTokenWidth = Render_GetInlineTokenIconWidth($sPart)
                If $iTokenWidth > 0 Then
                    If $iCursorX + $iTokenWidth > $iContentRight Then
                        $iCursorX = $iLineStartX
                        $iCursorY += $iLineHeight
                    EndIf
                    If $bDraw Then
                        ; Planche life/ennui : decalage historique d'1 px. Le cochon
                        ; ({budget}, 23x17) depasse la ligne, on le centre dessus.
                        Local $iTokenY = $iCursorY + 1
                        Local $iTokenH = Render_GetInlineTokenIconHeight($sPart)
                        If $iTokenH > $iLineHeight Then
                            $iTokenY = $iCursorY + Int(($iLineHeight - $iTokenH) / 2)
                        EndIf
                        Render_DrawInlineTokenIcon($hGraphics, $sPart, $iCursorX, $iTokenY)
                    EndIf
                    $iCursorX += $iTokenWidth
                    ContinueLoop
                EndIf

                Local $aWords = StringRegExp($sPart, "\S+\h*|\h+", 3)
                If Not IsArray($aWords) Then
                    Local $aFallbackWords[1]
                    $aFallbackWords[0] = $sPart
                    $aWords = $aFallbackWords
                EndIf

                For $j = 0 To UBound($aWords) - 1
                    Local $sWord = $aWords[$j]
                    Local $iWordWidth = SkillsUi_MeasureSmallTextWidth($hGraphics, $sWord, $iSize)
                    If StringStripWS($sWord, 8) = "" Then
                        If $iCursorX = $iLineStartX Then
                            ContinueLoop
                        EndIf
                    ElseIf $iCursorX > $iLineStartX And $iCursorX + $iWordWidth > $iContentRight Then
                        $iCursorX = $iLineStartX
                        $iCursorY += $iLineHeight
                    EndIf

                    If StringStripWS($sWord, 8) = "" And $iCursorX = $iLineStartX Then
                        ContinueLoop
                    EndIf

                    If $bDraw Then
                        Render_DrawSmallTextOnGraphics($hGraphics, $sWord, $iCursorX - $SMALL_TEXT_PADDING_X, $iCursorY - $SMALL_TEXT_PADDING_Y, $iSize, $iColor, $iWordWidth + ($SMALL_TEXT_PADDING_X * 2), $iLineHeight + ($SMALL_TEXT_PADDING_Y * 2))
                    EndIf
                    $iCursorX += $iWordWidth
                Next
            Next
        EndIf

        If $iLine < $aLines[0] Then
            $iCursorX = $iLineStartX
            $iCursorY += $iLineHeight
        ElseIf $iCursorX < $iLineStartX Then
            $iCursorX = $iLineStartX
        EndIf
    Next

    Return ($iCursorY - $iY) + $iLineHeight + $SMALL_TEXT_PADDING_Y
EndFunc

Func SkillsUi_GetTokenizedSmallLineHeight($hGraphics, $iSize)
    Local $aMeasure = Render_MeasureSmallText($hGraphics, "Ag", $iSize)
    Local $iLineHeight = 0
    If IsArray($aMeasure) Then
        $iLineHeight = Int($aMeasure[1]) - ($SMALL_TEXT_PADDING_Y * 2)
    EndIf
    If $iLineHeight < 11 Then
        $iLineHeight = 11
    EndIf
    Return $iLineHeight
EndFunc

; Largeur d'une phrase a icones inline tenant sur une ligne : les tokens comptent
; pour la largeur de leur icone, pas pour celle de leurs accolades.
Func SkillsUi_MeasureTokenizedSmallTextWidth($hGraphics, $sText, $iSize)
    Local $aParts = StringRegExp($sText, "(\{life2\}|\{life\}|\{boredom\}|\{budget\}|[^{}]+)", 3)
    If Not IsArray($aParts) Then
        Return SkillsUi_MeasureSmallTextWidth($hGraphics, $sText, $iSize)
    EndIf

    Local $iWidth = 0
    For $i = 0 To UBound($aParts) - 1
        Local $iTokenWidth = Render_GetInlineTokenIconWidth($aParts[$i])
        If $iTokenWidth > 0 Then
            $iWidth += $iTokenWidth
        Else
            $iWidth += SkillsUi_MeasureSmallTextWidth($hGraphics, $aParts[$i], $iSize)
        EndIf
    Next
    Return $iWidth
EndFunc

Func SkillsUi_MeasureSmallTextWidth($hGraphics, $sText, $iSize)
    If $g_hStringFormat = 0 Then
        Return StringLen($sText) * Render_NormalizeFontSize($iSize)
    EndIf

    Local $hFont = Render_GetSmallFont($iSize)
    If $hFont = 0 Then
        Return StringLen($sText) * Render_NormalizeFontSize($iSize)
    EndIf

    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, 1000, 100, $fW, $fH) Then
        Return StringLen($sText) * Render_NormalizeFontSize($iSize)
    EndIf

    Return Int($fW + 0.5)
EndFunc
