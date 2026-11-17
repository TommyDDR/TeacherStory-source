#include-once
#include "..\src\WalkFxRules.au3"
#include "_assert.au3"

; Bruits de pas et poussiere des marcheurs (US #1163) : cadence des pas, tirage
; 60/40, volume selon la distance, panoramique, seuils de poussiere.

Func Test_WalkFxRules()
    _Test_Section("Pas et poussiere des marcheurs (#1163)")

    ; --- Cadence : un pas toutes les 6 images (200 ms) -----------------------
    ; Horloge decalee d'1 ms : les frontieres de 200 ms tombent loin des bornes.
    Local $iSteps = 0
    Local $fClock = 1
    For $i = 1 To 30
        If WalkFxRules_IsStepBetween($fClock, $fClock + 1000 / 30, 0) Then $iSteps += 1
        $fClock += 1000 / 30
    Next
    _eq($iSteps, 5, "une seconde de marche : 5 pas")
    ; A 120 images/s, meme nombre de pas.
    $iSteps = 0
    $fClock = 1
    For $i = 1 To 120
        If WalkFxRules_IsStepBetween($fClock, $fClock + 1000 / 120, 0) Then $iSteps += 1
        $fClock += 1000 / 120
    Next
    _eq($iSteps, 5, "... quelle que soit la cadence d'affichage")
    _ok(Not WalkFxRules_IsStepBetween(10, 10, 0), "aucun pas sans temps ecoule")
    ; Les eleves ne marchent pas au pas : leurs pas tombent sur des images
    ; differentes selon leur uid.
    Local $sFirstStep = ""
    For $iUid = 0 To 5
        For $f = 0 To 5
            If WalkFxRules_IsStepBetween($f * 1000 / 30 - 1, $f * 1000 / 30 + 1, $iUid) Then
                $sFirstStep &= $f & ","
                ExitLoop
            EndIf
        Next
    Next
    _eq($sFirstStep, "0,5,4,3,2,1,", "le pas tombe sur l'image ou (image + uid) % 6 = 0")

    ; --- Tirage 60 / 40 ------------------------------------------------------
    _eq(WalkFxRules_PickFootstep(0), $WALKFX_FOOTSTEP_SFX[0], "tirage 0 : footstep01")
    _eq(WalkFxRules_PickFootstep(0.59), $WALKFX_FOOTSTEP_SFX[0], "tirage 0.59 : footstep01")
    _eq(WalkFxRules_PickFootstep(0.6), $WALKFX_FOOTSTEP_SFX[1], "tirage 0.6 : footstep02")
    _eq(WalkFxRules_PickFootstep(0.99), $WALKFX_FOOTSTEP_SFX[1], "tirage 0.99 : footstep02")

    ; --- Volume ------------------------------------------------------------
    _eq(WalkFxRules_TeacherVolume(0), 0.6, "James au centre : 0.6")
    _eq(WalkFxRules_TeacherVolume(10), 0.3, "a 10 cases : moitie")
    _eq(WalkFxRules_TeacherVolume(20), 0, "a 20 cases : eteint")
    _eq(WalkFxRules_TeacherVolume(25), 0, "au-dela : eteint (jamais negatif)")
    _eq($WALKFX_STUDENT_VOLUME, 0.8, "eleves : 0.8")

    ; --- Panoramique -------------------------------------------------------
    _eq(WalkFxRules_Pan(0, 680), -1, "bord gauche : -1")
    _eq(WalkFxRules_Pan(340, 680), 0, "centre : 0")
    _eq(WalkFxRules_Pan(680, 680), 1, "bord droit : 1")
    _eq(WalkFxRules_Pan(900, 680), 1, "hors ecran : borne a 1")

    ; --- Poussiere ---------------------------------------------------------
    _eq(WalkFxRules_DustCount(0.15, 0.5), 0, "marche de James (0.15) : pas de poussiere")
    _eq(WalkFxRules_DustCount(0.179, 0.5), 0, "sous 0.18 : rien")
    _eq(WalkFxRules_DustCount(0.18, 0), 1, "a 0.18 : 1 a 3 particules (tirage bas)")
    _eq(WalkFxRules_DustCount(0.2, 0.99), 3, "... 3 au tirage haut")
    _eq(WalkFxRules_DustCount(0.26, 0), 4, "a 0.26 : 4 particules")
    _eq(WalkFxRules_DustCount(0.3, 0.5), 4, "James qui court (x 2) : 4")
    _eq(WalkFxRules_FramesBetween(0, 100), 3, "100 ms : 3 images de poussiere")
    _eq(WalkFxRules_FramesBetween(30, 40), 1, "une frontiere d'image franchie : 1")
    _eq(WalkFxRules_FramesBetween(40, 50), 0, "aucune frontiere : 0")
EndFunc
