#include-once
#include "..\src\LightRules.au3"
#include "_assert.au3"

; Tests de la lumiere et du cadrage de l'original (issue #1200).
;
; Contrat teste :
;
;   1. LA LUMINOSITE. lum = 0.9 - 0.2 par fenetre fermee + 0.8 neons allumes,
;      bornee a [0, 1] ; l'obscurite vaut 1 - lum (updateLight).
;   2. LES NEONS. Opacite tiree entre 0.2 et 0.3.
;   3. LE HARDLIGHT. Le melange normal equivalent redonne, sur le sol de
;      reference, la couleur que la fusion hardlight aurait produite.
;   4. NOEL. Du 1er au 31 decembre, sauf forcage de debug.
;   5. EDDY OU PEGGY. Au plus un des deux, jamais celui qui est propose.
;   6. LE BRANCHEMENT. Les calques se posent aux memes moments que l'original.

; Corps d'une fonction d'un fichier de src\.
Func _Test_LightFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Canal (0 = rouge, 1 = vert, 2 = bleu) d'une couleur 0xRRGGBB, sur [0, 1].
Func _Test_LightChannel($iRgb, $iChannel)
    Return BitAND(BitShift($iRgb, 16 - 8 * $iChannel), 0xFF) / 255
EndFunc

Func Test_LightRules()
    _Test_Section("LightRules")

    ; --- Luminosite ----------------------------------------------------------
    _eq(Round(LightRules_Luminosity(0, False), 3), 0.9, "lum : fenetres ouvertes, neons eteints -> 0.9")
    _eq(Round(LightRules_Luminosity(2, False), 3), 0.5, "lum : deux fenetres fermees -> 0.5")
    _eq(Round(LightRules_Luminosity(4, False), 3), 0.1, "lum : tout ferme, neons eteints -> 0.1")
    _eq(Round(LightRules_Luminosity(0, True), 3), 1, "lum : neons allumes, bornee a 1")
    _eq(Round(LightRules_Luminosity(4, True), 3), 0.9, "lum : tout ferme, neons allumes -> 0.9")
    _eq(Round(LightRules_DarknessAlpha(0, True), 3), 0, "obscurite : nulle neons allumes et fenetres ouvertes")
    _eq(Round(LightRules_DarknessAlpha(4, True), 3), 0.1, "obscurite : 0.1 neons allumes, tout ferme")
    _eq(Round(LightRules_DarknessAlpha(0, False), 3), 0.1, "obscurite : 0.1 neons eteints, tout ouvert")
    _eq(Round(LightRules_DarknessAlpha(3, False), 3), 0.7, "obscurite : 0.7 neons eteints, trois fenetres fermees")
    _eq(Round(LightRules_DarknessAlpha(4, False), 3), 0.9, "obscurite : 0.9 neons eteints, tout ferme")
    _eq(Round(LightRules_DarknessAlpha(9, False), 3), 1, "obscurite : bornee a 1")

    ; --- Neons ---------------------------------------------------------------
    _eq(Round(LightRules_NeonAlpha(0), 3), 0.2, "neon : tirage 0 -> 0.2")
    _eq(Round(LightRules_NeonAlpha(1), 3), 0.3, "neon : tirage 1 -> 0.3")
    _eq(Round(LightRules_NeonAlpha(0.5), 3), 0.25, "neon : tirage 0.5 -> 0.25")
    _eq(Round(LightRules_NeonAlpha(7), 3), 0.3, "neon : tirage hors bornes ramene a 0.3")
    _eq(UBound($LIGHT_NEON_OFFSETS), $LIGHT_NEON_COUNT, "neon : quatre taches")

    ; --- Hardlight -----------------------------------------------------------
    _eq(Round(LightRules_HardlightChannel(0.4, 0.25), 4), 0.2, "hardlight : calque sombre = multiplication")
    _eq(Round(LightRules_HardlightChannel(0.4, 0.75), 4), 0.7, "hardlight : calque clair = ecran")
    Local $aLums[3] = [0.277, 0.585, 0.477]
    For $iLum = 0 To 2
        Local $fLum = $aLums[$iLum]
        Local $fLayerAlpha = $LIGHT_DARKNESS_FILL_ALPHA * 0.7
        Local $iEqRgb = 0
        Local $fEqAlpha = LightRules_HardlightDarkEquivalent($LIGHT_SHADOW_RGB, $fLayerAlpha, $fLum, $iEqRgb)
        _ok($fEqAlpha > 0 And $fEqAlpha < $fLayerAlpha, "hardlight : alpha equivalent sous l'alpha du calque (lum " & $fLum & ")")
        For $iChannel = 0 To 2
            Local $fLayer = _Test_LightChannel($LIGHT_SHADOW_RGB, $iChannel)
            Local $fWanted = $fLum * (1 - $fLayerAlpha) + $fLayerAlpha * LightRules_HardlightChannel($fLum, $fLayer)
            Local $fGot = $fLum * (1 - $fEqAlpha) + _Test_LightChannel($iEqRgb, $iChannel) * $fEqAlpha
            _ok(Abs($fWanted - $fGot) < 0.004, "hardlight : canal " & $iChannel & " identique sur le sol de reference (lum " & $fLum & ")")
        Next
    Next
    Local $iRgbA = 0, $iRgbB = 0
    LightRules_HardlightDarkEquivalent($LIGHT_SHADOW_RGB, 0.1, 0.5, $iRgbA)
    LightRules_HardlightDarkEquivalent($LIGHT_SHADOW_RGB, 0.6, 0.5, $iRgbB)
    _eq($iRgbA, $iRgbB, "hardlight : la couleur equivalente ne depend pas de l'opacite")
    Local $iRgbFlat = 0
    _eq(LightRules_HardlightDarkEquivalent(0x808080, 0.5, 0.5, $iRgbFlat), 0, "hardlight : calque gris moyen sans effet")

    ; --- Overlay blanc (neons) -----------------------------------------------
    _eq(Hex(LightRules_OverlayWhiteEquivalentRgb(0x404040), 6), "808080", "overlay : fond sombre double")
    _eq(Hex(LightRules_OverlayWhiteEquivalentRgb(0xC9884B), 6), "FFFF96", "overlay : sol des maths, teinte gardee")
    For $iRoom = 0 To 2
        Local $iFloor = $LIGHT_CLASS_FLOOR_RGB[$iRoom]
        Local $iK = LightRules_OverlayWhiteEquivalentRgb($iFloor)
        For $iCh = 0 To 2
            Local $fB = _Test_LightChannel($iFloor, $iCh)
            Local $fOver = ($fB < 0.5 ? 2 * $fB : 1)
            Local $fWanted = $fB + 0.25 * ($fOver - $fB)
            Local $fGot = $fB + 0.25 * (_Test_LightChannel($iK, $iCh) - $fB)
            _ok(Abs($fWanted - $fGot) < 0.004, "overlay : canal " & $iCh & " identique sur le sol de la salle " & $iRoom)
        Next
    Next

    _eq(Hex(LightRules_ClassFloorOverlayRgb(1), 6), "FFFF96", "overlay : couleur de la salle des maths")
    _eq(Hex(LightRules_ClassFloorOverlayRgb(0), 6), "E2742E", "overlay : couleur de la salle d'histoire-geo")
    _eq(Hex(LightRules_ClassFloorOverlayRgb(2), 6), "9CFFFF", "overlay : couleur de la salle de sciences")
    _eq(Hex(LightRules_ClassFloorOverlayRgb(7), 6), "FFFFFF", "overlay : hors des salles, gris moyen")

    ; --- Flou et interpolations ----------------------------------------------
    _eq(Round(LightRules_GdiBlurRadius(64), 2), 38.4, "flou : rayon GDI+ = 0.6 x largeur du flou-boite")
    _eq(LightRules_Progress(0, 350), 0, "progression : depart")
    _eq(LightRules_Progress(175, 350), 0.5, "progression : mi-parcours")
    _eq(LightRules_Progress(900, 350), 1, "progression : bornee a 1")
    _eq(LightRules_Progress(10, 0), 1, "progression : duree nulle = arrivee")
    _eq(LightRules_Lerp(2, 6, 0.25), 3, "lerp")

    ; --- Rectangles des calques (issue #1296) ---------------------------------
    Local $aInner[4] = [10, 20, 110, 220]
    _ok(LightRules_RectInside(10, 20, 110, 220, $aInner), "rect : bords confondus = dedans")
    _ok(Not LightRules_RectInside(9, 20, 50, 50, $aInner), "rect : deborde a gauche")
    _ok(Not LightRules_RectInside(20, 30, 111, 50, $aInner), "rect : deborde a droite")
    Local $aTouch[4] = [110, 20, 150, 60]
    _ok(Not LightRules_RectsOverlap($aInner, $aTouch), "rect : bords qui se touchent sans aire commune")
    Local $aCross[4] = [100, 210, 150, 260]
    _ok(LightRules_RectsOverlap($aInner, $aCross), "rect : coin commun")
    Local $iX0 = 0, $iY0 = 0, $iX1 = 0, $iY1 = 0
    Local $aView[4] = [-30, 100, 256, 300]
    Local $aOuter[4] = [-200.5, -50.5, 900, 260]
    LightRules_SurroundTileRange($aView, $aOuter, 128, $iX0, $iY0, $iX1, $iY1)
    _eq($iX0 & "," & $iY0 & "," & $iX1 & "," & $iY1, "-1,0,1,2", "tuiles : negatives par Floor, bord droit exclu sur 256")
    Local $aBox[4]
    _ok(LightRules_PixelBox(10.5, 20.25, 30, 10, 2, 372, 227, $aBox), "boite : non vide")
    _eq($aBox[0] & "," & $aBox[1] & "," & $aBox[2] & "," & $aBox[3], "8,18,43,33", "boite : arrondie vers l'exterieur et elargie")
    LightRules_PixelBox(-5, 220, 20, 30, 2, 372, 227, $aBox)
    _eq($aBox[0] & "," & $aBox[1] & "," & $aBox[2] & "," & $aBox[3], "0,218,17,227", "boite : bornee a la surface")
    _ok(Not LightRules_PixelBox(400, 10, 20, 20, 2, 372, 227, $aBox), "boite : hors surface = vide")
    Local $aA[4] = [0, 5, 10, 20], $aB[4] = [8, 0, 30, 12], $aU[4]
    _ok(LightRules_UnionBox(True, $aA, True, $aB, $aU), "reunion : deux boites")
    _eq($aU[0] & "," & $aU[1] & "," & $aU[2] & "," & $aU[3], "0,0,30,20", "reunion : englobe les deux")
    LightRules_UnionBox(False, $aA, True, $aB, $aU)
    _eq($aU[0] & "," & $aU[2], "8,30", "reunion : une seule boite")
    _ok(Not LightRules_UnionBox(False, $aA, False, $aB, $aU), "reunion : aucune boite")

    ; --- Noel ----------------------------------------------------------------
    _eq(LightRules_IsXmas(12), True, "noel : decembre")
    _eq(LightRules_IsXmas(11), False, "noel : novembre")
    _eq(LightRules_IsXmas(1), False, "noel : janvier")
    _eq(LightRules_IsXmas(6, 1), True, "noel : force allume hors decembre")
    _eq(LightRules_IsXmas(12, 0), False, "noel : force eteint en decembre")

    ; --- Eddy ou Peggy -------------------------------------------------------
    _eq(LightRules_StaffRoomResident(10, 10, False, False), $STAFF_RESIDENT_EDDY, "salle des profs : Eddy d'abord")
    _eq(LightRules_StaffRoomResident(49, 99, False, False), $STAFF_RESIDENT_EDDY, "salle des profs : Eddy sous 50")
    _eq(LightRules_StaffRoomResident(50, 10, False, False), $STAFF_RESIDENT_PEGGY, "salle des profs : Peggy si Eddy rate son tirage")
    _eq(LightRules_StaffRoomResident(10, 10, True, False), $STAFF_RESIDENT_PEGGY, "salle des profs : Eddy propose -> Peggy")
    _eq(LightRules_StaffRoomResident(10, 10, False, True), $STAFF_RESIDENT_EDDY, "salle des profs : Peggy proposee, Eddy present")
    _eq(LightRules_StaffRoomResident(80, 10, False, True), $STAFF_RESIDENT_NONE, "salle des profs : Peggy proposee, Eddy absent -> personne")
    _eq(LightRules_StaffRoomResident(10, 10, True, True), $STAFF_RESIDENT_NONE, "salle des profs : les deux proposes -> personne")
    _eq(LightRules_StaffRoomResident(80, 80, False, False), $STAFF_RESIDENT_NONE, "salle des profs : deux tirages rates -> personne")

    ; --- Place de Peggy (issue #1286) ----------------------------------------
    Local $iCx = 0, $iCy = 0, $bFlip = False
    Local $aExpected[5][3] = [[5, 5, False], [2, 7, True], [1, 2, True], [5, 7, False], [5, 9, False]]
    For $i = 0 To $STAFF_PEGGY_POS_COUNT - 1
        LightRules_PeggyPos($i, $iCx, $iCy, $bFlip)
        _eq($iCx & "," & $iCy & "," & $bFlip, $aExpected[$i][0] & "," & $aExpected[$i][1] & "," & $aExpected[$i][2], _
                "Peggy : place " & $i & " de l'original")
    Next
    LightRules_PeggyPos(7, $iCx, $iCy, $bFlip)
    _eq($iCx & "," & $iCy, "1,2", "Peggy : indice replie sur les cinq places")
    Local $iSx = 0, $iSy = 0, $iDx = 0, $iDy = 0
    LightRules_PeggyStand(4, $iSx, $iSy, $iDx, $iDy)
    _eq($iSx & "," & $iSy & "," & $iDx & "," & $iDy, "6,9,-1,0", "Peggy : place sans f, James a sa droite, tourne vers elle")
    LightRules_PeggyStand(1, $iSx, $iSy, $iDx, $iDy)
    _eq($iSx & "," & $iSy & "," & $iDx & "," & $iDy, "2,8,0,-1", "Peggy : place f, James devant elle, tourne vers elle")
    _eq(LightRules_PeggyMirrored(False, False), True, "Peggy : sans f, retournee au repos")
    _eq(LightRules_PeggyMirrored(False, True), False, "Peggy : sans f, a l'endroit quand elle parle")
    _eq(LightRules_PeggyMirrored(True, False), False, "Peggy : f, a l'endroit au repos")
    _eq(LightRules_PeggyMirrored(True, True), True, "Peggy : f, retournee quand elle parle")

    ; --- Graine du cours (issue #1313) ----------------------------------------
    _eq(LightRules_StaffRoomSeed(12, 3), 12003, "graine : mission et cours joues")
    Local $iR1 = 0, $iR2 = 0, $iPos = 0, $iR1b = 0, $iR2b = 0, $iPosb = 0
    LightRules_StaffRoomDraws(12003, $iR1, $iR2, $iPos)
    LightRules_StaffRoomDraws(12003, $iR1b, $iR2b, $iPosb)
    _eq($iR1 & "," & $iR2 & "," & $iPos, $iR1b & "," & $iR2b & "," & $iPosb, "graine : memes tirages pour la meme graine")
    ; Bornes, et les cinq places atteintes sur les cours d'une mission.
    Local $bInRange = True, $sSeen = ""
    For $iCourse = 0 To 199
        LightRules_StaffRoomDraws(LightRules_StaffRoomSeed(7, $iCourse), $iR1, $iR2, $iPos)
        If $iR1 < 0 Or $iR1 > 99 Or $iR2 < 0 Or $iR2 > 99 Or $iPos < 0 Or $iPos >= $STAFF_PEGGY_POS_COUNT Then $bInRange = False
        If Not StringInStr($sSeen, "[" & $iPos & "]") Then $sSeen &= "[" & $iPos & "]"
    Next
    _ok($bInRange, "graine : jets dans [0, 100[, place dans [0, 5[")
    _eq(StringLen($sSeen), 3 * $STAFF_PEGGY_POS_COUNT, "graine : les cinq places sont tirees")
EndFunc
