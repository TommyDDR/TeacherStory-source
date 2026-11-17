#include-once
#include "SkillScoreUnits.au3"

; Sablier du HUD fidele a l'original (issue #1185) : geometrie et courbes pures.
;
; L'original (docs/client/src/Manager.hx, setTime l. 4874 ; symbole « hud » de
; gfx.fla) monte le sablier en trois calques, sous le verre (hudOver.png) :
;
;   - _sableTop : sable.png retourne, FIXE, sous un masque rectangulaire (_top) qui
;     descend de 22 px quand le temps s'ecoule. La surface baisse, la pointe du tas
;     reste au goulot ;
;   - _bottom : le meme sable.png a l'endroit, qui MONTE de 22 px, decoupe par la
;     forme du bulbe bas du verre. Le tas sort du fond arrondi ;
;   - _fall : le filet, une barre de 26 px sous le goulot, 3 px puis 2 px de large
;     (clip de 6 images), qui n'apparait que pendant l'animation.
;
; Les deux niveaux suivent tw.create(..., TEase, 800) ; Tweenie relance en
; TEaseOut un tween TEase remplace en cours de route (create, Tweenie.hx). Le
; filet : alpha 0 -> 1 -> 0 en TLoop, largeur 0 -> 1 -> 0 (TLoop) quand du temps
; est perdu, 1 -> 0 (TEaseIn) quand il est rendu. Les grains (fx.sand, Fx.hx
; l. 706) partent a 25 % de l'animation pour une perte, a 80 % pour un gain.
;
; Reperes : le symbole hud est pose en miroir (scaleX = -1) a droite de l'ecran et
; a l'echelle 2, origine en bas. Un point (x, y) du symbole tombe en pixels design
; du HUD (340 x 79) en (340 - x, 79 + y) : tout ce qui suit est deja converti.
; Le ratio $fR est celui de l'original : 0 = sablier plein en haut, 1 = vide.

Global Const $HGL_ANIM_MS = 800
; Cadence des clips Flash de l'original (mt.Timer.wantedFPS).
Global Const $HGL_CLIP_FPS = 30

; Sable (sable.png, 33 x 22) : bord gauche commun aux deux tas.
Global Const $HGL_SAND_X = 286
Global Const $HGL_SAND_W = 33
Global Const $HGL_SAND_H = 22
; Course des masques / du tas du bas entre plein et vide.
Global Const $HGL_SAND_TRAVEL = 22
; Tas du haut : haut de l'image, et bord haut du masque _top quand le sablier est plein.
Global Const $HGL_TOP_SAND_Y = 30
Global Const $HGL_TOP_MASK_Y = 29.55
; Tas du bas : haut de l'image quand le sablier est plein (le tas est alors sous le
; bulbe, seule sa pointe depasse).
Global Const $HGL_BOTTOM_SAND_Y = 75

; Filet (_fall) : axe, haut et bas, largeurs des images 1-3 et 4-6 de son clip.
Global Const $HGL_FALL_X = 302.5
Global Const $HGL_FALL_TOP_Y = 50
Global Const $HGL_FALL_BOTTOM_Y = 76
Global Const $HGL_FALL_WIDE_W = 3
Global Const $HGL_FALL_THIN_W = 2
Global Const $HGL_FALL_FRAMES = 6

; Grains (fx.sand) : naissance a (_fall.x, _fall.y - 2 - 19), sol = _bottom.y - 2 - 22
; (le haut du tas du bas moins 2), puis _fall.y - 2 apres le rebond.
Global Const $HGL_GRAIN_X = 302.5
Global Const $HGL_GRAIN_Y = 55
Global Const $HGL_GRAIN_REST_Y = 74

; Bulbe bas du verre (masque du calque _bottom), echantillonne sur ses courbes.
Global Const $HGL_BULB_POLY = "303.55,52.5;301.15,52.75;300.39,53.04;299.8,53.5;299.44,53.89;" & _
        "298.75,54.45;298.05,54.96;297.55,55.3;296.32,56.04;294.45,57.05;292.81,58.14;291.8,58.7;" & _
        "289.76,59.8;288.75,60.4;288.49,60.76;288.2,61.35;287.89,61.88;287.45,62.25;286.62,62.98;" & _
        "285.95,64.05;285.5,65.08;285.35,65.95;285.71,67.39;286.8,68.9;288.85,71.06;289.8,72.15;" & _
        "290.58,72.9;291.7,73.55;292.52,73.86;294.3,74.5;295.68,74.96;297.2,75.35;298.42,75.65;" & _
        "298.9,75.75;299.8,75.95;300.05,76.03;300.6,76.05;301.25,76.06;301.5,76.1;304.1,76.1;" & _
        "305.8,75.84;306.6,75.65;308.1,75.2;310.26,74.55;311.25,74.2;313.64,73.03;315.9,71.7;" & _
        "317.46,70.54;318.75,68.95;319.58,67.38;319.85,65.95;319.51,64.16;318.5,62.5;316.71,60.9;" & _
        "313.95,59;311.85,57.72;308.65,55.8;307.52,55.09;305.95,54.05;305.31,53.64;304.6,53;" & _
        "304.06,52.62;303.55,52.5"

; Zone de survol : drawRect(_sableTop.x - w/2 - 3, _sableTop.y - h - 3, w + 6, 50).
Global Const $HGL_HOVER_X = 283
Global Const $HGL_HOVER_Y = 27
Global Const $HGL_HOVER_W = 39
Global Const $HGL_HOVER_H = 50

; Ratio de l'original : 1 - pa / maxPa, borne a [0, 1].
Func Hourglass_Ratio($fElapsed, $iMax)
    If $iMax <= 0 Then Return 0
    Local $fR = $fElapsed / $iMax
    If $fR < 0 Then Return 0
    If $fR > 1 Then Return 1
    Return $fR
EndFunc

; Bord haut du masque du tas du haut : le sable n'est visible qu'en dessous.
Func Hourglass_TopCutY($fR)
    Return $HGL_TOP_MASK_Y + $HGL_SAND_TRAVEL * $fR
EndFunc

; Haut de l'image du tas du bas.
Func Hourglass_BottomSandY($fR)
    Return $HGL_BOTTOM_SAND_Y - $HGL_SAND_TRAVEL * $fR
EndFunc

; Sol des grains a leur naissance, lu sur le tas du bas a cet instant.
Func Hourglass_GrainGroundY($fR)
    Return Hourglass_BottomSandY($fR) - 2
EndFunc

; Courbe des niveaux : TEase, ou TEaseOut quand le tween en remplace un autre.
Func Hourglass_LevelCurve($fT, $bRelaunched)
    If $bRelaunched Then Return SkillScoreUnits_EaseOut($fT)
    Return SkillScoreUnits_Bezier($fT, 0, 0, 1, 1)
EndFunc

; TLoop : bezier(0, 1.33, 1.33, 0), aller-retour qui culmine a ~1 a mi-course.
Func Hourglass_Loop($fT)
    Return SkillScoreUnits_Bezier($fT, 0, 1.33, 1.33, 0)
EndFunc

Func Hourglass_FallAlpha($fT)
    Return Hourglass_Loop($fT)
EndFunc

Func Hourglass_FallScaleX($bLoss, $fT)
    If $bLoss Then Return Hourglass_Loop($fT)
    Return 1 - SkillScoreUnits_EaseIn($fT)
EndFunc

; Largeur du filet (pixels design, avant scaleX) selon l'horloge de son clip.
Func Hourglass_FallWidth($fClipMs)
    Local $iFrame = Mod(Int($fClipMs * $HGL_CLIP_FPS / 1000), $HGL_FALL_FRAMES)
    If $iFrame < 3 Then Return $HGL_FALL_WIDE_W
    Return $HGL_FALL_THIN_W
EndFunc

; Delai des grains : 25 % de l'animation quand du temps est perdu, 80 % sinon.
Func Hourglass_SandDelayMs($bLoss)
    Return Int($HGL_ANIM_MS * ($bLoss ? 0.25 : 0.8))
EndFunc
