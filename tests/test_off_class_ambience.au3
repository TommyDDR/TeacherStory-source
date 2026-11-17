#include-once
#include "..\src\OffClassAmbienceRules.au3"
#include "_assert.au3"

; Ambiance hors classe de l'original (issue #1177) : scenes, couleurs du plasma,
; octaves du bruit, voiles sombre et clair, vague de l'arret maladie.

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
    _eq(Round($fSum, 6), 1, "poids des octaves normalises")
    _ok(AmbienceRules_OctaveWeight(0) > AmbienceRules_OctaveWeight(1) And AmbienceRules_OctaveWeight(1) > AmbienceRules_OctaveWeight(2), _
            "chaque octave pese moitie moins que la precedente")
    _eq(Round(AmbienceRules_OctaveShift(0, 1000, False), 3), -2.7, "1re octave : 0.1 x 0.9 px par image, a l'oppose")
    _eq(Round(AmbienceRules_OctaveShift(1, 1000, True), 3), 4.05, "2e octave : -0.15 x 0.9 px par image en y")
    _eq(Abs(AmbienceRules_OctaveShift(2, 5000, False)), 0, "3e octave : immobile")

    ; b x (0.5 + n) : voile sombre sous 0.5, clair au-dessus.
    _eq(AmbienceRules_DarkAlpha(0.6, 1), 0, "pas de voile sombre au-dessus de 0.5")
    _eq(AmbienceRules_DarkAlpha(0, 1), 0.5, "noir a 0.5 : le fond divise par deux")
    _eq(AmbienceRules_LightAlpha(0.4, 1), 0, "pas de voile clair sous 0.5")
    _eq(Round(AmbienceRules_LightAlpha(1, 1), 3), 0.15, "blanc a 0.15 : le fond sombre x 1.5")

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
