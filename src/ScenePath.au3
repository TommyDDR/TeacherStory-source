#include-once

; Glisse en ligne droite de James (issue #492, US #1165). Les graphes de nodes
; ont disparu : la classe (US #1160) puis la salle des profs et la maison (US
; #1165) passent par la grille de l'original (NavGrid.au3, NavClass.au3,
; NavRoom.au3). Il ne reste que le chemin courant d'une glisse : le pull de
; James sur un meuble, et les points monde des steps MOVE_TO hors grille. Les
; globals ($g_aSceneMovePath...) sont declares dans main.au3.

Func ScenePath_ClearCurrentPath()
    $g_iSceneMovePathCount = 0
    $g_iSceneMovePathIndex = 0
EndFunc

Func ScenePath_AddCurrentPathPoint($iX, $iY)
    If $g_iSceneMovePathCount >= $SCENE_PATH_MAX_POINTS Then
        Return False
    EndIf

    $g_aSceneMovePath[$g_iSceneMovePathCount][0] = $iX
    $g_aSceneMovePath[$g_iSceneMovePathCount][1] = $iY
    $g_iSceneMovePathCount += 1
    Return True
EndFunc
