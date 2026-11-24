#include-once
#include "CelebrationRules.au3"

; ============================================================================
; Fete de toutes les competences (issue #1367)
; ----------------------------------------------------------------------------
; Jouee une fois, juste apres le choix qui debloque la derniere competence
; (SkillChoice_Close), puis rejouable en cliquant le trophee pose sur la table
; basse de la maison, ou en dev avec la touche « $ ».
;
; Ecran plein ecran, comme les grandes vacances : la page du hub autour, et dans
; la zone de jeu une salle de classe dont les tables et les chaises ont ete
; poussees en tas contre le mur du fond (issue #1375), James au centre, les PNJ
; en cercle qui le felicitent chacun leur tour, des feux d'artifice au-dessus,
; sur la musique de la maison.
; Le bandeau principal est dessine par-dessus (issue #1384) : changer de page par
; lui termine la fete (Celebration_Stop, suite du choix de skill comprise), et le
; retour par « Jouer » ramene en jeu, hors de la fete.
; Aucune simulation ne tourne pendant la fete (Game_Update s'arrete avant).
;
; La salle est cuite une fois a l'ouverture, en basculant le contexte de scene
; sur l'ecole (sans Scene_SetActiveScene, qui muterait la mission), comme la
; maison de « Chez soi ». La camera, elle, reste sur la salle toute la fete :
; les feux d'artifice sont des effets du moteur de particules, fixes dans le
; monde, et suivent la camera ; elle est rendue a la fin.
;
; Regles pures (PNJ, cercle, calendrier) : CelebrationRules.au3.
; ============================================================================

Global Const $CELEB_CLASSROOM = 0
Global Const $CELEB_SEEN_RECORD_KEY = "flag_celebration_seen"
Global Const $CELEB_APPLAUSE_SFX = "assets/sounds/sfx/89__SFX_applause.wav"
Global Const $CELEB_FIREWORK_SFX = "assets/sounds/sfx/72__SFX_drop02.wav"
; Couleurs des feux (index de palette du moteur de particules).
Global Const $CELEB_FIREWORK_COLORS[6] = [$FX_COL_ORIG_PINK, $FX_COL_ORIG_CYAN, $FX_COL_ORIG_GOLD, _
        $FX_COL_ORIG_PURE_RED, $FX_COL_ORIG_XP_GREEN, $PAL_BLUE]
; Bande de la vue ou eclatent les feux, en pixels de la vue de jeu.
Global Const $CELEB_FIREWORK_MARGIN_X = 40
Global Const $CELEB_FIREWORK_TOP_Y = 20
Global Const $CELEB_FIREWORK_BOTTOM_RATIO = 0.45
; James : clip joue en boucle au centre du cercle.
Global Const $CELEB_JAMES_CLIP = $JAMES_ANIM_FRONT_GOOD
; Milieu du corps de James au-dessus de ses pieds (unites monde) : c'est lui que
; la camera de la fete centre.
Global Const $CELEB_JAMES_BODY_MID_Y = 18
; Textes de la page, colonne de gauche.
Global Const $CELEB_TITLE_SIZE = 18
Global Const $CELEB_TEXT_SIZE = 11
; Mobilier pousse au fond de la classe pour faire de la place (issue #1375) :
; [type, x, y], coin haut-gauche de l'image en unites monde depuis le coin de la
; salle, dans l'ordre de dessin (du fond vers l'avant). Places calees sur la
; grille des tables (rangee 3, contre le mur du fond, sous le planisphere) puis
; decalees a la main pour faire un tas : deux tables avec une troisieme posee
; dessus et deux chaises sur elle, une pile de trois chaises, trois tables avec
; des chaises posees dessus, deux chaises empilees au bout.
Global Const $CELEB_PUSHED_TABLE = 0
Global Const $CELEB_PUSHED_CHAIR = 1
Global Const $CELEB_PUSHED_FURNITURE[16][3] = [ _
        [$CELEB_PUSHED_TABLE, 182, 31], [$CELEB_PUSHED_TABLE, 196, 38], [$CELEB_PUSHED_TABLE, 189, 25], _
        [$CELEB_PUSHED_CHAIR, 196, 16], [$CELEB_PUSHED_CHAIR, 196, 11], _
        [$CELEB_PUSHED_CHAIR, 230, 45], [$CELEB_PUSHED_CHAIR, 230, 40], [$CELEB_PUSHED_CHAIR, 230, 35], _
        [$CELEB_PUSHED_TABLE, 246, 63], [$CELEB_PUSHED_TABLE, 260, 70], [$CELEB_PUSHED_TABLE, 273, 79], _
        [$CELEB_PUSHED_CHAIR, 252, 54], [$CELEB_PUSHED_CHAIR, 266, 61], [$CELEB_PUSHED_CHAIR, 266, 56], _
        [$CELEB_PUSHED_CHAIR, 289, 83], [$CELEB_PUSHED_CHAIR, 289, 78]]

Global $g_bCelebrationActive = False
Global $g_bCelebrationSeen = False
Global $g_hCelebrationTimer = 0
; Suite de la transition interrompue par le choix de skill (-1 : aucune).
Global $g_iCelebrationContinuation = -1
Global $g_tCelebrationCameraSave = 0
; Centre du cercle (pieds de James), en unites monde.
Global $g_fCelebrationCenterX = 0
Global $g_fCelebrationCenterY = 0
; Replique tiree de chaque PNJ (texte), et tampon de sa bulle.
Global $g_aCelebrationLines[0]
Global $g_aCelebrationStamps[0]
Global $g_fCelebrationNextFireworkMs = 0
; Calques : page autour (plein ecran), salle et mobilier pousse, salles de devant,
; et la vue composee a chaque image.
Global $g_hCelebrationChromeBmp = 0
; Mise en page de la page autour : elle est refaite quand l'ecran change de taille.
Global $g_sCelebrationChromeKey = ""
Global $g_hCelebrationBgBmp = 0
Global $g_hCelebrationFgBmp = 0
Global $g_hCelebrationViewBmp = 0
Global $g_hCelebrationViewGfx = 0

Func Celebration_IsActive()
    Return $g_bCelebrationActive
EndFunc

; Fete deja vue : le trophee est sur la table basse.
Func Celebration_IsUnlocked()
    Return $g_bCelebrationSeen
EndFunc

; Drapeau de la sauvegarde (Save_LoadGame).
Func Celebration_Load()
    $g_bCelebrationSeen = False
    If $g_hSaveDb = 0 Then Return
    Local $aRow
    If _SQLite_QuerySingleRow($g_hSaveDb, "SELECT value FROM save.records WHERE record_key = " & Save_Quote($CELEB_SEEN_RECORD_KEY), $aRow) = $SQLITE_OK Then
        $g_bCelebrationSeen = (Number($aRow[0]) <> 0)
    EndIf
EndFunc

Func Celebration_MarkSeen()
    $g_bCelebrationSeen = True
    If $g_hSaveDb = 0 Then Return
    Save_Exec("INSERT OR REPLACE INTO save.records (record_key, value) VALUES (" & _
            Save_Quote($CELEB_SEEN_RECORD_KEY) & ", 1)")
EndFunc

; Fermeture du choix de skill : la fete se joue si la derniere competence vient
; d'etre debloquee et qu'elle n'a jamais ete vue. La continuation reprend a sa
; fin. Renvoie True si elle demarre.
Func Celebration_TryStartFirstTime($iContinuation)
    If $g_bCelebrationSeen Or Not Progression_IsEndless() Then Return False
    Celebration_MarkSeen()
    Return Celebration_Start($iContinuation)
EndFunc

; Lance la fete. $iContinuation : suite du choix de skill a reprendre a la fin
; (-1 : rien, retour a l'ecran d'avant).
Func Celebration_Start($iContinuation = -1)
    If $g_bCelebrationActive Then Return False
    Celebration_BuildLayers()
    If $g_hCelebrationViewBmp = 0 Then Return False

    $g_iCelebrationContinuation = $iContinuation
    Gfx_Clear()
    SpeechBubble_KillPrefix("celebration:")

    ; Repliques : une tiree par PNJ, et « Séleste nous manque... » confiee a
    ; l'un d'eux, au hasard.
    Local $iCount = CelebrationRules_NpcCount()
    ReDim $g_aCelebrationLines[$iCount]
    ReDim $g_aCelebrationStamps[$iCount]
    Local $iSeleste = CelebrationRules_PickSelesteSpeaker($iCount, Random())
    For $i = 0 To $iCount - 1
        If $i = $iSeleste Then
            $g_aCelebrationLines[$i] = L10n_Get("Celebration_Seleste")
        Else
            $g_aCelebrationLines[$i] = L10n_Get(CelebrationRules_LineKey($i, CelebrationRules_PickLine(Random())))
        EndIf
        $g_aCelebrationStamps[$i] = SpeechBubble_NewStamp()
    Next

    $g_bCelebrationActive = True
    $g_hCelebrationTimer = TimerInit()
    $g_fCelebrationNextFireworkMs = 300
    ; Musique de la maison (Game_Update la tient a chaque image), relancee depuis
    ; le debut : celle d'avant peut etre en pause sous un ecran qui la bloquait.
    Sound_StopMusic()
    Sound_PlayMusic($SCENE_TYPE_HOME)
    Sound_PlaySfx($CELEB_APPLAUSE_SFX)
    Log_Info("Fete de toutes les competences")
    Return True
EndFunc

; Fin de la fete : camera, effets et bulles rendus, puis la suite du choix de
; skill s'il y en avait une.
Func Celebration_Stop()
    If Not $g_bCelebrationActive Then Return
    $g_bCelebrationActive = False
    Gfx_Clear()
    SpeechBubble_KillPrefix("celebration:")
    If IsArray($g_tCelebrationCameraSave) Then $g_tCamera = $g_tCelebrationCameraSave
    ; Musique de la maison coupee : la synchronisation de scene relance celle de
    ; la scene, ou se tait si un ecran la bloque (bilan, choix de mission).
    Sound_StopMusic()
    $g_tCelebrationCameraSave = 0
    Celebration_DisposeLayers()
    RenderOutGameUi_RequestRedraw()
    Render_InvalidateAllCaches()

    Local $iContinuation = $g_iCelebrationContinuation
    $g_iCelebrationContinuation = -1
    If $iContinuation >= 0 Then SkillChoice_RunContinuation($iContinuation)
EndFunc

Func Celebration_GetElapsedMs()
    If Not $g_bCelebrationActive Then Return 0
    Return TimerDiff($g_hCelebrationTimer)
EndFunc

; Une image de fete (Game_Update, a la place de la simulation) : feux
; d'artifice, puis fin automatique.
Func Celebration_Update()
    If Not $g_bCelebrationActive Then Return
    Local $fMs = Celebration_GetElapsedMs()
    Local $iCount = CelebrationRules_NpcCount()
    If $fMs >= CelebrationRules_GetDurationMs($iCount) Then
        Celebration_Stop()
        Return
    EndIf
    If $fMs >= $g_fCelebrationNextFireworkMs And $fMs < CelebrationRules_GetLastLineEndMs($iCount) Then
        Celebration_LaunchFirework()
        $g_fCelebrationNextFireworkMs = $fMs + Random($CELEB_FIREWORK_GAP_MIN_MS, $CELEB_FIREWORK_GAP_MAX_MS, 1)
    EndIf
EndFunc

; Un feu d'artifice : eclat et gerbe de points d'une meme couleur, quelque part
; dans le haut de la vue.
Func Celebration_LaunchFirework()
    Local $iScreenX = Random($CELEB_FIREWORK_MARGIN_X, $GAME_VIEW_WIDTH - $CELEB_FIREWORK_MARGIN_X, 1)
    Local $iScreenY = Random($CELEB_FIREWORK_TOP_Y, Int($GAME_VIEW_HEIGHT * $CELEB_FIREWORK_BOTTOM_RATIO), 1)
    Local $iWorldX = Int(Render_GetSnappedCameraX() + ($iScreenX / $WORLD_RENDER_SCALE))
    Local $iWorldY = Int(Render_GetSnappedCameraY() + ($iScreenY / $WORLD_RENDER_SCALE))
    Local $iColor = $CELEB_FIREWORK_COLORS[Random(0, UBound($CELEB_FIREWORK_COLORS) - 1, 1)]
    Gfx_PlayAtWorld($TCS_GFX_EXPLOSION, $iWorldX, $iWorldY, 0, $iColor)
    Gfx_PlayAtWorld($TCS_GFX_DOTS_EXPLOSION, $iWorldX, $iWorldY, 0, $iColor)
    Sound_PlaySfx($CELEB_FIREWORK_SFX)
EndFunc

; Clic pendant la fete : la coupe, passe le delai de garde.
Func Celebration_HandleClick()
    If Not $g_bCelebrationActive Then Return False
    If Celebration_GetElapsedMs() >= $CELEB_SKIP_AFTER_MS Then Celebration_Stop()
    Return True
EndFunc

;--- Rendu -------------------------------------------------------------------

Func Celebration_Render($hGraphics)
    If Not $g_bCelebrationActive Or $hGraphics = 0 Then Return
    Local $fMs = Celebration_GetElapsedMs()

    ; Page autour : opaque, en copie.
    Celebration_EnsureChrome()
    If $g_hCelebrationChromeBmp <> 0 Then
        _GDIPlus_GraphicsSetCompositingMode($hGraphics, 1)
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hCelebrationChromeBmp, 0, 0, _
                $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
        _GDIPlus_GraphicsSetCompositingMode($hGraphics, 0)
    EndIf

    ; Vue : salle, acteurs tries par profondeur, salles de devant, bulles.
    Local $hView = $g_hCelebrationViewGfx
    _GDIPlus_GraphicsSetCompositingMode($hView, 1)
    _GDIPlus_GraphicsDrawImage($hView, $g_hCelebrationBgBmp, 0, 0)
    _GDIPlus_GraphicsSetCompositingMode($hView, 0)
    Celebration_DrawActors($hView, $fMs)
    If $g_hCelebrationFgBmp <> 0 Then _GDIPlus_GraphicsDrawImage($hView, $g_hCelebrationFgBmp, 0, 0)
    SpeechBubble_DrawAll($hView)

    _GDIPlus_GraphicsDrawImage($hGraphics, $g_hCelebrationViewBmp, $g_tEngine[$ENGINE_GAME_VIEW_X], $g_tEngine[$ENGINE_GAME_VIEW_Y])
    ; Feux d'artifice : couche du moteur de particules, a la position de la vue.
    Gfx_Composite()
    RenderOutGameUi_ZoomGameView()
EndFunc

; James au centre, les PNJ autour, du fond vers l'avant.
Func Celebration_DrawActors($hGfx, $fMs)
    Local $iCount = CelebrationRules_NpcCount()
    Local $aOrder[$iCount + 1][2]
    For $i = 0 To $iCount - 1
        Local $fDx = 0, $fDy = 0
        CelebrationRules_GetCircleOffset($i, $iCount, $fDx, $fDy)
        $aOrder[$i][0] = $fDy
        $aOrder[$i][1] = $i
    Next
    $aOrder[$iCount][0] = 0
    $aOrder[$iCount][1] = -1
    ; Tri par insertion sur la profondeur (12 lignes).
    For $i = 1 To $iCount
        Local $fKey = $aOrder[$i][0]
        Local $iVal = $aOrder[$i][1]
        Local $j = $i - 1
        While $j >= 0
            If $aOrder[$j][0] <= $fKey Then ExitLoop
            $aOrder[$j + 1][0] = $aOrder[$j][0]
            $aOrder[$j + 1][1] = $aOrder[$j][1]
            $j -= 1
        WEnd
        $aOrder[$j + 1][0] = $fKey
        $aOrder[$j + 1][1] = $iVal
    Next

    For $k = 0 To $iCount
        Local $iNpc = $aOrder[$k][1]
        If $iNpc < 0 Then
            BestiaryScreen_DrawJames($hGfx, $CELEB_JAMES_CLIP, $fMs, Render_WorldToScreenX($g_fCelebrationCenterX), _
                    Render_WorldToScreenY($g_fCelebrationCenterY))
        Else
            Celebration_DrawNpc($hGfx, $iNpc, $fMs)
        EndIf
    Next
EndFunc

Func Celebration_GetNpcFeet($iNpc, ByRef $fFeetX, ByRef $fFeetY)
    Local $fDx = 0, $fDy = 0
    CelebrationRules_GetCircleOffset($iNpc, CelebrationRules_NpcCount(), $fDx, $fDy)
    $fFeetX = $g_fCelebrationCenterX + $fDx
    $fFeetY = $g_fCelebrationCenterY + $fDy
EndFunc

; Un PNJ du cercle, pieds sur le cercle. Celui qui parle remue la bouche quand
; son sprite en a une : Einstein, l'infirmiere et Peggy (dessinee avec son
; sprite de la salle des profs, le meme que son visage d'assistante, plus sa
; bouche). Les autres assistants et le directeur n'ont pas d'images de bouche.
; Tous les sprites regardent a droite : ceux de la moitie droite du cercle sont
; retournes pour regarder a gauche, vers James (issue #1384) ; le directeur, de
; face, tourne la tete.
Func Celebration_DrawNpc($hGfx, $iNpc, $fMs)
    Local $fFx = 0, $fFy = 0
    Celebration_GetNpcFeet($iNpc, $fFx, $fFy)
    Local $bTalk = CelebrationRules_IsSpeaking($fMs, $iNpc)
    Local $fY = $fFy
    Local $fDx = 0, $fDy = 0
    CelebrationRules_GetCircleOffset($iNpc, CelebrationRules_NpcCount(), $fDx, $fDy)
    Local $bLookLeft = CelebrationRules_IsOnRightHalf($fDx)
    Local $sKey = CelebrationRules_NpcKey($iNpc)
    Switch $sKey
        Case "Einstein"
            Local $iMouth = -1
            If $bTalk Then $iMouth = StaffRoom_GetEinsteinMouthAssetAt($fMs)
            ; Pas de feuille miroir : miroir autour de ses pieds (centre du sprite).
            If $bLookLeft Then Celebration_BeginMirror($hGfx, $fFx)
            Render_DrawStaffRoomEinsteinAt($hGfx, $fFx - Int(Render_GetAssetWidth($ASSET_EINSTEIN) / 2), _
                    $fY - Render_GetAssetHeight($ASSET_EINSTEIN), False, False, $iMouth, -1)
            If $bLookLeft Then Celebration_EndMirror($hGfx, $fFx)
        Case "AssistPeggy"
            Local $iPeggyMouth = -1
            If $bTalk Then $iPeggyMouth = CelebrationRules_GetMouthFrame($fMs, $iNpc, $STAFF_ROOM_PEGGY_MOUTH_FRAME_COUNT)
            ; Version miroir de la salle des profs (bouche replacee en miroir).
            Local $iPeggyAsset = $ASSET_PEGGY
            If $bLookLeft And $g_aAssets[$ASSET_PEGGY_FLIP] <> 0 Then $iPeggyAsset = $ASSET_PEGGY_FLIP
            Render_DrawStaffRoomPeggyAt($hGfx, $fFx - Int(Render_GetAssetWidth($iPeggyAsset) / 2), _
                    $fY - Render_GetAssetHeight($iPeggyAsset), $iPeggyAsset, False, $iPeggyMouth, False)
        Case "Medic"
            ; Case centree sur ses pieds : miroir autour d'eux.
            If $bLookLeft Then Celebration_BeginMirror($hGfx, $fFx)
            BestiaryScreen_DrawMedic($hGfx, $MEDIC_ANIM_STAND, ($bTalk ? "Talk" : "Stand"), $fMs, $fFx, $fY)
            If $bLookLeft Then Celebration_EndMirror($hGfx, $fFx)
        Case "CorridorProf"
            CorridorProf_DrawAt($hGfx, $fFx - 7, $fY - 21, $g_aCorridorProfWalkCycle[0], _
                    ($bLookLeft ? $CORRIDOR_PROF_HEAD_LEFT : $CORRIDOR_PROF_HEAD_MIDDLE))
        Case Else
            BestiaryScreen_DrawAssistant($hGfx, $sKey, "Stand", $fMs, $fFx, $fY, $bLookLeft)
    EndSwitch
EndFunc

; Miroir horizontal de la vue autour de l'abscisse monde $fWorldX, pour les
; sprites sans version retournee. Defait par l'inverse (Celebration_EndMirror)
; plutot que ResetTransform (#703), pour garder un transform exterieur.
Func Celebration_BeginMirror($hGfx, $fWorldX)
    _GDIPlus_GraphicsTranslateTransform($hGfx, 2 * Render_WorldToScreenX($fWorldX), 0)
    _GDIPlus_GraphicsScaleTransform($hGfx, -1, 1)
EndFunc

Func Celebration_EndMirror($hGfx, $fWorldX)
    _GDIPlus_GraphicsScaleTransform($hGfx, -1, 1)
    _GDIPlus_GraphicsTranslateTransform($hGfx, -2 * Render_WorldToScreenX($fWorldX), 0)
EndFunc

; Bulles des PNJ qui parlent (SpeechBubble_DrawAll). Hauteur de tete propre aux
; sprites de Peggy, du chien de Tippex et d'Einstein.
Func Celebration_SubmitBubbles()
    If Not $g_bCelebrationActive Then Return
    Local $fMs = Celebration_GetElapsedMs()
    For $i = 0 To CelebrationRules_NpcCount() - 1
        If Not CelebrationRules_IsSpeaking($fMs, $i) Then ContinueLoop
        Local $fFx = 0, $fFy = 0
        Celebration_GetNpcFeet($i, $fFx, $fFy)
        Local $iHeadY = $BUBBLE_HEAD_Y_DEFAULT
        Switch CelebrationRules_NpcKey($i)
            Case "AssistPeggy"
                $iHeadY = $BUBBLE_HEAD_Y_HELPER_PEGGY
            Case "AssistTippex"
                $iHeadY = $BUBBLE_HEAD_Y_HELPER_DOG
            Case "Einstein"
                $iHeadY = $BUBBLE_HEAD_Y_STAFF
        EndSwitch
        ; A droite de James, la bulle part vers la gauche, pour rester dans la vue.
        Local $bLeft = ($fFx > $g_fCelebrationCenterX)
        SpeechBubble_Submit("celebration:" & $i, $g_aCelebrationStamps[$i], $BUBBLE_KIND_SAY, $g_aCelebrationLines[$i], _
                $BUBBLE_SPEECH_DEFAULT_RGB, -1, $bLeft, True, _
                Render_WorldToScreenX($fFx), Render_WorldToScreenY($fFy - $BUBBLE_SPRITE_ABOVE_FEET), $iHeadY)
    Next
EndFunc

;--- Calques -----------------------------------------------------------------

; Cuit la page autour, la salle et son mobilier pousse, les salles de devant, et pose la
; camera de la fete. Contexte de scene bascule sur l'ecole le temps du dessin,
; puis rendu a l'identique (patron de ChezSoi_BuildHomeBitmap).
Func Celebration_BuildLayers()
    Celebration_DisposeLayers()

    Local $tSceneSave = $g_tScene
    Local $tCameraSave = $g_tCamera
    Local $hSaveGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iSaveW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iSaveH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iSaveWorldViewH = $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    ; Contexte ecole manuel (Scene_ApplySchoolLayout vide aussi les effets).
    Scene_ApplySchoolLayout($g_tScene, $CELEB_CLASSROOM)
    Scene_SyncCameraWorldBounds()
    $g_fCelebrationCenterX = $g_tScene[$SCENE_ROOM_CENTER_X]
    $g_fCelebrationCenterY = $g_tScene[$SCENE_ROOM_CENTER_Y]

    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $GAME_VIEW_HEIGHT
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($g_tEngine[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)

    ; Camera propre a la fete : James (le milieu de son corps, au-dessus de ses
    ; pieds) au centre de toute la vue, qui n'a pas de HUD en bas. Le cadrage
    ; « repos » de la classe (Camera_Update) le laissait trop haut.
    Local $iCamX = Int($g_fCelebrationCenterX - (($GAME_VIEW_WIDTH / $WORLD_RENDER_SCALE) / 2))
    Local $iCamY = Int($g_fCelebrationCenterY - $CELEB_JAMES_BODY_MID_Y - (($GAME_VIEW_HEIGHT / $WORLD_RENDER_SCALE) / 2))
    If $iCamX < 0 Then $iCamX = 0
    If $iCamY < 0 Then $iCamY = 0
    $g_tCamera[$CAMERA_X] = $iCamX
    $g_tCamera[$CAMERA_Y] = $iCamY
    $g_tCamera[$CAMERA_TARGET_X] = $iCamX
    $g_tCamera[$CAMERA_TARGET_Y] = $iCamY
    Local $tCelebrationCamera = $g_tCamera

    ; Les plans des salles sont caches a la taille du buffer logique et a la
    ; camera : jetes avant et apres, ils se refont a la scene suivante.
    Celebration_DisposeRoomPlanCaches()
    Local $hBgGfx = 0
    $g_hCelebrationBgBmp = Render_CreateOffscreenBitmap($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hBgGfx)
    If $g_hCelebrationBgBmp <> 0 Then
        Render_ConfigurePixelArtGraphics($hBgGfx, False)
        $g_tEngine[$ENGINE_LOGICAL_GFX] = $hBgGfx
        ; Mur avant de la salle saute (il cacherait le cercle), comme a la cuisson
        ; du decor statique ; les tables et chaises ne sont pas dans le plan : seul
        ; le tas pousse au fond est cuit, derriere le cercle.
        $g_bRenderSkipActiveMaskedWall = True
        _GDIPlus_GraphicsClear($hBgGfx, $BG_COLOR)
        Render_DrawWorldBackdropToGraphics($hBgGfx)
        Render_DrawRoomsToGraphics($hBgGfx, False, $CELEB_CLASSROOM + 1, $ROOMS_SPLIT_ALL)
        Celebration_DrawPushedFurniture($hBgGfx)
        _GDIPlus_GraphicsDispose($hBgGfx)
    EndIf
    Local $hFgGfx = 0
    $g_hCelebrationFgBmp = Render_CreateOffscreenBitmap($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hFgGfx)
    If $g_hCelebrationFgBmp <> 0 Then
        Render_ConfigurePixelArtGraphics($hFgGfx, True)
        $g_tEngine[$ENGINE_LOGICAL_GFX] = $hFgGfx
        Render_DrawRoomsForegroundFixedToGraphics($hFgGfx, $CELEB_CLASSROOM + 2)
        Render_DrawRoomPlanOutsideFixedToGraphics($hFgGfx, $g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_1_Y], _
                $g_tScene[$SCENE_ROOM_2_X], $g_tScene[$SCENE_ROOM_2_Y], $g_tScene[$SCENE_ROOM_3_X], $g_tScene[$SCENE_ROOM_3_Y])
        _GDIPlus_GraphicsDispose($hFgGfx)
    EndIf
    $g_bRenderSkipActiveMaskedWall = False
    Celebration_DisposeRoomPlanCaches()

    ; Contexte rendu ; la camera de la fete reste posee jusqu'a sa fin.
    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hSaveGfx
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iSaveW
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iSaveH
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = $iSaveWorldViewH
    $g_tScene = $tSceneSave
    $g_tCelebrationCameraSave = $tCameraSave
    $g_tCamera = $tCelebrationCamera

    Local $hViewGfx = 0
    $g_hCelebrationViewBmp = Render_CreateOffscreenBitmap($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hViewGfx)
    If $g_hCelebrationViewBmp = 0 Then
        $g_tCamera = $tCameraSave
        $g_tCelebrationCameraSave = 0
        Celebration_DisposeLayers()
        Return
    EndIf
    $g_hCelebrationViewGfx = $hViewGfx
    Render_ConfigurePixelArtGraphics($hViewGfx, False)
    Render_RegisterDisposer("Celebration_DisposeLayers")
EndFunc

; Tables et chaises poussees au fond de la classe (issue #1375), dans le calque
; de la salle. Contexte de scene sur la salle de la fete : la table est celle de
; cette salle.
Func Celebration_DrawPushedFurniture($hGfx)
    Local $iRoomX = $g_tScene[$SCENE_ACTIVE_ROOM_X]
    Local $iRoomY = $g_tScene[$SCENE_ACTIVE_ROOM_Y]
    Local $iTableAsset = Render_GetClassroomTableAsset()
    For $i = 0 To UBound($CELEB_PUSHED_FURNITURE) - 1
        Local $iAsset = $ASSET_CHAIR_FLIP
        If $CELEB_PUSHED_FURNITURE[$i][0] = $CELEB_PUSHED_TABLE Then $iAsset = $iTableAsset
        Render_DrawAssetWorldToGraphics($hGfx, $iAsset, $iRoomX + $CELEB_PUSHED_FURNITURE[$i][1], _
                $iRoomY + $CELEB_PUSHED_FURNITURE[$i][2])
    Next
EndFunc

; Page autour, a la taille du buffer logique : cuite au premier dessin, et refaite
; si la taille ou l'ecran dessous change (fin du choix de skill, fenetre
; redimensionnee, issue #1451).
Func Celebration_EnsureChrome()
    Local $sKey = RenderOutGameUi_BuildLayoutCacheKey() & "|" & $g_iOutUiPageKind
    If $g_hCelebrationChromeBmp <> 0 And $g_sCelebrationChromeKey = $sKey Then Return
    If $g_hCelebrationChromeBmp <> 0 Then _GDIPlus_BitmapDispose($g_hCelebrationChromeBmp)
    Local $hChromeGfx = 0
    $g_hCelebrationChromeBmp = Render_CreateOffscreenBitmap($g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hChromeGfx)
    If $g_hCelebrationChromeBmp = 0 Then Return
    Render_ConfigurePixelArtGraphics($hChromeGfx, False)
    Celebration_DrawChrome($hChromeGfx)
    _GDIPlus_GraphicsDispose($hChromeGfx)
    $g_sCelebrationChromeKey = $sKey
EndFunc

; Page autour de la vue : fond, feuille, cadre de la zone de jeu, et les textes
; de la colonne de gauche.
Func Celebration_DrawChrome($hGfx)
    RenderOutGameUi_DrawBackground($hGfx)
    RenderOutGameUi_DrawPaper($hGfx)
    RenderOutGameUi_DrawFrame($hGfx)
    Local $iX = $OUT_UI_LEFT_X
    Local $iY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
    Local $iW = $OUT_UI_LEFT_W
    RenderOutGameUi_DrawTextFit($hGfx, L10n_Get("Celebration_Title"), $iX, $iY, $CELEB_TITLE_SIZE, $COLOR_BRAND_ORANGE, True, $iW, 40)
    RenderOutGameUi_DrawText($hGfx, L10n_Get("Celebration_Text"), $iX, $iY + 44, $CELEB_TEXT_SIZE, $COLOR_BRAND_TEAL, False, $iW, 120)
    RenderOutGameUi_DrawText($hGfx, L10n_Get("Celebration_Hint"), $iX, $iY + 170, $CELEB_TEXT_SIZE, $COLOR_BRAND_TEAL, True, $iW, 40)
EndFunc

Func Celebration_DisposeRoomPlanCaches()
    Render_DisposeRoomPlanOtherBackCache()
    Render_DisposeRoomPlanOtherCorridor1Cache()
    Render_DisposeRoomPlanRoom1Cache()
    Render_DisposeRoomPlanOtherCorridor2Cache()
    Render_DisposeRoomPlanRoom2Cache()
    Render_DisposeRoomPlanRoom3Cache()
    Render_DisposeRoomPlanRoom4Cache()
EndFunc

Func Celebration_DisposeLayers()
    If $g_hCelebrationViewGfx <> 0 Then _GDIPlus_GraphicsDispose($g_hCelebrationViewGfx)
    $g_hCelebrationViewGfx = 0
    If $g_hCelebrationViewBmp <> 0 Then _GDIPlus_BitmapDispose($g_hCelebrationViewBmp)
    $g_hCelebrationViewBmp = 0
    If $g_hCelebrationChromeBmp <> 0 Then _GDIPlus_BitmapDispose($g_hCelebrationChromeBmp)
    $g_hCelebrationChromeBmp = 0
    If $g_hCelebrationBgBmp <> 0 Then _GDIPlus_BitmapDispose($g_hCelebrationBgBmp)
    $g_hCelebrationBgBmp = 0
    If $g_hCelebrationFgBmp <> 0 Then _GDIPlus_BitmapDispose($g_hCelebrationFgBmp)
    $g_hCelebrationFgBmp = 0
EndFunc
