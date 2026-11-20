#include-once
#include <GDIPlus.au3>

; ============================================================================
; Bandes cinema (issue #1200)
; ----------------------------------------------------------------------------
; Manager.setCine (l. 581) : deux bandes sombres en haut et en bas de la scene
; tant que les actions sont bloquees (setLockActions, l. 4960) -- de l'envoi
; d'une action au debut du tour suivant, et pendant les arrivees.
;   - bandes 0x1C151A de 15 px, lisere blanc a 20 % sur leur bord interieur,
;     ombre portee vers l'interieur (DropShadowFilter(4, +-90, 0x0, 0.6, 0, 8)) ;
;   - entree : alpha 0 -> 0.8 en 500 ms ;
;   - sortie : glissement hors de la scene en 1 s, opacite inchangee.
; La bande du bas est posee au bas du buffer de l'original (340 x 175), donc
; sous le HUD, qui la recouvre en partie comme dans l'original.
;
; Les deux bandes sont cuites une fois (rectangle, lisere, degrade de l'ombre) a
; leur opacite de croisiere, et reposees telles quelles ; seul le fondu d'entree
; passe par une matrice de couleur, sur deux petits bitmaps.
; ============================================================================

; Hauteur d'une bande cuite, en unites monde : la bande, son lisere, puis
; l'ombre (decalee de 4, floue sur 8 : elle s'eteint a 4 + 8 / 2 de la bande).
Global Const $CINE_BAND_BAKE_HEIGHT = $LIGHT_CINE_HEIGHT + 1 + $LIGHT_CINE_SHADOW_DIST + $LIGHT_CINE_SHADOW_BLUR / 2
; drawRect(-2, 0, buffer.width + 4, h) : la bande deborde de 2 de chaque cote.
Global Const $CINE_BAND_SIDE_MARGIN = 2
; Glissement de sortie : la hauteur de la bande, lisere compris (cineBand.height).
Global Const $CINE_BAND_SLIDE = $LIGHT_CINE_HEIGHT + 1

Global $g_bCineVisible = False
; Opacite (0..0.8) et decalage de sortie (0..$CINE_BAND_SLIDE, unites monde).
Global $g_fCineAlpha = 0
Global $g_fCineSlide = 0
; Interpolations en cours : ms ecoulees, -1 = a l'arret.
Global $g_fCineFadeMs = -1
Global $g_fCineSlideMs = -1

Global $g_hCineBandTop = 0
Global $g_hCineBandBottom = 0
Global $g_iCineBandW = 0
Global $g_iCineBandH = 0

; setCine(b).
Func CineBands_Set($bOn)
    ; tw.terminate : l'interpolation en cours saute a sa fin.
    If $g_fCineSlideMs >= 0 Then $g_bCineVisible = False
    $g_fCineFadeMs = -1
    $g_fCineSlideMs = -1

    ; `if( Const.LOWQ || fps<=25 )` : la variante sans interpolation (qualite
    ; reduite, issue #1297), reprise aussi par les animations coupees (US #1075).
    If Anim_IsDisabled() Or QualityRules_CineInstant(Quality_IsLow(), Quality_GetFps()) Then
        $g_bCineVisible = ($bOn ? True : False)
        $g_fCineAlpha = $LIGHT_CINE_ALPHA
        $g_fCineSlide = 0
        Return
    EndIf

    If $bOn Then
        $g_bCineVisible = True
        $g_fCineAlpha = 0
        $g_fCineSlide = 0
        $g_fCineFadeMs = 0
    ElseIf $g_bCineVisible Then
        $g_fCineAlpha = $LIGHT_CINE_ALPHA
        $g_fCineSlideMs = 0
    EndIf
EndFunc

Func CineBands_IsVisible()
    Return $g_bCineVisible
EndFunc

; Chaque image (Game_Update).
Func CineBands_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fCineFadeMs >= 0 Then
        $g_fCineFadeMs += $fDeltaMs
        Local $fFade = LightRules_Progress($g_fCineFadeMs, $LIGHT_CINE_IN_MS)
        $g_fCineAlpha = $LIGHT_CINE_ALPHA * Tween_Interpolate($TW_EASE, $fFade)
        If $fFade >= 1 Then
            $g_fCineAlpha = $LIGHT_CINE_ALPHA
            $g_fCineFadeMs = -1
        EndIf
    EndIf
    If $g_fCineSlideMs >= 0 Then
        $g_fCineSlideMs += $fDeltaMs
        Local $fSlide = LightRules_Progress($g_fCineSlideMs, $LIGHT_CINE_OUT_MS)
        $g_fCineSlide = $CINE_BAND_SLIDE * Tween_Interpolate($TW_EASE, $fSlide)
        If $fSlide >= 1 Then
            ; onEnd : cineBand.visible = false.
            $g_fCineSlideMs = -1
            $g_fCineSlide = 0
            $g_bCineVisible = False
        EndIf
    EndIf
EndFunc

;--- Cuisson --------------------------------------------------------------------

; Bande du haut, a l'opacite de croisiere : rectangle, lisere blanc sur la
; rangee qui le suit, puis le degrade de l'ombre. Celle du bas est son miroir.
Func CineBands_Ensure()
    If $g_hCineBandTop <> 0 Then Return True
    Local $iScale = $WORLD_RENDER_SCALE
    $g_iCineBandW = $GAME_VIEW_WIDTH + 2 * $CINE_BAND_SIDE_MARGIN * $iScale
    $g_iCineBandH = $CINE_BAND_BAKE_HEIGHT * $iScale
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($g_iCineBandW, $g_iCineBandH, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then Return False
    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)

    Local $iBandH = $LIGHT_CINE_HEIGHT * $iScale
    Local $iLineH = $iScale
    ; Ombre : le rectangle de la bande descendu de 4, son bord flou sur 8. Sous
    ; la bande, il en reste une rampe de 0.6 a 0.
    Local $iShadowTop = $iBandH
    Local $iShadowH = $g_iCineBandH - $iBandH
    Local $iShadowArgb = BitShift(Int($LIGHT_CINE_ALPHA * $LIGHT_CINE_SHADOW_ALPHA * 255), -24)
    Local $hShadow = _GDIPlus_LineBrushCreate(0, $iShadowTop - 1, 0, $iShadowTop + $iShadowH, $iShadowArgb, 0x00000000, 1)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, $iShadowTop, $g_iCineBandW, $iShadowH, $hShadow)
    _GDIPlus_BrushDispose($hShadow)
    ; Bande.
    Local $hBand = _GDIPlus_BrushCreateSolid(BitOR(BitShift(Int($LIGHT_CINE_ALPHA * 255), -24), $LIGHT_CINE_RGB))
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_iCineBandW, $iBandH, $hBand)
    _GDIPlus_BrushDispose($hBand)
    ; Lisere : lineStyle(1, 0xFFFFFF, 0.2) de x = 0 a buffer.width.
    Local $hLine = _GDIPlus_BrushCreateSolid(BitOR(BitShift(Int($LIGHT_CINE_ALPHA * $LIGHT_CINE_LINE_ALPHA * 255), -24), 0xFFFFFF))
    _GDIPlus_GraphicsFillRect($hGraphics, $CINE_BAND_SIDE_MARGIN * $iScale, $iBandH, $GAME_VIEW_WIDTH, $iLineH, $hLine)
    _GDIPlus_BrushDispose($hLine)
    _GDIPlus_GraphicsDispose($hGraphics)

    $g_hCineBandTop = $hBitmap
    $g_hCineBandBottom = _GDIPlus_BitmapCloneArea($hBitmap, 0, 0, $g_iCineBandW, $g_iCineBandH, $GDIP_PXF32PARGB)
    If $g_hCineBandBottom <> 0 Then _GDIPlus_ImageRotateFlip($g_hCineBandBottom, 6)
    Render_RegisterDisposer("CineBands_Dispose")
    Return True
EndFunc

;--- Rendu ------------------------------------------------------------------------

; Sous le HUD, par-dessus la scene, sans tremblement d'ecran (DP_INTERF du
; buffer de l'original).
Func CineBands_Draw($hGraphics)
    If $hGraphics = 0 Or Not $g_bCineVisible Then Return
    If $g_fCineAlpha <= 0.003 Then Return
    If Not CineBands_Ensure() Then Return

    Local $iScale = $WORLD_RENDER_SCALE
    Local $iX = -$CINE_BAND_SIDE_MARGIN * $iScale
    Local $iSlide = Int($g_fCineSlide * $iScale)
    Local $iTopY = -$iSlide
    Local $iBottomY = $LIGHT_CINE_BUFFER_HEIGHT * $iScale - $g_iCineBandH + $iSlide
    If $g_fCineAlpha >= $LIGHT_CINE_ALPHA - 0.003 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $g_hCineBandTop, $iX, $iTopY)
        If $g_hCineBandBottom <> 0 Then _GDIPlus_GraphicsDrawImage($hGraphics, $g_hCineBandBottom, $iX, $iBottomY)
        Return
    EndIf
    ; Fondu d'entree. Handle partage (issue #737), ne pas disposer.
    Local $hAttributes = Render_ApplyFadeImageAttributes($g_fCineAlpha / $LIGHT_CINE_ALPHA)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_hCineBandTop, 0, 0, $g_iCineBandW, $g_iCineBandH, _
            $iX, $iTopY, $g_iCineBandW, $g_iCineBandH, $hAttributes)
    If $g_hCineBandBottom <> 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_hCineBandBottom, 0, 0, $g_iCineBandW, $g_iCineBandH, _
                $iX, $iBottomY, $g_iCineBandW, $g_iCineBandH, $hAttributes)
    EndIf
EndFunc

Func CineBands_Dispose()
    If $g_hCineBandTop <> 0 Then _GDIPlus_BitmapDispose($g_hCineBandTop)
    If $g_hCineBandBottom <> 0 Then _GDIPlus_BitmapDispose($g_hCineBandBottom)
    $g_hCineBandTop = 0
    $g_hCineBandBottom = 0
EndFunc
