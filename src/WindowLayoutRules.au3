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
; le contenu reste centre horizontalement et colle en haut. Elle peut etre plus
; petite que le contenu : l'ecran defile (ViewScroll, issue #1451).
; Ecrans plein ecran (issue #1340) : meme principe, la zone agrandie est le
; contenu de la feuille hors colonne de gauche (ou toute la feuille). Elle se
; resserre a la largeur de la fenetre, jusqu'a un plancher (issue #1452).
; ============================================================================

; Zoom maximal propose au joueur.
Global Const $WINDOW_ZOOM_MAX = 3

; Taille complete du contenu sur un axe au zoom $iZoom : la taille de base, plus
; ce que la zone agrandie ($iZone en x1) gagne en grossissant.
Func WindowLayoutRules_FullSize($iBase, $iZone, $iZoom)
    If $iZoom < 1 Then $iZoom = 1
    Return $iBase + $iZone * ($iZoom - 1)
EndFunc

; Zone cliente minimale sur un axe au zoom $iZoom (issue #1451) : la taille de
; base, ou la vue de jeu encadree agrandie ($iView en x1) si elle est plus grande.
Func WindowLayoutRules_MinClientSize($iBase, $iView, $iZoom)
    If $iZoom < 1 Then $iZoom = 1
    If $iView * $iZoom > $iBase Then Return $iView * $iZoom
    Return $iBase
EndFunc

; Zone cliente prise sur un axe au changement de zoom (issue #1451) : la taille
; complete du hub si l'ecran la loge ($iAvailable : zone de travail, cadre
; deduit), sinon toute la place disponible, jamais sous le minimum.
Func WindowLayoutRules_PreferredClientSize($iFull, $iMin, $iAvailable)
    Local $iSize = ($iFull < $iAvailable ? $iFull : $iAvailable)
    If $iSize < $iMin Then Return $iMin
    Return $iSize
EndFunc

; Taille logique sur un axe : la zone cliente si elle loge le contenu, sinon le
; contenu entier, qui defile. $iReach : etendue voulue quand il defile, pour que
; le defilement atteigne le centrage de la vue de jeu.
Func WindowLayoutRules_LogicalSize($iClient, $iContent, $iReach = 0)
    If $iClient >= $iContent Then Return $iClient
    If $iReach > $iContent Then Return $iReach
    Return $iContent
EndFunc

; Plus grand zoom (1..$iZoomCap) dont la vue de jeu encadree ($iViewW x $iViewH en
; x1) peut etre visible en entier (issue #1451) : agrandie, cadre de fenetre
; compris, elle tient dans la zone de travail de l'ecran. Toujours au moins 1.
Func WindowLayoutRules_MaxZoom($iWorkW, $iWorkH, $iFrameW, $iFrameH, $iViewW, $iViewH, $iZoomCap = $WINDOW_ZOOM_MAX)
    Local $iBest = 1
    For $iZoom = 2 To $iZoomCap
        If $iViewW * $iZoom + $iFrameW > $iWorkW Then ExitLoop
        If $iViewH * $iZoom + $iFrameH > $iWorkH Then ExitLoop
        $iBest = $iZoom
    Next
    Return $iBest
EndFunc

; ---------------------------------------------------------------------------
; Resserrement des ecrans hors hub (issue #1452)
; ---------------------------------------------------------------------------

; Taille resserree : la normale si la place $iRoom la loge, sinon la place, jamais
; sous le plancher.
Func WindowLayoutRules_TightSize($iNormal, $iMin, $iRoom)
    If $iRoom >= $iNormal Then Return $iNormal
    If $iRoom < $iMin Then Return $iMin
    Return $iRoom
EndFunc

; Largeur en x1 de la zone agrandie d'un ecran, a cote de $iFixed pixels qui ne
; grossissent pas, dans $iAvail pixels ecran (0 : sans limite).
Func WindowLayoutRules_TightZone($iNormal, $iMin, $iFixed, $iZoom, $iAvail)
    If $iAvail <= 0 Then Return $iNormal
    If $iZoom < 1 Then $iZoom = 1
    Return WindowLayoutRules_TightSize($iNormal, $iMin, Floor(($iAvail - $iFixed) / $iZoom))
EndFunc

; Taille d'un element d'un bloc large de $iW : $iNormal a partir de la largeur
; normale du bloc, $iMin a son plancher, proportionnelle entre les deux. Arrondie
; en dessous : la somme des elements tient dans le bloc.
Func WindowLayoutRules_TightColumn($iNormal, $iMin, $iW, $iNormalW, $iMinW)
    If $iW >= $iNormalW Then Return $iNormal
    If $iW <= $iMinW Then Return $iMin
    Return $iMin + Floor((($iNormal - $iMin) * ($iW - $iMinW)) / ($iNormalW - $iMinW))
EndFunc

; ---------------------------------------------------------------------------
; Defilement de la fenetre (issue #1451)
; ---------------------------------------------------------------------------

; Defilement maximal sur un axe : ce que le contenu logique depasse de la fenetre.
Func WindowLayoutRules_MaxScroll($iLogical, $iClient)
    If $iLogical <= $iClient Then Return 0
    Return $iLogical - $iClient
EndFunc

Func WindowLayoutRules_ClampScroll($iPos, $iMax)
    $iPos = Int($iPos)
    If $iPos > $iMax Then $iPos = $iMax
    If $iPos < 0 Then $iPos = 0
    Return $iPos
EndFunc

; Defilement qui centre le segment [$iStart, $iStart + $iSize[ dans la fenetre.
Func WindowLayoutRules_CenterScroll($iStart, $iSize, $iClient, $iMax)
    Return WindowLayoutRules_ClampScroll(Floor($iStart + ($iSize - $iClient) / 2), $iMax)
EndFunc

; Plus petit defilement qui montre tout le segment depuis $iPos. Segment plus
; grand que la fenetre : son debut.
Func WindowLayoutRules_ScrollToShow($iPos, $iStart, $iSize, $iClient, $iMax)
    If $iSize >= $iClient Or $iStart < $iPos Then
        $iPos = $iStart
    ElseIf $iStart + $iSize > $iPos + $iClient Then
        $iPos = $iStart + $iSize - $iClient
    EndIf
    Return WindowLayoutRules_ClampScroll($iPos, $iMax)
EndFunc

; Colonne de hauteur $iH posee en $iTop qui accompagne le defilement (issue #1457) :
; plus grand decalage. Son haut ne passe pas $iLimitTop, ni son bas $iLimitBottom.
Func WindowLayoutRules_ColumnMaxOffset($iTop, $iH, $iLimitTop, $iLimitBottom)
    Local $iMax = $iLimitTop - $iTop
    Local $iRoom = $iLimitBottom - $iTop - $iH
    If $iRoom < $iMax Then $iMax = $iRoom
    If $iMax < 0 Then $iMax = 0
    Return $iMax
EndFunc

; Decalage de la colonne : immobile tant que son haut est dans la fenetre, puis
; collee au haut de la fenetre jusqu'a $iMaxOffset.
Func WindowLayoutRules_ColumnOffset($iScroll, $iTop, $iMaxOffset)
    Return WindowLayoutRules_ClampScroll($iScroll - $iTop, $iMaxOffset)
EndFunc

; Barre de defilement : longueur du curseur sur une piste de $iTrack pixels, pour
; un defilement maximal $iMax. Jamais sous $iMinThumb ni au-dela de la piste.
Func WindowLayoutRules_BarThumbSize($iTrack, $iMax, $iMinThumb)
    If $iTrack <= 0 Then Return 0
    Local $iThumb = Int(($iTrack * $iTrack) / ($iTrack + $iMax))
    If $iThumb < $iMinThumb Then $iThumb = $iMinThumb
    If $iThumb > $iTrack Then $iThumb = $iTrack
    Return $iThumb
EndFunc

; Ecart du curseur au debut de la piste, et l'inverse (curseur qu'on fait glisser).
Func WindowLayoutRules_BarThumbOffset($iTrack, $iThumb, $iPos, $iMax)
    If $iMax <= 0 Or $iTrack <= $iThumb Then Return 0
    Return Int((($iTrack - $iThumb) * $iPos) / $iMax)
EndFunc

Func WindowLayoutRules_BarScrollFromThumb($iTrack, $iThumb, $iOffset, $iMax)
    If $iMax <= 0 Or $iTrack <= $iThumb Then Return 0
    Return WindowLayoutRules_ClampScroll(Round(($iOffset * $iMax) / ($iTrack - $iThumb)), $iMax)
EndFunc

; Partie visible d'une zone agrandie, en x1 : coin $iOrigin, taille $iSize en x1,
; fenetre [$iScroll, $iScroll + $iClient[. Pixels entames exclus. Rien de visible :
; toute la zone.
Func WindowLayoutRules_VisibleSpan($iScroll, $iClient, $iOrigin, $iZoom, $iSize, ByRef $iStart, ByRef $iEnd)
    If $iZoom < 1 Then $iZoom = 1
    $iStart = Ceiling(($iScroll - $iOrigin) / $iZoom)
    $iEnd = Floor(($iScroll + $iClient - $iOrigin) / $iZoom)
    If $iStart < 0 Then $iStart = 0
    If $iEnd > $iSize Then $iEnd = $iSize
    If $iEnd > $iStart Then Return
    $iStart = 0
    $iEnd = $iSize
EndFunc

; Infobulle de taille $iSize placee en $iPos, ramenee dans [$iMin, $iMax[. Trop
; grande : collee au debut.
Func WindowLayoutRules_ClampToSpan($iPos, $iSize, $iMin, $iMax)
    If $iPos + $iSize > $iMax Then $iPos = $iMax - $iSize
    If $iPos < $iMin Then $iPos = $iMin
    Return $iPos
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
