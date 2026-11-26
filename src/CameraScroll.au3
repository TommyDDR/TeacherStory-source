#include-once
#include "CameraRules.au3"

; ============================================================================
; Scroll de la camera des scenes (issue #1502)
; ----------------------------------------------------------------------------
; Le Manager.scroll de l'original, tenu en cases et converti par CameraRules en
; un decalage (pixels monde) depuis le cadrage centre de la scene, que
; Camera_Update ajoute a sa cible :
;   - CameraScroll_Set = setScroll, CameraScroll_Tween = tweenScroll,
;     CameraScroll_Center = centerScroll ;
;   - a l'entree dans une scene, le scroll part de celui de l'original : la
;     salle des profs et la maison (arret maladie compris) recentrent la camera
;     en 2500 ms ; la classe est recentree, sa cinematique d'arrivee pose
;     elle-meme ses travellings ;
;   - animations coupees (US #1075) : pose directe, comme le cm.turbo.
; Le travelling attend, comme le voile d'arrivee, derriere un ecran qui masque
; la zone de jeu.
; ============================================================================

Global $g_aCameraScroll[$CAMR_TW_COUNT] = [0, 0, 0, 0, 0, 0, 0, 0, $CAMR_CURVE_EASE]

; Piece de l'original correspondant a la scene active.
Func CameraScroll_GetPlace()
    If Scene_IsSchool() Then Return $CAMR_PLACE_CLASS
    If Scene_IsStaffRoom() Then Return $CAMR_PLACE_HQ
    If Scene_IsHome() Then Return $CAMR_PLACE_HOME
    Return $CAMR_PLACE_NONE
EndFunc

; setScroll(cx, cy).
Func CameraScroll_Set($fCx, $fCy)
    CameraRules_TweenSet($g_aCameraScroll, $fCx, $fCy)
EndFunc

; tweenScroll(cx, cy, duree).
Func CameraScroll_Tween($fCx, $fCy, $iDurationMs = $CAMR_TWEEN_DEFAULT_MS)
    If Anim_IsDisabled() Then
        CameraScroll_Set($fCx, $fCy)
        Return
    EndIf
    CameraRules_TweenTo($g_aCameraScroll, $fCx, $fCy, $iDurationMs)
EndFunc

; centerScroll(duree) ; duree nulle : la camera est posee au centre.
Func CameraScroll_Center($iDurationMs = 0)
    Local $fCx = 0, $fCy = 0
    CameraRules_CenterScroll(CameraScroll_GetPlace(), $fCx, $fCy)
    CameraScroll_Tween($fCx, $fCy, $iDurationMs)
EndFunc

; Entree dans une scene (SceneArrivalFade_Start) : scroll de depart de
; l'original, puis centerScroll(2500) hors classe.
Func CameraScroll_BeginSceneArrival()
    Local $iPlace = CameraScroll_GetPlace()
    Local $fCx = 0, $fCy = 0
    Switch $iPlace
        Case $CAMR_PLACE_HQ, $CAMR_PLACE_HOME
            CameraRules_ArrivalScroll($iPlace, $fCx, $fCy)
            CameraScroll_Set($fCx, $fCy)
            CameraScroll_Center($CAMR_ARRIVAL_TRAVEL_MS)
        Case $CAMR_PLACE_CLASS
            ; La cinematique d'arrivee, deja lancee, tient sa camera.
            If School_IsArrivalCutsceneRunning() Then Return
            CameraScroll_Center()
        Case Else
            CameraScroll_Set(0, 0)
    EndSwitch
EndFunc

; Chaque image (Camera_Update) : le travelling avance.
Func CameraScroll_Update()
    If Not CameraRules_TweenIsRunning($g_aCameraScroll) Then Return
    If Anim_IsDisabled() Then
        CameraRules_TweenFinish($g_aCameraScroll)
        Return
    EndIf
    If SceneArrivalFade_IsSceneHidden() Then Return
    CameraRules_TweenStep($g_aCameraScroll, $g_tEngine[$ENGINE_DELTA_MS])
EndFunc

Func CameraScroll_IsTweenRunning()
    Return CameraRules_TweenIsRunning($g_aCameraScroll)
EndFunc

; Decalage courant de la camera (pixels monde) depuis le cadrage centre.
Func CameraScroll_GetOffset(ByRef $iDx, ByRef $iDy)
    CameraRules_ScrollOffset(CameraScroll_GetPlace(), $g_aCameraScroll[$CAMR_TW_CX], $g_aCameraScroll[$CAMR_TW_CY], $iDx, $iDy)
EndFunc

; --- Arrivee en classe (Manager.hx l. 1085-1180) ----------------------------
; Appelees par la partition de School_BuildArrivalCutscene ($TCS_CALL).

; Entree en classe : setScroll(7, 3) (l. 1929 + l. 2609).
Func School_ArrivalCameraStart($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $fCx = 0, $fCy = 0
    CameraRules_ArrivalScroll($CAMR_PLACE_CLASS, $fCx, $fCy)
    CameraScroll_Set($fCx, $fCy)
EndFunc

; tweenScroll(RWID * 0.7, scroll.cy, 1500) : la rue, au passage du scooter.
Func School_ArrivalCameraScooter($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $fCx = 0, $fCy = 0
    CameraRules_ClassScooterScroll($fCx, $fCy)
    CameraScroll_Tween($fCx, $fCy, $CAMR_CLASS_SCOOTER_MS)
EndFunc

; tweenScroll(EXIT.x, EXIT.y - 3, 2000) : la porte.
Func School_ArrivalCameraDoor($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $fCx = 0, $fCy = 0
    CameraRules_ClassDoorScroll($fCx, $fCy)
    CameraScroll_Tween($fCx, $fCy, $CAMR_CLASS_DOOR_MS)
EndFunc

; centerScroll(1000) : la camera se recentre sur la classe.
Func School_ArrivalCenterCamera($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    CameraScroll_Center($CAMR_CLASS_CENTER_MS)
EndFunc
