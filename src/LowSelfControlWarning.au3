#include-once

; ============================================================================
;  LowSelfControlWarning.au3
;  Alerte de self-control bas (issue #820).
;
;  Quand le self-control de James tombe a $LOW_SELF_CONTROL_WARNING_THRESHOLD ou
;  moins, on invite le joueur a boire une Batoit via une popup « style XP »
;  (Render_DrawSimpleHelperPopupToGraphics) avec le fond d'alerte
;  ($COLOR_POPUP_WARNING_BG), ancree juste au-dessus du slot d'objet de soin du
;  HUD.
;
;  Meme patron temporise que l'alerte de fin de cours (TurnEndWarning.au3) :
;  Trigger arme la duree, Update la decremente chaque frame, DrawOverlay la
;  dessine tant qu'elle est active.
; ============================================================================

Global Const $LOW_SELF_CONTROL_WARNING_DURATION_MS = 3000
; Seuil de self-control (inclus) qui declenche l'alerte.
Global Const $LOW_SELF_CONTROL_WARNING_THRESHOLD = 5
; Index du slot d'objet de soin (Batoit) dans la rangee d'objets du HUD.
Global Const $LOW_SELF_CONTROL_WARNING_ITEM_SLOT = 0

Global $g_iLowSelfControlWarningRemainingMs = 0

; Arme la popup pour $LOW_SELF_CONTROL_WARNING_DURATION_MS. Appelee depuis
; Scene_AdjustProfHp a chaque franchissement du seuil vers le bas.
Func LowSelfControlWarning_Trigger()
    $g_iLowSelfControlWarningRemainingMs = $LOW_SELF_CONTROL_WARNING_DURATION_MS
EndFunc

; A appeler chaque frame en classe : decremente la duree et efface a expiration.
Func LowSelfControlWarning_Update()
    If $g_iLowSelfControlWarningRemainingMs <= 0 Then
        Return
    EndIf
    $g_iLowSelfControlWarningRemainingMs -= Int($g_tEngine[$ENGINE_DELTA_MS])
    If $g_iLowSelfControlWarningRemainingMs <= 0 Then
        $g_iLowSelfControlWarningRemainingMs = 0
    EndIf
EndFunc

; Efface immediatement l'alerte. Appelee au changement de scene : sinon le
; minuteur, mis a jour uniquement en classe, gele et l'alerte ressurgit au
; retour en cours (cf. TurnEndWarning_Reset, issue #577).
Func LowSelfControlWarning_Reset()
    $g_iLowSelfControlWarningRemainingMs = 0
EndFunc

; Overlay dessine par-dessus le HUD : popup ancree au-dessus du slot Batoit.
Func LowSelfControlWarning_DrawOverlay($hGraphics)
    If $g_iLowSelfControlWarningRemainingMs <= 0 Then
        Return
    EndIf

    ; La cle vient de l'export d'origine (docs/textes/*.bin) : son emphase est
    ; notee « **...** », que le markup couleur des popups ne connait pas. On la
    ; convertit en balise couleur avant le rendu.
    Local $sContent = Render_BoldMarkupToColorMarkup(L10n_Get("Tip_UsePotion"))

    ; Ancre = centre horizontal du slot d'objet de soin, sur son bord haut.
    Local $iSlotX = 0
    Local $iSlotY = 0
    Local $iSlotW = 0
    Local $iSlotH = 0
    Hud_GetSlotRect($HUD_SLOT_ITEM, $LOW_SELF_CONTROL_WARNING_ITEM_SLOT, $iSlotX, $iSlotY, $iSlotW, $iSlotH)

    Local $iAnchorX = $iSlotX + Int($iSlotW / 2)
    ; Meme alerte au meme endroit : son calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sKey = $sContent & "|" & $iAnchorX & "|" & $iSlotY
    If PopupAnim_ReuseLayer($hGraphics, "low_self_control_warning", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "low_self_control_warning")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iSlotY, $sContent, $COLOR_POPUP_WARNING_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 150)
    PopupAnim_EndLayer($hGraphics, "low_self_control_warning", False, $sKey)
EndFunc
