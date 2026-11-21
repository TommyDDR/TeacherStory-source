#include-once

; Popup d'achat au budget (issues #693, #1198).
; Une liste de lignes cliquables ancree a la tete de James (pointe/ancre a gauche,
; corps a droite), terminee par une ligne « Annuler ». Quatre achats passent par
; elle :
;   - objet vide du HUD (Hud_HandleLeftClick) : deux packs (pack_1/cost_1 et
;     pack_2/cost_2, en base items). BuyMore ajoute la quantite du pack a l'objet
;     et debite son cout du budget ;
;   - « Plus de choix » : 2 actions de plus pour le tour (BuyMoreSlots), demande
;     au premier achat du cours seulement (Skills_RequestMoreChoices) ;
;   - engager un assistant pour le cours suivant (ChooseHelperCost) ;
;   - changer les assistants proposes (RerollHelpers).
; Budget insuffisant => message d'erreur _Err_NotEnoughMoney, rien n'est debite.
; Les couts des trois derniers achats vivent dans BudgetRules.au3.
; Modale : gardee dans Game_HandleInput (comme ErrorOverlay). Rendue dans la game
; view (meme repere que le HUD et l'ancre de tete de James), sous l'ErrorOverlay.

; Ce que la popup vend. $BUY_POPUP_KIND_NONE = fermee.
Global Enum _
        $BUY_POPUP_KIND_NONE = 0, _
        $BUY_POPUP_KIND_ITEM, _
        $BUY_POPUP_KIND_MORE_SLOTS, _
        $BUY_POPUP_KIND_CHOOSE_HELPER, _
        $BUY_POPUP_KIND_REROLL_HELPERS

Global $g_iBuyPopupKind = $BUY_POPUP_KIND_NONE
; Objet HUD (0..2) pour un achat d'objet, slot d'assistant pour un engagement.
Global $g_iBuyPopupArg = -1
Global $g_iBuyPopupHoverRow = -1    ; ligne survolee, -1 = aucune

; Achat d'objet : pack 1, pack 2, annuler. Les autres achats : confirmer, annuler.
Global Const $BUY_POPUP_MAX_ROWS = 3
Global Const $BUY_POPUP_ROW_PACK1 = 0
Global Const $BUY_POPUP_ROW_PACK2 = 1

Global Const $BUY_POPUP_BG_COLOR = 0xFF223849       ; fond de la popup
Global Const $BUY_POPUP_HOVER_COLOR = 0xFFAF5146    ; fond d'une ligne survolee
Global Const $BUY_POPUP_TEXT_COLOR = $COLOR_WHITE
Global Const $BUY_POPUP_BORDER_COLOR = $COLOR_WHITE   ; liseré blanc

Func BuyPopup_IsOpen()
    Return ($g_iBuyPopupKind <> $BUY_POPUP_KIND_NONE)
EndFunc

; Ouverture commune : une seule popup a la fois, la nouvelle remplace l'ancienne.
Func BuyPopup_OpenKind($iKind, $iArg = -1)
    $g_iBuyPopupKind = $iKind
    $g_iBuyPopupArg = $iArg
    $g_iBuyPopupHoverRow = -1
    ; query() : SBANK.bip01().play(0.5) a l'ouverture (issue #1342).
    Sound_PlayUiBip()
    ; Tutoriel (issue #1204) : query() vide la file des bulles.
    Tutorial_FlushQueue()
    Return True
EndFunc

; Achat d'un objet du HUD ($iItemIndex 0..2).
Func BuyPopup_Open($iItemIndex)
    Return BuyPopup_OpenKind($BUY_POPUP_KIND_ITEM, $iItemIndex)
EndFunc

; « Plus de choix » : 2 actions de plus pour ce tour.
Func BuyPopup_OpenMoreSlots()
    Return BuyPopup_OpenKind($BUY_POPUP_KIND_MORE_SLOTS)
EndFunc

; Engager l'assistant du slot $iAssistantSlot pour le cours suivant.
Func BuyPopup_OpenChooseHelper($iAssistantSlot)
    Return BuyPopup_OpenKind($BUY_POPUP_KIND_CHOOSE_HELPER, $iAssistantSlot)
EndFunc

; Changer les assistants proposes.
Func BuyPopup_OpenRerollHelpers()
    Return BuyPopup_OpenKind($BUY_POPUP_KIND_REROLL_HELPERS)
EndFunc

Func BuyPopup_Close()
    $g_iBuyPopupKind = $BUY_POPUP_KIND_NONE
    $g_iBuyPopupArg = -1
    $g_iBuyPopupHoverRow = -1
EndFunc

; Identifiant en base de l'objet en cours d'achat, ou -1.
Func BuyPopup_GetItemId()
    If $g_iBuyPopupKind <> $BUY_POPUP_KIND_ITEM Then
        Return -1
    EndIf
    Return Items_GetActiveDefinitionIdByHudIndex($g_iBuyPopupArg)
EndFunc

; Nombre de lignes de la popup ouverte, « Annuler » comprise (toujours la
; derniere).
Func BuyPopup_GetRowCount()
    Switch $g_iBuyPopupKind
        Case $BUY_POPUP_KIND_NONE
            Return 0
        Case $BUY_POPUP_KIND_ITEM
            Return $BUY_POPUP_MAX_ROWS
    EndSwitch
    Return 2
EndFunc

Func BuyPopup_GetCancelRow()
    Return BuyPopup_GetRowCount() - 1
EndFunc

; Cout en budget de la ligne de confirmation d'un achat sans pack.
Func BuyPopup_GetKindCost($iKind)
    Switch $iKind
        Case $BUY_POPUP_KIND_MORE_SLOTS
            Return $BUDGET_COST_MORE_SLOTS
        Case $BUY_POPUP_KIND_CHOOSE_HELPER
            Return $BUDGET_COST_CHOOSE_HELPER
        Case $BUY_POPUP_KIND_REROLL_HELPERS
            Return $BUDGET_COST_REROLL_HELPERS
    EndSwitch
    Return 0
EndFunc

; Texte i18n de la ligne de confirmation d'un achat sans pack. Le marqueur
; _{budget} y est encore : BuyPopup_GetRowText le normalise.
Func BuyPopup_GetKindLabel($iKind)
    Local $mParams[]
    $mParams["cost"] = BuyPopup_GetKindCost($iKind)
    Switch $iKind
        Case $BUY_POPUP_KIND_MORE_SLOTS
            Return L10n_Get("BuyMoreSlots", $mParams)
        Case $BUY_POPUP_KIND_CHOOSE_HELPER
            Return L10n_Get("ChooseHelperCost", $mParams)
        Case $BUY_POPUP_KIND_REROLL_HELPERS
            Return L10n_Get("RerollHelpers", $mParams)
    EndSwitch
    Return ""
EndFunc

; Texte i18n et donnees d'une ligne. Retourne le texte a dessiner (marqueur
; _{budget} normalise en token inline {budget}, pose par le rendu tokenise), et
; remplit par reference la quantite du pack (achat d'objet seulement) et le cout.
Func BuyPopup_GetRowText($iRow, ByRef $iQty, ByRef $iCost)
    $iQty = 0
    $iCost = 0

    If $iRow = BuyPopup_GetCancelRow() Then
        Return L10n_Get("Cancel")
    EndIf

    If $g_iBuyPopupKind <> $BUY_POPUP_KIND_ITEM Then
        $iCost = BuyPopup_GetKindCost($g_iBuyPopupKind)
        Return Render_ExpandBudgetMarker(BuyPopup_GetKindLabel($g_iBuyPopupKind))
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
    Return Render_ExpandBudgetMarker(L10n_Get("BuyMore", $mParams))
EndFunc

; Geometrie de la popup, partagee par le rendu et les hit-tests. Renvoie False si
; rien a afficher. $aRowY, par reference : une entree par ligne
; (BuyPopup_GetRowCount).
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

    ; Le cochon du token {budget} depasse la hauteur d'une ligne de texte.
    Local $iPigH = Render_GetInlineTokenIconHeight("{budget}")
    If $iPigH > $iRowH Then
        $iRowH = $iPigH
    EndIf

    ; Largeur de contenu = plus longue ligne, icones inline comprises.
    Local $iRowCount = BuyPopup_GetRowCount()
    Local $iContentW = 0
    For $iRow = 0 To $iRowCount - 1
        Local $iQty = 0, $iCost = 0
        Local $sText = BuyPopup_GetRowText($iRow, $iQty, $iCost)
        Local $iRowW = SkillsUi_MeasureTokenizedSmallTextWidth($hGfx, $sText, $FONT_SMALL)
        If $iRowW > $iContentW Then
            $iContentW = $iRowW
        EndIf
    Next

    $iPanelW = $iContentW + ($iPad * 2)
    $iPanelH = ($iRowH * $iRowCount) + ($iPad * 2)

    ; Ancre au bord droit de la tete de James ; la chrome pose la popup a droite.
    Local $iHeadX = 0, $iHeadY = 0
    Teacher_GetHeadAnchorScreenPoint($iHeadX, $iHeadY)
    Local $iAnchorX = $iHeadX + Render_ScaledOffset(13)   ; bord droit du sprite de James
    Local $iPointerY = 0
    Render_ComputePopupLateralPlacement($iAnchorX, $iHeadY, $iPanelW, $iPanelH, $POPUP_POINTER_LEFT, _
            $iPanelX, $iPanelY, $iPointerY)

    ReDim $aRowY[$iRowCount]
    For $iRow = 0 To $iRowCount - 1
        $aRowY[$iRow] = $iPanelY + $iPad + ($iRow * $iRowH)
    Next
    Return True
EndFunc

; Ligne sous le curseur, ou -1. Reutilise la geometrie partagee.
Func BuyPopup_GetRowAt($iMouseX, $iMouseY)
    If Not BuyPopup_IsOpen() Then
        Return -1
    EndIf
    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[$BUY_POPUP_MAX_ROWS], $iRowH = 0
    If Not BuyPopup_ComputeLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, _
            $aRowY, $iRowH) Then
        Return -1
    EndIf
    If $iMouseX < $iPanelX Or $iMouseX > $iPanelX + $iPanelW Then
        Return -1
    EndIf
    For $iRow = 0 To UBound($aRowY) - 1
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
; Un clic sur une autre ligne achete (ou affiche l'erreur de budget insuffisant).
Func BuyPopup_HandleClick($iMouseX, $iMouseY)
    If Not BuyPopup_IsOpen() Then
        Return False
    EndIf

    Local $iRow = BuyPopup_GetRowAt($iMouseX, $iMouseY)
    If $iRow < 0 Or $iRow = BuyPopup_GetCancelRow() Then
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
        BuyPopup_Close()
        Return True
    EndIf

    ; Ligne choisie : « SBANK.actionSend().play(0.5); overrideCB(i); » (query,
    ; Manager.hx l. 3633), avant le son d'envoi de l'action elle-meme.
    ActionLock_PlayQueryChoiceSfx()

    If $g_iBuyPopupKind = $BUY_POPUP_KIND_ITEM Then
        Return BuyPopup_ConfirmItem($iRow)
    EndIf

    ; Achat sans pack : la popup se ferme a la validation, puis l'action verifie
    ; elle-meme le budget et le debite (un refus passe par l'overlay d'erreur).
    Local $iKind = $g_iBuyPopupKind
    Local $iArg = $g_iBuyPopupArg
    BuyPopup_Close()
    ; Choix valide : l'action part (sendAction de l'original, issue #1291).
    ActionLock_NotifyActionSent()
    Switch $iKind
        Case $BUY_POPUP_KIND_MORE_SLOTS
            Skills_BuyMoreChoices()
        Case $BUY_POPUP_KIND_CHOOSE_HELPER
            StaffRoom_HireAssistantSlot($iArg)
        Case $BUY_POPUP_KIND_REROLL_HELPERS
            StaffRoom_BuyAssistantReroll()
    EndSwitch
    Return True
EndFunc

; Validation d'un pack d'objet (ligne $iRow) : le budget part tout de suite, les
; objets arrivent avec le livreur.
Func BuyPopup_ConfirmItem($iRow)
    Local $iItemIndex = $g_iBuyPopupArg
    Local $iQty = 0, $iCost = 0
    BuyPopup_GetRowText($iRow, $iQty, $iCost)
    If $iQty <= 0 Then
        BuyPopup_Close()
        Return True
    EndIf

    ; Le budget part tout de suite ; la quantite, elle, est livree par le livreur
    ; (US #830), en classe comme hors classe (issue #1211), et creditee a la
    ; remise du colis. Repli si la mise en scene ne peut pas jouer : credit
    ; immediat.
    If Not Budget_Spend($iCost) Then
        ErrorOverlay_Show("_Err_NotEnoughMoney")
        Return True
    EndIf
    ; Achat valide : l'action part, avec son son d'envoi (sendAction(TAction.Buy),
    ; issues #1291 et #1342).
    ActionLock_OnActionSent()
    If Not Livreur_TryStart($iItemIndex, $iQty, BuyPopup_GetItemId()) Then
        Scene_SetProfItemCount($iItemIndex, Scene_GetProfItemCount($iItemIndex) + $iQty)
        Sound_PlaySfx("assets/sounds/sfx/85__SFX_grabItem.wav")
    EndIf
    BuyPopup_Close()
    Return True
EndFunc

Func BuyPopup_Render($hGfx)
    If Not BuyPopup_IsOpen() Or $hGfx = 0 Then
        Return
    EndIf

    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[$BUY_POPUP_MAX_ROWS], $iRowH = 0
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

    ; Le liseré (pen 1px aligne a l'interieur) occupe le pixel de bord du panneau :
    ; on inset le fond hover de cette epaisseur pour ne pas le recouvrir.
    Local $iBorder = 1

    For $iRow = 0 To UBound($aRowY) - 1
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

        Local $iQty = 0, $iCost = 0
        Local $sText = BuyPopup_GetRowText($iRow, $iQty, $iCost)
        Local $iTextW = SkillsUi_MeasureTokenizedSmallTextWidth($hGfx, $sText, $FONT_SMALL)
        Local $iTextX = $iPanelX + $iPad
        ; Rendu tokenise : l'icone budget est posee dans le fil du texte.
        SkillsUi_DrawTokenizedSmallText($hGfx, $sText, $iTextX, $iRowY, $FONT_SMALL, _
                $BUY_POPUP_TEXT_COLOR, $iTextW + ($SMALL_TEXT_PADDING_X * 2))
    Next
EndFunc
