#include-once

; Overlay "tableau valeur" affiche au clic sur un cadre de la chambre (issue #429).
; Compose : le cadre + le tableau correspondant (slide depuis la gauche, ease-in)
; et une popup fond noir / texte blanc (fade-in). Les deux animations sont
; simultanees et durent $VALEUR_TABLEAU_ANIM_MS. Un clic n'importe ou ferme
; l'overlay (instantane, pas d'animation de fermeture).
;
; Dessine dans l'espace de la game view (meme repere que le HUD), par-dessus
; toute la zone de jeu.

Global $g_iValeurTableauId = -1          ; -1 = ferme, sinon 1..8 (id du tableau)
Global $g_hValeurTableauAnimTimer = 0    ; TimerInit() de l'anim d'ouverture

Global Const $VALEUR_TABLEAU_ANIM_MS = 500

; Echelle d'affichage du cadre/tableau (1.0 = taille native du cadre, 380px).
; Les offsets internes (bordure 17, tableau 346) sont mis a l'echelle avec lui.
Global Const $VALEUR_OVERLAY_SCALE = 1.0
Global Const $VALEUR_CADRE_INNER_OFFSET = 17
Global Const $VALEUR_CADRE_INNER_SIZE = 346

; Mise en page de la popup (espace game view).
Global Const $VALEUR_POPUP_SIDE_MARGIN = 16  ; marge G/D dans la zone restante
Global Const $VALEUR_POPUP_PAD = 12
Global Const $VALEUR_POPUP_GAP = 8

; Caches GDI+ (perf) : recrees seulement quand l'id (ou la largeur popup) change.
; Evite, a chaque frame, de re-redimensionner le tableau JPG (634->346) et de
; re-mettre en page la popup (mesure/dessin small mot par mot). Le slide reste un
; simple blit (translation) et le fade un blit avec alpha.
Global $g_hValeurPaintingBmp = 0          ; tableau pre-redimensionne (innerSize)
Global $g_iValeurPaintingCacheId = -1
Global $g_hValeurPopupBmp = 0             ; popup rendue a pleine opacite
Global $g_iValeurPopupCacheH = 0
Global $g_sValeurPopupCacheKey = ""

Func ValeurTableau_IsOpen()
    Return ($g_iValeurTableauId >= 1)
EndFunc

Func ValeurTableau_Open($iId)
    $g_iValeurTableauId = Int($iId)
    $g_hValeurTableauAnimTimer = TimerInit()
EndFunc

Func ValeurTableau_Close()
    $g_iValeurTableauId = -1
    $g_hValeurTableauAnimTimer = 0
    ValeurTableau_DisposeCaches()
EndFunc

Func ValeurTableau_DisposeCaches()
    If $g_hValeurPaintingBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hValeurPaintingBmp)
        $g_hValeurPaintingBmp = 0
    EndIf
    $g_iValeurPaintingCacheId = -1
    If $g_hValeurPopupBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hValeurPopupBmp)
        $g_hValeurPopupBmp = 0
    EndIf
    $g_iValeurPopupCacheH = 0
    $g_sValeurPopupCacheKey = ""
EndFunc

; Progression brute de l'anim (0..1).
Func ValeurTableau_GetProgress()
    If $g_hValeurTableauAnimTimer = 0 Then Return 1.0
    Local $fT = TimerDiff($g_hValeurTableauAnimTimer) / $VALEUR_TABLEAU_ANIM_MS
    If $fT < 0 Then Return 0.0
    If $fT > 1 Then Return 1.0
    Return $fT
EndFunc

; Ease-in cubique pour le slide du tableau.
Func ValeurTableau_EaseIn($fT)
    Return $fT * $fT * $fT
EndFunc

Func ValeurTableau_Render($hGfx)
    If Not ValeurTableau_IsOpen() Then Return
    If $hGfx = 0 Then Return

    Local $iId = $g_iValeurTableauId
    Local $iCadreAsset = $ASSET_HOME_TABLEAU_CADRE

    Local $iViewW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iViewH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    Local $iCadreW = Int(Render_GetAssetWidth($iCadreAsset) * $VALEUR_OVERLAY_SCALE)
    Local $iCadreH = Int(Render_GetAssetHeight($iCadreAsset) * $VALEUR_OVERLAY_SCALE)
    If $iCadreW < 1 Or $iCadreH < 1 Then Return

    ; Marge haut/bas/gauche identique : centrage vertical du cadre, meme valeur a
    ; gauche. La zone restante (a droite) accueille la popup.
    Local $iMargin = Int(($iViewH - $iCadreH) / 2)
    If $iMargin < 0 Then $iMargin = 0
    Local $iTargetX = $iMargin
    Local $iCadreY = $iMargin

    Local $fT = ValeurTableau_GetProgress()

    ; --- Cadre + tableau : slide depuis la gauche (hors ecran) -> position cible.
    Local $fSlide = ValeurTableau_EaseIn($fT)
    Local $iSlideStartX = -$iCadreW
    Local $iCadreX = Int($iSlideStartX + ($iTargetX - $iSlideStartX) * $fSlide)

    Local $iInnerOffset = Int($VALEUR_CADRE_INNER_OFFSET * $VALEUR_OVERLAY_SCALE)
    Local $iInnerSize = Int($VALEUR_CADRE_INNER_SIZE * $VALEUR_OVERLAY_SCALE)
    ValeurTableau_EnsurePaintingCache($iId, $iInnerSize)
    If $g_hValeurPaintingBmp <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hValeurPaintingBmp, $iCadreX + $iInnerOffset, $iCadreY + $iInnerOffset, $iInnerSize, $iInnerSize)
    EndIf
    If $g_aAssets[$iCadreAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$iCadreAsset], $iCadreX, $iCadreY, $iCadreW, $iCadreH)
    EndIf

    ; --- Popup : position fixe (zone droite), fade-in (blit du cache avec alpha).
    If $fT > 0 Then
        Local $iAreaX0 = $iTargetX + $iCadreW
        Local $iAreaW = $iViewW - $iAreaX0
        Local $iPopupW = $iAreaW - (2 * $VALEUR_POPUP_SIDE_MARGIN)
        If $iPopupW > 8 Then
            Local $iPopupX = $iAreaX0 + Int(($iAreaW - $iPopupW) / 2)
            ValeurTableau_EnsurePopupCache($hGfx, $iId, $iPopupW)
            If $g_hValeurPopupBmp <> 0 Then
                If $fT >= 0.999 Then
                    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hValeurPopupBmp, $iPopupX, $iCadreY, $iPopupW, $g_iValeurPopupCacheH)
                Else
                    ; Handle partage (issue #737), ne pas disposer.
                    Local $hAttr = Render_ApplyFadeImageAttributes($fT)
                    If $hAttr <> 0 Then
                        _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_hValeurPopupBmp, 0, 0, $iPopupW, $g_iValeurPopupCacheH, $iPopupX, $iCadreY, $iPopupW, $g_iValeurPopupCacheH, $hAttr)
                    Else
                        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hValeurPopupBmp, $iPopupX, $iCadreY, $iPopupW, $g_iValeurPopupCacheH)
                    EndIf
                EndIf
            EndIf
        EndIf
    EndIf
EndFunc

; (Re)construit le cache du tableau pre-redimensionne (innerSize x innerSize) si
; l'id a change. Le redimensionnement 634->346 ne se fait donc qu'une fois.
Func ValeurTableau_EnsurePaintingCache($iId, $iInnerSize)
    If $g_hValeurPaintingBmp <> 0 And $g_iValeurPaintingCacheId = $iId Then Return

    If $g_hValeurPaintingBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hValeurPaintingBmp)
        $g_hValeurPaintingBmp = 0
    EndIf
    $g_iValeurPaintingCacheId = -1

    Local $iAsset = Valeurs_GetAssetById($iId)
    If $iAsset = 0 Or $g_aAssets[$iAsset] = 0 Or $iInnerSize < 1 Then Return

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iInnerSize, $iInnerSize, $GDIP_PXF32PARGB)
    If $hBmp = 0 Then Return
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hG = 0 Then
        _GDIPlus_BitmapDispose($hBmp)
        Return
    EndIf
    _GDIPlus_GraphicsSetInterpolationMode($hG, 7) ; HighQualityBicubic
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsClear($hG, 0x00000000)
    _GDIPlus_GraphicsDrawImageRect($hG, $g_aAssets[$iAsset], 0, 0, $iInnerSize, $iInnerSize)
    _GDIPlus_GraphicsDispose($hG)

    $g_hValeurPaintingBmp = $hBmp
    $g_iValeurPaintingCacheId = $iId
EndFunc

; (Re)construit le cache de la popup (fond noir + texte blanc, police "small",
; pleine opacite) si l'id ou la largeur a change. La mise en page texte ne se
; fait donc qu'une fois ; le fade-in n'est plus qu'un blit avec alpha.
Func ValeurTableau_EnsurePopupCache($hMeasureGfx, $iId, $iWidth)
    Local $sKey = $iId & "|" & $iWidth
    If $g_hValeurPopupBmp <> 0 And $g_sValeurPopupCacheKey = $sKey Then Return

    If $g_hValeurPopupBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hValeurPopupBmp)
        $g_hValeurPopupBmp = 0
    EndIf
    $g_sValeurPopupCacheKey = ""
    $g_iValeurPopupCacheH = 0

    Local $iInnerW = $iWidth - (2 * $VALEUR_POPUP_PAD)
    If $iInnerW < 8 Then Return

    Local $sHeader = Valeurs_BuildHeaderLine($iId)
    Local $sTitre = StringUpper(Valeurs_GetFieldById($iId, $VALEUR_DEF_TITRE))
    Local $sRepr = Valeurs_BuildRepresenteeLine($iId)
    Local $sDesc = Valeurs_GetFieldById($iId, $VALEUR_DEF_DESC)

    ; Blocs non vides (ordre d'affichage) + hauteur enroulee en police small.
    Local $aTexts[4] = [$sHeader, $sTitre, $sRepr, $sDesc]
    Local $aHeights[4]
    Local $iContentH = 0
    Local $iBlocks = 0
    For $i = 0 To 3
        If $aTexts[$i] = "" Then
            $aHeights[$i] = 0
            ContinueLoop
        EndIf
        $aHeights[$i] = SkillsUi_MeasureTokenizedSmallTextHeight($hMeasureGfx, $aTexts[$i], $FONT_SMALL, $iInnerW)
        $iContentH += $aHeights[$i]
        $iBlocks += 1
    Next
    If $iBlocks = 0 Then Return
    Local $iTotalH = (2 * $VALEUR_POPUP_PAD) + $iContentH + (($iBlocks - 1) * $VALEUR_POPUP_GAP)

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iWidth, $iTotalH, $GDIP_PXF32PARGB)
    If $hBmp = 0 Then Return
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hG = 0 Then
        _GDIPlus_BitmapDispose($hBmp)
        Return
    EndIf
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    ; Fond noir opaque.
    Local $hBg = Render_CreateSolidBrush(0xFF000000)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iWidth, $iTotalH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Texte blanc opaque, bloc par bloc.
    Local $iCursorY = $VALEUR_POPUP_PAD
    For $i = 0 To 3
        If $aTexts[$i] = "" Then ContinueLoop
        SkillsUi_DrawTokenizedSmallText($hG, $aTexts[$i], $VALEUR_POPUP_PAD, $iCursorY, $FONT_SMALL, 0xFFFFFFFF, $iInnerW)
        $iCursorY += $aHeights[$i] + $VALEUR_POPUP_GAP
    Next

    _GDIPlus_GraphicsDispose($hG)
    $g_hValeurPopupBmp = $hBmp
    $g_iValeurPopupCacheH = $iTotalH
    $g_sValeurPopupCacheKey = $sKey
EndFunc

; --- Popup au survol d'un cadre "valeur" en home ----------------------------
; Petit popup style HUD (fond noir, texte blanc, police small) ancre sur la
; souris. Cadre debloque (id 1..8) -> nom de la valeur (issue #431) ; cadre vide
; ($VALEUR_HOVER_EMPTY) -> "Marque sur le mur" (issue #541). Cache 1 entree,
; reconstruit seulement quand l'id change (le texte ne depend que de l'id). Non
; affiche quand l'overlay du tableau (clic) est ouvert.
Global $g_hValeurNamePopupBmp = 0
Global $g_iValeurNamePopupCacheId = $VALEUR_HOVER_NONE
Global $g_iValeurNamePopupW = 0
Global $g_iValeurNamePopupH = 0

Func ValeurTableau_DrawHoverNamePopup($hGfx)
    If $g_iHomeHoveredValeurId = $VALEUR_HOVER_NONE Then Return
    If ValeurTableau_IsOpen() Then Return
    If $hGfx = 0 Then Return

    ValeurTableau_EnsureNamePopupCache($hGfx, $g_iHomeHoveredValeurId)
    If $g_hValeurNamePopupBmp = 0 Then Return

    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iX = $iMouseX - Int($g_iValeurNamePopupW / 2)
    Local $iY = $iMouseY + Render_HudScaled(15)

    ; Clamp dans la zone logique pour ne pas deborder sous les bords.
    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $g_iValeurNamePopupW
    If $iX > $iMaxX Then $iX = $iMaxX
    If $iX < 0 Then $iX = 0
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_iValeurNamePopupH
    If $iY > $iMaxY Then $iY = $iMaxY
    If $iY < 0 Then $iY = 0

    PopupAnim_BlitBitmapHud($hGfx, "valeur_name", $g_hValeurNamePopupBmp, $iX, $iY)
EndFunc

; (Re)construit le cache du popup (fond noir + texte blanc) si l'id a change.
; Texte : "Marque sur le mur" pour un cadre vide, sinon le nom de la valeur.
Func ValeurTableau_EnsureNamePopupCache($hMeasureGfx, $iId)
    If $g_hValeurNamePopupBmp <> 0 And $g_iValeurNamePopupCacheId = $iId Then Return

    ValeurTableau_DisposeHoverNameCache()

    Local $sNom
    If $iId = $VALEUR_HOVER_EMPTY Then
        $sNom = L10n_Get("UnknownAncestor")
    Else
        $sNom = String(Valeurs_GetFieldById($iId, $VALEUR_DEF_NOM))
    EndIf
    If $sNom = "" Then Return

    Local $aMeasure = Render_MeasureSmallText($hMeasureGfx, $sNom, $FONT_SMALL)
    If Not IsArray($aMeasure) Then Return
    Local $iW = Int($aMeasure[0])
    Local $iH = Int($aMeasure[1])
    If $iW < 1 Or $iH < 1 Then Return

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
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

    ; Fond noir opaque.
    Local $hBg = Render_CreateSolidBrush(0xFF000000)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Texte blanc opaque.
    Render_DrawSmallTextOnGraphics($hG, $sNom, 0, 0, $FONT_SMALL, 0xFFFFFFFF, $iW, $iH)

    _GDIPlus_GraphicsDispose($hG)
    $g_hValeurNamePopupBmp = $hBmp
    $g_iValeurNamePopupCacheId = $iId
    $g_iValeurNamePopupW = $iW
    $g_iValeurNamePopupH = $iH
EndFunc

Func ValeurTableau_DisposeHoverNameCache()
    If $g_hValeurNamePopupBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hValeurNamePopupBmp)
        $g_hValeurNamePopupBmp = 0
    EndIf
    $g_iValeurNamePopupCacheId = $VALEUR_HOVER_NONE
    $g_iValeurNamePopupW = 0
    $g_iValeurNamePopupH = 0
EndFunc
