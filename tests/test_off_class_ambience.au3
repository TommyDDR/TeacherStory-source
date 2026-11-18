#include-once
#include "..\src\OffClassAmbienceRules.au3"
#include "_assert.au3"

; Ambiance hors classe de l'original (issue #1177) : scenes, couleurs du plasma,
; octaves du bruit, voiles noirs (#1262), vague de l'arret maladie.

Func Test_OffClassAmbience()
    _Test_Section("Ambiance hors classe (#1177)")

    ; --- Scenes et couleurs ----------------------------------------------------
    _eq(AmbienceRules_Scene(True, False, False), $AMB_SCENE_HOME, "maison : plasma violet")
    _eq(AmbienceRules_Scene(True, True, False), $AMB_SCENE_HOME_SICK, "maison en arret maladie : plasma vert")
    _eq(AmbienceRules_Scene(False, False, True), $AMB_SCENE_STAFF_ROOM, "salle des profs : plasma bleu")
    _eq(AmbienceRules_Scene(False, False, False), $AMB_SCENE_NONE, "classe : pas de plasma")
    Local $iTop = 0, $iBottom = 0
    AmbienceRules_PlasmaColors($AMB_SCENE_HOME_SICK, $iTop, $iBottom)
    _eq(Hex($iTop, 6) & Hex($iBottom, 6), "283216445B39", "arret maladie : setPlasma(0x283216, 0x445B39)")
    AmbienceRules_PlasmaColors($AMB_SCENE_STAFF_ROOM, $iTop, $iBottom)
    _eq(Hex($iTop, 6) & Hex($iBottom, 6), "2E284F3E4695", "salle des profs : setPlasma(0x2E284F, 0x3E4695)")
    AmbienceRules_PlasmaColors($AMB_SCENE_HOME, $iTop, $iBottom)
    _eq(Hex($iTop, 6) & Hex($iBottom, 6), "793555201C37", "maison : setPlasma(0x793555, 0x201C37)")

    ; --- Bruit fractal -----------------------------------------------------------
    Local $fSum = 0
    For $i = 0 To $AMB_PLASMA_OCTAVES - 1
        $fSum += AmbienceRules_OctaveWeight($i)
    Next
    _eq(Round($fSum, 6), 1.75, "poids des octaves de Flash : 1 + 1/2 + 1/4, non normalises")
    _ok(AmbienceRules_OctaveWeight(0) > AmbienceRules_OctaveWeight(1) And AmbienceRules_OctaveWeight(1) > AmbienceRules_OctaveWeight(2), _
            "chaque octave pese moitie moins que la precedente")
    _eq(Round(AmbienceRules_OctaveShift(0, 1000, False), 3), -2.7, "1re octave : 0.1 x 0.9 px par image, a l'oppose")
    _eq(Round(AmbienceRules_OctaveShift(1, 1000, True), 3), 4.05, "2e octave : -0.15 x 0.9 px par image en y")
    _eq(Abs(AmbienceRules_OctaveShift(2, 5000, False)), 0, "3e octave : immobile")

    ; Bruit de gradient (issue #1262) : nul aux noeuds, periodique, contraste
    ; d'un Perlin (et non d'un bruit de valeur qui touche souvent 0 et 1).
    Local $iL = 4
    Local $aGx[$iL][$iL], $aGy[$iL][$iL]
    SRandom(1262)
    For $y = 0 To $iL - 1
        For $x = 0 To $iL - 1
            Local $fAng = Random() * 2 * 3.14159265
            $aGx[$x][$y] = Cos($fAng)
            $aGy[$x][$y] = Sin($fAng)
        Next
    Next
    _eq(AmbienceRules_GradientNoise($aGx, $aGy, $iL, 2, 1), 0, "bruit nul sur un noeud du reseau")
    _eq(Round(AmbienceRules_GradientNoise($aGx, $aGy, $iL, 0.3, 1.7), 9), Round(AmbienceRules_GradientNoise($aGx, $aGy, $iL, 4.3, -2.3), 9), _
            "bruit periodique : la tuile se raccorde")
    Local $fMaxAbs = 0, $fSq = 0, $iN = 0
    For $y = 0 To 63
        For $x = 0 To 63
            Local $fP = AmbienceRules_GradientNoise($aGx, $aGy, $iL, $x / 16, $y / 16)
            If Abs($fP) > $fMaxAbs Then $fMaxAbs = Abs($fP)
            $fSq += $fP * $fP
            $iN += 1
        Next
    Next
    _ok($fMaxAbs <= 0.75, "bruit de gradient borne a ~0.7")
    _ok(Sqrt($fSq / $iN) < 0.35, "ecart type d'un Perlin, pas d'un bruit de valeur")

    ; b x produit(1 + d) par voiles noirs sur un degrade eclairci de 1 + dmax.
    _eq(AmbienceRules_OctaveDelta(0.5, 1), 0, "gris : aucun ecart")
    _eq(AmbienceRules_OctaveDelta(0.7, 0.5), 0.1, "ecart pondere par l'octave")
    _eq(AmbienceRules_VeilAlpha(0.2, 0.2), 0, "ecart maximal : aucun voile, le degrade eclairci reste")
    _eq(Round(AmbienceRules_VeilAlpha(0, 0.25), 6), 0.2, "gris : le voile ramene le degrade eclairci a b")
    _eq(Round((1 + 0.25) * (1 - AmbienceRules_VeilAlpha(-0.1, 0.25)), 6), 0.9, "ecart negatif : b x 0.9")
    _eq(Hex(AmbienceRules_ScaleColor(0x201C37, 2), 6), "40386E", "degrade eclairci canal par canal : teinte gardee")
    _eq(Hex(AmbienceRules_ScaleColor(0x793555, 2.4), 6), "FF7FCC", "canal borne a 255")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\OffClassAmbience.au3"), "0xFFFFFF : 0x000000", 1) = 0, _
            "plus de voile blanc qui delave la teinte")

    ; Eclair diffus en OVERLAY : teinte 2b du degrade a la hauteur du halo.
    _eq(Hex(AmbienceRules_HaloTint(0x2E284F, 0x3E4695, 0), 6), "5C509E", "halo en haut : 2 x la couleur du haut")
    _eq(Hex(AmbienceRules_HaloTint(0x2E284F, 0x3E4695, 1), 6), "7C8CFF", "halo en bas : 2 x la couleur du bas, bornee")
    _eq(Hex(AmbienceRules_HaloTint(0x2E284F, 0x3E4695, 0.5), 6), "6C6EE4", "halo a mi-hauteur : couleur interpolee")
    _eq(AmbienceRules_HaloTint(0x2E284F, 0x3E4695, 2), AmbienceRules_HaloTint(0x2E284F, 0x3E4695, 1), "hauteur bornee sous la vue")

    ; --- Vague de l'arret maladie -----------------------------------------------
    _eq(AmbienceRules_WaveShift(0, 0, 2), 0, "colonne neutre : immobile")
    _eq(AmbienceRules_WaveShift($AMB_WAVE_LEVELS, 0, 2), 1.5, "niveau extreme : 0.75 px buffer = 1.5 px logiques, sans arrondi")
    _eq(AmbienceRules_WaveShift(-$AMB_WAVE_LEVELS, 0, 2), -1.5, "niveau oppose : l'autre sens")
    _eq(Round(AmbienceRules_WaveShift(1, 0, 2), 3), 0.5, "niveau intermediaire : une fraction")
    _eq(Round(AmbienceRules_WaveShift($AMB_WAVE_LEVELS, 3.14159265 / (2 * $AMB_WAVE_FREQ), 2), 3), 0, "cos nul : plus de decalage")
    _eq(AmbienceRules_WaveLevel(0), 0, "colonne 0 : neutre")
    _eq(AmbienceRules_WaveLevel($AMB_WAVE_PERIOD / 4), $AMB_WAVE_LEVELS, "quart de periode : niveau max")
    _eq(AmbienceRules_WaveLevel(3 * $AMB_WAVE_PERIOD / 4), -$AMB_WAVE_LEVELS, "trois quarts : niveau min")

    ; --- Blit du fond (issue #1189), lecture statique ----------------------------
    ; Le fond plasma est pose en COPIE (SourceCopy) : c'est juste parce qu'il est
    ; opaque de bord a bord -- l'agrandissement du plasma, lui-meme une copie d'un
    ; degrade opaque, le recouvre en entier avant les particules. Et c'est rapide
    ; parce que ses surfaces sont en PARGB. Si l'un des deux tombe, la frame
    ; precedente transparait ou le blit redevient lent, sans rien pour le signaler.
    Local $sAmbience = FileRead(@ScriptDir & "\..\src\OffClassAmbience.au3")
    _ok($sAmbience <> "", "OffClassAmbience.au3 est lisible")
    Local $sDraw = _Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_DrawPlasma")
    Local $iCopy = StringInStr($sDraw, "_GDIPlus_GraphicsSetCompositingMode($hGraphics, 1)", 1)
    Local $iBlit = StringInStr($sDraw, "_GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hAmbFull,", 1)
    Local $iOver = StringInStr($sDraw, "_GDIPlus_GraphicsSetCompositingMode($hGraphics, 0)", 1)
    _ok($iCopy > 0 And $iBlit > $iCopy And $iOver > $iBlit, "le fond est blitte en copie, puis le melange normal est retabli")
    Local $sSurfaces = _Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_EnsurePlasmaSurfaces")
    _ok(StringInStr($sSurfaces, "$g_hAmbLow = _GDIPlus_BitmapCreateFromScan0($g_iAmbLowW, $g_iAmbLowH, $GDIP_PXF32PARGB)", 1) > 0 And _
            StringInStr($sSurfaces, "$g_hAmbFull = _GDIPlus_BitmapCreateFromScan0($g_iAmbFullW, $g_iAmbFullH, $GDIP_PXF32PARGB)", 1) > 0, _
            "les surfaces du plasma sont en PARGB")
    Local $sCompose = _Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_ComposeFull")
    $iCopy = StringInStr($sCompose, "_GDIPlus_GraphicsSetCompositingMode($g_hAmbFullGfx, 1)", 1)
    _ok($iCopy > 0 And StringInStr($sCompose, "_GDIPlus_GraphicsDrawImageRectRect($g_hAmbFullGfx, $g_hAmbLow,", 1) > $iCopy, _
            "le plasma agrandi recouvre tout le fond avant les particules")
    _ok(StringInStr(_Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_RenderPlasma"), "BitOR(0xFF000000, $iTop), BitOR(0xFF000000, $iBottom)", 1) > 0, _
            "le degrade du plasma est opaque")
EndFunc

; Corps d'une fonction, de sa signature a son EndFunc.
Func _Test_AmbienceFuncBody($sSource, $sFunc)
    Local $iStart = StringInStr($sSource, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSource, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSource, $iStart, $iEnd - $iStart)
EndFunc
