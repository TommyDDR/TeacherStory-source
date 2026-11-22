#include-once

; === Regles de personnalisation de l'appartement (issue #1378) ==============
;
; Fonctions pures (aucune dependance au jeu) calquees sur HomeCustomizerData et
; HomeCustomizer de l'original. Elles travaillent sur les tables de reference
; chargees par HomeUnlocks (cf. Save_EnsureHomeCustom) :
;
;   $aLevels[n][2]  : niveau, missions terminees cumulees requises ;
;   $aCustom[n][5]  : niveau, element, frame, couleur (0/1), cle du texte,
;                     dans l'ordre du XML ;
;   $aColorable[n][2] : element, frame teintable.
;
; Un element est designe par son id de l'original ("roomWall", "sofa"...).

Global Enum $HCR_LEVEL_NIVEAU, $HCR_LEVEL_MISSIONS, $HCR_LEVEL_FIELDS
Global Enum $HCR_CUSTOM_NIVEAU, $HCR_CUSTOM_ELEMENT, $HCR_CUSTOM_FRAME, $HCR_CUSTOM_COLORS, $HCR_CUSTOM_TEXT, $HCR_CUSTOM_FIELDS
Global Enum $HCR_COLORABLE_ELEMENT, $HCR_COLORABLE_FRAME, $HCR_COLORABLE_FIELDS

; Niveau d'appartement atteint avec $iMissions missions terminees : le plus haut
; niveau dont le palier est atteint (1 au minimum).
Func HomeCustomRules_LevelForMissions(ByRef $aLevels, $iMissions)
    Local $iLevel = 1
    For $i = 0 To UBound($aLevels) - 1
        If Int($aLevels[$i][$HCR_LEVEL_MISSIONS]) <= $iMissions And Int($aLevels[$i][$HCR_LEVEL_NIVEAU]) > $iLevel Then
            $iLevel = Int($aLevels[$i][$HCR_LEVEL_NIVEAU])
        EndIf
    Next
    Return $iLevel
EndFunc

; Cles des textes de tous les niveaux dont le palier vaut EXACTEMENT $iMissions,
; par niveau croissant (vide si aucun). Plusieurs niveaux peuvent partager un
; palier (13 et 14 a 48 missions) : leurs textes s'affichent ensemble dans le
; bloc « Niveau de vie augmente » du recap de fin de mission.
Func HomeCustomRules_TextKeysAtMissions(ByRef $aLevels, ByRef $aCustom, $iMissions)
    Local $aKeys[0]
    For $i = 0 To UBound($aLevels) - 1
        If Int($aLevels[$i][$HCR_LEVEL_MISSIONS]) <> $iMissions Or Int($aLevels[$i][$HCR_LEVEL_NIVEAU]) <= 1 Then ContinueLoop
        Local $aLevelKeys = HomeCustomRules_TextKeys($aCustom, Int($aLevels[$i][$HCR_LEVEL_NIVEAU]))
        For $k = 0 To UBound($aLevelKeys) - 1
            ReDim $aKeys[UBound($aKeys) + 1]
            $aKeys[UBound($aKeys) - 1] = $aLevelKeys[$k]
        Next
    Next
    Return $aKeys
EndFunc

; Frames disponibles d'un element au niveau $iLevel, dans l'ordre du XML
; (getAvailableValues : toute ligne de niveau <= courant portant une frame).
Func HomeCustomRules_Frames(ByRef $aCustom, $sElement, $iLevel)
    Local $aFrames[0]
    For $i = 0 To UBound($aCustom) - 1
        If Int($aCustom[$i][$HCR_CUSTOM_NIVEAU]) > $iLevel Then ContinueLoop
        If $aCustom[$i][$HCR_CUSTOM_ELEMENT] <> $sElement Then ContinueLoop
        Local $iFrame = Int($aCustom[$i][$HCR_CUSTOM_FRAME])
        If $iFrame <= 0 Then ContinueLoop
        ReDim $aFrames[UBound($aFrames) + 1]
        $aFrames[UBound($aFrames) - 1] = $iFrame
    Next
    Return $aFrames
EndFunc

; Couleur debloquee : une ligne de niveau <= courant porte l'attribut colors.
Func HomeCustomRules_AllowColors(ByRef $aCustom, $sElement, $iLevel)
    For $i = 0 To UBound($aCustom) - 1
        If Int($aCustom[$i][$HCR_CUSTOM_NIVEAU]) > $iLevel Then ContinueLoop
        If $aCustom[$i][$HCR_CUSTOM_ELEMENT] <> $sElement Then ContinueLoop
        If Int($aCustom[$i][$HCR_CUSTOM_COLORS]) <> 0 Then Return True
    Next
    Return False
EndFunc

; Cles des textes de deblocage du niveau $iLevel, dans l'ordre du XML.
Func HomeCustomRules_TextKeys(ByRef $aCustom, $iLevel)
    Local $aKeys[0]
    For $i = 0 To UBound($aCustom) - 1
        If Int($aCustom[$i][$HCR_CUSTOM_NIVEAU]) <> $iLevel Then ContinueLoop
        If String($aCustom[$i][$HCR_CUSTOM_TEXT]) = "" Then ContinueLoop
        ReDim $aKeys[UBound($aKeys) + 1]
        $aKeys[UBound($aKeys) - 1] = String($aCustom[$i][$HCR_CUSTOM_TEXT])
    Next
    Return $aKeys
EndFunc

; La frame $iFrame de l'element porte-t-elle un clip `_colorize` ?
Func HomeCustomRules_IsColorable(ByRef $aColorable, $sElement, $iFrame)
    For $i = 0 To UBound($aColorable) - 1
        If $aColorable[$i][$HCR_COLORABLE_ELEMENT] = $sElement And Int($aColorable[$i][$HCR_COLORABLE_FRAME]) = $iFrame Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Position de $iFrame dans la liste des frames disponibles (-1 si absente).
Func HomeCustomRules_FrameIndex(ByRef $aFrames, $iFrame)
    For $i = 0 To UBound($aFrames) - 1
        If Int($aFrames[$i]) = $iFrame Then Return $i
    Next
    Return -1
EndFunc

; Frame suivante au clic (nextFrame) : la suivante de la liste, retour au debut
; apres la derniere. Une frame hors liste repart de la premiere.
Func HomeCustomRules_NextFrame(ByRef $aFrames, $iFrame)
    If UBound($aFrames) = 0 Then Return 1
    Local $iIndex = HomeCustomRules_FrameIndex($aFrames, $iFrame) + 1
    If $iIndex >= UBound($aFrames) Then $iIndex = 0
    Return Int($aFrames[$iIndex])
EndFunc

; Frame gardee au chargement : elle-meme si disponible, sinon la premiere
; (frame 1 de l'initialisation).
Func HomeCustomRules_ValidFrame(ByRef $aFrames, $iFrame)
    If HomeCustomRules_FrameIndex($aFrames, $iFrame) >= 0 Then Return $iFrame
    If UBound($aFrames) = 0 Then Return 1
    Return Int($aFrames[0])
EndFunc

; Teinte effectivement appliquee (applyColor) : la couleur memorisee si la frame
; courante est teintable, aucune (-1) sinon. La couleur reste memorisee : elle
; revient en repassant sur une frame teintable.
Func HomeCustomRules_AppliedColor($iStoredColor, $bFrameColorable)
    If Not $bFrameColorable Or $iStoredColor < 0 Then Return -1
    Return $iStoredColor
EndFunc

; === Teinte et nuancier (issue #1379) =======================================
;
; Nuancier de l'original (HomeCustomizerData.getColors, relu dans le pcode) :
; HUES = 30 teintes (h = i / 30), saturation 0.8, une rangee par valeur, de la
; plus claire a la plus sombre. Le nuancier y ajoute une case "0" (retrait).
Global Const $HCR_PALETTE_HUES = 30
Global Const $HCR_PALETTE_SATURATION = 0.8
Global $g_afHcrPaletteValues[4] = [0.6, 0.45, 0.3, 0.15]

; Teinte appliquee au decor : Color.getColorizeMatrixFilter(c, 0.8, 0.2).
Global Const $HCR_COLORIZE_RATIO_NEW = 0.8
Global Const $HCR_COLORIZE_RATIO_OLD = 0.2

; Math.round de Flash : arrondi au demi superieur (Round d'AutoIt n'arrondit
; pas les demis de la meme facon sur les negatifs, et on veut l'identite).
Func HomeCustomRules_FlashRound($fValue)
    Return Int(Floor($fValue + 0.5))
EndFunc

; Conversion HSV -> RGB packe 0xRRGGBB de l'original (h, s, v dans [0, 1]),
; chaque canal arrondi par Math.round(x * 255).
Func HomeCustomRules_HsvToRgb($fH, $fS, $fV)
    Local $fR = $fV, $fG = $fV, $fB = $fV
    If $fS <> 0 Then
        Local $fH6 = $fH * 6
        Local $iSector = Int(Floor($fH6))
        Local $fFrac = $fH6 - $iSector
        Local $fP = $fV * (1 - $fS)
        Local $fQ = $fV * (1 - $fS * $fFrac)
        Local $fT = $fV * (1 - $fS * (1 - $fFrac))
        Switch $iSector
            Case 0
                $fR = $fV
                $fG = $fT
                $fB = $fP
            Case 1
                $fR = $fQ
                $fG = $fV
                $fB = $fP
            Case 2
                $fR = $fP
                $fG = $fV
                $fB = $fT
            Case 3
                $fR = $fP
                $fG = $fQ
                $fB = $fV
            Case 4
                $fR = $fT
                $fG = $fP
                $fB = $fV
            Case Else
                $fR = $fV
                $fG = $fP
                $fB = $fQ
        EndSwitch
    EndIf
    Return BitOR(BitShift(HomeCustomRules_FlashRound($fR * 255), -16), _
            BitShift(HomeCustomRules_FlashRound($fG * 255), -8), _
            HomeCustomRules_FlashRound($fB * 255))
EndFunc

; Couleurs du nuancier dans l'ordre de l'original (rangee par rangee), sans la
; case de retrait : 30 x 4 = 120 couleurs 0xRRGGBB.
Func HomeCustomRules_PaletteColors()
    Local $iRows = UBound($g_afHcrPaletteValues)
    Local $aColors[$HCR_PALETTE_HUES * $iRows]
    Local $iN = 0
    For $iRow = 0 To $iRows - 1
        For $iHue = 0 To $HCR_PALETTE_HUES - 1
            $aColors[$iN] = HomeCustomRules_HsvToRgb($iHue / $HCR_PALETTE_HUES, $HCR_PALETTE_SATURATION, $g_afHcrPaletteValues[$iRow])
            $iN += 1
        Next
    Next
    Return $aColors
EndFunc

; Coefficients de la colorisation de l'original pour la couleur $iRgb :
; [r, g, b] = ratioNew x canal / 255. La matrice est alors
;     R' = (ratioOld + r) x R + r x G + r x B, de meme sur G (g) et B (b),
; soit ratioOld x canal + r x (R + G + B) : la teinte suit la luminosite du
; pixel au lieu de la multiplier canal par canal.
Func HomeCustomRules_ColorizeCoefs($iRgb, $fRatioNew = $HCR_COLORIZE_RATIO_NEW)
    Local $aCoefs[3]
    $aCoefs[0] = $fRatioNew * BitAND(BitShift($iRgb, 16), 0xFF) / 255
    $aCoefs[1] = $fRatioNew * BitAND(BitShift($iRgb, 8), 0xFF) / 255
    $aCoefs[2] = $fRatioNew * BitAND($iRgb, 0xFF) / 255
    Return $aCoefs
EndFunc

; === Camera du menu (HomeCustomizer.attachButtons, issue #1380) ==============
; A l'ouverture du menu, l'original fait glisser la camera de la maison vers la
; case (4, 2) (man.tweenScroll(4, 2, 800)) ; a la fermeture, il la recentre
; (centerScroll(800) : RWID x 0.4 - 1, RHEI x 0.4 - 1 dans la maison 8 x 9).
Global Const $HCR_HOME_RWID = 8
Global Const $HCR_HOME_RHEI = 9
Global Const $HCR_MENU_SCROLL_CX = 4
Global Const $HCR_MENU_SCROLL_CY = 2
Global Const $HCR_MENU_SCROLL_MS = 800
; Iso.CENTER_X / CENTER_Y de l'original.
Global Const $HCR_ISO_CENTER_X = 185
Global Const $HCR_ISO_CENTER_Y = 30

; Decalage du decor pour un scroll (cx, cy) : Manager.updateScroll, recalage
; (cx + 1, cy - 2) puis Iso.isoToScreenStatic(-cx, -cy) avec ses Std.int.
; Int() tronque vers zero, comme Std.int.
Func HomeCustomRules_ScrollToScreen($fCx, $fCy, ByRef $iX, ByRef $iY)
    Local $fRx = -($fCx + 1)
    Local $fRy = -($fCy - 2)
    $iX = Int($HCR_ISO_CENTER_X + $fRx * 14 - $fRy * 14)
    $iY = Int($HCR_ISO_CENTER_Y + $fRx * 7 + $fRy * 7)
EndFunc

; Deplacement de la camera (pixels monde) entre le scroll centre de la maison
; et celui du menu ouvert. Le decor recule de ce que la camera avance : on
; renvoie l'oppose du decalage du decor.
Func HomeCustomRules_MenuScrollOffset(ByRef $iDx, ByRef $iDy)
    Local $iCenterX = 0, $iCenterY = 0, $iMenuX = 0, $iMenuY = 0
    HomeCustomRules_ScrollToScreen($HCR_HOME_RWID * 0.4 - 1, $HCR_HOME_RHEI * 0.4 - 1, $iCenterX, $iCenterY)
    HomeCustomRules_ScrollToScreen($HCR_MENU_SCROLL_CX, $HCR_MENU_SCROLL_CY, $iMenuX, $iMenuY)
    $iDx = $iCenterX - $iMenuX
    $iDy = $iCenterY - $iMenuY
EndFunc
