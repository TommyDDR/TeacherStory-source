#include-once

; ============================================================================
; Voiles de scene (issue #1493) : la regle pure
; ----------------------------------------------------------------------------
; Manager.hx l. 467-483 : a chaque chargement de page, un voile opaque
; Const.SHADOW_COLOR couvre le jeu, puis tw.create(mask, "alpha", 0, 1500). Les
; sorties (fx.fadeOut, Fx.hx l. 1885) l'animent dans l'autre sens. Courbe TEase
; dans les deux cas (defaut de Tweenie) : bezier(0, 0, 1, 1).
;
; POURQUOI UN MODULE A PART : SceneArrivalFade.au3 dessine, il n'est pas incluable
; dans la suite de tests.
; ============================================================================

Global Const $SCENE_FADE_ARRIVAL_MS = 1500
; Une image ne compte pas pour plus : le chargement d'une scene est un a-coup, il ne
; mange pas le voile.
Global Const $SCENE_FADE_MAX_STEP_MS = 100

; TEase.
Func SceneFadeRules_Ease($fT)
    If $fT <= 0 Then Return 0
    If $fT >= 1 Then Return 1
    Return $fT * $fT * (3 - 2 * $fT)
EndFunc

; Opacite du voile d'arrivee, $fMs apres son depart.
Func SceneFadeRules_ArrivalAlpha($fMs)
    Return 1 - SceneFadeRules_Ease($fMs / $SCENE_FADE_ARRIVAL_MS)
EndFunc

Func SceneFadeRules_IsArrivalOver($fMs)
    Return ($fMs >= $SCENE_FADE_ARRIVAL_MS)
EndFunc

; Temps compte pour une image.
Func SceneFadeRules_Step($fDeltaMs)
    If $fDeltaMs > $SCENE_FADE_MAX_STEP_MS Then Return $SCENE_FADE_MAX_STEP_MS
    If $fDeltaMs < 0 Then Return 0
    Return $fDeltaMs
EndFunc
