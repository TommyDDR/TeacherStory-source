#include-once

; ============================================================================
; Teinte de l'apres-midi (issue #1199)
; ----------------------------------------------------------------------------
; Manager.hx, arrivee en classe : « Effet apres midi », si ce n'est pas le
; premier cours de la journee, buffer.postFilters recoit
; Color.getColorizeMatrixFilter(0xFFC600, 0.07, 0.93) jusqu'a la fin du cours.
; Le buffer est la scene seule : le HUD n'est pas teinte.
;
; La colorisation garde 93 % de chaque canal et y ajoute 7 % de la couleur :
; c'est un aplat de 0xFFC600 a 7 % d'opacite (ArrivalRules.au3), pose sous le
; HUD comme le voile de la lumiere eteinte de la maison.
; ============================================================================

Global $g_bAfternoonTint = False

; Pose (ou retire) la teinte pour le cours qui demarre (School_BeginCourseArrival).
Func AfternoonTint_Set($bOn)
    $g_bAfternoonTint = ($bOn ? True : False)
EndFunc

Func AfternoonTint_IsOn()
    Return $g_bAfternoonTint
EndFunc

; Sous le HUD, par-dessus la scene, en classe seulement.
Func AfternoonTint_DrawUnderHud($hGraphics)
    If $hGraphics = 0 Or Not $g_bAfternoonTint Then Return
    If Not Scene_IsSchool() Then Return
    TeacherCutscene_FillLogicalOverlay($hGraphics, $ARRIVAL_AFTERNOON_TINT_RATIO, $ARRIVAL_AFTERNOON_TINT_RGB)
EndFunc
