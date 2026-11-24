#include-once

; ============================================================================
; Habillage des bulles de dialogue (issue #1309)
; ----------------------------------------------------------------------------
; Les trois bulles de l'original (Iso.hx) : say (l. 715), ambiant (l. 788) et
; event (l. 656). Ce module porte tout ce qui se calcule sans dessiner : les
; couleurs (mt.deepnight.Color), la geometrie de la bulle autour du point du
; sprite, et le fondu d'apparition et de disparition (Tweenie). Le dessin vit
; dans SpeechBubble.au3.
;
; Ecart a l'original (issue #1481) : say et event y sont toujours au-dessus du
; sprite, quitte a sortir de la vue. Ici, une bulle coupee par le haut passe sous
; le personnage, pointe en haut.
;
; Reperes. Une bulle est posee dans gscroller, a la resolution de l'ecran, a la
; position du sprite de son personnage (updateBubbles : buffer.localToGlobal(
; sprite.x, sprite.y)). Toutes les coordonnees ci-dessous sont donc en pixels
; ECRAN depuis ce point, headY compris : il est ajoute tel quel, sans l'echelle
; du monde.
;
; Couleurs (bytecode de mt.deepnight.Color, docs/swf_extracted) :
;   brightnessInt(c, d) : valeur HSV + d ; au-dela de 1, la saturation baisse
;     d'autant ;
;   capBrightnessInt(c, m) : valeur HSV bornee a m ;
;   autoContrast(c, 0x0, 0xffffff) : noir si sqrt(0.241 R^2 + 0.691 G^2 +
;     0.068 B^2) >= 180, blanc sinon.
;
; Module sans dependance au jeu : couvert par tests\test_bubble_style_rules.au3.
; ============================================================================

; --- Types de bulle ---------------------------------------------------------
Global Const $BUBBLE_KIND_SAY = 0
Global Const $BUBBLE_KIND_AMBIANT = 1
Global Const $BUBBLE_KIND_EVENT = 2

; --- Couleurs (RGB) -----------------------------------------------------------
; speechColor : Iso (l. 102), Teacher (l. 95), Student (l. 147).
Global Const $BUBBLE_SPEECH_DEFAULT_RGB = 0xFFFFFF
Global Const $BUBBLE_SPEECH_TEACHER_RGB = 0xE8E8E8
Global Const $BUBBLE_SPEECH_BOY_RGB = 0xCAF3FF
Global Const $BUBBLE_SPEECH_GIRL_RGB = 0xFFD5FF
; Texte de say : brightnessInt(speechColor, -0.8).
Global Const $BUBBLE_SAY_TEXT_BRIGHTNESS = -0.8
; Ombre du texte de say : DropShadowFilter(1, 90, 0x0, 0.4, 2, 0).
Global Const $BUBBLE_SAY_SHADOW_RGB = 0x000000
Global Const $BUBBLE_SAY_SHADOW_ALPHA = 0.4
Global Const $BUBBLE_SAY_SHADOW_DY = 1
; ambiant : fond, texte et ombre (DropShadowFilter(1, 90, 0x474E5C, 0.4, 0, 0)).
Global Const $BUBBLE_AMBIANT_BG_RGB = 0xC8CCD5
Global Const $BUBBLE_AMBIANT_TEXT_RGB = 0x474E5C
Global Const $BUBBLE_AMBIANT_SHADOW_ALPHA = 0.4
Global Const $BUBBLE_AMBIANT_SHADOW_DY = 1
; event : couleur par defaut, bornee a la valeur 0.5 ; texte blanc et ombre
; DropShadowFilter(2, 90, 0x0, 0.5, 0, 0).
Global Const $BUBBLE_EVENT_DEFAULT_RGB = 0x219EE2
Global Const $BUBBLE_EVENT_MAX_BRIGHTNESS = 0.5
Global Const $BUBBLE_EVENT_TEXT_RGB = 0xFFFFFF
Global Const $BUBBLE_EVENT_SHADOW_ALPHA = 0.5
Global Const $BUBBLE_EVENT_SHADOW_DY = 2
; Halo de toute bulle : wrapper.filters = GlowFilter(0x323C5A, 0.8, 2, 2, 2).
Global Const $BUBBLE_GLOW_RGB = 0x323C5A
Global Const $BUBBLE_GLOW_ALPHA = 0.8
; Seuil d'autoContrast.
Global Const $BUBBLE_CONTRAST_THRESHOLD = 180

; --- Geometrie (pixels ecran) -------------------------------------------------
Global Const $BUBBLE_MIN_WIDTH = 25
; Largeur du texte : setSize(250, 300) du SuperText de say, 130 en classe et 180
; ailleurs pour ambiant ; event est une ligne (createField sans retour a la
; ligne), un TextField qui garde une goutiere de 2 px autour du texte.
Global Const $BUBBLE_SAY_FIELD_W = 250
Global Const $BUBBLE_AMBIANT_FIELD_W_CLASS = 130
Global Const $BUBBLE_AMBIANT_FIELD_W = 180
Global Const $BUBBLE_FIELD_GUTTER = 2
; Pointe de say et d'event : de w/2 a w/2 + 8 sur le bas, sommet 4 px dessous.
Global Const $BUBBLE_TAIL_W = 8
Global Const $BUBBLE_TAIL_H = 4
; Pointe d'ambiant : 4 px sur le cote, 4 px de part et d'autre.
Global Const $BUBBLE_SIDE_TAIL = 4
; ambiant : bulle a gauche (x = -w - 20) ou a droite (x = 35) du sprite.
Global Const $BUBBLE_AMBIANT_LEFT_GAP = 20
Global Const $BUBBLE_AMBIANT_RIGHT_X = 35
; ambiant : pointe a 10 px du bas, remontee de 30 au-dela de 60 px de texte.
Global Const $BUBBLE_AMBIANT_TAIL_FROM_BOTTOM = 10
Global Const $BUBBLE_AMBIANT_TALL_TEXT_H = 60
Global Const $BUBBLE_AMBIANT_TALL_SHIFT = 30

; --- Animation ----------------------------------------------------------------
; Apparition : alpha 0 -> 1 et glissement vers le bas, 300 ms TEaseOut.
; Disparition : alpha 1 -> 0 en 500 ms TEaseIn, apres la duree de la bulle.
Global Const $BUBBLE_APPEAR_MS = 300
Global Const $BUBBLE_FADE_OUT_MS = 500
Global Const $BUBBLE_SLIDE_PX = 3
Global Const $BUBBLE_EVENT_SLIDE_PX = 10

; --- Bulle sous le personnage (issue #1481) -------------------------------------
; Echelle du monde a l'ecran : getHead() = sprite.y + headY est en unites monde.
Global Const $BUBBLE_HEAD_WORLD_SCALE = 2
; Halo le plus large (event : lisere puis halo du wrapper).
Global Const $BUBBLE_HALO_PX = 2
; Une bulle passee dessous ne remonte qu'avec cette marge sous le haut de la vue :
; pas de va-et-vient quand la camera ou le personnage bouge.
Global Const $BUBBLE_RETURN_ABOVE_MARGIN = 8

; --- headY des personnages (pixels ecran) --------------------------------------
Global Const $BUBBLE_HEAD_Y_DEFAULT = 0
Global Const $BUBBLE_HEAD_Y_TEACHER = 6
; Manager.hx l. 1283 : t.headY = -4, James alite.
Global Const $BUBBLE_HEAD_Y_TEACHER_IN_BED = -4
Global Const $BUBBLE_HEAD_Y_STUDENT = 12
; Einstein, Peggy et Eddy de la salle des profs.
Global Const $BUBBLE_HEAD_Y_STAFF = 10
Global Const $BUBBLE_HEAD_Y_MEDIC = 20
; Assistants (iso/h) : headY += 10 pour Peggy, += 12 pour le chien.
Global Const $BUBBLE_HEAD_Y_HELPER_PEGGY = 10
Global Const $BUBBLE_HEAD_Y_HELPER_DOG = 12
; getFeet() = sprite + 24 : le point du sprite est 24 unites monde au-dessus
; des pieds.
Global Const $BUBBLE_SPRITE_ABOVE_FEET = 24

; Colonnes de BubbleStyle_Layout : rectangle du fond, origine du texte et les
; trois points de la pointe, relatifs au point du sprite.
Global Enum $BUBBLE_LAYOUT_X = 0, $BUBBLE_LAYOUT_Y, $BUBBLE_LAYOUT_W, $BUBBLE_LAYOUT_H, _
        $BUBBLE_LAYOUT_TEXT_X, $BUBBLE_LAYOUT_TEXT_Y, _
        $BUBBLE_LAYOUT_TAIL_X1, $BUBBLE_LAYOUT_TAIL_Y1, $BUBBLE_LAYOUT_TAIL_X2, $BUBBLE_LAYOUT_TAIL_Y2, _
        $BUBBLE_LAYOUT_TAIL_X3, $BUBBLE_LAYOUT_TAIL_Y3, $BUBBLE_LAYOUT_COLS

; ============================================================================
; Couleurs
; ============================================================================

; RGB -> HSV de mt.deepnight.Color (h, s, v dans [0, 1]).
Func BubbleStyle_RgbToHsv($iRgb, ByRef $fH, ByRef $fS, ByRef $fV)
    Local $fR = BitAND(BitShift($iRgb, 16), 0xFF) / 255
    Local $fG = BitAND(BitShift($iRgb, 8), 0xFF) / 255
    Local $fB = BitAND($iRgb, 0xFF) / 255
    Local $fMin = $fR
    If $fG < $fMin Then $fMin = $fG
    If $fB < $fMin Then $fMin = $fB
    Local $fMax = $fR
    If $fG > $fMax Then $fMax = $fG
    If $fB > $fMax Then $fMax = $fB
    Local $fDelta = $fMax - $fMin
    $fH = 0
    $fS = 0
    $fV = $fMax
    If $fDelta = 0 Then Return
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
EndFunc

; HSV -> RGB de mt.deepnight.Color (composantes arrondies).
Func BubbleStyle_HsvToRgb($fH, $fS, $fV)
    If $fS = 0 Then
        Local $iGrey = Round($fV * 255)
        Return BitOR(BitShift($iGrey, -16), BitShift($iGrey, -8), $iGrey)
    EndIf
    Local $fH6 = $fH * 6
    Local $iSector = Floor($fH6)
    Local $fFrac = $fH6 - $iSector
    Local $fP = $fV * (1 - $fS)
    Local $fQ = $fV * (1 - $fS * $fFrac)
    Local $fT = $fV * (1 - $fS * (1 - $fFrac))
    Local $fR = $fV, $fG = $fP, $fB = $fQ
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
    EndSwitch
    Return BitOR(BitShift(Round($fR * 255), -16), BitShift(Round($fG * 255), -8), Round($fB * 255))
EndFunc

; brightnessInt(c, delta).
Func BubbleStyle_BrightnessRgb($iRgb, $fDelta)
    Local $fH = 0, $fS = 0, $fV = 0
    BubbleStyle_RgbToHsv($iRgb, $fH, $fS, $fV)
    If $fDelta < 0 Then
        $fV += $fDelta
        If $fV < 0 Then $fV = 0
    Else
        Local $fRoom = 1 - $fV
        If $fRoom > $fDelta Then
            $fV += $fDelta
        Else
            $fV = 1
            $fS -= ($fDelta - $fRoom)
            If $fS < 0 Then $fS = 0
        EndIf
    EndIf
    Return BubbleStyle_HsvToRgb($fH, $fS, $fV)
EndFunc

; capBrightnessInt(c, max) : la couleur telle quelle sous le plafond.
Func BubbleStyle_CapBrightnessRgb($iRgb, $fMax)
    Local $fH = 0, $fS = 0, $fV = 0
    BubbleStyle_RgbToHsv($iRgb, $fH, $fS, $fV)
    If $fV <= $fMax Then Return BitAND($iRgb, 0xFFFFFF)
    Return BubbleStyle_HsvToRgb($fH, $fS, $fMax)
EndFunc

; autoContrast(c, 0x0, 0xffffff).
Func BubbleStyle_AutoContrastRgb($iRgb)
    Local $iR = BitAND(BitShift($iRgb, 16), 0xFF)
    Local $iG = BitAND(BitShift($iRgb, 8), 0xFF)
    Local $iB = BitAND($iRgb, 0xFF)
    Local $fLum = Sqrt(0.241 * $iR * $iR + 0.691 * $iG * $iG + 0.068 * $iB * $iB)
    If $fLum >= $BUBBLE_CONTRAST_THRESHOLD Then Return 0x000000
    Return 0xFFFFFF
EndFunc

; Fond d'une bulle. $iBgRgb < 0 : la couleur par defaut de son type
; ($iSpeechRgb pour say).
Func BubbleStyle_BgRgb($iKind, $iSpeechRgb, $iBgRgb)
    Switch $iKind
        Case $BUBBLE_KIND_AMBIANT
            Return $BUBBLE_AMBIANT_BG_RGB
        Case $BUBBLE_KIND_EVENT
            Local $iCol = ($iBgRgb < 0) ? $BUBBLE_EVENT_DEFAULT_RGB : $iBgRgb
            Return BubbleStyle_CapBrightnessRgb($iCol, $BUBBLE_EVENT_MAX_BRIGHTNESS)
    EndSwitch
    If $iBgRgb < 0 Then Return BitAND($iSpeechRgb, 0xFFFFFF)
    Return BitAND($iBgRgb, 0xFFFFFF)
EndFunc

; Texte d'une bulle : say l'assombrit de speechColor, ou contraste avec le fond
; impose.
Func BubbleStyle_TextRgb($iKind, $iSpeechRgb, $iBgRgb)
    Switch $iKind
        Case $BUBBLE_KIND_AMBIANT
            Return $BUBBLE_AMBIANT_TEXT_RGB
        Case $BUBBLE_KIND_EVENT
            Return $BUBBLE_EVENT_TEXT_RGB
    EndSwitch
    If $iBgRgb < 0 Then Return BubbleStyle_BrightnessRgb($iSpeechRgb, $BUBBLE_SAY_TEXT_BRIGHTNESS)
    Return BubbleStyle_AutoContrastRgb($iBgRgb)
EndFunc

; Ombre du texte : couleur, opacite et decalage vers le bas.
Func BubbleStyle_TextShadow($iKind, ByRef $iRgb, ByRef $fAlpha, ByRef $iDy)
    Switch $iKind
        Case $BUBBLE_KIND_AMBIANT
            $iRgb = $BUBBLE_AMBIANT_TEXT_RGB
            $fAlpha = $BUBBLE_AMBIANT_SHADOW_ALPHA
            $iDy = $BUBBLE_AMBIANT_SHADOW_DY
        Case $BUBBLE_KIND_EVENT
            $iRgb = 0x000000
            $fAlpha = $BUBBLE_EVENT_SHADOW_ALPHA
            $iDy = $BUBBLE_EVENT_SHADOW_DY
        Case Else
            $iRgb = $BUBBLE_SAY_SHADOW_RGB
            $fAlpha = $BUBBLE_SAY_SHADOW_ALPHA
            $iDy = $BUBBLE_SAY_SHADOW_DY
    EndSwitch
EndFunc

; ============================================================================
; Geometrie
; ============================================================================

; Largeur a laquelle le texte revient a la ligne (0 : jamais). $bInClass :
; man.at(Class), qui resserre la bulle d'ambiance.
Func BubbleStyle_WrapWidth($iKind, $bInClass)
    Switch $iKind
        Case $BUBBLE_KIND_EVENT
            Return 0
        Case $BUBBLE_KIND_AMBIANT
            Return $bInClass ? $BUBBLE_AMBIANT_FIELD_W_CLASS : $BUBBLE_AMBIANT_FIELD_W
    EndSwitch
    Return $BUBBLE_SAY_FIELD_W
EndFunc

; Place la bulle pour un texte de $iTextW x $iTextH, relativement au point du
; sprite, avant le glissement d'apparition. $bLeft : ambiant a gauche du sprite.
;   say     : w = max(25, tw + 7), h = th + 7, texte en (1, 2),
;             x = -w/2, y = headY - th - 30 ;
;   ambiant : w = max(25, tw + 15), h = th + 14, texte en (5, 4),
;             pointe a ay = h - 10 (- 30 au-dela de 60 px), y = headY - ay ;
;   event   : w = max(25, tw + 15), h = th + 5, texte en (5, 0) + goutiere,
;             x = -w/2, y = headY - 50.
; $bBelow (say et event) : bulle sous la tete, pointe en haut. Le point vise est
; la tete (getHead) ; une fois le glissement fini, la pointe en est aussi loin en
; dessous qu'elle l'est au-dessus en temps normal.
Func BubbleStyle_Layout($iKind, $iTextW, $iTextH, $iHeadY, $bLeft, $bBelow = False)
    Local $aBox[$BUBBLE_LAYOUT_COLS]
    Local $iW = 0, $iH = 0
    Switch $iKind
        Case $BUBBLE_KIND_AMBIANT
            $iW = $iTextW + 15
            If $iW < $BUBBLE_MIN_WIDTH Then $iW = $BUBBLE_MIN_WIDTH
            $iH = $iTextH + 14
            Local $iShift = ($iTextH > $BUBBLE_AMBIANT_TALL_TEXT_H) ? $BUBBLE_AMBIANT_TALL_SHIFT : 0
            Local $iTailY = Int($iH - $BUBBLE_AMBIANT_TAIL_FROM_BOTTOM - $iShift)
            $aBox[$BUBBLE_LAYOUT_X] = $bLeft ? Int(-$iW - $BUBBLE_AMBIANT_LEFT_GAP) : $BUBBLE_AMBIANT_RIGHT_X
            $aBox[$BUBBLE_LAYOUT_Y] = Int($iHeadY - $iTailY)
            $aBox[$BUBBLE_LAYOUT_TEXT_X] = 5
            $aBox[$BUBBLE_LAYOUT_TEXT_Y] = 4
            Local $iEdge = $bLeft ? $iW : 0
            Local $iTip = $bLeft ? ($iW + $BUBBLE_SIDE_TAIL) : -$BUBBLE_SIDE_TAIL
            $aBox[$BUBBLE_LAYOUT_TAIL_X1] = $iEdge
            $aBox[$BUBBLE_LAYOUT_TAIL_Y1] = $iTailY - $BUBBLE_SIDE_TAIL
            $aBox[$BUBBLE_LAYOUT_TAIL_X2] = $iTip
            $aBox[$BUBBLE_LAYOUT_TAIL_Y2] = $iTailY
            $aBox[$BUBBLE_LAYOUT_TAIL_X3] = $iEdge
            $aBox[$BUBBLE_LAYOUT_TAIL_Y3] = $iTailY + $BUBBLE_SIDE_TAIL
        Case Else
            If $iKind = $BUBBLE_KIND_EVENT Then
                $iW = $iTextW + 15
                $iH = $iTextH + 5
                $aBox[$BUBBLE_LAYOUT_Y] = $iHeadY - 50
                $aBox[$BUBBLE_LAYOUT_TEXT_X] = 5 + $BUBBLE_FIELD_GUTTER
                $aBox[$BUBBLE_LAYOUT_TEXT_Y] = $BUBBLE_FIELD_GUTTER
            Else
                $iW = $iTextW + 7
                $iH = $iTextH + 7
                $aBox[$BUBBLE_LAYOUT_Y] = $iHeadY - $iTextH - 30
                $aBox[$BUBBLE_LAYOUT_TEXT_X] = 1
                $aBox[$BUBBLE_LAYOUT_TEXT_Y] = 2
            EndIf
            If $iW < $BUBBLE_MIN_WIDTH Then $iW = $BUBBLE_MIN_WIDTH
            ; Std.int(-w * 0.5) et Std.int(w * 0.5) : troncature vers zero.
            $aBox[$BUBBLE_LAYOUT_X] = Int(-$iW / 2)
            Local $iTailX = Int($iW / 2)
            Local $iTailBaseY = $iH, $iTailTipY = $iH + $BUBBLE_TAIL_H
            If $bBelow Then
                ; Symetrique de la pointe par rapport a la tete, glissement compris
                ; (vers le haut : la position de depart est plus basse d'autant).
                Local $iSlide = BubbleStyle_SlidePx($iKind)
                Local $iTipAboveY = $aBox[$BUBBLE_LAYOUT_Y] + $iTailTipY + $iSlide
                Local $iTipBelowY = 2 * $iHeadY * $BUBBLE_HEAD_WORLD_SCALE - $iTipAboveY
                $aBox[$BUBBLE_LAYOUT_Y] = $iTipBelowY + $BUBBLE_TAIL_H + $iSlide
                $iTailBaseY = 0
                $iTailTipY = -$BUBBLE_TAIL_H
            EndIf
            $aBox[$BUBBLE_LAYOUT_TAIL_X1] = $iTailX
            $aBox[$BUBBLE_LAYOUT_TAIL_Y1] = $iTailBaseY
            $aBox[$BUBBLE_LAYOUT_TAIL_X2] = $iTailX + $BUBBLE_TAIL_W
            $aBox[$BUBBLE_LAYOUT_TAIL_Y2] = $iTailBaseY
            $aBox[$BUBBLE_LAYOUT_TAIL_X3] = $iTailX + Int($BUBBLE_TAIL_W / 2)
            $aBox[$BUBBLE_LAYOUT_TAIL_Y3] = $iTailTipY
    EndSwitch
    $aBox[$BUBBLE_LAYOUT_W] = $iW
    $aBox[$BUBBLE_LAYOUT_H] = $iH
    Return $aBox
EndFunc

; Bord haut de la bulle posee au-dessus, halo compris et glissement fini,
; relativement au point du sprite.
Func BubbleStyle_AboveTop($iKind, $iTextW, $iTextH, $iHeadY)
    Local $aBox = BubbleStyle_Layout($iKind, $iTextW, $iTextH, $iHeadY, False)
    Return $aBox[$BUBBLE_LAYOUT_Y] + BubbleStyle_SlidePx($iKind) - $BUBBLE_HALO_PX
EndFunc

; Bord bas de la bulle posee dessous, halo compris et glissement fini.
Func BubbleStyle_BelowBottom($iKind, $iTextW, $iTextH, $iHeadY)
    Local $aBox = BubbleStyle_Layout($iKind, $iTextW, $iTextH, $iHeadY, False, True)
    Return $aBox[$BUBBLE_LAYOUT_Y] + $aBox[$BUBBLE_LAYOUT_H] - BubbleStyle_SlidePx($iKind) + $BUBBLE_HALO_PX
EndFunc

; De quel cote poser la bulle ? $bBelow : son cote actuel. $iAboveTop et
; $iBelowBottom : les bords ci-dessus, en pixels de la vue, haute de $iViewH.
; ambiant, sur le cote du personnage, ne se retourne pas.
Func BubbleStyle_PickBelow($iKind, $bBelow, $iAboveTop, $iBelowBottom, $iViewH)
    If $iKind = $BUBBLE_KIND_AMBIANT Then Return False
    If $iBelowBottom > $iViewH Then Return False
    If $bBelow Then Return ($iAboveTop < $BUBBLE_RETURN_ABOVE_MARGIN)
    Return ($iAboveTop < 0)
EndFunc

; ============================================================================
; Animation (courbes de Tweenie, cf. Tween_Interpolate)
; ============================================================================

Func BubbleStyle_Bezier($fT, $fP1, $fP2)
    Local $fU = 1 - $fT
    Return 3 * $fT * $fU * $fU * $fP1 + 3 * $fT * $fT * $fU * $fP2 + $fT * $fT * $fT
EndFunc

Func BubbleStyle_EaseOut($fT)
    If $fT <= 0 Then Return 0
    If $fT >= 1 Then Return 1
    Return BubbleStyle_Bezier($fT, 0.5, 1)
EndFunc

Func BubbleStyle_EaseIn($fT)
    If $fT <= 0 Then Return 0
    If $fT >= 1 Then Return 1
    Return BubbleStyle_Bezier($fT, 0, 0.5)
EndFunc

; Opacite $fAppearMs apres l'apparition et $fFadeMs apres le debut de la
; disparition (< 0 : elle n'a pas commence).
Func BubbleStyle_Alpha($fAppearMs, $fFadeMs)
    Local $fAlpha = BubbleStyle_EaseOut($fAppearMs / $BUBBLE_APPEAR_MS)
    If $fFadeMs >= 0 Then $fAlpha *= (1 - BubbleStyle_EaseIn($fFadeMs / $BUBBLE_FADE_OUT_MS))
    Return $fAlpha
EndFunc

; Amplitude du glissement d'apparition.
Func BubbleStyle_SlidePx($iKind)
    If $iKind = $BUBBLE_KIND_EVENT Then Return $BUBBLE_EVENT_SLIDE_PX
    Return $BUBBLE_SLIDE_PX
EndFunc

; Glissement vers la tete, en pixels entiers (fl_pixel) : vers le bas, ou vers le
; haut pour une bulle posee sous le personnage.
Func BubbleStyle_SlideY($iKind, $fAppearMs, $bBelow = False)
    Local $iSlide = BubbleStyle_SlidePx($iKind)
    If $bBelow Then $iSlide = -$iSlide
    Return Round($iSlide * BubbleStyle_EaseOut($fAppearMs / $BUBBLE_APPEAR_MS))
EndFunc

; La bulle a-t-elle fini de disparaitre ?
Func BubbleStyle_IsFadedOut($fFadeMs)
    Return ($fFadeMs >= $BUBBLE_FADE_OUT_MS)
EndFunc
