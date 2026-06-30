#include-once

; Outil de dev "zone debug" (issue #513) : picking d'asset survole, validation
; de points, geometrie de losange iso, log des coordonnees a hardcoder.
; Fonctions SceneZoneDebug_* extraites de main.au3 sans modification. Actives
; via F9. Globals ($g_bSceneZoneDebugEnabled, $g_iSceneZoneDebug*...) restent
; declares dans main.au3 et sont vus au runtime.

Func SceneZoneDebug_GetAssetName($iAsset)
    Switch $iAsset
        Case $ASSET_EARTH
            Return "ASSET_EARTH"
        Case $ASSET_HORLOGE
            Return "ASSET_HORLOGE"
        Case $ASSET_SALLE_PROF
            Return "ASSET_SALLE_PROF"
        Case $ASSET_CORBEILLE
            Return "ASSET_CORBEILLE"
        Case $ASSET_DOSSIER_METAL
            Return "ASSET_DOSSIER_METAL"
        Case $ASSET_DESK_ORDI
            Return "ASSET_DESK_ORDI"
        Case $ASSET_DECO_DISTRIBUTEUR
            Return "ASSET_DECO_DISTRIBUTEUR"
        Case $ASSET_MACHINE_CAFE
            Return "ASSET_MACHINE_CAFE"
        Case $ASSET_PAPER_1_FLIP
            Return "ASSET_PAPER_1_FLIP"
        Case $ASSET_DOSSIER_METAL_FLIP
            Return "ASSET_DOSSIER_METAL_FLIP"
        Case $ASSET_TABLEAU_LIEGE
            Return "ASSET_TABLEAU_LIEGE"
        Case $ASSET_CHAIR
            Return "ASSET_CHAIR"
        Case $ASSET_TABLE_REU
            Return "ASSET_TABLE_REU"
        Case $ASSET_BN
            Return "ASSET_BN"
        Case $ASSET_CHAISE_METAL_FLIP
            Return "ASSET_CHAISE_METAL_FLIP"
        Case $ASSET_CHAISE_METAL
            Return "ASSET_CHAISE_METAL"
        Case $ASSET_TABLE_2_FLIP
            Return "ASSET_TABLE_2_FLIP"
        Case $ASSET_PAPER_1
            Return "ASSET_PAPER_1"
        Case $ASSET_MUR_SALLE_PROF
            Return "ASSET_MUR_SALLE_PROF"
        Case $ASSET_ORDI
            Return "ASSET_ORDI"
        Case $ASSET_CHAISE_PROF
            Return "ASSET_CHAISE_PROF"
        Case $ASSET_CANAPE3_FLIP
            Return "ASSET_CANAPE3_FLIP"
        Case $ASSET_LOCKER_YELLOW
            Return "ASSET_LOCKER_YELLOW"
    EndSwitch

    Return "ASSET_" & String($iAsset)
EndFunc

Func SceneZoneDebug_TryPickAsset($iAsset, $iWorldX, $iWorldY, ByRef $iPickedAsset, ByRef $sPickedName, ByRef $iPickedWorldX, ByRef $iPickedWorldY)
    If Not Render_IsPointOverWorldAssetOpaque($iAsset, $iWorldX, $iWorldY, $g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
        Return False
    EndIf

    $iPickedAsset = $iAsset
    $sPickedName = SceneZoneDebug_GetAssetName($iAsset)
    $iPickedWorldX = $iWorldX
    $iPickedWorldY = $iWorldY
    Return True
EndFunc

Func SceneZoneDebug_GetHoveredAsset(ByRef $sPickedName, ByRef $iPickedWorldX, ByRef $iPickedWorldY)
    $sPickedName = ""
    $iPickedWorldX = 0
    $iPickedWorldY = 0
    If Render_IsPointOverTeacherOpaque($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y]) Then
        $sPickedName = "JAMES"
        $iPickedWorldX = $g_tScene[$SCENE_PROF_X]
        $iPickedWorldY = $g_tScene[$SCENE_PROF_Y]
        Return -2000
    EndIf

    If Not Scene_IsStaffRoom() Then
        Return -1
    EndIf

    Local $iPickedAsset = -1

    ; Reverse visual order so the topmost clicked sprite wins.
    If SceneZoneDebug_TryPickAsset($ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 189, $STAFF_ROOM_RENDER_Y + 64, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_PAPER_1_FLIP, $STAFF_ROOM_RENDER_X + 132, $STAFF_ROOM_RENDER_Y + 17, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_TABLE_2_FLIP, $STAFF_ROOM_RENDER_X + 187, $STAFF_ROOM_RENDER_Y + 74, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_METAL, $STAFF_ROOM_RENDER_X + 77, $STAFF_ROOM_RENDER_Y + 103, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 106, $STAFF_ROOM_RENDER_Y + 103, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 134, $STAFF_ROOM_RENDER_Y + 89, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_BN, $STAFF_ROOM_RENDER_X + 125, $STAFF_ROOM_RENDER_Y + 56, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_TABLE_REU, $STAFF_ROOM_RENDER_X + 76, $STAFF_ROOM_RENDER_Y + 65, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 93, $STAFF_ROOM_RENDER_Y + 65, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 6, $STAFF_ROOM_RENDER_Y + 74, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 22, $STAFF_ROOM_RENDER_Y + 76, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 70, $STAFF_ROOM_RENDER_Y + 43, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_TABLEAU_LIEGE, $STAFF_ROOM_RENDER_X + 84, $STAFF_ROOM_RENDER_Y + 30, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 108, $STAFF_ROOM_RENDER_Y + 22, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 118, $STAFF_ROOM_RENDER_Y + 18, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_MACHINE_CAFE, $STAFF_ROOM_RENDER_X + 226, $STAFF_ROOM_RENDER_Y + 45, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DECO_DISTRIBUTEUR, $STAFF_ROOM_RENDER_X + 212, $STAFF_ROOM_RENDER_Y + 37, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DESK_ORDI, $STAFF_ROOM_RENDER_X + 161, $STAFF_ROOM_RENDER_Y + 18, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_DOSSIER_METAL, $STAFF_ROOM_RENDER_X + 158, $STAFF_ROOM_RENDER_Y + 9, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CORBEILLE, $STAFF_ROOM_RENDER_X + 151, $STAFF_ROOM_RENDER_Y + 23, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_HORLOGE, $STAFF_ROOM_RENDER_X + 215, $STAFF_ROOM_RENDER_Y + 90, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_EARTH, $STAFF_ROOM_RENDER_X + 0, $STAFF_ROOM_RENDER_Y - 6, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_ORDI, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CHAISE_PROF, $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X, $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_CANAPE3_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_LOCKER_YELLOW, $STAFF_ROOM_RENDER_X + 31, $STAFF_ROOM_RENDER_Y + 61, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset
    If SceneZoneDebug_TryPickAsset($ASSET_MUR_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y + 49, $iPickedAsset, $sPickedName, $iPickedWorldX, $iPickedWorldY) Then Return $iPickedAsset

    Return -1
EndFunc

Func SceneZoneDebug_SelectHoveredAsset()
    Local $sPickedName = ""
    Local $iPickedWorldX = 0
    Local $iPickedWorldY = 0
    Local $iPickedAsset = SceneZoneDebug_GetHoveredAsset($sPickedName, $iPickedWorldX, $iPickedWorldY)
    If $iPickedAsset = -1 Then
        Return False
    EndIf

    $g_iSceneZoneDebugSelectedAsset = $iPickedAsset
    $g_sSceneZoneDebugSelectedAssetName = $sPickedName
    $g_iSceneZoneDebugSelectedAssetWorldX = $iPickedWorldX
    $g_iSceneZoneDebugSelectedAssetWorldY = $iPickedWorldY
    $g_iSceneZoneDebugPointCount = 0
    ConsoleWrite($g_sSceneZoneDebugSelectedAssetName & " selected" & @CRLF)
    Return True
EndFunc

Func SceneZoneDebug_CommitCurrentPoint()
    If Not $g_bSceneZoneDebugEnabled Or $g_iSceneZoneDebugSelectedAsset = -1 Then
        Return False
    EndIf

    Local $iCursorX = $g_iSceneZoneDebugCursorX
    Local $iCursorY = $g_iSceneZoneDebugCursorY
    If $g_iSceneZoneDebugPointCount < 1 Then
        $g_iSceneZoneDebugPoint1X = $iCursorX
        $g_iSceneZoneDebugPoint1Y = $iCursorY
        $g_iSceneZoneDebugPointCount = 1
        SceneZoneDebug_LogCurrentSelection()
        Return True
    EndIf

    If $g_iSceneZoneDebugPointCount = 1 Then
        Local $iLeftX = $g_iSceneZoneDebugPoint1X
        Local $iLeftY = $g_iSceneZoneDebugPoint1Y
        Local $iRightX = $iCursorX
        Local $iRightY = $iCursorY
        If $iRightX < $iLeftX Then
            Local $iTmp = $iLeftX
            $iLeftX = $iRightX
            $iRightX = $iTmp
            $iTmp = $iLeftY
            $iLeftY = $iRightY
            $iRightY = $iTmp
        EndIf

        $g_iSceneZoneDebugPoint1X = $iLeftX
        $g_iSceneZoneDebugPoint1Y = $iLeftY
        $g_iSceneZoneDebugPoint2X = $iRightX
        $g_iSceneZoneDebugPoint2Y = $iRightY
        $g_iSceneZoneDebugPointCount = 2
        SceneZoneDebug_LogCurrentSelection()
        Return True
    EndIf

    $g_iSceneZoneDebugPoint1X = $iCursorX
    $g_iSceneZoneDebugPoint1Y = $iCursorY
    $g_iSceneZoneDebugPointCount = 1
    SceneZoneDebug_LogCurrentSelection()
    Return True
EndFunc

Func SceneZoneDebug_GetDiamondVertices($iLeftX, $iLeftY, $iRightX, $iRightY, ByRef $iTopX, ByRef $iTopY, ByRef $iBottomX, ByRef $iBottomY)
    Local $fTopX = (($iLeftX + $iRightX) / 2) + ($iLeftY - $iRightY)
    Local $fTopY = (($iLeftY + $iRightY) / 2) - (($iRightX - $iLeftX) / 4)
    Local $fBottomX = (($iLeftX + $iRightX) / 2) - ($iLeftY - $iRightY)
    Local $fBottomY = (($iLeftY + $iRightY) / 2) + (($iRightX - $iLeftX) / 4)

    $iTopX = Int($fTopX + 0.5)
    $iTopY = Int($fTopY + 0.5)
    $iBottomX = Int($fBottomX + 0.5)
    $iBottomY = Int($fBottomY + 0.5)
EndFunc

Func SceneZoneDebug_LogCurrentSelection()
    If $g_sSceneZoneDebugSelectedAssetName = "" Or $g_iSceneZoneDebugPointCount < 1 Then
        Return
    EndIf

    If $g_iSceneZoneDebugPointCount = 1 Then
        ConsoleWrite($g_sSceneZoneDebugSelectedAssetName & " point 1: " & _
                ($g_iSceneZoneDebugPoint1X - $g_iSceneZoneDebugSelectedAssetWorldX) & ", " & _
                ($g_iSceneZoneDebugPoint1Y - $g_iSceneZoneDebugSelectedAssetWorldY) & @CRLF)
        Return
    EndIf

    ConsoleWrite($g_sSceneZoneDebugSelectedAssetName & " : " & _
            ($g_iSceneZoneDebugPoint1X - $g_iSceneZoneDebugSelectedAssetWorldX) & ", " & _
            ($g_iSceneZoneDebugPoint1Y - $g_iSceneZoneDebugSelectedAssetWorldY) & ", " & _
            ($g_iSceneZoneDebugPoint2X - $g_iSceneZoneDebugSelectedAssetWorldX) & ", " & _
            ($g_iSceneZoneDebugPoint2Y - $g_iSceneZoneDebugSelectedAssetWorldY) & @CRLF)
EndFunc
