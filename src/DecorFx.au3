; ============================================================================
; DecorFx : petites animations "juice" des objets de decor interactifs de la
; classe (issue #719).
;
;  - skully / bonaparte : petit saut sur place au clic.
;  - hamster            : le clip lib.Hamster de l'original au clic (issue #1179).
;  - globe              : wind.png passe brievement devant le globe.
;
; Skully, bonaparte et hamster sont normalement baques dans la scene statique.
; Pendant leur animation ils en sont exclus (DecorFx_Is*Animating, teste dans
; RenderWorld / le cache de la salle 2) et redessines en dynamique par-dessus
; via DecorFx_DrawAnimatedClassDecor. Un rebuild statique est force au debut
; (exclusion) et a la fin (reintegration au repos) de chaque animation. Le vent
; du globe est un simple overlay : le globe reste baque, aucun rebuild.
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

Global Const $DECORFX_WIND_DURATION_MS = 500
Global Const $DECORFX_WIND_TRAVEL_WORLD_PX = 20
Global Const $DECORFX_WIND_START_OFFSET_WORLD_PX = 10

; Handles de timer (0 = animation inactive).
Global $g_hDecorFxSkullyHopTimer = 0
Global $g_hDecorFxBonaparteHopTimer = 0
Global $g_hDecorFxHamsterShakeTimer = 0
Global $g_hDecorFxHamsterCooldownTimer = 0
Global $g_hDecorFxGlobeWindTimer = 0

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

Func DecorFx_TriggerGlobeWind()
    $g_hDecorFxGlobeWindTimer = TimerInit()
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

    If $g_hDecorFxGlobeWindTimer <> 0 And TimerDiff($g_hDecorFxGlobeWindTimer) >= $DECORFX_WIND_DURATION_MS Then
        $g_hDecorFxGlobeWindTimer = 0
    EndIf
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

    DecorFx_DrawGlobeWind($hGraphics)
EndFunc

; Vent qui balaye le globe (bord gauche du sprite a +10px du bord gauche du
; globe au depart, course de 20px vers la droite en 500ms).
Func DecorFx_DrawGlobeWind($hGraphics)
    If $g_hDecorFxGlobeWindTimer = 0 Then
        Return
    EndIf
    Local $fProgress = TimerDiff($g_hDecorFxGlobeWindTimer) / $DECORFX_WIND_DURATION_MS
    If $fProgress >= 1 Then
        Return
    EndIf

    Local $iGlobeLeftWorldX = $g_tScene[$SCENE_ROOM_1_X] + 182
    Local $iGlobeTopWorldY = $g_tScene[$SCENE_ROOM_1_Y] + 141
    Local $iWorldX = $iGlobeLeftWorldX + $DECORFX_WIND_START_OFFSET_WORLD_PX + Utils_Round($DECORFX_WIND_TRAVEL_WORLD_PX * $fProgress)
    ; Centrage vertical du vent sur le globe.
    Local $iWorldY = $iGlobeTopWorldY + Int((Render_GetAssetHeight($ASSET_DECO_GLOBE) - Render_GetAssetHeight($ASSET_WIND)) / 2)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_WIND, $iWorldX, $iWorldY)
EndFunc

; ============================================================================
; Cartouche generique "popup souris" : bitmap autonome au fond noir qui suit le
; curseur (centre en X, $MOUSE_TIP_CURSOR_GAP px dessous en Y, borne a la zone
; logique). Sert au nom de decor (issue #719) et a la popup de l'assistant de
; cours (US #739). Chaque appelant garde son propre cache texte-keye : ici on ne
; partage que la fabrication du cartouche et la regle de placement.
; ============================================================================
Global Const $MOUSE_TIP_CURSOR_GAP = 15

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

    Local $iX = $g_tEngine[$ENGINE_MOUSE_X] - Int($iW / 2)
    Local $iY = $g_tEngine[$ENGINE_MOUSE_Y] + Render_HudScaled($MOUSE_TIP_CURSOR_GAP)

    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iW
    If $iX > $iMaxX Then $iX = $iMaxX
    If $iX < 0 Then $iX = 0
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $iH
    If $iY > $iMaxY Then $iY = $iMaxY
    If $iY < 0 Then $iY = 0

    PopupAnim_BlitBitmapHud($hGfx, $sLayerName, $hBmp, $iX, $iY)
EndFunc

; ============================================================================
; Popup "nom de l'objet" au survol d'un objet de decor interactif (classe ou
; home, issue #719). Cartouche fond noir / texte blanc qui suit la souris,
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

    Render_DrawSmallTextOnGraphics($hG, $sText, 0, 0, $FONT_SMALL, $SKILLS_UI_POPUP_TEXT_COLOR, $iW, $iH)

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
