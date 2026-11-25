#include-once

; Avion en papier (issue #1488) : le vol et le dessin de l'original, sans dependance
; au jeu (tests/test_paper_plane_rules.au3). Manager.hx l. 7809 :
;
;     var p = fx.projObject(s, teacher, 2, 0.3, 0xB3B9CE, 2, 2);
;     p.graphics.clear();
;     p.graphics.beginFill(0xFFFFFF,1);  (0,-3) (8,0) (0,0)
;     p.graphics.beginFill(0xD2D2D2,1);  (0,0)  (8,0) (0,3)
;     p.rotation = deg(atan2(teacher.sprite.y - s.sprite.y, teacher.sprite.x - s.sprite.x));
;     p.filters = [ new DropShadowFilter(14,90, 0x0,0.3, 2,2) ];
;     p.dr = 0;
;
; projObject (Fx.hx l. 1725) : depart 6 px sous la tete, cible a la tete de James,
; ligne droite parcourue a la vitesse 2 (px par image), et a l'affichage
; p.y -= sin(progress * 3.14) * 25 * curve.

Global Const $PAPER_PLANE_SPEED = 2
Global Const $PAPER_PLANE_ARC_PX = 7.5 ; 25 * 0.3
Global Const $PAPER_PLANE_ARC_PI = 3.14
Global Const $PAPER_PLANE_FPS = 30

; Les deux triangles, pointe en (8, 0) ; la queue (0, 0) est le point du vol.
Global Const $PAPER_PLANE_LENGTH = 8
Global Const $PAPER_PLANE_HALF_WIDTH = 3
Global Const $PAPER_PLANE_TOP_RGB = 0xFFFFFF
Global Const $PAPER_PLANE_BOTTOM_RGB = 0xD2D2D2

; DropShadowFilter(14, 90, 0x0, 0.3, 2, 2) : a la verticale de l'avion, quel que soit
; son angle (un filtre agit dans le repere de l'ecran).
Global Const $PAPER_PLANE_SHADOW_DY = 14
Global Const $PAPER_PLANE_SHADOW_ALPHA = 0.3

; Image cuite : l'avion tourne autour de ($PAPER_PLANE_ORIGIN, $PAPER_PLANE_ORIGIN),
; marge du flou comprise, l'ombre en dessous.
Global Const $PAPER_PLANE_ORIGIN = $PAPER_PLANE_LENGTH + 2
Global Const $PAPER_PLANE_BODY_SIZE = 2 * $PAPER_PLANE_ORIGIN + 1
Global Const $PAPER_PLANE_BAKE_HEIGHT = $PAPER_PLANE_BODY_SIZE + $PAPER_PLANE_SHADOW_DY

; Progression du vol dans [0, 1], $fElapsedMs apres le lancer.
Func PaperPlaneRules_Progress($fElapsedMs, $fDist)
    If $fDist <= 0 Then Return 1
    If $fElapsedMs <= 0 Then Return 0
    Local $fProgress = $fElapsedMs * $PAPER_PLANE_SPEED * $PAPER_PLANE_FPS / 1000 / $fDist
    Return ($fProgress > 1) ? 1 : $fProgress
EndFunc

; Hauteur de l'arc a cette progression (positive vers le haut).
Func PaperPlaneRules_ArcPx($fProgress)
    Return Sin($fProgress * $PAPER_PLANE_ARC_PI) * $PAPER_PLANE_ARC_PX
EndFunc

; Angle de l'avion (radians, sens horaire a l'ecran), du sprite de l'eleve a celui de
; James.
Func PaperPlaneRules_Angle($fFromX, $fFromY, $fToX, $fToY)
    Local $fDx = $fToX - $fFromX
    Local $fDy = $fToY - $fFromY
    If $fDx > 0 Then Return ATan($fDy / $fDx)
    If $fDx < 0 Then Return ATan($fDy / $fDx) + (($fDy >= 0) ? 1 : -1) * 4 * ATan(1)
    If $fDy > 0 Then Return 2 * ATan(1)
    If $fDy < 0 Then Return -2 * ATan(1)
    Return 0
EndFunc

; Point du dessin tourne de $fAngle, dans le repere de l'image cuite.
Func PaperPlaneRules_Rotate($fX, $fY, $fAngle, ByRef $fOutX, ByRef $fOutY)
    $fOutX = $PAPER_PLANE_ORIGIN + $fX * Cos($fAngle) - $fY * Sin($fAngle)
    $fOutY = $PAPER_PLANE_ORIGIN + $fX * Sin($fAngle) + $fY * Cos($fAngle)
EndFunc

; Alpha (0 a 255) de l'ombre au pixel ($iX, $iY) de la silhouette : flou de 2 px (une
; passe, soit 1/4 1/2 1/4 sur chaque axe) de l'alpha de l'avion, a 0.3.
Func PaperPlaneRules_ShadowAlpha(ByRef $aAlpha, $iX, $iY)
    Local $fSum = 0
    For $dy = -1 To 1
        If $iY + $dy < 0 Or $iY + $dy >= $PAPER_PLANE_BODY_SIZE Then ContinueLoop
        For $dx = -1 To 1
            If $iX + $dx < 0 Or $iX + $dx >= $PAPER_PLANE_BODY_SIZE Then ContinueLoop
            $fSum += $aAlpha[$iY + $dy][$iX + $dx] * (2 - Abs($dx)) * (2 - Abs($dy))
        Next
    Next
    Return $fSum / 16 * $PAPER_PLANE_SHADOW_ALPHA
EndFunc
