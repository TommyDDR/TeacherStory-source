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

; Camera arrondie au pixel entier. Int() tronque vers zero en AutoIt : pour une
; valeur negative il arrondirait vers le haut. Or la camera passe en negatif
; pendant la reconstruction du cache (Render_RebuildStaticScene la recule de la
; marge PAD, et en salle des profs / chez soi la coordonnee est plus petite que
; PAD). On arrondit donc a l'entier le plus proche en tenant compte du signe,
; sinon le decor en cache (statique + calques mobilier) se retrouve decale d'1
; unite monde des dessins par-frame (glows, bloc de correction) (issue #591).
Func Render_GetSnappedCameraX()
    Local $fCamera = $g_tCamera[$CAMERA_X]
    If $fCamera >= 0 Then
        Return Int($fCamera + 0.5)
    EndIf
    Return Int($fCamera - 0.5)
EndFunc

Func Render_GetSnappedCameraY()
    Local $fCamera = $g_tCamera[$CAMERA_Y]
    If $fCamera >= 0 Then
        Return Int($fCamera + 0.5)
    EndIf
    Return Int($fCamera - 0.5)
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
