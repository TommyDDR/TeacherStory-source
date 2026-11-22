#include-once

; ============================================================================
; Selecteur de langue du hub (issue #1415)
; ----------------------------------------------------------------------------
; Trois petits boutons « FR | EN | ES » sur la rangee des boutons du bas du hub,
; a gauche du bouton « Zoom » : meme gabarit, meme visibilite (masques pendant
; le choix de mission). La langue active est sur fond orange ; un clic sur une
; autre langue l'applique aussitot (Language_Set). Au survol, une infobulle
; donne le nom de la langue dans cette langue.
;
; Comme les autres boutons du bas, ils ne sont dessines qu'avec l'UI hors-jeu :
; leur etat entre dans RenderOutGameUi_BuildVolumeButtonsKey.
; ============================================================================

Global Const $LANGUAGE_SELECTOR_GAP = 2
; Hit-rects (x, y, w, h) des boutons, dans l'ordre de $L10N_LOCALES.
Global $g_aLanguageSelectorHit[3][4]

; Bouton de langue sous le curseur (indice dans L10n_GetLocales), -1 sinon.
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

; Etat qui change le dessin des boutons, pour la cle des boutons du bas.
Func LanguageSelector_BuildKey()
    Return L10n_Locale() & "," & LanguageSelector_GetHitAt($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
EndFunc

; Dessine les boutons alignes sur leur bord DROIT ($iRightX). Remplit leurs
; hit-rects et retourne le bord gauche du groupe (pour chainer a gauche).
Func LanguageSelector_Draw($hGraphics, $iRightX, $iY, $iH)
    Local $aLocales = L10n_GetLocales()
    Local $iPadX = $OUT_UI_BUTTON_THIN_PAD
    Local $iTextSize = 9
    Local $iHover = LanguageSelector_GetHitAt($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])

    ; De droite a gauche : le dernier code de la liste colle au bord droit.
    Local $iX = $iRightX
    For $i = UBound($aLocales) - 1 To 0 Step -1
        Local $sLabel = StringUpper($aLocales[$i])
        Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, True)
        Local $iBtnW = $iPadX + $iTextW + $iPadX
        $iX -= $iBtnW

        Local $bActive = ($aLocales[$i] = L10n_Locale())
        Local $iBgColor = ($bActive ? $COLOR_BRAND_ORANGE : 0)
        RenderOutGameUi_DrawButtonBg($hGraphics, $iX, $iY, $iBtnW, $iH, (Not $bActive) And ($iHover = $i), $iBgColor)
        RenderOutGameUi_DrawText($hGraphics, $sLabel, $iX + $iPadX, $iY + Int(($iH - 14) / 2), _
                $iTextSize, $COLOR_WHITE, True, $iTextW + 6, 14)

        If $i < UBound($g_aLanguageSelectorHit) Then
            $g_aLanguageSelectorHit[$i][0] = $iX
            $g_aLanguageSelectorHit[$i][1] = $iY
            $g_aLanguageSelectorHit[$i][2] = $iBtnW
            $g_aLanguageSelectorHit[$i][3] = $iH
        EndIf
        If $i > 0 Then $iX -= $LANGUAGE_SELECTOR_GAP
    Next
    Return $iX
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

; Clic sur un bouton de langue : la langue change tout de suite. Le clic sur la
; langue deja active est consomme sans effet. Retourne True si consomme.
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
