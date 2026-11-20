#include-once
#include <GDIPlus.au3>

; ============================================================================
; Focus pendant les actions (issue #1200)
; ----------------------------------------------------------------------------
; Manager.setFocus (l. 1651) : un voile sombre sur toute la scene, troue autour
; de celui qui agit.
;   - setFocus(iso) : trou elliptique flou aux pieds de l'acteur -- James au
;     debut de chacune de ses actions en classe (l. 6184), l'eleve au debut de
;     son attaque (l. 7600) ;
;   - setFocus(true) : trou sur toute la zone des tables, 400 ms apres la fin de
;     l'action de James (l. 7587), pendant que la classe lui repond ;
;   - setFocus() : plus de voile, au debut du tour (l. 4483) et a la sonnerie
;     (l. 4685).
; Fondus de 350 ms ; d'un acteur au suivant, le trou glisse en 500 ms.
;
; Le voile est un bitmap de la taille de la vue (plus une marge pour le
; tremblement d'ecran), recompose seulement quand quelque chose bouge : fondu,
; glissement du trou ou camera. Le reste du temps il est repose tel quel.
; Recomposition : un masque blanc ou les deux trous sont dessines en noir a
; leur opacite (le « BlendMode.ERASE » de l'original : chaque trou multiplie ce
; qui reste du voile), puis une seule passe de matrice de couleur qui en tire le
; voile -- sa couleur, et pour alpha le gris du masque. Masque et matrice
; travaillent a la resolution du monde (les trous sont flous, rien ne s'y perd) :
; quatre fois moins de pixels a passer par la matrice, le chemin lent de GDI+.
; Le resultat est agrandi une fois dans le voile, blitte ensuite en 1:1.
;
; Hors des trous le masque est blanc : le voile y vaut partout le meme pixel
; (issue #1296). Matrice et agrandissement ne portent donc que sur la boite des
; trous presents ; le reste du voile est rempli du pixel brut que la matrice
; donne a un blanc, tire d'une colonne du masque reservee, toujours blanche.
; ============================================================================

; Marge du voile autour de la vue, pixels logiques (tremblement d'ecran).
Global Const $FOCUS_VEIL_MARGIN = 32

; Valeurs interpolees : opacite du voile, du trou, du trou des tables, position
; du trou (monde).
Global Enum $FOCUS_TW_WRAPPER = 0, $FOCUS_TW_HOLE, $FOCUS_TW_ISO, $FOCUS_TW_X, $FOCUS_TW_Y, $FOCUS_TW_COUNT
; Colonnes : valeur, depart, cible, ms ecoulees, duree, courbe, en cours.
Global Enum $FOCUS_COL_VALUE = 0, $FOCUS_COL_FROM, $FOCUS_COL_TO, $FOCUS_COL_MS, $FOCUS_COL_DUR, $FOCUS_COL_EASE, $FOCUS_COL_ACTIVE, $FOCUS_COLS
Global $g_aFocusTw[$FOCUS_TW_COUNT][$FOCUS_COLS]

; focus.wrapper.visible.
Global $g_bFocusVisible = False
; « 400; setFocus(true); » : delai restant, -1 = rien en attente.
Global $g_fFocusClassDelayMs = -1

; Trou elliptique (cuit une fois) et trou des tables (cuit par salle).
Global $g_hFocusHole = 0
Global $g_iFocusHoleW = 0
Global $g_iFocusHoleH = 0
Global $g_hFocusIsoHole = 0
Global $g_sFocusIsoHoleKey = ""
Global $g_fFocusIsoHoleX = 0
Global $g_fFocusIsoHoleY = 0

; Masque et voile composes : masque et petit voile a la resolution du monde,
; voile a celle de l'ecran.
Global $g_hFocusMask = 0
Global $g_hFocusMaskGfx = 0
Global $g_hFocusSmall = 0
Global $g_hFocusSmallGfx = 0
Global $g_iFocusSmallW = 0
Global $g_iFocusSmallH = 0
Global $g_hFocusVeil = 0
Global $g_hFocusVeilGfx = 0
Global $g_iFocusVeilW = 0
Global $g_iFocusVeilH = 0
Global $g_hFocusVeilAttr = 0
Global $g_bFocusDirty = True
Global $g_iFocusComposedCamX = 0
Global $g_iFocusComposedCamY = 0

;--- Commandes (setFocus) ----------------------------------------------------------

; Lance l'interpolation d'une valeur (tw.create(objet, champ, cible, courbe, ms)).
Func FocusVeil_Tween($iTw, $fTo, $iEase, $fDurMs)
    $g_aFocusTw[$iTw][$FOCUS_COL_FROM] = Number($g_aFocusTw[$iTw][$FOCUS_COL_VALUE])
    $g_aFocusTw[$iTw][$FOCUS_COL_TO] = $fTo
    $g_aFocusTw[$iTw][$FOCUS_COL_MS] = 0
    $g_aFocusTw[$iTw][$FOCUS_COL_DUR] = $fDurMs
    $g_aFocusTw[$iTw][$FOCUS_COL_EASE] = $iEase
    $g_aFocusTw[$iTw][$FOCUS_COL_ACTIVE] = True
EndFunc

; Pose une valeur sans interpolation.
Func FocusVeil_SetValue($iTw, $fValue)
    $g_aFocusTw[$iTw][$FOCUS_COL_VALUE] = $fValue
    $g_aFocusTw[$iTw][$FOCUS_COL_ACTIVE] = False
    $g_bFocusDirty = True
EndFunc

Func FocusVeil_GetValue($iTw)
    Return Number($g_aFocusTw[$iTw][$FOCUS_COL_VALUE])
EndFunc

; setFocus(?iso, ?allStudents). $bHole : trou aux pieds ($fWorldX, $fWorldY) ;
; $bClass : trou des tables.
Func FocusVeil_Set($bHole, $fWorldX, $fWorldY, $bClass)
    $g_fFocusClassDelayMs = -1
    ; Hors classe, et animations coupees (US #1075) : pas de voile.
    If Not Scene_IsSchool() Or Anim_IsDisabled() Then
        FocusVeil_Reset()
        Return
    EndIf

    Local $bWasHidden = Not $g_bFocusVisible
    If Not $bHole And Not $bClass Then
        ; Rien a eteindre : le voile est deja parti.
        If $bWasHidden Then Return
        FocusVeil_Tween($FOCUS_TW_WRAPPER, 0, $TW_EASE_IN, $LIGHT_FOCUS_FADE_MS)
    Else
        $g_bFocusVisible = True
        FocusVeil_Tween($FOCUS_TW_WRAPPER, 1, $TW_EASE_IN, $LIGHT_FOCUS_FADE_MS)
    EndIf

    If $bHole Then
        If FocusVeil_GetValue($FOCUS_TW_HOLE) = 0 Or $bWasHidden Then
            FocusVeil_SetValue($FOCUS_TW_X, $fWorldX)
            FocusVeil_SetValue($FOCUS_TW_Y, $fWorldY)
        Else
            FocusVeil_Tween($FOCUS_TW_X, $fWorldX, $TW_EASE_OUT, $LIGHT_FOCUS_MOVE_MS)
            FocusVeil_Tween($FOCUS_TW_Y, $fWorldY, $TW_EASE_OUT, $LIGHT_FOCUS_MOVE_MS)
        EndIf
        FocusVeil_Tween($FOCUS_TW_HOLE, 1, $TW_EASE_OUT, $LIGHT_FOCUS_FADE_MS)
    Else
        FocusVeil_Tween($FOCUS_TW_HOLE, 0, $TW_EASE_IN, $LIGHT_FOCUS_FADE_MS)
    EndIf

    If $bClass Then
        FocusVeil_SetValue($FOCUS_TW_ISO, 0)
        FocusVeil_Tween($FOCUS_TW_ISO, 1, $TW_EASE_OUT, $LIGHT_FOCUS_FADE_MS)
    Else
        FocusVeil_Tween($FOCUS_TW_ISO, 0, $TW_EASE_IN, $LIGHT_FOCUS_FADE_MS)
    EndIf
    $g_bFocusDirty = True
EndFunc

; setFocus(teacher) : debut d'une action de James. Le trou se pose sur ses pieds
; du moment et n'en bouge plus.
Func FocusVeil_FocusTeacher()
    FocusVeil_Set(True, $g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y], False)
EndFunc

; setFocus(s) : debut de l'attaque d'un eleve.
Func FocusVeil_FocusStudent($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    FocusVeil_Set(True, $g_aStudents[$iStudent][$STUDENT_WORLD_X] - $NAV_STUDENT_ANCHOR_FROM_FEET_X, _
            $g_aStudents[$iStudent][$STUDENT_WORLD_Y] - $NAV_STUDENT_ANCHOR_FROM_FEET_Y, False)
EndFunc

; setFocus(true) : toute la zone des tables.
Func FocusVeil_FocusClass()
    FocusVeil_Set(False, 0, 0, True)
EndFunc

; setFocus() : plus de voile.
Func FocusVeil_Clear()
    FocusVeil_Set(False, 0, 0, False)
EndFunc

; Fin d'une action de James en classe : « 400; setFocus(true); ».
Func FocusVeil_ScheduleClass()
    If Not Scene_IsSchool() Or Anim_IsDisabled() Then Return
    $g_fFocusClassDelayMs = $LIGHT_FOCUS_CLASS_DELAY_MS
EndFunc

; Cible d'un pas $SKS_CALL (sonnerie de fin de cours).
Func FocusVeil_CbClear($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    FocusVeil_Clear()
EndFunc

; Changement de scene, animations coupees : le voile disparait d'un coup.
Func FocusVeil_Reset()
    $g_fFocusClassDelayMs = -1
    $g_bFocusVisible = False
    For $i = 0 To $FOCUS_TW_COUNT - 1
        $g_aFocusTw[$i][$FOCUS_COL_ACTIVE] = False
    Next
    $g_aFocusTw[$FOCUS_TW_WRAPPER][$FOCUS_COL_VALUE] = 0
    $g_aFocusTw[$FOCUS_TW_HOLE][$FOCUS_COL_VALUE] = 0
    $g_aFocusTw[$FOCUS_TW_ISO][$FOCUS_COL_VALUE] = 0
    $g_bFocusDirty = True
EndFunc

Func FocusVeil_IsVisible()
    Return $g_bFocusVisible
EndFunc

;--- Avance ---------------------------------------------------------------------

; Chaque image (Game_Update).
Func FocusVeil_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fFocusClassDelayMs >= 0 Then
        $g_fFocusClassDelayMs -= $fDeltaMs
        If $g_fFocusClassDelayMs < 0 Then FocusVeil_FocusClass()
    EndIf
    If Not $g_bFocusVisible Then Return
    If Not Scene_IsSchool() Or Anim_IsDisabled() Then
        FocusVeil_Reset()
        Return
    EndIf

    For $i = 0 To $FOCUS_TW_COUNT - 1
        If Not $g_aFocusTw[$i][$FOCUS_COL_ACTIVE] Then ContinueLoop
        $g_aFocusTw[$i][$FOCUS_COL_MS] += $fDeltaMs
        Local $fT = LightRules_Progress($g_aFocusTw[$i][$FOCUS_COL_MS], $g_aFocusTw[$i][$FOCUS_COL_DUR])
        $g_aFocusTw[$i][$FOCUS_COL_VALUE] = LightRules_Lerp($g_aFocusTw[$i][$FOCUS_COL_FROM], $g_aFocusTw[$i][$FOCUS_COL_TO], _
                Tween_Interpolate($g_aFocusTw[$i][$FOCUS_COL_EASE], $fT))
        $g_bFocusDirty = True
        If $fT >= 1 Then
            $g_aFocusTw[$i][$FOCUS_COL_VALUE] = $g_aFocusTw[$i][$FOCUS_COL_TO]
            $g_aFocusTw[$i][$FOCUS_COL_ACTIVE] = False
            ; onEnd du fondu de sortie : focus.wrapper.visible = false.
            If $i = $FOCUS_TW_WRAPPER And $g_aFocusTw[$i][$FOCUS_COL_TO] = 0 Then $g_bFocusVisible = False
        EndIf
    Next
EndFunc

;--- Trous cuits ------------------------------------------------------------------

; focus.hole : disque de rayon 65 aplati de moitie, flou 8. Centre au milieu du
; bitmap.
Func FocusVeil_GetHole()
    If $g_hFocusHole <> 0 Then Return $g_hFocusHole
    Local $fRx = $LIGHT_FOCUS_HOLE_RADIUS
    Local $fRy = $LIGHT_FOCUS_HOLE_RADIUS * $LIGHT_FOCUS_HOLE_SCALE_Y
    Local $fPad = $LIGHT_FOCUS_BLUR
    Local $hStage = LightLayers_Begin(-$fRx - $fPad, -$fRy - $fPad, 2 * ($fRx + $fPad), 2 * ($fRy + $fPad), _
            $LIGHT_FOCUS_BLUR, $LIGHT_FOCUS_BLUR)
    If $hStage = 0 Then Return 0
    _GDIPlus_GraphicsFillEllipse($hStage, -$fRx, -$fRy, 2 * $fRx, 2 * $fRy, Render_GetSolidBrush(0xFFFFFFFF))
    $g_hFocusHole = LightLayers_End(0x000000, 1, $g_iFocusHoleW, $g_iFocusHoleH)
    Render_RegisterDisposer("FocusVeil_Dispose")
    Return $g_hFocusHole
EndFunc

; focus.isoHole : parallelogramme parti de isoToScreenStatic(1, DESK.y), cote
; h = 14 x 8 vers les y decroissants, cote w = 14 x RWID vers les x croissants.
Func FocusVeil_GetIsoHole()
    Local $sKey = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_X] & "|" & $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    If $sKey == $g_sFocusIsoHoleKey Then Return $g_hFocusIsoHole
    $g_sFocusIsoHoleKey = $sKey
    If $g_hFocusIsoHole <> 0 Then _GDIPlus_BitmapDispose($g_hFocusIsoHole)
    $g_hFocusIsoHole = 0

    NavClass_EnsureInit()
    Local $iDeskX = 0, $iDeskY = 0
    NavGrid_GetPoint($NAV_POINT_DESK, $iDeskX, $iDeskY)
    Local $fX = 0, $fY = 0
    LightLayers_ClassIsoToWorld($LIGHT_FOCUS_ISO_HOLE_CX, $iDeskY, $fX, $fY)
    Local $fW = $SKS_UNITS_CASE_HALF_W * $NAV_CLASS_RWID
    Local $fH = $SKS_UNITS_CASE_HALF_W * $LIGHT_FOCUS_ISO_HOLE_CELLS_Y
    Local $aPoly[4][2] = [[$fX, $fY], [$fX + $fH, $fY - $fH * 0.5], [$fX + $fH + $fW, $fY - $fH * 0.5 + $fW * 0.5], [$fX + $fW, $fY + $fW * 0.5]]
    Local $fMinX = 0, $fMinY = 0, $fMaxX = 0, $fMaxY = 0
    LightLayers_PolygonBounds($aPoly, $fMinX, $fMinY, $fMaxX, $fMaxY)
    Local $fPad = $LIGHT_FOCUS_BLUR
    $g_fFocusIsoHoleX = Floor($fMinX - $fPad)
    $g_fFocusIsoHoleY = Floor($fMinY - $fPad)
    Local $hStage = LightLayers_Begin($g_fFocusIsoHoleX, $g_fFocusIsoHoleY, ($fMaxX - $fMinX) + 2 * $fPad + 1, _
            ($fMaxY - $fMinY) + 2 * $fPad + 1, $LIGHT_FOCUS_BLUR, $LIGHT_FOCUS_BLUR)
    If $hStage = 0 Then Return 0
    Local $hPath = _GDIPlus_PathCreate()
    Local $aGdi = LightLayers_GdiPolygon($aPoly)
    _GDIPlus_PathAddPolygon($hPath, $aGdi)
    _GDIPlus_GraphicsFillPath($hStage, $hPath, Render_GetSolidBrush(0xFFFFFFFF))
    _GDIPlus_PathDispose($hPath)
    Local $iW = 0, $iH = 0
    $g_hFocusIsoHole = LightLayers_End(0x000000, 1, $iW, $iH)
    Render_RegisterDisposer("FocusVeil_Dispose")
    Return $g_hFocusIsoHole
EndFunc

;--- Composition et rendu -----------------------------------------------------------

Func FocusVeil_EnsureSurfaces()
    Local $iW = $g_tEngine[$ENGINE_LOGICAL_WIDTH] + 2 * $FOCUS_VEIL_MARGIN
    Local $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] + 2 * $FOCUS_VEIL_MARGIN
    If $g_hFocusVeil <> 0 And $iW = $g_iFocusVeilW And $iH = $g_iFocusVeilH Then Return True
    FocusVeil_DisposeSurfaces()
    $g_iFocusVeilW = $iW
    $g_iFocusVeilH = $iH
    $g_iFocusSmallW = Ceiling($iW / $WORLD_RENDER_SCALE)
    $g_iFocusSmallH = Ceiling($iH / $WORLD_RENDER_SCALE)
    ; Masque en ARGB (source d'une matrice de couleur), voiles en PARGB (cibles
    ; d'un contexte graphique, blittes) : regle du format de pixel,
    ; GraphicsCore.au3. Masque et petit voile ont une colonne de plus, a droite :
    ; le blanc de reference (voir l'en-tete).
    $g_hFocusMask = _GDIPlus_BitmapCreateFromScan0($g_iFocusSmallW + 1, $g_iFocusSmallH, $GDIP_PXF32ARGB)
    $g_hFocusSmall = _GDIPlus_BitmapCreateFromScan0($g_iFocusSmallW + 1, $g_iFocusSmallH, $GDIP_PXF32PARGB)
    $g_hFocusVeil = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
    If $g_hFocusMask = 0 Or $g_hFocusSmall = 0 Or $g_hFocusVeil = 0 Then
        FocusVeil_DisposeSurfaces()
        Return False
    EndIf
    $g_hFocusMaskGfx = _GDIPlus_ImageGetGraphicsContext($g_hFocusMask)
    $g_hFocusSmallGfx = _GDIPlus_ImageGetGraphicsContext($g_hFocusSmall)
    $g_hFocusVeilGfx = _GDIPlus_ImageGetGraphicsContext($g_hFocusVeil)
    ; Blanc partout, puis le masque est borne a la vue : la colonne de reference
    ; reste blanche, aucun trou ni effacement ne l'atteint.
    _GDIPlus_GraphicsClear($g_hFocusMaskGfx, 0xFFFFFFFF)
    _GDIPlus_GraphicsSetClipRect($g_hFocusMaskGfx, 0, 0, $g_iFocusSmallW, $g_iFocusSmallH)
    _GDIPlus_GraphicsSetInterpolationMode($g_hFocusMaskGfx, 3)
    ; Agrandissement au plus proche voisin : sur un voile flou la difference ne
    ; se voit pas, et l'agrandissement bilineaire coute vingt fois plus.
    _GDIPlus_GraphicsSetInterpolationMode($g_hFocusVeilGfx, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hFocusVeilGfx, 4)
    $g_hFocusVeilAttr = _GDIPlus_ImageAttributesCreate()
    $g_bFocusDirty = True
    Render_RegisterDisposer("FocusVeil_Dispose")
    Return True
EndFunc

; Attributs d'un trou d'opacite $fAlpha. A pleine opacite (tout le glissement
; d'un acteur au suivant) aucun attribut : la matrice de couleur est le chemin
; lent de GDI+, et sans elle le masque est le meme a l'octet pres (issue #1296).
Func FocusVeil_HoleAttributes($fAlpha)
    If $fAlpha >= 1 Then Return 0
    ; Handle partage (issue #737), ne pas disposer.
    Return Render_ApplyFadeImageAttributes($fAlpha)
EndFunc

; Refait le voile : masque blanc, trous en noir a leur opacite, puis matrice de
; couleur (couleur du voile, alpha = opacite du voile x gris du masque).
Func FocusVeil_Compose()
    Local $fWrapper = FocusVeil_GetValue($FOCUS_TW_WRAPPER)
    Local $fHole = FocusVeil_GetValue($FOCUS_TW_HOLE)
    Local $fIso = FocusVeil_GetValue($FOCUS_TW_ISO)

    ; Boite des trous presents, en pixels du masque (une marge de 2 pour le
    ; lissage du dessin reduit).
    Local $aIsoBox[4], $aHoleBox[4], $aBox[4]
    Local $bIsoBox = False, $bHoleBox = False
    _GDIPlus_GraphicsClear($g_hFocusMaskGfx, 0xFFFFFFFF)
    If $fIso > 0.003 Then
        Local $hIsoHole = FocusVeil_GetIsoHole()
        If $hIsoHole <> 0 Then
            ; Handle partage (issue #737), ne pas disposer.
            Local $hIsoAttr = FocusVeil_HoleAttributes($fIso)
            Local $iIsoW = _GDIPlus_ImageGetWidth($hIsoHole)
            Local $iIsoH = _GDIPlus_ImageGetHeight($hIsoHole)
            Local $fIsoX = (Render_WorldToScreenX($g_fFocusIsoHoleX) + $FOCUS_VEIL_MARGIN) / $WORLD_RENDER_SCALE
            Local $fIsoY = (Render_WorldToScreenY($g_fFocusIsoHoleY) + $FOCUS_VEIL_MARGIN) / $WORLD_RENDER_SCALE
            _GDIPlus_GraphicsDrawImageRectRect($g_hFocusMaskGfx, $hIsoHole, 0, 0, $iIsoW, $iIsoH, $fIsoX, $fIsoY, _
                    $iIsoW / $WORLD_RENDER_SCALE, $iIsoH / $WORLD_RENDER_SCALE, $hIsoAttr)
            $bIsoBox = LightRules_PixelBox($fIsoX, $fIsoY, $iIsoW / $WORLD_RENDER_SCALE, $iIsoH / $WORLD_RENDER_SCALE, 2, _
                    $g_iFocusSmallW, $g_iFocusSmallH, $aIsoBox)
        EndIf
    EndIf
    If $fHole > 0.003 Then
        Local $hHole = FocusVeil_GetHole()
        If $hHole <> 0 Then
            Local $hHoleAttr = FocusVeil_HoleAttributes($fHole)
            Local $fHoleX = (Render_WorldToScreenX(FocusVeil_GetValue($FOCUS_TW_X)) + $FOCUS_VEIL_MARGIN - $g_iFocusHoleW / 2) / $WORLD_RENDER_SCALE
            Local $fHoleY = (Render_WorldToScreenY(FocusVeil_GetValue($FOCUS_TW_Y)) + $FOCUS_VEIL_MARGIN - $g_iFocusHoleH / 2) / $WORLD_RENDER_SCALE
            _GDIPlus_GraphicsDrawImageRectRect($g_hFocusMaskGfx, $hHole, 0, 0, $g_iFocusHoleW, $g_iFocusHoleH, $fHoleX, $fHoleY, _
                    $g_iFocusHoleW / $WORLD_RENDER_SCALE, $g_iFocusHoleH / $WORLD_RENDER_SCALE, $hHoleAttr)
            $bHoleBox = LightRules_PixelBox($fHoleX, $fHoleY, $g_iFocusHoleW / $WORLD_RENDER_SCALE, $g_iFocusHoleH / $WORLD_RENDER_SCALE, 2, _
                    $g_iFocusSmallW, $g_iFocusSmallH, $aHoleBox)
        EndIf
    EndIf
    Local $bBox = LightRules_UnionBox($bIsoBox, $aIsoBox, $bHoleBox, $aHoleBox, $aBox)

    ; Matrice 5 x 5 en lignes : couleurs a zero, la couleur du voile en
    ; translation, l'alpha tire du rouge du masque (colonne alpha de la ligne
    ; rouge) et non de son alpha.
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", 0, 1)
    DllStructSetData($tMatrix, "m", 0, 7)
    DllStructSetData($tMatrix, "m", 0, 13)
    DllStructSetData($tMatrix, "m", 0, 19)
    DllStructSetData($tMatrix, "m", $LIGHT_FOCUS_VEIL_ALPHA * $fWrapper, 4)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($LIGHT_SHADOW_RGB, 16), 0xFF) / 255, 21)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($LIGHT_SHADOW_RGB, 8), 0xFF) / 255, 22)
    DllStructSetData($tMatrix, "m", BitAND($LIGHT_SHADOW_RGB, 0xFF) / 255, 23)
    _GDIPlus_ImageAttributesSetColorMatrix($g_hFocusVeilAttr, 0, True, $tMatrix)
    _GDIPlus_GraphicsSetCompositingMode($g_hFocusSmallGfx, 1)
    ; Blanc de reference, puis tout le voile rempli de son pixel brut.
    _GDIPlus_GraphicsDrawImageRectRect($g_hFocusSmallGfx, $g_hFocusMask, $g_iFocusSmallW, 0, 1, 1, _
            $g_iFocusSmallW, 0, 1, 1, $g_hFocusVeilAttr)
    LightLayers_FillRaw($g_hFocusVeil, LightLayers_ReadRawPixel($g_hFocusSmall, $g_iFocusSmallW, 0))
    If $bBox Then
        Local $iBoxW = $aBox[2] - $aBox[0]
        Local $iBoxH = $aBox[3] - $aBox[1]
        _GDIPlus_GraphicsDrawImageRectRect($g_hFocusSmallGfx, $g_hFocusMask, $aBox[0], $aBox[1], $iBoxW, $iBoxH, _
                $aBox[0], $aBox[1], $iBoxW, $iBoxH, $g_hFocusVeilAttr)
        ; Agrandissement de la boite dans le voile, en copie.
        _GDIPlus_GraphicsSetCompositingMode($g_hFocusVeilGfx, 1)
        _GDIPlus_GraphicsDrawImageRectRect($g_hFocusVeilGfx, $g_hFocusSmall, $aBox[0], $aBox[1], $iBoxW, $iBoxH, _
                $aBox[0] * $WORLD_RENDER_SCALE, $aBox[1] * $WORLD_RENDER_SCALE, _
                $iBoxW * $WORLD_RENDER_SCALE, $iBoxH * $WORLD_RENDER_SCALE)
    EndIf

    $g_iFocusComposedCamX = Render_GetSnappedCameraX()
    $g_iFocusComposedCamY = Render_GetSnappedCameraY()
    $g_bFocusDirty = False
EndFunc

; Par-dessus la scene et ses effets, sous les calques de lumiere (DP_FOCUS).
Func FocusVeil_Draw($hGraphics)
    If $hGraphics = 0 Or Not $g_bFocusVisible Then Return
    If FocusVeil_GetValue($FOCUS_TW_WRAPPER) <= 0.003 Then Return
    If Not FocusVeil_EnsureSurfaces() Then Return
    ; Les trous sont ancres au monde : une camera qui bouge les deplace a l'ecran.
    If $g_bFocusDirty Or Render_GetSnappedCameraX() <> $g_iFocusComposedCamX Or _
            Render_GetSnappedCameraY() <> $g_iFocusComposedCamY Then
        FocusVeil_Compose()
    EndIf
    _GDIPlus_GraphicsDrawImage($hGraphics, $g_hFocusVeil, -$FOCUS_VEIL_MARGIN, -$FOCUS_VEIL_MARGIN)
EndFunc

;--- Liberation ---------------------------------------------------------------------

Func FocusVeil_DisposeSurfaces()
    If $g_hFocusMaskGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hFocusMaskGfx)
    If $g_hFocusSmallGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hFocusSmallGfx)
    If $g_hFocusVeilGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hFocusVeilGfx)
    If $g_hFocusMask <> 0 Then _GDIPlus_BitmapDispose($g_hFocusMask)
    If $g_hFocusSmall <> 0 Then _GDIPlus_BitmapDispose($g_hFocusSmall)
    If $g_hFocusVeil <> 0 Then _GDIPlus_BitmapDispose($g_hFocusVeil)
    If $g_hFocusVeilAttr <> 0 Then _GDIPlus_ImageAttributesDispose($g_hFocusVeilAttr)
    $g_hFocusMaskGfx = 0
    $g_hFocusSmallGfx = 0
    $g_hFocusVeilGfx = 0
    $g_hFocusMask = 0
    $g_hFocusSmall = 0
    $g_hFocusVeil = 0
    $g_hFocusVeilAttr = 0
EndFunc

Func FocusVeil_Dispose()
    FocusVeil_DisposeSurfaces()
    If $g_hFocusHole <> 0 Then _GDIPlus_BitmapDispose($g_hFocusHole)
    If $g_hFocusIsoHole <> 0 Then _GDIPlus_BitmapDispose($g_hFocusIsoHole)
    $g_hFocusHole = 0
    $g_hFocusIsoHole = 0
    $g_sFocusIsoHoleKey = ""
EndFunc
