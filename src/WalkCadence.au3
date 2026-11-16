#include-once

; Cadence des animations de marche (US #1162).
;
; POURQUOI UN MODULE A PART : ces regles ne lisent aucun etat de jeu ; elles se
; testent seules (tests/test_walk_cadence.au3).
;
; James (Teacher.update, Teacher.hx) : a chaque image (30 images/s) ou il se
; deplace, walkAnimTimer += 0.3 x (0.75 + vitesse), vitesse en cases par image ;
; chaque unite consommee fait avancer d'une image le clip de marche. La cadence
; suit donc la vitesse : ~123 ms par image a 0.15 (marche en classe), ~106 ms a
; 0.3 (course), plus lente quand il traine le pas.
;
; Eleves (Manager.hx l. 409) : animation « walk » sur 8 images, durees 2, 2, 4,
; 2, 2, 2, 4, 2 images a 30/s (cycle de 667 ms), jouee a la fois par les bras
; (skin.arms) et les jambes (skin.legsAnim). Les jambes de l'original n'ont rien
; a dessiner sur les images 0 et 4 (pieds joints, portes par les jambes fixes) :
; nos 6 images de pieds (foot.png) sont ses images 1, 2, 3, 5, 6 et 7.

Global Const $WALK_CADENCE_FPS = 30
Global Const $WALK_CADENCE_TEACHER_GAIN = 0.3
Global Const $WALK_CADENCE_TEACHER_BASE = 0.75

Global Const $WALK_CADENCE_STUDENT_STEPS = 8
Global Const $WALK_CADENCE_STUDENT_FRAMES[8] = [2, 2, 4, 2, 2, 2, 4, 2]
; Total du cycle, en images a 30/s (somme des durees).
Global Const $WALK_CADENCE_STUDENT_CYCLE_FRAMES = 20

; Fait avancer la minuterie de marche de James de $fDeltaMs a la vitesse
; $fSpeed (cases par image). Rend le nombre d'images d'animation a avancer ;
; $fTimer garde le reliquat (toujours dans [0, 1[).
Func WalkCadence_TeacherAdvance(ByRef $fTimer, $fSpeed, $fDeltaMs)
    If $fDeltaMs <= 0 Then Return 0
    Local $fFrames = $fDeltaMs * $WALK_CADENCE_FPS / 1000
    $fTimer += $WALK_CADENCE_TEACHER_GAIN * ($WALK_CADENCE_TEACHER_BASE + $fSpeed) * $fFrames
    Local $iSteps = Floor($fTimer)
    $fTimer -= $iSteps
    Return $iSteps
EndFunc

; Duree d'une image de marche de James a la vitesse $fSpeed, en ms.
Func WalkCadence_TeacherFrameMs($fSpeed)
    Local $fPerFrame = $WALK_CADENCE_TEACHER_GAIN * ($WALK_CADENCE_TEACHER_BASE + $fSpeed)
    If $fPerFrame <= 0 Then Return 0
    Return 1000 / $WALK_CADENCE_FPS / $fPerFrame
EndFunc

; Vitesse en unites monde par seconde -> cases par image (pour les marcheurs qui
; ne suivent pas la grille : graphe de nodes hors classe, clavier de debug).
Func WalkCadence_PxPerSecToCasesPerFrame($fPxPerSec, $fCaseWorldLength)
    If $fCaseWorldLength <= 0 Then Return 0
    Return $fPxPerSec / ($WALK_CADENCE_FPS * $fCaseWorldLength)
EndFunc

; Image (0..7) de l'animation « walk » d'un eleve qui marche depuis $fMs.
Func WalkCadence_StudentStep($fMs)
    If $fMs <= 0 Then Return 0
    Local $fFrame = Mod($fMs * $WALK_CADENCE_FPS / 1000, $WALK_CADENCE_STUDENT_CYCLE_FRAMES)
    Local $fAcc = 0
    For $i = 0 To $WALK_CADENCE_STUDENT_STEPS - 1
        $fAcc += $WALK_CADENCE_STUDENT_FRAMES[$i]
        If $fFrame < $fAcc Then Return $i
    Next
    Return $WALK_CADENCE_STUDENT_STEPS - 1
EndFunc

; Colonne de bras.png pour une image de marche : les 8 premieres colonnes sont
; les images de l'animation « walk » des bras de l'original.
Func WalkCadence_StudentArmsColumn($iStep)
    If $iStep < 0 Or $iStep >= $WALK_CADENCE_STUDENT_STEPS Then Return 0
    Return $iStep
EndFunc

; Image de foot.png pour une image de marche, -1 = rien a dessiner (pieds joints).
Func WalkCadence_StudentFootFrame($iStep)
    Switch $iStep
        Case 1, 2, 3
            Return $iStep - 1
        Case 5, 6, 7
            Return $iStep - 2
    EndSwitch
    Return -1
EndFunc
