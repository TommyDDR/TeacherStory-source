Func Render_GetHudGlowRingCount($bSelected)
    If $bSelected Then
        Return 5
    EndIf
    Return 3
EndFunc

Func Render_GetHudGlowKernel($bSelected)
    If $bSelected Then
        If UBound($g_aHudGlowKernelStrong, 1) = 0 Then
            $g_aHudGlowKernelStrong = Render_BuildGlowKernelOffsets(Render_GetHudGlowRingCount(True), 0xFFEF7C, True)
        EndIf
        Return $g_aHudGlowKernelStrong
    EndIf

    If UBound($g_aHudGlowKernelSoft, 1) = 0 Then
        $g_aHudGlowKernelSoft = Render_BuildGlowKernelOffsets(Render_GetHudGlowRingCount(False), 0xFFEF7C, False)
    EndIf
    Return $g_aHudGlowKernelSoft
EndFunc

Func Render_GetHudOrangeButtonGlowAsset()
    If $g_hHudOrangeButtonGlowBitmap = 0 Then
        $g_hHudOrangeButtonGlowBitmap = Render_CreateHudOrangeButtonGlowBitmap()
    EndIf
    Return $g_hHudOrangeButtonGlowBitmap
EndFunc

Func Render_DrawHud()
    Local $iHudY = $g_tEngine[$ENGINE_HUD_TOP]
    Render_EnsureHudCache()
    If $g_hHudBitmap <> 0 Then
        ; Des grains coulent dans le sablier (issue #1137) : ils passent derriere le
        ; verre, le rectangle du sablier est recompose ; sinon le cache d'un bloc.
        If Not Render_DrawHudWithSand($iHudY) Then
            _GDIPlus_GraphicsDrawImage($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hHudBitmap, 0, $iHudY)
        EndIf
    EndIf
    ; Glow de survol : dessine par-dessus le HUD cache, hors cache (pour ne pas le
    ; reconstruire a chaque mouvement de souris sur le HUD).
    Render_DrawHudHoverGlowOverlay($iHudY)
    SkillsUi_DrawHudDetailsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
    Render_DrawHudItemDetailsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
    Render_DrawHudAssistantDetailsToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
    SkillsUi_DrawRestRoomWorldHoverPopupToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    ValeurTableau_DrawHoverNamePopup($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawStaffRoomCoffeeHoverPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawStaffRoomDecorHoverPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawStaffRoomEinsteinHoverPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawStaffRoomPeggyHoverPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawStaffRoomEddyHoverPopup($g_tEngine[$ENGINE_LOGICAL_GFX])
    Render_DrawHudStatTooltips($g_tEngine[$ENGINE_LOGICAL_GFX], $iHudY)
    Render_DrawSkillRouletteOverlay($iHudY)
    Render_DrawSkillRouletteSlotOverlay($iHudY)
    Render_DrawTargetingSkillTitleToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
EndFunc

Global Const $TARGETING_TITLE_OUTLINE = 1
; Decalage et zone basse de l'original, en px source (pendingCursor : souris
; +12/+5, masque sous HEI-60 ; Manager.hx l. 8660).
Global Const $TARGETING_TITLE_CURSOR_OFFSET_X = 12
Global Const $TARGETING_TITLE_CURSOR_OFFSET_Y = 5
Global Const $TARGETING_TITLE_HIDE_BOTTOM = 60
; L'eponge attend sa cible sous le nom de l'action « Objets » (TAction.UseObject).
Global Const $TARGETING_TITLE_ITEM_SKILL_ID = 6

; Titre de l'action en attente de cible (pendingCursor de l'original, US #437,
; issue #1201) : suit le curseur, police "small", texte 0xFFE864, bordure 1px
; noire, masque quand le curseur descend sur la barre d'actions. Dessine dans
; l'espace du bitmap "game view" (cf. RenderOutGameUi_DrawGameView).
; Uniquement a l'ecole (pas de ciblage ailleurs). Le texte borde ne depend que
; du skill : on le garde en cache (bitmap) et on se contente de le re-blitter
; chaque frame a la position du curseur.
Func Render_DrawTargetingSkillTitleToGraphics($hGraphics)
    ; Slot debug (US #1016) : l'attaque en attente n'est pas un skill, son titre
    ; ne peut pas passer par le cache indexe par id de skill. Le bitmap de texte
    ; borde est deja mis en cache par Render_GetOutlinedTextBitmap, un appel
    ; direct par frame ne recalcule donc rien.
    If DebugAttackPicker_IsAwaitingStudent() Then
        Render_DrawDebugAttackTargetingTitle($hGraphics)
        Return
    EndIf

    ; Toute action selectionnee attend sa cible (eleve, paire, place, rang,
    ; colonne) : les actions sans cible partent au clic sans selection.
    Local $iSkillId = Hud_GetSelectedSlotSkillId()
    If $iSkillId < 0 And Scene_IsSchool() And Hud_IsSpongeSelected() Then
        $iSkillId = $TARGETING_TITLE_ITEM_SKILL_ID
    EndIf
    If $iSkillId < 0 Then
        Return
    EndIf

    Local $iX = 0, $iY = 0
    If Not Render_GetTargetingTitleCursorPoint($iX, $iY) Then
        Return
    EndIf

    If Not Render_EnsureTargetingTitleCache($hGraphics, $iSkillId) Then
        Return
    EndIf

    ; -OUTLINE pour reproduire le placement de Render_DrawSmallOutlinedTextOnGraphics
    ; (le bitmap inclut la bordure et se dessine decale de l'epaisseur de bordure).
    Local $iDrawX = $iX - $TARGETING_TITLE_OUTLINE
    Local $iDrawY = $iY - $TARGETING_TITLE_OUTLINE
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_hTargetingTitleCacheBitmap, _
            0, 0, $g_iTargetingTitleCacheW, $g_iTargetingTitleCacheH, _
            $iDrawX, $iDrawY, $g_iTargetingTitleCacheW, $g_iTargetingTitleCacheH)
EndFunc

; Point de dessin du titre de ciblage : la position du curseur, decalee comme
; dans l'original. False quand le curseur est dans la bande basse de la vue (la
; barre d'actions) : le titre y est masque.
; En vue de jeu, ENGINE_MOUSE_X/Y est deja local au bitmap "game view". Hors vue
; de jeu, c'est une coordonnee client (UI plein ecran) : on la ramene dans le
; repere du bitmap en retranchant l'origine de la vue.
Func Render_GetTargetingTitleCursorPoint(ByRef $iX, ByRef $iY)
    $iX = $g_tEngine[$ENGINE_MOUSE_X]
    $iY = $g_tEngine[$ENGINE_MOUSE_Y]
    If Not $g_bMouseInGameView Then
        ; Vue affichee grossie du zoom de la zone de jeu (issue #1338).
        $iX = Floor(($iX - $g_tEngine[$ENGINE_GAME_VIEW_X]) / $g_iOutUiZoom)
        $iY = Floor(($iY - $g_tEngine[$ENGINE_GAME_VIEW_Y]) / $g_iOutUiZoom)
    EndIf
    If $iY > $GAME_VIEW_HEIGHT - Render_HudScaled($TARGETING_TITLE_HIDE_BOTTOM) Then
        Return False
    EndIf
    $iX += Render_HudScaled($TARGETING_TITLE_CURSOR_OFFSET_X)
    $iY += Render_HudScaled($TARGETING_TITLE_CURSOR_OFFSET_Y)
    Return True
EndFunc

; Titre de l'attaque choisie dans le selecteur debug (US #1016), meme place et
; meme allure que celui d'un skill en attente de cible.
Func Render_DrawDebugAttackTargetingTitle($hGraphics)
    Local $sTitle = DebugAttackPicker_GetPendingAttackName()
    If $sTitle = "" Then
        Return
    EndIf

    Local $iX = 0, $iY = 0
    If Not Render_GetTargetingTitleCursorPoint($iX, $iY) Then
        Return
    EndIf
    Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $sTitle, $iX, $iY, $FONT_SMALL, _
            $COLOR_TARGETING_TITLE, $COLOR_BLACK, 1.0, $TARGETING_TITLE_OUTLINE)
EndFunc

; Construit (ou reutilise) le bitmap en cache du titre borde pour ce skill.
; Renvoie False si le titre est vide ou le rendu a echoue.
Func Render_EnsureTargetingTitleCache($hGraphics, $iSkillId)
    If $iSkillId = $g_iTargetingTitleCacheSkillId And $g_hTargetingTitleCacheBitmap <> 0 Then
        Return True
    EndIf

    Render_DisposeTargetingTitleCache()

    Local $sTitle = String(Skills_GetCacheValueById($iSkillId, $SKILL_DEF_NAME, ""))
    If $sTitle = "" Then
        Return False
    EndIf

    $g_hTargetingTitleCacheBitmap = Render_CreateSmallOutlinedTextBitmap($hGraphics, $sTitle, _
            $FONT_SMALL, $COLOR_TARGETING_TITLE, $COLOR_BLACK, $TARGETING_TITLE_OUTLINE, _
            $g_iTargetingTitleCacheW, $g_iTargetingTitleCacheH)
    If $g_hTargetingTitleCacheBitmap = 0 Then
        Return False
    EndIf

    $g_iTargetingTitleCacheSkillId = $iSkillId
    Return True
EndFunc

Func Render_DisposeTargetingTitleCache()
    If $g_hTargetingTitleCacheBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hTargetingTitleCacheBitmap)
        $g_hTargetingTitleCacheBitmap = 0
    EndIf
    $g_iTargetingTitleCacheSkillId = -1
    $g_iTargetingTitleCacheW = 0
    $g_iTargetingTitleCacheH = 0
EndFunc

; Redessine le slot survole COMPLET (glow puis icone) par-dessus le HUD cache, pour
; que le glow reste DERRIERE l'icone (le cache, lui, ne contient pas ce glow). Le
; slot selectionne a deja son glow dans le cache : on ne le retraite pas ici.
Func Render_DrawHudHoverGlowOverlay($iHudY)
    If $g_iHudHoverType = $HUD_SLOT_NONE Or $g_iHudHoverIndex < 0 Then
        Return
    EndIf
    If $g_iHudHoverType = $g_iHudSelectedType And $g_iHudHoverIndex = $g_iHudSelectedIndex Then
        Return
    EndIf

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iBottomRowX = Hud_GetBottomRowX()
    Local $iBottomRowY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5

    Switch $g_iHudHoverType
        Case $HUD_SLOT_SKILL
            Render_DrawHudSkillSlotToGraphics($hGfx, $iHudY, $g_iHudHoverIndex, Hud_GetSkillDrawOrder($g_iHudHoverIndex), 0)

        Case $HUD_SLOT_ITEM
            Local $iIconAsset = Hud_GetSlotAsset($HUD_SLOT_ITEM, $g_iHudHoverIndex)
            If $iIconAsset >= 0 Then
                Render_DrawHudBottomItemToGraphics($hGfx, $iHudY, $iBottomRowX + ($g_iHudHoverIndex * ($iSlotSize + $iSlotGap)), $iBottomRowY, $iIconAsset, Scene_GetProfItemCount($g_iHudHoverIndex), 0)
            EndIf

        Case $HUD_SLOT_ACTION
            Local $iIconAsset = Hud_GetSlotAsset($HUD_SLOT_ACTION, $g_iHudHoverIndex)
            If $iIconAsset >= 0 Then
                Render_DrawHudBottomActionToGraphics($hGfx, $iHudY, $iBottomRowX + (($g_iHudHoverIndex + 3) * ($iSlotSize + $iSlotGap)), $iBottomRowY, $iIconAsset, 0)
            EndIf

        Case $HUD_SLOT_SKILL_ADD
            Render_DrawHudSlotGlowToGraphics($hGfx, $HUD_SLOT_SKILL_ADD, 0, $iHudY)
            Local $iAddX = 0, $iAddY = 0, $iAddW = 0, $iAddH = 0
            Hud_GetSlotRect($HUD_SLOT_SKILL_ADD, 0, $iAddX, $iAddY, $iAddW, $iAddH)
            $iAddY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)
            If Hud_ShouldDrawInteractiveSlotGrayscale($HUD_SLOT_SKILL_ADD, 0) Then
                Local $hGray = Render_GetHudGrayscaleAsset($ASSET_SKILL_ADD)
                If $hGray <> 0 Then
                    _GDIPlus_GraphicsDrawImageRect($hGfx, $hGray, $iAddX, $iAddY, $iAddW, $iAddH)
                EndIf
            ElseIf $g_aAssets[$ASSET_SKILL_ADD] <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$ASSET_SKILL_ADD], $iAddX, $iAddY, $iAddW, $iAddH)
            EndIf
    EndSwitch
EndFunc

Func Render_EnsureHudCache()
    If $g_hHudGraphics = 0 Or $g_hHudBitmap = 0 Then
        Render_CreateHudCache()
        $g_iHudAnimHp100 = -999
        $g_iHudAnimRemoveHp100 = -999
        $g_iHudAnimTurn100 = -999
    EndIf
    If $g_hHudGraphics = 0 Or $g_hHudBitmap = 0 Then
        Return
    EndIf

    ; Garde 1 — scalaires non-animés O(1) : évite la construction de la clé (JoinIntList × 3+)
    Local $iItemPack = Int($g_tScene[$SCENE_PROF_DRINK_COUNT]) * 1000 + Int($g_tScene[$SCENE_PROF_SPONGE_COUNT]) * 100 + Int($g_tScene[$SCENE_PROF_PILL_COUNT]) * 10
    ; NB : le survol (hover) ne fait PAS partie de la garde ni de la cle — son glow
    ; est dessine en overlay (Render_DrawHudHoverGlowOverlay), donc bouger la souris
    ; sur le HUD ne reconstruit plus le bitmap cache.
    ; $g_iTeacherSpecialAnim ne suffit pas a lui seul a detecter un changement du
    ; verrouillage HUD : Hud_AreInteractionsLocked() depend aussi de
    ; TeacherCutscene_IsActive() (cinematiques generiques comme l'appel
    ; telephonique d'invocation d'un assistant, issue #547), de la phase d'action,
    ; de la roulette de competences, etc. Sans ce suivi, une cinematique qui ne
    ; touche jamais $g_iTeacherSpecialAnim peut se terminer sans qu'aucun scalaire
    ; de la garde ne change : le cache reste alors fige sur son rendu grise
    ; (issue #620).
    Local $iInteractionsLocked = Int(Hud_AreInteractionsLocked())
    If $g_iHudScalarHP = Int($g_tScene[$SCENE_PROF_HP]) And _
            $g_iHudScalarTurnElapsed = Int($g_tScene[$SCENE_TURN_ELAPSED]) And _
            $g_iHudScalarHandSize = Int(Skills_GetCurrentHandSize()) And _
            $g_iHudScalarSkillTempBonus = $g_iProfSkillTempBonus And _
            $g_iHudScalarSelectedType = $g_iHudSelectedType And _
            $g_iHudScalarSelectedIndex = $g_iHudSelectedIndex And _
            $g_iHudScalarTeacherAnim = $g_iTeacherSpecialAnim And _
            $g_iHudScalarItemPack = $iItemPack And _
            $g_iHudScalarInteractionsLocked = $iInteractionsLocked Then
        ; Garde 2 — valeurs interpolées animées : rebuild léger sans reconstruire la clé
        Local $iHp100 = Int($g_fHudDisplayedHp * 100)
        Local $iRemoveHp100 = Int($g_fHudRemoveHp * 100)
        Local $iTurn100 = Int($g_fHudDisplayedTurnElapsed * 100)
        If $g_iHudAnimHp100 = $iHp100 And $g_iHudAnimRemoveHp100 = $iRemoveHp100 And $g_iHudAnimTurn100 = $iTurn100 Then
            Return
        EndIf
        $g_iHudAnimHp100 = $iHp100
        $g_iHudAnimRemoveHp100 = $iRemoveHp100
        $g_iHudAnimTurn100 = $iTurn100
        Render_RebuildHudCache($g_sHudCacheKey)
        Return
    EndIf

    ; Scalaire non-animé changé — construction complète de la clé
    Local $sHudKey = Render_BuildHudCacheKey()
    $g_iHudScalarHP = Int($g_tScene[$SCENE_PROF_HP])
    $g_iHudScalarTurnElapsed = Int($g_tScene[$SCENE_TURN_ELAPSED])
    $g_iHudScalarHandSize = Int(Skills_GetCurrentHandSize())
    $g_iHudScalarSkillTempBonus = $g_iProfSkillTempBonus
    $g_iHudScalarSelectedType = $g_iHudSelectedType
    $g_iHudScalarSelectedIndex = $g_iHudSelectedIndex
    $g_iHudScalarTeacherAnim = $g_iTeacherSpecialAnim
    $g_iHudScalarItemPack = $iItemPack
    $g_iHudScalarInteractionsLocked = $iInteractionsLocked
    $g_iHudAnimHp100 = Int($g_fHudDisplayedHp * 100)
    $g_iHudAnimRemoveHp100 = Int($g_fHudRemoveHp * 100)
    $g_iHudAnimTurn100 = Int($g_fHudDisplayedTurnElapsed * 100)
    If $sHudKey = $g_sHudCacheKey Then
        Return
    EndIf
    Render_RebuildHudCache($sHudKey)
EndFunc

Func Render_InvalidateHudCache()
    ; Casse la garde scalaire ET la clé : force la reconstruction au prochain Render_DrawHud()
    $g_iHudScalarHP = -999
    $g_sHudCacheKey = ""
EndFunc

Func Render_BuildHudCacheKey()
    Local $sKey = ""
    $sKey &= Int($g_tScene[$SCENE_PROF_HP]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_HP_MAX]) & "|"
    $sKey &= Int($g_tScene[$SCENE_TURN_ELAPSED]) & "|"
    $sKey &= Int($g_tScene[$SCENE_TURN_MAX]) & "|"
    $sKey &= Int(Skills_GetBaseHandSize()) & ":" & Int($g_iProfSkillTempBonus) & ":" & Int(Skills_GetCurrentHandSize()) & "|"
    $sKey &= Skills_GetHudCacheKey() & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_DRINK_COUNT]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_SPONGE_COUNT]) & "|"
    $sKey &= Int($g_tScene[$SCENE_PROF_PILL_COUNT]) & "|"
    ; Compteur du bouton « Ouvrir un cadeau » (issue #1271).
    $sKey &= Int(XmasGift_GetStock()) & "|"
    $sKey &= Save_JoinIntList($g_aProfItemUsedThisTurn) & "|"
    ; Le survol n'entre pas dans la cle : son glow est un overlay (cf. Render_DrawHud).
    $sKey &= $g_iHudSelectedType & ":" & $g_iHudSelectedIndex & "|"
    $sKey &= Int(Hud_AreInteractionsLocked()) & "|"
    $sKey &= $g_iTeacherSpecialAnim
    Return $sKey
EndFunc

Func Render_RebuildHudCache($sHudKey)
    ; Pendant le rebuild, on n'imprime pas le glow de survol (overlay par frame).
    $g_bHudRenderingToCache = True
    _GDIPlus_GraphicsClear($g_hHudGraphics, 0x00000000)
    Render_DrawAssetScreenToGraphics($g_hHudGraphics, $ASSET_HUD, 0, 0, $HUD_LOGICAL_SCALE)
    Render_DrawHudLifeToGraphics($g_hHudGraphics, 0)
    Render_DrawHudTimeToGraphics($g_hHudGraphics, 0)
    Render_DrawHudIconsToGraphics($g_hHudGraphics, 0)
    ; Sable du sablier (issue #1137) : le rectangle du sablier tel qu'il est SOUS le
    ; verre, pour y faire couler les grains derriere hudOver.png.
    Render_CaptureHudSandUnder()
    Render_DrawAssetScreenToGraphics($g_hHudGraphics, $ASSET_HUD_OVER, 0, 0, $HUD_LOGICAL_SCALE)
    Render_DrawHudCountersToGraphics($g_hHudGraphics, 0)
    Render_DrawHudDebugSkillsToGraphics($g_hHudGraphics, 0)
    Render_BuildHudSandOver()
    $g_bHudRenderingToCache = False
    $g_sHudCacheKey = $sHudKey
EndFunc

Func Render_DrawHudDebugSkillsToGraphics($hGraphics, $iHudY)
    Local $sLabel = Skills_DebugGetRandomHandPageLabel()
    If $sLabel = "" Then
        Return
    EndIf

    Render_DrawSmallTextOnGraphics($hGraphics, $sLabel, Render_HudScaled(108), $iHudY + Render_HudScaled(20), 1, 0xFFFFD55A, Render_HudScaled(130), Render_HudScaled(12))
EndFunc

; Trainee de perte (issue #948) : hudLifeRemove est pose DERRIERE hudLife, a la
; hauteur figee d'avant degats, et n'existe visuellement que tant qu'il est
; strictement au-dessus du liquide. Les deux jauges partagent exactement la meme
; geometrie (assets 46x46 identiques), d'ou le helper commun.
;
; Trainee de gain (issue #950) : meme principe, encore plus en arriere, mais SANS
; etat dedie. Le fantome de gain vaut exactement la cible -- les PV reels -- et le
; liquide monte vers elle : il suffit donc de le tracer tant que la cible est
; au-dessus de la valeur animee. Pas de $g_fHudAddHp, pas de machine a etats
; comme HudLifeLossFx, parce qu'ici le fantome ne survit pas a la fin de la
; montee de hudLife : les deux hauteurs coincident et il disparait de lui-meme.
; Corollaire : les remises a plat (chargement de partie, grandes vacances) sont
; gratuites, Hud_SyncDisplayedResources collant deja la valeur animee sur le reel.
Func Render_DrawHudLifeToGraphics($hGraphics, $iHudY)
    If $g_tScene[$SCENE_PROF_HP] > $g_fHudDisplayedHp Then
        Render_DrawHudLifePartToGraphics($hGraphics, $iHudY, $ASSET_HUD_LIFE_ADD, $g_tScene[$SCENE_PROF_HP])
    EndIf
    If $g_fHudRemoveHp > $g_fHudDisplayedHp Then
        Render_DrawHudLifePartToGraphics($hGraphics, $iHudY, $ASSET_HUD_LIFE_REMOVE, $g_fHudRemoveHp)
    EndIf
    Render_DrawHudLifePartToGraphics($hGraphics, $iHudY, $ASSET_HUD_LIFE, $g_fHudDisplayedHp)
EndFunc

Func Render_DrawHudLifePartToGraphics($hGraphics, $iHudY, $iAsset, $fHp)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iHpMax = $g_tScene[$SCENE_PROF_HP_MAX]
    If $iHpMax <= 0 Then
        Return
    EndIf

    Local $fDisplayedHp = $fHp
    If $fDisplayedHp < 0 Then
        $fDisplayedHp = 0
    ElseIf $fDisplayedHp > $iHpMax Then
        $fDisplayedHp = $iHpMax
    EndIf

    Local $fRatio = $fDisplayedHp / $iHpMax
    If $fRatio <= 0 Then
        Return
    EndIf

    $fRatio = 0.043 + (($fRatio) * (0.98 - 0.043))

    Local $iSrcWidth = $g_aAssetWidths[$iAsset]
    Local $iSrcHeight = $g_aAssetHeights[$iAsset]
    If $iSrcWidth <= 0 Or $iSrcHeight <= 0 Then
        $iSrcWidth = _GDIPlus_ImageGetWidth($g_aAssets[$iAsset])
        $iSrcHeight = _GDIPlus_ImageGetHeight($g_aAssets[$iAsset])
        $g_aAssetWidths[$iAsset] = $iSrcWidth
        $g_aAssetHeights[$iAsset] = $iSrcHeight
    EndIf
    If $iSrcWidth <= 0 Or $iSrcHeight <= 0 Then
        Return
    EndIf

    Local $iVisibleHeight = Int($iSrcHeight * $fRatio)
    If $iVisibleHeight < 1 Then
        $iVisibleHeight = 1
    EndIf

    Local $iSrcY = $iSrcHeight - $iVisibleHeight
    Local $iDestX = Render_HudScaled(6)
    Local $iDestY = $iHudY + Render_HudScaledOffset($iSrcY + 30)
    Local $iDestHeight = Render_HudScaled($iVisibleHeight)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, $iSrcY, $iSrcWidth, $iVisibleHeight, $iDestX, $iDestY, Render_HudScaled($iSrcWidth), $iDestHeight)
EndFunc

; Les deux tas du sablier (issue #1185), comme les calques de l'original :
;   - en haut, le tas retourne est fixe ; seul ce qui est sous le bord du masque
;     _top (Hourglass_TopCutY) se voit, la surface baisse ;
;   - en bas, le tas monte (Hourglass_BottomSandY) et le bulbe du verre le decoupe.
; Dessines dans le cache du HUD seulement ($iHudY = 0) : le chemin du bulbe est
; exprime dans ce repere.
Func Render_DrawHudTimeToGraphics($hGraphics, $iHudY)
    Local $iTurnMax = $g_tScene[$SCENE_TURN_MAX]
    If $iTurnMax <= 0 Then
        Return
    EndIf

    Local $fR = Hourglass_Ratio($g_fHudDisplayedTurnElapsed, $iTurnMax)
    Local $iX = Render_HudScaledOffset($HGL_SAND_X)
    Local $iW = Render_HudScaled($HGL_SAND_W)
    Local $iH = Render_HudScaled($HGL_SAND_H)

    If $g_aAssets[$ASSET_HUD_TIME_TOP] <> 0 Then
        Local $iTopY = $iHudY + Render_HudScaledOffset($HGL_TOP_SAND_Y)
        Local $iCutY = $iHudY + Render_HudRoundOffset(Hourglass_TopCutY($fR))
        If $iCutY < $iTopY + $iH Then
            _GDIPlus_GraphicsSetClipRect($hGraphics, $iX, $iCutY, $iW, $iTopY + $iH - $iCutY)
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_TIME_TOP], $iX, $iTopY, $iW, $iH)
            _GDIPlus_GraphicsResetClip($hGraphics)
        EndIf
    EndIf

    Local $hBulb = Render_GetHudBulbPath()
    If $g_aAssets[$ASSET_HUD_TIME_BOTTOM] <> 0 And $hBulb <> 0 Then
        Local $iBottomY = $iHudY + Render_HudRoundOffset(Hourglass_BottomSandY($fR))
        _GDIPlus_GraphicsSetClipPath($hGraphics, $hBulb)
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_TIME_BOTTOM], $iX, $iBottomY, $iW, $iH)
        _GDIPlus_GraphicsResetClip($hGraphics)
    EndIf
EndFunc

; Pixels design (fractionnaires) -> pixels logiques, au plus proche : le sablier de
; l'original glisse au pixel ecran, a l'echelle 2.
Func Render_HudRoundOffset($fValue)
    Return Int($fValue * $HUD_LOGICAL_SCALE + 0.5)
EndFunc

; Bulbe bas du verre ($HGL_BULB_POLY), en pixels logiques du cache du HUD.
Func Render_GetHudBulbPath()
    If $g_hHudBulbPath <> 0 Then Return $g_hHudBulbPath
    Local $aPts = StringSplit($HGL_BULB_POLY, ";", 2)
    Local $aPoly[UBound($aPts) + 1][2]
    $aPoly[0][0] = UBound($aPts)
    For $i = 0 To UBound($aPts) - 1
        Local $aXY = StringSplit($aPts[$i], ",", 2)
        $aPoly[$i + 1][0] = Number($aXY[0]) * $HUD_LOGICAL_SCALE
        $aPoly[$i + 1][1] = Number($aXY[1]) * $HUD_LOGICAL_SCALE
    Next
    $g_hHudBulbPath = _GDIPlus_PathCreate()
    _GDIPlus_PathAddPolygon($g_hHudBulbPath, $aPoly)
    Render_RegisterDisposer("Render_DisposeHudBulbPath")
    Return $g_hHudBulbPath
EndFunc

Func Render_DisposeHudBulbPath()
    If $g_hHudBulbPath <> 0 Then _GDIPlus_PathDispose($g_hHudBulbPath)
    $g_hHudBulbPath = 0
EndFunc

Func Render_DrawHudIconsToGraphics($hGraphics, $iHudY)
    Local $iTopRowY = 31.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iSkillCount = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()
    Local $iAddSlotCount = 0

    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        $iAddSlotCount = 1
    EndIf

    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iSkillCount += 1
        EndIf
    Next

    If $iSkillCount > 0 Or $iAddSlotCount > 0 Then
        Local $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
        Local $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
        Local $iDrawIndex = 0

        For $i = 0 To $iProfSkillCount - 1
            Local $iAsset = Hud_GetSlotAsset($HUD_SLOT_SKILL, $i)
            If $iAsset >= 0 Then
                If Not Hud_IsSlotSelected($HUD_SLOT_SKILL, $i) Then
                    Render_DrawHudSkillSlotToGraphics($hGraphics, $iHudY, $i, $iDrawIndex)
                EndIf
                $iDrawIndex += 1
            EndIf
        Next

        If $iAddSlotCount > 0 Then
            Local $iAddX = Render_HudScaled($iTopRowX + ($iDrawIndex * ($iSlotSize + $iSlotGap)))
            Local $iAddY = $iHudY + Render_HudScaled($iTopRowY)
            Local $bDrawGrayscale = Hud_ShouldDrawInteractiveSlotGrayscale($HUD_SLOT_SKILL_ADD, 0)
            Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_SKILL_ADD, 0, $iHudY)
            If $bDrawGrayscale Then
                Local $hGrayBitmap = Render_GetHudGrayscaleAsset($ASSET_SKILL_ADD)
                If $hGrayBitmap <> 0 Then
                    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iAddX + 1, $iAddY, Render_HudScaled($iSlotSize), Render_HudScaled($iSlotSize))
                EndIf
            Else
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_SKILL_ADD], $iAddX + 1, $iAddY, Render_HudScaled($iSlotSize), Render_HudScaled($iSlotSize))
            EndIf
        EndIf
    EndIf

    Render_DrawHudBottomIconsToGraphics($hGraphics, $iHudY)
    Render_DrawHudSelectedSlotToGraphics($hGraphics, $iHudY)
EndFunc

Func Render_DrawHudBottomIconsToGraphics($hGraphics, $iHudY)
    Local $iBottomRowX = Hud_GetBottomRowX()
    Local $iBottomRowY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5

    For $i = 0 To 2
        If Not Hud_IsSlotSelected($HUD_SLOT_ITEM, $i) Then
            Render_DrawHudBottomItemToGraphics($hGraphics, $iHudY, $iBottomRowX + ($i * ($iSlotSize + $iSlotGap)), $iBottomRowY, Hud_GetSlotAsset($HUD_SLOT_ITEM, $i), Scene_GetProfItemCount($i))
        EndIf
    Next

    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Not Hud_IsSlotSelected($HUD_SLOT_ACTION, $i) Then
            Render_DrawHudBottomActionToGraphics($hGraphics, $iHudY, $iBottomRowX + (($i + 3) * ($iSlotSize + $iSlotGap)), $iBottomRowY, Hud_GetSlotAsset($HUD_SLOT_ACTION, $i))
        EndIf
    Next
EndFunc

Func Render_DrawHudBottomItemToGraphics($hGraphics, $iHudY, $iSlotX, $iSlotY, $iIconAsset, $iCount, $iLiftPx = 0)
    Local $iX = Render_HudScaled($iSlotX)
    Local $iY = $iHudY + Render_HudScaled($iSlotY) - Render_HudScaledOffset($iLiftPx)
    Local $iItemIndex = Hud_GetBottomItemIndex($iSlotX, $iSlotY)
    ; Un objet vide affiche « Achat » partout, hors classe compris : il s'y achete
    ; aussi, meme s'il ne s'y utilise pas (issue #1198).
    Local $bOutOfStock = ($iCount <= 0)
    Local $bDrawGrayscale = Hud_ShouldDrawItemGrayscale($iItemIndex)

    Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_ITEM, $iItemIndex, $iHudY, $iLiftPx)
    ; Objet tout juste livre (issue #1211) : halo bleu de setHighlight.
    If HudItemHighlight_IsOn($iItemIndex) Then
        Render_DrawHudItemHighlightGlowToGraphics($hGraphics, $iX, $iY)
    EndIf
    If $g_aAssets[$ASSET_HUD_ITEM_BG] <> 0 Then
        If $bDrawGrayscale Then
            Local $hGrayBackground = Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_BG)
            If $hGrayBackground <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBackground, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
            EndIf
        Else
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_ITEM_BG], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    EndIf
    ; Roue en cours (_onBuy, issue #1211) : icone, compteur et « Achat » sont
    ; recouverts par l'overlay de la roulette, le slot reste encadre mais vide.
    If SkillRoulette_IsSlotAnimated($HUD_SLOT_ITEM, $iItemIndex) Then
        Return
    EndIf
    If $bDrawGrayscale Then
        Local $hGrayBitmap = Render_GetHudGrayscaleAsset($iIconAsset)
        If $hGrayBitmap <> 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    ElseIf $g_aAssets[$iIconAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iIconAsset], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
    EndIf

    If $bOutOfStock Then
        If $g_aAssets[$ASSET_HUD_ITEM_ACHAT] <> 0 Then
            Local $iBuyWidth = Render_GetAssetWidth($ASSET_HUD_ITEM_ACHAT)
            Local $iBuyHeight = Render_GetAssetHeight($ASSET_HUD_ITEM_ACHAT)
            Local $iBuyX = $iX + Render_HudScaled(20) - $iBuyWidth - 1
            Local $iBuyY = $iY + Render_HudScaled(20) - $iBuyHeight - 1
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_ITEM_ACHAT], $iBuyX, $iBuyY, $iBuyWidth, $iBuyHeight)
        EndIf
    Else
        Render_DrawHudSlotCountToGraphics($hGraphics, $iX, $iY, $iCount)
    EndIf
EndFunc

; Pastille du nombre en bas a droite d'un slot de la rangee basse ($iX, $iY :
; coin du slot) : stock d'un objet, ou cadeaux de Noel (issue #1271).
Func Render_DrawHudSlotCountToGraphics($hGraphics, $iX, $iY, $iCount)
    If $g_aAssets[$ASSET_HUD_BULLET] = 0 Then Return
    Local $iBulletX = $iX + Render_HudScaled(12) + 1
    Local $iBulletY = $iY + Render_HudScaled(13) + 2
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_BULLET], $iBulletX, $iBulletY, 13, 13)
    Render_DrawHudCounterDigitsToGraphics($hGraphics, String($iCount), $iBulletX + Render_HudScaled(3.5), $iBulletY + Render_HudScaled(4), False, 1)
EndFunc

Func Render_DrawHudBottomActionToGraphics($hGraphics, $iHudY, $iSlotX, $iSlotY, $iIconAsset, $iLiftPx = 0)
    Local $iX = Render_HudScaled($iSlotX)
    Local $iY = $iHudY + Render_HudScaled($iSlotY) - Render_HudScaledOffset($iLiftPx)
    Local $iActionIndex = Hud_GetBottomActionIndex($iSlotX, $iSlotY)
    Local $bDrawGrayscale = Hud_ShouldDrawInteractiveSlotGrayscale($HUD_SLOT_ACTION, $iActionIndex)
    Local $bGift = (Scene_IsRestRoom() And XmasGift_IsSlot($iActionIndex))

    ; Cadeau gagne a la mission qui vient de finir (issue #1271) : halo de
    ; l'objet livre autour du bouton.
    If $bGift And HudItemHighlight_IsOn($iActionIndex, $HUD_SLOT_ACTION) Then
        Render_DrawHudItemHighlightGlowToGraphics($hGraphics, $iX, $iY)
    EndIf
    If $g_aAssets[$ASSET_HUD_ITEM_BG] <> 0 Then
        If $bDrawGrayscale Then
            Local $hGrayBackground = Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_BG)
            If $hGrayBackground <> 0 Then
                _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBackground, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
            EndIf
        Else
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_HUD_ITEM_BG], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    EndIf
    ; Roue en cours (US #906, #1211) : l'icone (et son cooldown) sont dessines
    ; par l'overlay Render_DrawSkillRouletteSlotOverlay, on laisse le slot
    ; encadre mais vide, comme les slots de skills pendant la roulette.
    If SkillRoulette_IsActionSlotAnimated($iActionIndex) Then
        Return
    EndIf

    Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_ACTION, $iActionIndex, $iHudY, $iLiftPx)
    If $iIconAsset < 0 Then
        Return
    EndIf
    If $bDrawGrayscale Then
        Local $hGrayBitmap = Render_GetHudGrayscaleAsset($iIconAsset)
        If $hGrayBitmap <> 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
        EndIf
    ElseIf $g_aAssets[$iIconAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iIconAsset], $iX, $iY, Render_HudScaled(20), Render_HudScaled(20))
    EndIf

    ; Nombre de cadeaux sur l'icone (act.count, Manager.hx l. 8302).
    If $bGift Then
        Render_DrawHudSlotCountToGraphics($hGraphics, $iX, $iY, XmasGift_GetStock())
    EndIf

    If Scene_IsSchool() Then
        Local $iSkillId = Skills_GetHudActionSlotSkillId($iActionIndex)
        If $iSkillId >= 0 Then
            Local $iCooldown = Skills_GetCooldownRemaining($iSkillId)
            If $iCooldown > 0 Then
                Render_DrawHudCounterDigitsToGraphics($hGraphics, String($iCooldown), $iX + Render_HudScaled(10), $iY + Render_HudScaled(10), True)
            EndIf
        EndIf
    EndIf
EndFunc

Func Render_DrawHudSkillSlotToGraphics($hGraphics, $iHudY, $iSlotIndex, $iDrawIndex, $iLiftPx = 0)
    ; Roue animee par la roulette : son icone est dessinee par l'overlay
    ; (Render_DrawSkillRouletteOverlay), on laisse le slot vide ici (issue #325).
    ; Idem pour la roue seule de la case au cadenas debloquee (issue #1269),
    ; dessinee par Render_DrawSkillRouletteSlotOverlay.
    If SkillRoulette_IsReelAnimated($iDrawIndex) Or SkillRoulette_IsSlotAnimated($HUD_SLOT_SKILL, $iSlotIndex) Then
        Return
    EndIf

    Local $iAsset = Hud_GetSlotAsset($HUD_SLOT_SKILL, $iSlotIndex)
    If $iAsset < 0 Then
        Return
    EndIf

    Local $iTopRowY = 31.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iSkillCount = Hud_GetVisibleSkillCount()
    Local $iAddSlotCount = 0
    Local $bDrawGrayscale = Hud_ShouldDrawInteractiveSlotGrayscale($HUD_SLOT_SKILL, $iSlotIndex)
    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        $iAddSlotCount = 1
    EndIf

    Local $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
    Local $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
    Local $iX = Render_HudScaled($iTopRowX + ($iDrawIndex * ($iSlotSize + $iSlotGap)))
    Local $iY = $iHudY + Render_HudScaled($iTopRowY) - Render_HudScaledOffset($iLiftPx)
    Local $iDrawSize = Render_HudScaled($iSlotSize)
    Render_DrawHudSlotGlowToGraphics($hGraphics, $HUD_SLOT_SKILL, $iSlotIndex, $iHudY, $iLiftPx)
    If $bDrawGrayscale Then
        Local $hGrayBitmap = Render_GetHudGrayscaleAsset($iAsset)
        If $hGrayBitmap <> 0 Then
            _GDIPlus_GraphicsDrawImageRect($hGraphics, $hGrayBitmap, $iX + 1, $iY, $iDrawSize, $iDrawSize)
        EndIf
    Else
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX + 1, $iY, $iDrawSize, $iDrawSize)
    EndIf
EndFunc

Func Render_DrawHudSelectedSlotToGraphics($hGraphics, $iHudY)
    If Hud_AreInteractionsLocked() Then
        Return
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_NONE Or $g_iHudSelectedIndex < 0 Then
        Return
    EndIf

    Local $iLiftPx = 2
    Switch $g_iHudSelectedType
        Case $HUD_SLOT_SKILL
            Render_DrawHudSkillSlotToGraphics($hGraphics, $iHudY, $g_iHudSelectedIndex, Hud_GetSkillDrawOrder($g_iHudSelectedIndex), $iLiftPx)

        Case $HUD_SLOT_ITEM
            Local $iBottomRowX = Hud_GetBottomRowX()
            Local $iBottomRowY = 54.5
            Local $iSlotSize = 20
            Local $iSlotGap = 0.5
            Local $iIconAsset = Hud_GetSlotAsset($HUD_SLOT_ITEM, $g_iHudSelectedIndex)
            If $iIconAsset >= 0 Then
                Render_DrawHudBottomItemToGraphics($hGraphics, $iHudY, $iBottomRowX + ($g_iHudSelectedIndex * ($iSlotSize + $iSlotGap)), $iBottomRowY, $iIconAsset, Scene_GetProfItemCount($g_iHudSelectedIndex), $iLiftPx)
            EndIf

        Case $HUD_SLOT_ACTION
            Local $iBottomRowX = Hud_GetBottomRowX()
            Local $iBottomRowY = 54.5
            Local $iSlotSize = 20
            Local $iSlotGap = 0.5
            Local $iIconAsset = Hud_GetSlotAsset($HUD_SLOT_ACTION, $g_iHudSelectedIndex)
            If $iIconAsset >= 0 Then
                Render_DrawHudBottomActionToGraphics($hGraphics, $iHudY, $iBottomRowX + (($g_iHudSelectedIndex + 3) * ($iSlotSize + $iSlotGap)), $iBottomRowY, $iIconAsset, $iLiftPx)
            EndIf
    EndSwitch
EndFunc

Func Render_GetHudGrayscaleAsset($iAsset)
    If $iAsset < 0 Or $iAsset >= UBound($g_aHudGrayAssets) Then
        Return 0
    EndIf
    If $g_aHudGrayAssets[$iAsset] = 0 Then
        $g_aHudGrayAssets[$iAsset] = Render_CreateHudGrayscaleBitmap($iAsset)
    EndIf
    Return $g_aHudGrayAssets[$iAsset]
EndFunc

Func Render_PrewarmHudEffectCaches()
    Render_GetHudGlowAsset(False)
    Render_GetHudGlowAsset(True)
    Render_GetHudSkillAddGlowAsset(False)
    Render_GetHudSkillAddGlowAsset(True)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_BG)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_HEAL)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_HEAL_1)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_HEAL_2)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_EPONGE)
    Render_GetHudGrayscaleAsset($ASSET_HUD_ITEM_TWINOIDE)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_ADD)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_LOCK)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_REPOS)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_CORRECT)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_REDIGER_COURS_2)
    Render_GetHudGrayscaleAsset($ASSET_SKILL_OFFCLASS_MALADIE)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_DWAYNE)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_EDDY)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_MUZOT)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_NUKE)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_PEGGY)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_SHERLOCK)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_TIPPEX)
    Render_GetHudGrayscaleAsset($ASSET_ASSIST_TIZOC)
EndFunc

Func Render_GetHudGlowAsset($bSelected)
    If $bSelected Then
        If $g_hHudGlowStrongBitmap = 0 Then
            $g_hHudGlowStrongBitmap = Render_CreateHudGlowBitmap(True)
        EndIf
        Return $g_hHudGlowStrongBitmap
    EndIf

    If $g_hHudGlowSoftBitmap = 0 Then
        $g_hHudGlowSoftBitmap = Render_CreateHudGlowBitmap(False)
    EndIf
    Return $g_hHudGlowSoftBitmap
EndFunc

Func Render_GetHudSkillAddGlowAsset($bSelected)
    Local $iGlowSourceWidth = Render_HudScaled(20)
    Local $iGlowSourceHeight = Render_HudScaled(20)

    If $bSelected Then
        If $g_hHudSkillAddGlowStrongBitmap = 0 Then
            $g_hHudSkillAddGlowStrongBitmap = Render_CreateHudGlowBitmapForAsset($ASSET_SKILL_ADD, True, $iGlowSourceWidth, $iGlowSourceHeight)
        EndIf
        Return $g_hHudSkillAddGlowStrongBitmap
    EndIf

    If $g_hHudSkillAddGlowSoftBitmap = 0 Then
        $g_hHudSkillAddGlowSoftBitmap = Render_CreateHudGlowBitmapForAsset($ASSET_SKILL_ADD, False, $iGlowSourceWidth, $iGlowSourceHeight)
    EndIf
    Return $g_hHudSkillAddGlowSoftBitmap
EndFunc

Func Render_DrawHudSlotGlowToGraphics($hGraphics, $iType, $iIndex, $iHudY, $iLiftPx = 0)
    If Not Hud_CanDrawSlotGlow($iType, $iIndex) Then
        Return
    EndIf

    Local $bSelected = ($g_iHudSelectedType = $iType And $g_iHudSelectedIndex = $iIndex)
    ; Le glow de survol n'est pas peint dans le bitmap cache : il est ajoute en
    ; overlay chaque frame (cf. Render_DrawHudHoverGlowOverlay).
    Local $bHovered = (Not $g_bHudRenderingToCache) And ($g_iHudHoverType = $iType And $g_iHudHoverIndex = $iIndex)
    If Not $bSelected And Not $bHovered Then
        Return
    EndIf

    Local $hGlowBitmap = 0
    If $iType = $HUD_SLOT_SKILL_ADD Then
        $hGlowBitmap = Render_GetHudSkillAddGlowAsset($bSelected)
    Else
        $hGlowBitmap = Render_GetHudGlowAsset($bSelected)
    EndIf
    If $hGlowBitmap = 0 Then
        Return
    EndIf

    Local $iX = 0
    Local $iY = 0
    Local $iWidth = 0
    Local $iHeight = 0
    Hud_GetSlotRect($iType, $iIndex, $iX, $iY, $iWidth, $iHeight)
    $iY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)
    $iY -= Render_HudScaledOffset($iLiftPx)

    Local $iGlowWidth = _GDIPlus_ImageGetWidth($hGlowBitmap)
    Local $iGlowHeight = _GDIPlus_ImageGetHeight($hGlowBitmap)
    Local $iGlowX = $iX - Int(($iGlowWidth - $iWidth) / 2)
    Local $iGlowY = $iY - Int(($iGlowHeight - $iHeight) / 2)
    ; Copie PARGB (issue #1039).
    _GDIPlus_GraphicsDrawImageRect($hGraphics, Render_GetGlowBlitBitmap($hGlowBitmap), $iGlowX, $iGlowY, $iGlowWidth, $iGlowHeight)
EndFunc

Func Render_DrawHudCountersToGraphics($hGraphics, $iHudY)
    Local $iTurnsRemaining = $g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]
    If $iTurnsRemaining < 0 Then
        $iTurnsRemaining = 0
    EndIf
    Local $sRight = String($iTurnsRemaining)

    Render_DrawHudLifeCounterToGraphics($hGraphics, $iHudY)
    Render_DrawHudCounterDigitsToGraphics($hGraphics, $sRight, Render_HudScaled(302.5), $iHudY + Render_HudScaled(53), True)
EndFunc

; Compteur de PV de la jauge de self-control. Reste extrait du bloc des deux
; compteurs pour ce qu'il est : le seul a tomber DANS le rect de l'orbe (design
; (30, 53.5)). Le patch de recouvrement qui le redessinait apres coup a disparu
; avec HudOrbFx_DrawOverlay (issue #1004), d'ou l'absence d'origine en X : ce
; trace vise toujours le bitmap du HUD en cache.
Func Render_DrawHudLifeCounterToGraphics($hGraphics, $iHudY)
    Render_DrawHudCounterDigitsToGraphics($hGraphics, String($g_tScene[$SCENE_PROF_HP]), Render_HudScaled(30), $iHudY + Render_HudScaled(53.5), True)
EndFunc

Func Render_DrawHudItemDetailsToGraphics($hGraphics, $iHudY)
    Local $iItemIndex = Render_GetFocusedHudItemIndex()
    If $iItemIndex < 0 Then
        Return
    EndIf

    Local $sItemName = Items_GetPopupNameByHudIndex($iItemIndex)
    Local $sBodyText = Items_GetPopupDescByHudIndex($iItemIndex)
    ; La valeur BuyTip contient le marqueur _{budget} : normalise en token inline
    ; {budget}, l'icone cochon est posee par le rendu tokenise.
    Local $sBuyLine = Render_ExpandBudgetMarker(Render_GetHudItemPopupBuyLine($iItemIndex))
    Local $iSlotX = 0
    Local $iSlotY = 0
    Local $iSlotW = 0
    Local $iSlotH = 0
    Local $iPanelWidth = Render_HudScaled(122)
    Local $iMinPanelWidth = $iPanelWidth
    Local $iTextWidth = 0
    Local $iNameHeight = 0
    Local $iDescHeight = 0
    Local $iBuyHeight = 0
    Local $iLineHeight = 0
    Local $iPanelHeight = 0
    Local $iPanelX = 0
    Local $iPanelY = 0
    Local $iTextX = 0
    Local $iTitleY = 0
    Local $iDescY = 0
    Local $iBuyY = 0
    Local $iBuyTextW = 0
    Local $hBrush = 0

    If $sItemName = "" Or $sBodyText = "" Then
        Return
    EndIf

    Hud_GetSlotRect($HUD_SLOT_ITEM, $iItemIndex, $iSlotX, $iSlotY, $iSlotW, $iSlotH)
    $iSlotY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)

    ; Meme objet sur le meme slot : le calque est repose tel quel, sans refaire
    ; ses mesures ni son dessin a chaque frame de survol (issue #1193). La cle
    ; porte les trois textes et le slot, les seules entrees du dessin ci-dessous.
    Local $sLayerKey = $sItemName & "|" & $sBodyText & "|" & $sBuyLine & "|" & $iSlotX & "|" & $iSlotY & "|" & $iSlotW
    If PopupAnim_ReuseLayer($hGraphics, "hud_item", $sLayerKey, True) Then
        Return
    EndIf

    ; Popup HUD rectangulaire dessinee en immediat : on la rend dans un calque pour
    ; l'apparition en fade-in (issue #581). isHud=True -> pas de montee ni fade-out.
    Local $hRealGfx = $hGraphics
    $hGraphics = PopupAnim_BeginLayer($hRealGfx, "hud_item")

    $iLineHeight = SkillsUi_GetTokenizedSmallLineHeight($hGraphics, 1)
    If $sBuyLine <> "" Then
        ; Largeur icones inline comprises ; le cochon depasse la hauteur de ligne.
        $iBuyTextW = SkillsUi_MeasureTokenizedSmallTextWidth($hGraphics, $sBuyLine, 1)
        If ($iBuyTextW + Render_HudScaled(4) + ($SMALL_TEXT_PADDING_X * 2)) > $iPanelWidth Then
            $iPanelWidth = $iBuyTextW + Render_HudScaled(4) + ($SMALL_TEXT_PADDING_X * 2)
        EndIf
        $iBuyHeight = $iLineHeight + ($SMALL_TEXT_PADDING_Y * 2)
        Local $iBuyPigH = Render_GetInlineTokenIconHeight("{budget}")
        If $iBuyPigH > $iBuyHeight Then
            $iBuyHeight = $iBuyPigH
        EndIf
    EndIf
    If $iPanelWidth < $iMinPanelWidth Then
        $iPanelWidth = $iMinPanelWidth
    EndIf

    $iTextWidth = $iPanelWidth - ($SMALL_TEXT_PADDING_X * 2)
    If $iTextWidth < Render_HudScaled(24) Then
        $iTextWidth = Render_HudScaled(24)
    EndIf

    $iNameHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sItemName, 1, $iTextWidth)
    $iDescHeight = SkillsUi_MeasureTokenizedSmallTextHeight($hGraphics, $sBodyText, 1, $iTextWidth)

    $iPanelHeight = $iNameHeight + $iDescHeight
    If $iBuyHeight > 0 Then
        $iPanelHeight += $iBuyHeight + Render_HudScaled(1)
    EndIf

    $iPanelX = $iSlotX + Int(($iSlotW - $iPanelWidth) / 2)
    $iPanelY = $iSlotY - $iPanelHeight - Render_HudScaled(2)
    If $iPanelY < 0 Then
        $iPanelY = 0
    EndIf

    $hBrush = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    $iTextX = $iPanelX
    $iTitleY = $iPanelY
    $iDescY = $iTitleY + $iNameHeight - Render_HudScaled(2)

    Render_DrawSmallTextOnGraphics($hGraphics, $sItemName, $iTextX, $iTitleY, 1, $SKILLS_UI_POPUP_NAME_COLOR, $iTextWidth, $iNameHeight)
    SkillsUi_DrawTokenizedSmallText($hGraphics, $sBodyText, $iTextX, $iDescY, 1, $SKILLS_UI_POPUP_TEXT_COLOR, $iTextWidth)

    If $sBuyLine <> "" Then
        $iBuyY = $iDescY + $iDescHeight - Render_HudScaled(1)
        SkillsUi_DrawTokenizedSmallText($hGraphics, $sBuyLine, $iTextX, $iBuyY, 1, 0xFFBB7122, _
                $iBuyTextW + ($SMALL_TEXT_PADDING_X * 2))
    EndIf

    $g_iPopupBoundsX = $iPanelX - 1
    $g_iPopupBoundsY = $iPanelY - 1
    $g_iPopupBoundsW = $iPanelWidth + 2
    $g_iPopupBoundsH = $iPanelHeight + 2
    PopupAnim_EndLayer($hRealGfx, "hud_item", True, $sLayerKey)
EndFunc

Func Render_GetFocusedHudItemIndex()
    If $g_iHudHoverType = $HUD_SLOT_ITEM And $g_iHudHoverIndex >= 0 And $g_iHudHoverIndex < 3 Then
        Return $g_iHudHoverIndex
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_ITEM And $g_iHudSelectedIndex >= 0 And $g_iHudSelectedIndex < 3 Then
        Return $g_iHudSelectedIndex
    EndIf
    Return -1
EndFunc

; Slot d'action survole correspondant a un assistant valide (rest room), ou -1.
Func Render_GetFocusedHudAssistantSlot()
    If Not Scene_IsRestRoom() Then
        Return -1
    EndIf
    If $g_iHudHoverType <> $HUD_SLOT_ACTION Then
        Return -1
    EndIf
    Local $iIndex = $g_iHudHoverIndex
    If $iIndex < 0 Or $iIndex >= Hud_GetActionSlotCount() Then
        Return -1
    EndIf
    If Not StaffRoom_HasAssistantInSlot($iIndex) Then
        Return -1
    EndIf
    Return $iIndex
EndFunc

; Popup au survol d'un assistant (rest room) : titre fixe + description de
; l'assistant, meme style que la popup d'objet (Render_DrawHudItemDetails).
Func Render_DrawHudAssistantDetailsToGraphics($hGraphics, $iHudY)
    Local $iSlotIndex = Render_GetFocusedHudAssistantSlot()
    If $iSlotIndex < 0 Then
        Return
    EndIf

    Local $iRoster = Int($g_aStaffRoomAssistantSlots[$iSlotIndex])
    Local $sTitle = L10n_Get("ChooseHelperTitle", __L10n_P("sname", Assistants_GetShortName($iRoster)))
    Local $sBodyText = Assistants_GetDescription($iRoster)
    If $sBodyText = "" Then
        Return
    EndIf

    Local $iSlotX = 0, $iSlotY = 0, $iSlotW = 0, $iSlotH = 0
    Hud_GetSlotRect($HUD_SLOT_ACTION, $iSlotIndex, $iSlotX, $iSlotY, $iSlotW, $iSlotH)
    $iSlotY -= ($g_tEngine[$ENGINE_HUD_TOP] - $iHudY)

    ; Meme assistant sur le meme slot : le calque est repose tel quel, sans
    ; refaire son dessin a chaque frame de survol (issue #1193).
    Local $sLayerKey = $sTitle & "|" & $sBodyText & "|" & $iSlotX & "|" & $iSlotY & "|" & $iSlotW
    If PopupAnim_ReuseLayer($hGraphics, "hud_assistant", $sLayerKey, True) Then
        Return
    EndIf

    ; Popup HUD rectangulaire dessinee en immediat : rendue dans un calque pour le
    ; fade-in (issue #581). isHud=True -> pas de montee ni fade-out.
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "hud_assistant")
    Render_DrawAssistantTipPanelToGraphics($hLayer, $sTitle, $sBodyText, $iSlotX + Int($iSlotW / 2), $iSlotY)
    PopupAnim_EndLayer($hGraphics, "hud_assistant", True, $sLayerKey)
EndFunc

; Cartouche de la popup d'assistant : titre dore puis description blanche sur
; fond uni, centre en X sur $iCenterX et pose juste au-dessus de $iAnchorTopY.
; Partage par la salle des profs (embauche) et l'ecran Chez soi (encarts
; Assistants et Chapeaux, issue #1396). Renseigne $g_iPopupBounds* pour
; PopupAnim_EndLayer.
Func Render_DrawAssistantTipPanelToGraphics($hGraphics, $sTitle, $sBodyText, $iCenterX, $iAnchorTopY)
    Local $iPanelWidth = Render_HudScaled(122)
    Local $iTextWidth = $iPanelWidth - ($SMALL_TEXT_PADDING_X * 2)
    If $iTextWidth < Render_HudScaled(24) Then
        $iTextWidth = Render_HudScaled(24)
    EndIf

    Local $iTitleHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sTitle, 1, $iTextWidth)
    Local $iDescHeight = SkillsUi_MeasureTokenizedSmallTextHeight($hGraphics, $sBodyText, 1, $iTextWidth)
    Local $iPanelHeight = $iTitleHeight + $iDescHeight

    Local $iPanelX = $iCenterX - Int($iPanelWidth / 2)
    Local $iPanelY = $iAnchorTopY - $iPanelHeight - Render_HudScaled(2)
    If $iPanelY < 0 Then
        $iPanelY = 0
    EndIf

    Local $hBrush = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    Local $iTextX = $iPanelX
    Local $iTitleY = $iPanelY
    Local $iDescY = $iTitleY + $iTitleHeight - Render_HudScaled(2)

    Render_DrawSmallTextOnGraphics($hGraphics, $sTitle, $iTextX, $iTitleY, 1, $SKILLS_UI_POPUP_NAME_COLOR, $iTextWidth, $iTitleHeight)
    SkillsUi_DrawTokenizedSmallText($hGraphics, $sBodyText, $iTextX, $iDescY, 1, $SKILLS_UI_POPUP_TEXT_COLOR, $iTextWidth)

    $g_iPopupBoundsX = $iPanelX - 1
    $g_iPopupBoundsY = $iPanelY - 1
    $g_iPopupBoundsW = $iPanelWidth + 2
    $g_iPopupBoundsH = $iPanelHeight + 2
EndFunc

; === Popups d'aide au survol du sablier / self-control (issue #585) ==========
; Deux elements non-slot du HUD (jauge de self-control a gauche, sablier de temps
; a droite) affichent au survol une popup "type HUD" : la valeur i18n suit la
; convention "Titre|Texte" (le 1er '|' separe le titre accent du corps). Actives
; en cours, salle des profs et chez soi. Meme cartouche que les popups d'objet.
Func Render_DrawHudStatTooltips($hGraphics, $iHudY)
    If Not (Scene_IsSchool() Or Scene_IsRestRoom()) Then
        Return
    EndIf

    ; Souris hors zone de jeu : aucune popup (issue #1127).
    Local $iMouseX = 0, $iMouseY = 0
    If Not Input_GetGameMousePoint($iMouseX, $iMouseY) Then
        Return
    EndIf

    If Hud_IsSelfControlHovered($iMouseX, $iMouseY) Then
        Local $mLife[]
        $mLife["n"] = Int($g_tScene[$SCENE_PROF_HP])
        $mLife["max"] = Int($g_tScene[$SCENE_PROF_HP_MAX])
        Local $iAnchorX = Render_HudScaled(6 + Int(Render_GetAssetWidth($ASSET_HUD_LIFE) / 2))
        Local $iAnchorY = $iHudY + Render_HudScaledOffset(30)
        Render_DrawHudTipPopupToGraphics($hGraphics, L10n_Get("LifeTip", $mLife), $iAnchorX, $iAnchorY, "hud_lifetip")
        Return
    EndIf

    If Hud_IsHourglassHovered($iMouseX, $iMouseY) Then
        Local $mTime[]
        $mTime["n"] = Mission_GetRemainingRounds()
        Local $iAnchorX = Render_HudRoundOffset($HGL_HOVER_X + $HGL_HOVER_W / 2)
        Local $iAnchorY = $iHudY + Render_HudScaled($HGL_HOVER_Y)
        Render_DrawHudTipPopupToGraphics($hGraphics, L10n_Get("TimeTip", $mTime), $iAnchorX, $iAnchorY, "hud_timetip")
        Return
    EndIf
EndFunc

; Hitbox (coords ecran) de la jauge de self-control : rect complet de l'asset
; hudLife (ancre a (6,30) en design), couvre la jauge et son compteur.
Func Hud_IsSelfControlHovered($iMouseX, $iMouseY)
    If $g_aAssets[$ASSET_HUD_LIFE] = 0 Then
        Return False
    EndIf
    Local $iX = Render_HudScaled(6)
    Local $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaledOffset(30)
    Local $iW = Render_HudScaled(Render_GetAssetWidth($ASSET_HUD_LIFE))
    Local $iH = Render_HudScaled(Render_GetAssetHeight($ASSET_HUD_LIFE))
    Return Not ($iMouseX < $iX Or $iMouseX > $iX + $iW Or $iMouseY < $iY Or $iMouseY > $iY + $iH)
EndFunc

; Hitbox (coords ecran) du sablier : le rectangle de survol de l'original, tas du
; haut elargi de 3 px, 50 px de haut (HourglassRules.au3). Couvre aussi le
; compteur de tours restants.
Func Hud_IsHourglassHovered($iMouseX, $iMouseY)
    If $g_aAssets[$ASSET_HUD_TIME_TOP] = 0 Then
        Return False
    EndIf
    Local $iX = Render_HudScaled($HGL_HOVER_X)
    Local $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($HGL_HOVER_Y)
    Local $iW = Render_HudScaled($HGL_HOVER_W)
    Local $iH = Render_HudScaled($HGL_HOVER_H)
    Return Not ($iMouseX < $iX Or $iMouseX > $iX + $iW Or $iMouseY < $iY Or $iMouseY > $iY + $iH)
EndFunc

; Popup "type HUD" ancree au-dessus d'un element : la valeur est splittee sur le
; 1er '|' en Titre|Texte (titre optionnel). Reprend le cartouche des popups
; d'objet (fond, couleurs, mesure) avec fade-in via PopupAnim (isHud -> pas de
; montee ni fade-out).
Func Render_DrawHudTipPopupToGraphics($hGraphics, $sText, $iAnchorCenterX, $iAnchorTopY, $sLayerName)
    If $sText = "" Then
        Return
    EndIf

    Local $sTitle = ""
    Local $sBody = $sText
    Local $iSep = StringInStr($sText, "|")
    If $iSep > 0 Then
        $sTitle = StringLeft($sText, $iSep - 1)
        $sBody = StringMid($sText, $iSep + 1)
    EndIf

    ; Meme texte au meme endroit : le calque est repose tel quel, sans refaire
    ; ses mesures ni son dessin a chaque frame de survol (issue #1193).
    Local $sLayerKey = $sText & "|" & $iAnchorCenterX & "|" & $iAnchorTopY
    If PopupAnim_ReuseLayer($hGraphics, $sLayerName, $sLayerKey, True) Then
        Return
    EndIf

    Local $hRealGfx = $hGraphics
    $hGraphics = PopupAnim_BeginLayer($hRealGfx, $sLayerName)

    ; Largeur adaptee au contenu : largeur naturelle (mono-ligne) du titre et du
    ; corps, +2px de marge anti-retour a la ligne, plafonnee pour que les textes
    ; longs s'enroulent quand meme.
    Local $iMaxPanelWidth = Render_HudScaled(122)
    Local $iContentW = SkillsUi_MeasureSmallTextWidth($hGraphics, $sBody, 1)
    If $sTitle <> "" Then
        Local $iTitleW = SkillsUi_MeasureSmallTextWidth($hGraphics, $sTitle, 1)
        If $iTitleW > $iContentW Then
            $iContentW = $iTitleW
        EndIf
    EndIf
    $iContentW += 2

    Local $iPanelWidth = $iContentW + ($SMALL_TEXT_PADDING_X * 2)
    If $iPanelWidth > $iMaxPanelWidth Then
        $iPanelWidth = $iMaxPanelWidth
    EndIf
    Local $iTextWidth = $iPanelWidth - ($SMALL_TEXT_PADDING_X * 2)
    If $iTextWidth < Render_HudScaled(24) Then
        $iTextWidth = Render_HudScaled(24)
        $iPanelWidth = $iTextWidth + ($SMALL_TEXT_PADDING_X * 2)
    EndIf

    Local $iTitleHeight = 0
    If $sTitle <> "" Then
        $iTitleHeight = SkillsUi_MeasureWrappedSmallTextHeight($hGraphics, $sTitle, 1, $iTextWidth)
    EndIf
    Local $iBodyHeight = SkillsUi_MeasureTokenizedSmallTextHeight($hGraphics, $sBody, 1, $iTextWidth)
    Local $iPanelHeight = $iTitleHeight + $iBodyHeight

    Local $iPanelX = $iAnchorCenterX - Int($iPanelWidth / 2)
    Local $iPanelY = $iAnchorTopY - $iPanelHeight - Render_HudScaled(2)
    If $iPanelY < 0 Then
        $iPanelY = 0
    EndIf
    If $iPanelX < 0 Then
        $iPanelX = 0
    EndIf
    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iPanelWidth
    If $iPanelX > $iMaxX Then
        $iPanelX = $iMaxX
    EndIf

    Local $hBrush = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hGraphics, $iPanelX, $iPanelY, $iPanelWidth, $iPanelHeight, $hBrush)
    _GDIPlus_BrushDispose($hBrush)

    Local $iTextX = $iPanelX
    Local $iBodyY = $iPanelY
    If $sTitle <> "" Then
        Render_DrawSmallTextOnGraphics($hGraphics, $sTitle, $iTextX, $iPanelY, 1, $SKILLS_UI_POPUP_NAME_COLOR, $iTextWidth, $iTitleHeight)
        $iBodyY = $iPanelY + $iTitleHeight - Render_HudScaled(2)
    EndIf
    SkillsUi_DrawTokenizedSmallText($hGraphics, $sBody, $iTextX, $iBodyY, 1, $SKILLS_UI_POPUP_TEXT_COLOR, $iTextWidth)

    $g_iPopupBoundsX = $iPanelX - 1
    $g_iPopupBoundsY = $iPanelY - 1
    $g_iPopupBoundsW = $iPanelWidth + 2
    $g_iPopupBoundsH = $iPanelHeight + 2
    PopupAnim_EndLayer($hRealGfx, $sLayerName, True, $sLayerKey)
EndFunc

Func Render_GetHudItemPopupBuyLine($iItemIndex)
    Local $iItemId = Items_GetActiveDefinitionIdByHudIndex($iItemIndex)
    If $iItemId < 0 Then
        Return ""
    EndIf

    Local $iPack = Int(Items_GetValueById($iItemId, $ITEM_DEF_PACK_1, 0))
    Local $iCost = Items_GetBuyCostById($iItemId)
    If $iPack <= 0 Or $iCost <= 0 Then
        Return ""
    EndIf
    Local $mParams[]
    $mParams["n"] = $iPack
    $mParams["cost"] = $iCost
    Return L10n_Get("BuyTip", $mParams)
EndFunc

Func Render_DrawHudCounterDigitsToGraphics($hGraphics, $sText, $iX, $iY, $bDrawOutline = True, $iScale = 1)
    $iScale = $iScale * $HUD_LOGICAL_SCALE / 2
    Local $iAdvance = 6 * $iScale
    Local $iTextWidth = (StringLen($sText) * (6 * $iScale)) + ((StringLen($sText) - 1) * $iScale)
    Local $iTextHeight = 10 * $iScale
    Local $iOutlinePadding = 0

    If $bDrawOutline Then
        $iOutlinePadding = $iScale
    EndIf

    Local $iBaseX = Int($iX - (($iTextWidth + ($iOutlinePadding * 2)) / 2)) + $iOutlinePadding
    Local $iBaseY = Int($iY - (($iTextHeight + ($iOutlinePadding * 2)) / 2)) + $iOutlinePadding

    For $i = 1 To StringLen($sText)
        Local $sDigit = StringMid($sText, $i, 1)
        Local $iDigitX = $iBaseX + (($i - 1) * $iAdvance)

        If $bDrawOutline Then
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX - $iOutlinePadding, $iBaseY, $iScale, $COLOR_BLACK)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX + $iOutlinePadding, $iBaseY, $iScale, $COLOR_BLACK)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX, $iBaseY - $iOutlinePadding, $iScale, $COLOR_BLACK)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX, $iBaseY + $iOutlinePadding, $iScale, $COLOR_BLACK)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX - $iOutlinePadding, $iBaseY - $iOutlinePadding, $iScale, $COLOR_BLACK)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX + $iOutlinePadding, $iBaseY - $iOutlinePadding, $iScale, $COLOR_BLACK)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX - $iOutlinePadding, $iBaseY + $iOutlinePadding, $iScale, $COLOR_BLACK)
            Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX + $iOutlinePadding, $iBaseY + $iOutlinePadding, $iScale, $COLOR_BLACK)
        EndIf

        Render_DrawPixelDigitToGraphics($hGraphics, $sDigit, $iDigitX, $iBaseY, $iScale, $COLOR_WHITE)
    Next
EndFunc

; === Fonctions Hud_* deplacees depuis main.au3 (issue #494) ================
; Logique/etat du HUD (slots de competences et d'items, hover, selection,
; geometrie). Deplacees telles quelles ; les globals/constantes restent
; declares dans main.au3 et sont vus au runtime.

Func Hud_GetSkillSlotCount()
    If Scene_IsRestRoom() Then
        Return Skills_GetOffClassSlotCount()
    EndIf

    If Scene_IsSchool() Then
        Local $iVisibleCount = Skills_GetSchoolVisibleSkillCount()
        If $iVisibleCount < 1 Then
            $iVisibleCount = 1
        EndIf
        If Skills_IsDebugRandomHandEnabled() Then
            ; +1 : le slot debug de declenchement d'attaque (US #1016) vient
            ; APRES la page de skills, il ne doit pas tomber avec l'ecretage.
            Local $iDebugMax = Skills_DebugGetRandomHandPageSize() + 1
            If $iVisibleCount > $iDebugMax Then
                $iVisibleCount = $iDebugMax
            EndIf
            Return $iVisibleCount
        EndIf
        Return $iVisibleCount
    EndIf

    Return 4
EndFunc

Func Hud_SyncDisplayedResources()
    $g_fHudDisplayedHp = $g_tScene[$SCENE_PROF_HP]
    $g_fHudDisplayedTurnElapsed = $g_tScene[$SCENE_TURN_ELAPSED]
    ; Sablier resynchronise (setTime(v, false)) : ni tween, ni filet, ni grains
    ; pour un temps qui n'a pas coule.
    $g_fHudHourglassFromTurn = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_fHudHourglassToTurn = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_fHudHourglassTweenMs = -1
    $g_bHudHourglassRelaunched = False
    $g_fHudFallMs = -1
    $g_hHudSandTimer = 0
    ReDim $g_aHudSandGrains[0][$HUD_SAND_COLS]
    ; Trainee de perte (issue #948) : ce point de synchro couvre les ecritures de
    ; PV qui ne passent pas par Scene_AdjustProfHp (chargement de partie,
    ; restauration des grandes vacances, fin de mission). Sans ce rappel, un
    ; fantome en cours survivrait au changement de contexte.
    HudLifeLossFx_Reset()
EndFunc

Func Hud_UpdateDisplayedResources()
    Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
    If $fDeltaSeconds <= 0 Then
        Return
    EndIf
    ; Les grains de sable du sablier tombent meme quand le sablier est gele.
    Hud_UpdateSandGrains($g_tEngine[$ENGINE_DELTA_MS])

    Local $fHpTarget = $g_tScene[$SCENE_PROF_HP]
    Local $fLerpFactor = 1 - Exp(-8 * $fDeltaSeconds)

    $g_fHudDisplayedHp += ($fHpTarget - $g_fHudDisplayedHp) * $fLerpFactor
    If Abs($g_fHudDisplayedHp - $fHpTarget) < 0.02 Then
        $g_fHudDisplayedHp = $fHpTarget
    EndIf

    ; Sablier en classe (issue #1185) : comme l'original, il ne part qu'une fois le
    ; tour ENTIEREMENT joue. playLog (Manager.hx l. 4969) deroule tous les logs --
    ; action de James, riposte des eleves, coups encaisses -- et seul onEndLog ->
    ; onBeginTurn -> setTime lance le sable, quand le joueur reprend la main
    ; (lockActions = false). Ici : interactions du HUD deverrouillees et tour des
    ; eleves solde. Ce gel ne retarde que le DEPART d'un changement : une animation
    ; deja lancee va a son terme (Hud_UpdateHourglass).
    ; Exception : fin de cours en attente (issue #749), comme L_Ring qui fait
    ; setTime(0) aussitot : sans elle, le compteur affiche 0 tour mais le sable
    ; reste au niveau du tour precedent pendant toute la sonnerie.
    ; Exception : intercours (issue #812). Le tour d'une action d'intercours est
    ; consomme a la fin de son animation (OffClass_FinishAction) : geler y
    ; decalerait le sable du decompte, chez soi notamment, ou la transition pyjama
    ; enchaine une seconde cinematique juste apres.
    Local $bFrozen = ($g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE And Not Scene_IsRestRoom() And _
            (Hud_AreInteractionsLocked() Or StudentAttacks_IsTurnPending()))

    Hud_UpdateHourglass($g_tScene[$SCENE_TURN_ELAPSED], $g_tEngine[$ENGINE_DELTA_MS], $bFrozen)
EndFunc

; Sablier (setTime, Manager.hx l. 4874, issues #1137 et #1185). Le changement de
; temps n'est lu que hors gel ($bFrozen) ; il lance, comme l'original :
;   - le tween des deux tas, TEase 800 ms depuis la valeur affichee (TEaseOut s'il
;     en remplace un en cours) ;
;   - le filet, alpha et largeur sur la meme duree ;
;   - les grains AP_TXT_COLOR, a 25 % de l'animation quand du temps est perdu, a
;     80 % quand il est rendu.
; Le tween, le filet et les grains deja lances avancent meme geles.
Func Hud_UpdateHourglass($fTurnTarget, $fDeltaMs, $bFrozen = False)
    If Not $bFrozen And $fTurnTarget <> $g_fHudHourglassToTurn Then
        Local $bLoss = ($fTurnTarget > $g_fHudHourglassToTurn)
        $g_bHudHourglassRelaunched = ($g_fHudHourglassTweenMs >= 0)
        $g_fHudHourglassFromTurn = $g_fHudDisplayedTurnElapsed
        $g_fHudHourglassToTurn = $fTurnTarget
        $g_fHudHourglassTweenMs = 0
        $g_bHudFallLoss = $bLoss
        $g_fHudFallMs = 0
        $g_iHudSandDelayMs = Hourglass_SandDelayMs($bLoss)
        $g_hHudSandTimer = TimerInit()
    EndIf

    If $g_fHudHourglassTweenMs >= 0 Then
        $g_fHudHourglassTweenMs += $fDeltaMs
        Local $fT = $g_fHudHourglassTweenMs / $HGL_ANIM_MS
        If $fT >= 1 Then
            $g_fHudDisplayedTurnElapsed = $g_fHudHourglassToTurn
            $g_fHudHourglassTweenMs = -1
        Else
            $g_fHudDisplayedTurnElapsed = $g_fHudHourglassFromTurn + _
                    ($g_fHudHourglassToTurn - $g_fHudHourglassFromTurn) * Hourglass_LevelCurve($fT, $g_bHudHourglassRelaunched)
        EndIf
    EndIf

    If $g_fHudFallMs >= 0 Then
        $g_fHudFallMs += $fDeltaMs
        If $g_fHudFallMs >= $HGL_ANIM_MS Then $g_fHudFallMs = -1
    EndIf

    If $g_hHudSandTimer = 0 Or TimerDiff($g_hHudSandTimer) < $g_iHudSandDelayMs Then Return
    $g_hHudSandTimer = 0
    Hud_PlayHourglassSand()
EndFunc

; Seme les grains de fx.sand (Fx.hx l. 706) dans le filet du sablier, en pixels design
; du HUD. Ils ne passent PAS par le moteur de particules : sa couche est composee
; par-dessus tout le HUD, et le sable doit couler derriere le verre (hudOver.png). Le
; HUD les simule et les dessine lui-meme (Hud_UpdateSandGrains, Render_DrawHudSand),
; selon la recette de l'original :
;   new Particle(x + rnd(0,1,true), y + rnd(0,1,true) - 19); drawBox(1,1, col, rnd(0.2,0.4));
;   gy = rnd(0.03,0.05); delay = i*2 + rnd(0,8); life = 35; bounce = 0.1;
;   onBounce : dx = rnd(0.1,0.3,true); dy = rnd(0.1,0.3); groundY = y; gy = 0;
; Geometrie de l'original (HourglassRules.au3) : naissance sous le goulot, premier sol
; = haut du tas du bas tel qu'il est a cet instant du tween (_bottom.y lu au tir),
; puis, apres le rebond, le fond du bulbe (groundY = y) : les grains glissent jusqu'a
; s'eteindre.
Func Hud_PlayHourglassSand()
    If Not HudOrbFx_IsActive() Or Anim_IsMuted() Then Return
    Local $iTurnMax = $g_tScene[$SCENE_TURN_MAX]
    If $iTurnMax <= 0 Then Return
    Local $fGroundY = Hourglass_GrainGroundY(Hourglass_Ratio($g_fHudDisplayedTurnElapsed, $iTurnMax))

    Local $iBase = UBound($g_aHudSandGrains)
    ReDim $g_aHudSandGrains[$iBase + $CFG_SAND_COUNT][$HUD_SAND_COLS]
    For $i = 0 To $CFG_SAND_COUNT - 1
        Local $r = $iBase + $i
        $g_aHudSandGrains[$r][$HUD_SAND_X] = $HGL_GRAIN_X + Utils_Rnd(0, $CFG_SAND_JITTER, True)
        $g_aHudSandGrains[$r][$HUD_SAND_Y] = $HGL_GRAIN_Y + Utils_Rnd(0, $CFG_SAND_JITTER, True)
        $g_aHudSandGrains[$r][$HUD_SAND_DX] = 0
        $g_aHudSandGrains[$r][$HUD_SAND_DY] = 0
        $g_aHudSandGrains[$r][$HUD_SAND_GY] = Random($CFG_SAND_GY_MIN, $CFG_SAND_GY_MAX)
        $g_aHudSandGrains[$r][$HUD_SAND_GROUND] = $fGroundY
        $g_aHudSandGrains[$r][$HUD_SAND_REST] = $HGL_GRAIN_REST_Y
        $g_aHudSandGrains[$r][$HUD_SAND_BOX_ALPHA] = Random($CFG_SAND_ALPHA_MIN, $CFG_SAND_ALPHA_MAX)
        $g_aHudSandGrains[$r][$HUD_SAND_LIFE] = $CFG_SAND_LIFE
        $g_aHudSandGrains[$r][$HUD_SAND_ALPHA] = 1
        $g_aHudSandGrains[$r][$HUD_SAND_DELAY] = $i * $CFG_SAND_DELAY_STEP + Random(0, $CFG_SAND_DELAY_RND)
    Next
EndFunc

; Une passe de simulation des grains, a la base de temps de Flash (comme le moteur de
; particules : gravite, mouvement, puis collision avec le sol), et leur disparition :
; vie epuisee, l'alpha fond de $CFG_FADE_OUT_SPEED par frame.
Func Hud_UpdateSandGrains($fDeltaMs)
    If UBound($g_aHudSandGrains) = 0 Then Return
    Local $fStep = $fDeltaMs / $CFG_SIM_STEP_MS
    If $fStep > $CFG_MAX_STEP Then $fStep = $CFG_MAX_STEP

    Local $iWrite = 0
    For $i = 0 To UBound($g_aHudSandGrains) - 1
        Local $bAlive = True
        If $g_aHudSandGrains[$i][$HUD_SAND_DELAY] > 0 Then
            $g_aHudSandGrains[$i][$HUD_SAND_DELAY] -= $fStep
        Else
            If $g_aHudSandGrains[$i][$HUD_SAND_LIFE] > 0 Then
                $g_aHudSandGrains[$i][$HUD_SAND_LIFE] -= $fStep
            Else
                $g_aHudSandGrains[$i][$HUD_SAND_ALPHA] -= $CFG_FADE_OUT_SPEED * $fStep
                If $g_aHudSandGrains[$i][$HUD_SAND_ALPHA] <= 0 Then $bAlive = False
            EndIf
            Local $fDY = $g_aHudSandGrains[$i][$HUD_SAND_DY] + $g_aHudSandGrains[$i][$HUD_SAND_GY] * $fStep
            Local $fDX = $g_aHudSandGrains[$i][$HUD_SAND_DX]
            Local $fY = $g_aHudSandGrains[$i][$HUD_SAND_Y] + $fDY * $fStep
            $g_aHudSandGrains[$i][$HUD_SAND_X] += $fDX * $fStep
            If $fDY > 0 And $fY >= $g_aHudSandGrains[$i][$HUD_SAND_GROUND] Then
                ; Rebond nu (un pixel au-dessus du sol), aussitot ecrase par onBounce.
                $fY = $g_aHudSandGrains[$i][$HUD_SAND_GROUND] - 1
                $fDY = Random($CFG_SAND_BOUNCE_DY_MIN, $CFG_SAND_BOUNCE_DY_MAX)
                $g_aHudSandGrains[$i][$HUD_SAND_DX] = Utils_Rnd($CFG_SAND_BOUNCE_DX_MIN, $CFG_SAND_BOUNCE_DX_MAX, True)
                $g_aHudSandGrains[$i][$HUD_SAND_GROUND] = $g_aHudSandGrains[$i][$HUD_SAND_REST]
                $g_aHudSandGrains[$i][$HUD_SAND_GY] = 0
            EndIf
            $g_aHudSandGrains[$i][$HUD_SAND_Y] = $fY
            $g_aHudSandGrains[$i][$HUD_SAND_DY] = $fDY
        EndIf
        If Not $bAlive Then ContinueLoop
        If $iWrite <> $i Then
            For $c = 0 To $HUD_SAND_COLS - 1
                $g_aHudSandGrains[$iWrite][$c] = $g_aHudSandGrains[$i][$c]
            Next
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aHudSandGrains[$iWrite][$HUD_SAND_COLS]
EndFunc

;--- Sable derriere le verre du sablier ---------------------------------------
;
; Le cache du HUD est un seul bitmap, verre (hudOver.png) compris. Tant que des grains
; coulent, le rectangle du sablier est recompose a part : le cache sans ce rectangle,
; puis la couche du dessous (ce que le cache contenait avant hudOver.png), les grains,
; et la couche du dessus (hudOver.png et le compteur de tours). Les deux couches sont
; cuites avec le cache : la frame ne fait que des blits.

; Rectangle du sablier dans le cache, en pixels logiques.
Func Render_GetHudSandCropRect(ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    $iX = Render_HudScaledOffset($HUD_SAND_CROP_X)
    $iY = Render_HudScaledOffset($HUD_SAND_CROP_Y)
    $iW = Render_HudScaled($HUD_SAND_CROP_W)
    $iH = Render_HudScaled($HUD_SAND_CROP_H)
EndFunc

Func Render_EnsureHudSandCrops()
    If $g_hHudSandUnderBitmap <> 0 And $g_hHudSandOverBitmap <> 0 Then Return True
    Render_DisposeHudSandCrops()
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    Render_GetHudSandCropRect($iX, $iY, $iW, $iH)
    $g_hHudSandUnderBitmap = Render_CreateOffscreenBitmap($iW, $iH, $g_hHudSandUnderGfx)
    $g_hHudSandOverBitmap = Render_CreateOffscreenBitmap($iW, $iH, $g_hHudSandOverGfx)
    Render_RegisterDisposer("Render_DisposeHudSandCrops")
    If $g_hHudSandUnderBitmap = 0 Or $g_hHudSandOverBitmap = 0 Then
        Render_DisposeHudSandCrops()
        Return False
    EndIf
    Render_ConfigurePixelArtGraphics($g_hHudSandUnderGfx, False)
    Render_ConfigurePixelArtGraphics($g_hHudSandOverGfx, False)
    Return True
EndFunc

Func Render_DisposeHudSandCrops()
    If $g_hHudSandUnderGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hHudSandUnderGfx)
    If $g_hHudSandUnderBitmap <> 0 Then _GDIPlus_BitmapDispose($g_hHudSandUnderBitmap)
    If $g_hHudSandOverGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hHudSandOverGfx)
    If $g_hHudSandOverBitmap <> 0 Then _GDIPlus_BitmapDispose($g_hHudSandOverBitmap)
    $g_hHudSandUnderGfx = 0
    $g_hHudSandUnderBitmap = 0
    $g_hHudSandOverGfx = 0
    $g_hHudSandOverBitmap = 0
EndFunc

; Appelee par Render_RebuildHudCache juste AVANT hudOver.png : la couche du dessous est
; le rectangle du cache tel qu'il est a cet instant.
Func Render_CaptureHudSandUnder()
    If Not Render_EnsureHudSandCrops() Then Return
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    Render_GetHudSandCropRect($iX, $iY, $iW, $iH)
    Layer_FlushGraphics($g_hHudGraphics)
    _GDIPlus_GraphicsClear($g_hHudSandUnderGfx, 0x00000000)
    _GDIPlus_GraphicsDrawImageRectRect($g_hHudSandUnderGfx, $g_hHudBitmap, $iX, $iY, $iW, $iH, 0, 0, $iW, $iH)
EndFunc

; Appelee par Render_RebuildHudCache une fois le cache fini : la couche du dessus,
; hudOver.png et le compteur de tours, tels que le cache les pose dans le rectangle.
Func Render_BuildHudSandOver()
    If Not Render_EnsureHudSandCrops() Then Return
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    Render_GetHudSandCropRect($iX, $iY, $iW, $iH)
    _GDIPlus_GraphicsClear($g_hHudSandOverGfx, 0x00000000)
    _GDIPlus_GraphicsResetTransform($g_hHudSandOverGfx)
    _GDIPlus_GraphicsTranslateTransform($g_hHudSandOverGfx, -$iX, -$iY)
    Render_DrawAssetScreenToGraphics($g_hHudSandOverGfx, $ASSET_HUD_OVER, 0, 0, $HUD_LOGICAL_SCALE)
    Render_DrawHudCountersToGraphics($g_hHudSandOverGfx, 0)
    _GDIPlus_GraphicsResetTransform($g_hHudSandOverGfx)
EndFunc

; Le cache du HUD avec le filet et les grains derriere le verre du sablier. Faux quand
; il n'y a rien a composer : l'appelant dessine alors le cache d'un bloc.
Func Render_DrawHudWithSand($iHudY)
    If UBound($g_aHudSandGrains) = 0 And $g_fHudFallMs < 0 Then Return False
    If $g_hHudSandUnderBitmap = 0 Or $g_hHudSandOverBitmap = 0 Then Return False

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iCacheW = _GDIPlus_ImageGetWidth($g_hHudBitmap)
    Local $iCacheH = _GDIPlus_ImageGetHeight($g_hHudBitmap)
    Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
    Render_GetHudSandCropRect($iX, $iY, $iW, $iH)
    If $iY + $iH > $iCacheH Then $iH = $iCacheH - $iY

    ; Le cache, sans le rectangle du sablier : au-dessus, a gauche, a droite, en dessous.
    Render_DrawHudCachePart($hGfx, 0, 0, $iCacheW, $iY, $iHudY)
    Render_DrawHudCachePart($hGfx, 0, $iY, $iX, $iH, $iHudY)
    Render_DrawHudCachePart($hGfx, $iX + $iW, $iY, $iCacheW - $iX - $iW, $iH, $iHudY)
    Render_DrawHudCachePart($hGfx, 0, $iY + $iH, $iCacheW, $iCacheH - $iY - $iH, $iHudY)

    _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_hHudSandUnderBitmap, 0, 0, $iW, $iH, $iX, $iHudY + $iY, $iW, $iH)
    Render_DrawHudSandFall($hGfx, $iHudY)
    Render_DrawHudSandGrains($hGfx, $iHudY)
    _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_hHudSandOverBitmap, 0, 0, $iW, $iH, $iX, $iHudY + $iY, $iW, $iH)
    Return True
EndFunc

Func Render_DrawHudCachePart($hGfx, $iSrcX, $iSrcY, $iW, $iH, $iHudY)
    If $iW <= 0 Or $iH <= 0 Then Return
    _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_hHudBitmap, $iSrcX, $iSrcY, $iW, $iH, $iSrcX, $iHudY + $iSrcY, $iW, $iH)
EndFunc

; Le filet (_fall, issue #1185) : barre AP_TXT_COLOR sous le goulot, sur le sable et
; sous les grains, 3 px puis 2 px de large au rythme de son clip, alpha et largeur
; animes par setTime (TLoop ; en gain, la largeur se referme en TEaseIn).
Func Render_DrawHudSandFall($hGfx, $iHudY)
    If $g_fHudFallMs < 0 Then Return
    Local $fT = $g_fHudFallMs / $HGL_ANIM_MS
    Local $iA = Int(Hourglass_FallAlpha($fT) * 255)
    If $iA <= 0 Then Return
    If $iA > 255 Then $iA = 255
    Local $fHalfW = Hourglass_FallWidth($g_fHudFallMs) * Hourglass_FallScaleX($g_bHudFallLoss, $fT) / 2
    Local $iLeft = Render_HudRoundOffset($HGL_FALL_X - $fHalfW)
    Local $iRight = Render_HudRoundOffset($HGL_FALL_X + $fHalfW)
    If $iRight <= $iLeft Then Return
    Local $iTop = $iHudY + Render_HudScaledOffset($HGL_FALL_TOP_Y)
    Local $iBottom = $iHudY + Render_HudScaledOffset($HGL_FALL_BOTTOM_Y)
    _GDIPlus_GraphicsFillRect($hGfx, $iLeft, $iTop, $iRight - $iLeft, $iBottom - $iTop, _
            Render_GetSolidBrush(BitOR(BitShift($iA, -24), $CFG_TS_AP_COLOR)))
EndFunc

; Les grains : drawBox(1,1, AP_TXT_COLOR, alpha), un pixel design chacun, en blend
; NORMAL comme dans l'original (registerInto(mc, p, BlendMode.NORMAL)).
Func Render_DrawHudSandGrains($hGfx, $iHudY)
    Local $iSize = Render_HudScaled(1)
    For $i = 0 To UBound($g_aHudSandGrains) - 1
        If $g_aHudSandGrains[$i][$HUD_SAND_DELAY] > 0 Then ContinueLoop
        Local $fAlpha = $g_aHudSandGrains[$i][$HUD_SAND_BOX_ALPHA] * $g_aHudSandGrains[$i][$HUD_SAND_ALPHA]
        Local $iA = Int($fAlpha * 255)
        If $iA <= 0 Then ContinueLoop
        Local $iArgb = BitOR(BitShift($iA, -24), $CFG_TS_AP_COLOR)
        _GDIPlus_GraphicsFillRect($hGfx, Render_HudScaledOffset(Int($g_aHudSandGrains[$i][$HUD_SAND_X])), _
                $iHudY + Render_HudScaledOffset(Int($g_aHudSandGrains[$i][$HUD_SAND_Y])), $iSize, $iSize, _
                Render_GetSolidBrush($iArgb))
    Next
EndFunc

Func Hud_UpdateHover($iMouseX, $iMouseY)
    Hud_ResolveHover($iMouseX, $iMouseY)
    ; Le halo de l'objet livre s'eteint quand la souris quitte son icone (le
    ; MOUSE_OUT de l'original, issue #1211).
    HudItemHighlight_TrackHover($g_iHudHoverType, $g_iHudHoverIndex)
EndFunc

Func Hud_ResolveHover($iMouseX, $iMouseY)
    If Hud_AreInteractionsLocked() Then
        $g_iHudHoverType = $HUD_SLOT_NONE
        $g_iHudHoverIndex = -1
        Return
    EndIf
    If $iMouseY < $g_tEngine[$ENGINE_HUD_TOP] Then
        $g_iHudHoverType = $HUD_SLOT_NONE
        $g_iHudHoverIndex = -1
        Return
    EndIf

    Local $iType = $HUD_SLOT_NONE
    Local $iIndex = -1
    If Hud_FindSlotAt($iMouseX, $iMouseY, $iType, $iIndex) Then
        $g_iHudHoverType = $iType
        $g_iHudHoverIndex = $iIndex
        Return
    EndIf

    $g_iHudHoverType = $HUD_SLOT_NONE
    $g_iHudHoverIndex = -1
EndFunc

Func Hud_HandleLeftClick($iMouseX, $iMouseY)
    If $iMouseY < $g_tEngine[$ENGINE_HUD_TOP] Then
        Return False
    EndIf

    Local $iType = $HUD_SLOT_NONE
    Local $iIndex = -1
    If Not Hud_FindSlotAt($iMouseX, $iMouseY, $iType, $iIndex) Then
        Return False
    EndIf
    If Hud_AreInteractionsLocked() Then
        Return True
    EndIf
    If $iType = $HUD_SLOT_SKILL_ADD Then
        ; « Plus de choix » se paie en budget (issue #1198) : popup de
        ; confirmation au premier achat du cours, achat direct ensuite.
        If Skills_IsHudAddSlotUsable() Then
            Return Skills_RequestMoreChoices()
        EndIf
        Return True
    EndIf
    If $iType = $HUD_SLOT_ITEM And $iIndex >= 0 And $iIndex < 3 And Scene_GetProfItemCount($iIndex) <= 0 Then
        If Scene_IsSchool() Then
            Return BuyPopup_Open($iIndex)
        EndIf
        ; Hors classe aussi, un objet vide s'achete au clic (issue #1198), meme
        ; l'eponge et le twinoide qui ne s'y utilisent pas. Pas de livreur hors
        ; classe : les objets sont credites tout de suite. En arret maladie,
        ; rien ne s'achete.
        If Scene_IsRestRoom() And Not Mission_IsCurrentSceneSickLeave() Then
            Return BuyPopup_Open($iIndex)
        EndIf
    EndIf
    ; Hors classe, l'eponge et le twinoide ne sont pas grises mais restent
    ; inutilisables : le clic ouvre l'overlay d'erreur et est consomme, il ne
    ; tombe plus sur le decor derriere le HUD (issue #1125).
    If Scene_IsRestRoom() And $iType = $HUD_SLOT_ITEM And $iIndex > 0 Then
        ErrorOverlay_Show("_Err_CantUseObjectHere")
        Return True
    EndIf
    ; Hors classe, les slots d'action sont les assistants proposes puis le bouton
    ; « Changer les assistants » : le clic ouvre la popup d'achat (issue #1198).
    ; Traite avant le test de disponibilite : une fois un assistant engage, ces
    ; slots ne sont plus disponibles, mais le clic doit rester consomme.
    If Scene_IsRestRoom() And $iType = $HUD_SLOT_ACTION Then
        Return StaffRoom_HandleActionSlotClick($iIndex)
    EndIf
    If Not Hud_IsSlotAvailable($iType, $iIndex) Then
        Return False
    EndIf

    If $iType = $HUD_SLOT_ITEM And $iIndex = 2 Then
        Return Teacher_StartPillAnimation()
    EndIf
    If $iType = $HUD_SLOT_ITEM And $iIndex = 0 Then
        Return Teacher_StartDrinkAnimation()
    EndIf
    If $iType = $HUD_SLOT_SKILL Then
        Local $iHudSkillId = Skills_GetHudSlotSkillId($iIndex)
        If Skills_IsDebugAttackSlotIndex($iIndex) And DebugAttackPicker_IsAwaitingStudent() Then
            ; Slot debug (US #1016) : une attaque attend son lanceur, un re-clic
            ; sur le slot annule -- on laisse la bascule ci-dessous s'en charger
            ; plutot que de rouvrir le selecteur.
        ElseIf Not Skills_IsStudentClickTargetRequired($iHudSkillId) Then
            Return Skills_TryUseHudSlot($iIndex)
        EndIf
    EndIf
    If $iType = $HUD_SLOT_ACTION And Scene_IsSchool() Then
        Local $iActionSkillId = Skills_GetHudActionSlotSkillId($iIndex)
        If $iActionSkillId >= 0 And Not Skills_IsSelectedHudActionSkillAwaitingStudentTarget() And Not Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
            If Not Skills_IsStudentClickTargetRequired($iActionSkillId) And _
                    Not SkillsModel_TargetRequiresTwoStudents(Skills_GetSkillTargetType($iActionSkillId)) Then
                Return Skills_TryUseHudActionSlot($iIndex)
            EndIf
        EndIf
    EndIf

    If $g_iHudSelectedType = $iType And $g_iHudSelectedIndex = $iIndex Then
        ; SFX : le skill en attente de cible est annule par un re-clic sur son
        ; slot. Les Hud_ClearSelection() automatiques (fin de tour, skill
        ; consomme, slot devenu indisponible) restent muets.
        Local $bWasAwaitingTarget = (Skills_IsSelectedHudSkillAwaitingStudentTarget() _
                Or Skills_IsSelectedHudActionSkillAwaitingStudentTarget() _
                Or Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() _
                Or Hud_IsSpongeSelected())
        Hud_ClearSelection()
        If $bWasAwaitingTarget Then
            ; onClickAction (Manager.hx l. 3977) : SBANK.cancel().play(0.5).
            Sound_PlaySfxEx("assets/sounds/sfx/74__SFX_cancel.wav", 0.5)
        EndIf
    Else
        $g_iHudSelectedType = $iType
        $g_iHudSelectedIndex = $iIndex
        ; Tutoriel (issue #1204) : choix de « Changement de place » (l. 4015).
        If Hud_IsSwapActionSelected() Then Tutorial_OnSwapSelected($iIndex)
        If Hud_IsSwapActionSelected() Or Hud_IsSeatActionSelected() Or Hud_IsColumnActionSelected() Or Hud_IsRowActionSelected() Then
            $g_tScene[$SCENE_SELECTION_MODE] = 1
        Else
            $g_tScene[$SCENE_SELECTION_MODE] = 0
            Student_ClearActiveGlowSelection()
        EndIf
        ; SFX : un skill (ou l'eponge, issue #1175) vient d'etre selectionne et
        ; attend sa cible.
        If Skills_IsSelectedHudSkillAwaitingStudentTarget() _
                Or Skills_IsSelectedHudActionSkillAwaitingStudentTarget() _
                Or Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() _
                Or Hud_IsSpongeSelected() Then
            Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        EndIf
    EndIf

    Return True
EndFunc

; L'eponge est selectionnee et attend l'eleve vise (seul objet a cible).
Func Hud_IsSpongeSelected()
    Return ($g_iHudSelectedType = $HUD_SLOT_ITEM And $g_iHudSelectedIndex = 1)
EndFunc

Func Hud_ClearSelection()
    $g_iHudSelectedType = $HUD_SLOT_NONE
    $g_iHudSelectedIndex = -1
    $g_tScene[$SCENE_SELECTION_MODE] = 0
    Student_ClearActiveGlowSelection()
    ; Slot debug (US #1016) : l'attaque choisie mais pas encore lancee part avec
    ; la selection (re-clic sur le slot, fin de tour, slot devenu indisponible).
    DebugAttackPicker_ClearPendingAttack()
EndFunc

; Abandonne l'action en attente de cible, avec le son de l'original (issue
; #1344) : un clic gauche qui ne tombe sur aucune cible ni aucun decor cliquable
; (onClick, Manager.hx l. 3857) et un clic droit hors de tout eleve
; (onRightClick, l. 3669) font « SBANK.cancel().play(0.5); cancelAction(); ».
; Renvoie True si une action attendait.
Func Hud_CancelPendingAction()
    If $g_iHudSelectedType = $HUD_SLOT_NONE Then
        Return False
    EndIf
    Hud_ClearSelection()
    Sound_PlaySfxEx("assets/sounds/sfx/74__SFX_cancel.wav", 0.5)
    Return True
EndFunc

Func Hud_AreInteractionsLocked()
    Return (Hud_IsTeacherLockingActions() Or ($g_tScene[$SCENE_PROF_RESTING] And $g_tScene[$SCENE_PROF_REST_TIMER] <> 0) Or _
            ($g_tScene[$SCENE_PROF_ACTION_PHASE] <> $TEACHER_ACTION_PHASE_NONE) Or SkillRoulette_IsLockingHud() Or _
            SkillRoulette_IsSlotActive() Or _
            $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Or Skills_IsAwaitingNextTurnHand() Or _
            $g_iScenePendingTurnDelta > 0 Or BuyPopup_IsOpen())
EndFunc

; (La popup d'achat bloque aussi : query() de l'original pose lockActions = true
; et desactive la barre d'actions tant qu'elle est ouverte.)

; James occupe par une mise en scene qui bloque les actions. Le geste de « Plus
; de choix » n'en est pas : les actions se debloquent des que les nouvelles
; apparaissent (SceneScore_StartMoreSlots).
Func Hud_IsTeacherLockingActions()
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_NONE Then Return True
    If Not TeacherCutscene_IsActive() Then Return False
    Return Not SceneScore_IsMoreSlotsScene()
EndFunc

Func Hud_IsSlotSelected($iType, $iIndex)
    ; L'assistant choisi reste dessine en couche de base (grise via
    ; Hud_ShouldDrawInteractiveSlotGrayscale), il ne doit donc pas etre traite
    ; comme un slot "selectionne" (qui serait masque de la base).
    Return ($g_iHudSelectedType = $iType And $g_iHudSelectedIndex = $iIndex)
EndFunc

Func Hud_IsSwapActionSelected()
    If Scene_IsRestRoom() Then
        Return False
    EndIf
    If $g_iHudSelectedType <> $HUD_SLOT_ACTION Then
        Return False
    EndIf

    Local $iSkillId = Skills_GetHudActionSlotSkillId($g_iHudSelectedIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return (StringLower(String(Skills_GetSkillLogicKey($iSkillId))) = "swap_students")
EndFunc

; Action qui vise une PLACE, occupee ou non (« Déménageur », issue #1212) : les
; places vides s'affichent et se cliquent comme pour un changement de place.
Func Hud_IsSeatActionSelected()
    If Scene_IsRestRoom() Then
        Return False
    EndIf
    If $g_iHudSelectedType <> $HUD_SLOT_ACTION Then
        Return False
    EndIf

    Local $iSkillId = Skills_GetHudActionSlotSkillId($g_iHudSelectedIndex)
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_IsSeatTargetRequired($iSkillId)
EndFunc

; Skill du slot HUD selectionne, quel que soit le type de slot (-1 si aucun, ou
; hors classe). Les modes de ciblage "bande" (colonne #750, rangee #844) partent
; tous les deux de la.
Func Hud_GetSelectedSlotSkillId()
    If Scene_IsRestRoom() Then
        Return -1
    EndIf

    If $g_iHudSelectedType = $HUD_SLOT_SKILL Then
        Return Skills_GetHudSlotSkillId($g_iHudSelectedIndex)
    EndIf
    If $g_iHudSelectedType = $HUD_SLOT_ACTION Then
        Return Skills_GetHudActionSlotSkillId($g_iHudSelectedIndex)
    EndIf

    Return -1
EndFunc

Func Hud_IsColumnActionSelected()
    Local $iSkillId = Hud_GetSelectedSlotSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_IsColumnTargetRequired($iSkillId)
EndFunc

Func Hud_IsRowActionSelected()
    Local $iSkillId = Hud_GetSelectedSlotSkillId()
    If $iSkillId < 0 Then
        Return False
    EndIf

    Return Skills_IsRowTargetRequired($iSkillId)
EndFunc

Func Hud_ResetTurnItemUsage()
    For $i = 0 To UBound($g_aProfItemUsedThisTurn) - 1
        $g_aProfItemUsedThisTurn[$i] = 0
    Next
EndFunc

Func Hud_ValidateSelection()
    If $g_iHudSelectedType = $HUD_SLOT_NONE Then
        Return
    EndIf
    If Not Hud_IsSlotAvailable($g_iHudSelectedType, $g_iHudSelectedIndex) Then
        Hud_ClearSelection()
    EndIf
EndFunc

Func Hud_GetSkillRowMetrics(ByRef $iTopRowX, ByRef $iTopRowY, ByRef $iSlotWidth, ByRef $iSlotHeight, ByRef $iSlotStep, ByRef $iVisibleSkillCount)
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iAddSlotCount = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()

    $iVisibleSkillCount = 0
    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iVisibleSkillCount += 1
        EndIf
    Next

    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        $iAddSlotCount = 1
    EndIf

    Local $iSlotCount = $iVisibleSkillCount + $iAddSlotCount
    Local $iRowWidth = 0
    If $iSlotCount > 0 Then
        $iRowWidth = ($iSlotCount * $iSlotSize) + (($iSlotCount - 1) * $iSlotGap)
    EndIf

    $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
    $iTopRowY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled(31.5)
    $iSlotWidth = Render_HudScaled($iSlotSize)
    $iSlotHeight = Render_HudScaled($iSlotSize)
    $iSlotStep = Render_HudScaled($iSlotSize + $iSlotGap)
EndFunc

Func Hud_FindSkillSlotAt($iMouseX, $iMouseY, ByRef $iType, ByRef $iIndex)
    Local $iTopRowX = 0
    Local $iTopRowY = 0
    Local $iSlotWidth = 0
    Local $iSlotHeight = 0
    Local $iSlotStep = 0
    Local $iVisibleSkillCount = 0
    Hud_GetSkillRowMetrics($iTopRowX, $iTopRowY, $iSlotWidth, $iSlotHeight, $iSlotStep, $iVisibleSkillCount)

    If $iSlotWidth < 1 Or $iSlotHeight < 1 Then
        Return False
    EndIf
    If $iMouseY < $iTopRowY Or $iMouseY > ($iTopRowY + $iSlotHeight) Then
        Return False
    EndIf

    Local $iBaseSlotX = Render_HudScaled($iTopRowX) + 1
    Local $iDrawOrder = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()
    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) < 0 Then
            ContinueLoop
        EndIf

        Local $iSlotX = $iBaseSlotX + ($iDrawOrder * $iSlotStep)
        If $iMouseX >= $iSlotX And $iMouseX <= ($iSlotX + $iSlotWidth) Then
            $iType = $HUD_SLOT_SKILL
            $iIndex = $i
            Return True
        EndIf
        $iDrawOrder += 1
    Next

    If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
        Local $iAddSlotX = $iBaseSlotX + ($iVisibleSkillCount * $iSlotStep)
        If $iMouseX >= $iAddSlotX And $iMouseX <= ($iAddSlotX + $iSlotWidth) Then
            $iType = $HUD_SLOT_SKILL_ADD
            $iIndex = 0
            Return True
        EndIf
    EndIf

    Return False
EndFunc

Func Hud_FindSlotAt($iMouseX, $iMouseY, ByRef $iType, ByRef $iIndex)
    Local $iX = 0
    Local $iY = 0
    Local $iWidth = 0
    Local $iHeight = 0

    If Hud_FindSkillSlotAt($iMouseX, $iMouseY, $iType, $iIndex) Then
        Return True
    EndIf

    For $i = 0 To 2
        Hud_GetSlotRect($HUD_SLOT_ITEM, $i, $iX, $iY, $iWidth, $iHeight)
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iWidth, $iY + $iHeight) Then
            $iType = $HUD_SLOT_ITEM
            $iIndex = $i
            Return True
        EndIf
    Next

    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Hud_GetSlotAsset($HUD_SLOT_ACTION, $i) < 0 Then
            ContinueLoop
        EndIf
        Hud_GetSlotRect($HUD_SLOT_ACTION, $i, $iX, $iY, $iWidth, $iHeight)
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iWidth, $iY + $iHeight) Then
            $iType = $HUD_SLOT_ACTION
            $iIndex = $i
            Return True
        EndIf
    Next

    Return False
EndFunc

Func Hud_GetSlotRect($iType, $iIndex, ByRef $iX, ByRef $iY, ByRef $iWidth, ByRef $iHeight)
    $iWidth = Render_HudScaled(20)
    $iHeight = Render_HudScaled(20)
    Local $iTopRowY = 31.5
    Local $iBottomRowX = Hud_GetBottomRowX()
    Local $iBottomRowY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    Local $iHudCenterX = 170
    Local $iDrawOrder = 0
    Local $iSkillCount = 0
    Local $iAddSlotCount = 0
    Local $iRowWidth = 0
    Local $iTopRowX = 0

    Switch $iType
        Case $HUD_SLOT_SKILL
            $iDrawOrder = Hud_GetSkillDrawOrder($iIndex)
            $iSkillCount = Hud_GetVisibleSkillCount()
            If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) >= 0 Then
                $iAddSlotCount = 1
            EndIf
            $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
            $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
            $iX = Render_HudScaled($iTopRowX + ($iDrawOrder * ($iSlotSize + $iSlotGap))) + 1
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iTopRowY)

        Case $HUD_SLOT_SKILL_ADD
            If Hud_GetSlotAsset($HUD_SLOT_SKILL_ADD, 0) < 0 Then
                $iX = -1000
                $iY = -1000
                Return
            EndIf
            $iSkillCount = Hud_GetVisibleSkillCount()
            $iAddSlotCount = 1
            $iRowWidth = (($iSkillCount + $iAddSlotCount) * $iSlotSize) + (($iSkillCount + $iAddSlotCount - 1) * $iSlotGap)
            $iTopRowX = $iHudCenterX - ($iRowWidth / 2)
            $iX = Render_HudScaled($iTopRowX + ($iSkillCount * ($iSlotSize + $iSlotGap))) + 1
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iTopRowY)

        Case $HUD_SLOT_ITEM
            $iX = Render_HudScaled($iBottomRowX + ($iIndex * ($iSlotSize + $iSlotGap)))
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iBottomRowY)

        Case $HUD_SLOT_ACTION
            $iX = Render_HudScaled($iBottomRowX + (($iIndex + 3) * ($iSlotSize + $iSlotGap)))
            $iY = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaled($iBottomRowY)

        Case Else
            $iX = -1000
            $iY = -1000
    EndSwitch
EndFunc

Func Hud_GetVisibleSkillCount()
    Local $iCount = 0
    Local $iProfSkillCount = Hud_GetSkillSlotCount()

    For $i = 0 To $iProfSkillCount - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iCount += 1
        EndIf
    Next

    Return $iCount
EndFunc

Func Hud_GetSkillDrawOrder($iSkillSlotIndex)
    Local $iDrawOrder = 0
    For $i = 0 To $iSkillSlotIndex - 1
        If Hud_GetSlotAsset($HUD_SLOT_SKILL, $i) >= 0 Then
            $iDrawOrder += 1
        EndIf
    Next
    Return $iDrawOrder
EndFunc

Func Hud_GetSlotAsset($iType, $iIndex)
    Switch $iType
        Case $HUD_SLOT_SKILL
            Return Skills_GetHudSlotAsset($iIndex)

        Case $HUD_SLOT_ITEM
            Local $aItemIcons[3] = [Teacher_GetDrinkHudAsset(), $ASSET_HUD_ITEM_EPONGE, $ASSET_HUD_ITEM_TWINOIDE]
            If $iIndex < 0 Or $iIndex >= UBound($aItemIcons) Then
                Return -1
            EndIf
            Return $aItemIcons[$iIndex]

        Case $HUD_SLOT_ACTION
            If Scene_IsRestRoom() Then
                ; Dernier slot : « Changer les assistants », a l'icone « + » de
                ; « Plus de choix » (la meme image dans l'original).
                If StaffRoom_IsRerollSlot($iIndex) Then
                    Return ($g_aAssets[$ASSET_SKILL_ADD] <> 0) ? $ASSET_SKILL_ADD : -1
                EndIf
                ; Puis « Ouvrir un cadeau », tant qu'il en reste (issue #1271).
                If XmasGift_IsSlot($iIndex) Then
                    Return ($g_aAssets[$ASSET_HUD_ACTION_GIFT] <> 0) ? $ASSET_HUD_ACTION_GIFT : -1
                EndIf
                Return StaffRoom_GetAssistantAsset($iIndex)
            EndIf
            Return Skills_GetHudActionSlotAsset($iIndex)

        Case $HUD_SLOT_SKILL_ADD
            If Scene_IsRestRoom() Or $iIndex <> 0 Or $g_aAssets[$ASSET_SKILL_ADD] = 0 Then
                Return -1
            EndIf
            If Skills_GetHudAddSlotSkillId() < 0 Then
                Return -1
            EndIf
            Return $ASSET_SKILL_ADD
    EndSwitch

    Return -1
EndFunc

Func Hud_IsSlotAvailable($iType, $iIndex)
    If Hud_AreInteractionsLocked() Then
        Return False
    EndIf

    Local $iAsset = Hud_GetSlotAsset($iType, $iIndex)
    If $iAsset < 0 Or $g_aAssets[$iAsset] = 0 Then
        Return False
    EndIf

    Switch $iType
        Case $HUD_SLOT_SKILL
            Return Skills_IsHudSlotUsable($iIndex)
        Case $HUD_SLOT_SKILL_ADD
            Return Skills_IsHudAddSlotUsable()
        Case $HUD_SLOT_ITEM
            If $iIndex < 0 Or $iIndex >= 3 Then
                Return False
            EndIf
            If Scene_IsRestRoom() And $iIndex > 0 Then
                Return False
            EndIf
            If $g_aProfItemUsedThisTurn[$iIndex] <> 0 Then
                Return False
            EndIf
        Case $HUD_SLOT_ACTION
            If Scene_IsRestRoom() Then
                ; Le cadeau s'ouvre, assistant engage ou non (issue #1271).
                If XmasGift_IsSlot($iIndex) Then Return True
                ; Plus selectionnable une fois un assistant choisi.
                Return ($g_iStaffRoomSelectedAssistant < 0)
            EndIf
            Return Skills_IsHudActionSlotUsable($iIndex)
    EndSwitch

    Return True
EndFunc

Func Hud_ShouldDrawItemGrayscale($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aProfItemUsedThisTurn) Then
        Return False
    EndIf
    If Hud_AreInteractionsLocked() Then
        Return True
    EndIf
    If Scene_IsRestRoom() Then
        ; Arret maladie : rien n'est cliquable, les trois objets sont grises.
        If Mission_IsCurrentSceneSickLeave() Then
            Return True
        EndIf
        ; Hors classe, l'eponge et le twinoide restent en couleur : c'est le
        ; clic qui explique qu'ils ne servent pas ici (issue #1125).
        If $iIndex > 0 Then
            Return False
        EndIf
    EndIf
    If Scene_GetProfItemCount($iIndex) <= 0 Then
        Return False
    EndIf
    Return ($g_aProfItemUsedThisTurn[$iIndex] <> 0)
EndFunc

; Calcul brut de l'usabilite d'un slot skill/action/ajout : chaine
; Skills_ValidateUse complete (~0,5 ms). Toujours passer par
; Hud_IsSlotUsableCached en rendu par-frame (issue #565).
Func Hud_ComputeSlotUsable($iType, $iIndex)
    Switch $iType
        Case $HUD_SLOT_SKILL
            Return Skills_IsHudSlotUsable($iIndex)
        Case $HUD_SLOT_ACTION
            Return Skills_IsHudActionSlotUsable($iIndex)
        Case $HUD_SLOT_SKILL_ADD
            Return Skills_IsHudAddSlotUsable()
    EndSwitch
    Return False
EndFunc

; Usabilite memoisee d'un slot (issue #565) : le resultat ne change qu'avec
; l'etat de jeu (tour, main, budget, selection...), resume dans une cle
; scalaire bon marche ; un filet periodique force le recalcul au plus tard
; toutes les 12 frames pour rattraper tout etat non capture (meme tolerance
; que le cache de l'UI hors-jeu). Le memo ne sert qu'au VISUEL (grisaille,
; glow) : les clics revalident toujours via Skills_ValidateUse.
; Perime explicitement le memo d'usabilite des slots (issue #565/#737) : casse la
; cle scalaire, le prochain lecteur reconstruira tout. A appeler apres TOUTE
; mutation de la main / des bonus qui n'est pas deja couverte par un champ de la
; cle ci-dessous.
Func Hud_InvalidateSlotUsableCache()
    $g_iHudUsableKeySceneType = -999
EndFunc

Func Hud_IsSlotUsableCached($iType, $iIndex)
    ; Cle scalaire comparee champ par champ (issue #737) : l'ancienne cle chaine
    ; etait reconstruite a CHAQUE appel (10 Int() + 9 concatenations) avant meme
    ; de consulter le memo, alors que le memo existe justement pour eviter du
    ; travail. Le filet periodique compte desormais des FRAMES et non des appels.
    Local $iSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    Local $iTurnElapsed = Int($g_tScene[$SCENE_TURN_ELAPSED])
    Local $iHp = Int($g_tScene[$SCENE_PROF_HP])
    Local $iBudget = Int($g_tScene[$SCENE_PROF_BUDGET])
    Local $iPillCount = Int($g_tScene[$SCENE_PROF_PILL_COUNT])
    Local $iLocked = (Hud_AreInteractionsLocked() ? 1 : 0)

    If $iSceneType <> $g_iHudUsableKeySceneType Or _
            $iTurnElapsed <> $g_iHudUsableKeyTurnElapsed Or _
            $g_iProfSkillHandTurnMarker <> $g_iHudUsableKeyHandMarker Or _
            $g_iProfSkillTempBonus <> $g_iHudUsableKeyTempBonus Or _
            $iHp <> $g_iHudUsableKeyHp Or _
            $iBudget <> $g_iHudUsableKeyBudget Or _
            $iPillCount <> $g_iHudUsableKeyPillCount Or _
            $g_iHudSelectedType <> $g_iHudUsableKeySelectedType Or _
            $g_iHudSelectedIndex <> $g_iHudUsableKeySelectedIndex Or _
            $iLocked <> $g_iHudUsableKeyLocked Or _
            ($g_iEngineFrameId - $g_iHudUsableCacheFrame) >= 12 Then
        For $t = 0 To 3
            For $i = 0 To 11
                $g_aHudUsableCache[$t][$i] = -1
            Next
        Next
        $g_iHudUsableKeySceneType = $iSceneType
        $g_iHudUsableKeyTurnElapsed = $iTurnElapsed
        $g_iHudUsableKeyHandMarker = $g_iProfSkillHandTurnMarker
        $g_iHudUsableKeyTempBonus = $g_iProfSkillTempBonus
        $g_iHudUsableKeyHp = $iHp
        $g_iHudUsableKeyBudget = $iBudget
        $g_iHudUsableKeyPillCount = $iPillCount
        $g_iHudUsableKeySelectedType = $g_iHudSelectedType
        $g_iHudUsableKeySelectedIndex = $g_iHudSelectedIndex
        $g_iHudUsableKeyLocked = $iLocked
        $g_iHudUsableCacheFrame = $g_iEngineFrameId
    EndIf

    If $iType < 0 Or $iType > 3 Or $iIndex < 0 Or $iIndex > 11 Then
        Return Hud_ComputeSlotUsable($iType, $iIndex)
    EndIf

    If $g_aHudUsableCache[$iType][$iIndex] = -1 Then
        $g_aHudUsableCache[$iType][$iIndex] = (Hud_ComputeSlotUsable($iType, $iIndex) ? 1 : 0)
    EndIf
    Return ($g_aHudUsableCache[$iType][$iIndex] = 1)
EndFunc

Func Hud_ShouldDrawInteractiveSlotGrayscale($iType, $iIndex = -1)
    If Hud_AreInteractionsLocked() Then
        Return True
    EndIf
    If $iType = $HUD_SLOT_ITEM Then
        Return Hud_ShouldDrawItemGrayscale($iIndex)
    EndIf
    If $iType = $HUD_SLOT_SKILL And Not Scene_IsRestRoom() Then
        Return (Not Hud_IsSlotUsableCached($iType, $iIndex))
    EndIf
    ; Hors classe, seules les conditions d'usage de canDo grisent une action
    ; (arret-maladie au-dessus de la moitie du self-control, issue #1201).
    If $iType = $HUD_SLOT_SKILL Then
        Local $iSkillId = Skills_GetHudSlotSkillId($iIndex)
        Return ($iSkillId >= 0 And Not Skills_IsUseConditionMet($iSkillId))
    EndIf
    If $iType = $HUD_SLOT_ACTION Then
        If Scene_IsRestRoom() Then
            If XmasGift_IsSlot($iIndex) Then Return False
            ; Tous les assistants grises une fois un choix effectue.
            Return ($g_iStaffRoomSelectedAssistant >= 0)
        EndIf
        Return (Not Hud_IsSlotUsableCached($iType, $iIndex))
    EndIf
    If $iType = $HUD_SLOT_SKILL_ADD Then
        Return (Not Hud_IsSlotUsableCached($iType, 0))
    EndIf
    Return False
EndFunc

Func Hud_CanDrawSlotGlow($iType, $iIndex)
    If Hud_AreInteractionsLocked() Then
        Return False
    EndIf
    If Hud_GetSlotAsset($iType, $iIndex) < 0 Then
        Return False
    EndIf
    Return (Not Hud_ShouldDrawInteractiveSlotGrayscale($iType, $iIndex))
EndFunc

Func Hud_GetBottomItemIndex($iSlotX, $iSlotY)
    Local $iBaseX = Hud_GetBottomRowX()
    Local $iBaseY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    For $i = 0 To 2
        If Abs($iSlotX - ($iBaseX + ($i * ($iSlotSize + $iSlotGap)))) < 0.01 And Abs($iSlotY - $iBaseY) < 0.01 Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Nombre de slots d'action de la rangee basse du HUD : 2 en cours, et en
; inter-cours autant que d'assistants proposes (passif extra_assistant).
Func Hud_GetActionSlotCount()
    If Scene_IsRestRoom() Then
        ; Arret maladie (game over) : aucun assistant propose, comme les skills
        ; off-class deja masques (cf. Skills_GetOffClassSlotSkillId). Renvoyer 0
        ; retire les slots du dessin, du hit-test et du recentrage de la rangee.
        If Mission_IsCurrentSceneSickLeave() Then
            Return 0
        EndIf
        ; Les assistants proposes, puis le bouton « Changer les assistants »
        ; quand il y a des assistants a changer (issue #1198), puis « Ouvrir un
        ; cadeau » tant qu'il en reste (issue #1271).
        Local $iCount = UBound($g_aStaffRoomAssistantSlots)
        If StaffRoom_GetRerollSlotIndex() >= 0 Then $iCount += 1
        If XmasGift_GetSlotIndex() >= 0 Then $iCount += 1
        Return $iCount
    EndIf
    Return 2
EndFunc

; X (logique, avant Render_HudScaled) du 1er slot de la rangee basse du HUD.
; La rangee = 3 objets + N actions/assistants ; le bloc complet est recentre
; horizontalement quel que soit le nombre d'assistants (centre 170.5, qui
; reproduit l'ancrage 119.5 d'origine pour le cas 3 objets + 2 actions).
Func Hud_GetBottomRowX()
    Local $iSlotSize = 20
    Local $iSlotStep = $iSlotSize + 0.5
    Local $iTotalSlots = 3 + Hud_GetActionSlotCount()
    Local $iRowSpan = (($iTotalSlots - 1) * $iSlotStep) + $iSlotSize
    Return 170.5 - ($iRowSpan / 2)
EndFunc

Func Hud_GetBottomActionIndex($iSlotX, $iSlotY)
    Local $iBaseX = Hud_GetBottomRowX()
    Local $iBaseY = 54.5
    Local $iSlotSize = 20
    Local $iSlotGap = 0.5
    For $i = 0 To Hud_GetActionSlotCount() - 1
        If Abs($iSlotX - ($iBaseX + (($i + 3) * ($iSlotSize + $iSlotGap)))) < 0.01 And Abs($iSlotY - $iBaseY) < 0.01 Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc
