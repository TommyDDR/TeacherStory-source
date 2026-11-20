#include-once
#include "StudentInfoRules.au3"

; ============================================================================
; Carte de survol et detail d'un eleve (issue #1315)
; ----------------------------------------------------------------------------
; showStudentTip / hideStudentTip et showStudentDetails / message(html, true) /
; hideMessage de l'original (Manager.hx). Les choix purs (mise en page, textes,
; courbes des tweens) sont dans StudentInfoRules.au3.
;
; Source de verite : $g_tEngine[$ENGINE_HOVER_STUDENT] et
; $g_tEngine[$ENGINE_DETAIL_STUDENT]. StudentInfo_Draw compare a chaque frame ce
; qu'ils demandent a ce qui est affiche : un changement fait disparaitre la carte
; (ou le detail) a l'ecran en fondu et apparaitre la nouvelle. Les modules qui
; remettent ces champs a -1 n'ont donc rien d'autre a faire.
;
; - Carte : uniquement en classe (at(Class)), jamais pendant que le detail est
;   ouvert (interfaceLocked). Reconstruite et rejouee quand les donnees de
;   l'eleve changent (onDataChange). Le flou d'arriere-plan est pris une fois, a
;   l'apparition, comme le snapshot de l'original.
; - Detail : dans toutes les scenes ; hors classe, sans betise ni ennui. Il n'est
;   pas rejoue quand les donnees changent (seul le debug F1 les change alors).
; ============================================================================

; Etat d'une carte de survol : affichee ($g_aSInfoTip) ou en train de
; disparaitre ($g_aSInfoTipOut).
Global Enum $SITIP_STUDENT = 0, $SITIP_KEY, $SITIP_BMP, $SITIP_BLUR_BMP, $SITIP_BLUR_W, $SITIP_H, _
        $SITIP_OPEN_TIMER, $SITIP_HIDE_TIMER, $SITIP_HIDE_ALPHA, $SITIP_HIDE_BLUR_ALPHA, $SITIP_FIELDS
Global $g_aSInfoTip[$SITIP_FIELDS] = [-1, "", 0, 0, 0, 0, 0, 0, 0, 0]
Global $g_aSInfoTipOut[$SITIP_FIELDS] = [-1, "", 0, 0, 0, 0, 0, 0, 0, 0]
Global $g_bSInfoTipDirty = False

; Etat d'un detail : affiche ou en train de disparaitre.
Global Enum $SIDET_STUDENT = 0, $SIDET_KEY, $SIDET_BMP, $SIDET_W, $SIDET_H, $SIDET_OPEN_TIMER, $SIDET_HIDE_TIMER, $SIDET_FIELDS
Global $g_aSInfoDetail[$SIDET_FIELDS] = [-1, "", 0, 0, 0, 0, 0]
Global $g_aSInfoDetailOut[$SIDET_FIELDS] = [-1, "", 0, 0, 0, 0, 0]
Global $g_bSInfoDetailDirty = False

; Bitmap de la carte : couvre l'ecran depuis (0, 0) jusqu'au bas de la carte la
; plus haute (fond en y = 6, h + 4 = 74 de haut) et au bord droit du fond.
Global Const $SINFO_TIP_BMP_W = 280
Global Const $SINFO_TIP_BMP_H = 96

Global Const $SINFO_TIP_SHADOW_COLOR = 0xE6000000      ; DropShadowFilter(1, 90, 0x0, 0.9) / GlowFilter(0x0, 0.9)
Global Const $SINFO_DETAIL_BG_COLOR = 0xCC000000       ; message() : beginFill(0x0, 0.8)
Global Const $SINFO_DETAIL_MASK_RGB = 0x281C3C         ; Const.SHADOW_COLOR, a 50 %
Global Const $SINFO_DETAIL_MASK_ALPHA = 0.5
; Titres du detail (<font size='32'>) : 24 points a 96 ppp.
Global Const $SINFO_TITLE_FONT_PT = 24
; BlurFilter(8, 8, 2) du snapshot.
Global Const $SINFO_TIP_BLUR_RADIUS = 8.0

Global Const $SINFO_SFX_OPEN = "assets/sounds/sfx/96__SFX_bip01.wav"
Global Const $SINFO_SFX_CANCEL = "assets/sounds/sfx/74__SFX_cancel.wav"

; --- API ----------------------------------------------------------------------

Func StudentInfo_IsDetailOpen()
    Return ($g_tEngine[$ENGINE_DETAIL_STUDENT] >= 0)
EndFunc

; Clic droit (ou MAJ + clic gauche) sur un eleve en classe : showStudentDetails.
Func StudentInfo_OpenDetail($iStudent)
    If StudentInfo__ValidStudent($iStudent) < 0 Then Return
    Sound_PlaySfxEx($SINFO_SFX_OPEN, 0.5)
    $g_tEngine[$ENGINE_DETAIL_STUDENT] = $iStudent
EndFunc

; Eleve choisi dans la liste de la classe (jsCall("studentinfo")) : le meme eleve
; referme le detail, un autre le remplace.
Func StudentInfo_ToggleDetailFromList($iStudent)
    If StudentInfo__ValidStudent($iStudent) < 0 Then Return
    If $g_tEngine[$ENGINE_DETAIL_STUDENT] = $iStudent Then
        Sound_PlaySfxEx($SINFO_SFX_CANCEL, 0.1)
        StudentInfo_CloseDetail()
        Return
    EndIf
    StudentInfo_OpenDetail($iStudent)
EndFunc

Func StudentInfo_CloseDetail()
    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
EndFunc

; Donnees d'un eleve changees : la carte affichee est reconstruite (et rejouee si
; son contenu a change), le detail redessine.
Func StudentInfo_Invalidate($iStudent)
    If $g_aSInfoTip[$SITIP_STUDENT] = $iStudent Then $g_bSInfoTipDirty = True
    If $g_aSInfoDetail[$SIDET_STUDENT] = $iStudent Then $g_bSInfoDetailDirty = True
EndFunc

; Changement de scene : plus rien a l'ecran, pas de fondu.
Func StudentInfo_Reset()
    StudentInfo_Dispose()
EndFunc

Func StudentInfo_Dispose()
    StudentInfo__DisposeTip($g_aSInfoTip)
    StudentInfo__DisposeTip($g_aSInfoTipOut)
    StudentInfo__DisposeDetail($g_aSInfoDetail)
    StudentInfo__DisposeDetail($g_aSInfoDetailOut)
    $g_bSInfoTipDirty = False
    $g_bSInfoDetailDirty = False
EndFunc

; Dessine carte et detail dans la vue de jeu, au-dessus des bulles de dialogue
; (issue #1179). Interface de l'original (DP_INTERF) : hors tremblement de scene.
Func StudentInfo_Draw()
    Local $hG = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hG = 0 Then Return
    _GDIPlus_GraphicsResetTransform($hG)

    Local $iDetail = StudentInfo__ValidStudent($g_tEngine[$ENGINE_DETAIL_STUDENT])
    Local $iTip = -1
    If $iDetail < 0 And Scene_IsSchool() Then $iTip = StudentInfo__ValidStudent($g_tEngine[$ENGINE_HOVER_STUDENT])

    ; Le flou de la carte est pris sur la vue telle qu'elle est avant tout dessin
    ; de ce module.
    StudentInfo__SyncTip($hG, $iTip)
    StudentInfo__SyncDetail($hG, $iDetail)

    StudentInfo__DrawTipState($hG, $g_aSInfoTipOut, True)
    StudentInfo__DrawTipState($hG, $g_aSInfoTip, False)
    StudentInfo__DrawDetailState($hG, $g_aSInfoDetailOut, True)
    StudentInfo__DrawDetailState($hG, $g_aSInfoDetail, False)
EndFunc

; --- Carte de survol ----------------------------------------------------------

Func StudentInfo__SyncTip($hG, $iTip)
    Local $sKey = ($iTip >= 0) ? StudentInfo__TipKey($iTip) : ""
    If $iTip = $g_aSInfoTip[$SITIP_STUDENT] And $sKey = $g_aSInfoTip[$SITIP_KEY] Then
        If $iTip >= 0 And $g_bSInfoTipDirty Then
            ; Rien de visible n'a change : nouvelle image, sans rejouer l'apparition.
            StudentInfo__RebuildTipBitmap($iTip)
        EndIf
        $g_bSInfoTipDirty = False
        Return
    EndIf
    $g_bSInfoTipDirty = False

    ; hideStudentTip puis showStudentTip.
    StudentInfo__HideTip()
    If $iTip < 0 Then Return
    $g_aSInfoTip[$SITIP_STUDENT] = $iTip
    $g_aSInfoTip[$SITIP_KEY] = $sKey
    StudentInfo__RebuildTipBitmap($iTip)
    StudentInfo__CaptureTipBlur($hG)
    $g_aSInfoTip[$SITIP_OPEN_TIMER] = TimerInit()
EndFunc

; La carte affichee passe en disparition, depuis son opacite du moment. L'icone
; souris est retiree tout de suite.
Func StudentInfo__HideTip()
    If $g_aSInfoTip[$SITIP_STUDENT] < 0 Then Return
    StudentInfo__DisposeTip($g_aSInfoTipOut)
    Local $fOpenMs = TimerDiff($g_aSInfoTip[$SITIP_OPEN_TIMER])
    $g_aSInfoTipOut = $g_aSInfoTip
    $g_aSInfoTipOut[$SITIP_HIDE_TIMER] = TimerInit()
    $g_aSInfoTipOut[$SITIP_HIDE_ALPHA] = StudentInfoRules_TipAlpha($fOpenMs)
    $g_aSInfoTipOut[$SITIP_HIDE_BLUR_ALPHA] = StudentInfoRules_TipBlurAlpha($fOpenMs)
    ; Les bitmaps appartiennent desormais a la carte sortante.
    $g_aSInfoTip[$SITIP_STUDENT] = -1
    $g_aSInfoTip[$SITIP_KEY] = ""
    $g_aSInfoTip[$SITIP_BMP] = 0
    $g_aSInfoTip[$SITIP_BLUR_BMP] = 0
EndFunc

Func StudentInfo__DisposeTip(ByRef $aTip)
    If $aTip[$SITIP_BMP] <> 0 Then _GDIPlus_BitmapDispose($aTip[$SITIP_BMP])
    If $aTip[$SITIP_BLUR_BMP] <> 0 Then _GDIPlus_BitmapDispose($aTip[$SITIP_BLUR_BMP])
    $aTip[$SITIP_STUDENT] = -1
    $aTip[$SITIP_KEY] = ""
    $aTip[$SITIP_BMP] = 0
    $aTip[$SITIP_BLUR_BMP] = 0
EndFunc

Func StudentInfo__TipKey($iStudent)
    Return Int($iStudent) & "|" & Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|" & _
            Int(Data_GetStudentSpecialActionId($iStudent)) & "|" & (Data_IsStudentPetKnown($iStudent) ? "1" : "0") & "|" & _
            Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|" & Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|" & _
            State_BuildStudentStateKey($iStudent)
EndFunc

Func StudentInfo__RebuildTipBitmap($iStudent)
    If $g_aSInfoTip[$SITIP_BMP] <> 0 Then _GDIPlus_BitmapDispose($g_aSInfoTip[$SITIP_BMP])
    $g_aSInfoTip[$SITIP_BMP] = 0
    Local $aStates = StudentInfo__CollectStates($iStudent)
    Local $iH = StudentInfoRules_TipHeight(UBound($aStates))
    $g_aSInfoTip[$SITIP_H] = $iH

    Local $hCardG = 0
    Local $hBmp = Render_CreateOffscreenBitmap($SINFO_TIP_BMP_W, $SINFO_TIP_BMP_H, $hCardG)
    If $hBmp = 0 Then Return
    Render_ConfigurePixelArtGraphics($hCardG, False)
    _GDIPlus_GraphicsClear($hCardG, 0x00000000)
    StudentInfo__DrawTipCard($hCardG, $iStudent, $aStates, $iH)
    _GDIPlus_GraphicsDispose($hCardG)
    $g_aSInfoTip[$SITIP_BMP] = $hBmp
EndFunc

; Contenu de showStudentTip, en coordonnees d'ecran.
Func StudentInfo__DrawTipCard($hG, $iStudent, ByRef $aStates, $iH)
    Local $iOx = $SINFO_TIP_ORIGIN_X
    Local $iOy = $SINFO_TIP_ORIGIN_Y
    Local $iW = $SINFO_TIP_W
    Local $iMw = $SINFO_TIP_MW
    Local $iGutter = $SINFO_TF_GUTTER

    ; Fond teinte par la couleur de l'eleve (capInt(col, 0.9, 0.4) a 60 %) et
    ; bande du bas noire a 20 %, deux drawRoundRect(..., 5, 5).
    Local $iBgX = $iOx + $SINFO_TIP_BG_DX
    Local $iBgW = $iW - 2 * $SINFO_TIP_BG_DX
    Render_FillRoundedRect($hG, $iBgX, $iOy + $SINFO_TIP_BG_DY, $iBgW, $iH - 2 * $SINFO_TIP_BG_DY, $SINFO_TIP_ROUND / 2, _
            Render_GetSolidBrush(StudentLook_TipBgArgb($g_aStudents[$iStudent][$STUDENT_HAIR_TINT])))
    Render_FillRoundedRect($hG, $iBgX, $iOy + $iH - $SINFO_TIP_BAND_H + 2, $iBgW, $SINFO_TIP_BAND_H, $SINFO_TIP_ROUND / 2, _
            Render_GetSolidBrush($COLOR_STUDENT_TIP_BAND))

    ; Medaillon : la photo de l'eleve, en miroir, a gauche du nom.
    Render_DrawStudentOverlaySpriteToGraphics($hG, $iStudent, $iBgX + 3, $iOy + 4)

    ; Prenom et note : FBig blanc, ombre portee d'un pixel.
    Local $hBig = SuperText_GetFont()
    StudentInfo__DrawShadowedText($hG, $SINFO_MARKUP_WHITE & Render_GetStudentFirstName($iStudent), $iOx + $iMw + $iGutter, $iOy + $iGutter, $hBig, 0, False)
    Local $sNote = Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "/20"
    Local $iNoteW = StudentInfo__TextWidth($hG, $sNote, $hBig)
    StudentInfo__DrawShadowedText($hG, $SINFO_MARKUP_WHITE & $sNote, $iOx + $iW - $iNoteW, $iOy + $iGutter, $hBig, 0, False)

    Local $bDone = (Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0)
    If Not $bDone Then
        StudentInfo__DrawTipGauge($hG, $iOx + $iMw + $SINFO_TIP_GAUGE_DX, $iOy + $SINFO_TIP_GAUGE_Y, _
                Int($g_aStudents[$iStudent][$STUDENT_HP]), Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]), $iW - $iMw)
        If UBound($aStates) > 0 Then
            Local $hStatesFont = StudentInfoRules_TipStatesUseSmallFont(UBound($aStates)) ? Render_GetSmallFont($FONT_SMALL) : $hBig
            StudentInfo__DrawShadowedText($hG, StudentInfoRules_TipStatesMarkup($aStates), $iOx + $iMw + $iGutter, _
                    $iOy + $SINFO_TIP_STATES_Y + $iGutter, $hStatesFont, $iW - $iMw - 2 * $iGutter, True)
        EndIf
    EndIf

    ; Bas de carte, FSmall sans filtre : action de chouchou a droite, aide a gauche.
    Local $hSmall = Render_GetSmallFont($FONT_SMALL)
    Local $iBottomY = $iOy + $iH - $SINFO_TIP_BOTTOM_DY + $iGutter
    If Data_GetStudentSpecialActionId($iStudent) >= 0 Then
        Local $sPet = Data_GetStudentPetName($iStudent)
        Local $iPetW = StudentInfo__TextWidth($hG, $sPet, $hSmall)
        StudentInfo__DrawText($hG, $sPet, $iOx + $iW - $iPetW + $iGutter, $iBottomY, $hSmall, $COLOR_STUDENT_TIP_PET)
    EndIf
    StudentInfo__DrawText($hG, L10n_Get("MoreInformation"), $iOx + $SINFO_TIP_HINT_X + $iGutter, $iBottomY, $hSmall, $COLOR_STUDENT_TIP_HINT)
EndFunc

; LifeJauge non compacte : une icone de betise ({life2}) puis d'ennui tous les
; 13 px, la jauge ecrasee si elle depasse $fMaxW.
Func StudentInfo__DrawTipGauge($hG, $iX, $iY, $iLife, $iBoredom, $fMaxW)
    If $g_aAssets[$ASSET_LIFE_ENNUI_BIG] = 0 Then Return
    If $iLife < 0 Then $iLife = 0
    If $iBoredom < 0 Then $iBoredom = 0
    Local $fScale = StudentInfoRules_GaugeScaleX($iLife, $iBoredom, $fMaxW)
    For $i = 0 To $iLife + $iBoredom - 1
        Local $bHeart = ($i < $iLife)
        Local $iSrcX = $bHeart ? 0 : 14
        Local $iSrcW = $bHeart ? 14 : 12
        _GDIPlus_GraphicsDrawImageRectRect($hG, $g_aAssets[$ASSET_LIFE_ENNUI_BIG], $iSrcX, 0, $iSrcW, 11, _
                $iX + $i * $SINFO_GAUGE_SPACING * $fScale, $iY, $iSrcW * $fScale, 11)
    Next
EndFunc

; Snapshot flou sous la carte : l'original copie la scene depuis (tip.x, tip.y - 1)
; et la pose en (tip.x + 7, tip.y), d'ou un decalage de 7 px, garde tel quel.
Func StudentInfo__CaptureTipBlur($hG)
    If $g_aSInfoTip[$SITIP_BLUR_BMP] <> 0 Then _GDIPlus_BitmapDispose($g_aSInfoTip[$SITIP_BLUR_BMP])
    $g_aSInfoTip[$SITIP_BLUR_BMP] = 0
    If $hG <> $g_tEngine[$ENGINE_GAME_VIEW_GFX] Or $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0 Then Return
    Local $iW = $SINFO_TIP_SPRITE_W - $SINFO_TIP_BLUR_DX
    Local $iH = $g_aSInfoTip[$SITIP_H] + 2 * Abs($SINFO_TIP_BG_DY)
    Local $hBlur = _GDIPlus_BitmapCloneArea($g_tEngine[$ENGINE_GAME_VIEW_BITMAP], $SINFO_TIP_SPRITE_X, $SINFO_TIP_SPRITE_Y - 1, $iW, $iH, $GDIP_PXF32ARGB)
    If $hBlur = 0 Then Return
    Local $hEffect = _GDIPlus_EffectCreateBlur($SINFO_TIP_BLUR_RADIUS, False)
    If $hEffect <> 0 Then
        _GDIPlus_BitmapApplyEffectEx($hBlur, $hEffect)
        _GDIPlus_EffectDispose($hEffect)
    EndIf
    $g_aSInfoTip[$SITIP_BLUR_BMP] = $hBlur
    $g_aSInfoTip[$SITIP_BLUR_W] = $iW
EndFunc

Func StudentInfo__DrawTipState($hG, ByRef $aTip, $bHiding)
    If $aTip[$SITIP_STUDENT] < 0 Then Return
    Local $fOpenMs = TimerDiff($aTip[$SITIP_OPEN_TIMER])
    Local $fAlpha = StudentInfoRules_TipAlpha($fOpenMs)
    Local $fBlurAlpha = StudentInfoRules_TipBlurAlpha($fOpenMs)
    If $bHiding Then
        Local $fHideMs = TimerDiff($aTip[$SITIP_HIDE_TIMER])
        If StudentInfoRules_IsFadeOutDone($fHideMs) Then
            StudentInfo__DisposeTip($aTip)
            Return
        EndIf
        $fAlpha = StudentInfoRules_FadeOutAlpha($aTip[$SITIP_HIDE_ALPHA], $fHideMs)
        $fBlurAlpha = StudentInfoRules_FadeOutAlpha($aTip[$SITIP_HIDE_BLUR_ALPHA], $fHideMs)
    EndIf

    Local $iH = $aTip[$SITIP_H]
    If $aTip[$SITIP_BLUR_BMP] <> 0 Then
        StudentInfo__DrawBitmapAlpha($hG, $aTip[$SITIP_BLUR_BMP], $SINFO_TIP_SPRITE_X + $SINFO_TIP_BLUR_DX, $SINFO_TIP_SPRITE_Y, _
                $aTip[$SITIP_BLUR_W], $iH + 2 * Abs($SINFO_TIP_BG_DY), $fBlurAlpha)
    EndIf
    If $aTip[$SITIP_BMP] <> 0 Then
        StudentInfo__DrawBitmapAlpha($hG, $aTip[$SITIP_BMP], 0, StudentInfoRules_TipRisePx($fOpenMs), _
                $SINFO_TIP_BMP_W, $SINFO_TIP_BMP_H, $fAlpha)
    EndIf
    If Not $bHiding And $g_aAssets[$ASSET_MOUSE] <> 0 Then
        ; Icone clic droit, centree verticalement en (tip.x + 13, tip.y + h - 5).
        Local $iMouseH = Render_GetAssetHeight($ASSET_MOUSE)
        Render_DrawMouseHintToGraphics($hG, $SINFO_TIP_SPRITE_X + $SINFO_TIP_MOUSE_DX, _
                $SINFO_TIP_SPRITE_Y + $iH - $SINFO_TIP_MOUSE_DY - Int($iMouseH / 2), True, StudentInfoRules_TipMouseAlpha($fOpenMs))
    EndIf
EndFunc

; --- Detail ---------------------------------------------------------------------

Func StudentInfo__SyncDetail($hG, $iDetail)
    If $iDetail <> $g_aSInfoDetail[$SIDET_STUDENT] Then
        ; hideMessage puis message() : l'ancien detail s'efface, le nouveau entre.
        StudentInfo__HideDetail()
        $g_bSInfoDetailDirty = False
        If $iDetail < 0 Then Return
        $g_aSInfoDetail[$SIDET_STUDENT] = $iDetail
        StudentInfo__RebuildDetail($hG, $iDetail)
        $g_aSInfoDetail[$SIDET_OPEN_TIMER] = TimerInit()
        Return
    EndIf
    If $iDetail < 0 Then Return
    If $g_bSInfoDetailDirty Or StudentInfo__DetailKey($iDetail) <> $g_aSInfoDetail[$SIDET_KEY] Then
        StudentInfo__RebuildDetail($hG, $iDetail)
    EndIf
    $g_bSInfoDetailDirty = False
EndFunc

Func StudentInfo__HideDetail()
    If $g_aSInfoDetail[$SIDET_STUDENT] < 0 Then Return
    StudentInfo__DisposeDetail($g_aSInfoDetailOut)
    $g_aSInfoDetailOut = $g_aSInfoDetail
    $g_aSInfoDetailOut[$SIDET_HIDE_TIMER] = TimerInit()
    $g_aSInfoDetail[$SIDET_STUDENT] = -1
    $g_aSInfoDetail[$SIDET_KEY] = ""
    $g_aSInfoDetail[$SIDET_BMP] = 0
EndFunc

Func StudentInfo__DisposeDetail(ByRef $aDetail)
    If $aDetail[$SIDET_BMP] <> 0 Then _GDIPlus_BitmapDispose($aDetail[$SIDET_BMP])
    $aDetail[$SIDET_STUDENT] = -1
    $aDetail[$SIDET_KEY] = ""
    $aDetail[$SIDET_BMP] = 0
EndFunc

Func StudentInfo__DetailKey($iStudent)
    Return Int($iStudent) & "|" & $g_aStudents[$iStudent][$STUDENT_NAME] & "|" & _
            Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]) & "|" & _
            Int($g_aStudents[$iStudent][$STUDENT_CHARACTER_ID]) & "|" & Int(Data_GetStudentSpecialActionId($iStudent)) & "|" & _
            (Data_IsStudentPetKnown($iStudent) ? "1" : "0") & "|" & Int($g_aStudents[$iStudent][$STUDENT_HP]) & "|" & _
            Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]) & "|" & State_BuildStudentStateKey($iStudent) & "|" & _
            (Scene_IsSchool() ? "c" : "")
EndFunc

; Met en page showStudentDetails et le cuit dans un bitmap a la taille du fond.
; Remplit au passage les zones des clics de debug F1, au panneau pose en x = 0.
Func StudentInfo__RebuildDetail($hG, $iStudent)
    If $g_aSInfoDetail[$SIDET_BMP] <> 0 Then _GDIPlus_BitmapDispose($g_aSInfoDetail[$SIDET_BMP])
    $g_aSInfoDetail[$SIDET_BMP] = 0
    $g_aSInfoDetail[$SIDET_KEY] = StudentInfo__DetailKey($iStudent)

    Local $aStates = StudentInfo__CollectStates($iStudent)
    Local $iSpecialId = Data_GetStudentSpecialActionId($iStudent)
    Local $iPetMode = $SINFO_PET_NONE
    If $iSpecialId >= 0 Then $iPetMode = Data_IsStudentPetKnown($iStudent) ? $SINFO_PET_KNOWN : $SINFO_PET_UNKNOWN
    Local $aLines = StudentInfoRules_BuildDetailLines(Render_GetStudentFirstName($iStudent), _
            Student_FormatGrade($g_aStudents[$iStudent][$STUDENT_GRADE]), Data_GetStudentCharacterName($iStudent), _
            Scene_IsSchool(), (Int($g_aStudents[$iStudent][$STUDENT_HP]) <= 0), _
            (Int($g_aStudents[$iStudent][$STUDENT_SEX]) <> $STUDENT_SEX_FEMALE), _
            Int($g_aStudents[$iStudent][$STUDENT_HP]), Int($g_aStudents[$iStudent][$STUDENT_BOREDOM]), _
            $aStates, $iPetMode, Data_GetStudentPetName($iStudent), Render_ExpandBudgetMarker(Data_GetStudentPetDesc($iStudent)))

    ; Mise en page ligne a ligne : [items, largeur, hauteur de ligne, hauteur, police].
    Local $hBig = SuperText_GetFont()
    Local $hTitle = Render_GetBigFontRaw($SINFO_TITLE_FONT_PT)
    Local $iPetAsset = Data_GetStudentPetAsset($iStudent)
    Local $iIconW = 0, $iIconH = 0
    If $iPetAsset >= 0 And $g_aAssets[$iPetAsset] <> 0 Then
        $iIconW = Render_GetAssetWidth($iPetAsset)
        $iIconH = Render_GetAssetHeight($iPetAsset)
    EndIf
    Local $iTitleSpaceW = StudentInfo__TextWidth($hG, "a a", $hTitle) - StudentInfo__TextWidth($hG, "aa", $hTitle)

    Local $iCount = UBound($aLines)
    Local $aLayout[$iCount][5]
    Local $iTextW = 0, $iTextH = 0
    For $i = 0 To $iCount - 1
        Local $bTitle = ($aLines[$i][$SINFO_LINE_SIZE] = $SINFO_SIZE_TITLE)
        Local $bPet = ($aLines[$i][$SINFO_LINE_TAG] = "pet")
        Local $hFont = $bTitle ? $hTitle : $hBig
        Local $iPrefixW = $bPet ? ($iIconW + $iTitleSpaceW) : 0
        Local $aItems, $iW = 0, $iH = 0, $iLineH = 0
        SuperText_Layout($hG, $aLines[$i][$SINFO_LINE_MARKUP], $COLOR_DETAIL_TEXT, $SINFO_DETAIL_TEXT_W - $iPrefixW, _
                $aItems, $iW, $iH, $iLineH, $hFont)
        If $iH < $iLineH Then $iH = $iLineH
        If $bPet And $iH < $iIconH Then $iH = $iIconH
        $aLayout[$i][0] = $aItems
        $aLayout[$i][1] = $iW + $iPrefixW
        $aLayout[$i][2] = $iLineH
        $aLayout[$i][3] = $iH
        $aLayout[$i][4] = $hFont
        If $iW + $iPrefixW > $iTextW Then $iTextW = $iW + $iPrefixW
        $iTextH += $iH
    Next

    Local $iPanelW = StudentInfoRules_DetailPanelW($iTextW)
    Local $iPanelH = StudentInfoRules_DetailPanelH($iTextH)
    Local $hPanelG = 0
    Local $hBmp = Render_CreateOffscreenBitmap($iPanelW, $iPanelH, $hPanelG)
    If $hBmp = 0 Then Return
    Render_ConfigurePixelArtGraphics($hPanelG, False)
    _GDIPlus_GraphicsClear($hPanelG, $SINFO_DETAIL_BG_COLOR)

    $g_iDetailDebugHitStudent = $iStudent
    Render_ResetDetailDebugStateHitRects()
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_LIFE, 0, 0, 0, 0)
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_BOREDOM, 0, 0, 0, 0)
    Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_SPECIAL, 0, 0, 0, 0)

    Local $iY = $SINFO_DETAIL_PAD
    For $i = 0 To $iCount - 1
        Local $aLineItems = $aLayout[$i][0]
        Local $iLineW = $aLayout[$i][1]
        Local $iItemsLineH = $aLayout[$i][2]
        Local $iRowH = $aLayout[$i][3]
        Local $sTag = $aLines[$i][$SINFO_LINE_TAG]
        Local $iX = $SINFO_DETAIL_PAD
        Local $iTextY = $iY
        If $sTag = "pet" Then
            ; {petAction} : l'icone de l'action, puis le titre centre sur elle.
            If $iIconW > 0 Then
                _GDIPlus_GraphicsDrawImageRect($hPanelG, $g_aAssets[$iPetAsset], $iX, $iY + Int(($iRowH - $iIconH) / 2), $iIconW, $iIconH)
            EndIf
            $iX += $iIconW + $iTitleSpaceW
            $iTextY = $iY + Int(($iRowH - $iItemsLineH) / 2)
        EndIf
        SuperText_DrawItems($hPanelG, $aLineItems, $iX, $iTextY, $iItemsLineH, 0, $aLayout[$i][4])
        StudentInfo__SetDetailHitRect($sTag, $SINFO_DETAIL_PAD, $SINFO_DETAIL_Y + $iY, $iLineW, $iRowH)
        $iY += $iRowH
    Next
    _GDIPlus_GraphicsDispose($hPanelG)

    $g_aSInfoDetail[$SIDET_BMP] = $hBmp
    $g_aSInfoDetail[$SIDET_W] = $iPanelW
    $g_aSInfoDetail[$SIDET_H] = $iPanelH
EndFunc

; Zones des clics de debug F1 (Debug_HandleDetailOverlayClick), par etiquette de ligne.
Func StudentInfo__SetDetailHitRect($sTag, $iX, $iY, $iW, $iH)
    Switch $sTag
        Case "name"
            Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_NAME, $iX, $iY, $iW, $iH)
        Case "grade"
            Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_GRADE, $iX, $iY, $iW, $iH)
        Case "character"
            Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_CHARACTER, $iX, $iY, $iW, $iH)
        Case "life"
            Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_LIFE, $iX, $iY, $iW, $iH)
        Case "boredom"
            Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_BOREDOM, $iX, $iY, $iW, $iH)
        Case "pet"
            Render_SetDetailDebugHitRect($DETAIL_DEBUG_HIT_SPECIAL, $iX, $iY, $iW, $iH)
        Case Else
            If StringLeft($sTag, 6) = "state:" Then
                Render_AddDetailDebugStateHitRect(Int(StringMid($sTag, 7)), $iX, $iY, $iW, $iH)
            EndIf
    EndSwitch
EndFunc

; Voile plein ecran puis panneau, entre par la gauche ; en fermeture, le tout
; s'efface (alpha du sprite du message) pendant que les tweens d'entree finissent.
Func StudentInfo__DrawDetailState($hG, ByRef $aDetail, $bHiding)
    If $aDetail[$SIDET_STUDENT] < 0 Then Return
    Local $fOpenMs = TimerDiff($aDetail[$SIDET_OPEN_TIMER])
    Local $fAlpha = 1
    If $bHiding Then
        Local $fHideMs = TimerDiff($aDetail[$SIDET_HIDE_TIMER])
        If StudentInfoRules_IsFadeOutDone($fHideMs) Then
            StudentInfo__DisposeDetail($aDetail)
            Return
        EndIf
        $fAlpha = StudentInfoRules_FadeOutAlpha(1, $fHideMs)
    EndIf

    Local $fMask = $SINFO_DETAIL_MASK_ALPHA * StudentInfoRules_DetailMaskAlpha($fOpenMs) * $fAlpha
    Local $iMaskA = Int($fMask * 255 + 0.5)
    If $iMaskA > 0 Then
        _GDIPlus_GraphicsFillRect($hG, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], _
                Render_GetSolidBrush(BitOR(BitShift($iMaskA, -24), $SINFO_DETAIL_MASK_RGB)))
    EndIf
    If $aDetail[$SIDET_BMP] <> 0 Then
        StudentInfo__DrawBitmapAlpha($hG, $aDetail[$SIDET_BMP], StudentInfoRules_DetailSlideX($aDetail[$SIDET_W], $fOpenMs), _
                $SINFO_DETAIL_Y, $aDetail[$SIDET_W], $aDetail[$SIDET_H], $fAlpha)
    EndIf
EndFunc

; --- Outils -----------------------------------------------------------------------

Func StudentInfo__ValidStudent($iStudent)
    $iStudent = Int($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return -1
    Return $iStudent
EndFunc

; Etats de l'eleve dans l'ordre de pose (data.states de l'original).
Func StudentInfo__CollectStates($iStudent)
    Local $aStates[0][$SINFO_STATE_COLS]
    Local $n = 0
    For $i = 0 To UBound($g_aStudentActiveStates) - 1
        If $g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID] <> $iStudent Then ContinueLoop
        Local $iEtatId = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID])
        ReDim $aStates[$n + 1][$SINFO_STATE_COLS]
        $aStates[$n][$SINFO_STATE_ID] = $iEtatId
        $aStates[$n][$SINFO_STATE_NAME] = State_GetDefinitionName($iEtatId)
        $aStates[$n][$SINFO_STATE_DESC] = Render_ExpandBudgetMarker(State_GetDefinitionDesc($iEtatId))
        $aStates[$n][$SINFO_STATE_CLEANABLE] = State_GetDefinitionType($iEtatId)
        $n += 1
    Next
    Return $aStates
EndFunc

Func StudentInfo__TextWidth($hG, $sText, $hFont)
    Local $aItems, $iW = 0, $iH = 0, $iLineH = 0
    SuperText_Layout($hG, $sText, $COLOR_WHITE, 0, $aItems, $iW, $iH, $iLineH, $hFont)
    Return $iW
EndFunc

Func StudentInfo__DrawText($hG, $sText, $iX, $iY, $hFont, $iColor)
    Local $aItems, $iW = 0, $iH = 0, $iLineH = 0
    SuperText_Layout($hG, $sText, $iColor, 0, $aItems, $iW, $iH, $iLineH, $hFont)
    SuperText_DrawItems($hG, $aItems, $iX, $iY, $iLineH, 0, $hFont)
EndFunc

; Texte de la carte avec son ombre portee (1 px vers le bas) ; $bGlow ajoute le
; liseré noir du GlowFilter(0x0, 0.9, 2, 2) des etats. $iMaxW : 0 = une ligne.
Func StudentInfo__DrawShadowedText($hG, $sMarkup, $iX, $iY, $hFont, $iMaxW, $bGlow)
    Local $aItems, $iW = 0, $iH = 0, $iLineH = 0
    SuperText_Layout($hG, $sMarkup, $COLOR_WHITE, $iMaxW, $aItems, $iW, $iH, $iLineH, $hFont)
    If $bGlow Then
        SuperText_DrawItems($hG, $aItems, $iX - 1, $iY, $iLineH, $SINFO_TIP_SHADOW_COLOR, $hFont)
        SuperText_DrawItems($hG, $aItems, $iX + 1, $iY, $iLineH, $SINFO_TIP_SHADOW_COLOR, $hFont)
        SuperText_DrawItems($hG, $aItems, $iX, $iY - 1, $iLineH, $SINFO_TIP_SHADOW_COLOR, $hFont)
    EndIf
    SuperText_DrawItems($hG, $aItems, $iX, $iY + 1, $iLineH, $SINFO_TIP_SHADOW_COLOR, $hFont)
    SuperText_DrawItems($hG, $aItems, $iX, $iY, $iLineH, 0, $hFont)
EndFunc

Func StudentInfo__DrawBitmapAlpha($hG, $hBmp, $iX, $iY, $iW, $iH, $fAlpha)
    If $fAlpha <= 0.004 Then Return
    If $fAlpha >= 0.999 Then
        _GDIPlus_GraphicsDrawImageRectRect($hG, $hBmp, 0, 0, $iW, $iH, $iX, $iY, $iW, $iH)
        Return
    EndIf
    Local $hAttr = Render_ApplyFadeImageAttributes($fAlpha)
    If $hAttr = 0 Then
        _GDIPlus_GraphicsDrawImageRectRect($hG, $hBmp, 0, 0, $iW, $iH, $iX, $iY, $iW, $iH)
    Else
        _GDIPlus_GraphicsDrawImageRectRect($hG, $hBmp, 0, 0, $iW, $iH, $iX, $iY, $iW, $iH, $hAttr)
    EndIf
EndFunc
