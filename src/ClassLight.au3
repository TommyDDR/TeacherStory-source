#include-once
#include <GDIPlus.au3>

; ============================================================================
; Lumiere de la classe (issue #1200)
; ----------------------------------------------------------------------------
; Manager.hx, cas Class :
;   - neons (l. 2075) : quatre taches de lumiere floues au centre de la salle,
;     en « overlay », sur le sol et sous les acteurs ;
;   - interrupteur pres de la porte (l. 2091) : allume ou eteint les neons, son
;     click a 0.6 et mot « Clic. » ;
;   - obscurite (l. 1896) : losange sombre flou sur la salle, en « hardlight »,
;     d'opacite 1 - lum (updateLight, l. 2893) : 0.9, moins 0.2 par fenetre
;     fermee, plus 0.8 neons allumes ;
;   - alentours (l. 1873) : voile clair autour de la salle.
; Les neons s'allument a l'arrivee en cours (setNeon(true) en fin d'init) et
; James les eteint en sortant (ring, l. 4732).
;
; Les trois calques sont cuits une fois (LightLayers.au3) et reposes a chaque
; frame : les neons par salle et par jour, l'obscurite a chaque changement de
; luminosite (six valeurs possibles), les alentours tant que la camera reste
; dans leur marge. GDI+ n'a ni overlay ni hardlight : les neons prennent la
; couleur que l'overlay blanc donnerait au sol de la salle (sa teinte, saturee :
; un blanc en melange normal delavait le sol), l'obscurite une opacite calee
; sur la luminance du sol de la salle, comme la lumiere des fenetres
; (DecorAnimRules.au3, LightRules_HardlightDarkEquivalent).
; ============================================================================

; Marge des alentours autour de la vue, en unites monde : la camera peut bouger
; d'autant (et l'ecran trembler) sans recuisson.
Global Const $CLASS_LIGHT_SURROUND_PAD = 32
; Marge de cuisson rognee autour des alentours (le flou y prend son elan).
Global Const $CLASS_LIGHT_SURROUND_STAGE_PAD = 40
; Mot « Clic. » : au-dessus de l'interrupteur.
Global Const $CLASS_LIGHT_SWITCH_WORD_DY = -12
Global Const $CLASS_LIGHT_SWITCH_WORD_RGB = 0xFFFFFF

; lightSources.get("neon").
Global $g_bClassLightNeon = True

Global $g_hClassLightTile = 0
Global $g_hClassLightNeons = 0
; Neons en overlay exact sur le decor de la couche statique
; (LightLayers_BakeOverlayOnStatic), refaits avec elle. $g_hClassLightNeons,
; teinte de la couleur moyenne du sol, n'en est que le repli.
Global $g_hClassLightNeonsLit = 0
Global $g_sClassLightNeonsLitKey = ""
Global $g_sClassLightNeonsKey = ""
Global $g_fClassLightNeonsX = 0
Global $g_fClassLightNeonsY = 0

Global $g_hClassLightDarkness = 0
Global $g_sClassLightDarknessKey = ""
Global $g_fClassLightDarknessX = 0
Global $g_fClassLightDarknessY = 0

Global $g_hClassLightSurround = 0
Global $g_iClassLightSurroundRoom = -1
Global $g_iClassLightSurroundCamX = 0
Global $g_iClassLightSurroundCamY = 0
Global $g_fClassLightSurroundX = 0
Global $g_fClassLightSurroundY = 0

;--- Etat -----------------------------------------------------------------------

Func ClassLight_IsNeonOn()
    Return $g_bClassLightNeon
EndFunc

; Nombre de fenetres fermees de la salle active.
Func ClassLight_CountClosedWindows()
    Local $iRoom = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    If $iRoom < 0 Or $iRoom >= UBound($g_aWallStreetWindowSun) Then Return 0
    Local $iClosed = 0
    For $i = 0 To UBound($g_aWallStreetWindowSun, 2) - 1
        If $g_aWallStreetWindowSun[$iRoom][$i] = 0 Then $iClosed += 1
    Next
    Return $iClosed
EndFunc

; darkness.alpha de la salle active.
Func ClassLight_GetDarknessAlpha()
    Return LightRules_DarknessAlpha(ClassLight_CountClosedWindows(), $g_bClassLightNeon)
EndFunc

; setNeon(b) : click, « Clic. » sur l'interrupteur, neons bascules. L'obscurite
; suit a la prochaine frame (son calque est cuit par luminosite).
Func ClassLight_SetNeon($bOn)
    Sound_PlaySfxEx("assets/sounds/sfx/54__SFX_click.wav", $LIGHT_SWITCH_SFX_VOLUME)
    Local $fX = 0, $fY = 0
    ClassLight_GetSwitchWorld($fX, $fY)
    Teacher_SpawnTapTextAtWorld($fX, $fY + $CLASS_LIGHT_SWITCH_WORD_DY, L10n_Get("LightSwitchNoise"), $CLASS_LIGHT_SWITCH_WORD_RGB)
    $g_bClassLightNeon = ($bOn ? True : False)
EndFunc

; Debut de cours (School_BeginCourseArrival) : setNeon(true) de la fin d'init.
Func ClassLight_OnCourseStart()
    ClassLight_SetNeon(True)
EndFunc

; Cible d'un $TCS_CALL de la fin de cours : James sorti, il eteint les neons
; s'ils sont allumes.
Func ClassLight_CbExitSwitchOff($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_bClassLightNeon Then ClassLight_SetNeon(False)
EndFunc

;--- Interrupteur -----------------------------------------------------------------

; Centre de la zone de clic, en monde : sprite de l'Iso(0, 8) + (1, 13).
Func ClassLight_GetSwitchWorld(ByRef $fWorldX, ByRef $fWorldY)
    LightLayers_ClassIsoToWorld($LIGHT_SWITCH_CX, $LIGHT_SWITCH_CY, $fWorldX, $fWorldY)
    $fWorldX += $LIGHT_SWITCH_CLICK_DX
    $fWorldY += $LIGHT_SWITCH_CLICK_DY
EndFunc

; Vrai si le point ecran est sur l'interrupteur (Iso.over : carre de demi-cote
; radius autour du point de clic).
Func ClassLight_IsPointOnSwitch($iMouseX, $iMouseY)
    If Not Scene_IsSchool() Then Return False
    Local $fX = 0, $fY = 0
    ClassLight_GetSwitchWorld($fX, $fY)
    Local $iLeft = Render_WorldToScreenX($fX - $LIGHT_SWITCH_CLICK_RADIUS)
    Local $iRight = Render_WorldToScreenX($fX + $LIGHT_SWITCH_CLICK_RADIUS)
    Local $iTop = Render_WorldToScreenY($fY - $LIGHT_SWITCH_CLICK_RADIUS)
    Local $iBottom = Render_WorldToScreenY($fY + $LIGHT_SWITCH_CLICK_RADIUS)
    Return ($iMouseX >= $iLeft And $iMouseX <= $iRight And $iMouseY >= $iTop And $iMouseY <= $iBottom)
EndFunc

; Clic sur l'interrupteur : setNeon( !lightSources.get("neon") ).
Func ClassLight_HandleSwitchClick($iMouseX, $iMouseY)
    If Not ClassLight_IsPointOnSwitch($iMouseX, $iMouseY) Then Return False
    ClassLight_SetNeon(Not $g_bClassLightNeon)
    Return True
EndFunc

;--- Neons ------------------------------------------------------------------------

; Case « light » de tiles.png, isolee une fois : dessinee depuis la feuille, ses
; voisines baveraient sur ses bords a l'agrandissement.
Func ClassLight_GetTile()
    If $g_hClassLightTile <> 0 Then Return $g_hClassLightTile
    Local $hTiles = Render_LoadImage("assets/images/gfx/tiles.png")
    If $hTiles = 0 Then Return 0
    $g_hClassLightTile = _GDIPlus_BitmapCloneArea($hTiles, $LIGHT_NEON_TILE_X, $LIGHT_NEON_TILE_Y, _
            $LIGHT_NEON_TILE_W, $LIGHT_NEON_TILE_H, $GDIP_PXF32ARGB)
    _GDIPlus_ImageDispose($hTiles)
    Render_RegisterDisposer("ClassLight_Dispose")
    Return $g_hClassLightTile
EndFunc

; Jour de la mission : deux cours par jour. Les opacites des neons en sortent
; (dayRand de l'original, seme par la progression du prof).
Func ClassLight_GetDay()
    Return Int(Int($g_tMission[$MISSION_COURSES_ELAPSED]) / 2)
EndFunc

Func ClassLight_EnsureNeons()
    Local $iRoom = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    Local $iDay = ClassLight_GetDay()
    Local $sKey = $iRoom & "|" & $iDay & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_X] & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    If $sKey == $g_sClassLightNeonsKey Then Return
    $g_sClassLightNeonsKey = $sKey
    If $g_hClassLightNeons <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightNeons)
    $g_hClassLightNeons = 0

    Local $hTile = ClassLight_GetTile()
    If $hTile = 0 Then Return

    Local $fCenterX = 0, $fCenterY = 0
    LightLayers_ClassFloorIsoToWorld($NAV_CLASS_RWID * 0.5, $NAV_CLASS_RHEI * 0.5, $fCenterX, $fCenterY)
    Local $fSpriteW = $LIGHT_NEON_TILE_W * $LIGHT_NEON_SCALE
    Local $fSpriteH = $LIGHT_NEON_TILE_H * $LIGHT_NEON_SCALE
    Local $fMinX = 0, $fMaxX = 0, $fMinY = 0, $fMaxY = 0
    For $i = 0 To $LIGHT_NEON_COUNT - 1
        If $LIGHT_NEON_OFFSETS[$i][0] < $fMinX Then $fMinX = $LIGHT_NEON_OFFSETS[$i][0]
        If $LIGHT_NEON_OFFSETS[$i][0] > $fMaxX Then $fMaxX = $LIGHT_NEON_OFFSETS[$i][0]
        If $LIGHT_NEON_OFFSETS[$i][1] < $fMinY Then $fMinY = $LIGHT_NEON_OFFSETS[$i][1]
        If $LIGHT_NEON_OFFSETS[$i][1] > $fMaxY Then $fMaxY = $LIGHT_NEON_OFFSETS[$i][1]
    Next
    ; Les taches sont ancrees en haut au centre (tiles.setDefaultCenter(0.5, 0)).
    $g_fClassLightNeonsX = Floor($fCenterX + $fMinX - $fSpriteW / 2 - $LIGHT_NEON_BLUR_X)
    $g_fClassLightNeonsY = Floor($fCenterY + $fMinY - $LIGHT_NEON_BLUR_Y)
    Local $fWidth = ($fMaxX - $fMinX) + $fSpriteW + 2 * $LIGHT_NEON_BLUR_X
    Local $fHeight = ($fMaxY - $fMinY) + $fSpriteH + 2 * $LIGHT_NEON_BLUR_Y

    Local $hStage = LightLayers_Begin($g_fClassLightNeonsX, $g_fClassLightNeonsY, $fWidth, $fHeight, _
            $LIGHT_NEON_BLUR_X, $LIGHT_NEON_BLUR_Y)
    If $hStage = 0 Then Return
    Local $iRand = HelperOfferRules_RandInit(1200 + $iDay * 31 + $iRoom)
    For $i = 0 To $LIGHT_NEON_COUNT - 1
        Local $fAlpha = LightRules_NeonAlpha(HelperOfferRules_RandNext($iRand, 1001) / 1000)
        ; Handle partage (issue #737), ne pas disposer.
        Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
        _GDIPlus_GraphicsDrawImageRectRect($hStage, $hTile, 0, 0, $LIGHT_NEON_TILE_W, $LIGHT_NEON_TILE_H, _
                $fCenterX + $LIGHT_NEON_OFFSETS[$i][0] - $fSpriteW / 2, $fCenterY + $LIGHT_NEON_OFFSETS[$i][1], _
                $fSpriteW, $fSpriteH, $hAttributes)
    Next
    Local $iW = 0, $iH = 0
    ; Taches blanches en overlay : la couleur equivalente sur le sol de la salle,
    ; a l'opacite des taches (LightRules_OverlayWhiteEquivalentRgb).
    $g_hClassLightNeons = LightLayers_End(LightRules_ClassFloorOverlayRgb($iRoom), 1, $iW, $iH)
    Render_RegisterDisposer("ClassLight_Dispose")
EndFunc

; Luminance moyenne du sol de la salle (mesuree sur bg_classroom1..3.png).
Func ClassLight_GetFloorLum($iRoom)
    If $iRoom < 0 Or $iRoom >= UBound($DECOR_WINDOW_FLOOR_LUM) Then Return 0.5
    Return $DECOR_WINDOW_FLOOR_LUM[$iRoom]
EndFunc

; Sur le sol de la salle active, sous les tables et les acteurs (DP_BG_FX).
Func ClassLight_DrawNeons($hGraphics)
    If $hGraphics = 0 Or Not $g_bClassLightNeon Then Return
    ClassLight_EnsureNeons()
    If $g_hClassLightNeons = 0 Then Return
    Local $sKey = $g_sClassLightNeonsKey & "|" & LightLayers_StaticKey()
    If $sKey <> $g_sClassLightNeonsLitKey Then
        $g_sClassLightNeonsLitKey = $sKey
        If $g_hClassLightNeonsLit <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightNeonsLit)
        $g_hClassLightNeonsLit = LightLayers_BakeOverlayOnStatic($g_hClassLightNeons, 0, 0, _
                _GDIPlus_ImageGetWidth($g_hClassLightNeons), _GDIPlus_ImageGetHeight($g_hClassLightNeons), _
                $g_fClassLightNeonsX, $g_fClassLightNeonsY)
    EndIf
    LightLayers_Draw($hGraphics, ($g_hClassLightNeonsLit <> 0 ? $g_hClassLightNeonsLit : $g_hClassLightNeons), _
            $g_fClassLightNeonsX, $g_fClassLightNeonsY)
EndFunc

;--- Obscurite --------------------------------------------------------------------

Func ClassLight_EnsureDarkness($fDarkness)
    Local $iRoom = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    Local $sKey = $iRoom & "|" & Round($fDarkness * 100) & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_X] & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    If $sKey == $g_sClassLightDarknessKey Then Return
    $g_sClassLightDarknessKey = $sKey
    If $g_hClassLightDarkness <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightDarkness)
    $g_hClassLightDarkness = 0

    Local $iRgb = 0
    Local $fAlpha = LightRules_HardlightDarkEquivalent($LIGHT_SHADOW_RGB, $LIGHT_DARKNESS_FILL_ALPHA * $fDarkness, _
            ClassLight_GetFloorLum($iRoom), $iRgb)
    If $fAlpha <= 0 Then Return

    Local $aPoly = LightLayers_ClassRoomPolygon()
    Local $fMinX = 0, $fMinY = 0, $fMaxX = 0, $fMaxY = 0
    LightLayers_PolygonBounds($aPoly, $fMinX, $fMinY, $fMaxX, $fMaxY)
    $g_fClassLightDarknessX = Floor($fMinX - $LIGHT_ROOM_BLUR_X)
    $g_fClassLightDarknessY = Floor($fMinY - $LIGHT_ROOM_BLUR_Y)
    Local $hStage = LightLayers_Begin($g_fClassLightDarknessX, $g_fClassLightDarknessY, _
            ($fMaxX - $fMinX) + 2 * $LIGHT_ROOM_BLUR_X, ($fMaxY - $fMinY) + 2 * $LIGHT_ROOM_BLUR_Y, _
            $LIGHT_ROOM_BLUR_X, $LIGHT_ROOM_BLUR_Y)
    If $hStage = 0 Then Return
    Local $hPath = _GDIPlus_PathCreate()
    Local $aGdi = LightLayers_GdiPolygon($aPoly)
    _GDIPlus_PathAddPolygon($hPath, $aGdi)
    _GDIPlus_GraphicsFillPath($hStage, $hPath, Render_GetSolidBrush(0xFFFFFFFF))
    _GDIPlus_PathDispose($hPath)
    Local $iW = 0, $iH = 0
    $g_hClassLightDarkness = LightLayers_End($iRgb, $fAlpha, $iW, $iH)
    Render_RegisterDisposer("ClassLight_Dispose")
EndFunc

; Par-dessus la salle et ses acteurs (DP_MASK).
Func ClassLight_DrawDarkness($hGraphics)
    If $hGraphics = 0 Then Return
    Local $fDarkness = ClassLight_GetDarknessAlpha()
    If $fDarkness <= 0.001 Then Return
    ClassLight_EnsureDarkness($fDarkness)
    LightLayers_Draw($hGraphics, $g_hClassLightDarkness, $g_fClassLightDarknessX, $g_fClassLightDarknessY)
EndFunc

;--- Alentours ----------------------------------------------------------------------

Func ClassLight_EnsureSurround()
    Local $iRoom = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    Local $iCamX = Render_GetSnappedCameraX()
    Local $iCamY = Render_GetSnappedCameraY()
    If $g_hClassLightSurround <> 0 And $iRoom = $g_iClassLightSurroundRoom And _
            Abs($iCamX - $g_iClassLightSurroundCamX) <= $CLASS_LIGHT_SURROUND_PAD And _
            Abs($iCamY - $g_iClassLightSurroundCamY) <= $CLASS_LIGHT_SURROUND_PAD Then
        Return
    EndIf
    If $g_hClassLightSurround <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightSurround)
    $g_hClassLightSurround = 0
    $g_iClassLightSurroundRoom = $iRoom
    $g_iClassLightSurroundCamX = $iCamX
    $g_iClassLightSurroundCamY = $iCamY

    $g_fClassLightSurroundX = $iCamX - $CLASS_LIGHT_SURROUND_PAD
    $g_fClassLightSurroundY = $iCamY - $CLASS_LIGHT_SURROUND_PAD
    Local $fWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH] / $WORLD_RENDER_SCALE + 2 * $CLASS_LIGHT_SURROUND_PAD
    Local $fHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] / $WORLD_RENDER_SCALE + 2 * $CLASS_LIGHT_SURROUND_PAD
    Local $hStage = LightLayers_Begin($g_fClassLightSurroundX, $g_fClassLightSurroundY, $fWidth, $fHeight, _
            $LIGHT_ROOM_BLUR_X, $LIGHT_ROOM_BLUR_Y, $CLASS_LIGHT_SURROUND_STAGE_PAD)
    If $hStage = 0 Then Return

    ; Le grand rectangle de l'original, troue du losange de la salle (remplissage
    ; alterne : le second contour evide le premier).
    Local $fOriginX = 0, $fOriginY = 0
    LightLayers_ClassFloorIsoToWorld(0, 0, $fOriginX, $fOriginY)
    Local $aPoly = LightLayers_ClassRoomPolygon()
    Local $aGdi = LightLayers_GdiPolygon($aPoly)
    Local $hPath = _GDIPlus_PathCreate(0)
    _GDIPlus_PathAddRectangle($hPath, $fOriginX - $SKS_UNITS_ORIG_CENTER_X + $LIGHT_SURROUND_RECT_X, _
            $fOriginY - $SKS_UNITS_ORIG_CENTER_Y + $LIGHT_SURROUND_RECT_Y, $LIGHT_SURROUND_RECT_W, $LIGHT_SURROUND_RECT_H)
    _GDIPlus_PathAddPolygon($hPath, $aGdi)
    _GDIPlus_GraphicsFillPath($hStage, $hPath, Render_GetSolidBrush(0xFFFFFFFF))
    _GDIPlus_PathDispose($hPath)
    Local $iW = 0, $iH = 0
    $g_hClassLightSurround = LightLayers_End($LIGHT_WHITE_MASK_RGB, $LIGHT_SURROUND_FILL_ALPHA, $iW, $iH)
    Render_RegisterDisposer("ClassLight_Dispose")
EndFunc

; Par-dessus toute la scene, autour de la salle active (DP_MASK).
Func ClassLight_DrawSurround($hGraphics)
    If $hGraphics = 0 Then Return
    ClassLight_EnsureSurround()
    LightLayers_Draw($hGraphics, $g_hClassLightSurround, $g_fClassLightSurroundX, $g_fClassLightSurroundY)
EndFunc

;--- Liberation -----------------------------------------------------------------------

Func ClassLight_Dispose()
    If $g_hClassLightTile <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightTile)
    If $g_hClassLightNeons <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightNeons)
    If $g_hClassLightNeonsLit <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightNeonsLit)
    $g_hClassLightNeonsLit = 0
    $g_sClassLightNeonsLitKey = ""
    If $g_hClassLightDarkness <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightDarkness)
    If $g_hClassLightSurround <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightSurround)
    $g_hClassLightTile = 0
    $g_hClassLightNeons = 0
    $g_hClassLightDarkness = 0
    $g_hClassLightSurround = 0
    $g_sClassLightNeonsKey = ""
    $g_sClassLightDarknessKey = ""
    $g_iClassLightSurroundRoom = -1
EndFunc
