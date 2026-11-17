#include-once
#include "..\src\WalkCadence.au3"
#include "_assert.au3"

; Cadence des animations de marche (US #1162) : James au pas selon sa vitesse,
; cycle « walk » des eleves (2, 2, 4, 2, 2, 2, 4, 2 images a 30/s).

Func Test_WalkCadence()
    _Test_Section("Animation de marche (#1162)")

    ; --- James -------------------------------------------------------------
    _ok(Abs(WalkCadence_TeacherFrameMs(0.15) - 123.46) < 0.1, "en classe (0.15) : ~123 ms par image (" & Round(WalkCadence_TeacherFrameMs(0.15), 1) & ")")
    _ok(Abs(WalkCadence_TeacherFrameMs(0.3) - 105.82) < 0.1, "en course (x 2) : ~106 ms par image")
    _ok(WalkCadence_TeacherFrameMs(0.15 * 0.7) > WalkCadence_TeacherFrameMs(0.15), "fatigue (x 0.7) : plus lent")
    _ok(WalkCadence_TeacherFrameMs(0.05) > WalkCadence_TeacherFrameMs(0.15), "au demarrage (plancher 0.05) : plus lent")

    Local $fTimer = 0
    Local $iSteps = 0
    For $i = 1 To 30
        $iSteps += WalkCadence_TeacherAdvance($fTimer, 0.15, 1000 / 30)
    Next
    _eq($iSteps, 8, "une seconde a 0.15 : 8 images (0.27 par image)")
    _ok($fTimer >= 0 And $fTimer < 1, "le reliquat reste dans [0, 1[")
    $fTimer = 0
    _eq(WalkCadence_TeacherAdvance($fTimer, 0.15, 1000), 8, "un pas d'une seconde d'un coup : meme compte")
    _eq(WalkCadence_TeacherAdvance($fTimer, 0.15, 0), 0, "delta nul : rien")
    _ok(Abs(WalkCadence_PxPerSecToCasesPerFrame(70.43, 15.652476) - 0.15) < 0.001, "70 unites/s = 0.15 case par image")

    ; --- Eleves ------------------------------------------------------------
    _eq(WalkCadence_StudentStep(0), 0, "depart : image 0")
    _eq(WalkCadence_StudentStep(60), 0, "image 0 pendant 2 images (66 ms)")
    _eq(WalkCadence_StudentStep(70), 1, "puis image 1")
    _eq(WalkCadence_StudentStep(140), 2, "image 2 a 133 ms")
    _eq(WalkCadence_StudentStep(260), 2, "... qui dure 4 images")
    _eq(WalkCadence_StudentStep(270), 3, "image 3 a 267 ms")
    _eq(WalkCadence_StudentStep(340), 4, "image 4")
    _eq(WalkCadence_StudentStep(410), 5, "image 5")
    _eq(WalkCadence_StudentStep(480), 6, "image 6")
    _eq(WalkCadence_StudentStep(610), 7, "image 7")
    _eq(WalkCadence_StudentStep(670), 0, "cycle de 667 ms : retour a l'image 0")

    _eq(WalkCadence_StudentArmsColumn(5), 5, "bras : colonne = image de marche")
    _eq(WalkCadence_StudentArmsColumn(9), 0, "bras : image hors cycle -> repos")
    Local $sFeet = ""
    For $i = 0 To 7
        $sFeet &= WalkCadence_StudentFootFrame($i) & ","
    Next
    _eq($sFeet, "-1,0,1,2,-1,3,4,5,", "pieds : rien sur les images 0 et 4, foot.png sur les autres")
EndFunc
