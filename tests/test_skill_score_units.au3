#include-once
#include "..\src\SkillScoreUnits.au3"
#include "_assert.au3"

; Unites de l'original pour les partitions de skill de James (issue #1133).
;
; Ce sont ces conversions qui portent la fidelite : une erreur de signe ou
; d'echelle ici decale TOUTES les partitions, sans qu'aucune ne le montre seule.

Func Test_SkillScoreUnits()
    _Test_Section("Unites des partitions de skill (#1133)")

    ; --- Iso.jump(d), simule image par image (Iso.hx) -----------------------
    ; jump(2) : ch 0.1 -> 1.4 -> 2.0 -> 1.9 -> 1.1 -> -0.4 : 2 px, 5 images.
    Local $iFrames = 0
    Local $fPeak = SkillScoreUnits_SimulateJump(2, $iFrames)
    _ok(Abs($fPeak - 2.0) < 0.001, "jump(2) culmine a 2 unites (" & $fPeak & ")")
    _eq($iFrames, 5, "jump(2) dure 5 images de l'original")
    _eq(SkillScoreUnits_JumpMs(2), 166, "jump(2) dure 166 ms a 30 images/s")
    _ok(SkillScoreUnits_JumpPeak(3) > SkillScoreUnits_JumpPeak(2), "jump(3) monte plus haut que jump(2)")
    _ok(SkillScoreUnits_JumpMs(3) > SkillScoreUnits_JumpMs(2), "jump(3) dure plus que jump(2)")
    _eq(SkillScoreUnits_JumpPeak(0), 0, "jump(0) ne decolle pas")
    _eq(SkillScoreUnits_JumpMs(0), 0, "jump(0) ne dure rien")

    ; --- Iso.pull(dx, dy) en cases : x = (dx - dy) * 14, y = (dx + dy) * 7 ---
    ; « James se penche » d'Enseigner : pull(0, -0.3) = 4.2 a droite, 2.1 en haut.
    _ok(Abs(SkillScoreUnits_CaseToWorldX(0, -0.3) - 4.2) < 0.001, "pull(0,-0.3) : +4.2 en x")
    _ok(Abs(SkillScoreUnits_CaseToWorldY(0, -0.3) + 2.1) < 0.001, "pull(0,-0.3) : -2.1 en y")
    _eq(SkillScoreUnits_CaseToWorldX(1, 0), 14, "une case en cx : +14 en x")
    _eq(SkillScoreUnits_CaseToWorldY(1, 0), 7, "une case en cx : +7 en y")
    _eq(SkillScoreUnits_CaseToWorldX(0, 1), -14, "une case en cy : -14 en x")
    _eq(SkillScoreUnits_CaseToWorldY(0, 1), 7, "une case en cy : +7 en y")

    ; --- Point d'ecran de l'original -> cases (issue #1175) ------------------
    ; Inverse d'Iso.isoToScreenStatic : x = 185 + (cx - cy) * 14, y = 30 + (cx + cy) * 7.
    Local $fCx = -1, $fCy = -1
    SkillScoreUnits_OrigScreenToCase(185, 30, $fCx, $fCy)
    _ok(Abs($fCx) < 0.0001 And Abs($fCy) < 0.0001, "le centre de projection est la case (0, 0)")
    SkillScoreUnits_OrigScreenToCase(199, 37, $fCx, $fCy)
    _ok(Abs($fCx - 1) < 0.0001 And Abs($fCy) < 0.0001, "(199, 37) est la case (1, 0)")
    SkillScoreUnits_OrigScreenToCase(171, 37, $fCx, $fCy)
    _ok(Abs($fCx) < 0.0001 And Abs($fCy - 1) < 0.0001, "(171, 37) est la case (0, 1)")
    ; La poussiere de la crise de nerfs : dustCeil(200, 100) tombe au milieu de la salle.
    SkillScoreUnits_OrigScreenToCase(200, 100, $fCx, $fCy)
    _ok(Abs($fCx - 5.5357) < 0.001 And Abs($fCy - 4.4643) < 0.001, _
            "dustCeil(200, 100) : case (5.54, 4.46) (" & $fCx & ", " & $fCy & ")")

    ; --- shake(pow, d) : 5 x pow pixels -------------------------------------
    _eq(SkillScoreUnits_ShakePx(1), 5, "shake(1) : 5 px")
    _eq(SkillScoreUnits_ShakePx(0.5), 3, "shake(0.5) : 2.5 arrondi a 3 px")
    _eq(SkillScoreUnits_ShakePx(0.1), 1, "un petit shake reste visible (1 px)")
    _eq(SkillScoreUnits_ShakePx(0), 0, "shake(0) : rien")

    ; --- TShakeBoth : bezier(0.5, 1.22, 1.25, 0) (issue #1183) ---------------
    _ok(Abs(SkillScoreUnits_ShakeBothEnvelope(0) - 0.5) < 0.0001, "TShakeBoth part de la moitie de l'amplitude")
    _eq(SkillScoreUnits_ShakeBothEnvelope(1), 0, "TShakeBoth retombe a 0 a l'echeance")
    _ok(SkillScoreUnits_ShakeBothEnvelope(0.45) > 0.99, "TShakeBoth culmine vers le milieu (" & SkillScoreUnits_ShakeBothEnvelope(0.45) & ")")
    _ok(SkillScoreUnits_ShakeBothEnvelope(0.9) < SkillScoreUnits_ShakeBothEnvelope(0.6), "TShakeBoth decroit en fin de tremblement")
    _eq(SkillScoreUnits_ShakeBothOffset(10, 0.45, 0.999, 1), 10, "ecart maximal vers le haut au pic")
    _eq(SkillScoreUnits_ShakeBothOffset(10, 0.45, 0.999, 0), -10, "ecart maximal vers le bas au pic")
    _eq(SkillScoreUnits_ShakeBothOffset(10, 1, 0.999, 1), 0, "aucun ecart a l'echeance")
    _eq(SkillScoreUnits_ShakeBothOffset(10, 0, 0.999, 1), 5, "au depart, la moitie de l'amplitude")
    _eq(SkillScoreUnits_ShakeBothOffset(10, 0.45, 0, 1), 0, "tirage nul : pas d'ecart")

    ; --- TBurnIn : 1 - (1 - t)^3 ---------------------------------------------
    _eq(SkillScoreUnits_BurnIn(0), 0, "TBurnIn part de 0")
    _eq(SkillScoreUnits_BurnIn(1), 1, "TBurnIn arrive a 1")
    _ok(Abs(SkillScoreUnits_BurnIn(0.5) - 0.875) < 0.0001, "TBurnIn(0.5) = 0.875 (depart rapide)")
    _eq(SkillScoreUnits_BurnIn(2), 1, "TBurnIn borne au-dela de 1")

    ; --- Courbes des tweens de l'original (issue #1136) ----------------------
    _eq(SkillScoreUnits_EaseOut(0), 0, "TEaseOut part de 0")
    _eq(SkillScoreUnits_EaseOut(1), 1, "TEaseOut arrive a 1")
    _ok(SkillScoreUnits_EaseOut(0.3) > 0.3, "TEaseOut part vite (au-dessus de la diagonale)")
    _ok(SkillScoreUnits_EaseIn(0.3) < 0.3, "TEaseIn part lentement (sous la diagonale)")
    _eq(SkillScoreUnits_EaseIn(1), 1, "TEaseIn arrive a 1")

    ; --- fx.teint : ratio x sin(EaseOut(t) x 3.14) -----------------------------
    _eq(SkillScoreUnits_TeintFactor(0.7, 0), 0, "teint : rien au depart")
    _eq(SkillScoreUnits_TeintFactor(0.7, 1), 0, "teint : rien a la fin")
    Local $fPeakT = SkillScoreUnits_TeintPeakT()
    _ok($fPeakT > 0.3 And $fPeakT < 0.4, "teint : culmine au tiers de la duree (" & $fPeakT & ")")
    _ok(Abs(SkillScoreUnits_TeintFactor(0.7, $fPeakT) - 0.7) < 0.001, "teint : le pic vaut le ratio")
    _ok(SkillScoreUnits_TeintFactor(0.5, 0.8) < SkillScoreUnits_TeintFactor(0.5, $fPeakT), "teint : redescend apres le pic")

    ; --- Color.lighten / darken (pop) ------------------------------------------
    _eq(SkillScoreUnits_Lighten(0x000000, 0.4), 0x666666, "lighten(noir, 0.4) = 0x666666")
    _eq(SkillScoreUnits_Lighten(0xFFC600, 0.4), 0xFFDD66, "lighten(0xFFC600, 0.4)")
    _eq(SkillScoreUnits_Darken(0xFFC600, 0.5), 0x806300, "darken(0xFFC600, 0.5)")
    _eq(SkillScoreUnits_Darken(0xFFFFFF, 0), 0xFFFFFF, "darken de 0 : inchange")

    ; --- Cloche du petard : sin(progress x 3.14) x h ---------------------------
    _eq(SkillScoreUnits_ArcLift(0, 40), 0, "cloche : au sol au depart")
    _eq(SkillScoreUnits_ArcLift(1, 40), 0, "cloche : au sol a l'arrivee")
    _ok(Abs(SkillScoreUnits_ArcLift(0.5, 40) - 40) < 0.01, "cloche : 40 px au sommet")

    ; --- Direction de l'original <-> vue et miroir du jeu --------------------
    _ok(SkillScoreUnits_DirIsBack(0) And SkillScoreUnits_DirIsBack(3), "dir 0 et 3 : de dos")
    _ok(Not SkillScoreUnits_DirIsBack(1) And Not SkillScoreUnits_DirIsBack(2), "dir 1 et 2 : de face")
    ; La feuille est le miroir du clip de l'original (issue #1350) : sans miroir
    ; elle montre les directions que l'original retourne (scaleX = -1), 0 et 1.
    _ok(Not SkillScoreUnits_DirIsFlipped(0) And Not SkillScoreUnits_DirIsFlipped(1), "dir 0 et 1 : sans miroir")
    _ok(SkillScoreUnits_DirIsFlipped(2) And SkillScoreUnits_DirIsFlipped(3), "dir 2 et 3 : miroir")
    For $iDir = 0 To 3
        _eq(SkillScoreUnits_DirFromView(SkillScoreUnits_DirIsBack($iDir), SkillScoreUnits_DirIsFlipped($iDir)), $iDir, _
                "aller-retour de la direction " & $iDir)
    Next
    _eq(SkillScoreUnits_DirFromView(False, False), 1, "face sans miroir : dir 1")
    _eq(SkillScoreUnits_DirFromView(False, True), 2, "face retournee : dir 2")

    ; Recoupement avec la marche (NavClass_TeacherUpdate, Iso.updateDir) : James
    ; qui marche dans une direction montre la vue et le miroir de cette direction.
    ; Pas de l'original par direction (Teacher.updateDir) : 0 = -y, 1 = +x, 2 = +y,
    ; 3 = -x.
    Local $sNavClass = FileRead(@ScriptDir & "\..\src\NavClass.au3")
    _ok(StringRegExp($sNavClass, '(?s)Func NavClass_StepGoesRight\(\$iDx, \$iDy\)\s+Return \(\(\$iDx - \$iDy\) > 0\)') = 1, _
            "la marche : un pas va a droite quand dx - dy > 0")
    _ok(StringRegExp($sNavClass, '(?s)Func NavClass_StepGoesUp\(\$iDx, \$iDy\)\s+Return \(\(\$iDx \+ \$iDy\) < 0\)') = 1, _
            "la marche : un pas monte quand dx + dy < 0")
    _ok(StringInStr($sNavClass, "$g_tScene[$SCENE_PROF_FLIP_X] = Not NavClass_StepGoesRight($iDx, $iDy)") > 0, _
            "la marche : miroir quand le pas va a gauche")
    Local $aStepDx[4] = [0, 1, 0, -1]
    Local $aStepDy[4] = [-1, 0, 1, 0]
    For $iDir = 0 To 3
        _eq(SkillScoreUnits_DirIsFlipped($iDir), Not (($aStepDx[$iDir] - $aStepDy[$iDir]) > 0), _
                "dir " & $iDir & " : meme miroir que la marche")
        _eq(SkillScoreUnits_DirIsBack($iDir), (($aStepDx[$iDir] + $aStepDy[$iDir]) < 0), _
                "dir " & $iDir & " : meme vue que la marche")
    Next
    ; Et avec les effets diriges (Fx.getDirs) : miroir quand la direction part a gauche.
    Local $sFxUtils = FileRead(@ScriptDir & "\..\src\gfx\Utils.au3")
    _ok(StringInStr($sFxUtils, "$g_aFxDirX[4] = [1, 1, -1, -1]") > 0, "Fx.getDirs : dir 0 et 1 a droite, 2 et 3 a gauche")
EndFunc
