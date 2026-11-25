#include-once
#include "..\src\StudentPaperPlaneRules.au3"
#include "_assert.au3"

; Tests de l'avion en papier (issue #1488) : vol, orientation, ombre.

Func Test_PaperPlaneRules()
    _Test_Section("Avion en papier (issue #1488)")
    Local $fPi = 4 * ATan(1)

    ; --- Vol : 2 px par image, arc de 7,5 px. -----------------------------------
    _eq(PaperPlaneRules_Progress(0, 100), 0, "au lancer")
    _ok(Abs(PaperPlaneRules_Progress(1000, 120) - 0.5) < 0.0001, "60 px par seconde")
    _eq(PaperPlaneRules_Progress(5000, 120), 1, "arrive : il ne depasse pas")
    _eq(PaperPlaneRules_Progress(10, 0), 1, "distance nulle : arrive")
    _eq(PaperPlaneRules_ArcPx(0), 0, "arc nul au depart")
    _ok(Abs(PaperPlaneRules_ArcPx(0.5) - 7.5) < 0.001, "7,5 px a mi-course")
    _ok(Abs(PaperPlaneRules_ArcPx(1)) < 0.02, "arc retombe a l'arrivee")

    ; --- Orientation : atan2 du sprite de l'eleve a celui de James. -------------
    Local $aDir[8][3] = [[1, 0, 0], [1, 1, 45], [0, 1, 90], [-1, 1, 135], [-1, 0, 180], [-1, -1, -135], [0, -1, -90], [1, -1, -45]]
    For $i = 0 To UBound($aDir) - 1
        Local $fDeg = PaperPlaneRules_Angle(10, 20, 10 + $aDir[$i][0] * 30, 20 + $aDir[$i][1] * 30) * 180 / $fPi
        _ok(Abs($fDeg - $aDir[$i][2]) < 0.001, "cible en (" & $aDir[$i][0] & ", " & $aDir[$i][1] & ") : " & $aDir[$i][2] & " degres")
    Next
    _eq(PaperPlaneRules_Angle(5, 5, 5, 5), 0, "cible confondue : sans angle")

    ; La pointe regarde la cible, la queue ne bouge pas, tout tient dans l'image.
    Local $fX = 0, $fY = 0, $bInside = True
    PaperPlaneRules_Rotate(0, 0, 1.234, $fX, $fY)
    _ok($fX = $PAPER_PLANE_ORIGIN And $fY = $PAPER_PLANE_ORIGIN, "la queue est le point du vol")
    PaperPlaneRules_Rotate($PAPER_PLANE_LENGTH, 0, $fPi / 2, $fX, $fY)
    _ok(Abs($fX - $PAPER_PLANE_ORIGIN) < 0.001 And Abs($fY - $PAPER_PLANE_ORIGIN - 8) < 0.001, "James plus bas : la pointe est en bas")
    For $iDeg = 0 To 350 Step 10
        PaperPlaneRules_Rotate($PAPER_PLANE_LENGTH, 0, $iDeg * $fPi / 180, $fX, $fY)
        If $fX < 1 Or $fY < 1 Or $fX > $PAPER_PLANE_BODY_SIZE - 1 Or $fY > $PAPER_PLANE_BODY_SIZE - 1 Then $bInside = False
    Next
    _ok($bInside, "l'avion et le flou de son ombre tiennent dans l'image, sous tous les angles")
    _eq($PAPER_PLANE_BAKE_HEIGHT, $PAPER_PLANE_BODY_SIZE + 14, "l'ombre tient 14 px dessous")

    ; --- Ombre : 0.3, floutee de 2 px, matiere conservee. -----------------------
    Local $aAlpha[$PAPER_PLANE_BODY_SIZE][$PAPER_PLANE_BODY_SIZE]
    For $y = 0 To $PAPER_PLANE_BODY_SIZE - 1
        For $x = 0 To $PAPER_PLANE_BODY_SIZE - 1
            $aAlpha[$y][$x] = 0
        Next
    Next
    $aAlpha[10][10] = 255
    _ok(Abs(PaperPlaneRules_ShadowAlpha($aAlpha, 10, 10) - 255 * 0.3 / 4) < 0.001, "un pixel isole garde un quart de son ombre")
    _ok(Abs(PaperPlaneRules_ShadowAlpha($aAlpha, 11, 11) - 255 * 0.3 / 16) < 0.001, "un seizieme en diagonale")
    _eq(PaperPlaneRules_ShadowAlpha($aAlpha, 12, 10), 0, "rien a deux pixels")
    Local $fTotal = 0
    For $y = 0 To $PAPER_PLANE_BODY_SIZE - 1
        For $x = 0 To $PAPER_PLANE_BODY_SIZE - 1
            $fTotal += PaperPlaneRules_ShadowAlpha($aAlpha, $x, $y)
        Next
    Next
    _ok(Abs($fTotal - 255 * 0.3) < 0.001, "le flou conserve l'ombre")

    ; --- Branchement -------------------------------------------------------------
    Local $sBook = FileRead(@ScriptDir & "\..\src\StudentAttackScoreBook.au3")
    Local $aLaunch = StringRegExp($sBook, "(?ms)^Func StudentAttackScore_LaunchPaperPlane\(.*?^EndFunc", 3)
    _ok(IsArray($aLaunch), "le lancer est lisible")
    If IsArray($aLaunch) Then
        _ok(StringInStr($aLaunch[0], "$CFG_PROJOBJECT_START_DY") > 0, "depart 6 px sous la tete")
        _ok(StringInStr($aLaunch[0], "$SKS_PT_SPRITE") > 0, "angle pris entre les sprites")
    EndIf
EndFunc
