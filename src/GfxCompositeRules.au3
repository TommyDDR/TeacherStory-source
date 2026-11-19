#include-once

; Decoupage de la composition de la couche d'effets (issue #1303).
;
; La couche du moteur de particules n'est reconstruite qu'a chaque pas de
; simulation. Entre deux pas la camera a pu bouger : Gfx_Composite pose alors la
; couche DECALEE, pour que les effets restent fixes dans le monde (issue #1179).
; Les particules du HUD, elles, sont ancrees a l'ecran -- elles sont cuites dans
; la meme couche et partiraient avec elle.
;
; Quand la couche porte de telles particules ET qu'elle est decalee, elle est
; composee en deux temps :
;
;   - la zone ancree, lue et posee SANS decalage ;
;   - le reste, pose decale, en bandes autour de cette zone (haut, bas, gauche,
;     droite).
;
; LA ZONE EXCLUE n'est pas le seul rectangle des particules ancrees : la passe
; decalee les redeposerait a cote, d'un decalage plus loin. C'est l'englobant du
; rectangle ET de son image decalee qui est retire de la passe decalee, puis
; compose sans decalage.
;
; LARGEURS : le proc d'addition avance de 16 octets par tour (cf. Gfx_EnsureAddProc),
; toute largeur est donc un multiple de 4 pixels. La zone ancree est elargie
; jusqu'a ce que la bande de gauche et elle-meme tombent juste ; ce qui reste a
; rogner l'est du cote OPPOSE a la zone, au bord de la couche. Aucune colonne
; n'est ainsi laissee a nu contre elle -- sauf si elle touche le bord droit de la
; couche, ou couvrir tout le rectangle ancre passe avant (trois colonnes au plus).
;
; Module pur : aucune dependance au jeu, il se teste hors du moteur.
;
; Reperes : la SOURCE est le calque agrandi du moteur (0..$iLayerW, 0..$iLayerH),
; la DESTINATION le buffer logique (0..$iTargetW, 0..$iTargetH). La game view est
; posee en ($iViewX, $iViewY) et le decalage de camera vaut ($iOffX, $iOffY), en
; pixels du buffer.

Global Enum $GCR_SRC_X, $GCR_SRC_Y, $GCR_W, $GCR_H, $GCR_DST_X, $GCR_DST_Y, $GCR_FIELDS

; Nombre maximal de rectangles rendus : quatre bandes et la zone ancree.
Global Const $GCR_MAX_RECTS = 5

; Pas d'alignement des largeurs, en pixels (16 octets a 4 octets le pixel).
Global Const $GCR_WIDTH_STEP = 4

; Remplit $aRects ([$GCR_MAX_RECTS][$GCR_FIELDS]) et retourne le nombre de
; rectangles a composer, dans l'ordre. $bAnchored = False, ou un decalage nul,
; donne le rectangle unique de la couche entiere.
;
; ($iAncLeft, $iAncTop) inclus, ($iAncRight, $iAncBottom) exclus, en pixels du
; calque agrandi.
Func GfxCompositeRules_Split(ByRef $aRects, $iLayerW, $iLayerH, $iViewX, $iViewY, $iOffX, $iOffY, _
        $iTargetW, $iTargetH, $bAnchored = False, $iAncLeft = 0, $iAncTop = 0, $iAncRight = 0, $iAncBottom = 0)
    Local $iCount = 0
    Local $iShiftX = $iViewX + $iOffX
    Local $iShiftY = $iViewY + $iOffY

    Local $bSplit = ($bAnchored And ($iOffX <> 0 Or $iOffY <> 0))
    ; Englobant du rectangle ancre et de son image decalee, dans la couche. C'est
    ; lui, NON rogne, que la passe decalee evite : rogne, elle redeposerait hors de
    ; la game view la part des particules ancrees que le decalage y envoie.
    Local $iBoxL = __GfxCompositeRules_Min($iAncLeft, $iAncLeft + $iOffX)
    Local $iBoxT = __GfxCompositeRules_Min($iAncTop, $iAncTop + $iOffY)
    Local $iBoxR = __GfxCompositeRules_Max($iAncRight, $iAncRight + $iOffX)
    Local $iBoxB = __GfxCompositeRules_Max($iAncBottom, $iAncBottom + $iOffY)
    ; La zone composee sans decalage : le meme englobant, ramene a la couche.
    Local $iExL = __GfxCompositeRules_Max($iBoxL, 0)
    Local $iExT = __GfxCompositeRules_Max($iBoxT, 0)
    Local $iExR = __GfxCompositeRules_Min($iBoxR, $iLayerW)
    Local $iExB = __GfxCompositeRules_Min($iBoxB, $iLayerH)
    If $iExR <= $iExL Or $iExB <= $iExT Then $bSplit = False
    If $bSplit Then
        ; Elargissement jusqu'a une largeur composable. Le bord gauche recule
        ; d'abord jusqu'a ce que la bande de gauche -- de son depart dans le buffer
        ; au bord de la zone -- fasse elle-meme un multiple du pas, puis le bord
        ; droit avance. Contre le bord droit de la couche, c'est le gauche qui
        ; recule encore : la zone doit couvrir TOUT le rectangle ancre.
        Local $iRest = Mod($iViewX + $iExL - __GfxCompositeRules_Max($iShiftX, 0), $GCR_WIDTH_STEP)
        If $iRest > 0 Then $iExL = __GfxCompositeRules_Max($iExL - $iRest, 0)
        $iRest = Mod($iExR - $iExL, $GCR_WIDTH_STEP)
        If $iRest <> 0 Then
            $iExR += $GCR_WIDTH_STEP - $iRest
            If $iExR > $iLayerW Then
                $iExR = $iLayerW
                $iRest = Mod($iExR - $iExL, $GCR_WIDTH_STEP)
                If $iRest <> 0 Then $iExL = __GfxCompositeRules_Max($iExL - ($GCR_WIDTH_STEP - $iRest), 0)
            EndIf
        EndIf
    EndIf

    If Not $bSplit Then
        __GfxCompositeRules_Add($aRects, $iCount, 0, 0, $iLayerW, $iLayerH, $iShiftX, $iShiftY, _
                $iTargetW, $iTargetH, False)
        Return $iCount
    EndIf

    ; La zone exclue, dans le repere de la couche DECALEE : c'est la que tombent
    ; les pixels de destination qu'elle occupe a l'ecran.
    Local $iHoleL = __GfxCompositeRules_Min($iBoxL, $iExL) - $iOffX
    Local $iHoleT = __GfxCompositeRules_Min($iBoxT, $iExT) - $iOffY
    Local $iHoleR = __GfxCompositeRules_Max($iBoxR, $iExR) - $iOffX
    Local $iHoleB = __GfxCompositeRules_Max($iBoxB, $iExB) - $iOffY
    ; Lignes de la couche decalee que la zone traverse.
    Local $iMidT = __GfxCompositeRules_Max($iHoleT, 0)
    Local $iMidB = __GfxCompositeRules_Min($iHoleB, $iLayerH)
    If $iMidB < $iMidT Then $iMidB = $iMidT

    ; Haut : tout ce qui est au-dessus de la zone.
    If $iMidT > 0 Then
        __GfxCompositeRules_Add($aRects, $iCount, 0, 0, $iLayerW, __GfxCompositeRules_Min($iMidT, $iLayerH), _
                $iShiftX, $iShiftY, $iTargetW, $iTargetH, False)
    EndIf
    ; Bas : tout ce qui est au-dessous.
    If $iMidB < $iLayerH Then
        __GfxCompositeRules_Add($aRects, $iCount, 0, $iMidB, $iLayerW, $iLayerH - $iMidB, _
                $iShiftX, $iShiftY + $iMidB, $iTargetW, $iTargetH, False)
    EndIf
    If $iMidB > $iMidT Then
        ; Gauche : rognee a GAUCHE, son bord droit touche la zone.
        If $iHoleL > 0 Then
            __GfxCompositeRules_Add($aRects, $iCount, 0, $iMidT, __GfxCompositeRules_Min($iHoleL, $iLayerW), _
                    $iMidB - $iMidT, $iShiftX, $iShiftY + $iMidT, $iTargetW, $iTargetH, True)
        EndIf
        ; Droite : rognee a droite, son bord gauche touche la zone.
        If $iHoleR < $iLayerW Then
            Local $iFrom = __GfxCompositeRules_Max($iHoleR, 0)
            __GfxCompositeRules_Add($aRects, $iCount, $iFrom, $iMidT, $iLayerW - $iFrom, _
                    $iMidB - $iMidT, $iShiftX + $iFrom, $iShiftY + $iMidT, $iTargetW, $iTargetH, False)
        EndIf
    EndIf

    ; La zone ancree, sans decalage, en dernier.
    __GfxCompositeRules_Add($aRects, $iCount, $iExL, $iExT, $iExR - $iExL, $iExB - $iExT, _
            $iViewX + $iExL, $iViewY + $iExT, $iTargetW, $iTargetH, False)
    Return $iCount
EndFunc

; Ajoute un rectangle, rogne aux bords de la destination, largeur ramenee au
; multiple de $GCR_WIDTH_STEP inferieur. $bTrimLeft retire l'exces a gauche (le
; bord droit ne bouge pas), sinon il part a droite. Un rectangle vide n'est pas
; ajoute.
Func __GfxCompositeRules_Add(ByRef $aRects, ByRef $iCount, $iSrcX, $iSrcY, $iW, $iH, $iDstX, $iDstY, _
        $iTargetW, $iTargetH, $bTrimLeft)
    If $iDstX < 0 Then
        $iSrcX -= $iDstX
        $iW += $iDstX
        $iDstX = 0
    EndIf
    If $iDstY < 0 Then
        $iSrcY -= $iDstY
        $iH += $iDstY
        $iDstY = 0
    EndIf
    If ($iDstX + $iW) > $iTargetW Then $iW = $iTargetW - $iDstX
    If ($iDstY + $iH) > $iTargetH Then $iH = $iTargetH - $iDstY
    If $iW <= 0 Or $iH <= 0 Then Return

    Local $iExcess = Mod($iW, $GCR_WIDTH_STEP)
    If $iExcess <> 0 Then
        $iW -= $iExcess
        If $bTrimLeft Then
            $iSrcX += $iExcess
            $iDstX += $iExcess
        EndIf
    EndIf
    If $iW <= 0 Or $iCount >= $GCR_MAX_RECTS Then Return

    $aRects[$iCount][$GCR_SRC_X] = $iSrcX
    $aRects[$iCount][$GCR_SRC_Y] = $iSrcY
    $aRects[$iCount][$GCR_W] = $iW
    $aRects[$iCount][$GCR_H] = $iH
    $aRects[$iCount][$GCR_DST_X] = $iDstX
    $aRects[$iCount][$GCR_DST_Y] = $iDstY
    $iCount += 1
EndFunc

Func __GfxCompositeRules_Min($iA, $iB)
    Return ($iA < $iB) ? $iA : $iB
EndFunc

Func __GfxCompositeRules_Max($iA, $iB)
    Return ($iA > $iB) ? $iA : $iB
EndFunc
