Func Render_WorldToScreenX($iWorldX)
    Return ($iWorldX - Render_GetSnappedCameraX()) * $WORLD_RENDER_SCALE
EndFunc

Func Render_WorldToScreenY($iWorldY)
    Return ($iWorldY - Render_GetSnappedCameraY()) * $WORLD_RENDER_SCALE
EndFunc

; Convertit une position monde vers les coordonnees de tri isometrique
; utilisees par le moteur pour comparer les segments au sol.
Func Render_PosToIsoSortPos($iWorldX, $iWorldY, ByRef $iIsoX, ByRef $iIsoY)
    Local $iDet = 4
    $iIsoY = (($iWorldY * 2) - $iWorldX) / $iDet
    $iIsoX = ($iWorldX + (2 * $iIsoY)) / 2
EndFunc

Func Render_ScreenToWorldX($iScreenX)
    Return Int(($iScreenX / $WORLD_RENDER_SCALE) + Render_GetSnappedCameraX() + 0.5)
EndFunc

Func Render_ScreenToWorldY($iScreenY)
    Return Int(($iScreenY / $WORLD_RENDER_SCALE) + Render_GetSnappedCameraY() + 0.5)
EndFunc

Func Render_GetSnappedCameraX()
    Return Int($g_tCamera[$CAMERA_X] + 0.5)
EndFunc

Func Render_GetSnappedCameraY()
    Return Int($g_tCamera[$CAMERA_Y] + 0.5)
EndFunc

Func Render_ScaledSize($iValue)
    Local $iScaled = Int($iValue * $WORLD_RENDER_SCALE)
    If $iScaled < 1 Then
        Return 1
    EndIf
    Return $iScaled
EndFunc

Func Render_ScaledOffset($iValue)
    Return Int($iValue * $WORLD_RENDER_SCALE)
EndFunc

Func Render_HudScaledOffset($iValue)
    Return Int($iValue * $HUD_LOGICAL_SCALE)
EndFunc

Func Render_HudScaled($iValue)
    Local $iScaled = Int($iValue * $HUD_LOGICAL_SCALE)
    If $iScaled < 1 Then
        Return 1
    EndIf
    Return $iScaled
EndFunc
