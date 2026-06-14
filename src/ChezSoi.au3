#include-once

; Écran « Chez soi » (issue #249).
; Vue read-only de la home (décor seul : ni James, ni glow, ni HUD) accompagnée
; de la liste des déblocages du joueur sous forme d'onglets :
;   - « Compétences »          : grille des skills actifs + passifs (état possédé)
;   - « Objets de collection »  : onglet présent mais sans contenu pour l'instant
; Accessible via le bandeau supérieur (#247, entrée « Chez soi ») ; retour au jeu
; via l'entrée « Jouer ». Aucun input de jeu n'est pris pendant l'écran.

Global Enum _
        $CHEZ_SOI_TAB_COMPETENCES = 0, _
        $CHEZ_SOI_TAB_COLLECTION
Global Const $CHEZ_SOI_COLLECTION_TOTAL = 211
; Défilement supplémentaire autorisé sous le bas du contenu.
Global Const $CHEZ_SOI_EXTRA_BOTTOM_SCROLL = 100

Global $g_bChezSoiActive = False
Global $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES
Global $g_hChezSoiHomeBitmap = 0
; Hit-rects des onglets (x, y, w, h), recalcules a chaque rendu.
Global $g_aChezSoiTabRects[2][4]
; Defilement vertical : le home est rendu a sa taille native (680x390), donc le
; contenu depasse la zone papier et doit pouvoir defiler.
Global $g_iChezSoiScrollY = 0
Global $g_iChezSoiMaxScrollY = 0

Func ChezSoi_IsActive()
    Return $g_bChezSoiActive
EndFunc

Func ChezSoi_Enter()
    If $g_bChezSoiActive Then
        Return
    EndIf
    ChezSoi_BuildHomeBitmap()
    $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES
    $g_iChezSoiScrollY = 0
    $g_bChezSoiActive = True
EndFunc

Func ChezSoi_Exit()
    If Not $g_bChezSoiActive Then
        Return
    EndIf
    $g_bChezSoiActive = False
    If $g_hChezSoiHomeBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hChezSoiHomeBitmap)
        $g_hChezSoiHomeBitmap = 0
    EndIf
EndFunc

; === Capture read-only de la home ==========================================
; Rend une fois la pièce home (décor uniquement) dans un bitmap reutilise chaque
; frame. On bascule temporairement le contexte de scène en home (sans les effets
; de bord de Scene_SetActiveScene) puis on restaure l'état exact.
Func ChezSoi_BuildHomeBitmap()
    If $g_hChezSoiHomeBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hChezSoiHomeBitmap)
        $g_hChezSoiHomeBitmap = 0
    EndIf

    Local $tSceneSave = $g_tScene
    Local $tCameraSave = $g_tCamera
    Local $hSaveGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iSaveW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iSaveH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iSaveWorldViewH = $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    ; Contexte home manuel (pas de Scene_SetActiveScene : il muterait la mission).
    Scene_ApplyHomeLayout($g_tScene)
    Scene_SyncCameraWorldBounds()

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        $g_tScene = $tSceneSave
        $g_tCamera = $tCameraSave
        Return
    EndIf
    Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hGfx = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        $g_tScene = $tSceneSave
        $g_tCamera = $tCameraSave
        Return
    EndIf
    _GDIPlus_GraphicsSetInterpolationMode($hGfx, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGfx, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hGfx, $TEXT_RENDER_HINT)

    ; Rediriger le rendu monde vers le bitmap (mêmes dimensions que la game-view).
    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hGfx
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $GAME_VIEW_HEIGHT
    $g_tEngine[$ENGINE_GAME_VIEW_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($g_tEngine[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)

    ; Caméra : cadrage « repos » centré sur la pièce (cf. Camera_Update).
    Local $iViewWidth = $GAME_VIEW_WIDTH
    Local $iMaxCameraX = $g_tCamera[$CAMERA_WORLD_WIDTH] - Int($iViewWidth / $WORLD_RENDER_SCALE)
    Local $iMaxCameraY = $g_tCamera[$CAMERA_WORLD_HEIGHT] - $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]
    If $iMaxCameraX < 0 Then $iMaxCameraX = 0
    If $iMaxCameraY < 0 Then $iMaxCameraY = 0
    Local $iCamX = $g_tScene[$SCENE_ROOM_CENTER_X] - Int(($iViewWidth / $WORLD_RENDER_SCALE) / 2) + 12
    Local $iCamY = $g_tScene[$SCENE_ROOM_CENTER_Y] - Int($g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] / 2) - 21
    If $iCamX < 0 Then $iCamX = 0
    If $iCamX > $iMaxCameraX Then $iCamX = $iMaxCameraX
    If $iCamY < 0 Then $iCamY = 0
    If $iCamY > $iMaxCameraY Then $iCamY = $iMaxCameraY
    $g_tCamera[$CAMERA_X] = $iCamX
    $g_tCamera[$CAMERA_Y] = $iCamY
    $g_tCamera[$CAMERA_TARGET_X] = $iCamX
    $g_tCamera[$CAMERA_TARGET_Y] = $iCamY
    $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = 0
    $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = 0

    ChezSoi_DrawHomeRoomToGraphics($hGfx)

    ; Restauration de l'état moteur / scène / caméra.
    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hSaveGfx
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iSaveW
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iSaveH
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = $iSaveWorldViewH
    $g_tScene = $tSceneSave
    $g_tCamera = $tCameraSave
    RenderOutGameUi_UpdateLayout()

    _GDIPlus_GraphicsDispose($hGfx)
    $g_hChezSoiHomeBitmap = $hBitmap
EndFunc

; Décor home complet sans James, sans glow, sans HUD. Reprend les mêmes assets et
; offsets que RenderHome.au3 (DrawHomeToGraphics / DrawHomeInteractiveGlows /
; DrawHomeSdbWallToGraphics / DrawHomeFrontLayerToGraphics), glows omis.
Func ChezSoi_DrawHomeRoomToGraphics($hGraphics)
    Local $hBG = Render_CreateSolidBrush(0xFF1F2540)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBG)
    _GDIPlus_BrushDispose($hBG)

    ; Base de la pièce.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_1, $HOME_RENDER_X + 8, $HOME_RENDER_Y + 5)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_GROUND_1, $HOME_RENDER_X, $HOME_RENDER_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_GROUND_2, $HOME_RENDER_X - 26, $HOME_RENDER_Y + 54)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_MUR_FOND_1, $HOME_RENDER_X - 2, $HOME_RENDER_Y - 24)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_WALLPAPER_2, $HOME_RENDER_X + 2, $HOME_RENDER_Y - 20)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_CHEVET, $HOME_RENDER_X + 65, $HOME_RENDER_Y - 6)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y - 5)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 8)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_LIT_5, $HOME_RENDER_X + 41, $HOME_RENDER_Y - 7)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ENCADREMENT_PORTE, $HOME_RENDER_X + 21, $HOME_RENDER_Y + 3)

    ; Mobilier (canapé, table basse, ordinateur) sans les glows.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_CANAPE_2, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_CANAP_SUPER, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    Render_DrawHomeCoffeeTableToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8)

    ; Bureau + salle de bain (mur SDB) sans glow.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $HOME_RENDER_X + 93, $HOME_RENDER_Y + 51)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_FLIP, $HOME_RENDER_X + 95, $HOME_RENDER_Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF_FLIP, $HOME_RENDER_X + 101, $HOME_RENDER_Y + 53)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + 61)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 62)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_MUR_1, $HOME_SDB_MUR_RENDER_X, $HOME_SDB_MUR_RENDER_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_WC_2, $HOME_RENDER_X + 157, $HOME_RENDER_Y + 60)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_LAVABO_1, $HOME_RENDER_X + 36, $HOME_RENDER_Y + 46)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_APPART_BAIGNOIRE_2, $HOME_RENDER_X - 13, $HOME_RENDER_Y + 48)

    ; Couche avant.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_SDB_MUR_EXT_1, $HOME_SDB_MUR_EXT_RENDER_X, $HOME_SDB_MUR_EXT_RENDER_Y)
EndFunc

; === Données de déblocage ===================================================

Func ChezSoi_GetCompetenceTotal()
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()
    Return UBound($g_aSkillChoiceGridActives) + UBound($g_aPassiveSkillDefs)
EndFunc

Func ChezSoi_GetCompetenceOwned()
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()
    Local $iOwned = 0
    For $i = 0 To UBound($g_aSkillChoiceGridActives) - 1
        If Skills_IsUnlocked(Int($g_aSkillChoiceGridActives[$i])) Then
            $iOwned += 1
        EndIf
    Next
    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        If SkillChoice_IsPassiveSkillOwned(Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID])) Then
            $iOwned += 1
        EndIf
    Next
    Return $iOwned
EndFunc

Func ChezSoi_GetCollectionOwned()
    Local $iOwned = 0
    For $i = 0 To UBound($g_aProfCollectibles) - 1
        If Int($g_aProfCollectibles[$i]) > 0 Then
            $iOwned += 1
        EndIf
    Next
    Return $iOwned
EndFunc

; === Rendu de l'écran =======================================================

; Mise en page commune (mesure + dessin) : positions en coordonnées « page »
; (y=0 = haut de l'écran), identiques que l'on mesure ou que l'on dessine.
Func ChezSoi_GetLayout(ByRef $iInnerX, ByRef $iInnerW, ByRef $iSidebarW, ByRef $iHomeX, ByRef $iBaseY)
    Local $iPad = 16
    $iInnerX = $OUT_UI_PAPER_X + $iPad
    $iInnerW = $OUT_UI_PAPER_W - (2 * $iPad)
    $iBaseY = $OUT_UI_PAPER_Y + $iPad
    $iSidebarW = 240
    $iHomeX = $iInnerX + $iSidebarW + 18
EndFunc

; Bas absolu (en coordonnées page) du contenu de l'onglet actif.
Func ChezSoi_GetContentBottom()
    Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
    ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)
    Local $iHomeH = 24 + $GAME_VIEW_HEIGHT
    Local $iTabsY = $iBaseY + $iHomeH + 16
    Local $iContentY = $iTabsY + 38
    Local $iGridH = 0
    If $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES Then
        ; La colonne onglets/grille fait la largeur de la zone de jeu.
        $iGridH = ChezSoi_GetCompetenceGridHeight($GAME_VIEW_WIDTH)
    EndIf
    Return $iContentY + $iGridH + 16
EndFunc

; Rendu identique à l'écran de choix de mission : le contenu est dessiné dans un
; bitmap de page (plus haut que l'écran), dont on blitte la tranche visible selon
; le défilement, puis on dessine une scrollbar à droite.
Func ChezSoi_Render()
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    _GDIPlus_GraphicsClear($hGfx, $BG_COLOR)
    ; Fond bois + décorations : fixes derrière la page défilante.
    RenderOutGameUi_DrawBackground($hGfx)

    Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
    ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)

    Local $iContentBottom = ChezSoi_GetContentBottom()
    ; On autorise $CHEZ_SOI_EXTRA_BOTTOM_SCROLL px de défilement sous le contenu.
    Local $iPageH = $iContentBottom + $CHEZ_SOI_EXTRA_BOTTOM_SCROLL
    If $iPageH < $iLogicalH Then $iPageH = $iLogicalH

    $g_iChezSoiMaxScrollY = $iPageH - $iLogicalH
    If $g_iChezSoiMaxScrollY < 0 Then $g_iChezSoiMaxScrollY = 0
    ChezSoi_ClampScroll()

    Local $hPage = _GDIPlus_BitmapCreateFromScan0($iLogicalW, $iPageH, $GDIP_PXF32PARGB)
    If $hPage = 0 Then
        Return
    EndIf
    Local $hPageGfx = _GDIPlus_ImageGetGraphicsContext($hPage)
    If $hPageGfx = 0 Then
        _GDIPlus_BitmapDispose($hPage)
        Return
    EndIf
    _GDIPlus_GraphicsSetInterpolationMode($hPageGfx, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hPageGfx, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hPageGfx, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hPageGfx, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hPageGfx, 0x00000000)

    ; Papier étendu à la hauteur du contenu.
    RenderOutGameUi_TileAsset($hPageGfx, $ASSET_WWW_PAPER, $OUT_UI_PAPER_X, $OUT_UI_PAPER_Y, $OUT_UI_PAPER_W, $iContentBottom - $OUT_UI_PAPER_Y)

    ; Le bandeau supérieur est dessiné dans la page : il défile avec le contenu.
    RenderOutGameUi_DrawTopBar($hPageGfx)

    ChezSoi_DrawSidebar($hPageGfx, $iInnerX, $iBaseY, $iSidebarW)
    Local $iHomeH = ChezSoi_DrawHomePanel($hPageGfx, $iHomeX, $iBaseY)

    ; Onglets + grille : alignés sous le home, à la largeur de la zone de jeu.
    Local $iTabsY = $iBaseY + $iHomeH + 16
    ChezSoi_DrawTabs($hPageGfx, $iHomeX, $iTabsY, $GAME_VIEW_WIDTH)

    Local $iContentY = $iTabsY + 38
    If $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES Then
        ChezSoi_DrawCompetenceGrid($hPageGfx, $iHomeX, $iContentY, $GAME_VIEW_WIDTH)
    EndIf

    ; Blit de la tranche visible (comme RenderOutGameUi_DrawMissionChoicePage).
    _GDIPlus_GraphicsDrawImageRectRect($hGfx, $hPage, 0, $g_iChezSoiScrollY, $iLogicalW, $iLogicalH, 0, 0, $iLogicalW, $iLogicalH)
    _GDIPlus_GraphicsDispose($hPageGfx)
    _GDIPlus_BitmapDispose($hPage)

    ; Les hit-rects (onglets + bandeau) passent en coordonnées écran.
    For $i = 0 To 1
        $g_aChezSoiTabRects[$i][1] = Int($g_aChezSoiTabRects[$i][1]) - $g_iChezSoiScrollY
    Next
    For $i = 0 To $OUT_UI_TOPBAR_ICON_COUNT - 1
        $g_aOutUiTopBarIconRects[$i][1] = Int($g_aOutUiTopBarIconRects[$i][1]) - $g_iChezSoiScrollY
    Next

    ChezSoi_DrawScrollBar($hGfx)
EndFunc

Func ChezSoi_ClampScroll()
    If $g_iChezSoiScrollY < 0 Then $g_iChezSoiScrollY = 0
    If $g_iChezSoiScrollY > $g_iChezSoiMaxScrollY Then $g_iChezSoiScrollY = $g_iChezSoiMaxScrollY
EndFunc

; Scrollbar verticale à droite, calquée sur RenderOutGameUi_DrawMissionChoiceScrollBar.
Func ChezSoi_DrawScrollBar($hGfx)
    If $g_iChezSoiMaxScrollY <= 0 Then
        Return
    EndIf
    Local $iTrackW = 5
    Local $iTrackX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTrackW - $OUT_UI_MISSION_CHOICE_SCROLLBAR_RIGHT_PAD
    Local $iTrackY = $OUT_UI_PAPER_Y
    Local $iTrackH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $OUT_UI_PAPER_Y
    Local $iContentH = $g_iChezSoiMaxScrollY + $iTrackH
    Local $iThumbH = Int(($iTrackH * $iTrackH) / $iContentH)
    If $iThumbH < 28 Then $iThumbH = 28
    If $iThumbH > $iTrackH Then $iThumbH = $iTrackH

    Local $iThumbTravel = $iTrackH - $iThumbH
    Local $iThumbY = $iTrackY
    If $iThumbTravel > 0 Then
        $iThumbY += Int(($iThumbTravel * $g_iChezSoiScrollY) / $g_iChezSoiMaxScrollY)
    EndIf

    RenderOutGameUi_FillRect($hGfx, $iTrackX, $iTrackY, $iTrackW, $iTrackH, 0x33258695)
    RenderOutGameUi_FillRect($hGfx, $iTrackX, $iThumbY, $iTrackW, $iThumbH, 0xFF258695)
EndFunc

; Molette : défile le contenu de l'écran Chez soi. Retourne True si consommé.
Func ChezSoi_HandleScroll($iWheelDelta)
    If Not $g_bChezSoiActive Then
        Return False
    EndIf
    Local $iStep = 48
    If $iWheelDelta > 0 Then
        $g_iChezSoiScrollY -= $iStep
    Else
        $g_iChezSoiScrollY += $iStep
    EndIf
    ChezSoi_ClampScroll()
    Return True
EndFunc

Func ChezSoi_DrawSidebar($hGfx, $iX, $iY, $iW)
    Local $iLevel = Int($g_tScene[$SCENE_PROF_LEVEL])
    RenderOutGameUi_DrawText($hGfx, "Niveau " & $iLevel, $iX, $iY, 12, $SKILL_CHOICE_TITLE_COLOR, True, $iW, 18)

    Local $iBarY = $iY + 22
    Local $iBarH = 12
    Local $iReq = Progression_GetXpRequiredForLevel($iLevel)
    Local $fFrac = 0
    If $iReq > 0 Then
        $fFrac = Int($g_tScene[$SCENE_PROF_XP]) / $iReq
    EndIf
    If $fFrac < 0 Then $fFrac = 0
    If $fFrac > 1 Then $fFrac = 1
    RenderOutGameUi_FillRect($hGfx, $iX, $iBarY, $iW, $iBarH, 0xFFDCDCF6)
    RenderOutGameUi_FillRect($hGfx, $iX, $iBarY, Int($iW * $fFrac), $iBarH, 0xFFEF6F32)
    RenderOutGameUi_DrawRect($hGfx, $iX, $iBarY, $iW, $iBarH, 0xFF4E787A)

    Local $iAsstY = $iBarY + $iBarH + 18
    RenderOutGameUi_DrawText($hGfx, "Assistants", $iX, $iAsstY, 11, $SKILL_CHOICE_TITLE_COLOR, True, $iW, 16)

    Local $iIconBox = 40
    Local $iIconGap = 6
    Local $iPerRow = Int(($iW + $iIconGap) / ($iIconBox + $iIconGap))
    If $iPerRow < 1 Then $iPerRow = 1
    Local $iIconY0 = $iAsstY + 20
    For $i = 0 To 7
        Local $iCol = Mod($i, $iPerRow)
        Local $iRow = Int($i / $iPerRow)
        Local $iIx = $iX + ($iCol * ($iIconBox + $iIconGap))
        Local $iIy = $iIconY0 + ($iRow * ($iIconBox + $iIconGap))
        ChezSoi_DrawAssetFit($hGfx, Teacher_GetAssistantAssetByRosterIndex($i), $iIx, $iIy, $iIconBox, $iIconBox)
    Next
EndFunc

; Panneau home : titre + bitmap du décor à sa taille native (même format que le
; rendu du jeu : $GAME_VIEW_WIDTH x $GAME_VIEW_HEIGHT, sans réduction).
; Retourne la hauteur totale occupée (titre inclus).
Func ChezSoi_DrawHomePanel($hGfx, $iX, $iY)
    Local $sTitle = "Chez vous"
    RenderOutGameUi_DrawText($hGfx, $sTitle, $iX, $iY, 13, $SKILL_CHOICE_TEXT_COLOR, True, $GAME_VIEW_WIDTH, 20)

    Local $iPanelW = $GAME_VIEW_WIDTH
    Local $iPanelH = $GAME_VIEW_HEIGHT
    Local $iPanelY = $iY + 24

    RenderOutGameUi_DrawRect($hGfx, $iX - 2, $iPanelY - 2, $iPanelW + 4, $iPanelH + 4, 0xFF4E787A)
    If $g_hChezSoiHomeBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hChezSoiHomeBitmap, $iX, $iPanelY, $iPanelW, $iPanelH)
    EndIf

    Return 24 + $iPanelH
EndFunc

Func ChezSoi_DrawTabs($hGfx, $iX, $iY, $iW)
    Local $iTabH = 30
    Local $iGap = 8
    Local $iTabW = Int(($iW - $iGap) / 2)

    Local $aLabels[2]
    $aLabels[$CHEZ_SOI_TAB_COMPETENCES] = "Compétences " & ChezSoi_GetCompetenceOwned() & "/" & ChezSoi_GetCompetenceTotal()
    $aLabels[$CHEZ_SOI_TAB_COLLECTION] = "Objets de collection " & ChezSoi_GetCollectionOwned() & "/" & $CHEZ_SOI_COLLECTION_TOTAL

    For $i = 0 To 1
        Local $iTabX = $iX + ($i * ($iTabW + $iGap))
        Local $bActive = ($g_iChezSoiTab = $i)
        Local $iBg = ($bActive ? 0xFF085663 : 0xFFB9C7C9)
        Local $iFg = ($bActive ? 0xFFFFFFFF : 0xFF4E787A)
        RenderOutGameUi_FillRect($hGfx, $iTabX, $iY, $iTabW, $iTabH, $iBg)
        Local $iTw = RenderOutGameUi_MeasureTextWidth($hGfx, $aLabels[$i], 10, True)
        RenderOutGameUi_DrawText($hGfx, $aLabels[$i], $iTabX + Int(($iTabW - $iTw) / 2), $iY + 8, 10, $iFg, True, $iTw + 8, 16)

        $g_aChezSoiTabRects[$i][0] = $iTabX
        $g_aChezSoiTabRects[$i][1] = $iY
        $g_aChezSoiTabRects[$i][2] = $iTabW
        $g_aChezSoiTabRects[$i][3] = $iTabH
    Next
EndFunc

; Nombre de colonnes de la grille pour une largeur donnée.
Func ChezSoi_GetGridCols($iW)
    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iCols = Int(($iW + $SKILL_CHOICE_GRID_ICON_GAP) / $iStep)
    If $iCols < 1 Then
        $iCols = 1
    EndIf
    Return $iCols
EndFunc

; Hauteur (mesure seule) de la grille des compétences pour une largeur donnée.
Func ChezSoi_GetCompetenceGridHeight($iW)
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()
    Local $iTotal = UBound($g_aSkillChoiceGridActives) + UBound($g_aPassiveSkillDefs)
    If $iTotal < 1 Then
        Return 0
    EndIf
    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iCols = ChezSoi_GetGridCols($iW)
    Local $iRows = Int(($iTotal + $iCols - 1) / $iCols)
    Return ($iRows * $iStep) - $SKILL_CHOICE_GRID_ICON_GAP
EndFunc

; Grille de toutes les compétences (actives puis passives), colonnes calculées
; selon la largeur disponible. Réutilise l'affichage par état de SkillChoice.
Func ChezSoi_DrawCompetenceGrid($hGfx, $iX, $iY, $iW)
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()

    Local $iActiveCount = UBound($g_aSkillChoiceGridActives)
    Local $iPassiveCount = UBound($g_aPassiveSkillDefs)
    Local $iTotal = $iActiveCount + $iPassiveCount
    If $iTotal < 1 Then
        Return 0
    EndIf

    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iCols = Int(($iW + $SKILL_CHOICE_GRID_ICON_GAP) / $iStep)
    If $iCols < 1 Then
        $iCols = 1
    EndIf

    For $i = 0 To $iTotal - 1
        Local $iIconX = $iX + (Mod($i, $iCols) * $iStep)
        Local $iIconY = $iY + (Int($i / $iCols) * $iStep)
        If $i < $iActiveCount Then
            Local $iSkillId = Int($g_aSkillChoiceGridActives[$i])
            Local $iAsset = -1
            Local $iSkillIndex = Skills_GetIndexById($iSkillId)
            If $iSkillIndex >= 0 Then
                $iAsset = Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ASSET_ID])
            EndIf
            SkillChoice_DrawGridSkillIcon($hGfx, $SKILL_CHOICE_TYPE_ACTIVE, $iSkillId, $iAsset, Skills_IsUnlocked($iSkillId), $iIconX, $iIconY)
        Else
            Local $iPassiveId = Int($g_aPassiveSkillDefs[$i - $iActiveCount][$PASSIVE_DEF_ID])
            SkillChoice_DrawGridSkillIcon($hGfx, $SKILL_CHOICE_TYPE_PASSIVE, $iPassiveId, $ASSET_SKILL_PASSIVE_0 + $iPassiveId, SkillChoice_IsPassiveSkillOwned($iPassiveId), $iIconX, $iIconY)
        EndIf
    Next

    Local $iRows = Int(($iTotal + $iCols - 1) / $iCols)
    Return ($iRows * $iStep) - $SKILL_CHOICE_GRID_ICON_GAP
EndFunc

; Dessine un asset mis à l'échelle pour tenir dans une boîte en préservant son
; ratio (les sprites d'assistants ne sont pas carrés).
Func ChezSoi_DrawAssetFit($hGfx, $iAsset, $iBoxX, $iBoxY, $iBoxW, $iBoxH)
    If $iAsset < 0 Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iSrcW = Render_GetAssetWidth($iAsset)
    Local $iSrcH = Render_GetAssetHeight($iAsset)
    If $iSrcW < 1 Or $iSrcH < 1 Then
        Return
    EndIf
    Local $fScale = $iBoxW / $iSrcW
    If ($iBoxH / $iSrcH) < $fScale Then
        $fScale = $iBoxH / $iSrcH
    EndIf
    Local $iDrawW = Int($iSrcW * $fScale)
    Local $iDrawH = Int($iSrcH * $fScale)
    Local $iDrawX = $iBoxX + Int(($iBoxW - $iDrawW) / 2)
    Local $iDrawY = $iBoxY + Int(($iBoxH - $iDrawH) / 2)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$iAsset], $iDrawX, $iDrawY, $iDrawW, $iDrawH)
EndFunc

; === Entrée souris ==========================================================
; Retourne True si le clic est consommé.
Func ChezSoi_HandleClick($iMouseX, $iMouseY)
    For $i = 0 To 1
        Local $iX = Int($g_aChezSoiTabRects[$i][0])
        Local $iY = Int($g_aChezSoiTabRects[$i][1])
        Local $iW = Int($g_aChezSoiTabRects[$i][2])
        Local $iH = Int($g_aChezSoiTabRects[$i][3])
        If $iW <= 0 Or $iH <= 0 Then
            ContinueLoop
        EndIf
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
            $g_iChezSoiTab = $i
            Return True
        EndIf
    Next
    Return False
EndFunc
