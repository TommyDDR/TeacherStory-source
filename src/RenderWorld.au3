; Marge du cache statique (en pixels monde) : le bitmap statique (et le
; foreground ecole) est rendu avec ce debord de chaque cote, puis blitte
; decale du delta camera. Pendant un pan (traveling d'entree en cours,
; offset manuel), le rebuild complet (~11 ms en ecole) ne se declenche donc
; que quand le pan sort de la marge, au lieu de chaque pixel de camera
; (issue #565). Les bitmaps sont crees a la taille fenetre (plus grands que
; la game view) : la marge tient dans l'espace deja alloue.
Global Const $STATIC_SCENE_PAD_WORLD_X = 128
Global Const $STATIC_SCENE_PAD_WORLD_Y = 64
; Numero de la derniere cuisson de la couche statique : les calques qui en
; derivent (lumieres en overlay, LightLayers.au3) se refont quand il change.
Global $g_iStaticSceneBuildId = 0
; ============================================================================
; Coupe du decor des salles en deux passes (US #830)
; ----------------------------------------------------------------------------
; La salle active forme un BLOC : son plan (sol, estrade, mur-salle-X, porte,
; murs, mobilier) garde son ordre interne et n'est jamais redessine. Pour que
; James et le livreur puissent marcher DERRIERE ce bloc quand ils sont dans le
; couloir, le decor est simplement coupe en deux au bord du bloc :
;   BEFORE_ACTIVE = tout ce qui precede le plan de la salle active, couloir de
;                   cette salle compris ;
;   FROM_ACTIVE   = le plan de la salle active et tout ce qui suit.
; Les acteurs du couloir sont dessines entre les deux (cf. Render_DrawScene).
;
; Chaque element du decor est classe par (rang de salle, "pre") : "pre" = il est
; dessine AVANT le plan de sa salle (couloir, mur avant de la salle precedente),
; il part donc dans la passe BEFORE quand c'est la salle active.
; Cf. Render_ShouldDrawRoomBlock / Render_DrawRoomsToGraphics.
Global Enum _
        $ROOMS_SPLIT_ALL = 0, _
        $ROOMS_SPLIT_BEFORE_ACTIVE, _
        $ROOMS_SPLIT_FROM_ACTIVE
; Pendant la reconstruction des couches cachees (statique / foreground), le
; mur avant de la classe ACTIVE (celui au trou suiveur autour de James) n'y
; est pas peint : il est dessine par frame via
; Render_DrawActiveRoomMaskedWallOverlay, pour que la position de James
; n'invalide plus tout le cache statique (issue #565).
Global $g_bRenderSkipActiveMaskedWall = False

; Calques "mobilier" par scene (issue #565) : groupes de decor non animes de
; la home (groupe mur SdB) et de la salle des profs (bloc reunion = calque A,
; trio avant = calque B), reconstruits avec la scene statique au meme
; origin/marge et blittes chaque frame a leur position d'origine dans la
; sequence de dessin. Les glows pulses restent dessines par frame, objet
; redessine par-dessus. Crees paresseusement a la premiere reconstruction.
Func Render_EnsureSceneFurnitureLayers()
    Local $iWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    If $iWidth < 1 Or $iHeight < 1 Then
        Return False
    EndIf

    If $g_hSceneFurnitureLayerABitmap <> 0 And $g_hSceneFurnitureLayerBBitmap <> 0 And _
            $g_iSceneFurnitureLayerWidth = $iWidth And $g_iSceneFurnitureLayerHeight = $iHeight Then
        Return True
    EndIf

    Render_DisposeSceneFurnitureLayers()

    $g_hSceneFurnitureLayerABitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $g_hSceneFurnitureLayerAGraphics)
    $g_hSceneFurnitureLayerBBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $g_hSceneFurnitureLayerBGraphics)
    If $g_hSceneFurnitureLayerAGraphics = 0 Or $g_hSceneFurnitureLayerBGraphics = 0 Then
        Render_DisposeSceneFurnitureLayers()
        Return False
    EndIf

    ; NearestNeighbor obligatoire : les assets sont dessines dans les calques a
    ; l'echelle WORLD_RENDER_SCALE ; l'interpolation bilineaire par defaut de
    ; GDI+ rendait le pixel art flou (murs SdB / salle des profs, issue #573).
    _GDIPlus_GraphicsSetInterpolationMode($g_hSceneFurnitureLayerAGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hSceneFurnitureLayerAGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hSceneFurnitureLayerAGraphics, 0)
    _GDIPlus_GraphicsSetInterpolationMode($g_hSceneFurnitureLayerBGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hSceneFurnitureLayerBGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hSceneFurnitureLayerBGraphics, 0)

    $g_iSceneFurnitureLayerWidth = $iWidth
    $g_iSceneFurnitureLayerHeight = $iHeight
    Return True
EndFunc

Func Render_DisposeSceneFurnitureLayers()
    If $g_hSceneFurnitureLayerAGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hSceneFurnitureLayerAGraphics)
        $g_hSceneFurnitureLayerAGraphics = 0
    EndIf
    If $g_hSceneFurnitureLayerABitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hSceneFurnitureLayerABitmap)
        $g_hSceneFurnitureLayerABitmap = 0
    EndIf
    If $g_hSceneFurnitureLayerBGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hSceneFurnitureLayerBGraphics)
        $g_hSceneFurnitureLayerBGraphics = 0
    EndIf
    If $g_hSceneFurnitureLayerBBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hSceneFurnitureLayerBBitmap)
        $g_hSceneFurnitureLayerBBitmap = 0
    EndIf
    $g_iSceneFurnitureLayerWidth = 0
    $g_iSceneFurnitureLayerHeight = 0
EndFunc

; Blitte un calque mobilier a l'offset du statique. Renvoie False si le calque
; n'existe pas (l'appelant retombe alors sur le dessin direct).
Func Render_DrawSceneFurnitureLayerToGraphics($hGraphics, $hLayerBitmap)
    If $hLayerBitmap = 0 Then
        Return False
    EndIf

    Local $iOffsetX = 0
    Local $iOffsetY = 0
    Render_GetStaticSceneBlitOffset($iOffsetX, $iOffsetY)
    _GDIPlus_GraphicsDrawImage($hGraphics, $hLayerBitmap, $iOffsetX, $iOffsetY)
    Return True
EndFunc

Func Render_RebuildStaticScene()
    If $g_tEngine[$ENGINE_STATIC_GFX] = 0 Then
        Return
    EndIf

    ; Repere decale : camera reculee de la marge + bornes logiques elargies,
    ; pour que WorldToScreen et le culling remplissent tout le bitmap a marge.
    Local $fSavedCameraX = $g_tCamera[$CAMERA_X]
    Local $fSavedCameraY = $g_tCamera[$CAMERA_Y]
    Local $iSavedLogicalWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iSavedLogicalHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iSavedWorldViewHeight = $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]
    Local $iOriginCameraX = Render_GetSnappedCameraX()
    Local $iOriginCameraY = Render_GetSnappedCameraY()
    $g_tCamera[$CAMERA_X] = $iOriginCameraX - $STATIC_SCENE_PAD_WORLD_X
    $g_tCamera[$CAMERA_Y] = $iOriginCameraY - $STATIC_SCENE_PAD_WORLD_Y
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] += 2 * Render_ScaledOffset($STATIC_SCENE_PAD_WORLD_X)
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] += 2 * Render_ScaledOffset($STATIC_SCENE_PAD_WORLD_Y)
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] += 2 * $STATIC_SCENE_PAD_WORLD_Y
    $g_bRenderSkipActiveMaskedWall = True
    ; La couche statique va changer : sa fusion avec la salle active est perimee
    ; jusqu'a ce que la branche « ecole » ci-dessous la refasse.
    $g_bSchoolStaticMergedReady = False

    ; Maison et salle des profs : la couche est cuite sans fond, le plasma de
    ; l'original passe dessous a chaque image (OffClassAmbience, issue #1177).
    If OffClassAmbience_IsActive() Then
        _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_STATIC_GFX], 0x00000000)
    Else
        _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_STATIC_GFX], $BG_COLOR)
        Render_DrawWorldBackdropToGraphics($g_tEngine[$ENGINE_STATIC_GFX])
    EndIf
    If Scene_IsStaffRoom() Then
        Render_DrawStaffRoomToGraphics($g_tEngine[$ENGINE_STATIC_GFX])
        If Render_EnsureSceneFurnitureLayers() Then
            _GDIPlus_GraphicsClear($g_hSceneFurnitureLayerAGraphics, 0x00000000)
            Render_DrawStaffRoomMeetingBlockToGraphics($g_hSceneFurnitureLayerAGraphics)
            _GDIPlus_GraphicsClear($g_hSceneFurnitureLayerBGraphics, 0x00000000)
            Render_DrawStaffRoomFrontTrioToGraphics($g_hSceneFurnitureLayerBGraphics)
        EndIf
    ElseIf Scene_IsHome() Then
        Render_DrawHomeToGraphics($g_tEngine[$ENGINE_STATIC_GFX])
        If Render_EnsureSceneFurnitureLayers() Then
            _GDIPlus_GraphicsClear($g_hSceneFurnitureLayerAGraphics, 0x00000000)
            Render_DrawHomeSdbWallFurnitureToGraphics($g_hSceneFurnitureLayerAGraphics)
            ; Murs et sanitaires de la SdB a part (issue #1386) : pleins derriere
            ; James, troues autour de lui devant.
            _GDIPlus_GraphicsClear($g_hSceneFurnitureLayerBGraphics, 0x00000000)
            Render_DrawHomeSdbWallRoomToGraphics($g_hSceneFurnitureLayerBGraphics)
        EndIf
        ; Decoration changee : la source du mur troue est perimee.
        If HomeDeco_IsStaticDirty() Then Render_DisposeActiveRoomMaskedWallCache()
    Else
        ; Le decor des salles est coupe en deux (US #830) : le statique s'arrete
        ; au couloir de la salle active, le bloc de la salle active part dans son
        ; propre calque. Les acteurs du couloir se glissent entre les deux blits.
        ; Sans le calque (allocation echouee) le statique reprend tout le decor,
        ; comme avant : on perd seulement le passage derriere le mur.
        Local $bActiveRoomLayer = ($g_hSchoolActiveRoomBitmap <> 0 And $g_hSchoolActiveRoomGraphics <> 0)
        Render_DrawRoomsToGraphics($g_tEngine[$ENGINE_STATIC_GFX], False, Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) + 1, _
                ($bActiveRoomLayer ? $ROOMS_SPLIT_BEFORE_ACTIVE : $ROOMS_SPLIT_ALL))
        If $bActiveRoomLayer Then
            _GDIPlus_GraphicsClear($g_hSchoolActiveRoomGraphics, 0x00000000)
            Render_DrawRoomsToGraphics($g_hSchoolActiveRoomGraphics, False, Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) + 1, _
                    $ROOMS_SPLIT_FROM_ACTIVE)
        EndIf
        If $g_hSchoolForegroundBitmap <> 0 And $g_hSchoolForegroundGraphics <> 0 Then
            _GDIPlus_GraphicsClear($g_hSchoolForegroundGraphics, 0x00000000)
            Render_DrawRoomsForegroundFixedToGraphics($g_hSchoolForegroundGraphics, Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) + 2)
            ; Decor de rue (wall_street / bg_street) : toujours apres TOUTES les
            ; salles quelle que soit la classe active (issue #670). Il ne peut
            ; pas vivre dans la couche statique (qui ne contient que les salles
            ; <= classe active) : les salles suivantes, dans ce calque-ci, le
            ; recouvriraient. Il est donc cuit ICI, apres elles -- l'ordre exact
            ; qu'il avait quand son propre calque etait blitte juste derriere
            ; celui-ci (issue #1193).
            Render_DrawRoomPlanOutsideFixedToGraphics($g_hSchoolForegroundGraphics, $g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_1_Y], $g_tScene[$SCENE_ROOM_2_X], $g_tScene[$SCENE_ROOM_2_Y], $g_tScene[$SCENE_ROOM_3_X], $g_tScene[$SCENE_ROOM_3_Y])
        EndIf
        ; Couche statique + calque de la salle active, reunis pour les frames ou
        ; le couloir est vide (issue #1193). Memes operations que la frame -- la
        ; statique en copie, puis le calque en melange -- faites une fois ici :
        ; le resultat est opaque et se blitte seul, en copie.
        If $bActiveRoomLayer And $g_hSchoolStaticMergedBitmap <> 0 And $g_hSchoolStaticMergedGraphics <> 0 Then
            _GDIPlus_GraphicsSetCompositingMode($g_hSchoolStaticMergedGraphics, 1)
            _GDIPlus_GraphicsDrawImageRect($g_hSchoolStaticMergedGraphics, $g_tEngine[$ENGINE_STATIC_BITMAP], 0, 0, _
                    $g_iStaticSceneBitmapWidth, $g_iStaticSceneBitmapHeight)
            _GDIPlus_GraphicsSetCompositingMode($g_hSchoolStaticMergedGraphics, 0)
            _GDIPlus_GraphicsDrawImageRect($g_hSchoolStaticMergedGraphics, $g_hSchoolActiveRoomBitmap, 0, 0, _
                    $g_iStaticSceneBitmapWidth, $g_iStaticSceneBitmapHeight)
            $g_bSchoolStaticMergedReady = True
        EndIf
    EndIf

    $g_bRenderSkipActiveMaskedWall = False
    $g_tCamera[$CAMERA_X] = $fSavedCameraX
    $g_tCamera[$CAMERA_Y] = $fSavedCameraY
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iSavedLogicalWidth
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iSavedLogicalHeight
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = $iSavedWorldViewHeight

    $g_tEngine[$ENGINE_STATIC_CAMERA_X] = $iOriginCameraX
    $g_tEngine[$ENGINE_STATIC_CAMERA_Y] = $iOriginCameraY
    $g_tEngine[$ENGINE_STATIC_SCENE_TYPE] = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    $g_tEngine[$ENGINE_STATIC_ACTIVE_CLASSROOM] = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    $g_iStaticSceneBuildId += 1
    Room_ClearShareChairVisualStateDirty()
    HomeDeco_ClearStaticDirty()
EndFunc

; Offset de blit (pixels ecran) du bitmap statique / foreground : marge + delta
; camera depuis la reconstruction. Renvoie False si le pan est sorti de la
; marge (rebuild necessaire).
; Le blit de la couche statique va-t-il recouvrir TOUTE la vue de jeu (issue
; #1037) ? Quand c'est le cas, l'effacement du buffer de la vue qui le precedait
; est inutile : le blit est en SourceCopy -- une copie, pas un melange -- et le
; bitmap statique est opaque de bord a bord (sa reconstruction ouvre sur un
; Clear($BG_COLOR), cf. Render_RebuildStaticScene).
;
; Test volontairement CONSERVATEUR : il retranche le PIRE decalage possible du
; blit (la marge entiere sur chaque axe, cf. Render_GetStaticSceneBlitOffset) et
; le tremblement de scene en cours, au lieu de lire le decalage du moment -- qui
; peut encore changer, un rebuild pouvant survenir apres ce test et recentrer la
; couche. Il repond donc non des qu'il ne peut pas conclure, et l'appelant
; efface comme avant.
Func Render_StaticSceneBlitCoversGameView($iShakeX = 0, $iShakeY = 0)
    If $g_tEngine[$ENGINE_STATIC_BITMAP] = 0 Then
        Return False
    EndIf

    Local $iCoveredWidth = $g_iStaticSceneBitmapWidth - (2 * Render_ScaledOffset($STATIC_SCENE_PAD_WORLD_X)) - Abs($iShakeX)
    Local $iCoveredHeight = $g_iStaticSceneBitmapHeight - (2 * Render_ScaledOffset($STATIC_SCENE_PAD_WORLD_Y)) - Abs($iShakeY)
    Return ($iCoveredWidth >= $g_tEngine[$ENGINE_LOGICAL_WIDTH] And $iCoveredHeight >= $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
EndFunc

Func Render_GetStaticSceneBlitOffset(ByRef $iOffsetX, ByRef $iOffsetY)
    Local $iDeltaX = Render_GetSnappedCameraX() - $g_tEngine[$ENGINE_STATIC_CAMERA_X]
    Local $iDeltaY = Render_GetSnappedCameraY() - $g_tEngine[$ENGINE_STATIC_CAMERA_Y]
    $iOffsetX = -Render_ScaledOffset($STATIC_SCENE_PAD_WORLD_X + $iDeltaX)
    $iOffsetY = -Render_ScaledOffset($STATIC_SCENE_PAD_WORLD_Y + $iDeltaY)
    Return (Abs($iDeltaX) <= $STATIC_SCENE_PAD_WORLD_X And Abs($iDeltaY) <= $STATIC_SCENE_PAD_WORLD_Y)
EndFunc

; $bWithActiveRoom : l'appelant n'a rien a glisser entre la couche statique et
; le calque de la salle active (couloir vide, issue #1193). Rend True quand le
; bitmap qui les reunit a ete blitte : la salle active est alors deja a l'ecran,
; il ne faut plus blitter son calque.
Func Render_DrawStaticScene($bWithActiveRoom = False)
    Local $iBlitOffsetX = 0
    Local $iBlitOffsetY = 0
    If Not Render_GetStaticSceneBlitOffset($iBlitOffsetX, $iBlitOffsetY) Or _
            $g_tEngine[$ENGINE_STATIC_SCENE_TYPE] <> Int($g_tScene[$SCENE_ACTIVE_TYPE]) Or _
            $g_tEngine[$ENGINE_STATIC_ACTIVE_CLASSROOM] <> Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) Or _
            Room_IsShareChairAnimationActiveForScene($g_tScene[$SCENE_ACTIVE_TYPE]) Or _
            Room_IsShareChairVisualStateDirty() Or _
            HomeDeco_IsStaticDirty() Then
        Render_RebuildStaticScene()
        Render_GetStaticSceneBlitOffset($iBlitOffsetX, $iBlitOffsetY)
    EndIf

    ; Maison et salle des profs : fond plasma et objets de fond d'abord, la
    ; couche statique (sans fond) par-dessus en melange normal (issue #1177).
    Local $bAmbience = OffClassAmbience_IsActive()
    If $bAmbience Then OffClassAmbience_DrawBackground($g_tEngine[$ENGINE_LOGICAL_GFX])

    If $g_tEngine[$ENGINE_STATIC_BITMAP] <> 0 Then
        If $bAmbience Then
            _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tEngine[$ENGINE_STATIC_BITMAP], $iBlitOffsetX, $iBlitOffsetY)
            Return False
        EndIf
        ; Le bitmap statique est opaque : SourceCopy remplace le blend
        ; per-pixel par une copie directe, puis on restaure SourceOver. Le
        ; bitmap « statique + salle active » l'est tout autant, de meme taille
        ; et au meme decalage : il prend sa place quand l'appelant le permet et
        ; qu'il est a jour (teste APRES la reconstruction eventuelle ci-dessus).
        Local $hStaticBitmap = $g_tEngine[$ENGINE_STATIC_BITMAP]
        Local $bMerged = ($bWithActiveRoom And $g_bSchoolStaticMergedReady And $g_hSchoolStaticMergedBitmap <> 0)
        If $bMerged Then $hStaticBitmap = $g_hSchoolStaticMergedBitmap
        _GDIPlus_GraphicsSetCompositingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 1)
        _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $hStaticBitmap, $iBlitOffsetX, $iBlitOffsetY)
        _GDIPlus_GraphicsSetCompositingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 0)
        Return $bMerged
    EndIf

    If Not $bAmbience Then Render_DrawWorldBackdrop()
    If Scene_IsStaffRoom() Then
        Render_DrawStaffRoomToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    ElseIf Scene_IsHome() Then
        Render_DrawHomeToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    Else
        Render_DrawRooms()
    EndIf
    Return False
EndFunc

Func Render_DrawWorldBackdrop()
    Render_DrawWorldBackdropToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Func Render_DrawWorldBackdropToGraphics($hGraphics)
    Local $iBackdropColor = $BG_COLOR
    If Scene_IsStaffRoom() Then
        $iBackdropColor = 0xFF7C7264
    ElseIf Scene_IsHome() Then
        $iBackdropColor = $COLOR_DARK_NAVY
    EndIf

    ; Brosse partagee (issue #737) : ce fond est repeint a chaque frame.
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT], Render_GetSolidBrush($iBackdropColor))
EndFunc

; Jette les buffers de TOUS les murs troues (registre de disposers, changement
; de scene, decoration de la maison changee).
Func Render_DisposeActiveRoomMaskedWallCache()
    For $iSlot = 0 To $MASKED_WALL_SLOT_COUNT - 1
        Render_DisposeMaskedWallSlot($iSlot)
    Next
EndFunc

Func Render_DisposeMaskedWallSlot($iSlot)
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_GRAPHICS] <> 0 Then _GDIPlus_GraphicsDispose($g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_GRAPHICS])
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP] <> 0 Then _GDIPlus_BitmapDispose($g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP])
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_GRAPHICS] <> 0 Then _GDIPlus_GraphicsDispose($g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_GRAPHICS])
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_BITMAP] <> 0 Then _GDIPlus_BitmapDispose($g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_BITMAP])
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_GRAPHICS] <> 0 Then _GDIPlus_GraphicsDispose($g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_GRAPHICS])
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_BITMAP] <> 0 Then _GDIPlus_BitmapDispose($g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_BITMAP])
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_SOURCE_BITMAP] <> 0 Then _GDIPlus_BitmapDispose($g_aMaskedWall[$iSlot][$MASKED_WALL_SOURCE_BITMAP])
    $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_GRAPHICS] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_GRAPHICS] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_BITMAP] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_GRAPHICS] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_BITMAP] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_SOURCE_BITMAP] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_ASSET] = -1
    $g_aMaskedWall[$iSlot][$MASKED_WALL_WIDTH] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_HEIGHT] = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_CLASSROOM] = -1
    $g_aMaskedWall[$iSlot][$MASKED_WALL_SCENE_TYPE] = -1
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_X] = -100000
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_Y] = -100000
EndFunc

; Alloue (ou reutilise) les buffers persistants du mur troue $iSlot pour $iAsset
; a la taille $iWidth x $iHeight (issue #737). Cuit au passage le mur SOURCE, qui
; ne depend pas de la position du trou et n'a donc aucune raison d'etre redessine
; a chaque reconstruction du composite. $iWallWorldX/Y : coin monde du mur, pour
; les murs de la maison, cuits depuis le monde (groupe d'assets, teinte, issue
; #1386).
Func Render_EnsureMaskedWallBuffers($iSlot, $iAsset, $iWidth, $iHeight, $iWallWorldX, $iWallWorldY)
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP] <> 0 And $g_aMaskedWall[$iSlot][$MASKED_WALL_ASSET] = $iAsset And _
            $g_aMaskedWall[$iSlot][$MASKED_WALL_WIDTH] = $iWidth And $g_aMaskedWall[$iSlot][$MASKED_WALL_HEIGHT] = $iHeight Then
        Return True
    EndIf

    Render_DisposeMaskedWallSlot($iSlot)

    ; Mur source : ARGB non premultiplie, comme le buffer de travail (le proc
    ; alpha multiplie le canal alpha, ce qui n'a de sens que non premultiplie).
    Local $hSourceGraphics = 0
    Local $hSourceBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hSourceGraphics, $GDIP_PXF32ARGB)
    If $hSourceBitmap = 0 Then
        Return False
    EndIf
    $g_aMaskedWall[$iSlot][$MASKED_WALL_SOURCE_BITMAP] = $hSourceBitmap
    ; Sous-ensemble de modes (pas de hint de texte) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetInterpolationMode($hSourceGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hSourceGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hSourceGraphics, 0)
    _GDIPlus_GraphicsClear($hSourceGraphics, 0x00000000)
    If Scene_IsHome() Then
        Render_DrawHomeMaskedWallSourceToGraphics($iSlot, $hSourceGraphics, $iWallWorldX, $iWallWorldY)
    Else
        Render_DrawAssetScreenToGraphics($hSourceGraphics, $iAsset, 0, 0, $WORLD_RENDER_SCALE)
    EndIf
    _GDIPlus_GraphicsDispose($hSourceGraphics)

    ; Travail et masque en ARGB (cibles de LockBits pour le calcul d'alpha),
    ; composite en PARGB (simple cible de dessin).
    Local $hWorkGraphics = 0
    Local $hMaskGraphics = 0
    Local $hCompositeGraphics = 0
    $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_BITMAP] = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hWorkGraphics, $GDIP_PXF32ARGB)
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_BITMAP] = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hMaskGraphics, $GDIP_PXF32ARGB)
    $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP] = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hCompositeGraphics)
    $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_GRAPHICS] = $hWorkGraphics
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_GRAPHICS] = $hMaskGraphics
    $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_GRAPHICS] = $hCompositeGraphics

    If $hWorkGraphics = 0 Or $hMaskGraphics = 0 Or $hCompositeGraphics = 0 Then
        Render_DisposeMaskedWallSlot($iSlot)
        Return False
    EndIf

    ; NearestNeighbor + SmoothingMode 0 : meme rendu pixel-art que l'ancien
    ; chemin, qui recreait ces contextes avec ces memes reglages.
    Local $ahGraphics[3] = [$hWorkGraphics, $hMaskGraphics, $hCompositeGraphics]
    For $i = 0 To 2
        _GDIPlus_GraphicsSetInterpolationMode($ahGraphics[$i], 5)
        _GDIPlus_GraphicsSetPixelOffsetMode($ahGraphics[$i], 2)
        _GDIPlus_GraphicsSetSmoothingMode($ahGraphics[$i], 0)
    Next

    $g_aMaskedWall[$iSlot][$MASKED_WALL_ASSET] = $iAsset
    $g_aMaskedWall[$iSlot][$MASKED_WALL_WIDTH] = $iWidth
    $g_aMaskedWall[$iSlot][$MASKED_WALL_HEIGHT] = $iHeight
    Return True
EndFunc

; Multiplie EN PLACE le canal alpha du buffer de travail du mur $iSlot par le
; canal $iChannel de son masque (issue #737). Meme shellcode que
; Render_BitmapCreateBitmapWithAlpha, mais sans le BitmapCloneArea de la copie de
; travail : celle-ci est persistante et vient d'etre reecrite depuis le mur
; source.
Func Render_ApplyMaskAlphaInPlace($iSlot, $iWidth, $iHeight, $iChannel)
    Local $hWorkBitmap = $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_BITMAP]
    Local $hMaskBitmap = $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_BITMAP]
    Local $tWorkData = _GDIPlus_BitmapLockBits($hWorkBitmap, 0, 0, $iWidth, $iHeight, BitOR($GDIP_ILMREAD, $GDIP_ILMWRITE), $GDIP_PXF32ARGB)
    If @error Then
        Return False
    EndIf
    Local $tMaskData = _GDIPlus_BitmapLockBits($hMaskBitmap, 0, 0, $iWidth, $iHeight, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Then
        _GDIPlus_BitmapUnlockBits($hWorkBitmap, $tWorkData)
        Return False
    EndIf

    DllCallAddress("uint", $g_aRoomMaskAlphaProc[0], "ptr", $tWorkData.Scan0, "ptr", $tMaskData.Scan0, _
            "uint", $iWidth * $iHeight, "uint", $iChannel)

    _GDIPlus_BitmapUnlockBits($hMaskBitmap, $tMaskData)
    _GDIPlus_BitmapUnlockBits($hWorkBitmap, $tWorkData)
    Return True
EndFunc

Func Render_GetAlphaProc()
    Local $bProc
    If @AutoItX64 Then
        $bProc = Binary("0x48894C240848895424104C894424184C894C24205541574831C0505050504883EC2848837C24600074054831C0EB0748C7C0010000004821C00F858100000048837C24680074054831C0EB0748C7C0010000004821C07555837C24700074054831C0EB0748C7C0010000004821C0752A4C637C24784D21FF7C0D4C637C24784983FF037F02EB0948C7C001000000EB034831C04821C07502EB0948C7C001000000EB034831C04821C07502EB0948C7C001000000EB034831C04821C07502EB0948C7C001000000EB034831C04821C0740B4831C04863C0E9950000004C8B7C24604983C7034C897C24284C8B7C246848634424784929C74983C7034C897C243048C7442438000000004C637C247049FFCF4C3B7C24387C4A488B6C24284C0FB67D00488B6C2430480FB645004C0FAFF84C89F848C7C1FF000000489948F7F94989C74C89F850488B6C24305888450048834424280448834424300448FF44243871A748C7C0010000004863C0EB034831C04883C448415F5DC3")
    Else
        $bProc = Binary("0x555331C0505050837C241800740431C0EB05B80100000021C07568837C241C00740431C0EB05B80100000021C07545837C242000740431C0EB05B80100000021C075228B5C242421DB7C0B8B5C242483FB037F02EB07B801000000EB0231C021C07502EB07B801000000EB0231C021C07502EB07B801000000EB0231C021C07502EB07B801000000EB0231C021C0740431C0EB6B8B5C241883C303891C248B5C241C2B5C242483C303895C2404C7442408000000008B5C24204B3B5C24087C368B2C240FB65D008B6C24040FB645000FAFD889D8B9FF00000099F7F989C3538B6C240458884500830424048344240404FF44240871BFB801000000EB0231C083C40C5B5DC21000")
    EndIf

    Local $iLength = BinaryLen($bProc)
    Local $aProc = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLength, "dword", 0x1000, "dword", 0x0040)
    Local $tProc = DllStructCreate("byte[" & $iLength & "]", $aProc[0])
    DllStructSetData($tProc, 1, $bProc)

    Return $aProc
EndFunc

Func Render_ReleaseAlphaProc()
    If IsArray($g_aRoomMaskAlphaProc) And UBound($g_aRoomMaskAlphaProc) > 0 And $g_aRoomMaskAlphaProc[0] <> 0 Then
        DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $g_aRoomMaskAlphaProc[0], "ulong_ptr", 0, "dword", 0x4000)
        $g_aRoomMaskAlphaProc = 0
    EndIf
EndFunc

Func Render_EnsureAlphaProc()
    If IsArray($g_aRoomMaskAlphaProc) And UBound($g_aRoomMaskAlphaProc) > 0 And $g_aRoomMaskAlphaProc[0] <> 0 Then
        Return True
    EndIf
    $g_aRoomMaskAlphaProc = Render_GetAlphaProc()
    Return (IsArray($g_aRoomMaskAlphaProc) And UBound($g_aRoomMaskAlphaProc) > 0 And $g_aRoomMaskAlphaProc[0] <> 0)
EndFunc

Func Render_GetTeacherSpriteCenterScreen(ByRef $iCenterX, ByRef $iCenterY)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_PROF_X])
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_PROF_Y])
    Local $iDstX = 0
    Local $iDstY = 0
    Teacher_ComputeSpriteOrigin($iScreenX, $iScreenY, $iDstX, $iDstY)
    Local $iDstWidth = Render_ScaledSize($JAMES_FRAME_WIDTH)
    Local $iDstHeight = Render_ScaledSize($JAMES_FRAME_HEIGHT)

    $iCenterX = $iDstX + Int($iDstWidth / 2)
    $iCenterY = $iDstY + Int($iDstHeight / 2)
EndFunc

; Mur troue principal ($MASKED_WALL_SLOT_ROOM) de la scene : asset (cle du
; cache), coin monde et taille monde.
Func Render_GetActiveRoomMaskedWallDefinition($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y, ByRef $iAsset, ByRef $iWallWorldX, ByRef $iWallWorldY, _
        ByRef $iWallWorldWidth, ByRef $iWallWorldHeight)
    $iAsset = 0
    $iWallWorldX = 0
    $iWallWorldY = 0
    $iWallWorldWidth = 0
    $iWallWorldHeight = 0

    ; Maison : murs et sanitaires de la SdB, troues autour de James (issue
    ; #1386). L'asset de base du mur sert de cle ; la boite englobe tout le
    ; groupe.
    If Scene_IsHome() Then
        $iAsset = HomeDeco_GetSdbMurAsset()
        Render_GetHomeSdbWallRoomBounds($iWallWorldX, $iWallWorldY, $iWallWorldWidth, $iWallWorldHeight)
        Return
    EndIf

    ; Salle des profs : mur avant unique masque autour de James (issue #595),
    ; meme systeme que le mur avant de la classe active. Les coords de piece
    ; (salle de cours) sont ignorees ici.
    If Scene_IsStaffRoom() Then
        $iAsset = $ASSET_MUR_SALLE_PROF
        $iWallWorldX = $STAFF_ROOM_RENDER_X
        $iWallWorldY = $STAFF_ROOM_RENDER_Y + 49
    Else
        Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
            Case 0
                $iAsset = $ASSET_WALL_FRONT
                $iWallWorldX = $iRoom1X + 6
                $iWallWorldY = $iRoom1Y + 86
            Case 1
                $iAsset = $ASSET_WALL_BOTTOM_3
                $iWallWorldX = $iRoom3X
                $iWallWorldY = $iRoom3Y
            Case 2
                $iAsset = $ASSET_WALL_FRONT
                $iWallWorldX = $iRoom3X + 6
                $iWallWorldY = $iRoom3Y + 86
        EndSwitch
    EndIf
    If $iAsset <> 0 Then
        $iWallWorldWidth = Render_GetAssetWidth($iAsset)
        $iWallWorldHeight = Render_GetAssetHeight($iAsset)
    EndIf
EndFunc

; Composite du mur troue principal de la scene (classe active, salle des profs,
; murs de la SdB a la maison).
Func Render_EnsureActiveRoomMaskedWall($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    Local $iAsset = 0
    Local $iWallWorldX = 0
    Local $iWallWorldY = 0
    Local $iWallWorldWidth = 0
    Local $iWallWorldHeight = 0
    Render_GetActiveRoomMaskedWallDefinition($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y, $iAsset, $iWallWorldX, $iWallWorldY, _
            $iWallWorldWidth, $iWallWorldHeight)
    Return Render_EnsureMaskedWall($MASKED_WALL_SLOT_ROOM, $iAsset, $iWallWorldX, $iWallWorldY, $iWallWorldWidth, $iWallWorldHeight)
EndFunc

; Composite du mur $iSlot ($iAsset = cle, coin et taille en unites monde) troue
; autour de James. Rend 0 si indisponible (l'appelant dessine le mur plein).
Func Render_EnsureMaskedWall($iSlot, $iAsset, $iWallWorldX, $iWallWorldY, $iWallWorldWidth, $iWallWorldHeight)
    If $g_hRoomMaskImage = 0 Or Not Render_EnsureAlphaProc() Then
        Return 0
    EndIf
    If $iAsset = 0 Or $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    Local $iWallWidth = Render_ScaledSize($iWallWorldWidth)
    Local $iWallHeight = Render_ScaledSize($iWallWorldHeight)
    If $iWallWidth < 1 Or $iWallHeight < 1 Then
        Return 0
    EndIf

    ; Cle du composite = offset du trou RELATIF au mur (independant de la
    ; camera) : un pan ne le reconstruit plus, seul un deplacement de James
    ; relatif au mur le fait (issue #565).
    ; Cet offset etait FRACTIONNAIRE (la position monde de James l'est, et
    ; WorldToScreen ne fait que multiplier par l'echelle) : la cle changeait au
    ; moindre sous-pixel, donc a chaque frame d'un deplacement. On la quantifie
    ; sur la grille du pixel-art ($WORLD_RENDER_SCALE pixels ecran = 1 unite
    ; monde, issue #737) : le trou se cale sur la meme grille que le decor, ce
    ; qui supprime au passage le tremblement sous-pixel de son contour.
    Local $iTeacherCenterX = 0
    Local $iTeacherCenterY = 0
    Render_GetTeacherSpriteCenterScreen($iTeacherCenterX, $iTeacherCenterY)
    Local $iKeyMaskWidth = Render_ScaledSize(Render_GetRoomMaskWidth())
    Local $iKeyMaskHeight = Render_ScaledSize(Render_GetRoomMaskHeight())
    Local $iKeyMaskX = Render_SnapToWorldGrid(($iTeacherCenterX - Render_WorldToScreenX($iWallWorldX)) - Int($iKeyMaskWidth / 2))
    Local $iKeyMaskY = Render_SnapToWorldGrid(($iTeacherCenterY - Render_WorldToScreenY($iWallWorldY)) - Int($iKeyMaskHeight / 2))
    ; Trou entierement hors du mur : une seule cle, le mur plein, pour ne pas
    ; recomposer a chaque pas quand James est loin du mur (issue #1386).
    If $iKeyMaskX + $iKeyMaskWidth <= 0 Or $iKeyMaskY + $iKeyMaskHeight <= 0 Or _
            $iKeyMaskX >= $iWallWidth Or $iKeyMaskY >= $iWallHeight Then
        $iKeyMaskX = -$iKeyMaskWidth
        $iKeyMaskY = -$iKeyMaskHeight
    EndIf
    If $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP] <> 0 And _
            $g_aMaskedWall[$iSlot][$MASKED_WALL_ASSET] = $iAsset And _
            $g_aMaskedWall[$iSlot][$MASKED_WALL_WIDTH] = $iWallWidth And $g_aMaskedWall[$iSlot][$MASKED_WALL_HEIGHT] = $iWallHeight And _
            $g_aMaskedWall[$iSlot][$MASKED_WALL_SCENE_TYPE] = $g_tScene[$SCENE_ACTIVE_TYPE] And _
            $g_aMaskedWall[$iSlot][$MASKED_WALL_CLASSROOM] = $g_tScene[$SCENE_ACTIVE_CLASSROOM] And _
            $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_X] = $iKeyMaskX And _
            $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_Y] = $iKeyMaskY Then
        Return $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP]
    EndIf

    ; Buffers persistants : ne realloue que si le mur change (issue #737).
    If Not Render_EnsureMaskedWallBuffers($iSlot, $iAsset, $iWallWidth, $iWallHeight, $iWallWorldX, $iWallWorldY) Then
        Return 0
    EndIf
    Local $hWorkGraphics = $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_GRAPHICS]
    Local $hMaskGraphics = $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_GRAPHICS]
    Local $hCompositeGraphics = $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_GRAPHICS]

    ; Copie de travail = mur source intact. SourceCopy (mode 1) : recopie des
    ; octets sans blend, y compris l'alpha, sur un buffer de meme format.
    _GDIPlus_GraphicsSetCompositingMode($hWorkGraphics, 1)
    _GDIPlus_GraphicsDrawImage($hWorkGraphics, $g_aMaskedWall[$iSlot][$MASKED_WALL_SOURCE_BITMAP], 0, 0)
    _GDIPlus_GraphicsSetCompositingMode($hWorkGraphics, 0)

    ; Masque : vert opaque partout (alpha conserve) sauf sous le sprite du trou.
    _GDIPlus_GraphicsClear($hMaskGraphics, 0xFF00FF00)
    _GDIPlus_GraphicsDrawImageRect($hMaskGraphics, $g_hRoomMaskImage, $iKeyMaskX, $iKeyMaskY, $iKeyMaskWidth, $iKeyMaskHeight)

    ; alpha(travail) *= vert(masque) / 255, en place.
    If Not Render_ApplyMaskAlphaInPlace($iSlot, $iWallWidth, $iWallHeight, 2) Then
        Return 0
    EndIf

    ; Le composite est blitte chaque frame (issue #565) : il est en PARGB pour
    ; prendre le chemin de blend rapide de GDI+ (l'ARGB non premultiplie est
    ; ~3x plus lent au DrawImage). Le blit SourceCopy depuis le buffer ARGB fait
    ; la premultiplication, comme le faisait le BitmapCloneArea d'avant, mais
    ; sans reallouer le composite.
    _GDIPlus_GraphicsSetCompositingMode($hCompositeGraphics, 1)
    _GDIPlus_GraphicsDrawImage($hCompositeGraphics, $g_aMaskedWall[$iSlot][$MASKED_WALL_WORK_BITMAP], 0, 0)
    _GDIPlus_GraphicsSetCompositingMode($hCompositeGraphics, 0)

    $g_aMaskedWall[$iSlot][$MASKED_WALL_SCENE_TYPE] = $g_tScene[$SCENE_ACTIVE_TYPE]
    $g_aMaskedWall[$iSlot][$MASKED_WALL_CLASSROOM] = $g_tScene[$SCENE_ACTIVE_CLASSROOM]
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_X] = $iKeyMaskX
    $g_aMaskedWall[$iSlot][$MASKED_WALL_MASK_Y] = $iKeyMaskY
    Return $g_aMaskedWall[$iSlot][$MASKED_WALL_COMPOSITE_BITMAP]
EndFunc

; Arrondit une coordonnee ecran sur la grille du pixel-art (1 unite monde =
; $WORLD_RENDER_SCALE pixels ecran). Arrondi SIGNE : Int() tronque vers zero en
; AutoIt, or l'offset du masque passe en negatif quand James est a gauche du mur
; (meme piege que la camera de build, issue #591).
Func Render_SnapToWorldGrid($fScreenValue)
    Local $fUnits = $fScreenValue / $WORLD_RENDER_SCALE
    If $fUnits >= 0 Then
        Return Int($fUnits + 0.5) * $WORLD_RENDER_SCALE
    EndIf
    Return Int($fUnits - 0.5) * $WORLD_RENDER_SCALE
EndFunc

; Dimensions du sprite de trou, mises en cache (issue #737) : les deux
; _GDIPlus_ImageGetWidth/Height etaient deux DllCall par frame pour une valeur
; constante une fois l'image chargee.
Func Render_GetRoomMaskWidth()
    If $g_iRoomMaskImageWidth <= 0 And $g_hRoomMaskImage <> 0 Then
        $g_iRoomMaskImageWidth = _GDIPlus_ImageGetWidth($g_hRoomMaskImage)
    EndIf
    Return $g_iRoomMaskImageWidth
EndFunc

Func Render_GetRoomMaskHeight()
    If $g_iRoomMaskImageHeight <= 0 And $g_hRoomMaskImage <> 0 Then
        $g_iRoomMaskImageHeight = _GDIPlus_ImageGetHeight($g_hRoomMaskImage)
    EndIf
    Return $g_iRoomMaskImageHeight
EndFunc

Func Render_DisposeRoomPlanRoom4Cache()
    If $g_hRoomPlanRoom4CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom4CacheGraphics)
        $g_hRoomPlanRoom4CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom4CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom4CacheBitmap)
        $g_hRoomPlanRoom4CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom4CacheCameraX = -100000
    $g_iRoomPlanRoom4CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanRoom3Cache()
    If $g_hRoomPlanRoom3CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom3CacheGraphics)
        $g_hRoomPlanRoom3CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom3CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom3CacheBitmap)
        $g_hRoomPlanRoom3CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom3CacheCameraX = -100000
    $g_iRoomPlanRoom3CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanRoom2Cache()
    If $g_hRoomPlanRoom2CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom2CacheGraphics)
        $g_hRoomPlanRoom2CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom2CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom2CacheBitmap)
        $g_hRoomPlanRoom2CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom2CacheCameraX = -100000
    $g_iRoomPlanRoom2CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanOtherCorridor2Cache()
    If $g_hRoomPlanOtherCorridor2CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanOtherCorridor2CacheGraphics)
        $g_hRoomPlanOtherCorridor2CacheGraphics = 0
    EndIf
    If $g_hRoomPlanOtherCorridor2CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanOtherCorridor2CacheBitmap)
        $g_hRoomPlanOtherCorridor2CacheBitmap = 0
    EndIf

    $g_iRoomPlanOtherCorridor2CacheCameraX = -100000
    $g_iRoomPlanOtherCorridor2CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanRoom1Cache()
    If $g_hRoomPlanRoom1CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanRoom1CacheGraphics)
        $g_hRoomPlanRoom1CacheGraphics = 0
    EndIf
    If $g_hRoomPlanRoom1CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanRoom1CacheBitmap)
        $g_hRoomPlanRoom1CacheBitmap = 0
    EndIf

    $g_iRoomPlanRoom1CacheCameraX = -100000
    $g_iRoomPlanRoom1CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanOtherCorridor1Cache()
    If $g_hRoomPlanOtherCorridor1CacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanOtherCorridor1CacheGraphics)
        $g_hRoomPlanOtherCorridor1CacheGraphics = 0
    EndIf
    If $g_hRoomPlanOtherCorridor1CacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanOtherCorridor1CacheBitmap)
        $g_hRoomPlanOtherCorridor1CacheBitmap = 0
    EndIf

    $g_iRoomPlanOtherCorridor1CacheCameraX = -100000
    $g_iRoomPlanOtherCorridor1CacheCameraY = -100000
EndFunc

Func Render_DisposeRoomPlanOtherBackCache()
    If $g_hRoomPlanOtherBackCacheGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hRoomPlanOtherBackCacheGraphics)
        $g_hRoomPlanOtherBackCacheGraphics = 0
    EndIf
    If $g_hRoomPlanOtherBackCacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomPlanOtherBackCacheBitmap)
        $g_hRoomPlanOtherBackCacheBitmap = 0
    EndIf

    $g_iRoomPlanOtherBackCacheCameraX = -100000
    $g_iRoomPlanOtherBackCacheCameraY = -100000
EndFunc

Func Render_EnsureRoomPlanOtherCorridor1Cache(ByRef $aCorridorWallAssets, ByRef $aCorridorWallAssets2)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanOtherCorridor1CacheBitmap <> 0 And $g_hRoomPlanOtherCorridor1CacheGraphics <> 0 And _
            $g_iRoomPlanOtherCorridor1CacheCameraX = $iCameraX And $g_iRoomPlanOtherCorridor1CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanOtherCorridor1CacheBitmap
    EndIf

    Render_DisposeRoomPlanOtherCorridor1Cache()

    $g_hRoomPlanOtherCorridor1CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanOtherCorridor1CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanOtherCorridor1CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanOtherCorridor1CacheBitmap)
    If $g_hRoomPlanOtherCorridor1CacheGraphics = 0 Then
        Render_DisposeRoomPlanOtherCorridor1Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanOtherCorridor1CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanOtherCorridor1CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanOtherCorridor1CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanOtherCorridor1CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanOtherCorridor1CacheGraphics, 0x00000000)
    Render_DrawRoomPlanOtherCorridor1FixedToGraphics($g_hRoomPlanOtherCorridor1CacheGraphics, $aCorridorWallAssets, $aCorridorWallAssets2)
    $g_iRoomPlanOtherCorridor1CacheCameraX = $iCameraX
    $g_iRoomPlanOtherCorridor1CacheCameraY = $iCameraY

    Return $g_hRoomPlanOtherCorridor1CacheBitmap
EndFunc

Func Render_EnsureRoomPlanOtherBackCache()
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanOtherBackCacheBitmap <> 0 And $g_hRoomPlanOtherBackCacheGraphics <> 0 And _
            $g_iRoomPlanOtherBackCacheCameraX = $iCameraX And $g_iRoomPlanOtherBackCacheCameraY = $iCameraY Then
        Return $g_hRoomPlanOtherBackCacheBitmap
    EndIf

    Render_DisposeRoomPlanOtherBackCache()

    $g_hRoomPlanOtherBackCacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanOtherBackCacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanOtherBackCacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanOtherBackCacheBitmap)
    If $g_hRoomPlanOtherBackCacheGraphics = 0 Then
        Render_DisposeRoomPlanOtherBackCache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanOtherBackCacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanOtherBackCacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanOtherBackCacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanOtherBackCacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanOtherBackCacheGraphics, 0x00000000)
    Render_DrawRoomPlanOtherBackFixedToGraphics($g_hRoomPlanOtherBackCacheGraphics)
    $g_iRoomPlanOtherBackCacheCameraX = $iCameraX
    $g_iRoomPlanOtherBackCacheCameraY = $iCameraY

    Return $g_hRoomPlanOtherBackCacheBitmap
EndFunc

Func Render_EnsureRoomPlanOtherCorridor2Cache($iRoom1X, $iRoom1Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanOtherCorridor2CacheBitmap <> 0 And $g_hRoomPlanOtherCorridor2CacheGraphics <> 0 And _
            $g_iRoomPlanOtherCorridor2CacheCameraX = $iCameraX And $g_iRoomPlanOtherCorridor2CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanOtherCorridor2CacheBitmap
    EndIf

    Render_DisposeRoomPlanOtherCorridor2Cache()

    $g_hRoomPlanOtherCorridor2CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanOtherCorridor2CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanOtherCorridor2CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanOtherCorridor2CacheBitmap)
    If $g_hRoomPlanOtherCorridor2CacheGraphics = 0 Then
        Render_DisposeRoomPlanOtherCorridor2Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanOtherCorridor2CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanOtherCorridor2CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanOtherCorridor2CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanOtherCorridor2CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanOtherCorridor2CacheGraphics, 0x00000000)
    Render_DrawRoomPlanOtherCorridor2FixedToGraphics($g_hRoomPlanOtherCorridor2CacheGraphics, $iRoom1X, $iRoom1Y)
    $g_iRoomPlanOtherCorridor2CacheCameraX = $iCameraX
    $g_iRoomPlanOtherCorridor2CacheCameraY = $iCameraY

    Return $g_hRoomPlanOtherCorridor2CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom1Cache($iRoom1X, $iRoom1Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    Local $bDoorOpen = Render_IsClassroomDoorOpen(1)
    Local $bArmoireOpen = $g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_1]
    ; Globe exclu du cache pendant son animation quand la salle 1 n'est pas la
    ; classe active (dessine alors en dynamique par DecorFx, issue #1258).
    Local $bGlobeHidden = DecorFx_IsGlobeAnimating()
    If $g_hRoomPlanRoom1CacheBitmap <> 0 And $g_hRoomPlanRoom1CacheGraphics <> 0 And _
            $g_iRoomPlanRoom1CacheCameraX = $iCameraX And $g_iRoomPlanRoom1CacheCameraY = $iCameraY And _
            $g_bRoomPlanRoom1CacheDoorOpen = $bDoorOpen And $g_bRoomPlanRoom1CacheArmoireOpen = $bArmoireOpen And _
            $g_bRoomPlanRoom1CacheGlobeHidden = $bGlobeHidden Then
        Return $g_hRoomPlanRoom1CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom1Cache()

    $g_hRoomPlanRoom1CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom1CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom1CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom1CacheBitmap)
    If $g_hRoomPlanRoom1CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom1Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom1CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom1CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom1CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom1CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom1CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom1FixedToGraphics($g_hRoomPlanRoom1CacheGraphics, $iRoom1X, $iRoom1Y)
    $g_iRoomPlanRoom1CacheCameraX = $iCameraX
    $g_iRoomPlanRoom1CacheCameraY = $iCameraY
    $g_bRoomPlanRoom1CacheDoorOpen = $bDoorOpen
    $g_bRoomPlanRoom1CacheArmoireOpen = $bArmoireOpen
    $g_bRoomPlanRoom1CacheGlobeHidden = $bGlobeHidden

    Return $g_hRoomPlanRoom1CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom2Cache($iRoom2X, $iRoom2Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    Local $bDoorOpen = Render_IsClassroomDoorOpen(2)
    Local $bArmoireOpen = $g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_2]
    ; Hamster exclu du cache pendant son animation de tremblement (dessine alors
    ; en dynamique par-dessus, cf. DecorFx) : cle de cache dediee pour que le
    ; sous-cache se reconstruise sans lui au declenchement, puis avec lui a la fin.
    Local $bHamsterHidden = DecorFx_IsHamsterAnimating()
    If $g_hRoomPlanRoom2CacheBitmap <> 0 And $g_hRoomPlanRoom2CacheGraphics <> 0 And _
            $g_iRoomPlanRoom2CacheCameraX = $iCameraX And $g_iRoomPlanRoom2CacheCameraY = $iCameraY And _
            $g_bRoomPlanRoom2CacheDoorOpen = $bDoorOpen And $g_bRoomPlanRoom2CacheArmoireOpen = $bArmoireOpen And _
            $g_bRoomPlanRoom2CacheHamsterHidden = $bHamsterHidden Then
        Return $g_hRoomPlanRoom2CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom2Cache()

    $g_hRoomPlanRoom2CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom2CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom2CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom2CacheBitmap)
    If $g_hRoomPlanRoom2CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom2Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom2CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom2CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom2CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom2CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom2CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom2FixedToGraphics($g_hRoomPlanRoom2CacheGraphics, $iRoom2X, $iRoom2Y)
    $g_iRoomPlanRoom2CacheCameraX = $iCameraX
    $g_iRoomPlanRoom2CacheCameraY = $iCameraY
    $g_bRoomPlanRoom2CacheDoorOpen = $bDoorOpen
    $g_bRoomPlanRoom2CacheArmoireOpen = $bArmoireOpen
    $g_bRoomPlanRoom2CacheHamsterHidden = $bHamsterHidden

    Return $g_hRoomPlanRoom2CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom3Cache($iRoom3X, $iRoom3Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    Local $bDoorOpen = Render_IsClassroomDoorOpen(3)
    Local $bArmoireOpen = $g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_3]
    If $g_hRoomPlanRoom3CacheBitmap <> 0 And $g_hRoomPlanRoom3CacheGraphics <> 0 And _
            $g_iRoomPlanRoom3CacheCameraX = $iCameraX And $g_iRoomPlanRoom3CacheCameraY = $iCameraY And _
            $g_bRoomPlanRoom3CacheDoorOpen = $bDoorOpen And $g_bRoomPlanRoom3CacheArmoireOpen = $bArmoireOpen Then
        Return $g_hRoomPlanRoom3CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom3Cache()

    $g_hRoomPlanRoom3CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom3CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom3CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom3CacheBitmap)
    If $g_hRoomPlanRoom3CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom3Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom3CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom3CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom3CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom3CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom3CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom3FixedToGraphics($g_hRoomPlanRoom3CacheGraphics, $iRoom3X, $iRoom3Y)
    $g_iRoomPlanRoom3CacheCameraX = $iCameraX
    $g_iRoomPlanRoom3CacheCameraY = $iCameraY
    $g_bRoomPlanRoom3CacheDoorOpen = $bDoorOpen
    $g_bRoomPlanRoom3CacheArmoireOpen = $bArmoireOpen

    Return $g_hRoomPlanRoom3CacheBitmap
EndFunc

Func Render_EnsureRoomPlanRoom4Cache($iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    Local $iCameraX = Render_GetSnappedCameraX()
    Local $iCameraY = Render_GetSnappedCameraY()
    If $g_hRoomPlanRoom4CacheBitmap <> 0 And $g_hRoomPlanRoom4CacheGraphics <> 0 And _
            $g_iRoomPlanRoom4CacheCameraX = $iCameraX And $g_iRoomPlanRoom4CacheCameraY = $iCameraY Then
        Return $g_hRoomPlanRoom4CacheBitmap
    EndIf

    Render_DisposeRoomPlanRoom4Cache()

    $g_hRoomPlanRoom4CacheBitmap = _GDIPlus_BitmapCreateFromGraphics($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $g_tEngine[$ENGINE_LOGICAL_GFX])
    If $g_hRoomPlanRoom4CacheBitmap = 0 Then
        Return 0
    EndIf

    $g_hRoomPlanRoom4CacheGraphics = _GDIPlus_ImageGetGraphicsContext($g_hRoomPlanRoom4CacheBitmap)
    If $g_hRoomPlanRoom4CacheGraphics = 0 Then
        Render_DisposeRoomPlanRoom4Cache()
        Return 0
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_hRoomPlanRoom4CacheGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hRoomPlanRoom4CacheGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_hRoomPlanRoom4CacheGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_hRoomPlanRoom4CacheGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($g_hRoomPlanRoom4CacheGraphics, 0x00000000)
    Render_DrawRoomPlanRoom4FixedToGraphics($g_hRoomPlanRoom4CacheGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    $g_iRoomPlanRoom4CacheCameraX = $iCameraX
    $g_iRoomPlanRoom4CacheCameraY = $iCameraY

    Return $g_hRoomPlanRoom4CacheBitmap
EndFunc

Func Render_DrawClassroomFrontWallToGraphics($hGraphics, $iClassroom, $iAsset, $iWorldX, $iWorldY, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    If $g_tScene[$SCENE_ACTIVE_CLASSROOM] <> $iClassroom Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Render_DrawMaskedWallCompositeToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
EndFunc

; Peint le mur avant courant troue autour de James (composite mur + masque).
; Utilise par la salle de cours (classe active) et la salle des profs (mur
; ASSET_MUR_SALLE_PROF, issue #595). Respecte $g_bRenderSkipActiveMaskedWall :
; pendant le bake statique/mobilier, le mur n'est pas peint (il sera dessine
; par frame en overlay). Fallback en dessin direct si le composite echoue.
Func Render_DrawMaskedWallCompositeToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    If $g_bRenderSkipActiveMaskedWall Then
        Return
    EndIf
    ; Iso.enableHole : `if( Const.LOWQ ) return` (issue #1297). Le mur est pose
    ; plein, blitte en 1:1 depuis sa copie pre-agrandie, sans recomposition quand
    ; James bouge.
    If Quality_IsLow() Then
        Render_DrawAssetWorldPrescaledToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Local $hMaskedBitmap = Render_EnsureActiveRoomMaskedWall($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    If $hMaskedBitmap = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    _GDIPlus_GraphicsDrawImage($hGraphics, $hMaskedBitmap, $iScreenX, $iScreenY)
EndFunc

; Dessine par frame le mur avant courant (masque troue autour de James). Sorti
; des couches cachees (issue #565) : quand James ou la camera bouge, seul ce
; petit composite se met a jour, plus tout le decor. Salle de cours : classe 0
; juste apres le blit statique (fin de couche statique), classes 1 et 2 juste
; avant le blit du foreground (tete de couche). Salle des profs (issue #595) :
; juste apres le blit du calque mobilier B (mur ASSET_MUR_SALLE_PROF).
; Blit du bloc de la salle active (US #830) : le plan de la salle et tout ce qui
; le suit dans le decor, sortis du bitmap statique pour laisser passer les
; acteurs du couloir entre les deux. A appeler juste apres Render_DrawStaticScene
; et les acteurs de couloir, avant le mur avant masque. No-op si le calque n'a
; pas pu etre alloue : le statique contient alors tout le decor, comme avant.
Func Render_DrawSchoolActiveRoomLayer($hGraphics)
    If $hGraphics = 0 Or $g_hSchoolActiveRoomBitmap = 0 Then
        Return
    EndIf
    Local $iBlitOffsetX = 0
    Local $iBlitOffsetY = 0
    Render_GetStaticSceneBlitOffset($iBlitOffsetX, $iBlitOffsetY)
    _GDIPlus_GraphicsDrawImage($hGraphics, $g_hSchoolActiveRoomBitmap, $iBlitOffsetX, $iBlitOffsetY)
EndFunc

Func Render_DrawActiveRoomMaskedWallOverlay($hGraphics)
    Local $iRoom1X = $g_tScene[$SCENE_ROOM_1_X]
    Local $iRoom1Y = $g_tScene[$SCENE_ROOM_1_Y]
    Local $iRoom3X = $g_tScene[$SCENE_ROOM_3_X]
    Local $iRoom3Y = $g_tScene[$SCENE_ROOM_3_Y]
    Local $iAsset = 0
    Local $iWallWorldX = 0
    Local $iWallWorldY = 0
    Local $iWallWorldWidth = 0
    Local $iWallWorldHeight = 0
    Render_GetActiveRoomMaskedWallDefinition($iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y, $iAsset, $iWallWorldX, $iWallWorldY, _
            $iWallWorldWidth, $iWallWorldHeight)
    If $iAsset = 0 Then
        Return
    EndIf

    Render_DrawMaskedWallCompositeToGraphics($hGraphics, $iAsset, $iWallWorldX, $iWallWorldY, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
EndFunc

Func Render_DrawRoomPlanOutsideFixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y, $iRoom2X, $iRoom2Y, $iRoom3X, $iRoom3Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_STREET_1, $iRoom1X + 48, $iRoom1Y + 32)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_STREET_2, $iRoom2X + 48, $iRoom2Y + 32)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_STREET_3, $iRoom3X + 48, $iRoom3Y + 32)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_STREET_3, $iRoom1X + 135, $iRoom1Y + 30)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_STREET_4, $iRoom2X + 15, $iRoom2Y + 22)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_STREET_1, $iRoom3X + 81, $iRoom3Y + 41)
EndFunc

; Props de rue (agent, feu rouge) : hors de la refonte de l'ordre d'affichage
; (issue #670), qui ne concerne que wall_street/bg_street. Restent dessines
; tot (comme avant). L'abri en est extrait (Render_DrawAbriToGraphics) : il
; doit desormais s'afficher apres le bg_street, comme le bus/voleur/skateur/
; passant (issue #670).
Func Render_DrawRoomPlanStreetPropsFixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_AGENT, $iRoom1X + 371, $iRoom1Y + 76)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_FEU_ROUGE, $iRoom3X + 310, $iRoom3Y + 105)
EndFunc

; Abri de bus : dessine par frame apres le bg_street/wall_street (issue #670),
; comme le bus/voleur/skateur/passant qui s'appuient dessus pour leur
; profondeur (issues #309/#662/#664/#666). Coin de l'abri depuis la salle 3,
; repris par le mode photo (issue #1413).
Global Const $STREET_ABRI_OFFSET_X = 324
Global Const $STREET_ABRI_OFFSET_Y = 70

Func Render_DrawAbriToGraphics($hGraphics, $iRoom3X, $iRoom3Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ABRI, $iRoom3X + $STREET_ABRI_OFFSET_X, $iRoom3Y + $STREET_ABRI_OFFSET_Y)
EndFunc

Func Render_DrawRoomPlanOtherCorridor2FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DISTRIBUTEUR, $iRoom1X + 9, $iRoom1Y + 95)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, $iRoom1X + 29, $iRoom1Y + 106)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, $iRoom1X + 29, $iRoom1Y + 106)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, $iRoom1X + 41, $iRoom1Y + 112)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, $iRoom1X + 41, $iRoom1Y + 112)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, $iRoom1X + 51, $iRoom1Y + 117)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, $iRoom1X + 51, $iRoom1Y + 117)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BAG_BLUE_FLIP, $iRoom1X + 45, $iRoom1Y + 133)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SECRETARIAT, $iRoom1X + 33, $iRoom1Y + 129)
EndFunc

Func Render_DrawRoomPlanOtherCorridor1FixedToGraphics($hGraphics, ByRef $aCorridorWallAssets, ByRef $aCorridorWallAssets2)
    Render_DrawWallStripToGraphics($hGraphics, $aCorridorWallAssets, 59, 318, True)
    Render_DrawWallStripToGraphics($hGraphics, $aCorridorWallAssets2, 49, 318, True, True)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, 15, 309)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, 15, 309)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP_GROUND_REFLECTION, 22, 311)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_FLIP, 22, 311)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EXTINCTEUR, 35, 327)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_GROUND_REFLECTION, 507, 102)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW, 507, 102)
    Render_DrawGroundReflectionWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW_GROUND_REFLECTION, 497, 107)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW, 497, 107)
EndFunc

Func Render_DrawRoomPlanOtherBackFixedToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_1, 278, -67)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_RECRE, 530, -34)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_3, 114, 37)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_3, 98, 29)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, 387, 97)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EXTINCTEUR, 415, 116)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_2, -66, 129)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_4, -84, 120)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_4, -120, 138)
EndFunc

; La porte de la salle active vient de s'ouvrir ou de se fermer : elle est cuite
; dans le cache du plan de sa salle (dont la cle porte l'etat de la porte, il se
; refait seul) et dans le decor statique, seul a reconstruire. Avant l'issue
; #1175, chaque ouverture passait par Render_InvalidateAllCaches, qui jetait
; aussi les composites de tables, le HUD et les panneaux : leur recuisson a la
; frame suivante faisait un a-coup visible quand James passait la porte.
Func Render_RefreshClassroomDoor()
    Render_RebuildStaticScene()
EndFunc

; Mapping classroom_index -> room_number : 0 -> Room1, 1 -> Room2, 2 -> Room3.
; Retourne True si la porte de la salle $iRoomNumber doit etre dessinee
; ouverte (cutscene d'arrivee active ET salle ciblee = salle active).
Func Render_IsClassroomDoorOpen($iRoomNumber)
    If Not $g_bSchoolIntroDoorOpen Then Return False
    Local $iActiveRoomNumber = 1
    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            $iActiveRoomNumber = 2
        Case 2
            $iActiveRoomNumber = 3
    EndSwitch
    Return ($iRoomNumber = $iActiveRoomNumber)
EndFunc

; Dessine la porte de la salle de classe a la meme position relative dans
; les 3 salles. Choisit close ou open selon Render_IsClassroomDoorOpen.
Func Render_DrawClassroomDoorToGraphics($hGraphics, $iRoomX, $iRoomY, $iRoomNumber)
    Local $iDoorX = $iRoomX + $CLASSROOM_DOOR_OFFSET_X
    Local $iDoorY = $iRoomY + $CLASSROOM_DOOR_OFFSET_Y
    Local $iDoorAsset = $ASSET_DOOR_CLOSE_2

    If Render_IsClassroomDoorOpen($iRoomNumber) Then
        $iDoorAsset = $ASSET_DOOR_OPEN_2
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $iDoorAsset, $iDoorX, $iDoorY)
EndFunc

; ============================================================================
; Groupes de decor extraits des plans fixes (issue #615) : le bureau de James
; (chaque salle) et la table du globe (salle 1) sont dessines dans le TRI DE
; PROFONDEUR de la salle ACTIVE pour que les assistants (Peggy derriere le
; bureau, Eddy pres du globe) passent correctement derriere. Les salles non
; actives continuent de les dessiner dans leur plan statique.
; ============================================================================

; Asset d'un groupe de decor : en direct pour la cuisson d'un plan statique,
; depuis sa copie pre-agrandie quand le groupe est redessine a chaque frame dans
; le tri de profondeur de la salle active (issue #1193).
Func Render_DrawDecorGroupAsset($hGraphics, $iAsset, $iWorldX, $iWorldY, $bPerFrame)
    If $bPerFrame Then
        Render_DrawAssetWorldPrescaledToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
    Else
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
    EndIf
EndFunc

Func Render_DrawClassroomDeskGroupAtToGraphics($hGraphics, $iRoomX, $iRoomY, $bPerFrame = False)
    Render_DrawDecorGroupAsset($hGraphics, $ASSET_DESK, $iRoomX + 106, $iRoomY + 103, $bPerFrame)
    ; Fournitures : fournitures-prof.png de l'original, papiers glisses sous la
    ; mallette compris (issue #1413).
    Render_DrawDecorGroupAsset($hGraphics, $ASSET_DESK_STUFF, $iRoomX + 112, $iRoomY + 104, $bPerFrame)
    Render_DrawDecorGroupAsset($hGraphics, $ASSET_CORBEILLE, $iRoomX + 128, $iRoomY + 117, $bPerFrame)
EndFunc

Func Render_DrawActiveRoomDeskGroup()
    Render_DrawClassroomDeskGroupAtToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tScene[$SCENE_ACTIVE_ROOM_X], $g_tScene[$SCENE_ACTIVE_ROOM_Y], True)
    ; La mallette de James, quand il ne l'a pas en main (issue #1199).
    TeacherSuitcase_DrawOnDesk($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tScene[$SCENE_ACTIVE_ROOM_X], $g_tScene[$SCENE_ACTIVE_ROOM_Y])
EndFunc

; Cle de profondeur du groupe bureau : ligne au sol de la table (meme patron
; que les tables d'eleves : y - 1 + hauteur).
Func Render_GetActiveRoomDeskGroupDepthY()
    Return $g_tScene[$SCENE_ACTIVE_ROOM_Y] + 103 + Render_GetAssetHeight($ASSET_DESK) - 1
EndFunc

; Cle de profondeur de James dans la salle active, face au bureau (issue #1199).
; L'original trie par case (Iso.calcDepth : cx + cy) : le bureau est l'Iso
; (DESK.x, DESK.y - 1) au centre de sa case, et James passe devant lui des que
; sa position en cases depasse la sienne. La cle du bureau est calee sur
; l'espace des marcheurs (ancre + 28 = pieds + 11), celle de James sur ses pieds
; + 4 : arrivant au bureau par la gauche, James (case 14 a 14,9 en cx + cy)
; restait derriere quelques images alors qu'il est devant. Des que ses pieds
; sont devant ceux d'un James pose au centre de la case du bureau (meme hauteur
; au sol : 7 unites par case), sa cle passe juste devant celle du bureau. Seul
; un James dont le sprite peut chevaucher le bureau est concerne : ailleurs, sa
; cle reste la sienne face aux tables.
Func Render_GetTeacherClassroomDepthY()
    Local $fDepth = Render_GetTeacherFloorDecorDepthY(Render_GetTeacherDepthY())
    Local $fDeskLeft = Render_GetActiveRoomDeskGroupWorldX()
    Local $fHalfJames = $JAMES_FRAME_WIDTH / 2
    If $g_tScene[$SCENE_PROF_X] < $fDeskLeft - $fHalfJames Then Return $fDepth
    If $g_tScene[$SCENE_PROF_X] > $fDeskLeft + Render_GetAssetWidth($ASSET_DESK) + $fHalfJames Then Return $fDepth
    Local $iDeskX = 0, $iDeskY = 0
    NavGrid_GetPoint($NAV_POINT_DESK, $iDeskX, $iDeskY)
    Local $fDeskFeetX = 0, $fDeskFeetY = 0
    NavClass_CaseToFeet($iDeskX, $iDeskY - 1, $fDeskFeetX, $fDeskFeetY)
    If $g_tScene[$SCENE_PROF_Y] < $fDeskFeetY Then Return $fDepth
    Local $fDeskDepth = Render_GetActiveRoomDeskGroupDepthY()
    If $fDepth <= $fDeskDepth Then Return $fDeskDepth + 0.5
    Return $fDepth
EndFunc

Func Render_GetActiveRoomDeskGroupWorldX()
    Return $g_tScene[$SCENE_ACTIVE_ROOM_X] + 106
EndFunc

; Pendant son animation (issue #1258), le globe vient de la feuille du clip :
; dans le tri de profondeur de la salle 1 active, il prend la place de l'asset ;
; dans le plan statique, il est omis (dessine par-dessus par DecorFx).
Func Render_DrawRoom1GlobeGroupAtToGraphics($hGraphics, $iRoom1X, $iRoom1Y, $bPerFrame = False)
    Render_DrawDecorGroupAsset($hGraphics, $ASSET_GLOBE_TABLE, $iRoom1X + 174, $iRoom1Y + 149, $bPerFrame)
    ; Porte claquee (issue #1485) : le globe et sa feuille sautent, pas leur table.
    Local $iHopY = ($bPerFrame ? DecorFx_GlobeHopY() : 0)
    If Not DecorFx_IsGlobeAnimating() Then
        Render_DrawDecorGroupAsset($hGraphics, $ASSET_DECO_GLOBE, $iRoom1X + 182, $iRoom1Y + 141 + $iHopY, $bPerFrame)
    ElseIf $bPerFrame Then
        DecorFx_DrawGlobeAt($hGraphics, $iRoom1X, $iRoom1Y + $iHopY)
    EndIf
    Render_DrawDecorGroupAsset($hGraphics, $ASSET_DECO_PAPER_SHEET, $iRoom1X + 175, $iRoom1Y + 150 + $iHopY, $bPerFrame)
EndFunc

Func Render_DrawRoom1GlobeGroup()
    Render_DrawRoom1GlobeGroupAtToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_1_Y], True)
EndFunc

Func Render_GetRoom1GlobeGroupDepthY()
    Return $g_tScene[$SCENE_ROOM_1_Y] + 149 + Render_GetAssetHeight($ASSET_GLOBE_TABLE) - 1
EndFunc

Func Render_GetRoom1GlobeGroupWorldX()
    Return $g_tScene[$SCENE_ROOM_1_X] + 174
EndFunc

; Decor pose au sol au milieu des salles (issue #1177) : piles de papiers,
; projecteurs, table d'appoint. Meme traitement que le bureau et le globe : dans
; la salle ACTIVE, chacun est trie par profondeur avec James, les assistants et
; les eleves qui marchent (l'original les trie tous par case, Iso.calcDepth) ;
; ailleurs, il reste dans le plan statique. Une ligne = salle (0..2), asset,
; decalage monde depuis le coin de la salle, saison : toujours, hors Noel, ou a
; Noel seulement (le sapin des maths remplace sa pile de papiers, issue #1200).
; Les deux dernieres colonnes sont la case de l'element dans l'original
; (MiscFurn / Iso de Manager.hx), qui regle son tri face a James (issue #1274).
Global Enum $FLOOR_DECOR_ROOM = 0, $FLOOR_DECOR_ASSET, $FLOOR_DECOR_DX, $FLOOR_DECOR_DY, $FLOOR_DECOR_SEASON, $FLOOR_DECOR_CX, $FLOOR_DECOR_CY, $FLOOR_DECOR_COLS
Global Enum $FLOOR_DECOR_ALWAYS = 0, $FLOOR_DECOR_NOT_XMAS, $FLOOR_DECOR_XMAS
Global Const $g_aFloorDecor[6][$FLOOR_DECOR_COLS] = [ _
        [1, $ASSET_PAPER_1, 94, 93, $FLOOR_DECOR_NOT_XMAS, 4, 9], _
        [1, $ASSET_PAPER_2, 164, 136, $FLOOR_DECOR_ALWAYS, 9, 9], _
        [1, $ASSET_DECO_VIDEOPROJECTEUR, 174, 132, $FLOOR_DECOR_ALWAYS, 9, 9], _
        [2, $ASSET_DECO_VIDEOPROJECTEUR, 76, 94, $FLOOR_DECOR_ALWAYS, 3, 10], _
        [2, $ASSET_TABLE_3, 136, 121, $FLOOR_DECOR_ALWAYS, 7, 9], _
        [1, $ASSET_XMAS_TREE_1, $XMAS_CLASS_FLOOR_TREE_X, $XMAS_CLASS_FLOOR_TREE_Y, $FLOOR_DECOR_XMAS, 4, 9]]

; Vrai si l'element $iItem est pose en cette saison.
Func Render_IsFloorDecorItemShown($iItem)
    Switch $g_aFloorDecor[$iItem][$FLOOR_DECOR_SEASON]
        Case $FLOOR_DECOR_NOT_XMAS
            Return Not Xmas_IsActive()
        Case $FLOOR_DECOR_XMAS
            Return Xmas_IsActive()
    EndSwitch
    Return True
EndFunc

; Vrai si le decor au sol de la salle $iRoom passe par le tri de profondeur.
Func Render_IsFloorDecorDepthSorted($iRoom)
    Return (Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) = $iRoom)
EndFunc

; Acces par fonction pour RenderStudents.au3, inclus avant ce module.
Func Render_GetFloorDecorCount()
    Return UBound($g_aFloorDecor)
EndFunc

Func Render_IsFloorDecorItemDepthSorted($iItem)
    If Not Render_IsFloorDecorItemShown($iItem) Then Return False
    Return Render_IsFloorDecorDepthSorted($g_aFloorDecor[$iItem][$FLOOR_DECOR_ROOM])
EndFunc

; Dessine l'element $iItem de $g_aFloorDecor dans le plan statique de sa salle,
; sauf s'il passe par le tri de profondeur (salle active).
Func Render_DrawFloorDecorInPlan($hGraphics, $iItem, $iRoomX, $iRoomY)
    If Not Render_IsFloorDecorItemShown($iItem) Then Return
    If Render_IsFloorDecorDepthSorted($g_aFloorDecor[$iItem][$FLOOR_DECOR_ROOM]) Then Return
    Render_DrawAssetWorldToGraphics($hGraphics, $g_aFloorDecor[$iItem][$FLOOR_DECOR_ASSET], _
            $iRoomX + $g_aFloorDecor[$iItem][$FLOOR_DECOR_DX], $iRoomY + $g_aFloorDecor[$iItem][$FLOOR_DECOR_DY])
EndFunc

; Element au sol de la salle active, dans le tri de profondeur.
Func Render_DrawActiveRoomFloorDecor($iItem)
    ; Redessine a chaque frame : copie pre-agrandie (issue #1193).
    Render_DrawAssetWorldPrescaledToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aFloorDecor[$iItem][$FLOOR_DECOR_ASSET], _
            $g_tScene[$SCENE_ACTIVE_ROOM_X] + $g_aFloorDecor[$iItem][$FLOOR_DECOR_DX], _
            $g_tScene[$SCENE_ACTIVE_ROOM_Y] + $g_aFloorDecor[$iItem][$FLOOR_DECOR_DY])
EndFunc

; Cle de profondeur : ligne au sol de l'element (meme patron que les tables).
Func Render_GetActiveRoomFloorDecorDepthY($iItem)
    Return $g_tScene[$SCENE_ACTIVE_ROOM_Y] + $g_aFloorDecor[$iItem][$FLOOR_DECOR_DY] _
            + Render_GetAssetHeight($g_aFloorDecor[$iItem][$FLOOR_DECOR_ASSET]) - 1
EndFunc

Func Render_GetActiveRoomFloorDecorWorldX($iItem)
    Return $g_tScene[$SCENE_ACTIVE_ROOM_X] + $g_aFloorDecor[$iItem][$FLOOR_DECOR_DX]
EndFunc

; Meme regle face au decor au sol de la salle active (issue #1274) : la table
; posee sur l'estrade des sciences passait devant James, dessine 3 unites plus
; haut sur l'estrade alors que la cle de la table reste la ligne au sol de son
; sprite. Comme Iso.calcDepth, on compare les cases : James (pieds ramenes au
; sol de l'estrade) est devant un element des que Std.int((cx + cy) * 7) depasse
; celui de l'element, pose au centre de sa case. Il passe alors juste devant la
; cle de l'element. Seuls les elements que son sprite peut chevaucher comptent.
Func Render_GetTeacherFloorDecorDepthY($fDepth)
    Local $fHalfJames = $JAMES_FRAME_WIDTH / 2
    Local $fTeacherX = $g_tScene[$SCENE_PROF_X]
    Local $fCaseX = 0, $fCaseY = 0, $bCaseKnown = False
    For $i = 0 To UBound($g_aFloorDecor) - 1
        If Not Render_IsFloorDecorItemDepthSorted($i) Then ContinueLoop
        Local $fLeft = Render_GetActiveRoomFloorDecorWorldX($i)
        If $fTeacherX < $fLeft - $fHalfJames Then ContinueLoop
        If $fTeacherX > $fLeft + Render_GetAssetWidth($g_aFloorDecor[$i][$FLOOR_DECOR_ASSET]) + $fHalfJames Then ContinueLoop
        Local $fItemDepth = Render_GetActiveRoomFloorDecorDepthY($i)
        If $fDepth > $fItemDepth Then ContinueLoop
        If Not $bCaseKnown Then
            NavClass_FeetToCase($fTeacherX, $g_tScene[$SCENE_PROF_Y], $fCaseX, $fCaseY)
            $bCaseKnown = True
        EndIf
        Local $iItemSum = $g_aFloorDecor[$i][$FLOOR_DECOR_CX] + $g_aFloorDecor[$i][$FLOOR_DECOR_CY]
        If Floor(($fCaseX + $fCaseY) * 7) > $iItemSum * 7 Then $fDepth = $fItemDepth + 0.5
    Next
    Return $fDepth
EndFunc

Func Render_DrawRoomPlanRoom1FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_1, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ESTRADE_1, $iRoom1X + 51, $iRoom1Y + 97)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_CLASSROOM_0, $iRoom1X + 3, $iRoom1Y - 3)
    Render_DrawClassroomDoorToGraphics($hGraphics, $iRoom1X, $iRoom1Y, 1)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_1, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_COUCOU, $iRoom1X + 210, $iRoom1Y + 24)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PLANISPHERE, $iRoom1X + 233, $iRoom1Y + 33)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DRAWINGS, $iRoom1X + 295, $iRoom1Y + 67)
    Render_DrawAssetWorldToGraphics($hGraphics, ($g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_1] ? $ASSET_ARMOIRE_DOUBLE_OPEN_FLIP : $ASSET_ARMOIRE_DOUBLE_FLIP), $iRoom1X + 317, $iRoom1Y + 78)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_COFFRE_FORT, $iRoom1X + 114, $iRoom1Y + 29)
    ; Sapin de Noel (0, 6), pose avant l'armoire de la meme case (issue #1200).
    Xmas_DrawClassWallTree($hGraphics, $iRoom1X, $iRoom1Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_SIMPLE, $iRoom1X + 86, $iRoom1Y + 46)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI_FLIP, $iRoom1X + 28, $iRoom1Y + 78)
    ; Bureau et table du globe : dessines ici seulement si la salle 1 n'est pas
    ; la classe active (sinon ils passent par le tri de profondeur, issue #615).
    If Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) <> 0 Then
        Render_DrawClassroomDeskGroupAtToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
        Render_DrawRoom1GlobeGroupAtToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
    EndIf
EndFunc

Func Render_DrawRoomPlanRoom2FixedToGraphics($hGraphics, $iRoom2X, $iRoom2Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_2, $iRoom2X, $iRoom2Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ESTRADE_2, $iRoom2X + 51, $iRoom2Y + 97)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_CLASSROOM_0, $iRoom2X + 3, $iRoom2Y - 3)
    Render_DrawClassroomDoorToGraphics($hGraphics, $iRoom2X, $iRoom2Y, 2)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_BOTTOM_2, $iRoom2X, $iRoom2Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom2X + 189, $iRoom2Y + 22)
    ; Hamster exclu pendant son animation (dessine en dynamique par DecorFx).
    If Not DecorFx_IsHamsterAnimating() Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HAMSTER, $iRoom2X + 189, $iRoom2Y + 23)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DRAWINGS, $iRoom2X + 239, $iRoom2Y + 39)
    ; Aquarium : anime dans la salle active (Render_DrawActiveRoomLiveDecor,
    ; issue #1177), fige ailleurs.
    If Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) <> 1 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_AQUARIUM_FLASK, $iRoom2X + 254, $iRoom2Y + 62)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_AQUARIUM, $iRoom2X + 258, $iRoom2Y + 48)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_SIMPLE_FLIP, $iRoom2X + 295, $iRoom2Y + 65)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_PROF_MUR, $iRoom2X + 112, $iRoom2Y + 43)
    Render_DrawAssetWorldToGraphics($hGraphics, ($g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_2] ? $ASSET_ARMOIRE_DOUBLE_OPEN : $ASSET_ARMOIRE_DOUBLE), $iRoom2X + 86, $iRoom2Y + 43)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_SIMPLE, $iRoom2X + 72, $iRoom2Y + 53)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MATH_CARDE_1_FLIP, $iRoom2X + 28, $iRoom2Y + 80)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MATH_CARDE_2_FLIP, $iRoom2X + 37, $iRoom2Y + 72)
    ; Piles de papiers et projecteur : via le tri de profondeur quand la salle 2
    ; est active (issue #1177).
    Render_DrawFloorDecorInPlan($hGraphics, 0, $iRoom2X, $iRoom2Y)
    ; Sapin de Noel (4, 9), a la place de la pile de papiers (issue #1200).
    Render_DrawFloorDecorInPlan($hGraphics, 5, $iRoom2X, $iRoom2Y)
    ; Bureau : via le tri de profondeur quand la salle 2 est active (issue #615).
    If Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) <> 1 Then
        Render_DrawClassroomDeskGroupAtToGraphics($hGraphics, $iRoom2X, $iRoom2Y)
    EndIf
    Render_DrawFloorDecorInPlan($hGraphics, 1, $iRoom2X, $iRoom2Y)
    Render_DrawFloorDecorInPlan($hGraphics, 2, $iRoom2X, $iRoom2Y)
EndFunc

Func Render_DrawRoomPlanRoom3FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_3, $iRoom3X, $iRoom3Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WALL_CLASSROOM_2, $iRoom3X + 3, $iRoom3Y - 3)
    Render_DrawClassroomDoorToGraphics($hGraphics, $iRoom3X, $iRoom3Y, 3)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ESTRADE_3, $iRoom3X + 51, $iRoom3Y + 97)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE_FLIP, $iRoom3X + 179, $iRoom3Y + 11)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE_FLIP, $iRoom3X + 193, $iRoom3Y + 17)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DRAWINGS, $iRoom3X + 211, $iRoom3Y + 25)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ORDI, $iRoom3X + 203, $iRoom3Y + 35)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, $iRoom3X + 281, $iRoom3Y + 64)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EXTINCTEUR, $iRoom3X + 309, $iRoom3Y + 83)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE_FLIP, $iRoom3X + 319, $iRoom3Y + 81)
    ; Potions (0, 6) : remplacees par le sapin a Noel (issue #1200).
    If Xmas_IsActive() Then
        Xmas_DrawClassWallTree($hGraphics, $iRoom3X, $iRoom3Y)
    Else
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ETAGERES_SCIENCE, $iRoom3X + 86, $iRoom3Y + 44)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, ($g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_3] ? $ASSET_ARMOIRE_DOUBLE_OPEN : $ASSET_ARMOIRE_DOUBLE), $iRoom3X + 30, $iRoom3Y + 71)
    ; Projecteur et table d'appoint : via le tri de profondeur quand la salle 3
    ; est active (issue #1177).
    Render_DrawFloorDecorInPlan($hGraphics, 3, $iRoom3X, $iRoom3Y)
    ; Bureau : via le tri de profondeur quand la salle 3 est active (issue #615).
    If Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) <> 2 Then
        Render_DrawClassroomDeskGroupAtToGraphics($hGraphics, $iRoom3X, $iRoom3Y)
    EndIf
    Render_DrawFloorDecorInPlan($hGraphics, 4, $iRoom3X, $iRoom3Y)
EndFunc

Func Render_DrawRoomPlanRoom4FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BG_CLASSROOM_4, $iRoom4X + 0, $iRoom4Y + 1)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BECANE, $iRoom4X + 154, $iRoom4Y + 11)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BECANE_MUR, $iRoom4X + 130, $iRoom4Y + 19)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLEAU_LIEGE_FLIP, $iRoom4X + 301, $iRoom4Y + 67)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 235, $iRoom4Y + 48)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 252, $iRoom4Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 275, $iRoom4Y + 75)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 243, $iRoom4Y + 89)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $iRoom4X + 219, $iRoom4Y + 80)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 223, $iRoom4Y + 54)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 240, $iRoom4Y + 62)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 264, $iRoom4Y + 80)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 229, $iRoom4Y + 95)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2, $iRoom4X + 208, $iRoom4Y + 85)
EndFunc

Func Render_DrawRooms()
    Render_DrawRoomsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], True)
    ; Repli sans cache (bitmaps de couches indisponibles) : toutes les salles
    ; sont dessinees dans l'appel ci-dessus, donc le decor de rue reste
    ; correctement apres elles ici (issue #670).
    Render_DrawRoomPlanOutsideFixedToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_1_Y], $g_tScene[$SCENE_ROOM_2_X], $g_tScene[$SCENE_ROOM_2_Y], $g_tScene[$SCENE_ROOM_3_X], $g_tScene[$SCENE_ROOM_3_Y])
EndFunc

Func Render_DrawRoomsForegroundToGraphics($hGraphics, $iMinRoom)
    If $iMinRoom > 4 Then Return
    Local $iRoom1X = $g_tScene[$SCENE_ROOM_1_X]
    Local $iRoom1Y = $g_tScene[$SCENE_ROOM_1_Y]
    Local $iRoom2X = $g_tScene[$SCENE_ROOM_2_X]
    Local $iRoom2Y = $g_tScene[$SCENE_ROOM_2_Y]
    Local $iRoom3X = $g_tScene[$SCENE_ROOM_3_X]
    Local $iRoom3Y = $g_tScene[$SCENE_ROOM_3_Y]
    Local $iRoom4X = $iRoom3X - 168
    Local $iRoom4Y = $iRoom3Y + 83

    If $iMinRoom <= 2 Then
        Local $hOtherCorridor2Cache = Render_EnsureRoomPlanOtherCorridor2Cache($iRoom1X, $iRoom1Y)
        If $hOtherCorridor2Cache <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $hOtherCorridor2Cache, 0, 0)
        Else
            Render_DrawRoomPlanOtherCorridor2FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
        EndIf
        Local $hRoom2Cache = Render_EnsureRoomPlanRoom2Cache($iRoom2X, $iRoom2Y)
        If $hRoom2Cache <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom2Cache, 0, 0)
        Else
            Render_DrawRoomPlanRoom2FixedToGraphics($hGraphics, $iRoom2X, $iRoom2Y)
        EndIf
        If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON] Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom2X + 130, $iRoom2Y + 124)
        EndIf
        Render_DrawWallStreetWindowSuns($hGraphics, 1, $iRoom2X + 48, $iRoom2Y + 31)
    EndIf

    If $iMinRoom <= 3 Then
        Render_DrawClassroomFrontWallToGraphics($hGraphics, 1, $ASSET_WALL_BOTTOM_3, $iRoom3X, $iRoom3Y, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
        Local $hRoom3Cache = Render_EnsureRoomPlanRoom3Cache($iRoom3X, $iRoom3Y)
        If $hRoom3Cache <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom3Cache, 0, 0)
        Else
            Render_DrawRoomPlanRoom3FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y)
        EndIf
        If $g_tScene[$SCENE_ACTIVE_CLASSROOM] = 2 Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, $iRoom3X + 241, $iRoom3Y + 44)
        EndIf
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKULLY_SHADOW, $iRoom3X + 72, $iRoom3Y + 58)
        If Not DecorFx_IsSkullyAnimating() Then
            Render_DrawSkullyToGraphics($hGraphics, $iRoom3X + 72, $iRoom3Y + 58)
        EndIf
        If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2] Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom3X + 32, $iRoom3Y + 86)
        EndIf
        Render_DrawWallStreetWindowSuns($hGraphics, 2, $iRoom3X + 48, $iRoom3Y + 32)
    EndIf

    Render_DrawClassroomFrontWallToGraphics($hGraphics, 2, $ASSET_WALL_FRONT, $iRoom3X + 6, $iRoom3Y + 86, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    Local $hRoom4Cache = Render_EnsureRoomPlanRoom4Cache($iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    If $hRoom4Cache <> 0 Then
        _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom4Cache, 0, 0)
    Else
        Render_DrawRoomPlanRoom4FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
    EndIf
EndFunc

Func Render_DrawRoomsForegroundFixedToGraphics($hGraphics, $iMinRoom)
    If $iMinRoom > 4 Then Return
    Local $iRoom1X = $g_tScene[$SCENE_ROOM_1_X]
    Local $iRoom1Y = $g_tScene[$SCENE_ROOM_1_Y]
    Local $iRoom2X = $g_tScene[$SCENE_ROOM_2_X]
    Local $iRoom2Y = $g_tScene[$SCENE_ROOM_2_Y]
    Local $iRoom3X = $g_tScene[$SCENE_ROOM_3_X]
    Local $iRoom3Y = $g_tScene[$SCENE_ROOM_3_Y]
    Local $iRoom4X = $iRoom3X - 168
    Local $iRoom4Y = $iRoom3Y + 83

    If $iMinRoom <= 2 Then
        Render_DrawRoomPlanOtherCorridor2FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
        Render_DrawRoomPlanRoom2FixedToGraphics($hGraphics, $iRoom2X, $iRoom2Y)
        If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON] Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom2X + 130, $iRoom2Y + 124)
        EndIf
        Render_DrawWallStreetWindowSuns($hGraphics, 1, $iRoom2X + 48, $iRoom2Y + 31)
    EndIf

    If $iMinRoom <= 3 Then
        Render_DrawClassroomFrontWallToGraphics($hGraphics, 1, $ASSET_WALL_BOTTOM_3, $iRoom3X, $iRoom3Y, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
        Render_DrawRoomPlanRoom3FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y)
        If $g_tScene[$SCENE_ACTIVE_CLASSROOM] = 2 Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, $iRoom3X + 241, $iRoom3Y + 44)
        EndIf
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKULLY_SHADOW, $iRoom3X + 72, $iRoom3Y + 58)
        If Not DecorFx_IsSkullyAnimating() Then
            Render_DrawSkullyToGraphics($hGraphics, $iRoom3X + 72, $iRoom3Y + 58)
        EndIf
        If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2] Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom3X + 32, $iRoom3Y + 86)
        EndIf
        Render_DrawWallStreetWindowSuns($hGraphics, 2, $iRoom3X + 48, $iRoom3Y + 32)
    EndIf

    Render_DrawClassroomFrontWallToGraphics($hGraphics, 2, $ASSET_WALL_FRONT, $iRoom3X + 6, $iRoom3Y + 86, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    Render_DrawRoomPlanRoom4FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
EndFunc

Func Render_ShouldDrawRoomBlock($iSplitPass, $iRoomRank, $bPre)
    If $iSplitPass = $ROOMS_SPLIT_ALL Then
        Return True
    EndIf
    Local $iActiveRank = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) + 1
    Local $bBefore = ($iRoomRank < $iActiveRank) Or ($iRoomRank = $iActiveRank And $bPre)
    If $iSplitPass = $ROOMS_SPLIT_BEFORE_ACTIVE Then
        Return $bBefore
    EndIf
    Return (Not $bBefore)
EndFunc

Func Render_DrawRoomsToGraphics($hGraphics, $bIncludeDynamicTables = True, $iMaxRoom = 4, $iSplitPass = $ROOMS_SPLIT_ALL)
    Local $bDrawPre1 = Render_ShouldDrawRoomBlock($iSplitPass, 1, True)
    Local $bDrawRoom1 = Render_ShouldDrawRoomBlock($iSplitPass, 1, False)
    Local $bDrawPre2 = Render_ShouldDrawRoomBlock($iSplitPass, 2, True)
    Local $bDrawRoom2 = Render_ShouldDrawRoomBlock($iSplitPass, 2, False)
    Local $bDrawPre3 = Render_ShouldDrawRoomBlock($iSplitPass, 3, True)
    Local $bDrawRoom3 = Render_ShouldDrawRoomBlock($iSplitPass, 3, False)
    Local $bDrawPre4 = Render_ShouldDrawRoomBlock($iSplitPass, 4, True)
    Local $bDrawRoom4 = Render_ShouldDrawRoomBlock($iSplitPass, 4, False)

    Local $iRoom1X = $g_tScene[$SCENE_ROOM_1_X]
    Local $iRoom1Y = $g_tScene[$SCENE_ROOM_1_Y]
    Local $iRoom2X = $g_tScene[$SCENE_ROOM_2_X]
    Local $iRoom2Y = $g_tScene[$SCENE_ROOM_2_Y]
    Local $iRoom3X = $g_tScene[$SCENE_ROOM_3_X]
    Local $iRoom3Y = $g_tScene[$SCENE_ROOM_3_Y]
    Local $iRoom4X = $iRoom3X - 168
    Local $iRoom4Y = $iRoom3Y + 83

        ; Static decor behind the tactical entities.
    Local $aCorridorWallAssets = [$ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, $ASSET_WALLPART_4, $ASSET_WALLPART_0, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, _
                                $ASSET_WALLPART_4, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, $ASSET_WALLPART_0, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_1, _
                                $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_6]
    Local $aCorridorWallAssets2 = [$ASSET_WALLPART_7, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0, $ASSET_WALLPART_0]

    If $bDrawPre1 Then
        Local $hOtherBackCache = Render_EnsureRoomPlanOtherBackCache()
        If $hOtherBackCache <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $hOtherBackCache, 0, 0)
        Else
            Render_DrawRoomPlanOtherBackFixedToGraphics($hGraphics)
        EndIf

        Local $hOtherCorridor1Cache = Render_EnsureRoomPlanOtherCorridor1Cache($aCorridorWallAssets, $aCorridorWallAssets2)
        If $hOtherCorridor1Cache <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $hOtherCorridor1Cache, 0, 0)
        Else
            Render_DrawRoomPlanOtherCorridor1FixedToGraphics($hGraphics, $aCorridorWallAssets, $aCorridorWallAssets2)
        EndIf
    EndIf

    If $bDrawRoom1 Then
        Local $hRoom1Cache = Render_EnsureRoomPlanRoom1Cache($iRoom1X, $iRoom1Y)
        If $hRoom1Cache <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom1Cache, 0, 0)
        Else
            Render_DrawRoomPlanRoom1FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
        EndIf
        If Not DecorFx_IsBonaparteAnimating() Then
            Render_DrawBonaparteToGraphics($hGraphics, $iRoom1X + $BONAPARTE_ROOM_OFFSET_X, $iRoom1Y + $BONAPARTE_ROOM_OFFSET_Y)
        EndIf

        Render_DrawClassroomFrontWallToGraphics($hGraphics, 0, $ASSET_WALL_FRONT, $iRoom1X + 6, $iRoom1Y + 86, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
        Render_DrawWallStreetWindowSuns($hGraphics, 0, $iRoom1X + 48, $iRoom1Y + 32)
    EndIf

    If $iMaxRoom >= 2 Then
        If $bDrawPre2 Then
            Local $hOtherCorridor2Cache = Render_EnsureRoomPlanOtherCorridor2Cache($iRoom1X, $iRoom1Y)
            If $hOtherCorridor2Cache <> 0 Then
                _GDIPlus_GraphicsDrawImage($hGraphics, $hOtherCorridor2Cache, 0, 0)
            Else
                Render_DrawRoomPlanOtherCorridor2FixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y)
            EndIf
        EndIf
        If $bDrawRoom2 Then
            Local $hRoom2Cache = Render_EnsureRoomPlanRoom2Cache($iRoom2X, $iRoom2Y)
            If $hRoom2Cache <> 0 Then
                _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom2Cache, 0, 0)
            Else
                Render_DrawRoomPlanRoom2FixedToGraphics($hGraphics, $iRoom2X, $iRoom2Y)
            EndIf
            If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON] Then
                Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom2X + 130, $iRoom2Y + 124)
            EndIf
            Render_DrawWallStreetWindowSuns($hGraphics, 1, $iRoom2X + 48, $iRoom2Y + 31)
        EndIf
    EndIf

    If $iMaxRoom >= 3 Then
        If $bDrawPre3 Then
            Render_DrawClassroomFrontWallToGraphics($hGraphics, 1, $ASSET_WALL_BOTTOM_3, $iRoom3X, $iRoom3Y, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
        EndIf
        If $bDrawRoom3 Then
            Local $hRoom3Cache = Render_EnsureRoomPlanRoom3Cache($iRoom3X, $iRoom3Y)
            If $hRoom3Cache <> 0 Then
                _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom3Cache, 0, 0)
            Else
                Render_DrawRoomPlanRoom3FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y)
            EndIf
            If $g_tScene[$SCENE_ACTIVE_CLASSROOM] = 2 Then
                Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LAVABO_3, $iRoom3X + 241, $iRoom3Y + 44)
            EndIf
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SKULLY_SHADOW, $iRoom3X + 72, $iRoom3Y + 58)
            If Not DecorFx_IsSkullyAnimating() Then
                Render_DrawSkullyToGraphics($hGraphics, $iRoom3X + 72, $iRoom3Y + 58)
            EndIf
            If $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2] Then
                Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_VIDEOPROJECTEUR_ON, $iRoom3X + 32, $iRoom3Y + 86)
            EndIf
            Render_DrawWallStreetWindowSuns($hGraphics, 2, $iRoom3X + 48, $iRoom3Y + 32)
        EndIf
    EndIf

    If $iMaxRoom >= 4 Then
        If $bDrawPre4 Then
            Render_DrawClassroomFrontWallToGraphics($hGraphics, 2, $ASSET_WALL_FRONT, $iRoom3X + 6, $iRoom3Y + 86, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
        EndIf
        If $bDrawRoom4 Then
            Local $hRoom4Cache = Render_EnsureRoomPlanRoom4Cache($iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
            If $hRoom4Cache <> 0 Then
                _GDIPlus_GraphicsDrawImage($hGraphics, $hRoom4Cache, 0, 0)
            Else
                Render_DrawRoomPlanRoom4FixedToGraphics($hGraphics, $iRoom3X, $iRoom3Y, $iRoom4X, $iRoom4Y)
            EndIf
        EndIf
    EndIf

    ; Props de rue (agent, abri, feu rouge) : position inchangee (statique,
    ; dessines tot). Le bus/voleur/skateur/passant se dessinent juste apres,
    ; devant ces props mais avant les entites de classe (issues #309/#662/#664/
    ; #666) ; contrairement au wall_street/bg_street (issue #670), ils ne sont
    ; pas concernes par le recouvrement par les salles en couche foreground.
    ; Ils suivent la salle active, donc la passe FROM_ACTIVE.
    If $bDrawRoom4 Then
        Render_DrawRoomPlanStreetPropsFixedToGraphics($hGraphics, $iRoom1X, $iRoom1Y, $iRoom3X, $iRoom3Y)
    EndIf

    If $bIncludeDynamicTables And $bDrawRoom4 Then
        Render_DrawChairs()
        Render_DrawTablesTop()
    EndIf
EndFunc

; $iAltHead / $iFlip ci-dessous : -1 = l'etat de la scene, 0 / 1 = impose (bestiaire
; du forum, issue #1266).
Func Render_DrawBonaparteToGraphics($hGraphics, $iWorldX, $iWorldY, $iScreenOffsetX = 0, $iScreenOffsetY = 0, $iAltHead = -1)
    Local $iBodyAsset = $ASSET_BONAPARTE_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    Local $iHatAsset = $ASSET_BONAPARTE_HAT
    Local $iBodyX = Render_WorldToScreenX($iWorldX) + $iScreenOffsetX
    Local $iBodyY = Render_WorldToScreenY($iWorldY) + $iScreenOffsetY

    If $iAltHead < 0 Then $iAltHead = ($g_tScene[$SCENE_BONAPARTE_ALT_HEAD] ? 1 : 0)
    If $iAltHead = 1 Then
        $iHeadAsset = $ASSET_SKULLY_HEAD_2
    EndIf

    Local $iHeadX = $iBodyX + Render_ScaledOffset(4)
    Local $iHeadY = $iBodyY - Render_ScaledOffset(0)
    Local $iHatX = $iHeadX - Render_ScaledOffset(5)
    Local $iHatY = $iHeadY - Render_ScaledOffset(7)

    Render_DrawAssetScreenToGraphics($hGraphics, $iBodyAsset, $iBodyX, $iBodyY, $WORLD_RENDER_SCALE)
    Render_DrawAssetScreenToGraphics($hGraphics, $iHeadAsset, $iHeadX, $iHeadY, $WORLD_RENDER_SCALE)
    Render_DrawAssetScreenToGraphics($hGraphics, $iHatAsset, $iHatX, $iHatY, $WORLD_RENDER_SCALE)
EndFunc

; $iJawOpen : machoire ouverte (tete 2) pendant sa replique de fin de cours
; (issue #1286) ; -1 = l'etat de la scene, 0 / 1 = impose.
Func Render_DrawSkullyToGraphics($hGraphics, $iWorldX, $iWorldY, $iScreenOffsetX = 0, $iScreenOffsetY = 0, $iFlip = -1, $iJawOpen = -1)
    Local $iBodyAsset = $ASSET_SKULLY_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    If $iJawOpen < 0 Then $iJawOpen = (DecorFx_IsSkullyJawOpen() ? 1 : 0)
    If $iJawOpen = 1 And $g_aAssets[$ASSET_SKULLY_HEAD_2] <> 0 Then $iHeadAsset = $ASSET_SKULLY_HEAD_2
    Local $iBodyX = Render_WorldToScreenX($iWorldX) + $iScreenOffsetX
    Local $iBodyY = Render_WorldToScreenY($iWorldY) + $iScreenOffsetY
    Local $iHeadOffsetX = 4
    Local $iBodyOffsetX = 0

    If $iFlip < 0 Then $iFlip = ($g_tScene[$SCENE_SKULLY_FLIP] ? 1 : 0)
    If $iFlip = 1 Then
        $iBodyAsset = $ASSET_SKULLY_BODY_FLIP
        $iHeadAsset = ($iHeadAsset = $ASSET_SKULLY_HEAD_2 And $g_aAssets[$ASSET_SKULLY_HEAD_2_FLIP] <> 0) ? $ASSET_SKULLY_HEAD_2_FLIP : $ASSET_SKULLY_HEAD_1_FLIP
        $iHeadOffsetX = Render_GetAssetWidth($ASSET_SKULLY_BODY) - Render_GetAssetWidth($ASSET_SKULLY_HEAD_1) - $iHeadOffsetX
        $iBodyOffsetX = 3
    EndIf

    $iBodyX += Render_ScaledOffset($iBodyOffsetX)

    Local $iHeadX = $iBodyX + Render_ScaledOffset($iHeadOffsetX)
    Local $iHeadY = $iBodyY - Render_ScaledOffset(0)

    Render_DrawAssetScreenToGraphics($hGraphics, $iBodyAsset, $iBodyX, $iBodyY, $WORLD_RENDER_SCALE)
    Render_DrawAssetScreenToGraphics($hGraphics, $iHeadAsset, $iHeadX, $iHeadY, $WORLD_RENDER_SCALE)
EndFunc

Func Render_DrawWallStripToGraphics($hGraphics, ByRef $aWallAssets, $iBaseWorldX, $iBaseWorldY, $bDrawReflection = False, $bReverse = False)
    Local $iStepX = 14
    If $bReverse Then
        $iStepX = -14
    EndIf

    For $i = UBound($aWallAssets, 1) - 1 To 0 Step -1
        Local $iAsset = $aWallAssets[$i]
        Local $iWorldX = $iBaseWorldX + ($i * $iStepX)
        Local $iWorldY = $iBaseWorldY - ($i * 7)

        If $bDrawReflection Then
            Render_DrawWallReflectionWorldToGraphics($hGraphics, $iAsset, $iWorldX + 0, $iWorldY + 31, $bReverse)
        EndIf

        If $bReverse Then
            Render_DrawWallFlipWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Else
            Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        EndIf
    Next
EndFunc

Func Render_DrawWallReflectionWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY, $bReverse = False)
    Local $hReflection = $g_aWallReflectionAssets[$iAsset]
    If $bReverse Then
        $hReflection = $g_aWallReflectionFlipAssets[$iAsset]
    EndIf
    If $hReflection = 0 Then
        Return
    EndIf

    Local $iBaseScreenX = Render_WorldToScreenX($iWorldX)
    Local $iBaseScreenY = Render_WorldToScreenY($iWorldY)
    Local $iBaseWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iBaseHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
    Local $iReflectionWidth = Render_ScaledSize($g_aWallReflectionWidths[$iAsset])
    Local $iReflectionHeight = Render_ScaledSize($g_aWallReflectionHeights[$iAsset])
    Local $iReflectionX = $iBaseScreenX + ($iBaseWidth - $iReflectionWidth)
    Local $iReflectionY = $iBaseScreenY + $iBaseHeight - $iReflectionHeight - Int($iReflectionWidth / 2)

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hReflection, $iReflectionX, $iReflectionY, $iReflectionWidth, $iReflectionHeight)
EndFunc

Func Render_DrawWallFlipWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf

    Local $hFlip = $g_aWallFlipAssets[$iAsset]
    If $hFlip = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hFlip, $iScreenX, $iScreenY, $iWidth, $iHeight)
EndFunc

Func Render_DrawGroundReflectionWorldToGraphics($hGraphics, $iReflectionAsset, $iWorldX, $iWorldY)
    If $g_aAssets[$iReflectionAsset] = 0 Then
        Return
    EndIf

    Local $iOffsetY = Int(Render_GetAssetHeight($iReflectionAsset) - (Render_GetAssetWidth($iReflectionAsset) / 2) + 2)
    Render_DrawAssetWorldToGraphics($hGraphics, $iReflectionAsset, $iWorldX, $iWorldY + $iOffsetY)
EndFunc

; Lumiere des fenetres ouvertes d'une salle, cuite dans sa couche. Celle de la
; salle ACTIVE n'y est pas : elle s'anime a la fermeture et se dessine a chaque
; image (Render_DrawActiveRoomLiveDecor, issue #1177).
Func Render_DrawWallStreetWindowSuns($hGraphics, $iWallIndex, $iWallWorldX, $iWallWorldY)
    If $iWallIndex = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) Then Return
    For $i = 0 To 3
        If $g_aWallStreetWindowSun[$iWallIndex][$i] = 0 Then ContinueLoop
        DecorAnim_DrawWindowSun($hGraphics, $iWallIndex, $iWallWorldX, $iWallWorldY, $i, $DECOR_WINDOW_SUN_COL_OPEN)
    Next
EndFunc

; Coin des fenetres du mur sur rue de la salle $iRoom (0..2) : meme base que les
; clics et le survol (Scene_HandleWallStreetWindowClick).
Func Render_GetWallStreetWindowBase($iRoom, ByRef $iWallX, ByRef $iWallY)
    Switch $iRoom
        Case 1
            $iWallX = $g_tScene[$SCENE_ROOM_2_X] + 48
            $iWallY = $g_tScene[$SCENE_ROOM_2_Y] + 31
        Case 2
            $iWallX = $g_tScene[$SCENE_ROOM_3_X] + 48
            $iWallY = $g_tScene[$SCENE_ROOM_3_Y] + 32
        Case Else
            $iWallX = $g_tScene[$SCENE_ROOM_1_X] + 48
            $iWallY = $g_tScene[$SCENE_ROOM_1_Y] + 32
    EndSwitch
EndFunc

Func Render_GetBonaparteScreenBounds(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Local $iBodyAsset = $ASSET_BONAPARTE_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    Local $iHatAsset = $ASSET_BONAPARTE_HAT
    Local $iBodyX = Render_WorldToScreenX($g_tScene[$SCENE_ROOM_1_X] + $BONAPARTE_ROOM_OFFSET_X)
    Local $iBodyY = Render_WorldToScreenY($g_tScene[$SCENE_ROOM_1_Y] + $BONAPARTE_ROOM_OFFSET_Y)
    Local $iBodyWidth = Render_ScaledSize(Render_GetAssetWidth($iBodyAsset))
    Local $iBodyHeight = Render_ScaledSize(Render_GetAssetHeight($iBodyAsset))

    If $g_tScene[$SCENE_BONAPARTE_ALT_HEAD] Then
        $iHeadAsset = $ASSET_SKULLY_HEAD_2
    EndIf

    Local $iHeadWidth = Render_ScaledSize(Render_GetAssetWidth($iHeadAsset))
    Local $iHeadHeight = Render_ScaledSize(Render_GetAssetHeight($iHeadAsset))
    Local $iHatWidth = Render_ScaledSize(Render_GetAssetWidth($iHatAsset))
    Local $iHatHeight = Render_ScaledSize(Render_GetAssetHeight($iHatAsset))
    Local $iHeadX = $iBodyX + Int(($iBodyWidth - $iHeadWidth) / 2)
    Local $iHeadY = $iBodyY - Int($iHeadHeight * 0.45)
    Local $iHatX = $iHeadX + Int(($iHeadWidth - $iHatWidth) / 2)
    Local $iHatY = $iHeadY - Int($iHatHeight * 0.5)

    $iLeft = $iBodyX
    If $iHeadX < $iLeft Then
        $iLeft = $iHeadX
    EndIf
    If $iHatX < $iLeft Then
        $iLeft = $iHatX
    EndIf

    $iTop = $iBodyY
    If $iHeadY < $iTop Then
        $iTop = $iHeadY
    EndIf
    If $iHatY < $iTop Then
        $iTop = $iHatY
    EndIf

    $iRight = $iBodyX + $iBodyWidth
    If $iHeadX + $iHeadWidth > $iRight Then
        $iRight = $iHeadX + $iHeadWidth
    EndIf
    If $iHatX + $iHatWidth > $iRight Then
        $iRight = $iHatX + $iHatWidth
    EndIf

    $iBottom = $iBodyY + $iBodyHeight
    If $iHeadY + $iHeadHeight > $iBottom Then
        $iBottom = $iHeadY + $iHeadHeight
    EndIf
    If $iHatY + $iHatHeight > $iBottom Then
        $iBottom = $iHatY + $iHatHeight
    EndIf
EndFunc

Func Render_GetSkullyScreenBounds(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Local $iBodyAsset = $ASSET_SKULLY_BODY
    Local $iHeadAsset = $ASSET_SKULLY_HEAD_1
    Local $iBodyX = Render_WorldToScreenX($g_tScene[$SCENE_ROOM_3_X] + 72)
    Local $iBodyY = Render_WorldToScreenY($g_tScene[$SCENE_ROOM_3_Y] + 58)
    Local $iBodyWidth = Render_ScaledSize(Render_GetAssetWidth($iBodyAsset))
    Local $iBodyHeight = Render_ScaledSize(Render_GetAssetHeight($iBodyAsset))
    Local $iHeadOffsetX = 4

    If $g_tScene[$SCENE_SKULLY_FLIP] Then
        $iBodyAsset = $ASSET_SKULLY_BODY_FLIP
        $iHeadAsset = $ASSET_SKULLY_HEAD_1_FLIP
        $iBodyWidth = Render_ScaledSize(Render_GetAssetWidth($iBodyAsset))
        $iBodyHeight = Render_ScaledSize(Render_GetAssetHeight($iBodyAsset))
        $iHeadOffsetX = Render_GetAssetWidth($ASSET_SKULLY_BODY) - Render_GetAssetWidth($ASSET_SKULLY_HEAD_1) - $iHeadOffsetX
    EndIf

    Local $iHeadWidth = Render_ScaledSize(Render_GetAssetWidth($iHeadAsset))
    Local $iHeadHeight = Render_ScaledSize(Render_GetAssetHeight($iHeadAsset))
    Local $iHeadX = $iBodyX + Render_ScaledOffset($iHeadOffsetX)
    Local $iHeadY = $iBodyY - Render_ScaledOffset(0)

    $iLeft = $iBodyX
    If $iHeadX < $iLeft Then
        $iLeft = $iHeadX
    EndIf

    $iTop = $iBodyY
    If $iHeadY < $iTop Then
        $iTop = $iHeadY
    EndIf

    $iRight = $iBodyX + $iBodyWidth
    If $iHeadX + $iHeadWidth > $iRight Then
        $iRight = $iHeadX + $iHeadWidth
    EndIf

    $iBottom = $iBodyY + $iBodyHeight
    If $iHeadY + $iHeadHeight > $iBottom Then
        $iBottom = $iHeadY + $iHeadHeight
    EndIf
EndFunc

Func Render_GetAquariumScreenBounds(ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Local $iScreenX = Render_WorldToScreenX($g_tScene[$SCENE_ROOM_2_X] + 261)
    Local $iScreenY = Render_WorldToScreenY($g_tScene[$SCENE_ROOM_2_Y] + 48)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_AQUARIUM))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_AQUARIUM))

    $iLeft = $iScreenX
    $iTop = $iScreenY
    $iRight = $iScreenX + $iWidth
    $iBottom = $iScreenY + $iHeight
EndFunc

; Bounds ecran d'un asset de decor dessine au monde (roomX+dx, roomY+dy). Meme
; convention que les bounds specifiques ci-dessus, factorisee pour les objets
; de decor interactifs au survol (issue #719 : hamster, globe, coucou...).
Func Render_GetWorldAssetScreenBoundsAt($iAsset, $iWorldX, $iWorldY, ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    $iLeft = $iScreenX
    $iTop = $iScreenY
    $iRight = $iScreenX + Render_ScaledSize(Render_GetAssetWidth($iAsset))
    $iBottom = $iScreenY + Render_ScaledSize(Render_GetAssetHeight($iAsset))
EndFunc

; Bounds ecran d'un rectangle exprime en coordonnees monde (coin haut-gauche
; -> coin bas-droit). Sert a l'interrupteur, inclus dans la texture du mur et
; donc sans asset propre (issue #719).
Func Render_GetWorldRectScreenBounds($iWorldX1, $iWorldY1, $iWorldX2, $iWorldY2, ByRef $iLeft, ByRef $iTop, ByRef $iRight, ByRef $iBottom)
    $iLeft = Render_WorldToScreenX($iWorldX1)
    $iTop = Render_WorldToScreenY($iWorldY1)
    $iRight = Render_WorldToScreenX($iWorldX2)
    $iBottom = Render_WorldToScreenY($iWorldY2)
EndFunc
