#include-once
#include "..\src\HourglassRules.au3"
#include "_assert.au3"

; Sablier du HUD fidele a l'original (issue #1185).
;
; Contrat teste :
;
;   1. LES NIVEAUX. Le masque du haut descend de 22 px entre plein et vide, le tas
;      du bas monte d'autant ; le sol des grains suit le tas du bas.
;   2. LES COURBES de Tweenie : TEase (TEaseOut en relance) pour les niveaux, TLoop
;      pour l'alpha du filet et sa largeur en perte, TEaseIn inverse en gain.
;   3. LE FILET alterne 3 px et 2 px toutes les 3 images de clip a 30 i/s.
;   4. LES GRAINS partent a 200 ms (perte) ou 640 ms (gain) des 800 ms.
;   5. LE BULBE est un polygone ferme dans le rectangle du sablier.
;   6. LE CABLAGE : les anciens assets hudTime et le lerp exponentiel du sablier
;      ne sont plus utilises.

Func _Test_HglNear($fGot, $fWant, $sMsg)
    _ok(Abs($fGot - $fWant) < 0.001, $sMsg & " (obtenu " & $fGot & ", attendu " & $fWant & ")")
EndFunc

Func Test_Hourglass()
    _Test_Section("Hourglass")

    ; --- 1. Niveaux ------------------------------------------------------------
    _Test_HglNear(Hourglass_Ratio(0, 10), 0, "debut de cours : ratio 0")
    _Test_HglNear(Hourglass_Ratio(5, 10), 0.5, "mi-cours : ratio 0.5")
    _Test_HglNear(Hourglass_Ratio(12, 10), 1, "ratio borne a 1")
    _Test_HglNear(Hourglass_Ratio(-1, 10), 0, "ratio borne a 0")
    _Test_HglNear(Hourglass_Ratio(3, 0), 0, "pas de maximum : ratio 0")
    _Test_HglNear(Hourglass_TopCutY(0), 29.55, "plein : le masque du haut couvre tout le tas (y 30)")
    _Test_HglNear(Hourglass_TopCutY(1), 51.55, "vide : le masque du haut est au goulot")
    _Test_HglNear(Hourglass_BottomSandY(0), 75, "plein : seul le haut du tas du bas depasse du bulbe")
    _Test_HglNear(Hourglass_BottomSandY(1), 53, "vide : le tas du bas est entier dans le bulbe")
    _Test_HglNear(Hourglass_GrainGroundY(0.5), 62, "sol des grains = haut du tas du bas - 2")

    ; --- 2. Courbes ------------------------------------------------------------
    _Test_HglNear(Hourglass_LevelCurve(0, False), 0, "TEase part de 0")
    _Test_HglNear(Hourglass_LevelCurve(0.5, False), 0.5, "TEase symetrique")
    _Test_HglNear(Hourglass_LevelCurve(1, False), 1, "TEase arrive a 1")
    _ok(Hourglass_LevelCurve(0.25, True) > Hourglass_LevelCurve(0.25, False), "relance en TEaseOut : depart franc")
    _Test_HglNear(Hourglass_FallAlpha(0), 0, "filet invisible au depart")
    _Test_HglNear(Hourglass_FallAlpha(0.5), 0.9975, "filet opaque a mi-course")
    _Test_HglNear(Hourglass_FallAlpha(1), 0, "filet invisible a la fin")
    _Test_HglNear(Hourglass_FallScaleX(True, 1), 0, "perte : largeur 0 -> 1 -> 0")
    _Test_HglNear(Hourglass_FallScaleX(False, 0), 1, "gain : largeur pleine au depart")
    _Test_HglNear(Hourglass_FallScaleX(False, 1), 0, "gain : largeur nulle a la fin")

    ; --- 3. Filet --------------------------------------------------------------
    _eq(Hourglass_FallWidth(0), 3, "image 1 du clip : 3 px")
    _eq(Hourglass_FallWidth(70), 3, "image 3 du clip : 3 px")
    _eq(Hourglass_FallWidth(100), 2, "image 4 du clip : 2 px")
    _eq(Hourglass_FallWidth(199), 2, "image 6 du clip : 2 px")
    _eq(Hourglass_FallWidth(200), 3, "le clip boucle")

    ; --- 4. Grains -------------------------------------------------------------
    _eq(Hourglass_SandDelayMs(True), 200, "temps perdu : grains a 25 % de 800 ms")
    _eq(Hourglass_SandDelayMs(False), 640, "temps rendu : grains a 80 % de 800 ms")

    ; --- 5. Bulbe --------------------------------------------------------------
    Local $aPts = StringSplit($HGL_BULB_POLY, ";", 2)
    _ok(UBound($aPts) > 20, "bulbe echantillonne")
    _eq($aPts[0], $aPts[UBound($aPts) - 1], "bulbe ferme")
    Local $bInside = True
    For $i = 0 To UBound($aPts) - 1
        Local $aXY = StringSplit($aPts[$i], ",", 2)
        If UBound($aXY) <> 2 Then
            $bInside = False
            ExitLoop
        EndIf
        If Number($aXY[0]) < $HGL_HOVER_X Or Number($aXY[0]) > $HGL_HOVER_X + $HGL_HOVER_W Or _
                Number($aXY[1]) < $HGL_HOVER_Y Or Number($aXY[1]) > $HGL_HOVER_Y + $HGL_HOVER_H Then
            $bInside = False
            ExitLoop
        EndIf
    Next
    _ok($bInside, "bulbe dans la zone du sablier")

    ; --- 6. Cablage ------------------------------------------------------------
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    Local $sHud = FileRead(@ScriptDir & "\..\src\RenderHud.au3")
    _ok(Not StringInStr($sMain, "hudTime1.png") And Not StringInStr($sMain, "hudTime2.png"), "anciens assets hudTime retires")
    _ok(FileExists(@ScriptDir & "\..\assets\images\hud\hudSandTop.png"), "asset du tas du haut present")
    _ok(FileExists(@ScriptDir & "\..\assets\images\hud\hudSandBottom.png"), "asset du tas du bas present")
    _ok(Not StringInStr($sHud, "$g_fHudDisplayedTurnElapsed +="), "plus de lerp exponentiel du sablier")
    _ok(StringInStr($sHud, "Hourglass_LevelCurve(") > 0, "le niveau suit la courbe de Tweenie")
EndFunc
