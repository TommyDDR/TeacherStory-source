#include-once

; ============================================================================
; Selecteur de langue du hub (issue #1415)
; ----------------------------------------------------------------------------
; Trois drapeaux (France, Etats-Unis, Espagne) sur la rangee des boutons du bas
; du hub, cales a GAUCHE de la zone de jeu (les boutons Zoom, Signaler un bug,
; Musique et Sons restent a droite). Meme visibilite que ces boutons : masques
; pendant le choix de mission. La langue active est encadree d'orange ; les
; autres sont voilees, sauf au survol. Un clic sur une autre langue l'applique
; aussitot (Language_Set). Au survol, une infobulle donne le nom de la langue
; dans cette langue.
;
; Les drapeaux sont ceux du site d'origine (docs/*.bmp, convertis en PNG dans
; assets/images/www/flags), a leur taille native agrandie du zoom de la zone de
; jeu (issue #1454), cadre et ecarts compris.
;
; Comme les autres boutons du bas, ils ne sont dessines qu'avec l'UI hors-jeu :
; leur etat entre dans RenderOutGameUi_BuildVolumeButtonsKey.
; ============================================================================

; Taille native des drapeaux (assets/images/www/flags).
Global Const $LANGUAGE_FLAG_W = 14
Global Const $LANGUAGE_FLAG_H = 11
Global Const $LANGUAGE_FLAG_GAP = 8
; Epaisseur du cadre de la langue active.
Global Const $LANGUAGE_FLAG_FRAME = 2
; Marge cliquable autour de chaque drapeau.
Global Const $LANGUAGE_FLAG_HIT_PAD = 3
; Hit-rects (x, y, w, h) des drapeaux, dans l'ordre de $L10N_LOCALES.
Global $g_aLanguageSelectorHit[3][4]

; Drapeau de langue sous le curseur (indice dans L10n_GetLocales), -1 sinon.
Func LanguageSelector_GetHitAt($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aLanguageSelectorHit) - 1
        Local $iW = $g_aLanguageSelectorHit[$i][2]
        Local $iH = $g_aLanguageSelectorHit[$i][3]
        If $iW <= 0 Or $iH <= 0 Then ContinueLoop
        Local $iX = $g_aLanguageSelectorHit[$i][0]
        Local $iY = $g_aLanguageSelectorHit[$i][1]
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then Return $i
    Next
    Return -1
EndFunc

; Etat qui change le dessin des drapeaux, pour la cle des boutons du bas.
Func LanguageSelector_BuildKey()
    Return L10n_Locale() & "," & LanguageSelector_GetHitAt($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
EndFunc

; Hauteur des drapeaux au zoom $iZoom, cadre de la langue active compris.
Func LanguageSelector_GetHeight($iZoom)
    If $iZoom < 1 Then $iZoom = 1
    Return ($LANGUAGE_FLAG_H + 2 * $LANGUAGE_FLAG_FRAME) * $iZoom
EndFunc

; Dessine les drapeaux a partir de leur bord GAUCHE ($iLeftX), centres
; verticalement dans la rangee ($iY, hauteur $iH), agrandis de $iZoom. Remplit
; leurs hit-rects et retourne le bord droit du groupe.
Func LanguageSelector_Draw($hGraphics, $iLeftX, $iY, $iH, $iZoom)
    Local $aLocales = L10n_GetLocales()
    Local $iHover = LanguageSelector_GetHitAt($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
    Local $iFlagW = $LANGUAGE_FLAG_W * $iZoom
    Local $iFlagH = $LANGUAGE_FLAG_H * $iZoom
    Local $iGap = $LANGUAGE_FLAG_GAP * $iZoom
    Local $iHitPad = $LANGUAGE_FLAG_HIT_PAD * $iZoom
    Local $iFrame = $LANGUAGE_FLAG_FRAME * $iZoom
    Local $iFlagY = $iY + Int(($iH - $iFlagH) / 2)
    Local $iX = $iLeftX + $iHitPad

    For $i = 0 To UBound($aLocales) - 1
        Render_DrawAssetScreenToGraphics($hGraphics, LanguageSelector_GetFlagAsset($aLocales[$i]), $iX, $iFlagY, $iZoom)

        Local $bActive = ($aLocales[$i] = L10n_Locale())
        If $bActive Then
            ; Cadre orange autour de la langue active, en quatre bandes pleines : un contour au stylo (DrawRectangle) deborde d'un pixel
            ; d'un cote et laisse un pixel clair dans l'angle.
            Local $iFrameX = $iX - $iFrame
            Local $iFrameW = $iFlagW + 2 * $iFrame
            RenderOutGameUi_FillRect($hGraphics, $iFrameX, $iFlagY - $iFrame, $iFrameW, $iFrame, $COLOR_BRAND_ORANGE)
            RenderOutGameUi_FillRect($hGraphics, $iFrameX, $iFlagY + $iFlagH, $iFrameW, $iFrame, $COLOR_BRAND_ORANGE)
            RenderOutGameUi_FillRect($hGraphics, $iFrameX, $iFlagY, $iFrame, $iFlagH, $COLOR_BRAND_ORANGE)
            RenderOutGameUi_FillRect($hGraphics, $iX + $iFlagW, $iFlagY, $iFrame, $iFlagH, $COLOR_BRAND_ORANGE)
        ElseIf $iHover <> $i Then
            RenderOutGameUi_FillRect($hGraphics, $iX, $iFlagY, $iFlagW, $iFlagH, $COLOR_FLAG_INACTIVE_VEIL)
        EndIf

        If $i < UBound($g_aLanguageSelectorHit) Then
            $g_aLanguageSelectorHit[$i][0] = $iX - $iHitPad
            $g_aLanguageSelectorHit[$i][1] = $iFlagY - $iHitPad
            $g_aLanguageSelectorHit[$i][2] = $iFlagW + 2 * $iHitPad
            $g_aLanguageSelectorHit[$i][3] = $iFlagH + 2 * $iHitPad
        EndIf
        $iX += $iFlagW + $iGap
    Next
    Return $iX - $iGap + $iHitPad
EndFunc

; Asset du drapeau d'une langue (drapeaux du site d'origine : l'anglais y
; avait celui des Etats-Unis).
Func LanguageSelector_GetFlagAsset($sLocale)
    Switch $sLocale
        Case "en"
            Return $ASSET_WWW_FLAG_US
        Case "es"
            Return $ASSET_WWW_FLAG_ES
    EndSwitch
    Return $ASSET_WWW_FLAG_FR
EndFunc

; Infobulle au survol : nom de la langue survolee, dans cette langue. Dessinee
; chaque frame apres la vue de jeu, comme celle du bouton « Zoom ».
Func LanguageSelector_DrawTip($hGraphics)
    If $hGraphics = 0 Then Return
    Local $iHover = LanguageSelector_GetHitAt($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
    If $iHover < 0 Then Return
    Local $aLocales = L10n_GetLocales()
    If $iHover >= UBound($aLocales) Then Return
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, _
            $g_aLanguageSelectorHit[$iHover][0] + Int($g_aLanguageSelectorHit[$iHover][2] / 2), _
            $g_aLanguageSelectorHit[$iHover][1], L10n_Get("Language_Name_" & $aLocales[$iHover]))
EndFunc

; Clic sur un drapeau : la langue change tout de suite. Le clic sur la langue
; deja active est consomme sans effet. Retourne True si consomme.
Func LanguageSelector_HandleClick($iMouseX, $iMouseY)
    Local $iHit = LanguageSelector_GetHitAt($iMouseX, $iMouseY)
    If $iHit < 0 Then Return False
    Local $aLocales = L10n_GetLocales()
    If $iHit >= UBound($aLocales) Then Return True
    If Language_Set($aLocales[$iHit]) Then
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        RenderOutGameUi_RequestRedraw()
    EndIf
    Return True
EndFunc
