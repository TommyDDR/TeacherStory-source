#include-once

; Lumiere au sol de la defaite d'un eleve (fx.done, issue #1137).
;
; POURQUOI UN MODULE A PART : dans l'original, fx.done pose son disque au sol sur le
; calque DP_BG_FX (back()), DERRIERE les personnages et le mobilier. La couche du
; moteur de particules, elle, est composee par-dessus toute la scene : le disque y
; passait devant l'eleve et sa table. Le jeu le dessine donc lui-meme, entre le decor
; et le tri de profondeur de la classe (Render_DrawScene) : les tables et les eleves
; se dessinent par-dessus.
;
; Le disque de l'original :
;   var pt = iso.getFeet(); p.drawCircle(15, 0xffffff, 0.7);
;   p.alpha = 0; p.da = 0.05; p.scaleY = 0.5; p.life = 140;
;   p.filters = [ new BlurFilter(16,8) ];
; Une ellipse blanche de 30x15, floutee de 16x8, qui apparait en 20 frames, tient 140
; frames et s'efface a la vitesse du moteur ($CFG_FADE_OUT_SPEED). Le flou est cuit
; une fois dans un bitmap (degrade radial a plateau) ; la frame ne fait qu'un blit par
; disque, avec son alpha. Son blend OVERLAY n'est pas porte (meme ecart que le moteur) :
; blanc translucide pose sur le sol.

; Demi-largeur du bitmap cuit, en unites monde : le rayon (15) plus la moitie du flou
; horizontal (8). La hauteur suit l'echelle verticale de l'original (0.5).
Global Const $GROUND_GLOW_HALF_W = $CFG_DONE_DISC_RADIUS + 8
Global Const $GROUND_GLOW_HALF_H = Int(($CFG_DONE_DISC_RADIUS + 8) * $CFG_DONE_DISC_SCALE_Y + 0.5)

; Un disque : centre MONDE (les pieds de l'eleve), vie restante (frames Flash), alpha.
Global Enum $GROUND_GLOW_X = 0, $GROUND_GLOW_Y, $GROUND_GLOW_LIFE, $GROUND_GLOW_ALPHA, $GROUND_GLOW_COLS
Global $g_aGroundGlows[0][$GROUND_GLOW_COLS]
Global $g_hGroundGlowBitmap = 0

; Pose un disque aux pieds d'un eleve qui vient d'etre abattu.
Func GroundGlow_SpawnDone($iFeetWorldX, $iFeetWorldY)
    If Anim_IsMuted() Or Not Scene_IsSchool() Then Return
    Local $iRow = UBound($g_aGroundGlows)
    ReDim $g_aGroundGlows[$iRow + 1][$GROUND_GLOW_COLS]
    $g_aGroundGlows[$iRow][$GROUND_GLOW_X] = $iFeetWorldX
    $g_aGroundGlows[$iRow][$GROUND_GLOW_Y] = $iFeetWorldY
    $g_aGroundGlows[$iRow][$GROUND_GLOW_LIFE] = $CFG_DONE_DISC_LIFE
    $g_aGroundGlows[$iRow][$GROUND_GLOW_ALPHA] = 0
EndFunc

; Hook de mise a jour du registre (bloc « ecole ») : apparition (da), vie, puis
; disparition, a la base de temps de Flash comme le moteur de particules.
Func GroundGlow_Update()
    If UBound($g_aGroundGlows) = 0 Then Return
    Local $fStep = $g_tEngine[$ENGINE_DELTA_MS] / $CFG_SIM_STEP_MS
    If $fStep > $CFG_MAX_STEP Then $fStep = $CFG_MAX_STEP

    Local $iWrite = 0
    For $i = 0 To UBound($g_aGroundGlows) - 1
        If $g_aGroundGlows[$i][$GROUND_GLOW_LIFE] > 0 Then
            $g_aGroundGlows[$i][$GROUND_GLOW_LIFE] -= $fStep
            $g_aGroundGlows[$i][$GROUND_GLOW_ALPHA] += $CFG_DONE_DISC_DA * $fStep
            If $g_aGroundGlows[$i][$GROUND_GLOW_ALPHA] > 1 Then $g_aGroundGlows[$i][$GROUND_GLOW_ALPHA] = 1
        Else
            $g_aGroundGlows[$i][$GROUND_GLOW_ALPHA] -= $CFG_FADE_OUT_SPEED * $fStep
            If $g_aGroundGlows[$i][$GROUND_GLOW_ALPHA] <= 0 Then ContinueLoop
        EndIf
        If $iWrite <> $i Then
            For $c = 0 To $GROUND_GLOW_COLS - 1
                $g_aGroundGlows[$iWrite][$c] = $g_aGroundGlows[$i][$c]
            Next
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aGroundGlows[$iWrite][$GROUND_GLOW_COLS]
EndFunc

; Hook « nouveau cours » du registre : la classe qui s'en va emporte ses disques.
Func GroundGlow_Reset()
    ReDim $g_aGroundGlows[0][$GROUND_GLOW_COLS]
EndFunc

; Appelee par Render_DrawScene entre le decor et le tri de profondeur de la classe.
Func GroundGlow_Draw($hGraphics)
    If UBound($g_aGroundGlows) = 0 Or $hGraphics = 0 Then Return
    Local $hBitmap = GroundGlow_EnsureBitmap()
    If $hBitmap = 0 Then Return
    Local $iW = Render_ScaledSize($GROUND_GLOW_HALF_W * 2)
    Local $iH = Render_ScaledSize($GROUND_GLOW_HALF_H * 2)
    For $i = 0 To UBound($g_aGroundGlows) - 1
        Local $fAlpha = $g_aGroundGlows[$i][$GROUND_GLOW_ALPHA]
        If $fAlpha <= 0 Then ContinueLoop
        Local $iX = Render_WorldToScreenX($g_aGroundGlows[$i][$GROUND_GLOW_X] - $GROUND_GLOW_HALF_W)
        Local $iY = Render_WorldToScreenY($g_aGroundGlows[$i][$GROUND_GLOW_Y] - $GROUND_GLOW_HALF_H)
        ; Plateau a pleine opacite, l'essentiel de la vie du disque : blit
        ; direct. La matrice de couleur ne sert qu'a l'apparition et a la
        ; disparition (issue #1189).
        If $fAlpha >= 0.995 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBitmap, $iX, $iY, $iW, $iH)
            ContinueLoop
        EndIf
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
        If $hAttributes = 0 Then ContinueLoop
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBitmap, 0, 0, $iW, $iH, $iX, $iY, $iW, $iH, $hAttributes)
    Next
EndFunc

; Le disque flou, cuit une fois a l'echelle de l'ecran : un degrade radial dont le
; plateau central porte l'alpha de drawCircle (0.7) et qui s'eteint sur la largeur du
; flou.
Func GroundGlow_EnsureBitmap()
    If $g_hGroundGlowBitmap <> 0 Then Return $g_hGroundGlowBitmap
    Local $iW = Render_ScaledSize($GROUND_GLOW_HALF_W * 2)
    Local $iH = Render_ScaledSize($GROUND_GLOW_HALF_H * 2)
    Local $hGfx = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iW, $iH, $hGfx)
    If $hBitmap = 0 Then Return 0
    _GDIPlus_GraphicsClear($hGfx, 0x00000000)

    Local $hPath = _GDIPlus_PathCreate()
    _GDIPlus_PathAddEllipse($hPath, 0, 0, $iW, $iH)
    Local $hBrush = _GDIPlus_PathBrushCreateFromPath($hPath)
    _GDIPlus_PathBrushSetCenterColor($hBrush, BitOR(BitShift(Int($CFG_DONE_DISC_ALPHA * 255), -24), 0xFFFFFF))
    _GDIPlus_PathBrushSetSurroundColor($hBrush, 0x00FFFFFF)
    ; Plateau : la part du disque net (rayon 15) dans le disque flou (rayon 23).
    Local $fPlateau = ($CFG_DONE_DISC_RADIUS - 8) / $GROUND_GLOW_HALF_W
    _GDIPlus_PathBrushSetFocusScales($hBrush, $fPlateau, $fPlateau)
    _GDIPlus_GraphicsFillPath($hGfx, $hPath, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_PathDispose($hPath)
    _GDIPlus_GraphicsDispose($hGfx)

    $g_hGroundGlowBitmap = $hBitmap
    Render_RegisterDisposer("GroundGlow_Dispose")
    Return $hBitmap
EndFunc

Func GroundGlow_Dispose()
    If $g_hGroundGlowBitmap <> 0 Then _GDIPlus_BitmapDispose($g_hGroundGlowBitmap)
    $g_hGroundGlowBitmap = 0
EndFunc
