#include-once
#include <GDIPlus.au3>
#include "OffClassAmbienceRules.au3"

; ============================================================================
; Ambiance hors classe de l'original (issue #1177)
; ----------------------------------------------------------------------------
; Manager.hx, maison et salle des profs :
;   - fond « plasma » (setPlasma, l. 498 et 8839) : degrade vertical aux couleurs
;     de la scene (maison violet, maison en arret maladie vert, salle des profs
;     bleu), parcouru d'un bruit fractal qui glisse ;
;   - evenements de fond (l. 8854) : un objet perdu flotte derriere la piece
;     toutes les ~10,7 s (salle des profs, maison en arret maladie) ;
;   - salle des profs (l. 8823) : particules « leaves » (points blancs qui
;     derivent) et, dans 4 % des cas, un eclair diffus (plasmaLightning) ;
;   - arret maladie a la maison : l'image ondule (l. 8878), James gemit et fait
;     des bulles (Teacher.update), les objets ont des noms et des repliques de
;     delire (Iso.setAmbiantDesc).
;
; Le fond se dessine AVANT la couche statique de la scene, qui est donc cuite
; sans fond (transparente autour de la piece) et posee par-dessus en melange
; normal (Render_DrawStaticScene). Le moteur de particules, lui, ne compose que
; par-dessus la scene : les particules de fond sont simulees et dessinees ici, a
; la cadence de l'original (30 images/s). Coordonnees : pixels du buffer de
; l'original = unites monde, ancrees a l'ecran comme le calque de fond du SWF.
;
; Approximations assumees : GDI+ n'a ni overlay ni bruit de Perlin. Le plasma
; est rendu a 1/3 de resolution par des tuiles de bruit de gradient periodiques
; (une par octave, cuites une fois), en voiles noirs sur un degrade eclairci
; d'avance, qui reproduisent b x (0.5 + n) sans delaver la teinte (#1262) ;
; la vague deplace des bandes de colonnes d'une fraction de pixel (interpolee)
; vers le haut ou le bas au lieu de se servir de l'image comme carte de
; deplacement.
; ============================================================================

Global Const $AMB_TILE = 64
Global Const $AMB_TILE_LATTICE = 4
; Marge du fond autour de la vue (tremblement d'ecran), pixels logiques.
Global Const $AMB_VIEW_MARGIN = 16
Global Const $AMB_SIM_STEP_MS = 1000 / 30

Global $g_iAmbScene = $AMB_SCENE_NONE
Global $g_fAmbClockMs = 0
Global $g_fAmbSimAccMs = 0
Global $g_iAmbFrame = 0

; Plasma : tuiles par octave (voile sombre / clair), brosses, rendu basse
; resolution et son agrandissement.
Global $g_ahAmbVeilTiles[$AMB_PLASMA_OCTAVES]
Global $g_ahAmbVeilBrushes[$AMB_PLASMA_OCTAVES]
Global $g_bAmbTilesReady = False
; Eclaircissement d'avance du degrade : produit(1 + dmax_i) des tuiles cuites.
Global $g_fAmbGradientBoost = 1
Global $g_hAmbLow = 0
Global $g_hAmbLowGfx = 0
Global $g_iAmbLowW = 0
Global $g_iAmbLowH = 0
Global $g_hAmbFull = 0
Global $g_hAmbFullGfx = 0
Global $g_iAmbFullW = 0
Global $g_iAmbFullH = 0
Global $g_fAmbPlasmaAgeMs = 999999
; Le fond agrandi (plasma + particules) est a refaire : plasma rafraichi ou
; pas de simulation des particules.
Global $g_bAmbFullDirty = True
Global $g_iAmbPlasmaScene = -1

; Objets perdus : [x, y, rotation (deg), dr (deg/image), sprite].
Global $g_aAmbFloats[0][5]
Global $g_fAmbFloatLeftMs = 0
Global $g_ahAmbFloatSprites[8]
Global $g_bAmbFloatSpritesLoaded = False
; Feuilles (et neige de Noel, issue #1200) : tableaux a capacite fixe de
; OffClassAmbienceRules.au3 (AmbLeaves_*, issue #1298). Une brosse blanche par
; palier d'alpha, creee a la premiere utilisation.
Global $g_ahAmbLeafBrushes[$AMB_LEAF_ALPHA_STEPS + 1]
; Rectangles des feuilles ranges par palier (GpRect, 4 entiers chacun), a la
; capacite des tableaux de feuilles.
Global $g_tAmbLeafRects = 0
Global $g_iAmbLeafRectsCap = 0
; Eclairs : [x, y, diametre, alpha central, alpha, da, dy, delai, vie].
Global $g_aAmbHalos[0][9]
Global $g_hAmbHaloSprite = 0
Global $g_hAmbHaloAttributes = 0

; Vague : copie de la vue et, par niveau (-N..N hors 0), la region des bandes
; de colonnes qui se decalent de ce niveau.
Global $g_hAmbWaveCopy = 0
Global $g_hAmbWaveCopyGfx = 0
Global $g_ahAmbWaveRegions[2 * $AMB_WAVE_LEVELS + 1]

; Arret maladie.
Global $g_fAmbAgonyLeftMs = -1
Global $g_fAmbBubblesLeftMs = -1
Global $g_asAmbDeliriumNames[0]

;--- Etat ---------------------------------------------------------------------

Func OffClassAmbience_CurrentScene()
    Return AmbienceRules_Scene(Scene_IsHome(), HomeMedic_IsSickAtHome(), Scene_IsStaffRoom())
EndFunc

; Vrai quand la scene courante a un fond plasma : sa couche statique est alors
; cuite sans fond.
Func OffClassAmbience_IsActive()
    Return OffClassAmbience_CurrentScene() <> $AMB_SCENE_NONE
EndFunc

; Chaque image (Game_Update).
Func OffClassAmbience_Update()
    Local $iScene = OffClassAmbience_CurrentScene()
    If $iScene <> $g_iAmbScene Then OffClassAmbience_EnterScene($iScene)
    If $iScene = $AMB_SCENE_NONE Then Return

    Local $fDt = $g_tEngine[$ENGINE_DELTA_MS]
    $g_fAmbClockMs += $fDt
    $g_fAmbPlasmaAgeMs += $fDt

    ; Evenements de fond.
    If $iScene <> $AMB_SCENE_HOME Then
        $g_fAmbFloatLeftMs -= $fDt
        If $g_fAmbFloatLeftMs <= 0 Then
            $g_fAmbFloatLeftMs = $AMB_FLOAT_EVENT_MS
            OffClassAmbience_SpawnFloat()
        EndIf
    EndIf

    ; Particules a 30 images/s.
    $g_fAmbSimAccMs += $fDt
    Local $iSteps = 0
    While $g_fAmbSimAccMs >= $AMB_SIM_STEP_MS And $iSteps < 6
        $g_fAmbSimAccMs -= $AMB_SIM_STEP_MS
        $iSteps += 1
        $g_iAmbFrame += 1
        OffClassAmbience_StepFloats()
        ; time % 2 : feuilles (ou neige) et eclairs toutes les deux images. A Noel
        ; (issue #1200), la neige remplace les feuilles en salle des profs et
        ; tombe aussi a la maison, avec ses eclairs (Manager.hx l. 8823 et 8833).
        ; Aucun des trois en qualite reduite (`!Const.LOWQ`, issue #1297) : ceux
        ; deja nes finissent leur vie.
        If Mod($g_iAmbFrame, 2) = 0 And Not Quality_IsLow() Then
            Local $bXmas = Xmas_IsActive()
            If $iScene = $AMB_SCENE_STAFF_ROOM Or $bXmas Then
                If $bXmas Then
                    OffClassAmbience_SpawnSnow()
                Else
                    OffClassAmbience_SpawnLeaves()
                EndIf
                If Random() < $AMB_LIGHTNING_CHANCE Then OffClassAmbience_SpawnLightning()
            EndIf
        EndIf
        OffClassAmbience_StepLeaves()
        OffClassAmbience_StepHalos()
    WEnd
    If $iSteps > 0 Then $g_bAmbFullDirty = True
    If $g_fAmbSimAccMs > $AMB_SIM_STEP_MS Then $g_fAmbSimAccMs = 0

    If $iScene = $AMB_SCENE_HOME_SICK Then OffClassAmbience_UpdateSick($fDt)
EndFunc

Func OffClassAmbience_EnterScene($iScene)
    $g_iAmbScene = $iScene
    ReDim $g_aAmbFloats[0][5]
    AmbLeaves_Reset()
    ReDim $g_aAmbHalos[0][9]
    ; bgEventTimer part de 0 : le premier objet flotte des l'arrivee.
    $g_fAmbFloatLeftMs = 0
    $g_fAmbPlasmaAgeMs = 999999
    $g_fAmbAgonyLeftMs = -1
    $g_fAmbBubblesLeftMs = -1
    ReDim $g_asAmbDeliriumNames[0]
EndFunc

; Taille de la vue en pixels du buffer (unites monde).
Func OffClassAmbience_ViewWorldW()
    Return $GAME_VIEW_WIDTH / $WORLD_RENDER_SCALE
EndFunc

Func OffClassAmbience_ViewWorldH()
    Return $GAME_VIEW_HEIGHT / $WORLD_RENDER_SCALE
EndFunc

;--- Fond plasma ----------------------------------------------------------------

; Fond complet de la scene : plasma puis particules de fond. Avant la couche
; statique (Render_DrawStaticScene).
Func OffClassAmbience_DrawBackground($hGraphics)
    If $hGraphics = 0 Then Return
    Local $iScene = $g_iAmbScene
    If $iScene = $AMB_SCENE_NONE Then $iScene = OffClassAmbience_CurrentScene()
    If $iScene = $AMB_SCENE_NONE Then Return
    OffClassAmbience_DrawPlasma($hGraphics, $iScene)
EndFunc

Func OffClassAmbience_DrawPlasma($hGraphics, $iScene)
    If Not OffClassAmbience_EnsurePlasmaSurfaces() Then
        Local $iTop = 0, $iBottom = 0
        AmbienceRules_PlasmaColors($iScene, $iTop, $iBottom)
        _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, Render_GetSolidBrush(BitOR(0xFF000000, $iBottom)))
        Return
    EndIf
    ; `freq = Const.LOWQ ? 4 : 2` : une image sur quatre en qualite reduite
    ; (issue #1297).
    If $g_fAmbPlasmaAgeMs >= QualityRules_PlasmaRefreshMs(Quality_IsLow(), $AMB_PLASMA_REFRESH_MS) Or $g_iAmbPlasmaScene <> $iScene Then
        OffClassAmbience_RenderPlasma($iScene)
        $g_fAmbPlasmaAgeMs = 0
        $g_iAmbPlasmaScene = $iScene
        $g_bAmbFullDirty = True
    EndIf
    ; Les particules bougent a 30 images/s : agrandissement et particules ne
    ; sont refaits qu'a ce rythme, la vue ne fait ensuite qu'un blit.
    If $g_bAmbFullDirty Then
        OffClassAmbience_ComposeFull()
        $g_bAmbFullDirty = False
    EndIf
    ; Le fond est opaque de bord a bord et ouvre la scene : copie directe
    ; (SourceCopy) d'un bitmap PARGB, sans melange par pixel (issue #1189).
    _GDIPlus_GraphicsSetCompositingMode($hGraphics, 1)
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hAmbFull, -$AMB_VIEW_MARGIN, -$AMB_VIEW_MARGIN, $g_iAmbFullW, $g_iAmbFullH)
    _GDIPlus_GraphicsSetCompositingMode($hGraphics, 0)
EndFunc

Func OffClassAmbience_EnsurePlasmaSurfaces()
    If Not OffClassAmbience_EnsureTiles() Then Return False
    If $g_hAmbFull <> 0 Then Return True
    ; Un pixel du plasma = 3 pixels du buffer.
    Local $iPx = $AMB_PLASMA_PX_WORLD * $WORLD_RENDER_SCALE
    $g_iAmbFullW = $GAME_VIEW_WIDTH + 2 * $AMB_VIEW_MARGIN
    $g_iAmbFullH = $GAME_VIEW_HEIGHT + 2 * $AMB_VIEW_MARGIN
    $g_iAmbLowW = Ceiling($g_iAmbFullW / $iPx)
    $g_iAmbLowH = Ceiling($g_iAmbFullH / $iPx)
    ; PARGB : cibles d'un contexte graphique, jamais verrouillees (regle du
    ; format de pixel, GraphicsCore.au3). En ARGB, le blit plein ecran du fond
    ; payait une premultiplication par pixel a chaque frame (issue #1189).
    $g_hAmbLow = _GDIPlus_BitmapCreateFromScan0($g_iAmbLowW, $g_iAmbLowH, $GDIP_PXF32PARGB)
    $g_hAmbFull = _GDIPlus_BitmapCreateFromScan0($g_iAmbFullW, $g_iAmbFullH, $GDIP_PXF32PARGB)
    If $g_hAmbLow = 0 Or $g_hAmbFull = 0 Then
        OffClassAmbience_DisposePlasma()
        Return False
    EndIf
    $g_hAmbLowGfx = _GDIPlus_ImageGetGraphicsContext($g_hAmbLow)
    $g_hAmbFullGfx = _GDIPlus_ImageGetGraphicsContext($g_hAmbFull)
    _GDIPlus_GraphicsSetInterpolationMode($g_hAmbLowGfx, 5)    ; tuiles deja lisses
    ; L.original agrandit son plasma sans lissage (Bitmap.smoothing = false) :
    ; des blocs de 3 pixels du buffer.
    _GDIPlus_GraphicsSetInterpolationMode($g_hAmbFullGfx, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_hAmbFullGfx, 2)
    Render_RegisterDisposer("OffClassAmbience_Dispose")
    Return True
EndFunc

; Une image du plasma, en basse resolution : degrade eclairci d'avance, puis par
; octave un voile noir qui glisse (AmbienceRules_VeilAlpha).
Func OffClassAmbience_RenderPlasma($iScene)
    Local $iTop = 0, $iBottom = 0
    AmbienceRules_PlasmaColors($iScene, $iTop, $iBottom)
    $iTop = AmbienceRules_ScaleColor($iTop, $g_fAmbGradientBoost)
    $iBottom = AmbienceRules_ScaleColor($iBottom, $g_fAmbGradientBoost)
    Local $hGrad = _GDIPlus_LineBrushCreate(0, 0, 0, $g_iAmbLowH, BitOR(0xFF000000, $iTop), BitOR(0xFF000000, $iBottom), 1)
    _GDIPlus_GraphicsFillRect($g_hAmbLowGfx, 0, 0, $g_iAmbLowW, $g_iAmbLowH, $hGrad)
    _GDIPlus_BrushDispose($hGrad)

    For $i = 0 To $AMB_PLASMA_OCTAVES - 1
        ; Une maille du reseau de la tuile = la longueur d'onde de l'octave.
        Local $fCell = $AMB_TILE / $AMB_TILE_LATTICE
        Local $fSx = ($AMB_PLASMA_BASE_X / (2 ^ $i)) / $fCell
        Local $fSy = ($AMB_PLASMA_BASE_Y / (2 ^ $i)) / $fCell
        Local $fDx = AmbienceRules_OctaveShift($i, $g_fAmbClockMs, False)
        Local $fDy = AmbienceRules_OctaveShift($i, $g_fAmbClockMs, True)
        OffClassAmbience_FillTexture($g_ahAmbVeilBrushes[$i], $fSx, $fSy, $fDx, $fDy)
    Next
EndFunc

; Le fond a la taille de la vue : le plasma agrandi sans lissage, puis les
; particules de fond par-dessus (decalees de la marge du bitmap).
Func OffClassAmbience_ComposeFull()
    Local $iPx = $AMB_PLASMA_PX_WORLD * $WORLD_RENDER_SCALE
    _GDIPlus_GraphicsSetCompositingMode($g_hAmbFullGfx, 1)
    _GDIPlus_GraphicsDrawImageRectRect($g_hAmbFullGfx, $g_hAmbLow, 0, 0, $g_iAmbLowW, $g_iAmbLowH, _
            0, 0, $g_iAmbLowW * $iPx, $g_iAmbLowH * $iPx)
    _GDIPlus_GraphicsSetCompositingMode($g_hAmbFullGfx, 0)
    OffClassAmbience_DrawFloats($g_hAmbFullGfx, $AMB_VIEW_MARGIN)
    OffClassAmbience_DrawHalos($g_hAmbFullGfx, $AMB_VIEW_MARGIN)
    OffClassAmbience_DrawLeaves($g_hAmbFullGfx, $AMB_VIEW_MARGIN)
EndFunc

Func OffClassAmbience_FillTexture($hBrush, $fSx, $fSy, $fDx, $fDy)
    If $hBrush = 0 Then Return
    DllCall($__g_hGDIPDll, "int", "GdipResetTextureTransform", "handle", $hBrush)
    DllCall($__g_hGDIPDll, "int", "GdipScaleTextureTransform", "handle", $hBrush, "float", $fSx, "float", $fSy, "int", 1)
    DllCall($__g_hGDIPDll, "int", "GdipTranslateTextureTransform", "handle", $hBrush, "float", $fDx, "float", $fDy, "int", 1)
    _GDIPlus_GraphicsFillRect($g_hAmbLowGfx, 0, 0, $g_iAmbLowW, $g_iAmbLowH, $hBrush)
EndFunc

; Tuiles de bruit de gradient periodiques, une par octave (graines distinctes),
; cuites une fois en voiles noirs. L'ecart maximal d'une tuile fixe
; l'eclaircissement d'avance du degrade.
Func OffClassAmbience_EnsureTiles()
    If $g_bAmbTilesReady Then Return True
    Local $fBoost = 1
    For $i = 0 To $AMB_PLASMA_OCTAVES - 1
        Local $aNoise = OffClassAmbience_NoiseTile(1177 + $i * 31)
        Local $fW = AmbienceRules_OctaveWeight($i)
        Local $fMax = 0
        For $j = 0 To UBound($aNoise) - 1
            Local $fD = AmbienceRules_OctaveDelta($aNoise[$j], $fW)
            If $fD > $fMax Then $fMax = $fD
        Next
        $fBoost *= 1 + $fMax
        $g_ahAmbVeilTiles[$i] = OffClassAmbience_VeilTile($aNoise, $fW, $fMax)
        If $g_ahAmbVeilTiles[$i] = 0 Then Return False
        $g_ahAmbVeilBrushes[$i] = _GDIPlus_TextureCreate($g_ahAmbVeilTiles[$i])
    Next
    $g_fAmbGradientBoost = $fBoost
    $g_bAmbTilesReady = True
    Render_RegisterDisposer("OffClassAmbience_Dispose")
    Return True
EndFunc

; Bruit de gradient periodique sur $AMB_TILE x $AMB_TILE, ramene dans [0, 1]
; comme une octave de Flash (n = 0.5 + 0.5 p).
Func OffClassAmbience_NoiseTile($iSeed)
    SRandom($iSeed)
    Local $iL = $AMB_TILE_LATTICE
    Local $aGx[$iL][$iL], $aGy[$iL][$iL]
    For $y = 0 To $iL - 1
        For $x = 0 To $iL - 1
            Local $fAng = Random() * 2 * 3.14159265
            $aGx[$x][$y] = Cos($fAng)
            $aGy[$x][$y] = Sin($fAng)
        Next
    Next
    SRandom(@MSEC + @SEC * 1000)
    Local $aNoise[$AMB_TILE * $AMB_TILE]
    Local $fCell = $AMB_TILE / $iL
    For $y = 0 To $AMB_TILE - 1
        For $x = 0 To $AMB_TILE - 1
            $aNoise[$y * $AMB_TILE + $x] = 0.5 + 0.5 * AmbienceRules_GradientNoise($aGx, $aGy, $iL, $x / $fCell, $y / $fCell)
        Next
    Next
    Return $aNoise
EndFunc

Func OffClassAmbience_VeilTile($aNoise, $fWeight, $fDeltaMax)
    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($AMB_TILE, $AMB_TILE)
    If $hBmp = 0 Then Return 0
    Local $tLock = _GDIPlus_BitmapLockBits($hBmp, 0, 0, $AMB_TILE, $AMB_TILE, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    Local $tPx = DllStructCreate("int[" & $AMB_TILE * $AMB_TILE & "]", DllStructGetData($tLock, "Scan0"))
    For $i = 0 To $AMB_TILE * $AMB_TILE - 1
        Local $fA = AmbienceRules_VeilAlpha(AmbienceRules_OctaveDelta($aNoise[$i], $fWeight), $fDeltaMax)
        DllStructSetData($tPx, 1, BitShift(Int($fA * 255 + 0.5), -24), $i + 1)
    Next
    _GDIPlus_BitmapUnlockBits($hBmp, $tLock)
    Return $hBmp
EndFunc

;--- Objets perdus (fx.floatingObject) ----------------------------------------

Func OffClassAmbience_EnsureFloatSprites()
    If $g_bAmbFloatSpritesLoaded Then Return
    $g_bAmbFloatSpritesLoaded = True
    $g_ahAmbFloatSprites[0] = Render_LoadImage("assets/images/gfx/perdu.png")
    For $i = 0 To 6
        $g_ahAmbFloatSprites[$i + 1] = Render_LoadImage("assets/images/gfx/objetsperdus-" & $i & ".png")
    Next
    Render_RegisterDisposer("OffClassAmbience_Dispose")
EndFunc

; Un objet nait sur un arc en haut a gauche et derive vers le bas a droite en
; tournant ; lib.Perdu une fois sur 200, un des sept objets perdus sinon.
Func OffClassAmbience_SpawnFloat()
    OffClassAmbience_EnsureFloatSprites()
    Local $iSprite = 1 + Random(0, 6, 1)
    If Random(0, $CFG_FLOATOBJ_CHANCE_RANGE) < $CFG_FLOATOBJ_PERDU_CHANCE Then $iSprite = 0
    Local $fA = -Random($CFG_FLOATOBJ_ANG_MIN, $CFG_FLOATOBJ_ANG_MAX)
    Local $iRow = UBound($g_aAmbFloats)
    ReDim $g_aAmbFloats[$iRow + 1][5]
    $g_aAmbFloats[$iRow][0] = $CFG_FLOATOBJ_ORIGIN_X + Cos($fA) * $CFG_FLOATOBJ_RADIUS
    $g_aAmbFloats[$iRow][1] = $CFG_FLOATOBJ_ORIGIN_Y + Sin($fA) * $CFG_FLOATOBJ_RADIUS
    $g_aAmbFloats[$iRow][2] = Random(0, $CFG_FLOATOBJ_ROT_MAX)
    $g_aAmbFloats[$iRow][3] = Random($CFG_FLOATOBJ_SPIN_MIN, $CFG_FLOATOBJ_SPIN_MAX)
    $g_aAmbFloats[$iRow][4] = $iSprite
EndFunc

Func OffClassAmbience_StepFloats()
    Local $fMaxX = OffClassAmbience_ViewWorldW() + 60
    Local $i = 0
    While $i < UBound($g_aAmbFloats)
        $g_aAmbFloats[$i][0] += $CFG_FLOATOBJ_DX
        $g_aAmbFloats[$i][1] += $CFG_FLOATOBJ_DX * $CFG_FLOATOBJ_DY_RATIO
        $g_aAmbFloats[$i][2] += $g_aAmbFloats[$i][3]
        If $g_aAmbFloats[$i][0] > $fMaxX Then
            OffClassAmbience_RemoveRow($g_aAmbFloats, $i, 5)
        Else
            $i += 1
        EndIf
    WEnd
EndFunc

Func OffClassAmbience_DrawFloats($hGraphics, $iOffset)
    If UBound($g_aAmbFloats) = 0 Then Return
    ; mc.y = sin(man.time * 0.04) * 10 : la meme oscillation pour tous.
    Local $fBob = Sin($g_iAmbFrame * $CFG_FLOATOBJ_WAVE_FREQ) * $CFG_FLOATOBJ_WAVE_AMP
    Local $iState = _GDIPlus_GraphicsSave($hGraphics)
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 3)
    For $i = 0 To UBound($g_aAmbFloats) - 1
        Local $hSprite = $g_ahAmbFloatSprites[$g_aAmbFloats[$i][4]]
        If $hSprite = 0 Then ContinueLoop
        Local $iW = _GDIPlus_ImageGetWidth($hSprite) * $WORLD_RENDER_SCALE
        Local $iH = _GDIPlus_ImageGetHeight($hSprite) * $WORLD_RENDER_SCALE
        Local $hM = _GDIPlus_MatrixCreate()
        _GDIPlus_MatrixTranslate($hM, $g_aAmbFloats[$i][0] * $WORLD_RENDER_SCALE + $iOffset, ($g_aAmbFloats[$i][1] + $fBob) * $WORLD_RENDER_SCALE + $iOffset)
        _GDIPlus_MatrixRotate($hM, $g_aAmbFloats[$i][2])
        _GDIPlus_GraphicsSetTransform($hGraphics, $hM)
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $hSprite, -$iW / 2, -$iH / 2, $iW, $iH)
        _GDIPlus_MatrixDispose($hM)
    Next
    _GDIPlus_GraphicsRestore($hGraphics, $iState)
EndFunc

;--- Feuilles et eclairs de la salle des profs ----------------------------------

; fx.leaves(0xA2DEF0, 0.9) : 20 points d'un coup quand il en reste moins de 10,
; sinon 1 a 3 qui apparaissent en fondu.
Func OffClassAmbience_SpawnLeaves()
    Local $bStart = (AmbLeaves_Count() < $CFG_LEAVES_START_LIMIT)
    Local $iCount = ($bStart ? $CFG_LEAVES_START_COUNT : Random($CFG_LEAVES_COUNT_MIN, $CFG_LEAVES_COUNT_MAX, 1))
    Local $fW = OffClassAmbience_ViewWorldW()
    Local $fH = OffClassAmbience_ViewWorldH()
    For $n = 1 To $iCount
        ; Tirages dans l'ordre de l'ancienne ecriture des colonnes.
        Local $fX = Random(-$CFG_LEAVES_MARGIN, $fW)
        Local $fY = Random(-$CFG_LEAVES_MARGIN, $fH)
        Local $fFill = Random($CFG_LEAVES_ALPHA_MIN, $CFG_LEAVES_ALPHA_MAX)
        Local $fGx = Random($CFG_LEAVES_GX_MIN, $CFG_LEAVES_GX_MAX) * $CFG_LEAVES_SPEED
        Local $fGy = Random($CFG_LEAVES_GY_MIN, $CFG_LEAVES_GY_MAX) * $CFG_LEAVES_SPEED
        Local $fDelay = ($bStart ? 0 : Random(0, $CFG_LEAVES_DELAY_RND))
        Local $fLife = Random($CFG_LEAVES_LIFE_MIN, $CFG_LEAVES_LIFE_MAX)
        AmbLeaves_Push($fX, $fY, $fGx, $fGy, $fFill, ($bStart ? 1 : 0), ($bStart ? 0 : $CFG_LEAVES_DA), $fDelay, $fLife, $CFG_LEAVES_BOX)
    Next
EndFunc

; fx.backSnow() : flocons blancs de 1 ou 2 px qui tombent en derivant vers la
; gauche ; 20 d'un coup quand il en reste moins de 10, sinon 1 a 3 en fondu.
Func OffClassAmbience_SpawnSnow()
    Local $bStart = (AmbLeaves_Count() < $CFG_BACKSNOW_START_LIMIT)
    Local $iCount = ($bStart ? $CFG_BACKSNOW_START_COUNT : Random($CFG_BACKSNOW_COUNT_MIN, $CFG_BACKSNOW_COUNT_MAX, 1))
    Local $fW = OffClassAmbience_ViewWorldW()
    Local $fH = OffClassAmbience_ViewWorldH()
    For $n = 1 To $iCount
        ; Tirages dans l'ordre de l'ancienne ecriture des colonnes.
        Local $iSize = Random($CFG_BACKSNOW_SIZE_MIN, $CFG_BACKSNOW_SIZE_MAX, 1)
        Local $fX = Random(0, $fW)
        Local $fY = Random(-$CFG_BACKSNOW_MARGIN_Y, $fH)
        Local $fFill = Random($CFG_BACKSNOW_ALPHA_MIN, $CFG_BACKSNOW_ALPHA_MAX)
        Local $fGx = -Random(0, $CFG_BACKSNOW_GX_MAX)
        Local $fGy = Random($CFG_BACKSNOW_GY_MIN, $CFG_BACKSNOW_GY_MAX)
        Local $fDelay = ($bStart ? 0 : Random(0, $CFG_BACKSNOW_DELAY_RND))
        Local $fLife = Random($CFG_BACKSNOW_LIFE_MIN, $CFG_BACKSNOW_LIFE_MAX)
        AmbLeaves_Push($fX, $fY, $fGx, $fGy, $fFill, ($bStart ? 1 : 0), ($bStart ? 0 : $CFG_BACKSNOW_DA), $fDelay, $fLife, $iSize)
    Next
EndFunc

Func OffClassAmbience_StepLeaves()
    AmbLeaves_Step($CFG_LEAVES_FRICTION)
EndFunc

; Points blancs (drawBox 1x1) en melange additif : sur ce fond sombre, un blanc a
; leur alpha. Leur halo de 8 px autour d'un seul pixel est imperceptible. Alpha
; arrondi au 1/16 : une brosse par palier, tenue en table (issue #1298).
; Rectangles envoyes par lots : un GdipFillRectanglesI par palier au lieu d'un
; remplissage par feuille (~165 points par recomposition, 30 fois par seconde,
; ~5 us de DllCall chacun contre ~2 us pour deux DllStructSetData). Les
; paliers se dessinent dans l'ordre croissant :
; la ou deux points se recouvrent, le melange peut differer de +-1/255 de
; l'ordre des feuilles (AmbLeaves_BucketLevels).
Func OffClassAmbience_DrawLeaves($hGraphics, $iOffset)
    Local $iCount = $g_iAmbLeafCount
    If $iCount = 0 Then Return
    If $g_ahAmbLeafBrushes[$AMB_LEAF_ALPHA_STEPS] = 0 Then OffClassAmbience_EnsureLeafBrushes()
    If $iCount > $g_iAmbLeafRectsCap Then
        ; Un GpRect (x, y, largeur, hauteur : 4 entiers de 32 bits) par feuille
        ; possible, ecrit en deux entiers de 64 bits (x | y, largeur | hauteur) :
        ; deux DllStructSetData par feuille au lieu de quatre.
        $g_iAmbLeafRectsCap = AmbLeaves_Capacity()
        $g_tAmbLeafRects = DllStructCreate("int64[" & 2 * $g_iAmbLeafRectsCap & "]")
    EndIf
    Local $aiLevel[0], $aiStart[0]
    AmbLeaves_BucketLevels($aiLevel, $aiStart)
    If $aiStart[$AMB_LEAF_ALPHA_STEPS + 1] = 0 Then Return
    Local $aiNext = $aiStart
    Local $iScale = $WORLD_RENDER_SCALE
    Local $tRects = $g_tAmbLeafRects
    For $i = 0 To $iCount - 1
        Local $iLevel = $aiLevel[$i]
        If $iLevel = 0 Then ContinueLoop
        Local $iCell = 2 * $aiNext[$iLevel] + 1
        $aiNext[$iLevel] += 1
        ; AmbLeaves_PackPair en ligne (un appel de fonction par feuille
        ; mangeait le gain des lots).
        Local $iX = Int($g_afAmbLeafX[$i] * $iScale) + $iOffset
        If $iX < 0 Then $iX += $AMB_LEAF_PACK_HIGH
        DllStructSetData($tRects, 1, (Int($g_afAmbLeafY[$i] * $iScale) + $iOffset) * $AMB_LEAF_PACK_HIGH + $iX, $iCell)
        DllStructSetData($tRects, 1, $g_afAmbLeafSize[$i] * $iScale * $AMB_LEAF_PACK_SQUARE, $iCell + 1)
    Next
    Local $pRects = DllStructGetPtr($tRects)
    For $iLevel = 1 To $AMB_LEAF_ALPHA_STEPS
        Local $iN = $aiStart[$iLevel + 1] - $aiStart[$iLevel]
        If $iN = 0 Then ContinueLoop
        DllCall($__g_hGDIPDll, "int", "GdipFillRectanglesI", "handle", $hGraphics, "handle", $g_ahAmbLeafBrushes[$iLevel], _
                "ptr", $pRects + 16 * $aiStart[$iLevel], "int", $iN)
    Next
EndFunc

; Brosses blanches des paliers 1..16 (le palier 0 ne dessine rien).
Func OffClassAmbience_EnsureLeafBrushes()
    For $iLevel = 1 To $AMB_LEAF_ALPHA_STEPS
        If $g_ahAmbLeafBrushes[$iLevel] = 0 Then
            $g_ahAmbLeafBrushes[$iLevel] = _GDIPlus_BrushCreateSolid(BitOR(BitShift(AmbLeaves_LevelAlpha($iLevel), -24), 0xFFFFFF))
        EndIf
    Next
    Render_RegisterDisposer("OffClassAmbience_Dispose")
EndFunc

; fx.plasmaLightning() : 2 a 4 halos blancs autour d'un point tire au hasard.
Func OffClassAmbience_SpawnLightning()
    Local $fX = Random(0, OffClassAmbience_ViewWorldW())
    Local $fY = Random(0, OffClassAmbience_ViewWorldH())
    For $n = 1 To Random($CFG_PLASMA_COUNT_MIN, $CFG_PLASMA_COUNT_MAX, 1)
        Local $iRow = UBound($g_aAmbHalos)
        ReDim $g_aAmbHalos[$iRow + 1][9]
        $g_aAmbHalos[$iRow][0] = $fX + Random(-$CFG_PLASMA_SPREAD, $CFG_PLASMA_SPREAD)
        $g_aAmbHalos[$iRow][1] = $fY + Random(-$CFG_PLASMA_SPREAD, $CFG_PLASMA_SPREAD)
        $g_aAmbHalos[$iRow][2] = Random($CFG_PLASMA_W_MIN, $CFG_PLASMA_W_MAX)
        $g_aAmbHalos[$iRow][3] = Random($CFG_PLASMA_ALPHA_MIN, $CFG_PLASMA_ALPHA_MAX)
        $g_aAmbHalos[$iRow][4] = 0
        $g_aAmbHalos[$iRow][5] = Random($CFG_PLASMA_DA_MIN, $CFG_PLASMA_DA_MAX)
        $g_aAmbHalos[$iRow][6] = 0
        $g_aAmbHalos[$iRow][7] = Random(0, $CFG_PLASMA_DELAY_MAX)
        $g_aAmbHalos[$iRow][8] = Random($CFG_PLASMA_LIFE_MIN, $CFG_PLASMA_LIFE_MAX)
    Next
EndFunc

Func OffClassAmbience_StepHalos()
    Local $i = 0
    While $i < UBound($g_aAmbHalos)
        If $g_aAmbHalos[$i][7] > 0 Then
            $g_aAmbHalos[$i][7] -= 1
            $i += 1
            ContinueLoop
        EndIf
        $g_aAmbHalos[$i][6] += $CFG_PLASMA_GY
        $g_aAmbHalos[$i][1] += $g_aAmbHalos[$i][6]
        $g_aAmbHalos[$i][8] -= 1
        If $g_aAmbHalos[$i][8] > 0 Then
            $g_aAmbHalos[$i][4] += $g_aAmbHalos[$i][5]
            If $g_aAmbHalos[$i][4] > 1 Then $g_aAmbHalos[$i][4] = 1
        Else
            $g_aAmbHalos[$i][4] -= 0.1
        EndIf
        If $g_aAmbHalos[$i][4] <= 0 And $g_aAmbHalos[$i][8] <= 0 Then
            OffClassAmbience_RemoveRow($g_aAmbHalos, $i, 9)
        Else
            $i += 1
        EndIf
    WEnd
EndFunc

; Degrade radial blanc pose en OVERLAY : b x (1 + a). Le sprite est teinte de
; 2b (AmbienceRules_HaloTint) a l'alpha a, en melange normal : un halo blanc
; delavait le fond en tache blanche (issue #1262).
Func OffClassAmbience_DrawHalos($hGraphics, $iOffset)
    If UBound($g_aAmbHalos) = 0 Then Return
    Local $hSprite = OffClassAmbience_GetHaloSprite()
    If $hSprite = 0 Then Return
    Local $iTop = 0, $iBottom = 0
    AmbienceRules_PlasmaColors($g_iAmbScene, $iTop, $iBottom)
    Local $fViewH = OffClassAmbience_ViewWorldH()
    For $i = 0 To UBound($g_aAmbHalos) - 1
        If $g_aAmbHalos[$i][7] > 0 Then ContinueLoop
        Local $fA = $g_aAmbHalos[$i][4] * $g_aAmbHalos[$i][3]
        If $fA <= 0.01 Then ContinueLoop
        Local $fD = $g_aAmbHalos[$i][2] * $WORLD_RENDER_SCALE
        Local $hAttr = OffClassAmbience_ApplyHaloAttributes(AmbienceRules_HaloTint($iTop, $iBottom, $g_aAmbHalos[$i][1] / $fViewH), $fA)
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hSprite, 0, 0, 64, 64, _
                $g_aAmbHalos[$i][0] * $WORLD_RENDER_SCALE - $fD / 2 + $iOffset, $g_aAmbHalos[$i][1] * $WORLD_RENDER_SCALE - $fD / 2 + $iOffset, $fD, $fD, $hAttr)
    Next
EndFunc

; Attributs partages du halo : teinte multiplicative du sprite blanc et alpha.
; Handle partage, matrice re-ecrite a chaque appel (quelques halos, 4 % des
; images de la salle des profs).
Func OffClassAmbience_ApplyHaloAttributes($iRgb, $fAlpha)
    If $g_hAmbHaloAttributes = 0 Then
        $g_hAmbHaloAttributes = _GDIPlus_ImageAttributesCreate()
        If $g_hAmbHaloAttributes = 0 Then Return 0
        Render_RegisterDisposer("OffClassAmbience_Dispose")
    EndIf
    If $fAlpha > 1 Then $fAlpha = 1
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    DllStructSetData($tMatrix, "m", BitAND(BitShift($iRgb, 16), 0xFF) / 255, 1)
    DllStructSetData($tMatrix, "m", BitAND(BitShift($iRgb, 8), 0xFF) / 255, 7)
    DllStructSetData($tMatrix, "m", BitAND($iRgb, 0xFF) / 255, 13)
    DllStructSetData($tMatrix, "m", $fAlpha, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($g_hAmbHaloAttributes, 0, True, $tMatrix)
    Return $g_hAmbHaloAttributes
EndFunc

Func OffClassAmbience_GetHaloSprite()
    If $g_hAmbHaloSprite <> 0 Then Return $g_hAmbHaloSprite
    Local $hBmp = _GDIPlus_BitmapCreateFromScan0(64, 64)
    If $hBmp = 0 Then Return 0
    Local $tLock = _GDIPlus_BitmapLockBits($hBmp, 0, 0, 64, 64, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    Local $tPx = DllStructCreate("int[4096]", DllStructGetData($tLock, "Scan0"))
    For $y = 0 To 63
        For $x = 0 To 63
            Local $fD = Sqrt(($x + 0.5 - 32) ^ 2 + ($y + 0.5 - 32) ^ 2) / 32
            Local $fA = 1 - $fD
            If $fA < 0 Then $fA = 0
            DllStructSetData($tPx, 1, BitOR(BitShift(Int($fA * 255), -24), 0xFFFFFF), $y * 64 + $x + 1)
        Next
    Next
    _GDIPlus_BitmapUnlockBits($hBmp, $tLock)
    $g_hAmbHaloSprite = $hBmp
    Render_RegisterDisposer("OffClassAmbience_Dispose")
    Return $g_hAmbHaloSprite
EndFunc

Func OffClassAmbience_RemoveRow(ByRef $a, $iRow, $iCols)
    Local $iCount = UBound($a)
    For $r = $iRow + 1 To $iCount - 1
        For $c = 0 To $iCols - 1
            $a[$r - 1][$c] = $a[$r][$c]
        Next
    Next
    ReDim $a[$iCount - 1][$iCols]
EndFunc

;--- Arret maladie a la maison --------------------------------------------------

; L'image ondule : la vue est recopiee, puis chaque niveau de bandes de colonnes
; est repose decale d'une fraction de pixel. L'interpolation bilineaire rend le
; mouvement continu (un decalage arrondi au pixel sautait d'un cran a l'autre,
; issue #1179). Juste apres le rendu de la scene, sous l'interface et le HUD.
Func OffClassAmbience_ApplyWave($hGraphics)
    If $hGraphics = 0 Or $g_iAmbScene <> $AMB_SCENE_HOME_SICK Then Return
    If $g_tEngine[$ENGINE_LAST_FPS] > 0 And $g_tEngine[$ENGINE_LAST_FPS] < $AMB_WAVE_MIN_FPS Then Return
    Local $hView = $g_tEngine[$ENGINE_GAME_VIEW_BITMAP]
    If $hView = 0 Then Return
    ; Image continue (et non l'entier de la simulation) : la vague ne cadence pas
    ; a 30 Hz.
    Local $fFrame = $g_fAmbClockMs / $AMB_SIM_STEP_MS
    If Abs(AmbienceRules_WaveShift($AMB_WAVE_LEVELS, $fFrame, $WORLD_RENDER_SCALE)) < 0.05 Then Return
    If Not OffClassAmbience_EnsureWaveSurfaces() Then Return

    _GDIPlus_GraphicsSetCompositingMode($g_hAmbWaveCopyGfx, 1)
    _GDIPlus_GraphicsDrawImageRect($g_hAmbWaveCopyGfx, $hView, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
    Local $iState = _GDIPlus_GraphicsSave($hGraphics)
    _GDIPlus_GraphicsSetInterpolationMode($hGraphics, 3) ; bilineaire
    _GDIPlus_GraphicsSetPixelOffsetMode($hGraphics, 4) ; demi-pixel
    For $iLevel = -$AMB_WAVE_LEVELS To $AMB_WAVE_LEVELS
        If $iLevel = 0 Then ContinueLoop
        Local $hRegion = $g_ahAmbWaveRegions[$iLevel + $AMB_WAVE_LEVELS]
        If $hRegion = 0 Then ContinueLoop
        _GDIPlus_GraphicsSetClipRegion($hGraphics, $hRegion)
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hAmbWaveCopy, 0, _
                AmbienceRules_WaveShift($iLevel, $fFrame, $WORLD_RENDER_SCALE), $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
    Next
    _GDIPlus_GraphicsRestore($hGraphics, $iState)
EndFunc

; Bandes de $AMB_WAVE_BAND pixels logiques, rangees par niveau selon la
; sinusoide (AmbienceRules_WaveLevel, prise au milieu de la bande).
Func OffClassAmbience_EnsureWaveSurfaces()
    If $g_hAmbWaveCopy <> 0 Then Return True
    $g_hAmbWaveCopy = _GDIPlus_BitmapCreateFromScan0($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
    If $g_hAmbWaveCopy = 0 Then Return False
    $g_hAmbWaveCopyGfx = _GDIPlus_ImageGetGraphicsContext($g_hAmbWaveCopy)
    For $i = 0 To UBound($g_ahAmbWaveRegions) - 1
        $g_ahAmbWaveRegions[$i] = 0
        If $i <> $AMB_WAVE_LEVELS Then $g_ahAmbWaveRegions[$i] = _GDIPlus_RegionCreateFromRect(0, 0, 0, 0)
    Next
    For $x = 0 To $GAME_VIEW_WIDTH - 1 Step $AMB_WAVE_BAND
        Local $iLevel = AmbienceRules_WaveLevel($x + $AMB_WAVE_BAND / 2)
        If $iLevel = 0 Then ContinueLoop
        _GDIPlus_RegionCombineRect($g_ahAmbWaveRegions[$iLevel + $AMB_WAVE_LEVELS], $x, 0, $AMB_WAVE_BAND, $GAME_VIEW_HEIGHT, 2)
    Next
    Render_RegisterDisposer("OffClassAmbience_Dispose")
    Return True
EndFunc

; Teacher.update en arret maladie, hors interface verrouillee : James gemit et
; fait des bulles.
Func OffClassAmbience_UpdateSick($fDt)
    If HomeMedic_IsLockingActions() Or TeacherCutscene_IsActive() Or Game_IsMusicBlocked() Then Return
    If $g_fAmbAgonyLeftMs < 0 Then $g_fAmbAgonyLeftMs = Random($AMB_AGONY_MIN_MS, $AMB_AGONY_MAX_MS)
    If $g_fAmbBubblesLeftMs < 0 Then $g_fAmbBubblesLeftMs = Random($AMB_BUBBLES_MIN_MS, $AMB_BUBBLES_MAX_MS)
    $g_fAmbAgonyLeftMs -= $fDt
    If $g_fAmbAgonyLeftMs <= 0 Then
        $g_fAmbAgonyLeftMs = Random($AMB_AGONY_MIN_MS, $AMB_AGONY_MAX_MS)
        Local $sLine = L10n_Random("m_agony")
        If $sLine <> "" Then TeacherCutscene_ShowSayBubble($sLine, TeacherCutscene_SayDurationMs($sLine))
    EndIf
    $g_fAmbBubblesLeftMs -= $fDt
    If $g_fAmbBubblesLeftMs <= 0 Then
        $g_fAmbBubblesLeftMs = Random($AMB_BUBBLES_MIN_MS, $AMB_BUBBLES_MAX_MS)
        If $g_bGfxReady And Not Anim_IsMuted() Then
            ; fx.bubbles(this, 6, 0.6), a la tete de James alite.
            Local $iX = 0, $iY = 0
            Teacher_GetHeadAnchorWorldPoint($iX, $iY)
            Fx_Bubbles(Gfx_WorldToLayerX($iX), Gfx_WorldToLayerY($iY), 6, 0.6)
        EndIf
    EndIf
EndFunc

; Nom de delire d'un objet de la chambre (tg.m_deliriumNameReplacement, tire une
; fois par objet a l'arrivee).
Func OffClassAmbience_DeliriumName($iDecorIndex)
    If $iDecorIndex < 0 Then Return ""
    If UBound($g_asAmbDeliriumNames) <= $iDecorIndex Then
        Local $iOld = UBound($g_asAmbDeliriumNames)
        ReDim $g_asAmbDeliriumNames[$iDecorIndex + 1]
        For $i = $iOld To $iDecorIndex
            $g_asAmbDeliriumNames[$i] = ""
        Next
    EndIf
    If $g_asAmbDeliriumNames[$iDecorIndex] = "" Then $g_asAmbDeliriumNames[$iDecorIndex] = L10n_Random("m_deliriumNameReplacement")
    Return $g_asAmbDeliriumNames[$iDecorIndex]
EndFunc

; Nom de l'objet survole : son nom de delire en arret maladie.
Func OffClassAmbience_DrawHomeDecorNameTip($hGraphics, $sKey)
    If $sKey = "" Then Return
    If HomeMedic_IsSickAtHome() And $g_iHomeHoverKind = $HOME_HIT_DECOR And $g_iHomeHoverDecorIndex >= 0 Then
        Render_DrawDecorNameTipText($hGraphics, OffClassAmbience_DeliriumName($g_iHomeHoverDecorIndex))
        Return
    EndIf
    Render_DrawDecorNameTip($hGraphics, $sKey)
EndFunc

; Clic sur un objet en arret maladie : bip, replique de delire sans se tourner,
; et la prochaine agonie dans 8 s.
Func OffClassAmbience_SickDecorSay()
    If TeacherCutscene_IsActive() Then Return False
    Local $sLine = L10n_Random("m_deliriumDescReplacement")
    If $sLine = "" Then Return False
    Sound_PlaySfxEx("assets/sounds/sfx/96__SFX_bip01.wav", 0.5)
    TeacherCutscene_ShowSayBubble($sLine, TeacherCutscene_SayDurationMs($sLine))
    $g_fAmbAgonyLeftMs = $AMB_AGONY_AFTER_CLICK_MS
    Return True
EndFunc

;--- Liberation ------------------------------------------------------------------

Func OffClassAmbience_DisposePlasma()
    If $g_hAmbLowGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hAmbLowGfx)
    If $g_hAmbFullGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hAmbFullGfx)
    If $g_hAmbLow <> 0 Then _GDIPlus_BitmapDispose($g_hAmbLow)
    If $g_hAmbFull <> 0 Then _GDIPlus_BitmapDispose($g_hAmbFull)
    $g_hAmbLowGfx = 0
    $g_hAmbFullGfx = 0
    $g_hAmbLow = 0
    $g_hAmbFull = 0
EndFunc

Func OffClassAmbience_Dispose()
    OffClassAmbience_DisposePlasma()
    For $i = 0 To $AMB_PLASMA_OCTAVES - 1
        If $g_ahAmbVeilBrushes[$i] <> 0 Then _GDIPlus_BrushDispose($g_ahAmbVeilBrushes[$i])
        If $g_ahAmbVeilTiles[$i] <> 0 Then _GDIPlus_BitmapDispose($g_ahAmbVeilTiles[$i])
        $g_ahAmbVeilBrushes[$i] = 0
        $g_ahAmbVeilTiles[$i] = 0
    Next
    $g_bAmbTilesReady = False
    For $i = 0 To UBound($g_ahAmbFloatSprites) - 1
        If $g_ahAmbFloatSprites[$i] <> 0 Then _GDIPlus_ImageDispose($g_ahAmbFloatSprites[$i])
        $g_ahAmbFloatSprites[$i] = 0
    Next
    $g_bAmbFloatSpritesLoaded = False
    If $g_hAmbHaloSprite <> 0 Then _GDIPlus_BitmapDispose($g_hAmbHaloSprite)
    $g_hAmbHaloSprite = 0
    If $g_hAmbHaloAttributes <> 0 Then _GDIPlus_ImageAttributesDispose($g_hAmbHaloAttributes)
    $g_hAmbHaloAttributes = 0
    For $i = 0 To UBound($g_ahAmbLeafBrushes) - 1
        If $g_ahAmbLeafBrushes[$i] <> 0 Then _GDIPlus_BrushDispose($g_ahAmbLeafBrushes[$i])
        $g_ahAmbLeafBrushes[$i] = 0
    Next
    If $g_hAmbWaveCopyGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hAmbWaveCopyGfx)
    If $g_hAmbWaveCopy <> 0 Then _GDIPlus_BitmapDispose($g_hAmbWaveCopy)
    For $i = 0 To UBound($g_ahAmbWaveRegions) - 1
        If $g_ahAmbWaveRegions[$i] <> 0 Then _GDIPlus_RegionDispose($g_ahAmbWaveRegions[$i])
        $g_ahAmbWaveRegions[$i] = 0
    Next
    $g_hAmbWaveCopyGfx = 0
    $g_hAmbWaveCopy = 0
EndFunc
