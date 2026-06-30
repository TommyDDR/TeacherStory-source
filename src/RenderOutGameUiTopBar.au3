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
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Met a jour l'icone du bandeau survolee. Appele globalement (tous ecrans).
Func RenderOutGameUi_UpdateTopBarHover($iMouseX, $iMouseY)
    $g_iOutUiTopBarHoverIcon = RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
EndFunc

; Gere un clic sur le bandeau. Retourne True si le clic est consomme.
Func RenderOutGameUi_HandleTopBarClick($iMouseX, $iMouseY)
    Local $iIcon = RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
    If $iIcon < 0 Then
        Return False
    EndIf
    Switch $iIcon
        Case $OUT_UI_TOPBAR_JOUER
            ; Retour au jeu : on quitte les ecrans « Chez soi » / « Grandes
            ; vacances » s'ils etaient ouverts.
            ChezSoi_Exit()
            GrandesVacances_Exit()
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
            ChezSoi_Enter()
        Case $OUT_UI_TOPBAR_CLASSEMENT, $OUT_UI_TOPBAR_FORUMS
            ; Inactifs : « Classement » / « Forums » n'ont pas encore d'ecran cible.
    EndSwitch
    Return True
EndFunc

; Clé de cache du bandeau : invalidée par l'icone survolee et le montant du
; budget (les seuls etats qui changent son rendu).
Func RenderOutGameUi_BuildTopBarCacheKey()
    Return "topbar|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            Int($g_iOutUiTopBarHoverIcon) & "|" & Int($g_tScene[$SCENE_PROF_BUDGET])
EndFunc

; Compose le bandeau depuis son layer en cache. Le layer fait la taille de
; l'ecran (infra de cache partagee) mais le bandeau ne remplit que la bande
; reservee en haut : on ne blit donc que ces $OUT_UI_PAPER_MARGIN_TOP lignes,
; au lieu d'alpha-composer ~77% de pixels transparents chaque frame sur les
; ecrans qui se redessinent en continu (selection de mission, modaux).
Func RenderOutGameUi_DrawTopBarCached()
    If Not RenderOutGameUi_EnsureCache($OUT_UI_CACHE_TOPBAR) Then
        Return
    EndIf

    Local $sKey = RenderOutGameUi_BuildTopBarCacheKey()
    If $sKey <> String($g_aOutUiCaches[$OUT_UI_CACHE_TOPBAR][$OUT_UI_CACHE_KEY]) Then
        RenderOutGameUi_RebuildCache($OUT_UI_CACHE_TOPBAR, $sKey)
    EndIf

    If $g_aOutUiCaches[$OUT_UI_CACHE_TOPBAR][$OUT_UI_CACHE_BITMAP] = 0 Then
        Return
    EndIf

    Local $iBandH = $OUT_UI_PAPER_MARGIN_TOP
    If $iBandH > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then $iBandH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aOutUiCaches[$OUT_UI_CACHE_TOPBAR][$OUT_UI_CACHE_BITMAP], _
            0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $iBandH, _
            0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $iBandH)
EndFunc

; Bandeau de menu superieur (issue #247) : logo « Teacher Story », 4 icones
; rondes de navigation et indicateur de budget (cochon + montant + piece).
; Tous les elements sont a leur taille native, espaces de $OUT_UI_TOPBAR_GAP,
; et le groupe entier est centre horizontalement. Fond transparent.
; $iOffsetY decale tout le bandeau verticalement (et ses hit-rects) : il vaut 0
; pour la couche en cache fixe, et -scrollY sur les ecrans defilants (selection
; de mission, Chez soi) ou le bandeau est dessine en overlay hors du cache de
; page pour que le survol ne reconstruise plus la page entiere (issue #421).
Func RenderOutGameUi_DrawTopBar($hGraphics, $iOffsetY = 0)
    If $hGraphics = 0 Then
        Return
    EndIf

    If $iOffsetY <> 0 Then _GDIPlus_GraphicsTranslateTransform($hGraphics, 0, $iOffsetY)

    ; L'ordre d'affichage (Jouer/Chez soi/Classement/Forums) ne suit pas l'ordre
    ; des colonnes du sprite : on mappe chaque entree vers sa vraie colonne.
    Local $aSpriteCol[$OUT_UI_TOPBAR_ICON_COUNT] = [3, 0, 1, 2]
    Local $aLabels[$OUT_UI_TOPBAR_ICON_COUNT] = ["Jouer", "Chez soi", "Classement", "Forums"]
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
        $iX += $iCellW + $OUT_UI_TOPBAR_GAP
    Next

    ; Indicateur de budget : image du cochon (taille native), avec le bloc
    ; "montant + piece" centre horizontalement juste en dessous, comme les
    ; labels sous les icones. Le coin.png est colle a droite du montant.
    Local $iPigX = $iX
    If $g_aAssets[$ASSET_WWW_COCHON] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_WWW_COCHON], $iPigX, $iCenterY - Int($iPigH / 2), $iPigW, $iPigH)
    EndIf
    Local $iCoinGap = 3
    Local $iBudgetBlockW = $iAmountW + $iCoinGap + $iCoinW
    Local $iBudgetBlockX = $iPigX + Int(($iPigW - $iBudgetBlockW) / 2)
    Local $iBudgetBlockY = $iCenterY + Int($iPigH / 2) + 2
    RenderOutGameUi_DrawText($hGraphics, $sAmount, $iBudgetBlockX, $iBudgetBlockY, 12, $COLOR_BRAND_ORANGE, True, $iAmountW + 6, 18)
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_COIN, $iBudgetBlockX + $iAmountW + $iCoinGap, $iBudgetBlockY + Int((16 - $iCoinH) / 2), 1)

    If $iOffsetY <> 0 Then _GDIPlus_GraphicsTranslateTransform($hGraphics, 0, -$iOffsetY)
EndFunc
