#include-once

; ============================================================================
; Zoom de la fenetre sur les ecrans plein ecran (issue #1340)
; ----------------------------------------------------------------------------
; Chez soi, classement, forums, bilan, choix de mission, choix de skill, grandes
; vacances : une partie de la feuille (la « zone ») est agrandie du zoom de la
; fenetre, par un facteur entier, sans lissage, depuis son coin haut-gauche. Le
; reste (feuille tuilee, fond, images des bords, bandeau, colonne de gauche)
; reste en x1. La zone est posee par RenderOutGameUi_ApplyLayout.
;
; Le contenu de la zone est mis en page et dessine en x1, aux memes coordonnees
; qu'en x1 (« coordonnees de base »), dans un calque transparent, puis etire sur
; la page. Un point de base P tombe en page sur Origine + (P - Origine) x zoom.
; Les pages defilent en pixels ecran : colonne x1 et zone agrandie defilent
; ensemble, a la meme vitesse a l'ecran.
;
; Patron d'une page defilante :
;     Local $hPage = ZoomedPage_BeginPage($hDst, $iPageH, $iScrollY)
;     ... colonne x1 dans $hPage ...
;     Local $hZone = ZoomedPage_BeginZone($hPage, $iBaseTop, $iBaseBottom, $iScrollY, True)
;     ... contenu de la zone dans $hZone, en coordonnees de base ...
;     ZoomedPage_EndZone($hPage)
;     ZoomedPage_EndPage($hDst)
;     ZoomedPage_ScaleRectCols(...) puis decalage du defilement, comme en x1.
;
; En x1, BeginPage / EndPage gardent le bitmap de page d'avant et BeginZone rend
; le gfx recu : le rendu est celui d'avant, sans calque en plus. En zoom, la page
; n'est plus un bitmap (il ferait z fois la hauteur) : elle est dessinee
; directement dans la cible, decalee du defilement, et seule la tranche visible
; de la zone est calquee.
;
; Les rectangles de survol et de clic poses en coordonnees de base sont ramenes
; en coordonnees page (ZoomedPage_ScaleRect*), avant le decalage du defilement :
; les tests de survol restent en coordonnees ecran.
;
; Infobulles de la zone : agrandies elles aussi. Entre ZoomedPage_BeginPopup et
; ZoomedPage_EndPopup, la popup est dessinee dans un « ecran de base » (ecran /
; zoom) : ancre divisee par la chrome (Render_DrawPopupChrome), bornes de l'ecran
; reduites, et le calque de la popup est compose agrandi par PopupAnim.
; Regles pures : WindowLayoutRules.au3.
; ============================================================================

; Marge du calque autour de la zone, en x1 : les contours et surbrillances qui
; debordent de quelques pixels du contenu (survol d'une ligne, bordure) restent
; entiers.
Global Const $ZOOMED_PAGE_LAYER_MARGIN = 4

; Zone agrandie : zoom (1 = rien d'agrandi), coin haut-gauche et largeur en x1.
Global $g_iZoomedPageZoom = 1
Global $g_iZoomedPageOriginX = 0
Global $g_iZoomedPageOriginY = 0
Global $g_iZoomedPageZoneW = 0

; Page ouverte par ZoomedPage_BeginPage : bitmap de page (x1 seulement) et
; defilement.
Global $g_hZoomedPagePage = 0
Global $g_hZoomedPagePageGfx = 0
Global $g_iZoomedPageScrollY = 0

; Calque de zone ouvert par ZoomedPage_BeginZone et sa pose sur la cible.
Global $g_hZoomedPageLayer = 0
Global $g_hZoomedPageLayerGfx = 0
Global $g_iZoomedPageLayerDstX = 0
Global $g_iZoomedPageLayerDstY = 0
Global $g_iZoomedPageLayerW = 0
Global $g_iZoomedPageLayerH = 0

; Taille logique reelle, mise de cote pendant une infobulle agrandie.
Global $g_iZoomedPageSavedLogicalW = 0
Global $g_iZoomedPageSavedLogicalH = 0
Global $g_bZoomedPagePopupOpen = False

Func ZoomedPage_SetZone($iZoom, $iOriginX, $iOriginY, $iZoneW)
    If $iZoom < 1 Then $iZoom = 1
    $g_iZoomedPageZoom = $iZoom
    $g_iZoomedPageOriginX = $iOriginX
    $g_iZoomedPageOriginY = $iOriginY
    $g_iZoomedPageZoneW = $iZoneW
EndFunc

Func ZoomedPage_GetZoom()
    Return $g_iZoomedPageZoom
EndFunc

; Largeur de la zone, en x1 : elle se resserre a la largeur de la fenetre.
Func ZoomedPage_GetZoneW()
    Return $g_iZoomedPageZoneW
EndFunc

Func ZoomedPage_IsZoomed()
    Return $g_iZoomedPageZoom > 1
EndFunc

; --- Coordonnees ---------------------------------------------------------------

; Point de base -> page (sans le defilement).
Func ZoomedPage_ToPageX($iX)
    Return WindowLayoutRules_BaseToZone($iX, $g_iZoomedPageOriginX, $g_iZoomedPageZoom)
EndFunc

Func ZoomedPage_ToPageY($iY)
    Return WindowLayoutRules_BaseToZone($iY, $g_iZoomedPageOriginY, $g_iZoomedPageZoom)
EndFunc

; Point page (sans le defilement) -> base.
Func ZoomedPage_ToBaseX($iX)
    Return WindowLayoutRules_ZoneToBase($iX, $g_iZoomedPageOriginX, $g_iZoomedPageZoom)
EndFunc

Func ZoomedPage_ToBaseY($iY)
    Return WindowLayoutRules_ZoneToBase($iY, $g_iZoomedPageOriginY, $g_iZoomedPageZoom)
EndFunc

; Rectangle de base -> page.
Func ZoomedPage_ScaleRect(ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    If $g_iZoomedPageZoom <= 1 Then Return
    $iX = ZoomedPage_ToPageX(Int($iX))
    $iY = ZoomedPage_ToPageY(Int($iY))
    $iW = Int($iW) * $g_iZoomedPageZoom
    $iH = Int($iH) * $g_iZoomedPageZoom
EndFunc

; Ligne $iRow d'un tableau de rectangles : colonnes x, y, largeur, hauteur, et
; points d'ancrage optionnels (-1 = absent).
Func ZoomedPage_ScaleRectRow(ByRef $aRects, $iRow, $iColX, $iColY, $iColW, $iColH, $iColAnchorX = -1, $iColAnchorY = -1)
    If $g_iZoomedPageZoom <= 1 Then Return
    If $iRow < 0 Or $iRow >= UBound($aRects) Then Return
    $aRects[$iRow][$iColX] = ZoomedPage_ToPageX(Int($aRects[$iRow][$iColX]))
    $aRects[$iRow][$iColY] = ZoomedPage_ToPageY(Int($aRects[$iRow][$iColY]))
    $aRects[$iRow][$iColW] = Int($aRects[$iRow][$iColW]) * $g_iZoomedPageZoom
    $aRects[$iRow][$iColH] = Int($aRects[$iRow][$iColH]) * $g_iZoomedPageZoom
    If $iColAnchorX >= 0 Then $aRects[$iRow][$iColAnchorX] = ZoomedPage_ToPageX(Int($aRects[$iRow][$iColAnchorX]))
    If $iColAnchorY >= 0 Then $aRects[$iRow][$iColAnchorY] = ZoomedPage_ToPageY(Int($aRects[$iRow][$iColAnchorY]))
EndFunc

; Toutes les lignes d'un tableau de rectangles.
Func ZoomedPage_ScaleRectCols(ByRef $aRects, $iColX, $iColY, $iColW, $iColH, $iColAnchorX = -1, $iColAnchorY = -1)
    If $g_iZoomedPageZoom <= 1 Then Return
    For $i = 0 To UBound($aRects) - 1
        ZoomedPage_ScaleRectRow($aRects, $i, $iColX, $iColY, $iColW, $iColH, $iColAnchorX, $iColAnchorY)
    Next
EndFunc

; Rectangle a une dimension [x, y, largeur, hauteur].
Func ZoomedPage_ScaleRect1D(ByRef $aRect)
    If $g_iZoomedPageZoom <= 1 Then Return
    Local $iX = $aRect[0], $iY = $aRect[1], $iW = $aRect[2], $iH = $aRect[3]
    ZoomedPage_ScaleRect($iX, $iY, $iW, $iH)
    $aRect[0] = $iX
    $aRect[1] = $iY
    $aRect[2] = $iW
    $aRect[3] = $iH
EndFunc

; Survol courant d'un rectangle de base, dans une page defilee de $iScrollY.
Func ZoomedPage_IsBaseRectHoveredNow($iX, $iY, $iW, $iH, $iScrollY = 0)
    ZoomedPage_ScaleRect($iX, $iY, $iW, $iH)
    Return RenderOutGameUi_IsRectHoveredNow($iX, $iY - $iScrollY, $iW, $iH)
EndFunc

; --- Page ------------------------------------------------------------------------

; Ouvre la page defilante de hauteur $iPageH (pixels ecran) a dessiner dans
; $hDst, defilee de $iScrollY. Renvoie le gfx ou dessiner en coordonnees page.
; x1 : bitmap de page, comme avant. Zoom : $hDst lui-meme, decale du defilement.
Func ZoomedPage_BeginPage($hDst, $iPageH, $iScrollY)
    $g_iZoomedPageScrollY = $iScrollY
    If $g_iZoomedPageZoom > 1 Then
        _GDIPlus_GraphicsTranslateTransform($hDst, 0, -$iScrollY)
        Return $hDst
    EndIf
    Local $hPageGfx = 0
    $g_hZoomedPagePage = Render_CreateOffscreenBitmap($g_tEngine[$ENGINE_LOGICAL_WIDTH], $iPageH, $hPageGfx)
    If $g_hZoomedPagePage = 0 Then Return 0
    $g_hZoomedPagePageGfx = $hPageGfx
    Render_ConfigurePixelArtGraphics($hPageGfx)
    Return $hPageGfx
EndFunc

; Ferme la page : x1, blit de la tranche visible ; zoom, transformation remise.
Func ZoomedPage_EndPage($hDst)
    If $g_iZoomedPageZoom > 1 Then
        _GDIPlus_GraphicsResetTransform($hDst)
        Return
    EndIf
    If $g_hZoomedPagePage = 0 Then Return
    Local $iW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    _GDIPlus_GraphicsDrawImageRectRect($hDst, $g_hZoomedPagePage, 0, $g_iZoomedPageScrollY, $iW, $iH, 0, 0, $iW, $iH)
    _GDIPlus_GraphicsDispose($g_hZoomedPagePageGfx)
    _GDIPlus_BitmapDispose($g_hZoomedPagePage)
    $g_hZoomedPagePageGfx = 0
    $g_hZoomedPagePage = 0
EndFunc

; --- Zone agrandie ---------------------------------------------------------------

; Ouvre le calque de la zone pour le contenu situe entre $iBaseTop et
; $iBaseBottom (coordonnees de base). Renvoie le gfx ou le dessiner, en
; coordonnees de base. x1 : $hGfx lui-meme.
; $iScrollY : defilement de la page affichee, pour ne calquer que la tranche
; visible. $bTranslated : $hGfx est deja decale du defilement (page ouverte par
; ZoomedPage_BeginPage) ; sinon la pose le retranche (dessin par-dessus le cache).
Func ZoomedPage_BeginZone($hGfx, $iBaseTop, $iBaseBottom, $iScrollY = 0, $bTranslated = False)
    If $g_iZoomedPageZoom <= 1 Then Return $hGfx
    Local $iZoom = $g_iZoomedPageZoom
    Local $iOriginY = $g_iZoomedPageOriginY

    ; Tranche visible de la zone, en x1.
    Local $iTop = WindowLayoutRules_VisibleBaseTop($iScrollY, $iOriginY, $iZoom)
    Local $iBottom = WindowLayoutRules_VisibleBaseBottom($iScrollY + $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $iOriginY, $iZoom)
    If $iTop < $iBaseTop Then $iTop = $iBaseTop
    If $iBottom > $iBaseBottom Then $iBottom = $iBaseBottom
    If $iBottom <= $iTop Then $iBottom = $iTop + 1

    Local $iLeft = $g_iZoomedPageOriginX - $ZOOMED_PAGE_LAYER_MARGIN
    $g_iZoomedPageLayerW = $g_iZoomedPageZoneW + (2 * $ZOOMED_PAGE_LAYER_MARGIN)
    $g_iZoomedPageLayerH = $iBottom - $iTop
    $g_iZoomedPageLayerDstX = ZoomedPage_ToPageX($iLeft)
    $g_iZoomedPageLayerDstY = ZoomedPage_ToPageY($iTop)
    If Not $bTranslated Then $g_iZoomedPageLayerDstY -= $iScrollY

    Local $hLayerGfx = 0
    $g_hZoomedPageLayer = Render_CreateOffscreenBitmap($g_iZoomedPageLayerW, $g_iZoomedPageLayerH, $hLayerGfx)
    If $g_hZoomedPageLayer = 0 Then Return $hGfx
    $g_hZoomedPageLayerGfx = $hLayerGfx
    Render_ConfigurePixelArtGraphics($hLayerGfx)
    _GDIPlus_GraphicsTranslateTransform($hLayerGfx, -$iLeft, -$iTop)
    Return $hLayerGfx
EndFunc

; Ferme le calque de la zone : etire au zoom, sans lissage, sur $hGfx.
Func ZoomedPage_EndZone($hGfx)
    If $g_iZoomedPageZoom <= 1 Or $g_hZoomedPageLayer = 0 Then Return
    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hZoomedPageLayer, $g_iZoomedPageLayerDstX, $g_iZoomedPageLayerDstY, _
            $g_iZoomedPageLayerW * $g_iZoomedPageZoom, $g_iZoomedPageLayerH * $g_iZoomedPageZoom)
    _GDIPlus_GraphicsDispose($g_hZoomedPageLayerGfx)
    _GDIPlus_BitmapDispose($g_hZoomedPageLayer)
    $g_hZoomedPageLayerGfx = 0
    $g_hZoomedPageLayer = 0
EndFunc

; --- Infobulles agrandies --------------------------------------------------------

; Ouvre l'ecran de base des infobulles de la zone : bornes de l'ecran divisees
; par le zoom, ancres divisees par la chrome, calques composes agrandis.
; $iZoom : agrandissement, celui de la zone par defaut (hub : celui de la zone de
; jeu, la page n'en a pas).
Func ZoomedPage_BeginPopup($iZoom = 0)
    If $iZoom < 1 Then $iZoom = $g_iZoomedPageZoom
    If $iZoom <= 1 Or $g_bZoomedPagePopupOpen Then Return
    $g_bZoomedPagePopupOpen = True
    $g_iZoomedPageSavedLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    $g_iZoomedPageSavedLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = Int($g_iZoomedPageSavedLogicalW / $iZoom)
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = Int($g_iZoomedPageSavedLogicalH / $iZoom)
    $g_iPopupSpaceZoom = $iZoom
EndFunc

Func ZoomedPage_EndPopup()
    If Not $g_bZoomedPagePopupOpen Then Return
    $g_bZoomedPagePopupOpen = False
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $g_iZoomedPageSavedLogicalW
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $g_iZoomedPageSavedLogicalH
    $g_iPopupSpaceZoom = 1
EndFunc
