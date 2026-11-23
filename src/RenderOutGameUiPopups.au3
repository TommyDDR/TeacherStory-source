#include-once

; Popups de l'UI hors-jeu (issue #521) : chrome, parsing du markup couleur,
; wrapping de texte, et popups specifiques (XP, grade, helper). Fonctions
; extraites de RenderOutGameUi sans modification. Render_DrawSimpleHelperPopupToGraphics
; reste appele par d'autres ecrans (ChezSoi, MissionEnd...) : resolution runtime.
; Globals/constantes/primitives restent dans RenderOutGameUi (inclus avant).

; Dimensions du pointeur (triangle d'ancrage) partagees par le placement vertical
; (au-dessus / en dessous de l'ancre) et lateral (a gauche / a droite).
Global Const $POPUP_POINTER_H = 7
Global Const $POPUP_POINTER_W = $POPUP_POINTER_H * 2
Global Const $POPUP_MARGIN = 6
; $POPUP_CONTENT_PADDING (marge interne partagee) est declare dans l'en-tete de
; main.au3 : il est consomme par des modules inclus avant celui-ci.
; Largeur minimale d'une popup : en dessous, le triangle d'ancrage (largeur
; $POPUP_POINTER_W, borne a 10 px des bords par la chrome) ne tient plus.
Global Const $POPUP_MIN_WIDTH = $POPUP_POINTER_H * 3

; Cote du pointeur de la chrome de popup :
;   VERTICAL = comportement historique (au-dessus / en dessous de l'ancre) ;
;   LEFT     = pointeur sur le bord gauche, popup a droite de l'ancre ;
;   RIGHT    = pointeur sur le bord droit, popup a gauche de l'ancre.
Global Const $POPUP_POINTER_VERTICAL = 0
Global Const $POPUP_POINTER_LEFT = 1
Global Const $POPUP_POINTER_RIGHT = 2

; Popup minimaliste : un titre en accent (optionnel) + un corps de texte qui
; s'enroule, sans icone ni ligne d'en-tete. Reutilise la chrome partagee des
; autres popups. Un titre vide masque la ligne de titre (corps seul).
Func Render_DrawTitleBodyPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sTitle, $sBody)
    Local $iPadding = $POPUP_CONTENT_PADDING
    Local $iTitleH = 16
    Local $iTitleBodyGap = 4
    Local $iBodyTextSize = $FONT_SMALL
    Local $bHasTitle = ($sTitle <> "")
    ; Largeur adaptee au contenu : on part de la largeur naturelle (mono-ligne) du
    ; corps, plafonnee a $iMaxTextWidth pour que les textes longs s'enroulent. Un
    ; titre plus large que ce plafond peut elargir la popup (il reste mono-ligne).
    Local $iMaxTextWidth = 184
    Local $iTextWidth = $iMaxTextWidth
    Local $aBodyMeasure = Render_MeasureSmallText($hGraphics, $sBody, $iBodyTextSize)
    If IsArray($aBodyMeasure) Then
        Local $iBodyNaturalW = Int($aBodyMeasure[0]) - (2 * $SMALL_TEXT_PADDING_X) + 4
        If $iBodyNaturalW < $iTextWidth Then $iTextWidth = $iBodyNaturalW
    EndIf
    If $bHasTitle Then
        Local $iTitleNaturalW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sTitle, 10, True) + 4
        If $iTitleNaturalW > $iTextWidth Then $iTextWidth = $iTitleNaturalW
    EndIf
    If $iTextWidth < 24 Then $iTextWidth = 24
    Local $iPopupWidth = $iTextWidth + ($iPadding * 2)
    If $iPopupWidth < $POPUP_MIN_WIDTH Then
        $iPopupWidth = $POPUP_MIN_WIDTH
        $iTextWidth = $iPopupWidth - ($iPadding * 2)
    EndIf
    Local $iBodyHeight = Render_DrawHelperPopupMeasureTextHeight($hGraphics, $sBody, $iBodyTextSize, $iTextWidth)
    If $iBodyHeight < 16 Then $iBodyHeight = 16

    Local $iTitleBlockH = ($bHasTitle ? $iTitleH + $iTitleBodyGap : 0)
    Local $iPopupHeight = $iPadding + $iTitleBlockH + $iBodyHeight + $iPadding

    Local $iPopupX = 0, $iPopupY = 0, $bDrawBelow = False, $iPointerX = 0
    Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $COLOR_POPUP_BG, $iPopupX, $iPopupY, $bDrawBelow, $iPointerX)

    Local $iContentX = $iPopupX + $iPadding
    Local $iContentY = $iPopupY + $iPadding
    If $bHasTitle Then
        RenderOutGameUi_DrawText($hGraphics, $sTitle, $iContentX, $iContentY, 10, 0xFFF0B326, True, $iTextWidth, $iTitleH)
    EndIf
    SkillsUi_DrawTokenizedSmallText($hGraphics, $sBody, $iContentX, $iContentY + $iTitleBlockH, $iBodyTextSize, 0xFFF1F1F1, $iTextWidth)
EndFunc

Func RenderOutGameUi_DrawXpPopup($hGraphics)
    If Not $g_iOutUiHoveredXp Then
        Return
    EndIf

    ; Au plafond de grade, la jauge est toujours pleine (issue #1365) : la popup
    ; l'explique au lieu d'afficher une valeur d'XP (issue #389).
    If Progression_IsTeacherAtGradeCap() Then
        Local $iCapAnchorX = $g_iOutUiXpRectX + Int($g_iOutUiXpRectW / 2)
        Local $iCapAnchorY = $g_iOutUiXpRectY + RenderOutGameUi_GetLeftColumnOffsetY()
        ; Meme contenu au meme endroit : le calque est repose tel quel, sans
        ; refaire son dessin a chaque frame (issue #1193). Les deux formes de la
        ; popup partagent le calque « xp » : leurs cles se distinguent par leur
        ; prefixe.
        Local $sCapText = L10n_Get("OutUi_MaxLevelYearPopup")
        Local $sCapKey = "plafond|" & $sCapText & "|" & $iCapAnchorX & "|" & $iCapAnchorY
        If PopupAnim_ReuseLayer($hGraphics, "xp", $sCapKey, False) Then Return
        Local $hLcap = PopupAnim_BeginLayer($hGraphics, "xp")
        Render_DrawSimpleHelperPopupToGraphics($hLcap, $iCapAnchorX, $iCapAnchorY, $sCapText)
        PopupAnim_EndLayer($hGraphics, "xp", False, $sCapKey)
        Return
    EndIf

    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    Local $sXpValue = ""
    If $iRequired > 0 Then
        ; Barre pleine en attente du choix de skill (issue #379) : on n'affiche
        ; jamais plus que le requis, pour lire "100/100" et non "250/100".
        Local $iXpShown = Int($g_tScene[$SCENE_PROF_XP])
        If $iXpShown > $iRequired Then
            $iXpShown = $iRequired
        EndIf
        $sXpValue = String($iXpShown) & "/" & String(Int($iRequired))
    Else
        $sXpValue = String(Int($g_tScene[$SCENE_PROF_XP])) & "/MAX"
    EndIf

    Local $iAnchorX = $g_iOutUiXpRectX + Int($g_iOutUiXpRectW / 2)
    Local $iAnchorY = $g_iOutUiXpRectY + RenderOutGameUi_GetLeftColumnOffsetY()
    ; Meme contenu au meme endroit : calque repose tel quel (issue #1193).
    Local $sXpText = "[0xFFFFFF]" & L10n_Get("OutUi_YourExperience") & @LF & "[0xFFC400]" & $sXpValue
    Local $sXpKey = "valeur|" & $sXpText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "xp", $sXpKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "xp")
    ; Seule popup a garder ses lignes centrees (libelle court + valeur) : partout
    ; ailleurs le contenu est cale a gauche.
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sXpText, _
            $COLOR_POPUP_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 220, True)
    PopupAnim_EndLayer($hGraphics, "xp", False, $sXpKey)
EndFunc

; Nom du grade associe au nombre d'annees scolaires realisees (issue #419).
Func RenderOutGameUi_GetGradeName($iGrade)
    Switch $iGrade
        Case 1
            Return L10n_Get("GradeName_1")
        Case 2
            Return L10n_Get("GradeName_2")
        Case 3
            Return L10n_Get("GradeName_3")
        Case 4
            Return L10n_Get("GradeName_4")
        Case 5
            Return L10n_Get("GradeName_5")
        Case 6
            Return L10n_Get("GradeName_6")
        Case 7
            Return L10n_Get("GradeName_7")
        Case 8
            Return L10n_Get("GradeName_8")
        Case Else
            Return L10n_Get("GradeName_Default")
    EndSwitch
EndFunc

Func RenderOutGameUi_DrawGradePopup($hGraphics)
    If Not $g_iOutUiHoveredGrade Then
        Return
    EndIf

    ; Numero = grade reel (non plafonne) ; nom = grade plafonne a 9 (issue #1371).
    Local $iGrade = Progression_GetRealGrade()
    Local $iAnchorX = $g_iOutUiGradeRectX + Int($g_iOutUiGradeRectW / 2)
    Local $iAnchorY = $g_iOutUiGradeRectY + RenderOutGameUi_GetLeftColumnOffsetY()
    ; Meme contenu au meme endroit : le calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sGradeText = "[0xFFFFFF]" & L10n_Get("OutUi_GradeWord") & " " & $iGrade & " : [0xFFC400]" & RenderOutGameUi_GetGradeName(RenderOutGameUi_GetTopStatusGrade()) & @LF & "[0xFFFFFF]" & L10n_Get("OutUi_GradePopupDesc")
    Local $sGradeKey = $sGradeText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "grade", $sGradeKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "grade")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sGradeText)
    PopupAnim_EndLayer($hGraphics, "grade", False, $sGradeKey)
EndFunc

Func Render_DrawHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sHeaderLabel, $sHeaderValue, $iIconAsset, $sAccentTitle, $sBodyText)
    Local $iPopupWidth = 278
    Local $iPadding = $POPUP_CONTENT_PADDING
    ; Taille reelle des icones de skill dessinees ici (echelle 1) + espace avant
    ; le titre et la description : sans ca le texte chevauchait l'icone (#763).
    Local $iIconBoxSize = 40
    Local $iIconTextGap = 10
    Local $iHeaderH = 18
    Local $iAccentH = 18
    Local $iIconDrawTop = 5
    Local $iBodyDrawTop = 19
    ; Decalage du bloc de texte par rapport au bord gauche de la popup.
    Local $iTextOffsetX = $iPadding + $iIconDrawTop + $iIconBoxSize + $iIconTextGap
    Local $iBodyTextWidth = $iPopupWidth - $iTextOffsetX - $iPadding
    If $iBodyTextWidth < 24 Then $iBodyTextWidth = 24
    Local $iBodyTextSize = $FONT_SMALL
    Local $iBodyHeight = Render_DrawHelperPopupMeasureTextHeight($hGraphics, $sBodyText, $iBodyTextSize, $iBodyTextWidth)
    If $iBodyHeight < 18 Then $iBodyHeight = 18

    Local $iContentBottom = $iBodyDrawTop + $iBodyHeight
    If $iContentBottom < ($iIconDrawTop + $iIconBoxSize) Then
        $iContentBottom = $iIconDrawTop + $iIconBoxSize
    EndIf
    Local $iPopupHeight = $iPadding + $iHeaderH + ($iContentBottom + 2) + $iPadding

    Local $iPopupX = 0, $iPopupY = 0, $bDrawBelow = False, $iPointerX = 0
    Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $COLOR_POPUP_BG, $iPopupX, $iPopupY, $bDrawBelow, $iPointerX)

    Local $iContentX = $iPopupX + $iPadding
    Local $iContentY = $iPopupY + $iPadding
    RenderOutGameUi_DrawText($hGraphics, $sHeaderLabel & " : ", $iContentX, $iContentY, 10, $COLOR_WHITE, True, 110, $iHeaderH)
    RenderOutGameUi_DrawText($hGraphics, $sHeaderValue, $iContentX + RenderOutGameUi_MeasureTextWidth($hGraphics, $sHeaderLabel & " : ", 10, True), $iContentY, 10, $COLOR_WHITE, False, $iPopupWidth - ($iPadding * 2) - 110, $iHeaderH)

    $iContentY += $iHeaderH
    If $iIconAsset >= 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $iIconAsset, $iContentX + $iIconDrawTop, $iContentY + $iIconDrawTop, 1)
    EndIf

    Local $iTextX = $iPopupX + $iTextOffsetX
    RenderOutGameUi_DrawText($hGraphics, $sAccentTitle, $iTextX, $iContentY + 2, 10, 0xFFF0B326, True, $iBodyTextWidth, $iAccentH)
    SkillsUi_DrawTokenizedSmallText($hGraphics, $sBodyText, $iTextX, $iContentY + $iBodyDrawTop, $iBodyTextSize, 0xFFF1F1F1, $iBodyTextWidth)
EndFunc

; Dessine la chrome partagée des popups (fond + pointer + bordure avec notch).
; Renvoie la position résolue (above ou below) et l'X du pointer pour le placement du contenu.
Func Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $iBgColor, ByRef $iOutPopupX, ByRef $iOutPopupY, ByRef $bOutDrawBelow, ByRef $iOutPointerX, $iBorderColor = $COLOR_POPUP_BORDER, $bBorderOnEdge = False, $iBelowExtraOffsetY = 0, $iPointerSide = $POPUP_POINTER_VERTICAL, $iLateralPointerFromBottom = -1)
    ; Infobulle agrandie d'un ecran plein ecran (issue #1340) : l'ancre, donnee
    ; en coordonnees ecran, passe dans l'ecran de base ou la popup est dessinee.
    If $g_iPopupSpaceZoom > 1 Then
        $iAnchorX = Floor($iAnchorX / $g_iPopupSpaceZoom)
        $iAnchorY = Floor($iAnchorY / $g_iPopupSpaceZoom)
    EndIf
    ; Pointeur lateral (gauche / droite) : la popup se place a cote de l'ancre au
    ; lieu de dessus / dessous. Chemin dedie, geometrie partagee avec le hit-test
    ; via Render_ComputePopupLateralPlacement.
    If $iPointerSide <> $POPUP_POINTER_VERTICAL Then
        Render_DrawPopupChromeLateral($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, _
                $iBgColor, $iBorderColor, $iPointerSide, $iOutPopupX, $iOutPopupY, $iOutPointerX, $iLateralPointerFromBottom)
        $bOutDrawBelow = False
        Return
    EndIf

    Local $iPointerH = $POPUP_POINTER_H
    Local $iPointerW = $POPUP_POINTER_W
    Local $iPopupMargin = $POPUP_MARGIN
    ; Decalage vertical de la popup quand elle part en dessous de l'ancrage.
    ; $iBelowExtraOffsetY (>0 pour les popups d'eleve) descend la popup pour
    ; que l'eleve reste visible au-dessus au lieu d'etre recouvert.
    Local $iBelowOffsetY = 12 + $iBelowExtraOffsetY

    $iAnchorX = Int($iAnchorX) + 0.5
    $iAnchorY = Int($iAnchorY) + 0.5

    $iPopupWidth += Mod($iPopupWidth, 2)

    Local $iPopupX = $iAnchorX - $iPopupWidth / 2
    Local $iPopupY = 0
    Local $bDrawBelow = False

    ; Partie visible de la cible : la popup y reste (issue #1451).
    Local $iBoundsL, $iBoundsT, $iBoundsR, $iBoundsB
    ViewScroll_GetPopupBounds($iBoundsL, $iBoundsT, $iBoundsR, $iBoundsB)

    ; Choix above / below selon l'espace dispo autour de l'ancrage.
    Local $iAvailableAbove = $iAnchorY - $iBoundsT - $iPointerH - $iPopupMargin
    Local $iAvailableBelow = $iBoundsB - ($iAnchorY + $iBelowOffsetY) - $iPopupMargin
    If $iAvailableAbove < 0 Then $iAvailableAbove = 0
    If $iAvailableBelow < 0 Then $iAvailableBelow = 0

    If $iPopupHeight <= $iAvailableAbove Then
        $iPopupY = $iAnchorY - $iPopupHeight - $iPointerH
    ElseIf $iPopupHeight <= $iAvailableBelow Then
        $iPopupY = $iAnchorY + $iBelowOffsetY
        $bDrawBelow = True
    ElseIf $iAvailableBelow > $iAvailableAbove Then
        $iPopupY = $iAnchorY + $iBelowOffsetY
        $bDrawBelow = True
    Else
        $iPopupY = $iAnchorY - $iPopupHeight - $iPointerH
    EndIf

    ; Clamping pour rester dans la partie visible.
    If $iPopupX < $iBoundsL + $iPopupMargin Then $iPopupX = $iBoundsL + $iPopupMargin
    If $iPopupX + $iPopupWidth > $iBoundsR - $iPopupMargin Then
        $iPopupX = $iBoundsR - $iPopupWidth - $iPopupMargin
    EndIf
    If $iPopupY < $iBoundsT + $iPopupMargin Then $iPopupY = $iBoundsT + $iPopupMargin
    Local $iPopupMaxY = $iBoundsB - $iPopupHeight - $iPopupMargin
    If $iPopupMaxY < $iBoundsT + $iPopupMargin Then $iPopupMaxY = $iBoundsT + $iPopupMargin
    If $iPopupY > $iPopupMaxY Then $iPopupY = $iPopupMaxY

    Local $iPointerX = $iAnchorX
    If $iPointerX < $iPopupX + 10 Then $iPointerX = $iPopupX + 10
    If $iPointerX > $iPopupX + $iPopupWidth - 10 Then $iPointerX = $iPopupX + $iPopupWidth - 10

    Local $hBrushBg = Render_CreateSolidBrush($iBgColor)
    Local $hPenBg = _GDIPlus_PenCreate($iBgColor, 1)

    Local $aPoints[8][2]
    Local $hPath = _GDIPlus_PathCreate()
    If $hPath <> 0 Then
        Local $iPointerHalf = $iPointerW / 2
        Local $iLeft = $iPopupX
        Local $iRight = $iPopupX + $iPopupWidth
        Local $iTop = $iPopupY
        Local $iBottom = $iPopupY + $iPopupHeight
        Local $iPointerLeft = $iPointerX - $iPointerHalf
        Local $iPointerRight = $iPointerX + $iPointerHalf
        If $bDrawBelow Then
            ; Rectangle popup + triangle pointer en haut.
            Local $aTmp[8][2] = [ _
                    [7, 0], _
                    [$iLeft, $iTop], _
                    [$iPointerLeft, $iTop], _
                    [$iPointerX, $iTop - $iPointerH], _
                    [$iPointerRight, $iTop], _
                    [$iRight, $iTop], _
                    [$iRight, $iBottom], _
                    [$iLeft, $iBottom] _
            ]
            $aPoints = $aTmp
        Else
            ; Rectangle popup + triangle pointer en bas.
            Local $aTmp[8][2] = [ _
                    [7, 0], _
                    [$iLeft, $iTop], _
                    [$iRight, $iTop], _
                    [$iRight, $iBottom], _
                    [$iPointerRight, $iBottom], _
                    [$iPointerX, $iBottom + $iPointerH], _
                    [$iPointerLeft, $iBottom], _
                    [$iLeft, $iBottom] _
            ]
            $aPoints = $aTmp
        EndIf
        _GDIPlus_PathAddPolygon($hPath, $aPoints)
        _GDIPlus_PenSetAlignment($hPenBg, 1)
        _GDIPlus_GraphicsFillPath($hGraphics, $hPath, $hBrushBg)
        _GDIPlus_GraphicsDrawPath($hGraphics, $hPath, $hPenBg)

    EndIf
    _GDIPlus_BrushDispose($hBrushBg)
    _GDIPlus_PenDispose($hPenBg)

    Local $hBorderPen = _GDIPlus_PenCreate($iBorderColor, 1)
    If $hBorderPen <> 0 Then
        ; Pen aligne a l'interieur du path : evite l'asymetrie de la regle
        ; "exclusive endpoint" qui fait disparaitre un pixel sur les segments
        ; allant vers la gauche ou vers le haut.
        _GDIPlus_PenSetAlignment($hBorderPen, 1)
        Local $hBorderPath = _GDIPlus_PathCreate()
        If $hBorderPath <> 0 Then
            Local $aTmp = Render_CalculatePopupOutline($aPoints, $bDrawBelow)
            _GDIPlus_PathAddPolygon($hBorderPath, $aTmp)
            If $bBorderOnEdge Then
                _GDIPlus_GraphicsDrawPath($hGraphics, $hPath, $hBorderPen)
            Else
                _GDIPlus_GraphicsDrawPath($hGraphics, $hBorderPath, $hBorderPen)
            EndIf
            _GDIPlus_PathDispose($hBorderPath)
        EndIf
        _GDIPlus_PenDispose($hBorderPen)
    EndIf

    If $hPath <> 0 Then
        _GDIPlus_PathDispose($hPath)
    EndIf

    $iOutPopupX = $iPopupX
    $iOutPopupY = $iPopupY
    $bOutDrawBelow = $bDrawBelow
    $iOutPointerX = $iPointerX

    ; Bounding box pour l'animation de popup (issue #581) : rectangle + marge pour
    ; le pointeur (au-dessus OU en dessous) et la bordure. Lu par PopupAnim_EndLayer
    ; pour ne compositer que cette zone du calque.
    Local $iBoundsMargin = $iPointerH + 2
    $g_iPopupBoundsX = $iPopupX - 2
    $g_iPopupBoundsY = $iPopupY - $iBoundsMargin
    $g_iPopupBoundsW = $iPopupWidth + 4
    $g_iPopupBoundsH = $iPopupHeight + (2 * $iBoundsMargin)
EndFunc

; Placement d'une popup a pointeur lateral. Geometrie pure (aucun rendu) : la
; popup est centree verticalement sur l'ancre et posee a gauche ou a droite,
; a $POPUP_POINTER_H de l'ancre, puis recadree dans la vue. $iPointerY est
; l'ordonnee du pointeur, calee sur l'ancre et bornee dans le bord de la popup.
; $iPointerFromBottom >= 0 : la popup monte depuis l'ancre, le pointeur a cet
; ecart de son bas (bulle « ambiant » de l'original, Iso.ambiant : ay = h - 10).
; Partage entre la chrome (rendu) et les hit-tests appelants pour rester coherent.
Func Render_ComputePopupLateralPlacement($iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $iPointerSide, ByRef $iPopupX, ByRef $iPopupY, ByRef $iPointerY, $iPointerFromBottom = -1)
    Local $iViewW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iViewH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    If $iPointerSide = $POPUP_POINTER_RIGHT Then
        $iPopupX = $iAnchorX - $POPUP_POINTER_H - $iPopupWidth
    Else
        $iPopupX = $iAnchorX + $POPUP_POINTER_H
    EndIf
    If $iPointerFromBottom >= 0 Then
        $iPopupY = $iAnchorY - $iPopupHeight + $iPointerFromBottom
    Else
        $iPopupY = $iAnchorY - Int($iPopupHeight / 2)
    EndIf

    ; Recadrage dans la vue.
    If $iPopupX + $iPopupWidth > $iViewW - $POPUP_MARGIN Then $iPopupX = $iViewW - $iPopupWidth - $POPUP_MARGIN
    If $iPopupX < $POPUP_MARGIN Then $iPopupX = $POPUP_MARGIN
    If $iPopupY + $iPopupHeight > $iViewH - $POPUP_MARGIN Then $iPopupY = $iViewH - $iPopupHeight - $POPUP_MARGIN
    If $iPopupY < $POPUP_MARGIN Then $iPopupY = $POPUP_MARGIN

    ; Pointeur cale sur l'ancre, borne pour rester sur le bord (10px de retrait).
    $iPointerY = $iAnchorY
    If $iPointerY < $iPopupY + 10 Then $iPointerY = $iPopupY + 10
    If $iPointerY > $iPopupY + $iPopupHeight - 10 Then $iPointerY = $iPopupY + $iPopupHeight - 10
EndFunc

; Dessin de la chrome (fond + bordure + pointeur lateral). Le pointeur est un
; triangle sur le bord gauche (popup a droite de l'ancre) ou droit (popup a
; gauche). La bordure est tracee sur le meme chemin que le fond.
Func Render_DrawPopupChromeLateral($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $iBgColor, $iBorderColor, $iPointerSide, ByRef $iOutPopupX, ByRef $iOutPopupY, ByRef $iOutPointerX, $iPointerFromBottom = -1)
    Local $iPopupX = 0, $iPopupY = 0, $iPointerY = 0
    Render_ComputePopupLateralPlacement($iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $iPointerSide, $iPopupX, $iPopupY, $iPointerY, $iPointerFromBottom)

    Local $iLeft = $iPopupX
    Local $iRight = $iPopupX + $iPopupWidth
    Local $iTop = $iPopupY
    Local $iBottom = $iPopupY + $iPopupHeight
    Local $iHalf = Int($POPUP_POINTER_W / 2)

    Local $aPoints[8][2]
    If $iPointerSide = $POPUP_POINTER_RIGHT Then
        ; Rectangle + triangle sur le bord droit (pointe vers la droite).
        Local $aTmp[8][2] = [ _
                [7, 0], _
                [$iLeft, $iTop], _
                [$iRight, $iTop], _
                [$iRight, $iPointerY - $iHalf], _
                [$iRight + $POPUP_POINTER_H, $iPointerY], _
                [$iRight, $iPointerY + $iHalf], _
                [$iRight, $iBottom], _
                [$iLeft, $iBottom] _
        ]
        $aPoints = $aTmp
    Else
        ; Rectangle + triangle sur le bord gauche (pointe vers la gauche).
        Local $aTmp[8][2] = [ _
                [7, 0], _
                [$iLeft, $iTop], _
                [$iRight, $iTop], _
                [$iRight, $iBottom], _
                [$iLeft, $iBottom], _
                [$iLeft, $iPointerY + $iHalf], _
                [$iLeft - $POPUP_POINTER_H, $iPointerY], _
                [$iLeft, $iPointerY - $iHalf] _
        ]
        $aPoints = $aTmp
    EndIf

    Local $hBrushBg = Render_CreateSolidBrush($iBgColor)
    Local $hPath = _GDIPlus_PathCreate()
    If $hPath <> 0 Then
        _GDIPlus_PathAddPolygon($hPath, $aPoints)
        _GDIPlus_GraphicsFillPath($hGraphics, $hPath, $hBrushBg)
        Local $hBorderPen = _GDIPlus_PenCreate($iBorderColor, 1)
        If $hBorderPen <> 0 Then
            _GDIPlus_PenSetAlignment($hBorderPen, 1)
            _GDIPlus_GraphicsDrawPath($hGraphics, $hPath, $hBorderPen)
            _GDIPlus_PenDispose($hBorderPen)
        EndIf
        _GDIPlus_PathDispose($hPath)
    EndIf
    _GDIPlus_BrushDispose($hBrushBg)

    $iOutPopupX = $iPopupX
    $iOutPopupY = $iPopupY
    $iOutPointerX = ($iPointerSide = $POPUP_POINTER_RIGHT) ? $iRight + $POPUP_POINTER_H : $iLeft - $POPUP_POINTER_H

    Local $iBoundsMargin = $POPUP_POINTER_H + 2
    $g_iPopupBoundsX = $iPopupX - $iBoundsMargin
    $g_iPopupBoundsY = $iPopupY - 2
    $g_iPopupBoundsW = $iPopupWidth + (2 * $iBoundsMargin)
    $g_iPopupBoundsH = $iPopupHeight + 4
EndFunc

Func Render_CalculatePopupOutline($aPoints, $bDrawBelow, $offset = 0)
    If $bDrawBelow Then
        Local $aTmp[8][2] = [ _
                [7, 0], _
                [$aPoints[1][0]-$offset, $aPoints[1][1]-$offset], _
                [$aPoints[2][0], $aPoints[2][1]-$offset], _
                [$aPoints[3][0], $aPoints[3][1]-$offset], _
                [$aPoints[4][0], $aPoints[4][1]-$offset], _
                [$aPoints[5][0]+$offset, $aPoints[5][1]-$offset], _
                [$aPoints[6][0]+$offset, $aPoints[6][1]+$offset], _
                [$aPoints[7][0]-$offset, $aPoints[7][1]+$offset] _
        ]
        Return $aTmp
    Else
        Local $aTmp[8][2] = [ _
                [7, 0], _
                [$aPoints[1][0]-$offset, $aPoints[1][1]-$offset], _
                [$aPoints[2][0]+$offset, $aPoints[2][1]-$offset], _
                [$aPoints[3][0]+$offset, $aPoints[3][1]+$offset], _
                [$aPoints[4][0], $aPoints[4][1]+$offset], _
                [$aPoints[5][0], $aPoints[5][1]+$offset], _
                [$aPoints[6][0], $aPoints[6][1]+$offset], _
                [$aPoints[7][0]-$offset, $aPoints[7][1]+$offset] _
        ]
        Return $aTmp
    EndIf
EndFunc

; Traduit le gras inline (portions entre marqueurs "**") en markup couleur, seule
; emphase que Render_ParseColorMarkup sache lire (issue #820). Les cles i18n
; issues de l'export d'origine (docs/textes/*.bin, section generee de ui.txt)
; notent leur emphase avec "**" : on la convertit au rendu plutot que de diverger
; de l'export. Le texte hors marqueurs est remis a $sNormalMarkup, le parseur
; n'ayant pas de balise « retour a la couleur par defaut ».
Func Render_BoldMarkupToColorMarkup($sContent, $sBoldMarkup = "[0xF9BB44]", $sNormalMarkup = "[0xFFFFFF]")
    Local $aSegments = StringSplit(String($sContent), "**", 1)
    If $aSegments[0] < 2 Then
        Return String($sContent)
    EndIf

    Local $sOut = ""
    For $iSeg = 1 To $aSegments[0]
        If $aSegments[$iSeg] = "" Then
            ContinueLoop
        EndIf
        ; Segments d'index pair = portions qui etaient entre marqueurs.
        If Mod($iSeg, 2) = 0 Then
            $sOut &= $sBoldMarkup & $aSegments[$iSeg] & $sNormalMarkup
        Else
            $sOut &= $aSegments[$iSeg]
        EndIf
    Next

    Return $sOut
EndFunc

; Parse un contenu au format markup couleur en segments [ligne, couleur, texte].
; - "[0xRRGGBB]" fixe la couleur (RGB 6 chiffres) du texte qui suit, jusqu'a la
;   balise suivante (la couleur reste active d'une ligne a l'autre).
; - Le texte avant toute balise prend la couleur par defaut $iDefaultColor.
; - Les sauts de ligne (@CRLF/@CR/@LF) decoupent les lignes (index 0-based).
; Renvoie un tableau [n][3] : [0]=index de ligne, [1]=couleur ARGB, [2]=texte.
Func Render_ParseColorMarkup($sContent, $iDefaultColor)
    Local $sNorm = StringReplace(StringReplace(String($sContent), @CRLF, @LF), @CR, @LF)
    Local $aLines = StringSplit($sNorm, @LF, 1)
    ; Colonnes : ligne | couleur | texte | bloc source. Le bloc source (index de
    ; la ligne d'origine) survit a l'enroulement : il sert a espacer les blocs
    ; du contenu sans separer les lignes d'un meme paragraphe (US #781).
    Local $aSegs[1][4]
    Local $iCount = 0
    Local $iCurColor = $iDefaultColor
    For $iLine = 1 To $aLines[0]
        Local $aParts = StringRegExp($aLines[$iLine], "(\[0x[0-9A-Fa-f]{6}\]|[^\[]+|\[)", 3)
        Local $bAdded = False
        If IsArray($aParts) Then
            For $i = 0 To UBound($aParts) - 1
                Local $sPart = $aParts[$i]
                If StringRegExp($sPart, "^\[0x[0-9A-Fa-f]{6}\]$") Then
                    $iCurColor = Int("0xFF" & StringMid($sPart, 4, 6))
                    ContinueLoop
                EndIf
                ReDim $aSegs[$iCount + 1][4]
                $aSegs[$iCount][0] = $iLine - 1
                $aSegs[$iCount][1] = $iCurColor
                $aSegs[$iCount][2] = $sPart
                $aSegs[$iCount][3] = $iLine - 1
                $iCount += 1
                $bAdded = True
            Next
        EndIf
        ; Ligne vide : on garde un segment vide pour qu'elle occupe sa hauteur.
        If Not $bAdded Then
            ReDim $aSegs[$iCount + 1][4]
            $aSegs[$iCount][0] = $iLine - 1
            $aSegs[$iCount][1] = $iCurColor
            $aSegs[$iCount][2] = ""
            $aSegs[$iCount][3] = $iLine - 1
            $iCount += 1
        EndIf
    Next
    Return $aSegs
EndFunc

; Largeur visuelle d'un segment selon le chemin de police de la popup style XP.
; $vStyle : style de la police normale (True = gras, ou style GDI+ entier).
Func Render_MeasureSimplePopupSegmentWidth($hGraphics, $sText, $bUseSmallFont, $vStyle = True)
    If $sText = "" Then Return 0
    ; Token icone ({life}, {life2}, {boredom}, {xp}) : largeur de l'icone, pas du texte.
    Local $iTokIconW = Render_GetInlineTokenIconWidth($sText)
    If $iTokIconW > 0 Then Return $iTokIconW
    If $bUseSmallFont Then
        Return SkillsUi_MeasureSmallTextWidth($hGraphics, $sText, $FONT_SMALL)
    EndIf
    Return RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, 8, $vStyle)
EndFunc

; Re-decoupe des segments de markup couleur pour isoler chaque token icone
; ({life}, {life2}, {boredom}, {xp}) dans son propre segment (ligne + couleur d'origine
; conservees). Le texte normal reste groupe. Sans token, chaque segment d'entree
; ressort inchange. Permet ensuite de mesurer / dessiner les tokens comme icones.
Func Render_SplitSegmentsOnInlineTokens($aSegs)
    Local $iCount = UBound($aSegs)
    If $iCount < 1 Then
        Return $aSegs
    EndIf

    Local $aOut[1][4]
    Local $iOut = 0
    For $i = 0 To $iCount - 1
        Local $iLine = $aSegs[$i][0]
        Local $iColor = $aSegs[$i][1]
        Local $sText = $aSegs[$i][2]
        Local $iBlock = $aSegs[$i][3]

        Local $aParts = 0
        If $sText <> "" Then
            $aParts = StringRegExp($sText, "(\{life2\}|\{life\}|\{boredom\}|\{xp\}|\{buff\}|\{debuff\}|[^{}]+)", 3)
        EndIf
        ; Segment vide ou non decoupable : on le conserve tel quel.
        If Not IsArray($aParts) Then
            ReDim $aOut[$iOut + 1][4]
            $aOut[$iOut][0] = $iLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = $sText
            $aOut[$iOut][3] = $iBlock
            $iOut += 1
            ContinueLoop
        EndIf
        For $p = 0 To UBound($aParts) - 1
            ReDim $aOut[$iOut + 1][4]
            $aOut[$iOut][0] = $iLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = $aParts[$p]
            $aOut[$iOut][3] = $iBlock
            $iOut += 1
        Next
    Next
    Return $aOut
EndFunc

; Re-enroule des segments de markup couleur (issus de Render_ParseColorMarkup)
; pour qu'aucune ligne ne depasse $iMaxWidth. On coupe aux frontieres de mots ;
; un mot plus large que $iMaxWidth reste seul sur sa ligne (debordement tolere).
; La couleur de chaque segment est preservee, et les sauts de ligne explicites
; (lignes source distinctes) forcent toujours un retour a la ligne.
Func Render_WrapColorMarkupSegments($hGraphics, $aSegs, $iMaxWidth, $bUseSmallFont)
    Local $iCount = UBound($aSegs)
    If $iCount < 1 Then
        Return $aSegs
    EndIf

    Local $aOut[1][4]
    Local $iOut = 0
    Local $iNewLine = 0
    Local $iPrevSrcLine = -1
    Local $iCursorX = 0

    For $i = 0 To $iCount - 1
        Local $iSrcLine = Int($aSegs[$i][0])
        Local $iColor = $aSegs[$i][1]
        Local $sText = $aSegs[$i][2]
        Local $iBlock = $aSegs[$i][3]

        ; Saut de ligne explicite (nouvelle ligne source) : on passe a une nouvelle
        ; ligne de sortie et on remet le curseur au bord gauche.
        If $iSrcLine <> $iPrevSrcLine Then
            If $iPrevSrcLine <> -1 Then
                $iNewLine += 1
                $iCursorX = 0
            EndIf
            $iPrevSrcLine = $iSrcLine
        EndIf

        ; Segment vide : on le conserve pour preserver la hauteur d'une ligne vide.
        If $sText = "" Then
            ReDim $aOut[$iOut + 1][4]
            $aOut[$iOut][0] = $iNewLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = ""
            $aOut[$iOut][3] = $iBlock
            $iOut += 1
            ContinueLoop
        EndIf

        ; Tokens = suites d'espaces ou de non-espaces, pour couper aux espaces.
        Local $aTokens = StringRegExp($sText, "(\s+|\S+)", 3)
        If Not IsArray($aTokens) Then
            ContinueLoop
        EndIf

        For $t = 0 To UBound($aTokens) - 1
            Local $sTok = $aTokens[$t]
            Local $bIsSpace = StringRegExp($sTok, "^\s+$")
            Local $iTokW = Render_MeasureSimplePopupSegmentWidth($hGraphics, $sTok, $bUseSmallFont)

            ; Mot qui ne tient plus sur la ligne courante (non vide) : on enroule.
            If Not $bIsSpace And $iCursorX > 0 And ($iCursorX + $iTokW) > $iMaxWidth Then
                $iNewLine += 1
                $iCursorX = 0
            EndIf
            ; Espace en debut de ligne : on l'ignore (pas d'indentation parasite).
            If $bIsSpace And $iCursorX = 0 Then
                ContinueLoop
            EndIf

            ReDim $aOut[$iOut + 1][4]
            $aOut[$iOut][0] = $iNewLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = $sTok
            $aOut[$iOut][3] = $iBlock
            $iOut += 1
            $iCursorX += $iTokW
        Next
    Next

    Return $aOut
EndFunc

; Rectangle de la derniere popup dessinee par
; Render_DrawSimpleHelperPopupToGraphics, pour l'appelant qui doit savoir ou elle
; est tombee (clic sur l'alerte de jeu, issue #1291).
Global $g_aHelperPopupLastRect[4] = [0, 0, 0, 0]

Func Render_GetLastHelperPopupRect(ByRef $iX, ByRef $iY, ByRef $iWidth, ByRef $iHeight)
    $iX = $g_aHelperPopupLastRect[0]
    $iY = $g_aHelperPopupLastRect[1]
    $iWidth = $g_aHelperPopupLastRect[2]
    $iHeight = $g_aHelperPopupLastRect[3]
EndFunc

; $iPointerSide : $POPUP_POINTER_VERTICAL (au-dessus / en dessous de l'ancre) ou
; pointeur lateral ; $iLateralPointerFromBottom : en lateral, ecart entre le
; pointeur et le bas de la popup (-1 = popup centree sur l'ancre).
Func Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sContent, $iBgColor = $COLOR_POPUP_BG, $bUseSmallFont = False, $iBorderColor = $COLOR_POPUP_BORDER, $bBorderOnEdge = False, $iTextColor = $COLOR_WHITE, $iPadding = $POPUP_CONTENT_PADDING, $iBelowExtraOffsetY = 0, $iMaxWidth = 220, $bCenterLines = False, $iBlockGap = 0, $iPointerSide = $POPUP_POINTER_VERTICAL, $iLateralPointerFromBottom = -1, $iLateralTallTextH = 0, $iItalicBlock = -1)
    ; Le contenu arrive en markup couleur ([0xRRGGBB] + sauts de ligne). On le
    ; decoupe en segments puis on mesure / dessine ligne par ligne. Toutes les
    ; lignes partagent une meme hauteur (police identique) pour rester alignees.
    ; Les lignes sont calees a gauche ; $bCenterLines = True les centre dans la
    ; largeur du contenu (reserve a la popup « Votre experience », US #781).
    ; $iBlockGap ajoute des px entre les blocs du contenu (lignes separees par un
    ; saut de ligne dans $sContent), sans espacer les lignes d'un meme bloc nees
    ; de l'enroulement.
    ; $iItalicBlock >= 0 : ce bloc (index de ligne de $sContent) passe en gras
    ; italique, police normale seulement (« Vous etes ici » de la timeline, #1431).
    Local $iItalicStyle = 3
    Local $aSegs = Render_ParseColorMarkup($sContent, $iTextColor)
    ; Isole les tokens icone ({life}, {life2}, {boredom}, {xp}) en segments atomiques :
    ; ils sont ensuite mesures / dessines comme des icones inline. Sans effet sur
    ; un contenu sans token.
    $aSegs = Render_SplitSegmentsOnInlineTokens($aSegs)
    ; $iMaxWidth > 0 : on enroule le texte aux frontieres de mots pour ne pas
    ; deborder cette largeur (les couleurs de chaque segment sont conservees).
    ; 0 = pas d'enroulement (comportement historique des popups courtes type XP).
    If $iMaxWidth > 0 Then
        $aSegs = Render_WrapColorMarkupSegments($hGraphics, $aSegs, $iMaxWidth, $bUseSmallFont)
    EndIf
    Local $iSegCount = UBound($aSegs)

    ; Hauteur de ligne de reference (independante du contenu, gere les lignes vides).
    Local $iLineH = 0
    If $bUseSmallFont Then
        Local $aRefMeasure = Render_MeasureSmallText($hGraphics, "Ag", $FONT_SMALL)
        If IsArray($aRefMeasure) Then $iLineH = Int($aRefMeasure[1]) - (2 * $SMALL_TEXT_PADDING_Y)
    Else
        $iLineH = RenderOutGameUi_MeasureTextHeight($hGraphics, "Ag", 8, True)
    EndIf
    If $iLineH < 1 Then $iLineH = 12

    ; Largeur visuelle de chaque ligne = somme des largeurs de ses segments.
    Local $iNumLines = 0
    For $i = 0 To $iSegCount - 1
        If Int($aSegs[$i][0]) + 1 > $iNumLines Then $iNumLines = Int($aSegs[$i][0]) + 1
    Next
    If $iNumLines < 1 Then $iNumLines = 1

    Local $aLineW[$iNumLines]
    ; Bloc source de chaque ligne : les lignes nees d'un enroulement heritent du
    ; bloc de leur ligne d'origine, donc $iBlockGap ne s'insere qu'entre les
    ; blocs voulus par l'appelant, jamais au milieu d'un paragraphe.
    Local $aLineBlock[$iNumLines]
    For $iLine = 0 To $iNumLines - 1
        $aLineW[$iLine] = 0
        $aLineBlock[$iLine] = 0
    Next
    For $i = 0 To $iSegCount - 1
        Local $iLineIdx = Int($aSegs[$i][0])
        $aLineW[$iLineIdx] += Render_MeasureSimplePopupSegmentWidth($hGraphics, $aSegs[$i][2], $bUseSmallFont, _
                (Int($aSegs[$i][3]) = $iItalicBlock ? $iItalicStyle : True))
        $aLineBlock[$iLineIdx] = Int($aSegs[$i][3])
    Next

    Local $iMaxVisualW = 0
    For $iLine = 0 To $iNumLines - 1
        If $aLineW[$iLine] > $iMaxVisualW Then $iMaxVisualW = $aLineW[$iLine]
    Next

    Local $iPopupWidth = $iMaxVisualW + ($iPadding * 2)
    ; Plancher de largeur : sous $POPUP_MIN_WIDTH le triangle d'ancrage deborde.
    ; Le contenu est place dans la largeur elargie via $iContentWidth plus bas.
    If $iPopupWidth < $POPUP_MIN_WIDTH Then $iPopupWidth = $POPUP_MIN_WIDTH

    ; Decalage vertical cumule de chaque ligne : $iBlockGap px ajoutes a chaque
    ; changement de bloc source (0 = blocs colles, comportement historique).
    Local $aLineOffsetY[$iNumLines]
    Local $iOffsetY = 0
    For $iLine = 0 To $iNumLines - 1
        If $iLine > 0 And $aLineBlock[$iLine] <> $aLineBlock[$iLine - 1] Then
            $iOffsetY += $iBlockGap
        EndIf
        $aLineOffsetY[$iLine] = $iOffsetY
    Next

    Local $iPopupHeight = ($iNumLines * $iLineH) + $iOffsetY + ($iPadding * 2)

    Local $iPopupX = 0, $iPopupY = 0, $bDrawBelow = False, $iPointerX = 0

    ; Bulle laterale haute (Iso.ambiant : ay = h - 10 - (textHeight > 60 ? 30 : 0)) :
    ; au-dela de $iLateralTallTextH px de texte, la pointe remonte et la bulle
    ; s'etend de part et d'autre (pointe centree).
    If $iLateralTallTextH > 0 And ($iPopupHeight - 2 * $iPadding) > $iLateralTallTextH Then
        $iLateralPointerFromBottom = -1
    EndIf

    Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $iBgColor, $iPopupX, $iPopupY, $bDrawBelow, $iPointerX, $iBorderColor, $bBorderOnEdge, $iBelowExtraOffsetY, $iPointerSide, $iLateralPointerFromBottom)

    $g_aHelperPopupLastRect[0] = $iPopupX
    $g_aHelperPopupLastRect[1] = $iPopupY
    $g_aHelperPopupLastRect[2] = $iPopupWidth
    $g_aHelperPopupLastRect[3] = $iPopupHeight

    Local $iContentWidth = $iPopupWidth - ($iPadding * 2)
    For $iLine = 0 To $iNumLines - 1
        Local $iLineTop = $iPopupY + $iPadding + ($iLine * $iLineH) + $aLineOffsetY[$iLine]
        Local $iCursorX = $iPopupX + $iPadding
        If $bCenterLines Then
            $iCursorX += Int(($iContentWidth - $aLineW[$iLine]) / 2)
            If $iCursorX < ($iPopupX + $iPadding) Then $iCursorX = $iPopupX + $iPadding
        EndIf
        ; Segments de la ligne, dessines de gauche a droite avec leur couleur.
        For $i = 0 To $iSegCount - 1
            If Int($aSegs[$i][0]) <> $iLine Then ContinueLoop
            Local $sSeg = $aSegs[$i][2]
            If $sSeg = "" Then ContinueLoop
            Local $iSegColor = $aSegs[$i][1]
            Local $vSegStyle = (Int($aSegs[$i][3]) = $iItalicBlock ? $iItalicStyle : True)
            Local $iSegW = Render_MeasureSimplePopupSegmentWidth($hGraphics, $sSeg, $bUseSmallFont, $vSegStyle)
            ; Token icone : dessine l'icone (centree verticalement) au lieu du texte.
            ; Hauteur propre au token : {xp} fait 12 px, la planche {life} 11 px.
            Local $iTokIconW = Render_GetInlineTokenIconWidth($sSeg)
            If $iTokIconW > 0 Then
                Render_DrawInlineTokenIcon($hGraphics, $sSeg, $iCursorX, $iLineTop + Int(($iLineH - Render_GetInlineTokenIconHeight($sSeg)) / 2))
                $iCursorX += $iSegW
                ContinueLoop
            EndIf
            If $bUseSmallFont Then
                Render_DrawSmallTextOnGraphics($hGraphics, $sSeg, $iCursorX - $SMALL_TEXT_PADDING_X, $iLineTop - $SMALL_TEXT_PADDING_Y, $FONT_SMALL, $iSegColor, $iSegW + (2 * $SMALL_TEXT_PADDING_X), $iLineH + (2 * $SMALL_TEXT_PADDING_Y))
            Else
                RenderOutGameUi_DrawText($hGraphics, $sSeg, $iCursorX, $iLineTop, 8, $iSegColor, $vSegStyle, $iSegW + 2, $iLineH)
            EndIf
            $iCursorX += $iSegW
        Next
    Next
EndFunc

; Popup du style « Votre experience » (lignes centrees, pointe verticale), avec
; un bloc optionnel en italique ($iItalicBlock, -1 = aucun ; issue #1431).
Func Render_DrawCenteredHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sContent, $iItalicBlock = -1)
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sContent, _
            $COLOR_POPUP_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 220, True, _
            0, $POPUP_POINTER_VERTICAL, -1, 0, $iItalicBlock)
EndFunc

Func Render_DrawHelperPopupMeasureTextHeight($hGraphics, $sText, $iSize, $iLayoutWidth)
    Return SkillsUi_MeasureTokenizedSmallTextHeight($hGraphics, $sText, $iSize, $iLayoutWidth)
EndFunc

; --- Texte "big" enroule ---------------------------------------------------
; Enroule $sText sur $iW en police big.ttf, aligne a gauche par defaut, et
; substitue les icones inline {life}/{life2}/{boredom}. Partage par les overlays
; modaux plein ecran (ErrorOverlay #644, PetUnlockOverlay #764).
;
; L'enroulement n'est pas delegue a GDI+ : il faut mesurer et positionner mot a
; mot pour intercaler les icones et pour connaitre la largeur de chaque ligne
; (necessaire au centrage). Les tailles sont des tailles GDI+ brutes, pas
; l'echelle indexee de small.ttf (cf. Render_NormalizeFontSize).

Func Render_MeasureWrappedTextHeight($hGraphics, $sText, $iW, $iSize)
    Return Render_LayoutWrappedText($hGraphics, $sText, 0, 0, $iW, $iSize, 0, $TEXT_ALIGN_LEFT, False)
EndFunc

Func Render_DrawWrappedText($hGraphics, $sText, $iX, $iY, $iW, $iSize, $iColor, $iAlign = $TEXT_ALIGN_LEFT)
    Return Render_LayoutWrappedText($hGraphics, $sText, $iX, $iY, $iW, $iSize, $iColor, $iAlign, True)
EndFunc

Func Render_LayoutWrappedText($hGraphics, $sText, $iX, $iY, $iW, $iSize, $iColor, $iAlign, $bDraw)
    If $g_hBigFontFamily = 0 Or $sText = "" Or $iW < 1 Then Return 0
    ; Police et StringFormat en cache (issue #979) : ils etaient crees puis
    ; detruits a chaque appel, alors que la mesure mot a mot ci-dessous en fait
    ; des dizaines par texte. Taille BRUTE, pas Render_GetBigFont.
    Local $hFont = Render_GetBigFontRaw($iSize)
    If $hFont = 0 Then Return 0
    Local $hFmt = Render_GetSharedBigStringFormat()

    Local $iLineHeight = 0, $iIgnoredW = 0
    Render_MeasureBigTextWithFont($hGraphics, $hFont, $hFmt, "Ag", $iIgnoredW, $iLineHeight)
    If $iLineHeight < 1 Then $iLineHeight = $iSize

    ; Items : [ligne, est_icone, texte, decalage X dans la ligne]
    Local $aItems[1][4]
    Local $iItemCount = 0
    Local $aLineWidths[1]
    $aLineWidths[0] = 0
    Local $iLineIndex = 0
    Local $iLineW = 0

    Local $sNormalized = StringReplace(StringReplace(String($sText), @CRLF, @LF), @CR, @LF)
    Local $aSourceLines = StringSplit($sNormalized, @LF, 1)
    For $iSource = 1 To $aSourceLines[0]
        Local $aParts = StringRegExp($aSourceLines[$iSource], "(\{life2\}|\{life\}|\{boredom\}|\{budget\}|[^{}]+)", 3)
        If IsArray($aParts) Then
            For $i = 0 To UBound($aParts) - 1
                Local $sPart = $aParts[$i]
                Local $bIsIcon = (Render_GetInlineTokenIconWidth($sPart) > 0)

                Local $aChunks[1]
                $aChunks[0] = $sPart
                If Not $bIsIcon Then
                    Local $aWords = StringRegExp($sPart, "\S+\h*|\h+", 3)
                    If IsArray($aWords) Then $aChunks = $aWords
                EndIf

                For $j = 0 To UBound($aChunks) - 1
                    Local $sChunk = $aChunks[$j]
                    Local $iChunkW = 0
                    If $bIsIcon Then
                        $iChunkW = Render_GetInlineTokenIconWidth($sChunk)
                    Else
                        Local $iChunkH = 0
                        Render_MeasureBigTextWithFont($hGraphics, $hFont, $hFmt, $sChunk, $iChunkW, $iChunkH)
                    EndIf

                    ; Espace en debut de ligne : ignore (il decalerait l'alignement).
                    If Not $bIsIcon And StringStripWS($sChunk, 8) = "" And $iLineW = 0 Then ContinueLoop

                    If $iLineW > 0 And $iLineW + $iChunkW > $iW Then
                        $aLineWidths[$iLineIndex] = $iLineW
                        $iLineIndex += 1
                        ReDim $aLineWidths[$iLineIndex + 1]
                        $iLineW = 0
                        If Not $bIsIcon And StringStripWS($sChunk, 8) = "" Then ContinueLoop
                    EndIf

                    ReDim $aItems[$iItemCount + 1][4]
                    $aItems[$iItemCount][0] = $iLineIndex
                    $aItems[$iItemCount][1] = $bIsIcon
                    $aItems[$iItemCount][2] = $sChunk
                    $aItems[$iItemCount][3] = $iLineW
                    $iItemCount += 1
                    $iLineW += $iChunkW
                Next
            Next
        EndIf

        If $iSource < $aSourceLines[0] Then
            $aLineWidths[$iLineIndex] = $iLineW
            $iLineIndex += 1
            ReDim $aLineWidths[$iLineIndex + 1]
            $iLineW = 0
        EndIf
    Next
    $aLineWidths[$iLineIndex] = $iLineW

    If $bDraw And $iItemCount > 0 Then
        Local $hBrush = Render_CreateSolidBrush($iColor)
        For $i = 0 To $iItemCount - 1
            Local $iItemLine = Int($aItems[$i][0])
            Local $iLineStartX = $iX
            If $iAlign = $TEXT_ALIGN_CENTER Then
                $iLineStartX += Int(($iW - Int($aLineWidths[$iItemLine])) / 2)
            EndIf
            Local $iItemX = $iLineStartX + Int($aItems[$i][3])
            Local $iItemY = $iY + ($iItemLine * $iLineHeight)
            If $aItems[$i][1] Then
                ; Icone centree verticalement sur la ligne.
                Local $iIconH = Render_GetInlineTokenIconHeight($aItems[$i][2])
                Render_DrawInlineTokenIcon($hGraphics, $aItems[$i][2], $iItemX, $iItemY + Int(($iLineHeight - $iIconH) / 2))
            Else
                Local $tLayout = _GDIPlus_RectFCreate($iItemX, $iItemY, 4000, $iLineHeight + 8)
                _GDIPlus_GraphicsDrawStringEx($hGraphics, $aItems[$i][2], $hFont, $tLayout, $hFmt, $hBrush)
            EndIf
        Next
        _GDIPlus_BrushDispose($hBrush)
    EndIf

    ; Police et StringFormat appartiennent au cache : rien a disposer ici.
    If $iItemCount = 0 Then Return 0
    Return ($iLineIndex + 1) * $iLineHeight
EndFunc

; --- Texte "big" sur une seule ligne ---------------------------------------
Func Render_MeasureBigText($hGraphics, $sText, $iSize, ByRef $iW, ByRef $iH)
    $iW = 0
    $iH = 0
    If $g_hBigFontFamily = 0 Or $sText = "" Then Return
    ; Taille BRUTE : Render_GetBigFont normaliserait en 6 * 2^(n-1) (issue #979).
    Local $hFont = Render_GetBigFontRaw($iSize)
    If $hFont = 0 Then Return
    Render_MeasureBigTextWithFont($hGraphics, $hFont, Render_GetSharedBigStringFormat(), $sText, $iW, $iH)
EndFunc

Func Render_MeasureBigTextWithFont($hGraphics, $hFont, $hFmt, $sText, ByRef $iW, ByRef $iH)
    Local $fW = 0, $fH = 0
    Render_MeasureStringWH($hGraphics, $sText, $hFont, $hFmt, 4000, 4000, $fW, $fH)
    $iW = Int($fW + 0.5)
    $iH = Int($fH + 0.5)
EndFunc

Func Render_DrawBigText($hGraphics, $sText, $iX, $iY, $iSize, $iColor)
    If $g_hBigFontFamily = 0 Or $sText = "" Then Return
    Local $hFont = Render_GetBigFontRaw($iSize)
    If $hFont = 0 Then Return
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, 4000, 4000)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, Render_GetSharedBigStringFormat(), $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc
