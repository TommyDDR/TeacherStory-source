#include-once

; Popup d'achat d'objet (issue #693).
; Au clic sur « achat » d'un objet vide du HUD (Hud_HandleLeftClick), on ouvre
; cette popup ancree a la tete de James (pointe/ancre a gauche, corps a droite)
; au lieu d'ajouter directement une quantite fixe. Elle propose deux packs
; (pack_1/cost_1 et pack_2/cost_2, en base items) et une annulation :
;   - BuyMore : ajoute la quantite du pack a l'objet et debite son cout du budget.
;               Budget insuffisant => message d'erreur _Err_NotEnoughMoney.
;   - Cancel  : ferme la popup sans rien changer.
; Modale : gardee dans Game_HandleInput (comme ErrorOverlay). Rendue dans la game
; view (meme repere que le HUD et l'ancre de tete de James), sous l'ErrorOverlay.

Global $g_iBuyPopupItemIndex = -1   ; -1 = fermee, sinon index d'objet HUD (0..2)
Global $g_iBuyPopupHoverRow = -1    ; ligne survolee (0=pack1, 1=pack2, 2=cancel)

Global Const $BUY_POPUP_ROW_COUNT = 3
Global Const $BUY_POPUP_ROW_PACK1 = 0
Global Const $BUY_POPUP_ROW_PACK2 = 1
Global Const $BUY_POPUP_ROW_CANCEL = 2

Global Const $BUY_POPUP_BG_COLOR = 0xFF223849       ; fond de la popup
Global Const $BUY_POPUP_HOVER_COLOR = 0xFFAF5146    ; fond d'une ligne survolee
Global Const $BUY_POPUP_TEXT_COLOR = 0xFFFFFFFF
Global Const $BUY_POPUP_BORDER_COLOR = 0xFFFFFFFF   ; liseré blanc

Func BuyPopup_IsOpen()
    Return ($g_iBuyPopupItemIndex >= 0)
EndFunc

Func BuyPopup_Open($iItemIndex)
    $g_iBuyPopupItemIndex = $iItemIndex
    $g_iBuyPopupHoverRow = -1
    Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
    Return True
EndFunc

Func BuyPopup_Close()
    $g_iBuyPopupItemIndex = -1
    $g_iBuyPopupHoverRow = -1
EndFunc

; Identifiant en base de l'objet en cours d'achat, ou -1.
Func BuyPopup_GetItemId()
    If Not BuyPopup_IsOpen() Then
        Return -1
    EndIf
    Return Items_GetActiveDefinitionIdByHudIndex($g_iBuyPopupItemIndex)
EndFunc

; Texte i18n et donnees d'une ligne. Retourne le texte a dessiner (marqueur
; _{budget} deja retire), et remplit par reference le pack, sa quantite, son cout
; et le flag cochon (icone budget affichee en fin de ligne).
Func BuyPopup_GetRowText($iRow, ByRef $iQty, ByRef $iCost, ByRef $bPig)
    $iQty = 0
    $iCost = 0
    $bPig = False

    If $iRow = $BUY_POPUP_ROW_CANCEL Then
        Return L10n_Get("Cancel")
    EndIf

    Local $iItemId = BuyPopup_GetItemId()
    If $iItemId < 0 Then
        Return ""
    EndIf

    Local $iPackNum = ($iRow = $BUY_POPUP_ROW_PACK2) ? 2 : 1
    $iQty = Items_GetBuyQtyByIdAndPack($iItemId, $iPackNum)
    $iCost = Items_GetBuyCostByIdAndPack($iItemId, $iPackNum)

    Local $mParams[]
    $mParams["n"] = $iQty
    $mParams["cost"] = $iCost
    Local $sText = L10n_Get("BuyMore", $mParams)
    If StringInStr($sText, "_{budget}") > 0 Then
        $bPig = True
        $sText = StringReplace($sText, "_{budget}", "")
    EndIf
    Return $sText
EndFunc

; Geometrie de la popup, partagee par le rendu et les hit-tests. Renvoie False si
; rien a afficher. $iRowY / $iRowH tableaux [$BUY_POPUP_ROW_COUNT] par reference.
; Le placement (popup a droite de la tete de James, pointe a gauche) est delegue
; a Render_ComputePopupLateralPlacement pour rester coherent avec le rendu de la
; chrome de popup partagee (Render_DrawPopupChrome, cote $POPUP_POINTER_LEFT).
Func BuyPopup_ComputeLayout($hGfx, ByRef $iPanelX, ByRef $iPanelY, ByRef $iPanelW, ByRef $iPanelH, _
        ByRef $aRowY, ByRef $iRowH)
    If Not BuyPopup_IsOpen() Then
        Return False
    EndIf

    Local $iPad = Render_ScaledOffset(4)
    Local $iLineHeight = SkillsUi_GetTokenizedSmallLineHeight($hGfx, $FONT_SMALL)
    $iRowH = $iLineHeight + ($SMALL_TEXT_PADDING_Y * 2)

    Local $iPigW = Render_GetAssetWidth($ASSET_WWW_PIG_XS)
    Local $iPigH = Render_GetAssetHeight($ASSET_WWW_PIG_XS)
    If $iPigW < 0 Then $iPigW = 0
    If $iPigH < 0 Then $iPigH = 0
    If $iPigH > $iRowH Then
        $iRowH = $iPigH
    EndIf

    ; Largeur de contenu = plus longue ligne (texte + icone budget eventuelle).
    Local $iContentW = 0
    For $iRow = 0 To $BUY_POPUP_ROW_COUNT - 1
        Local $iQty = 0, $iCost = 0, $bPig = False
        Local $sText = BuyPopup_GetRowText($iRow, $iQty, $iCost, $bPig)
        Local $iRowW = SkillsUi_MeasureSmallTextWidth($hGfx, $sText, $FONT_SMALL)
        If $bPig And $iPigW > 0 Then
            $iRowW += Render_ScaledOffset(2) + $iPigW
        EndIf
        If $iRowW > $iContentW Then
            $iContentW = $iRowW
        EndIf
    Next

    $iPanelW = $iContentW + ($iPad * 2)
    $iPanelH = ($iRowH * $BUY_POPUP_ROW_COUNT) + ($iPad * 2)

    ; Ancre au bord droit de la tete de James ; la chrome pose la popup a droite.
    Local $iHeadX = 0, $iHeadY = 0
    Teacher_GetHeadAnchorScreenPoint($iHeadX, $iHeadY)
    Local $iAnchorX = $iHeadX + Render_ScaledOffset(13)   ; bord droit du sprite de James
    Local $iPointerY = 0
    Render_ComputePopupLateralPlacement($iAnchorX, $iHeadY, $iPanelW, $iPanelH, $POPUP_POINTER_LEFT, _
            $iPanelX, $iPanelY, $iPointerY)

    ReDim $aRowY[$BUY_POPUP_ROW_COUNT]
    For $iRow = 0 To $BUY_POPUP_ROW_COUNT - 1
        $aRowY[$iRow] = $iPanelY + $iPad + ($iRow * $iRowH)
    Next
    Return True
EndFunc

; Ligne (0..2) sous le curseur, ou -1. Reutilise la geometrie partagee.
Func BuyPopup_GetRowAt($iMouseX, $iMouseY)
    If Not BuyPopup_IsOpen() Then
        Return -1
    EndIf
    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[$BUY_POPUP_ROW_COUNT], $iRowH = 0
    If Not BuyPopup_ComputeLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, _
            $aRowY, $iRowH) Then
        Return -1
    EndIf
    If $iMouseX < $iPanelX Or $iMouseX > $iPanelX + $iPanelW Then
        Return -1
    EndIf
    For $iRow = 0 To $BUY_POPUP_ROW_COUNT - 1
        If $iMouseY >= $aRowY[$iRow] And $iMouseY < $aRowY[$iRow] + $iRowH Then
            Return $iRow
        EndIf
    Next
    Return -1
EndFunc

Func BuyPopup_UpdateHover($iMouseX, $iMouseY)
    If Not BuyPopup_IsOpen() Then
        Return
    EndIf
    $g_iBuyPopupHoverRow = BuyPopup_GetRowAt($iMouseX, $iMouseY)
EndFunc

; Clic modal : consomme toujours le clic. Un clic hors popup ou sur Cancel ferme.
; Un clic sur un pack achete (ou affiche l'erreur de budget insuffisant).
Func BuyPopup_HandleClick($iMouseX, $iMouseY)
    If Not BuyPopup_IsOpen() Then
        Return False
    EndIf

    Local $iRow = BuyPopup_GetRowAt($iMouseX, $iMouseY)
    If $iRow < 0 Or $iRow = $BUY_POPUP_ROW_CANCEL Then
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
        BuyPopup_Close()
        Return True
    EndIf

    Local $iItemIndex = $g_iBuyPopupItemIndex
    Local $iQty = 0, $iCost = 0, $bPig = False
    BuyPopup_GetRowText($iRow, $iQty, $iCost, $bPig)
    If $iQty <= 0 Then
        BuyPopup_Close()
        Return True
    EndIf

    If Int($g_tScene[$SCENE_PROF_BUDGET]) < $iCost Then
        ErrorOverlay_Show("_Err_NotEnoughMoney")
        Return True
    EndIf

    $g_tScene[$SCENE_PROF_BUDGET] = Int($g_tScene[$SCENE_PROF_BUDGET]) - $iCost
    Scene_SetProfItemCount($iItemIndex, Scene_GetProfItemCount($iItemIndex) + $iQty)
    Sound_PlaySfx("assets/sounds/sfx/85__SFX_grabItem.wav")
    BuyPopup_Close()
    Return True
EndFunc

Func BuyPopup_Render($hGfx)
    If Not BuyPopup_IsOpen() Or $hGfx = 0 Then
        Return
    EndIf

    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[$BUY_POPUP_ROW_COUNT], $iRowH = 0
    If Not BuyPopup_ComputeLayout($hGfx, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aRowY, $iRowH) Then
        Return
    EndIf

    Local $iPad = Render_ScaledOffset(4)

    ; Fond + pointe laterale via la chrome de popup partagee (bord gauche : popup
    ; a droite de James), liseré blanc. La chrome recalcule le meme placement que
    ; BuyPopup_ComputeLayout (Render_ComputePopupLateralPlacement).
    Local $iHeadX = 0, $iHeadY = 0
    Teacher_GetHeadAnchorScreenPoint($iHeadX, $iHeadY)
    Local $iAnchorX = $iHeadX + Render_ScaledOffset(13)
    Local $iOutX = 0, $iOutY = 0, $bBelow = False, $iPointerX = 0
    Render_DrawPopupChrome($hGfx, $iAnchorX, $iHeadY, $iPanelW, $iPanelH, $BUY_POPUP_BG_COLOR, _
            $iOutX, $iOutY, $bBelow, $iPointerX, $BUY_POPUP_BORDER_COLOR, False, 0, $POPUP_POINTER_LEFT)

    Local $iPigW = Render_GetAssetWidth($ASSET_WWW_PIG_XS)
    Local $iPigH = Render_GetAssetHeight($ASSET_WWW_PIG_XS)
    If $iPigW < 0 Then $iPigW = 0
    If $iPigH < 0 Then $iPigH = 0

    ; Le liseré (pen 1px aligne a l'interieur) occupe le pixel de bord du panneau :
    ; on inset le fond hover de cette epaisseur pour ne pas le recouvrir.
    Local $iBorder = 1

    For $iRow = 0 To $BUY_POPUP_ROW_COUNT - 1
        Local $iRowY = $aRowY[$iRow]
        If $iRow = $g_iBuyPopupHoverRow Then
            Local $iHoverX = $iPanelX + $iBorder
            Local $iHoverW = $iPanelW - (2 * $iBorder)
            Local $iHoverTop = $iRowY
            If $iHoverTop < $iPanelY + $iBorder Then $iHoverTop = $iPanelY + $iBorder
            Local $iHoverBottom = $iRowY + $iRowH
            If $iHoverBottom > $iPanelY + $iPanelH - $iBorder Then $iHoverBottom = $iPanelY + $iPanelH - $iBorder
            Local $hHover = Render_CreateSolidBrush($BUY_POPUP_HOVER_COLOR)
            _GDIPlus_GraphicsFillRect($hGfx, $iHoverX, $iHoverTop, $iHoverW, $iHoverBottom - $iHoverTop, $hHover)
            _GDIPlus_BrushDispose($hHover)
        EndIf

        Local $iQty = 0, $iCost = 0, $bPig = False
        Local $sText = BuyPopup_GetRowText($iRow, $iQty, $iCost, $bPig)
        Local $iTextW = SkillsUi_MeasureSmallTextWidth($hGfx, $sText, $FONT_SMALL)
        Local $iTextX = $iPanelX + $iPad
        Render_DrawSmallTextOnGraphics($hGfx, $sText, $iTextX, $iRowY, $FONT_SMALL, $BUY_POPUP_TEXT_COLOR, _
                $iTextW + ($SMALL_TEXT_PADDING_X * 2), $iRowH)

        If $bPig And $iPigW > 0 And $iPigH > 0 Then
            Local $iPigX = $iTextX + $SMALL_TEXT_PADDING_X + $iTextW + Render_ScaledOffset(2)
            Local $iPigY = $iRowY + Int(($iRowH - $iPigH) / 2)
            _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$ASSET_WWW_PIG_XS], $iPigX, $iPigY, $iPigW, $iPigH)
        EndIf
    Next
EndFunc
