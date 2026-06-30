#include-once
#include <GDIPlus.au3>

Global Const $OUT_UI_CONTENT_Y = 14
Global Const $OUT_UI_PAPER_MARGIN_TOP = 50 + $OUT_UI_TOPBAR_RESERVED_H
Global Const $OUT_UI_PAPER_PAD_X = 15
; Largeur de la « region gauche » : de l'origine du contenu jusqu'au cadre de jeu.
; C'est l'unique levier pour agrandir la colonne de gauche (blocs XP/profil,
; objectifs/mission, bonus, liste des eleves) : $OUT_UI_LEFT_W, $OUT_UI_FRAME_X et
; $OUT_UI_CONTENT_W en derivent, et le fond « paper » s'etend donc automatiquement
; pour englober le contenu (issue #411). Valeur historique : 260.
Global Const $OUT_UI_LEFT_REGION_W = 280
; Largeur des blocs gauche : region moins la marge gauche ($OUT_UI_PAPER_PAD_X) et
; l'ecart de 15 px conserve avec le cadre de jeu.
Global Const $OUT_UI_LEFT_W = $OUT_UI_LEFT_REGION_W - $OUT_UI_PAPER_PAD_X - 15
Global Const $OUT_UI_MID_RIGHT_W = 250
Global Const $OUT_UI_FRAME_GAME_OFFSET_X = 17
Global Const $OUT_UI_FRAME_GAME_OFFSET_Y = 17
Global Const $OUT_UI_FRAME_W = $GAME_VIEW_WIDTH + ($OUT_UI_FRAME_GAME_OFFSET_X * 2)
Global Const $OUT_UI_FRAME_H = $GAME_VIEW_HEIGHT + ($OUT_UI_FRAME_GAME_OFFSET_Y * 2)
Global Const $OUT_UI_PAPER_BOTTOM_PAD = 15
Global Const $OUT_UI_CONTENT_W = $OUT_UI_LEFT_REGION_W + $OUT_UI_FRAME_W + $OUT_UI_PAPER_PAD_X
Global Const $OUT_UI_ORIGIN_X = Int(($GAME_BASE_WIDTH - $OUT_UI_CONTENT_W) / 2)
Global Const $OUT_UI_LEFT_X = $OUT_UI_ORIGIN_X + $OUT_UI_PAPER_PAD_X
Global Const $OUT_UI_TOP_Y = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 8
Global Const $OUT_UI_FRAME_X = $OUT_UI_ORIGIN_X + $OUT_UI_LEFT_REGION_W
Global Const $OUT_UI_FRAME_Y = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 68
Global Const $OUT_UI_PAPER_X = $OUT_UI_LEFT_X - $OUT_UI_PAPER_PAD_X
Global Const $OUT_UI_PAPER_Y = $OUT_UI_PAPER_MARGIN_TOP
Global Const $OUT_UI_PAPER_W = ($OUT_UI_FRAME_X + $OUT_UI_FRAME_W + $OUT_UI_PAPER_PAD_X) - $OUT_UI_PAPER_X
Global Const $OUT_UI_PAPER_H = ($OUT_UI_FRAME_Y + $OUT_UI_FRAME_H + $OUT_UI_PAPER_BOTTOM_PAD) - $OUT_UI_PAPER_Y
Global Const $OUT_UI_GAME_X = $OUT_UI_FRAME_X + $OUT_UI_FRAME_GAME_OFFSET_X
Global Const $OUT_UI_GAME_Y = $OUT_UI_FRAME_Y + $OUT_UI_FRAME_GAME_OFFSET_Y
Global Const $OUT_UI_TIMELINE_X = $OUT_UI_FRAME_X
Global Const $OUT_UI_TIMELINE_Y = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
Global Const $OUT_UI_TIMELINE_NAV_W = 32
Global Const $OUT_UI_TIMELINE_H = 60
; Decalage vertical applique a la zone de jeu (cadre + game view) quand aucune
; mission n'est active (HOME post-mission) : la timeline etant cachee, on remonte
; le cadre la ou elle se trouvait pour combler le trou laisse en haut de la feuille.
Global Const $OUT_UI_GAME_ZONE_NO_TIMELINE_OFFSET = $OUT_UI_FRAME_Y - $OUT_UI_TIMELINE_Y
Global Const $OUT_UI_LEFT_SECTION_RIGHT_PAD = 14
Global Const $OUT_UI_BONUS_ICON_W = 20
Global Const $OUT_UI_BONUS_BOX_H = 28
Global Const $OUT_UI_BONUS_RIGHT_PAD = $OUT_UI_LEFT_SECTION_RIGHT_PAD

; Couleurs partagees par les ecrans hors-jeu (bilan, recapitulatif, ...).
Global Const $OUT_UI_TEXT_BLUE_COLOR = $COLOR_BRAND_TEAL
Global Const $OUT_UI_RESULTS_BG_COLOR = 0xFFFFFBB7
; Notes : rouge si < 10, verte si >= 10 (affichage generique « XX /20 »).
Global Const $OUT_UI_GRADE_PASS_COLOR = 0xFF2E9E3F
Global Const $OUT_UI_GRADE_FAIL_COLOR = 0xFFC0392B

Global Enum _
        $OUT_UI_MISSION_OFFER_HIT_X = 0, _
        $OUT_UI_MISSION_OFFER_HIT_Y, _
        $OUT_UI_MISSION_OFFER_HIT_W, _
        $OUT_UI_MISSION_OFFER_HIT_H
Global Enum _
        $OUT_UI_MISSION_PSY_HIT_X = 0, _
        $OUT_UI_MISSION_PSY_HIT_Y, _
        $OUT_UI_MISSION_PSY_HIT_W, _
        $OUT_UI_MISSION_PSY_HIT_H, _
        $OUT_UI_MISSION_PSY_HIT_COST, _
        $OUT_UI_MISSION_PSY_HIT_ENABLED, _
        $OUT_UI_MISSION_PSY_HIT_FIELDS
Global Const $OUT_UI_MISSION_OFFER_BASE_H = 54
Global Const $OUT_UI_MISSION_OFFER_ROW_H = 20
Global Const $OUT_UI_MISSION_OFFER_HEADER_TEXT_H = 13
Global Const $OUT_UI_MISSION_OFFER_STUDENT_TEXT_H = 13
Global Const $OUT_UI_MISSION_OFFER_COUNT_BAR_H = 25
Global Const $OUT_UI_MISSION_OFFER_COUNT_BAR_GAP = 8
Global Const $OUT_UI_MISSION_OFFER_PAD = 12
Global Const $OUT_UI_MISSION_OFFER_COLUMN_GAP = 24
Global Const $OUT_UI_MISSION_OFFER_STUDENTS_W = 320
Global Const $OUT_UI_MISSION_OFFER_OBJECTIVES_W = 205
Global Const $OUT_UI_MISSION_CHOICE_TOP_PAD = 20
Global Const $OUT_UI_MISSION_CHOICE_TITLE_H = 24
Global Const $OUT_UI_MISSION_CHOICE_SUBTITLE_H = 20
Global Const $OUT_UI_MISSION_CHOICE_INTRO_H = 30
Global Const $OUT_UI_MISSION_CHOICE_CARD_GAP = 10
Global Const $OUT_UI_MISSION_CHOICE_SCROLL_STEP = 24
Global Const $OUT_UI_MISSION_CHOICE_SCROLLBAR_RIGHT_PAD = 4
Global Const $OUT_UI_MISSION_CHOICE_EXTRA_BOTTOM_SCROLL = 50
; Bandeau de menu superieur (issue #247) : logo + 4 icones rondes + budget,
; rendu sur tous les ecrans en overlay transparent. Tous les elements sont
; dessines a leur taille native, espaces de $OUT_UI_TOPBAR_GAP et le groupe
; entier est centre horizontalement par rapport a l'ecran.
Global Const $OUT_UI_TOPBAR_GAP = 20
Global Const $OUT_UI_TOPBAR_LABEL_H = 14
Global Const $OUT_UI_TOPBAR_ICON_COUNT = 4
; Index d'affichage gauche->droite : 0=Jouer, 1=Chez soi, 2=Classement, 3=Forums
Global Enum _
    $OUT_UI_TOPBAR_JOUER = 0, _
    $OUT_UI_TOPBAR_CHEZ_SOI, _
    $OUT_UI_TOPBAR_CLASSEMENT, _
    $OUT_UI_TOPBAR_FORUMS
Global Enum _
    $OUT_UI_CACHE_FIXED = 0, _
    $OUT_UI_CACHE_TOP_STATUS, _
    $OUT_UI_CACHE_TIMELINE, _
    $OUT_UI_CACHE_OBJECTIVES, _
    $OUT_UI_CACHE_CLASS_LIST, _
    $OUT_UI_CACHE_SEND_STUDENT, _
    $OUT_UI_CACHE_MISSION_CHOICE, _
    $OUT_UI_CACHE_MISSION_END, _
    $OUT_UI_CACHE_SKILL_CHOICE, _
    $OUT_UI_CACHE_TOPBAR, _
    $OUT_UI_CACHE_MAX

Global Enum _
    $OUT_UI_CACHE_BITMAP = 0, _
    $OUT_UI_CACHE_GRAPHICS, _
    $OUT_UI_CACHE_KEY, _
    $OUT_UI_CACHE_WIDTH, _
    $OUT_UI_CACHE_HEIGHT, _
    $OUT_UI_CACHE_FIELD_MAX

Global $g_iOutUiSendStudentX = 0
Global $g_iOutUiSendStudentY = 0
Global $g_iOutUiSendStudentW = 0
Global $g_iOutUiSendStudentH = 0
Global $g_iOutUiHoveredStudent = -1
Global $g_iOutUiHoveredXp = 0
Global $g_iOutUiXpRectX = 0
Global $g_iOutUiXpRectY = 0
Global $g_iOutUiXpRectW = 0
Global $g_iOutUiXpRectH = 0
; Zone survolable de l'icone de grade dans le bloc de statut (issue #419).
Global $g_iOutUiHoveredGrade = 0
Global $g_iOutUiGradeRectX = 0
Global $g_iOutUiGradeRectY = 0
Global $g_iOutUiGradeRectW = 0
Global $g_iOutUiGradeRectH = 0
; Bouton « Grandes vacances » affiche sous le bloc XP quand le prof a atteint le
; niveau max de son grade (issue #389). Meme style que « Envoyer un eleve ».
Global Const $OUT_UI_SEASON_BREAK_W = 108
Global Const $OUT_UI_SEASON_BREAK_H = 22
Global Const $OUT_UI_SEASON_BREAK_MARGIN_TOP = 6
Global Const $OUT_UI_SEASON_BREAK_MARGIN_BOTTOM = 8
Global $g_iOutUiSeasonBreakX = 0
Global $g_iOutUiSeasonBreakY = 0
Global $g_iOutUiSeasonBreakW = 0
Global $g_iOutUiSeasonBreakH = 0
Global $g_iOutUiHoveredSeasonBreak = 0
; Zones survolables des deux blocs « Objectif bonus » du panneau Objectifs (issue #433).
; [index][x, y, w, h] ; $g_iOutUiHoveredBonus = index du bloc survole (-1 = aucun).
Global $g_aOutUiBonusHitRects[2][4]
Global $g_iOutUiHoveredBonus = -1
Global $g_aOutUiCaches[$OUT_UI_CACHE_MAX][$OUT_UI_CACHE_FIELD_MAX]
Global $g_aOutUiMissionOfferHitRects[0][4]
Global $g_aOutUiMissionPsyHitRects[0][$OUT_UI_MISSION_PSY_HIT_FIELDS]
Global $g_aOutUiMissionCharacterHoverRects[0][9]
Global $g_iOutUiHoveredMissionCharacter = -1
; Hover-rects de l'icone de difficulte (une par offre) : x, y, w, h, centerX, anchorY.
Global $g_aOutUiMissionDifficultyHoverRects[0][6]
Global $g_iOutUiHoveredMissionDifficulty = -1
; Offre dont la barre « Dossiers du psy » est survolee (les hit-rects sont
; reutilises depuis $g_aOutUiMissionPsyHitRects, deja en coordonnees ecran).
Global $g_iOutUiHoveredMissionPsy = -1
Global $g_iOutUiMissionChoiceScrollY = 0
Global $g_iOutUiMissionChoiceMaxScrollY = 0
Global $g_iOutUiTimelineScrollPx = 0
Global $g_iOutUiTimelineLastCenteredCell = -1
Global $g_iOutUiTopBarHoverIcon = -1
; Hit-rects des 4 icones du bandeau (x, y, w, h), recalcules a chaque dessin
; car la position du groupe centre depend de la largeur du montant de budget.
Global $g_aOutUiTopBarIconRects[$OUT_UI_TOPBAR_ICON_COUNT][4]
Global $g_sOutUiDrawKey = ""
; Optimisation FPS : construire la cle de cache complete (BuildCacheKey) coute
; ~1 ms/frame (boucle eleves + nombreux Mission_Get* + grosse concatenation) et
; etait fait CHAQUE frame juste pour detecter un changement qui, au repos,
; n'arrive jamais. On garde donc une signature scalaire "bon marche" : tant
; qu'elle est stable, qu'aucun flash de note n'anime la liste de classe et que
; le rebuild periodique de securite n'est pas du, on saute la cle complete.
Global $g_sOutUiCheapKey = ""
; Vrai tant qu'au moins un flash de note (surbrillance de ligne) s'estompe :
; maintenu par Student_UpdateGradeFlashes. Seule entree ANIMEE par frame de la
; cle ; quand actif on reconstruit la cle complete chaque frame (anim fluide).
Global $g_bOutUiAnyGradeFlashActive = False
; Rebuild complet force toutes les N frames meme si la signature parait stable :
; filet de securite qui rattrape tout etat non capture par la signature, avec au
; plus N frames de retard (imperceptible). Cout amorti : ~1 ms / N par frame.
Global Const $OUT_UI_KEY_FULL_INTERVAL = 12
; Hit-rects (x, y, w, h) des boutons de volume Musique / Sons (issue #323),
; recalcules a chaque dessin de l'overlay (coordonnees logiques = celles du clic).
Global $g_aOutUiVolumeMusicHit[4] = [0, 0, 0, 0]
Global $g_aOutUiVolumeSfxHit[4] = [0, 0, 0, 0]

Func RenderOutGameUi_UpdateLayout()
    $g_tEngine[$ENGINE_GAME_VIEW_X] = $OUT_UI_GAME_X
    $g_tEngine[$ENGINE_GAME_VIEW_Y] = $OUT_UI_GAME_Y + RenderOutGameUi_GetGameZoneOffsetY()
    $g_tEngine[$ENGINE_GAME_VIEW_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT] = $GAME_VIEW_HEIGHT
EndFunc

; Decalage vertical de la zone de jeu : nul tant qu'une mission est active (la
; timeline occupe le haut de la feuille), negatif en HOME post-mission pour
; remonter le cadre et combler le trou laisse par la timeline cachee (issue #354).
Func RenderOutGameUi_GetGameZoneOffsetY()
    Return Mission_HasActive() ? 0 : -$OUT_UI_GAME_ZONE_NO_TIMELINE_OFFSET
EndFunc

; Signature scalaire "bon marche" de toutes les entrees DISCRETES de la cle de
; cache hors-jeu (survols, scores, etat/config de mission, defilements, nombre
; d'eleves...). Que des lectures d'entiers et une courte concatenation : aucune
; boucle eleve ni Mission_Get* construisant du texte. La seule entree ANIMEE par
; frame de la cle complete (alpha de flash de note) n'est volontairement PAS ici
; mais geree par $g_bOutUiAnyGradeFlashActive dans ShouldRedraw.
Func RenderOutGameUi_BuildCheapKey()
    Return $g_tEngine[$ENGINE_LOGICAL_WIDTH] & "x" & $g_tEngine[$ENGINE_LOGICAL_HEIGHT] & _
            "|m:" & Int($g_tMission[$MISSION_STATUS]) & "," & Int($g_tMission[$MISSION_COURSES_ELAPSED]) & _
            "," & Int($g_tMission[$MISSION_CURRENT_ROUND]) & "," & Int($g_tMission[$MISSION_MAX_ROUNDS]) & _
            "," & Int($g_tMission[$MISSION_XP_REWARD]) & "," & Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE]) & _
            "," & Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT]) & _
            "," & String($g_tMission[$MISSION_CLASS_LEVEL]) & String($g_tMission[$MISSION_CLASS_LETTER]) & _
            "," & Int($g_tMission[$MISSION_COURSE_TYPE]) & "," & Int($g_tMission[$MISSION_DIFFICULTY]) & _
            "|p:" & Int($g_tScene[$SCENE_PROF_GRADE]) & "," & Int($g_tScene[$SCENE_PROF_LEVEL]) & _
            "," & Int($g_tScene[$SCENE_PROF_XP]) & "," & Int($g_tScene[$SCENE_PROF_BUDGET]) & _
            "," & Int($g_tScene[$SCENE_TURN_ELAPSED]) & _
            "|n:" & UBound($g_aStudents) & "," & UBound($g_aMissionDefeatedCourseCells) & _
            "|h:" & Int($g_iOutUiHoveredXp) & "," & Int($g_iOutUiHoveredGrade) & "," & Int($g_iOutUiHoveredSeasonBreak) & _
            "," & Int($g_iOutUiTopBarHoverIcon) & "," & Int($g_iOutUiHoveredStudent) & "," & Int($g_iOutUiHoveredBonus) & _
            "," & Int($g_iOutUiMissionChoiceScrollY)
EndFunc

Func RenderOutGameUi_ShouldRedraw()
    Local Static $iFramesSinceFull = $OUT_UI_KEY_FULL_INTERVAL
    $iFramesSinceFull += 1

    ; Chemin rapide : pas de flash de note en cours, signature scalaire inchangee
    ; et rebuild periodique de securite pas encore du => l'UI hors-jeu est
    ; identique a la frame precedente, on evite la cle complete (~1 ms). Le filet
    ; periodique et $g_bOutUiAnyGradeFlashActive garantissent qu'aucun changement
    ; (anime ou non capture par la signature) ne reste affiche en retard.
    Local $sCheap = RenderOutGameUi_BuildCheapKey()
    If Not $g_bOutUiAnyGradeFlashActive And $iFramesSinceFull < $OUT_UI_KEY_FULL_INTERVAL And $sCheap == $g_sOutUiCheapKey Then
        Return False
    EndIf

    $g_sOutUiCheapKey = $sCheap
    $iFramesSinceFull = 0
    Return (RenderOutGameUi_BuildCacheKey() <> $g_sOutUiDrawKey)
EndFunc

; Force un redessin complet de l'UI hors-jeu au prochain frame normal.
; A appeler quand un overlay plein ecran (choix de skill, bilan, chez soi)
; a recouvert l'ecran : sa cle de cache n'inclut pas l'etat overlay, donc sans
; cette invalidation le retour dans la meme scene ne redessine que la zone de
; jeu et laisse l'overlay visible par-dessous.
Func RenderOutGameUi_RequestRedraw()
    $g_sOutUiDrawKey = ""
    ; Invalide aussi la signature bon marche : BuildCheapKey ne renvoie jamais ""
    ; donc le gate de ShouldRedraw ne prendra pas le chemin rapide et forcera la
    ; reconstruction complete au prochain frame (sinon le redraw force serait saute).
    $g_sOutUiCheapKey = ""
EndFunc

Func RenderOutGameUi_ClearGameViewRect()
    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hGraphics = 0 Then
        Return
    EndIf

    RenderOutGameUi_UpdateLayout()
    RenderOutGameUi_FillRect($hGraphics, $g_tEngine[$ENGINE_GAME_VIEW_X], $g_tEngine[$ENGINE_GAME_VIEW_Y], _
            $g_tEngine[$ENGINE_GAME_VIEW_WIDTH], $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT], $BG_COLOR)
EndFunc

Func RenderOutGameUi_Draw($bForceRedraw = False)
    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hGraphics = 0 Then
        Return False
    EndIf

    Local $sDrawKey = RenderOutGameUi_BuildCacheKey()
    If Not $bForceRedraw And $sDrawKey = $g_sOutUiDrawKey Then
        Return False
    EndIf

    If Mission_ShouldChooseOffer() Then
        ; Le bandeau est dessine dans la page defilante (issue #263) : pas d'overlay
        ; fixe ici. Il reste cale en haut de page tant qu'on n'a pas scrolle.
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_MISSION_CHOICE, RenderOutGameUi_BuildMissionChoiceCacheKey(), True)
        ; Bandeau dessine en overlay hors cache, decale du scroll pour defiler avec
        ; la page (issue #263) sans la reconstruire au survol (issue #421).
        RenderOutGameUi_DrawTopBar($hGraphics, -$g_iOutUiMissionChoiceScrollY)
        RenderOutGameUi_DrawMissionChoicePopup($hGraphics)
        $g_sOutUiDrawKey = $sDrawKey
        Return True
    EndIf

    RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_FIXED, RenderOutGameUi_BuildFixedCacheKey(), True)
    RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_TOP_STATUS, RenderOutGameUi_BuildTopStatusCacheKey())
    ; Hub post-mission (maison, mission validee) : la timeline, les objectifs et
    ; la liste des eleves n'ont plus de sens tant qu'aucune mission n'est active.
    If Mission_HasActive() Then
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_TIMELINE, RenderOutGameUi_BuildTimelineCacheKey())
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_OBJECTIVES, RenderOutGameUi_BuildObjectivesCacheKey())
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_CLASS_LIST, RenderOutGameUi_BuildClassListCacheKey())
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_SEND_STUDENT, RenderOutGameUi_BuildSendStudentCacheKey())
    Else
        ; Aucune mission active : on comble le vide laisse par les objectifs
        ; masques par un bloc d'invite a relancer un cours (issue #361).
        RenderOutGameUi_DrawNextMissionPanel($hGraphics)
    EndIf
    RenderOutGameUi_DrawSeasonBreakButton($hGraphics)
    RenderOutGameUi_DrawBottomButtons($hGraphics)
    ; Le bandeau du haut est dessine avant les popups pour que celles-ci
    ; s'affichent par dessus lui (issue #419).
    RenderOutGameUi_DrawTopBarCached()
    RenderOutGameUi_DrawXpPopup($hGraphics)
    RenderOutGameUi_DrawGradePopup($hGraphics)
    RenderOutGameUi_DrawSeasonBreakPopup($hGraphics)
    RenderOutGameUi_DrawBonusPopup($hGraphics)
    $g_sOutUiDrawKey = $sDrawKey
    Return True
EndFunc

Func RenderOutGameUi_DrawCachedLayer($iCacheIndex, $sKey, $bOpaque = False)
    If Not RenderOutGameUi_EnsureCache($iCacheIndex) Then
        Return
    EndIf

    If $sKey <> String($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY]) Then
        RenderOutGameUi_RebuildCache($iCacheIndex, $sKey)
    EndIf

    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] <> 0 Then
        ; Les couches opaques (fond plein ecran) sont copiees en SourceCopy
        ; au lieu d'un alpha-blend per-pixel sur 1300x630.
        If $bOpaque Then _GDIPlus_GraphicsSetCompositingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 1)
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP], 0, 0, _
                $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
        If $bOpaque Then _GDIPlus_GraphicsSetCompositingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 0)
    EndIf
EndFunc

Func RenderOutGameUi_EnsureCache($iCacheIndex)
    If $iCacheIndex < 0 Or $iCacheIndex >= $OUT_UI_CACHE_MAX Then
        Return False
    EndIf

    Local $iWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    If $iWidth < 1 Or $iHeight < 1 Then
        Return False
    EndIf

    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] <> 0 And _
            $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] <> 0 And _
            Int($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_WIDTH]) = $iWidth And _
            Int($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_HEIGHT]) = $iHeight Then
        Return True
    EndIf

    RenderOutGameUi_DisposeCacheLayer($iCacheIndex)

    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32PARGB)
    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] = 0 Then
        Return False
    EndIf

    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] = _GDIPlus_ImageGetGraphicsContext($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP])
    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] = 0 Then
        _GDIPlus_BitmapDispose($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP])
        $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] = 0
        Return False
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS], 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS], 2)
    _GDIPlus_GraphicsSetSmoothingMode($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS], 0)
    _GDIPlus_GraphicsSetTextRenderingHint($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS], $TEXT_RENDER_HINT)
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY] = ""
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_WIDTH] = $iWidth
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_HEIGHT] = $iHeight
    Return True
EndFunc

Func RenderOutGameUi_DisposeCache()
    For $iCacheIndex = 0 To $OUT_UI_CACHE_MAX - 1
        RenderOutGameUi_DisposeCacheLayer($iCacheIndex)
    Next
    $g_sOutUiDrawKey = ""
EndFunc

Func RenderOutGameUi_DisposeCacheLayer($iCacheIndex)
    If $iCacheIndex < 0 Or $iCacheIndex >= $OUT_UI_CACHE_MAX Then
        Return
    EndIf

    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] <> 0 Then
        _GDIPlus_GraphicsDispose($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS])
    EndIf
    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] <> 0 Then
        _GDIPlus_BitmapDispose($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP])
    EndIf
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] = 0
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] = 0
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY] = ""
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_WIDTH] = 0
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_HEIGHT] = 0
EndFunc

Func RenderOutGameUi_BuildLayoutCacheKey()
    Return $g_tEngine[$ENGINE_LOGICAL_WIDTH] & "x" & $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
EndFunc

Func RenderOutGameUi_BuildFixedCacheKey()
    ; Le cadre est dessine dans ce calque a un Y dependant de l'etat mission
    ; active (decalage si la timeline est cachee) : la cle doit en tenir compte.
    ; La hauteur de feuille varie aussi avec la taille de classe (issue #407) :
    ; on l'inclut pour redessiner la feuille quand la liste s'allonge.
    Return "fixed|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & (Mission_HasActive() ? 1 : 0) & _
            "|ph:" & Int(RenderOutGameUi_GetPaperHeight())
EndFunc

Func RenderOutGameUi_BuildTopStatusCacheKey()
    Return "top-status|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            Int($g_tScene[$SCENE_PROF_GRADE]) & "|" & Int($g_tScene[$SCENE_PROF_LEVEL]) & "|" & Int($g_tScene[$SCENE_PROF_XP])
EndFunc

Func RenderOutGameUi_GetActiveTimelineCell()
    ; Une scene de pause (salle des profs apres un cours du matin, home apres
    ; un cours de l'apres-midi) est toujours rendue sur la cellule juste avant
    ; (COURSES_ELAPSED * 2), c'est-a-dire (COURSES_ELAPSED * 2 - 1).
    Local $iIsRest = ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM Or $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_HOME) ? 1 : 0
    Local $iCell = (Int($g_tMission[$MISSION_COURSES_ELAPSED]) * 2) - $iIsRest
    If $iCell < 0 Then $iCell = 0
    Return $iCell
EndFunc

Func RenderOutGameUi_BuildTimelineCacheKey()
    Return "timeline|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            RenderOutGameUi_GetActiveTimelineCell() & "|" & Int($g_tMission[$MISSION_MAX_ROUNDS]) & "|" & _
            Mission_GetDefeatedCourseCellsSignature() & "|" & _
            Int(RenderOutGameUi_GetTimelineScrollPx())
EndFunc

Func RenderOutGameUi_BuildObjectivesCacheKey()
    Return "objectives|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            Mission_GetObjectiveText() & "|" & Int(Mission_GetCurrentXpReward()) & "|" & Mission_GetRemainingRoundsText() & _
            "|sb:" & Int(RenderOutGameUi_GetSeasonBreakOffset()) & _
            "|bonus-hover:" & Int($g_iOutUiHoveredBonus)
EndFunc

Func RenderOutGameUi_BuildClassListCacheKey()
    Local $sKey = "class-list|" & RenderOutGameUi_BuildLayoutCacheKey() & "|sb:" & Int(RenderOutGameUi_GetSeasonBreakOffset()) & "|" & Mission_GetClassDisplayName() & "|" & Int(Mission_GetDifficulty()) & "|clh:" & Int($g_iOutUiHoveredStudent) & "|"
    ; Alpha de flash par eleve : varie a chaque frame tant qu'une ligne s'estompe,
    ; ce qui force la reconstruction du calque pendant l'animation (issue #435).
    For $i = 0 To UBound($g_aStudents) - 1
        $sKey &= String($g_aStudents[$i][$STUDENT_NAME]) & ":" & Number($g_aStudents[$i][$STUDENT_GRADE]) & ":" & Student_GetGradeFlashAlpha($i) & "|"
    Next
    Return $sKey
EndFunc

Func RenderOutGameUi_BuildSendStudentCacheKey()
    RenderOutGameUi_UpdateSendStudentRect()
    Return "send-student|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            $g_iOutUiSendStudentX & "," & $g_iOutUiSendStudentY & "," & $g_iOutUiSendStudentW & "," & $g_iOutUiSendStudentH & "|Envoyer un eleve"
EndFunc

Func RenderOutGameUi_BuildMissionChoiceCacheKey()
    Local $sKey = "mission-choice|" & RenderOutGameUi_BuildLayoutCacheKey() & "|"
    RenderOutGameUi_ClampMissionChoiceScroll()
    $sKey &= $g_iOutUiMissionChoiceScrollY & "|"
    ; Le bandeau n'est plus dans la page : il est dessine en overlay apres le blit
    ; (issue #421), son survol n'invalide donc plus le cache de la page.
    For $iOffer = 0 To UBound($g_aMissionOffers) - 1
        $sKey &= RenderOutGameUi_GetMissionOfferCacheKey($iOffer)
    Next
    Return $sKey
EndFunc

Func RenderOutGameUi_RebuildCache($iCacheIndex, $sKey)
    Local $hCacheGraphics = $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS]
    If $hCacheGraphics = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsClear($hCacheGraphics, 0x00000000)

    Switch $iCacheIndex
        Case $OUT_UI_CACHE_FIXED
            ReDim $g_aOutUiMissionOfferHitRects[0][4]
            ReDim $g_aOutUiMissionPsyHitRects[0][$OUT_UI_MISSION_PSY_HIT_FIELDS]
            RenderOutGameUi_DrawBackground($hCacheGraphics)
            RenderOutGameUi_DrawPaper($hCacheGraphics)
            RenderOutGameUi_DrawFrame($hCacheGraphics)
        Case $OUT_UI_CACHE_TOP_STATUS
            RenderOutGameUi_DrawTopStatus($hCacheGraphics)
        Case $OUT_UI_CACHE_TIMELINE
            RenderOutGameUi_DrawTimeline($hCacheGraphics)
        Case $OUT_UI_CACHE_OBJECTIVES
            RenderOutGameUi_DrawObjectivesPanel($hCacheGraphics)
        Case $OUT_UI_CACHE_CLASS_LIST
            RenderOutGameUi_DrawClassList($hCacheGraphics)
        Case $OUT_UI_CACHE_SEND_STUDENT
            RenderOutGameUi_DrawSendStudentButton($hCacheGraphics)
        Case $OUT_UI_CACHE_MISSION_CHOICE
            ReDim $g_aOutUiMissionOfferHitRects[0][4]
            ReDim $g_aOutUiMissionPsyHitRects[0][$OUT_UI_MISSION_PSY_HIT_FIELDS]
            RenderOutGameUi_DrawBackground($hCacheGraphics)
            RenderOutGameUi_ClampMissionChoiceScroll()
            RenderOutGameUi_DrawMissionChoicePage($hCacheGraphics)
        Case $OUT_UI_CACHE_MISSION_END
            MissionEnd_Draw($hCacheGraphics)
        Case $OUT_UI_CACHE_SKILL_CHOICE
            SkillChoice_Draw($hCacheGraphics)
        Case $OUT_UI_CACHE_TOPBAR
            RenderOutGameUi_DrawTopBar($hCacheGraphics)
    EndSwitch

    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY] = $sKey
EndFunc

Func RenderOutGameUi_BuildCacheKey()
    If Mission_ShouldChooseOffer() Then
        Return RenderOutGameUi_BuildMissionChoiceCacheKey()
    EndIf
    Return RenderOutGameUi_BuildFixedCacheKey() & "|" & RenderOutGameUi_BuildTopStatusCacheKey() & "|" & _
            RenderOutGameUi_BuildTimelineCacheKey() & "|" & RenderOutGameUi_BuildObjectivesCacheKey() & "|" & _
            RenderOutGameUi_BuildClassListCacheKey() & "|" & RenderOutGameUi_BuildSendStudentCacheKey() & "|xp-hover:" & Int($g_iOutUiHoveredXp) & _
            "|grade-hover:" & Int($g_iOutUiHoveredGrade) & _
            "|sb-hover:" & Int($g_iOutUiHoveredSeasonBreak) & _
            "|topbar:" & Int($g_iOutUiTopBarHoverIcon) & ":" & Int($g_tScene[$SCENE_PROF_BUDGET]) & _
            "|mission-active:" & (Mission_HasActive() ? 1 : 0)
EndFunc

Func RenderOutGameUi_DrawGameView()
    If Mission_ShouldChooseOffer() Then
        Return
    EndIf

    If $g_tEngine[$ENGINE_GAME_VIEW_GFX] = 0 Or $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0 Then
        Return
    EndIf

    Local $hFinalGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iFinalWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iFinalHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iFinalWorldViewHeight = $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    $g_tEngine[$ENGINE_LOGICAL_GFX] = $g_tEngine[$ENGINE_GAME_VIEW_GFX]
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $GAME_VIEW_HEIGHT
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($g_tEngine[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)

    _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_LOGICAL_GFX], $BG_COLOR)

    ; Shake scene : decale uniquement le rendu de la scene (et les popups
    ; in-world ancrees a un sprite). Le HUD et l'editeur restent stables.
    Local $iShakeX = 0
    Local $iShakeY = 0
    Local $bShakeActive = TeacherCutscene_GetScreenShakeOffset($iShakeX, $iShakeY)

    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], $iShakeX, $iShakeY)
    Perf_Begin($PERF_SECTION_SCENE)
    Render_DrawScene()
    Perf_End($PERF_SECTION_SCENE)
    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], -$iShakeX, -$iShakeY)

    ; Calque overlay cinematique "sous le HUD" : assombrit la scene mais
    ; laisse le HUD lisible par dessus (ex. extinction de la lumiere). Aplat
    ; uniforme : pas de shake (eviterait une bande non couverte sur un bord).
    TeacherCutscene_DrawUnderHudOverlays($g_tEngine[$ENGINE_LOGICAL_GFX])

    Perf_Begin($PERF_SECTION_HUD)
    Render_DrawHud()
    Perf_End($PERF_SECTION_HUD)

    ; Composit de l'assistant selectionne : figee a l'ecran (hors shake, comme le
    ; HUD), dessine avant les overlays pour etre couvert par le fondu de scene.
    AssistantComposit_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
    AssistantComposit_DrawInvocation($g_tEngine[$ENGINE_LOGICAL_GFX])
    ReplayText_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])

    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], $iShakeX, $iShakeY)
    Perf_Begin($PERF_SECTION_OVERLAYS)
    Render_DrawOverlays()
    TeacherCutscene_DrawOverlays($g_tEngine[$ENGINE_LOGICAL_GFX])
    Perf_End($PERF_SECTION_OVERLAYS)
    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], -$iShakeX, -$iShakeY)

    ; Overlay tableau "valeur" (clic sur un cadre de la chambre, issue #429) :
    ; par-dessus toute la zone de jeu et le HUD, sans subir le shake.
    ValeurTableau_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    CutsceneEditor_Render($g_tEngine[$ENGINE_LOGICAL_GFX])
    NodeEditor_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hFinalGraphics
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iFinalWidth
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iFinalHeight
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = $iFinalWorldViewHeight

    Perf_Begin($PERF_SECTION_VIEW_BLIT)
    ; La game view est opaque (clear $BG_COLOR) : copie directe sans blend.
    _GDIPlus_GraphicsSetCompositingMode($hFinalGraphics, 1)
    _GDIPlus_GraphicsDrawImageRect($hFinalGraphics, $g_tEngine[$ENGINE_GAME_VIEW_BITMAP], _
            $g_tEngine[$ENGINE_GAME_VIEW_X], $g_tEngine[$ENGINE_GAME_VIEW_Y], $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
    _GDIPlus_GraphicsSetCompositingMode($hFinalGraphics, 0)
    Perf_End($PERF_SECTION_VIEW_BLIT)
EndFunc

Func RenderOutGameUi_DrawBackground($hGraphics)
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_BG, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])

    If Mission_ShouldChooseOffer() Then
        Return
    EndIf

    RenderOutGameUi_DrawBackgroundDecorations($hGraphics, 0)
EndFunc

Func RenderOutGameUi_DrawBackgroundDecorations($hGraphics, $iOffsetY)
    Local $iLeftWidth = Render_GetAssetWidth($ASSET_WWW_BG_TOP_LEFT)
    If $iLeftWidth > 0 And $OUT_UI_PAPER_X > 0 Then
        Local $iLeftX = Int(($OUT_UI_PAPER_X - $iLeftWidth) / 2)
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_BG_TOP_LEFT, $iLeftX, $iOffsetY, 1)
    EndIf

    Local $iRightWidth = Render_GetAssetWidth($ASSET_WWW_BG_TOP_RIGHT)
    Local $iRightFreeX = $OUT_UI_PAPER_X + $OUT_UI_PAPER_W
    Local $iRightFreeW = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iRightFreeX
    If $iRightWidth > 0 And $iRightFreeW > 0 Then
        Local $iRightX = $iRightFreeX + Int(($iRightFreeW - $iRightWidth) / 2)
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_BG_TOP_RIGHT, $iRightX, $iOffsetY, 1)
    EndIf
EndFunc

Func RenderOutGameUi_DrawPaper($hGraphics)
    RenderOutGameUi_DrawPaperAt($hGraphics, $OUT_UI_PAPER_Y)
EndFunc

Func RenderOutGameUi_DrawPaperAt($hGraphics, $iY)
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_PAPER, $OUT_UI_PAPER_X, $iY, $OUT_UI_PAPER_W, RenderOutGameUi_GetPaperHeight())
EndFunc

Func RenderOutGameUi_GetPaperHeight()
    Local $iPaperH = $OUT_UI_PAPER_H
    If Mission_ShouldChooseOffer() Then
        Local $iRequiredH = RenderOutGameUi_GetMissionChoicePageBottom() - $OUT_UI_PAPER_Y
        If $iRequiredH > $iPaperH Then
            $iPaperH = $iRequiredH
        EndIf
    ElseIf Mission_HasActive() Then
        ; Mission en cours : la liste des eleves (issue #407) peut depasser le bas
        ; par defaut quand la classe est grande (jusqu'a 8 eleves), surtout au
        ; plafond de grade. On allonge la feuille pour englober le bouton
        ; « Envoyer un eleve ». Hors mission active, la liste n'est pas dessinee.
        RenderOutGameUi_UpdateSendStudentRect()
        Local $iRequiredH = $g_iOutUiSendStudentY + $g_iOutUiSendStudentH + $OUT_UI_PAPER_BOTTOM_PAD - $OUT_UI_PAPER_Y
        If $iRequiredH > $iPaperH Then
            $iPaperH = $iRequiredH
        EndIf
    EndIf

    Return $iPaperH
EndFunc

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
    Local $iBottom = Render_GetAssetHeight($ASSET_WWW_BG_TOP_LEFT)
    Local $iRightBottom = Render_GetAssetHeight($ASSET_WWW_BG_TOP_RIGHT)
    If $iRightBottom > $iBottom Then $iBottom = $iRightBottom
    Return $iBottom
EndFunc

Func RenderOutGameUi_GetMissionChoiceScrollableBottom()
    Return RenderOutGameUi_GetMissionChoicePageBottom() + $OUT_UI_MISSION_CHOICE_EXTRA_BOTTOM_SCROLL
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

Func RenderOutGameUi_DrawTopStatus($hGraphics)
    RenderOutGameUi_DrawTopStatusAt($hGraphics, $OUT_UI_LEFT_X, $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y, $OUT_UI_LEFT_W, True)
EndFunc

; Grade affiche dans le bloc de statut (clampe a la plage des assets disponibles).
Func RenderOutGameUi_GetTopStatusGrade()
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    If $iGrade < 1 Then
        Return 1
    ElseIf $iGrade > 9 Then
        Return 9
    EndIf
    Return $iGrade
EndFunc

; Padding vertical de l'icone de grade dans le bloc de statut.
Global Const $OUT_UI_TOP_STATUS_GRADE_PAD_Y = 6

; Hauteur du bloc de statut (icone de grade + padding). Partagee pour que les
; ecrans qui reutilisent le bloc (ex. Chez soi) puissent reflower ce qui suit.
Func RenderOutGameUi_GetTopStatusHeight()
    Local $iGradeAsset = $ASSET_WWW_GRADE_1 + RenderOutGameUi_GetTopStatusGrade() - 1
    Local $iGradeH = Render_GetAssetHeight($iGradeAsset)
    If $iGradeH <= 0 Then
        $iGradeH = 40
    EndIf
    Return $iGradeH + ($OUT_UI_TOP_STATUS_GRADE_PAD_Y * 2)
EndFunc

Func RenderOutGameUi_DrawTopStatusAt($hGraphics, $iX, $iY, $iW, $bRegisterXpRect = True)
    Local $iGrade = RenderOutGameUi_GetTopStatusGrade()
    Local $iGradeAsset = $ASSET_WWW_GRADE_1 + $iGrade - 1
    Local $iGradePadY = $OUT_UI_TOP_STATUS_GRADE_PAD_Y
    Local $iGradeH = Render_GetAssetHeight($iGradeAsset)
    If $iGradeH <= 0 Then
        $iGradeH = 40
    EndIf
    Local $iH = $iGradeH + ($iGradePadY * 2)

    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $COLOR_HIGHLIGHT_YELLOW)
    Render_DrawAssetScreenToGraphics($hGraphics, $iGradeAsset, $iX - 2, $iY + $iGradePadY, 1)
    If $bRegisterXpRect Then
        ; Zone survolable de l'icone de grade pour la popup (issue #419).
        Local $iGradeW = Render_GetAssetWidth($iGradeAsset)
        If $iGradeW <= 0 Then $iGradeW = 40
        $g_iOutUiGradeRectX = $iX - 2
        $g_iOutUiGradeRectY = $iY + $iGradePadY
        $g_iOutUiGradeRectW = $iGradeW
        $g_iOutUiGradeRectH = $iGradeH
    EndIf
    Local $iTextY = $iY + Int(($iH - 18) / 2)
    Local $iXpY = $iY + Int(($iH - 15) / 2)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_LevelLabel"), $iX + 40, $iTextY, 11, $COLOR_BRAND_TEAL, True, 85, 18)
    RenderOutGameUi_DrawText($hGraphics, String(Int($g_tScene[$SCENE_PROF_LEVEL])), $iX + 93, $iTextY, 11, $COLOR_BRAND_ORANGE, True, 28, 18)
    If $bRegisterXpRect Then
        $g_iOutUiXpRectX = $iX + 112
        $g_iOutUiXpRectY = $iXpY
        $g_iOutUiXpRectW = $iW - 122
        $g_iOutUiXpRectH = 15
    EndIf
    RenderOutGameUi_DrawXpBar($hGraphics, $iX + 120, $iXpY, $iW - 130, 15)
EndFunc

Func RenderOutGameUi_DrawXpBar($hGraphics, $iX, $iY, $iW, $iH)
    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    Local $fRatio = 0
    If Progression_IsTeacherAtGradeCap() Then
        ; Au plafond de grade, l'XP est figee a 0 (plus de montee possible) mais la
        ; barre s'affiche pleine : le prof a « rempli » son dernier niveau (#389).
        $fRatio = 1
    ElseIf $iRequired > 0 Then
        $fRatio = $g_tScene[$SCENE_PROF_XP] / $iRequired
    EndIf
    If $fRatio < 0 Then
        $fRatio = 0
    ElseIf $fRatio > 1 Then
        $fRatio = 1
    EndIf

    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, 0xFF9D7F65)
    RenderOutGameUi_FillRect($hGraphics, $iX+1, $iY+1, $iW-2, $iH-2, 0xFFE2BF8B)
    RenderOutGameUi_FillRect($hGraphics, $iX+1, $iY+1, Int(($iW - 2) * $fRatio), $iH-2, 0xFFFFC400)
EndFunc

Func RenderOutGameUi_GetTimelineCellSpriteAsset($iCellIndex)
    If Mission_IsSickLeaveRestCell($iCellIndex) Then
        Return $ASSET_WWW_TIMELINE_CELL_ARRET_MALADIE
    EndIf
    Return ((Mod($iCellIndex, 2) = 0) ? $ASSET_WWW_TIMELINE_CELL_COURS : $ASSET_WWW_TIMELINE_CELL_MIDISOIR)
EndFunc

Func RenderOutGameUi_GetTimelineCellWidth($iCellIndex)
    Local $iAssetW = Render_GetAssetWidth(RenderOutGameUi_GetTimelineCellSpriteAsset($iCellIndex))
    If $iAssetW <= 0 Then Return 0
    ; La cellule "arret maladie" ne contient que 2 sprites (active / passee),
    ; les autres en contiennent 4 (active / future / passee / defaite).
    Local $iSpriteCount = (Mission_IsSickLeaveRestCell($iCellIndex) ? 2 : 4)
    Return Int($iAssetW / $iSpriteCount)
EndFunc

Func RenderOutGameUi_GetTimelineCellSpriteHeight()
    Local $iH = Render_GetAssetHeight($ASSET_WWW_TIMELINE_CELL_COURS)
    If $iH <= 0 Then $iH = $OUT_UI_TIMELINE_H
    Return $iH
EndFunc

Func RenderOutGameUi_GetTimelineCellSpriteOffsetY()
    Return Int((RenderOutGameUi_GetTimelineCellSpriteHeight() - $OUT_UI_TIMELINE_H) / 2)
EndFunc

Func RenderOutGameUi_GetTimelineCellAbsX($iCellIndex)
    Local $iAbsX = 0
    For $i = 0 To $iCellIndex - 1
        $iAbsX += RenderOutGameUi_GetTimelineCellWidth($i)
    Next
    Return $iAbsX
EndFunc

Func RenderOutGameUi_GetTimelineTotalCells()
    ; La timeline affiche MAX_ROUNDS * 2 rounds (un round = un lot
    ; "cours + scene de pause", soit cours+staff_room ou cours+home),
    ; ce qui donne MAX_ROUNDS * 4 cellules au total.
    Local $iRounds = Int($g_tMission[$MISSION_MAX_ROUNDS])
    If $iRounds < 1 Then $iRounds = 1
    Return $iRounds * 4
EndFunc

Func RenderOutGameUi_GetTimelineCellsWidth()
    Return RenderOutGameUi_GetTimelineCellAbsX(RenderOutGameUi_GetTimelineTotalCells())
EndFunc

Func RenderOutGameUi_GetTimelineInnerX()
    Return $OUT_UI_TIMELINE_X + $OUT_UI_TIMELINE_NAV_W
EndFunc

Func RenderOutGameUi_GetTimelineInnerW()
    Local $iRightNavX = $OUT_UI_FRAME_X + $OUT_UI_FRAME_W - $OUT_UI_TIMELINE_NAV_W
    Return $iRightNavX - RenderOutGameUi_GetTimelineInnerX()
EndFunc

Func RenderOutGameUi_GetTimelineMaxScrollPx()
    Local $iInnerW = RenderOutGameUi_GetTimelineInnerW()
    Local $iCellsW = RenderOutGameUi_GetTimelineCellsWidth()
    Local $iMaxScroll = $iCellsW - $iInnerW
    If $iMaxScroll < 0 Then $iMaxScroll = 0
    Return $iMaxScroll
EndFunc

Func RenderOutGameUi_GetTimelineEndBonusBoundaryAbsX()
    Local $iCourses = Int($g_tMission[$MISSION_MAX_ROUNDS])
    If $iCourses < 1 Then $iCourses = 1
    Return RenderOutGameUi_GetTimelineCellAbsX($iCourses * 2)
EndFunc

Func RenderOutGameUi_ComputeAutoCenterScrollPx($iActiveCell)
    Local $iInnerW = RenderOutGameUi_GetTimelineInnerW()
    Local $iActiveAbsX = RenderOutGameUi_GetTimelineCellAbsX($iActiveCell)
    Local $iActiveCellW = RenderOutGameUi_GetTimelineCellWidth($iActiveCell)
    Local $iActiveCenter = $iActiveAbsX + Int($iActiveCellW / 2)

    Local $iScrollPx = $iActiveCenter - Int($iInnerW / 2)
    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()
    If $iScrollPx < 0 Then $iScrollPx = 0
    If $iScrollPx > $iMaxScroll Then $iScrollPx = $iMaxScroll
    Return $iScrollPx
EndFunc

Func RenderOutGameUi_GetTimelineScrollPx()
    Local $iActiveCell = RenderOutGameUi_GetActiveTimelineCell()
    If $iActiveCell <> $g_iOutUiTimelineLastCenteredCell Then
        $g_iOutUiTimelineScrollPx = RenderOutGameUi_ComputeAutoCenterScrollPx($iActiveCell)
        $g_iOutUiTimelineLastCenteredCell = $iActiveCell
    EndIf

    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()
    If $g_iOutUiTimelineScrollPx < 0 Then $g_iOutUiTimelineScrollPx = 0
    If $g_iOutUiTimelineScrollPx > $iMaxScroll Then $g_iOutUiTimelineScrollPx = $iMaxScroll
    Return $g_iOutUiTimelineScrollPx
EndFunc

Func RenderOutGameUi_DrawTimelineCellSprite($hGraphics, $iCellIndex, $iActiveCell, $iCellW, $iScreenX, $iY)
    Local $iAsset = RenderOutGameUi_GetTimelineCellSpriteAsset($iCellIndex)
    If $g_aAssets[$iAsset] = 0 Then Return

    Local $bCourse = (Mod($iCellIndex, 2) = 0)
    Local $iSpriteIndex
    If Mission_IsSickLeaveRestCell($iCellIndex) Then
        ; Cellule "arret maladie" : 2 sprites seulement, pas de cas "future"
        ; (la cellule n'existe qu'apres le game over, elle est donc active ou passee).
        $iSpriteIndex = ($iCellIndex = $iActiveCell ? 0 : 1)
    ElseIf $bCourse And Mission_IsDefeatedCourseCell($iCellIndex) Then
        $iSpriteIndex = 3
    ElseIf $iCellIndex = $iActiveCell Then
        $iSpriteIndex = 0
    ElseIf $iCellIndex < $iActiveCell Then
        $iSpriteIndex = 2
    Else
        $iSpriteIndex = 1
    EndIf

    Local $iAssetH = RenderOutGameUi_GetTimelineCellSpriteHeight()
    Local $iOffsetY = RenderOutGameUi_GetTimelineCellSpriteOffsetY()
    Local $iSrcX = $iSpriteIndex * $iCellW
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], _
            $iSrcX, 0, $iCellW, $iAssetH, _
            $iScreenX, $iY - $iOffsetY, $iCellW, $iAssetH)
EndFunc

Func RenderOutGameUi_DrawTimeline($hGraphics)
    Local $iY = $OUT_UI_TIMELINE_Y
    Local $iLeftNavX = $OUT_UI_TIMELINE_X
    Local $iRightNavX = $OUT_UI_FRAME_X + $OUT_UI_FRAME_W - $OUT_UI_TIMELINE_NAV_W
    Local $iInnerX = RenderOutGameUi_GetTimelineInnerX()
    Local $iInnerW = RenderOutGameUi_GetTimelineInnerW()

    Local $aLabels[4] = ["Cours", "Midi", "Cours", "Soir"]
    Local $iActiveCell = RenderOutGameUi_GetActiveTimelineCell()
    Local $iTotalCells = RenderOutGameUi_GetTimelineTotalCells()
    Local $iCellsW = RenderOutGameUi_GetTimelineCellsWidth()
    Local $iEndBonusW = Render_GetAssetWidth($ASSET_WWW_TIMELINE_END_BONUS)
    Local $iEndBonusH = Render_GetAssetHeight($ASSET_WWW_TIMELINE_END_BONUS)
    Local $iScrollPx = RenderOutGameUi_GetTimelineScrollPx()
    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()

    _GDIPlus_GraphicsSetClipRect($hGraphics, $iInnerX, $iY - 8, $iInnerW, $OUT_UI_TIMELINE_H + 16)

    RenderOutGameUi_FillRect($hGraphics, $iInnerX, $iY, $iInnerW, $OUT_UI_TIMELINE_H, 0xFFFFFFFF)

    Local $iAbsX = 0
    For $i = 0 To $iTotalCells - 1
        Local $sLabel = $aLabels[Mod($i, 4)]
        Local $bCourse = ($sLabel = "Cours")
        Local $iCellW = RenderOutGameUi_GetTimelineCellWidth($i)
        Local $iScreenX = $iInnerX + $iAbsX - $iScrollPx
        If ($iScreenX + $iCellW) > $iInnerX And $iScreenX < ($iInnerX + $iInnerW) Then
            Local $bActive = ($i = $iActiveCell)
            RenderOutGameUi_DrawTimelineCellSprite($hGraphics, $i, $iActiveCell, $iCellW, $iScreenX, $iY)
            If $bActive Then
                Local $iHeadW = Render_GetAssetWidth($ASSET_WWW_ICON_JAMES_HEAD)
                Local $iHeadH = Render_GetAssetHeight($ASSET_WWW_ICON_JAMES_HEAD)
                Local $iSpriteH = RenderOutGameUi_GetTimelineCellSpriteHeight()
                Local $iSpriteOffsetY = RenderOutGameUi_GetTimelineCellSpriteOffsetY()
                Local $iHeadX = $iScreenX + Int(($iCellW - $iHeadW) / 2)
                Local $iHeadY = ($iY - $iSpriteOffsetY) + Int(($iSpriteH - $iHeadH) / 2)
                Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_JAMES_HEAD, $iHeadX, $iHeadY, 1)
            ElseIf Mission_IsSickLeaveRestCell($i) Then
                ; Cellule "arret maladie" non active (passee) : libelle blanc.
                Local $sSickLabel = L10n_Get("OutUi_SickLeave")
                Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sSickLabel, 8, False)
                Local $iTextX = $iScreenX + Int(($iCellW - $iTextW) / 2)
                Local $iTextY = $iY + Int(($OUT_UI_TIMELINE_H - 16) / 2) + 1
                RenderOutGameUi_DrawText($hGraphics, $sSickLabel, $iTextX, $iTextY, 8, 0xFFFFFFFF, False, $iCellW, 16)
            ElseIf Not ($bCourse And Mission_IsDefeatedCourseCell($i)) Then
                Local $iTextSize = ($bCourse ? 9 : 8)
                Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, $bCourse)
                Local $iTextX = $iScreenX + Int(($iCellW - $iTextW) / 2)
                Local $iTextY = $iY + Int(($OUT_UI_TIMELINE_H - 16) / 2) + 1
                Local $iTextColor = ($i < $iActiveCell ? 0xFF948669 : $COLOR_BRAND_ORANGE)
                RenderOutGameUi_DrawText($hGraphics, $sLabel, $iTextX, $iTextY, $iTextSize, $iTextColor, $bCourse, $iCellW, 16)
            EndIf
        EndIf
        $iAbsX += $iCellW
    Next

    If $iEndBonusW > 0 And $g_aAssets[$ASSET_WWW_TIMELINE_END_BONUS] <> 0 Then
        Local $iBonusBoundaryAbsX = RenderOutGameUi_GetTimelineEndBonusBoundaryAbsX()
        Local $iBonusScreenX = $iInnerX + $iBonusBoundaryAbsX - $iScrollPx - Int($iEndBonusW / 2)
        If ($iBonusScreenX + $iEndBonusW) > $iInnerX And $iBonusScreenX < ($iInnerX + $iInnerW) Then
            Local $iBonusY = $iY + Int(($OUT_UI_TIMELINE_H - $iEndBonusH) / 2)
            Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_TIMELINE_END_BONUS, $iBonusScreenX, $iBonusY, 1)
        EndIf
    EndIf

    _GDIPlus_GraphicsResetClip($hGraphics)

    Local $bLeftEnabled = ($iScrollPx > 0)
    Local $bRightEnabled = ($iScrollPx < $iMaxScroll)
    RenderOutGameUi_DrawTimelineNav($hGraphics, $iLeftNavX, $iY, False, $bLeftEnabled)
    RenderOutGameUi_DrawTimelineNav($hGraphics, $iRightNavX, $iY, True, $bRightEnabled)
EndFunc

Func RenderOutGameUi_DrawTimelineNav($hGraphics, $iX, $iY, $bRight, $bEnabled)
    If $g_aAssets[$ASSET_WWW_TIMELINE_NAV] = 0 Then
        Return
    EndIf
    Local $iSrcX = ($bEnabled ? 0 : 32)
    Local $iNavFrameW = $OUT_UI_TIMELINE_NAV_W
    Local $iNavFrameH = $OUT_UI_TIMELINE_H
    If $bRight Then
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iX + $iNavFrameW, $iY)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_WWW_TIMELINE_NAV], $iSrcX, 0, $iNavFrameW, $iNavFrameH, 0, 0, $iNavFrameW, $iNavFrameH)
        _GDIPlus_GraphicsResetTransform($hGraphics)
    Else
        _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_WWW_TIMELINE_NAV], $iSrcX, 0, $iNavFrameW, $iNavFrameH, $iX, $iY, $iNavFrameW, $iNavFrameH)
    EndIf
EndFunc

Func RenderOutGameUi_DrawLeftPanel($hGraphics)
    RenderOutGameUi_DrawObjectivesPanel($hGraphics)
    RenderOutGameUi_DrawClassList($hGraphics)
    RenderOutGameUi_DrawSendStudentButton($hGraphics)
EndFunc

Func RenderOutGameUi_DrawObjectivesPanel($hGraphics)
    Local $iX = $OUT_UI_LEFT_X
    Local $iY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60 + RenderOutGameUi_GetSeasonBreakOffset()

    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_ObjectivesTitle"), $iX, $iY, 13, $COLOR_BRAND_ORANGE, True, 150, 20)
    $iY += 28
    RenderOutGameUi_DrawMissionBox($hGraphics, $iX, $iY, $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD, 52)
    $iY += 60
    RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY, 0)
    $iY += $OUT_UI_BONUS_BOX_H + 10
    RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY, 1)
EndFunc
; Bloc « Mission suivante » affiche en HOME post-mission (aucune mission active),
; a la place des objectifs masques : invite le joueur a relancer un cours.
Func RenderOutGameUi_DrawNextMissionPanel($hGraphics)
    Local $iX = $OUT_UI_LEFT_X
    Local $iY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60 + RenderOutGameUi_GetSeasonBreakOffset()
    Local $iW = $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD

    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_NextMissionTitle"), $iX, $iY, 13, $COLOR_BRAND_ORANGE, True, $iW, 20)
    $iY += 28

    Local $sText = L10n_Get("OutUi_ChooseClass")
    Local $iPad = 10
    Local $iLineH = 18
    Local $iTextX = $iX + $iPad
    Local $iTextY = $iY + $iPad
    Local $iTextW = $iW - ($iPad * 2)

    ; 1er passage en mesure pour dimensionner l'encadre, 2e passage pour dessiner.
    Local $iTextH = RenderOutGameUi_DrawWrappedRichText($hGraphics, $sText, $iTextX, $iTextY, $iTextW, 10, $OUT_UI_TEXT_BLUE_COLOR, $iLineH, False)
    Local $iBoxH = $iTextH + ($iPad * 2)
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iBoxH, 0xFFEAF3F5)
    RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iBoxH, $COLOR_BRAND_TEAL_MUTED)
    RenderOutGameUi_DrawWrappedRichText($hGraphics, $sText, $iTextX, $iTextY, $iTextW, 10, $OUT_UI_TEXT_BLUE_COLOR, $iLineH, True)
EndFunc

; Dessine un texte multi-lignes avec gras inline (portions entre marqueurs **...**),
; en gerant le retour a la ligne au mot pres dans la largeur $iMaxW. Retourne la
; hauteur totale occupee. $bDraw a False ne fait que mesurer (pas de rendu).
Func RenderOutGameUi_DrawWrappedRichText($hGraphics, $sText, $iX, $iY, $iMaxW, $iSize, $iColor, $iLineH, $bDraw = True)
    ; Largeur d'une espace (MeasureString rogne les espaces de fin : on la deduit
    ; de la difference entre deux mots colles et separes par une espace).
    Local $iSpaceW = RenderOutGameUi_MeasureTextWidth($hGraphics, "n n", $iSize, False) - _
            RenderOutGameUi_MeasureTextWidth($hGraphics, "nn", $iSize, False)
    If $iSpaceW < 1 Then $iSpaceW = Int($iSize / 2) + 1

    ; Decoupe en segments alternes normal/gras autour des marqueurs "**".
    Local $aSegments = StringSplit($sText, "**", 1)
    Local $iCurX = $iX
    Local $iCurY = $iY
    For $iSeg = 1 To $aSegments[0]
        Local $bBold = (Mod($iSeg, 2) = 0)
        Local $aWords = StringSplit($aSegments[$iSeg], " ", 2)
        For $iWord = 0 To UBound($aWords) - 1
            Local $sWord = $aWords[$iWord]
            If $sWord = "" Then ContinueLoop
            Local $iWordW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sWord, $iSize, $bBold)
            Local $bNeedSpace = ($iCurX > $iX)
            ; Retour a la ligne si le mot (precede de son espace) deborde.
            If $bNeedSpace And ($iCurX + $iSpaceW + $iWordW > $iX + $iMaxW) Then
                $iCurY += $iLineH
                $iCurX = $iX
                $bNeedSpace = False
            EndIf
            If $bNeedSpace Then $iCurX += $iSpaceW
            If $bDraw Then RenderOutGameUi_DrawText($hGraphics, $sWord, $iCurX, $iCurY, $iSize, $iColor, $bBold, $iWordW + 8, $iLineH)
            $iCurX += $iWordW
        Next
    Next
    Return ($iCurY - $iY) + $iLineH
EndFunc

Func RenderOutGameUi_GetClassListY()
    Return $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60 + 60 + $OUT_UI_BONUS_BOX_H + 10 + $OUT_UI_BONUS_BOX_H + 45 + RenderOutGameUi_GetSeasonBreakOffset()
EndFunc

Func RenderOutGameUi_GetDisplayedStudentRows()
    ; Affiche toute la classe (jusqu'a 8 eleves) : pas de plafond. La feuille
    ; s'allonge si besoin via RenderOutGameUi_GetPaperHeight (cf. issue #407).
    Local $iRows = UBound($g_aStudents)
    If $iRows < 0 Then
        $iRows = 0
    EndIf
    Return $iRows
EndFunc

Func RenderOutGameUi_UpdateSendStudentRect()
    $g_iOutUiSendStudentX = $OUT_UI_LEFT_X
    $g_iOutUiSendStudentY = RenderOutGameUi_GetClassListY() + 26 + 20 + (RenderOutGameUi_GetDisplayedStudentRows() * 21) + 4
    $g_iOutUiSendStudentW = 108
    $g_iOutUiSendStudentH = 22
EndFunc

Func RenderOutGameUi_DrawClassList($hGraphics)
    RenderOutGameUi_DrawClassInfo($hGraphics, $OUT_UI_LEFT_X, RenderOutGameUi_GetClassListY(), False)
EndFunc

Func RenderOutGameUi_DrawSendStudentButton($hGraphics)
    RenderOutGameUi_UpdateSendStudentRect()
    RenderOutGameUi_FillRect($hGraphics, $g_iOutUiSendStudentX, $g_iOutUiSendStudentY, $g_iOutUiSendStudentW, $g_iOutUiSendStudentH, $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_SendStudent"), $g_iOutUiSendStudentX + 5, $g_iOutUiSendStudentY + 3, 8, 0xFFFFFFFF, False, $g_iOutUiSendStudentW - 8, 12)
EndFunc

; Hauteur reservee sous le bloc XP pour le bouton « Grandes vacances » (issue
; #389). Nulle hors plafond de grade ; sinon, tous les blocs qui suivent le bloc
; XP (objectifs, mission suivante, liste des eleves...) decalent d'autant.
Func RenderOutGameUi_GetSeasonBreakOffset()
    If Not Progression_IsTeacherAtGradeCap() Then
        Return 0
    EndIf
    Return $OUT_UI_SEASON_BREAK_MARGIN_TOP + $OUT_UI_SEASON_BREAK_H + $OUT_UI_SEASON_BREAK_MARGIN_BOTTOM
EndFunc

; Dessine le bouton « Grandes vacances » a la position donnee (coin haut-gauche)
; et enregistre sa zone cliquable/survolee. Hors plafond de grade, n'affiche rien
; et neutralise la zone (W=0) pour que le hit-test soit faux.
Func RenderOutGameUi_DrawSeasonBreakButtonAt($hGraphics, $iX, $iY)
    $g_iOutUiSeasonBreakX = $iX
    $g_iOutUiSeasonBreakY = $iY
    $g_iOutUiSeasonBreakH = $OUT_UI_SEASON_BREAK_H
    If Not Progression_IsTeacherAtGradeCap() Then
        $g_iOutUiSeasonBreakW = 0
        Return
    EndIf
    $g_iOutUiSeasonBreakW = $OUT_UI_SEASON_BREAK_W
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $OUT_UI_SEASON_BREAK_W, $OUT_UI_SEASON_BREAK_H, $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_SeasonBreakButton"), $iX + 5, $iY + 3, 8, 0xFFFFFFFF, False, $OUT_UI_SEASON_BREAK_W - 8, 12)
EndFunc

; Position du bouton dans le hub (juste sous le bloc XP, au-dessus des objectifs).
Func RenderOutGameUi_GetSeasonBreakButtonY()
    Return $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60 + $OUT_UI_SEASON_BREAK_MARGIN_TOP
EndFunc

; Variante hub : positionne le bouton sous le bloc XP de la colonne de gauche.
Func RenderOutGameUi_DrawSeasonBreakButton($hGraphics)
    RenderOutGameUi_DrawSeasonBreakButtonAt($hGraphics, $OUT_UI_LEFT_X, RenderOutGameUi_GetSeasonBreakButtonY())
EndFunc

Func RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY)
    If $g_iOutUiSeasonBreakW <= 0 Or $g_iOutUiSeasonBreakH <= 0 Then
        Return 0
    EndIf

    Return ($iMouseX >= $g_iOutUiSeasonBreakX And $iMouseX <= ($g_iOutUiSeasonBreakX + $g_iOutUiSeasonBreakW) And _
            $iMouseY >= $g_iOutUiSeasonBreakY And $iMouseY <= ($g_iOutUiSeasonBreakY + $g_iOutUiSeasonBreakH))
EndFunc

; Popup au survol du bouton, dessinee hors cache (comme la popup d'XP).
Func RenderOutGameUi_DrawSeasonBreakPopup($hGraphics)
    If Not $g_iOutUiHoveredSeasonBreak Then
        Return
    EndIf

    Local $iAnchorX = $g_iOutUiSeasonBreakX + Int($g_iOutUiSeasonBreakW / 2)
    Local $iAnchorY = $g_iOutUiSeasonBreakY
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, _
            L10n_Get("OutUi_MaxLevelPopup"))
EndFunc

; Index du bloc « Objectif bonus » sous le curseur, -1 si aucun (issue #433).
Func RenderOutGameUi_GetHoveredBonus($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aOutUiBonusHitRects) - 1
        Local $iW = $g_aOutUiBonusHitRects[$i][2]
        Local $iH = $g_aOutUiBonusHitRects[$i][3]
        If $iW <= 0 Or $iH <= 0 Then ContinueLoop
        Local $iX = $g_aOutUiBonusHitRects[$i][0]
        Local $iY = $g_aOutUiBonusHitRects[$i][1]
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Popup au survol d'un bloc « Objectif bonus », dessinee hors cache (issue #433).
Func RenderOutGameUi_DrawBonusPopup($hGraphics)
    If $g_iOutUiHoveredBonus < 0 Or $g_iOutUiHoveredBonus >= UBound($g_aOutUiBonusHitRects) Then
        Return
    EndIf

    Local $iAnchorX = $g_aOutUiBonusHitRects[$g_iOutUiHoveredBonus][0] + Int($g_aOutUiBonusHitRects[$g_iOutUiHoveredBonus][2] / 2)
    Local $iAnchorY = $g_aOutUiBonusHitRects[$g_iOutUiHoveredBonus][1]
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, _
            L10n_Get("OutUi_BonusObjectivePopupL1") & @LF & L10n_Get("OutUi_BonusObjectivePopupL2"))
EndFunc

; $bShowReward : affiche la ligne « XP de la mission + cours restants » sous
; l'objectif. L'ecran recapitulatif la masque (il affiche l'XP a part).
Func RenderOutGameUi_DrawMissionBox($hGraphics, $iX, $iY, $iW, $iH, $bShowReward = True)
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, 0xFFE8E8E8)
    RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iH, $COLOR_BRAND_TEAL_MUTED)
    RenderOutGameUi_DrawText($hGraphics, Mission_GetObjectiveText(), $iX + 8, $iY + 9, 10, $COLOR_BRAND_TEAL, False, $iW - 16, 16)
    If Not $bShowReward Then
        Return
    EndIf
    Local $sXpReward = String(Mission_GetCurrentXpReward())
    Local $iXpRewardW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sXpReward, 10, True)
    RenderOutGameUi_DrawText($hGraphics, $sXpReward, $iX + 8, $iY + 29, 10, $COLOR_BRAND_ORANGE, True, $iXpRewardW + 4, 16)
    Local $iIconX = $iX + 8 + $iXpRewardW + 3
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_SMALL_XP, $iIconX, $iY + 31, 1)
    Local $iRemainingX = $iIconX + Render_GetAssetWidth($ASSET_WWW_ICON_SMALL_XP) + 5
    RenderOutGameUi_DrawText($hGraphics, Mission_GetRemainingRoundsText(), $iRemainingX, $iY + 29, 9, $COLOR_BRAND_TEAL, False, ($iX + $iW) - $iRemainingX - 8, 16)
EndFunc

; Affichage generique d'une note d'eleve : « XX /20 », rouge si < 10, verte sinon.
; Centralise ici pour rester identique sur tous les ecrans (bilan, recap, ...).
Func RenderOutGameUi_FormatStudentGrade($vGrade)
    Return Student_FormatGrade($vGrade) & " /20"
EndFunc

Func RenderOutGameUi_GetGradeColor($vGrade)
    If Number($vGrade) >= 10 Then
        Return $OUT_UI_GRADE_PASS_COLOR
    EndIf
    Return $OUT_UI_GRADE_FAIL_COLOR
EndFunc

; Bloc jaune « Resultats de la classe » : tableau Prenom / Note (colorisee, « XX /20 »,
; alignee a droite) de TOUS les eleves, hauteur de ligne adaptative pour eviter le
; defilement. Le titre optionnel ($sCaption) s'affiche a l'interieur du bloc ; il
; n'apparait que sur les ecrans qui le demandent (recap), pas sur le bilan.
; $bShowEvolution : tampon vert a droite des eleves ayant ete battus (HP <= 0)
; pendant le cours (masque sur l'ecran recapitulatif).
Func RenderOutGameUi_DrawClassResultsBox($hGraphics, $iX, $iY, $iW, $iH, $sCaption = "", $bShowEvolution = True)
    If $iH < 40 Then
        Return
    EndIf

    Local $iTopPad = 6
    ; +10px d'espace entre le titre « Resultats de la classe » et l'entete Prenom/Note.
    Local $iCaptionH = ($sCaption <> "") ? 32 : 0
    Local $iHeaderH = 24
    Local $iBottomPad = 6
    Local $iStudentCount = UBound($g_aStudents)

    Local $iRowsAreaH = $iH - $iTopPad - $iCaptionH - $iHeaderH - $iBottomPad
    If $iRowsAreaH < 0 Then
        $iRowsAreaH = 0
    EndIf

    Local $iRowH = 18
    If $iStudentCount > 0 Then
        $iRowH = Int($iRowsAreaH / $iStudentCount)
        If $iRowH > 20 Then
            $iRowH = 20
        ElseIf $iRowH < 14 Then
            $iRowH = 14
        EndIf
    EndIf

    Local $iBoxH = $iTopPad + $iCaptionH + $iHeaderH + ($iStudentCount * $iRowH) + $iBottomPad
    If $iBoxH > $iH Then
        $iBoxH = $iH
    EndIf
    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iBoxH, $OUT_UI_RESULTS_BG_COLOR)

    ; Bord droit de la colonne « Note » : on reserve la place du tampon d'evolution
    ; quand il peut s'afficher, pour que les notes alignees a droite ne le chevauchent pas.
    Local $iEvolutionReserve = $bShowEvolution ? 22 : 0
    Local $iNoteRight = $iX + $iW - 8 - $iEvolutionReserve

    Local $iCurY = $iY + $iTopPad
    If $sCaption <> "" Then
        RenderOutGameUi_DrawText($hGraphics, $sCaption, $iX + 8, $iCurY, 12, $OUT_UI_TEXT_BLUE_COLOR, True, $iW - 16, 18)
        $iCurY += $iCaptionH
    EndIf

    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_ColFirstName"), $iX + 8, $iCurY, 10, $OUT_UI_TEXT_BLUE_COLOR, False, 100, 16)
    RenderOutGameUi_DrawTextRight($hGraphics, L10n_Get("OutUi_ColNote"), $iNoteRight, $iCurY, 10, $OUT_UI_TEXT_BLUE_COLOR, False, 60, 16)
    $iCurY += $iHeaderH

    For $i = 0 To $iStudentCount - 1
        If ($iCurY + $iRowH) > ($iY + $iBoxH) Then
            ExitLoop
        EndIf
        RenderOutGameUi_DrawText($hGraphics, String($g_aStudents[$i][$STUDENT_NAME]), $iX + 8, $iCurY, 10, $OUT_UI_TEXT_BLUE_COLOR, False, 100, 16)
        RenderOutGameUi_DrawTextRight($hGraphics, RenderOutGameUi_FormatStudentGrade($g_aStudents[$i][$STUDENT_GRADE]), _
                $iNoteRight, $iCurY, 10, RenderOutGameUi_GetGradeColor($g_aStudents[$i][$STUDENT_GRADE]), False, 60, 16)
        If $bShowEvolution And Int($g_aStudents[$i][$STUDENT_HP]) <= 0 And $g_aAssets[$ASSET_WWW_ICON_EVOLV_UP] <> 0 Then
            Local $iEvolvW = Render_GetAssetWidth($ASSET_WWW_ICON_EVOLV_UP)
            Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_EVOLV_UP, $iX + $iW - $iEvolvW - 8, $iCurY, 1)
        EndIf
        $iCurY += $iRowH
    Next
EndFunc

Func RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY, $iIndex = 0)
    Local $iBoxX = $iX + $OUT_UI_BONUS_ICON_W + 5
    Local $iBoxW = ($iX + $OUT_UI_LEFT_W) - $iBoxX - $OUT_UI_BONUS_RIGHT_PAD
    Local $BONUS_OBJECTIF_WIDTH = 90

    ; Memorise la zone survolable du bloc (issue #433) : reutilisee par
    ; RenderOutGameUi_UpdateHover pour declencher soulignement + popup.
    If $iIndex >= 0 And $iIndex < UBound($g_aOutUiBonusHitRects) Then
        $g_aOutUiBonusHitRects[$iIndex][0] = $iBoxX
        $g_aOutUiBonusHitRects[$iIndex][1] = $iY
        $g_aOutUiBonusHitRects[$iIndex][2] = $iBoxW
        $g_aOutUiBonusHitRects[$iIndex][3] = $OUT_UI_BONUS_BOX_H
    EndIf
    Local $bHover = ($g_iOutUiHoveredBonus = $iIndex)

    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_PLUS, $iX, $iY + ($OUT_UI_BONUS_BOX_H - $OUT_UI_BONUS_ICON_W)/2, 1)
    RenderOutGameUi_FillRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, 0xFFE8E8E8)
    RenderOutGameUi_DrawRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, 0xFFDBDBDF)
    Local $iTextX = $iX + 30
    Local $iTextY = $iY + 6
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_BonusObjective") & " ", $iTextX, $iTextY, 9, $COLOR_BRAND_TEAL, False, $BONUS_OBJECTIF_WIDTH, 14)
    Local $iEnAttenteX = $iTextX + $BONUS_OBJECTIF_WIDTH
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_Pending"), $iEnAttenteX, $iTextY - 1, 9, $COLOR_BRAND_TEAL, True, $OUT_UI_LEFT_W - 116, 14)

    ; Soulignement de la ligne « Objectif bonus : en attente » au survol du bloc.
    If $bHover Then
        Local $iEnAttenteW = RenderOutGameUi_MeasureTextWidth($hGraphics, L10n_Get("OutUi_Pending"), 9, True)
        RenderOutGameUi_FillRect($hGraphics, $iTextX, $iTextY + 13, ($iEnAttenteX + $iEnAttenteW) - $iTextX, 1, $COLOR_BRAND_TEAL)
    EndIf
EndFunc

Func RenderOutGameUi_DrawClassInfo($hGraphics, $iX, $iY, $bDrawSendStudentButton = True)
    RenderOutGameUi_DrawText($hGraphics, Mission_GetClassDisplayName(), $iX, $iY, 12, $COLOR_BRAND_ORANGE, True, 115, 18)
    Local $iDifficultyAsset = $ASSET_WWW_ICON_DIFF_1 + Mission_GetDifficulty() - 1
    Render_DrawAssetScreenToGraphics($hGraphics, $iDifficultyAsset, $iX + 105, $iY - 2, 1)

    $iY += 26
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_ColFirstName"), $iX + 7, $iY, 10, $COLOR_BRAND_TEAL, True, 115, 16)
    Local $iClassRightX = $iX + $OUT_UI_LEFT_W - 20 - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    RenderOutGameUi_DrawTextRight($hGraphics, L10n_Get("OutUi_ColNote"), $iClassRightX, $iY, 10, $COLOR_BRAND_TEAL, True, 55, 16)
    $iY += 20

    Local $iRows = RenderOutGameUi_GetDisplayedStudentRows()

    ; Largeur de surbrillance de ligne : alignee sur la zone survolable
    ; (cf. RenderOutGameUi_GetHoveredClassListStudent).
    Local $iRowW = $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD

    For $i = 0 To $iRows - 1
        ; Fond jaune de la ligne : plein au survol, sinon flash anime au gain de note.
        If $g_iOutUiHoveredStudent = $i Then
            RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iRowW, 18, 0xFFFFFCCA)
        Else
            Local $iFlashAlpha = Student_GetGradeFlashAlpha($i)
            If $iFlashAlpha > 0 Then
                RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iRowW, 18, BitOR(BitShift($iFlashAlpha, -24), 0xFFFCCA))
            EndIf
        EndIf
        RenderOutGameUi_DrawText($hGraphics, String($g_aStudents[$i][$STUDENT_NAME]), $iX + 7, $iY, 10, $COLOR_BRAND_TEAL, False, 90, 16)
        Local $fGrade = Number($g_aStudents[$i][$STUDENT_GRADE])
        Local $iGradeColor = RenderOutGameUi_GetGradeColor($fGrade)
        RenderOutGameUi_DrawTextRight($hGraphics, Student_FormatGrade($fGrade) & " / 20", $iClassRightX, $iY, 10, $iGradeColor, False, 65, 16)
        $iY += 21
    Next

    RenderOutGameUi_UpdateSendStudentRect()
    If $bDrawSendStudentButton Then
        RenderOutGameUi_DrawSendStudentButton($hGraphics)
    EndIf
EndFunc

Func RenderOutGameUi_DrawMissionChoicePage($hGraphics)
    Local $iPageH = RenderOutGameUi_GetMissionChoiceRenderHeight()

    Local $hPageBitmap = _GDIPlus_BitmapCreateFromScan0($g_tEngine[$ENGINE_LOGICAL_WIDTH], $iPageH, $GDIP_PXF32PARGB)
    If $hPageBitmap = 0 Then
        Return
    EndIf

    Local $hPageGraphics = _GDIPlus_ImageGetGraphicsContext($hPageBitmap)
    If $hPageGraphics = 0 Then
        _GDIPlus_BitmapDispose($hPageBitmap)
        Return
    EndIf

    _GDIPlus_GraphicsSetInterpolationMode($hPageGraphics, 5)
    _GDIPlus_GraphicsSetPixelOffsetMode($hPageGraphics, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hPageGraphics, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hPageGraphics, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hPageGraphics, 0x00000000)

    RenderOutGameUi_DrawBackgroundDecorations($hPageGraphics, 0)
    RenderOutGameUi_DrawPaperAt($hPageGraphics, $OUT_UI_PAPER_Y)
    ; Le bandeau superieur n'est plus dessine dans le bitmap de page mis en cache :
    ; il est compose en overlay (avec offset -scrollY) apres le blit, pour que son
    ; survol ne reconstruise plus toute la page (issue #421).
    RenderOutGameUi_DrawMissionChoice($hPageGraphics, 0)

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hPageBitmap, 0, $g_iOutUiMissionChoiceScrollY, _
            $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], _
            0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
    _GDIPlus_GraphicsDispose($hPageGraphics)
    _GDIPlus_BitmapDispose($hPageBitmap)

    RenderOutGameUi_OffsetMissionOfferHitRects(-$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionPsyHitRects(-$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionCharacterHoverRects(-$g_iOutUiMissionChoiceScrollY)
    RenderOutGameUi_OffsetMissionDifficultyHoverRects(-$g_iOutUiMissionChoiceScrollY)
    ; Les hit-rects du bandeau sont desormais poses par l'overlay DrawTopBar (avec
    ; son propre offset de scroll), plus besoin de les reajuster ici (issue #421).
    RenderOutGameUi_DrawMissionChoiceScrollBar($hGraphics, $OUT_UI_LEFT_X, 0, $OUT_UI_PAPER_W - ($OUT_UI_PAPER_PAD_X * 2), $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
EndFunc

; Retourne l'index de l'icone de menu sous le curseur (0..3), ou -1 si aucune.
; S'appuie sur les hit-rects calcules lors du dernier dessin du bandeau.
Func RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
    For $i = 0 To $OUT_UI_TOPBAR_ICON_COUNT - 1
        Local $iX = Int($g_aOutUiTopBarIconRects[$i][0])
        Local $iY = Int($g_aOutUiTopBarIconRects[$i][1])
        Local $iW = Int($g_aOutUiTopBarIconRects[$i][2])
        Local $iH = Int($g_aOutUiTopBarIconRects[$i][3])
        If $iW <= 0 Or $iH <= 0 Then
            ContinueLoop
        EndIf
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Met a jour l'icone du bandeau survolee. Appele globalement (tous ecrans).
Func RenderOutGameUi_UpdateTopBarHover($iMouseX, $iMouseY)
    $g_iOutUiTopBarHoverIcon = RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
EndFunc

; Gere un clic sur le bandeau. Retourne True si le clic est consomme.
Func RenderOutGameUi_HandleTopBarClick($iMouseX, $iMouseY)
    Local $iIcon = RenderOutGameUi_GetTopBarIconAt($iMouseX, $iMouseY)
    If $iIcon < 0 Then
        Return False
    EndIf
    Switch $iIcon
        Case $OUT_UI_TOPBAR_JOUER
            ; Retour au jeu : on quitte les ecrans « Chez soi » / « Grandes
            ; vacances » s'ils etaient ouverts.
            ChezSoi_Exit()
            GrandesVacances_Exit()
            ; Acces au jeu : si aucune mission active ni offre en attente, on
            ; (re)genere des offres pour ouvrir l'ecran de selection de mission.
            ; Exception : le hub post-mission (maison, mission validee) ne relance
            ; une mission que via le bouton « Nouvelle mission », pas par « Jouer ».
            If Not Mission_HasActive() And Not Mission_HasOffers() And Not Scene_IsHome() Then
                Mission_GenerateDefaultOffers()
                Save_SaveMissionOffers()
                Render_InvalidateAllCaches()
            EndIf
        Case $OUT_UI_TOPBAR_CHEZ_SOI
            ; Ouvre l'ecran « Chez soi » (issue #249).
            GrandesVacances_Exit()
            ChezSoi_Enter()
        Case $OUT_UI_TOPBAR_CLASSEMENT, $OUT_UI_TOPBAR_FORUMS
            ; Inactifs : « Classement » / « Forums » n'ont pas encore d'ecran cible.
    EndSwitch
    Return True
EndFunc

; Clé de cache du bandeau : invalidée par l'icone survolee et le montant du
; budget (les seuls etats qui changent son rendu).
Func RenderOutGameUi_BuildTopBarCacheKey()
    Return "topbar|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            Int($g_iOutUiTopBarHoverIcon) & "|" & Int($g_tScene[$SCENE_PROF_BUDGET])
EndFunc

; Compose le bandeau depuis son layer en cache. Le layer fait la taille de
; l'ecran (infra de cache partagee) mais le bandeau ne remplit que la bande
; reservee en haut : on ne blit donc que ces $OUT_UI_PAPER_MARGIN_TOP lignes,
; au lieu d'alpha-composer ~77% de pixels transparents chaque frame sur les
; ecrans qui se redessinent en continu (selection de mission, modaux).
Func RenderOutGameUi_DrawTopBarCached()
    If Not RenderOutGameUi_EnsureCache($OUT_UI_CACHE_TOPBAR) Then
        Return
    EndIf

    Local $sKey = RenderOutGameUi_BuildTopBarCacheKey()
    If $sKey <> String($g_aOutUiCaches[$OUT_UI_CACHE_TOPBAR][$OUT_UI_CACHE_KEY]) Then
        RenderOutGameUi_RebuildCache($OUT_UI_CACHE_TOPBAR, $sKey)
    EndIf

    If $g_aOutUiCaches[$OUT_UI_CACHE_TOPBAR][$OUT_UI_CACHE_BITMAP] = 0 Then
        Return
    EndIf

    Local $iBandH = $OUT_UI_PAPER_MARGIN_TOP
    If $iBandH > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then $iBandH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    _GDIPlus_GraphicsDrawImageRectRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aOutUiCaches[$OUT_UI_CACHE_TOPBAR][$OUT_UI_CACHE_BITMAP], _
            0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $iBandH, _
            0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $iBandH)
EndFunc

; Bandeau de menu superieur (issue #247) : logo « Teacher Story », 4 icones
; rondes de navigation et indicateur de budget (cochon + montant + piece).
; Tous les elements sont a leur taille native, espaces de $OUT_UI_TOPBAR_GAP,
; et le groupe entier est centre horizontalement. Fond transparent.
; $iOffsetY decale tout le bandeau verticalement (et ses hit-rects) : il vaut 0
; pour la couche en cache fixe, et -scrollY sur les ecrans defilants (selection
; de mission, Chez soi) ou le bandeau est dessine en overlay hors du cache de
; page pour que le survol ne reconstruise plus la page entiere (issue #421).
Func RenderOutGameUi_DrawTopBar($hGraphics, $iOffsetY = 0)
    If $hGraphics = 0 Then
        Return
    EndIf

    If $iOffsetY <> 0 Then _GDIPlus_GraphicsTranslateTransform($hGraphics, 0, $iOffsetY)

    ; L'ordre d'affichage (Jouer/Chez soi/Classement/Forums) ne suit pas l'ordre
    ; des colonnes du sprite : on mappe chaque entree vers sa vraie colonne.
    Local $aSpriteCol[$OUT_UI_TOPBAR_ICON_COUNT] = [3, 0, 1, 2]
    Local $aLabels[$OUT_UI_TOPBAR_ICON_COUNT] = ["Jouer", "Chez soi", "Classement", "Forums"]
    Local $aColors[$OUT_UI_TOPBAR_ICON_COUNT] = [0xFF7DB23F, 0xFFE8862E, 0xFFDB7CB0, 0xFF4FA8DB]

    Local $iLogoW = Render_GetAssetWidth($ASSET_WWW_LOGO)
    Local $iLogoH = Render_GetAssetHeight($ASSET_WWW_LOGO)
    Local $iCellW = Int(Render_GetAssetWidth($ASSET_WWW_MENU) / 4)
    Local $iCellH = Int(Render_GetAssetHeight($ASSET_WWW_MENU) / 2)
    Local $iPigW = Render_GetAssetWidth($ASSET_WWW_COCHON)
    Local $iPigH = Render_GetAssetHeight($ASSET_WWW_COCHON)
    Local $iCoinW = Render_GetAssetWidth($ASSET_WWW_COIN)
    Local $iCoinH = Render_GetAssetHeight($ASSET_WWW_COIN)
    Local $sAmount = String(Int($g_tScene[$SCENE_PROF_BUDGET]))
    Local $iAmountW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sAmount, 12, True)

    ; Largeur totale du groupe : 6 elements (logo, 4 icones, cochon) separes par
    ; 5 espaces. Le montant + piece forment un bloc centre SOUS le cochon, ils
    ; n'entrent donc pas dans la largeur de la rangee.
    Local $iTotalW = $iLogoW + ($iCellW * $OUT_UI_TOPBAR_ICON_COUNT) + $iPigW + ($OUT_UI_TOPBAR_GAP * 5)

    ; Hauteur de la bande = element le plus haut, pour centrer verticalement.
    Local $iBandH = $iLogoH
    Local $iIconUnitH = $iCellH + 2 + $OUT_UI_TOPBAR_LABEL_H
    If $iIconUnitH > $iBandH Then $iBandH = $iIconUnitH
    If $iPigH > $iBandH Then $iBandH = $iPigH
    Local $iCenterY = Int($iBandH / 2)

    Local $iX = Int(($g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTotalW) / 2)

    ; Logo
    If $g_aAssets[$ASSET_WWW_LOGO] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_WWW_LOGO], $iX, $iCenterY - Int($iLogoH / 2), $iLogoW, $iLogoH)
    EndIf
    $iX += $iLogoW + $OUT_UI_TOPBAR_GAP

    ; 4 icones rondes (taille native), avec etat hover (ligne 2 du sprite) et
    ; label colore dessous. On memorise le hit-rect de chaque icone.
    Local $iIconTop = $iCenterY - Int($iCellH / 2)
    For $i = 0 To $OUT_UI_TOPBAR_ICON_COUNT - 1
        Local $iRow = ($g_iOutUiTopBarHoverIcon = $i) ? 1 : 0
        If $g_aAssets[$ASSET_WWW_MENU] <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_WWW_MENU], _
                    $aSpriteCol[$i] * $iCellW, $iRow * $iCellH, $iCellW, $iCellH, _
                    $iX, $iIconTop, $iCellW, $iCellH)
        EndIf
        Local $iLabelW = RenderOutGameUi_MeasureTextWidth($hGraphics, $aLabels[$i], 8, True)
        RenderOutGameUi_DrawText($hGraphics, $aLabels[$i], $iX + Int(($iCellW - $iLabelW) / 2), $iIconTop + $iCellH + 2, _
                8, $aColors[$i], True, $iLabelW + 6, $OUT_UI_TOPBAR_LABEL_H)

        ; Le hit-rect est stocke en coords ecran : le dessin est decale par la
        ; transform, on ajoute donc $iOffsetY au Y memorise pour rester aligne.
        $g_aOutUiTopBarIconRects[$i][0] = $iX
        $g_aOutUiTopBarIconRects[$i][1] = $iIconTop + $iOffsetY
        $g_aOutUiTopBarIconRects[$i][2] = $iCellW
        $g_aOutUiTopBarIconRects[$i][3] = $iCellH
        $iX += $iCellW + $OUT_UI_TOPBAR_GAP
    Next

    ; Indicateur de budget : image du cochon (taille native), avec le bloc
    ; "montant + piece" centre horizontalement juste en dessous, comme les
    ; labels sous les icones. Le coin.png est colle a droite du montant.
    Local $iPigX = $iX
    If $g_aAssets[$ASSET_WWW_COCHON] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$ASSET_WWW_COCHON], $iPigX, $iCenterY - Int($iPigH / 2), $iPigW, $iPigH)
    EndIf
    Local $iCoinGap = 3
    Local $iBudgetBlockW = $iAmountW + $iCoinGap + $iCoinW
    Local $iBudgetBlockX = $iPigX + Int(($iPigW - $iBudgetBlockW) / 2)
    Local $iBudgetBlockY = $iCenterY + Int($iPigH / 2) + 2
    RenderOutGameUi_DrawText($hGraphics, $sAmount, $iBudgetBlockX, $iBudgetBlockY, 12, $COLOR_BRAND_ORANGE, True, $iAmountW + 6, 18)
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_COIN, $iBudgetBlockX + $iAmountW + $iCoinGap, $iBudgetBlockY + Int((16 - $iCoinH) / 2), 1)

    If $iOffsetY <> 0 Then _GDIPlus_GraphicsTranslateTransform($hGraphics, 0, -$iOffsetY)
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
        RenderOutGameUi_DrawMissionOfferCard($hGraphics, $iOffer, $iCardX, $iCardY, $iW, $iCardH)

        $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_X] = $iX
        $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_Y] = $iCardY
        $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_W] = $iW
        $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_H] = $iCardH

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
        RenderOutGameUi_DrawText($hGraphics, "?", $iHelpBoxX + 2, $iHelpBoxY - 1, 8, 0xFFFFFFFF, True, $iHelpBoxSize, $iHelpBoxSize + 2)
        ; Icone "new" a droite de la pastille "?" : caractere inconnu (ligne non
        ; devoilee) dont le caractere n'a jamais ete rencontre en cours.
        If Not $bRevealed And Not Character_HasBeenEncountered($iCharacterId) Then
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
        ; Budget insuffisant : barre grisée, non cliquable.
        Local $iPsyBarColor = ($bPsyAffordable ? $COLOR_BRAND_TEAL_DARK : 0xFF8A9499)
        Local $iPsyLabelColor = ($bPsyAffordable ? 0xFFFFFFFF : 0xFFD8DDDE)
        Local $iPsyCountColor = ($bPsyAffordable ? $COLOR_BRAND_ORANGE : 0xFFD8DDDE)
        RenderOutGameUi_FillRect($hGraphics, $iStudentsX, $iStudentCountBarY, $iStudentsW, $OUT_UI_MISSION_OFFER_COUNT_BAR_H, $iPsyBarColor)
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

        ; Hit-rect de la barre : enregistrée même grisée pour absorber le clic
        ; (sinon il accepterait la mission via le hit-rect de la carte entière).
        If $iOfferIndex >= 0 And $iOfferIndex < UBound($g_aOutUiMissionPsyHitRects) Then
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_X] = $iStudentsX
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_Y] = $iStudentCountBarY
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_W] = $iStudentsW
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_H] = $OUT_UI_MISSION_OFFER_COUNT_BAR_H
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_COST] = $iPsyCost
            $g_aOutUiMissionPsyHitRects[$iOfferIndex][$OUT_UI_MISSION_PSY_HIT_ENABLED] = ($bPsyAffordable ? 1 : 0)
        EndIf
    EndIf

    Local $iObjectiveBoxY = $iContentY + 5
    Local $iObjectiveTextY = $iObjectiveBoxY + 13
    RenderOutGameUi_FillRect($hGraphics, $iObjectivesX, $iObjectiveBoxY, $iObjectivesW, 50, 0xFFE8E8E8)
    RenderOutGameUi_DrawRect($hGraphics, $iObjectivesX, $iObjectiveBoxY, $iObjectivesW, 50, $COLOR_BRAND_TEAL_MUTED)
    RenderOutGameUi_DrawText($hGraphics, $sObjective, $iObjectivesX + 10, $iObjectiveTextY, 10, $COLOR_BRAND_TEAL, False, $iObjectivesW - 20, 16)

    Local $iRewardLineX = $iObjectivesX + 10
    Local $iRewardTextY = $iObjectiveBoxY + 32
    Local $iRewardIconY = $iRewardTextY + 2
    Local $sXpReward = String(Int($g_aMissionOffers[$iOfferIndex][$MISSION_XP_REWARD]))
    Local $iXpRewardW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sXpReward, 9, True)
    RenderOutGameUi_DrawText($hGraphics, $sXpReward, $iRewardLineX, $iRewardTextY, 9, $COLOR_BRAND_ORANGE, True, $iXpRewardW + 4, 14)
    $iRewardLineX += $iXpRewardW + 3

    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_SMALL_XP, $iRewardLineX, $iRewardIconY, 1)
    $iRewardLineX += Render_GetAssetWidth($ASSET_WWW_ICON_SMALL_XP) + 5
    Local $mRemaining[]
    $mRemaining["count"] = Mission_GetTotalCoursesPlayedForOffer($iOfferIndex)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_RemainingCourses", $mRemaining), $iRewardLineX, $iRewardTextY, 8, $COLOR_BRAND_TEAL, False, ($iObjectivesX + $iObjectivesW) - $iRewardLineX - 8, 14)

    Local $iDifficultyAsset = $ASSET_WWW_ICON_DIFF_1 + $iDifficulty - 1
    Local $iDifficultyY = $iContentY + 2
    Render_DrawAssetScreenToGraphics($hGraphics, $iDifficultyAsset, $iActionX, $iDifficultyY, 1)
    RenderOutGameUi_AddMissionDifficultyHoverRect($iActionX, $iDifficultyY, _
            Render_GetAssetWidth($iDifficultyAsset), Render_GetAssetHeight($iDifficultyAsset))

    Local $iButtonY = $iContentY + 38
    RenderOutGameUi_FillRect($hGraphics, $iActionX, $iButtonY, $iActionW, 28, $COLOR_BRAND_TEAL_DARK)
    Local $sButton = "Choisir cette mission"
    Local $iButtonTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sButton, 9, False)
    RenderOutGameUi_DrawText($hGraphics, $sButton, $iActionX + Int(($iActionW - $iButtonTextW) / 2), $iButtonY + 8, 9, 0xFFFFFFFF, False, $iButtonTextW + 8, 13)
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

    ; Bouton « Dossiers du psy » : testé avant l'acceptation, car le hit-rect de la
    ; carte entière accepterait sinon la mission. Un clic dans la barre est toujours
    ; absorbé (même grisée) ; il ne déclenche le paiement que si elle est active.
    For $iOffer = 0 To UBound($g_aOutUiMissionPsyHitRects) - 1
        Local $iPsyH = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_H]
        If $iPsyH <= 0 Then ContinueLoop
        Local $iPsyX = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_X]
        Local $iPsyY = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_Y]
        Local $iPsyW = $g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_W]
        If $iMouseX >= $iPsyX And $iMouseX <= ($iPsyX + $iPsyW) And $iMouseY >= $iPsyY And $iMouseY <= ($iPsyY + $iPsyH) Then
            If Int($g_aOutUiMissionPsyHitRects[$iOffer][$OUT_UI_MISSION_PSY_HIT_ENABLED]) <> 0 Then
                RenderOutGameUi_BuyMissionOfferPsy($iOffer)
            EndIf
            Return True
        EndIf
    Next

    For $iOffer = 0 To UBound($g_aOutUiMissionOfferHitRects) - 1
        Local $iX = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_X]
        Local $iY = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_Y]
        Local $iW = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_W]
        Local $iH = $g_aOutUiMissionOfferHitRects[$iOffer][$OUT_UI_MISSION_OFFER_HIT_H]
        If $iH <= 0 Then ContinueLoop
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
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
    If Int($g_tScene[$SCENE_PROF_BUDGET]) < $iCost Then
        Return
    EndIf

    $g_tScene[$SCENE_PROF_BUDGET] = Int($g_tScene[$SCENE_PROF_BUDGET]) - $iCost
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
        $g_iOutUiMissionChoiceScrollY += $OUT_UI_MISSION_CHOICE_SCROLL_STEP * $iNotches
    Else
        $g_iOutUiMissionChoiceScrollY -= $OUT_UI_MISSION_CHOICE_SCROLL_STEP * $iNotches
    EndIf

    RenderOutGameUi_ClampMissionChoiceScroll()
    If $g_iOutUiMissionChoiceScrollY <> $iOldScrollY Then
        $g_aOutUiCaches[$OUT_UI_CACHE_MISSION_CHOICE][$OUT_UI_CACHE_KEY] = ""
    EndIf
    Return True
EndFunc

Func RenderOutGameUi_DrawFrame($hGraphics)
    Local $iFrameY = $OUT_UI_FRAME_Y + RenderOutGameUi_GetGameZoneOffsetY()
    If $g_aAssets[$ASSET_WWW_FRAME_2] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_FRAME_2, $OUT_UI_FRAME_X, $iFrameY, 1)
    Else
        RenderOutGameUi_FillRect($hGraphics, $OUT_UI_FRAME_X, $iFrameY, $OUT_UI_FRAME_W, $OUT_UI_FRAME_H, 0xFFFFD35B)
    EndIf
EndFunc

Func RenderOutGameUi_DrawBottomButtons($hGraphics)
    RenderOutGameUi_FillRect($hGraphics, 815, 398, 35, 24, 0xFFFFD35B)
    RenderOutGameUi_DrawText($hGraphics, L10n_Get("OutUi_Help"), 823, 405, 9, $COLOR_BRAND_TEAL, False, 28, 14)
EndFunc

; Boutons de volume Musique / Sons, ancres en bas a droite de la zone de jeu.
; Dessines en overlay APRES le blit de la game view (issue #323), donc chaque
; frame : l'icone reflete immediatement le volume courant, sans cache a invalider.
Func RenderOutGameUi_DrawVolumeButtons($hGraphics)
    If $hGraphics = 0 Or Mission_ShouldChooseOffer() Then
        Return
    EndIf

    Local $iGameRight = $OUT_UI_GAME_X + $GAME_VIEW_WIDTH
    Local $iGameBottom = $OUT_UI_GAME_Y + RenderOutGameUi_GetGameZoneOffsetY() + $GAME_VIEW_HEIGHT
    If $iGameBottom > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then
        $iGameBottom = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    EndIf

    Local $iMargin = 10
    Local $iBtnH = 22
    Local $iBtnGap = 8
    Local $iBtnY = $iGameBottom + 3 * $iMargin
    Local $iRightX = $iGameRight

    ; Ordre visuel gauche -> droite : Musique, Sons. On part de la droite (Sons
    ; colle au bord droit) et on chaine vers la gauche.
    $iRightX = RenderOutGameUi_DrawVolumeButton($hGraphics, L10n_Get("OutUi_VolumeSfx"), Sound_GetSfxVolume(), _
            $iRightX, $iBtnY, $iBtnH, $g_aOutUiVolumeSfxHit)
    $iRightX -= $iBtnGap
    RenderOutGameUi_DrawVolumeButton($hGraphics, L10n_Get("OutUi_VolumeMusic"), Sound_GetMusicVolume(), _
            $iRightX, $iBtnY, $iBtnH, $g_aOutUiVolumeMusicHit)
EndFunc

; Dessine un bouton de volume aligne sur son bord DROIT ($iRightX). Remplit le
; hit-rect (ByRef) et retourne le bord gauche du bouton (pour chainer a gauche).
Func RenderOutGameUi_DrawVolumeButton($hGraphics, $sLabel, $iVolume, $iRightX, $iY, $iH, ByRef $aHit)
    Local $iPadX = 8
    Local $iIconSize = 16
    Local $iTextIconGap = 5
    Local $iTextSize = 9

    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, False)
    Local $iBtnW = $iPadX + $iTextW + $iTextIconGap + $iIconSize + $iPadX
    Local $iX = $iRightX - $iBtnW

    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iBtnW, $iH, $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_DrawText($hGraphics, $sLabel, $iX + $iPadX, $iY + Int(($iH - 14) / 2), _
            $iTextSize, 0xFFFFFFFF, False, $iTextW + 6, 14)

    Local $iIconAsset = $ASSET_WWW_VOL_0 + Sound_GetVolumeIconIndex($iVolume)
    If $g_aAssets[$iIconAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iIconAsset], _
                $iX + $iPadX + $iTextW + $iTextIconGap, $iY + Int(($iH - $iIconSize) / 2), $iIconSize, $iIconSize)
    EndIf

    $aHit[0] = $iX
    $aHit[1] = $iY
    $aHit[2] = $iBtnW
    $aHit[3] = $iH
    Return $iX
EndFunc

; Clic sur un bouton de volume : cycle le palier (0 -> 50 -> 100 -> 0) du type
; concerne et joue un SFX de retour (audible au nouveau volume pour « Sons »).
; Retourne True si le clic est consomme.
Func RenderOutGameUi_HandleVolumeButtonsClick($iMouseX, $iMouseY)
    If RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiVolumeMusicHit) Then
        Sound_CycleMusicVolume()
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        Return True
    EndIf
    If RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiVolumeSfxHit) Then
        Sound_CycleSfxVolume()
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        Return True
    EndIf
    Return False
EndFunc

Func RenderOutGameUi_PointInVolumeRect($iX, $iY, ByRef $aRect)
    If $aRect[2] <= 0 Or $aRect[3] <= 0 Then
        Return False
    EndIf
    Return ($iX >= $aRect[0] And $iX < ($aRect[0] + $aRect[2]) And _
            $iY >= $aRect[1] And $iY < ($aRect[1] + $aRect[3]))
EndFunc

Func RenderOutGameUi_ScreenToGamePoint($iScreenX, $iScreenY, ByRef $iGameX, ByRef $iGameY)
    RenderOutGameUi_UpdateLayout()
    If Mission_ShouldChooseOffer() Then
        $iGameX = $iScreenX
        $iGameY = $iScreenY
        Return False
    EndIf

    Local $iX = $g_tEngine[$ENGINE_GAME_VIEW_X]
    Local $iY = $g_tEngine[$ENGINE_GAME_VIEW_Y]
    Local $iW = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH]
    Local $iH = $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT]

    If $iScreenX < $iX Or $iScreenX >= ($iX + $iW) Or $iScreenY < $iY Or $iScreenY >= ($iY + $iH) Then
        $iGameX = $iScreenX
        $iGameY = $iScreenY
        Return False
    EndIf

    $iGameX = $iScreenX - $iX
    $iGameY = $iScreenY - $iY
    Return True
EndFunc

Func RenderOutGameUi_HandleLeftClick($iMouseX, $iMouseY)
    If Mission_ShouldChooseOffer() Then
        Return RenderOutGameUi_HandleMissionChoiceClick($iMouseX, $iMouseY)
    EndIf

    If RenderOutGameUi_HandleTimelineNavClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If $iMouseX >= $g_iOutUiSendStudentX And $iMouseX <= ($g_iOutUiSendStudentX + $g_iOutUiSendStudentW) And _
            $iMouseY >= $g_iOutUiSendStudentY And $iMouseY <= ($g_iOutUiSendStudentY + $g_iOutUiSendStudentH) Then
        Return True
    EndIf

    Return True
EndFunc

; Mode debug F1 : un clic sur la ligne d'un eleve dans le panneau de gauche
; (liste de classe) ajuste sa note de +/- $iDelta (issue #343).
Func RenderOutGameUi_HandleClassListGradeDebugClick($iMouseX, $iMouseY, $iDelta)
    If Not Skills_IsDebugRandomHandEnabled() Then
        Return False
    EndIf

    Local $iStudent = RenderOutGameUi_GetHoveredClassListStudent($iMouseX, $iMouseY)
    If $iStudent < 0 Then
        Return False
    EndIf

    Return Student_ApplyDebugGradeDelta($iStudent, $iDelta)
EndFunc

Func RenderOutGameUi_HandleTimelineNavClick($iMouseX, $iMouseY)
    Local $iY = $OUT_UI_TIMELINE_Y
    If $iMouseY < $iY Or $iMouseY >= ($iY + $OUT_UI_TIMELINE_H) Then
        Return False
    EndIf

    Local $iLeftNavX = $OUT_UI_TIMELINE_X
    Local $iRightNavX = $OUT_UI_FRAME_X + $OUT_UI_FRAME_W - $OUT_UI_TIMELINE_NAV_W
    Local $iScrollStep = RenderOutGameUi_GetTimelineCellWidth(0) + RenderOutGameUi_GetTimelineCellWidth(1)
    Local $iCurrent = RenderOutGameUi_GetTimelineScrollPx()
    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()

    If $iMouseX >= $iLeftNavX And $iMouseX < ($iLeftNavX + $OUT_UI_TIMELINE_NAV_W) Then
        If $iCurrent > 0 Then
            Local $iNew = $iCurrent - $iScrollStep
            If $iNew < 0 Then $iNew = 0
            $g_iOutUiTimelineScrollPx = $iNew
            Render_InvalidateAllCaches()
        EndIf
        Return True
    EndIf

    If $iMouseX >= $iRightNavX And $iMouseX < ($iRightNavX + $OUT_UI_TIMELINE_NAV_W) Then
        If $iCurrent < $iMaxScroll Then
            Local $iNew = $iCurrent + $iScrollStep
            If $iNew > $iMaxScroll Then $iNew = $iMaxScroll
            $g_iOutUiTimelineScrollPx = $iNew
            Render_InvalidateAllCaches()
        EndIf
        Return True
    EndIf

    Return False
EndFunc

Func RenderOutGameUi_UpdateHover($iMouseX, $iMouseY)
    If Mission_ShouldChooseOffer() Then
        $g_iOutUiHoveredStudent = -1
        $g_iOutUiHoveredXp = 0
        $g_iOutUiHoveredGrade = 0
        $g_iOutUiHoveredSeasonBreak = 0
        $g_iOutUiHoveredBonus = -1
        $g_iOutUiHoveredMissionCharacter = RenderOutGameUi_GetHoveredMissionCharacter($iMouseX, $iMouseY)
        $g_iOutUiHoveredMissionDifficulty = RenderOutGameUi_GetHoveredMissionDifficulty($iMouseX, $iMouseY)
        $g_iOutUiHoveredMissionPsy = RenderOutGameUi_GetHoveredMissionPsy($iMouseX, $iMouseY)
        Return
    EndIf

    $g_iOutUiHoveredMissionCharacter = -1
    $g_iOutUiHoveredMissionDifficulty = -1
    $g_iOutUiHoveredMissionPsy = -1
    If Not Scene_IsSchool() Then
        $g_iOutUiHoveredStudent = -1
        $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredSeasonBreak = RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredBonus = Mission_HasActive() ? RenderOutGameUi_GetHoveredBonus($iMouseX, $iMouseY) : -1
        Return
    EndIf

    $g_iOutUiHoveredStudent = RenderOutGameUi_GetHoveredClassListStudent($iMouseX, $iMouseY)
    $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
    $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
    $g_iOutUiHoveredSeasonBreak = RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY)
    $g_iOutUiHoveredBonus = Mission_HasActive() ? RenderOutGameUi_GetHoveredBonus($iMouseX, $iMouseY) : -1
EndFunc

Func RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
    If $g_iOutUiXpRectW <= 0 Or $g_iOutUiXpRectH <= 0 Then
        Return 0
    EndIf

    Return ($iMouseX >= $g_iOutUiXpRectX And $iMouseX <= ($g_iOutUiXpRectX + $g_iOutUiXpRectW) And _
            $iMouseY >= $g_iOutUiXpRectY And $iMouseY <= ($g_iOutUiXpRectY + $g_iOutUiXpRectH))
EndFunc

Func RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
    If $g_iOutUiGradeRectW <= 0 Or $g_iOutUiGradeRectH <= 0 Then
        Return 0
    EndIf

    Return ($iMouseX >= $g_iOutUiGradeRectX And $iMouseX <= ($g_iOutUiGradeRectX + $g_iOutUiGradeRectW) And _
            $iMouseY >= $g_iOutUiGradeRectY And $iMouseY <= ($g_iOutUiGradeRectY + $g_iOutUiGradeRectH))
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
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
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
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
            Return $i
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
        If $iMouseX >= $iX And $iMouseX <= ($iX + $iW) And $iMouseY >= $iY And $iMouseY <= ($iY + $iH) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

Func RenderOutGameUi_DrawMissionChoicePopup($hGraphics)
    If $g_iOutUiHoveredMissionCharacter >= 0 And $g_iOutUiHoveredMissionCharacter < UBound($g_aOutUiMissionCharacterHoverRects) Then
        Local $iCharacterId = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][2])
        Local $iCharAnchorX2 = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][7])
        Local $iCharAnchorY2 = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][8])
        ; Caractère masqué (sentinelle -1) : popup sobre sans révéler l'information.
        If $iCharacterId < 0 Then
            Render_DrawTitleBodyPopupToGraphics($hGraphics, $iCharAnchorX2, $iCharAnchorY2, "", L10n_Get("OutUi_UnknownCharacter"))
            Return
        EndIf
        Local $iSkillId = Data_GetCharacterSpecialActionId($iCharacterId)
        Local $iSkillAsset = Skills_GetSkillAssetById($iSkillId)
        Local $sCharacterName = Data_GetCharacterNameById($iCharacterId)
        Local $sSkillName = Data_GetCharacterSpecialActionNameById($iCharacterId)
        Local $sSkillDesc = Data_GetCharacterSpecialActionDescById($iCharacterId)
        Local $iCharAnchorX = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][7])
        Local $iCharAnchorY = Int($g_aOutUiMissionCharacterHoverRects[$g_iOutUiHoveredMissionCharacter][8])

        Render_DrawHelperPopupToGraphics($hGraphics, $iCharAnchorX, $iCharAnchorY, L10n_Get("OutUi_Character"), $sCharacterName, $iSkillAsset, $sSkillName, $sSkillDesc)
        Return
    EndIf

    If $g_iOutUiHoveredMissionDifficulty >= 0 And $g_iOutUiHoveredMissionDifficulty < UBound($g_aOutUiMissionDifficultyHoverRects) Then
        Local $iDiffAnchorX = Int($g_aOutUiMissionDifficultyHoverRects[$g_iOutUiHoveredMissionDifficulty][4])
        Local $iDiffAnchorY = Int($g_aOutUiMissionDifficultyHoverRects[$g_iOutUiHoveredMissionDifficulty][5])
        Render_DrawTitleBodyPopupToGraphics($hGraphics, $iDiffAnchorX, $iDiffAnchorY, _
                L10n_Get("OutUi_DifficultyPopupTitle"), _
                L10n_Get("OutUi_DifficultyPopupBody"))
        Return
    EndIf

    If $g_iOutUiHoveredMissionPsy >= 0 And $g_iOutUiHoveredMissionPsy < UBound($g_aOutUiMissionPsyHitRects) Then
        Local $iPsyX = Int($g_aOutUiMissionPsyHitRects[$g_iOutUiHoveredMissionPsy][$OUT_UI_MISSION_PSY_HIT_X])
        Local $iPsyW = Int($g_aOutUiMissionPsyHitRects[$g_iOutUiHoveredMissionPsy][$OUT_UI_MISSION_PSY_HIT_W])
        Local $iPsyAnchorX = $iPsyX + Int($iPsyW / 2)
        Local $iPsyAnchorY = Int($g_aOutUiMissionPsyHitRects[$g_iOutUiHoveredMissionPsy][$OUT_UI_MISSION_PSY_HIT_Y])
        Render_DrawTitleBodyPopupToGraphics($hGraphics, $iPsyAnchorX, $iPsyAnchorY, _
                "", _
                L10n_Get("OutUi_RevealPopup"))
    EndIf
EndFunc

; Popup minimaliste : un titre en accent (optionnel) + un corps de texte qui
; s'enroule, sans icone ni ligne d'en-tete. Reutilise la chrome partagee des
; autres popups. Un titre vide masque la ligne de titre (corps seul).
Func Render_DrawTitleBodyPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sTitle, $sBody)
    Local $iPadding = 8
    Local $iTitleH = 16
    Local $iTitleBodyGap = 4
    Local $iBodyTextSize = $FONT_SMALL
    Local $bHasTitle = ($sTitle <> "")
    ; Largeur adaptee au contenu : on part de la largeur naturelle (mono-ligne) du
    ; corps, plafonnee a $iMaxTextWidth pour que les textes longs s'enroulent. Un
    ; titre plus large que ce plafond peut elargir la popup (il reste mono-ligne).
    Local $iMaxTextWidth = 184
    Local $iTextWidth = $iMaxTextWidth
    Local $aBodyMeasure = Render_MeasureSmallText($hGraphics, $sBody, $iBodyTextSize)
    If IsArray($aBodyMeasure) Then
        Local $iBodyNaturalW = Int($aBodyMeasure[0]) - (2 * $SMALL_TEXT_PADDING_X) + 4
        If $iBodyNaturalW < $iTextWidth Then $iTextWidth = $iBodyNaturalW
    EndIf
    If $bHasTitle Then
        Local $iTitleNaturalW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sTitle, 10, True) + 4
        If $iTitleNaturalW > $iTextWidth Then $iTextWidth = $iTitleNaturalW
    EndIf
    If $iTextWidth < 24 Then $iTextWidth = 24
    Local $iPopupWidth = $iTextWidth + ($iPadding * 2)
    Local $iBodyHeight = Render_DrawHelperPopupMeasureTextHeight($hGraphics, $sBody, $iBodyTextSize, $iTextWidth)
    If $iBodyHeight < 16 Then $iBodyHeight = 16

    Local $iTitleBlockH = ($bHasTitle ? $iTitleH + $iTitleBodyGap : 0)
    Local $iPopupHeight = $iPadding + $iTitleBlockH + $iBodyHeight + $iPadding

    Local $iPopupX = 0, $iPopupY = 0, $bDrawBelow = False, $iPointerX = 0
    Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $COLOR_POPUP_BG, $iPopupX, $iPopupY, $bDrawBelow, $iPointerX)

    Local $iContentX = $iPopupX + $iPadding
    Local $iContentY = $iPopupY + $iPadding
    If $bHasTitle Then
        RenderOutGameUi_DrawText($hGraphics, $sTitle, $iContentX, $iContentY, 10, 0xFFF0B326, True, $iTextWidth, $iTitleH)
    EndIf
    SkillsUi_DrawTokenizedSmallText($hGraphics, $sBody, $iContentX, $iContentY + $iTitleBlockH, $iBodyTextSize, 0xFFF1F1F1, $iTextWidth)
EndFunc

Func RenderOutGameUi_DrawXpPopup($hGraphics)
    If Not $g_iOutUiHoveredXp Then
        Return
    EndIf

    ; Au plafond de grade, la jauge est pleine et fige : la popup l'explique au
    ; lieu d'afficher une valeur d'XP (issue #389).
    If Progression_IsTeacherAtGradeCap() Then
        Local $iCapAnchorX = $g_iOutUiXpRectX + Int($g_iOutUiXpRectW / 2)
        Local $iCapAnchorY = $g_iOutUiXpRectY
        Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iCapAnchorX, $iCapAnchorY, _
                L10n_Get("OutUi_MaxLevelYearPopup"))
        Return
    EndIf

    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    Local $sXpValue = ""
    If $iRequired > 0 Then
        ; Barre pleine en attente du choix de skill (issue #379) : on n'affiche
        ; jamais plus que le requis, pour lire "100/100" et non "250/100".
        Local $iXpShown = Int($g_tScene[$SCENE_PROF_XP])
        If $iXpShown > $iRequired Then
            $iXpShown = $iRequired
        EndIf
        $sXpValue = String($iXpShown) & "/" & String(Int($iRequired))
    Else
        $sXpValue = String(Int($g_tScene[$SCENE_PROF_XP])) & "/MAX"
    EndIf

    Local $iAnchorX = $g_iOutUiXpRectX + Int($g_iOutUiXpRectW / 2)
    Local $iAnchorY = $g_iOutUiXpRectY
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, "[0xFFFFFF]" & L10n_Get("OutUi_YourExperience") & @LF & "[0xFFC400]" & $sXpValue)
EndFunc

; Nom du grade associe au nombre d'annees scolaires realisees (issue #419).
Func RenderOutGameUi_GetGradeName($iGrade)
    Switch $iGrade
        Case 1
            Return L10n_Get("GradeName_1")
        Case 2
            Return L10n_Get("GradeName_2")
        Case 3
            Return L10n_Get("GradeName_3")
        Case 4
            Return L10n_Get("GradeName_4")
        Case 5
            Return L10n_Get("GradeName_5")
        Case 6
            Return L10n_Get("GradeName_6")
        Case 7
            Return L10n_Get("GradeName_7")
        Case 8
            Return L10n_Get("GradeName_8")
        Case Else
            Return L10n_Get("GradeName_Default")
    EndSwitch
EndFunc

Func RenderOutGameUi_DrawGradePopup($hGraphics)
    If Not $g_iOutUiHoveredGrade Then
        Return
    EndIf

    Local $iGrade = RenderOutGameUi_GetTopStatusGrade()
    Local $iAnchorX = $g_iOutUiGradeRectX + Int($g_iOutUiGradeRectW / 2)
    Local $iAnchorY = $g_iOutUiGradeRectY
    Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, _
            "[0xFFFFFF]" & L10n_Get("OutUi_GradeWord") & " " & $iGrade & " : [0xFFC400]" & RenderOutGameUi_GetGradeName($iGrade) & @LF & "[0xFFFFFF]" & L10n_Get("OutUi_GradePopupDesc"))
EndFunc

Func Render_DrawHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sHeaderLabel, $sHeaderValue, $iIconAsset, $sAccentTitle, $sBodyText)
    Local $iPopupWidth = 278
    Local $iPadding = 7
    Local $iIconBoxSize = 38
    Local $iHeaderH = 18
    Local $iAccentH = 18
    Local $iIconDrawTop = 5
    Local $iBodyDrawTop = 19
    Local $iBodyTextWidth = $iPopupWidth - ($iPadding * 3) - $iIconBoxSize
    If $iBodyTextWidth < 24 Then $iBodyTextWidth = 24
    Local $iBodyTextSize = $FONT_SMALL
    Local $iBodyHeight = Render_DrawHelperPopupMeasureTextHeight($hGraphics, $sBodyText, $iBodyTextSize, $iBodyTextWidth)
    If $iBodyHeight < 18 Then $iBodyHeight = 18

    Local $iContentBottom = $iBodyDrawTop + $iBodyHeight
    If $iContentBottom < ($iIconDrawTop + $iIconBoxSize) Then
        $iContentBottom = $iIconDrawTop + $iIconBoxSize
    EndIf
    Local $iPopupHeight = $iPadding + $iHeaderH + ($iContentBottom + 2) + $iPadding

    Local $iPopupX = 0, $iPopupY = 0, $bDrawBelow = False, $iPointerX = 0
    Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $COLOR_POPUP_BG, $iPopupX, $iPopupY, $bDrawBelow, $iPointerX)

    Local $iContentX = $iPopupX + $iPadding
    Local $iContentY = $iPopupY + $iPadding
    RenderOutGameUi_DrawText($hGraphics, $sHeaderLabel & " : ", $iContentX, $iContentY, 10, 0xFFFFFFFF, True, 110, $iHeaderH)
    RenderOutGameUi_DrawText($hGraphics, $sHeaderValue, $iContentX + RenderOutGameUi_MeasureTextWidth($hGraphics, $sHeaderLabel & " : ", 10, True), $iContentY, 10, 0xFFFFFFFF, False, $iPopupWidth - ($iPadding * 2) - 110, $iHeaderH)

    $iContentY += $iHeaderH
    If $iIconAsset >= 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $iIconAsset, $iContentX + $iIconDrawTop, $iContentY + $iIconDrawTop, 1)
    EndIf

    RenderOutGameUi_DrawText($hGraphics, $sAccentTitle, $iContentX + $iIconBoxSize + $iPadding, $iContentY + 2, 10, 0xFFF0B326, True, $iBodyTextWidth, $iAccentH)
    SkillsUi_DrawTokenizedSmallText($hGraphics, $sBodyText, $iContentX + $iIconBoxSize + $iPadding, $iContentY + $iBodyDrawTop, $iBodyTextSize, 0xFFF1F1F1, $iBodyTextWidth)
EndFunc

Func getPoints($aPoints, $offset)
	Local $points[UBound($aPoints, 1)][UBound($aPoints, 2)]
	$points[0][0] = $aPoints[0][0]
	$points[1][0] = $aPoints[1][0] - $offset
	$points[1][1] = $aPoints[1][1] - $offset
	$points[2][0] = $aPoints[2][0] + $offset
	$points[2][1] = $aPoints[2][1] - $offset
	$points[3][0] = $aPoints[3][0] + $offset
	$points[3][1] = $aPoints[3][1] + $offset
	$points[4][0] = $aPoints[4][0]
	$points[4][1] = $aPoints[4][1] + $offset
	$points[5][0] = $aPoints[5][0]
	$points[5][1] = $aPoints[5][1] + $offset
	$points[6][0] = $aPoints[6][0]
	$points[6][1] = $aPoints[6][1] + $offset
	$points[7][0] = $aPoints[7][0] - $offset
	$points[7][1] = $aPoints[7][1] + $offset
	Return $points
EndFunc
; Dessine la chrome partagée des popups (fond + pointer + bordure avec notch).
; Renvoie la position résolue (above ou below) et l'X du pointer pour le placement du contenu.
Func Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $iBgColor, ByRef $iOutPopupX, ByRef $iOutPopupY, ByRef $bOutDrawBelow, ByRef $iOutPointerX, $iBorderColor = $COLOR_POPUP_BORDER, $bBorderOnEdge = False, $iBelowExtraOffsetY = 0)
    Local $iPointerH = 7
    Local $iPointerW = $iPointerH * 2
    Local $iPopupMargin = 6
    ; Decalage vertical de la popup quand elle part en dessous de l'ancrage.
    ; $iBelowExtraOffsetY (>0 pour les popups d'eleve) descend la popup pour
    ; que l'eleve reste visible au-dessus au lieu d'etre recouvert.
    Local $iBelowOffsetY = 12 + $iBelowExtraOffsetY

    $iAnchorX = Int($iAnchorX) + 0.5
    $iAnchorY = Int($iAnchorY) + 0.5

    $iPopupWidth += Mod($iPopupWidth, 2)

    Local $iPopupX = $iAnchorX - $iPopupWidth / 2
    Local $iPopupY = 0
    Local $bDrawBelow = False

    ; Choix above / below selon l'espace dispo autour de l'ancrage.
    Local $iAvailableAbove = $iAnchorY - $iPointerH - $iPopupMargin
    Local $iAvailableBelow = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - ($iAnchorY + $iBelowOffsetY) - $iPopupMargin
    If $iAvailableAbove < 0 Then $iAvailableAbove = 0
    If $iAvailableBelow < 0 Then $iAvailableBelow = 0

    If $iPopupHeight <= $iAvailableAbove Then
        $iPopupY = $iAnchorY - $iPopupHeight - $iPointerH
    ElseIf $iPopupHeight <= $iAvailableBelow Then
        $iPopupY = $iAnchorY + $iBelowOffsetY
        $bDrawBelow = True
    ElseIf $iAvailableBelow > $iAvailableAbove Then
        $iPopupY = $iAnchorY + $iBelowOffsetY
        $bDrawBelow = True
    Else
        $iPopupY = $iAnchorY - $iPopupHeight - $iPointerH
    EndIf

    ; Clamping pour rester dans l'ecran.
    If $iPopupX < $iPopupMargin Then $iPopupX = $iPopupMargin
    If $iPopupX + $iPopupWidth > $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iPopupMargin Then
        $iPopupX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iPopupWidth - $iPopupMargin
    EndIf
    If $iPopupY < $iPopupMargin Then $iPopupY = $iPopupMargin
    Local $iPopupMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $iPopupHeight - $iPopupMargin
    If $iPopupMaxY < $iPopupMargin Then $iPopupMaxY = $iPopupMargin
    If $iPopupY > $iPopupMaxY Then $iPopupY = $iPopupMaxY

    Local $iPointerX = $iAnchorX
    If $iPointerX < $iPopupX + 10 Then $iPointerX = $iPopupX + 10
    If $iPointerX > $iPopupX + $iPopupWidth - 10 Then $iPointerX = $iPopupX + $iPopupWidth - 10

    Local $hBrushBg = Render_CreateSolidBrush($iBgColor)
    Local $hPenBg = _GDIPlus_PenCreate($iBgColor, 1)

    Local $aPoints[8][2]
    Local $hPath = _GDIPlus_PathCreate()
    If $hPath <> 0 Then
        Local $iPointerHalf = $iPointerW / 2
        Local $iLeft = $iPopupX
        Local $iRight = $iPopupX + $iPopupWidth
        Local $iTop = $iPopupY
        Local $iBottom = $iPopupY + $iPopupHeight
        Local $iPointerLeft = $iPointerX - $iPointerHalf
        Local $iPointerRight = $iPointerX + $iPointerHalf
        If $bDrawBelow Then
            ; Rectangle popup + triangle pointer en haut.
            Local $aTmp[8][2] = [ _
                    [7, 0], _
                    [$iLeft, $iTop], _
                    [$iPointerLeft, $iTop], _
                    [$iPointerX, $iTop - $iPointerH], _
                    [$iPointerRight, $iTop], _
                    [$iRight, $iTop], _
                    [$iRight, $iBottom], _
                    [$iLeft, $iBottom] _
            ]
            $aPoints = $aTmp
        Else
            ; Rectangle popup + triangle pointer en bas.
            Local $aTmp[8][2] = [ _
                    [7, 0], _
                    [$iLeft, $iTop], _
                    [$iRight, $iTop], _
                    [$iRight, $iBottom], _
                    [$iPointerRight, $iBottom], _
                    [$iPointerX, $iBottom + $iPointerH], _
                    [$iPointerLeft, $iBottom], _
                    [$iLeft, $iBottom] _
            ]
            $aPoints = $aTmp
        EndIf
        _GDIPlus_PathAddPolygon($hPath, $aPoints)
        _GDIPlus_PenSetAlignment($hPenBg, 1)
        _GDIPlus_GraphicsFillPath($hGraphics, $hPath, $hBrushBg)
        _GDIPlus_GraphicsDrawPath($hGraphics, $hPath, $hPenBg)

    EndIf
    _GDIPlus_BrushDispose($hBrushBg)
    _GDIPlus_PenDispose($hPenBg)

    Local $hBorderPen = _GDIPlus_PenCreate($iBorderColor, 1)
    If $hBorderPen <> 0 Then
        ; Pen aligne a l'interieur du path : evite l'asymetrie de la regle
        ; "exclusive endpoint" qui fait disparaitre un pixel sur les segments
        ; allant vers la gauche ou vers le haut.
        _GDIPlus_PenSetAlignment($hBorderPen, 1)
        Local $hBorderPath = _GDIPlus_PathCreate()
        If $hBorderPath <> 0 Then
            Local $aTmp = Render_CalculatePopupOutline($aPoints, $bDrawBelow)
            _GDIPlus_PathAddPolygon($hBorderPath, $aTmp)
            If $bBorderOnEdge Then
                _GDIPlus_GraphicsDrawPath($hGraphics, $hPath, $hBorderPen)
            Else
                _GDIPlus_GraphicsDrawPath($hGraphics, $hBorderPath, $hBorderPen)
            EndIf
            _GDIPlus_PathDispose($hBorderPath)
        EndIf
        _GDIPlus_PenDispose($hBorderPen)
    EndIf

    If $hPath <> 0 Then
        _GDIPlus_PathDispose($hPath)
    EndIf

    $iOutPopupX = $iPopupX
    $iOutPopupY = $iPopupY
    $bOutDrawBelow = $bDrawBelow
    $iOutPointerX = $iPointerX
EndFunc

Func Render_CalculatePopupOutline($aPoints, $bDrawBelow, $offset = 0)
    If $bDrawBelow Then
        Local $aTmp[8][2] = [ _
                [7, 0], _
                [$aPoints[1][0]-$offset, $aPoints[1][1]-$offset], _
                [$aPoints[2][0], $aPoints[2][1]-$offset], _
                [$aPoints[3][0], $aPoints[3][1]-$offset], _
                [$aPoints[4][0], $aPoints[4][1]-$offset], _
                [$aPoints[5][0]+$offset, $aPoints[5][1]-$offset], _
                [$aPoints[6][0]+$offset, $aPoints[6][1]+$offset], _
                [$aPoints[7][0]-$offset, $aPoints[7][1]+$offset] _
        ]
        Return $aTmp
    Else
        Local $aTmp[8][2] = [ _
                [7, 0], _
                [$aPoints[1][0]-$offset, $aPoints[1][1]-$offset], _
                [$aPoints[2][0]+$offset, $aPoints[2][1]-$offset], _
                [$aPoints[3][0]+$offset, $aPoints[3][1]+$offset], _
                [$aPoints[4][0], $aPoints[4][1]+$offset], _
                [$aPoints[5][0], $aPoints[5][1]+$offset], _
                [$aPoints[6][0], $aPoints[6][1]+$offset], _
                [$aPoints[7][0]-$offset, $aPoints[7][1]+$offset] _
        ]
        Return $aTmp
    EndIf
EndFunc

; Parse un contenu au format markup couleur en segments [ligne, couleur, texte].
; - "[0xRRGGBB]" fixe la couleur (RGB 6 chiffres) du texte qui suit, jusqu'a la
;   balise suivante (la couleur reste active d'une ligne a l'autre).
; - Le texte avant toute balise prend la couleur par defaut $iDefaultColor.
; - Les sauts de ligne (@CRLF/@CR/@LF) decoupent les lignes (index 0-based).
; Renvoie un tableau [n][3] : [0]=index de ligne, [1]=couleur ARGB, [2]=texte.
Func Render_ParseColorMarkup($sContent, $iDefaultColor)
    Local $sNorm = StringReplace(StringReplace(String($sContent), @CRLF, @LF), @CR, @LF)
    Local $aLines = StringSplit($sNorm, @LF, 1)
    Local $aSegs[1][3]
    Local $iCount = 0
    Local $iCurColor = $iDefaultColor
    For $iLine = 1 To $aLines[0]
        Local $aParts = StringRegExp($aLines[$iLine], "(\[0x[0-9A-Fa-f]{6}\]|[^\[]+|\[)", 3)
        Local $bAdded = False
        If IsArray($aParts) Then
            For $i = 0 To UBound($aParts) - 1
                Local $sPart = $aParts[$i]
                If StringRegExp($sPart, "^\[0x[0-9A-Fa-f]{6}\]$") Then
                    $iCurColor = Int("0xFF" & StringMid($sPart, 4, 6))
                    ContinueLoop
                EndIf
                ReDim $aSegs[$iCount + 1][3]
                $aSegs[$iCount][0] = $iLine - 1
                $aSegs[$iCount][1] = $iCurColor
                $aSegs[$iCount][2] = $sPart
                $iCount += 1
                $bAdded = True
            Next
        EndIf
        ; Ligne vide : on garde un segment vide pour qu'elle occupe sa hauteur.
        If Not $bAdded Then
            ReDim $aSegs[$iCount + 1][3]
            $aSegs[$iCount][0] = $iLine - 1
            $aSegs[$iCount][1] = $iCurColor
            $aSegs[$iCount][2] = ""
            $iCount += 1
        EndIf
    Next
    Return $aSegs
EndFunc

; Largeur visuelle d'un segment selon le chemin de police de la popup style XP.
Func Render_MeasureSimplePopupSegmentWidth($hGraphics, $sText, $bUseSmallFont)
    If $sText = "" Then Return 0
    ; Token icone ({life}, {life2}, {boredom}) : largeur de l'icone, pas du texte.
    Local $iTokIconW = Render_GetInlineTokenIconWidth($sText)
    If $iTokIconW > 0 Then Return $iTokIconW
    If $bUseSmallFont Then
        Return SkillsUi_MeasureSmallTextWidth($hGraphics, $sText, $FONT_SMALL)
    EndIf
    Return RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, 8, True)
EndFunc

; Re-decoupe des segments de markup couleur pour isoler chaque token icone
; ({life}, {life2}, {boredom}) dans son propre segment (ligne + couleur d'origine
; conservees). Le texte normal reste groupe. Sans token, chaque segment d'entree
; ressort inchange. Permet ensuite de mesurer / dessiner les tokens comme icones.
Func Render_SplitSegmentsOnInlineTokens($aSegs)
    Local $iCount = UBound($aSegs)
    If $iCount < 1 Then
        Return $aSegs
    EndIf

    Local $aOut[1][3]
    Local $iOut = 0
    For $i = 0 To $iCount - 1
        Local $iLine = $aSegs[$i][0]
        Local $iColor = $aSegs[$i][1]
        Local $sText = $aSegs[$i][2]

        Local $aParts = 0
        If $sText <> "" Then
            $aParts = StringRegExp($sText, "(\{life2\}|\{life\}|\{boredom\}|[^{}]+)", 3)
        EndIf
        ; Segment vide ou non decoupable : on le conserve tel quel.
        If Not IsArray($aParts) Then
            ReDim $aOut[$iOut + 1][3]
            $aOut[$iOut][0] = $iLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = $sText
            $iOut += 1
            ContinueLoop
        EndIf
        For $p = 0 To UBound($aParts) - 1
            ReDim $aOut[$iOut + 1][3]
            $aOut[$iOut][0] = $iLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = $aParts[$p]
            $iOut += 1
        Next
    Next
    Return $aOut
EndFunc

; Re-enroule des segments de markup couleur (issus de Render_ParseColorMarkup)
; pour qu'aucune ligne ne depasse $iMaxWidth. On coupe aux frontieres de mots ;
; un mot plus large que $iMaxWidth reste seul sur sa ligne (debordement tolere).
; La couleur de chaque segment est preservee, et les sauts de ligne explicites
; (lignes source distinctes) forcent toujours un retour a la ligne.
Func Render_WrapColorMarkupSegments($hGraphics, $aSegs, $iMaxWidth, $bUseSmallFont)
    Local $iCount = UBound($aSegs)
    If $iCount < 1 Then
        Return $aSegs
    EndIf

    Local $aOut[1][3]
    Local $iOut = 0
    Local $iNewLine = 0
    Local $iPrevSrcLine = -1
    Local $iCursorX = 0

    For $i = 0 To $iCount - 1
        Local $iSrcLine = Int($aSegs[$i][0])
        Local $iColor = $aSegs[$i][1]
        Local $sText = $aSegs[$i][2]

        ; Saut de ligne explicite (nouvelle ligne source) : on passe a une nouvelle
        ; ligne de sortie et on remet le curseur au bord gauche.
        If $iSrcLine <> $iPrevSrcLine Then
            If $iPrevSrcLine <> -1 Then
                $iNewLine += 1
                $iCursorX = 0
            EndIf
            $iPrevSrcLine = $iSrcLine
        EndIf

        ; Segment vide : on le conserve pour preserver la hauteur d'une ligne vide.
        If $sText = "" Then
            ReDim $aOut[$iOut + 1][3]
            $aOut[$iOut][0] = $iNewLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = ""
            $iOut += 1
            ContinueLoop
        EndIf

        ; Tokens = suites d'espaces ou de non-espaces, pour couper aux espaces.
        Local $aTokens = StringRegExp($sText, "(\s+|\S+)", 3)
        If Not IsArray($aTokens) Then
            ContinueLoop
        EndIf

        For $t = 0 To UBound($aTokens) - 1
            Local $sTok = $aTokens[$t]
            Local $bIsSpace = StringRegExp($sTok, "^\s+$")
            Local $iTokW = Render_MeasureSimplePopupSegmentWidth($hGraphics, $sTok, $bUseSmallFont)

            ; Mot qui ne tient plus sur la ligne courante (non vide) : on enroule.
            If Not $bIsSpace And $iCursorX > 0 And ($iCursorX + $iTokW) > $iMaxWidth Then
                $iNewLine += 1
                $iCursorX = 0
            EndIf
            ; Espace en debut de ligne : on l'ignore (pas d'indentation parasite).
            If $bIsSpace And $iCursorX = 0 Then
                ContinueLoop
            EndIf

            ReDim $aOut[$iOut + 1][3]
            $aOut[$iOut][0] = $iNewLine
            $aOut[$iOut][1] = $iColor
            $aOut[$iOut][2] = $sTok
            $iOut += 1
            $iCursorX += $iTokW
        Next
    Next

    Return $aOut
EndFunc

Func Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sContent, $iBgColor = $COLOR_POPUP_BG, $bUseSmallFont = False, $iBorderColor = $COLOR_POPUP_BORDER, $bBorderOnEdge = False, $iTextColor = 0xFFFFFFFF, $iPadding = 8, $iBelowExtraOffsetY = 0, $iMaxWidth = 220)
    ; Le contenu arrive en markup couleur ([0xRRGGBB] + sauts de ligne). On le
    ; decoupe en segments puis on mesure / dessine ligne par ligne. Toutes les
    ; lignes partagent une meme hauteur (police identique) pour rester alignees,
    ; et chaque ligne est centree horizontalement comme l'ancienne popup.
    Local $aSegs = Render_ParseColorMarkup($sContent, $iTextColor)
    ; Isole les tokens icone ({life}, {life2}, {boredom}) en segments atomiques :
    ; ils sont ensuite mesures / dessines comme des icones inline. Sans effet sur
    ; un contenu sans token.
    $aSegs = Render_SplitSegmentsOnInlineTokens($aSegs)
    ; $iMaxWidth > 0 : on enroule le texte aux frontieres de mots pour ne pas
    ; deborder cette largeur (les couleurs de chaque segment sont conservees).
    ; 0 = pas d'enroulement (comportement historique des popups courtes type XP).
    If $iMaxWidth > 0 Then
        $aSegs = Render_WrapColorMarkupSegments($hGraphics, $aSegs, $iMaxWidth, $bUseSmallFont)
    EndIf
    Local $iSegCount = UBound($aSegs)

    ; Hauteur de ligne de reference (independante du contenu, gere les lignes vides).
    Local $iLineH = 0
    If $bUseSmallFont Then
        Local $aRefMeasure = Render_MeasureSmallText($hGraphics, "Ag", $FONT_SMALL)
        If IsArray($aRefMeasure) Then $iLineH = Int($aRefMeasure[1]) - (2 * $SMALL_TEXT_PADDING_Y)
    Else
        $iLineH = RenderOutGameUi_MeasureTextHeight($hGraphics, "Ag", 8, True)
    EndIf
    If $iLineH < 1 Then $iLineH = 12

    ; Largeur visuelle de chaque ligne = somme des largeurs de ses segments.
    Local $iNumLines = 0
    For $i = 0 To $iSegCount - 1
        If Int($aSegs[$i][0]) + 1 > $iNumLines Then $iNumLines = Int($aSegs[$i][0]) + 1
    Next
    If $iNumLines < 1 Then $iNumLines = 1

    Local $aLineW[$iNumLines]
    For $iLine = 0 To $iNumLines - 1
        $aLineW[$iLine] = 0
    Next
    For $i = 0 To $iSegCount - 1
        Local $iLineIdx = Int($aSegs[$i][0])
        $aLineW[$iLineIdx] += Render_MeasureSimplePopupSegmentWidth($hGraphics, $aSegs[$i][2], $bUseSmallFont)
    Next

    Local $iMaxVisualW = 0
    For $iLine = 0 To $iNumLines - 1
        If $aLineW[$iLine] > $iMaxVisualW Then $iMaxVisualW = $aLineW[$iLine]
    Next

    Local $iPopupWidth = $iMaxVisualW + ($iPadding * 2)
    Local $iPopupHeight = ($iNumLines * $iLineH) + ($iPadding * 2)

    Local $iPopupX = 0, $iPopupY = 0, $bDrawBelow = False, $iPointerX = 0

    Render_DrawPopupChrome($hGraphics, $iAnchorX, $iAnchorY, $iPopupWidth, $iPopupHeight, $iBgColor, $iPopupX, $iPopupY, $bDrawBelow, $iPointerX, $iBorderColor, $bBorderOnEdge, $iBelowExtraOffsetY)

    Local $iContentWidth = $iPopupWidth - ($iPadding * 2)
    For $iLine = 0 To $iNumLines - 1
        Local $iLineTop = $iPopupY + $iPadding + ($iLine * $iLineH)
        Local $iCursorX = $iPopupX + $iPadding + Int(($iContentWidth - $aLineW[$iLine]) / 2)
        If $iCursorX < ($iPopupX + $iPadding) Then $iCursorX = $iPopupX + $iPadding
        ; Segments de la ligne, dessines de gauche a droite avec leur couleur.
        For $i = 0 To $iSegCount - 1
            If Int($aSegs[$i][0]) <> $iLine Then ContinueLoop
            Local $sSeg = $aSegs[$i][2]
            If $sSeg = "" Then ContinueLoop
            Local $iSegColor = $aSegs[$i][1]
            Local $iSegW = Render_MeasureSimplePopupSegmentWidth($hGraphics, $sSeg, $bUseSmallFont)
            ; Token icone : dessine l'icone (centree verticalement) au lieu du texte.
            Local $iTokIconW = Render_GetInlineTokenIconWidth($sSeg)
            If $iTokIconW > 0 Then
                Render_DrawInlineTokenIcon($hGraphics, $sSeg, $iCursorX, $iLineTop + Int(($iLineH - 11) / 2))
                $iCursorX += $iSegW
                ContinueLoop
            EndIf
            If $bUseSmallFont Then
                Render_DrawSmallTextOnGraphics($hGraphics, $sSeg, $iCursorX - $SMALL_TEXT_PADDING_X, $iLineTop - $SMALL_TEXT_PADDING_Y, $FONT_SMALL, $iSegColor, $iSegW + (2 * $SMALL_TEXT_PADDING_X), $iLineH + (2 * $SMALL_TEXT_PADDING_Y))
            Else
                RenderOutGameUi_DrawText($hGraphics, $sSeg, $iCursorX, $iLineTop, 8, $iSegColor, True, $iSegW + 2, $iLineH)
            EndIf
            $iCursorX += $iSegW
        Next
    Next
EndFunc

Func Render_DrawHelperPopupMeasureTextHeight($hGraphics, $sText, $iSize, $iLayoutWidth)
    Return SkillsUi_MeasureTokenizedSmallTextHeight($hGraphics, $sText, $iSize, $iLayoutWidth)
EndFunc

Func RenderOutGameUi_GetHoveredClassListStudent($iMouseX, $iMouseY)
    Local $iRows = RenderOutGameUi_GetDisplayedStudentRows()
    If $iRows <= 0 Then
        Return -1
    EndIf

    Local $iRowX = $OUT_UI_LEFT_X
    Local $iRowRightX = $OUT_UI_LEFT_X + $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    Local $iRowY = RenderOutGameUi_GetClassListY() + 26 + 20
    Local $iRowHeight = 18
    Local $iRowPitch = 21

    For $iStudent = 0 To $iRows - 1
        If $iMouseX >= $iRowX And $iMouseX <= $iRowRightX And _
                $iMouseY >= $iRowY And $iMouseY <= ($iRowY + $iRowHeight) Then
            Return $iStudent
        EndIf
        $iRowY += $iRowPitch
    Next

    Return -1
EndFunc

Func RenderOutGameUi_TileAsset($hGraphics, $iAsset, $iX, $iY, $iW, $iH)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iTileW = Render_GetAssetWidth($iAsset)
    Local $iTileH = Render_GetAssetHeight($iAsset)
    If $iTileW < 1 Or $iTileH < 1 Then
        Return
    EndIf

    For $iDrawY = $iY To $iY + $iH - 1 Step $iTileH
        For $iDrawX = $iX To $iX + $iW - 1 Step $iTileW
            Local $iDrawW = $iTileW
            Local $iDrawH = $iTileH
            If $iDrawX + $iDrawW > $iX + $iW Then
                $iDrawW = ($iX + $iW) - $iDrawX
            EndIf
            If $iDrawY + $iDrawH > $iY + $iH Then
                $iDrawH = ($iY + $iH) - $iDrawY
            EndIf
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iDrawW, $iDrawH, $iDrawX, $iDrawY, $iDrawW, $iDrawH)
        Next
    Next
EndFunc

Func RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hBrush = Render_CreateSolidBrush($iColor)
    If $hBrush = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY, $iW, $iH, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hPen = _GDIPlus_PenCreate($iColor, 1)
    If $hPen = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsDrawRect($hGraphics, $iX, $iY, $iW, $iH, $hPen)
    _GDIPlus_PenDispose($hPen)
EndFunc

Func RenderOutGameUi_DrawText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $bBold = False, $iLayoutW = 200, $iLayoutH = 24)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return
    EndIf
    Local $iStyle = ($bBold ? 1 : 0)
    Local $hFont = _GDIPlus_FontCreate($g_hFontFamily, $iSize, $iStyle)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutW, $iLayoutH)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_FontDispose($hFont)
EndFunc

Func RenderOutGameUi_DrawTextRight($hGraphics, $sText, $iRightX, $iY, $iSize, $iColor, $bBold = False, $iLayoutW = 80, $iLayoutH = 24)
    Local $iTextWidth = RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, $iSize, $bBold)
    RenderOutGameUi_DrawText($hGraphics, $sText, $iRightX - $iTextWidth, $iY, $iSize, $iColor, $bBold, $iLayoutW, $iLayoutH)
EndFunc

Func RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, $iSize, $bBold = False)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $iStyle = ($bBold ? 1 : 0)
    Local $hFont = _GDIPlus_FontCreate($g_hFontFamily, $iSize, $iStyle)
    If $hFont = 0 Then
        Return 0
    EndIf
    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    _GDIPlus_FontDispose($hFont)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf
    Return Int(DllStructGetData($aInfo[0], "Width") + 0.5)
EndFunc

Func RenderOutGameUi_MeasureTextHeight($hGraphics, $sText, $iSize, $bBold = False)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $iStyle = ($bBold ? 1 : 0)
    Local $hFont = _GDIPlus_FontCreate($g_hFontFamily, $iSize, $iStyle)
    If $hFont = 0 Then
        Return 0
    EndIf
    Local $tLayout = _GDIPlus_RectFCreate(0, 0, 1000, 100)
    Local $aInfo = _GDIPlus_GraphicsMeasureString($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat)
    _GDIPlus_FontDispose($hFont)
    If @error Or Not IsArray($aInfo) Then
        Return 0
    EndIf
    Return Int(DllStructGetData($aInfo[0], "Height") + 0.5)
EndFunc
