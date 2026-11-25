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
; luminosite (six valeurs possibles), les alentours par salle, ancres au monde
; (issue #1296). GDI+ n'a ni overlay ni hardlight : les neons prennent la
; couleur que l'overlay blanc donnerait au sol de la salle (sa teinte, saturee :
; un blanc en melange normal delavait le sol), l'obscurite une opacite calee
; sur la luminance du sol de la salle, comme la lumiere des fenetres
; (DecorAnimRules.au3, LightRules_HardlightDarkEquivalent).
; ============================================================================

; Marge des alentours autour de la vue, en unites monde (tremblement d'ecran).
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

; Piece du losange des alentours (voir la section Alentours).
Global $g_hClassLightSurround = 0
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

; Debut de cours (School_BeginCourseArrival) : setNeon(true) de la fin d'init,
; joue entre Sfx.disable() (l. 778) et Sfx.enable() (l. 1403) et sous le voile de
; chargement : ni son, ni « Clic. » (issue #1494).
Func ClassLight_OnCourseStart()
    $g_bClassLightNeon = True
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

; Obscurite seule, par-dessus la salle et ses acteurs (DP_MASK). Repli de
; ClassLight_DrawSurround quand la piece des alentours manque : sinon
; l'obscurite est cuite dans cette piece (issue #1296, point 3).
Func ClassLight_DrawDarkness($hGraphics)
    If $hGraphics = 0 Then Return
    Local $fDarkness = ClassLight_GetDarknessAlpha()
    If $fDarkness <= 0.001 Then Return
    ClassLight_EnsureDarkness($fDarkness)
    LightLayers_Draw($hGraphics, $g_hClassLightDarkness, $g_fClassLightDarknessX, $g_fClassLightDarknessY)
EndFunc

;--- Alentours ----------------------------------------------------------------------
; Le calque des alentours est le grand rectangle de l'original troue du losange
; de la salle, flou. Il ne depend que de la salle : il est ancre au monde et
; cuit une fois par salle, jamais quand la camera bouge (issue #1296). Le flou
; ne porte qu'a $CLASS_LIGHT_SURROUND_REACH unites : au-dela des bords du
; losange et du rectangle, le calque est uniforme. Il se pose donc en trois
; morceaux, chacun limite a sa zone par une decoupe (clip) :
;   - l'aplat : interieur du rectangle (rogne de la portee du flou), hors de la
;     piece du losange. Un bitmap de la taille de la vue, rempli du pixel brut
;     de l'interieur, relu dans la piece du losange ;
;   - la piece du losange : la boite du losange elargie de la portee du flou,
;     cuite une fois a sa place dans le monde ;
;   - les bords du rectangle, quand la vue s'en approche (travelings depuis la
;     rue) : des tuiles de $CLASS_LIGHT_SURROUND_TILE unites calees sur le monde,
;     cuites a la premiere vue et gardees.
; Chaque morceau est cuit comme l'ancien calque taille sur la vue (meme forme,
; meme marge d'elan $CLASS_LIGHT_SURROUND_STAGE_PAD) : le resultat est le meme
; au pixel pres.

; Portee du flou des alentours, unites monde : un point plus loin de tout bord
; vaut l'aplat. La marge d'elan de la cuisson, plus le pixel du lissage et
; celui de l'agrandissement bilineaire.
Global Const $CLASS_LIGHT_SURROUND_REACH = $CLASS_LIGHT_SURROUND_STAGE_PAD + 2
; Marge de la piece du losange autour de sa boite, unites monde : la portee du
; flou des alentours, et assez pour contenir l'obscurite (flou de
; $LIGHT_ROOM_BLUR_X), cuite dans la piece (issue #1296, point 3).
Global Const $CLASS_LIGHT_SURROUND_PIECE_PAD = $LIGHT_ROOM_BLUR_X + 2
; Cote des tuiles des bords du rectangle, unites monde.
Global Const $CLASS_LIGHT_SURROUND_TILE = 128

Global $g_sClassLightSurroundKey = ""
; Rectangle de l'original, et son interieur rogne de la portee du flou
; (x0, y0, x1, y1, monde).
Global $g_aClassLightSurroundRect[4] = [0, 0, 0, 0]
Global $g_aClassLightSurroundInner[4] = [0, 0, 0, 0]
; Pixel brut de l'aplat, -1 tant qu'il n'est pas relu.
Global $g_iClassLightSurroundFlat = -1
Global $g_hClassLightSurroundFlat = 0
; Piece du losange avec l'obscurite cuite dedans (ClassLight_GetSurroundPiece).
Global $g_hClassLightSurroundLit = 0
Global $g_sClassLightSurroundLitKey = ""
Global $g_sClassLightSurroundFlatKey = ""
; Tuiles des bords : cle "i|j" -> bitmap (0 si la cuisson a echoue).
Global $g_mClassLightSurroundTiles[]

; Le rectangle de l'original troue du losange de la salle (remplissage alterne :
; le second contour evide le premier), cuit sur le rectangle monde demande.
Func ClassLight_BakeSurroundRegion($fWorldX, $fWorldY, $fWidth, $fHeight)
    Local $hStage = LightLayers_Begin($fWorldX, $fWorldY, $fWidth, $fHeight, _
            $LIGHT_ROOM_BLUR_X, $LIGHT_ROOM_BLUR_Y, $CLASS_LIGHT_SURROUND_STAGE_PAD)
    If $hStage = 0 Then Return 0
    Local $aPoly = LightLayers_ClassRoomPolygon()
    Local $aGdi = LightLayers_GdiPolygon($aPoly)
    Local $hPath = _GDIPlus_PathCreate(0)
    _GDIPlus_PathAddRectangle($hPath, $g_aClassLightSurroundRect[0], $g_aClassLightSurroundRect[1], _
            $LIGHT_SURROUND_RECT_W, $LIGHT_SURROUND_RECT_H)
    _GDIPlus_PathAddPolygon($hPath, $aGdi)
    _GDIPlus_GraphicsFillPath($hStage, $hPath, Render_GetSolidBrush(0xFFFFFFFF))
    _GDIPlus_PathDispose($hPath)
    Local $iW = 0, $iH = 0
    Return LightLayers_End($LIGHT_WHITE_MASK_RGB, $LIGHT_SURROUND_FILL_ALPHA, $iW, $iH)
EndFunc

; Vide les tuiles des bords.
Func ClassLight_DisposeSurroundTiles()
    For $sKey In MapKeys($g_mClassLightSurroundTiles)
        If $g_mClassLightSurroundTiles[$sKey] <> 0 Then _GDIPlus_BitmapDispose($g_mClassLightSurroundTiles[$sKey])
    Next
    Local $mEmpty[]
    $g_mClassLightSurroundTiles = $mEmpty
EndFunc

; Geometrie et piece du losange de la salle active, refaites au changement de
; salle seulement.
Func ClassLight_EnsureSurround()
    Local $iRoom = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    Local $sKey = $iRoom & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_X] & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    If $sKey == $g_sClassLightSurroundKey Then Return ($g_hClassLightSurround <> 0)
    $g_sClassLightSurroundKey = $sKey
    If $g_hClassLightSurround <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightSurround)
    $g_hClassLightSurround = 0
    $g_iClassLightSurroundFlat = -1
    $g_sClassLightSurroundFlatKey = ""
    ClassLight_DisposeSurroundTiles()
    Render_RegisterDisposer("ClassLight_Dispose")

    ; drawRect(-200, -100, ...) depuis le coin de l'original.
    Local $fOriginX = 0, $fOriginY = 0
    LightLayers_ClassFloorIsoToWorld(0, 0, $fOriginX, $fOriginY)
    $g_aClassLightSurroundRect[0] = $fOriginX - $SKS_UNITS_ORIG_CENTER_X + $LIGHT_SURROUND_RECT_X
    $g_aClassLightSurroundRect[1] = $fOriginY - $SKS_UNITS_ORIG_CENTER_Y + $LIGHT_SURROUND_RECT_Y
    $g_aClassLightSurroundRect[2] = $g_aClassLightSurroundRect[0] + $LIGHT_SURROUND_RECT_W
    $g_aClassLightSurroundRect[3] = $g_aClassLightSurroundRect[1] + $LIGHT_SURROUND_RECT_H
    For $i = 0 To 3
        $g_aClassLightSurroundInner[$i] = $g_aClassLightSurroundRect[$i] + ($i < 2 ? 1 : -1) * $CLASS_LIGHT_SURROUND_REACH
    Next

    ; Piece du losange, sur des unites entieres (calage des pixels de la cuisson
    ; identique a celui de l'ancien calque, pose sur la camera entiere).
    Local $aPoly = LightLayers_ClassRoomPolygon()
    Local $fMinX = 0, $fMinY = 0, $fMaxX = 0, $fMaxY = 0
    LightLayers_PolygonBounds($aPoly, $fMinX, $fMinY, $fMaxX, $fMaxY)
    $g_fClassLightSurroundX = Floor($fMinX) - $CLASS_LIGHT_SURROUND_PIECE_PAD
    ; Origine x paire, comme les tuiles : le flou de GDI+ ecarte d'une unite
    ; certains pixels selon la parite de l'origine x de l'etage (l'ancien calque
    ; changeait ainsi a chaque recuisson sur une camera impaire).
    If BitAND($g_fClassLightSurroundX, 1) Then $g_fClassLightSurroundX -= 1
    $g_fClassLightSurroundY = Floor($fMinY) - $CLASS_LIGHT_SURROUND_PIECE_PAD
    Local $fRight = Ceiling($fMaxX) + $CLASS_LIGHT_SURROUND_PIECE_PAD
    Local $fBottom = Ceiling($fMaxY) + $CLASS_LIGHT_SURROUND_PIECE_PAD
    ; La piece doit tenir dans l'interieur : son pourtour y vaut l'aplat.
    If Not LightRules_RectInside($g_fClassLightSurroundX, $g_fClassLightSurroundY, $fRight, $fBottom, $g_aClassLightSurroundInner) Then Return False
    $g_hClassLightSurround = ClassLight_BakeSurroundRegion($g_fClassLightSurroundX, $g_fClassLightSurroundY, _
            $fRight - $g_fClassLightSurroundX, $fBottom - $g_fClassLightSurroundY)
    If $g_hClassLightSurround = 0 Then Return False
    ; Coin de la piece : a la portee du flou de tout bord, il vaut l'aplat.
    $g_iClassLightSurroundFlat = LightLayers_ReadRawPixel($g_hClassLightSurround, 0, 0)
    Return True
EndFunc

; Piece du losange avec l'obscurite cuite dedans (issue #1296, point 3) : un
; seul calque plein ecran pose par frame au lieu de deux. Refaite quand la
; luminosite change (six valeurs possibles). Le melange des deux voiles cuit
; d'avance peut s'ecarter de +-1/255 de leur pose successive sur les bords
; flous ou ils se recouvrent. Rend la piece a poser (celle des alentours seuls
; quand il n'y a pas d'obscurite).
Func ClassLight_GetSurroundPiece()
    Local $fDarkness = ClassLight_GetDarknessAlpha()
    If $fDarkness <= 0.001 Then Return $g_hClassLightSurround
    ClassLight_EnsureDarkness($fDarkness)
    If $g_hClassLightDarkness = 0 Then Return $g_hClassLightSurround
    Local $sKey = $g_sClassLightSurroundKey & "|" & $g_sClassLightDarknessKey
    If $sKey == $g_sClassLightSurroundLitKey And $g_hClassLightSurroundLit <> 0 Then Return $g_hClassLightSurroundLit
    $g_sClassLightSurroundLitKey = $sKey
    If $g_hClassLightSurroundLit <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightSurroundLit)
    Local $iW = _GDIPlus_ImageGetWidth($g_hClassLightSurround)
    Local $iH = _GDIPlus_ImageGetHeight($g_hClassLightSurround)
    $g_hClassLightSurroundLit = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
    If $g_hClassLightSurroundLit = 0 Then Return $g_hClassLightSurround
    Local $hGfx = _GDIPlus_ImageGetGraphicsContext($g_hClassLightSurroundLit)
    ; Copie des alentours, puis l'obscurite par-dessus en melange normal, a son
    ; decalage dans la piece (unites entieres : pas de reechantillonnage).
    _GDIPlus_GraphicsSetCompositingMode($hGfx, 1)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hClassLightSurround, 0, 0, $iW, $iH)
    _GDIPlus_GraphicsSetCompositingMode($hGfx, 0)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hClassLightDarkness, _
            ($g_fClassLightDarknessX - $g_fClassLightSurroundX) * $WORLD_RENDER_SCALE, _
            ($g_fClassLightDarknessY - $g_fClassLightSurroundY) * $WORLD_RENDER_SCALE, _
            _GDIPlus_ImageGetWidth($g_hClassLightDarkness), _GDIPlus_ImageGetHeight($g_hClassLightDarkness))
    _GDIPlus_GraphicsDispose($hGfx)
    Return $g_hClassLightSurroundLit
EndFunc

; Aplat de la taille de la vue et de sa marge, rempli du pixel brut de
; l'interieur. Refait si la taille de la vue change.
Func ClassLight_EnsureSurroundFlat($iW, $iH)
    Local $sKey = $g_sClassLightSurroundKey & "|" & $iW & "|" & $iH
    If $sKey == $g_sClassLightSurroundFlatKey Then Return ($g_hClassLightSurroundFlat <> 0)
    $g_sClassLightSurroundFlatKey = $sKey
    If $g_hClassLightSurroundFlat <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightSurroundFlat)
    $g_hClassLightSurroundFlat = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
    If $g_hClassLightSurroundFlat = 0 Then Return False
    If Not LightLayers_FillRaw($g_hClassLightSurroundFlat, $g_iClassLightSurroundFlat) Then
        _GDIPlus_BitmapDispose($g_hClassLightSurroundFlat)
        $g_hClassLightSurroundFlat = 0
        Return False
    EndIf
    Return True
EndFunc

; Tuile ($iTileX, $iTileY) des bords du rectangle, cuite a la premiere demande.
Func ClassLight_GetSurroundTile($iTileX, $iTileY)
    Local $sKey = $iTileX & "|" & $iTileY
    If MapExists($g_mClassLightSurroundTiles, $sKey) Then Return $g_mClassLightSurroundTiles[$sKey]
    Local $hTile = ClassLight_BakeSurroundRegion($iTileX * $CLASS_LIGHT_SURROUND_TILE, $iTileY * $CLASS_LIGHT_SURROUND_TILE, _
            $CLASS_LIGHT_SURROUND_TILE, $CLASS_LIGHT_SURROUND_TILE)
    $g_mClassLightSurroundTiles[$sKey] = $hTile
    Return $hTile
EndFunc

; Decoupe ecran d'un rectangle monde (x0, y0, x1, y1). $iMode : 0 remplace,
; 1 intersection, 4 exclusion.
Func ClassLight_ClipWorldRect($hGraphics, $fX0, $fY0, $fX1, $fY1, $iMode)
    Local $iX = Render_WorldToScreenX($fX0)
    Local $iY = Render_WorldToScreenY($fY0)
    _GDIPlus_GraphicsSetClipRect($hGraphics, $iX, $iY, Render_WorldToScreenX($fX1) - $iX, Render_WorldToScreenY($fY1) - $iY, $iMode)
EndFunc

; Par-dessus toute la scene (DP_MASK) : les alentours de la salle active et son
; obscurite, reunis. Couvre la vue et sa marge de tremblement, comme l'ancien
; calque taille sur la vue.
Func ClassLight_DrawSurround($hGraphics)
    If $hGraphics = 0 Then Return
    If Not ClassLight_EnsureSurround() Then
        ClassLight_DrawDarkness($hGraphics)
        Return
    EndIf
    Local $iViewW = $g_tEngine[$ENGINE_LOGICAL_WIDTH] / $WORLD_RENDER_SCALE + 2 * $CLASS_LIGHT_SURROUND_PAD
    Local $iViewH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] / $WORLD_RENDER_SCALE + 2 * $CLASS_LIGHT_SURROUND_PAD
    Local $aView[4]
    $aView[0] = Render_GetSnappedCameraX() - $CLASS_LIGHT_SURROUND_PAD
    $aView[1] = Render_GetSnappedCameraY() - $CLASS_LIGHT_SURROUND_PAD
    $aView[2] = $aView[0] + $iViewW
    $aView[3] = $aView[1] + $iViewH
    Local $iRight = $g_fClassLightSurroundX + _GDIPlus_ImageGetWidth($g_hClassLightSurround) / $WORLD_RENDER_SCALE
    Local $iBottom = $g_fClassLightSurroundY + _GDIPlus_ImageGetHeight($g_hClassLightSurround) / $WORLD_RENDER_SCALE

    ; Aplat : vue x interieur, hors de la piece du losange.
    Local $aInner = $g_aClassLightSurroundInner
    If LightRules_RectsOverlap($aView, $aInner) And _
            ClassLight_EnsureSurroundFlat(Ceiling($iViewW * $WORLD_RENDER_SCALE), Ceiling($iViewH * $WORLD_RENDER_SCALE)) Then
        ClassLight_ClipWorldRect($hGraphics, $aView[0], $aView[1], $aView[2], $aView[3], 0)
        ClassLight_ClipWorldRect($hGraphics, $aInner[0], $aInner[1], $aInner[2], $aInner[3], 1)
        ClassLight_ClipWorldRect($hGraphics, $g_fClassLightSurroundX, $g_fClassLightSurroundY, $iRight, $iBottom, 4)
        LightLayers_Draw($hGraphics, $g_hClassLightSurroundFlat, $aView[0], $aView[1])
    EndIf

    ; Piece du losange, dans l'interieur, obscurite comprise.
    ClassLight_ClipWorldRect($hGraphics, $aView[0], $aView[1], $aView[2], $aView[3], 0)
    LightLayers_Draw($hGraphics, ClassLight_GetSurroundPiece(), $g_fClassLightSurroundX, $g_fClassLightSurroundY)

    ; Bords du rectangle : vue hors de l'interieur, jusqu'a la portee du flou
    ; au-dela du rectangle (plus loin, le calque est transparent).
    If Not LightRules_RectInside($aView[0], $aView[1], $aView[2], $aView[3], $aInner) Then
        Local $aOuter[4]
        For $i = 0 To 3
            $aOuter[$i] = $g_aClassLightSurroundRect[$i] + ($i < 2 ? -1 : 1) * $CLASS_LIGHT_SURROUND_REACH
        Next
        If LightRules_RectsOverlap($aView, $aOuter) Then
            ClassLight_ClipWorldRect($hGraphics, $aInner[0], $aInner[1], $aInner[2], $aInner[3], 4)
            Local $iTileX0 = 0, $iTileY0 = 0, $iTileX1 = 0, $iTileY1 = 0
            LightRules_SurroundTileRange($aView, $aOuter, $CLASS_LIGHT_SURROUND_TILE, $iTileX0, $iTileY0, $iTileX1, $iTileY1)
            For $iTileY = $iTileY0 To $iTileY1
                For $iTileX = $iTileX0 To $iTileX1
                    ; Tuile toute dans l'interieur : couverte par l'aplat.
                    If LightRules_RectInside($iTileX * $CLASS_LIGHT_SURROUND_TILE, $iTileY * $CLASS_LIGHT_SURROUND_TILE, _
                            ($iTileX + 1) * $CLASS_LIGHT_SURROUND_TILE, ($iTileY + 1) * $CLASS_LIGHT_SURROUND_TILE, $aInner) Then ContinueLoop
                    LightLayers_Draw($hGraphics, ClassLight_GetSurroundTile($iTileX, $iTileY), _
                            $iTileX * $CLASS_LIGHT_SURROUND_TILE, $iTileY * $CLASS_LIGHT_SURROUND_TILE)
                Next
            Next
        EndIf
    EndIf
    _GDIPlus_GraphicsResetClip($hGraphics)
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
    If $g_hClassLightSurroundFlat <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightSurroundFlat)
    ClassLight_DisposeSurroundTiles()
    $g_hClassLightTile = 0
    $g_hClassLightNeons = 0
    $g_hClassLightDarkness = 0
    $g_hClassLightSurround = 0
    $g_hClassLightSurroundFlat = 0
    If $g_hClassLightSurroundLit <> 0 Then _GDIPlus_BitmapDispose($g_hClassLightSurroundLit)
    $g_hClassLightSurroundLit = 0
    $g_sClassLightSurroundLitKey = ""
    $g_sClassLightNeonsKey = ""
    $g_sClassLightDarknessKey = ""
    $g_sClassLightSurroundKey = ""
    $g_sClassLightSurroundFlatKey = ""
    $g_iClassLightSurroundFlat = -1
EndFunc
