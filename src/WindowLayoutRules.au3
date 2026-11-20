#include-once

; ============================================================================
; Fenetre redimensionnable et zoom entier (issue #1338) : regles pures, sans
; dependance au jeu (tests/test_window_layout_rules.au3).
; ----------------------------------------------------------------------------
; Le jeu n'est jamais mis a l'echelle autrement que par un zoom entier (x1, x2,
; x3) : chaque pixel du jeu fait exactement zoom x zoom pixels a l'ecran. La
; fenetre peut etre plus grande que la taille de base multipliee par le zoom :
; la zone logique s'etend alors (largeur et hauteur), l'interface reste centree
; horizontalement et collee en haut, le fond remplit le reste.
; ============================================================================

; Zoom maximal propose au joueur.
Global Const $WINDOW_ZOOM_MAX = 3

; Taille logique sur un axe : la zone cliente divisee par le zoom, arrondie au
; pixel du jeu superieur (la derniere colonne ou ligne peut deborder de moins
; d'un pixel du jeu), jamais en dessous de la taille de base.
Func WindowLayoutRules_LogicalSize($iClient, $iZoom, $iBase)
    If $iZoom < 1 Then $iZoom = 1
    Local $iSize = Ceiling($iClient / $iZoom)
    If $iSize < $iBase Then $iSize = $iBase
    Return $iSize
EndFunc

; Plus grand zoom (1..$iZoomCap) pour lequel la fenetre, cadre compris, tient
; dans la zone de travail de l'ecran. Toujours au moins 1.
Func WindowLayoutRules_MaxZoom($iWorkW, $iWorkH, $iFrameW, $iFrameH, $iBaseW, $iBaseH, $iZoomCap = $WINDOW_ZOOM_MAX)
    Local $iBest = 1
    For $iZoom = 2 To $iZoomCap
        If $iBaseW * $iZoom + $iFrameW > $iWorkW Then ExitLoop
        If $iBaseH * $iZoom + $iFrameH > $iWorkH Then ExitLoop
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

; Images des bords du fond (bg_top_left / bg_top_right) dans les zones vides a
; gauche et a droite de la feuille : centrees dans leur zone, sauf si la zone est
; plus large que l'image, auquel cas l'image de gauche se colle au bord gauche
; de sa zone et celle de droite au bord droit de la sienne.
Func WindowLayoutRules_LeftBorderImageX($iZoneX, $iZoneW, $iImageW)
    If $iZoneW > $iImageW Then Return $iZoneX
    Return $iZoneX + Int(($iZoneW - $iImageW) / 2)
EndFunc

Func WindowLayoutRules_RightBorderImageX($iZoneX, $iZoneW, $iImageW)
    If $iZoneW > $iImageW Then Return $iZoneX + $iZoneW - $iImageW
    Return $iZoneX + Int(($iZoneW - $iImageW) / 2)
EndFunc
