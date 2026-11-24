#include-once

; ============================================================================
; Manette : cibles de selection de chaque ecran (issue #1421)
; ----------------------------------------------------------------------------
; PadTargets_Build dresse, une fois par image en mode manette, la liste des
; elements que la croix peut selectionner a l'ecran courant, dans l'ordre de
; priorite d'Input_HandleMouse (la fenetre modale du dessus d'abord). Chaque
; cible est un rectangle en coordonnees UI (celles de la souris, avant la
; conversion en zone de jeu), une cle stable et un point de clic.
;
; Les rectangles sont relus dans les hit-rects que chaque ecran pose deja a son
; rendu, ou recalcules par les memes fonctions de geometrie que ses tests de
; survol : PadFocus pose le pointeur virtuel sur le point de clic, et le survol,
; les infobulles et les clics existants font le reste sans etre dupliques.
;
; Un ecran sans cible (fenetre a fermer d'un clic n'importe ou, bulle du
; tutoriel, fete, detail d'un eleve) laisse la liste vide : la croix y deplace
; alors le pointeur librement.
; ============================================================================

Global Enum $PAD_TGT_X = 0, $PAD_TGT_Y, $PAD_TGT_W, $PAD_TGT_H, $PAD_TGT_KEY, $PAD_TGT_CLICK_X, $PAD_TGT_CLICK_Y, $PAD_TGT_COLS

; Cibles de l'image : tableau grossi par doublement, $g_iPadTargetCount lignes
; utiles.
Global $g_aPadTargets[64][$PAD_TGT_COLS]
Global $g_iPadTargetCount = 0
; Ecran des cibles : quand il change, la selection repart de la cible par defaut.
Global $g_sPadTargetsScreen = ""
; Cible par defaut : la plus proche du pointeur parmi celles dont la cle commence
; par ce prefixe (la premiere cible sinon).
Global $g_sPadTargetsDefaultPrefix = ""
; Cible du raccourci Carre ("" = aucun).
Global $g_sPadTargetsSecondary = ""

; Points de clic opaques des objets de decor detoures (cle + boite -> "x,y").
Global $g_mPadTargetsHitPoints[]
Global $g_iPadTargetsHitPointCount = 0
Global Const $PAD_TARGETS_HIT_POINT_CACHE_MAX = 256

; --- Construction -------------------------------------------------------------

Func PadTargets_Build()
    $g_iPadTargetCount = 0
    $g_sPadTargetsDefaultPrefix = ""
    $g_sPadTargetsSecondary = ""

    ; Fenetres a fermer d'un clic n'importe ou : aucune cible.
    If Tutorial_IsVisible() Or Celebration_IsActive() Or ValeurTableau_IsOpen() Or KidsDrawing_IsOpen() Or _
            ErrorOverlay_IsOpen() Or MessageOverlay_IsOpen() Or PetUnlockOverlay_IsOpen() Or DebugAttackPicker_IsOpen() Then
        Return
    EndIf
    If ControlsHelp_IsOpen() Then
        PadTargets_SetScreen("controlshelp")
        __PadTargets_AddControlsHelp()
        Return
    EndIf
    If HelpTutoPopup_IsOpen() Then
        PadTargets_SetScreen("helptuto")
        __PadTargets_AddHelpTutoPopup()
        Return
    EndIf
    If BuyPopup_IsOpen() Then
        PadTargets_SetScreen("buy")
        __PadTargets_AddBuyPopup()
        Return
    EndIf
    If GrandesVacances_IsActive() Then
        PadTargets_SetScreen("gv")
        __PadTargets_AddGrandesVacances()
        Return
    EndIf
    If ChezSoi_IsActive() Then
        PadTargets_SetScreen("chezsoi." & $g_iChezSoiTab)
        __PadTargets_AddChezSoi()
        Return
    EndIf
    If RankingScreen_IsActive() Then
        PadTargets_SetScreen("ranking")
        PadTargets_AddRows("ranking.tab.", $g_aRankingTabRects)
        Return
    EndIf
    If ForumScreen_IsActive() Then
        PadTargets_SetScreen("forum." & $g_iForumTab & "." & $g_iForumOpen)
        __PadTargets_AddForum()
        Return
    EndIf
    If SkillChoice_IsActive() Then
        PadTargets_SetScreen("skillchoice." & $g_iSkillChoiceCurrent)
        PadTargets_AddRows("skillchoice.card.", $g_aSkillChoiceCardRects)
        Return
    EndIf
    If MissionEnd_IsActive() Then
        PadTargets_SetScreen("missionend." & $g_iMissionEndPhase)
        __PadTargets_AddMissionEnd()
        Return
    EndIf
    If Mission_ShouldChooseOffer() Then
        PadTargets_SetScreen("missionchoice")
        __PadTargets_AddMissionChoice()
        Return
    EndIf
    ; Detail d'un eleve ouvert : un clic le ferme (Input_HandleMouse).
    If StudentInfo_IsDetailOpen() Then Return
    ; Reponse a une main levee : modale dans la zone de jeu seulement, la colonne
    ; de gauche et les boutons du bas restent accessibles (issue #1478).
    If RaiseHand_IsChoiceOpen() Then
        PadTargets_SetScreen("raisehand")
        $g_sPadTargetsDefaultPrefix = "raisehand.row."
        __PadTargets_AddRaiseHandChoice()
        __PadTargets_AddLeftPanel()
        Return
    EndIf

    __PadTargets_AddGame()
EndFunc

Func PadTargets_SetScreen($sScreen)
    $g_sPadTargetsScreen = $sScreen
EndFunc

Func PadTargets_GetCount()
    Return $g_iPadTargetCount
EndFunc

; Indice de la cible de cle $sKey, -1 si absente.
Func PadTargets_Find($sKey)
    If $sKey = "" Then Return -1
    For $i = 0 To $g_iPadTargetCount - 1
        If $g_aPadTargets[$i][$PAD_TGT_KEY] == $sKey Then Return $i
    Next
    Return -1
EndFunc

; Cible par defaut de l'ecran, la plus proche du point ($fPx, $fPy) parmi celles
; du prefixe par defaut. -1 sans cible.
Func PadTargets_GetDefault($fPx, $fPy)
    If $g_iPadTargetCount = 0 Then Return -1
    Local $iBest = -1, $fBest = 0
    If $g_sPadTargetsDefaultPrefix <> "" Then
        Local $iLen = StringLen($g_sPadTargetsDefaultPrefix)
        For $i = 0 To $g_iPadTargetCount - 1
            If StringLeft($g_aPadTargets[$i][$PAD_TGT_KEY], $iLen) <> $g_sPadTargetsDefaultPrefix Then ContinueLoop
            Local $fDx = $g_aPadTargets[$i][$PAD_TGT_CLICK_X] - $fPx
            Local $fDy = $g_aPadTargets[$i][$PAD_TGT_CLICK_Y] - $fPy
            Local $fDist = ($fDx * $fDx) + ($fDy * $fDy)
            If $iBest < 0 Or $fDist < $fBest Then
                $iBest = $i
                $fBest = $fDist
            EndIf
        Next
    EndIf
    If $iBest < 0 Then $iBest = 0
    Return $iBest
EndFunc

; --- Ajout --------------------------------------------------------------------

; Cible en coordonnees UI. Point de clic = centre de la partie visible, sauf
; point impose. Ignoree si vide ou entierement hors de la fenetre.
Func PadTargets_Add($sKey, $iX, $iY, $iW, $iH, $iClickX = -1, $iClickY = -1)
    $iX = Int($iX)
    $iY = Int($iY)
    $iW = Int($iW)
    $iH = Int($iH)
    If $iW <= 0 Or $iH <= 0 Then Return False
    Local $iScreenW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iScreenH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iL = ($iX > 0 ? $iX : 0)
    Local $iT = ($iY > 0 ? $iY : 0)
    Local $iR = (($iX + $iW) < $iScreenW ? ($iX + $iW) : $iScreenW)
    Local $iB = (($iY + $iH) < $iScreenH ? ($iY + $iH) : $iScreenH)
    If $iR <= $iL Or $iB <= $iT Then Return False
    If $iClickX < 0 Or $iClickY < 0 Then
        $iClickX = Int(($iL + $iR - 1) / 2)
        $iClickY = Int(($iT + $iB - 1) / 2)
    EndIf
    If $g_iPadTargetCount >= UBound($g_aPadTargets) Then
        ReDim $g_aPadTargets[UBound($g_aPadTargets) * 2][$PAD_TGT_COLS]
    EndIf
    Local $n = $g_iPadTargetCount
    $g_aPadTargets[$n][$PAD_TGT_X] = $iX
    $g_aPadTargets[$n][$PAD_TGT_Y] = $iY
    $g_aPadTargets[$n][$PAD_TGT_W] = $iW
    $g_aPadTargets[$n][$PAD_TGT_H] = $iH
    $g_aPadTargets[$n][$PAD_TGT_KEY] = $sKey
    $g_aPadTargets[$n][$PAD_TGT_CLICK_X] = Int($iClickX)
    $g_aPadTargets[$n][$PAD_TGT_CLICK_Y] = Int($iClickY)
    $g_iPadTargetCount += 1
    Return True
EndFunc

; Cible en coordonnees de la zone de jeu (celles d'ENGINE_MOUSE dans la zone),
; rognee a la zone et ramenee en coordonnees UI (zoom de la zone, issue #1338).
Func PadTargets_AddGame($sKey, $iX, $iY, $iW, $iH, $iClickX = -1, $iClickY = -1)
    If Mission_ShouldChooseOffer() Then Return False
    Local $iViewW = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH]
    Local $iViewH = $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT]
    Local $iL = ($iX > 0 ? $iX : 0)
    Local $iT = ($iY > 0 ? $iY : 0)
    Local $iR = (($iX + $iW) < $iViewW ? ($iX + $iW) : $iViewW)
    Local $iB = (($iY + $iH) < $iViewH ? ($iY + $iH) : $iViewH)
    If $iR <= $iL Or $iB <= $iT Then Return False
    Local $iZoom = $g_iOutUiZoom
    Local $iOriginX = $g_tEngine[$ENGINE_GAME_VIEW_X]
    Local $iOriginY = $g_tEngine[$ENGINE_GAME_VIEW_Y]
    Local $iUiClickX = -1, $iUiClickY = -1
    If $iClickX >= 0 And $iClickY >= 0 Then
        ; Milieu du pixel agrandi : la conversion inverse (division entiere par
        ; le zoom) retombe sur ce pixel.
        $iUiClickX = $iOriginX + (Int($iClickX) * $iZoom) + Int($iZoom / 2)
        $iUiClickY = $iOriginY + (Int($iClickY) * $iZoom) + Int($iZoom / 2)
    EndIf
    Return PadTargets_Add($sKey, $iOriginX + ($iL * $iZoom), $iOriginY + ($iT * $iZoom), _
            ($iR - $iL) * $iZoom, ($iB - $iT) * $iZoom, $iUiClickX, $iUiClickY)
EndFunc

; Une cible par ligne d'un tableau de hit-rects UI (colonnes x, y, largeur,
; hauteur), cle = prefixe & indice de ligne. $iOffsetY : decalage vertical.
Func PadTargets_AddRows($sPrefix, ByRef $aRects, $iColX = 0, $iColY = 1, $iColW = 2, $iColH = 3, $iOffsetY = 0)
    If Not IsArray($aRects) Or UBound($aRects, 0) <> 2 Then Return
    For $i = 0 To UBound($aRects) - 1
        PadTargets_Add($sPrefix & $i, $aRects[$i][$iColX], $aRects[$i][$iColY] + $iOffsetY, $aRects[$i][$iColW], $aRects[$i][$iColH])
    Next
EndFunc

; Une cible pour un hit-rect UI a une dimension [x, y, largeur, hauteur].
Func PadTargets_AddRect1D($sKey, ByRef $aRect)
    If Not IsArray($aRect) Or UBound($aRect) < 4 Then Return False
    Return PadTargets_Add($sKey, $aRect[0], $aRect[1], $aRect[2], $aRect[3])
EndFunc

; --- Fenetres en classe -------------------------------------------------------

; Lignes de la popup d'achat (zone de jeu).
Func __PadTargets_AddBuyPopup()
    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[$BUY_POPUP_MAX_ROWS], $iRowH = 0
    If Not BuyPopup_ComputeLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aRowY, $iRowH) Then Return
    For $i = 0 To UBound($aRowY) - 1
        PadTargets_AddGame("buy.row." & $i, $iPanelX, $aRowY[$i], $iPanelW, $iRowH)
    Next
EndFunc

; Boutons Oui / Non de la popup du bouton Aide (zone de jeu, issue #1435).
Func __PadTargets_AddHelpTutoPopup()
    Local $iPanelX, $iPanelY, $iPanelW, $iPanelH, $iTextY, $aYes[4], $aNo[4]
    If Not HelpTutoPopup_ComputeLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, $iTextY, $aYes, $aNo) Then Return
    $g_sPadTargetsDefaultPrefix = "helptuto.no"
    PadTargets_AddGame("helptuto.yes", $aYes[0], $aYes[1], $aYes[2], $aYes[3])
    PadTargets_AddGame("helptuto.no", $aNo[0], $aNo[1], $aNo[2], $aNo[3])
EndFunc

; Boutons de la fenetre des commandes du bouton Aide (zone de jeu, issue #1439).
Func __PadTargets_AddControlsHelp()
    Local $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aReplay[4], $aClose[4]
    If Not ControlsHelp_ComputeLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aReplay, $aClose) Then Return
    $g_sPadTargetsDefaultPrefix = "controlshelp.close"
    PadTargets_AddGame("controlshelp.replay", $aReplay[0], $aReplay[1], $aReplay[2], $aReplay[3])
    PadTargets_AddGame("controlshelp.close", $aClose[0], $aClose[1], $aClose[2], $aClose[3])
EndFunc

; Lignes de la reponse a une main levee (zone de jeu).
Func __PadTargets_AddRaiseHandChoice()
    Local $iPanelX = 0, $iPanelY = 0, $iPanelW = 0, $iPanelH = 0
    Local $aRowY[1], $iRowH = 0
    If Not RaiseHand_ComputeChoiceLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aRowY, $iRowH) Then Return
    For $i = 0 To UBound($g_aRaiseHandChoices) - 1
        If $i >= UBound($aRowY) Then ExitLoop
        PadTargets_AddGame("raisehand.row." & $i, $iPanelX, $aRowY[$i], $iPanelW, $iRowH)
    Next
EndFunc

; --- Ecrans plein ecran -------------------------------------------------------

Func __PadTargets_AddGrandesVacances()
    $g_sPadTargetsDefaultPrefix = "gv.skill."
    PadTargets_AddRows("gv.skill.", $g_aGvSkillRects)
    PadTargets_AddRect1D("gv.box", $g_aGvBoxRect)
    PadTargets_AddRect1D("gv.confirm", $g_aGvConfirmRect)
    PadTargets_AddRect1D("gv.stay", $g_aGvStayRect)
EndFunc

; Chez soi : onglets, encarts Chapeaux / Assistants de la colonne de gauche,
; bouton « Grandes vacances », puis le contenu de l'onglet (competences ou
; objets de la collection et interrupteur des silhouettes).
Func __PadTargets_AddChezSoi()
    PadTargets_AddRows("chezsoi.tab.", $g_aChezSoiTabRects)
    If $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES Then
        $g_sPadTargetsDefaultPrefix = "chezsoi.skill."
        PadTargets_AddRows("chezsoi.skill.", $g_aChezSoiSkillRects)
    Else
        $g_sPadTargetsDefaultPrefix = "chezsoi.item."
        PadTargets_AddRows("chezsoi.item.", $g_aChezSoiCollectionRects)
        PadTargets_AddRows("chezsoi.missing.", $g_aChezSoiMissingToggleRect)
    EndIf
    ; Encarts de la colonne de gauche (coordonnees page, decalees du defilement
    ; comme dans ChezSoi_UpdateIconBlockHover).
    Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
    ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)
    Local $iHatsY, $iAsstY
    ChezSoi_GetIconBlocksY($iBaseY, $iSidebarW, $iHatsY, $iAsstY)
    __PadTargets_AddChezSoiIconBlock("chezsoi.hat.", $iInnerX, $iHatsY, $iSidebarW, $HATS_ICON_COUNT)
    __PadTargets_AddChezSoiIconBlock("chezsoi.assistant.", $iInnerX, $iAsstY, $iSidebarW, $CHEZ_SOI_ASSISTANT_SLOTS)
    If $g_iOutUiSeasonBreakW > 0 Then
        PadTargets_Add("chezsoi.seasonbreak", $g_iOutUiSeasonBreakX, $g_iOutUiSeasonBreakY, $g_iOutUiSeasonBreakW, $g_iOutUiSeasonBreakH)
    EndIf
EndFunc

Func __PadTargets_AddChezSoiIconBlock($sPrefix, $iX, $iY, $iW, $iCount)
    For $i = 0 To $iCount - 1
        Local $iSlotX = 0, $iSlotY = 0
        ChezSoi_GetIconBlockSlotPos($iX, $iY, $iW, $i, $iSlotX, $iSlotY)
        PadTargets_Add($sPrefix & $i, $iSlotX, $iSlotY - $g_iChezSoiScrollY, $CHEZ_SOI_ICON_BLOCK_ICON, $CHEZ_SOI_ICON_BLOCK_ICON)
    Next
EndFunc

; Forums : onglets, puis sujets / astuces de la liste, lien de retour d'un sujet
; ouvert, ou cases du bestiaire (PNJ, eleve et ses selecteurs).
Func __PadTargets_AddForum()
    PadTargets_AddRows("forum.tab.", $g_aForumTabRects)
    If ForumScreen_IsBestiaryTab($g_iForumTab) Then
        If $g_iForumTab = $FORUM_TAB_NPCS Then
            $g_sPadTargetsDefaultPrefix = "forum.npc."
            For $i = 0 To UBound($g_aBestiaryNpcRects) - 1
                __PadTargets_AddBestiaryRect("forum.npc." & $i, $g_aBestiaryNpcRects[$i][0], $g_aBestiaryNpcRects[$i][1], _
                        $g_aBestiaryNpcRects[$i][2], $g_aBestiaryNpcRects[$i][3])
            Next
        Else
            $g_sPadTargetsDefaultPrefix = "forum.stage"
            __PadTargets_AddBestiaryRect("forum.stage", $g_aBestiaryStageRect[0], $g_aBestiaryStageRect[1], _
                    $g_aBestiaryStageRect[2], $g_aBestiaryStageRect[3])
            For $i = 0 To $BEST_SEL_COUNT - 1
                __PadTargets_AddBestiaryRect("forum.sel." & $i & ".prev", $g_aBestiarySelRects[$i][0], $g_aBestiarySelRects[$i][1], _
                        $BEST_SEL_ARROW_W, $BEST_SEL_ARROW_H)
                __PadTargets_AddBestiaryRect("forum.sel." & $i & ".next", $g_aBestiarySelRects[$i][2], $g_aBestiarySelRects[$i][3], _
                        $BEST_SEL_ARROW_W, $BEST_SEL_ARROW_H)
            Next
            __PadTargets_AddBestiaryRect("forum.random", $g_aBestiaryRandomRect[0], $g_aBestiaryRandomRect[1], _
                    $g_aBestiaryRandomRect[2], $g_aBestiaryRandomRect[3])
        EndIf
        Return
    EndIf
    If $g_iForumOpen >= 0 Then
        PadTargets_AddRect1D("forum.back", $g_aForumBackRect)
        Return
    EndIf
    $g_sPadTargetsDefaultPrefix = "forum.row."
    PadTargets_AddRows("forum.row.", $g_aForumRowRects)
EndFunc

; Case du bestiaire : coordonnees de base de la page (avant zoom et defilement),
; inverse de la conversion de ForumScreen_HandleClick.
Func __PadTargets_AddBestiaryRect($sKey, $iX, $iY, $iW, $iH)
    If $iW <= 0 Or $iH <= 0 Then Return False
    Local $iZoom = ZoomedPage_GetZoom()
    Return PadTargets_Add($sKey, ZoomedPage_ToPageX(Int($iX)), ZoomedPage_ToPageY(Int($iY)) - $g_iForumScrollY, _
            Int($iW) * $iZoom, Int($iH) * $iZoom)
EndFunc

; Bilan de fin de mission : bouton Continuer, objets gagnes et assembles, lignes
; de l'encadre de mission.
Func __PadTargets_AddMissionEnd()
    $g_sPadTargetsDefaultPrefix = "missionend.continue"
    PadTargets_AddRows("missionend.bonus.", $g_aMissionEndBonusItemRects)
    PadTargets_AddRows("missionend.crafted.", $g_aMissionEndCraftedRects)
    __PadTargets_AddMissionBoxSlot("missionend.box.", $OUT_UI_MISSION_BOX_SLOT_MISSION_END)
    PadTargets_Add("missionend.continue", $g_iMissionEndContinueX, $g_iMissionEndContinueY, $g_iMissionEndContinueW, $g_iMissionEndContinueH)
EndFunc

; Choix de mission : par carte, eleves (dossiers), difficulte, lignes de
; recompense et d'objectif, barre « Dossiers du psy » et bouton « Choisir ».
Func __PadTargets_AddMissionChoice()
    $g_sPadTargetsDefaultPrefix = "mission.offer."
    PadTargets_AddRows("mission.character.", $g_aOutUiMissionCharacterHoverRects, 3, 4, 5, 6)
    PadTargets_AddRows("mission.difficulty.", $g_aOutUiMissionDifficultyHoverRects)
    PadTargets_AddRows("mission.reward.", $g_aOutUiMissionRewardHoverRects)
    PadTargets_AddRows("mission.objective.", $g_aOutUiMissionObjectiveHoverRects)
    PadTargets_AddRows("mission.psy.", $g_aOutUiMissionPsyHitRects)
    PadTargets_AddRows("mission.offer.", $g_aOutUiMissionOfferHitRects)
EndFunc

; Lignes de recompense et d'objectif d'un encadre de mission.
Func __PadTargets_AddMissionBoxSlot($sPrefix, $iSlot, $iOffsetY = 0)
    PadTargets_Add($sPrefix & "reward", $g_aOutUiMissionBoxRewardRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_X], _
            $g_aOutUiMissionBoxRewardRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_Y] + $iOffsetY, _
            $g_aOutUiMissionBoxRewardRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_W], _
            $g_aOutUiMissionBoxRewardRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_H])
    PadTargets_Add($sPrefix & "objective", $g_aOutUiMissionBoxObjectiveRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_X], _
            $g_aOutUiMissionBoxObjectiveRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_Y] + $iOffsetY, _
            $g_aOutUiMissionBoxObjectiveRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_W], _
            $g_aOutUiMissionBoxObjectiveRects[$iSlot][$OUT_UI_MISSION_LINE_HOVER_H])
EndFunc

; --- Hub : colonne de gauche et scene -----------------------------------------

Func __PadTargets_AddGame()
    Local $bSelecting = ($g_iHudSelectedType <> $HUD_SLOT_NONE)
    PadTargets_SetScreen("game." & $g_tScene[$SCENE_ACTIVE_TYPE] & ($bSelecting ? ".target" : ""))
    __PadTargets_AddLeftPanel()
    If Scene_IsSchool() Then
        __PadTargets_AddClassroom()
        ; Action choisie en attente de cible : la selection saute sur les eleves.
        $g_sPadTargetsDefaultPrefix = ($bSelecting ? "class." : "hud.skill.")
        $g_sPadTargetsSecondary = "hud.add"
    ElseIf Scene_IsHome() Or Scene_IsStaffRoom() Then
        __PadTargets_AddRoom()
        $g_sPadTargetsDefaultPrefix = "hud."
        $g_sPadTargetsSecondary = "room.button"
    EndIf
    If Not Mission_IsCurrentSceneSickLeave() Then __PadTargets_AddHud()
EndFunc

; Colonne de gauche du hub et boutons du bas.
Func __PadTargets_AddLeftPanel()
    If Mission_HasActive() Then
        ; Zones enregistrees colonne au repos (issue #1457).
        Local $iColumnOffsetY = RenderOutGameUi_GetLeftColumnOffsetY()
        __PadTargets_AddMissionBoxSlot("panel.box.", $OUT_UI_MISSION_BOX_SLOT_HUB, $iColumnOffsetY)
        PadTargets_AddRows("panel.bonus.", $g_aOutUiBonusHitRects, 0, 1, 2, 3, $iColumnOffsetY)
        ; Liste de la classe (Triangle : detail de l'eleve), geometrie de
        ; RenderOutGameUi_GetHoveredClassListStudent.
        Local $iRowY = RenderOutGameUi_GetClassListY() + 26 + 20 + $iColumnOffsetY
        Local $iRowW = $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD
        For $i = 0 To RenderOutGameUi_GetDisplayedStudentRows() - 1
            PadTargets_Add("panel.student." & $i, $OUT_UI_LEFT_X, $iRowY + ($i * 21), $iRowW, 18)
        Next
        PadTargets_Add("panel.sendstudent", $g_iOutUiSendStudentX, $g_iOutUiSendStudentY + $iColumnOffsetY, $g_iOutUiSendStudentW, $g_iOutUiSendStudentH)
    EndIf
    If $g_iOutUiSeasonBreakW > 0 Then
        PadTargets_Add("panel.seasonbreak", $g_iOutUiSeasonBreakX, $g_iOutUiSeasonBreakY, $g_iOutUiSeasonBreakW, $g_iOutUiSeasonBreakH)
    EndIf
    PadTargets_AddRect1D("panel.music", $g_aOutUiVolumeMusicHit)
    PadTargets_AddRect1D("panel.sfx", $g_aOutUiVolumeSfxHit)
    PadTargets_AddRect1D("panel.zoom", $g_aWindowZoomHit)
    PadTargets_AddRows("panel.language.", $g_aLanguageSelectorHit)
    PadTargets_AddRect1D("panel.bug", $g_aOutUiReportBugHit)
    PadTargets_AddRect1D("panel.help", $g_aOutUiHelpHit)
    ; Infobulles du cochon et des cases de la timeline (issue #1431).
    PadTargets_AddRect1D("topbar.budget", $g_aOutUiTopBarBudgetRect)
    If Mission_HasActive() Then
        Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
        For $i = 0 To RenderOutGameUi_GetTimelineTotalCells() - 1
            If RenderOutGameUi_GetTimelineCellScreenRect($i, $iX, $iY, $iW, $iH) Then PadTargets_Add("timeline." & $i, $iX, $iY, $iW, $iH)
        Next
        If RenderOutGameUi_GetTimelineLimitScreenRect($iX, $iY, $iW, $iH) Then PadTargets_Add("timeline.limit", $iX, $iY, $iW, $iH)
    EndIf
EndFunc

; Slots du HUD : main d'actions, « Plus de choix », objets et rangee basse.
Func __PadTargets_AddHud()
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    For $i = 0 To Hud_GetSkillSlotCount() - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) < 0 Then ContinueLoop
        Hud_GetSlotRect($HUD_SLOT_SKILL, $i, $iX, $iY, $iW, $iH)
        PadTargets_AddGame("hud.skill." & $i, $iX, $iY, $iW, $iH)
    Next
    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        Hud_GetSlotRect($HUD_SLOT_SKILL_ADD, 0, $iX, $iY, $iW, $iH)
        PadTargets_AddGame("hud.add", $iX, $iY, $iW, $iH)
    EndIf
    For $i = 0 To 2
        Hud_GetSlotRect($HUD_SLOT_ITEM, $i, $iX, $iY, $iW, $iH)
        PadTargets_AddGame("hud.item." & $i, $iX, $iY, $iW, $iH)
    Next
    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Hud_GetSlotAsset($HUD_SLOT_ACTION, $i) < 0 Then ContinueLoop
        Hud_GetSlotRect($HUD_SLOT_ACTION, $i, $iX, $iY, $iW, $iH)
        PadTargets_AddGame("hud.action." & $i, $iX, $iY, $iW, $iH)
    Next
EndFunc

; Classe : eleves (assis ou au coin, geometrie de Scene_GetHoveredStudent),
; places vides d'un changement de place, bulles de main levee, objet au sol et
; bulle d'astuce.
Func __PadTargets_AddClassroom()
    Local $iStudentW = Render_ScaledSize(12) + 1
    Local $iStudentH = Render_ScaledSize(22) + 1
    For $i = 0 To UBound($g_aStudents) - 1
        If Not $g_aStudents[$i][$STUDENT_SEATED] And Not StudentCorner_IsHeldInCorner($i) Then ContinueLoop
        PadTargets_AddGame("class.student." & $i, Render_WorldToScreenX($g_aStudents[$i][$STUDENT_WORLD_X]), _
                Render_WorldToScreenY($g_aStudents[$i][$STUDENT_WORLD_Y]), $iStudentW, $iStudentH)
    Next
    ; Places vides : memes conditions que Render_DrawGridSelection, meme boite
    ; que Scene_IsPointInsideEmptySeatGhost.
    If $g_tScene[$SCENE_SELECTION_MODE] = 1 And (Hud_IsSwapActionSelected() Or Hud_IsSeatActionSelected()) And _
            $g_aAssets[$ASSET_STUDENT_GHOST] <> 0 Then
        Local $iGhostW = Render_ScaledSize(Int(Render_GetAssetWidth($ASSET_STUDENT_GHOST) / 2))
        Local $iGhostH = Render_ScaledSize(Render_GetAssetHeight($ASSET_STUDENT_GHOST))
        For $i = 0 To UBound($g_aTables) - 1
            If Scene_IsTableOccupiedForMovement($i) Then ContinueLoop
            Local $iSx = Render_WorldToScreenX(Scene_GetTableWorldX($i) + 11)
            Local $iSy = Render_WorldToScreenY(Scene_GetTableWorldY($i) - 12)
            PadTargets_AddGame("class.seat." & $i, $iSx + Int((Render_ScaledOffset(12) - $iGhostW) / 2), _
                    $iSy + Render_ScaledOffset(-2), $iGhostW, $iGhostH)
        Next
    EndIf
    If UBound($g_aRaiseHands) > 0 Then
        Local $aBubbles = RaiseHand_BuildHitCandidates()
        For $i = 0 To UBound($aBubbles) - 1
            PadTargets_AddGame("class.hand." & $aBubbles[$i][$HT_COL_ID], $aBubbles[$i][$HT_COL_L], $aBubbles[$i][$HT_COL_T], _
                    $aBubbles[$i][$HT_COL_R] - $aBubbles[$i][$HT_COL_L] + 1, $aBubbles[$i][$HT_COL_B] - $aBubbles[$i][$HT_COL_T] + 1)
        Next
    EndIf
    If ClassroomObject_CanBePickedUp() Then
        Local $iObjX = Render_WorldToScreenX($g_iClassObjectWorldX)
        Local $iObjY = Render_WorldToScreenY($g_iClassObjectWorldY)
        Local $iObjW = Render_ScaledSize($CLASS_OBJECT_FRAME_WIDTH)
        Local $iObjH = Render_ScaledSize($CLASS_OBJECT_FRAME_HEIGHT)
        Local $iPx = 0, $iPy = 0
        If __PadTargets_FindOpaquePoint("class.object", "ClassroomObject_IsPointOnObject", $iObjX, $iObjY, $iObjW, $iObjH, $iPx, $iPy) Then
            PadTargets_AddGame("class.object", $iObjX, $iObjY, $iObjW, $iObjH, $iPx, $iPy)
        EndIf
    EndIf
    If $g_iGameTipVisible <> $GAME_TIP_NONE Then
        PadTargets_AddGame("class.tip", $g_aGameTipRect[0], $g_aGameTipRect[1], $g_aGameTipRect[2], $g_aGameTipRect[3])
    EndIf
EndFunc

; Chambre et salle des profs : objets interactifs (listes de candidats du module
; HitTest, point de clic sur un pixel opaque de l'objet du dessus), bouton du
; chrono (aller en classe / se lever), cadres « valeur », menu de
; personnalisation et son nuancier.
Func __PadTargets_AddRoom()
    Local $aCand
    Local $sPrefix
    If Scene_IsHome() Then
        $aCand = Scene_BuildHomeHitCandidates()
        $sPrefix = "room.home."
    Else
        $aCand = Scene_BuildStaffRoomHitCandidates()
        $sPrefix = "room.staff."
    EndIf
    For $i = 0 To UBound($aCand) - 1
        Local $iL = $aCand[$i][$HT_COL_L], $iT = $aCand[$i][$HT_COL_T]
        Local $iR = $aCand[$i][$HT_COL_R], $iB = $aCand[$i][$HT_COL_B]
        If $iR <= $iL Or $iB <= $iT Then ContinueLoop
        Local $sKey = $sPrefix & $i & "." & $aCand[$i][$HT_COL_ID]
        Local $iPx = 0, $iPy = 0
        If Not __PadTargets_FindCandidatePoint($sKey, $aCand, $i, $iPx, $iPy) Then ContinueLoop
        PadTargets_AddGame($sKey, $iL, $iT, $iR - $iL + 1, $iB - $iT + 1, $iPx, $iPy)
    Next

    If Not Render_IsRoomChronoHidden() And Not ActionLock_IsOn() Then
        PadTargets_AddGame("room.button", Render_ScaledOffset(2), Render_ScaledOffset(2), _
                Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_ORANGE_BUTTON)), _
                Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_ORANGE_BUTTON)))
    EndIf

    If Not Scene_IsHome() Then Return

    ; Cadres « valeur » du mur (geometrie de Scene_GetHomeValeurIdAt).
    Local $bPileGone = Not HomePaperPile_IsPresent()
    Local $iFrameW = Render_ScaledSize(Render_GetAssetWidth($ASSET_HOME_VALEUR))
    Local $iFrameH = Render_ScaledSize(Render_GetAssetHeight($ASSET_HOME_VALEUR))
    For $i = 0 To $HOME_VALEUR_SLOT_COUNT - 1
        If Not HomeValeurRules_IsSlotShown($i, $bPileGone) Then ContinueLoop
        PadTargets_AddGame("room.valeur." & $i, Render_WorldToScreenX($HOME_RENDER_X + $HOME_VALEUR_SLOT_X[$i]), _
                Render_WorldToScreenY($HOME_RENDER_Y + $HOME_VALEUR_SLOT_Y[$i]), $iFrameW, $iFrameH)
    Next

    ; Nuancier ouvert (HomeDecoColorPicker_CellAt).
    If HomeDecoColorPicker_IsOpen() Then
        Local $iOx = 0, $iOy = 0
        HomeDecoColorPicker_GetOrigin($iOx, $iOy)
        For $i = 0 To HomeDecoColorPicker_CellCount() - 1
            PadTargets_AddGame("room.color." & $i, $iOx + (Mod($i, $HCR_PALETTE_HUES) * $HOMEDECO_PICKER_CELL_W), _
                    $iOy + (Int($i / $HCR_PALETTE_HUES) * $HOMEDECO_PICKER_CELL_H), $HOMEDECO_PICKER_CELL_W, $HOMEDECO_PICKER_CELL_H)
        Next
    EndIf

    ; Menu de personnalisation (HomeDecoMenu_HandleClick) : l'en-tete deborde
    ; sur la bande de gauche.
    If Not HomeDecoMenu_IsLocked() Then
        Local $aRows = HomeDecoMenu_GetVisibleRows($g_bHomeDecoMenuOpen)
        For $iPos = 0 To UBound($aRows) - 1
            Local $iRow = $aRows[$iPos]
            Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
            HomeDecoMenu_GetRowRect($iPos, $iRow, $iX, $iY, $iW, $iH)
            If $g_aHomeDecoMenuRowKind[$iRow] = $HOMEDECO_ROW_HEADER Then
                $iX -= $HOMEDECO_MENU_BAND_W
                $iW += $HOMEDECO_MENU_BAND_W
            EndIf
            PadTargets_AddGame("room.deco." & $iRow, $iX, $iY, $iW, $iH)
        Next
    EndIf
EndFunc

; --- Points de clic opaques ---------------------------------------------------

; Points essayes dans une boite, du centre vers les bords (grille 5 x 5) : le
; centre d'un objet detoure peut tomber sur un pixel transparent.
Global Const $PAD_TARGETS_PROBE_STEPS = 5

; Point de la boite ($iX, $iY, $iW, $iH) ou le test $sTester($x, $y) repond
; True. Le resultat est garde par cle et boite : la recherche lit des pixels.
Func __PadTargets_FindOpaquePoint($sKey, $sTester, $iX, $iY, $iW, $iH, ByRef $iPx, ByRef $iPy)
    Local $sCacheKey = $sKey & "|" & $iX & "," & $iY & "," & $iW & "," & $iH
    If __PadTargets_GetCachedPoint($sCacheKey, $iPx, $iPy) Then Return ($iPx >= 0)
    Local $aOrder = __PadTargets_ProbeOrder()
    $iPx = -1
    $iPy = -1
    For $k = 0 To UBound($aOrder) - 1
        Local $iCx = $iX + Int((($aOrder[$k][0] + 0.5) * $iW) / $PAD_TARGETS_PROBE_STEPS)
        Local $iCy = $iY + Int((($aOrder[$k][1] + 0.5) * $iH) / $PAD_TARGETS_PROBE_STEPS)
        If Call($sTester, $iCx, $iCy) Then
            $iPx = $iCx
            $iPy = $iCy
            ExitLoop
        EndIf
    Next
    __PadTargets_SetCachedPoint($sCacheKey, $iPx, $iPy)
    Return ($iPx >= 0)
EndFunc

; Point de la boite du candidat $i ou il est l'objet du dessus
; (HitTest_ResolveTopmost) : le clic tombe sur lui et pas sur un voisin qui le
; recouvre.
Func __PadTargets_FindCandidatePoint($sKey, ByRef $aCand, $i, ByRef $iPx, ByRef $iPy)
    Local $iL = $aCand[$i][$HT_COL_L], $iT = $aCand[$i][$HT_COL_T]
    Local $iW = $aCand[$i][$HT_COL_R] - $iL + 1, $iH = $aCand[$i][$HT_COL_B] - $iT + 1
    Local $sCacheKey = $sKey & "|" & $iL & "," & $iT & "," & $iW & "," & $iH
    If __PadTargets_GetCachedPoint($sCacheKey, $iPx, $iPy) Then Return ($iPx >= 0)
    Local $aOrder = __PadTargets_ProbeOrder()
    $iPx = -1
    $iPy = -1
    For $k = 0 To UBound($aOrder) - 1
        Local $iCx = $iL + Int((($aOrder[$k][0] + 0.5) * $iW) / $PAD_TARGETS_PROBE_STEPS)
        Local $iCy = $iT + Int((($aOrder[$k][1] + 0.5) * $iH) / $PAD_TARGETS_PROBE_STEPS)
        If HitTest_ResolveTopmost($aCand, $iCx, $iCy) = $i Then
            $iPx = $iCx
            $iPy = $iCy
            ExitLoop
        EndIf
    Next
    __PadTargets_SetCachedPoint($sCacheKey, $iPx, $iPy)
    Return ($iPx >= 0)
EndFunc

; Cases de la grille triees par distance au centre (calcul unique).
Func __PadTargets_ProbeOrder()
    Static $aOrder = 0
    If IsArray($aOrder) Then Return $aOrder
    Local $iN = $PAD_TARGETS_PROBE_STEPS * $PAD_TARGETS_PROBE_STEPS
    Local $aTmp[$iN][3]
    Local $fMid = ($PAD_TARGETS_PROBE_STEPS - 1) / 2
    For $i = 0 To $iN - 1
        $aTmp[$i][0] = Mod($i, $PAD_TARGETS_PROBE_STEPS)
        $aTmp[$i][1] = Int($i / $PAD_TARGETS_PROBE_STEPS)
        $aTmp[$i][2] = (($aTmp[$i][0] - $fMid) ^ 2) + (($aTmp[$i][1] - $fMid) ^ 2)
    Next
    ; Tri par insertion sur la distance (25 cases).
    For $i = 1 To $iN - 1
        Local $a0 = $aTmp[$i][0], $a1 = $aTmp[$i][1], $a2 = $aTmp[$i][2]
        Local $j = $i - 1
        While $j >= 0
            If $aTmp[$j][2] <= $a2 Then ExitLoop
            $aTmp[$j + 1][0] = $aTmp[$j][0]
            $aTmp[$j + 1][1] = $aTmp[$j][1]
            $aTmp[$j + 1][2] = $aTmp[$j][2]
            $j -= 1
        WEnd
        $aTmp[$j + 1][0] = $a0
        $aTmp[$j + 1][1] = $a1
        $aTmp[$j + 1][2] = $a2
    Next
    $aOrder = $aTmp
    Return $aOrder
EndFunc

Func __PadTargets_GetCachedPoint($sCacheKey, ByRef $iPx, ByRef $iPy)
    If Not MapExists($g_mPadTargetsHitPoints, $sCacheKey) Then Return False
    Local $aXY = StringSplit($g_mPadTargetsHitPoints[$sCacheKey], ",", 2)
    $iPx = Int($aXY[0])
    $iPy = Int($aXY[1])
    Return True
EndFunc

Func __PadTargets_SetCachedPoint($sCacheKey, $iPx, $iPy)
    If $g_iPadTargetsHitPointCount >= $PAD_TARGETS_HIT_POINT_CACHE_MAX Then
        Local $mEmpty[]
        $g_mPadTargetsHitPoints = $mEmpty
        $g_iPadTargetsHitPointCount = 0
    EndIf
    $g_mPadTargetsHitPoints[$sCacheKey] = $iPx & "," & $iPy
    $g_iPadTargetsHitPointCount += 1
EndFunc
