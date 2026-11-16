#include-once
#include "..\src\HelperRules.au3"
#include "_assert.au3"

; Deplacements des assistants de cours (US #1164) : postes de l'original,
; depart de l'arrivee, points de balade d'Eddy et son tirage, delai de balade,
; glissement d'une cible bloquee.

Func Test_HelperRules()
    _Test_Section("Deplacements des assistants (#1164)")

    ; --- Postes (defaultPos) -----------------------------------------------
    Local $iX = 0, $iY = 0, $iDir = 0
    HelperRules_GetPost($HELPER_POST_DEFAULT, 1, 9, $iX, $iY, $iDir)
    _eq($iX & "," & $iY & "," & $iDir, "2,9,1", "par defaut : (EXIT.x + 1, EXIT.y), tourne a droite")
    HelperRules_GetPost($HELPER_POST_PEGGY, 1, 9, $iX, $iY, $iDir)
    _eq($iX & "," & $iY & "," & $iDir, "8,9,-1", "Peggy : (8, EXIT.y), tournee a gauche")
    HelperRules_GetPost($HELPER_POST_NUKE, 1, 9, $iX, $iY, $iDir)
    _eq($iX & "," & $iY & "," & $iDir, "6,1,-1", "Nuke : (6, 1) au fond, tourne a gauche")
    HelperRules_GetPost($HELPER_POST_TIZOC, 1, 9, $iX, $iY, $iDir)
    _eq($iX & "," & $iY & "," & $iDir, "4,9,1", "Tizoc : (4, 9), tourne a droite")
    HelperRules_GetPost($HELPER_POST_DEFAULT, 3, 5, $iX, $iY, $iDir)
    _eq($iX & "," & $iY, "4,5", "le poste par defaut suit la porte")

    ; --- Arrivee -------------------------------------------------------------
    HelperRules_ArrivalStart(1, 9, $iX, $iY)
    _eq($iX & "," & $iY, "-2,-3", "depart : couloir (EXIT.x - 3), 12 cases avant la porte")
    HelperRules_DoorOutside(1, 9, $iX, $iY)
    _eq($iX & "," & $iY, "-1,9", "porte cote couloir : (EXIT.x - 2, EXIT.y)")
    _ok($HELPER_ARRIVAL_DOOR_OPEN_MS < $HELPER_ARRIVAL_HIDDEN_MS, "la porte s'ouvre avant la reapparition")
    _eq($HELPER_ARRIVAL_HIDDEN_MS, 300, "reapparition sur EXIT 300 ms apres la disparition")
    _eq($HELPER_LEAVE_CORRIDOR_CELLS, 8, "sortie : 8 cases de couloir")

    ; --- Points d'Eddy -------------------------------------------------------
    Local $sSpots = ""
    For $i = 0 To $HELPER_EDDY_SPOT_COUNT - 1
        HelperRules_EddySpot($i, 12, 6, 11, $iX, $iY)
        $sSpots &= "(" & $iX & "," & $iY & ")"
    Next
    _eq($sSpots, "(3,9)(4,10)(3,9)(7,8)(5,8)(10,8)(11,9)(5,11)(5,1)", "les 9 points de l'original")

    ; Jamais sa case actuelle, quel que soit le tirage.
    Local $bNeverHere = True
    Local $bAllReached = True
    Local $aSeen[$HELPER_EDDY_SPOT_COUNT]
    For $k = 0 To 99
        Local $iPick = HelperRules_PickEddySpot(3, 9, 12, 6, 11, $k / 100)
        HelperRules_EddySpot($iPick, 12, 6, 11, $iX, $iY)
        If $iX = 3 And $iY = 9 Then $bNeverHere = False
        $aSeen[$iPick] = 1
    Next
    _ok($bNeverHere, "depuis (3, 9) : jamais (3, 9), meme s'il y figure deux fois")
    For $i = 0 To $HELPER_EDDY_SPOT_COUNT - 1
        If $i = 0 Or $i = 2 Then ContinueLoop
        If $aSeen[$i] <> 1 Then $bAllReached = False
    Next
    _ok($bAllReached, "... et tous les autres points restent tirables")
    _eq(HelperRules_PickEddySpot(0, 0, 12, 6, 11, 0), 0, "hors des points : le tirage 0 donne le 1er point")
    _eq(HelperRules_PickEddySpot(0, 0, 12, 6, 11, 0.999), 8, "... le tirage haut le dernier")

    ; --- Delai de balade -----------------------------------------------------
    _eq(HelperRules_EddyWanderMs(0), 4000, "balade : 4 s au tirage bas")
    _eq(HelperRules_EddyWanderMs(0.5), 7500, "... 7,5 s au milieu")
    _ok(HelperRules_EddyWanderMs(0.999) < 11000, "... moins de 11 s au tirage haut")

    ; --- Glissement d'une cible bloquee (Helper.goto) -----------------------
    Local $aRow[13] = [1, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1]
    _eq(HelperRules_SlideToFree(4, $aRow, 12), 2, "case bloquee : glisse a gauche jusqu'a une case libre")
    _eq(HelperRules_SlideToFree(5, $aRow, 12), 5, "case libre : inchangee")
    Local $aLeft[13] = [1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]
    _eq(HelperRules_SlideToFree(2, $aLeft, 12), 3, "bloquee jusqu'au mur : repart vers la droite")
    _eq(HelperRules_SlideToFree(-1, $aLeft, 12), -1, "couloir (hors de la salle) : jamais bloque")
EndFunc
