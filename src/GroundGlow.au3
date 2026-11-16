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
; frames et s'efface a la vitesse du moteur ($CFG_FADE_OUT_SPEED), en blend OVERLAY :
; elle eclaircit le sol en en renforcant le contraste (cf. GroundGlow_Draw).

; Demi-largeur du disque flou, en unites monde : le rayon (15) plus la moitie du flou
; horizontal (8). La hauteur suit l'echelle verticale de l'original (0.5).
Global Const $GROUND_GLOW_HALF_W = $CFG_DONE_DISC_RADIUS + 8
Global Const $GROUND_GLOW_HALF_H = Int(($CFG_DONE_DISC_RADIUS + 8) * $CFG_DONE_DISC_SCALE_Y + 0.5)
; Le flou en anneaux emboites : du bord du flou (rayon 23) au disque net qu'il entoure
; (rayon 15 - 8 = 7), soit 7/23 de la taille.
Global Const $GROUND_GLOW_RINGS = 6
Global Const $GROUND_GLOW_PLATEAU = ($CFG_DONE_DISC_RADIUS - 8) / ($CFG_DONE_DISC_RADIUS + 8)

; Un disque : centre MONDE (les pieds de l'eleve), vie restante (frames Flash), alpha.
Global Enum $GROUND_GLOW_X = 0, $GROUND_GLOW_Y, $GROUND_GLOW_LIFE, $GROUND_GLOW_ALPHA, $GROUND_GLOW_COLS
Global $g_aGroundGlows[0][$GROUND_GLOW_COLS]
; Attributs d'image propres (matrice de doublement + alpha d'anneau).
Global $g_hGroundGlowAttr = 0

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
;
; BLEND OVERLAY. Sur une couleur de fond b (0..1), overlay(b, blanc) vaut 2b pour un fond
; sombre et 1 pour un fond clair, soit min(2b, 1) : exactement ce que donne une matrice
; de couleur qui DOUBLE les canaux, GDI+ bornant le resultat a 1. Le sol sous le disque
; est donc recopie (BitmapCloneArea), puis redessine double par-dessus lui-meme.
;
; Le disque flou (alpha 0.7 au centre, 0 au bord du flou) devient GROUND_GLOW_RINGS
; ellipses emboitees, de la plus large a la plus petite, chacune redessinant la copie
; doublee a l'alpha $fStep : au centre, les anneaux empiles donnent
; 1 - (1 - $fStep)^N = 0.7 x alpha du disque, et la part d'overlay decroit vers le bord.
Func GroundGlow_Draw($hGraphics)
    If UBound($g_aGroundGlows) = 0 Or $hGraphics = 0 Then Return
    Local $hAttr = GroundGlow_EnsureAttributes()
    If $hAttr = 0 Then Return
    Local $iHalfW = Render_ScaledSize($GROUND_GLOW_HALF_W)
    Local $iHalfH = Render_ScaledSize($GROUND_GLOW_HALF_H)

    For $i = 0 To UBound($g_aGroundGlows) - 1
        Local $fAlpha = $g_aGroundGlows[$i][$GROUND_GLOW_ALPHA]
        If $fAlpha <= 0 Then ContinueLoop
        Local $iCx = Render_WorldToScreenX($g_aGroundGlows[$i][$GROUND_GLOW_X])
        Local $iCy = Render_WorldToScreenY($g_aGroundGlows[$i][$GROUND_GLOW_Y])

        Local $iX = $iCx - $iHalfW, $iY = $iCy - $iHalfH, $iW = $iHalfW * 2, $iH = $iHalfH * 2
        Local $hFloor = GroundGlow_CopyFloor($hGraphics, $iX, $iY, $iW, $iH)
        If $hFloor = 0 Then ContinueLoop

        Local $fCenter = $CFG_DONE_DISC_ALPHA * $fAlpha
        Local $fStep = 1 - (1 - $fCenter) ^ (1 / $GROUND_GLOW_RINGS)
        Local $tMatrix = _GDIPlus_ColorMatrixCreateScale(2, 2, 2, $fStep)
        _GDIPlus_ImageAttributesSetColorMatrix($hAttr, 0, True, $tMatrix)

        For $r = 0 To $GROUND_GLOW_RINGS - 1
            ; Du bord du flou (rayon 15 + 8) jusqu'au disque net qu'il entoure (15 - 8).
            Local $fScale = 1 - (1 - $GROUND_GLOW_PLATEAU) * $r / ($GROUND_GLOW_RINGS - 1)
            Local $fRw = $iHalfW * $fScale, $fRh = $iHalfH * $fScale
            Local $hPath = _GDIPlus_PathCreate()
            _GDIPlus_PathAddEllipse($hPath, $iCx - $fRw, $iCy - $fRh, $fRw * 2, $fRh * 2)
            _GDIPlus_GraphicsSetClipPath($hGraphics, $hPath)
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hFloor, 0, 0, $iW, $iH, $iX, $iY, $iW, $iH, $hAttr)
            _GDIPlus_GraphicsResetClip($hGraphics)
            _GDIPlus_PathDispose($hPath)
        Next
        _GDIPlus_BitmapDispose($hFloor)
    Next
EndFunc

; Copie du sol deja dessine sous le disque (meme source que Render_DrawBlurredBackdrop).
; 0 quand le tampon n'est pas lisible ou que le rectangle en deborde.
Func GroundGlow_CopyFloor($hGraphics, $iX, $iY, $iW, $iH)
    If $iX < 0 Or $iY < 0 Or $iW < 1 Or $iH < 1 Then Return 0
    If $hGraphics <> $g_tEngine[$ENGINE_GAME_VIEW_GFX] Or $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0 Then Return 0
    If $iX + $iW > $GAME_VIEW_WIDTH Or $iY + $iH > $GAME_VIEW_HEIGHT Then Return 0
    Layer_FlushGraphics($hGraphics)
    Return _GDIPlus_BitmapCloneArea($g_tEngine[$ENGINE_GAME_VIEW_BITMAP], $iX, $iY, $iW, $iH, $GDIP_PXF32PARGB)
EndFunc

Func GroundGlow_EnsureAttributes()
    If $g_hGroundGlowAttr <> 0 Then Return $g_hGroundGlowAttr
    $g_hGroundGlowAttr = _GDIPlus_ImageAttributesCreate()
    If $g_hGroundGlowAttr <> 0 Then Render_RegisterDisposer("GroundGlow_Dispose")
    Return $g_hGroundGlowAttr
EndFunc

Func GroundGlow_Dispose()
    If $g_hGroundGlowAttr <> 0 Then _GDIPlus_ImageAttributesDispose($g_hGroundGlowAttr)
    $g_hGroundGlowAttr = 0
EndFunc
