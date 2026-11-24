#include-once
#include <Date.au3>
#include "..\src\RestChronoRules.au3"
#include "_assert.au3"

; Fin du chrono hors classe (issue #1461) : regles pures, puis cablage lu dans
; src\ (RestChrono.au3 depend de tout le jeu, il n'est pas incluable ici).

Func _Test_RestChronoFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

Func Test_RestChrono()
    _Test_Section("Fin du chrono hors classe (#1461)")

    ; --- Depart ------------------------------------------------------------------
    ; (repos, maison, arret maladie, mission, actions restantes)
    _eq(RestChronoRules_Departure(False, False, False, True, 0), $REST_CHRONO_NONE, "en classe : rien")
    _eq(RestChronoRules_Departure(True, False, False, True, 0), $REST_CHRONO_CLASS, "salle des profs : prochain cours")
    _eq(RestChronoRules_Departure(True, True, False, True, 0), $REST_CHRONO_CLASS, "maison : prochain cours")
    _eq(RestChronoRules_Departure(True, False, False, True, 1), $REST_CHRONO_NONE, "action restante : rien")
    _eq(RestChronoRules_Departure(True, True, False, False, 1), $REST_CHRONO_NONE, "entre deux missions, action restante : rien")
    _eq(RestChronoRules_Departure(True, True, False, False, 0), $REST_CHRONO_NEW_MISSION, "entre deux missions : choix de mission")
    _eq(RestChronoRules_Departure(True, False, False, False, 0), $REST_CHRONO_NONE, "salle des profs sans mission : rien")
    _eq(RestChronoRules_Departure(True, True, True, True, 1), $REST_CHRONO_WAKE_UP, "arret maladie : reveil, sans attendre les actions")
    _eq(RestChronoRules_Departure(True, True, True, False, 0), $REST_CHRONO_NONE, "arret maladie sans mission : rien")

    ; --- Chrono ecoule -----------------------------------------------------------
    _ok(Not RestChronoRules_IsExpired("", 0), "jamais demarre : pas ecoule")
    _ok(Not RestChronoRules_IsExpired("abc", 0), "echeance illisible : pas ecoule")
    _ok(Not RestChronoRules_IsExpired("2026/11/24 10:00:00", 1), "1 s restante : pas ecoule")
    _ok(RestChronoRules_IsExpired("2026/11/24 10:00:00", 0), "0 s restante : ecoule")
    ; Le format est celui de _DateAdd (StaffRoom_StartChrono).
    _ok(RestChronoRules_IsExpired(_DateAdd("h", 5, _NowCalc()), 0), "echeance de _DateAdd : lisible")

    ; --- Attente -----------------------------------------------------------------
    _eq($REST_CHRONO_LAUNCH_DELAY_MS, 1500, "delai de l'original : 1500 ms")
    _eq(RestChronoRules_AdvanceDelay(400, 16, True), 416, "l'attente avance")
    _eq(RestChronoRules_AdvanceDelay(1400, 16, False), 0, "ecran occupe : l'attente repart de 0")
    _eq(RestChronoRules_AdvanceDelay(0, 3600000, True), $REST_CHRONO_MAX_DELTA_MS, "retour de veille : image bornee")

    ; --- Cablage -----------------------------------------------------------------
    Local $sUpdate = _Test_RestChronoFuncBody("main.au3", "Game_Update")
    Local $iUpdate = StringInStr($sUpdate, "RestChrono_Update()", 1)
    _ok($iUpdate > StringInStr($sUpdate, "ActionLock_Update()", 1) And $iUpdate > StringInStr($sUpdate, "Tutorial_Update()", 1), _
            "depart automatique apres le verrou d'actions et le tutoriel")
    Local $sInit = _Test_RestChronoFuncBody("main.au3", "Game_Init")
    Local $iLoaded = StringInStr($sInit, "RestChrono_OnGameLoaded()", 1)
    _ok($iLoaded > StringInStr($sInit, "MissionEnd_EnsureCourseEndedOnLoad()", 1) And $iLoaded > StringInStr($sInit, "Sound_Init()", 1), _
            "chargement : apres le bilan restaure et le son")
    Local $sLoad = _Test_RestChronoFuncBody("RestChrono.au3", "RestChrono_OnGameLoaded")
    Local $iScene = StringInStr($sLoad, "Scene_SetActiveScene($SCENE_TYPE_SCHOOL)", 1)
    Local $iConsumed = StringInStr($sLoad, "Mission_RecordConsumedSickLeaveCell(", 1)
    Local $iHeal = StringInStr($sLoad, "SickLeave_FullHeal()", 1)
    _ok($iConsumed > 0 And $iConsumed < $iScene, "arret maladie consomme avant le cours")
    _ok($iHeal > 0 And $iHeal < $iScene, "self-control rendu avant le cours")
    _ok(StringInStr(_Test_RestChronoFuncBody("RoomCutscenes.au3", "SickLeave_OnVoluntaryFadeOutEnd"), "StaffRoom_StartChrono()", 1) > 0, _
            "arret volontaire : chrono plein")

    ; --- Depart interrompu par la fermeture du jeu (#1463) -------------------------
    Local $sFinalize = _Test_RestChronoFuncBody("main.au3", "Game_FinalizeLoadedState")
    _ok($sFinalize <> "" And Not StringRegExp($sFinalize, "(?i)\$g_tScene\[\$SCENE_STAFF_ROOM_GO_TO_CLASS_USED\]\s*=(?!=)\s*\S"), _
            "chargement : drapeau de depart jamais restaure")
    Local $sStaffLayout = _Test_RestChronoFuncBody("Scene.au3", "Scene_ApplyStaffRoomLayout")
    Local $sHomeLayout = _Test_RestChronoFuncBody("Scene.au3", "Scene_ApplyHomeLayout")
    _ok(StringInStr($sStaffLayout, "[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False", 1) > 0, "salle des profs : le layout rend le depart")
    _ok(StringInStr($sHomeLayout, "[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False", 1) > 0, "maison : le layout rend le depart")
    _ok(StringInStr($sFinalize, "$g_tScene[$SCENE_TURN_ELAPSED] = $iStaffRoomTurnElapsed", 1) > 0 And _
            StringInStr($sFinalize, "$g_tScene[$SCENE_TURN_ELAPSED] = $iHomeTurnElapsed", 1) > 0, _
            "chargement : actions deja jouees restaurees")
    Local $iRead = StringInStr($sFinalize, "$bDepartureInterrupted = $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED]", 1)
    _ok($iRead > 0 And $iRead < StringInStr($sFinalize, "Scene_ApplyStaffRoomLayout(", 1) And _
            $iRead < StringInStr($sFinalize, "Scene_ApplyHomeLayout(", 1), "depart interrompu lu avant les layouts")
    _ok(StringRegExp($sFinalize, "If Not \$bDepartureInterrupted Then\s+\$g_tScene\[\$SCENE_PROF_X\] = \$fHomeProfX\s+\$g_tScene\[\$SCENE_PROF_Y\] = \$fHomeProfY\s+EndIf"), _
            "maison : position rendue seulement sans depart interrompu")
EndFunc
