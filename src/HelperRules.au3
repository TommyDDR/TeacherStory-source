#include-once

; Deplacements des assistants de cours (US #1164) : regles de l'original
; (iso/Helper.hx, iso/h/*.hx, Manager.hx).
;
; POURQUOI UN MODULE A PART : ces regles ne lisent aucun etat de jeu ; elles se
; testent seules (tests/test_helper_rules.au3). Le pilote est
; CourseAssistantVisual.au3.
;
; Arrivee (Helper.arrival) : depart du couloir en (EXIT.x - 3, EXIT.y - 12),
; marche jusqu'a la porte, porte (ouverte apres 100 ms, 300 ms), reapparition
; sur EXIT, porte refermee 300 ms plus tard, puis le poste et son orientation.
; Sortie (Helper.leave) : EXIT, porte (300 ms), reapparition dans le couloir,
; descente du couloir de 8 cases, disparition.
; Postes (defaultPos) : (EXIT.x + 1, EXIT.y) par defaut ; Peggy (8, EXIT.y),
; Nuke (6, 1), Tizoc (4, 9).
; Eddy : une fois la partie lancee, toutes les 4 a 11 s, il va a l'un de 9
; points fixes, jamais sa case actuelle.

; Genres de postes (la table des assistants du jeu s'y ramene).
Global Enum _
        $HELPER_POST_DEFAULT = 0, _
        $HELPER_POST_PEGGY, _
        $HELPER_POST_NUKE, _
        $HELPER_POST_TIZOC

; Orientation d'arrivee au poste (updateDir(dir, 0)) : 1 = vers x croissant.
Global Const $HELPER_DIR_RIGHT = 1
Global Const $HELPER_DIR_LEFT = -1

; Arrivee : le couloir commence en (EXIT.x - 3, EXIT.y - 12) ; la porte, cote
; couloir, est en (EXIT.x - 2, EXIT.y).
Global Const $HELPER_ARRIVAL_CORRIDOR_DX = -3
Global Const $HELPER_ARRIVAL_CORRIDOR_DY = -12
Global Const $HELPER_DOOR_OUTSIDE_DX = -2
Global Const $HELPER_ARRIVAL_DOOR_OPEN_MS = 100
Global Const $HELPER_ARRIVAL_HIDDEN_MS = 300
Global Const $HELPER_ARRIVAL_APPEAR_WAIT_MS = 100
Global Const $HELPER_ARRIVAL_DOOR_CLOSE_MS = 300
; Sortie : 300 ms a la porte, 300 ms dans le couloir, 8 cases de couloir.
Global Const $HELPER_LEAVE_DOOR_MS = 300
Global Const $HELPER_LEAVE_CORRIDOR_WAIT_MS = 300
Global Const $HELPER_LEAVE_CORRIDOR_CELLS = 8

; Vitesses (Helper : speed 0.15, minSpeed 0.13 x 0.5 ; Dog et Eddy : speed x 0.5).
Global Const $HELPER_SLOW_SPEED_MUL = 0.5
; L_SupervisorChoice : Dwayne rejoint le siege surveille a x 0.6.
Global Const $HELPER_SUPERVISOR_MUL = 0.6
; Eddy : balade toutes les 30 x rnd(4, 11) images.
Global Const $HELPER_EDDY_WANDER_MIN_S = 4
Global Const $HELPER_EDDY_WANDER_MAX_S = 11
Global Const $HELPER_EDDY_SPOT_COUNT = 9
; Supervisor : surligne les sieges surveilles toutes les 30 images, a l'arret.
Global Const $HELPER_SUPERVISOR_HIGHLIGHT_MS = 1000

; Poste d'un assistant (defaultPos) et son orientation d'arrivee.
Func HelperRules_GetPost($iPostKind, $iExitX, $iExitY, ByRef $iX, ByRef $iY, ByRef $iDir)
    $iDir = $HELPER_DIR_RIGHT
    Switch $iPostKind
        Case $HELPER_POST_PEGGY
            $iX = 8
            $iY = $iExitY
            $iDir = $HELPER_DIR_LEFT
        Case $HELPER_POST_NUKE
            $iX = 6
            $iY = 1
            $iDir = $HELPER_DIR_LEFT
        Case $HELPER_POST_TIZOC
            $iX = 4
            $iY = 9
        Case Else
            $iX = $iExitX + 1
            $iY = $iExitY
    EndSwitch
EndFunc

; Case de depart de l'arrivee, dans le couloir.
Func HelperRules_ArrivalStart($iExitX, $iExitY, ByRef $iX, ByRef $iY)
    $iX = $iExitX + $HELPER_ARRIVAL_CORRIDOR_DX
    $iY = $iExitY + $HELPER_ARRIVAL_CORRIDOR_DY
EndFunc

; Case de la porte cote couloir (fin de la marche d'arrivee, reapparition a la
; sortie).
Func HelperRules_DoorOutside($iExitX, $iExitY, ByRef $iX, ByRef $iY)
    $iX = $iExitX + $HELPER_DOOR_OUTSIDE_DX
    $iY = $iExitY
EndFunc

; Les 9 points de balade d'Eddy (iso/h/Eddy.hx), dans l'ordre de l'original.
Func HelperRules_EddySpot($iIndex, $iRwid, $iBoardX, $iBoardY, ByRef $iX, ByRef $iY)
    Switch $iIndex
        Case 0
            $iX = 3
            $iY = 9
        Case 1
            $iX = 4
            $iY = 10
        Case 2
            $iX = 3
            $iY = 9
        Case 3
            $iX = 7
            $iY = 8
        Case 4
            $iX = 5
            $iY = 8
        Case 5
            $iX = $iRwid - 2
            $iY = 8
        Case 6
            $iX = $iRwid - 1
            $iY = 9
        Case 7
            $iX = $iBoardX - 1
            $iY = $iBoardY
        Case Else
            $iX = 5
            $iY = 1
    EndSwitch
EndFunc

; Prochain point d'Eddy : un tirage parmi les 9 points qui ne sont pas sa case
; actuelle (l'original retire tant qu'il tombe dessus : meme loi). $fRandom
; dans [0, 1[. Rend l'indice du point.
Func HelperRules_PickEddySpot($iCx, $iCy, $iRwid, $iBoardX, $iBoardY, $fRandom)
    Local $aCandidates[$HELPER_EDDY_SPOT_COUNT]
    Local $iCount = 0
    Local $iX = 0, $iY = 0
    For $i = 0 To $HELPER_EDDY_SPOT_COUNT - 1
        HelperRules_EddySpot($i, $iRwid, $iBoardX, $iBoardY, $iX, $iY)
        If $iX = $iCx And $iY = $iCy Then ContinueLoop
        $aCandidates[$iCount] = $i
        $iCount += 1
    Next
    If $iCount = 0 Then Return 0
    Local $iPick = Int($fRandom * $iCount)
    If $iPick >= $iCount Then $iPick = $iCount - 1
    Return $aCandidates[$iPick]
EndFunc

; Delai de balade d'Eddy, en ms, pour un tirage $fRandom dans [0, 1[.
Func HelperRules_EddyWanderMs($fRandom)
    Return ($HELPER_EDDY_WANDER_MIN_S + $fRandom * ($HELPER_EDDY_WANDER_MAX_S - $HELPER_EDDY_WANDER_MIN_S)) * 1000
EndFunc

; Helper.goto : une case bloquee glisse en x, d'abord vers la gauche jusqu'au
; bord, puis vers la droite. $aBlocked : 1 par colonne bloquee de la rangee
; (indices 0..$iRwid) ; hors de ces colonnes (couloir), rien ne bloque. Rend la
; colonne retenue.
Func HelperRules_SlideToFree($iX, ByRef $aBlocked, $iRwid)
    While $iX > 0 And HelperRules_IsBlockedAt($aBlocked, $iX)
        $iX -= 1
    WEnd
    While $iX < $iRwid And HelperRules_IsBlockedAt($aBlocked, $iX)
        $iX += 1
    WEnd
    Return $iX
EndFunc

Func HelperRules_IsBlockedAt(ByRef $aBlocked, $iX)
    If $iX < 0 Or $iX >= UBound($aBlocked) Then Return False
    Return ($aBlocked[$iX] ? True : False)
EndFunc
