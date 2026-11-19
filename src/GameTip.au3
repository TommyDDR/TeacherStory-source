#include-once

; ============================================================================
;  GameTip.au3
;  Alertes de jeu : gameTip / pointAt de l'original (issue #1291).
;
;  Deux alertes : la fin du cours approche ($GAME_TIP_TIME, cle Tip_TimeWarning,
;  ancienne « alerte de fin de cours » de l'issue #533) et le self-control est
;  bas ($GAME_TIP_HEAL, cle Tip_UsePotion, issue #820). Elles remplacent
;  TurnEndWarning.au3 et LowSelfControlWarning.au3, qui les affichaient trois
;  secondes puis les effacaient.
;
;  Comme dans l'original (Manager.hx l. 2994 et 3055, regles dans
;  GameTipRules.au3) :
;    - une alerte par sujet et par cours, une seule en attente a la fois ;
;    - elle s'affiche 600 ms apres le debut du tour, quand le joueur a la main ;
;    - elle arrive en glissant de 20 px vers le bas en 500 ms ;
;    - elle reste jusqu'au clic sur la bulle, ou jusqu'a l'action suivante ;
;    - sur un cours recharge, une alerte deja due ne s'affiche plus.
;
;  « L'action suivante » est l'envoi d'une action par le joueur, comme le
;  hidePointer de sendAction : ActionLock_NotifyActionSent, par ou passent tous
;  les envois, appelle GameTip_Hide.
;
;  La bulle est une popup du jeu (Render_DrawSimpleHelperPopupToGraphics), ancree
;  sur l'element vise comme avant, avec le fond et l'emphase de pointAt.
; ============================================================================

; var col = 0x572033 (pointAt) ; stf.setBoldTag("<font color='0xFFC600'>", ...).
Global Const $COLOR_GAME_TIP_BG = 0xFF572033
Global Const $GAME_TIP_BOLD_MARKUP = "[0xFFC600]"
; stf.setSize(200, 500), a notre echelle : largeur des anciennes alertes.
Global Const $GAME_TIP_MAX_WIDTH = 150
; Index du slot d'objet de soin (Batoit) dans la rangee d'objets du HUD.
Global Const $GAME_TIP_HEAL_ITEM_SLOT = 0

; Sujets deja annonces dans le cours (cd.hasSet(key, 999999)).
Global $g_aGameTipSeen[$GAME_TIP_COUNT] = [False, False]
; Alerte en attente du debut du tour (delayedTip) et son attente cumulee.
Global $g_iGameTipPending = $GAME_TIP_NONE
Global $g_fGameTipWaitMs = 0
; Alerte affichee (curPointer), le temps ecoule depuis son apparition (pour le
; glissement d'entree) et son rectangle a l'ecran, pour le clic.
Global $g_iGameTipVisible = $GAME_TIP_NONE
Global $g_fGameTipShownMs = 0
Global $g_aGameTipRect[4] = [0, 0, 0, 0]

; gameTip(key, ...) : demande une alerte. Sans effet si une autre attend deja ou
; si ce sujet a deja ete annonce dans le cours.
Func GameTip_Request($iKind)
    If $iKind < 0 Or $iKind >= $GAME_TIP_COUNT Then Return
    If Not GameTipRules_Accepts($g_iGameTipPending, $g_aGameTipSeen[$iKind]) Then Return
    $g_aGameTipSeen[$iKind] = True
    $g_iGameTipPending = $iKind
    $g_fGameTipWaitMs = 0
EndFunc

; hidePointer() : la bulle affichee s'en va.
Func GameTip_Hide()
    $g_iGameTipVisible = $GAME_TIP_NONE
EndFunc

; Changement de scene : tout repart a neuf, sujets annonces compris -- un cours,
; une page de l'original. Sans cette remise a plat une alerte en attente
; ressortirait au cours suivant (cf. issue #577).
Func GameTip_Reset()
    For $i = 0 To $GAME_TIP_COUNT - 1
        $g_aGameTipSeen[$i] = False
    Next
    $g_iGameTipPending = $GAME_TIP_NONE
    $g_fGameTipWaitMs = 0
    $g_iGameTipVisible = $GAME_TIP_NONE
EndFunc

; Cours repris d'une sauvegarde : les sujets dont le seuil est deja franchi sont
; consommes, comme par le rejeu des actions de l'original. A appeler une fois
; l'etat du cours relu.
Func GameTip_OnCourseLoaded()
    GameTip_Reset()
    If Not Scene_IsSchool() Or Not Mission_HasActive() Then Return
    For $i = 0 To $GAME_TIP_COUNT - 1
        $g_aGameTipSeen[$i] = GameTipRules_IsSeenOnLoad($i, Mission_GetRemainingRounds(), $g_tScene[$SCENE_PROF_HP])
    Next
EndFunc

; A appeler chaque frame en classe.
Func GameTip_Update()
    If $g_iGameTipVisible <> $GAME_TIP_NONE Then
        $g_fGameTipShownMs += $g_tEngine[$ENGINE_DELTA_MS]
    EndIf

    If $g_iGameTipPending = $GAME_TIP_NONE Then Return
    $g_fGameTipWaitMs = GameTipRules_AdvanceWait($g_fGameTipWaitMs, $g_tEngine[$ENGINE_DELTA_MS], Hud_AreInteractionsLocked())
    If Not GameTipRules_IsWaitOver($g_fGameTipWaitMs) Then Return

    ; pointAt remplace la bulle en place.
    $g_iGameTipVisible = $g_iGameTipPending
    $g_fGameTipShownMs = 0
    $g_iGameTipPending = $GAME_TIP_NONE
    $g_fGameTipWaitMs = 0
EndFunc

; Clic sur la bulle : elle se ferme et le clic est consomme (cancelClick).
Func GameTip_HandleClick($iMouseX, $iMouseY)
    If $g_iGameTipVisible = $GAME_TIP_NONE Then Return False
    If $g_aGameTipRect[2] <= 0 Or $g_aGameTipRect[3] <= 0 Then Return False
    If $iMouseX < $g_aGameTipRect[0] Or $iMouseX >= $g_aGameTipRect[0] + $g_aGameTipRect[2] Then Return False
    If $iMouseY < $g_aGameTipRect[1] Or $iMouseY >= $g_aGameTipRect[1] + $g_aGameTipRect[3] Then Return False
    GameTip_Hide()
    Return True
EndFunc

; Texte de l'alerte, en markup couleur des popups. Les cles viennent de l'export
; d'origine (docs/textes/*.bin) : leur emphase est notee « **...** » et leurs
; « _ » sont les espaces insecables de l'export, convertis au rendu plutot que de
; diverger de l'export.
Func GameTip_GetContent($iKind)
    Local $sContent = ""
    If $iKind = $GAME_TIP_TIME Then
        ; Tx.Tip_TimeWarning({_n:3}) : le seuil, pas le nombre de tours restants.
        $sContent = StringReplace(L10n_Get("Tip_TimeWarning", __L10n_P("n", $GAME_TIP_TIME_TURNS)), "_", " ")
    ElseIf $iKind = $GAME_TIP_HEAL Then
        $sContent = L10n_Get("Tip_UsePotion")
    EndIf
    Return Render_BoldMarkupToColorMarkup($sContent, $GAME_TIP_BOLD_MARKUP)
EndFunc

; Point vise par l'alerte : le compteur de tours du HUD, ou le slot de l'objet de
; soin. La popup n'est pas centree sur l'ancre quand elle deborderait : le
; pointeur, lui, reste sur l'element.
Func GameTip_GetAnchor($iKind, ByRef $iAnchorX, ByRef $iAnchorY)
    If $iKind = $GAME_TIP_TIME Then
        $iAnchorX = Render_HudScaled(302.5)
        $iAnchorY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled(30)
        Return
    EndIf
    Local $iSlotX = 0, $iSlotY = 0, $iSlotW = 0, $iSlotH = 0
    Hud_GetSlotRect($HUD_SLOT_ITEM, $GAME_TIP_HEAL_ITEM_SLOT, $iSlotX, $iSlotY, $iSlotW, $iSlotH)
    $iAnchorX = $iSlotX + Int($iSlotW / 2)
    $iAnchorY = $iSlotY
EndFunc

; Overlay dessine par-dessus le HUD.
Func GameTip_DrawOverlay($hGraphics)
    If $g_iGameTipVisible = $GAME_TIP_NONE Then Return

    Local $sContent = GameTip_GetContent($g_iGameTipVisible)
    If $sContent = "" Then Return
    Local $iAnchorX = 0, $iAnchorY = 0
    GameTip_GetAnchor($g_iGameTipVisible, $iAnchorX, $iAnchorY)
    ; Glissement d'entree : la bulle part plus haut et descend sur son ancre.
    $iAnchorY -= Int(GameTipRules_SlideRemaining($g_fGameTipShownMs) * Render_HudScaled($GAME_TIP_SLIDE_HUD_PX))

    ; Meme alerte au meme endroit : son calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193). Le rectangle retenu au dernier
    ; dessin reste donc celui de la bulle. Pendant le glissement l'ancre bouge,
    ; donc la cle aussi : le calque est redessine, une demi-seconde durant.
    Local $sKey = $sContent & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "game_tip", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "game_tip")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sContent, $COLOR_GAME_TIP_BG, False, _
            $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, $GAME_TIP_MAX_WIDTH)
    Local $iRectX = 0, $iRectY = 0, $iRectW = 0, $iRectH = 0
    Render_GetLastHelperPopupRect($iRectX, $iRectY, $iRectW, $iRectH)
    $g_aGameTipRect[0] = $iRectX
    $g_aGameTipRect[1] = $iRectY
    $g_aGameTipRect[2] = $iRectW
    $g_aGameTipRect[3] = $iRectH
    PopupAnim_EndLayer($hGraphics, "game_tip", False, $sKey)
EndFunc
