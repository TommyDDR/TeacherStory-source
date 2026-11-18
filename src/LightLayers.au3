#include-once
#include <GDIPlus.au3>

; ============================================================================
; Cuisson des calques de lumiere (issue #1200)
; ----------------------------------------------------------------------------
; Les calques de lumiere de l'original sont des formes pleines passees par un
; BlurFilter, aplaties une fois (Lib.flatten) puis posees telles quelles. Meme
; principe ici : chaque calque est cuit une fois dans un bitmap PARGB a la
; resolution de l'ecran, puis blitte en 1:1 a chaque frame.
;
; La cuisson se fait en deux temps :
;   1. un « etage » a la resolution du monde, ou l'appelant dessine sa forme en
;      coordonnees monde (LightLayers_Begin rend le contexte graphique, deja
;      transforme). L'axe vertical y est etire de blurX / blurY : le flou de
;      GDI+ est isotrope, celui de Flash ne l'est pas ((64, 32), (32, 16)) ;
;   2. le flou, puis la mise a l'echelle de l'ecran dans le bitmap final, qui
;      retasse l'axe vertical et applique l'opacite du calque
;      (LightLayers_End).
;
; L'etage deborde du rectangle demande d'une marge ($fPadWorld), rognee a la
; fin : le flou d'une forme qui touche le bord n'y laisse pas de lisere.
;
; Un calque n'a qu'UNE couleur : seule la couche alpha de l'etage compte. Le
; flou melange chaque canal a part, et les pixels transparents d'un bitmap sont
; noirs : garder les couleurs de l'etage assombrirait tous les bords flous. La
; mise a l'echelle finale remplace donc la couleur de chaque pixel par celle du
; calque (matrice de couleur) et ne garde de l'etage que son alpha.
; ============================================================================

Global $g_hLightStageBitmap = 0
Global $g_hLightStageGraphics = 0
Global $g_iLightStageW = 0
Global $g_iLightStageH = 0
Global $g_fLightStageStretchY = 1
Global $g_fLightStagePad = 0
Global $g_fLightStageBlurX = 0
Global $g_fLightStageWorldW = 0
Global $g_fLightStageWorldH = 0

; Point d'ecran de l'original, isoToScreenStatic(cx, cy), dans le monde de la
; salle de classe active, sur la grille des cases (mobilier, acteurs).
Func LightLayers_ClassIsoToWorld($fCx, $fCy, ByRef $fWorldX, ByRef $fWorldY)
    Local $iOriginX = 0, $iOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iOriginX, $iOriginY)
    NavGrid_CaseToFeet($fCx, $fCy, $iOriginX, $iOriginY, $fWorldX, $fWorldY)
    $fWorldY += $LIGHT_ISO_FROM_FEET_Y
EndFunc

; Sommet haut du sol de bg_classroom1..3.png, relatif au coin de la salle. Le
; sol dessine fait 12 x 12 cases mais ne tombe pas sur la grille des cases de
; l'original, calee sur le mobilier (SkillScoreUnits.au3) : il est une case plus
; bas. Les calques qui eclairent LE SOL (obscurite, alentours, neons) se posent
; donc sur le dessin du sol, pas sur la grille.
Global Const $LIGHT_CLASS_FLOOR_TOP_X = 178.5
Global Const $LIGHT_CLASS_FLOOR_TOP_Y = 23.5

; isoToScreenStatic(cx, cy) dans le monde, la case (0, 0) posee sur le coin haut
; du sol dessine de la salle active.
Func LightLayers_ClassFloorIsoToWorld($fCx, $fCy, ByRef $fWorldX, ByRef $fWorldY)
    $fWorldX = $g_tScene[$SCENE_ACTIVE_ROOM_X] + $LIGHT_CLASS_FLOOR_TOP_X + ($fCx - $fCy) * $SKS_UNITS_CASE_HALF_W
    $fWorldY = $g_tScene[$SCENE_ACTIVE_ROOM_Y] + $LIGHT_CLASS_FLOOR_TOP_Y - $LIGHT_TILE_TOP_Y + ($fCx + $fCy) * $SKS_UNITS_CASE_HALF_H
EndFunc

; Losange de la salle (Manager.hx l. 1881 et 1903) : les quatre coins
; isoToScreenStatic de (0, 0), (RWID, 0), (RWID, RHEI), (0, RHEI), descendus de
; dy = 10. Tableau [4][2] en coordonnees monde.
Func LightLayers_ClassRoomPolygon()
    Local $aCorners[4][2] = [[0, 0], [$NAV_CLASS_RWID, 0], [$NAV_CLASS_RWID, $NAV_CLASS_RHEI], [0, $NAV_CLASS_RHEI]]
    Local $aPoints[4][2]
    Local $fX = 0, $fY = 0
    For $i = 0 To 3
        LightLayers_ClassFloorIsoToWorld($aCorners[$i][0], $aCorners[$i][1], $fX, $fY)
        $aPoints[$i][0] = $fX
        $aPoints[$i][1] = $fY + $LIGHT_ROOM_POLY_DY
    Next
    Return $aPoints
EndFunc

; Boite englobante d'un polygone [n][2].
Func LightLayers_PolygonBounds(ByRef $aPoints, ByRef $fMinX, ByRef $fMinY, ByRef $fMaxX, ByRef $fMaxY)
    $fMinX = $aPoints[0][0]
    $fMaxX = $aPoints[0][0]
    $fMinY = $aPoints[0][1]
    $fMaxY = $aPoints[0][1]
    For $i = 1 To UBound($aPoints) - 1
        If $aPoints[$i][0] < $fMinX Then $fMinX = $aPoints[$i][0]
        If $aPoints[$i][0] > $fMaxX Then $fMaxX = $aPoints[$i][0]
        If $aPoints[$i][1] < $fMinY Then $fMinY = $aPoints[$i][1]
        If $aPoints[$i][1] > $fMaxY Then $fMaxY = $aPoints[$i][1]
    Next
EndFunc

; Polygone [n][2] au format de _GDIPlus_PathAddPolygon ([0][0] = nombre de points).
Func LightLayers_GdiPolygon(ByRef $aPoints)
    Local $iCount = UBound($aPoints)
    Local $aGdi[$iCount + 1][2]
    $aGdi[0][0] = $iCount
    For $i = 0 To $iCount - 1
        $aGdi[$i + 1][0] = $aPoints[$i][0]
        $aGdi[$i + 1][1] = $aPoints[$i][1]
    Next
    Return $aGdi
EndFunc

; Ouvre l'etage de cuisson du rectangle monde ($fWorldX, $fWorldY, $fWorldW,
; $fWorldH). Rend le contexte graphique, a dessiner en coordonnees MONDE (0 si
; l'allocation echoue) : seule l'opacite de ce qui y est dessine compte.
; $fBlurX / $fBlurY : le BlurFilter de l'original, en pixels de l'original.
Func LightLayers_Begin($fWorldX, $fWorldY, $fWorldW, $fWorldH, $fBlurX, $fBlurY, $fPadWorld = 0)
    LightLayers_Abort()
    If $fWorldW < 1 Or $fWorldH < 1 Or $fBlurY <= 0 Then Return 0

    $g_fLightStageStretchY = $fBlurX / $fBlurY
    $g_fLightStagePad = $fPadWorld
    $g_fLightStageBlurX = $fBlurX
    $g_fLightStageWorldW = $fWorldW
    $g_fLightStageWorldH = $fWorldH
    $g_iLightStageW = Ceiling($fWorldW + 2 * $fPadWorld)
    $g_iLightStageH = Ceiling(($fWorldH + 2 * $fPadWorld) * $g_fLightStageStretchY)

    ; ARGB : le flou travaille sur les pixels du bitmap (regle du format de
    ; pixel, GraphicsCore.au3).
    $g_hLightStageBitmap = _GDIPlus_BitmapCreateFromScan0($g_iLightStageW, $g_iLightStageH, $GDIP_PXF32ARGB)
    If $g_hLightStageBitmap = 0 Then Return 0
    $g_hLightStageGraphics = _GDIPlus_ImageGetGraphicsContext($g_hLightStageBitmap)
    If $g_hLightStageGraphics = 0 Then
        LightLayers_Abort()
        Return 0
    EndIf
    _GDIPlus_GraphicsClear($g_hLightStageGraphics, 0x00000000)
    _GDIPlus_GraphicsSetSmoothingMode($g_hLightStageGraphics, 4)
    _GDIPlus_GraphicsSetInterpolationMode($g_hLightStageGraphics, 7)
    ; Monde -> etage : translation puis etirement vertical (chaque transformation
    ; est appliquee AVANT la precedente).
    _GDIPlus_GraphicsScaleTransform($g_hLightStageGraphics, 1, $g_fLightStageStretchY)
    _GDIPlus_GraphicsTranslateTransform($g_hLightStageGraphics, $fPadWorld - $fWorldX, $fPadWorld - $fWorldY)
    Return $g_hLightStageGraphics
EndFunc

; Ferme l'etage : flou, mise a l'echelle de l'ecran, couleur $iRgb (0xRRGGBB)
; et opacite $fAlpha du calque. Rend le bitmap PARGB final (a liberer par
; l'appelant), 0 en cas d'echec.
Func LightLayers_End($iRgb, $fAlpha, ByRef $iOutWidth, ByRef $iOutHeight)
    $iOutWidth = 0
    $iOutHeight = 0
    If $g_hLightStageBitmap = 0 Then Return 0
    If $g_hLightStageGraphics <> 0 Then
        _GDIPlus_GraphicsDispose($g_hLightStageGraphics)
        $g_hLightStageGraphics = 0
    EndIf

    Local $fRadius = LightRules_GdiBlurRadius($g_fLightStageBlurX)
    If $fRadius > 255 Then $fRadius = 255
    If $fRadius > 0 Then
        Local $hEffect = _GDIPlus_EffectCreateBlur($fRadius, False)
        If $hEffect <> 0 Then
            _GDIPlus_BitmapApplyEffectEx($g_hLightStageBitmap, $hEffect)
            _GDIPlus_EffectDispose($hEffect)
        EndIf
    EndIf

    $iOutWidth = Ceiling($g_fLightStageWorldW * $WORLD_RENDER_SCALE)
    $iOutHeight = Ceiling($g_fLightStageWorldH * $WORLD_RENDER_SCALE)
    Local $hFinal = _GDIPlus_BitmapCreateFromScan0($iOutWidth, $iOutHeight, $GDIP_PXF32PARGB)
    If $hFinal <> 0 Then
        Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hFinal)
        _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
        _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 6)
        _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 4)
        Local $hAttributes = LightLayers_CreateTintAttributes($iRgb, $fAlpha)
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_hLightStageBitmap, _
                $g_fLightStagePad, $g_fLightStagePad * $g_fLightStageStretchY, _
                $g_fLightStageWorldW, $g_fLightStageWorldH * $g_fLightStageStretchY, _
                0, 0, $iOutWidth, $iOutHeight, $hAttributes)
        If $hAttributes <> 0 Then _GDIPlus_ImageAttributesDispose($hAttributes)
        _GDIPlus_GraphicsDispose($hGraphics)
    EndIf
    LightLayers_Abort()
    Return $hFinal
EndFunc

; Attributs de la mise a l'echelle finale : chaque pixel prend la couleur $iRgb,
; son alpha est multiplie par $fAlpha. A liberer par l'appelant.
Func LightLayers_CreateTintAttributes($iRgb, $fAlpha)
    If $fAlpha < 0 Then $fAlpha = 0
    If $fAlpha > 1 Then $fAlpha = 1
    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then Return 0
    ; Matrice 5 x 5 en lignes : la diagonale des couleurs a zero, la couleur en
    ; translation (derniere ligne), l'alpha mis a l'echelle.
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", 0, 1)
    DllStructSetData($tMatrix, "m", 0, 7)
    DllStructSetData($tMatrix, "m", 0, 13)
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($iRgb, 16), 0xFF) / 255, 21)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($iRgb, 8), 0xFF) / 255, 22)
    DllStructSetData($tMatrix, "m", BitAND($iRgb, 0xFF) / 255, 23)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    Return $hAttributes
EndFunc

; Libere l'etage en cours (cuisson abandonnee ou terminee).
Func LightLayers_Abort()
    If $g_hLightStageGraphics <> 0 Then _GDIPlus_GraphicsDispose($g_hLightStageGraphics)
    If $g_hLightStageBitmap <> 0 Then _GDIPlus_BitmapDispose($g_hLightStageBitmap)
    $g_hLightStageGraphics = 0
    $g_hLightStageBitmap = 0
EndFunc

; Pose un calque cuit, dont le coin haut-gauche est en ($fWorldX, $fWorldY).
Func LightLayers_Draw($hGraphics, $hLayer, $fWorldX, $fWorldY)
    If $hGraphics = 0 Or $hLayer = 0 Then Return
    _GDIPlus_GraphicsDrawImage($hGraphics, $hLayer, Render_WorldToScreenX($fWorldX), Render_WorldToScreenY($fWorldY))
EndFunc
