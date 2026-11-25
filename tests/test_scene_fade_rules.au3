#include-once
#include "..\src\SceneFadeRules.au3"
#include "_assert.au3"

; Voiles de scene (issue #1493) : la courbe et la duree de l'original, et le cablage de
; chaque scene -- une arrivee sans voile ne se voit ni a la compilation ni au lancement.

Func Test_SceneFadeRules()
    _Test_Section("Voiles de scene (#1493)")

    ; Courbe TEase : bezier(0, 0, 1, 1).
    _eq(SceneFadeRules_Ease(0), 0, "TEase part de 0")
    _eq(SceneFadeRules_Ease(0.25), 0.15625, "TEase au quart")
    _eq(SceneFadeRules_Ease(0.5), 0.5, "TEase a mi-chemin")
    _eq(SceneFadeRules_Ease(1), 1, "TEase arrive a 1")
    _eq(SceneFadeRules_Ease(-0.5), 0, "TEase bornee en bas")
    _eq(SceneFadeRules_Ease(3), 1, "TEase bornee en haut")

    ; Voile d'arrivee : opaque, puis leve en 1500 ms.
    _eq($SCENE_FADE_ARRIVAL_MS, 1500, "arrivee : 1500 ms")
    _eq(SceneFadeRules_ArrivalAlpha(0), 1, "arrivee : opaque au depart")
    _eq(SceneFadeRules_ArrivalAlpha(750), 0.5, "arrivee : a moitie leve a mi-duree")
    _eq(SceneFadeRules_ArrivalAlpha(1500), 0, "arrivee : leve a la fin")
    _ok(Not SceneFadeRules_IsArrivalOver(1499), "arrivee : en cours a 1499 ms")
    _ok(SceneFadeRules_IsArrivalOver(1500), "arrivee : finie a 1500 ms")
    _eq(SceneFadeRules_Step(16), 16, "une image ordinaire compte pour elle-meme")
    _eq(SceneFadeRules_Step(900), $SCENE_FADE_MAX_STEP_MS, "un a-coup de chargement ne mange pas le voile")
    _eq(SceneFadeRules_Step(-5), 0, "pas de retour en arriere")

    ; Cablage : toutes les entrees, une seule couleur, plus de fondu bloquant.
    _ok(StringInStr(_Test_SfrFuncBody("Scene.au3", "Scene_SetActiveScene"), "SceneArrivalFade_Start()") > 0, _
            "tout changement de scene leve le voile")
    Local $sLoad = _Test_SfrFuncBody("main.au3", "Game_Init")
    _ok(StringInStr($sLoad, "SceneArrivalFade_Start()") > StringInStr($sLoad, "RestChrono_OnGameLoaded()"), _
            "partie chargee : le voile, une fois la scene connue")
    Local $sCourse = _Test_SfrFuncBody("RoomCutscenes.au3", "School_BeginCourseArrival")
    _ok(StringInStr($sCourse, "SceneArrivalFade_Start()") > 0, "tout premier cours : le voile aussi")
    Local $sArrival = _Test_SfrFuncBody("RoomCutscenes.au3", "School_BuildArrivalCutscene")
    _ok(StringInStr($sArrival, "$TCS_SCENE_FADE") = 0 And StringInStr($sArrival, "$TCS_WAIT, 500)") > 0, _
            "arrivee en classe : 500 ms, pas de fondu bloquant")
    Local $sRooms = _Test_SfrSource("RoomCutscenes.au3")
    _ok(StringInStr($sRooms, "SickLeave_BuildVoluntaryFadeInCutscene") = 0, "arret volontaire : pas de fondu d'entree a part")
    _ok(StringInStr(_Test_SfrFuncBody("RoomCutscenes.au3", "Home_BuildGoToBedCutscene"), _
            "$TCS_SCENE_FADE, $TCS_FADE_OUT, $SCS_SKIP_FADE_MS, $SCS_SHADOW_RGB") > 0, "coucher : 2000 ms, Const.SHADOW_COLOR")
    Local $aFades = StringRegExp($sRooms, "\$TCS_SCENE_FADE,[^\r\n]*", 3)
    Local $bOneColor = IsArray($aFades)
    For $i = 0 To UBound($aFades) - 1
        If StringInStr($aFades[$i], "$SCS_SHADOW_RGB") = 0 Then $bOneColor = False
    Next
    _ok($bOneColor, "toutes les sorties vont vers Const.SHADOW_COLOR")

    ; Le voile passe sous le HUD, par-dessus les bulles.
    Local $sView = _Test_SfrFuncBody("RenderOutGameUi.au3", "RenderOutGameUi_DrawGameView")
    Local $iDraw = StringInStr($sView, "SceneArrivalFade_Draw(")
    _ok($iDraw > StringInStr($sView, "SpeechBubble_DrawAll(") And $iDraw < StringInStr($sView, "Render_DrawHud()"), _
            "le voile couvre la scene et ses bulles, pas le HUD")
    Local $sStart = _Test_SfrFuncBody("SceneArrivalFade.au3", "SceneArrivalFade_Start")
    _ok(StringInStr($sStart, "TeacherCutscene_ForceSceneFadeOverlay(0,") > 0, "le voile de sortie s'efface dans la meme image")
    _ok(StringInStr($sStart, "Anim_IsDisabled()") > 0, "animations coupees : pas de voile")
    _ok(StringInStr(_Test_SfrFuncBody("main.au3", "Game_Update"), "SceneArrivalFade_Update()") > 0, "le voile avance chaque image")
EndFunc

Func _Test_SfrSource($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

Func _Test_SfrFuncBody($sFile, $sFunc)
    Local $aBody = StringRegExp(_Test_SfrSource($sFile), "(?ms)^Func " & $sFunc & "\(.*?^EndFunc", 3)
    If Not IsArray($aBody) Then Return ""
    Return $aBody[0]
EndFunc
