#include-once
#include "..\src\BubbleStyleRules.au3"
#include "_assert.au3"

; Habillage des bulles de dialogue (issue #1309) : couleurs de mt.deepnight.Color,
; geometrie d'Iso.say / ambiant / event et fondus de Tweenie.
Func Test_BubbleStyleRules()
    _Test_Section("BubbleStyleRules")

    ; --- Couleurs : brightnessInt(speechColor, -0.8) -------------------------
    _eq(Hex(BubbleStyle_BrightnessRgb(0xE8E8E8, -0.8), 6), "1C1C1C", "texte de James : gris sombre, pas noir")
    _eq(Hex(BubbleStyle_BrightnessRgb(0xCAF3FF, -0.8), 6), "283133", "texte d'un garcon")
    _eq(Hex(BubbleStyle_BrightnessRgb(0xFFD5FF, -0.8), 6), "332B33", "texte d'une fille")
    _eq(Hex(BubbleStyle_BrightnessRgb(0xFFFFFF, -0.8), 6), "333333", "texte par defaut (Skully, assistants)")
    _eq(Hex(BubbleStyle_BrightnessRgb(0x000000, -0.8), 6), "000000", "valeur bornee a 0")
    _eq(Hex(BubbleStyle_BrightnessRgb(0x808080, 0.2), 6), "B3B3B3", "eclaircir : valeur + delta")
    _eq(Hex(BubbleStyle_BrightnessRgb(0xFF0000, 0.5), 6), "FF8080", "au-dela du blanc : la saturation baisse")

    ; --- capBrightnessInt(col, 0.5) des bulles d'evenement --------------------
    _eq(Hex(BubbleStyle_CapBrightnessRgb(0x219EE2, 0.5), 6), "135980", "event par defaut")
    _eq(Hex(BubbleStyle_CapBrightnessRgb(0xDD2100, 0.5), 6), "801300", "nom d'attaque")
    _eq(Hex(BubbleStyle_CapBrightnessRgb(0x3D2C5C, 0.5), 6), "3D2C5C", "objet ramasse : deja sous le plafond")
    _eq(Hex(BubbleStyle_CapBrightnessRgb(0x697D1A, 0.5), 6), "697D1A", "nouvel eleve : deja sous le plafond")

    ; --- autoContrast(bg, 0x0, 0xffffff) ---------------------------------------
    _eq(BubbleStyle_AutoContrastRgb(0xB00000), 0xFFFFFF, "« Au coin ! » : texte blanc")
    _eq(BubbleStyle_AutoContrastRgb(0x932C00), 0xFFFFFF, "prenom crie : texte blanc")
    _eq(BubbleStyle_AutoContrastRgb(0xFFFFFF), 0x000000, "fond blanc : texte noir")
    _eq(BubbleStyle_AutoContrastRgb(0x808080), 0xFFFFFF, "gris moyen : sous le seuil de 180")

    ; --- Fond et texte selon le type ------------------------------------------
    _eq(Hex(BubbleStyle_BgRgb($BUBBLE_KIND_SAY, $BUBBLE_SPEECH_TEACHER_RGB, -1), 6), "E8E8E8", "say : speechColor")
    _eq(Hex(BubbleStyle_BgRgb($BUBBLE_KIND_SAY, $BUBBLE_SPEECH_TEACHER_RGB, 0xB00000), 6), "B00000", "say : fond impose")
    _eq(Hex(BubbleStyle_TextRgb($BUBBLE_KIND_SAY, $BUBBLE_SPEECH_TEACHER_RGB, 0xB00000), 6), "FFFFFF", "say : texte contraste au fond impose")
    _eq(Hex(BubbleStyle_BgRgb($BUBBLE_KIND_AMBIANT, $BUBBLE_SPEECH_TEACHER_RGB, -1), 6), "C8CCD5", "ambiant : fond fixe")
    _eq(Hex(BubbleStyle_TextRgb($BUBBLE_KIND_AMBIANT, $BUBBLE_SPEECH_TEACHER_RGB, -1), 6), "474E5C", "ambiant : texte fixe")
    _eq(Hex(BubbleStyle_BgRgb($BUBBLE_KIND_EVENT, $BUBBLE_SPEECH_TEACHER_RGB, -1), 6), "135980", "event : bleu par defaut, borne")
    _eq(Hex(BubbleStyle_TextRgb($BUBBLE_KIND_EVENT, $BUBBLE_SPEECH_TEACHER_RGB, 0x3D2C5C), 6), "FFFFFF", "event : texte blanc")

    ; --- Geometrie : say ---------------------------------------------------------
    Local $aBox = BubbleStyle_Layout($BUBBLE_KIND_SAY, 40, 12, $BUBBLE_HEAD_Y_TEACHER, False)
    _eq($aBox[$BUBBLE_LAYOUT_W], 47, "say : largeur = texte + 7")
    _eq($aBox[$BUBBLE_LAYOUT_H], 19, "say : hauteur = texte + 7")
    _eq($aBox[$BUBBLE_LAYOUT_X], -23, "say : x = Std.int(-w / 2)")
    _eq($aBox[$BUBBLE_LAYOUT_Y], 6 - 12 - 30, "say : y = headY - hauteur du texte - 30")
    _eq($aBox[$BUBBLE_LAYOUT_TAIL_X1], 23, "say : pointe depuis Std.int(w / 2)")
    _eq($aBox[$BUBBLE_LAYOUT_TAIL_X2], 31, "say : pointe de 8 px")
    _eq($aBox[$BUBBLE_LAYOUT_TAIL_X3] & "," & $aBox[$BUBBLE_LAYOUT_TAIL_Y3], "27,23", "say : sommet 4 px sous la bulle")
    $aBox = BubbleStyle_Layout($BUBBLE_KIND_SAY, 5, 12, 0, False)
    _eq($aBox[$BUBBLE_LAYOUT_W], 25, "say : 25 px au moins")
    _eq($aBox[$BUBBLE_LAYOUT_X], -12, "say : troncature vers zero de -12,5")

    ; --- Geometrie : ambiant -------------------------------------------------------
    $aBox = BubbleStyle_Layout($BUBBLE_KIND_AMBIANT, 60, 24, $BUBBLE_HEAD_Y_MEDIC, True)
    _eq($aBox[$BUBBLE_LAYOUT_W] & "x" & $aBox[$BUBBLE_LAYOUT_H], "75x38", "ambiant : texte + 15, texte + 14")
    _eq($aBox[$BUBBLE_LAYOUT_X], -95, "ambiant a gauche : x = -w - 20")
    _eq($aBox[$BUBBLE_LAYOUT_Y], 20 - 28, "ambiant : y = headY - ay (ay = h - 10)")
    _eq($aBox[$BUBBLE_LAYOUT_TAIL_X2] & "," & $aBox[$BUBBLE_LAYOUT_TAIL_Y2], "79,28", "ambiant a gauche : pointe sur le bord droit")
    $aBox = BubbleStyle_Layout($BUBBLE_KIND_AMBIANT, 60, 24, $BUBBLE_HEAD_Y_STAFF, False)
    _eq($aBox[$BUBBLE_LAYOUT_X], 35, "ambiant a droite : x = 35")
    _eq($aBox[$BUBBLE_LAYOUT_TAIL_X2], -4, "ambiant a droite : pointe sur le bord gauche")
    $aBox = BubbleStyle_Layout($BUBBLE_KIND_AMBIANT, 60, 72, 0, True)
    _eq($aBox[$BUBBLE_LAYOUT_TAIL_Y2], 86 - 10 - 30, "ambiant haut de plus de 60 px : pointe remontee de 30")

    ; --- Geometrie : event ---------------------------------------------------------
    $aBox = BubbleStyle_Layout($BUBBLE_KIND_EVENT, 40, 12, $BUBBLE_HEAD_Y_STUDENT, False)
    _eq($aBox[$BUBBLE_LAYOUT_W] & "x" & $aBox[$BUBBLE_LAYOUT_H], "55x17", "event : texte + 15, texte + 5")
    _eq($aBox[$BUBBLE_LAYOUT_Y], 12 - 50, "event : y = headY - 50")

    ; --- Bulle sous le personnage (issue #1481) ---------------------------------------
    _CheckBubbleTailSymmetry($BUBBLE_KIND_SAY, 12, $BUBBLE_HEAD_Y_STUDENT, 28, "say d'un eleve")
    _CheckBubbleTailSymmetry($BUBBLE_KIND_SAY, 48, $BUBBLE_HEAD_Y_STUDENT, 28, "say d'un eleve sur plusieurs lignes")
    _CheckBubbleTailSymmetry($BUBBLE_KIND_SAY, 12, $BUBBLE_HEAD_Y_TEACHER, 22, "say de James")
    _CheckBubbleTailSymmetry($BUBBLE_KIND_SAY, 12, $BUBBLE_HEAD_Y_DEFAULT, 16, "say, headY 0")
    _CheckBubbleTailSymmetry($BUBBLE_KIND_EVENT, 12, $BUBBLE_HEAD_Y_STUDENT, 31, "event d'un eleve")
    Local $aAbove = BubbleStyle_Layout($BUBBLE_KIND_SAY, 40, 12, $BUBBLE_HEAD_Y_STUDENT, False, False)
    Local $aBelow = BubbleStyle_Layout($BUBBLE_KIND_SAY, 40, 12, $BUBBLE_HEAD_Y_STUDENT, False, True)
    _eq($aBelow[$BUBBLE_LAYOUT_TAIL_Y1] & "," & $aBelow[$BUBBLE_LAYOUT_TAIL_Y2] & "," & $aBelow[$BUBBLE_LAYOUT_TAIL_Y3], "0,0,-4", "dessous : pointe sur le bord haut")
    _eq($aBelow[$BUBBLE_LAYOUT_X] & "," & $aBelow[$BUBBLE_LAYOUT_TAIL_X3], $aAbove[$BUBBLE_LAYOUT_X] & "," & $aAbove[$BUBBLE_LAYOUT_TAIL_X3], "dessous : meme abscisse")
    _eq($aBelow[$BUBBLE_LAYOUT_W] & "x" & $aBelow[$BUBBLE_LAYOUT_H], $aAbove[$BUBBLE_LAYOUT_W] & "x" & $aAbove[$BUBBLE_LAYOUT_H], "dessous : meme taille")
    _eq(BubbleStyle_AboveTop($BUBBLE_KIND_SAY, 40, 12, 12), 12 - 12 - 30 + 3 - 2, "bord haut : glissement fini, halo compris")
    ; Pointe a 24 + 28 sous le sprite, 4 px de pointe, 19 de fond, 2 de halo.
    _eq(BubbleStyle_BelowBottom($BUBBLE_KIND_SAY, 40, 12, 12), 52 + 4 + 19 + 2, "bord bas : glissement fini, halo compris")
    _eq(BubbleStyle_PickBelow($BUBBLE_KIND_SAY, False, 0, 77, 390), False, "la bulle tient tout juste : au-dessus")
    _eq(BubbleStyle_PickBelow($BUBBLE_KIND_SAY, False, -1, 77, 390), True, "coupee d'un pixel : dessous")
    _eq(BubbleStyle_PickBelow($BUBBLE_KIND_SAY, True, 7, 85, 390), True, "dessous : y reste tant que la marge manque")
    _eq(BubbleStyle_PickBelow($BUBBLE_KIND_SAY, True, 8, 86, 390), False, "dessous : remonte avec 8 px de marge")
    _eq(BubbleStyle_PickBelow($BUBBLE_KIND_EVENT, False, -1, 391, 390), False, "ne tient pas dessous non plus : au-dessus")
    _eq(BubbleStyle_PickBelow($BUBBLE_KIND_AMBIANT, False, -50, 77, 390), False, "ambiant : jamais dessous")

    ; --- Retour a la ligne -----------------------------------------------------------
    _eq(BubbleStyle_WrapWidth($BUBBLE_KIND_SAY, True), 250, "say : setSize(250, 300)")
    _eq(BubbleStyle_WrapWidth($BUBBLE_KIND_AMBIANT, True), 130, "ambiant en classe : 130")
    _eq(BubbleStyle_WrapWidth($BUBBLE_KIND_AMBIANT, False), 180, "ambiant ailleurs : 180")
    Local $aText = BubbleStyle_Layout($BUBBLE_KIND_SAY, 40, 12, 0, False)
    _eq($aText[$BUBBLE_LAYOUT_TEXT_X] & "," & $aText[$BUBBLE_LAYOUT_TEXT_Y], "1,2", "say : SuperText en (1, 2)")
    $aText = BubbleStyle_Layout($BUBBLE_KIND_AMBIANT, 40, 12, 0, True)
    _eq($aText[$BUBBLE_LAYOUT_TEXT_X] & "," & $aText[$BUBBLE_LAYOUT_TEXT_Y], "5,4", "ambiant : SuperText en (5, 4)")
    $aText = BubbleStyle_Layout($BUBBLE_KIND_EVENT, 40, 12, 0, False)
    _eq($aText[$BUBBLE_LAYOUT_TEXT_X] & "," & $aText[$BUBBLE_LAYOUT_TEXT_Y], "7,2", "event : TextField en x = 5, goutiere de 2")
    _eq(BubbleStyle_WrapWidth($BUBBLE_KIND_EVENT, True), 0, "event : une ligne")

    ; --- Fondus ------------------------------------------------------------------------
    _eq(BubbleStyle_Alpha(0, -1), 0, "apparition : invisible au depart")
    _eq(BubbleStyle_Alpha(300, -1), 1, "apparition : opaque a 300 ms")
    _ok(BubbleStyle_Alpha(150, -1) > 0.5, "TEaseOut : plus de la moitie a mi-course")
    _eq(BubbleStyle_Alpha(300, 0), 1, "disparition : opaque au depart")
    _ok(BubbleStyle_Alpha(300, 250) > 0.5, "TEaseIn : encore plus de la moitie a mi-course")
    _eq(BubbleStyle_Alpha(300, 500), 0, "disparition : invisible a 500 ms")
    _eq(BubbleStyle_IsFadedOut(499), False, "disparition en cours")
    _eq(BubbleStyle_IsFadedOut(500), True, "disparition finie")
    _eq(BubbleStyle_SlideY($BUBBLE_KIND_SAY, 0), 0, "say : glissement nul au depart")
    _eq(BubbleStyle_SlideY($BUBBLE_KIND_SAY, 300), 3, "say : descend de 3 px")
    _eq(BubbleStyle_SlideY($BUBBLE_KIND_AMBIANT, 1000), 3, "ambiant : descend de 3 px")
    _eq(BubbleStyle_SlideY($BUBBLE_KIND_EVENT, 300), 10, "event : descend de 10 px")
    _eq(BubbleStyle_SlideY($BUBBLE_KIND_SAY, 300, True), -3, "say dessous : monte de 3 px")
    _eq(BubbleStyle_SlideY($BUBBLE_KIND_EVENT, 300, True), -10, "event dessous : monte de 10 px")
EndFunc

; Glissement fini, la pointe est a $iGap px au-dessus de la tete (sprite + 2 x
; headY a l'ecran), et autant en dessous quand la bulle est retournee.
Func _CheckBubbleTailSymmetry($iKind, $iTextH, $iHeadY, $iGap, $sLabel)
    Local $aAbove = BubbleStyle_Layout($iKind, 40, $iTextH, $iHeadY, False, False)
    Local $aBelow = BubbleStyle_Layout($iKind, 40, $iTextH, $iHeadY, False, True)
    Local $iHead = 2 * $iHeadY
    Local $iTipAbove = $aAbove[$BUBBLE_LAYOUT_Y] + $aAbove[$BUBBLE_LAYOUT_TAIL_Y3] + BubbleStyle_SlideY($iKind, 300, False)
    Local $iTipBelow = $aBelow[$BUBBLE_LAYOUT_Y] + $aBelow[$BUBBLE_LAYOUT_TAIL_Y3] + BubbleStyle_SlideY($iKind, 300, True)
    _eq($iHead - $iTipAbove, $iGap, $sLabel & " : pointe au-dessus de la tete")
    _eq($iTipBelow - $iHead, $iGap, $sLabel & " : pointe autant en dessous")
EndFunc
