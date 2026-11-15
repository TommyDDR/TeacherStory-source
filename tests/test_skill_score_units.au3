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

    ; --- shake(pow, d) : 5 x pow pixels -------------------------------------
    _eq(SkillScoreUnits_ShakePx(1), 5, "shake(1) : 5 px")
    _eq(SkillScoreUnits_ShakePx(0.5), 3, "shake(0.5) : 2.5 arrondi a 3 px")
    _eq(SkillScoreUnits_ShakePx(0.1), 1, "un petit shake reste visible (1 px)")
    _eq(SkillScoreUnits_ShakePx(0), 0, "shake(0) : rien")

    ; --- TBurnIn : 1 - (1 - t)^3 ---------------------------------------------
    _eq(SkillScoreUnits_BurnIn(0), 0, "TBurnIn part de 0")
    _eq(SkillScoreUnits_BurnIn(1), 1, "TBurnIn arrive a 1")
    _ok(Abs(SkillScoreUnits_BurnIn(0.5) - 0.875) < 0.0001, "TBurnIn(0.5) = 0.875 (depart rapide)")
    _eq(SkillScoreUnits_BurnIn(2), 1, "TBurnIn borne au-dela de 1")

    ; --- Direction de l'original <-> vue et miroir du jeu --------------------
    _ok(SkillScoreUnits_DirIsBack(0) And SkillScoreUnits_DirIsBack(3), "dir 0 et 3 : de dos")
    _ok(Not SkillScoreUnits_DirIsBack(1) And Not SkillScoreUnits_DirIsBack(2), "dir 1 et 2 : de face")
    _ok(Not SkillScoreUnits_DirIsFlipped(0) And Not SkillScoreUnits_DirIsFlipped(2), "dir 0 et 2 : sans miroir")
    _ok(SkillScoreUnits_DirIsFlipped(1) And SkillScoreUnits_DirIsFlipped(3), "dir 1 et 3 : miroir")
    For $iDir = 0 To 3
        _eq(SkillScoreUnits_DirFromView(SkillScoreUnits_DirIsBack($iDir), SkillScoreUnits_DirIsFlipped($iDir)), $iDir, _
                "aller-retour de la direction " & $iDir)
    Next
EndFunc
