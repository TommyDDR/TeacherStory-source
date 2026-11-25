#include-once
#include "BestiaryRules.au3"

; ============================================================================
; Bestiaire du forum (issue #1266)
; ----------------------------------------------------------------------------
; Deux onglets de l'ecran « Forums » (ForumScreen.au3) :
;   - PNJ : une grille de cases, une par personnage, qui joue en boucle une de
;     ses animations. Un clic sur la case passe a l'animation suivante, dont le
;     nom est affiche sous le personnage ;
;   - Eleves : un editeur de skin. Un eleve en grand, anime, et un selecteur par
;     variante du look (sexe, peau, tete, coiffure, haut, bas et leurs couleurs,
;     yeux, bouche) et par animation. « Au hasard » tire un look comme la classe
;     (StudentLook_Roll). Le look choisi n'est jamais applique a la partie.
; Tout est visible d'emblee.
;
; La page (fonds des cases, noms, selecteurs) est dessinee par ForumScreen dans
; son cache plein ecran. Les personnages, eux, bougent a chaque image : ils sont
; dessines par-dessus le cache (BestiaryScreen_DrawAnimated), hors cache.
;
; Chaque personnage est dessine par la fonction de son propre module (Xxx_DrawAt,
; Render_DrawStaffRoomXxxAt...), la meme que celle du jeu : le bestiaire ne fait
; que choisir l'image. Ces fonctions prennent une position MONDE : la case est
; ramenee dans le monde par la camera courante (__BestiaryScreen_ScreenToWorld).
; ============================================================================

; Grille des PNJ.
Global Const $BEST_CELL_W = 128
Global Const $BEST_CELL_H = 140
Global Const $BEST_CELL_GAP = 8
; Pieds du personnage dans sa case (px ecran), puis les deux lignes de texte.
Global Const $BEST_CELL_FEET_Y = 98
Global Const $BEST_CELL_NAME_Y = 104
Global Const $BEST_CELL_ANIM_Y = 121
; Pause entre deux passages d'une animation jouee une fois.
Global Const $BEST_REPLAY_PAUSE_MS = 800
; Clin d'oeil des PNJ qui en ont un : toutes les 3 s.
Global Const $BEST_BLINK_PERIOD_MS = 3000
; Premiere ligne visible de l'image de face de chaque feuille d'assistant
; (BestiaryScreen_DrawAssistantBust), lue une fois.
Global $g_mBestiaryBustTopRow[]
; Saut de Bonaparte et Skully : un par seconde.
Global Const $BEST_HOP_PERIOD_MS = 1000
; Saut du skateur : 1 px toutes les 500 ms.
Global Const $BEST_SKATER_HOP_PERIOD_MS = 500
; Tete tournee des assistants etrangers : 1,2 s de chaque cote.
Global Const $BEST_TURN_HEAD_MS = 1200
; Bouche de l'infirmiere qui parle.
Global Const $BEST_MEDIC_MOUTH_MS = 110
; Pause d'Eddy entre deux crottes de nez.
Global Const $BEST_BOOGER_PAUSE_MS = 1200

; Editeur de skin.
Global Const $BEST_STAGE_W = 220
Global Const $BEST_STAGE_H = 236
Global Const $BEST_STAGE_FEET_Y = 196
; L'eleve est dessine a 2 fois l'echelle du monde.
Global Const $BEST_STUDENT_ZOOM = 2
Global Const $BEST_BUTTON_H = 28
Global Const $BEST_SEL_ROW_H = 26
Global Const $BEST_SEL_LABEL_W = 120
Global Const $BEST_SEL_ARROW_W = 22
Global Const $BEST_SEL_ARROW_H = 20
Global Const $BEST_SWATCH = 12
Global Const $BEST_COLUMN_GAP = 20

Global $g_hBestiaryClock = 0
; Animation courante de chaque PNJ et instant ou elle a commence (ms de l'horloge).
Global $g_aBestiaryNpcAnim[0]
Global $g_aBestiaryNpcStart[0]
; Cases des PNJ dessinees : x, y, w, h (coordonnees PAGE).
Global $g_aBestiaryNpcRects[0][4]
; Editeur : look, animation et son debut, calques repeints et leur cle.
Global $g_aBestiaryLook[0]
Global $g_iBestiaryStudentAnim = $BEST_SANIM_SEATED
Global $g_fBestiaryStudentStart = 0
Global $g_aBestiaryTintLayers[3] = [0, 0, 0]
Global $g_sBestiaryTintKey = ""
; Fleches des selecteurs : [selecteur][gauche x, y, droite x, y] (coordonnees PAGE),
; bouton « Au hasard » et scene de l'eleve.
Global $g_aBestiarySelRects[$BEST_SEL_COUNT][4]
Global $g_aBestiaryRandomRect[4] = [0, 0, 0, 0]
Global $g_aBestiaryStageRect[4] = [0, 0, 0, 0]

;--- Etat ------------------------------------------------------------------------

; Entree dans l'ecran Forums : horloge, animations remises a la premiere, look tire.
Func BestiaryScreen_Init()
    $g_hBestiaryClock = TimerInit()
    Local $iCount = BestiaryRules_NpcCount()
    ReDim $g_aBestiaryNpcAnim[$iCount]
    ReDim $g_aBestiaryNpcStart[$iCount]
    For $i = 0 To $iCount - 1
        $g_aBestiaryNpcAnim[$i] = 0
        $g_aBestiaryNpcStart[$i] = 0
    Next
    ReDim $g_aBestiaryNpcRects[0][4]
    If UBound($g_aBestiaryLook) <> $SLOOK_FIELD_COUNT Then $g_aBestiaryLook = StudentLook_Roll(Random(0, 1, 1))
    $g_iBestiaryStudentAnim = $BEST_SANIM_SEATED
    $g_fBestiaryStudentStart = 0
EndFunc

Func BestiaryScreen_NowMs()
    If $g_hBestiaryClock = 0 Then $g_hBestiaryClock = TimerInit()
    Return TimerDiff($g_hBestiaryClock)
EndFunc

; Calques repeints de l'aperçu (sortie de l'ecran, arret du jeu).
Func BestiaryScreen_Dispose()
    For $i = 0 To 2
        If $g_aBestiaryTintLayers[$i] <> 0 Then _GDIPlus_BitmapDispose($g_aBestiaryTintLayers[$i])
        $g_aBestiaryTintLayers[$i] = 0
    Next
    $g_sBestiaryTintKey = ""
EndFunc

; Calques du look courant, recuits seulement quand une variante qui les touche
; change (cle BestiaryRules_TintKey) : trois LockBits, pas un par image.
Func BestiaryScreen_EnsureTintLayers()
    Local $sKey = BestiaryRules_TintKey($g_aBestiaryLook)
    If $sKey == $g_sBestiaryTintKey Then Return
    BestiaryScreen_Dispose()
    Local $iSex = $g_aBestiaryLook[$SLOOK_SEX]
    $g_aBestiaryTintLayers[$STUDENT_TINT_BOTTOM] = Student_CreateLookTintLayer($STUDENT_TINT_BOTTOM, $iSex, _
            $g_aBestiaryLook[$SLOOK_BOTTOM], $g_aBestiaryLook[$SLOOK_BOTTOM_TINT], 0)
    $g_aBestiaryTintLayers[$STUDENT_TINT_TOP] = Student_CreateLookTintLayer($STUDENT_TINT_TOP, $iSex, _
            $g_aBestiaryLook[$SLOOK_TOP], $g_aBestiaryLook[$SLOOK_TOP_TINT], 0)
    $g_aBestiaryTintLayers[$STUDENT_TINT_HAIR] = Student_CreateLookTintLayer($STUDENT_TINT_HAIR, $iSex, _
            $g_aBestiaryLook[$SLOOK_HAIR], $g_aBestiaryLook[$SLOOK_HAIR_TINT], $g_aBestiaryLook[$SLOOK_SKIN_TINT])
    $g_sBestiaryTintKey = $sKey
    Render_RegisterDisposer("BestiaryScreen_Dispose")
EndFunc

; Ce que montre la page en cache : animations choisies et look.
Func BestiaryScreen_GetCacheKey()
    Local $sKey = "best"
    For $i = 0 To UBound($g_aBestiaryNpcAnim) - 1
        $sKey &= "," & $g_aBestiaryNpcAnim[$i]
    Next
    $sKey &= "|s" & $g_iBestiaryStudentAnim
    For $i = 0 To UBound($g_aBestiaryLook) - 1
        $sKey &= "," & $g_aBestiaryLook[$i]
    Next
    Return $sKey
EndFunc

;--- Onglet PNJ ----------------------------------------------------------------

; Grille des PNJ a partir de ($iX, $iY), largeur $iW. Mesure ($bDraw = False) et
; dessin partagent le meme code ; renvoie la hauteur.
Func BestiaryScreen_LayoutNpcs($hGfx, $iX, $iY, $iW, $bDraw)
    Local $iCurY = $iY + RenderOutGameUi_DrawWrappedRichText($hGfx, L10n_Get("Bestiary_NpcsIntro"), $iX, $iY, $iW, _
            $FORUM_INTRO_FONT, $COLOR_BRAND_TEAL_DARK, $FORUM_INTRO_LINE_H, $bDraw) + $FORUM_INTRO_GAP
    Local $iCount = BestiaryRules_NpcCount()
    Local $iCols = BestiaryRules_GridColumns($iW, $BEST_CELL_W, $BEST_CELL_GAP)
    Local $iGridW = ($iCols * $BEST_CELL_W) + (($iCols - 1) * $BEST_CELL_GAP)
    Local $iGridX = $iX + Int(($iW - $iGridW) / 2)
    Local $iRows = Int(($iCount + $iCols - 1) / $iCols)
    If $bDraw Then
        ReDim $g_aBestiaryNpcRects[$iCount][4]
        For $i = 0 To $iCount - 1
            Local $iCellX = $iGridX + (Mod($i, $iCols) * ($BEST_CELL_W + $BEST_CELL_GAP))
            Local $iCellY = $iCurY + (Int($i / $iCols) * ($BEST_CELL_H + $BEST_CELL_GAP))
            BestiaryScreen_DrawNpcCell($hGfx, $i, $iCellX, $iCellY)
            $g_aBestiaryNpcRects[$i][0] = $iCellX
            $g_aBestiaryNpcRects[$i][1] = $iCellY
            $g_aBestiaryNpcRects[$i][2] = $BEST_CELL_W
            $g_aBestiaryNpcRects[$i][3] = $BEST_CELL_H
        Next
    EndIf
    Return ($iCurY + ($iRows * $BEST_CELL_H) + (($iRows - 1) * $BEST_CELL_GAP)) - $iY
EndFunc

; Fond, nom et animation d'une case (le personnage est dessine hors cache).
Func BestiaryScreen_DrawNpcCell($hGfx, $iNpc, $iX, $iY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iY, $BEST_CELL_W, $BEST_CELL_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_DrawRect($hGfx, $iX, $iY, $BEST_CELL_W - 1, $BEST_CELL_H - 1, $COLOR_BRAND_TEAL_FADED)
    __BestiaryScreen_DrawCentered($hGfx, L10n_Get(BestiaryRules_NpcNameKey($iNpc)), $iX, $iY + $BEST_CELL_NAME_Y, $BEST_CELL_W, 10, _
            $SKILL_CHOICE_TEXT_COLOR, True)
    __BestiaryScreen_DrawCentered($hGfx, BestiaryScreen_GetNpcAnimName($iNpc), $iX, $iY + $BEST_CELL_ANIM_Y, $BEST_CELL_W, 9, _
            $COLOR_BRAND_TEAL_MUTED, False)
EndFunc

Func BestiaryScreen_GetNpcAnimName($iNpc)
    Local $iAnim = BestiaryScreen_GetNpcAnim($iNpc)
    Return L10n_Get(BestiaryRules_NpcAnimKey($iNpc, $iAnim))
EndFunc

Func BestiaryScreen_GetNpcAnim($iNpc)
    If $iNpc < 0 Or $iNpc >= UBound($g_aBestiaryNpcAnim) Then Return 0
    Return $g_aBestiaryNpcAnim[$iNpc]
EndFunc

; Clic sur une case : animation suivante, rejouee depuis son debut.
Func BestiaryScreen_NextNpcAnim($iNpc)
    If $iNpc < 0 Or $iNpc >= UBound($g_aBestiaryNpcAnim) Then Return
    $g_aBestiaryNpcAnim[$iNpc] = BestiaryRules_Wrap($g_aBestiaryNpcAnim[$iNpc], BestiaryRules_NpcAnimCount($iNpc), 1)
    $g_aBestiaryNpcStart[$iNpc] = BestiaryScreen_NowMs()
EndFunc

;--- Onglet Eleves ---------------------------------------------------------------

Func BestiaryScreen_LayoutStudents($hGfx, $iX, $iY, $iW, $bDraw)
    Local $iCurY = $iY + RenderOutGameUi_DrawWrappedRichText($hGfx, L10n_Get("Bestiary_StudentsIntro"), $iX, $iY, $iW, _
            $FORUM_INTRO_FONT, $COLOR_BRAND_TEAL_DARK, $FORUM_INTRO_LINE_H, $bDraw) + $FORUM_INTRO_GAP

    ; Colonne de gauche : scene de l'eleve, nom de l'animation, « Au hasard ».
    Local $iLeftH = $BEST_STAGE_H + 8 + $BEST_BUTTON_H
    If $bDraw Then
        RenderOutGameUi_FillRect($hGfx, $iX, $iCurY, $BEST_STAGE_W, $BEST_STAGE_H, $COLOR_LIGHT_GREY)
        RenderOutGameUi_DrawRect($hGfx, $iX, $iCurY, $BEST_STAGE_W - 1, $BEST_STAGE_H - 1, $COLOR_BRAND_TEAL_FADED)
        __BestiaryScreen_DrawCentered($hGfx, L10n_Get(BestiaryRules_StudentAnimKey($g_iBestiaryStudentAnim)), $iX, _
                $iCurY + $BEST_STAGE_FEET_Y + 12, $BEST_STAGE_W, 11, $COLOR_BRAND_ORANGE, True)
        $g_aBestiaryStageRect[0] = $iX
        $g_aBestiaryStageRect[1] = $iCurY
        $g_aBestiaryStageRect[2] = $BEST_STAGE_W
        $g_aBestiaryStageRect[3] = $BEST_STAGE_H

        Local $iButtonY = $iCurY + $BEST_STAGE_H + 8
        RenderOutGameUi_FillRect($hGfx, $iX, $iButtonY, $BEST_STAGE_W, $BEST_BUTTON_H, $COLOR_BRAND_BUTTON)
        __BestiaryScreen_DrawCentered($hGfx, L10n_Get("Bestiary_Random"), $iX, $iButtonY + 6, $BEST_STAGE_W, 11, $COLOR_WHITE, True)
        $g_aBestiaryRandomRect[0] = $iX
        $g_aBestiaryRandomRect[1] = $iButtonY
        $g_aBestiaryRandomRect[2] = $BEST_STAGE_W
        $g_aBestiaryRandomRect[3] = $BEST_BUTTON_H
    EndIf

    ; Colonne de droite : un selecteur par ligne.
    Local $iSelX = $iX + $BEST_STAGE_W + $BEST_COLUMN_GAP
    Local $iSelW = $iW - $BEST_STAGE_W - $BEST_COLUMN_GAP
    If $bDraw Then
        For $i = 0 To $BEST_SEL_COUNT - 1
            BestiaryScreen_DrawSelector($hGfx, $i, $iSelX, $iCurY + ($i * $BEST_SEL_ROW_H), $iSelW)
        Next
    EndIf
    Local $iRightH = $BEST_SEL_COUNT * $BEST_SEL_ROW_H
    Return ($iCurY + (($iLeftH > $iRightH) ? $iLeftH : $iRightH)) - $iY
EndFunc

; Une ligne : libelle, fleche gauche, valeur (pastille de couleur au besoin),
; fleche droite.
Func BestiaryScreen_DrawSelector($hGfx, $iSel, $iX, $iY, $iW)
    If Mod($iSel, 2) = 0 Then RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, $BEST_SEL_ROW_H - 2, $COLOR_LIGHT_GREY)
    RenderOutGameUi_DrawTextFit($hGfx, L10n_Get(BestiaryRules_SelectorKey($iSel)), $iX + 6, $iY + 5, 10, $SKILL_CHOICE_TEXT_COLOR, True, _
            $BEST_SEL_LABEL_W, 18)

    Local $iArrowY = $iY + Int(($BEST_SEL_ROW_H - 2 - $BEST_SEL_ARROW_H) / 2)
    Local $iLeftX = $iX + $BEST_SEL_LABEL_W
    Local $iRightX = $iX + $iW - $BEST_SEL_ARROW_W - 4
    __BestiaryScreen_DrawArrow($hGfx, "<", $iLeftX, $iArrowY)
    __BestiaryScreen_DrawArrow($hGfx, ">", $iRightX, $iArrowY)
    $g_aBestiarySelRects[$iSel][0] = $iLeftX
    $g_aBestiarySelRects[$iSel][1] = $iArrowY
    $g_aBestiarySelRects[$iSel][2] = $iRightX
    $g_aBestiarySelRects[$iSel][3] = $iArrowY

    Local $iValueX = $iLeftX + $BEST_SEL_ARROW_W + 6
    Local $iValueW = $iRightX - $iValueX - 6
    Local $iSwatch = BestiaryScreen_GetSelectorColor($iSel)
    Local $sValue = BestiaryScreen_GetSelectorText($iSel)
    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGfx, $sValue, 10, False)
    Local $iContentW = $iTextW + (($iSwatch >= 0) ? $BEST_SWATCH + 6 : 0)
    Local $iCurX = $iValueX + Int(($iValueW - $iContentW) / 2)
    If $iSwatch >= 0 Then
        Local $iSwatchY = $iY + Int(($BEST_SEL_ROW_H - 2 - $BEST_SWATCH) / 2)
        RenderOutGameUi_FillRect($hGfx, $iCurX, $iSwatchY, $BEST_SWATCH, $BEST_SWATCH, BitOR(0xFF000000, $iSwatch))
        RenderOutGameUi_DrawRect($hGfx, $iCurX, $iSwatchY, $BEST_SWATCH - 1, $BEST_SWATCH - 1, $COLOR_BRAND_TEAL_MUTED)
        $iCurX += $BEST_SWATCH + 6
    EndIf
    RenderOutGameUi_DrawText($hGfx, $sValue, $iCurX, $iY + 5, 10, $COLOR_BRAND_TEAL_DARK, False, $iTextW + 8, 18)
EndFunc

; Valeur affichee : le nom de l'animation, sinon « rang / nombre ».
Func BestiaryScreen_GetSelectorText($iSel)
    If $iSel = $BEST_SEL_ANIM Then
        Return ($g_iBestiaryStudentAnim + 1) & " / " & BestiaryRules_StudentAnimCount()
    EndIf
    If $iSel = $BEST_SEL_SEX Then
        Return L10n_Get(($g_aBestiaryLook[$SLOOK_SEX] = 1) ? "Bestiary_SexFemale" : "Bestiary_SexMale")
    EndIf
    Return (BestiaryRules_SelectorIndex($g_aBestiaryLook, $iSel) + 1) & " / " & BestiaryRules_SelectorCount($g_aBestiaryLook, $iSel)
EndFunc

; Couleur RGB montree a cote d'un selecteur de teinte, -1 pour les autres.
Func BestiaryScreen_GetSelectorColor($iSel)
    Switch $iSel
        Case $BEST_SEL_SKIN
            Return $g_aBestiaryLook[$SLOOK_SKIN_TINT]
        Case $BEST_SEL_HAIR_COLOR
            Return $g_aBestiaryLook[$SLOOK_HAIR_TINT]
        Case $BEST_SEL_TOP_COLOR
            Return $g_aBestiaryLook[$SLOOK_TOP_TINT]
        Case $BEST_SEL_BOTTOM_COLOR
            Return $g_aBestiaryLook[$SLOOK_BOTTOM_TINT]
    EndSwitch
    Return -1
EndFunc

Func BestiaryScreen_StepSelector($iSel, $iDelta)
    If $iSel = $BEST_SEL_ANIM Then
        $g_iBestiaryStudentAnim = BestiaryRules_Wrap($g_iBestiaryStudentAnim, BestiaryRules_StudentAnimCount(), $iDelta)
        $g_fBestiaryStudentStart = BestiaryScreen_NowMs()
        Return
    EndIf
    BestiaryRules_StepLook($g_aBestiaryLook, $iSel, $iDelta)
EndFunc

Func BestiaryScreen_RandomLook()
    $g_aBestiaryLook = StudentLook_Roll(Random(0, 1, 1))
EndFunc

;--- Entrees ---------------------------------------------------------------------

; Clic dans l'onglet PNJ ($bNpcs) ou Eleves, souris en coordonnees ecran, page
; defilee de $iScrollY. Renvoie True si consomme.
Func BestiaryScreen_HandleClick($bNpcs, $iMouseX, $iMouseY, $iScrollY)
    Local $iPageY = $iMouseY + $iScrollY
    If $bNpcs Then
        For $i = 0 To UBound($g_aBestiaryNpcRects) - 1
            If HitTest_PointInRectWH($iMouseX, $iPageY, $g_aBestiaryNpcRects[$i][0], $g_aBestiaryNpcRects[$i][1], _
                    $g_aBestiaryNpcRects[$i][2], $g_aBestiaryNpcRects[$i][3]) Then
                BestiaryScreen_NextNpcAnim($i)
                Return True
            EndIf
        Next
        Return False
    EndIf

    For $i = 0 To $BEST_SEL_COUNT - 1
        If HitTest_PointInRectWH($iMouseX, $iPageY, $g_aBestiarySelRects[$i][0], $g_aBestiarySelRects[$i][1], _
                $BEST_SEL_ARROW_W, $BEST_SEL_ARROW_H) Then
            BestiaryScreen_StepSelector($i, -1)
            Return True
        EndIf
        If HitTest_PointInRectWH($iMouseX, $iPageY, $g_aBestiarySelRects[$i][2], $g_aBestiarySelRects[$i][3], _
                $BEST_SEL_ARROW_W, $BEST_SEL_ARROW_H) Then
            BestiaryScreen_StepSelector($i, 1)
            Return True
        EndIf
    Next
    If $g_aBestiaryRandomRect[2] > 0 And HitTest_PointInRectWH($iMouseX, $iPageY, $g_aBestiaryRandomRect[0], _
            $g_aBestiaryRandomRect[1], $g_aBestiaryRandomRect[2], $g_aBestiaryRandomRect[3]) Then
        BestiaryScreen_RandomLook()
        Return True
    EndIf
    ; Clic sur l'eleve : animation suivante, comme une case de PNJ.
    If $g_aBestiaryStageRect[2] > 0 And HitTest_PointInRectWH($iMouseX, $iPageY, $g_aBestiaryStageRect[0], _
            $g_aBestiaryStageRect[1], $g_aBestiaryStageRect[2], $g_aBestiaryStageRect[3]) Then
        BestiaryScreen_StepSelector($BEST_SEL_ANIM, 1)
        Return True
    EndIf
    Return False
EndFunc

;--- Personnages animes (hors cache) ---------------------------------------------

; Dessine les personnages de l'onglet par-dessus la page en cache, a chaque
; image. $iScrollY : defilement de la page. $iCullH : hauteur au-dela de laquelle
; une case n'est pas dessinee (-1 : hauteur logique) ; le calque agrandi du zoom
; de la fenetre (issue #1340), en coordonnees page de base, coupe lui-meme.
Func BestiaryScreen_DrawAnimated($hGfx, $bNpcs, $iScrollY, $iCullH = -1)
    If $iCullH < 0 Then $iCullH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $fNow = BestiaryScreen_NowMs()
    ; Les cases sont toutes a l'ecran ou presque : le tri de visibilite du monde,
    ; cale sur la camera de la derniere scene, n'a pas a les ecarter.
    Local $bSkipCulling = $g_bRenderSkipWorldCulling
    $g_bRenderSkipWorldCulling = True
    If $bNpcs Then
        For $i = 0 To UBound($g_aBestiaryNpcRects) - 1
            Local $iFeetX = $g_aBestiaryNpcRects[$i][0] + Int($BEST_CELL_W / 2)
            Local $iFeetY = $g_aBestiaryNpcRects[$i][1] + $BEST_CELL_FEET_Y - $iScrollY
            If $iFeetY < 0 Or $iFeetY - $BEST_CELL_FEET_Y > $iCullH Then ContinueLoop
            BestiaryScreen_DrawNpc($hGfx, $i, $fNow - $g_aBestiaryNpcStart[$i], __BestiaryScreen_Even($iFeetX), __BestiaryScreen_Even($iFeetY))
        Next
    ElseIf $g_aBestiaryStageRect[2] > 0 Then
        Local $iStageFeetX = $g_aBestiaryStageRect[0] + Int($BEST_STAGE_W / 2)
        Local $iStageFeetY = $g_aBestiaryStageRect[1] + $BEST_STAGE_FEET_Y - $iScrollY
        BestiaryScreen_DrawStudent($hGfx, $fNow - $g_fBestiaryStudentStart, $iStageFeetX, $iStageFeetY)
    EndIf
    $g_bRenderSkipWorldCulling = $bSkipCulling
EndFunc

; Point ecran -> point monde, par la camera courante (inverse exact de
; Render_WorldToScreenX/Y pour un point ecran pair).
Func __BestiaryScreen_ScreenToWorld($iScreenX, $iScreenY, ByRef $fWorldX, ByRef $fWorldY)
    $fWorldX = Render_GetSnappedCameraX() + ($iScreenX / $WORLD_RENDER_SCALE)
    $fWorldY = Render_GetSnappedCameraY() + ($iScreenY / $WORLD_RENDER_SCALE)
EndFunc

Func __BestiaryScreen_Even($i)
    Return 2 * Int(Int($i) / 2)
EndFunc

; Un PNJ, pieds en ($iFeetX, $iFeetY) ecran, $fMs apres le debut de son animation.
Func BestiaryScreen_DrawNpc($hGfx, $iNpc, $fMs, $iFeetX, $iFeetY)
    Local $iAnim = BestiaryScreen_GetNpcAnim($iNpc)
    Local $sAnim = BestiaryRules_NpcAnimId($iNpc, $iAnim)
    Local $fFx = 0, $fFy = 0
    __BestiaryScreen_ScreenToWorld($iFeetX, $iFeetY, $fFx, $fFy)
    Local $bBlink = BestiaryRules_IsBlinking($fMs, $BEST_BLINK_PERIOD_MS, $STAFF_ROOM_PEGGY_BLINK_DURATION_MS)
    Local $sKey = BestiaryRules_NpcKey($iNpc)
    Switch $sKey
        Case $BEST_NPC_JAMES
            BestiaryScreen_DrawJames($hGfx, $iAnim, $fMs, $iFeetX, $iFeetY)
        Case "Einstein"
            Local $iMouthAsset = -1, $iBubble = -1
            If $sAnim = "Talk" Then $iMouthAsset = StaffRoom_GetEinsteinMouthAssetAt($fMs)
            If $sAnim = "Sleep" Then
                $iBubble = StaffRoom_GetEinsteinBubbleFrameAt($fMs)
                $bBlink = True
            EndIf
            Render_DrawStaffRoomEinsteinAt($hGfx, $fFx - Int(Render_GetAssetWidth($ASSET_EINSTEIN) / 2), _
                    $fFy - Render_GetAssetHeight($ASSET_EINSTEIN), False, $bBlink, $iMouthAsset, $iBubble)
        Case "Peggy"
            Local $iPeggyAsset = ($sAnim = "Away" And $g_aAssets[$ASSET_PEGGY_FLIP] <> 0) ? $ASSET_PEGGY_FLIP : $ASSET_PEGGY
            Local $iPeggyMouth = -1
            If $sAnim = "Talk" Then $iPeggyMouth = BestiaryRules_CycleFrame($fMs, $STAFF_ROOM_PEGGY_MOUTH_FRAME_MS, $STAFF_ROOM_PEGGY_MOUTH_FRAME_COUNT)
            Render_DrawStaffRoomPeggyAt($hGfx, $fFx - Int(Render_GetAssetWidth($iPeggyAsset) / 2), _
                    $fFy - Render_GetAssetHeight($iPeggyAsset), $iPeggyAsset, False, $iPeggyMouth, $bBlink)
        Case "Eddy"
            Local $iEddyMouth = -1
            If $sAnim = "Talk" Then $iEddyMouth = BestiaryRules_CycleFrame($fMs, $STAFF_ROOM_EDDY_MOUTH_FRAME_MS, $STAFF_ROOM_EDDY_MOUTH_FRAME_COUNT)
            Render_DrawStaffRoomEddyAt($hGfx, $fFx - Int($STAFF_ROOM_EDDY_FRAME_W / 2), $fFy - $STAFF_ROOM_EDDY_FRAME_H, False, $iEddyMouth, $bBlink)
        Case "Medic"
            BestiaryScreen_DrawMedic($hGfx, $iAnim, $sAnim, $fMs, $fFx, $fFy)
        Case "Livreur"
            BestiaryScreen_DrawLivreur($hGfx, $sAnim, $fMs, $fFx, $fFy, $bBlink)
        Case "CorridorProf"
            Local $iHead = $CORRIDOR_PROF_HEAD_MIDDLE
            If $sAnim = "LookLeft" Then $iHead = $CORRIDOR_PROF_HEAD_LEFT
            If $sAnim = "LookRight" Then $iHead = $CORRIDOR_PROF_HEAD_RIGHT
            Local $iStep = BestiaryRules_CycleFrame($fMs, $CORRIDOR_PROF_WALK_FRAME_MS, UBound($g_aCorridorProfWalkCycle))
            CorridorProf_DrawAt($hGfx, $fFx - 7, $fFy - 21, $g_aCorridorProfWalkCycle[$iStep], $iHead)
        Case "Vieux"
            Vieux_DrawAt($hGfx, $fFx - 8, $fFy - 16, BestiaryRules_CycleFrame($fMs, $VIEUX_BODY_FRAME_MS, $VIEUX_BODY_FRAME_COUNT))
        Case "Skater"
            Local $fHop = (Mod(Int($fMs), $BEST_SKATER_HOP_PERIOD_MS) < $SKATER_HOP_DURATION_MS) ? -$SKATER_HOP_HEIGHT_PX : 0
            Skater_DrawAt($hGfx, $fFx - Int(Render_GetAssetWidth($ASSET_SKATER) / 2), $fFy - Render_GetAssetHeight($ASSET_SKATER), $fHop)
        Case "PassantDog"
            ; Flottement du caniche : l'original tire une cible au hasard toutes les
            ; 120 ms ; un va-et-vient suffit ici, dans les memes bornes.
            Local $fWobbleX = Round($PASSANT_DOG_WOBBLE_X_RANGE * Sin($fMs / 240))
            Local $fWobbleY = Round($PASSANT_DOG_WOBBLE_Y_RANGE * Sin($fMs / 190))
            PassantDog_DrawAt($hGfx, $fFx - 5, $fFy - 34, BestiaryRules_CycleFrame($fMs, $PASSANT_DOG_FEET_FRAME_MS, _
                    $PASSANT_DOG_FEET_FRAME_COUNT), $fWobbleX, $fWobbleY)
        Case "Voleur"
            Voleur_DrawAt($hGfx, $fFx - 9, $fFy - 18, BestiaryRules_CycleFrame($fMs, $VOLEUR_BODY_FRAME_MS, $VOLEUR_BODY_FRAME_COUNT), _
                    BestiaryRules_CycleFrame($fMs, $VOLEUR_HEAD_FRAME_MS, $VOLEUR_HEAD_FRAME_COUNT))
        Case "ForeignEastwood", "ForeignGeneral", "ForeignSamurai"
            Local $iVariant = 0
            If $sKey = "ForeignGeneral" Then $iVariant = 1
            If $sKey = "ForeignSamurai" Then $iVariant = 2
            Local $iForeignFrame = ($sAnim = "TurnHead") ? BestiaryRules_CycleFrame($fMs, $BEST_TURN_HEAD_MS, 2) : 0
            ForeignAssistant_DrawAt($hGfx, ForeignAssistant_GetAssetByVariant($iVariant), $fFx, $fFy, 0, $iForeignFrame)
        Case "Bonaparte", "Skully"
            BestiaryScreen_DrawDecorBuddy($hGfx, ($sKey = "Skully"), $sAnim, $fMs, $fFx, $fFy)
        Case Else
            If StringLeft($sKey, 6) = "Assist" Then BestiaryScreen_DrawAssistant($hGfx, $sKey, $sAnim, $fMs, $fFx, $fFy)
    EndSwitch
EndFunc

; James : clip $iClip de sa feuille, pieds en ($iFeetX, $iFeetY) ecran. Les clips
; joues une fois sont rejoues apres une pause.
Func BestiaryScreen_DrawJames($hGfx, $iClip, $fMs, $iFeetX, $iFeetY)
    Local $hSheet = $g_aAssets[$ASSET_PROF_BODY]
    If $hSheet = 0 Then Return
    If JamesClip_GetMode($iClip) = $JAMES_CLIP_MODE_ONCE Then
        $fMs = BestiaryRules_ReplayMs($fMs, JamesClip_GetDurationMs($iClip), $BEST_REPLAY_PAUSE_MS)
    EndIf
    Local $iCol = JamesClip_GetColumnAtMs($iClip, $fMs)
    Local $iDstX = 0, $iDstY = 0
    Teacher_ComputeSpriteOrigin($iFeetX, $iFeetY, $iDstX, $iDstY)
    If $iClip = $JAMES_ANIM_FRONT_BED Then
        $iDstX += Render_ScaledOffset($JAMES_BED_OFFSET_X)
        $iDstY += Render_ScaledOffset($JAMES_BED_OFFSET_Y)
    EndIf
    Render_DrawCharacterShadow($hGfx, $iFeetX, $iFeetY)
    _GDIPlus_GraphicsDrawImageRectRect($hGfx, $hSheet, $iCol * $JAMES_CELL_WIDTH, $iClip * $JAMES_CELL_HEIGHT, _
            $JAMES_CELL_WIDTH, $JAMES_CELL_HEIGHT, $iDstX - Render_ScaledOffset($JAMES_CELL_PAD_X), _
            $iDstY - Render_ScaledOffset($JAMES_CELL_PAD_Y), Render_ScaledSize($JAMES_CELL_WIDTH), Render_ScaledSize($JAMES_CELL_HEIGHT))
EndFunc

; Infirmiere : les cinq poses de sa feuille (MedicClipsData.au3), puis « parle »
; (pose debout, bouche qui bouge).
Func BestiaryScreen_DrawMedic($hGfx, $iAnim, $sAnim, $fMs, $fFx, $fFy)
    Local $iClip = $iAnim
    Local $iMouth = 0
    If $sAnim = "Talk" Then
        $iClip = $MEDIC_ANIM_STAND
        $iMouth = BestiaryRules_CycleFrame($fMs, $BEST_MEDIC_MOUTH_MS, $MEDIC_MOUTH_FRAME_COUNT)
    EndIf
    If $iClip < 0 Or $iClip >= $MEDIC_CLIP_COUNT Then $iClip = $MEDIC_ANIM_STAND
    If $g_aMedicClipDefs[$iClip][2] = $MEDIC_CLIP_MODE_ONCE Then
        $fMs = BestiaryRules_ReplayMs($fMs, __BestiaryScreen_MedicClipMs($iClip), $BEST_REPLAY_PAUSE_MS)
    EndIf
    ; Case de 24x36, point de l'Iso en (10, 6) : pieds au bas-centre de la case.
    HomeMedic_DrawCellAt($hGfx, $fFx - (Int($MEDIC_CELL_WIDTH / 2) - $MEDIC_CELL_ORIGIN_X), _
            $fFy - ($MEDIC_CELL_HEIGHT - $MEDIC_CELL_ORIGIN_Y), $iClip, HomeMedic_GetCellAt($iClip, $fMs, $iMouth), 1.0)
EndFunc

; Duree d'un passage d'une pose de l'infirmiere ("colonne:ms,...").
Func __BestiaryScreen_MedicClipMs($iClip)
    Local $iTotal = 0
    Local $aSteps = StringSplit($g_aMedicClipDefs[$iClip][4], ",", 2)
    For $i = 0 To UBound($aSteps) - 1
        Local $aPart = StringSplit($aSteps[$i], ":", 2)
        If UBound($aPart) = 2 Then $iTotal += Int($aPart[1])
    Next
    Return $iTotal
EndFunc

Func BestiaryScreen_DrawLivreur($hGfx, $sAnim, $fMs, $fFx, $fFy, $bBlink)
    Local $iRow = $LIVREUR_ROW_STAND_FACE
    Local $bParcel = False
    Local $bBack = False
    Local $bWalk = False
    Switch $sAnim
        Case "StandParcel"
            $iRow = $LIVREUR_ROW_STAND_FACE_PARCEL
            $bParcel = True
        Case "WalkParcel"
            $iRow = $LIVREUR_ROW_WALK_FACE_PARCEL
            $bParcel = True
            $bWalk = True
        Case "Walk"
            $iRow = $LIVREUR_ROW_WALK_FACE
            $bWalk = True
        Case "Back"
            $iRow = $LIVREUR_ROW_STAND_BACK
            $bBack = True
        Case "WalkBack"
            $iRow = $LIVREUR_ROW_WALK_BACK
            $bBack = True
            $bWalk = True
    EndSwitch
    Local $iFrame = $bWalk ? BestiaryRules_CycleFrame($fMs, $LIVREUR_WALK_FRAME_MS, $LIVREUR_WALK_FRAME_COUNT) : 0
    ; Ancre : centre du sprite en ancre + 7, bas en ancre + 21.
    Livreur_DrawSpriteAt($hGfx, $fFx - 7, $fFy - 21, $iRow, $iFrame, $bBack, $bParcel, $bBlink, False, 1.0)
EndFunc

; Assistant de cours : la ligne de sa feuille qui porte l'animation. $bFlip :
; regarde a gauche (feuilles orientees a droite).
Func BestiaryScreen_DrawAssistant($hGfx, $sKey, $sAnim, $fMs, $fFx, $fFy, $bFlip = False)
    Local $iRoster = __BestiaryScreen_AssistRoster($sKey)
    If $iRoster < 0 Then Return
    Local $hSheet = AssistantComposit_GetSheet($iRoster)
    If $hSheet = 0 Then Return
    Local $iLine = $ASSIST_VISUAL_LINE_FACE
    Switch $sAnim
        Case "Walk"
            $iLine = $ASSIST_VISUAL_LINE_WALK_FACE
        Case "Back"
            $iLine = $ASSIST_VISUAL_LINE_BACK
        Case "WalkBack"
            $iLine = $ASSIST_VISUAL_LINE_WALK_BACK
        Case "Idle"
            $iLine = $ASSIST_VISUAL_LINE_IDLE
        Case "Booger"
            $iLine = $ASSIST_VISUAL_LINE_SPECIAL
    EndSwitch
    Local $iFrame = 0
    If $iLine = $ASSIST_VISUAL_LINE_SPECIAL Then
        $iFrame = __BestiaryScreen_BoogerFrame($fMs)
    Else
        Local $iFrameMs = $ASSIST_VISUAL_WALK_FRAME_MS
        If $iLine = $ASSIST_VISUAL_LINE_IDLE Then $iFrameMs = $ASSIST_VISUAL_IDLE_FRAME_MS
        If $iLine = $ASSIST_VISUAL_LINE_FACE And $iRoster = $COURSE_ASSISTANT_TIPPEX Then $iFrameMs = $ASSIST_VISUAL_TIPPEX_IDLE_FRAME_MS
        $iFrame = BestiaryRules_CycleFrame($fMs, $iFrameMs, AssistVisual_GetLineFrameCount($iRoster, $iLine))
    EndIf
    AssistVisual_DrawSpriteAt($hGfx, $hSheet, $fFx - 7, $fFy - 21, 0, $iLine, $iFrame, $bFlip, 1.0, 0, 0)
EndFunc

; Buste de l'assistant $sKey (« AssistPeggy »...) dans la case carree
; ($iBoxX, $iBoxY, $iBoxSize) de la page : sa feuille du jeu, pose de face, image
; fixe, coupee a la tete et au haut du torse (BestiaryRules_BustRect) et agrandie
; au pixel pres. Portraits du classement et du forum (issue #1361). False si la
; cle n'est pas un assistant ou si sa feuille manque.
Func BestiaryScreen_DrawAssistantBust($hGfx, $sKey, $iBoxX, $iBoxY, $iBoxSize)
    Local $iRoster = __BestiaryScreen_AssistRoster($sKey)
    If $iRoster < 0 Then Return False
    Local $hSheet = AssistantComposit_GetSheet($iRoster)
    If $hSheet = 0 Then Return False
    Local $iFrameX = 0
    Local $iFrameY = $ASSIST_VISUAL_LINE_FACE * $ASSIST_VISUAL_FRAME_H
    ; Premiere ligne visible de l'image, lue une fois par feuille.
    Local $sCacheKey = String($iRoster) & "|" & String($hSheet)
    If Not MapExists($g_mBestiaryBustTopRow, $sCacheKey) Then
        $g_mBestiaryBustTopRow[$sCacheKey] = __BestiaryScreen_SheetFirstOpaqueRow($hSheet, $iFrameX, $iFrameY)
    EndIf
    Local $iSrcX = 0, $iSrcY = 0, $iSrcSize = 0
    BestiaryRules_BustRect(Int($g_mBestiaryBustTopRow[$sCacheKey]), $ASSIST_VISUAL_FRAME_W, $ASSIST_VISUAL_FRAME_H, _
            $iSrcX, $iSrcY, $iSrcSize)
    Local $iMode = _GDIPlus_GraphicsGetInterpolationMode($hGfx)
    _GDIPlus_GraphicsSetInterpolationMode($hGfx, 5) ; NearestNeighbor (pixel art)
    _GDIPlus_GraphicsDrawImageRectRect($hGfx, $hSheet, $iFrameX + $iSrcX, $iFrameY + $iSrcY, $iSrcSize, $iSrcSize, _
            $iBoxX, $iBoxY, $iBoxSize, $iBoxSize)
    _GDIPlus_GraphicsSetInterpolationMode($hGfx, $iMode)
    Return True
EndFunc

; Premiere ligne visible de l'image ($iFrameX, $iFrameY) de la feuille.
Func __BestiaryScreen_SheetFirstOpaqueRow($hSheet, $iFrameX, $iFrameY)
    Local $aAlpha[$ASSIST_VISUAL_FRAME_H][$ASSIST_VISUAL_FRAME_W]
    For $y = 0 To $ASSIST_VISUAL_FRAME_H - 1
        For $x = 0 To $ASSIST_VISUAL_FRAME_W - 1
            $aAlpha[$y][$x] = BitAND(BitShift(_GDIPlus_BitmapGetPixel($hSheet, $iFrameX + $x, $iFrameY + $y), 24), 0xFF)
        Next
    Next
    Return BestiaryRules_FirstOpaqueRow($aAlpha, $ASSIST_VISUAL_FRAME_W, $ASSIST_VISUAL_FRAME_H)
EndFunc

Func __BestiaryScreen_AssistRoster($sKey)
    Switch $sKey
        Case "AssistDwayne"
            Return $COURSE_ASSISTANT_DWAYNE
        Case "AssistEddy"
            Return $COURSE_ASSISTANT_EDDY
        Case "AssistMuzot"
            Return $COURSE_ASSISTANT_MUZOT
        Case "AssistNuke"
            Return $COURSE_ASSISTANT_NUKE
        Case "AssistPeggy"
            Return $COURSE_ASSISTANT_PEGGY
        Case "AssistSherlock"
            Return $COURSE_ASSISTANT_SHERLOCK
        Case "AssistTippex"
            Return $COURSE_ASSISTANT_TIPPEX
        Case "AssistTizoc"
            Return $COURSE_ASSISTANT_TIZOC
    EndSwitch
    Return -1
EndFunc

; Crotte de nez d'Eddy : la sequence du jeu ($g_aAssistEddyBogerSeq), puis une
; pause sur sa premiere image.
Func __BestiaryScreen_BoogerFrame($fMs)
    Local $iTotal = 0
    For $i = 0 To UBound($g_aAssistEddyBogerSeq) - 1
        $iTotal += Int($g_aAssistEddyBogerSeq[$i][1])
    Next
    Local $iT = BestiaryRules_ReplayMs($fMs, $iTotal, $BEST_BOOGER_PAUSE_MS)
    Local $iAcc = 0
    For $i = 0 To UBound($g_aAssistEddyBogerSeq) - 1
        $iAcc += Int($g_aAssistEddyBogerSeq[$i][1])
        If $iT < $iAcc Then Return Int($g_aAssistEddyBogerSeq[$i][0])
    Next
    Return Int($g_aAssistEddyBogerSeq[0][0])
EndFunc

; Bonaparte et Skully, les squelettes de la salle : leur petit saut au clic,
; l'autre tete de Bonaparte, Skully retourne.
Func BestiaryScreen_DrawDecorBuddy($hGfx, $bSkully, $sAnim, $fMs, $fFx, $fFy)
    Local $iBody = $bSkully ? $ASSET_SKULLY_BODY : $ASSET_BONAPARTE_BODY
    Local $fX = $fFx - Int(Render_GetAssetWidth($iBody) / 2)
    Local $fY = $fFy - Render_GetAssetHeight($iBody)
    Local $iHopY = 0
    If $sAnim = "Hop" Then
        Local $fProgress = Mod(Int($fMs), $BEST_HOP_PERIOD_MS) / $DECORFX_HOP_DURATION_MS
        If $fProgress < 1 Then $iHopY = SkillHop_OffsetY($fProgress, $DECORFX_HOP_HEIGHT_WORLD_PX, $WORLD_RENDER_SCALE)
    EndIf
    If $bSkully Then
        Render_DrawAssetWorldToGraphics($hGfx, $ASSET_SKULLY_SHADOW, $fX, $fY)
        Render_DrawSkullyToGraphics($hGfx, $fX, $fY, 0, $iHopY, ($sAnim = "Flipped") ? 1 : 0, 0)
    Else
        Render_DrawBonaparteToGraphics($hGfx, $fX, $fY, 0, $iHopY, ($sAnim = "AltHead") ? 1 : 0)
    EndIf
EndFunc

;--- Eleve de l'editeur ----------------------------------------------------------

; L'eleve du look courant dans l'animation choisie, pieds en ($iFeetX, $iFeetY)
; ecran, a $BEST_STUDENT_ZOOM fois l'echelle du monde. Memes couches et meme ordre
; que la classe (Student_DrawLook*ToGraphics).
Func BestiaryScreen_DrawStudent($hGfx, $fMs, $iFeetX, $iFeetY)
    If UBound($g_aBestiaryLook) <> $SLOOK_FIELD_COUNT Then Return
    BestiaryScreen_EnsureTintLayers()

    Local $iSex = $g_aBestiaryLook[$SLOOK_SEX]
    Local $iSkin = $g_aBestiaryLook[$SLOOK_SKIN_TINT]
    Local $iArms = $STUDENT_ARMS_IDLE_SEATED
    Local $iEyes = $g_aBestiaryLook[$SLOOK_EYES]
    Local $iMouth = $g_aBestiaryLook[$SLOOK_MOUTH]
    Local $iFoot = 0
    Local $bKo = False
    Local $iFaceX = 0
    Local $iBobY = 0
    Switch $g_iBestiaryStudentAnim
        Case $BEST_SANIM_STAND
            $iArms = $STUDENT_ARMS_IDLE_STAND
        Case $BEST_SANIM_WALK
            Local $iStep = WalkCadence_StudentStep($fMs)
            $iArms = WalkCadence_StudentArmsColumn($iStep)
            $iFoot = WalkCadence_StudentFootFrame($iStep)
        Case $BEST_SANIM_CROSSED
            $iArms = $STUDENT_ARMS_CROSSED
        Case $BEST_SANIM_HOLD_HEAD
            $iArms = $STUDENT_ARMS_HOLD_HEAD
        Case $BEST_SANIM_RAISE_HAND
            $iArms = $STUDENT_ARMS_RAISE_HAND
        Case $BEST_SANIM_KO
            $bKo = True
            $iArms = $STUDENT_ARMS_IDLE_STAND
            $iEyes = $STUDENT_EYES_KO
            $iMouth = $STUDENT_MOUTH_NONE
        Case $BEST_SANIM_ASLEEP
            $iEyes = $STUDENT_EYES_ASLEEP
        Case Else
            Local $iPose = BestiaryRules_StudentAnimPose($g_iBestiaryStudentAnim)
            If $iPose >= 0 And $iPose < $SKS_SA_COUNT Then
                If $SKS_SA_TABLE[$iPose][0] >= 0 Then $iMouth = $SKS_SA_TABLE[$iPose][0]
                If $SKS_SA_TABLE[$iPose][1] >= 0 Then $iEyes = $SKS_SA_TABLE[$iPose][1]
                If $SKS_SA_TABLE[$iPose][2] >= 0 Then $iArms = $SKS_SA_TABLE[$iPose][2]
                Switch $SKS_SA_TABLE[$iPose][3]
                    Case $SKS_SA_ANIM_TALK
                        $iMouth = (BestiaryRules_CycleFrame($fMs, $SKS_TALK_FRAME_MS, 2) = 0) ? $STUDENT_MOUTH_OOH : $STUDENT_MOUTH_SOURIRE
                    Case $SKS_SA_ANIM_WRITE
                        $iArms = $STUDENT_ARMS_WRITE_FIRST + BestiaryRules_CycleFrame($fMs, $SKS_WRITE_FRAME_MS, $STUDENT_ARMS_WRITE_FRAME_COUNT)
                    Case $SKS_SA_ANIM_CRY
                        $iFaceX = Render_ScaledOffset(StudentCryRules_LookX($fMs))
                    Case $SKS_SA_ANIM_LAUGH
                        $iBobY = StateFx_LaughBobY($fMs)
                EndSwitch
            EndIf
    EndSwitch

    ; Zoom autour des pieds : l'ancre du sprite (centre en ancre + 7, bas en
    ; ancre + 21, en unites monde) tombe en (-14, -42) du repere agrandi.
    _GDIPlus_GraphicsTranslateTransform($hGfx, $iFeetX, $iFeetY)
    _GDIPlus_GraphicsScaleTransform($hGfx, $BEST_STUDENT_ZOOM, $BEST_STUDENT_ZOOM)
    Local $iX = -Render_ScaledOffset(7)
    Local $iY = -Render_ScaledOffset(21)
    Student_DrawLookBodyToGraphics($hGfx, $iSkin, $g_aBestiaryTintLayers[$STUDENT_TINT_TOP], $g_aBestiaryTintLayers[$STUDENT_TINT_BOTTOM], $iX, $iY)
    If $bKo Then Student_DrawLookArmsToGraphics($hGfx, $iSex, $iArms, $iSkin, $iX, $iY)
    If $iFoot >= 0 Then Student_DrawLookFeetToGraphics($hGfx, $iFoot, $iX, $iY)
    Local $bArmsOverHead = ($iArms = $STUDENT_ARMS_RAISE_HAND)
    If Not $bKo And Not $bArmsOverHead Then
        Student_DrawLookArmsToGraphics($hGfx, $iSex, $iArms, $iSkin, $iX, $iY + Render_ScaledOffset(StateFx_LaughArmsY($iBobY, False)))
    EndIf
    Local $iHeadX = $iX
    Local $iHeadY = $iY + Render_ScaledOffset($iBobY)
    If $bKo Then
        $iHeadX += Render_ScaledOffset($STUDENT_KO_HEAD_OFFSET_X)
        $iHeadY += Render_ScaledOffset($STUDENT_KO_HEAD_OFFSET_Y)
    EndIf
    Student_DrawLookHeadToGraphics($hGfx, $iSex, $g_aBestiaryLook[$SLOOK_HEAD], $iEyes, $iMouth, _
            $g_aBestiaryTintLayers[$STUDENT_TINT_HAIR], $iSkin, $iFaceX, $iHeadX, $iHeadY)
    If $bArmsOverHead Then Student_DrawLookArmsToGraphics($hGfx, $iSex, $iArms, $iSkin, $iX, $iY)
    ; Inverse exact plutot que ResetTransform (#703).
    _GDIPlus_GraphicsScaleTransform($hGfx, 1 / $BEST_STUDENT_ZOOM, 1 / $BEST_STUDENT_ZOOM)
    _GDIPlus_GraphicsTranslateTransform($hGfx, -$iFeetX, -$iFeetY)
EndFunc

;--- Outils de dessin ------------------------------------------------------------

Func __BestiaryScreen_DrawCentered($hGfx, $sText, $iX, $iY, $iW, $iSize, $iColor, $bBold)
    Local $iTw = RenderOutGameUi_MeasureTextWidth($hGfx, $sText, $iSize, $bBold)
    If $iTw > $iW Then $iTw = $iW
    RenderOutGameUi_DrawText($hGfx, $sText, $iX + Int(($iW - $iTw) / 2), $iY, $iSize, $iColor, $bBold, $iTw + 8, 18)
EndFunc

Func __BestiaryScreen_DrawArrow($hGfx, $sGlyph, $iX, $iY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iY, $BEST_SEL_ARROW_W, $BEST_SEL_ARROW_H, $COLOR_BRAND_BUTTON)
    __BestiaryScreen_DrawCentered($hGfx, $sGlyph, $iX, $iY + 2, $BEST_SEL_ARROW_W, 10, $COLOR_WHITE, True)
EndFunc
