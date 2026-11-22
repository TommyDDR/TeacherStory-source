#include-once

; Choix de mission de l'UI hors-jeu (issue #523) : geometrie de la page d'offres,
; cartes d'offre, scroll, survols (caractere/difficulte/psy) et interactions.
; Fonctions extraites de RenderOutGameUi sans modification ; globals/constantes/
; primitives restent dans RenderOutGameUi (inclus avant) et sont vus au runtime.

Func RenderOutGameUi_GetMissionChoiceOfferCount()
    Local $iOfferCount = UBound($g_aMissionOffers)
    ; 2 offres de base + 2 max du passif extra_class_choice.
    If $iOfferCount > 4 Then $iOfferCount = 4
    If $iOfferCount < 0 Then $iOfferCount = 0
    Return $iOfferCount
EndFunc

Func RenderOutGameUi_GetMissionChoiceCardsY()
    Return $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + $OUT_UI_MISSION_CHOICE_TOP_PAD + _
            $OUT_UI_MISSION_CHOICE_TITLE_H + $OUT_UI_MISSION_CHOICE_SUBTITLE_H + $OUT_UI_MISSION_CHOICE_INTRO_H
EndFunc

Func RenderOutGameUi_GetMissionChoiceCardsTotalHeight()
    Local $iOfferCount = RenderOutGameUi_GetMissionChoiceOfferCount()
    Local $iTotalH = 0
    For $iOffer = 0 To $iOfferCount - 1
        If $iOffer > 0 Then $iTotalH += $OUT_UI_MISSION_CHOICE_CARD_GAP
        $iTotalH += RenderOutGameUi_GetMissionOfferCardHeight($iOffer)
    Next
    Return $iTotalH
EndFunc

Func RenderOutGameUi_GetMissionChoicePageBottom()
    Local $iBottom = RenderOutGameUi_GetMissionChoiceCardsY() + RenderOutGameUi_GetMissionChoiceCardsTotalHeight() + $OUT_UI_PAPER_BOTTOM_PAD
    Local $iDefaultPaperBottom = $OUT_UI_PAPER_Y + $OUT_UI_PAPER_H
    If $iBottom < $iDefaultPaperBottom Then $iBottom = $iDefaultPaperBottom
    Return $iBottom
EndFunc

Func RenderOutGameUi_GetMissionChoiceDecorationBottom()
    Return RenderOutGameUi_GetBorderImagesBottom()
EndFunc

; En pixels ecran : le contenu de la page est agrandi par le zoom de la fenetre
; (issue #1340).
Func RenderOutGameUi_GetMissionChoiceScrollableBottom()
    Return ZoomedPage_ToPageY(RenderOutGameUi_GetMissionChoicePageBottom()) + $OUT_UI_MISSION_CHOICE_EXTRA_BOTTOM_SCROLL
EndFunc

Func RenderOutGameUi_GetMissionChoiceRenderHeight()
    Local $iPageH = RenderOutGameUi_GetMissionChoiceScrollableBottom()
    Local $iDecorationBottom = RenderOutGameUi_GetMissionChoiceDecorationBottom()
    If $iDecorationBottom > $iPageH Then $iPageH = $iDecorationBottom
    If $iPageH < $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then $iPageH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Return $iPageH
EndFunc

Func RenderOutGameUi_ClampMissionChoiceScroll()
    Local $iMaxScrollY = RenderOutGameUi_GetMissionChoiceScrollableBottom() - $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    If $iMaxScrollY < 0 Then $iMaxScrollY = 0
    $g_iOutUiMissionChoiceMaxScrollY = $iMaxScrollY
    If $g_iOutUiMissionChoiceScrollY < 0 Then $g_iOutUiMissionChoiceScrollY = 0
    If $g_iOutUiMissionChoiceScrollY > $g_iOutUiMissionChoiceMaxScrollY Then $g_iOutUiMissionChoiceScrollY = $g_iOutUiMissionChoiceMaxScrollY
EndFunc

Func RenderOutGameUi_DrawMissionChoicePage($hGraphics)
    Local $iPageH = RenderOutGameUi_GetMissionChoiceRenderHeight()

    ; Page defilante : bitmap en x1, dessin direct decale du defilement en zoom
    ; (issue #1340).
    Local $hPageGraphics = ZoomedPage_BeginPage($hGraphics, $iPageH, $g_iOutUiMissionChoiceScrollY)
    If $hPageGraphics = 0 Then
        Return
    EndIf

    RenderOutGameUi_DrawBackgroundDecorations($hPageGraphics, 0)
    ; Feuille a sa taille finale, contenu agrandi compris.
    Local $iPaperBottom = $OUT_UI_PAPER_Y + RenderOutGameUi_GetPaperHeight()
    RenderOutGameUi_DrawSheet($hPageGraphics, $OUT_UI_PAPER_Y, ZoomedPage_ToPageY($iPaperBottom) - $OUT_UI_PAPER_Y)
    ; Le bandeau superieur n'est plus dessine dans le bitmap de page mis en cache :
    ; il est compose en overlay (avec offset -scrollY) apres le blit, pour que son
    ; survol ne reconstruise plus toute la page (issue #421).
    ; Tout le contenu de la feuille est agrandi par le zoom de la fenetre.
    Local $hZoneGraphics = ZoomedPage_BeginZone($hPageGraphics, $OUT_UI_TIMELINE_Y, $iPaperBottom, $g_iOutUiMissionChoiceScrollY, True)
    RenderOutGameUi_DrawMissionChoice($hZoneGraphics, 0)
    ZoomedPage_EndZone($hPageGraphics)

    ZoomedPage_EndPage($hGraphics)

    RenderOutGameUi_ScaleMissionChoiceRects()
    RenderOutGameUi_OffsetMissionOfferHitRects(-$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionPsyHitRects(-$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionCharacterHoverRects(-$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionDifficultyHoverRects(-$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionLineHoverRects($g_aOutUiMissionRewardHoverRects, -$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionLineHoverRects($g_aOutUiMissionObjectiveHoverRects, -$g_iOutUiMissionChoiceScrollY)
    ; Les hit-rects du bandeau sont desormais poses par l'overlay DrawTopBar (avec
    ; son propre offset de scroll), plus besoin de les reajuster ici (issue #421).
    RenderOutGameUi_DrawMissionChoiceScrollBar($hGraphics, $OUT_UI_LEFT_X, 0, $OUT_UI_PAPER_W - ($OUT_UI_PAPER_PAD_X * 2), $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
EndFunc

; Zones de survol et de clic des cartes : coordonnees de base -> page, avant le
; decalage du defilement (zoom de la fenetre, issue #1340).
Func RenderOutGameUi_ScaleMissionChoiceRects()
    If Not ZoomedPage_IsZoomed() Then Return
    ZoomedPage_ScaleRectCols($g_aOutUiMissionOfferHitRects, $OUT_UI_MISSION_OFFER_HIT_X, $OUT_UI_MISSION_OFFER_HIT_Y, _
            $OUT_UI_MISSION_OFFER_HIT_W, $OUT_UI_MISSION_OFFER_HIT_H)
    ZoomedPage_ScaleRectCols($g_aOutUiMissionPsyHitRects, $OUT_UI_MISSION_PSY_HIT_X, $OUT_UI_MISSION_PSY_HIT_Y, _
            $OUT_UI_MISSION_PSY_HIT_W, $OUT_UI_MISSION_PSY_HIT_H)
    ZoomedPage_ScaleRectCols($g_aOutUiMissionCharacterHoverRects, 3, 4, 5, 6, 7, 8)
    ZoomedPage_ScaleRectCols($g_aOutUiMissionDifficultyHoverRects, 0, 1, 2, 3, 4, 5)
    ZoomedPage_ScaleRectCols($g_aOutUiMissionRewardHoverRects, $OUT_UI_MISSION_LINE_HOVER_X, $OUT_UI_MISSION_LINE_HOVER_Y, _
            $OUT_UI_MISSION_LINE_HOVER_W, $OUT_UI_MISSION_LINE_HOVER_H, $OUT_UI_MISSION_LINE_HOVER_ANCHOR_X, $OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y)
    ZoomedPage_ScaleRectCols($g_aOutUiMissionObjectiveHoverRects, $OUT_UI_MISSION_LINE_HOVER_X, $OUT_UI_MISSION_LINE_HOVER_Y, _
            $OUT_UI_MISSION_LINE_HOVER_W, $OUT_UI_MISSION_LINE_HOVER_H, $OUT_UI_MISSION_LINE_HOVER_ANCHOR_X, $OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y)
EndFunc

Func RenderOutGameUi_OffsetMissionOfferHitRects($iOffsetY)
    For $iOffer = 0 To UBound($g_aOutUiMissionOfferHitRects) - 1
        Local $iY = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_Y] + $iOffsetY
        Local $iH = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_H]
        Local $iVisibleY = ($iY < 0 ? 0 : $iY)
        Local $iVisibleBottom = (($iY + $iH) > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] ? $g_tEngine[$ENGINE_LOGICAL_HEIGHT] : ($iY + $iH))
        $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_Y] = $iVisibleY
        $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_H] = ($iVisibleBottom > $iVisibleY ? $iVisibleBottom - $iVisibleY : 0)
    Next
EndFunc

Func RenderOutGameUi_OffsetMissionPsyHitRects($iOffsetY)
    For $iOffer = 0 To UBound($g_aOutUiMissionPsyHitRects) - 1
        Local $iH = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_H]
        If $iH <= 0 Then ContinueLoop
        Local $iY = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_Y] + $iOffsetY
        Local $iVisibleY = ($iY < 0 ? 0 : $iY)
        Local $iVisibleBottom = (($iY + $iH) > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] ? $g_tEngine[$ENGINE_LOGICAL_HEIGHT] : ($iY + $iH))
        $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_Y] = $iVisibleY
        $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_H] = ($iVisibleBottom > $iVisibleY ? $iVisibleBottom - $iVisibleY : 0)
    Next
EndFunc

Func RenderOutGameUi_OffsetMissionCharacterHoverRects($iOffsetY)
    For $i = 0 To UBound($g_aOutUiMissionCharacterHoverRects) - 1
        Local $iY = Int($g_aOutUiMissionCharacterHoverRects[$i][4]) + $iOffsetY
        Local $iH = Int($g_aOutUiMissionCharacterHoverRects[$i][6])
        Local $iVisibleY = ($iY < 0 ? 0 : $iY)
        Local $iVisibleBottom = (($iY + $iH) > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] ? $g_tEngine[$ENGINE_LOGICAL_HEIGHT] : ($iY + $iH))
        $g_aOutUiMissionCharacterHoverRects[$i][4] = $iVisibleY
        $g_aOutUiMissionCharacterHoverRects[$i][6] = ($iVisibleBottom > $iVisibleY ? $iVisibleBottom - $iVisibleY : 0)
        $g_aOutUiMissionCharacterHoverRects[$i][8] = Int($g_aOutUiMissionCharacterHoverRects[$i][8]) + $iOffsetY
    Next
EndFunc

Func RenderOutGameUi_OffsetMissionDifficultyHoverRects($iOffsetY)
    For $i = 0 To UBound($g_aOutUiMissionDifficultyHoverRects) - 1
        Local $iY = Int($g_aOutUiMissionDifficultyHoverRects[$i][1]) + $iOffsetY
        Local $iH = Int($g_aOutUiMissionDifficultyHoverRects[$i][3])
        Local $iVisibleY = ($iY < 0 ? 0 : $iY)
        Local $iVisibleBottom = (($iY + $iH) > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] ? $g_tEngine[$ENGINE_LOGICAL_HEIGHT] : ($iY + $iH))
        $g_aOutUiMissionDifficultyHoverRects[$i][1] = $iVisibleY
        $g_aOutUiMissionDifficultyHoverRects[$i][3] = ($iVisibleBottom > $iVisibleY ? $iVisibleBottom - $iVisibleY : 0)
        $g_aOutUiMissionDifficultyHoverRects[$i][5] = Int($g_aOutUiMissionDifficultyHoverRects[$i][5]) + $iOffsetY
    Next
EndFunc

; Recale sur le scroll les rects de survol d'une ligne du bloc objectif, un par
; offre (recompense, issue #1079 ; texte de l'objectif, issue #1081).
Func RenderOutGameUi_OffsetMissionLineHoverRects(ByRef $aRects, $iOffsetY)
    For $iOffer = 0 To UBound($aRects) - 1
        Local $iY = Int($aRects[$iOffer][$OUT_UI_MISSION_LINE_HOVER_Y]) + $iOffsetY
        Local $iH = Int($aRects[$iOffer][$OUT_UI_MISSION_LINE_HOVER_H])
        Local $iVisibleY = ($iY < 0 ? 0 : $iY)
        Local $iVisibleBottom = (($iY + $iH) > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] ? $g_tEngine[$ENGINE_LOGICAL_HEIGHT] : ($iY + $iH))
        $aRects[$iOffer][$OUT_UI_MISSION_LINE_HOVER_Y] = $iVisibleY
        $aRects[$iOffer][$OUT_UI_MISSION_LINE_HOVER_H] = ($iVisibleBottom > $iVisibleY ? $iVisibleBottom - $iVisibleY : 0)
        $aRects[$iOffer][$OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y] = Int($aRects[$iOffer][$OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y]) + $iOffsetY
    Next
EndFunc

Func RenderOutGameUi_DrawMissionChoice($hGraphics, $iPageOffsetY = 0)
    Local $iOfferCount = RenderOutGameUi_GetMissionChoiceOfferCount()
    If $iOfferCount <= 0 Then
        Return
    EndIf

    Local $iX = $OUT_UI_LEFT_X
    Local $iY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + $OUT_UI_MISSION_CHOICE_TOP_PAD + $iPageOffsetY
    Local $iW = $OUT_UI_PAPER_W - ($OUT_UI_PAPER_PAD_X * 2)

    ReDim $g_aOutUiMissionOfferHitRects[$iOfferCount][4]
    ReDim $g_aOutUiMissionPsyHitRects[$iOfferCount][$OUT_UI_MISSION_PSY_HIT_FIELDS]
    ReDim $g_aOutUiMissionCharacterHoverRects[0][9]
    ReDim $g_aOutUiMissionDifficultyHoverRects[0][6]
    ReDim $g_aOutUiMissionRewardHoverRects[$iOfferCount][$OUT_UI_MISSION_LINE_HOVER_FIELDS]
    ReDim $g_aOutUiMissionObjectiveHoverRects[$iOfferCount][$OUT_UI_MISSION_LINE_HOVER_FIELDS]
    RenderOutGameUi_ClampMissionChoiceScroll()

    Local $sTitle = L10n_Get("OutUi_MissionChoiceTitle")
    Local $iTitleW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sTitle, 16, True)
    RenderOutGameUi_DrawText($hGraphics, $sTitle, $iX + Int(($iW - $iTitleW) / 2), $iY, 16, $COLOR_BRAND_TEAL, True, $iTitleW + 8, 24)
    $iY += $OUT_UI_MISSION_CHOICE_TITLE_H
    Local $sSubTitle = L10n_Get("OutUi_MissionChoiceSubtitle")
    Local $iSubTitleW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sSubTitle, 10, False)
    RenderOutGameUi_DrawText($hGraphics, $sSubTitle, $iX + Int(($iW - $iSubTitleW) / 2), $iY, 10, $COLOR_BRAND_TEAL, False, $iSubTitleW + 8, 18)
    $iY += $OUT_UI_MISSION_CHOICE_SUBTITLE_H
    Local $sBonneChance = L10n_Get("OutUi_GoodLuck")
    Local $iBonneChanceW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sBonneChance, 10, False)
    RenderOutGameUi_DrawText($hGraphics, $sBonneChance, $iX + Int(($iW - $iBonneChanceW) / 2), $iY, 10, $COLOR_BRAND_TEAL, True, $iBonneChanceW + 8, 18)
    $iY += $OUT_UI_MISSION_CHOICE_INTRO_H

    Local $iCardY = RenderOutGameUi_GetMissionChoiceCardsY() + $iPageOffsetY
    For $iOffer = 0 To $iOfferCount - 1
        Local $iCardX = $iX
        Local $iCardH = RenderOutGameUi_GetMissionOfferCardHeight($iOffer)
        ; Pose aussi le hit-rect du bouton « Choisir cette mission » de l'offre.
        RenderOutGameUi_DrawMissionOfferCard($hGraphics, $iOffer, $iCardX, $iCardY, $iW, $iCardH)

        $iCardY += $iCardH + $OUT_UI_MISSION_CHOICE_CARD_GAP
    Next
EndFunc

Func RenderOutGameUi_DrawMissionChoiceScrollBar($hGraphics, $iX, $iY, $iW, $iH)
    If $g_iOutUiMissionChoiceMaxScrollY <= 0 Then
        Return
    EndIf

    Local $iTrackW = 5
    Local $iTrackX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTrackW - $OUT_UI_MISSION_CHOICE_SCROLLBAR_RIGHT_PAD
    Local $iTrackY = $iY
    Local $iTrackH = $iH
    Local $iContentH = RenderOutGameUi_GetMissionChoiceScrollableBottom()
    Local $iThumbH = Int(($iTrackH * $iTrackH) / $iContentH)
    If $iThumbH < 28 Then $iThumbH = 28
    If $iThumbH > $iTrackH Then $iThumbH = $iTrackH

    Local $iThumbTravel = $iTrackH - $iThumbH
    Local $iThumbY = $iTrackY
    If $g_iOutUiMissionChoiceMaxScrollY > 0 And $iThumbTravel > 0 Then
        $iThumbY += Int(($iThumbTravel * $g_iOutUiMissionChoiceScrollY) / $g_iOutUiMissionChoiceMaxScrollY)
    EndIf

    RenderOutGameUi_FillRect($hGraphics, $iTrackX, $iTrackY, $iTrackW, $iTrackH, $COLOR_BRAND_TEAL_FADED)
    RenderOutGameUi_FillRect($hGraphics, $iTrackX, $iThumbY, $iTrackW, $iThumbH, $COLOR_BRAND_TEAL)
EndFunc

Func RenderOutGameUi_GetMissionOfferCardHeight($iOfferIndex)
    Local $iStudentRows = RenderOutGameUi_GetMissionOfferStudentRowCount($iOfferIndex)
    Local $iHeight = $OUT_UI_MISSION_OFFER_BASE_H + (($iStudentRows + 1) * $OUT_UI_MISSION_OFFER_ROW_H) + $OUT_UI_MISSION_OFFER_COUNT_BAR_GAP * 2 + $OUT_UI_MISSION_OFFER_COUNT_BAR_H
    ; Tout révélé (passif ou Dossiers du psy payés) : pas de barre, on récupère sa
    ; hauteur en laissant une seule marge basse (le min de 5 élèves garde la carte
    ; assez haute pour la colonne de droite).
    If Mission_GetOfferHiddenRowCount($iOfferIndex) <= 0 Then
        $iHeight -= ($OUT_UI_MISSION_OFFER_COUNT_BAR_GAP + $OUT_UI_MISSION_OFFER_COUNT_BAR_H)
    EndIf
    Return $iHeight
EndFunc

Func RenderOutGameUi_GetMissionOfferStudentRowCount($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return 0
    EndIf

    Local $iStudentRows = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    If $iStudentRows > UBound($g_aMissionOfferStudents, 2) Then $iStudentRows = UBound($g_aMissionOfferStudents, 2)
    If $iStudentRows < 0 Then $iStudentRows = 0
    Return $iStudentRows
EndFunc

Func RenderOutGameUi_DrawMissionOfferCard($hGraphics, $iOfferIndex, $iX, $iY, $iW, $iH)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return
    EndIf

    Local $sClassName = String($g_aMissionOffers[$iOfferIndex][$MISSION_CLASS_LEVEL]) & " " & String($g_aMissionOffers[$iOfferIndex][$MISSION_CLASS_LETTER])
    Local $sCourseType = Mission_GetCourseTypeName($g_aMissionOffers[$iOfferIndex][$MISSION_COURSE_TYPE])
    Local $sObjective = RenderOutGameUi_GetMissionOfferObjectiveText($iOfferIndex)
    Local $iDifficulty = Int($g_aMissionOffers[$iOfferIndex][$MISSION_DIFFICULTY])
    If $iDifficulty < 1 Then $iDifficulty = 1
    If $iDifficulty > 4 Then $iDifficulty = 4

    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, 0xFFEFF0F7)
    RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iH, 0xFFDBDBDF)

    Local $iPad = $OUT_UI_MISSION_OFFER_PAD
    Local $iCursorY = $iY + 9
    Local $iHeaderY = $iCursorY
    $iCursorY += 18
    Local $iSectionTitleY = $iCursorY
    $iCursorY += 22
    Local $iContentY = $iCursorY
    Local $iStudentsX = $iX + $iPad
    Local $iStudentsW = $OUT_UI_MISSION_OFFER_STUDENTS_W
    Local $iColumnGap = $OUT_UI_MISSION_OFFER_COLUMN_GAP
    Local $iObjectivesX = $iStudentsX + $iStudentsW + $iColumnGap
    Local $iObjectivesW = $OUT_UI_MISSION_OFFER_OBJECTIVES_W
    Local $iActionX = $iObjectivesX + $iObjectivesW + $iColumnGap
    Local $iActionW = $iX + $iW - $iActionX - $iPad

    Local $iHeaderTextX = $iX + $iPad
    Local $sHeaderPart = "La classe de "
    Local $iHeaderPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sHeaderPart, 10, False)
    RenderOutGameUi_DrawText($hGraphics, $sHeaderPart, $iHeaderTextX, $iHeaderY, 10, $COLOR_BRAND_TEAL, False, $iHeaderPartW + 4, 16)
    $iHeaderTextX += $iHeaderPartW

    $iHeaderPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sClassName, 10, True)
    RenderOutGameUi_DrawText($hGraphics, $sClassName, $iHeaderTextX, $iHeaderY, 10, $COLOR_BRAND_TEAL, True, $iHeaderPartW + 4, 16)
    $iHeaderTextX += $iHeaderPartW

    $sHeaderPart = " a besoin de vos connaissances en "
    $iHeaderPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sHeaderPart, 10, False)
    RenderOutGameUi_DrawText($hGraphics, $sHeaderPart, $iHeaderTextX, $iHeaderY, 10, $COLOR_BRAND_TEAL, False, $iHeaderPartW + 4, 16)
    $iHeaderTextX += $iHeaderPartW - 10

    $sHeaderPart = $sCourseType & " !"
    $iHeaderPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sHeaderPart, 10, True)
    RenderOutGameUi_DrawText($hGraphics, $sHeaderPart, $iHeaderTextX, $iHeaderY, 10, $COLOR_BRAND_TEAL, True, $iHeaderPartW + 4, 16)

    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_YourStudents"), $iStudentsX, $iSectionTitleY, 10, $COLOR_BRAND_ORANGE, True, $iStudentsW, 16)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_YourObjectives"), $iObjectivesX, $iSectionTitleY, 10, $COLOR_BRAND_ORANGE, True, $iObjectivesW, 16)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_Difficulty"), $iActionX, $iSectionTitleY, 10, $COLOR_BRAND_ORANGE, True, $iActionW, 16)

    Local $iStudentTableY = $iContentY + 5
    Local $iStudentHeaderTextY = $iStudentTableY + Int(($OUT_UI_MISSION_OFFER_ROW_H - $OUT_UI_MISSION_OFFER_HEADER_TEXT_H) / 2)
    RenderOutGameUi_FillRect($hGraphics, $iStudentsX, $iStudentTableY, $iStudentsW, $OUT_UI_MISSION_OFFER_ROW_H, 0xFFDCDCF6)
    Local $iStudentNameX = $iStudentsX + 5
    Local $iStudentCharacterX = $iStudentsX + 128
    Local $iStudentCharacterCenterX = $iStudentCharacterX + Int(104 / 2)
    Local $iStudentGradeRightX = $iStudentsX + $iStudentsW - 5
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_ColFirstName"), $iStudentNameX, $iStudentHeaderTextY, 9, $COLOR_BRAND_TEAL, True, 110, $OUT_UI_MISSION_OFFER_HEADER_TEXT_H)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_Character"), $iStudentCharacterX, $iStudentHeaderTextY, 9, $COLOR_BRAND_TEAL, True, 104, $OUT_UI_MISSION_OFFER_HEADER_TEXT_H)
    RenderOutGameUi_DrawTextRight($hGraphics, L10n_Get("OutUi_ColNote"), $iStudentsX + $iStudentsW - 5, $iStudentHeaderTextY, 9, $COLOR_BRAND_TEAL, True, 42, $OUT_UI_MISSION_OFFER_HEADER_TEXT_H)

    Local $iStudentRows = RenderOutGameUi_GetMissionOfferStudentRowCount($iOfferIndex)

    ; Passif reveal_students : seuls les élèves révélés montrent leur caractère et
    ; leur note ; les autres affichent "Caractère inconnu" et "??/20".
    Local $aRevealed[0]
    Mission_BuildOfferRevealedFlags($iOfferIndex, $aRevealed)

    Local $iTextY = $iStudentTableY + $OUT_UI_MISSION_OFFER_ROW_H
    For $iStudent = 0 To $iStudentRows - 1
        Local $bRevealed = ($iStudent < UBound($aRevealed) And $aRevealed[$iStudent])
        Local $sName = String($g_aMissionOfferStudents[$iOfferIndex][$iStudent][$MISSION_STUDENT_FIRST_NAME])
        Local $iCharacterId = Int($g_aMissionOfferStudents[$iOfferIndex][$iStudent][$MISSION_STUDENT_CHARACTER_ID])
        Local $sCharacter = ($bRevealed ? Data_GetCharacterNameById($iCharacterId) : "Inconnu")
        Local $fGrade = Number($g_aMissionOfferStudents[$iOfferIndex][$iStudent][$MISSION_STUDENT_BASE_GRADE])
        Local $sGradeText = ($bRevealed ? Student_FormatGrade($fGrade) & "/20" : "??/20")
        ; Note masquée : couleur du titre du tableau (pas d'indice rouge/vert).
        Local $iGradeColor = ($bRevealed ? RenderOutGameUi_GetGradeColor($fGrade) : $COLOR_BRAND_TEAL)
        Local $iRowColor = (Mod($iStudent, 2) = 0 ? 0xFFEAEAFB : 0xFFDCDCF6)
        Local $iStudentTextY = $iTextY + Int(($OUT_UI_MISSION_OFFER_ROW_H - $OUT_UI_MISSION_OFFER_STUDENT_TEXT_H) / 2)
        Local $iCharacterTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sCharacter, 8, False)
        Local $iHelpBoxSize = 11
        Local $iHelpBoxX = $iStudentCharacterX + $iCharacterTextW + 3
        Local $iHelpBoxY = $iStudentTextY + 1
        RenderOutGameUi_FillRect($hGraphics, $iStudentsX, $iTextY, $iStudentsW, $OUT_UI_MISSION_OFFER_ROW_H, $iRowColor)
        RenderOutGameUi_DrawText($hGraphics, $sName, $iStudentNameX, $iStudentTextY, 8, $COLOR_BRAND_TEAL, False, 112, $OUT_UI_MISSION_OFFER_STUDENT_TEXT_H)
        RenderOutGameUi_DrawText($hGraphics, $sCharacter, $iStudentCharacterX, $iStudentTextY, 8, $COLOR_BRAND_TEAL, False, 110, $OUT_UI_MISSION_OFFER_STUDENT_TEXT_H)
        RenderOutGameUi_FillRect($hGraphics, $iHelpBoxX, $iHelpBoxY, $iHelpBoxSize, $iHelpBoxSize, $COLOR_BRAND_TEAL)
        RenderOutGameUi_DrawText($hGraphics, "?", $iHelpBoxX + 2, $iHelpBoxY - 1, 8, $COLOR_WHITE, True, $iHelpBoxSize, $iHelpBoxSize + 2)
        ; Icone "new" a droite de la pastille "?" : caractere inconnu (ligne non
        ; devoilee) dont le skill de chouchou n'a pas encore ete tire sur ce grade
        ; (US #822 : les tirages sont remis a zero aux vacances scolaires, l'icone
        ; revient donc au grade suivant).
        If Not $bRevealed And Not Data_IsCharacterPetKnown($iCharacterId) Then
            Local $iNewIconX = $iHelpBoxX + $iHelpBoxSize + 3
            Local $iNewIconH = Render_GetAssetHeight($ASSET_WWW_ICON_NEW)
            Local $iNewIconY = $iHelpBoxY + Int(($iHelpBoxSize - $iNewIconH) / 2)
            Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_NEW, $iNewIconX, $iNewIconY, 1)
        EndIf
        ; Survol : un élève révélé montre son caractère complet ; un élève masqué
        ; n'expose qu'une popup "Caractère inconnu" (characterId sentinelle -1) pour
        ; ne pas laisser fuiter l'information cachée.
        Local $iHoverCharacterId = ($bRevealed ? $iCharacterId : -1)
        RenderOutGameUi_AddMissionCharacterHoverRect($iOfferIndex, $iStudent, $iHoverCharacterId, $iStudentCharacterX, $iTextY, ($iHelpBoxX + $iHelpBoxSize) - $iStudentCharacterX, $OUT_UI_MISSION_OFFER_ROW_H, $iStudentCharacterCenterX, $iTextY)
        RenderOutGameUi_DrawTextRight($hGraphics, $sGradeText, $iStudentGradeRightX, $iStudentTextY, 8, $iGradeColor, True, 42, $OUT_UI_MISSION_OFFER_STUDENT_TEXT_H)
        $iTextY += $OUT_UI_MISSION_OFFER_ROW_H
    Next

    ; Barre « Dossiers du psy » : payer (lignes masquées × 2) pour tout révéler.
    ; Si plus aucune ligne n'est masquée (passif ou déjà payé), pas de barre.
    Local $iHiddenRows = 0
    For $iR = 0 To UBound($aRevealed) - 1
        If Not $aRevealed[$iR] Then $iHiddenRows += 1
    Next
    If $iHiddenRows > 0 Then
        Local $iPsyCost = $iHiddenRows * 2
        Local $bPsyAffordable = (Int($g_tScene[$SCENE_PROF_BUDGET]) >= $iPsyCost)
        Local $iStudentCountBarY = $iTextY + $OUT_UI_MISSION_OFFER_COUNT_BAR_GAP
        ; Budget insuffisant : barre grisée, non cliquable. Sinon bouton « fin »
        ; (issue #599), allumé quand la barre elle-même est survolée.
        Local $bPsyHovered = ($bPsyAffordable And $g_iOutUiHoveredMissionPsy = $iOfferIndex)
        Local $iPsyBarColor = ($bPsyAffordable ? 0 : $COLOR_BUTTON_DISABLED)
        Local $iPsyLabelColor = ($bPsyAffordable ? $COLOR_WHITE : $COLOR_BUTTON_DISABLED_TEXT)
        Local $iPsyCountColor = ($bPsyAffordable ? $COLOR_BRAND_ORANGE : $COLOR_BUTTON_DISABLED_TEXT)
        RenderOutGameUi_DrawButtonBg($hGraphics, $iStudentsX, $iStudentCountBarY, $iStudentsW, $OUT_UI_MISSION_OFFER_COUNT_BAR_H, $bPsyHovered, $iPsyBarColor)
        Local $sPsyLabel = L10n_Get("OutUi_PsyFiles")
        Local $sPsyCount = String($iPsyCost)
        Local $iPsyLabelW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sPsyLabel, 8, False)
        Local $iPsyCountW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sPsyCount, 8, True)
        Local $iPsyIconW = Render_GetAssetWidth($ASSET_WWW_PIG_XS)
        Local $iPsyIconH = Render_GetAssetHeight($ASSET_WWW_PIG_XS)
        Local $iPsyGap = 4
        Local $iPsyBlockW = $iPsyLabelW + $iPsyGap + $iPsyCountW + $iPsyGap + $iPsyIconW
        Local $iPsyBlockX = $iStudentsX + Int(($iStudentsW - $iPsyBlockW) / 2)
        Local $iPsyTextY = $iStudentCountBarY + Int(($OUT_UI_MISSION_OFFER_COUNT_BAR_H - 12) / 2)
        Local $iPsyIconY = $iStudentCountBarY + Int(($OUT_UI_MISSION_OFFER_COUNT_BAR_H - $iPsyIconH) / 2)
        RenderOutGameUi_DrawText($hGraphics, $sPsyLabel, $iPsyBlockX, $iPsyTextY, 8, $iPsyLabelColor, False, $iPsyLabelW + 2, 12)
        $iPsyBlockX += $iPsyLabelW + $iPsyGap
        RenderOutGameUi_DrawText($hGraphics, $sPsyCount, $iPsyBlockX, $iPsyTextY, 8, $iPsyCountColor, True, $iPsyCountW + 2, 12)
        $iPsyBlockX += $iPsyCountW + $iPsyGap
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_PIG_XS, $iPsyBlockX, $iPsyIconY, 1)

        ; Hit-rect de la barre : enregistrée même grisée (survol), mais seul l'état
        ; ENABLED déclenche l'achat au clic et le curseur main (issue #1085).
        If $iOfferIndex >= 0 And $iOfferIndex < UBound($g_aOutUiMissionPsyHitRects) Then
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_X] = $iStudentsX
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_Y] = $iStudentCountBarY
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_W] = $iStudentsW
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_H] = $OUT_UI_MISSION_OFFER_COUNT_BAR_H
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_COST] = $iPsyCost
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_ENABLED] = ($bPsyAffordable ? 1 : 0)
        EndIf
    EndIf

    ; Meme cadre « objectif » que l'encadre de mission (issues #597, #1083), avec
    ; les popups d'objectif (#1081) et de recompense (#1079) au survol.
    Local $mRemaining[]
    $mRemaining["count"] = Mission_GetTotalCoursesPlayedForOffer($iOfferIndex)
    RenderOutGameUi_DrawObjectiveBox($hGraphics, $iObjectivesX, $iContentY + 5, $iObjectivesW, $sObjective, _
            (RenderOutGameUi_GetMissionOfferObjectivePopupText($iOfferIndex) <> ""), _
            Mission_GetBoostedXpReward($g_aMissionOffers[$iOfferIndex][$MISSION_XP_REWARD]), L10n_Get("OutUi_RemainingCourses", $mRemaining), _
            $g_aOutUiMissionObjectiveHoverRects, $g_aOutUiMissionRewardHoverRects, $iOfferIndex)

    Local $iDifficultyAsset = $ASSET_WWW_ICON_DIFF_1 + $iDifficulty - 1
    Local $iDifficultyY = $iContentY + 2
    Render_DrawAssetScreenToGraphics($hGraphics, $iDifficultyAsset, $iActionX, $iDifficultyY, 1)
    RenderOutGameUi_AddMissionDifficultyHoverRect($iActionX, $iDifficultyY, _
            Render_GetAssetWidth($iDifficultyAsset), Render_GetAssetHeight($iDifficultyAsset))

    Local $iButtonY = $iContentY + 38
    Local $iButtonH = 28
    ; Bouton « fin » (issue #599), garde la largeur de la colonne d'action. Seul
    ; ce bouton accepte la mission (issue #1085) : son rect est le hit-rect de
    ; l'offre, il s'allume donc uniquement quand il est lui-meme survole.
    RenderOutGameUi_DrawButtonRect($hGraphics, "Choisir cette mission", $iActionX, $iButtonY, $iActionW, $iButtonH, _
            9, False, ($g_iOutUiHoveredMissionOffer = $iOfferIndex))
    If $iOfferIndex < UBound($g_aOutUiMissionOfferHitRects) Then
        $g_aOutUiMissionOfferHitRects[$iOfferIndex][$OUT_UI_MISSION_OFFER_HIT_X] = $iActionX
        $g_aOutUiMissionOfferHitRects[$iOfferIndex][$OUT_UI_MISSION_OFFER_HIT_Y] = $iButtonY
        $g_aOutUiMissionOfferHitRects[$iOfferIndex][$OUT_UI_MISSION_OFFER_HIT_W] = $iActionW
        $g_aOutUiMissionOfferHitRects[$iOfferIndex][$OUT_UI_MISSION_OFFER_HIT_H] = $iButtonH
    EndIf
EndFunc

; Index de l'offre dont le bouton « Choisir cette mission » est sous le curseur,
; -1 si aucune (hit-rects deja en coordonnees ecran, clampes a la zone visible).
Func RenderOutGameUi_GetHoveredMissionOffer($iMouseX, $iMouseY)
    For $iOffer = 0 To UBound($g_aOutUiMissionOfferHitRects) - 1
        Local $iW = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_W]
        Local $iH = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_H]
        If $iW <= 0 Or $iH <= 0 Then ContinueLoop
        Local $iX = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_X]
        Local $iY = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_Y]
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            Return $iOffer
        EndIf
    Next
    Return -1
EndFunc

Func RenderOutGameUi_GetMissionOfferObjectiveText($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return ""
    EndIf

    Local $iMinGrade = Int($g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE])
    Local $iRequired = Int($g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT])
    Local $iStudentCount = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    Return Mission_FormatObjectiveText($iMinGrade, $iRequired, $iStudentCount)
EndFunc

; Popup d'explication de l'objectif de l'offre, "" s'il n'en a pas (issue #1081).
Func RenderOutGameUi_GetMissionOfferObjectivePopupText($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return ""
    EndIf

    Return Mission_FormatObjectivePopupText($g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_MIN_GRADE], _
            $g_aMissionOffers[$iOfferIndex][$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT], _
            $g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
EndFunc

Func RenderOutGameUi_GetMissionOfferCacheKey($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return ""
    EndIf

    Local $sKey = ""
    For $iField = 0 To $MISSION_MAX - 1
        $sKey &= String($g_aMissionOffers[$iOfferIndex][$iField]) & ":"
    Next
    $sKey &= "|"
    Local $iStudentRows = Int($g_aMissionOffers[$iOfferIndex][$MISSION_STUDENT_COUNT])
    If $iStudentRows > UBound($g_aMissionOfferStudents, 2) Then $iStudentRows = UBound($g_aMissionOfferStudents, 2)
    For $iStudent = 0 To $iStudentRows - 1
        $sKey &= String($g_aMissionOfferStudents[$iOfferIndex][$iStudent][$MISSION_STUDENT_FIRST_NAME]) & ":" & _
                Int($g_aMissionOfferStudents[$iOfferIndex][$iStudent][$MISSION_STUDENT_CHARACTER_ID]) & ":" & _
                Number($g_aMissionOfferStudents[$iOfferIndex][$iStudent][$MISSION_STUDENT_BASE_GRADE]) & "|"
    Next
    ; Le passif reveal_students change l'affichage (caractère/note masqués) sans
    ; toucher aux données de l'offre : intégré à la clé pour recomposer la carte.
    $sKey &= "R" & Int(SkillChoice_GetPassiveTotal("reveal_students")) & ":" & Int(SkillChoice_HasPassiveUnlimited("reveal_students"))
    Return $sKey
EndFunc

Func RenderOutGameUi_HandleMissionChoiceClick($iMouseX, $iMouseY)
    If Not Mission_ShouldChooseOffer() Then
        Return False
    EndIf

    ; Bouton « Dossiers du psy » : un clic dans la barre est toujours absorbé (même
    ; grisée) ; il ne déclenche le paiement que si elle est active.
    For $iOffer = 0 To UBound($g_aOutUiMissionPsyHitRects) - 1
        Local $iPsyH = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_H]
        If $iPsyH <= 0 Then ContinueLoop
        Local $iPsyX = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_X]
        Local $iPsyY = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_Y]
        Local $iPsyW = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_W]
        If HitTest_PointInRect($iMouseX, $iMouseY, $iPsyX, $iPsyY, $iPsyX + $iPsyW, $iPsyY + $iPsyH) Then
            If Int($g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_ENABLED]) <> 0 Then
                RenderOutGameUi_BuyMissionOfferPsy($iOffer)
            EndIf
            Return True
        EndIf
    Next

    ; Acceptation : uniquement via le bouton « Choisir cette mission » (le hit-rect
    ; de l'offre est celui du bouton, issue #1085) ; ailleurs dans la carte, rien.
    For $iOffer = 0 To UBound($g_aOutUiMissionOfferHitRects) - 1
        Local $iX = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_X]
        Local $iY = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_Y]
        Local $iW = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_W]
        Local $iH = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_H]
        If $iH <= 0 Then ContinueLoop
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            ; Transaction externe : toutes les écritures de la chaîne d'acceptation
            ; (mission, offres, classe) sont condensées en un seul commit/fsync.
            Save_BeginTx()
            If Save_AcceptMissionOffer($iOffer) Then
                ; Le tirage de la main (et sa roulette) doit etre differe jusqu'a la
                ; fin de la cinematique d'entree : on arme le blocage AVANT
                ; Scene_BuildClassroom, qui tire la main immediatement. Au 1er cours
                ; la scene est deja l'ecole, donc cette roulette sonnerait une 1ere
                ; fois ici, en plus de celle d'apres-cinematique (#417). Hors ecole
                ; (cours suivants) la roulette de Scene_BuildClassroom etait deja
                ; muette (SkillRoulette_Start sort si on n'est pas en classe).
                Skills_BeginArrivalRollDefer()
                ; Tout premier choix de mission d'une sauvegarde : la scene est deja
                ; l'ecole (salle 0 par defaut) et Scene_SetActiveScene, qui place le
                ; cours dans la salle de sa matiere (issue #628), ne sera pas appele.
                ; On y bascule donc ici, AVANT de generer tables et eleves : leurs
                ; places se calculent sur la grille de la salle active (issue #1103).
                If Scene_IsSchool() Then Scene_SetActiveClassroom(Mission_GetCourseClassroomIndex())
                ; Rebuild the playable classroom immediately from the accepted offer.
                Scene_BuildClassroom()
                Save_SaveClassroomState()
                $g_iOutUiMissionChoiceScrollY = 0
                $g_iOutUiMissionChoiceMaxScrollY = 0
                $g_tScene[$SCENE_CLASS_DIFFICULTY] = Mission_GetDifficulty()
                Hud_SyncDisplayedResources()
                Render_RebuildStaticScene()
                RenderOutGameUi_DisposeCache()
                ; Nouvelle mission acceptee depuis le hub maison : on demarre le
                ; cours. Au tout premier lancement la scene est deja l'ecole, donc
                ; on ne bascule que si on vient d'ailleurs (hub post-mission).
                If Not Scene_IsSchool() Then
                    Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
                Else
                    ; Tout premier choix de mission d'une sauvegarde : la scene est
                    ; deja l'ecole, donc Scene_SetActiveScene n'est pas rappele et la
                    ; cinematique d'entree ne jouait pas. On la declenche ici (#417).
                    School_BeginCourseArrival()
                EndIf
            EndIf
            Save_CommitTx()
            Return True
        EndIf
    Next

    Return True
EndFunc

; Achat « Dossiers du psy » : débite le budget, marque l'offre révélée et sauvegarde.
; Le cache de la carte se reconstruit seul (la clé inclut $MISSION_PSY_UNLOCKED).
Func RenderOutGameUi_BuyMissionOfferPsy($iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return
    EndIf
    Local $iCost = Mission_GetOfferPsyCost($iOfferIndex)
    If $iCost <= 0 Then
        Return
    EndIf
    If Not Budget_Spend($iCost) Then
        Return
    EndIf
    $g_aMissionOffers[$iOfferIndex][$MISSION_PSY_UNLOCKED] = 1
    Mission_SetOffersDirty(True)
    Save_SaveGame()
    Hud_SyncDisplayedResources()
EndFunc

Func RenderOutGameUi_HandleMissionChoiceScroll($iWheelDelta)
    If Not Mission_ShouldChooseOffer() Then
        Return False
    EndIf

    RenderOutGameUi_ClampMissionChoiceScroll()
    If $g_iOutUiMissionChoiceMaxScrollY <= 0 Then
        Return True
    EndIf

    Local $iOldScrollY = $g_iOutUiMissionChoiceScrollY
    Local $iNotches = Int(Abs($iWheelDelta) / 120)
    If $iNotches < 1 Then $iNotches = 1
    If $iWheelDelta < 0 Then
        $g_iOutUiMissionChoiceScrollY += $OUT_UI_MISSION_CHOICE_SCROLL_STEP * ZoomedPage_GetZoom() * $iNotches
    Else
        $g_iOutUiMissionChoiceScrollY -= $OUT_UI_MISSION_CHOICE_SCROLL_STEP * ZoomedPage_GetZoom() * $iNotches
    EndIf

    RenderOutGameUi_ClampMissionChoiceScroll()
    If $g_iOutUiMissionChoiceScrollY <> $iOldScrollY Then
        $g_aOutUiCaches[$OUT_UI_CACHE_MISSION_CHOICE][$OUT_UI_CACHE_KEY] = ""
    EndIf
    Return True
EndFunc

Func RenderOutGameUi_AddMissionCharacterHoverRect($iOfferIndex, $iStudentIndex, $iCharacterId, $iX, $iY, $iW, $iH, $iCenterX, $iAnchorY)
    If $iW <= 0 Or $iH <= 0 Then
        Return
    EndIf

    Local $iCount = UBound($g_aOutUiMissionCharacterHoverRects)
    ReDim $g_aOutUiMissionCharacterHoverRects[$iCount + 1][9]
    $g_aOutUiMissionCharacterHoverRects[$iCount][0] = $iOfferIndex
    $g_aOutUiMissionCharacterHoverRects[$iCount][1] = $iStudentIndex
    $g_aOutUiMissionCharacterHoverRects[$iCount][2] = $iCharacterId
    $g_aOutUiMissionCharacterHoverRects[$iCount][3] = $iX
    $g_aOutUiMissionCharacterHoverRects[$iCount][4] = $iY
    $g_aOutUiMissionCharacterHoverRects[$iCount][5] = $iW
    $g_aOutUiMissionCharacterHoverRects[$iCount][6] = $iH
    $g_aOutUiMissionCharacterHoverRects[$iCount][7] = $iCenterX
    $g_aOutUiMissionCharacterHoverRects[$iCount][8] = $iAnchorY
EndFunc

Func RenderOutGameUi_GetHoveredMissionCharacter($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aOutUiMissionCharacterHoverRects) - 1
        Local $iX = Int($g_aOutUiMissionCharacterHoverRects[$i][3])
        Local $iY = Int($g_aOutUiMissionCharacterHoverRects[$i][4])
        Local $iW = Int($g_aOutUiMissionCharacterHoverRects[$i][5])
        Local $iH = Int($g_aOutUiMissionCharacterHoverRects[$i][6])
        If $iW <= 0 Or $iH <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

Func RenderOutGameUi_AddMissionDifficultyHoverRect($iX, $iY, $iW, $iH)
    If $iW <= 0 Or $iH <= 0 Then
        Return
    EndIf

    Local $iCount = UBound($g_aOutUiMissionDifficultyHoverRects)
    ReDim $g_aOutUiMissionDifficultyHoverRects[$iCount + 1][6]
    $g_aOutUiMissionDifficultyHoverRects[$iCount][0] = $iX
    $g_aOutUiMissionDifficultyHoverRects[$iCount][1] = $iY
    $g_aOutUiMissionDifficultyHoverRects[$iCount][2] = $iW
    $g_aOutUiMissionDifficultyHoverRects[$iCount][3] = $iH
    $g_aOutUiMissionDifficultyHoverRects[$iCount][4] = $iX + Int($iW / 2)
    $g_aOutUiMissionDifficultyHoverRects[$iCount][5] = $iY
EndFunc

Func RenderOutGameUi_GetHoveredMissionDifficulty($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aOutUiMissionDifficultyHoverRects) - 1
        Local $iX = Int($g_aOutUiMissionDifficultyHoverRects[$i][0])
        Local $iY = Int($g_aOutUiMissionDifficultyHoverRects[$i][1])
        Local $iW = Int($g_aOutUiMissionDifficultyHoverRects[$i][2])
        Local $iH = Int($g_aOutUiMissionDifficultyHoverRects[$i][3])
        If $iW <= 0 Or $iH <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

; Offre dont la ligne de recompense est sous le curseur, -1 si aucune (issue #1079).
Func RenderOutGameUi_GetHoveredMissionReward($iMouseX, $iMouseY)
    For $iOffer = 0 To UBound($g_aOutUiMissionRewardHoverRects) - 1
        If RenderOutGameUi_IsLineHoverRectHit($g_aOutUiMissionRewardHoverRects, $iOffer, $iMouseX, $iMouseY) Then
            Return $iOffer
        EndIf
    Next

    Return -1
EndFunc

; Offre dont le texte de l'objectif (avec popup seulement) est sous le curseur,
; -1 si aucune (issue #1081).
Func RenderOutGameUi_GetHoveredMissionObjective($iMouseX, $iMouseY)
    For $iOffer = 0 To UBound($g_aOutUiMissionObjectiveHoverRects) - 1
        If RenderOutGameUi_IsLineHoverRectHit($g_aOutUiMissionObjectiveHoverRects, $iOffer, $iMouseX, $iMouseY) Then
            Return $iOffer
        EndIf
    Next

    Return -1
EndFunc

Func RenderOutGameUi_GetHoveredMissionPsy($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aOutUiMissionPsyHitRects) - 1
        Local $iX = Int($g_aOutUiMissionPsyHitRects[$i][$OUT_UI_MISSION_PSY_HIT_X])
        Local $iY = Int($g_aOutUiMissionPsyHitRects[$i][$OUT_UI_MISSION_PSY_HIT_Y])
        Local $iW = Int($g_aOutUiMissionPsyHitRects[$i][$OUT_UI_MISSION_PSY_HIT_W])
        Local $iH = Int($g_aOutUiMissionPsyHitRects[$i][$OUT_UI_MISSION_PSY_HIT_H])
        If $iW <= 0 Or $iH <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

; True si le survol courant de la page de choix de mission est sur un bouton
; cliquable (issue #1085) : « Choisir cette mission », ou « Dossiers du psy »
; quand le budget suffit (barre grisee = fleche). Lit l'etat de survol deja
; resolu par RenderOutGameUi_UpdateHover, sans refaire de hit-test.
Func RenderOutGameUi_IsMissionChoiceClickableHovered()
    If Not Mission_ShouldChooseOffer() Then
        Return False
    EndIf
    If $g_iOutUiHoveredMissionOffer >= 0 Then
        Return True
    EndIf
    If $g_iOutUiHoveredMissionPsy >= 0 And $g_iOutUiHoveredMissionPsy < UBound($g_aOutUiMissionPsyHitRects) Then
        Return (Int($g_aOutUiMissionPsyHitRects[$g_iOutUiHoveredMissionPsy][$OUT_UI_MISSION_PSY_HIT_ENABLED]) <> 0)
    EndIf
    Return False
EndFunc

Func RenderOutGameUi_DrawMissionChoicePopup($hGraphics)
    If $g_iOutUiHoveredMissionCharacter >= 0 And $g_iOutUiHoveredMissionCharacter < UBound($g_aOutUiMissionCharacterHoverRects) Then
        Local $iCharacterId = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][2])
        Local $iCharAnchorX2 = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][7])
        Local $iCharAnchorY2 = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][8])
        ; Caractère masqué (sentinelle -1) : popup sobre sans révéler l'information.
        If $iCharacterId < 0 Then
            ; Meme contenu au meme endroit : le calque est repose tel quel, sans
            ; refaire son dessin a chaque frame (issue #1193). Les deux formes de
            ; la popup partagent le calque « mc_char » : leurs cles se distinguent
            ; par leur prefixe.
            Local $sUnknown = L10n_Get("OutUi_UnknownCharacter")
            Local $sUnknownKey = "inconnu|" & $sUnknown & "|" & $iCharAnchorX2 & "|" & $iCharAnchorY2
            If PopupAnim_ReuseLayer($hGraphics, "mc_char", $sUnknownKey, False) Then Return
            Local $hLu = PopupAnim_BeginLayer($hGraphics, "mc_char")
            Render_DrawTitleBodyPopupToGraphics($hLu, $iCharAnchorX2, $iCharAnchorY2, "", $sUnknown)
            PopupAnim_EndLayer($hGraphics, "mc_char", False, $sUnknownKey)
            Return
        EndIf
        ; Caractere jamais debloque (#761) : meme chrome et memes couleurs, seul
        ; le contenu du bloc skill change (What.png + textes DetailsUnknownPet*).
        Local $iSkillAsset = Data_GetCharacterPetAsset($iCharacterId)
        Local $sCharacterName = Data_GetCharacterNameById($iCharacterId)
        Local $sSkillName = Data_GetCharacterPetName($iCharacterId)
        Local $sSkillDesc = Data_GetCharacterPetDesc($iCharacterId)
        Local $iCharAnchorX = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][7])
        Local $iCharAnchorY = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][8])

        ; Meme contenu au meme endroit : calque repose tel quel (issue #1193).
        Local $sHeader = L10n_Get("OutUi_Character")
        Local $sCharKey = "connu|" & $sHeader & "|" & $sCharacterName & "|" & $iSkillAsset & "|" & $sSkillName & "|" & $sSkillDesc & _
                "|" & $iCharAnchorX & "|" & $iCharAnchorY
        If PopupAnim_ReuseLayer($hGraphics, "mc_char", $sCharKey, False) Then Return
        Local $hLc = PopupAnim_BeginLayer($hGraphics, "mc_char")
        Render_DrawHelperPopupToGraphics($hLc, $iCharAnchorX, $iCharAnchorY, $sHeader, $sCharacterName, $iSkillAsset, $sSkillName, $sSkillDesc)
        PopupAnim_EndLayer($hGraphics, "mc_char", False, $sCharKey)
        Return
    EndIf

    If $g_iOutUiHoveredMissionDifficulty >= 0 And $g_iOutUiHoveredMissionDifficulty < UBound($g_aOutUiMissionDifficultyHoverRects) Then
        Local $iDiffAnchorX = Int($g_aOutUiMissionDifficultyHoverRects[$g_iOutUiHoveredMissionDifficulty][4])
        Local $iDiffAnchorY = Int($g_aOutUiMissionDifficultyHoverRects[$g_iOutUiHoveredMissionDifficulty][5])
        ; Meme contenu au meme endroit : calque repose tel quel (issue #1193).
        Local $sDiffTitle = L10n_Get("OutUi_DifficultyPopupTitle")
        Local $sDiffBody = L10n_Get("OutUi_DifficultyPopupBody")
        Local $sDiffKey = $sDiffTitle & "|" & $sDiffBody & "|" & $iDiffAnchorX & "|" & $iDiffAnchorY
        If PopupAnim_ReuseLayer($hGraphics, "mc_diff", $sDiffKey, False) Then Return
        Local $hLd = PopupAnim_BeginLayer($hGraphics, "mc_diff")
        Render_DrawTitleBodyPopupToGraphics($hLd, $iDiffAnchorX, $iDiffAnchorY, $sDiffTitle, $sDiffBody)
        PopupAnim_EndLayer($hGraphics, "mc_diff", False, $sDiffKey)
        Return
    EndIf

    If $g_iOutUiHoveredMissionReward >= 0 And $g_iOutUiHoveredMissionReward < UBound($g_aOutUiMissionRewardHoverRects) Then
        RenderOutGameUi_DrawMissionRewardPopup($hGraphics, $g_iOutUiHoveredMissionReward)
        Return
    EndIf

    If $g_iOutUiHoveredMissionObjective >= 0 And $g_iOutUiHoveredMissionObjective < UBound($g_aOutUiMissionObjectiveHoverRects) Then
        RenderOutGameUi_DrawMissionObjectivePopup($hGraphics, $g_iOutUiHoveredMissionObjective)
        Return
    EndIf

    If $g_iOutUiHoveredMissionPsy >= 0 And $g_iOutUiHoveredMissionPsy < UBound($g_aOutUiMissionPsyHitRects) Then
        Local $iPsyX = Int($g_aOutUiMissionPsyHitRects[$g_iOutUiHoveredMissionPsy][$OUT_UI_MISSION_PSY_HIT_X])
        Local $iPsyW = Int($g_aOutUiMissionPsyHitRects[$g_iOutUiHoveredMissionPsy][$OUT_UI_MISSION_PSY_HIT_W])
        Local $iPsyAnchorX = $iPsyX + Int($iPsyW / 2)
        Local $iPsyAnchorY = Int($g_aOutUiMissionPsyHitRects[$g_iOutUiHoveredMissionPsy][$OUT_UI_MISSION_PSY_HIT_Y])
        ; Meme contenu au meme endroit : calque repose tel quel (issue #1193).
        Local $sPsyBody = L10n_Get("OutUi_RevealPopup")
        Local $sPsyKey = $sPsyBody & "|" & $iPsyAnchorX & "|" & $iPsyAnchorY
        If PopupAnim_ReuseLayer($hGraphics, "mc_psy", $sPsyKey, False) Then Return
        Local $hLp = PopupAnim_BeginLayer($hGraphics, "mc_psy")
        Render_DrawTitleBodyPopupToGraphics($hLp, $iPsyAnchorX, $iPsyAnchorY, "", $sPsyBody)
        PopupAnim_EndLayer($hGraphics, "mc_psy", False, $sPsyKey)
    EndIf
EndFunc

; Popup de recompense d'une offre (issue #1079), ancree sur sa ligne XP + cours.
Func RenderOutGameUi_DrawMissionRewardPopup($hGraphics, $iOfferIndex)
    If $iOfferIndex < 0 Or $iOfferIndex >= UBound($g_aMissionOffers) Then
        Return
    EndIf

    RenderOutGameUi_DrawRewardPopup($hGraphics, $g_aOutUiMissionRewardHoverRects, $iOfferIndex, _
            Mission_GetBoostedXpReward($g_aMissionOffers[$iOfferIndex][$MISSION_XP_REWARD]), Mission_GetTotalCoursesPlayedForOffer($iOfferIndex), "mc_reward")
EndFunc

; Popup d'objectif d'une offre (issue #1081), ancree sur le texte de son objectif.
Func RenderOutGameUi_DrawMissionObjectivePopup($hGraphics, $iOfferIndex)
    RenderOutGameUi_DrawObjectivePopup($hGraphics, $g_aOutUiMissionObjectiveHoverRects, $iOfferIndex, _
            RenderOutGameUi_GetMissionOfferObjectivePopupText($iOfferIndex), "mc_objective")
EndFunc
