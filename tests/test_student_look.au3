#include-once
#include "..\src\StudentLook.au3"
#include "_assert.au3"

; Apparence des eleves fidele a l'original (issue #1187).
;
; Contrat teste :
;
;   1. LES PALETTES sont celles de iso/Student.hx (peau, cheveux, bas, hauts par sexe).
;   2. makeNicePalette : noir -> couleur sur les gris 0..200, couleur -> couleur
;      + 100 (bornee) au-dessus.
;   3. getColorizeMatrixFilter(c, 0.6, 0.4) : 0.4 x canal + 0.6 x c / 255 x (R + G + B).
;   4. capInt en HSV, et le fond de la bulle de survol a 60 %.
;   5. LE CABLAGE : la classe tire ses couleurs dans ces palettes, les couches
;      d'eleve passent par la repeinte des gris et le filtre de peau.

Func Test_StudentLook()
    _Test_Section("Apparence des eleves (#1187)")

    ; --- 1. Palettes -------------------------------------------------------------
    _eq(UBound($LOOK_SKIN_COLORS), 5, "5 teintes de peau")
    _eq(UBound($LOOK_HAIR_COLORS), 11, "11 couleurs de cheveux")
    _eq(UBound($LOOK_TROUSERS_COLORS), 7, "7 couleurs de bas")
    _eq(UBound($LOOK_SHIRT_COLORS_M), 13, "13 hauts de garcon")
    _eq(UBound($LOOK_SHIRT_COLORS_F), 10, "10 hauts de fille")
    _eq(StudentLook_PickSkin(0), 0x753931, "premiere peau")
    _eq(StudentLook_PickHair(0.9999), 0xFFE75E, "derniere couleur de cheveux")
    _eq(StudentLook_PickShirt(True, 0), 0x8EEB12, "haut de fille")
    _eq(StudentLook_PickShirt(False, 0), 0x377BB3, "haut de garcon")

    ; --- 2. makeNicePalette ------------------------------------------------------
    _eq(StudentLook_PaletteColor(0xC86432, 0), 0x000000, "gris 0 : noir")
    _eq(StudentLook_PaletteColor(0xC86432, 100), 0x643219, "gris 100 : moitie de la couleur")
    _eq(StudentLook_PaletteColor(0xC86432, 200), 0xC86432, "gris 200 : la couleur")
    _eq(StudentLook_PaletteColor(0xC86432, 255), 0xFEC694, "gris 255 : presque couleur + 100 (bornee)")

    ; --- 3. Filtre de peau -------------------------------------------------------
    ; Gris 100 sous peau 0x753931 : R = 40 + 0.6*117/255*300 = 122.6, G = 40 + 0.6*57/255*300 = 80.2,
    ; B = 40 + 0.6*49/255*300 = 74.6.
    _eq(StudentLook_Colorize(0x646464, 0x753931), 0x7A504A, "gris 100 sous la premiere peau")
    _eq(StudentLook_Colorize(0x000000, 0x753931), 0x000000, "le noir reste noir")
    _eq(StudentLook_Colorize(0xFFFFFF, 0xFFFFFF), 0xFFFFFF, "borne a 255")

    ; --- 4. capInt et bulle ------------------------------------------------------
    _eq(StudentLook_CapHsv(0xFF0000, 0.9, 0.4), 0x660A0A, "rouge plafonne en saturation et valeur")
    _eq(StudentLook_CapHsv(0x202020, 0.9, 0.4), 0x202020, "gris sombre inchange")
    _eq(Hex(StudentLook_TipBgArgb(0xFFFF0000), 8), "99660A0A", "bulle : 60 % d'opacite")

    ; --- 5. Cablage --------------------------------------------------------------
    Local $sScene = FileRead(@ScriptDir & "\..\src\Scene.au3")
    _ok(StringInStr($sScene, "StudentLook_Roll(") > 0, "la classe tire son look par StudentLook_Roll (#1266)")
    Local $sLook = FileRead(@ScriptDir & "\..\src\StudentLook.au3")
    _ok(StringInStr($sLook, "StudentLook_PickSkin(") > 0 And StringInStr($sLook, "StudentLook_PickHair(") > 0, "le tirage prend ses couleurs dans les palettes de l'original")
    Local $sCache = FileRead(@ScriptDir & "\..\src\StudentGraphicsCache.au3")
    _ok(StringInStr($sCache, "Render_CreatePaletteLayer(") > 0, "vetements et cheveux repeints comme l'original")
    _ok(StringInStr($sCache, "Render_CreateTintedLayer(") = 0, "plus de teinte multiplicative")
    _ok(StringInStr($sCache, "Student_GetSkinRgb($iIndex)") > 0, "les couches de peau passent au filtre")

    ; --- 6. Tirage du look (#1266) ----------------------------------------------
    For $iTry = 1 To 40
        Local $iSex = Mod($iTry, 2)
        Local $aLook = StudentLook_Roll($iSex)
        If UBound($aLook) <> $SLOOK_FIELD_COUNT Then
            _ok(False, "look : " & $SLOOK_FIELD_COUNT & " champs")
            ExitLoop
        EndIf
        Local $bOk = ($aLook[$SLOOK_SEX] = $iSex)
        $bOk = $bOk And $aLook[$SLOOK_HEAD] >= 0 And $aLook[$SLOOK_HEAD] < $SLOOK_HEAD_COUNT
        $bOk = $bOk And $aLook[$SLOOK_BOTTOM] >= 0 And $aLook[$SLOOK_BOTTOM] < $SLOOK_BOTTOM_COUNT
        $bOk = $bOk And $aLook[$SLOOK_TOP] >= 0 And $aLook[$SLOOK_TOP] < $SLOOK_TOP_COUNT
        $bOk = $bOk And $aLook[$SLOOK_HAIR] >= 0 And $aLook[$SLOOK_HAIR] <= $BONUS_HAIR_NORMAL_MAX
        $bOk = $bOk And $aLook[$SLOOK_MOUTH] >= $STUDENT_MOUTH_IDLE_FIRST And $aLook[$SLOOK_MOUTH] <= $STUDENT_MOUTH_IDLE_LAST
        Local $bEyes = False
        For $e = 0 To UBound($STUDENT_EYES_IDLE_POOL) - 1
            If $aLook[$SLOOK_EYES] = $STUDENT_EYES_IDLE_POOL[$e] Then $bEyes = True
        Next
        $bOk = $bOk And $bEyes
        $bOk = $bOk And _TestLook_ColorRank($LOOK_SKIN_COLORS, $aLook[$SLOOK_SKIN_TINT]) >= 0
        $bOk = $bOk And _TestLook_ColorRank(StudentLook_ShirtPalette($iSex), $aLook[$SLOOK_TOP_TINT]) >= 0
        $bOk = $bOk And _TestLook_ColorRank($LOOK_HAIR_COLORS, $aLook[$SLOOK_HAIR_TINT]) >= 0
        $bOk = $bOk And _TestLook_ColorRank($LOOK_TROUSERS_COLORS, $aLook[$SLOOK_BOTTOM_TINT]) >= 0
        If Not $bOk Then
            _ok(False, "look tire hors des plages de la classe (essai " & $iTry & ")")
            ExitLoop
        EndIf
        If $iTry = 40 Then _ok(True, "40 looks tires dans les plages de la classe")
    Next
    _eq(StudentLook_HairMax(0), $BONUS_HAIR_SPECIAL_MAX_MALE, "coiffures de garcon jusqu'aux envoyes")
    _eq(StudentLook_HairMax(1), $BONUS_HAIR_SPECIAL_MAX_FEMALE, "coiffures de fille jusqu'aux envoyees")
    Local $aHair = StudentLook_HairPalette()
    _eq(UBound($aHair), UBound($LOOK_HAIR_COLORS) + UBound($BONUS_HAIR_COLORS_SPECIAL), "editeur : cheveux de la classe puis des envoyes")
    _eq($aHair[UBound($LOOK_HAIR_COLORS)], $BONUS_HAIR_COLORS_SPECIAL[0], "premiere couleur d'envoye apres la classe")
    _eq(StudentLook_IndexOf($LOOK_SKIN_COLORS, BitOR(0xFF000000, $LOOK_SKIN_COLORS[3])), 3, "rang d'une teinte ARGB")
    _eq(StudentLook_IndexOf($LOOK_SKIN_COLORS, 0x123456), 0, "teinte absente : premier rang")
EndFunc

; Rang de $iRgb dans $aColors, -1 si absent.
Func _TestLook_ColorRank($aColors, $iRgb)
    For $i = 0 To UBound($aColors) - 1
        If $aColors[$i] = $iRgb Then Return $i
    Next
    Return -1
EndFunc
