#include-once
#include "..\src\PhotoModeRules.au3"
#include "_assert.au3"

; Mode photo des images de fond (issue #1413).
;
; Contrat teste :
;
;   1. LA TOUCHE F7 : les quatre scenes dans l'ordre des photos, puis retour au
;      jeu.
;   2. LES RAFALES : un dossier par scene, des images numerotees dans l'ordre
;      de prise, et les memes dossiers que tools/build_border_photos.py.
;   3. LE BRANCHEMENT : touches lues dans la saisie de dev (jamais en release),
;      image prise avant le HUD, decor de la maison remplace sans toucher au
;      choix du joueur.

Func Test_PhotoModeRules()
    _Test_Section("Mode photo des images de fond (#1413)")

    ; --- 1. Touche F7 -----------------------------------------------------------
    _eq(PhotoModeRules_NextScene($PHOTO_SCENE_NONE), $PHOTO_SCENE_HOME_SOFA, "F7 hors mode photo : canape")
    _eq(PhotoModeRules_NextScene($PHOTO_SCENE_HOME_SOFA), $PHOTO_SCENE_CLASS_BOARD, "canape puis tableau")
    _eq(PhotoModeRules_NextScene($PHOTO_SCENE_CLASS_BOARD), $PHOTO_SCENE_STAFF_CHAIR, "tableau puis salle des profs")
    _eq(PhotoModeRules_NextScene($PHOTO_SCENE_STAFF_CHAIR), $PHOTO_SCENE_SCOOTER, "salle des profs puis scooter")
    _eq(PhotoModeRules_NextScene($PHOTO_SCENE_SCOOTER), $PHOTO_SCENE_NONE, "apres le scooter : retour au jeu")

    ; --- 2. Rafales -------------------------------------------------------------
    _eq(PhotoModeRules_SceneFolder($PHOTO_SCENE_NONE), "", "hors scene : aucun dossier")
    _eq(PhotoModeRules_FrameFileName(0), "frame_000.png", "premiere image")
    _eq(PhotoModeRules_FrameFileName(42), "frame_042.png", "images numerotees sur trois chiffres")
    Local $sTool = FileRead(@ScriptDir & "\..\tools\build_border_photos.py")
    For $i = $PHOTO_SCENE_HOME_SOFA To $PHOTO_SCENE_COUNT - 1
        Local $sFolder = PhotoModeRules_SceneFolder($i)
        _ok($sFolder <> "", "scene " & $i & " : un dossier")
        _ok(StringInStr($sTool, '"folder": "' & $sFolder & '"', 1) > 0, "dossier " & $sFolder & " lu par build_border_photos.py")
    Next

    ; --- 3. Branchement ---------------------------------------------------------
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    Local $aDev = StringRegExp($sMain, "(?is)If Not \$GAME_IS_RELEASE Then(.*?)\r?\n    EndIf", 1)
    _ok(UBound($aDev) = 1 And StringInStr($aDev[0], "PhotoMode_HandleKeyboard()") > 0, _
            "touches du mode photo lues seulement hors release")
    Local $sOutUi = FileRead(@ScriptDir & "\..\src\RenderOutGameUi.au3")
    Local $iScene = StringInStr($sOutUi, "Render_DrawScene()")
    Local $iPhoto = StringInStr($sOutUi, "PhotoMode_OnSceneDrawn(")
    Local $iHud = StringInStr($sOutUi, "Render_DrawHud()")
    _ok($iScene > 0 And $iPhoto > $iScene And $iPhoto < $iHud, "image prise apres la scene, avant le HUD")
    Local $sDeco = FileRead(@ScriptDir & "\..\src\HomeDecoration.au3")
    Local $aSerialize = StringRegExp($sDeco, "(?is)Func\s+HomeDeco_Serialize\s*\(.*?\r?\nEndFunc", 1)
    _ok(UBound($aSerialize) = 1 And StringInStr($aSerialize[0], "PhotoMode_") = 0, _
            "la sauvegarde du decor ignore le decor de la photo")
    Local $aGetFrame = StringRegExp($sDeco, "(?is)Func\s+HomeDeco_GetFrame\s*\(.*?\r?\nEndFunc", 1)
    _ok(UBound($aGetFrame) = 1 And StringInStr($aGetFrame[0], "PhotoMode_GetHomeDecoFrame(") > 0, _
            "le decor dessine suit le decor de la photo")
EndFunc
