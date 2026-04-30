Func Render_DrawHomeToGraphics($hGraphics)
    Local $hBG = Render_CreateSolidBrush(0xFF1F2540)

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBG)

    Render_DrawHomeDoorToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_GROUND_2, $HOME_RENDER_X, $HOME_RENDER_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_GROUND_2, $HOME_RENDER_X - 26, $HOME_RENDER_Y + 54)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_MUR_FOND_1, $HOME_RENDER_X + -2, $HOME_RENDER_Y + -24)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_WALLPAPER_7, $HOME_RENDER_X + 2, $HOME_RENDER_Y - 20)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_CHEVET, $HOME_RENDER_X + 65, $HOME_RENDER_Y - 6)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + -5)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 8)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $HOME_RENDER_X + 117, $HOME_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_CANAPE_2, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_CANAP_SUPER, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_LIT_5, $HOME_BED_X, $HOME_BED_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ENCADREMENT_PORTE, $HOME_RENDER_X + 21, $HOME_RENDER_Y + 3)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_BASSE_3, $HOME_RENDER_X + 128, $HOME_RENDER_Y + 39)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $HOME_RENDER_X + 93, $HOME_RENDER_Y + 51)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_FLIP, $HOME_RENDER_X + 95, $HOME_RENDER_Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF_FLIP, $HOME_RENDER_X + 101, $HOME_RENDER_Y + 53)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + 61)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 62)

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_MUR_1, $HOME_RENDER_X - 26, $HOME_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_WC_2, $HOME_RENDER_X + 157, $HOME_RENDER_Y + 60)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_LAVABO_1, $HOME_RENDER_X + 36, $HOME_RENDER_Y + 46)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_BAIGNOIRE_2, $HOME_RENDER_X - 13, $HOME_RENDER_Y + 50)
    
    ;Render_DrawAssetWorldToGraphics($hGraphics, $XXXXXXXXXXXX, $tempMoveX, $tempMoveY)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_BASSE_LAMPE, $HOME_DESK_CHAIR_X - 4, $HOME_DESK_CHAIR_Y - 32)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $HOME_COMPUTER_X - 4, $HOME_COMPUTER_Y - 4)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ORDI, $HOME_COMPUTER_X, $HOME_COMPUTER_Y)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $HOME_DESK_CHAIR_X - 2, $HOME_DESK_CHAIR_Y - 12)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CANAPE2_FLIP, $HOME_COUCH_X - 12, $HOME_COUCH_Y - 16)
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_BASSE, $HOME_COUCH_X + 22, $HOME_COUCH_Y + 4)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_MUR_EXT_1, $HOME_RENDER_X - 26, $HOME_RENDER_Y + 60)

    _GDIPlus_BrushDispose($hBG)
EndFunc

Func Render_DrawHomeDoorToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf

    Local $iDoorX = $HOME_DOOR_X - 18
    Local $iDoorY = $HOME_DOOR_Y - 28
    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_FLIP, $iDoorX, $iDoorY)
EndFunc

Func Render_DrawHomeFrontLayerToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf
EndFunc
