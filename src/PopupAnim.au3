#include-once

; === Animation d'apparition / disparition des popups (issue #581) ===========
; Le rendu des popups est immediat (aucun etat persistant). Ce module ajoute, par
; popup identifiee par un id stable :
;   - un fade-in de $POPUP_FADE_MS ms (TOUTES les popups) ;
;   - pour les popups NON-HUD (a ancre/pointeur) : une montee de $POPUP_RISE_PX px
;     en ease-out pendant le fade-in, puis un fade-out de $POPUP_FADE_MS ms SANS
;     deplacement a la disparition ;
;   - pour les popups HUD (rectangulaires) : fade-in seul, disparition immediate.
;
; Deux familles de sites d'appel :
;   - Popup deja rendue dans un bitmap (cache maison) -> PopupAnim_BlitBitmap :
;     blit direct du bitmap emprunte avec alpha (+ montee/fade-out si non-HUD).
;   - Popup dessinee en immediat -> PopupAnim_BeginLayer / PopupAnim_EndLayer :
;     l'appelant dessine dans un calque transparent (taille de la cible) au lieu
;     du gfx reel ; EndLayer composite le calque avec le fade (+ montee/fade-out
;     si non-HUD). Le calque est conserve pour compositer le fade-out apres que
;     l'appelant a cesse de demander la popup.
;
; CALQUE REUTILISE (issue #1193). Une popup dessinee en immediat refaisait tout
; son dessin a chaque frame -- decoupe du texte, une mesure et un trace par mot,
; fond et bordure -- pour une image identique a celle de la frame d'avant :
; plusieurs millisecondes tant qu'une bulle de dialogue reste a l'ecran. Le
; calque portant deja cette image, l'appelant peut donner une CLE DE CONTENU :
;
;     Local $sKey = <tout ce qui determine le dessin : texte, ancre, couleurs>
;     If Not PopupAnim_ReuseLayer($hGfx, "mon_id", $sKey, False) Then
;         Local $hLayer = PopupAnim_BeginLayer($hGfx, "mon_id")
;         ... dessin ...
;         PopupAnim_EndLayer($hGfx, "mon_id", False, $sKey)
;     EndIf
;
; Tant que la cle ne change pas, ReuseLayer recompose le calque tel quel (fondu
; et montee compris) et rend True. La cle doit couvrir TOUT ce que lit le dessin
; : un parametre oublie fige l'ancienne image a l'ecran. Sans cle, rien ne
; change : le calque est redessine a chaque frame.
;
; Deux cibles de rendu coexistent (cf. RenderOutGameUi_DrawGameView) : le buffer
; logique et le bitmap "game view" (scene + HUD, dimensions/coords propres). Chaque
; entree memorise son gfx cible ; PopupAnim_DrawExpiring($hGfx) ne traite que les
; entrees de cette cible. Il est appele une fois par cible et par frame :
;   - dans DrawGameView (cible = game view) pour les popups en scene ;
;   - dans Render_Present (cible = buffer logique) pour les popups d'UI.
; PopupAnim_EndFrame() (Render_Present) fait avancer le compteur de frame une seule
; fois par frame. PopupAnim_Reset() vide tout au changement de scene.

; $PA_KEY : cle de contenu du calque ("" = aucune, calque non reutilisable).
; $PA_SCALE : agrandissement a la composition (infobulles agrandies des ecrans
; plein ecran, issue #1340) : le calque est dessine dans un ecran de base (ecran
; / zoom), SX..DY y sont exprimes, et la pose les multiplie.
Global Enum $PA_ID, $PA_STATE, $PA_ELAPSED, $PA_FADEOUT_FROM, $PA_IS_HUD, _
        $PA_LAST_FRAME, $PA_TARGET, $PA_OWNS, $PA_BMP, $PA_GFX, _
        $PA_SX, $PA_SY, $PA_W, $PA_H, $PA_DX, $PA_DY, $PA_KEY, $PA_SCALE, $PA_FIELDS

Global Const $PA_STATE_APPEARING = 0
Global Const $PA_STATE_VISIBLE = 1
Global Const $PA_STATE_DISAPPEARING = 2

; Etats renvoyes par PopupAnim_TargetAnimState (issue #698).
Global Const $PA_TARGET_NONE = 0
Global Const $PA_TARGET_ANIMATING = 1
Global Const $PA_TARGET_STEADY = 2

Global $g_aPopupAnim[0][$PA_FIELDS]
Global $g_iPopupAnimFrame = 1
; Zoom de l'ecran de base des popups en cours de dessin (ZoomedPage_BeginPopup,
; issue #1340) : la chrome y divise ses ancres, les entrees posees le retiennent.
Global $g_iPopupSpaceZoom = 1

; --- Entrees ----------------------------------------------------------------

Func PopupAnim__Find($sId)
    For $i = 0 To UBound($g_aPopupAnim) - 1
        If $g_aPopupAnim[$i][$PA_ID] = $sId Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func PopupAnim__Create($sId)
    Local $iN = UBound($g_aPopupAnim)
    ReDim $g_aPopupAnim[$iN + 1][$PA_FIELDS]
    $g_aPopupAnim[$iN][$PA_ID] = $sId
    $g_aPopupAnim[$iN][$PA_STATE] = $PA_STATE_APPEARING
    $g_aPopupAnim[$iN][$PA_ELAPSED] = 0
    $g_aPopupAnim[$iN][$PA_FADEOUT_FROM] = 0
    $g_aPopupAnim[$iN][$PA_IS_HUD] = False
    $g_aPopupAnim[$iN][$PA_LAST_FRAME] = $g_iPopupAnimFrame
    $g_aPopupAnim[$iN][$PA_TARGET] = 0
    $g_aPopupAnim[$iN][$PA_OWNS] = False
    $g_aPopupAnim[$iN][$PA_BMP] = 0
    $g_aPopupAnim[$iN][$PA_GFX] = 0
    $g_aPopupAnim[$iN][$PA_KEY] = ""
    $g_aPopupAnim[$iN][$PA_SCALE] = 1
    Return $iN
EndFunc

; Libere les handles GDI+ possedes par l'entree (calque). Ne touche pas un bitmap
; emprunte (blit direct : possede par l'appelant).
Func PopupAnim__DisposeEntry($i)
    If $g_aPopupAnim[$i][$PA_OWNS] Then
        If $g_aPopupAnim[$i][$PA_GFX] <> 0 Then
            _GDIPlus_GraphicsDispose($g_aPopupAnim[$i][$PA_GFX])
            $g_aPopupAnim[$i][$PA_GFX] = 0
        EndIf
        If $g_aPopupAnim[$i][$PA_BMP] <> 0 Then
            _GDIPlus_BitmapDispose($g_aPopupAnim[$i][$PA_BMP])
            $g_aPopupAnim[$i][$PA_BMP] = 0
        EndIf
    EndIf
EndFunc

; Retire une entree (swap avec la derniere) : l'ordre n'importe pas.
Func PopupAnim__Remove($i)
    PopupAnim__DisposeEntry($i)
    Local $iLast = UBound($g_aPopupAnim) - 1
    If $i <> $iLast Then
        For $f = 0 To $PA_FIELDS - 1
            $g_aPopupAnim[$i][$f] = $g_aPopupAnim[$iLast][$f]
        Next
    EndIf
    ReDim $g_aPopupAnim[$iLast][$PA_FIELDS]
EndFunc

; --- Progression du fade ----------------------------------------------------

Func PopupAnim__CurrentAlpha($i)
    Switch $g_aPopupAnim[$i][$PA_STATE]
        Case $PA_STATE_VISIBLE
            Return 1
        Case $PA_STATE_APPEARING
            Local $f = $g_aPopupAnim[$i][$PA_ELAPSED] / $POPUP_FADE_MS
            If $f > 1 Then $f = 1
            If $f < 0 Then $f = 0
            Return $f
        Case $PA_STATE_DISAPPEARING
            Local $fOut = 1 - ($g_aPopupAnim[$i][$PA_ELAPSED] / $POPUP_FADE_MS)
            If $fOut < 0 Then $fOut = 0
            Return $g_aPopupAnim[$i][$PA_FADEOUT_FROM] * $fOut
    EndSwitch
    Return 1
EndFunc

; Progression ease-out (0..1) de la montee, uniquement pendant l'apparition.
Func PopupAnim__AppearEase($i)
    Local $t = 1
    If $g_aPopupAnim[$i][$PA_STATE] = $PA_STATE_APPEARING Then
        $t = $g_aPopupAnim[$i][$PA_ELAPSED] / $POPUP_FADE_MS
        If $t > 1 Then $t = 1
        If $t < 0 Then $t = 0
    EndIf
    Return 1 - ((1 - $t) * (1 - $t))
EndFunc

; Fait avancer le fade-in de l'entree une fois pour la frame courante. Une entree
; revue alors qu'elle disparaissait repart en apparition depuis son alpha courant
; (pas de saut).
Func PopupAnim__AdvanceAppear($i)
    If $g_aPopupAnim[$i][$PA_STATE] = $PA_STATE_DISAPPEARING Then
        Local $fA = PopupAnim__CurrentAlpha($i)
        $g_aPopupAnim[$i][$PA_STATE] = $PA_STATE_APPEARING
        $g_aPopupAnim[$i][$PA_ELAPSED] = $fA * $POPUP_FADE_MS
    EndIf
    If $g_aPopupAnim[$i][$PA_STATE] = $PA_STATE_APPEARING Then
        $g_aPopupAnim[$i][$PA_ELAPSED] += $g_tEngine[$ENGINE_DELTA_MS]
        If $g_aPopupAnim[$i][$PA_ELAPSED] >= $POPUP_FADE_MS Then
            $g_aPopupAnim[$i][$PA_ELAPSED] = $POPUP_FADE_MS
            $g_aPopupAnim[$i][$PA_STATE] = $PA_STATE_VISIBLE
        EndIf
    EndIf
EndFunc

; --- Composition ------------------------------------------------------------

; Composite le bitmap de l'entree ($PA_BMP) dans son gfx cible : sous-rectangle
; source (SX,SY,W,H) -> destination (DX, DY+$iYOff) avec l'alpha donne.
Func PopupAnim__Composite($hGfx, $i, $fAlpha, $iYOff)
    Local $hBmp = $g_aPopupAnim[$i][$PA_BMP]
    If $hBmp = 0 Or $fAlpha <= 0.003 Then
        Return
    EndIf
    Local $iW = Int($g_aPopupAnim[$i][$PA_W])
    Local $iH = Int($g_aPopupAnim[$i][$PA_H])
    If $iW < 1 Or $iH < 1 Then
        Return
    EndIf
    Local $iSX = Int($g_aPopupAnim[$i][$PA_SX])
    Local $iSY = Int($g_aPopupAnim[$i][$PA_SY])
    Local $iScale = Int($g_aPopupAnim[$i][$PA_SCALE])
    If $iScale < 1 Then $iScale = 1
    Local $iDX = Int($g_aPopupAnim[$i][$PA_DX]) * $iScale
    Local $iDY = Int($g_aPopupAnim[$i][$PA_DY]) * $iScale + $iYOff
    Local $iDW = $iW * $iScale
    Local $iDH = $iH * $iScale

    If $fAlpha >= 0.997 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGfx, $hBmp, $iSX, $iSY, $iW, $iH, $iDX, $iDY, $iDW, $iDH)
        Return
    EndIf
    Local $hAttr = Render_ApplyFadeImageAttributes($fAlpha)
    If $hAttr = 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hGfx, $hBmp, $iSX, $iSY, $iW, $iH, $iDX, $iDY, $iDW, $iDH)
    Else
        _GDIPlus_GraphicsDrawImageRectRect($hGfx, $hBmp, $iSX, $iSY, $iW, $iH, $iDX, $iDY, $iDW, $iDH, $hAttr)
    EndIf
EndFunc

; Applique la marque "vue cette frame" + le fade-in, puis composite l'entree.
Func PopupAnim__Present($hGfx, $i, $bIsHud)
    $g_aPopupAnim[$i][$PA_IS_HUD] = $bIsHud
    $g_aPopupAnim[$i][$PA_TARGET] = $hGfx
    If $g_aPopupAnim[$i][$PA_LAST_FRAME] <> $g_iPopupAnimFrame Then
        PopupAnim__AdvanceAppear($i)
    EndIf
    $g_aPopupAnim[$i][$PA_LAST_FRAME] = $g_iPopupAnimFrame

    Local $fAlpha = PopupAnim__CurrentAlpha($i)
    Local $iYOff = 0
    If Not $bIsHud Then
        $iYOff = -Int($POPUP_RISE_PX * (1 - PopupAnim__AppearEase($i)))
    EndIf
    PopupAnim__Composite($hGfx, $i, $fAlpha, $iYOff)
EndFunc

; --- API : calque (popups dessinees en immediat) ----------------------------

; Renvoie le gfx d'un calque transparent (taille de la cible) ou dessiner la
; popup. En cas d'echec d'allocation, renvoie $hRealGfx (dessin direct, sans
; animation) et ne conserve pas d'entree.
Func PopupAnim_BeginLayer($hRealGfx, $sId)
    If $hRealGfx = 0 Then
        Return $hRealGfx
    EndIf
    Local $i = PopupAnim__Find($sId)
    If $i < 0 Then
        $i = PopupAnim__Create($sId)
    EndIf
    Local $iW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    ; Calque cree dans l'ecran de base d'une infobulle agrandie (issue #1340),
    ; plus petit que la cible : refait a la bonne taille.
    If $g_aPopupAnim[$i][$PA_GFX] <> 0 And $g_aPopupAnim[$i][$PA_OWNS] Then
        If _GDIPlus_ImageGetWidth($g_aPopupAnim[$i][$PA_BMP]) < $iW Or _GDIPlus_ImageGetHeight($g_aPopupAnim[$i][$PA_BMP]) < $iH Then
            PopupAnim__DisposeEntry($i)
        EndIf
    EndIf
    If $g_aPopupAnim[$i][$PA_GFX] = 0 Then
        Local $hGfx = 0
        Local $hBmp = Render_CreateOffscreenBitmap($iW, $iH, $hGfx)
        If $hBmp = 0 Then
            PopupAnim__Remove($i)
            Return $hRealGfx
        EndIf
        Render_ConfigurePixelArtGraphics($hGfx, False)
        $g_aPopupAnim[$i][$PA_OWNS] = True
        $g_aPopupAnim[$i][$PA_BMP] = $hBmp
        $g_aPopupAnim[$i][$PA_GFX] = $hGfx
        Render_RegisterDisposer("PopupAnim_DisposeAll")
    EndIf
    _GDIPlus_GraphicsClear($g_aPopupAnim[$i][$PA_GFX], 0x00000000)
    ; Le calque est efface : il ne porte plus le contenu de sa cle, jusqu'a ce
    ; que PopupAnim_EndLayer en pose une nouvelle.
    $g_aPopupAnim[$i][$PA_KEY] = ""
    Return $g_aPopupAnim[$i][$PA_GFX]
EndFunc

; Recompose le calque de la popup $sId sans le redessiner, si son contenu est
; celui de $sContentKey (pose par PopupAnim_EndLayer) et qu'il vise la meme
; cible. Rend True quand la popup est a l'ecran : l'appelant saute alors son
; dessin. False : il dessine comme d'habitude, entre BeginLayer et EndLayer.
Func PopupAnim_ReuseLayer($hRealGfx, $sId, $sContentKey, $bIsHud)
    If $hRealGfx = 0 Or $sContentKey == "" Then
        Return False
    EndIf
    Local $i = PopupAnim__Find($sId)
    If $i < 0 Then
        Return False
    EndIf
    ; Un bitmap emprunte (PopupAnim_BlitBitmap) n'est pas un calque.
    If Not $g_aPopupAnim[$i][$PA_OWNS] Or $g_aPopupAnim[$i][$PA_GFX] = 0 Then
        Return False
    EndIf
    If $g_aPopupAnim[$i][$PA_TARGET] <> $hRealGfx Or Not ($g_aPopupAnim[$i][$PA_KEY] == $sContentKey) Then
        Return False
    EndIf
    If Int($g_aPopupAnim[$i][$PA_SCALE]) <> $g_iPopupSpaceZoom Then
        Return False
    EndIf
    PopupAnim__Present($hRealGfx, $i, $bIsHud)
    Return True
EndFunc

; Composite le calque de la popup avec fade (+ montee si non-HUD). Le bounding box
; a compositer est lu dans $g_iPopupBounds* (rapporte par le dessin : chrome ou
; appelant). $bIsHud = True : fade-in seul, pas de montee, disparition immediate.
; $sContentKey : cle du contenu qui vient d'etre dessine, pour PopupAnim_ReuseLayer
; ("" = calque redessine a chaque frame, comme avant).
Func PopupAnim_EndLayer($hRealGfx, $sId, $bIsHud, $sContentKey = "")
    Local $i = PopupAnim__Find($sId)
    If $i < 0 Or $g_aPopupAnim[$i][$PA_GFX] = 0 Then
        Return ; secours : la popup a ete dessinee directement, rien a compositer
    EndIf

    ; Clamp du bounding box a la zone de la cible.
    Local $iMaxW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iMaxH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iBX = Int($g_iPopupBoundsX)
    Local $iBY = Int($g_iPopupBoundsY)
    Local $iBW = Int($g_iPopupBoundsW)
    Local $iBH = Int($g_iPopupBoundsH)
    If $iBX < 0 Then
        $iBW += $iBX
        $iBX = 0
    EndIf
    If $iBY < 0 Then
        $iBH += $iBY
        $iBY = 0
    EndIf
    If $iBX + $iBW > $iMaxW Then $iBW = $iMaxW - $iBX
    If $iBY + $iBH > $iMaxH Then $iBH = $iMaxH - $iBY
    If $iBW < 0 Then $iBW = 0
    If $iBH < 0 Then $iBH = 0

    $g_aPopupAnim[$i][$PA_SX] = $iBX
    $g_aPopupAnim[$i][$PA_SY] = $iBY
    $g_aPopupAnim[$i][$PA_W] = $iBW
    $g_aPopupAnim[$i][$PA_H] = $iBH
    $g_aPopupAnim[$i][$PA_DX] = $iBX
    $g_aPopupAnim[$i][$PA_DY] = $iBY
    $g_aPopupAnim[$i][$PA_KEY] = $sContentKey
    $g_aPopupAnim[$i][$PA_SCALE] = $g_iPopupSpaceZoom

    PopupAnim__Present($hRealGfx, $i, $bIsHud)
EndFunc

; --- API : blit d'un bitmap deja rendu (cache maison, emprunte) -------------

; Composite un bitmap deja rendu ($hBmp, possede par l'appelant) a ($iX,$iY) avec
; fade-in (+ montee/fade-out si non-HUD). Utilise pour les popups qui disposent
; deja de leur propre cache bitmap.
Func PopupAnim_BlitBitmap($hRealGfx, $sId, $hBmp, $iX, $iY, $bIsHud)
    If $hRealGfx = 0 Or $hBmp = 0 Then
        Return
    EndIf
    Local $i = PopupAnim__Find($sId)
    If $i < 0 Then
        $i = PopupAnim__Create($sId)
    EndIf
    $g_aPopupAnim[$i][$PA_OWNS] = False
    $g_aPopupAnim[$i][$PA_BMP] = $hBmp
    $g_aPopupAnim[$i][$PA_GFX] = 0
    $g_aPopupAnim[$i][$PA_KEY] = ""
    Local $iW = _GDIPlus_ImageGetWidth($hBmp)
    Local $iH = _GDIPlus_ImageGetHeight($hBmp)
    $g_aPopupAnim[$i][$PA_SX] = 0
    $g_aPopupAnim[$i][$PA_SY] = 0
    $g_aPopupAnim[$i][$PA_W] = $iW
    $g_aPopupAnim[$i][$PA_H] = $iH
    $g_aPopupAnim[$i][$PA_DX] = $iX
    $g_aPopupAnim[$i][$PA_DY] = $iY
    $g_aPopupAnim[$i][$PA_SCALE] = $g_iPopupSpaceZoom
    PopupAnim__Present($hRealGfx, $i, $bIsHud)
EndFunc

; Raccourci : popup HUD (rectangulaire) au bitmap deja rendu -> fade-in seul.
Func PopupAnim_BlitBitmapHud($hRealGfx, $sId, $hBmp, $iX, $iY)
    PopupAnim_BlitBitmap($hRealGfx, $sId, $hBmp, $iX, $iY, True)
EndFunc

; --- Passes par frame -------------------------------------------------------

; Composite (et fait progresser) les popups de la cible $hGfx non redessinees
; cette frame : HUD -> disparition immediate ; non-HUD -> fade-out sans montee.
; A appeler une fois par cible et par frame, apres tous les dessins de popups de
; cette cible. Ne fait PAS avancer le compteur de frame (cf. PopupAnim_EndFrame).
; $bScene / $bHud : familles traitees. Une cible dont des popups HUD sont
; dessinees apres le fondu des autres (tips au curseur, issue #1258) fait deux
; passes : non-HUD a leur place, HUD apres leur dernier dessin.
Func PopupAnim_DrawExpiring($hGfx, $bScene = True, $bHud = True)
    Local $i = 0
    While $i < UBound($g_aPopupAnim)
        If $g_aPopupAnim[$i][$PA_TARGET] <> $hGfx Or $g_aPopupAnim[$i][$PA_LAST_FRAME] = $g_iPopupAnimFrame Or _
                ($g_aPopupAnim[$i][$PA_IS_HUD] ? Not $bHud : Not $bScene) Then
            $i += 1
            ContinueLoop
        EndIf

        If $g_aPopupAnim[$i][$PA_IS_HUD] Then
            PopupAnim__Remove($i) ; HUD : disparition immediate, pas de fade-out
            ContinueLoop
        EndIf

        If $g_aPopupAnim[$i][$PA_STATE] <> $PA_STATE_DISAPPEARING Then
            $g_aPopupAnim[$i][$PA_FADEOUT_FROM] = PopupAnim__CurrentAlpha($i)
            $g_aPopupAnim[$i][$PA_STATE] = $PA_STATE_DISAPPEARING
            $g_aPopupAnim[$i][$PA_ELAPSED] = 0
        EndIf
        $g_aPopupAnim[$i][$PA_ELAPSED] += $g_tEngine[$ENGINE_DELTA_MS]
        Local $fAlpha = PopupAnim__CurrentAlpha($i)
        If $fAlpha <= 0.003 Or $g_aPopupAnim[$i][$PA_ELAPSED] >= $POPUP_FADE_MS Then
            PopupAnim__Remove($i)
            ContinueLoop
        EndIf
        PopupAnim__Composite($hGfx, $i, $fAlpha, 0) ; fade-out : sans deplacement
        $i += 1
    WEnd
EndFunc

; Fin de frame : fait avancer le compteur. A appeler une fois par frame, apres
; toutes les passes DrawExpiring.
Func PopupAnim_EndFrame()
    $g_iPopupAnimFrame += 1
EndFunc

; Etat d'animation des popups de la cible $hGfx (issue #698) :
;   $PA_TARGET_NONE      : aucune popup ;
;   $PA_TARGET_ANIMATING : au moins une en fade-in/fade-out (alpha/offset varie) ;
;   $PA_TARGET_STEADY    : au moins une, toutes visibles et stables.
; Seul l'etat ANIMATING impose un redraw complet de l'UI cachee chaque frame :
; en etat STEADY, le buffer contient deja la popup a alpha plein et rien ne bouge,
; donc on peut figer l'UII (cf. PopupAnim_KeepAliveTarget) au lieu de tout repeindre.
Func PopupAnim_TargetAnimState($hGfx)
    Local $bAny = False
    For $i = 0 To UBound($g_aPopupAnim) - 1
        If $g_aPopupAnim[$i][$PA_TARGET] <> $hGfx Then ContinueLoop
        $bAny = True
        If $g_aPopupAnim[$i][$PA_STATE] <> $PA_STATE_VISIBLE Then
            Return $PA_TARGET_ANIMATING
        EndIf
    Next
    Return $bAny ? $PA_TARGET_STEADY : $PA_TARGET_NONE
EndFunc

; Marque « vues cette frame » les popups VISIBLE stables de la cible $hGfx sans les
; recompositer : appelee quand on saute le redraw de l'UI (etat STEADY) pour que
; PopupAnim_DrawExpiring ne les fasse pas disparaitre. Le buffer conserve alors la
; derniere composition (popup a alpha plein) telle quelle (issue #698).
Func PopupAnim_KeepAliveTarget($hGfx)
    For $i = 0 To UBound($g_aPopupAnim) - 1
        If $g_aPopupAnim[$i][$PA_TARGET] = $hGfx And $g_aPopupAnim[$i][$PA_STATE] = $PA_STATE_VISIBLE Then
            $g_aPopupAnim[$i][$PA_LAST_FRAME] = $g_iPopupAnimFrame
        EndIf
    Next
EndFunc

; Oublie les cles de contenu : chaque popup est redessinee a sa prochaine demande.
; La partie visible de la fenetre, qui borne les popups, a change (issue #1451).
Func PopupAnim_InvalidateKeys()
    For $i = 0 To UBound($g_aPopupAnim) - 1
        $g_aPopupAnim[$i][$PA_KEY] = ""
    Next
EndFunc

; --- Cycle de vie -----------------------------------------------------------

Func PopupAnim_Reset()
    For $i = 0 To UBound($g_aPopupAnim) - 1
        PopupAnim__DisposeEntry($i)
    Next
    ReDim $g_aPopupAnim[0][$PA_FIELDS]
EndFunc

Func PopupAnim_DisposeAll()
    PopupAnim_Reset()
EndFunc
