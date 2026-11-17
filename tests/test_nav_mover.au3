#include-once
#include "..\src\NavMover.au3"
#include "_assert.au3"

; Deplacement case a case (US #1160) : montee en vitesse, plancher, recentrage,
; x avant y, arrivee exacte au point d'arret, independance a la cadence.

Global Const $_TEST_NAV_FRAME_MS = 1000 / 30

; Fait avancer le mover image par image jusqu'a l'arrivee (ou $iMax images) et
; rend le nombre d'images.
Func _Test_NavRunToArrival($iId, $fFrameMs, $iMax = 2000)
    For $i = 1 To $iMax
        If NavMover_Update($iId, $fFrameMs) Then Return $i
    Next
    Return -1
EndFunc

Func _Test_NavPath2(ByRef $aPath, $iX0, $iY0, $iX1, $iY1)
    Local $a[2][2] = [[$iX0, $iY0], [$iX1, $iY1]]
    $aPath = $a
EndFunc

Func Test_NavMover()
    _Test_Section("Deplacement case a case (#1160)")
    NavGrid_Init(12, 12, 1, 9, False)
    NavMover_FreeAll()

    ; --- Registre ------------------------------------------------------------
    Local $iA = NavMover_Create(0.15, 0.05)
    Local $iB = NavMover_Create()
    _ok($iA <> $iB, "deux movers distincts")
    NavMover_Free($iA)
    _eq(NavMover_Create(), $iA, "un mover libere est reutilise")
    _ok(Not NavMover_IsValid(99), "indice inconnu")
    NavMover_FreeAll()

    ; --- Placement -----------------------------------------------------------
    Local $iId = NavMover_Create(0.15, 0.05)
    NavMover_PlaceCell($iId, 2, 2)
    Local $fX = 0, $fY = 0
    NavMover_GetPos($iId, $fX, $fY)
    _eq($fX & "," & $fY, "2,2", "pose au centre de la case")
    NavMover_Place($iId, 3.7, 1.2)
    Local $iCx = 0, $iCy = 0
    NavMover_GetCell($iId, $iCx, $iCy)
    _eq($iCx & "," & $iCy, "4,1", "position en cases -> case la plus proche")
    NavMover_GetPos($iId, $fX, $fY)
    _ok(Abs($fX - 3.7) < 0.0001 And Abs($fY - 1.2) < 0.0001, "... a la position exacte")
    _ok(Not NavMover_IsMoving($iId), "pose : aucun chemin")

    ; --- Montee en vitesse et plancher ---------------------------------------
    ; James : 0.15 case/image, plancher 0.05, accel 0.08.
    Local $aPath[0][2]
    Local $a5[6][2] = [[2, 2], [3, 2], [4, 2], [5, 2], [6, 2], [7, 2]]
    NavMover_PlaceCell($iId, 2, 2)
    NavMover_FollowPath($iId, $a5, 6, 1.0)
    _ok(NavMover_IsMoving($iId), "chemin suivi")
    NavMover_Update($iId, $_TEST_NAV_FRAME_MS)
    NavMover_GetPos($iId, $fX, $fY)
    _ok(Abs($fX - 2.05) < 0.0001, "1re image : le plancher (0.05), l'elan n'est que de 0.08 x 0.15")
    _ok(Abs(NavMover_GetCurrentSpeed($iId) - 0.05) < 0.0001, "... vitesse courante 0.05")
    For $i = 2 To 13
        NavMover_Update($iId, $_TEST_NAV_FRAME_MS)
    Next
    _ok(Abs(NavMover_GetCurrentSpeed($iId) - 0.15) < 0.0001, "13 images : pleine vitesse (accelMul = 1)")
    NavMover_Update($iId, $_TEST_NAV_FRAME_MS)
    _ok(Abs(NavMover_GetCurrentSpeed($iId) - 0.15) < 0.0001, "... et elle y reste")

    ; Un eleve lent garde le plancher (minSpeed 0.13) : 0.14 x 0.5 = 0.07.
    Local $iSlow = NavMover_Create(0.14, 0.13)
    NavMover_PlaceCell($iSlow, 2, 2)
    NavMover_FollowPath($iSlow, $a5, 6, 0.5)
    For $i = 1 To 20
        NavMover_Update($iSlow, $_TEST_NAV_FRAME_MS)
    Next
    _ok(Abs(NavMover_GetCurrentSpeed($iSlow) - 0.13) < 0.0001, "multiplicateur 0.5 : la vitesse ne descend pas sous le plancher")

    ; --- x avant y -------------------------------------------------------------
    NavMover_PlaceCell($iId, 2, 2)
    _Test_NavPath2($aPath, 2, 2, 4, 4)
    NavMover_FollowPath($iId, $aPath, 2)
    Local $bYMovedEarly = False
    For $i = 1 To 200
        NavMover_Update($iId, $_TEST_NAV_FRAME_MS)
        NavMover_GetCell($iId, $iCx, $iCy)
        NavMover_GetPos($iId, $fX, $fY)
        If $iCx < 4 And Abs($fY - 2) > 0.0001 Then $bYMovedEarly = True
        If Not NavMover_IsMoving($iId) Then ExitLoop
    Next
    _ok(Not $bYMovedEarly, "l'axe x d'abord, y ensuite")
    NavMover_GetPos($iId, $fX, $fY)
    _eq($fX & "," & $fY, "4,4", "arrive au centre de la case")

    ; --- Recentrage dans la case (virages arrondis) --------------------------
    ; Pose decentree en x, chemin vers le bas : x revient au centre a 0.6 x la
    ; vitesse pendant que y avance a la vitesse.
    NavMover_Place($iId, 1.7, 2)
    _Test_NavPath2($aPath, 2, 2, 2, 5)
    NavMover_FollowPath($iId, $aPath, 2)
    NavMover_Update($iId, $_TEST_NAV_FRAME_MS)
    NavMover_GetPos($iId, $fX, $fY)
    _ok(Abs($fX - (1.7 + 0.05 * 0.6)) < 0.0001, "recentrage en x a 0.6 x la vitesse")
    _ok(Abs($fY - 2.05) < 0.0001, "... pendant que y avance a la vitesse")

    ; --- Arrivee exacte au point d'arret --------------------------------------
    NavGrid_SetTeacherInCase(5, 2, 0.7, 0.5)
    Local $iTeacher = NavMover_Create(0.15, 0.05, $NAV_INCASE_MODE_TEACHER)
    NavMover_PlaceCell($iTeacher, 2, 2)
    _Test_NavPath2($aPath, 2, 2, 5, 2)
    NavMover_FollowPath($iTeacher, $aPath, 2)
    _ok(_Test_NavRunToArrival($iTeacher, $_TEST_NAV_FRAME_MS) > 0, "James arrive")
    NavMover_GetPos($iTeacher, $fX, $fY)
    _eq($fX & "," & $fY, "5.2,2", "... a cote de la table (0.7, 0.5)")
    _ok(Not NavMover_IsMoving($iTeacher), "... et s'arrete")

    ; Position imposee dans la derniere case (siege : 0.5, 0.95).
    Local $iStudent = NavMover_Create(0.18, 0.13)
    NavMover_PlaceCell($iStudent, 2, 2)
    NavMover_SetFinalInCase($iStudent, 0.5, 0.95)
    Local $a3[3][2] = [[2, 2], [2, 3], [3, 3]]
    NavMover_FollowPath($iStudent, $a3, 3)
    _ok(_Test_NavRunToArrival($iStudent, $_TEST_NAV_FRAME_MS) > 0, "l'eleve arrive")
    NavMover_GetPos($iStudent, $fX, $fY)
    _ok(Abs($fX - 3) < 0.0001 And Abs($fY - 3.45) < 0.0001, "... sur son siege (0.5, 0.95)")
    Local $iDx = 0, $iDy = 0
    NavMover_GetDir($iStudent, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "0,0", "direction du dernier pas : sur place")

    ; Direction pendant la marche (updateDir).
    NavMover_PlaceCell($iStudent, 2, 2)
    NavMover_SetFinalInCase($iStudent, -1, -1)
    _Test_NavPath2($aPath, 2, 2, 2, 1)
    NavMover_FollowPath($iStudent, $aPath, 2)
    NavMover_Update($iStudent, $_TEST_NAV_FRAME_MS)
    NavMover_GetDir($iStudent, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "0,-1", "direction : vers le haut")

    ; --- Independance a la cadence --------------------------------------------
    ; Le meme trajet a 30 images/s et a 120 images/s dure le meme temps, a une
    ; image pres.
    Local $iFast = NavMover_Create(0.15, 0.05)
    NavMover_PlaceCell($iFast, 2, 2)
    NavMover_FollowPath($iFast, $a5, 6)
    Local $iFrames30 = _Test_NavRunToArrival($iFast, $_TEST_NAV_FRAME_MS)
    NavMover_PlaceCell($iFast, 2, 2)
    NavMover_FollowPath($iFast, $a5, 6)
    Local $iFrames120 = _Test_NavRunToArrival($iFast, $_TEST_NAV_FRAME_MS / 4)
    _ok($iFrames30 > 0 And Abs($iFrames120 / 4 - $iFrames30) <= 1, "30 et 120 images/s : meme duree (" & $iFrames30 & " / " & $iFrames120 & ")")
    ; Une grosse image (100 ms) est decoupee : l'acteur ne saute aucune case.
    NavMover_PlaceCell($iFast, 2, 2)
    NavMover_FollowPath($iFast, $a5, 6)
    _ok(_Test_NavRunToArrival($iFast, 100) > 0, "image longue : arrivee quand meme")
    NavMover_GetPos($iFast, $fX, $fY)
    _eq($fX & "," & $fY, "7,2", "... au bon endroit")

    ; Recible en marche : l'elan est garde.
    NavMover_PlaceCell($iFast, 2, 2)
    NavMover_FollowPath($iFast, $a5, 6)
    For $i = 1 To 20
        NavMover_Update($iFast, $_TEST_NAV_FRAME_MS)
    Next
    NavMover_GetCell($iFast, $iCx, $iCy)
    Local $aBack[2][2] = [[$iCx, $iCy], [$iCx, $iCy + 2]]
    NavMover_FollowPath($iFast, $aBack, 2)
    NavMover_Update($iFast, $_TEST_NAV_FRAME_MS)
    _ok(Abs(NavMover_GetCurrentSpeed($iFast) - 0.15) < 0.0001, "un acteur recible ne repart pas de zero")

    ; Annulation.
    NavMover_Cancel($iFast)
    _ok(Not NavMover_IsMoving($iFast), "cancelPath : arret sur place")
    NavMover_FreeAll()
EndFunc
