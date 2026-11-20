#include-once

; ============================================================================
; Fenetre redimensionnable et zoom de la zone de jeu (issue #1338) : regles
; pures, sans dependance au jeu (tests/test_window_layout_rules.au3).
; ----------------------------------------------------------------------------
; La fenetre s'affiche pixel pour pixel. Le zoom (x1, x2, x3) ne grossit que la
; « zone de jeu » du hub : la timeline et le cadre de la vue de jeu, de leur coin
; haut-gauche, par un facteur entier (pixels pleins). La feuille, la colonne de
; gauche, le bandeau, les boutons et le fond restent en x1 ; la feuille s'etend
; pour loger la zone agrandie. La fenetre peut etre plus grande que le minimum :
; le contenu reste centre horizontalement et colle en haut.
; Ecrans plein ecran (issue #1340) : meme principe, la zone agrandie est le
; contenu de la feuille hors colonne de gauche (ou toute la feuille).
; ============================================================================

; Zoom maximal propose au joueur.
Global Const $WINDOW_ZOOM_MAX = 3

; Taille minimale sur un axe au zoom $iZoom : la taille de base, plus ce que la
; zone de jeu ($iZone en x1) gagne en grossissant.
Func WindowLayoutRules_MinSize($iBase, $iZone, $iZoom)
    If $iZoom < 1 Then $iZoom = 1
    Return $iBase + $iZone * ($iZoom - 1)
EndFunc

; Taille logique sur un axe : la zone cliente, jamais sous le minimum.
Func WindowLayoutRules_LogicalSize($iClient, $iMin)
    If $iClient < $iMin Then Return $iMin
    Return $iClient
EndFunc

; Plus grand zoom (1..$iZoomCap) dont la fenetre minimale, cadre compris, tient
; dans la zone de travail de l'ecran. Toujours au moins 1.
Func WindowLayoutRules_MaxZoom($iWorkW, $iWorkH, $iFrameW, $iFrameH, $iBaseW, $iBaseH, $iZoneW, $iZoneH, $iZoomCap = $WINDOW_ZOOM_MAX)
    Local $iBest = 1
    For $iZoom = 2 To $iZoomCap
        If WindowLayoutRules_MinSize($iBaseW, $iZoneW, $iZoom) + $iFrameW > $iWorkW Then ExitLoop
        If WindowLayoutRules_MinSize($iBaseH, $iZoneH, $iZoom) + $iFrameH > $iWorkH Then ExitLoop
        $iBest = $iZoom
    Next
    Return $iBest
EndFunc

; Zoom ramene dans [1, $iMaxZoom].
Func WindowLayoutRules_ClampZoom($iZoom, $iMaxZoom)
    $iZoom = Int($iZoom)
    If $iMaxZoom < 1 Then $iMaxZoom = 1
    If $iZoom < 1 Then Return 1
    If $iZoom > $iMaxZoom Then Return $iMaxZoom
    Return $iZoom
EndFunc

; Zoom suivant au clic sur le bouton : x1, x2, x3 puis retour a x1, parmi les
; zooms que l'ecran permet.
Func WindowLayoutRules_NextZoom($iZoom, $iMaxZoom)
    $iZoom = WindowLayoutRules_ClampZoom($iZoom, $iMaxZoom)
    If $iZoom >= $iMaxZoom Then Return 1
    Return $iZoom + 1
EndFunc

; Origine horizontale du contenu de largeur $iContentW centre dans la largeur
; logique $iLogicalW.
Func WindowLayoutRules_OriginX($iLogicalW, $iContentW)
    Return Int(($iLogicalW - $iContentW) / 2)
EndFunc

; Point de la zone agrandie (coordonnee ecran $iPos, coin de la zone $iOrigin)
; ramene a sa coordonnee en x1, et l'inverse.
Func WindowLayoutRules_ZoneToBase($iPos, $iOrigin, $iZoom)
    If $iZoom <= 1 Then Return $iPos
    Return $iOrigin + Floor(($iPos - $iOrigin) / $iZoom)
EndFunc

Func WindowLayoutRules_BaseToZone($iPos, $iOrigin, $iZoom)
    If $iZoom <= 1 Then Return $iPos
    Return $iOrigin + ($iPos - $iOrigin) * $iZoom
EndFunc

; Ecrans plein ecran (issue #1340) : la page defile en pixels ecran. Tranche de
; la zone en x1 visible entre $iScreenTop et $iScreenBottom (coordonnees page,
; defilement compris) : premiere ligne x1 entamee, et ligne x1 juste apres la
; derniere entamee.
Func WindowLayoutRules_VisibleBaseTop($iScreenTop, $iOrigin, $iZoom)
    Return WindowLayoutRules_ZoneToBase($iScreenTop, $iOrigin, $iZoom)
EndFunc

Func WindowLayoutRules_VisibleBaseBottom($iScreenBottom, $iOrigin, $iZoom)
    If $iZoom <= 1 Then Return $iScreenBottom
    Return $iOrigin + Ceiling(($iScreenBottom - $iOrigin) / $iZoom)
EndFunc

; Position d'un bord de fenetre de taille $iSize ramenee dans [$iWorkMin,
; $iWorkMax] (zone de travail de l'ecran) : le bord bas/droit d'abord, puis le
; bord haut/gauche, qui l'emporte si la fenetre est plus grande que la zone.
Func WindowLayoutRules_ClampWindowPos($iPos, $iSize, $iWorkMin, $iWorkMax)
    If $iPos + $iSize > $iWorkMax Then $iPos = $iWorkMax - $iSize
    If $iPos < $iWorkMin Then $iPos = $iWorkMin
    Return $iPos
EndFunc

; Images des bords du fond (bg_top_left / bg_top_right) : agrandies du plus
; grand facteur entier qui tient dans la largeur de leur zone vide (au moins 1),
; puis centrees dans cette zone. Une zone plus etroite que l'image la laisse en
; x1, centree (elle deborde des deux cotes).
Func WindowLayoutRules_BorderImageScale($iZoneW, $iImageW)
    If $iImageW < 1 Then Return 1
    Local $iScale = Floor($iZoneW / $iImageW)
    If $iScale < 1 Then Return 1
    Return $iScale
EndFunc

Func WindowLayoutRules_BorderImageX($iZoneX, $iZoneW, $iDrawnW)
    Return $iZoneX + Int(($iZoneW - $iDrawnW) / 2)
EndFunc
