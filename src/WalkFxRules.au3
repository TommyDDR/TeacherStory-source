#include-once

; Bruits de pas et poussiere au sol des marcheurs (US #1163).
;
; POURQUOI UN MODULE A PART : ces regles ne lisent aucun etat de jeu ; elles se
; testent seules (tests/test_walk_fx_rules.au3). Le pilote (WalkFx.au3) les
; applique a James, aux eleves et au livreur.
;
; Pas (Teacher.update, Student.update) : tant qu'il se deplace, un marcheur fait
; un pas toutes les 6 images (200 ms a 30 images/s). Le son est tire a chaque
; pas : footstep01 a 60 %, footstep02 a 40 %, panoramique selon la position a
; l'ecran. James : volume 0.6 x max(0, 1 - d / 20), d = distance en cases au
; centre de la salle (le son s'eteint presque dans le couloir). Eleves : volume
; 0.8, et le compteur est decale par eleve ((time + uid) % 6) pour que la classe
; ne marche pas au pas.
;
; Poussiere (Iso.update l. 947) : a chaque image, sous les pieds, des que la
; vitesse atteint 0.18 case/image : 4 particules a partir de 0.26, sinon 1 a 3.

Global Const $WALKFX_FPS = 30
Global Const $WALKFX_STEP_FRAMES = 6
Global Const $WALKFX_FOOTSTEP_SFX[2] = ["assets/sounds/sfx/88__SFX_footstep01.wav", "assets/sounds/sfx/31__SFX_footstep02.wav"]
; Std.random(100) < 60 : footstep01.
Global Const $WALKFX_FOOTSTEP_01_PCT = 60
Global Const $WALKFX_TEACHER_VOLUME = 0.6
Global Const $WALKFX_TEACHER_FADE_CASES = 20
Global Const $WALKFX_STUDENT_VOLUME = 0.8
Global Const $WALKFX_DUST_MIN_SPEED = 0.18
Global Const $WALKFX_DUST_FULL_SPEED = 0.26
Global Const $WALKFX_DUST_FULL_COUNT = 4

; Duree d'une image de l'original, en ms.
Func WalkFxRules_FrameMs()
    Return 1000 / $WALKFX_FPS
EndFunc

; Vrai si un pas tombe entre $fFromMs (exclu) et $fToMs (inclus) d'une horloge
; partagee, pour le marcheur $iUid : les pas tombent sur les images ou
; (image + uid) % 6 = 0.
Func WalkFxRules_IsStepBetween($fFromMs, $fToMs, $iUid)
    If $fToMs <= $fFromMs Then Return False
    Local $fFrameMs = WalkFxRules_FrameMs()
    Local $fPhase = Mod(Int($iUid), $WALKFX_STEP_FRAMES) * $fFrameMs
    Local $fPeriod = $WALKFX_STEP_FRAMES * $fFrameMs
    Return Floor(($fToMs + $fPhase) / $fPeriod) > Floor(($fFromMs + $fPhase) / $fPeriod)
EndFunc

; Son d'un pas pour un tirage $fRandom dans [0, 1[.
Func WalkFxRules_PickFootstep($fRandom)
    If $fRandom * 100 < $WALKFX_FOOTSTEP_01_PCT Then Return $WALKFX_FOOTSTEP_SFX[0]
    Return $WALKFX_FOOTSTEP_SFX[1]
EndFunc

; Volume d'un pas de James a $fDistCases cases du centre de la salle.
Func WalkFxRules_TeacherVolume($fDistCases)
    Local $f = 1 - $fDistCases / $WALKFX_TEACHER_FADE_CASES
    If $f < 0 Then $f = 0
    Return $WALKFX_TEACHER_VOLUME * $f
EndFunc

; Panoramique d'un son a l'abscisse $fScreenX d'un ecran de largeur $fScreenW :
; min(1, max(-1, x / (largeur x 0.5) - 1)).
Func WalkFxRules_Pan($fScreenX, $fScreenW)
    If $fScreenW <= 0 Then Return 0
    Local $f = $fScreenX / ($fScreenW * 0.5) - 1
    If $f < -1 Then Return -1
    If $f > 1 Then Return 1
    Return $f
EndFunc

; Particules de poussiere d'une image a la vitesse $fSpeed (cases par image) ;
; $fRandom dans [0, 1[ tire le 1 a 3 des allures moyennes.
Func WalkFxRules_DustCount($fSpeed, $fRandom)
    If $fSpeed < $WALKFX_DUST_MIN_SPEED Then Return 0
    If $fSpeed >= $WALKFX_DUST_FULL_SPEED Then Return $WALKFX_DUST_FULL_COUNT
    Local $i = 1 + Int($fRandom * 3)
    If $i > 3 Then $i = 3
    Return $i
EndFunc

; Nombre d'images de l'original ecoulees entre deux lectures d'une horloge
; (la poussiere tombe a chaque image, pas a chaque frame du jeu).
Func WalkFxRules_FramesBetween($fFromMs, $fToMs)
    If $fToMs <= $fFromMs Then Return 0
    Local $fFrameMs = WalkFxRules_FrameMs()
    Return Floor($fToMs / $fFrameMs) - Floor($fFromMs / $fFrameMs)
EndFunc
