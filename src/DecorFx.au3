; ============================================================================
; DecorFx : petites animations "juice" des objets de decor interactifs de la
; classe (issue #719).
;
;  - skully / bonaparte : petit saut sur place au clic.
;  - hamster            : le clip lib.Hamster de l'original au clic (issue #1179).
;  - globe              : le clip « globe » de l'original au clic (issue #1258).
;
; Skully, bonaparte et hamster sont normalement baques dans la scene statique.
; Pendant leur animation ils en sont exclus (DecorFx_Is*Animating, teste dans
; RenderWorld / le cache de la salle 2) et redessines en dynamique par-dessus
; via DecorFx_DrawAnimatedClassDecor. Un rebuild statique est force au debut
; (exclusion) et a la fin (reintegration au repos) de chaque animation. Le globe
; suit la meme regle quand la salle 1 n'est pas la classe active ; sinon il est
; deja dans le tri de profondeur et y est dessine depuis la feuille du clip.
; ============================================================================

Global Const $DECORFX_HOP_HEIGHT_WORLD_PX = 2
Global Const $DECORFX_HOP_DURATION_MS = 220

; Hamster (lib.Hamster = « hamster chaise » de gfx.fla) : au repos, image 0
; (stop()). mc.play() joue les images suivantes a 30 i/s puis revient a l'image 0
; et s'arrete (312 images dans l'original, ramenees a 1,5 s : retour de jeu #1179). Ces images portent le clip « hamster » en boucle de 4 images : le
; hamster se decale d'un pixel a gauche une image sur deux, et les images 2 et 4
; du clip ajoutent quelques pixels verts. Un clic n'est pris que toutes les 50
; images (cd "hamster") : il rejoue les sons et laisse le clip continuer.
Global Const $DECORFX_HAMSTER_FRAME_MS = 1000 / 30
Global Const $DECORFX_HAMSTER_FRAMES = 45 ; 1500 ms
Global Const $DECORFX_HAMSTER_COOLDOWN_MS = 50 * 1000 / 30
Global Const $DECORFX_HAMSTER_DARK = 0xFF395E14
Global Const $DECORFX_HAMSTER_LIGHT = 0xFF7FE021
; Pixels verts par image du clip (1 et 3), relatifs au coin du hamster decale :
; [x, y, couleur sombre (0) / claire (1)].
Global Const $g_aDecorFxHamsterPixels1[4][3] = [[5, 2, 0], [6, 2, 0], [5, 3, 0], [6, 3, 1]]
Global Const $g_aDecorFxHamsterPixels3[3][3] = [[4, 2, 0], [4, 3, 0], [6, 3, 1]]

; Globe (lib.TableGlobe, Manager.hx) : au clic, si le cd "earth" (40 images) est
; libre, son windLong a 0.3, mc._sub.gotoAndPlay(1) et fx.earthAirWave(iso). Le
; clip « globe » (feuille $DECOR_ANIM_GLOBE) joue ses 47 images puis revient a
; l'image 0, ou il s'arrete (stop()). Un clic accepte pendant les dernieres
; images y renvoie le clip : il s'arrete au repos, comme dans l'original.
Global Const $DECORFX_GLOBE_COOLDOWN_MS = 40 * 1000 / 30
Global Const $DECORFX_GLOBE_WIND_VOLUME = 0.3
; Origine du symbole « globe » : globe.png y est a (0, -17), dessine a +182, +141.
Global Const $DECORFX_GLOBE_ORIGIN_DX = 182
Global Const $DECORFX_GLOBE_ORIGIN_DY = 158
; Origine de l'Iso (10, 10), point de depart de earthAirWave. addFurnMc(mc,
; "earth", 0, -8) passe 0 a flip et -8 a dx : le clip est pose a (-8, +29) de
; l'Iso (mc.y = 29 + dy, dy = 0), le globe a (6, -3) dans le clip. L'Iso est
; donc a (+2, -26) de l'origine du globe.
Global Const $DECORFX_GLOBE_ISO_DX = $DECORFX_GLOBE_ORIGIN_DX + 2
Global Const $DECORFX_GLOBE_ISO_DY = $DECORFX_GLOBE_ORIGIN_DY - 26

; Handles de timer (0 = animation inactive).
Global $g_hDecorFxSkullyHopTimer = 0
Global $g_hDecorFxBonaparteHopTimer = 0
Global $g_hDecorFxHamsterShakeTimer = 0
Global $g_hDecorFxHamsterCooldownTimer = 0
Global $g_hDecorFxGlobeTimer = 0
Global $g_hDecorFxGlobeCooldownTimer = 0

; --- Etat "en cours d'animation" (utilise pour exclure du bake statique) ------

Func DecorFx_IsSkullyAnimating()
    Return $g_hDecorFxSkullyHopTimer <> 0
EndFunc

Func DecorFx_IsBonaparteAnimating()
    Return $g_hDecorFxBonaparteHopTimer <> 0
EndFunc

Func DecorFx_IsHamsterAnimating()
    Return $g_hDecorFxHamsterShakeTimer <> 0
EndFunc

Func DecorFx_IsGlobeAnimating()
    Return $g_hDecorFxGlobeTimer <> 0
EndFunc

; La salle 1 est-elle hors du tri de profondeur (globe cuit dans le statique) ?
Func DecorFx_IsGlobeInStaticPlan()
    Return Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) <> 0
EndFunc

; --- Declencheurs (appeles depuis les handlers de clic de Scene.au3) ----------

Func DecorFx_TriggerSkullyHop()
    $g_hDecorFxSkullyHopTimer = TimerInit()
    Sound_PlaySfx(SfxVariants_PickHandUp())
    ; Rebuild : skully est desormais exclu du bake (dessine en dynamique).
    Render_RebuildStaticScene()
EndFunc

Func DecorFx_TriggerBonaparteHop()
    $g_hDecorFxBonaparteHopTimer = TimerInit()
    Sound_PlaySfx(SfxVariants_PickHandUp())
    Render_RebuildStaticScene()
EndFunc

Func DecorFx_TriggerHamsterShake()
    If $g_hDecorFxHamsterCooldownTimer <> 0 And TimerDiff($g_hDecorFxHamsterCooldownTimer) < $DECORFX_HAMSTER_COOLDOWN_MS Then Return
    $g_hDecorFxHamsterCooldownTimer = TimerInit()
    Sound_PlaySfxEx("assets/sounds/sfx/84__SFX_handUp03.wav", 0.3)
    Sound_PlaySfxEx("assets/sounds/sfx/93__SFX_windLong.wav", 0.2)
    ; mc.play() : le clip continue s'il tourne deja.
    If $g_hDecorFxHamsterShakeTimer <> 0 Then Return
    $g_hDecorFxHamsterShakeTimer = TimerInit()
    Render_RebuildStaticScene()
EndFunc

Func DecorFx_TriggerGlobe()
    If $g_hDecorFxGlobeCooldownTimer <> 0 And TimerDiff($g_hDecorFxGlobeCooldownTimer) < $DECORFX_GLOBE_COOLDOWN_MS Then Return
    $g_hDecorFxGlobeCooldownTimer = TimerInit()
    Sound_PlaySfxEx("assets/sounds/sfx/93__SFX_windLong.wav", $DECORFX_GLOBE_WIND_VOLUME)
    Gfx_PlayAtWorld($TCS_GFX_EARTHWAVE, $g_tScene[$SCENE_ROOM_1_X] + $DECORFX_GLOBE_ISO_DX, _
            $g_tScene[$SCENE_ROOM_1_Y] + $DECORFX_GLOBE_ISO_DY)
    If $g_hDecorFxGlobeTimer <> 0 Then
        ; gotoAndPlay(1) depuis une autre image : l'image 0 et son stop().
        DecorFx_StopGlobe()
        Return
    EndIf
    $g_hDecorFxGlobeTimer = TimerInit()
    If DecorFx_IsGlobeInStaticPlan() Then Render_RebuildStaticScene()
EndFunc

Func DecorFx_StopGlobe()
    $g_hDecorFxGlobeTimer = 0
    If DecorFx_IsGlobeInStaticPlan() Then Render_RebuildStaticScene()
EndFunc

; Colonne courante du clip, -1 une fois ses images jouees.
Func DecorFx_GlobeColumn()
    If $g_hDecorFxGlobeTimer = 0 Then Return -1
    Return DecorAnim_OnceColumn($DECOR_ANIM_GLOBE, TimerDiff($g_hDecorFxGlobeTimer))
EndFunc

; Le globe a l'image courante de son clip, salle 1 posee en ($iRoom1X, $iRoom1Y).
Func DecorFx_DrawGlobeAt($hGraphics, $iRoom1X, $iRoom1Y)
    Local $iColumn = DecorFx_GlobeColumn()
    If $iColumn < 0 Then $iColumn = 0
    DecorAnim_DrawWorld($hGraphics, $DECOR_ANIM_GLOBE, $iColumn, $iRoom1X + $DECORFX_GLOBE_ORIGIN_DX, _
            $iRoom1Y + $DECORFX_GLOBE_ORIGIN_DY)
EndFunc

; --- Mise a jour par frame (appelee dans le bloc ecole de Game_Update) --------

Func DecorFx_Update()
    If $g_hDecorFxSkullyHopTimer <> 0 And TimerDiff($g_hDecorFxSkullyHopTimer) >= $DECORFX_HOP_DURATION_MS Then
        $g_hDecorFxSkullyHopTimer = 0
        Render_RebuildStaticScene()
    EndIf

    If $g_hDecorFxBonaparteHopTimer <> 0 And TimerDiff($g_hDecorFxBonaparteHopTimer) >= $DECORFX_HOP_DURATION_MS Then
        $g_hDecorFxBonaparteHopTimer = 0
        Render_RebuildStaticScene()
    EndIf

    If $g_hDecorFxHamsterShakeTimer <> 0 And DecorFx_HamsterClipFrame() < 0 Then
        $g_hDecorFxHamsterShakeTimer = 0
        Render_RebuildStaticScene()
    EndIf

    If $g_hDecorFxGlobeTimer <> 0 And DecorFx_GlobeColumn() < 0 Then DecorFx_StopGlobe()
EndFunc

; --- Calcul des offsets courants ----------------------------------------------

; Saut : arc sinusoidal (0 -> haut -> 0), en pixels ecran (negatif = vers le haut).
Func DecorFx_HopOffsetY($hTimer)
    If $hTimer = 0 Then
        Return 0
    EndIf
    Local $fProgress = TimerDiff($hTimer) / $DECORFX_HOP_DURATION_MS
    If $fProgress >= 1 Then
        Return 0
    EndIf
    Return SkillHop_OffsetY($fProgress, $DECORFX_HOP_HEIGHT_WORLD_PX, $WORLD_RENDER_SCALE)
EndFunc

; Image courante du clip « hamster » (0 a 3), -1 une fois ses images jouees.
Func DecorFx_HamsterClipFrame()
    If $g_hDecorFxHamsterShakeTimer = 0 Then Return -1
    Local $iFrame = Int(TimerDiff($g_hDecorFxHamsterShakeTimer) / $DECORFX_HAMSTER_FRAME_MS)
    If $iFrame >= $DECORFX_HAMSTER_FRAMES Then Return -1
    Return Mod($iFrame, 4)
EndFunc

; Le hamster, une image sur deux decale d'un pixel a gauche, et ses pixels verts.
Func DecorFx_DrawHamster($hGraphics)
    Local $iClip = DecorFx_HamsterClipFrame()
    If $iClip < 0 Then $iClip = 0
    Local $iWorldX = $g_tScene[$SCENE_ROOM_2_X] + 189 - Mod($iClip, 2)
    Local $iWorldY = $g_tScene[$SCENE_ROOM_2_Y] + 23
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HAMSTER, $iWorldX, $iWorldY)
    If $iClip = 1 Then
        DecorFx_DrawHamsterPixels($hGraphics, $g_aDecorFxHamsterPixels1, $iWorldX, $iWorldY)
    ElseIf $iClip = 3 Then
        DecorFx_DrawHamsterPixels($hGraphics, $g_aDecorFxHamsterPixels3, $iWorldX, $iWorldY)
    EndIf
EndFunc

Func DecorFx_DrawHamsterPixels($hGraphics, $aPixels, $iWorldX, $iWorldY)
    Local $hDark = _GDIPlus_BrushCreateSolid($DECORFX_HAMSTER_DARK)
    Local $hLight = _GDIPlus_BrushCreateSolid($DECORFX_HAMSTER_LIGHT)
    Local $iSize = Render_ScaledSize(1)
    For $i = 0 To UBound($aPixels) - 1
        _GDIPlus_GraphicsFillRect($hGraphics, Render_WorldToScreenX($iWorldX + $aPixels[$i][0]), _
                Render_WorldToScreenY($iWorldY + $aPixels[$i][1]), $iSize, $iSize, _
                ($aPixels[$i][2] = 1 ? $hLight : $hDark))
    Next
    _GDIPlus_BrushDispose($hDark)
    _GDIPlus_BrushDispose($hLight)
EndFunc

; --- Rendu dynamique (par-dessus la scene statique, bloc ecole de Render_DrawScene)

Func DecorFx_DrawAnimatedClassDecor($hGraphics)
    If DecorFx_IsSkullyAnimating() Then
        Render_DrawSkullyToGraphics($hGraphics, $g_tScene[$SCENE_ROOM_3_X] + 72, $g_tScene[$SCENE_ROOM_3_Y] + 58, _
                0, DecorFx_HopOffsetY($g_hDecorFxSkullyHopTimer))
    EndIf

    If DecorFx_IsBonaparteAnimating() Then
        Render_DrawBonaparteToGraphics($hGraphics, $g_tScene[$SCENE_ROOM_1_X] + $BONAPARTE_ROOM_OFFSET_X, $g_tScene[$SCENE_ROOM_1_Y] + $BONAPARTE_ROOM_OFFSET_Y, _
                0, DecorFx_HopOffsetY($g_hDecorFxBonaparteHopTimer))
    EndIf

    If DecorFx_IsHamsterAnimating() Then DecorFx_DrawHamster($hGraphics)

    ; Salle 1 hors du tri de profondeur : globe sorti du statique, redessine ici
    ; avec la feuille posee devant lui dans le groupe.
    If DecorFx_IsGlobeAnimating() And DecorFx_IsGlobeInStaticPlan() Then
        DecorFx_DrawGlobeAt($hGraphics, $g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_1_Y])
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_PAPER_SHEET, $g_tScene[$SCENE_ROOM_1_X] + 175, $g_tScene[$SCENE_ROOM_1_Y] + 150)
    EndIf
EndFunc

; ============================================================================
; Cartouche generique "popup souris" : bitmap autonome au fond noir qui suit le
; curseur. Sert au nom de decor (issue #719), a la popup de l'assistant de cours
; (US #739) et a celle des fenetres. Chaque appelant garde son propre cache
; texte-keye : ici on ne partage que la fabrication du cartouche et la regle de
; placement.
;
; C'est le man.tip de l'original (mt.deepnight.Tip : xOffset 15, yOffset 24,
; alignCenter), dessine en DP_TIP, au-dessus de toute l'interface : les tips sont
; poses apres le HUD et le tutoriel (Render_DrawMouseTips, issue #1258).
; ============================================================================
Global Const $MOUSE_TIP_X_OFFSET = 15
Global Const $MOUSE_TIP_Y_OFFSET = 24

; Coin haut-gauche d'un cartouche de $iW x $iH au curseur, regle de Tip.update :
; centre a xOffset a droite du curseur et yOffset dessous ; passe a gauche du
; curseur s'il deborde a droite, au-dessus s'il deborde en bas ; borne a gauche
; et en haut. Bornes = toute la zone de jeu, HUD compris (le stage de l'original).
Func MouseTip_PlaceAtCursor($iW, $iH, ByRef $iX, ByRef $iY)
    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iDx = Render_HudScaled($MOUSE_TIP_X_OFFSET)
    Local $iDy = Render_HudScaled($MOUSE_TIP_Y_OFFSET)
    $iX = $iMouseX + $iDx - Int($iW / 2)
    $iY = $iMouseY + $iDy
    If $iX + $iW >= $g_tEngine[$ENGINE_LOGICAL_WIDTH] Then $iX = $iMouseX - $iDx - $iW
    If $iX < 0 Then $iX = 0
    If $iY + $iH >= $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then $iY = $iMouseY - $iDy - $iH
    If $iY < 0 Then $iY = 0
EndFunc

; Bitmap PARGB de $iW x $iH, contexte GDI+ pret pour du texte "small" et fond
; deja rempli. Renvoie False (bitmap 0) en cas d'echec ; sinon l'appelant dessine
; son texte dans $hGfxOut, le libere, et devient proprietaire de $hBmp.
Func MouseTip_CreateBitmap($iW, $iH, ByRef $hBmp, ByRef $hGfxOut)
    $hBmp = 0
    $hGfxOut = 0
    If $iW < 1 Or $iH < 1 Then Return False

    Local $hG = 0
    Local $hNewBmp = Render_CreateOffscreenBitmap($iW, $iH, $hG)
    If $hNewBmp = 0 Then Return False
    ; Sous-ensemble de modes (pas d'InterpolationMode) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    Local $hBg = Render_CreateSolidBrush($SKILLS_UI_POPUP_BG_COLOR)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    $hBmp = $hNewBmp
    $hGfxOut = $hG
    Return True
EndFunc

; Blit d'un cartouche deja construit sous le curseur. $sLayerName = calque
; PopupAnim ; isHud=True -> fade-in a l'apparition, disparition immediate quand
; le survol cesse.
Func MouseTip_BlitAtCursor($hGfx, $sLayerName, $hBmp, $iW, $iH)
    If $hGfx = 0 Or $hBmp = 0 Then
        Return
    EndIf

    Local $iX = 0, $iY = 0
    MouseTip_PlaceAtCursor($iW, $iH, $iX, $iY)
    PopupAnim_BlitBitmapHud($hGfx, $sLayerName, $hBmp, $iX, $iY)
EndFunc

; ============================================================================
; Popup "nom de l'objet" au survol d'un objet de decor interactif (classe ou
; home, issue #719). Cartouche fond noir / texte #86A4B5 qui suit la souris,
; cache texte-keye (reconstruit seulement quand le libelle resolu change).
; Un seul cartouche a la fois : le survol ne cible qu'un objet.
; ============================================================================
Global $g_hDecorNameTipBmp = 0
Global $g_sDecorNameTipCacheText = ""
Global $g_iDecorNameTipW = 0
Global $g_iDecorNameTipH = 0

; $sKey : cle L10n de l'objet survole ("" = aucun). Le libelle est resolu ici
; (le survol stocke la cle, pas le texte), issue #719.
Func Render_DrawDecorNameTip($hGfx, $sKey)
    If $hGfx = 0 Or $sKey = "" Then
        Return
    EndIf

    Render_DrawDecorNameTipText($hGfx, L10n_Get($sKey))
EndFunc

; Meme popup avec un texte deja resolu (noms de delire de l'arret maladie,
; issue #1177).
Func Render_DrawDecorNameTipText($hGfx, $sText)
    If $hGfx = 0 Or $sText = "" Then
        Return
    EndIf

    Render_EnsureDecorNameTipCache($hGfx, $sText)
    If $g_hDecorNameTipBmp = 0 Then
        Return
    EndIf

    MouseTip_BlitAtCursor($hGfx, "decor_name", $g_hDecorNameTipBmp, $g_iDecorNameTipW, $g_iDecorNameTipH)
EndFunc

Func Render_EnsureDecorNameTipCache($hMeasureGfx, $sText)
    If $g_hDecorNameTipBmp <> 0 And $g_sDecorNameTipCacheText = $sText Then Return

    Render_DisposeDecorNameTipCache()

    Local $aMeasure = Render_MeasureSmallText($hMeasureGfx, $sText, $FONT_SMALL)
    If Not IsArray($aMeasure) Then Return
    Local $iW = Int($aMeasure[0])
    Local $iH = Int($aMeasure[1])
    If $iW < 1 Or $iH < 1 Then Return

    Local $hBmp = 0, $hG = 0
    If Not MouseTip_CreateBitmap($iW, $iH, $hBmp, $hG) Then Return

    Render_DrawSmallTextOnGraphics($hG, $sText, 0, 0, $FONT_SMALL, $COLOR_DECOR_TIP_TEXT, $iW, $iH)

    _GDIPlus_GraphicsDispose($hG)
    $g_hDecorNameTipBmp = $hBmp
    $g_sDecorNameTipCacheText = $sText
    $g_iDecorNameTipW = $iW
    $g_iDecorNameTipH = $iH
EndFunc

Func Render_DisposeDecorNameTipCache()
    If $g_hDecorNameTipBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hDecorNameTipBmp)
        $g_hDecorNameTipBmp = 0
    EndIf
    $g_sDecorNameTipCacheText = ""
    $g_iDecorNameTipW = 0
    $g_iDecorNameTipH = 0
EndFunc
