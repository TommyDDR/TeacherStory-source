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

    _Test_AmbienceLeaves($sAmbience)
EndFunc

; Feuilles en tableaux a capacite fixe (issue #1298) : le nouveau pas, compare a
; l'ancien (tableau a deux dimensions, recopie ci-dessous) sur la meme graine.
Func _Test_AmbienceLeaves($sAmbience)
    _Test_Section("Feuilles de la salle des profs (#1298)")
    Local Const $fFriction = 0.94

    ; Meme suite de naissances des deux cotes, a la cadence du jeu (1 a 3 toutes
    ; les deux images, 20 d'un coup sous 10), sur 600 pas.
    AmbLeaves_Reset()
    Local $aOld[0][12]
    SRandom(1298)
    Local $bSame = True, $iMaxCount = 0, $iFirstDiff = -1
    For $iFrame = 1 To 600
        If Mod($iFrame, 2) = 0 Then
            Local $bStart = (AmbLeaves_Count() < 10)
            Local $iN = ($bStart ? 20 : Random(1, 3, 1))
            For $n = 1 To $iN
                Local $fX = Random(-20, 340), $fY = Random(-20, 195), $fFill = Random(0.4, 1)
                Local $fGx = Random(0.03, 0.12) * 0.9, $fGy = Random(0.01, 0.06) * 0.9
                Local $fDelay = ($bStart ? 0 : Random(0, 16)), $fLife = Random(96, 200)
                AmbLeaves_Push($fX, $fY, $fGx, $fGy, $fFill, ($bStart ? 1 : 0), ($bStart ? 0 : 0.01), $fDelay, $fLife, 1)
                Local $iRow = UBound($aOld)
                ReDim $aOld[$iRow + 1][12]
                $aOld[$iRow][0] = $fX
                $aOld[$iRow][1] = $fY
                $aOld[$iRow][2] = 0
                $aOld[$iRow][3] = 0
                $aOld[$iRow][4] = $fGx
                $aOld[$iRow][5] = $fGy
                $aOld[$iRow][6] = $fFill
                $aOld[$iRow][7] = ($bStart ? 1 : 0)
                $aOld[$iRow][8] = ($bStart ? 0 : 0.01)
                $aOld[$iRow][9] = $fDelay
                $aOld[$iRow][10] = $fLife
                $aOld[$iRow][11] = 1
            Next
        EndIf
        _Test_AmbienceOldStepLeaves($aOld, $fFriction)
        AmbLeaves_Step($fFriction)
        If AmbLeaves_Count() > $iMaxCount Then $iMaxCount = AmbLeaves_Count()
        If $bSame And Not _Test_AmbienceLeavesEqual($aOld) Then
            $bSame = False
            $iFirstDiff = $iFrame
        EndIf
    Next
    _ok($bSame, "600 pas : memes feuilles, dans le meme ordre, au bit pres, que l'ancien tableau" & ($bSame ? "" : " (ecart au pas " & $iFirstDiff & ")"))
    _ok($iMaxCount > 150 And AmbLeaves_Capacity() = $AMB_LEAVES_INITIAL_CAP,"regime etabli atteint (" & $iMaxCount & " feuilles) sans agrandir la capacite")

    ; Tassement : les mortes sortent, l'ordre des survivantes est garde.
    AmbLeaves_Reset()
    For $i = 1 To 5
        ; Vie 1 et alpha 0.05 : la feuille 2 et la feuille 4 meurent au 1er pas.
        Local $fLife2 = ((Mod($i, 2) = 0) ? 1 : 50)
        AmbLeaves_Push($i, 0, 0, 0, 1, ((Mod($i, 2) = 0) ? 0.05 : 1), 0, 0, $fLife2, 1)
    Next
    AmbLeaves_Step($fFriction)
    _eq(AmbLeaves_Count(), 3, "deux feuilles en fin de fondu meurent au meme pas")
    _eq($g_afAmbLeafX[0] & "," & $g_afAmbLeafX[1] & "," & $g_afAmbLeafX[2], "1,3,5", "les survivantes gardent leur ordre de dessin")

    ; Une feuille en attente ne bouge pas et ne meurt pas.
    AmbLeaves_Reset()
    AmbLeaves_Push(10, 10, 1, 1, 1, 0, 0.01, 2, 0, 1)
    AmbLeaves_Step($fFriction)
    _ok(AmbLeaves_Count() = 1 And $g_afAmbLeafX[0] = 10 And $g_afAmbLeafDelay[0] = 1, "feuille en attente : decompte son delai, sans bouger")
    _eq(AmbLeaves_AlphaLevel(0), 0, "feuille en attente : pas dessinee")

    ; Capacite atteinte : elle double, rien n'est perdu.
    AmbLeaves_Reset()
    Local $iCap = AmbLeaves_Capacity()
    For $i = 0 To $iCap
        AmbLeaves_Push($i, 0, 0, 0, 1, 1, 0, 0, 50, 1)
    Next
    _ok(AmbLeaves_Count() = $iCap + 1 And AmbLeaves_Capacity() = 2 * $iCap And $g_afAmbLeafX[$iCap] = $iCap, "capacite depassee : elle double, la derniere feuille est gardee")
    AmbLeaves_Reset()
    _eq(AmbLeaves_Count(), 0, "changement de scene : plus aucune feuille")

    ; Paliers d'alpha : le meme arrondi que l'ancien dessin.
    Local $bLevels = True
    For $k = 0 To 1000
        Local $fA = $k / 1000
        AmbLeaves_Reset()
        AmbLeaves_Push(0, 0, 0, 0, 1, $fA, 0, 0, 50, 1)
        Local $iOld = -1
        If $fA > 0.02 Then
            $iOld = Int(Round($fA * 16) * 255 / 16)
            If $iOld > 255 Then $iOld = 255
        EndIf
        Local $iLevel = AmbLeaves_AlphaLevel(0)
        Local $iNew = ($iLevel = 0 ? -1 : AmbLeaves_LevelAlpha($iLevel))
        ; Palier nul : l'ancien dessin posait un remplissage d'alpha 0, sans effet.
        If $iOld = 0 Then $iOld = -1
        If $iNew <> $iOld Then $bLevels = False
    Next
    _ok($bLevels, "paliers d'alpha : memes valeurs que l'ancien arrondi au 1/16")
    _eq(AmbLeaves_LevelAlpha($AMB_LEAF_ALPHA_STEPS), 255, "palier max : blanc opaque")

    ; Rangement par palier pour le dessin par lots.
    AmbLeaves_Reset()
    ; Paliers attendus : 16, 0 (sous le seuil), 8, 16, 0 (en attente), 8, 4.
    AmbLeaves_Push(0, 0, 0, 0, 1, 1, 0, 0, 50, 1)
    AmbLeaves_Push(1, 0, 0, 0, 1, 0.01, 0, 0, 50, 1)
    AmbLeaves_Push(2, 0, 0, 0, 1, 0.5, 0, 0, 50, 1)
    AmbLeaves_Push(3, 0, 0, 0, 1, 1, 0, 0, 50, 1)
    AmbLeaves_Push(4, 0, 0, 0, 1, 1, 0, 5, 50, 1)
    AmbLeaves_Push(5, 0, 0, 0, 0.5, 1, 0, 0, 50, 1)
    AmbLeaves_Push(6, 0, 0, 0, 0.25, 1, 0, 0, 50, 1)
    Local $aiLv[0], $aiSt[0]
    AmbLeaves_BucketLevels($aiLv, $aiSt)
    _eq(_Test_AmbienceJoin($aiLv), "16,0,8,16,0,8,4", "palier de chaque feuille, 0 = pas dessinee")
    _eq(UBound($aiSt), $AMB_LEAF_ALPHA_STEPS + 2, "un debut par palier, plus la fin")
    _eq($aiSt[$AMB_LEAF_ALPHA_STEPS + 1], 5, "cinq rectangles a dessiner")
    _ok($aiSt[4] = 0 And $aiSt[5] = 1 And $aiSt[8] = 1 And $aiSt[9] = 3 And $aiSt[16] = 3 And $aiSt[17] = 5, _
            "lots dans l'ordre croissant des paliers : 1 au palier 4, 2 au palier 8, 2 au palier 16")
    ; Le palier en ligne de BucketLevels = AmbLeaves_AlphaLevel.
    AmbLeaves_Reset()
    SRandom(13298)
    For $i = 0 To 299
        AmbLeaves_Push(0, 0, 0, 0, Random(0.4, 1), Random(0, 1), 0, ((Random() < 0.2) ? Random(0, 16) : 0), 50, 1)
    Next
    AmbLeaves_BucketLevels($aiLv, $aiSt)
    Local $bInline = True
    For $i = 0 To 299
        If $aiLv[$i] <> AmbLeaves_AlphaLevel($i) Then $bInline = False
    Next
    _ok($bInline, "palier calcule en ligne : le meme que AmbLeaves_AlphaLevel")

    ; GpRect ecrit en deux entiers de 64 bits, relu en quatre entiers de 32 bits.
    Local $t64 = DllStructCreate("int64[2]")
    DllStructSetData($t64, 1, AmbLeaves_PackPair(-24, 377), 1)
    DllStructSetData($t64, 1, 2 * $AMB_LEAF_PACK_SQUARE, 2)
    Local $t32 = DllStructCreate("int[4]", DllStructGetPtr($t64))
    _eq(DllStructGetData($t32, 1, 1) & "," & DllStructGetData($t32, 1, 2) & "," & DllStructGetData($t32, 1, 3) & "," & DllStructGetData($t32, 1, 4), _
            "-24,377,2,2", "rectangle packe : x negatif, y, largeur, hauteur relus intacts")
    DllStructSetData($t64, 1, AmbLeaves_PackPair(700, -5), 1)
    _eq(DllStructGetData($t32, 1, 1) & "," & DllStructGetData($t32, 1, 2), "700,-5", "rectangle packe : y negatif")

    AmbLeaves_Reset()
    AmbLeaves_BucketLevels($aiLv, $aiSt)
    _ok(UBound($aiLv) = 0 And $aiSt[$AMB_LEAF_ALPHA_STEPS + 1] = 0, "aucune feuille : aucun lot")
    _ok(StringInStr(_Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_DrawLeaves"), "GdipFillRectanglesI", 1) > 0 And _
            StringInStr(_Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_DrawLeaves"), "GdipFillRectangle""", 1) = 0, _
            "feuilles : un remplissage par lot de palier, plus un par feuille")
    AmbLeaves_Reset()

    ; Lecture statique : plus de ReDim par naissance ni par mort.
    _ok(StringInStr(_Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_SpawnLeaves"), "ReDim", 1) = 0 And _
            StringInStr(_Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_SpawnSnow"), "ReDim", 1) = 0 And _
            StringInStr(_Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_StepLeaves"), "RemoveRow", 1) = 0, _
            "feuilles : ni ReDim a la naissance, ni decalage a la mort")
    _ok(StringInStr(_Test_AmbienceFuncBody($sAmbience, "OffClassAmbience_DrawLeaves"), "Render_GetSolidBrush", 1) = 0, _
            "feuilles : brosses des paliers en table, sans recherche par point")
EndFunc

Func _Test_AmbienceJoin(ByRef $a)
    Local $s = ""
    For $i = 0 To UBound($a) - 1
        $s &= ($i = 0 ? "" : ",") & $a[$i]
    Next
    Return $s
EndFunc

; L'ancien pas des feuilles (avant #1298), reference du test.
Func _Test_AmbienceOldStepLeaves(ByRef $a, $fFriction)
    Local $i = 0
    While $i < UBound($a)
        If $a[$i][9] > 0 Then
            $a[$i][9] -= 1
            $i += 1
            ContinueLoop
        EndIf
        $a[$i][2] = ($a[$i][2] + $a[$i][4]) * $fFriction
        $a[$i][3] = ($a[$i][3] + $a[$i][5]) * $fFriction
        $a[$i][0] += $a[$i][2]
        $a[$i][1] += $a[$i][3]
        $a[$i][10] -= 1
        If $a[$i][10] > 0 Then
            $a[$i][7] += $a[$i][8]
            If $a[$i][7] > 1 Then $a[$i][7] = 1
        Else
            $a[$i][7] -= 0.1
        EndIf
        If $a[$i][7] <= 0 And $a[$i][10] <= 0 Then
            Local $iCount = UBound($a)
            For $r = $i + 1 To $iCount - 1
                For $c = 0 To 11
                    $a[$r - 1][$c] = $a[$r][$c]
                Next
            Next
            ReDim $a[$iCount - 1][12]
        Else
            $i += 1
        EndIf
    WEnd
EndFunc

Func _Test_AmbienceLeavesEqual(ByRef $aOld)
    If UBound($aOld) <> AmbLeaves_Count() Then Return False
    For $i = 0 To UBound($aOld) - 1
        If $aOld[$i][0] <> $g_afAmbLeafX[$i] Or $aOld[$i][1] <> $g_afAmbLeafY[$i] Then Return False
        If $aOld[$i][2] <> $g_afAmbLeafDx[$i] Or $aOld[$i][3] <> $g_afAmbLeafDy[$i] Then Return False
        If $aOld[$i][4] <> $g_afAmbLeafGx[$i] Or $aOld[$i][5] <> $g_afAmbLeafGy[$i] Then Return False
        If $aOld[$i][6] <> $g_afAmbLeafFill[$i] Or $aOld[$i][7] <> $g_afAmbLeafAlpha[$i] Then Return False
        If $aOld[$i][8] <> $g_afAmbLeafDa[$i] Or $aOld[$i][9] <> $g_afAmbLeafDelay[$i] Then Return False
        If $aOld[$i][10] <> $g_afAmbLeafLife[$i] Or $aOld[$i][11] <> $g_afAmbLeafSize[$i] Then Return False
    Next
    Return True
EndFunc

; Corps d'une fonction, de sa signature a son EndFunc.
Func _Test_AmbienceFuncBody($sSource, $sFunc)
    Local $iStart = StringInStr($sSource, "Func " & $sFunc & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSource, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSource, $iStart, $iEnd - $iStart)
EndFunc
