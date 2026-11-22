#include-once

; Bandeau de menu superieur de l'UI hors-jeu (issue #525) : icones, survol, clic,
; cache et rendu. Fonctions extraites de RenderOutGameUi sans modification ;
; globals/constantes/primitives restent dans RenderOutGameUi (inclus avant) et
; sont vus au runtime. Appelees depuis main.au3 (resolution runtime).

; Retourne l'index de l'icone de menu sous le curseur (0..3), ou -1 si aucune.
; S'appuie sur les hit-rects calcules lors du dernier dessin du bandeau.
Func RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
    For $i = 0 To $OUT_UI_TOPBAR_ICON_COUNT - 1
        Local $iX = Int($g_aOutUiTopBarIconRects[$i][0])
        Local $iY = Int($g_aOutUiTopBarIconRects[$i][1])
        Local $iW = Int($g_aOutUiTopBarIconRects[$i][2])
        Local $iH = Int($g_aOutUiTopBarIconRects[$i][3])
        If $iW <= 0 Or $iH <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Met a jour l'icone du bandeau survolee. Appele globalement (tous ecrans).
Func RenderOutGameUi_UpdateTopBarHover($iMouseX, $iMouseY)
    $g_iOutUiTopBarHoverIcon = RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
    $g_iOutUiTopBarHoverBudget = RenderOutGameUi_IsTopBarBudgetHovered($iMouseX, $iMouseY) ? 1 : 0
EndFunc

; Cochon gris du survol (issue #1447) : cuit une seule fois au premier survol.
Func RenderOutGameUi_GetTopBarPigGray()
    If $g_hOutUiTopBarPigGray = 0 Then
        $g_hOutUiTopBarPigGray = Render_CreateGrayscaleAssetBitmap($ASSET_WWW_COCHON)
        If $g_hOutUiTopBarPigGray <> 0 Then Render_RegisterDisposer("RenderOutGameUi_DisposeTopBarPigGray")
    EndIf
    Return $g_hOutUiTopBarPigGray
EndFunc

Func RenderOutGameUi_DisposeTopBarPigGray()
    If $g_hOutUiTopBarPigGray <> 0 Then _GDIPlus_BitmapDispose($g_hOutUiTopBarPigGray)
    $g_hOutUiTopBarPigGray = 0
EndFunc

; Survol du cochon du budget (issue #1431), sur le hit-rect du dernier dessin.
Func RenderOutGameUi_IsTopBarBudgetHovered($iMouseX, $iMouseY)
    Local $iW = Int($g_aOutUiTopBarBudgetRect[2])
    Local $iH = Int($g_aOutUiTopBarBudgetRect[3])
    If $iW <= 0 Or $iH <= 0 Then Return False
    Local $iX = Int($g_aOutUiTopBarBudgetRect[0])
    Local $iY = Int($g_aOutUiTopBarBudgetRect[1])
    Return HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH)
EndFunc

; Popup au survol du cochon (issue #1431), dans le style de la popup
; d'experience : « Votre budget ! » en blanc puis le texte en jaune orange.
; Posee sur le cochon, le haut de la popup 3 px au-dessus du sien, pointe en
; bas : l'ancre (bout de la pointe) se deduit de la hauteur de la popup, deux
; lignes de texte et ses marges (cf. Render_DrawSimpleHelperPopupToGraphics).
Func RenderOutGameUi_DrawTopBarBudgetPopup($hGraphics, $iAnchorX, $iPigTopY)
    If Not $g_iOutUiTopBarHoverBudget Then Return
    Local $sText = "[0xFFFFFF]" & L10n_Get("OutUi_BudgetPopupTitle") & @LF & "[0xFFC400]" & L10n_Get("OutUi_BudgetPopupBody")
    Local $iLineH = RenderOutGameUi_MeasureTextHeight($hGraphics, "Ag", 8, True)
    If $iLineH < 1 Then $iLineH = 12
    Local $iPopupH = (2 * $iLineH) + (2 * $POPUP_CONTENT_PADDING)
    Local $iAnchorY = ($iPigTopY - 3) + $iPopupH + $POPUP_POINTER_H
    ; Meme contenu au meme endroit : calque repose tel quel (issue #1193).
    Local $sKey = $sText & "|" & $iAnchorX & "|" & $iAnchorY
    If PopupAnim_ReuseLayer($hGraphics, "budget", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "budget")
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sText, _
            $COLOR_POPUP_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 220, True)
    PopupAnim_EndLayer($hGraphics, "budget", False, $sKey)
EndFunc

; Gere un clic sur le bandeau. Retourne True si le clic est consomme.
Func RenderOutGameUi_HandleTopBarClick($iMouseX, $iMouseY)
    Local $iIcon = RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
    If $iIcon < 0 Then
        Return False
    EndIf
    RenderOutGameUi_OpenTopBarPage($iIcon)
    Return True
EndFunc

; Ouvre la page $iIcon du bandeau ($OUT_UI_TOPBAR_*) : clic sur son icone, ou
; L1 / R1 / Start de la manette (issue #1421).
Func RenderOutGameUi_OpenTopBarPage($iIcon)
    Switch $iIcon
        Case $OUT_UI_TOPBAR_JOUER
            ; Retour au jeu : on quitte les ecrans « Chez soi » / « Grandes
            ; vacances » s'ils etaient ouverts.
            ChezSoi_Exit()
            GrandesVacances_Exit()
            RankingScreen_Exit()
            ForumScreen_Exit()
            ; Acces au jeu : si aucune mission active ni offre en attente, on
            ; (re)genere des offres pour ouvrir l'ecran de selection de mission.
            ; Exception : le hub post-mission (maison, mission validee) ne relance
            ; une mission que via le bouton « Nouvelle mission », pas par « Jouer ».
            If Not Mission_HasActive() And Not Mission_HasOffers() And Not Scene_IsHome() Then
                Mission_GenerateDefaultOffers()
                Save_SaveMissionOffers()
                Render_InvalidateAllCaches()
            EndIf
        Case $OUT_UI_TOPBAR_CHEZ_SOI
            ; Ouvre l'ecran « Chez soi » (issue #249).
            GrandesVacances_Exit()
            RankingScreen_Exit()
            ForumScreen_Exit()
            ChezSoi_Enter()
        Case $OUT_UI_TOPBAR_CLASSEMENT
            ; Ouvre l'ecran « Classement » (issue #1264).
            RankingScreen_Enter()
        Case $OUT_UI_TOPBAR_FORUMS
            ; Ouvre l'ecran « Forums » (issue #1265).
            ForumScreen_Enter()
    EndSwitch
EndFunc

; Bandeau de menu superieur (issue #247) : logo « Teacher Story », 4 icones
; rondes de navigation et indicateur de budget (cochon + montant + piece).
; Tous les elements sont a leur taille native, espaces de $OUT_UI_TOPBAR_GAP,
; et le groupe entier est centre horizontalement. Fond transparent.
; C'est l'unique facon de dessiner le bandeau (US #887) : il est toujours
; compose en overlay, hors du cache de page, pour que son survol ne reconstruise
; pas la page (issue #421). $iOffsetY decale tout le bandeau verticalement (et
; ses hit-rects) : -scrollY sur les ecrans defilants (choix de mission, Chez
; soi, choix de skill) pour que la page defile en un bloc, bandeau inclus ; 0
; sur les ecrans sans defilement (hub, bilan, grandes vacances).
Func RenderOutGameUi_DrawTopBar($hGraphics, $iOffsetY = 0)
    If $hGraphics = 0 Then
        Return
    EndIf

    If $iOffsetY <> 0 Then _GDIPlus_GraphicsTranslateTransform($hGraphics, 0, $iOffsetY)

    ; L'ordre d'affichage (Jouer/Chez soi/Classement/Forums) ne suit pas l'ordre
    ; des colonnes du sprite : on mappe chaque entree vers sa vraie colonne.
    Local $aSpriteCol[$OUT_UI_TOPBAR_ICON_COUNT] = [3, 0, 1, 2]
    Local $aLabels[$OUT_UI_TOPBAR_ICON_COUNT] = [L10n_Get("OutUi_TopBar_Play"), L10n_Get("OutUi_TopBar_Home"), _
            L10n_Get("OutUi_TopBar_Ranking"), L10n_Get("OutUi_TopBar_Forums")]
    Local $aColors[$OUT_UI_TOPBAR_ICON_COUNT] = [0xFF7DB23F, 0xFFE8862E, 0xFFDB7CB0, 0xFF4FA8DB]

    Local $iLogoW = Render_GetAssetWidth($ASSET_WWW_LOGO)
    Local $iLogoH = Render_GetAssetHeight($ASSET_WWW_LOGO)
    Local $iCellW = Int(Render_GetAssetWidth($ASSET_WWW_MENU) / 4)
    Local $iCellH = Int(Render_GetAssetHeight($ASSET_WWW_MENU) / 2)
    Local $iPigW = Render_GetAssetWidth($ASSET_WWW_COCHON)
    Local $iPigH = Render_GetAssetHeight($ASSET_WWW_COCHON)
    Local $iCoinW = Render_GetAssetWidth($ASSET_WWW_COIN)
    Local $iCoinH = Render_GetAssetHeight($ASSET_WWW_COIN)
    Local $sAmount = String(Int($g_tScene[$SCENE_PROF_BUDGET]))
    Local $iAmountW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sAmount, 12, True)

    ; Largeur totale du groupe : 6 elements (logo, 4 icones, cochon) separes par
    ; 5 espaces. Le montant + piece forment un bloc centre SOUS le cochon, ils
    ; n'entrent donc pas dans la largeur de la rangee.
    Local $iTotalW = $iLogoW + ($iCellW * $OUT_UI_TOPBAR_ICON_COUNT) + $iPigW + ($OUT_UI_TOPBAR_GAP * 5)

    ; Hauteur de la bande = element le plus haut, pour centrer verticalement.
    Local $iBandH = $iLogoH
    Local $iIconUnitH = $iCellH + 2 + $OUT_UI_TOPBAR_LABEL_H
    If $iIconUnitH > $iBandH Then $iBandH = $iIconUnitH
    If $iPigH > $iBandH Then $iBandH = $iPigH
    Local $iCenterY = Int($iBandH / 2)

    Local $iX = Int(($g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTotalW) / 2)

    ; Logo
    If $g_aAssets[$ASSET_WWW_LOGO] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_WWW_LOGO], $iX, $iCenterY - Int($iLogoH / 2), $iLogoW, $iLogoH)
    EndIf
    $iX += $iLogoW + $OUT_UI_TOPBAR_GAP

    ; 4 icones rondes (taille native), avec etat hover (ligne 2 du sprite) et
    ; label colore dessous. On memorise le hit-rect de chaque icone.
    Local $iIconTop = $iCenterY - Int($iCellH / 2)
    For $i = 0 To $OUT_UI_TOPBAR_ICON_COUNT - 1
        Local $iRow = ($g_iOutUiTopBarHoverIcon = $i) ? 1 : 0
        If $g_aAssets[$ASSET_WWW_MENU] <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_WWW_MENU], _
                    $aSpriteCol[$i] * $iCellW, $iRow * $iCellH, $iCellW, $iCellH, _
                    $iX, $iIconTop, $iCellW, $iCellH)
        EndIf
        Local $iLabelW = RenderOutGameUi_MeasureTextWidth($hGraphics, $aLabels[$i], 8, True)
        RenderOutGameUi_DrawText($hGraphics, $aLabels[$i], $iX + Int(($iCellW - $iLabelW) / 2), $iIconTop + $iCellH + 2, _
                8, $aColors[$i], True, $iLabelW + 6, $OUT_UI_TOPBAR_LABEL_H)

        ; Le hit-rect est stocke en coords ecran : le dessin est decale par la
        ; transform, on ajoute donc $iOffsetY au Y memorise pour rester aligne.
        $g_aOutUiTopBarIconRects[$i][0] = $iX
        $g_aOutUiTopBarIconRects[$i][1] = $iIconTop + $iOffsetY
        $g_aOutUiTopBarIconRects[$i][2] = $iCellW
        $g_aOutUiTopBarIconRects[$i][3] = $iCellH
        ; Sujets non lus du forum de l'ecole (issue #1265).
        If $i = $OUT_UI_TOPBAR_FORUMS Then ForumScreen_DrawUnreadBadge($hGraphics, $iX, $iIconTop, $iCellW)
        $iX += $iCellW + $OUT_UI_TOPBAR_GAP
    Next

    ; Indicateur de budget : image du cochon (taille native), avec le bloc
    ; "montant + piece" centre horizontalement juste en dessous, comme les
    ; labels sous les icones. Le coin.png est colle a droite du montant.
    ; Au survol, le cochon est desature (issue #1447).
    Local $iPigX = $iX
    Local $hPigImage = $g_aAssets[$ASSET_WWW_COCHON]
    If $g_iOutUiTopBarHoverBudget And $hPigImage <> 0 Then
        Local $hPigGray = RenderOutGameUi_GetTopBarPigGray()
        If $hPigGray <> 0 Then $hPigImage = $hPigGray
    EndIf
    If $hPigImage <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hPigImage, $iPigX, $iCenterY - Int($iPigH / 2), $iPigW, $iPigH)
    EndIf
    Local $iCoinGap = 3
    Local $iBudgetBlockW = $iAmountW + $iCoinGap + $iCoinW
    Local $iBudgetBlockX = $iPigX + Int(($iPigW - $iBudgetBlockW) / 2)
    Local $iBudgetBlockY = $iCenterY + Int($iPigH / 2) + 2
    RenderOutGameUi_DrawText($hGraphics, $sAmount, $iBudgetBlockX, $iBudgetBlockY, 12, $COLOR_BRAND_ORANGE, True, $iAmountW + 6, 18)
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_COIN, $iBudgetBlockX + $iAmountW + $iCoinGap, $iBudgetBlockY + Int((16 - $iCoinH) / 2), 1)
    ; Hit-rect du cochon en coords ecran, comme ceux des icones (issue #1431).
    $g_aOutUiTopBarBudgetRect[0] = $iPigX
    $g_aOutUiTopBarBudgetRect[1] = $iCenterY - Int($iPigH / 2) + $iOffsetY
    $g_aOutUiTopBarBudgetRect[2] = $iPigW
    $g_aOutUiTopBarBudgetRect[3] = $iPigH

    If $iOffsetY <> 0 Then _GDIPlus_GraphicsTranslateTransform($hGraphics, 0, -$iOffsetY)

    ; Popup du cochon, hors de la translation : coords ecran.
    RenderOutGameUi_DrawTopBarBudgetPopup($hGraphics, $iPigX + Int($iPigW / 2), $g_aOutUiTopBarBudgetRect[1])
EndFunc
