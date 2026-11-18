#include-once
#include <GDIPlus.au3>
#include "DecorAnimsData.au3"
#include "DecorAnimRules.au3"

; ============================================================================
; Animations de decor de l'original (issue #1177)
; ----------------------------------------------------------------------------
; Clips du .fla rendus en feuilles par tools\build_decor_anims.au3 :
;   - aquarium de la salle de maths (lib.Aquarium) : boucle de 97 images ;
;   - horloge sous la salle des profs (lib.Earth > horloge anim) : la trotteuse
;     fait un tour en 2 s ;
;   - lumiere des fenetres de classe (lib.Sun) : faisceau large, et 3 images de
;     faisceau etroit quand on ferme la fenetre.
;
; Ces decors sont normalement cuits dans les couches statiques. Animes, ils en
; sortent et sont redessines a chaque image a la place qu'ils y occupaient :
;   - en classe, seulement dans la salle ACTIVE (l'original n'en a qu'une), juste
;     apres le blit de son calque (Render_DrawActiveRoomLiveDecor) ;
;   - en salle des profs, l'horloge juste apres le blit du statique, la salle
;     (qui la recouvre en partie) redessinee par-dessus sur sa zone.
; Rien n'est persiste.
; ============================================================================

Global $g_ahDecorAnimSheets[$DECOR_ANIM_COUNT]
Global $g_aDecorAnimSteps[$DECOR_ANIM_COUNT]
Global $g_bDecorAnimLoaded = False
; Lumiere des fenetres, une feuille par salle : teinte de l'overlay sur son sol
; et opacite de l'original, cuite a l'echelle de l'ecran (issue #1246).
Global $g_ahDecorWindowSunSheets[3]
; Lumiere des fenetres de la salle active en overlay exact sur le decor de la
; couche statique (LightLayers_BakeOverlayOnStatic) : par fenetre et par
; colonne (faisceau large, faisceau etroit), refaite avec la couche statique.
; La feuille teintee ci-dessus n'en est que le repli (et sert aux salles non
; actives, cuites dans la couche statique elle-meme).
Global $g_ahDecorWindowSunLit[4][2]
Global $g_sDecorWindowSunLitKey = ""
; Horloge des animations en boucle (aquarium, horloge) : elles tournent en
; continu, sans etat propre.
Global $g_hDecorAnimClock = 0
; Colonne courante de chaque animation en boucle : [colonne, debut, fin] de sa
; fenetre de validite, en ms de $g_hDecorAnimClock. Vide (fin = 0) au depart.
Global $g_aDecorAnimLoopMemo[$DECOR_ANIM_COUNT][3]

; Charge les feuilles au premier usage.
Func DecorAnim_EnsureLoaded()
    If $g_bDecorAnimLoaded Then Return
    $g_bDecorAnimLoaded = True
    For $i = 0 To $DECOR_ANIM_COUNT - 1
        $g_ahDecorAnimSheets[$i] = Render_LoadImage($g_aDecorAnimDefs[$i][$DECOR_ANIM_SHEET])
        $g_aDecorAnimSteps[$i] = DecorAnimRules_ParseSteps($g_aDecorAnimDefs[$i][$DECOR_ANIM_STEPS])
    Next
    $g_hDecorAnimClock = TimerInit()
    Render_RegisterDisposer("DecorAnim_Dispose")
EndFunc

Func DecorAnim_DisposeWindowSunLit()
    For $w = 0 To 3
        For $c = 0 To 1
            If $g_ahDecorWindowSunLit[$w][$c] <> 0 Then _GDIPlus_BitmapDispose($g_ahDecorWindowSunLit[$w][$c])
            $g_ahDecorWindowSunLit[$w][$c] = 0
        Next
    Next
    $g_sDecorWindowSunLitKey = ""
EndFunc

Func DecorAnim_Dispose()
    DecorAnim_DisposeWindowSunLit()
    For $i = 0 To UBound($g_ahDecorWindowSunSheets) - 1
        If $g_ahDecorWindowSunSheets[$i] <> 0 Then _GDIPlus_BitmapDispose($g_ahDecorWindowSunSheets[$i])
        $g_ahDecorWindowSunSheets[$i] = 0
    Next
    For $i = 0 To $DECOR_ANIM_COUNT - 1
        If $g_ahDecorAnimSheets[$i] <> 0 Then
            ; Copies precuites d'abord : l'adresse de la feuille va etre rendue.
            AlphaBake_Drop($g_ahDecorAnimSheets[$i])
            _GDIPlus_ImageDispose($g_ahDecorAnimSheets[$i])
        EndIf
        $g_ahDecorAnimSheets[$i] = 0
    Next
    $g_bDecorAnimLoaded = False
EndFunc

; Colonne courante d'une animation en boucle. Une etape dure des dizaines de
; frames : la colonne est retenue avec sa fenetre de validite, et les etapes ne
; sont reparcourues qu'au changement d'etape (issue #1189).
Func DecorAnim_LoopColumn($iAnim)
    DecorAnim_EnsureLoaded()
    Local $fNow = TimerDiff($g_hDecorAnimClock)
    If $fNow >= $g_aDecorAnimLoopMemo[$iAnim][1] And $fNow < $g_aDecorAnimLoopMemo[$iAnim][2] Then
        Return $g_aDecorAnimLoopMemo[$iAnim][0]
    EndIf

    Local $fFrom = 0, $fUntil = 0
    $g_aDecorAnimLoopMemo[$iAnim][0] = DecorAnimRules_LoopWindowAt($g_aDecorAnimSteps[$iAnim], $fNow, $fFrom, $fUntil)
    $g_aDecorAnimLoopMemo[$iAnim][1] = $fFrom
    $g_aDecorAnimLoopMemo[$iAnim][2] = $fUntil
    Return $g_aDecorAnimLoopMemo[$iAnim][0]
EndFunc

; Colonne d'une animation jouee une fois, $fElapsedMs apres son depart ; -1 une
; fois ses images jouees.
Func DecorAnim_OnceColumn($iAnim, $fElapsedMs)
    DecorAnim_EnsureLoaded()
    If $fElapsedMs >= DecorAnimRules_TotalMs($g_aDecorAnimSteps[$iAnim]) Then Return -1
    Return DecorAnimRules_ColumnAt($g_aDecorAnimSteps[$iAnim], False, $fElapsedMs)
EndFunc

; Dessine la colonne $iColumn de l'animation $iAnim, l'origine de son symbole
; posee au point monde ($fWorldX, $fWorldY), a l'opacite $fAlpha.
Func DecorAnim_DrawWorld($hGraphics, $iAnim, $iColumn, $fWorldX, $fWorldY, $fAlpha = 1.0)
    If $hGraphics = 0 Or $iColumn < 0 Or $fAlpha <= 0 Then Return
    DecorAnim_EnsureLoaded()
    Local $hSheet = $g_ahDecorAnimSheets[$iAnim]
    If $hSheet = 0 Then Return
    Local $iCellW = $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_CELL_W]
    Local $iCellH = $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_CELL_H]
    Local $iX = Render_WorldToScreenX(Int($fWorldX) - $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_ORIGIN_X])
    Local $iY = Render_WorldToScreenY(Int($fWorldY) - $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_ORIGIN_Y])
    Local $hAttributes = 0
    If $fAlpha < 0.995 Then
        ; L'opacite d'un decor est une constante (une par salle pour la lumiere
        ; des fenetres) : feuille precuite, blittee sans matrice de couleur
        ; (issue #1189). La matrice ne sert plus que de repli.
        ; Cuite a l'echelle de l'ecran (issue #1193) : la case se lit a ses
        ; coordonnees agrandies et se pose en 1:1.
        Local $hBaked = Render_GetAlphaBakedBitmap($hSheet, $fAlpha, $WORLD_RENDER_SCALE)
        If $hBaked <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hBaked, $iColumn * $iCellW * $WORLD_RENDER_SCALE, 0, _
                    $iCellW * $WORLD_RENDER_SCALE, $iCellH * $WORLD_RENDER_SCALE, _
                    $iX, $iY, $iCellW * $WORLD_RENDER_SCALE, $iCellH * $WORLD_RENDER_SCALE)
            Return
        Else
            ; Handle partage (issue #737), ne pas disposer.
            $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
        EndIf
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iColumn * $iCellW, 0, $iCellW, $iCellH, _
            $iX, $iY, Render_ScaledSize($iCellW), Render_ScaledSize($iCellH), $hAttributes)
EndFunc

; Redessine une zone d'un asset deja cuit, a sa place monde : ce qui passait
; devant un decor anime dans la couche statique repasse devant lui.
Func DecorAnim_RedrawAssetRegion($hGraphics, $iAsset, $iAssetWorldX, $iAssetWorldY, $iSrcX, $iSrcY, $iSrcW, $iSrcH)
    If $hGraphics = 0 Or $g_aAssets[$iAsset] = 0 Then Return
    Local $iW = Render_GetAssetWidth($iAsset)
    Local $iH = Render_GetAssetHeight($iAsset)
    If $iSrcX < 0 Then
        $iSrcW += $iSrcX
        $iSrcX = 0
    EndIf
    If $iSrcY < 0 Then
        $iSrcH += $iSrcY
        $iSrcY = 0
    EndIf
    If $iSrcX + $iSrcW > $iW Then $iSrcW = $iW - $iSrcX
    If $iSrcY + $iSrcH > $iH Then $iSrcH = $iH - $iSrcY
    If $iSrcW <= 0 Or $iSrcH <= 0 Then Return
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], $iSrcX, $iSrcY, $iSrcW, $iSrcH, _
            Render_WorldToScreenX($iAssetWorldX + $iSrcX), Render_WorldToScreenY($iAssetWorldY + $iSrcY), _
            Render_ScaledSize($iSrcW), Render_ScaledSize($iSrcH))
EndFunc

;--- Salle des profs : l'horloge ------------------------------------------------

; Origine de lib.Earth : son bitmap (earth.png) est a (-154, -6) dans le symbole,
; dessine a $STAFF_ROOM_RENDER_X + 0, $STAFF_ROOM_RENDER_Y - 6.
Global Const $DECOR_STAFF_EARTH_ORIGIN_DX = 154
Global Const $DECOR_STAFF_EARTH_ORIGIN_DY = 0

Func DecorAnim_DrawStaffRoomClock($hGraphics)
    Local $iOriginX = $STAFF_ROOM_RENDER_X + $DECOR_STAFF_EARTH_ORIGIN_DX
    Local $iOriginY = $STAFF_ROOM_RENDER_Y + $DECOR_STAFF_EARTH_ORIGIN_DY
    DecorAnim_DrawWorld($hGraphics, $DECOR_ANIM_CLOCK, DecorAnim_LoopColumn($DECOR_ANIM_CLOCK), $iOriginX, $iOriginY)
    ; Le bord de la salle (salle-prof2.png, dessinee apres l'horloge dans le
    ; statique) mord sur le cadre : il repasse devant.
    Local $iCellX = $iOriginX - $g_aDecorAnimDefs[$DECOR_ANIM_CLOCK][$DECOR_ANIM_ORIGIN_X] - $STAFF_ROOM_RENDER_X
    Local $iCellY = $iOriginY - $g_aDecorAnimDefs[$DECOR_ANIM_CLOCK][$DECOR_ANIM_ORIGIN_Y] - $STAFF_ROOM_RENDER_Y
    DecorAnim_RedrawAssetRegion($hGraphics, $ASSET_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y, $iCellX, $iCellY, _
            $g_aDecorAnimDefs[$DECOR_ANIM_CLOCK][$DECOR_ANIM_CELL_W], $g_aDecorAnimDefs[$DECOR_ANIM_CLOCK][$DECOR_ANIM_CELL_H])
EndFunc

;--- Classe : aquarium et fenetres --------------------------------------------

; Origine de lib.Aquarium dans la salle de maths : son bac de saletes
; (aquarium_flask.png, a (-21, -16) dans le symbole) est dessine a +254, +62.
Global Const $DECOR_AQUARIUM_ORIGIN_DX = 275
Global Const $DECOR_AQUARIUM_ORIGIN_DY = 78
; Origine de lib.Sun pour une fenetre, depuis le coin bas-gauche de la fenetre
; ($g_aWallStreetWindowX/Y) : son faisceau (light 2, a (-91, -70) dans le
; symbole) etait dessine a -86, -71.
Global Const $DECOR_WINDOW_SUN_ORIGIN_DX = 5
Global Const $DECOR_WINDOW_SUN_ORIGIN_DY = -1

; Lumiere d'une fenetre a la colonne $iColumn (-1 = rien). $bLive : salle
; active, dessinee a chaque image sur sa couche statique deja cuite -- l'overlay
; peut alors etre exact.
Func DecorAnim_DrawWindowSun($hGraphics, $iRoom, $iWallWorldX, $iWallWorldY, $iWindow, $iColumn, $bLive = False)
    If $hGraphics = 0 Or $iColumn < 0 Then Return
    Local $fWorldX = $iWallWorldX + $g_aWallStreetWindowX[$iWindow] + $DECOR_WINDOW_SUN_ORIGIN_DX
    Local $fWorldY = $iWallWorldY + $g_aWallStreetWindowY[$iWindow] + $DECOR_WINDOW_SUN_ORIGIN_DY
    Local $hSheet = DecorAnim_GetWindowSunSheet($iRoom)
    If $hSheet = 0 Then
        DecorAnim_DrawWorld($hGraphics, $DECOR_ANIM_WINDOW_SUN, $iColumn, $fWorldX, $fWorldY, $DECOR_WINDOW_SUN_ALPHA)
        Return
    EndIf
    Local $iAnim = $DECOR_ANIM_WINDOW_SUN
    Local $iCellW = $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_CELL_W] * $WORLD_RENDER_SCALE
    Local $iCellH = $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_CELL_H] * $WORLD_RENDER_SCALE
    Local $iCellWorldX = Int($fWorldX) - $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_ORIGIN_X]
    Local $iCellWorldY = Int($fWorldY) - $g_aDecorAnimDefs[$iAnim][$DECOR_ANIM_ORIGIN_Y]
    If $bLive And $iColumn <= 1 And $iWindow >= 0 And $iWindow <= 3 Then
        Local $sKey = $iRoom & "|" & LightLayers_StaticKey()
        If $sKey <> $g_sDecorWindowSunLitKey Then
            DecorAnim_DisposeWindowSunLit()
            $g_sDecorWindowSunLitKey = $sKey
        EndIf
        If $g_ahDecorWindowSunLit[$iWindow][$iColumn] = 0 Then
            $g_ahDecorWindowSunLit[$iWindow][$iColumn] = LightLayers_BakeOverlayOnStatic($hSheet, $iColumn * $iCellW, 0, _
                    $iCellW, $iCellH, $iCellWorldX, $iCellWorldY)
        EndIf
        If $g_ahDecorWindowSunLit[$iWindow][$iColumn] <> 0 Then
            _GDIPlus_GraphicsDrawImage($hGraphics, $g_ahDecorWindowSunLit[$iWindow][$iColumn], _
                    Render_WorldToScreenX($iCellWorldX), Render_WorldToScreenY($iCellWorldY))
            Return
        EndIf
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSheet, $iColumn * $iCellW, 0, $iCellW, $iCellH, _
            Render_WorldToScreenX($iCellWorldX), Render_WorldToScreenY($iCellWorldY), $iCellW, $iCellH)
EndFunc

; Feuille de la lumiere des fenetres pour la salle $iRoom : le faisceau blanc de
; l'original, chaque pixel a la couleur que l'overlay blanc donne au sol de la
; salle (LightRules_ClassFloorOverlayRgb), son alpha a 0.85. Cuite une fois,
; agrandie a l'echelle de l'ecran au plus proche voisin, puis blittee en 1:1.
Func DecorAnim_GetWindowSunSheet($iRoom)
    If $iRoom < 0 Or $iRoom >= UBound($g_ahDecorWindowSunSheets) Then Return 0
    If $g_ahDecorWindowSunSheets[$iRoom] <> 0 Then Return $g_ahDecorWindowSunSheets[$iRoom]
    DecorAnim_EnsureLoaded()
    Local $hSource = $g_ahDecorAnimSheets[$DECOR_ANIM_WINDOW_SUN]
    If $hSource = 0 Then Return 0
    Local $iW = _GDIPlus_ImageGetWidth($hSource)
    Local $iH = _GDIPlus_ImageGetHeight($hSource)
    Local $hSheet = _GDIPlus_BitmapCreateFromScan0($iW * $WORLD_RENDER_SCALE, $iH * $WORLD_RENDER_SCALE, $GDIP_PXF32PARGB)
    If $hSheet = 0 Then Return 0
    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hSheet)
    _GDIPlus_GraphicsClear($hGraphics, 0x00000000)
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 2)
    Local $hAttributes = LightLayers_CreateTintAttributes(LightRules_ClassFloorOverlayRgb($iRoom), $DECOR_WINDOW_SUN_ALPHA)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSource, 0, 0, $iW, $iH, 0, 0, _
            $iW * $WORLD_RENDER_SCALE, $iH * $WORLD_RENDER_SCALE, $hAttributes)
    If $hAttributes <> 0 Then _GDIPlus_ImageAttributesDispose($hAttributes)
    _GDIPlus_GraphicsDispose($hGraphics)
    $g_ahDecorWindowSunSheets[$iRoom] = $hSheet
    Return $hSheet
EndFunc

; Colonne courante de la lumiere d'une fenetre.
Func DecorAnim_WindowSunColumn($iRoom, $iWindow)
    Local $fClosingMs = -1
    If $g_aWallStreetWindowCloseTimer[$iRoom][$iWindow] <> 0 Then
        $fClosingMs = TimerDiff($g_aWallStreetWindowCloseTimer[$iRoom][$iWindow])
        If $fClosingMs >= $DECOR_WINDOW_SUN_CLOSING_MS Then $g_aWallStreetWindowCloseTimer[$iRoom][$iWindow] = 0
    EndIf
    Return DecorAnimRules_WindowSunColumn($g_aWallStreetWindowSun[$iRoom][$iWindow] <> 0, $fClosingMs)
EndFunc

; Decor anime de la salle active, juste apres le blit de son calque (et le mur
; masque de la salle 1) : a la place qu'il occupait en fin de bloc de la salle.
Func Render_DrawActiveRoomLiveDecor($hGraphics)
    Local $iRoom = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    If $iRoom < 0 Or $iRoom > 2 Then Return
    Local $iRoomX = $g_tScene[$SCENE_ACTIVE_ROOM_X]
    Local $iRoomY = $g_tScene[$SCENE_ACTIVE_ROOM_Y]

    If $iRoom = 1 Then
        DecorAnim_DrawWorld($hGraphics, $DECOR_ANIM_AQUARIUM, DecorAnim_LoopColumn($DECOR_ANIM_AQUARIUM), _
                $iRoomX + $DECOR_AQUARIUM_ORIGIN_DX, $iRoomY + $DECOR_AQUARIUM_ORIGIN_DY)
        ; L'armoire voisine etait dessinee apres l'aquarium dans le plan.
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ARMOIRE_SIMPLE_FLIP, $iRoomX + 295, $iRoomY + 65)
    EndIf

    Local $iWallX = 0, $iWallY = 0
    Render_GetWallStreetWindowBase($iRoom, $iWallX, $iWallY)
    For $i = 0 To 3
        DecorAnim_DrawWindowSun($hGraphics, $iRoom, $iWallX, $iWallY, $i, DecorAnim_WindowSunColumn($iRoom, $i), True)
    Next
EndFunc
