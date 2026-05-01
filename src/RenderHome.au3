Func Render_DrawHomeToGraphics($hGraphics)
    Local $hBG = Render_CreateSolidBrush(0xFF1F2540)

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBG)

    Render_DrawHomeDoorToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_GROUND_0, $HOME_RENDER_X, $HOME_RENDER_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_GROUND_0, $HOME_RENDER_X - 26, $HOME_RENDER_Y + 54)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_MUR_FOND_0, $HOME_RENDER_X + -2, $HOME_RENDER_Y + -24)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_WALLPAPER_0, $HOME_RENDER_X + 2, $HOME_RENDER_Y - 20)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_CHEVET, $HOME_RENDER_X + 65, $HOME_RENDER_Y - 6)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + -5)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 8)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $HOME_RENDER_X + 117, $HOME_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_CANAPE_1, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_CANAP_SUPER, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_LIT_0, $HOME_RENDER_X + 41, $HOME_RENDER_Y - 7)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ENCADREMENT_PORTE, $HOME_RENDER_X + 21, $HOME_RENDER_Y + 3)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_BASSE_1, $HOME_RENDER_X + 128, $HOME_RENDER_Y + 39)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $HOME_RENDER_X + 93, $HOME_RENDER_Y + 51)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_FLIP, $HOME_RENDER_X + 95, $HOME_RENDER_Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF_FLIP, $HOME_RENDER_X + 101, $HOME_RENDER_Y + 53)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + 61)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 62)

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_MUR_0, $HOME_RENDER_X - 26, $HOME_RENDER_Y + 18)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_WC_1, $HOME_RENDER_X + 157, $HOME_RENDER_Y + 60)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_LAVABO_0, $HOME_RENDER_X + 36, $HOME_RENDER_Y + 46)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_BAIGNOIRE_0, $HOME_RENDER_X - 13, $HOME_RENDER_Y + 48)
    
    ;Render_DrawAssetWorldToGraphics($hGraphics, $XXXXXXXXXXXX, $tempMoveX, $tempMoveY)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_MUR_EXT_0, $HOME_RENDER_X - 26, $HOME_RENDER_Y + 60)

    _GDIPlus_BrushDispose($hBG)
EndFunc

Func Render_DrawHomeDoorToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf

    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_FLIP, $iDoorX, $iDoorY)
EndFunc

Func Render_DrawHomeFrontLayerToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf
EndFunc

Func Scene_HandleHomeRestCouchClick($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf

    Local $iCouchWorldX = $HOME_RENDER_X + 137
    Local $iCouchWorldY = $HOME_RENDER_Y + 21
    Local $iScreenX = Render_WorldToScreenX($iCouchWorldX)
    Local $iScreenY = Render_WorldToScreenY($iCouchWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HOME_CANAPE_0))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HOME_CANAPE_0))
    If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
        Return False
    EndIf

    Return Teacher_StartRestAction()
EndFunc

Func Scene_HandleHomeCorrectCopiesClick($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf

    ; Hitbox sur le bureau (chair + desk + paper) en home : bornes alignees
    ; sur les assets dessines dans Render_DrawHomeToGraphics.
    Local $iDeskWorldX = $HOME_RENDER_X + 93
    Local $iDeskWorldY = $HOME_RENDER_Y + 51
    Local $iScreenX = Render_WorldToScreenX($iDeskWorldX)
    Local $iScreenY = Render_WorldToScreenY($iDeskWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_DESK_FLIP))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_DESK_FLIP))
    If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
        Return False
    EndIf

    Return Teacher_StartCorrectCopiesAction()
EndFunc

Func Scene_HandleHomeShareExperienceClick($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf

    Local $iOrdiWorldX = $HOME_RENDER_X + 124
    Local $iOrdiWorldY = $HOME_RENDER_Y + 8
    Local $iScreenX = Render_WorldToScreenX($iOrdiWorldX)
    Local $iScreenY = Render_WorldToScreenY($iOrdiWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HOME_ORDI))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HOME_ORDI))
    If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
        Return False
    EndIf

    Return Teacher_StartShareExperienceAction()
EndFunc

Func Scene_HandleHomeBedClick($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf

    Local $iBedWorldX = $HOME_RENDER_X + 41
    Local $iBedWorldY = $HOME_RENDER_Y - 7
    Local $iScreenX = Render_WorldToScreenX($iBedWorldX)
    Local $iScreenY = Render_WorldToScreenY($iBedWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HOME_LIT_0))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HOME_LIT_0))
    If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
        Return False
    EndIf

    Return Teacher_StartGoToBedAction()
EndFunc
