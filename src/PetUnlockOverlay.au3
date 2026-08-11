#include-once

; Overlay de deblocage d'action de chouchou (issue #764).
; Meme chrome que l'overlay d'erreur (ErrorOverlay.au3) : assombrissement de
; toute la zone de jeu + panneau centre entre le haut de la zone et le haut des
; skills, ferme par un clic n'importe ou (garde modale dans Game_HandleInput).
; Contrairement a l'ErrorOverlay il ne joue aucun son : ce n'est pas une erreur,
; et le son du buff Chouchou vient d'etre joue.
;
; Contenu : la valeur i18n "PetActionUnlocked" est decoupee sur "|" en trois
; blocs empiles.
;   1. haut   : phrase de deblocage (::mood:: = nom du caractere)
;   2. milieu : icone du skill ({petAction}) + 10 px + nom du skill (::name::)
;   3. bas    : description du skill (::desc::), tokens {life}/{boredom} inclus
; Les trois blocs sont alignes a gauche (defaut de Render_DrawWrappedText).
; Les couleurs des blocs viennent du markup [0xRRGGBB] de la cle : rien n'est
; code en dur ici, changer une couleur = editer lang/fr/ui.txt.
;
; Perf : le panneau (textes + icone) est rendu une fois dans un bitmap cache,
; puis blitte a chaque frame. Sans ca, chaque frame ou l'overlay est ouvert
; refait les mesures GDI+ et le rendu enroule des trois blocs.

Global $g_iPetUnlockOverlayCharacterId = -1   ; -1 = ferme, sinon caractere debloque

Global $g_hPetUnlockOverlayPanelBmp = 0
Global $g_sPetUnlockOverlayPanelKey = ""
Global $g_iPetUnlockOverlayPanelW = 0
Global $g_iPetUnlockOverlayPanelH = 0

; Les trois blocs sont en big.ttf : ces tailles sont des tailles GDI+ brutes
; (points), pas l'echelle indexee de small.ttf (cf. Render_NormalizeFontSize).
Global Const $PET_UNLOCK_PANEL_WIDTH_RATIO = 0.5
Global Const $PET_UNLOCK_PANEL_PAD = 14        ; marge interne du panneau (px game view)
Global Const $PET_UNLOCK_TITLE_SIZE = 14       ; phrase de deblocage, comme l'ErrorOverlay
Global Const $PET_UNLOCK_SKILL_NAME_SIZE = 36  ; nom du skill : plus gros que la phrase
Global Const $PET_UNLOCK_DESC_SIZE = 14        ; description : meme rendu que la phrase
Global Const $PET_UNLOCK_ICON_TEXT_GAP = 10    ; espace icone -> nom du skill
Global Const $PET_UNLOCK_BLOCK_GAP = 10        ; espace entre les trois blocs
Global Const $PET_UNLOCK_PET_ACTION_TOKEN = "{petAction}"

Func PetUnlockOverlay_IsOpen()
    Return ($g_iPetUnlockOverlayCharacterId >= 0)
EndFunc

Func PetUnlockOverlay_Show($iCharacterId)
    $g_iPetUnlockOverlayCharacterId = Int($iCharacterId)
EndFunc

Func PetUnlockOverlay_Close()
    $g_iPetUnlockOverlayCharacterId = -1
EndFunc

Func PetUnlockOverlay_Render($hGfx)
    If Not PetUnlockOverlay_IsOpen() Then Return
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

    Local $iPanelW = Int($iViewW * $PET_UNLOCK_PANEL_WIDTH_RATIO)
    PetUnlockOverlay_EnsurePanelCache($hGfx, $iPanelW, $iViewW)
    If $g_hPetUnlockOverlayPanelBmp = 0 Then Return

    Local $iPanelX = Int(($iViewW - $g_iPetUnlockOverlayPanelW) / 2)
    Local $iPanelY = Int(($iZoneBottom - $g_iPetUnlockOverlayPanelH) / 2)
    If $iPanelY < 0 Then $iPanelY = 0

    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hPetUnlockOverlayPanelBmp, $iPanelX, $iPanelY, _
            $g_iPetUnlockOverlayPanelW, $g_iPetUnlockOverlayPanelH)
EndFunc

; Construit (ou reutilise) le bitmap du panneau. Cle de cache = caractere affiche
; + son skill de chouchou tire au sort (US #822 : le meme caractere peut porter un
; skill different d'un grade a l'autre) + largeur demandee : tout le reste du
; contenu en decoule.
Func PetUnlockOverlay_EnsurePanelCache($hMeasureGfx, $iPanelW, $iViewW)
    Local $sKey = $g_iPetUnlockOverlayCharacterId & "|" & Int(Data_GetCharacterSpecialActionId($g_iPetUnlockOverlayCharacterId)) & "|" & $iPanelW & "|" & $iViewW
    If $g_hPetUnlockOverlayPanelBmp <> 0 And $g_sPetUnlockOverlayPanelKey = $sKey Then Return

    PetUnlockOverlay_DisposePanelCache()

    If $iPanelW - (2 * $PET_UNLOCK_PANEL_PAD) < 8 Then Return

    Local $iCharacterId = $g_iPetUnlockOverlayCharacterId
    Local $mParams[]
    $mParams["mood"] = Data_GetCharacterNameById($iCharacterId)
    $mParams["name"] = Data_GetCharacterPetName($iCharacterId)
    $mParams["desc"] = Data_GetCharacterPetDesc($iCharacterId)

    Local $sTop = "", $sMiddle = "", $sBottom = ""
    Local $aBlocks = StringSplit(L10n_Get("PetActionUnlocked", $mParams), "|", 1)
    If $aBlocks[0] >= 1 Then $sTop = $aBlocks[1]
    If $aBlocks[0] >= 2 Then $sMiddle = $aBlocks[2]
    If $aBlocks[0] >= 3 Then $sBottom = $aBlocks[3]

    Local $iTopColor = 0xFFFFFFFF, $iNameColor = 0xFFFFFFFF, $iDescColor = 0xFFFFFFFF
    $sTop = PetUnlockOverlay_ExtractColor($sTop, $iTopColor)
    $sMiddle = PetUnlockOverlay_ExtractColor($sMiddle, $iNameColor)
    $sBottom = PetUnlockOverlay_ExtractColor($sBottom, $iDescColor)

    ; Bloc du milieu : le marqueur {petAction} est remplace par l'icone du skill,
    ; le reste de la ligne est le nom du skill.
    Local $sSkillName = StringStripWS(StringReplace($sMiddle, $PET_UNLOCK_PET_ACTION_TOKEN, ""), 3)
    Local $iIconAsset = Data_GetCharacterPetAsset($iCharacterId)
    Local $iIconW = 0, $iIconH = 0
    If $iIconAsset >= 0 Then
        $iIconW = Render_GetAssetWidth($iIconAsset)
        $iIconH = Render_GetAssetHeight($iIconAsset)
        If $iIconW < 0 Then $iIconW = 0
        If $iIconH < 0 Then $iIconH = 0
    EndIf

    Local $iNameW = 0, $iNameH = 0
    Render_MeasureBigText($hMeasureGfx, $sSkillName, $PET_UNLOCK_SKILL_NAME_SIZE, $iNameW, $iNameH)

    Local $iIconGap = ($iIconW > 0 And $iNameW > 0) ? $PET_UNLOCK_ICON_TEXT_GAP : 0
    Local $iMiddleW = $iIconW + $iIconGap + $iNameW
    Local $iMiddleH = ($iIconH > $iNameH) ? $iIconH : $iNameH

    ; La ligne icone + titre ne s'enroule pas : le panneau s'elargit si elle
    ; deborde (borne a la vue), comme la ligne budget de l'ErrorOverlay.
    If $iMiddleW + (2 * $PET_UNLOCK_PANEL_PAD) > $iPanelW Then
        $iPanelW = $iMiddleW + (2 * $PET_UNLOCK_PANEL_PAD)
    EndIf
    If $iPanelW > $iViewW Then $iPanelW = $iViewW
    Local $iInnerW = $iPanelW - (2 * $PET_UNLOCK_PANEL_PAD)
    If $iInnerW < 8 Then Return

    Local $iTopH = Render_MeasureWrappedTextHeight($hMeasureGfx, $sTop, $iInnerW, $PET_UNLOCK_TITLE_SIZE)
    Local $iBottomH = Render_MeasureWrappedTextHeight($hMeasureGfx, $sBottom, $iInnerW, $PET_UNLOCK_DESC_SIZE)

    ; Un ecart n'est compte qu'entre deux blocs non vides.
    Local $iBlockCount = 0
    If $iTopH > 0 Then $iBlockCount += 1
    If $iMiddleH > 0 Then $iBlockCount += 1
    If $iBottomH > 0 Then $iBlockCount += 1
    If $iBlockCount = 0 Then Return

    Local $iPanelH = (2 * $PET_UNLOCK_PANEL_PAD) + $iTopH + $iMiddleH + $iBottomH + _
            (($iBlockCount - 1) * $PET_UNLOCK_BLOCK_GAP)

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iPanelW, $iPanelH, $GDIP_PXF32PARGB)
    If $hBmp = 0 Then Return
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hG = 0 Then
        _GDIPlus_BitmapDispose($hBmp)
        Return
    EndIf
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    Local $hPanel = Render_CreateSolidBrush($COLOR_ERROR_OVERLAY_PANEL)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iPanelW, $iPanelH, $hPanel)
    _GDIPlus_BrushDispose($hPanel)

    Local $iBlockY = $PET_UNLOCK_PANEL_PAD
    If $iTopH > 0 Then
        Render_DrawWrappedText($hG, $sTop, $PET_UNLOCK_PANEL_PAD, $iBlockY, $iInnerW, _
                $PET_UNLOCK_TITLE_SIZE, $iTopColor)
        $iBlockY += $iTopH
    EndIf

    If $iMiddleH > 0 Then
        If $iBlockY > $PET_UNLOCK_PANEL_PAD Then $iBlockY += $PET_UNLOCK_BLOCK_GAP
        ; Ligne icone + nom alignee a gauche comme les deux autres blocs, nom
        ; centre verticalement sur l'icone.
        Local $iMiddleX = $PET_UNLOCK_PANEL_PAD
        If $iIconW > 0 Then
            Render_DrawAssetScreenToGraphics($hG, $iIconAsset, $iMiddleX, _
                    $iBlockY + Int(($iMiddleH - $iIconH) / 2), 1)
        EndIf
        If $iNameW > 0 Then
            Render_DrawBigText($hG, $sSkillName, $iMiddleX + $iIconW + $iIconGap, _
                    $iBlockY + Int(($iMiddleH - $iNameH) / 2), $PET_UNLOCK_SKILL_NAME_SIZE, $iNameColor)
        EndIf
        $iBlockY += $iMiddleH
    EndIf

    If $iBottomH > 0 Then
        If $iBlockY > $PET_UNLOCK_PANEL_PAD Then $iBlockY += $PET_UNLOCK_BLOCK_GAP
        Render_DrawWrappedText($hG, $sBottom, $PET_UNLOCK_PANEL_PAD, $iBlockY, _
                $iInnerW, $PET_UNLOCK_DESC_SIZE, $iDescColor)
    EndIf

    _GDIPlus_GraphicsDispose($hG)

    Render_RegisterDisposer("PetUnlockOverlay_DisposePanelCache")
    $g_hPetUnlockOverlayPanelBmp = $hBmp
    $g_sPetUnlockOverlayPanelKey = $sKey
    $g_iPetUnlockOverlayPanelW = $iPanelW
    $g_iPetUnlockOverlayPanelH = $iPanelH
EndFunc

; Retire les marqueurs [0xRRGGBB] de $sText et remonte la couleur du premier
; d'entre eux dans $iColor (inchange s'il n'y en a pas). Chaque bloc de la cle
; est monochrome : pas besoin du decoupage en segments de Render_ParseColorMarkup.
Func PetUnlockOverlay_ExtractColor($sText, ByRef $iColor)
    Local $aFound = StringRegExp($sText, "\[0x([0-9A-Fa-f]{6})\]", 1)
    If IsArray($aFound) Then
        $iColor = Int("0xFF" & $aFound[0])
    EndIf
    Return StringStripWS(StringRegExpReplace($sText, "\[0x[0-9A-Fa-f]{6}\]", ""), 3)
EndFunc

Func PetUnlockOverlay_DisposePanelCache()
    If $g_hPetUnlockOverlayPanelBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hPetUnlockOverlayPanelBmp)
        $g_hPetUnlockOverlayPanelBmp = 0
    EndIf
    $g_sPetUnlockOverlayPanelKey = ""
    $g_iPetUnlockOverlayPanelW = 0
    $g_iPetUnlockOverlayPanelH = 0
EndFunc
