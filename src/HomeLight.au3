#include-once
#include <GDIPlus.au3>

; ============================================================================
; Lumiere de la maison (issue #1177)
; ----------------------------------------------------------------------------
; Manager.hx, cas Home : l'interrupteur (Iso(1, 4), setClick « LightSwitch »)
; envoie James jusqu'a lui (gotoAndDo, rien en arret maladie), joue click a 0.6
; et « Clic. », puis bascule setHomeLight. Comme a la mise au lit, James saute
; pour l'atteindre (choix utilisateur). La lumiere eteinte assombrit la scene
; (voile de la cinematique du coucher) ; le halo de l'ordinateur (computerGlow :
; disque 0x80FFFF de rayon 32, flou 32, en overlay) passe alors de 0.5 a 1.
;
; GDI+ n'a pas de mode overlay : le halo est un disque cyan en melange normal,
; d'alpha cale pour eclaircir un fond sombre comme le ferait l'overlay (le canal
; rouge de 0x80FFFF y est neutre, vert et bleu doublent). Il est pose par-dessus
; la scene et le voile, comme dans l'original ou il vit au-dessus du buffer.
; Rien n'est persiste : la lumiere se rallume a chaque arrivee a la maison.
; ============================================================================

; Interrupteur : sur le mur de la chambre, rectangle monde relatif au coin de
; rendu de la maison (les quelques pixels blancs du mur, plus une marge).
Global Const $HOME_LIGHT_SWITCH_X1 = 36
Global Const $HOME_LIGHT_SWITCH_Y1 = 8
Global Const $HOME_LIGHT_SWITCH_X2 = 44
Global Const $HOME_LIGHT_SWITCH_Y2 = 18
Global Const $HOME_LIGHT_SWITCH_CLICK_VOLUME = 0.6

; Halo de l'ordinateur, unites monde relatives au coin de rendu de la maison :
; centre sur l'ecran du moniteur, plein jusqu'a 16 (rayon 32 - flou 32 / 2) et
; nul a 48.
Global Const $HOME_COMPUTER_GLOW_CX = 134
Global Const $HOME_COMPUTER_GLOW_CY = 15
Global Const $HOME_COMPUTER_GLOW_INNER = 16
Global Const $HOME_COMPUTER_GLOW_OUTER = 48
Global Const $HOME_COMPUTER_GLOW_RGB = 0x80FFFF
; computerGlow.alpha = b ? 0.5 : 1, ramene a l'alpha d'un melange normal qui
; eclaircit un fond sombre (~0.2) comme l'overlay : 0.25 a pleine intensite.
Global Const $HOME_COMPUTER_GLOW_ALPHA_ON = 0.125
Global Const $HOME_COMPUTER_GLOW_ALPHA_OFF = 0.25

Global $g_bHomeLightOff = False
Global $g_hHomeComputerGlow = 0

Func HomeLight_IsOff()
    Return $g_bHomeLightOff
EndFunc

; setHomeLight(b).
Func HomeLight_Set($bOn)
    $g_bHomeLightOff = Not $bOn
EndFunc

; Arrivee a la maison : lumiere allumee.
Func HomeLight_Reset()
    $g_bHomeLightOff = False
EndFunc

; Cible des $TCS_CALL : setHomeLight($iOn), ou bascule ($iOn = -1).
Func HomeLight_CbSet($iOn = -1, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Int($iOn) < 0 Then
        HomeLight_Set($g_bHomeLightOff)
        Return
    EndIf
    HomeLight_Set(Int($iOn) <> 0)
EndFunc

; Boite ecran de l'interrupteur.
Func HomeLight_GetSwitchScreenBounds(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Render_GetWorldRectScreenBounds($HOME_RENDER_X + $HOME_LIGHT_SWITCH_X1, $HOME_RENDER_Y + $HOME_LIGHT_SWITCH_Y1, _
            $HOME_RENDER_X + $HOME_LIGHT_SWITCH_X2, $HOME_RENDER_Y + $HOME_LIGHT_SWITCH_Y2, $iLeft, $iTop, $iRight, $iBottom)
EndFunc

; Clic sur l'interrupteur (Manager.hx l. 2779) : James y va, appuie, la lumiere
; bascule. Sans saut : seul le coucher saute (skipChrono, issue #1355).
;     gotoAndDo(i, function() {
;         SBANK.click().play(0.6); fx.word(i, Tx.LightSwitchNoise);
;         setHomeLight(!homeLight); });
Func HomeLight_StartSwitch()
    ; gotoAndDo : rien en arret maladie (James est au lit).
    If Mission_IsCurrentSceneSickLeave() Then Return True
    If TeacherCutscene_IsActive() Then Return False
    Sound_PlaySfxEx("assets/sounds/sfx/96__SFX_bip01.wav", 0.5)
    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_INTERRUPTEUR)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "HomeLight_CbClick")
    SceneScore_AddStep($aSteps, $iRow, $TCS_TAP_TEXT, L10n_Get("LightSwitchNoise"), 0, $NAV_HOME_SPOT_INTERRUPTEUR, 0, -12, 1, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "HomeLight_CbSet", -1)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "HomeLight_OnSwitchEnd")
    Return True
EndFunc

; SBANK.click().play(0.6).
Func HomeLight_CbClick($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfxEx("assets/sounds/sfx/54__SFX_click.wav", $HOME_LIGHT_SWITCH_CLICK_VOLUME)
EndFunc

Func HomeLight_OnSwitchEnd()
    Teacher_StopSpecialAnimation()
EndFunc

;--- Rendu ----------------------------------------------------------------------

; Sous le HUD, par-dessus la scene : le voile de la lumiere eteinte, puis le halo
; de l'ordinateur (qui n'est pas assombri, comme dans l'original).
Func HomeLight_DrawUnderHud($hGraphics)
    If $hGraphics = 0 Or Not Scene_IsHome() Then Return
    If $g_bHomeLightOff Then
        TeacherCutscene_FillLogicalOverlay($hGraphics, $HOME_GO_TO_BED_LIGHTS_OFF_ALPHA / 100, $HOME_GO_TO_BED_LIGHTS_OFF_COLOR)
    EndIf
    HomeLight_DrawComputerGlow($hGraphics, ($g_bHomeLightOff ? $HOME_COMPUTER_GLOW_ALPHA_OFF : $HOME_COMPUTER_GLOW_ALPHA_ON))
EndFunc

Func HomeLight_DrawComputerGlow($hGraphics, $fAlpha)
    Local $hGlow = HomeLight_GetComputerGlow()
    If $hGlow = 0 Then Return
    Local $iSize = 2 * $HOME_COMPUTER_GLOW_OUTER
    Local $iX = Render_WorldToScreenX($HOME_RENDER_X + $HOME_COMPUTER_GLOW_CX - $HOME_COMPUTER_GLOW_OUTER)
    Local $iY = Render_WorldToScreenY($HOME_RENDER_Y + $HOME_COMPUTER_GLOW_CY - $HOME_COMPUTER_GLOW_OUTER)
    ; Dessine a chaque frame, a l'une de ses deux opacites (lumiere allumee ou
    ; eteinte) : halo precuit, blitte sans matrice de couleur (issue #1189).
    ; La copie est cuite a l'echelle de l'ecran : blit 1:1 (issue #1193).
    Local $hBaked = Render_GetAlphaBakedBitmap($hGlow, $fAlpha, $WORLD_RENDER_SCALE)
    If $hBaked <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hBaked, $iX, $iY)
        Return
    EndIf
    ; Repli. Handle partage (issue #737), ne pas disposer.
    Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hGlow, 0, 0, $iSize, $iSize, $iX, $iY, _
            Render_ScaledSize($iSize), Render_ScaledSize($iSize), $hAttributes)
EndFunc

; Disque du halo, cuit une fois (unites monde) : opaque jusqu'a INNER, puis
; decroissance lineaire jusqu'a OUTER (le flou-boite de l'original).
Func HomeLight_GetComputerGlow()
    If $g_hHomeComputerGlow <> 0 Then Return $g_hHomeComputerGlow
    Local $iSize = 2 * $HOME_COMPUTER_GLOW_OUTER
    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iSize, $iSize)
    If $hBmp = 0 Then Return 0
    Local $tLock = _GDIPlus_BitmapLockBits($hBmp, 0, 0, $iSize, $iSize, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    Local $tPixels = DllStructCreate("int[" & $iSize * $iSize & "]", DllStructGetData($tLock, "Scan0"))
    Local $fRamp = $HOME_COMPUTER_GLOW_OUTER - $HOME_COMPUTER_GLOW_INNER
    For $y = 0 To $iSize - 1
        Local $fDy = $y + 0.5 - $HOME_COMPUTER_GLOW_OUTER
        For $x = 0 To $iSize - 1
            Local $fDx = $x + 0.5 - $HOME_COMPUTER_GLOW_OUTER
            Local $fD = Sqrt($fDx * $fDx + $fDy * $fDy)
            Local $fA = 1
            If $fD >= $HOME_COMPUTER_GLOW_OUTER Then
                $fA = 0
            ElseIf $fD > $HOME_COMPUTER_GLOW_INNER Then
                $fA = 1 - ($fD - $HOME_COMPUTER_GLOW_INNER) / $fRamp
            EndIf
            DllStructSetData($tPixels, 1, BitOR(BitShift(Int($fA * 255), -24), $HOME_COMPUTER_GLOW_RGB), $y * $iSize + $x + 1)
        Next
    Next
    _GDIPlus_BitmapUnlockBits($hBmp, $tLock)
    $g_hHomeComputerGlow = $hBmp
    Render_RegisterDisposer("HomeLight_Dispose")
    Return $g_hHomeComputerGlow
EndFunc

Func HomeLight_Dispose()
    If $g_hHomeComputerGlow <> 0 Then
        ; Copies precuites d'abord : l'adresse du halo va etre rendue.
        AlphaBake_Drop($g_hHomeComputerGlow)
        _GDIPlus_BitmapDispose($g_hHomeComputerGlow)
    EndIf
    $g_hHomeComputerGlow = 0
EndFunc
