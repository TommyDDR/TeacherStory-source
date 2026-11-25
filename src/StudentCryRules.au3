#include-once

; Pleurs d'un eleve (issue #1485) : les deux horloges de l'original.
;
;   - SA_Cry (iso/Student.hx l. 895) : le compteur de la pose avance d'un par image.
;     A 2 le regard revient droit, a 4 il repart de 0 et le regard passe a gauche. La
;     tete reste donc droite les quatre premieres images, puis secoue : deux images a
;     gauche, deux images droite ;
;   - cd "forceCry" (l. 931, pose par Exclusion pour 90 images) : fx.cry(s, 3) toutes
;     les 4 images (cd "cry").
;
; Module sans dependance au jeu : couvert par tests/test_student_cry_rules.au3.

Global Const $CRY_FRAME_MS = 1000 / 30

; SA_Cry : balancement de la tete, en images.
Global Const $CRY_SHAKE_CYCLE_FRAMES = 4
Global Const $CRY_SHAKE_LEFT_FRAMES = 2

; cd.set("forceCry", 90) ; cd.hasSet("cry", 4) ; fx.cry(this, 3).
Global Const $CRY_FORCE_FRAMES = 90
Global Const $CRY_TEARS_PERIOD_FRAMES = 4
Global Const $CRY_TEARS_COUNT = 3

; Regard de SA_Cry $fMs apres la pose : 0 (droit) ou -1 (gauche).
Func StudentCryRules_LookX($fMs)
    If $fMs < 0 Then Return 0
    Local $iFrame = Int($fMs / $CRY_FRAME_MS)
    If $iFrame < $CRY_SHAKE_CYCLE_FRAMES Then Return 0
    Return (Mod($iFrame, $CRY_SHAKE_CYCLE_FRAMES) < $CRY_SHAKE_LEFT_FRAMES) ? -1 : 0
EndFunc

; Gerbes de larmes parties avant $fMs, depuis la pose de forceCry (la premiere a 0).
Func StudentCryRules_BurstsBefore($fMs)
    If $fMs <= 0 Then Return 0
    Local $fFrames = $fMs / $CRY_FRAME_MS
    If $fFrames > $CRY_FORCE_FRAMES Then $fFrames = $CRY_FORCE_FRAMES
    Return Ceiling($fFrames / $CRY_TEARS_PERIOD_FRAMES)
EndFunc

; Gerbes a semer pendant l'image qui va de $fFromMs a $fToMs.
Func StudentCryRules_BurstsBetween($fFromMs, $fToMs)
    Local $iBursts = StudentCryRules_BurstsBefore($fToMs) - StudentCryRules_BurstsBefore($fFromMs)
    Return ($iBursts > 0) ? $iBursts : 0
EndFunc
