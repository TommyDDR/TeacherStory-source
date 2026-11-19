#include-once

; ============================================================================
; Bulles de dialogue (issue #1309)
; ----------------------------------------------------------------------------
; Seul endroit ou se dessinent les bulles des personnages : James, les eleves,
; l'assistant, Skully, le livreur, l'infirmiere, Einstein, Peggy et Eddy. Les
; regles (couleurs, geometrie, fondus) sont dans BubbleStyleRules.au3.
;
; Plan d'affichage. Dans l'original, toutes les bulles vivent dans gscroller
; (DP_SCROLLERS) : au-dessus du monde, de son focus, de son obscurite et des
; bandes cinema, mais SOUS l'interface (DP_INTERF) et sous fx.crossFade.
; SpeechBubble_DrawAll est donc appele une seule fois par frame, apres les
; voiles de la scene et avant le HUD (RenderOutGameUi_DrawGameView).
;
; Une bulle par personnage, comme Iso.bubbles : chaque personnage a un
; identifiant ("teacher", "student:3", ...). Une nouvelle bulle du meme
; personnage remplace la precedente sans fondu (say, ambiant et event vident
; bubbles avant de poser la leur), plusieurs personnages parlent en meme temps.
;
; Proprietaires. Chaque module garde son texte et sa duree ; a chaque frame,
; DrawAll appelle ses fonctions de soumission ($g_aSpeechBubbleSubmitters), qui
; declarent la bulle tant qu'elle vit (SpeechBubble_Submit). Une bulle qui n'est
; plus declaree part dans son fondu de 500 ms (le delayer de l'original) ;
; SpeechBubble_Kill l'efface d'un coup (say() sans texte).
;
; Chaque declaration porte un tampon (SpeechBubble_NewStamp, ou le TimerInit du
; proprietaire) : deux proprietaires d'un meme personnage (la replique et le nom
; d'attaque d'un eleve) se departagent ainsi, la plus recente l'emporte et
; l'ancienne ne revient pas.
;
; La bulle est cuite dans un bitmap a son changement de contenu, puis blittee
; a chaque frame avec son opacite et son glissement.
; ============================================================================

; Fonctions de soumission, appelees dans cet ordre a chaque frame.
Global Const $g_aSpeechBubbleSubmitters[10] = [ _
        "TeacherCutscene_SubmitSayBubble", _
        "StudentAttacks_SubmitPopupBubble", _
        "StudentSay_SubmitBubbles", _
        "AssistVisual_SubmitSayBubble", _
        "DecorFx_SubmitSkullySayBubble", _
        "Livreur_SubmitSayBubble", _
        "HomeMedic_SubmitSayBubble", _
        "StaffRoom_SubmitEinsteinSayBubble", _
        "StaffRoom_SubmitPeggySayBubble", _
        "StaffRoom_SubmitEddySayBubble"]

; Marge autour de la bulle dans son bitmap : la place des halos.
Global Const $SPEECH_BUBBLE_MARGIN = 3

Global Enum $SB_ID = 0, $SB_STAMP, $SB_KEY, $SB_KIND, $SB_TEXT, $SB_SPEECH, $SB_BG, $SB_LEFT, $SB_WRAP, _
        $SB_X, $SB_Y, $SB_HEAD_Y, $SB_APPEAR, $SB_FADE, $SB_FRAME, $SB_BMP, $SB_OX, $SB_OY, $SB_BW, $SB_BH, $SB_FIELDS

Global $g_aSpeechBubbles[0][$SB_FIELDS]
Global $g_iSpeechBubbleFrame = 0
Global $g_iSpeechBubbleStampSeq = 0
; Dernier tampon affiche par personnage (cle chaine).
Global $g_mSpeechBubbleLastStamp[]

;--- API ---------------------------------------------------------------------

; Tampon d'une nouvelle replique : croissant, commun a tous les proprietaires
; qui le demandent.
Func SpeechBubble_NewStamp()
    $g_iSpeechBubbleStampSeq += 1
    Return $g_iSpeechBubbleStampSeq
EndFunc

; Declare la bulle de $sId pour cette frame. $iSpriteX/$iSpriteY : point du
; sprite du personnage, en pixels de la vue de jeu. $iBgRgb < 0 : fond par
; defaut du type ($iSpeechRgb pour say). $bInClass : resserre l'ambiance.
Func SpeechBubble_Submit($sId, $iStamp, $iKind, $sText, $iSpeechRgb, $iBgRgb, $bLeft, $bInClass, _
        $iSpriteX, $iSpriteY, $iHeadY)
    If $sText = "" Then Return
    Local $sKeyId = String($sId)
    If MapExists($g_mSpeechBubbleLastStamp, $sKeyId) And $iStamp < $g_mSpeechBubbleLastStamp[$sKeyId] Then Return
    $g_mSpeechBubbleLastStamp[$sKeyId] = $iStamp

    Local $iWrap = BubbleStyle_WrapWidth($iKind, $bInClass)
    Local $sKey = $iKind & "|" & $iSpeechRgb & "|" & $iBgRgb & "|" & ($bLeft ? 1 : 0) & "|" & $iWrap & "|" & $iHeadY & "|" & $sText

    Local $i = SpeechBubble__Find($sKeyId)
    If $i >= 0 And $g_aSpeechBubbles[$i][$SB_STAMP] <> $iStamp Then
        ; Nouvelle replique : l'ancienne bulle s'efface sans fondu, la nouvelle
        ; passe au premier plan (ajoutee la derniere a gscroller).
        SpeechBubble__Remove($i)
        $i = -1
    EndIf
    If $i < 0 Then
        $i = UBound($g_aSpeechBubbles)
        ReDim $g_aSpeechBubbles[$i + 1][$SB_FIELDS]
        $g_aSpeechBubbles[$i][$SB_ID] = $sKeyId
        $g_aSpeechBubbles[$i][$SB_STAMP] = $iStamp
        $g_aSpeechBubbles[$i][$SB_KEY] = ""
        $g_aSpeechBubbles[$i][$SB_APPEAR] = TimerInit()
        $g_aSpeechBubbles[$i][$SB_BMP] = 0
    EndIf
    ; Encore declaree : pas de fondu de sortie.
    $g_aSpeechBubbles[$i][$SB_FADE] = 0
    $g_aSpeechBubbles[$i][$SB_FRAME] = $g_iSpeechBubbleFrame
    $g_aSpeechBubbles[$i][$SB_X] = Int($iSpriteX)
    $g_aSpeechBubbles[$i][$SB_Y] = Int($iSpriteY)
    If Not ($g_aSpeechBubbles[$i][$SB_KEY] == $sKey) Then
        ; Meme replique, habillage change (fond pose apres le texte) : recuite.
        SpeechBubble__DisposeBitmap($i)
        $g_aSpeechBubbles[$i][$SB_KEY] = $sKey
        $g_aSpeechBubbles[$i][$SB_KIND] = $iKind
        $g_aSpeechBubbles[$i][$SB_TEXT] = $sText
        $g_aSpeechBubbles[$i][$SB_SPEECH] = $iSpeechRgb
        $g_aSpeechBubbles[$i][$SB_BG] = $iBgRgb
        $g_aSpeechBubbles[$i][$SB_LEFT] = $bLeft
        $g_aSpeechBubbles[$i][$SB_WRAP] = $iWrap
        $g_aSpeechBubbles[$i][$SB_HEAD_Y] = $iHeadY
    EndIf
EndFunc

; say() / ambiant() sans texte : la bulle de $sId disparait sur-le-champ.
Func SpeechBubble_Kill($sId)
    Local $i = SpeechBubble__Find(String($sId))
    If $i >= 0 Then SpeechBubble__Remove($i)
EndFunc

; Toutes les bulles dont l'identifiant commence par $sPrefix (« student: »).
Func SpeechBubble_KillPrefix($sPrefix)
    For $i = UBound($g_aSpeechBubbles) - 1 To 0 Step -1
        If StringLeft($g_aSpeechBubbles[$i][$SB_ID], StringLen($sPrefix)) == $sPrefix Then SpeechBubble__Remove($i)
    Next
EndFunc

; Changement de scene : plus aucune bulle.
Func SpeechBubble_Reset()
    For $i = 0 To UBound($g_aSpeechBubbles) - 1
        SpeechBubble__DisposeBitmap($i)
    Next
    ReDim $g_aSpeechBubbles[0][$SB_FIELDS]
    Local $mEmpty[]
    $g_mSpeechBubbleLastStamp = $mEmpty
EndFunc

Func SpeechBubble_DisposeAll()
    SpeechBubble_Reset()
EndFunc

; Une frame : les proprietaires declarent leurs bulles, puis toutes sont
; dessinees dans l'ordre de leur apparition.
Func SpeechBubble_DrawAll($hGraphics)
    If $hGraphics = 0 Then Return
    $g_iSpeechBubbleFrame += 1
    For $i = 0 To UBound($g_aSpeechBubbleSubmitters) - 1
        Call($g_aSpeechBubbleSubmitters[$i])
    Next

    Local $i = 0
    While $i < UBound($g_aSpeechBubbles)
        If $g_aSpeechBubbles[$i][$SB_FRAME] <> $g_iSpeechBubbleFrame And $g_aSpeechBubbles[$i][$SB_FADE] = 0 Then
            $g_aSpeechBubbles[$i][$SB_FADE] = TimerInit()
        EndIf
        Local $fFadeMs = -1
        If $g_aSpeechBubbles[$i][$SB_FADE] <> 0 Then $fFadeMs = TimerDiff($g_aSpeechBubbles[$i][$SB_FADE])
        If BubbleStyle_IsFadedOut($fFadeMs) Then
            SpeechBubble__Remove($i)
            ContinueLoop
        EndIf
        SpeechBubble__DrawEntry($hGraphics, $i, $fFadeMs)
        $i += 1
    WEnd
EndFunc

;--- Interne -----------------------------------------------------------------

Func SpeechBubble__Find($sId)
    For $i = 0 To UBound($g_aSpeechBubbles) - 1
        If $g_aSpeechBubbles[$i][$SB_ID] == $sId Then Return $i
    Next
    Return -1
EndFunc

Func SpeechBubble__DisposeBitmap($i)
    If $g_aSpeechBubbles[$i][$SB_BMP] <> 0 Then _GDIPlus_BitmapDispose($g_aSpeechBubbles[$i][$SB_BMP])
    $g_aSpeechBubbles[$i][$SB_BMP] = 0
EndFunc

Func SpeechBubble__Remove($iIndex)
    SpeechBubble__DisposeBitmap($iIndex)
    Local $iCount = UBound($g_aSpeechBubbles)
    For $i = $iIndex To $iCount - 2
        For $c = 0 To $SB_FIELDS - 1
            $g_aSpeechBubbles[$i][$c] = $g_aSpeechBubbles[$i + 1][$c]
        Next
    Next
    ReDim $g_aSpeechBubbles[$iCount - 1][$SB_FIELDS]
EndFunc

Func SpeechBubble__DrawEntry($hGraphics, $i, $fFadeMs)
    If $g_aSpeechBubbles[$i][$SB_BMP] = 0 Then SpeechBubble__Bake($hGraphics, $i)
    If $g_aSpeechBubbles[$i][$SB_BMP] = 0 Then Return
    Local $fAppearMs = TimerDiff($g_aSpeechBubbles[$i][$SB_APPEAR])
    Local $fAlpha = BubbleStyle_Alpha($fAppearMs, $fFadeMs)
    If $fAlpha <= 0 Then Return
    Local $iX = $g_aSpeechBubbles[$i][$SB_X] + $g_aSpeechBubbles[$i][$SB_OX]
    Local $iY = $g_aSpeechBubbles[$i][$SB_Y] + $g_aSpeechBubbles[$i][$SB_OY] _
            + BubbleStyle_SlideY($g_aSpeechBubbles[$i][$SB_KIND], $fAppearMs)
    Render_DrawImageWithAlphaToGraphics($hGraphics, $g_aSpeechBubbles[$i][$SB_BMP], $iX, $iY, _
            $g_aSpeechBubbles[$i][$SB_BW], $g_aSpeechBubbles[$i][$SB_BH], $fAlpha)
EndFunc

; Cuit la bulle $i : halo, fond, pointe et texte, a pleine opacite.
Func SpeechBubble__Bake($hMeasureGfx, $i)
    Local $iKind = $g_aSpeechBubbles[$i][$SB_KIND]
    Local $iSpeech = $g_aSpeechBubbles[$i][$SB_SPEECH]
    Local $iBgArg = $g_aSpeechBubbles[$i][$SB_BG]
    Local $iTextArgb = BitOR(0xFF000000, BubbleStyle_TextRgb($iKind, $iSpeech, $iBgArg))
    Local $iBgArgb = BitOR(0xFF000000, BubbleStyle_BgRgb($iKind, $iSpeech, $iBgArg))

    ; Texte : decoupe, enroulement, mesure (police du jeu).
    Local $aSegs = Render_ParseColorMarkup($g_aSpeechBubbles[$i][$SB_TEXT], $iTextArgb)
    $aSegs = Render_SplitSegmentsOnInlineTokens($aSegs)
    If $g_aSpeechBubbles[$i][$SB_WRAP] > 0 Then
        $aSegs = Render_WrapColorMarkupSegments($hMeasureGfx, $aSegs, $g_aSpeechBubbles[$i][$SB_WRAP], True)
    EndIf
    Local $iLineH = 12
    Local $aRef = Render_MeasureSmallText($hMeasureGfx, "Ag", $FONT_SMALL)
    If IsArray($aRef) Then $iLineH = Int($aRef[1]) - 2 * $SMALL_TEXT_PADDING_Y
    If $iLineH < 1 Then $iLineH = 12
    Local $iSegCount = UBound($aSegs)
    Local $iLines = 1
    For $s = 0 To $iSegCount - 1
        If Int($aSegs[$s][0]) + 1 > $iLines Then $iLines = Int($aSegs[$s][0]) + 1
    Next
    Local $aLineW[$iLines]
    For $s = 0 To $iSegCount - 1
        $aLineW[Int($aSegs[$s][0])] += Render_MeasureSimplePopupSegmentWidth($hMeasureGfx, $aSegs[$s][2], True)
    Next
    Local $iTextW = 0
    For $l = 0 To $iLines - 1
        If $aLineW[$l] > $iTextW Then $iTextW = $aLineW[$l]
    Next
    Local $iTextH = $iLines * $iLineH

    Local $aBox = BubbleStyle_Layout($iKind, $iTextW, $iTextH, $g_aSpeechBubbles[$i][$SB_HEAD_Y], $g_aSpeechBubbles[$i][$SB_LEFT])

    ; Boite englobante (fond + pointe), halos compris.
    Local $iMinX = $aBox[$BUBBLE_LAYOUT_X], $iMinY = $aBox[$BUBBLE_LAYOUT_Y]
    Local $iMaxX = $iMinX + $aBox[$BUBBLE_LAYOUT_W], $iMaxY = $iMinY + $aBox[$BUBBLE_LAYOUT_H]
    For $p = 0 To 2
        Local $iPx = $aBox[$BUBBLE_LAYOUT_X] + $aBox[$BUBBLE_LAYOUT_TAIL_X1 + 2 * $p]
        Local $iPy = $aBox[$BUBBLE_LAYOUT_Y] + $aBox[$BUBBLE_LAYOUT_TAIL_Y1 + 2 * $p]
        If $iPx < $iMinX Then $iMinX = $iPx
        If $iPx > $iMaxX Then $iMaxX = $iPx
        If $iPy < $iMinY Then $iMinY = $iPy
        If $iPy > $iMaxY Then $iMaxY = $iPy
    Next
    Local $iOX = $iMinX - $SPEECH_BUBBLE_MARGIN
    Local $iOY = $iMinY - $SPEECH_BUBBLE_MARGIN
    Local $iBW = $iMaxX - $iMinX + 2 * $SPEECH_BUBBLE_MARGIN
    Local $iBH = $iMaxY - $iMinY + 2 * $SPEECH_BUBBLE_MARGIN

    Local $hGfx = 0
    Local $hBmp = Render_CreateOffscreenBitmap($iBW, $iBH, $hGfx)
    If $hBmp = 0 Then Return
    ; Formes sans lissage : la scene de l'original tourne en StageQuality.LOW.
    Render_ConfigurePixelArtGraphics($hGfx)

    ; Origine du fond dans le bitmap.
    Local $iRx = $aBox[$BUBBLE_LAYOUT_X] - $iOX
    Local $iRy = $aBox[$BUBBLE_LAYOUT_Y] - $iOY
    Local $hPath = SpeechBubble__CreateShapePath($aBox, $iRx, $iRy)
    If $hPath <> 0 Then
        SpeechBubble__DrawGlow($hGfx, $hPath, $iBW, $iBH, $iKind)
        If $iKind = $BUBBLE_KIND_EVENT Then
            ; GlowFilter(0xffffff, 1, 2, 2, 10, 1, true) : liseré blanc interieur.
            Local $hWhite = Render_GetSolidBrush(0xFFFFFFFF)
            _GDIPlus_GraphicsFillPath($hGfx, $hPath, $hWhite)
            Local $hInner = SpeechBubble__CreateInnerPath($aBox, $iRx, $iRy)
            If $hInner <> 0 Then
                _GDIPlus_GraphicsFillPath($hGfx, $hInner, Render_GetSolidBrush($iBgArgb))
                _GDIPlus_PathDispose($hInner)
            EndIf
        Else
            _GDIPlus_GraphicsFillPath($hGfx, $hPath, Render_GetSolidBrush($iBgArgb))
        EndIf
        _GDIPlus_PathDispose($hPath)
    EndIf

    ; Ombre du texte, puis le texte.
    Local $iShadowRgb = 0, $fShadowAlpha = 0, $iShadowDy = 0
    BubbleStyle_TextShadow($iKind, $iShadowRgb, $fShadowAlpha, $iShadowDy)
    Local $iTx = $iRx + $aBox[$BUBBLE_LAYOUT_TEXT_X]
    Local $iTy = $iRy + $aBox[$BUBBLE_LAYOUT_TEXT_Y]
    If $iKind = $BUBBLE_KIND_SAY Then
        ; DropShadowFilter(1, 90, ..., blurX 2, blurY 0) : l'ombre s'etale d'un
        ; pixel de chaque cote.
        SpeechBubble__DrawText($hGfx, $aSegs, $aLineW, $iLineH, $iTx - 1, $iTy + $iShadowDy, SpeechBubble__Argb($iShadowRgb, $fShadowAlpha / 4))
        SpeechBubble__DrawText($hGfx, $aSegs, $aLineW, $iLineH, $iTx + 1, $iTy + $iShadowDy, SpeechBubble__Argb($iShadowRgb, $fShadowAlpha / 4))
        SpeechBubble__DrawText($hGfx, $aSegs, $aLineW, $iLineH, $iTx, $iTy + $iShadowDy, SpeechBubble__Argb($iShadowRgb, $fShadowAlpha / 2))
    Else
        SpeechBubble__DrawText($hGfx, $aSegs, $aLineW, $iLineH, $iTx, $iTy + $iShadowDy, SpeechBubble__Argb($iShadowRgb, $fShadowAlpha))
    EndIf
    SpeechBubble__DrawText($hGfx, $aSegs, $aLineW, $iLineH, $iTx, $iTy, 0)
    _GDIPlus_GraphicsDispose($hGfx)

    $g_aSpeechBubbles[$i][$SB_BMP] = $hBmp
    $g_aSpeechBubbles[$i][$SB_OX] = $iOX
    $g_aSpeechBubbles[$i][$SB_OY] = $iOY
    $g_aSpeechBubbles[$i][$SB_BW] = $iBW
    $g_aSpeechBubbles[$i][$SB_BH] = $iBH
    Render_RegisterDisposer("SpeechBubble_DisposeAll")
EndFunc

Func SpeechBubble__Argb($iRgb, $fAlpha)
    Local $iA = Round($fAlpha * 255)
    If $iA < 0 Then $iA = 0
    If $iA > 255 Then $iA = 255
    Return BitOR(BitShift($iA, -24), BitAND($iRgb, 0xFFFFFF))
EndFunc

; Fond et pointe, a l'origine ($iRx, $iRy) du bitmap. drawRoundRect(..., 3, 3)
; de say et d'ambiant : en StageQuality.LOW, un rayon de 1,5 px laisse le centre
; de chaque pixel de coin dans la forme, le rectangle reste plein.
Func SpeechBubble__CreateShapePath(ByRef $aBox, $iRx, $iRy)
    Local $hPath = _GDIPlus_PathCreate()
    If $hPath = 0 Then Return 0
    _GDIPlus_PathAddRectangle($hPath, $iRx, $iRy, $aBox[$BUBBLE_LAYOUT_W], $aBox[$BUBBLE_LAYOUT_H])
    Local $aTail[4][2] = [[3, 0], _
            [$iRx + $aBox[$BUBBLE_LAYOUT_TAIL_X1], $iRy + $aBox[$BUBBLE_LAYOUT_TAIL_Y1]], _
            [$iRx + $aBox[$BUBBLE_LAYOUT_TAIL_X2], $iRy + $aBox[$BUBBLE_LAYOUT_TAIL_Y2]], _
            [$iRx + $aBox[$BUBBLE_LAYOUT_TAIL_X3], $iRy + $aBox[$BUBBLE_LAYOUT_TAIL_Y3]]]
    _GDIPlus_PathAddPolygon($hPath, $aTail)
    Return $hPath
EndFunc

; Interieur de la bulle d'evenement, un pixel en retrait de son bord.
Func SpeechBubble__CreateInnerPath(ByRef $aBox, $iRx, $iRy)
    Local $hPath = _GDIPlus_PathCreate()
    If $hPath = 0 Then Return 0
    _GDIPlus_PathAddRectangle($hPath, $iRx + 1, $iRy + 1, $aBox[$BUBBLE_LAYOUT_W] - 2, $aBox[$BUBBLE_LAYOUT_H] - 2)
    Local $iX1 = $iRx + $aBox[$BUBBLE_LAYOUT_TAIL_X1], $iY1 = $iRy + $aBox[$BUBBLE_LAYOUT_TAIL_Y1]
    Local $iX2 = $iRx + $aBox[$BUBBLE_LAYOUT_TAIL_X2]
    Local $iX3 = $iRx + $aBox[$BUBBLE_LAYOUT_TAIL_X3], $iY3 = $iRy + $aBox[$BUBBLE_LAYOUT_TAIL_Y3]
    Local $aTail[4][2] = [[3, 0], [$iX1 + 1, $iY1 - 1], [$iX2 - 1, $iY1 - 1], [$iX3, $iY3 - 1.5]]
    _GDIPlus_PathAddPolygon($hPath, $aTail)
    Return $hPath
EndFunc

; Halos de la bulle, sous son fond. GlowFilter de flou 2 en qualite 1 : un pixel
; autour de la forme, a pleine force sur les cotes, a demi-force aux coins.
;   say, ambiant : GlowFilter(0x323C5A, 0.8, 2, 2, 2) du wrapper ;
;   event : GlowFilter(0x0, 0.8, 2, 2, 10) sur la bulle, puis le halo du
;   wrapper autour de ce liseré noir.
; Les decalages sont poses en copie brute, du plus lointain au plus proche :
; chaque pixel garde l'opacite de l'anneau le plus proche, sans cumul.
Func SpeechBubble__DrawGlow($hGfx, $hPath, $iW, $iH, $iKind)
    Local $hRingGfx = 0
    Local $hRing = Render_CreateOffscreenBitmap($iW, $iH, $hRingGfx)
    If $hRing = 0 Then Return
    Render_ConfigurePixelArtGraphics($hRingGfx)
    _GDIPlus_GraphicsSetCompositingMode($hRingGfx, 1)

    Local $iGlowNear = SpeechBubble__Argb($BUBBLE_GLOW_RGB, $BUBBLE_GLOW_ALPHA)
    Local $iGlowCorner = SpeechBubble__Argb($BUBBLE_GLOW_RGB, $BUBBLE_GLOW_ALPHA / 2)
    If $iKind = $BUBBLE_KIND_EVENT Then
        ; Halo du wrapper, un pixel au-dela du liseré noir (opacite 0,8 x 0,8).
        Local $iFar = SpeechBubble__Argb($BUBBLE_GLOW_RGB, $BUBBLE_GLOW_ALPHA * $BUBBLE_GLOW_ALPHA)
        Local $iFarCorner = SpeechBubble__Argb($BUBBLE_GLOW_RGB, $BUBBLE_GLOW_ALPHA * $BUBBLE_GLOW_ALPHA / 2)
        Local $aFarCorners[8][2] = [[-2, -1], [-2, 1], [2, -1], [2, 1], [-1, -2], [1, -2], [-1, 2], [1, 2]]
        SpeechBubble__FillOffsets($hRingGfx, $hPath, $aFarCorners, $iFarCorner)
        Local $aFar[4][2] = [[-2, 0], [2, 0], [0, -2], [0, 2]]
        SpeechBubble__FillOffsets($hRingGfx, $hPath, $aFar, $iFar)
        ; Liseré noir a 0,8 (force 10 : coins pleins), sur le halo du wrapper.
        Local $iBlackOnGlow = SpeechBubble__BlendOver(0x000000, $BUBBLE_GLOW_ALPHA, $BUBBLE_GLOW_RGB, $BUBBLE_GLOW_ALPHA)
        Local $aNear[8][2] = [[-1, -1], [1, -1], [-1, 1], [1, 1], [-1, 0], [1, 0], [0, -1], [0, 1]]
        SpeechBubble__FillOffsets($hRingGfx, $hPath, $aNear, $iBlackOnGlow)
    Else
        Local $aCorners[4][2] = [[-1, -1], [1, -1], [-1, 1], [1, 1]]
        SpeechBubble__FillOffsets($hRingGfx, $hPath, $aCorners, $iGlowCorner)
        Local $aSides[4][2] = [[-1, 0], [1, 0], [0, -1], [0, 1]]
        SpeechBubble__FillOffsets($hRingGfx, $hPath, $aSides, $iGlowNear)
    EndIf
    _GDIPlus_GraphicsDispose($hRingGfx)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $hRing, 0, 0, $iW, $iH)
    _GDIPlus_BitmapDispose($hRing)
EndFunc

Func SpeechBubble__FillOffsets($hGfx, $hPath, ByRef $aOffsets, $iArgb)
    Local $hBrush = Render_GetSolidBrush($iArgb)
    For $k = 0 To UBound($aOffsets) - 1
        _GDIPlus_GraphicsTranslateTransform($hGfx, $aOffsets[$k][0], $aOffsets[$k][1])
        _GDIPlus_GraphicsFillPath($hGfx, $hPath, $hBrush)
        _GDIPlus_GraphicsResetTransform($hGfx)
    Next
EndFunc

; Couleur ARGB de $iTopRgb (opacite $fTopA) posee sur $iBottomRgb ($fBottomA).
Func SpeechBubble__BlendOver($iTopRgb, $fTopA, $iBottomRgb, $fBottomA)
    Local $fA = $fTopA + $fBottomA * (1 - $fTopA)
    If $fA <= 0 Then Return 0
    Local $iOut = 0
    For $iShift = 0 To 16 Step 8
        Local $iT = BitAND(BitShift($iTopRgb, $iShift), 0xFF)
        Local $iB = BitAND(BitShift($iBottomRgb, $iShift), 0xFF)
        Local $iC = Round(($iT * $fTopA + $iB * $fBottomA * (1 - $fTopA)) / $fA)
        $iOut = BitOR($iOut, BitShift($iC, -$iShift))
    Next
    Return SpeechBubble__Argb($iOut, $fA)
EndFunc

; Lignes du texte depuis ($iX, $iY). $iColor <> 0 : toutes les lignes dans
; cette couleur (ombre), icones omises.
Func SpeechBubble__DrawText($hGfx, ByRef $aSegs, ByRef $aLineW, $iLineH, $iX, $iY, $iColor)
    For $l = 0 To UBound($aLineW) - 1
        Local $iCursorX = $iX
        Local $iLineTop = $iY + $l * $iLineH
        For $s = 0 To UBound($aSegs) - 1
            If Int($aSegs[$s][0]) <> $l Then ContinueLoop
            Local $sSeg = $aSegs[$s][2]
            If $sSeg = "" Then ContinueLoop
            Local $iSegW = Render_MeasureSimplePopupSegmentWidth($hGfx, $sSeg, True)
            If Render_GetInlineTokenIconWidth($sSeg) > 0 Then
                If $iColor = 0 Then Render_DrawInlineTokenIcon($hGfx, $sSeg, $iCursorX, _
                        $iLineTop + Int(($iLineH - Render_GetInlineTokenIconHeight($sSeg)) / 2))
            Else
                Local $iSegColor = ($iColor <> 0) ? $iColor : $aSegs[$s][1]
                Render_DrawSmallTextOnGraphics($hGfx, $sSeg, $iCursorX - $SMALL_TEXT_PADDING_X, $iLineTop - $SMALL_TEXT_PADDING_Y, _
                        $FONT_SMALL, $iSegColor, $iSegW + 2 * $SMALL_TEXT_PADDING_X, $iLineH + 2 * $SMALL_TEXT_PADDING_Y)
            EndIf
            $iCursorX += $iSegW
        Next
    Next
EndFunc
