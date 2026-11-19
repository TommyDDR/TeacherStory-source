#include-once
#include <GDIPlus.au3>

; ============================================================================
; Surlignage de l'objet livre (issue #1211)
; ----------------------------------------------------------------------------
; _onBuy de L_Bought (Manager.hx l. 5317) : une fois le colis remis, l'icone de
; l'objet tourne (SkillRoulette_StartSlots) puis reste surlignee :
;
;     mainBar.getAction(id).setHighlight(true);
;
; setHighlight (ActionBar.hx l. 46) pose un halo bleu autour du bouton (liseré
; blanc interieur, GlowFilter 0x2FC6FF puis 0x41C0F1). Le surlignage tombe au
; MOUSE_OUT du bouton (a.highlight = false) : ici, quand la souris quitte
; l'icone apres l'avoir survolee. Il tombe aussi au changement de scene (la
; barre de l'original est reconstruite). Rien n'est persiste.
;
; Le halo est peint dans le cache HUD : chaque changement d'etat l'invalide.
;
; Il sert aussi au bouton « Ouvrir un cadeau » au retour d'une mission qui en a
; rapporte un (issue #1271) : un slot d'action ($HUD_SLOT_ACTION).
; ============================================================================

; Couleur du halo (GlowFilter 0x2FC6FF de setHighlight) et son epaisseur en px.
Global Const $HUD_ITEM_HIGHLIGHT_GLOW_RGB = 0x2FC6FF
Global Const $HUD_ITEM_HIGHLIGHT_GLOW_RINGS = 4

Global $g_iHudItemHighlight = -1
; Type du slot surligne ($HUD_SLOT_ITEM ou $HUD_SLOT_ACTION).
Global $g_iHudItemHighlightType = -1
Global $g_iHudItemHighlightSceneType = -1
; Vrai une fois la souris passee sur l'icone surlignee : en sortir l'eteint.
Global $g_bHudItemHighlightHovered = False
Global $g_hHudItemHighlightGlowBitmap = 0

Func HudItemHighlight_Set($iItemIndex, $iSlotType = $HUD_SLOT_ITEM)
    $g_iHudItemHighlight = Int($iItemIndex)
    $g_iHudItemHighlightType = Int($iSlotType)
    $g_iHudItemHighlightSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    $g_bHudItemHighlightHovered = False
    Render_InvalidateHudCache()
EndFunc

Func HudItemHighlight_Clear()
    If $g_iHudItemHighlight < 0 Then Return
    $g_iHudItemHighlight = -1
    $g_bHudItemHighlightHovered = False
    Render_InvalidateHudCache()
EndFunc

Func HudItemHighlight_IsOn($iItemIndex, $iSlotType = $HUD_SLOT_ITEM)
    If $g_iHudItemHighlight < 0 Or Int($iItemIndex) <> $g_iHudItemHighlight Then Return False
    If Int($iSlotType) <> $g_iHudItemHighlightType Then Return False
    Return (Int($g_tScene[$SCENE_ACTIVE_TYPE]) = $g_iHudItemHighlightSceneType)
EndFunc

; Appele a chaque resolution du survol du HUD (Hud_UpdateHover).
Func HudItemHighlight_TrackHover($iHoverType, $iHoverIndex)
    If $g_iHudItemHighlight < 0 Then Return
    If Int($g_tScene[$SCENE_ACTIVE_TYPE]) <> $g_iHudItemHighlightSceneType Then
        HudItemHighlight_Clear()
        Return
    EndIf
    Local $bOver = ($iHoverType = $g_iHudItemHighlightType And Int($iHoverIndex) = $g_iHudItemHighlight)
    If $bOver Then
        $g_bHudItemHighlightHovered = True
    ElseIf $g_bHudItemHighlightHovered Then
        HudItemHighlight_Clear()
    EndIf
EndFunc

; Halo autour du fond de slot d'objet, centre sur le slot ($iX, $iY : coin du
; slot dans le graphics cible).
Func Render_DrawHudItemHighlightGlowToGraphics($hGraphics, $iX, $iY)
    Local $hGlow = Render_GetHudItemHighlightGlowAsset()
    If $hGraphics = 0 Or $hGlow = 0 Then Return
    Local $iSize = Render_HudScaled(20)
    Local $iGlowW = _GDIPlus_ImageGetWidth($hGlow)
    Local $iGlowH = _GDIPlus_ImageGetHeight($hGlow)
    ; Copie PARGB (issue #1039).
    _GDIPlus_GraphicsDrawImageRect($hGraphics, Render_GetGlowBlitBitmap($hGlow), _
            $iX - Int(($iGlowW - $iSize) / 2), $iY - Int(($iGlowH - $iSize) / 2), $iGlowW, $iGlowH)
EndFunc

Func Render_GetHudItemHighlightGlowAsset()
    If $g_hHudItemHighlightGlowBitmap <> 0 Then Return $g_hHudItemHighlightGlowBitmap
    If $g_aAssets[$ASSET_HUD_ITEM_BG] = 0 Then Return 0
    Local $hSource = Render_CreateHudScaledAssetBitmap($ASSET_HUD_ITEM_BG)
    If $hSource = 0 Then Return 0
    Local $aKernel = Render_BuildGlowKernelOffsets($HUD_ITEM_HIGHLIGHT_GLOW_RINGS, $HUD_ITEM_HIGHLIGHT_GLOW_RGB, True)
    $g_hHudItemHighlightGlowBitmap = Render_CreateGlowBitmapFromSource($hSource, $aKernel, $HUD_ITEM_HIGHLIGHT_GLOW_RINGS, 24)
    _GDIPlus_BitmapDispose($hSource)
    If $g_hHudItemHighlightGlowBitmap <> 0 Then Render_RegisterDisposer("HudItemHighlight_DisposeGlow")
    Return $g_hHudItemHighlightGlowBitmap
EndFunc

Func HudItemHighlight_DisposeGlow()
    If $g_hHudItemHighlightGlowBitmap = 0 Then Return
    Render_DisposeGlowBitmap($g_hHudItemHighlightGlowBitmap)
    $g_hHudItemHighlightGlowBitmap = 0
EndFunc
