#include-once
#include "..\src\CameraRules.au3"
#include "..\src\HomeCustomRules.au3"
#include "_assert.au3"

; Camera des scenes fidele a l'original (issue #1502).
;
; Contrat teste :
;
;   1. LE SCROLL EN PIXELS : Iso.isoToScreenStatic et ses Std.int, centres de
;      la classe, de la salle des profs et de la maison.
;   2. LES TRAVELLINGS DE L'ORIGINAL, en pixels monde depuis le cadrage centre :
;      arrivee en classe (depart, scooter, porte), arrivees hors classe, menu
;      de la maison (#1380).
;   3. LES COURBES : TEase / TEaseOut de Tweenie, reprise d'un travelling en
;      cours en TEaseOut, pose directe (setScroll, duree nulle).
;   4. LE TREMBLEMENT : un tirage par image Flash (30 i/s).

Func Test_CameraRules()
    _Test_Section("Camera des scenes fidele a l'original (#1502)")

    ; --- 1. Scroll en pixels -------------------------------------------------
    Local $iSx = 0, $iSy = 0
    CameraRules_ScrollToScreen(2.2, 2.6, $iSx, $iSy)
    _eq($iSx & "," & $iSy, "148,3", "scroll centre de la maison : decor a (148, 3)")
    CameraRules_ScrollToScreen(4, 2, $iSx, $iSy)
    _eq($iSx & "," & $iSy, "115,-5", "scroll (4, 2) : decor a (115, -5)")

    Local $fCx = 0, $fCy = 0
    CameraRules_CenterScroll($CAMR_PLACE_CLASS, $fCx, $fCy)
    _ok(Abs($fCx - 4.8) < 1e-9 And Abs($fCy - 4.8) < 1e-9, "centre de la classe : (RWID x 0.4, RHEI x 0.4)")
    CameraRules_CenterScroll($CAMR_PLACE_HQ, $fCx, $fCy)
    _ok(Abs($fCx - 1.8) < 1e-9 And Abs($fCy - 3.4) < 1e-9, "centre de la salle des profs : (RWID x 0.4 - 1, RHEI x 0.4 - 1)")
    _ok(Not CameraRules_CenterScroll($CAMR_PLACE_NONE, $fCx, $fCy), "hors piece : pas de centre")

    ; --- 2. Travellings de l'original ----------------------------------------
    Local $iDx = 0, $iDy = 0
    CameraRules_ScrollOffset($CAMR_PLACE_CLASS, 4.8, 4.8, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "0,0", "classe centree : aucun decalage")

    CameraRules_ArrivalScroll($CAMR_PLACE_CLASS, $fCx, $fCy)
    _eq($fCx & "," & $fCy, "7,3", "entree en classe : scroll (7, 3)")
    CameraRules_ScrollOffset($CAMR_PLACE_CLASS, $fCx, $fCy, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "56,3", "entree en classe : camera a (+56, +3)")

    CameraRules_ClassScooterScroll($fCx, $fCy)
    _eq($fCx & "," & $fCy, "8.4,3", "scooter : tweenScroll(RWID x 0.7, scroll.cy)")
    CameraRules_ScrollOffset($CAMR_PLACE_CLASS, $fCx, $fCy, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "76,12", "scooter : camera a (+76, +12)")

    CameraRules_ClassDoorScroll($fCx, $fCy)
    _eq($fCx & "," & $fCy, "1,6", "porte : tweenScroll(EXIT.x, EXIT.y - 3)")
    CameraRules_ScrollOffset($CAMR_PLACE_CLASS, $fCx, $fCy, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "-70,-18", "porte : camera a (-70, -18)")
    _eq($CAMR_CLASS_SCOOTER_MS & "," & $CAMR_CLASS_DOOR_MS & "," & $CAMR_CLASS_CENTER_MS, "1500,2000,1000", _
            "classe : travellings de 1500, 2000 et 1000 ms")

    CameraRules_ArrivalScroll($CAMR_PLACE_HQ, $fCx, $fCy)
    CameraRules_ScrollOffset($CAMR_PLACE_HQ, $fCx, $fCy, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "50,-51", "salle des profs : depart a (+50, -51)")

    CameraRules_ArrivalScroll($CAMR_PLACE_HOME, $fCx, $fCy)
    CameraRules_ScrollOffset($CAMR_PLACE_HOME, $fCx, $fCy, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "-37,-13", "maison : depart a (-37, -13)")
    _eq($CAMR_ARRIVAL_TRAVEL_MS, 2500, "hors classe : centerScroll(2500)")

    CameraRules_ScrollOffset($CAMR_PLACE_HOME, $HCR_MENU_SCROLL_CX, $HCR_MENU_SCROLL_CY, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "33,8", "menu de la maison ouvert : camera a (+33, +8)")

    CameraRules_ScrollOffset($CAMR_PLACE_NONE, 9, 9, $iDx, $iDy)
    _eq($iDx & "," & $iDy, "0,0", "hors piece : aucun decalage")

    ; --- 3. Courbes ----------------------------------------------------------
    _eq(CameraRules_Ease($CAMR_CURVE_EASE, 0.5), 0.5, "TEase : moitie a mi-parcours")
    _ok(Abs(CameraRules_Ease($CAMR_CURVE_EASE, 0.25) - 0.15625) < 1e-9, "TEase : bezier(0, 0, 1, 1) a 0.25")
    _ok(Abs(CameraRules_Ease($CAMR_CURVE_EASE_OUT, 0.25) - 0.3671875) < 1e-9, "TEaseOut : bezier(0, 0.5, 1, 1) a 0.25")
    _eq(CameraRules_Ease($CAMR_CURVE_EASE, 1.5), 1, "courbe bornee a 1")

    Local $aTw = CameraRules_NewTween()
    CameraRules_TweenSet($aTw, 0, 3)
    _ok(Not CameraRules_TweenIsRunning($aTw), "setScroll : a l'arret")
    CameraRules_TweenTo($aTw, 2.2, 2.6, 2500)
    _ok(CameraRules_TweenIsRunning($aTw), "tweenScroll : en route")
    _eq($aTw[$CAMR_TW_CURVE], $CAMR_CURVE_EASE, "tweenScroll a l'arret : TEase")
    CameraRules_TweenStep($aTw, 1250)
    _ok(Abs($aTw[$CAMR_TW_CX] - 1.1) < 1e-9 And Abs($aTw[$CAMR_TW_CY] - 2.8) < 1e-9, "TEase : mi-chemin a mi-temps")
    CameraRules_TweenTo($aTw, 4, 2, 800)
    _eq($aTw[$CAMR_TW_CURVE], $CAMR_CURVE_EASE_OUT, "tweenScroll repris en route : TEaseOut")
    _ok(Abs($aTw[$CAMR_TW_FROM_CX] - 1.1) < 1e-9, "tweenScroll repris : part du scroll courant")
    _ok(CameraRules_TweenStep($aTw, 900), "le pas qui finit le travelling compte")
    _eq($aTw[$CAMR_TW_CX] & "," & $aTw[$CAMR_TW_CY], "4,2", "fin du travelling : cible atteinte")
    _ok(Not CameraRules_TweenIsRunning($aTw), "fin du travelling : a l'arret")
    _ok(Not CameraRules_TweenStep($aTw, 10), "a l'arret : rien a avancer")
    CameraRules_TweenTo($aTw, 1, 1, 2000)
    _eq($aTw[$CAMR_TW_CURVE], $CAMR_CURVE_EASE, "nouveau travelling apres l'arret : TEase")
    CameraRules_TweenFinish($aTw)
    _eq($aTw[$CAMR_TW_CX] & "," & $aTw[$CAMR_TW_CY], "1,1", "tw.terminate : saut a la fin")
    CameraRules_TweenTo($aTw, 5, 5, 0)
    _ok(Not CameraRules_TweenIsRunning($aTw) And $aTw[$CAMR_TW_CX] = 5, "duree nulle : pose directe")

    ; --- 4. Tremblement ------------------------------------------------------
    _eq(CameraRules_ShakeSampleIndex(0), 0, "tremblement : image 0 au depart")
    _eq(CameraRules_ShakeSampleIndex(33), 0, "tremblement : meme tirage pendant 33 ms")
    _eq(CameraRules_ShakeSampleIndex(34), 1, "tremblement : nouveau tirage a la 2e image Flash")
    _eq(CameraRules_ShakeSampleIndex(1000), 30, "tremblement : 30 tirages par seconde")
    _eq(CameraRules_ShakeSampleMs(3), 100, "tremblement : image 3 a 100 ms")

    ; --- 5. Cablage ----------------------------------------------------------
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    Local $aCam = StringRegExp($sMain, "(?is)Func\s+Camera_Update\s*\(.*?\r?\nEndFunc", 3)
    _eq(UBound($aCam), 1, "Camera_Update est definie une fois")
    If UBound($aCam) = 1 Then
        _ok(StringInStr($aCam[0], "* 0.11") = 0, "camera : plus de lissage, posee sur sa cible")
        _ok(StringInStr($aCam[0], "CameraScroll_GetOffset(") > 0, "camera : decalage du scroll de l'original")
    EndIf
    Local $sFade = FileRead(@ScriptDir & "\..\src\SceneArrivalFade.au3")
    _ok(StringInStr($sFade, "CameraScroll_BeginSceneArrival()") > 0, "le travelling d'arrivee part avec le voile")
    Local $sRooms = FileRead(@ScriptDir & "\..\src\RoomCutscenes.au3")
    Local $aArr = StringRegExp($sRooms, "(?is)Func\s+School_BuildArrivalCutscene\s*\(.*?\r?\nEndFunc", 3)
    If UBound($aArr) = 1 Then
        _ok(StringInStr($aArr[0], "$TCS_CAMERA_") = 0, "arrivee en classe : plus de camera en absolu")
        _ok(StringInStr($aArr[0], '"School_ArrivalCameraStart"') > 0 And StringInStr($aArr[0], '"School_ArrivalCameraDoor"') > 0, _
                "arrivee en classe : scroll de depart et porte de l'original")
    EndIf
EndFunc
