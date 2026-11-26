#include-once

; ============================================================================
; Regles de la camera des scenes (issue #1502)
; ----------------------------------------------------------------------------
; La camera de l'original n'a qu'un etat : Manager.scroll {cx, cy}, en cases.
; setScroll le pose (tw.terminate d'abord), tweenScroll le fait glisser en TEase
; (2000 ms par defaut, setScroll direct en cm.turbo), centerScroll vise le
; centre de la piece (Manager.hx l. 3700-3743). Aucune borne, aucun lissage :
; au repos la camera est fixe.
;
; updateScroll recale (cx + 1, cy - 2), puis Iso.isoToScreenStatic(-cx, -cy)
; avec ses Std.int : un ecart de scroll (dx, dy) deplace donc la camera de
; ((dx - dy) x 14, (dx + dy) x 7) px monde, a la troncature pres. Le buffer de
; l'original (340 x 175, agrandi x 2) a l'echelle du jeu, la camera du jeu se
; decale du meme nombre de pixels monde a partir de son cadrage centre.
;
; Module pur, sans etat global : l'etat du travelling est un tableau passe par
; reference (CameraScroll.au3 tient celui du jeu).
; ============================================================================

; Pieces de l'original (Const.RWID / RHEI selon curPlace).
Global Const $CAMR_PLACE_NONE = -1
Global Const $CAMR_PLACE_CLASS = 0
Global Const $CAMR_PLACE_HQ = 1
Global Const $CAMR_PLACE_HOME = 2

Global Const $CAMR_CLASS_RWID = 12
Global Const $CAMR_CLASS_RHEI = 12
Global Const $CAMR_HQ_RWID = 7
Global Const $CAMR_HQ_RHEI = 11
Global Const $CAMR_HOME_RWID = 8
Global Const $CAMR_HOME_RHEI = 9

; Iso.CENTER_X / CENTER_Y de l'original.
Global Const $CAMR_ISO_CENTER_X = 185
Global Const $CAMR_ISO_CENTER_Y = 30

; Duree par defaut de tweenScroll.
Global Const $CAMR_TWEEN_DEFAULT_MS = 2000

; Arrivee hors classe : centerScroll(2500) (Manager.hx l. 1248, 1269).
Global Const $CAMR_ARRIVAL_TRAVEL_MS = 2500

; Arrivee en classe (Manager.hx l. 1139-1180, Const.EXIT = (1, 9)) :
;   tweenScroll(RWID * 0.7, scroll.cy, 1500) : la rue, au passage du scooter ;
;   tweenScroll(EXIT.x, EXIT.y - 3, 2000) : la porte ;
;   400 >> centerScroll(1000) : retour au centre une fois James entre.
Global Const $CAMR_CLASS_EXIT_X = 1
Global Const $CAMR_CLASS_EXIT_Y = 9
Global Const $CAMR_CLASS_SCOOTER_MS = 1500
Global Const $CAMR_CLASS_DOOR_MS = 2000
Global Const $CAMR_CLASS_CENTER_MS = 1000

; Courbes de Tweenie (getInterpolateFunction).
Global Const $CAMR_CURVE_EASE = 1
Global Const $CAMR_CURVE_EASE_OUT = 3

; Etat d'un travelling (tableau de $CAMR_TW_COUNT cases).
Global Const $CAMR_TW_CX = 0
Global Const $CAMR_TW_CY = 1
Global Const $CAMR_TW_FROM_CX = 2
Global Const $CAMR_TW_FROM_CY = 3
Global Const $CAMR_TW_TO_CX = 4
Global Const $CAMR_TW_TO_CY = 5
Global Const $CAMR_TW_ELAPSED_MS = 6
Global Const $CAMR_TW_DURATION_MS = 7   ; 0 = a l'arret
Global Const $CAMR_TW_CURVE = 8
Global Const $CAMR_TW_COUNT = 9

; --- Scroll et pixels --------------------------------------------------------

; Position du decor pour un scroll (cx, cy) : Manager.updateScroll, recalage
; (cx + 1, cy - 2) puis Iso.isoToScreenStatic(-cx, -cy) avec ses Std.int.
; Int() tronque vers zero, comme Std.int.
Func CameraRules_ScrollToScreen($fCx, $fCy, ByRef $iX, ByRef $iY)
    Local $fRx = -($fCx + 1)
    Local $fRy = -($fCy - 2)
    $iX = Int($CAMR_ISO_CENTER_X + $fRx * 14 - $fRy * 14)
    $iY = Int($CAMR_ISO_CENTER_Y + $fRx * 7 + $fRy * 7)
EndFunc

; centerScroll : RWID x 0.4 - 1, RHEI x 0.4 - 1 en salle des profs et a la
; maison, RWID x 0.4, RHEI x 0.4 en classe. Rend False hors de ces pieces.
Func CameraRules_CenterScroll($iPlace, ByRef $fCx, ByRef $fCy)
    Switch $iPlace
        Case $CAMR_PLACE_CLASS
            $fCx = $CAMR_CLASS_RWID * 0.4
            $fCy = $CAMR_CLASS_RHEI * 0.4
        Case $CAMR_PLACE_HQ
            $fCx = $CAMR_HQ_RWID * 0.4 - 1
            $fCy = $CAMR_HQ_RHEI * 0.4 - 1
        Case $CAMR_PLACE_HOME
            $fCx = $CAMR_HOME_RWID * 0.4 - 1
            $fCy = $CAMR_HOME_RHEI * 0.4 - 1
        Case Else
            $fCx = 0
            $fCy = 0
            Return False
    EndSwitch
    Return True
EndFunc

; Decalage de la camera (pixels monde) entre le scroll centre de la piece et
; le scroll (cx, cy). Le decor recule de ce que la camera avance : on renvoie
; l'oppose du decalage du decor. Hors piece connue : aucun decalage.
Func CameraRules_ScrollOffset($iPlace, $fCx, $fCy, ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    Local $fCenterCx = 0, $fCenterCy = 0
    If Not CameraRules_CenterScroll($iPlace, $fCenterCx, $fCenterCy) Then Return
    Local $iCenterX = 0, $iCenterY = 0, $iX = 0, $iY = 0
    CameraRules_ScrollToScreen($fCenterCx, $fCenterCy, $iCenterX, $iCenterY)
    CameraRules_ScrollToScreen($fCx, $fCy, $iX, $iY)
    $iDx = $iCenterX - $iX
    $iDy = $iCenterY - $iY
EndFunc

; Scroll d'entree dans la piece, d'ou part la camera :
;   classe : setScroll(RWID * 0.5, RHEI * 0.5 - 3) (l. 1929), puis
;            setScroll(scroll.cx + 1, scroll.cy) a la fin de l'init (l. 2609) ;
;   salle des profs : setScroll(scroll.cx, scroll.cy - 2) (l. 1247), sur le
;            scroll de depart (0, 0) : le centerScroll(0) de la l. 1920 n'a pas
;            encore avance quand setScroll lit scroll.cx / scroll.cy ;
;   maison (et arret maladie) : setScroll(0, 3) (l. 1268).
Func CameraRules_ArrivalScroll($iPlace, ByRef $fCx, ByRef $fCy)
    Switch $iPlace
        Case $CAMR_PLACE_CLASS
            $fCx = $CAMR_CLASS_RWID * 0.5 + 1
            $fCy = $CAMR_CLASS_RHEI * 0.5 - 3
        Case $CAMR_PLACE_HQ
            $fCx = 0
            $fCy = -2
        Case $CAMR_PLACE_HOME
            $fCx = 0
            $fCy = 3
        Case Else
            $fCx = 0
            $fCy = 0
            Return False
    EndSwitch
    Return True
EndFunc

; Scroll du passage du scooter : tweenScroll(RWID * 0.7, scroll.cy, 1500), le
; cy courant etant celui de l'entree.
Func CameraRules_ClassScooterScroll(ByRef $fCx, ByRef $fCy)
    Local $fStartCx = 0
    CameraRules_ArrivalScroll($CAMR_PLACE_CLASS, $fStartCx, $fCy)
    $fCx = $CAMR_CLASS_RWID * 0.7
EndFunc

; Scroll de la porte : tweenScroll(EXIT.x, EXIT.y - 3, 2000).
Func CameraRules_ClassDoorScroll(ByRef $fCx, ByRef $fCy)
    $fCx = $CAMR_CLASS_EXIT_X
    $fCy = $CAMR_CLASS_EXIT_Y - 3
EndFunc

; --- Courbes -----------------------------------------------------------------

; Courbes de Tweenie : TEase = bezier(0, 0, 1, 1), TEaseOut = bezier(0, 0.5, 1, 1).
Func CameraRules_Ease($iCurve, $fT)
    If $fT <= 0 Then Return 0.0
    If $fT >= 1 Then Return 1.0
    Local $fP1 = 0.0
    If $iCurve = $CAMR_CURVE_EASE_OUT Then $fP1 = 0.5
    Local $fU = 1 - $fT
    Return 3 * $fT * $fU * $fU * $fP1 + 3 * $fT * $fT * $fU + $fT * $fT * $fT
EndFunc

; --- Travelling --------------------------------------------------------------

; Etat neuf : scroll (0, 0), a l'arret.
Func CameraRules_NewTween()
    Local $aTw[$CAMR_TW_COUNT]
    For $i = 0 To $CAMR_TW_COUNT - 1
        $aTw[$i] = 0
    Next
    $aTw[$CAMR_TW_CURVE] = $CAMR_CURVE_EASE
    Return $aTw
EndFunc

Func CameraRules_TweenIsRunning(ByRef $aTw)
    Return ($aTw[$CAMR_TW_DURATION_MS] > 0)
EndFunc

; setScroll : le travelling en cours est arrete, le scroll pose.
Func CameraRules_TweenSet(ByRef $aTw, $fCx, $fCy)
    $aTw[$CAMR_TW_CX] = $fCx
    $aTw[$CAMR_TW_CY] = $fCy
    $aTw[$CAMR_TW_FROM_CX] = $fCx
    $aTw[$CAMR_TW_FROM_CY] = $fCy
    $aTw[$CAMR_TW_TO_CX] = $fCx
    $aTw[$CAMR_TW_TO_CY] = $fCy
    $aTw[$CAMR_TW_ELAPSED_MS] = 0
    $aTw[$CAMR_TW_DURATION_MS] = 0
EndFunc

; tweenScroll : le travelling part du scroll courant. Comme Tweenie.create, un
; TEase pose sur un tween TEase / TEaseOut encore en cours devient un TEaseOut
; (le glissement repris en route ne repart pas de zero). Duree nulle : pose.
Func CameraRules_TweenTo(ByRef $aTw, $fCx, $fCy, $iDurationMs)
    If $iDurationMs <= 0 Then
        CameraRules_TweenSet($aTw, $fCx, $fCy)
        Return
    EndIf
    Local $iCurve = $CAMR_CURVE_EASE
    If CameraRules_TweenIsRunning($aTw) Then $iCurve = $CAMR_CURVE_EASE_OUT
    $aTw[$CAMR_TW_FROM_CX] = $aTw[$CAMR_TW_CX]
    $aTw[$CAMR_TW_FROM_CY] = $aTw[$CAMR_TW_CY]
    $aTw[$CAMR_TW_TO_CX] = $fCx
    $aTw[$CAMR_TW_TO_CY] = $fCy
    $aTw[$CAMR_TW_ELAPSED_MS] = 0
    $aTw[$CAMR_TW_DURATION_MS] = $iDurationMs
    $aTw[$CAMR_TW_CURVE] = $iCurve
EndFunc

; tw.terminate : le travelling saute a sa fin.
Func CameraRules_TweenFinish(ByRef $aTw)
    If Not CameraRules_TweenIsRunning($aTw) Then Return
    CameraRules_TweenSet($aTw, $aTw[$CAMR_TW_TO_CX], $aTw[$CAMR_TW_TO_CY])
EndFunc

; Avance le travelling de $fDeltaMs. Rend True s'il courait.
Func CameraRules_TweenStep(ByRef $aTw, $fDeltaMs)
    If Not CameraRules_TweenIsRunning($aTw) Then Return False
    If $fDeltaMs > 0 Then $aTw[$CAMR_TW_ELAPSED_MS] += $fDeltaMs
    Local $fT = $aTw[$CAMR_TW_ELAPSED_MS] / $aTw[$CAMR_TW_DURATION_MS]
    If $fT >= 1 Then
        CameraRules_TweenFinish($aTw)
        Return True
    EndIf
    Local $fEase = CameraRules_Ease($aTw[$CAMR_TW_CURVE], $fT)
    $aTw[$CAMR_TW_CX] = $aTw[$CAMR_TW_FROM_CX] + ($aTw[$CAMR_TW_TO_CX] - $aTw[$CAMR_TW_FROM_CX]) * $fEase
    $aTw[$CAMR_TW_CY] = $aTw[$CAMR_TW_FROM_CY] + ($aTw[$CAMR_TW_TO_CY] - $aTw[$CAMR_TW_FROM_CY]) * $fEase
    Return True
EndFunc

; --- Tremblement -------------------------------------------------------------

; Le TShakeBoth de l'original est tire a chaque image du SWF (30 i/s) : l'ecart
; reste le meme pendant une image. Rend l'indice de l'image Flash a $fElapsedMs.
Global Const $CAMR_SHAKE_FPS = 30

Func CameraRules_ShakeSampleIndex($fElapsedMs)
    If $fElapsedMs <= 0 Then Return 0
    Return Int($fElapsedMs * $CAMR_SHAKE_FPS / 1000)
EndFunc

; Instant (ms) ou commence l'image Flash $iSample.
Func CameraRules_ShakeSampleMs($iSample)
    Return $iSample * 1000 / $CAMR_SHAKE_FPS
EndFunc
