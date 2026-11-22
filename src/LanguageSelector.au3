#include-once

; ============================================================================
; Selecteur de langue du hub (issue #1415)
; ----------------------------------------------------------------------------
; Trois drapeaux (France, Royaume-Uni, Espagne) sur la rangee des boutons du bas
; du hub, cales a GAUCHE de la zone de jeu (les boutons Zoom, Signaler un bug,
; Musique et Sons restent a droite). Meme visibilite que ces boutons : masques
; pendant le choix de mission. La langue active est encadree d'orange ; les
; autres sont voilees, sauf au survol. Un clic sur une autre langue l'applique
; aussitot (Language_Set). Au survol, une infobulle donne le nom de la langue
; dans cette langue.
;
; Les drapeaux sont dessines en GDI+ (aplats et bandes), sans image : celui
; de l'Espagne est simplifie, sans ses armoiries.
;
; Comme les autres boutons du bas, ils ne sont dessines qu'avec l'UI hors-jeu :
; leur etat entre dans RenderOutGameUi_BuildVolumeButtonsKey.
; ============================================================================

Global Const $LANGUAGE_FLAG_W = 24
Global Const $LANGUAGE_FLAG_H = 16
Global Const $LANGUAGE_FLAG_GAP = 8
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

; Dessine les drapeaux a partir de leur bord GAUCHE ($iLeftX), centres
; verticalement dans la rangee ($iY, hauteur $iH). Remplit leurs hit-rects et
; retourne le bord droit du groupe.
Func LanguageSelector_Draw($hGraphics, $iLeftX, $iY, $iH)
    Local $aLocales = L10n_GetLocales()
    Local $iHover = LanguageSelector_GetHitAt($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y])
    Local $iFlagY = $iY + Int(($iH - $LANGUAGE_FLAG_H) / 2)
    Local $iX = $iLeftX + $LANGUAGE_FLAG_HIT_PAD

    For $i = 0 To UBound($aLocales) - 1
        LanguageSelector_DrawFlag($hGraphics, $aLocales[$i], $iX, $iFlagY, $LANGUAGE_FLAG_W, $LANGUAGE_FLAG_H)

        Local $bActive = ($aLocales[$i] = L10n_Locale())
        If $bActive Then
            ; Cadre orange de 2 px autour de la langue active.
            RenderOutGameUi_DrawRect($hGraphics, $iX - 2, $iFlagY - 2, $LANGUAGE_FLAG_W + 4, $LANGUAGE_FLAG_H + 4, $COLOR_BRAND_ORANGE)
            RenderOutGameUi_DrawRect($hGraphics, $iX - 1, $iFlagY - 1, $LANGUAGE_FLAG_W + 2, $LANGUAGE_FLAG_H + 2, $COLOR_BRAND_ORANGE)
        ElseIf $iHover <> $i Then
            RenderOutGameUi_FillRect($hGraphics, $iX, $iFlagY, $LANGUAGE_FLAG_W, $LANGUAGE_FLAG_H, $COLOR_FLAG_INACTIVE_VEIL)
        EndIf

        If $i < UBound($g_aLanguageSelectorHit) Then
            $g_aLanguageSelectorHit[$i][0] = $iX - $LANGUAGE_FLAG_HIT_PAD
            $g_aLanguageSelectorHit[$i][1] = $iFlagY - $LANGUAGE_FLAG_HIT_PAD
            $g_aLanguageSelectorHit[$i][2] = $LANGUAGE_FLAG_W + 2 * $LANGUAGE_FLAG_HIT_PAD
            $g_aLanguageSelectorHit[$i][3] = $LANGUAGE_FLAG_H + 2 * $LANGUAGE_FLAG_HIT_PAD
        EndIf
        $iX += $LANGUAGE_FLAG_W + $LANGUAGE_FLAG_GAP
    Next
    Return $iX - $LANGUAGE_FLAG_GAP + $LANGUAGE_FLAG_HIT_PAD
EndFunc

; Drapeau du pays d'une langue dans le rectangle donne.
Func LanguageSelector_DrawFlag($hGraphics, $sLocale, $iX, $iY, $iW, $iH)
    Switch $sLocale
        Case "fr"
            ; Trois bandes verticales egales : bleu, blanc, rouge.
            Local $iThird = Int($iW / 3)
            RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iThird, $iH, $COLOR_FLAG_FR_BLUE)
            RenderOutGameUi_FillRect($hGraphics, $iX + $iThird, $iY, $iW - 2 * $iThird, $iH, $COLOR_WHITE)
            RenderOutGameUi_FillRect($hGraphics, $iX + $iW - $iThird, $iY, $iThird, $iH, $COLOR_FLAG_FR_RED)
        Case "en"
            __LanguageSelector_DrawUnionJack($hGraphics, $iX, $iY, $iW, $iH)
        Case "es"
            ; Rouge, jaune (double hauteur), rouge.
            Local $iBand = Int($iH / 4)
            RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $COLOR_FLAG_ES_YELLOW)
            RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iBand, $COLOR_FLAG_ES_RED)
            RenderOutGameUi_FillRect($hGraphics, $iX, $iY + $iH - $iBand, $iW, $iBand, $COLOR_FLAG_ES_RED)
    EndSwitch
EndFunc

; Union Jack : fond bleu, sautoirs blanc puis rouge, croix blanche puis rouge.
; Les diagonales sont des traits epais decoupes au rectangle du drapeau.
Func __LanguageSelector_DrawUnionJack($hGraphics, $iX, $iY, $iW, $iH)
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $COLOR_FLAG_UK_BLUE)

    _GDIPlus_GraphicsSetClipRect($hGraphics, $iX, $iY, $iW, $iH)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 2)
    Local $hWhite = _GDIPlus_PenCreate($COLOR_WHITE, $iH * 0.2)
    Local $hRed = _GDIPlus_PenCreate($COLOR_FLAG_UK_RED, $iH * 0.08)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iX, $iY, $iX + $iW, $iY + $iH, $hWhite)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iX, $iY + $iH, $iX + $iW, $iY, $hWhite)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iX, $iY, $iX + $iW, $iY + $iH, $hRed)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iX, $iY + $iH, $iX + $iW, $iY, $hRed)
    _GDIPlus_PenDispose($hWhite)
    _GDIPlus_PenDispose($hRed)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_GraphicsResetClip($hGraphics)

    ; Croix droite : blanche (1/3 de la hauteur) puis rouge (1/5).
    Local $iWhiteBand = Int($iH / 3)
    Local $iRedBand = Int($iH / 5)
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY + Int(($iH - $iWhiteBand) / 2), $iW, $iWhiteBand, $COLOR_WHITE)
    RenderOutGameUi_FillRect($hGraphics, $iX + Int(($iW - $iWhiteBand) / 2), $iY, $iWhiteBand, $iH, $COLOR_WHITE)
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY + Int(($iH - $iRedBand) / 2), $iW, $iRedBand, $COLOR_FLAG_UK_RED)
    RenderOutGameUi_FillRect($hGraphics, $iX + Int(($iW - $iRedBand) / 2), $iY, $iRedBand, $iH, $COLOR_FLAG_UK_RED)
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
