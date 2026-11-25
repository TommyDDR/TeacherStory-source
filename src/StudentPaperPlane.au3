#include-once

; ============================================================================
; « Avion en papier » : le seul projectile d'attaque dessine (US #1009, #1488)
; ----------------------------------------------------------------------------
; Les autres attaques a projectile passent par un emetteur du moteur de particules
; (Fx_ProjObject, Fx_ProjDots) : une boite de couleur qui tournoie. L'original
; efface celle de l'avion et y trace deux triangles, tournes vers James, avec une
; ombre portee de 14 px. Ce module cuit ce dessin au lancer et le fait voler ; le
; vol, les formes et l'ombre sont dans StudentPaperPlaneRules.au3.
;
; POSITION : Flash pose sur un pixel entier un objet qui porte un filtre (son image
; est mise en cache), comme ici -- l'image est cuite une fois, a l'echelle du monde,
; et agrandie avec lui.
;
; Z-order : dessine PAR-DESSUS la scene, sans tri de profondeur (DP_FX), comme
; l'objet en vol de « Passe un truc » (ClassroomObject_DrawFlyingOverlay, US #745).
;
; UN SEUL AVION A LA FOIS. La mise en scene qui le lance retient la phase des
; eleves jusqu'a l'impact (StudentAttacks_HasPendingAnimations) : deux vols
; simultanes sont impossibles, et un etat scalaire suffit.
; ============================================================================

;--- Etat --------------------------------------------------------------------

Global $g_bPaperPlaneFlying = False

; Depart et arrivee en coordonnees MONDE : le vol dure plus d'une seconde, un
; point de couche se perimerait au premier mouvement de camera.
Global $g_iPaperPlaneStartX = 0
Global $g_iPaperPlaneStartY = 0
Global $g_iPaperPlaneEndX = 0
Global $g_iPaperPlaneEndY = 0

Global $g_fPaperPlaneDist = 0
Global $g_fPaperPlaneFlightMs = 0
Global $g_fPaperPlaneElapsedMs = 0

; Position courante (monde), celle de la queue de l'avion.
Global $g_iPaperPlaneWorldX = 0
Global $g_iPaperPlaneWorldY = 0

; Avion et ombre cuits a l'angle du vol.
Global $g_hPaperPlaneBitmap = 0

;--- API ---------------------------------------------------------------------

Func StudentPaperPlane_IsFlying()
    Return $g_bPaperPlaneFlying
EndFunc

Func StudentPaperPlane_Reset()
    $g_bPaperPlaneFlying = False
    $g_fPaperPlaneFlightMs = 0
    $g_fPaperPlaneElapsedMs = 0
    StudentPaperPlane_Dispose()
EndFunc

Func StudentPaperPlane_Dispose()
    If $g_hPaperPlaneBitmap = 0 Then Return
    _GDIPlus_BitmapDispose($g_hPaperPlaneBitmap)
    $g_hPaperPlaneBitmap = 0
EndFunc

; Lance l'avion de ($iFromX, $iFromY) vers ($iToX, $iToY), en unites monde, tourne de
; $fAngle (radians). $iFlightMs : duree du vol, calculee par la partition. Rend cette
; duree -- c'est elle que la partition attend avant d'appliquer les degats --, ou 0
; quand rien n'est parti (hors classe, distance nulle) : la partition enchaine alors
; sans attendre plutot que de bloquer.
Func StudentPaperPlane_Launch($iFromX, $iFromY, $iToX, $iToY, $fAngle, $iFlightMs)
    StudentPaperPlane_Reset()
    If Not Scene_IsSchool() Then Return 0

    Local $fDist = Sqrt(($iToX - $iFromX) * ($iToX - $iFromX) + ($iToY - $iFromY) * ($iToY - $iFromY))
    If $fDist < 1 Or $iFlightMs <= 0 Then Return 0

    $g_iPaperPlaneStartX = $iFromX
    $g_iPaperPlaneStartY = $iFromY
    $g_iPaperPlaneEndX = $iToX
    $g_iPaperPlaneEndY = $iToY
    $g_iPaperPlaneWorldX = $iFromX
    $g_iPaperPlaneWorldY = $iFromY
    $g_fPaperPlaneDist = $fDist
    $g_fPaperPlaneFlightMs = Int($iFlightMs)
    $g_fPaperPlaneElapsedMs = 0
    $g_hPaperPlaneBitmap = StudentPaperPlane_Bake($fAngle)
    If $g_hPaperPlaneBitmap <> 0 Then Render_RegisterDisposer("StudentPaperPlane_Dispose")
    $g_bPaperPlaneFlying = True
    Return $g_fPaperPlaneFlightMs
EndFunc

;--- Deroulement -------------------------------------------------------------

Func StudentPaperPlane_Update()
    If Not $g_bPaperPlaneFlying Then Return
    ; Le vol n'avance qu'en classe : hors de la salle il n'a plus de spectateur, et
    ; sa mise en scene a deja ete soldee (StudentAttackAnim_Reset).
    If Not Scene_IsSchool() Then
        StudentPaperPlane_Reset()
        Return
    EndIf

    $g_fPaperPlaneElapsedMs += $g_tEngine[$ENGINE_DELTA_MS]
    ; Arrive : l'avion disparait. L'impact (perte de vie, effets) est joue par la
    ; partition, qui attend la duree que StudentPaperPlane_Launch lui a rendue.
    If $g_fPaperPlaneElapsedMs >= $g_fPaperPlaneFlightMs Then
        StudentPaperPlane_Reset()
        Return
    EndIf

    ; Ligne droite, plus l'arc de l'affichage. Arrondi SIGNE -- Int() tronque vers
    ; zero, et une coordonnee monde negative (petite salle, camera de build) se
    ; decalerait d'un pixel (issue #591).
    Local $fProgress = PaperPlaneRules_Progress($g_fPaperPlaneElapsedMs, $g_fPaperPlaneDist)
    $g_iPaperPlaneWorldX = SkillHop_RoundSigned($g_iPaperPlaneStartX + ($g_iPaperPlaneEndX - $g_iPaperPlaneStartX) * $fProgress)
    $g_iPaperPlaneWorldY = SkillHop_RoundSigned($g_iPaperPlaneStartY + ($g_iPaperPlaneEndY - $g_iPaperPlaneStartY) * $fProgress _
            - PaperPlaneRules_ArcPx($fProgress))
EndFunc

;--- Rendu -------------------------------------------------------------------

; L'avion tourne de $fAngle et son ombre, a l'echelle du monde.
Func StudentPaperPlane_Bake($fAngle)
    Local $hGraphics = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($PAPER_PLANE_BODY_SIZE, $PAPER_PLANE_BAKE_HEIGHT, $hGraphics, $GDIP_PXF32ARGB)
    If $hBitmap = 0 Then Return 0
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    ; Bords lisses et coordonnees au coin du pixel, comme le trace de Flash.
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 4)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    ; La silhouette entiere, puis la moitie basse par-dessus : la couture des deux
    ; triangles n'a pas de jour.
    StudentPaperPlane_FillTriangle($hGraphics, -$PAPER_PLANE_HALF_WIDTH, $PAPER_PLANE_HALF_WIDTH, $fAngle, $PAPER_PLANE_TOP_RGB)
    StudentPaperPlane_FillTriangle($hGraphics, 0, $PAPER_PLANE_HALF_WIDTH, $fAngle, $PAPER_PLANE_BOTTOM_RGB)
    _GDIPlus_GraphicsDispose($hGraphics)
    StudentPaperPlane_BakeShadow($hBitmap)
    Return $hBitmap
EndFunc

; Triangle de la pointe aux points ($iTailTop) et ($iTailBottom) de la queue.
Func StudentPaperPlane_FillTriangle($hGraphics, $iTailTop, $iTailBottom, $fAngle, $iRgb)
    Local $aPoints[4][2] = [[3, 0], [0, 0], [0, 0], [0, 0]]
    Local $aLocal[3][2] = [[0, $iTailTop], [$PAPER_PLANE_LENGTH, 0], [0, $iTailBottom]]
    For $i = 0 To 2
        Local $fX = 0, $fY = 0
        PaperPlaneRules_Rotate($aLocal[$i][0], $aLocal[$i][1], $fAngle, $fX, $fY)
        $aPoints[$i + 1][0] = $fX
        $aPoints[$i + 1][1] = $fY
    Next
    Local $hBrush = _GDIPlus_BrushCreateSolid(0xFF000000 + $iRgb)
    _GDIPlus_GraphicsFillPolygon($hGraphics, $aPoints, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

; DropShadowFilter : la silhouette floutee, noire, 14 px plus bas et DERRIERE l'avion.
Func StudentPaperPlane_BakeShadow($hBitmap)
    Local $tData = _GDIPlus_BitmapLockBits($hBitmap, 0, 0, $PAPER_PLANE_BODY_SIZE, $PAPER_PLANE_BAKE_HEIGHT, _
            BitOR($GDIP_ILMREAD, $GDIP_ILMWRITE), $GDIP_PXF32ARGB)
    If @error Then Return
    Local $iStride = Abs(DllStructGetData($tData, "Stride"))
    Local $tBytes = DllStructCreate("byte[" & ($iStride * $PAPER_PLANE_BAKE_HEIGHT) & "]", DllStructGetData($tData, "Scan0"))

    Local $aAlpha[$PAPER_PLANE_BODY_SIZE][$PAPER_PLANE_BODY_SIZE]
    For $y = 0 To $PAPER_PLANE_BODY_SIZE - 1
        For $x = 0 To $PAPER_PLANE_BODY_SIZE - 1
            $aAlpha[$y][$x] = DllStructGetData($tBytes, 1, $y * $iStride + $x * 4 + 4)
        Next
    Next

    For $y = 0 To $PAPER_PLANE_BODY_SIZE - 1
        For $x = 0 To $PAPER_PLANE_BODY_SIZE - 1
            Local $fShadow = PaperPlaneRules_ShadowAlpha($aAlpha, $x, $y)
            If $fShadow < 0.5 Then ContinueLoop
            Local $iOffset = ($y + $PAPER_PLANE_SHADOW_DY) * $iStride + $x * 4
            Local $iTop = DllStructGetData($tBytes, 1, $iOffset + 4)
            If $iTop >= 255 Then ContinueLoop
            ; L'avion sur l'ombre noire : la couleur se melange au prorata des alphas.
            Local $fOut = $iTop + $fShadow * (255 - $iTop) / 255
            For $c = 1 To 3
                DllStructSetData($tBytes, 1, Round(DllStructGetData($tBytes, 1, $iOffset + $c) * $iTop / $fOut), $iOffset + $c)
            Next
            DllStructSetData($tBytes, 1, Round($fOut), $iOffset + 4)
        Next
    Next
    _GDIPlus_BitmapUnlockBits($hBitmap, $tData)
EndFunc

; Avion en vol : par-dessus la scene, sans tri de profondeur.
Func StudentPaperPlane_DrawFlyingOverlay($hGraphics)
    If Not $g_bPaperPlaneFlying Or $hGraphics = 0 Or $g_hPaperPlaneBitmap = 0 Then Return
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_hPaperPlaneBitmap, _
            0, 0, $PAPER_PLANE_BODY_SIZE, $PAPER_PLANE_BAKE_HEIGHT, _
            Render_WorldToScreenX($g_iPaperPlaneWorldX - $PAPER_PLANE_ORIGIN), _
            Render_WorldToScreenY($g_iPaperPlaneWorldY - $PAPER_PLANE_ORIGIN), _
            Render_ScaledSize($PAPER_PLANE_BODY_SIZE), Render_ScaledSize($PAPER_PLANE_BAKE_HEIGHT))
EndFunc
