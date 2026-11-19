#include-once
#include "BonusStudentRules.au3"

; Apparence des eleves fidele a l'original (issue #1187) : palettes et calculs de
; couleur, purs (tests\test_student_look.au3). Depuis #1266, le look complet d'un
; eleve est aussi une donnee pure (StudentLook_Roll) : la classe et l'editeur de
; skin du forum le tirent de la meme facon.
;
; iso/Student.hx (initSkin) colore chaque eleve ainsi :
;   - peau : Color.getColorizeMatrixFilter(skinColor, 0.6, 0.4) sur le torse, les
;     jambes, les bras et la TETE -- conteneur du visage (yeux, bouche) et des
;     cheveux, qui prennent donc aussi le filtre ;
;   - cheveux, haut, bas : Color.paintBitmapGrays(bitmap, makeNicePalette(c)) :
;     seuls les pixels gris sont repeints, par une rampe noir -> c (gris 0..200)
;     puis c -> c + 100 (gris 200..255) ;
;   - eleve envoye (isSpecial) : couleurs de cheveux de HAIR_COLORS_SPECIAL
;     (BonusStudentRules.au3).
; La bulle d'infos au survol (Manager.showStudentTip) a pour fond
; Color.capInt(couleur des cheveux, 0.9, 0.4) a 60 %.
;
; Les fonctions de mt.deepnight.Color sont portees ici telles quelles (HSV, et
; non HSL, malgre leurs noms).

Global Const $LOOK_SKIN_COLORS[5] = [0x753931, 0x774A2F, 0x6D6138, 0x683E49, 0x6A433C]
Global Const $LOOK_HAIR_COLORS[11] = [0xC25323, 0xB45E38, 0xC9714B, 0x683520, 0x623C3C, 0x2D3C57, 0x582121, _
        0xEACC26, 0x422311, 0x35152E, 0xFFE75E]
Global Const $LOOK_TROUSERS_COLORS[7] = [0x6A72A6, 0x725649, 0x2E3943, 0x528FA7, 0x693D3D, 0xA3AFC7, 0x445F41]
Global Const $LOOK_SHIRT_COLORS_M[13] = [0x377BB3, 0xAE723C, 0x1B2230, 0x800000, 0x462F51, 0xDAE3EB, 0xF9E2CC, _
        0xD0D3F4, 0xE2221D, 0xF4860B, 0xB59515, 0x2262A8, 0x5E3298]
Global Const $LOOK_SHIRT_COLORS_F[10] = [0x8EEB12, 0xDF79DF, 0xEA5381, 0x48D7F4, 0xFFAD3E, 0xA589F8, 0xA80606, _
        0x129C3F, 0xF0A6F9, 0x1D1B2E]

; getColorizeMatrixFilter(c, 0.6, 0.4) de la peau.
Global Const $LOOK_SKIN_COLORIZE = 0.6
Global Const $LOOK_SKIN_KEEP = 0.4
; makeNicePalette : coude de la rampe et eclaircissement du haut.
Global Const $LOOK_PALETTE_MID = 200
Global Const $LOOK_PALETTE_LIGHTEN = 100
; showStudentTip : capInt(couleur, 0.9, 0.4), rempli a 60 %.
Global Const $LOOK_TIP_MAX_SAT = 0.9
Global Const $LOOK_TIP_MAX_VAL = 0.4
Global Const $LOOK_TIP_ALPHA = 0.6

; --- Look complet d'un eleve (issue #1266) ------------------------------------
; Une ligne par champ : sexe, cases des feuilles (tete, coiffure, haut, bas, yeux,
; bouche au repos) et les quatre teintes RGB.
Global Enum $SLOOK_SEX = 0, $SLOOK_HEAD, $SLOOK_HAIR, $SLOOK_TOP, $SLOOK_BOTTOM, $SLOOK_EYES, $SLOOK_MOUTH, _
        $SLOOK_SKIN_TINT, $SLOOK_HAIR_TINT, $SLOOK_TOP_TINT, $SLOOK_BOTTOM_TINT, $SLOOK_FIELD_COUNT

; Nombre de cases de chaque feuille (assets\images\students).
Global Const $SLOOK_HEAD_COUNT = 4      ; head.png, 12 px
Global Const $SLOOK_TOP_COUNT = 12      ; hauts.png, 13 px
Global Const $SLOOK_BOTTOM_COUNT = 5    ; bas.png, 11 px
Global Const $SLOOK_EYES_COUNT = 15     ; yeux.png, 8 px
Global Const $SLOOK_MOUTH_COUNT = 20    ; bouche.png, 7 px

; Bouches au repos, tirees a la creation de l'eleve et persistees en base
; (mouth_idle_id).
Global Const $STUDENT_MOUTH_IDLE_FIRST = 9
Global Const $STUDENT_MOUTH_IDLE_LAST = 19
; Colonnes tirables a la creation d'un eleve (US #938). C'est une LISTE et non une
; plage : les regards trop marques restent la signature de ce qui les pose, un
; eleve lambda ne doit pas naitre avec les yeux de l'endormi (1), du ramolli (3),
; de l'etonne (10), du KO (11) ni du drogue (14). Les colonnes 12 et 13 sont
; ecartees pour la meme raison. Les colonnes 2 et 9 y sont en revanche gardees :
; elles se lisent comme des regards ordinaires.
Global Const $STUDENT_EYES_IDLE_POOL[8] = [0, 2, 4, 5, 6, 7, 8, 9]

; Tire le look d'un eleve de sexe $iSex (0 garcon, 1 fille), dans l'ordre des
; tirages de la classe : tete, bas, coiffure, haut, bouche, yeux, puis les
; teintes du bas, des cheveux, du haut et de la peau.
Func StudentLook_Roll($iSex)
    Local $aLook[$SLOOK_FIELD_COUNT]
    $aLook[$SLOOK_SEX] = Int($iSex)
    $aLook[$SLOOK_HEAD] = Random(0, $SLOOK_HEAD_COUNT - 1, 1)
    $aLook[$SLOOK_BOTTOM] = Random(0, $SLOOK_BOTTOM_COUNT - 1, 1)
    ; Coiffures 0..13 : les suivantes sont reservees aux eleves envoyes (#1187).
    $aLook[$SLOOK_HAIR] = Random(0, $BONUS_HAIR_NORMAL_MAX, 1)
    $aLook[$SLOOK_TOP] = Random(0, $SLOOK_TOP_COUNT - 1, 1)
    $aLook[$SLOOK_MOUTH] = Random($STUDENT_MOUTH_IDLE_FIRST, $STUDENT_MOUTH_IDLE_LAST, 1)
    $aLook[$SLOOK_EYES] = $STUDENT_EYES_IDLE_POOL[Random(0, UBound($STUDENT_EYES_IDLE_POOL) - 1, 1)]
    ; Couleurs de l'original (iso/Student.hx, initSkin).
    $aLook[$SLOOK_BOTTOM_TINT] = StudentLook_PickTrousers(Random())
    $aLook[$SLOOK_HAIR_TINT] = StudentLook_PickHair(Random())
    $aLook[$SLOOK_TOP_TINT] = StudentLook_PickShirt($aLook[$SLOOK_SEX] = 1, Random())
    $aLook[$SLOOK_SKIN_TINT] = StudentLook_PickSkin(Random())
    Return $aLook
EndFunc

; Derniere coiffure de la feuille pour un sexe : les eleves envoyes en ont plus.
Func StudentLook_HairMax($iSex)
    Return (Int($iSex) = 1) ? $BONUS_HAIR_SPECIAL_MAX_FEMALE : $BONUS_HAIR_SPECIAL_MAX_MALE
EndFunc

; Couleurs de cheveux de l'editeur : celles de la classe puis celles des eleves
; envoyes (HAIR_COLORS puis HAIR_COLORS_SPECIAL de l'original).
Func StudentLook_HairPalette()
    Local $iNormal = UBound($LOOK_HAIR_COLORS)
    Local $aColors[$iNormal + UBound($BONUS_HAIR_COLORS_SPECIAL)]
    For $i = 0 To $iNormal - 1
        $aColors[$i] = $LOOK_HAIR_COLORS[$i]
    Next
    For $i = 0 To UBound($BONUS_HAIR_COLORS_SPECIAL) - 1
        $aColors[$iNormal + $i] = $BONUS_HAIR_COLORS_SPECIAL[$i]
    Next
    Return $aColors
EndFunc

Func StudentLook_ShirtPalette($iSex)
    If Int($iSex) = 1 Then Return $LOOK_SHIRT_COLORS_F
    Return $LOOK_SHIRT_COLORS_M
EndFunc

; Rang de $iRgb dans $aColors (0 s'il n'y est pas).
Func StudentLook_IndexOf($aColors, $iRgb)
    For $i = 0 To UBound($aColors) - 1
        If BitAND($aColors[$i], 0xFFFFFF) = BitAND($iRgb, 0xFFFFFF) Then Return $i
    Next
    Return 0
EndFunc

; Element au hasard d'une palette ($fRand dans [0, 1[).
Func StudentLook_Pick($aColors, $fRand)
    Local $i = Int(Number($fRand) * UBound($aColors))
    If $i >= UBound($aColors) Then $i = UBound($aColors) - 1
    If $i < 0 Then $i = 0
    Return $aColors[$i]
EndFunc

Func StudentLook_PickSkin($fRand)
    Return StudentLook_Pick($LOOK_SKIN_COLORS, $fRand)
EndFunc

Func StudentLook_PickHair($fRand)
    Return StudentLook_Pick($LOOK_HAIR_COLORS, $fRand)
EndFunc

Func StudentLook_PickTrousers($fRand)
    Return StudentLook_Pick($LOOK_TROUSERS_COLORS, $fRand)
EndFunc

Func StudentLook_PickShirt($bFemale, $fRand)
    If $bFemale Then Return StudentLook_Pick($LOOK_SHIRT_COLORS_F, $fRand)
    Return StudentLook_Pick($LOOK_SHIRT_COLORS_M, $fRand)
EndFunc

; makeNicePalette(c)[gris] : noir -> c sur 0..200, puis c -> c + 100 (borne a 255).
Func StudentLook_PaletteColor($iRgb, $iGray)
    Local $iR = BitAND(BitShift($iRgb, 16), 0xFF)
    Local $iG = BitAND(BitShift($iRgb, 8), 0xFF)
    Local $iB = BitAND($iRgb, 0xFF)
    Local $fT, $iOutR, $iOutG, $iOutB
    If $iGray < $LOOK_PALETTE_MID Then
        $fT = $iGray / $LOOK_PALETTE_MID
        $iOutR = Int($iR * $fT)
        $iOutG = Int($iG * $fT)
        $iOutB = Int($iB * $fT)
    Else
        $fT = ($iGray - $LOOK_PALETTE_MID) / (256 - $LOOK_PALETTE_MID)
        If $fT > 1 Then $fT = 1
        $iOutR = Int($iR + (StudentLook_Clamp255($iR + $LOOK_PALETTE_LIGHTEN) - $iR) * $fT)
        $iOutG = Int($iG + (StudentLook_Clamp255($iG + $LOOK_PALETTE_LIGHTEN) - $iG) * $fT)
        $iOutB = Int($iB + (StudentLook_Clamp255($iB + $LOOK_PALETTE_LIGHTEN) - $iB) * $fT)
    EndIf
    Return BitOR(BitShift($iOutR, -16), BitShift($iOutG, -8), $iOutB)
EndFunc

; getColorizeMatrixFilter(c, 0.6, 0.4) applique a un pixel : chaque canal vaut
; 0.4 x lui-meme + (0.6 x canal de c / 255) x (R + G + B), borne a 255.
Func StudentLook_Colorize($iPixelRgb, $iSkinRgb)
    Local $iR = BitAND(BitShift($iPixelRgb, 16), 0xFF)
    Local $iG = BitAND(BitShift($iPixelRgb, 8), 0xFF)
    Local $iB = BitAND($iPixelRgb, 0xFF)
    Local $iSum = $iR + $iG + $iB
    Local $fCr = $LOOK_SKIN_COLORIZE * BitAND(BitShift($iSkinRgb, 16), 0xFF) / 255
    Local $fCg = $LOOK_SKIN_COLORIZE * BitAND(BitShift($iSkinRgb, 8), 0xFF) / 255
    Local $fCb = $LOOK_SKIN_COLORIZE * BitAND($iSkinRgb, 0xFF) / 255
    Local $iOutR = StudentLook_Clamp255(Int($LOOK_SKIN_KEEP * $iR + $fCr * $iSum))
    Local $iOutG = StudentLook_Clamp255(Int($LOOK_SKIN_KEEP * $iG + $fCg * $iSum))
    Local $iOutB = StudentLook_Clamp255(Int($LOOK_SKIN_KEEP * $iB + $fCb * $iSum))
    Return BitOR(BitShift($iOutR, -16), BitShift($iOutG, -8), $iOutB)
EndFunc

; Color.capInt(c, saturation max, valeur max), en HSV.
Func StudentLook_CapHsv($iRgb, $fMaxSat, $fMaxVal)
    Local $fR = BitAND(BitShift($iRgb, 16), 0xFF) / 255
    Local $fG = BitAND(BitShift($iRgb, 8), 0xFF) / 255
    Local $fB = BitAND($iRgb, 0xFF) / 255
    Local $fMin = $fR, $fMax = $fR
    If $fG < $fMin Then $fMin = $fG
    If $fB < $fMin Then $fMin = $fB
    If $fG > $fMax Then $fMax = $fG
    If $fB > $fMax Then $fMax = $fB
    Local $fDelta = $fMax - $fMin
    Local $fH = 0, $fS = 0, $fV = $fMax
    If $fDelta <> 0 Then
        $fS = $fDelta / $fMax
        Local $fDr = (($fMax - $fR) / 6 + $fDelta / 2) / $fDelta
        Local $fDg = (($fMax - $fG) / 6 + $fDelta / 2) / $fDelta
        Local $fDb = (($fMax - $fB) / 6 + $fDelta / 2) / $fDelta
        If $fR = $fMax Then
            $fH = $fDb - $fDg
        ElseIf $fG = $fMax Then
            $fH = 1 / 3 + $fDr - $fDb
        Else
            $fH = 2 / 3 + $fDg - $fDr
        EndIf
        If $fH < 0 Then $fH += 1
        If $fH > 1 Then $fH -= 1
    EndIf
    If $fS > $fMaxSat Then $fS = $fMaxSat
    If $fV > $fMaxVal Then $fV = $fMaxVal
    Return StudentLook_HsvToRgb($fH, $fS, $fV)
EndFunc

Func StudentLook_HsvToRgb($fH, $fS, $fV)
    If $fS = 0 Then
        Local $iGray = Round($fV * 255)
        Return BitOR(BitShift($iGray, -16), BitShift($iGray, -8), $iGray)
    EndIf
    Local $fH6 = $fH * 6
    Local $iSector = Int(Floor($fH6))
    Local $f1 = $fV * (1 - $fS)
    Local $f2 = $fV * (1 - $fS * ($fH6 - $iSector))
    Local $f3 = $fV * (1 - $fS * (1 - ($fH6 - $iSector)))
    Local $fR, $fG, $fB
    Switch $iSector
        Case 0
            $fR = $fV
            $fG = $f3
            $fB = $f1
        Case 1
            $fR = $f2
            $fG = $fV
            $fB = $f1
        Case 2
            $fR = $f1
            $fG = $fV
            $fB = $f3
        Case 3
            $fR = $f1
            $fG = $f2
            $fB = $fV
        Case 4
            $fR = $f3
            $fG = $f1
            $fB = $fV
        Case Else
            $fR = $fV
            $fG = $f1
            $fB = $f2
    EndSwitch
    Return BitOR(BitShift(Round($fR * 255), -16), BitShift(Round($fG * 255), -8), Round($fB * 255))
EndFunc

; Fond de la bulle d'infos au survol (ARGB) : capInt(cheveux, 0.9, 0.4) a 60 %.
Func StudentLook_TipBgArgb($iHairRgb)
    Local $iRgb = StudentLook_CapHsv(BitAND($iHairRgb, 0xFFFFFF), $LOOK_TIP_MAX_SAT, $LOOK_TIP_MAX_VAL)
    Return BitOR(BitShift(Int($LOOK_TIP_ALPHA * 255 + 0.5), -24), $iRgb)
EndFunc

Func StudentLook_Clamp255($i)
    If $i < 0 Then Return 0
    If $i > 255 Then Return 255
    Return $i
EndFunc
