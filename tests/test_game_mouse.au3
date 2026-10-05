#include-once
#include "..\src\GameMouse.au3"
#include "..\src\HitTest.au3"
#include "_assert.au3"

; Tests de la souris dans le repere de la zone de jeu (issue #1127).
;
; Contrat teste :
;
;   1. DANS LA ZONE DE JEU, le point de ENGINE_MOUSE_X/Y est rendu tel quel : il
;      est deja local a la zone de jeu.
;   2. HORS DE LA ZONE DE JEU, le point rendu est hors d'atteinte, meme quand la
;      coordonnee UI est petite : c'est le coin haut gauche de la fenetre qui
;      allumait le bouton orange du chrono, en (2, 2) de la zone de jeu.
;   3. LES HIT-TESTS FAITS AU RENDU PASSENT PAR Input_GetGameMousePoint, et ne
;      lisent plus ENGINE_MOUSE_X/Y directement.

; Corps d'une fonction d'un fichier de src\.
Func _Test_GameMouseFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

Func Test_GameMouse()
    _Test_Section("GameMouse")

    Local $iX = 0, $iY = 0

    ; --- Dans la zone de jeu : point tel quel -----------------------------------
    _ok(GameMouse_Resolve(True, 120, 45, $iX, $iY), "dans la zone : renvoie True")
    _eq($iX & "," & $iY, "120,45", "dans la zone : point tel quel")
    _ok(GameMouse_Resolve(True, 0, 0, $iX, $iY), "coin de la zone : renvoie True")
    _eq($iX & "," & $iY, "0,0", "coin de la zone : point tel quel")

    ; --- Hors zone de jeu : point hors d'atteinte -------------------------------
    Local $aiOutside[4][2] = [[0, 0], [5, 5], [2, 2], [600, 300]]
    For $i = 0 To UBound($aiOutside) - 1
        Local $sPoint = "(" & $aiOutside[$i][0] & ", " & $aiOutside[$i][1] & ")"
        _ok(Not GameMouse_Resolve(False, $aiOutside[$i][0], $aiOutside[$i][1], $iX, $iY), _
                "hors zone " & $sPoint & " : renvoie False")
        _eq($iX & "," & $iY, $GAME_MOUSE_OUTSIDE & "," & $GAME_MOUSE_OUTSIDE, _
                "hors zone " & $sPoint & " : point hors d'atteinte")
    Next

    ; Le point hors d'atteinte ne touche rien de la zone de jeu (680 x 390), ni
    ; un element place un peu au-dela de ses bords.
    GameMouse_Resolve(False, 2, 2, $iX, $iY)
    _ok(Not HitTest_PointInRectWH($iX, $iY, 0, 0, 680, 390), "hors zone : la zone de jeu n'est pas touchee")
    _ok(Not HitTest_PointInRectWH($iX, $iY, -500, -500, 2000, 2000), "hors zone : un element debordant n'est pas touche")

    ; --- Le moteur branche le module sur son etat -------------------------------
    Local $sHelper = _Test_GameMouseFuncBody("main.au3", "Input_GetGameMousePoint")
    _ok($sHelper <> "", "Input_GetGameMousePoint existe")
    _ok(StringInStr($sHelper, "GameMouse_Resolve($g_bMouseInGameView,") > 0, _
            "Input_GetGameMousePoint branche GameMouse_Resolve sur $g_bMouseInGameView")

    ; --- Les hit-tests faits au rendu passent par le helper ---------------------
    Local $aSites[8][2] = [ _
            ["RenderStaffRoom.au3", "Render_DrawRoomChrono"], _
            ["RenderHud.au3", "Render_DrawHudStatTooltips"], _
            ["Scene.au3", "Scene_IsEmptySeatHovered"], _
            ["Scene.au3", "Scene_GetHoveredSelectionCell"], _
            ["HomeDecoMenu.au3", "HomeDecoMenu_GetHoveredRow"], _
            ["HomeDecoMenu.au3", "HomeDecoColorPicker_GetHoveredCell"], _
            ["HomeDecoMenu.au3", "HomeDecoMenu_DrawRow"], _
            ["ScenePath.au3", "ScenePath_GetHoveredNode"] _
            ]
    For $i = 0 To UBound($aSites) - 1
        Local $sBody = _Test_GameMouseFuncBody($aSites[$i][0], $aSites[$i][1])
        _ok($sBody <> "", $aSites[$i][1] & " existe")
        _ok(StringInStr($sBody, "Input_GetGameMousePoint(") > 0, _
                $aSites[$i][1] & " lit la souris par Input_GetGameMousePoint")
        _ok(StringInStr($sBody, "$ENGINE_MOUSE_") = 0, _
                $aSites[$i][1] & " ne lit plus ENGINE_MOUSE_X/Y directement")
    Next
EndFunc
