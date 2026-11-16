#include-once
#include "NavGrid.au3"

; ============================================================================
; Deplacement case a case (US #1160) : port d'Iso.update de l'original
; ----------------------------------------------------------------------------
; Un acteur est pose dans une case (cx, cy) a une position (xr, yr) dans cette
; case ; sa position en cases vaut (cx - 0.5 + xr, cy - 0.5 + yr). Il consomme
; son chemin case par case :
;   - un seul axe a la fois vers la case visee, x d'abord, puis y ;
;   - sur l'axe qui ne bouge pas, il se recentre dans la case a 0.6 x la vitesse :
;     c'est ce qui arrondit les virages ;
;   - la vitesse monte : accelMul part de 0 et gagne accel (0.08) par image ;
;     vitesse = max(minSpeed, speed x multiplicateur x accelMul) ;
;   - il est arrive quand il est dans la derniere case, exactement a sa position
;     dans la case (le point d'arret : a cote d'une table, sur une chaise...).
;
; L'original avance d'un pas par image a 30 images/s ; ici chaque pas est mis a
; l'echelle du delta de frame (k = delta / 33.3 ms), decoupe en sous-pas d'au
; plus une image : a 30 images/s le resultat est celui de l'original.
;
; Registre de movers : un mover est une ligne de $g_aNavMovers, son chemin est
; range a plat apres $NAVM_PATH_BASE. James, les eleves en marche, les
; assistants et le livreur en ont chacun un.
; ============================================================================

Global Const $NAV_MOVER_FPS = 30
Global Const $NAV_MOVER_DEFAULT_ACCEL = 0.08
; Recentrage dans la case : fraction de la vitesse courante (Iso.update).
Global Const $NAV_MOVER_RECENTER_RATIO = 0.6
; Plus long chemin range (cases) : la grille de la classe en fait 52 x 52.
Global Const $NAV_MOVER_MAX_PATH = 240

; Position dans la case : defaut (0.5, 0.5) ou table de James (setInCasePos).
Global Const $NAV_INCASE_MODE_DEFAULT = 0
Global Const $NAV_INCASE_MODE_TEACHER = 1

Global Enum _
        $NAVM_USED = 0, _
        $NAVM_CX, _
        $NAVM_CY, _
        $NAVM_XR, _
        $NAVM_YR, _
        $NAVM_SPEED, _
        $NAVM_MIN_SPEED, _
        $NAVM_ACCEL, _
        $NAVM_ACCEL_MUL, _
        $NAVM_SPEED_MUL, _
        $NAVM_HAS_MOVE, _
        $NAVM_MOVE_X, _
        $NAVM_MOVE_Y, _
        $NAVM_PATH_COUNT, _
        $NAVM_PATH_INDEX, _
        $NAVM_INCASE_MODE, _
        $NAVM_FINAL_XR, _
        $NAVM_FINAL_YR, _
        $NAVM_DIR_X, _
        $NAVM_DIR_Y, _
        $NAVM_CUR_SPEED, _
        $NAVM_ARRIVED, _
        $NAVM_TARGET_X, _
        $NAVM_TARGET_Y, _
        $NAVM_PATH_BASE
Global Const $NAVM_COLS = $NAVM_PATH_BASE + 2 * $NAV_MOVER_MAX_PATH

Global $g_aNavMovers[0][$NAVM_COLS]

; ============================================================================
; Registre
; ============================================================================

; Reserve un mover (pose en (0, 0), sans chemin) et rend son indice.
Func NavMover_Create($fSpeed = 0.2, $fMinSpeed = 0.13, $iInCaseMode = $NAV_INCASE_MODE_DEFAULT)
    Local $iId = -1
    For $i = 0 To UBound($g_aNavMovers) - 1
        If Not $g_aNavMovers[$i][$NAVM_USED] Then
            $iId = $i
            ExitLoop
        EndIf
    Next
    If $iId < 0 Then
        $iId = UBound($g_aNavMovers)
        ReDim $g_aNavMovers[$iId + 1][$NAVM_COLS]
    EndIf
    $g_aNavMovers[$iId][$NAVM_USED] = True
    $g_aNavMovers[$iId][$NAVM_CX] = 0
    $g_aNavMovers[$iId][$NAVM_CY] = 0
    $g_aNavMovers[$iId][$NAVM_XR] = 0.5
    $g_aNavMovers[$iId][$NAVM_YR] = 0.5
    $g_aNavMovers[$iId][$NAVM_SPEED] = $fSpeed
    $g_aNavMovers[$iId][$NAVM_MIN_SPEED] = $fMinSpeed
    $g_aNavMovers[$iId][$NAVM_ACCEL] = $NAV_MOVER_DEFAULT_ACCEL
    $g_aNavMovers[$iId][$NAVM_ACCEL_MUL] = 0
    $g_aNavMovers[$iId][$NAVM_SPEED_MUL] = 1
    $g_aNavMovers[$iId][$NAVM_INCASE_MODE] = $iInCaseMode
    $g_aNavMovers[$iId][$NAVM_FINAL_XR] = -1
    $g_aNavMovers[$iId][$NAVM_FINAL_YR] = -1
    NavMover_ClearPath($iId)
    $g_aNavMovers[$iId][$NAVM_DIR_X] = 0
    $g_aNavMovers[$iId][$NAVM_DIR_Y] = 0
    Return $iId
EndFunc

Func NavMover_Free($iId)
    If Not NavMover_IsValid($iId) Then Return
    $g_aNavMovers[$iId][$NAVM_USED] = False
EndFunc

Func NavMover_FreeAll()
    ReDim $g_aNavMovers[0][$NAVM_COLS]
EndFunc

Func NavMover_IsValid($iId)
    If $iId < 0 Or $iId >= UBound($g_aNavMovers) Then Return False
    Return ($g_aNavMovers[$iId][$NAVM_USED] ? True : False)
EndFunc

Func NavMover_SetSpeed($iId, $fSpeed, $fMinSpeed)
    If Not NavMover_IsValid($iId) Then Return
    $g_aNavMovers[$iId][$NAVM_SPEED] = $fSpeed
    $g_aNavMovers[$iId][$NAVM_MIN_SPEED] = $fMinSpeed
EndFunc

Func NavMover_SetAccel($iId, $fAccel)
    If Not NavMover_IsValid($iId) Then Return
    $g_aNavMovers[$iId][$NAVM_ACCEL] = $fAccel
EndFunc

; Multiplicateur du trajet en cours (le speedMul de goto).
Func NavMover_SetSpeedMul($iId, $fMul)
    If Not NavMover_IsValid($iId) Then Return
    $g_aNavMovers[$iId][$NAVM_SPEED_MUL] = $fMul
EndFunc

; Position dans la case d'arrivee imposee (ex. le siege d'un eleve, (0.5,
; 0.95)) ; -1 la retire. Elle vaut des que l'acteur est dans sa derniere case.
Func NavMover_SetFinalInCase($iId, $fXr, $fYr)
    If Not NavMover_IsValid($iId) Then Return
    $g_aNavMovers[$iId][$NAVM_FINAL_XR] = $fXr
    $g_aNavMovers[$iId][$NAVM_FINAL_YR] = $fYr
EndFunc

; ============================================================================
; Placement et chemin
; ============================================================================

; Pose le mover a une position en cases (sans chemin, sans elan).
Func NavMover_Place($iId, $fX, $fY)
    If Not NavMover_IsValid($iId) Then Return
    Local $iCx = NavGrid_CellOf($fX)
    Local $iCy = NavGrid_CellOf($fY)
    $g_aNavMovers[$iId][$NAVM_CX] = $iCx
    $g_aNavMovers[$iId][$NAVM_CY] = $iCy
    $g_aNavMovers[$iId][$NAVM_XR] = $fX - $iCx + 0.5
    $g_aNavMovers[$iId][$NAVM_YR] = $fY - $iCy + 0.5
    NavMover_ClearPath($iId)
    $g_aNavMovers[$iId][$NAVM_ACCEL_MUL] = 0
EndFunc

; Pose le mover dans une case, a sa position dans la case (setPos, et le
; placement direct de goto quand le chemin est vide ou le turbo actif).
Func NavMover_PlaceCell($iId, $iCx, $iCy)
    If Not NavMover_IsValid($iId) Then Return
    $g_aNavMovers[$iId][$NAVM_CX] = Int($iCx)
    $g_aNavMovers[$iId][$NAVM_CY] = Int($iCy)
    NavMover_ClearPath($iId)
    $g_aNavMovers[$iId][$NAVM_TARGET_X] = Int($iCx)
    $g_aNavMovers[$iId][$NAVM_TARGET_Y] = Int($iCy)
    Local $fXr = 0.5, $fYr = 0.5
    NavMover_GetInCase($iId, Int($iCx), Int($iCy), $fXr, $fYr)
    $g_aNavMovers[$iId][$NAVM_XR] = $fXr
    $g_aNavMovers[$iId][$NAVM_YR] = $fYr
    $g_aNavMovers[$iId][$NAVM_ACCEL_MUL] = 0
EndFunc

Func NavMover_ClearPath($iId)
    $g_aNavMovers[$iId][$NAVM_HAS_MOVE] = False
    $g_aNavMovers[$iId][$NAVM_PATH_COUNT] = 0
    $g_aNavMovers[$iId][$NAVM_PATH_INDEX] = 0
    $g_aNavMovers[$iId][$NAVM_CUR_SPEED] = 0
    $g_aNavMovers[$iId][$NAVM_ARRIVED] = False
    $g_aNavMovers[$iId][$NAVM_TARGET_X] = $g_aNavMovers[$iId][$NAVM_CX]
    $g_aNavMovers[$iId][$NAVM_TARGET_Y] = $g_aNavMovers[$iId][$NAVM_CY]
EndFunc

; Arrete l'acteur ou il est (cancelPath).
Func NavMover_Cancel($iId)
    If Not NavMover_IsValid($iId) Then Return
    NavMover_ClearPath($iId)
EndFunc

; Suit un chemin de cases ([n][2], case de depart comprise, comme le rend
; NavGrid_FindPath) au multiplicateur $fMul. L'elan en cours est garde : un
; acteur recible en marche ne repart pas de zero (followPath).
Func NavMover_FollowPath($iId, ByRef $aPath, $iCount, $fMul = 1.0)
    If Not NavMover_IsValid($iId) Then Return
    If $iCount > $NAV_MOVER_MAX_PATH Then $iCount = $NAV_MOVER_MAX_PATH
    $g_aNavMovers[$iId][$NAVM_HAS_MOVE] = False
    $g_aNavMovers[$iId][$NAVM_ARRIVED] = False
    For $i = 0 To $iCount - 1
        $g_aNavMovers[$iId][$NAVM_PATH_BASE + 2 * $i] = $aPath[$i][0]
        $g_aNavMovers[$iId][$NAVM_PATH_BASE + 2 * $i + 1] = $aPath[$i][1]
    Next
    $g_aNavMovers[$iId][$NAVM_PATH_COUNT] = $iCount
    $g_aNavMovers[$iId][$NAVM_PATH_INDEX] = 0
    $g_aNavMovers[$iId][$NAVM_SPEED_MUL] = $fMul
    If $iCount > 0 Then
        $g_aNavMovers[$iId][$NAVM_TARGET_X] = $aPath[$iCount - 1][0]
        $g_aNavMovers[$iId][$NAVM_TARGET_Y] = $aPath[$iCount - 1][1]
    EndIf
EndFunc

; Vrai tant que l'acteur a une case a atteindre.
Func NavMover_IsMoving($iId)
    If Not NavMover_IsValid($iId) Then Return False
    If $g_aNavMovers[$iId][$NAVM_HAS_MOVE] Then Return True
    Return ($g_aNavMovers[$iId][$NAVM_PATH_INDEX] < $g_aNavMovers[$iId][$NAVM_PATH_COUNT])
EndFunc

; Position en cases (Iso.isoToScreen : cx - 0.5 + xr).
Func NavMover_GetPos($iId, ByRef $fX, ByRef $fY)
    If Not NavMover_IsValid($iId) Then Return False
    $fX = $g_aNavMovers[$iId][$NAVM_CX] - 0.5 + $g_aNavMovers[$iId][$NAVM_XR]
    $fY = $g_aNavMovers[$iId][$NAVM_CY] - 0.5 + $g_aNavMovers[$iId][$NAVM_YR]
    Return True
EndFunc

Func NavMover_GetCell($iId, ByRef $iX, ByRef $iY)
    If Not NavMover_IsValid($iId) Then Return False
    $iX = $g_aNavMovers[$iId][$NAVM_CX]
    $iY = $g_aNavMovers[$iId][$NAVM_CY]
    Return True
EndFunc

; Case visee par le dernier chemin (celle de la pose directe sinon).
Func NavMover_GetTarget($iId, ByRef $iX, ByRef $iY)
    If Not NavMover_IsValid($iId) Then Return False
    $iX = $g_aNavMovers[$iId][$NAVM_TARGET_X]
    $iY = $g_aNavMovers[$iId][$NAVM_TARGET_Y]
    Return True
EndFunc

; Direction du dernier pas (move - case courante), comme updateDir(dx, dy).
Func NavMover_GetDir($iId, ByRef $iDx, ByRef $iDy)
    If Not NavMover_IsValid($iId) Then Return False
    $iDx = $g_aNavMovers[$iId][$NAVM_DIR_X]
    $iDy = $g_aNavMovers[$iId][$NAVM_DIR_Y]
    Return True
EndFunc

; Vitesse de la derniere image, en cases par image (0 a l'arret) :
; getScreenSpeed de l'original.
Func NavMover_GetCurrentSpeed($iId)
    If Not NavMover_IsValid($iId) Then Return 0
    Return $g_aNavMovers[$iId][$NAVM_CUR_SPEED]
EndFunc

; Position dans la case pour la case (cx, cy).
Func NavMover_GetInCase($iId, $iCx, $iCy, ByRef $fXr, ByRef $fYr)
    $fXr = $NAV_INCASE_DEFAULT
    $fYr = $NAV_INCASE_DEFAULT
    If $g_aNavMovers[$iId][$NAVM_FINAL_XR] >= 0 _
            And $g_aNavMovers[$iId][$NAVM_PATH_INDEX] >= $g_aNavMovers[$iId][$NAVM_PATH_COUNT] _
            And $iCx = $g_aNavMovers[$iId][$NAVM_TARGET_X] And $iCy = $g_aNavMovers[$iId][$NAVM_TARGET_Y] Then
        $fXr = $g_aNavMovers[$iId][$NAVM_FINAL_XR]
        $fYr = $g_aNavMovers[$iId][$NAVM_FINAL_YR]
        Return
    EndIf
    If $g_aNavMovers[$iId][$NAVM_INCASE_MODE] = $NAV_INCASE_MODE_TEACHER Then
        NavGrid_GetTeacherInCase($iCx, $iCy, $fXr, $fYr)
    EndIf
EndFunc

; ============================================================================
; Pas
; ============================================================================

; Avance le mover de $fDeltaMs. Rend True si l'acteur est arrive pendant ce pas
; (onArrive de l'original).
Func NavMover_Update($iId, $fDeltaMs)
    If Not NavMover_IsValid($iId) Then Return False
    Local $fFrames = $fDeltaMs * $NAV_MOVER_FPS / 1000
    If $fFrames <= 0 Then Return False
    Local $iSub = Ceiling($fFrames)
    If $iSub < 1 Then $iSub = 1
    Local $fK = $fFrames / $iSub
    Local $bArrived = False
    For $s = 1 To $iSub
        If NavMover_Tick($iId, $fK) Then $bArrived = True
    Next
    Return $bArrived
EndFunc

; Une image (ou une fraction $fK d'image) d'Iso.update.
Func NavMover_Tick($iId, $fK)
    Local $iCx = $g_aNavMovers[$iId][$NAVM_CX]
    Local $iCy = $g_aNavMovers[$iId][$NAVM_CY]
    Local $fXr = $g_aNavMovers[$iId][$NAVM_XR]
    Local $fYr = $g_aNavMovers[$iId][$NAVM_YR]
    Local $bHasMove = $g_aNavMovers[$iId][$NAVM_HAS_MOVE]
    Local $iMx = $g_aNavMovers[$iId][$NAVM_MOVE_X]
    Local $iMy = $g_aNavMovers[$iId][$NAVM_MOVE_Y]
    Local $iIdx = $g_aNavMovers[$iId][$NAVM_PATH_INDEX]
    Local $iCount = $g_aNavMovers[$iId][$NAVM_PATH_COUNT]

    ; debut de chemin
    If Not $bHasMove And $iIdx < $iCount Then
        $iMx = $g_aNavMovers[$iId][$NAVM_PATH_BASE + 2 * $iIdx]
        $iMy = $g_aNavMovers[$iId][$NAVM_PATH_BASE + 2 * $iIdx + 1]
        $iIdx += 1
        $bHasMove = True
    EndIf

    ; montee en vitesse
    Local $fAccelMul = $g_aNavMovers[$iId][$NAVM_ACCEL_MUL]
    If $bHasMove And $fAccelMul < 1 Then
        $fAccelMul += $g_aNavMovers[$iId][$NAVM_ACCEL] * $fK
        If $fAccelMul > 1 Then $fAccelMul = 1
    EndIf
    If Not $bHasMove Then $fAccelMul = 0

    Local $fSpd = $g_aNavMovers[$iId][$NAVM_SPEED] * $g_aNavMovers[$iId][$NAVM_SPEED_MUL] * $fAccelMul
    If $fSpd < $g_aNavMovers[$iId][$NAVM_MIN_SPEED] Then $fSpd = $g_aNavMovers[$iId][$NAVM_MIN_SPEED]
    Local $fStep = $fSpd * $fK

    ; deplacement vers la case cible, un axe a la fois
    If $bHasMove Then
        If $iCx = $iMx And $iCy = $iMy And $iIdx < $iCount Then
            $iMx = $g_aNavMovers[$iId][$NAVM_PATH_BASE + 2 * $iIdx]
            $iMy = $g_aNavMovers[$iId][$NAVM_PATH_BASE + 2 * $iIdx + 1]
            $iIdx += 1
        EndIf
        If $iCx > $iMx Then
            $fXr -= $fStep
        ElseIf $iCx < $iMx Then
            $fXr += $fStep
        ElseIf $iCy > $iMy Then
            $fYr -= $fStep
        ElseIf $iCy < $iMy Then
            $fYr += $fStep
        EndIf
        $g_aNavMovers[$iId][$NAVM_DIR_X] = $iMx - $iCx
        $g_aNavMovers[$iId][$NAVM_DIR_Y] = $iMy - $iCy
    EndIf

    ; recalage dans la case
    $g_aNavMovers[$iId][$NAVM_PATH_INDEX] = $iIdx
    Local $fCaseXr = 0.5, $fCaseYr = 0.5
    NavMover_GetInCase($iId, $iCx, $iCy, $fCaseXr, $fCaseYr)
    Local $fRecal = $fSpd * $NAV_MOVER_RECENTER_RATIO * $fK
    If Not $bHasMove Or $iCx = $iMx Then
        If $fXr < $fCaseXr Then $fXr += $fRecal
        If $fXr > $fCaseXr Then $fXr -= $fRecal
        If Abs($fCaseXr - $fXr) <= $fRecal Then $fXr = $fCaseXr
    EndIf
    If Not $bHasMove Or $iCy = $iMy Then
        If $fYr < $fCaseYr Then $fYr += $fRecal
        If $fYr > $fCaseYr Then $fYr -= $fRecal
        If Abs($fCaseYr - $fYr) <= $fRecal Then $fYr = $fCaseYr
    EndIf

    ; case atteinte !
    Local $bArrived = False
    If $bHasMove And $iCx = $iMx And $iCy = $iMy And $fXr = $fCaseXr And $fYr = $fCaseYr Then
        $bHasMove = False
        $bArrived = True
    EndIf

    ; mouvement effectif
    While $fXr >= 1
        $fXr -= 1
        $iCx += 1
    WEnd
    While $fXr < 0
        $fXr += 1
        $iCx -= 1
    WEnd
    While $fYr >= 1
        $fYr -= 1
        $iCy += 1
    WEnd
    While $fYr < 0
        $fYr += 1
        $iCy -= 1
    WEnd

    $g_aNavMovers[$iId][$NAVM_CX] = $iCx
    $g_aNavMovers[$iId][$NAVM_CY] = $iCy
    $g_aNavMovers[$iId][$NAVM_XR] = $fXr
    $g_aNavMovers[$iId][$NAVM_YR] = $fYr
    $g_aNavMovers[$iId][$NAVM_HAS_MOVE] = $bHasMove
    $g_aNavMovers[$iId][$NAVM_MOVE_X] = $iMx
    $g_aNavMovers[$iId][$NAVM_MOVE_Y] = $iMy
    $g_aNavMovers[$iId][$NAVM_ACCEL_MUL] = $fAccelMul
    $g_aNavMovers[$iId][$NAVM_CUR_SPEED] = ($bHasMove Or $bArrived) ? $fSpd : 0
    If $bArrived Then $g_aNavMovers[$iId][$NAVM_ARRIVED] = True
    Return $bArrived
EndFunc
