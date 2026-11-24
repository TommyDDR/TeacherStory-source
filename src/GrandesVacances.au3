#include-once

; Écran « Grandes vacances » (issue #391).
; Atteint au plafond de grade via le bouton « Grandes vacances » (issue #389),
; depuis le hub ou la sidebar de l'écran « Chez soi ». Propose de choisir une
; compétence débloquée à conserver pour l'année suivante (passage de grade).
;
; Le bouton « Oui, je passe au grade supérieur » déclenche le passage de grade
; effectif (issue #401) : la compétence sélectionnée est conservée définitivement,
; James repart au niveau 1 / 0 XP au grade supérieur, les autres compétences
; déblocables sont retirées, et l'écran de choix de mission s'ouvre. Voir
; GrandesVacances_ConfirmGradeUp().
;
; Rendu mis en cache plein écran (comme « Chez soi ») : l'écran est statique tant
; que la sélection ne change pas, on ne reconstruit le bitmap que sur changement
; de clé (sélection + signature de déblocages), sinon on re-blitte simplement.

; Couleurs (alignées sur SkillChoice / onglets Chez soi).
Global Const $GV_TITLE_COLOR = $COLOR_BRAND_ORANGE
Global Const $GV_TEXT_COLOR = $COLOR_BRAND_TEAL
Global Const $GV_PANEL_BORDER_COLOR = $COLOR_BRAND_TEAL_MUTED
; Boutons actifs : style « fin » commun (RenderOutGameUi_DrawButtonRect, issue #599).
Global Const $GV_BTN_DISABLED_BG = $COLOR_BTN_DISABLED_BG
Global Const $GV_BTN_DISABLED_TEXT = $COLOR_BTN_DISABLED_TEXT
Global Const $GV_YELLOW_BG = 0xFFFCF3B5
Global Const $GV_YELLOW_BORDER = 0xFFE3C95A

Global Const $GV_PAD = 16
; Mêmes dimensions que la grille de SkillChoice (littéraux pour éviter une
; dépendance d'ordre d'init au niveau racine du module).
Global Const $GV_ICON = 40
Global Const $GV_ICON_GAP = 6
Global Const $GV_BTN_H = 24

; Bas de la feuille mesuré (GrandesVacances_GetSheetBottom).
Global $g_iGvSheetBottom = 0
Global $g_sGvSheetBottomKey = ""

Global $g_bGrandesVacancesActive = False
; Écran d'origine : True = ouvert depuis « Chez soi » (retour vers Chez soi),
; False = ouvert depuis le hub (retour vers le jeu).
Global $g_bGvFromChezSoi = False
; Compétence sélectionnée (déplacée dans la case) : type + id, ou "" / -1.
Global $g_sGvSelType = ""
Global $g_iGvSelId = -1

; Hit-rects (coords écran). Skills sélectionnables : [n][6] = x,y,w,h,type,id.
Global $g_aGvSkillRects[0][6]
; Case de la compétence choisie : x,y,w,h (w=0 si vide).
Global $g_aGvBoxRect[4] = [0, 0, 0, 0]
; Bouton « Oui, je passe au grade supérieur » : x,y,w,h (w=0 si désactivé).
Global $g_aGvConfirmRect[4] = [0, 0, 0, 0]
; Bouton « Je reste au grade actuel » : x,y,w,h.
Global $g_aGvStayRect[4] = [0, 0, 0, 0]

; Cache plein écran.
Global $g_hGvPageCache = 0
Global $g_hGvPageCacheGfx = 0
Global $g_sGvCacheKey = ""
Global $g_iGvCacheW = 0
Global $g_iGvCacheH = 0

Func GrandesVacances_IsActive()
    Return $g_bGrandesVacancesActive
EndFunc

Func GrandesVacances_Enter($bFromChezSoi = False)
    If $g_bGrandesVacancesActive Then
        Return
    EndIf
    $g_bGvFromChezSoi = $bFromChezSoi
    $g_sGvSelType = ""
    $g_iGvSelId = -1
    $g_sGvCacheKey = ""
    GrandesVacances_ResetRects()
    $g_bGrandesVacancesActive = True
EndFunc

Func GrandesVacances_Exit()
    If Not $g_bGrandesVacancesActive Then
        Return
    EndIf
    $g_bGrandesVacancesActive = False
    GrandesVacances_DisposePageCache()
EndFunc

Func GrandesVacances_ResetRects()
    ReDim $g_aGvSkillRects[0][6]
    For $i = 0 To 3
        $g_aGvBoxRect[$i] = 0
        $g_aGvConfirmRect[$i] = 0
        $g_aGvStayRect[$i] = 0
    Next
EndFunc

Func GrandesVacances_DisposePageCache()
    If $g_hGvPageCacheGfx <> 0 Then
        _GDIPlus_GraphicsDispose($g_hGvPageCacheGfx)
        $g_hGvPageCacheGfx = 0
    EndIf
    If $g_hGvPageCache <> 0 Then
        _GDIPlus_BitmapDispose($g_hGvPageCache)
        $g_hGvPageCache = 0
    EndIf
    $g_iGvCacheW = 0
    $g_iGvCacheH = 0
    $g_sGvCacheKey = ""
EndFunc

; === Données ================================================================

; Liste ordonnée des compétences débloquées (actives puis passives), filtrée sur
; ce que le joueur possède. Retourne un tableau [n][2] = type, id.
Func GrandesVacances_BuildUnlockedList()
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()

    Local $aList[0][2]
    Local $iN = 0
    For $i = 0 To UBound($g_aSkillChoiceGridActives) - 1
        Local $iId = Int($g_aSkillChoiceGridActives[$i])
        If Skills_IsUnlocked($iId) Then
            ReDim $aList[$iN + 1][2]
            $aList[$iN][0] = $SKILL_CHOICE_TYPE_ACTIVE
            $aList[$iN][1] = $iId
            $iN += 1
        EndIf
    Next
    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        Local $iPid = Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID])
        If SkillChoice_IsPassiveSkillOwned($iPid) Then
            ReDim $aList[$iN + 1][2]
            $aList[$iN][0] = $SKILL_CHOICE_TYPE_PASSIVE
            $aList[$iN][1] = $iPid
            $iN += 1
        EndIf
    Next
    Return $aList
EndFunc

; Compétences déjà conservées (toutes années confondues) : lignes de choix dont
; conserved_grade > 0. La liste s'accumule d'une compétence par grade conservé.
; Retourne un tableau [n][2] = type, id, ordonné par grade de conservation.
Func GrandesVacances_BuildConservedList()
    Local $aList[0][2]
    Local $iN = 0
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_CONSERVED_GRADE]) <= 0 Then
            ContinueLoop
        EndIf
        Local $iChosen = Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN])
        If $iChosen < 0 Then
            ContinueLoop
        EndIf
        ReDim $aList[$iN + 1][2]
        $aList[$iN][0] = $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE]
        $aList[$iN][1] = $iChosen
        $iN += 1
    Next
    Return $aList
EndFunc

; Une compétence (type,id) est-elle sélectionnable pour conservation ? Vrai si
; elle n'est pas déjà conservée et que son prérequis de chaîne est conservé.
Func GrandesVacances_IsSelectable($sType, $iId)
    If SkillChoice_IsConserved($sType, $iId) Then
        Return False
    EndIf
    Return SkillChoice_IsChainPrereqConserved($sType, $iId)
EndFunc

; Asset d'une compétence selon son type.
Func GrandesVacances_GetSkillAsset($sType, $iId)
    If $sType = $SKILL_CHOICE_TYPE_PASSIVE Then
        Return $ASSET_SKILL_PASSIVE_0 + Int($iId)
    EndIf
    Local $iIndex = Skills_GetIndexById(Int($iId))
    If $iIndex >= 0 Then
        Return Int($g_aSkillCache[$iIndex][$SKILL_DEF_ASSET_ID])
    EndIf
    Return -1
EndFunc

Func GrandesVacances_HasSelection()
    Return ($g_sGvSelType <> "" And $g_iGvSelId >= 0)
EndFunc

; === Rendu ==================================================================

Func GrandesVacances_BuildCacheKey()
    Local $sKey = "gv|from" & ($g_bGvFromChezSoi ? 1 : 0) & "|z" & ZoomedPage_GetZoom() & "w" & ZoomedPage_GetZoneW()
    $sKey &= GrandesVacances_BuildContentKey()
    ; Survol des boutons Confirmer / Rester : leur couleur change avec la souris,
    ; la page en cache doit donc être reconstruite à chaque transition (issue #599).
    $sKey &= "|bh" & (GrandesVacances_IsConfirmHovered() ? 1 : 0) & (GrandesVacances_IsStayHovered() ? 1 : 0)
    Return $sKey
EndFunc

; Ce dont dépendent les textes et les grilles de la page.
Func GrandesVacances_BuildContentKey()
    Local $sKey = "|" & L10n_Locale() & "|sel" & $g_sGvSelType & ":" & $g_iGvSelId
    ; Signature de déblocages : change à un déblocage ou une montée de niveau.
    $sKey &= "|sig" & UBound($g_aSkillChoices) & ":" & Int($g_tScene[$SCENE_PROF_LEVEL]) & ":" & Int($g_tScene[$SCENE_PROF_GRADE])
    ; Signature des conservés : change à chaque conservation (grisage + panneau droit).
    Local $iConservedSig = 0
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_CONSERVED_GRADE]) > 0 Then
            $iConservedSig += 1
        EndIf
    Next
    $sKey &= "|cons" & $iConservedSig
    Return $sKey
EndFunc

; Bas de la feuille (coordonnées de base) pour une zone large de $iZoneW : la
; feuille s'allonge avec les textes et les grilles repliés (issue #1452). Mesuré
; une fois par largeur et contenu.
Func GrandesVacances_GetSheetBottom($iZoneW)
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hGfx = 0 Then Return $OUT_UI_PAGE_SHEET_BOTTOM
    Local $sKey = $iZoneW & GrandesVacances_BuildContentKey()
    If $sKey == $g_sGvSheetBottomKey Then Return $g_iGvSheetBottom

    Local $iLeftW = 0, $iRightW = 0
    GrandesVacances_GetPanelWidths($iZoneW + (2 * $OUT_UI_PAPER_PAD_X), $iLeftW, $iRightW)
    Local $iBottom = GrandesVacances_LayoutLeftPanel($hGfx, 0, $OUT_UI_PAPER_Y, $iLeftW, False)
    Local $iRightBottom = GrandesVacances_LayoutRightPanel($hGfx, 0, $OUT_UI_PAPER_Y, $iRightW, False)
    If $iRightBottom > $iBottom Then $iBottom = $iRightBottom
    $iBottom += $GV_PAD
    If $iBottom < $OUT_UI_PAGE_SHEET_BOTTOM Then $iBottom = $OUT_UI_PAGE_SHEET_BOTTOM
    $g_iGvSheetBottom = $iBottom
    $g_sGvSheetBottomKey = $sKey
    Return $iBottom
EndFunc

; Panneaux de la feuille : gauche ~66 %, droit ~33 %.
Func GrandesVacances_GetPanelWidths($iPaperW, ByRef $iLeftW, ByRef $iRightW)
    $iLeftW = Int($iPaperW * 2 / 3)
    $iRightW = $iPaperW - $iLeftW
EndFunc

Func GrandesVacances_EnsurePageCache($iW, $iH)
    If $g_hGvPageCache <> 0 And $g_hGvPageCacheGfx <> 0 _
            And $g_iGvCacheW = $iW And $g_iGvCacheH = $iH Then
        Return
    EndIf
    GrandesVacances_DisposePageCache()

    $g_hGvPageCache = Render_CreateOffscreenBitmap($iW, $iH, $g_hGvPageCacheGfx)
    If $g_hGvPageCache = 0 Then
        Return
    EndIf
    Render_ConfigurePixelArtGraphics($g_hGvPageCacheGfx, False)
    $g_iGvCacheW = $iW
    $g_iGvCacheH = $iH
    $g_sGvCacheKey = ""
EndFunc

Func GrandesVacances_Render()
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    GrandesVacances_EnsurePageCache($iLogicalW, $iLogicalH)
    Local $sKey = GrandesVacances_BuildCacheKey()

    ; Cache valide et inchangé : on re-blitte. Les hit-rects restent valides car
    ; la mise en page ne dépend que de la sélection (incluse dans la clé).
    If $g_hGvPageCache <> 0 And $sKey == $g_sGvCacheKey Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hGvPageCache, 0, 0, $iLogicalW, $iLogicalH)
        Return
    EndIf

    Local $hDst = ($g_hGvPageCacheGfx <> 0) ? $g_hGvPageCacheGfx : $hGfx

    _GDIPlus_GraphicsClear($hDst, $BG_COLOR)
    RenderOutGameUi_DrawBackground($hDst)

    ; Une seule zone « papier » continue, tuilée une fois. Les deux panneaux
    ; (gauche ~66 %, droit ~33 %) sont des régions de contenu de ce même papier,
    ; sans fond bois entre elles.
    Local $iZoneX = $OUT_UI_PAPER_X
    Local $iZoneY = $OUT_UI_PAPER_Y
    Local $iZoneW = $OUT_UI_PAPER_W
    Local $iZoneH = GrandesVacances_GetSheetBottom(ZoomedPage_GetZoneW()) - $iZoneY
    ; Feuille a sa taille finale ; les deux panneaux sont agrandis par le zoom de
    ; la fenetre (issue #1340), mis en page en x1.
    RenderOutGameUi_DrawSheet($hDst, $iZoneY, ZoomedPage_ToPageY($iZoneY + $iZoneH) - $iZoneY)

    Local $iLeftW = 0, $iRightW = 0
    GrandesVacances_GetPanelWidths($iZoneW, $iLeftW, $iRightW)
    Local $iLeftX = $iZoneX
    Local $iRightX = $iLeftX + $iLeftW

    Local $hZone = ZoomedPage_BeginZone($hDst, $iZoneY, $iZoneY + $iZoneH)
    GrandesVacances_LayoutLeftPanel($hZone, $iLeftX, $iZoneY, $iLeftW, True)
    GrandesVacances_LayoutRightPanel($hZone, $iRightX, $iZoneY, $iRightW, True)
    ZoomedPage_EndZone($hDst)

    ; Zones de clic et de survol : coordonnees de base -> ecran (la page ne
    ; defile pas).
    ZoomedPage_ScaleRectCols($g_aGvSkillRects, 0, 1, 2, 3)
    ZoomedPage_ScaleRect1D($g_aGvBoxRect)
    ZoomedPage_ScaleRect1D($g_aGvConfirmRect)
    ZoomedPage_ScaleRect1D($g_aGvStayRect)

    $g_sGvCacheKey = $sKey
    If $g_hGvPageCache <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hGvPageCache, 0, 0, $iLogicalW, $iLogicalH)
    EndIf
EndFunc

; Mesure ($bDraw = False) et dessin partagent le meme code ; renvoie le bas.
Func GrandesVacances_LayoutLeftPanel($hGfx, $iX, $iY, $iW, $bDraw)
    Local $iContentX = $iX + $GV_PAD
    Local $iContentW = $iW - (2 * $GV_PAD)
    Local $iCursorY = $iY + $GV_PAD

    ; Zone informative : titre + description.
    If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Vacances_Title"), $iContentX, $iCursorY, 16, $GV_TITLE_COLOR, True, $iContentW, 26)
    $iCursorY += 30

    ; Intro en gras (sans puce).
    Local $sIntro = GrandesVacances_GetIntroText()
    Local $iIntroH = GrandesVacances_MeasureWrappedHeight($hGfx, $sIntro, 9, True, $iContentW)
    If $iIntroH < 14 Then $iIntroH = 14
    If $bDraw Then RenderOutGameUi_DrawText($hGfx, $sIntro, $iContentX, $iCursorY, 9, $GV_TEXT_COLOR, True, $iContentW, $iIntroH + 4)
    $iCursorY += $iIntroH + 6

    ; Puces : le glyphe « • » reste calé à gauche, le texte est rendu dans une
    ; colonne indentée (indentation suspendue) pour que les lignes enroulées
    ; s'alignent sous le texte et non sous la puce.
    Local $iBulletIndent = RenderOutGameUi_MeasureTextWidth($hGfx, "• ", 9, False) + 2
    Local $iBulletTextW = $iContentW - $iBulletIndent
    Local $aBullets = GrandesVacances_BuildDescription()
    For $i = 0 To UBound($aBullets) - 1
        Local $iLineH = GrandesVacances_MeasureWrappedHeight($hGfx, $aBullets[$i], 9, False, $iBulletTextW)
        If $iLineH < 14 Then $iLineH = 14
        If $bDraw Then RenderOutGameUi_DrawText($hGfx, "•", $iContentX, $iCursorY, 9, $GV_TEXT_COLOR, False, $iBulletIndent, 16)
        If $bDraw Then RenderOutGameUi_DrawText($hGfx, $aBullets[$i], $iContentX + $iBulletIndent, $iCursorY, 9, $GV_TEXT_COLOR, False, $iBulletTextW, $iLineH + 4)
        $iCursorY += $iLineH + 4
    Next
    $iCursorY += 40

    ; Bloc de choix de la compétence à conserver.
    If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Vacances_NextYearTitle"), $iContentX, $iCursorY, 13, $GV_TEXT_COLOR, True, $iContentW, 20)
    $iCursorY += 22
    If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Vacances_ChooseSkill"), $iContentX, $iCursorY, 10, $GV_TEXT_COLOR, False, $iContentW, 16)
    $iCursorY += 20

    ; Grille des compétences sélectionnables (multi-lignes).
    Local $iGridBottom = GrandesVacances_LayoutSkillGrid($hGfx, $iContentX, $iCursorY, $iContentW, $bDraw)
    $iCursorY = $iGridBottom + 12

    ; Case (empty.png ou compétence choisie) + bouton « Oui ... ».
    Local $iBoxX = $iContentX
    Local $iBoxY = $iCursorY
    If $bDraw Then GrandesVacances_DrawBox($hGfx, $iBoxX, $iBoxY)
    If $bDraw Then GrandesVacances_DrawConfirmButton($hGfx, $iBoxX + $GV_ICON + 12, $iBoxY + Int(($GV_ICON - $GV_BTN_H) / 2))
    $iCursorY += $GV_ICON + 16

    ; Zone « Pas décidé ? ».
    If $bDraw Then RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Vacances_NotDecided"), $iContentX, $iCursorY, 11, $GV_TEXT_COLOR, True, $iContentW, 18)
    $iCursorY += 18
    Local $sNote = L10n_Get("Vacances_NotDecidedNote")
    Local $iNoteH = GrandesVacances_MeasureWrappedHeight($hGfx, $sNote, 9, False, $iContentW)
    If $iNoteH < 14 Then $iNoteH = 14
    If $bDraw Then RenderOutGameUi_DrawText($hGfx, $sNote, $iContentX, $iCursorY, 9, $GV_TEXT_COLOR, False, $iContentW, $iNoteH + 4)
    $iCursorY += $iNoteH + 10

    ; Bouton « Je reste au grade actuel ».
    If $bDraw Then GrandesVacances_DrawStayButton($hGfx, $iContentX, $iCursorY)
    Return $iCursorY + $GV_BTN_H
EndFunc

; Grille des compétences débloquées sélectionnables. La compétence choisie (dans
; la case) est exclue, les autres se décalent pour ne pas laisser de trou. Les
; compétences déjà conservées sont semi-transparentes et non cliquables.
; Retourne le bas (y) de la grille.
Func GrandesVacances_LayoutSkillGrid($hGfx, $iX, $iY, $iW, $bDraw)
    Local $aList = GrandesVacances_BuildUnlockedList()
    Local $iStep = $GV_ICON + $GV_ICON_GAP
    Local $iCols = Int(($iW + $GV_ICON_GAP) / $iStep)
    If $iCols < 1 Then $iCols = 1

    If $bDraw Then ReDim $g_aGvSkillRects[0][6]
    Local $iRectN = 0
    Local $iSlot = 0
    For $i = 0 To UBound($aList) - 1
        Local $sType = $aList[$i][0]
        Local $iId = Int($aList[$i][1])
        ; La compétence choisie est retirée de la liste (affichée dans la case).
        If GrandesVacances_HasSelection() And $sType = $g_sGvSelType And $iId = $g_iGvSelId Then
            ContinueLoop
        EndIf
        $iSlot += 1
        If Not $bDraw Then ContinueLoop

        Local $iIconX = $iX + (Mod($iSlot - 1, $iCols) * $iStep)
        Local $iIconY = $iY + (Int(($iSlot - 1) / $iCols) * $iStep)
        Local $iAsset = GrandesVacances_GetSkillAsset($sType, $iId)
        ; Non sélectionnable = déjà conservée OU prérequis de chaîne non conservé.
        Local $bSelectable = GrandesVacances_IsSelectable($sType, $iId)
        Local $fAlpha = $bSelectable ? 1.0 : $SKILL_CHOICE_SEEN_ALPHA
        SkillChoice_DrawIconScaled($hGfx, $iAsset, $iIconX, $iIconY, $GV_ICON, $fAlpha)

        ; Seules les compétences sélectionnables ont un hit-rect.
        If $bSelectable Then
            ReDim $g_aGvSkillRects[$iRectN + 1][6]
            $g_aGvSkillRects[$iRectN][0] = $iIconX
            $g_aGvSkillRects[$iRectN][1] = $iIconY
            $g_aGvSkillRects[$iRectN][2] = $GV_ICON
            $g_aGvSkillRects[$iRectN][3] = $GV_ICON
            $g_aGvSkillRects[$iRectN][4] = $sType
            $g_aGvSkillRects[$iRectN][5] = $iId
            $iRectN += 1
        EndIf
    Next

    If $iSlot < 1 Then
        Return $iY
    EndIf
    Local $iRows = Int(($iSlot + $iCols - 1) / $iCols)
    Return $iY + ($iRows * $iStep) - $GV_ICON_GAP
EndFunc

Func GrandesVacances_DrawBox($hGfx, $iX, $iY)
    If GrandesVacances_HasSelection() Then
        Local $iAsset = GrandesVacances_GetSkillAsset($g_sGvSelType, $g_iGvSelId)
        SkillChoice_DrawIconScaled($hGfx, $iAsset, $iX, $iY, $GV_ICON, 1.0)
    ElseIf $g_aAssets[$ASSET_WWW_EMPTY] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$ASSET_WWW_EMPTY], $iX, $iY, $GV_ICON, $GV_ICON)
    Else
        RenderOutGameUi_DrawRect($hGfx, $iX, $iY, $GV_ICON, $GV_ICON, $GV_PANEL_BORDER_COLOR)
    EndIf
    ; Hit-rect de la case (pour annuler la sélection en re-cliquant).
    $g_aGvBoxRect[0] = $iX
    $g_aGvBoxRect[1] = $iY
    $g_aGvBoxRect[2] = GrandesVacances_HasSelection() ? $GV_ICON : 0
    $g_aGvBoxRect[3] = $GV_ICON
EndFunc

; Survol des boutons de la page (dessinée en cache : l'état entre dans la clé
; de cache, la page est reconstruite quand il change) (issue #599).
Func GrandesVacances_IsConfirmHovered()
    Return GrandesVacances_PointInRect($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y], $g_aGvConfirmRect)
EndFunc

Func GrandesVacances_IsStayHovered()
    Return GrandesVacances_PointInRect($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y], $g_aGvStayRect)
EndFunc

Func GrandesVacances_DrawConfirmButton($hGfx, $iX, $iY)
    Local $sLabel = L10n_Get("Vacances_ConfirmButton")
    Local $bEnabled = GrandesVacances_HasSelection()
    Local $iBtnW = RenderOutGameUi_MeasureButtonWidth($hGfx, $sLabel, 9, False)

    ; Bouton « fin » (issue #599) ; désactivé : couleurs grisées conservées.
    If $bEnabled Then
        RenderOutGameUi_DrawButtonRect($hGfx, $sLabel, $iX, $iY, $iBtnW, $GV_BTN_H, 9, False, GrandesVacances_IsConfirmHovered())
    Else
        RenderOutGameUi_DrawButtonRect($hGfx, $sLabel, $iX, $iY, $iBtnW, $GV_BTN_H, 9, False, False, $GV_BTN_DISABLED_BG, $GV_BTN_DISABLED_TEXT)
    EndIf

    ; Hit-rect actif seulement si une compétence est sélectionnée.
    $g_aGvConfirmRect[0] = $iX
    $g_aGvConfirmRect[1] = $iY
    $g_aGvConfirmRect[2] = $bEnabled ? $iBtnW : 0
    $g_aGvConfirmRect[3] = $GV_BTN_H
EndFunc

Func GrandesVacances_DrawStayButton($hGfx, $iX, $iY)
    Local $sLabel = L10n_Get("Vacances_StayButton")
    Local $iBtnW = RenderOutGameUi_MeasureButtonWidth($hGfx, $sLabel, 9, False)
    RenderOutGameUi_DrawButtonRect($hGfx, $sLabel, $iX, $iY, $iBtnW, $GV_BTN_H, 9, False, GrandesVacances_IsStayHovered())
    $g_aGvStayRect[0] = $iX
    $g_aGvStayRect[1] = $iY
    $g_aGvStayRect[2] = $iBtnW
    $g_aGvStayRect[3] = $GV_BTN_H
EndFunc

; Mesure ($bDraw = False) et dessin partagent le meme code ; renvoie le bas.
Func GrandesVacances_LayoutRightPanel($hGfx, $iX, $iY, $iW, $bDraw)
    Local $iInnerPad = 10
    ; Marges verticales haut/bas du cadre jaune.
    Local $iVMargin = 40
    Local $iBoxX = $iX + $GV_PAD
    Local $iBoxY = $iY + $GV_PAD
    Local $iBoxW = $iW - (2 * $GV_PAD)
    Local $iContentX = $iBoxX + $iInnerPad
    Local $iContentW = $iBoxW - (2 * $iInnerPad)

    Local $sIntro = L10n_Get("Vacances_ConservedIntro")
    Local $iIntroH = GrandesVacances_MeasureWrappedHeight($hGfx, $sIntro, 9, False, $iContentW)
    If $iIntroH < 14 Then $iIntroH = 14

    ; Liste des compétences conservées (vide pour l'instant, cf. périmètre US).
    Local $aConserved = GrandesVacances_BuildConservedList()
    Local $iStep = $GV_ICON + $GV_ICON_GAP
    Local $iCols = Int(($iContentW + $GV_ICON_GAP) / $iStep)
    If $iCols < 1 Then $iCols = 1
    Local $iCount = UBound($aConserved)

    ; Hauteur de la zone des skills : ajustée au nombre de lignes ; par défaut
    ; (aucun skill) l'équivalent d'une ligne vide pour ne pas coller au texte.
    Local $iSkillsAreaH = GrandesVacances_MeasureWrappedHeight($hGfx, "Ag", 9, False, $iContentW)
    If $iSkillsAreaH < 14 Then $iSkillsAreaH = 14
    If $iCount > 0 Then
        Local $iRows = Int(($iCount + $iCols - 1) / $iCols)
        $iSkillsAreaH = ($iRows * $iStep) - $GV_ICON_GAP
    EndIf

    ; La zone jaune s'adapte à son contenu (intro + skills), avec une marge
    ; verticale de $iVMargin en haut et en bas.
    Local $iBoxH = $iVMargin + $iIntroH + $iInnerPad + $iSkillsAreaH + $iVMargin
    If Not $bDraw Then Return $iBoxY + $iBoxH
    RenderOutGameUi_FillRect($hGfx, $iBoxX, $iBoxY, $iBoxW, $iBoxH, $GV_YELLOW_BG)
    RenderOutGameUi_DrawRect($hGfx, $iBoxX, $iBoxY, $iBoxW, $iBoxH, $GV_YELLOW_BORDER)

    Local $iCursorY = $iBoxY + $iVMargin
    RenderOutGameUi_DrawText($hGfx, $sIntro, $iContentX, $iCursorY, 9, $GV_TEXT_COLOR, False, $iContentW, $iIntroH + 4)
    $iCursorY += $iIntroH + $iInnerPad

    For $i = 0 To $iCount - 1
        Local $iIconX = $iContentX + (Mod($i, $iCols) * $iStep)
        Local $iIconY = $iCursorY + (Int($i / $iCols) * $iStep)
        Local $iAsset = GrandesVacances_GetSkillAsset($aConserved[$i][0], Int($aConserved[$i][1]))
        SkillChoice_DrawIconScaled($hGfx, $iAsset, $iIconX, $iIconY, $GV_ICON, 1.0)
    Next
    Return $iBoxY + $iBoxH
EndFunc

; Phrase d'introduction (affichée en gras, sans puce, au-dessus des puces).
Func GrandesVacances_GetIntroText()
    Return L10n_Get("Vacances_Intro")
EndFunc

; Puces de la description (sans le glyphe « • », ajouté au rendu pour gérer
; l'indentation suspendue). La plage de niveaux débloqués est calculée depuis la
; progression (grade courant -> grade suivant) pour rester correcte.
Func GrandesVacances_BuildDescription()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then $iGrade = 1
    Local $iCurMax = Progression_GetMaxLevelForGrade($iGrade)
    Local $iNextMax = Progression_GetMaxLevelForGrade($iGrade + 1)

    Local $sLevelsClause
    If $iNextMax > $iCurMax Then
        Local $mP[]
        $mP["from"] = $iCurMax + 1
        $mP["to"] = $iNextMax
        $sLevelsClause = L10n_Get("Vacances_LevelsClauseUnlock", $mP)
    Else
        $sLevelsClause = L10n_Get("Vacances_LevelsClause")
    EndIf

    Local $aBullets[4]
    $aBullets[0] = L10n_Get("Vacances_Bullet_Grade")
    $aBullets[1] = L10n_Get("Vacances_Bullet_Vacation")
    $aBullets[2] = $sLevelsClause
    $aBullets[3] = L10n_Get("Vacances_Bullet_Furniture")
    Return $aBullets
EndFunc

; Hauteur d'un texte enroulé à une largeur donnée (l'aide standard mesure à 1000
; px de large, ce qui ne convient pas pour un texte de panneau).
Func GrandesVacances_MeasureWrappedHeight($hGfx, $sText, $iSize, $bBold, $iWidth)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $hFont = Render_GetStyledFont($iSize, ($bBold ? 1 : 0))
    If $hFont = 0 Then
        Return 0
    EndIf
    ; Layout etroit (et non 1000 px) : c'est lui qui provoque l'enroulement.
    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGfx, $sText, $hFont, $g_hStringFormat, $iWidth, 1000, $fW, $fH) Then
        Return 0
    EndIf
    Return Int($fH + 0.5)
EndFunc

; === Passage de grade =======================================================

; Passage de grade effectif (issue #401), déclenché par « Oui, je passe au grade
; supérieur » (une sélection est garantie par l'appelant). Étapes :
;   1. la compétence sélectionnée est conservée définitivement au grade courant ;
;   2. les autres compétences déblocables (montées de niveau) sont retirées ;
;   3. James repart au niveau 1, 0 XP, au grade supérieur ;
;   4. le self-control max est recalculé selon les seuls passifs conservés ;
;   5. la mission en cours (non terminée) est supprimée de la base, un nouveau
;      pool d'offres est généré et l'écran de choix de mission s'ouvre directement.
Func GrandesVacances_ConfirmGradeUp()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then $iGrade = 1

    ; 1. La compétence sélectionnée est conservée définitivement au grade courant.
    SkillChoice_SetConserved($g_sGvSelType, $g_iGvSelId, $iGrade)

    ; 2. Retrait des compétences déblocables non conservées.
    SkillChoice_RemoveNonConserved()

    ; 3. James repart au niveau 1, 0 XP, au grade supérieur.
    $g_tScene[$SCENE_PROF_GRADE] = $iGrade + 1
    $g_tScene[$SCENE_PROF_LEVEL] = 1
    $g_tScene[$SCENE_PROF_XP] = 0
    Progression_NormalizeTeacherState()

    ; 4. Self-control max recalculé selon les seuls passifs conservés, puis plein
    ;    (nouvelle année : James revient frais).
    $g_tScene[$SCENE_PROF_HP_MAX] = $TEACHER_BASE_SELF_CONTROL_MAX + SkillChoice_GetPassiveTotal("self_control_max_add")
    $g_tScene[$SCENE_PROF_HP] = $g_tScene[$SCENE_PROF_HP_MAX]

    ; 5. Skills de chouchou tirés au sort : remis à zéro (US #822). Chaque caractère
    ;    redevient inconnu (icône « new » de retour) et retirera un skill dans son
    ;    pool à la prochaine désignation d'un chouchou.
    CharacterPet_ResetDraws()

    ; 6. Mission en cours non terminée : supprimée (pas marquée « completed ») pour
    ;    ne pas compter comme validée, puis nouveau pool d'offres -> écran de choix
    ;    de mission direct.
    If Mission_HasActive() Then
        Save_DeleteActiveMission()
        Mission_Reset()
    EndIf
    Scene_SetActiveScene($SCENE_TYPE_HOME)
    Mission_GenerateDefaultOffers()
    Save_SaveMissionOffers()

    GrandesVacances_Exit()
    Save_SaveGame()
    Render_InvalidateAllCaches()
EndFunc

; === Entrée souris ==========================================================
; Retourne True si le clic est consommé.
Func GrandesVacances_HandleClick($iMouseX, $iMouseY)
    ; Bouton « Je reste au grade actuel » : retour à l'écran d'origine.
    If GrandesVacances_PointInRect($iMouseX, $iMouseY, $g_aGvStayRect) Then
        Local $bFromChezSoi = $g_bGvFromChezSoi
        GrandesVacances_Exit()
        If $bFromChezSoi Then
            ChezSoi_Enter()
        EndIf
        Return True
    EndIf

    ; Bouton « Oui, je passe au grade supérieur » : actif seulement avec une
    ; sélection. Déclenche le passage de grade effectif (issue #401).
    If GrandesVacances_PointInRect($iMouseX, $iMouseY, $g_aGvConfirmRect) Then
        If GrandesVacances_HasSelection() Then
            GrandesVacances_ConfirmGradeUp()
        EndIf
        Return True
    EndIf

    ; Re-clic sur la case : annule la sélection (la compétence revient dans la liste).
    If GrandesVacances_PointInRect($iMouseX, $iMouseY, $g_aGvBoxRect) Then
        $g_sGvSelType = ""
        $g_iGvSelId = -1
        Return True
    EndIf

    ; Clic sur une compétence sélectionnable : la déplacer dans la case.
    For $i = 0 To UBound($g_aGvSkillRects) - 1
        Local $iSx = Int($g_aGvSkillRects[$i][0])
        Local $iSy = Int($g_aGvSkillRects[$i][1])
        Local $iSw = Int($g_aGvSkillRects[$i][2])
        Local $iSh = Int($g_aGvSkillRects[$i][3])
        If $iSw <= 0 Or $iSh <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iSx, $iSy, $iSx + $iSw, $iSy + $iSh) Then
            $g_sGvSelType = $g_aGvSkillRects[$i][4]
            $g_iGvSelId = Int($g_aGvSkillRects[$i][5])
            Return True
        EndIf
    Next
    Return False
EndFunc

Func GrandesVacances_PointInRect($iMouseX, $iMouseY, ByRef $aRect)
    Local $iW = Int($aRect[2])
    Local $iH = Int($aRect[3])
    If $iW <= 0 Or $iH <= 0 Then
        Return False
    EndIf
    Local $iX = Int($aRect[0])
    Local $iY = Int($aRect[1])
    ; Bornes inclusives d'origine -> HitTest_PointInRect (et non _PointInRectWH).
    Return HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH)
EndFunc
