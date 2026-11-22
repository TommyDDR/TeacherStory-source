#include-once
#include "ChezSoiIconTipRules.au3"

; Écran « Chez soi » (issue #249).
; Vue read-only de la home (décor seul : ni James, ni glow, ni HUD) accompagnée
; de la liste des déblocages du joueur sous forme d'onglets :
;   - « Objets de collection » : texte d'accroche, cadre jaune des objets rares
;                                débloqués (rareté 3+) puis le reste des objets
;                                débloqués (US #783) ; un interrupteur affiche
;                                aussi les objets manquants en silhouette
;                                (issue #1394)
;   - « Compétences »          : grille des skills actifs + passifs (état possédé)
; Accessible via le bandeau supérieur (#247, entrée « Chez soi ») ; retour au jeu
; via l'entrée « Jouer ». Aucun input de jeu n'est pris pendant l'écran.

Global Enum _
        $CHEZ_SOI_TAB_COMPETENCES = 0, _
        $CHEZ_SOI_TAB_COLLECTION
; Défilement supplémentaire autorisé sous le bas du contenu.
Global Const $CHEZ_SOI_EXTRA_BOTTOM_SCROLL = 100
; Pas d'un cran de molette, en x1 (multiplie par le zoom de la page, #1407).
Global Const $CHEZ_SOI_WHEEL_STEP = 48
; Encarts a icones de la colonne de gauche (« Chapeaux », « Assistants »,
; issue #1267) : cadre jaune, titre, grille d'icones de 40 px.
Global Const $CHEZ_SOI_ICON_BLOCK_PAD = 10
Global Const $CHEZ_SOI_ICON_BLOCK_ICON = 40
Global Const $CHEZ_SOI_ICON_BLOCK_ICON_GAP = 6
Global Const $CHEZ_SOI_ICON_BLOCK_TITLE_H = 16
Global Const $CHEZ_SOI_ICON_BLOCK_TITLE_GAP = 6
; Ecart vertical entre deux elements de la colonne de gauche.
Global Const $CHEZ_SOI_SIDEBAR_GAP = 18
; Nombre de cases de l'encart des assistants (roster complet).
Global Const $CHEZ_SOI_ASSISTANT_SLOTS = 8

; --- Onglets (US #783) -------------------------------------------------------
; Hauteur de la rangée d'onglets et marge intérieure du bloc bordé qui contient
; le contenu de l'onglet actif (et se prolonge derrière son titre).
Global Const $CHEZ_SOI_TAB_H = 30
Global Const $CHEZ_SOI_TAB_GAP = 8
Global Const $CHEZ_SOI_TAB_BOX_PAD = 10

; --- Onglet « Objets de collection » (US #783) -------------------------------
; Rareté minimale des objets présentés dans le cadre jaune ; le reste (0..2) est
; affiché sous le cadre.
Global Const $CHEZ_SOI_COLLECTION_RARE_MIN = 3
; Marge du cadre jaune sur les bords de la page de l'onglet.
Global Const $CHEZ_SOI_COLLECTION_FRAME_MARGIN = 5
; Marge des objets par rapport aux bords de l'onglet (donc 10 px du cadre jaune).
Global Const $CHEZ_SOI_COLLECTION_ITEM_MARGIN = 15
; Marge haute / basse des objets à l'intérieur du cadre jaune.
Global Const $CHEZ_SOI_COLLECTION_FRAME_PAD_V = 10
; Écart entre deux objets d'une ligne, et entre deux lignes.
Global Const $CHEZ_SOI_COLLECTION_ITEM_GAP = 10
; Écart sous le texte d'accroche, puis sous le cadre jaune.
Global Const $CHEZ_SOI_COLLECTION_INTRO_GAP = 10
Global Const $CHEZ_SOI_COLLECTION_FRAME_GAP = 5
; Rendu du texte d'accroche (taille de police et interligne).
Global Const $CHEZ_SOI_COLLECTION_INTRO_FONT = 10
Global Const $CHEZ_SOI_COLLECTION_INTRO_LINE_H = 18
; Titre « Objets rares » en haut du cadre jaune, et écart sous lui avant la
; première ligne d'objets.
Global Const $CHEZ_SOI_COLLECTION_TITLE_FONT = 11
Global Const $CHEZ_SOI_COLLECTION_TITLE_H = 16
Global Const $CHEZ_SOI_COLLECTION_TITLE_GAP = 15
; Interrupteur « Afficher les objets manquants » sous l'accroche (issue #1394) :
; glissiere pixel art dessinee sur une grille de « gros pixels » de
; $CHEZ_SOI_TOGGLE_PX px, coins coupes, curseur a gauche (off) ou a droite (on).
Global Const $CHEZ_SOI_TOGGLE_PX = 2
Global Const $CHEZ_SOI_TOGGLE_W = 16 * $CHEZ_SOI_TOGGLE_PX
Global Const $CHEZ_SOI_TOGGLE_H = 8 * $CHEZ_SOI_TOGGLE_PX
Global Const $CHEZ_SOI_TOGGLE_LABEL_GAP = 8
Global Const $CHEZ_SOI_TOGGLE_LABEL_FONT = 10
; Ecart sous la ligne de l'interrupteur, avant les objets.
Global Const $CHEZ_SOI_TOGGLE_GAP = 10
; Couleur unie des silhouettes d'objets manquants (gris clair).
Global Const $CHEZ_SOI_COLLECTION_SILHOUETTE_COLOR = 0xFFCFCFCF
; Glow de l'objet force en mode debug (issue #1403) : couleur et rayon (px page).
Global Const $CHEZ_SOI_FORCED_ITEM_GLOW_RGB = $CLASS_OBJECT_HOVER_GLOW_COLOR_RGB
Global Const $CHEZ_SOI_FORCED_ITEM_GLOW_RADIUS = 2
; Cle app_settings de l'interrupteur (1 = silhouettes affichees).
Global Const $CHEZ_SOI_SETTING_SHOW_MISSING = "chezsoi_collection_missing"

; Cle du dernier onglet ouvert dans app_settings (US #783) : l'ecran rouvre sur
; l'onglet quitte, et sur « Objets de collection » a la premiere visite.
Global Const $CHEZ_SOI_SETTING_TAB = "chezsoi_tab"

Global $g_bChezSoiActive = False
Global $g_iChezSoiTab = $CHEZ_SOI_TAB_COLLECTION
Global $g_hChezSoiHomeBitmap = 0
; Mode debug (F1) : toutes les competences s'affichent en « deja vu » et un clic
; sur une icone bascule son etat obtenu <-> vu (cf. ChezSoi_DebugToggleSkill).
Global $g_bChezSoiDebugMode = False
; Glow de l'objet force (issue #1403), construit pour l'objet
; $g_iChezSoiForcedGlowItem et rebati quand l'objet force change.
Global $g_hChezSoiForcedGlow = 0
Global $g_iChezSoiForcedGlowItem = -1
; Hit-rects des onglets (x, y, w, h), recalcules a chaque rendu.
Global $g_aChezSoiTabRects[2][4]
; Hit-rects des icones de la grille de competences, reconstruits a chaque rendu.
; Servent au survol (popup nom + description, issue #387) et, en mode debug, au
; clic de toggle obtenu/vu.
; Colonnes : x, y, w, h, type ($SKILL_CHOICE_TYPE_*), id, survolable
; (debloquee ou deja vue, US #910).
Global $g_aChezSoiSkillRects[0][7]
; Index dans $g_aChezSoiSkillRects de la competence survolee, ou -1.
Global $g_iChezSoiHoveredSkill = -1
; Hit-rects des objets de collection affiches (US #783), reconstruits a chaque
; rendu comme ceux de la grille. Colonnes : x, y, w, h, id d'objet, 1 si objet
; manquant dessine en silhouette (popup « ??? », issue #1394).
Global $g_aChezSoiCollectionRects[0][6]
; Silhouettes des objets manquants affichees (interrupteur, issue #1394), et
; hit-rect (x, y, w, h) de l'interrupteur et de son libelle, pose au rendu de
; l'onglet collection (largeur 0 sinon).
Global $g_bChezSoiShowMissing = False
Global $g_aChezSoiMissingToggleRect[1][4]
; Index dans $g_aChezSoiCollectionRects de l'objet survole, ou -1.
Global $g_iChezSoiHoveredItem = -1
; Case survolee des encarts « Chapeaux » / « Assistants » (issue #1396) :
; encart ($CHEZ_SOI_ICON_BLOCK_*) et case 0-based. Titre et texte de sa popup,
; construits une seule fois quand la case survolee change (le texte de la jauge
; d'assistant lit la base).
Global $g_iChezSoiHoveredIconBlock = $CHEZ_SOI_ICON_BLOCK_NONE
Global $g_iChezSoiHoveredIconSlot = -1
Global $g_sChezSoiIconTipTitle = ""
Global $g_sChezSoiIconTipBody = ""
; Hauteur memoisee de l'onglet collection : ChezSoi_GetContentBottom est appelee a
; chaque frame (avant le test de cache de page) et la mise en page mesure le texte
; enroule puis la taille de chaque image. Le resultat ne change qu'avec la largeur
; ou le nombre d'objets debloques : on le signe avec ces deux valeurs.
Global $g_iChezSoiCollectionHeightCache = -1
Global $g_sChezSoiCollectionHeightSig = ""
; Cache de la popup de survol (issue #387). Re-rendre la popup chaque frame
; (parse markup + enroulement + un dessin GDI+ par mot/icone) faisait chuter les
; FPS tant qu'une popup etait affichee. On la rend une seule fois dans un bitmap
; overlay plein ecran (transparent), reconstruit seulement quand la cle change
; (competence survolee + position d'ancrage), puis re-blitte chaque frame.
Global $g_hChezSoiPopupCache = 0
Global $g_hChezSoiPopupCacheGfx = 0
Global $g_sChezSoiPopupCacheKey = ""
Global $g_iChezSoiPopupCacheW = 0
Global $g_iChezSoiPopupCacheH = 0
; Cache de rendu plein ecran (l'ecran est statique tant que rien ne change) :
; on ne reconstruit le bitmap que lorsque la cle d'invalidation change, sinon on
; se contente de re-blitter le cache. Cf. RenderOutGameUi_DrawCachedLayer.
Global $g_hChezSoiPageCache = 0
Global $g_hChezSoiPageCacheGfx = 0
Global $g_sChezSoiCacheKey = ""
Global $g_iChezSoiCacheW = 0
Global $g_iChezSoiCacheH = 0
; Defilement vertical : le home est rendu a sa taille native (680x390), donc le
; contenu depasse la zone papier et doit pouvoir defiler.
Global $g_iChezSoiScrollY = 0
Global $g_iChezSoiMaxScrollY = 0

; Memoisation du compte de competences possedees (issue #381). ChezSoi_BuildCacheKey
; est appelee chaque frame (avant le test de cache) et appelait
; ChezSoi_GetCompetenceOwned, un scan O(actifs x choix + passifs x choix) qui
; grandit a chaque deblocage : la frame de l'ecran "Chez soi" devenait quadratique
; en nombre de skills. On memoise le resultat, signe par (nombre de lignes de choix,
; niveau du prof) — les deux seuls leviers qui changent le compte possede.
Global $g_iChezSoiOwnedCache = -1
Global $g_sChezSoiOwnedCacheSig = ""

Func ChezSoi_IsActive()
    Return $g_bChezSoiActive
EndFunc

; Dernier onglet ouvert, lu dans app_settings. On compare la valeur brute plutot
; que de l'Int() : une cle absente ou vide vaudrait 0, soit l'onglet Competences,
; alors que le defaut attendu est « Objets de collection » (US #783).
Func ChezSoi_LoadTab()
    If Save_GetSetting($CHEZ_SOI_SETTING_TAB, "") == String($CHEZ_SOI_TAB_COMPETENCES) Then
        Return $CHEZ_SOI_TAB_COMPETENCES
    EndIf
    Return $CHEZ_SOI_TAB_COLLECTION
EndFunc

; Bascule d'onglet + persistance immediate du choix.
Func ChezSoi_SetTab($iTab)
    If $g_iChezSoiTab = $iTab Then
        Return
    EndIf
    $g_iChezSoiTab = $iTab
    Save_SetSetting($CHEZ_SOI_SETTING_TAB, $iTab)
EndFunc

; Interrupteur des silhouettes (issue #1394) : eteint par defaut, persiste dans
; app_settings comme l'onglet.
Func ChezSoi_LoadShowMissing()
    Return (Save_GetSetting($CHEZ_SOI_SETTING_SHOW_MISSING, "0") == "1")
EndFunc

Func ChezSoi_ToggleShowMissing()
    $g_bChezSoiShowMissing = Not $g_bChezSoiShowMissing
    Save_SetSetting($CHEZ_SOI_SETTING_SHOW_MISSING, ($g_bChezSoiShowMissing ? "1" : "0"))
    ; La liste change : les hit-rects d'objets seront reposes au prochain rendu.
    $g_iChezSoiHoveredItem = -1
EndFunc

Func ChezSoi_Enter()
    If $g_bChezSoiActive Then
        Return
    EndIf
    ChezSoi_BuildHomeBitmap()
    $g_iChezSoiTab = ChezSoi_LoadTab()
    $g_bChezSoiShowMissing = ChezSoi_LoadShowMissing()
    $g_iChezSoiScrollY = 0
    $g_bChezSoiDebugMode = False
    $g_sChezSoiCacheKey = ""
    ; Repart d'un compte possede neuf : evite une collision de signature entre
    ; deux sauvegardes (meme nombre de choix + meme niveau, skills differents).
    $g_iChezSoiOwnedCache = -1
    $g_sChezSoiOwnedCacheSig = ""
    ; Idem pour la hauteur memoisee de l'onglet collection (US #783).
    $g_iChezSoiCollectionHeightCache = -1
    $g_sChezSoiCollectionHeightSig = ""
    $g_iChezSoiHoveredSkill = -1
    $g_iChezSoiHoveredItem = -1
    ChezSoi_ClearIconBlockHover()
    $g_bChezSoiActive = True
EndFunc

Func ChezSoi_Exit()
    If Not $g_bChezSoiActive Then
        Return
    EndIf
    $g_bChezSoiActive = False
    $g_bChezSoiDebugMode = False
    $g_iChezSoiHoveredSkill = -1
    $g_iChezSoiHoveredItem = -1
    ChezSoi_ClearIconBlockHover()
    If $g_hChezSoiHomeBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hChezSoiHomeBitmap)
        $g_hChezSoiHomeBitmap = 0
    EndIf
    ChezSoi_DisposePageCache()
    ChezSoi_DisposePopupCache()
    ChezSoi_DisposeForcedGlow()
EndFunc

; Libere le bitmap de cache plein ecran (a la sortie de l'ecran).
Func ChezSoi_DisposePageCache()
    If $g_hChezSoiPageCacheGfx <> 0 Then
        _GDIPlus_GraphicsDispose($g_hChezSoiPageCacheGfx)
        $g_hChezSoiPageCacheGfx = 0
    EndIf
    If $g_hChezSoiPageCache <> 0 Then
        _GDIPlus_BitmapDispose($g_hChezSoiPageCache)
        $g_hChezSoiPageCache = 0
    EndIf
    $g_iChezSoiCacheW = 0
    $g_iChezSoiCacheH = 0
    $g_sChezSoiCacheKey = ""
EndFunc

; === Mode debug (F1) ========================================================

; Bascule le mode debug. Appelé par la touche F1 quand l'écran Chez soi est
; actif (cf. Input_Handle). Onglet Compétences : clic = obtenu <-> vu. Onglet
; collection (issue #1403) : tout le catalogue s'affiche, clic gauche = possédé
; <-> manquant, clic droit = prochain objet obtenu (cf. ChezSoi_HandleRightClick).
Func ChezSoi_ToggleDebugMode()
    If Not $g_bChezSoiActive Then
        Return
    EndIf
    $g_bChezSoiDebugMode = Not $g_bChezSoiDebugMode
EndFunc

; Bascule l'état obtenu <-> vu d'une compétence (débug). On manipule directement
; la table des choix $g_aSkillChoices : ajout d'une ligne « chosen » synthétique
; pour débloquer, retrait de la (des) ligne(s) chosen pour reverrouiller.
Func ChezSoi_DebugToggleSkill($sType, $iSkillId)
    Local $bOwned = ChezSoi_DebugIsSkillOwned($sType, $iSkillId)
    ChezSoi_DebugSetSkillState($sType, $iSkillId, Not $bOwned)

    SkillChoice_SaveToDb()
    SkillChoice_InvalidatePassiveCache()
    Render_InvalidateHudCache()
EndFunc

; Ctrl+clic en F1 : bascule tous les skills du meme type que celui clique.
; La direction est donnee par l'etat du skill clique : s'il est obtenu, on bloque
; tout le type, sinon on le debloque. Sauvegarde et invalidation du cache HUD une
; seule fois apres l'operation de masse.
Func ChezSoi_DebugToggleSkillType($sType, $iClickedSkillId)
    Local $bWantOwned = Not ChezSoi_DebugIsSkillOwned($sType, $iClickedSkillId)

    If $sType = $SKILL_CHOICE_TYPE_PASSIVE Then
        SkillChoice_EnsurePassiveDefs()
        For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
            ChezSoi_DebugSetSkillState($sType, Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID]), $bWantOwned)
        Next
    Else
        SkillChoice_EnsureGridActives()
        For $i = 0 To UBound($g_aSkillChoiceGridActives) - 1
            ChezSoi_DebugSetSkillState($sType, Int($g_aSkillChoiceGridActives[$i]), $bWantOwned)
        Next
    EndIf

    SkillChoice_SaveToDb()
    SkillChoice_InvalidatePassiveCache()
    Render_InvalidateHudCache()
EndFunc

Func ChezSoi_DebugIsSkillOwned($sType, $iSkillId)
    If $sType = $SKILL_CHOICE_TYPE_PASSIVE Then
        Return SkillChoice_IsPassiveSkillOwned($iSkillId)
    EndIf
    Return SkillChoice_IsActiveSkillChosen($iSkillId)
EndFunc

; Applique l'etat obtenu/non-obtenu d'un skill sans sauvegarder ni invalider le
; cache (l'appelant s'en charge une fois, y compris pour les operations de masse).
Func ChezSoi_DebugSetSkillState($sType, $iSkillId, $bWantOwned)
    Local $bOwned = ChezSoi_DebugIsSkillOwned($sType, $iSkillId)
    If $bOwned = $bWantOwned Then
        Return
    EndIf

    If Not $bWantOwned Then
        ChezSoi_DebugRemoveChosen($sType, $iSkillId)
    Else
        ; Ligne synthétique : level 0, pas de propositions, choisie d'office.
        Local $iN = UBound($g_aSkillChoices)
        ReDim $g_aSkillChoices[$iN + 1][$SKILL_CHOICE_MAX]
        $g_aSkillChoices[$iN][$SKILL_CHOICE_LEVEL] = 0
        $g_aSkillChoices[$iN][$SKILL_CHOICE_TYPE] = $sType
        $g_aSkillChoices[$iN][$SKILL_CHOICE_PROPOSALS] = ""
        $g_aSkillChoices[$iN][$SKILL_CHOICE_CHOSEN] = Int($iSkillId)
        If $sType = $SKILL_CHOICE_TYPE_PASSIVE Then
            SkillChoice_ApplyImmediatePassiveEffect($iSkillId)
        EndIf
    EndIf
EndFunc

; Retire toutes les lignes de choix marquant $iSkillId comme choisi pour ce type.
Func ChezSoi_DebugRemoveChosen($sType, $iSkillId)
    Local $iCount = UBound($g_aSkillChoices)
    Local $aKept[$iCount][$SKILL_CHOICE_MAX]
    Local $iKept = 0
    For $i = 0 To $iCount - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] = $sType And _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iSkillId) Then
            ContinueLoop
        EndIf
        For $j = 0 To $SKILL_CHOICE_MAX - 1
            $aKept[$iKept][$j] = $g_aSkillChoices[$i][$j]
        Next
        $iKept += 1
    Next
    ReDim $aKept[$iKept][$SKILL_CHOICE_MAX]
    $g_aSkillChoices = $aKept
EndFunc

; === Capture read-only de la home ==========================================
; Rend une fois la pièce home (décor uniquement) dans un bitmap reutilise chaque
; frame. On bascule temporairement le contexte de scène en home (sans les effets
; de bord de Scene_SetActiveScene) puis on restaure l'état exact.
Func ChezSoi_BuildHomeBitmap()
    If $g_hChezSoiHomeBitmap <> 0 Then
        _GDIPlus_BitmapDispose($g_hChezSoiHomeBitmap)
        $g_hChezSoiHomeBitmap = 0
    EndIf

    Local $tSceneSave = $g_tScene
    Local $tCameraSave = $g_tCamera
    Local $hSaveGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iSaveW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iSaveH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iSaveWorldViewH = $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    ; Contexte home manuel (pas de Scene_SetActiveScene : il muterait la mission).
    Scene_ApplyHomeLayout($g_tScene)
    Scene_SyncCameraWorldBounds()

    Local $hGfx = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hGfx)
    If $hBitmap = 0 Then
        $g_tScene = $tSceneSave
        $g_tCamera = $tCameraSave
        Return
    EndIf
    ; Pas de Clear : le rendu monde qui suit repeint toute la surface.
    Render_ConfigurePixelArtGraphics($hGfx, False)

    ; Rediriger le rendu monde vers le bitmap (mêmes dimensions que la game-view).
    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hGfx
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $GAME_VIEW_HEIGHT
    $g_tEngine[$ENGINE_GAME_VIEW_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($g_tEngine[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)

    ; Caméra : cadrage « repos » centré sur la pièce (cf. Camera_Update).
    Local $iViewWidth = $GAME_VIEW_WIDTH
    Local $iMaxCameraX = $g_tCamera[$CAMERA_WORLD_WIDTH] - Int($iViewWidth / $WORLD_RENDER_SCALE)
    Local $iMaxCameraY = $g_tCamera[$CAMERA_WORLD_HEIGHT] - $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]
    If $iMaxCameraX < 0 Then $iMaxCameraX = 0
    If $iMaxCameraY < 0 Then $iMaxCameraY = 0
    Local $iCamX = $g_tScene[$SCENE_ROOM_CENTER_X] - Int(($iViewWidth / $WORLD_RENDER_SCALE) / 2) + 12
    Local $iCamY = $g_tScene[$SCENE_ROOM_CENTER_Y] - Int($g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] / 2) - 21
    If $iCamX < 0 Then $iCamX = 0
    If $iCamX > $iMaxCameraX Then $iCamX = $iMaxCameraX
    If $iCamY < 0 Then $iCamY = 0
    If $iCamY > $iMaxCameraY Then $iCamY = $iMaxCameraY
    $g_tCamera[$CAMERA_X] = $iCamX
    $g_tCamera[$CAMERA_Y] = $iCamY
    $g_tCamera[$CAMERA_TARGET_X] = $iCamX
    $g_tCamera[$CAMERA_TARGET_Y] = $iCamY
    $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = 0
    $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = 0

    ChezSoi_DrawHomeRoomToGraphics($hGfx)

    ; Restauration de l'état moteur / scène / caméra.
    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hSaveGfx
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iSaveW
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iSaveH
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = $iSaveWorldViewH
    $g_tScene = $tSceneSave
    $g_tCamera = $tCameraSave
    RenderOutGameUi_UpdateLayout()

    _GDIPlus_GraphicsDispose($hGfx)
    $g_hChezSoiHomeBitmap = $hBitmap
EndFunc

; Décor home complet sans James, sans glow, sans HUD. Reprend les mêmes assets et
; offsets que RenderHome.au3 (DrawHomeToGraphics / DrawHomeInteractiveGlows /
; DrawHomeSdbWallToGraphics / DrawHomeFrontLayerToGraphics), glows omis.
Func ChezSoi_DrawHomeRoomToGraphics($hGraphics)
    Local $hBG = Render_CreateSolidBrush($COLOR_DARK_NAVY)
    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBG)
    _GDIPlus_BrushDispose($hBG)

    ; Base de la pièce.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_1, $HOME_RENDER_X + 8, $HOME_RENDER_Y + 5)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_SOL_CHAMBRE, HomeDeco_GetAsset($HOMEDECO_SOL_CHAMBRE), $HOME_RENDER_X, $HOME_RENDER_Y)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_SOL_SDB, HomeDeco_GetAsset($HOMEDECO_SOL_SDB), $HOME_RENDER_X - 26, $HOME_RENDER_Y + 54)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetMurFondAsset(), $HOME_RENDER_X - 2, $HOME_RENDER_Y - 24)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_CHAMBRE, HomeDeco_GetAsset($HOMEDECO_MUR_CHAMBRE), $HOME_RENDER_X + 2, $HOME_RENDER_Y - 20)
    ; Tous les cadres, celui cache derriere la pile de papier compris : la pile
    ; reste toujours dessinee par-dessus ici (issue #1373).
    Render_DrawHomeValeurFrameToGraphics($hGraphics, True)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_CHEVET, $HOME_RENDER_X + 65, $HOME_RENDER_Y - 6)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2_FLIP, $HOME_RENDER_X + $HOME_PAPER_PILE_OFFSET_X, $HOME_RENDER_Y + $HOME_PAPER_PILE_OFFSET_Y)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 8)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_LIT), $HOME_RENDER_X + 41, $HOME_RENDER_Y - 7)

    ; Mobilier (canapé, table basse, ordinateur) sans les glows.
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_CANAPE, HomeDeco_GetCanapeAsset(), $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    If HomeDeco_CanapeHasSuper() Then
        HomeDeco_DrawAsset($hGraphics, $HOMEDECO_CANAPE, $ASSET_HOME_CANAP_SUPER, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    EndIf
    Render_DrawHomeCoffeeTableToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8)

    ; Bureau + salle de bain (mur SDB) sans glow.
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $HOME_RENDER_X + 93, $HOME_RENDER_Y + 51)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_FLIP, $HOME_RENDER_X + 95, $HOME_RENDER_Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF_FLIP, $HOME_RENDER_X + 101, $HOME_RENDER_Y + 56)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + 61)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 62)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetSdbMurAsset(), $HOME_SDB_MUR_RENDER_X, $HOME_SDB_MUR_RENDER_Y)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_SDB, HomeDeco_GetSdbWallpaperAsset(), $HOME_SDB_MUR_RENDER_X + 1, $HOME_SDB_MUR_RENDER_Y + 19)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_WC), $HOME_RENDER_X + 157, $HOME_RENDER_Y + 60)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_LAVABO), $HOME_RENDER_X + 36, $HOME_RENDER_Y + 46)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_BAIGNOIRE), $HOME_RENDER_X - 13, $HOME_RENDER_Y + 48)

    ; Couche avant.
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetSdbMurExtAsset(), $HOME_SDB_MUR_EXT_RENDER_X, $HOME_SDB_MUR_EXT_RENDER_Y)
EndFunc

; === Données de déblocage ===================================================

Func ChezSoi_GetCompetenceTotal()
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()
    Return UBound($g_aSkillChoiceGridActives) + UBound($g_aPassiveSkillDefs)
EndFunc

Func ChezSoi_GetCompetenceOwned()
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()

    ; Signature O(1) : le compte possede ne change qu'a un deblocage (ajout/retrait
    ; d'une ligne de choix -> UBound varie) ou a une montee de niveau (unlocks de
    ; type LEVEL -> $SCENE_PROF_LEVEL varie). Tant qu'elle est stable, on renvoie
    ; le compte memoise sans rejouer le scan O(N^2).
    Local $sSig = UBound($g_aSkillChoices) & "|" & Int($g_tScene[$SCENE_PROF_LEVEL])
    If $g_iChezSoiOwnedCache >= 0 And $sSig == $g_sChezSoiOwnedCacheSig Then
        Return $g_iChezSoiOwnedCache
    EndIf

    Local $iOwned = 0
    For $i = 0 To UBound($g_aSkillChoiceGridActives) - 1
        If Skills_IsUnlocked(Int($g_aSkillChoiceGridActives[$i])) Then
            $iOwned += 1
        EndIf
    Next
    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        If SkillChoice_IsPassiveSkillOwned(Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID])) Then
            $iOwned += 1
        EndIf
    Next

    $g_iChezSoiOwnedCache = $iOwned
    $g_sChezSoiOwnedCacheSig = $sSig
    Return $iOwned
EndFunc

; Nombre d'objets de collection debloques : la vraie collection du joueur
; ($g_mCollectionItemUnlocked, US #745), pas les 8 emplacements historiques de
; $g_aProfCollectibles que ce compteur lisait jusqu'ici (US #783).
Func ChezSoi_GetCollectionOwned()
    Return UBound(MapKeys($g_mCollectionItemUnlocked))
EndFunc

; === Rendu de l'écran =======================================================

; Mise en page commune (mesure + dessin) : positions en coordonnées « page »
; (y=0 = haut de l'écran), identiques que l'on mesure ou que l'on dessine.
Func ChezSoi_GetLayout(ByRef $iInnerX, ByRef $iInnerW, ByRef $iSidebarW, ByRef $iHomeX, ByRef $iBaseY)
    Local $iPad = 16
    ; La sidebar est calee sur la colonne de gauche de l'ecran "Jouer" (reference,
    ; issue #393) : meme X, meme largeur, meme Y de depart que le bloc XP du hub,
    ; pour que le bloc XP et le bouton "Grandes vacances" tombent exactement au
    ; meme endroit et a la meme taille (cf. ChezSoi_DrawSidebar).
    $iInnerX = $OUT_UI_LEFT_X
    $iInnerW = $OUT_UI_PAPER_W - (2 * $iPad)
    $iBaseY = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
    $iSidebarW = $OUT_UI_LEFT_W
    $iHomeX = $iInnerX + $iSidebarW + 18
EndFunc

; Haut du contenu, sous la rangee d'onglets : le bloc borde commence au bas des
; onglets, le contenu est en retrait de la marge interieure du bloc (US #783).
Func ChezSoi_GetTabContentY($iTabsY)
    Return $iTabsY + $CHEZ_SOI_TAB_H + $CHEZ_SOI_TAB_BOX_PAD
EndFunc

; Hauteur du contenu de l'onglet actif (hors bloc borde). Mesure partagee par le
; calcul du defilement et par le rendu, pour que le cadre colle au contenu.
Func ChezSoi_GetTabContentHeight($hGfx, $iX, $iContentY, $iW)
    If $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES Then
        Return ChezSoi_GetCompetenceGridHeight($iW - (2 * $CHEZ_SOI_TAB_BOX_PAD))
    EndIf
    ; Onglet collection : hauteur mesuree par la meme mise en page que le rendu
    ; (passe sans dessin), sinon le defilement ne suivrait pas la liste (#783).
    Return ChezSoi_GetCollectionTabHeight($hGfx, $iX, $iContentY, $iW)
EndFunc

; Bas (coordonnees de base, x1) de la colonne home + onglets, partie agrandie
; par le zoom de la fenetre (issue #1340).
Func ChezSoi_GetZoneBottom()
    Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
    ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)
    Local $iHomeH = 24 + $GAME_VIEW_HEIGHT
    Local $iTabsY = $iBaseY + $iHomeH + 16
    Local $iContentY = ChezSoi_GetTabContentY($iTabsY)
    ; La colonne onglets/contenu fait la largeur de la zone de jeu.
    Local $iContentH = ChezSoi_GetTabContentHeight($g_tEngine[$ENGINE_LOGICAL_GFX], $iHomeX, $iContentY, $GAME_VIEW_WIDTH)
    Return $iContentY + $iContentH + $CHEZ_SOI_TAB_BOX_PAD + 16
EndFunc

; Bas absolu (en coordonnées page) du contenu de l'onglet actif.
Func ChezSoi_GetContentBottom()
    Local $iBottom = ZoomedPage_ToPageY(ChezSoi_GetZoneBottom())
    ; La colonne de gauche (encarts Chapeaux et Assistants, #1267) peut descendre
    ; plus bas que l'onglet actif : le bas de page suit la plus longue des deux.
    Local $iSidebarBottom = ChezSoi_GetSidebarBottom() + 16
    If $iSidebarBottom > $iBottom Then $iBottom = $iSidebarBottom
    Return $iBottom
EndFunc

; Rendu identique à l'écran de choix de mission : le contenu est dessiné dans un
; bitmap de page (plus haut que l'écran), dont on blitte la tranche visible selon
; le défilement, puis on dessine une scrollbar à droite.
; L'écran étant statique tant que rien ne change (cf. Game_Update qui ne simule
; rien), le résultat plein écran est mis en cache : on ne reconstruit le bitmap
; que lorsque la clé d'invalidation change, sinon on re-blitte simplement.
Func ChezSoi_Render()
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
    ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)

    Local $iContentBottom = ChezSoi_GetContentBottom()
    ; On autorise $CHEZ_SOI_EXTRA_BOTTOM_SCROLL px de défilement sous le contenu.
    Local $iPageH = $iContentBottom + $CHEZ_SOI_EXTRA_BOTTOM_SCROLL
    If $iPageH < $iLogicalH Then $iPageH = $iLogicalH

    $g_iChezSoiMaxScrollY = $iPageH - $iLogicalH
    If $g_iChezSoiMaxScrollY < 0 Then $g_iChezSoiMaxScrollY = 0
    ChezSoi_ClampScroll()

    ChezSoi_EnsurePageCache($iLogicalW, $iLogicalH)
    Local $sKey = ChezSoi_BuildCacheKey()

    ; Cache valide et inchangé : on re-blitte sans rien reconstruire. Les hit-rects
    ; (onglets, bandeau, grille) restent valides car le scroll fait partie de la clé.
    If $g_hChezSoiPageCache <> 0 And $sKey == $g_sChezSoiCacheKey Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hChezSoiPageCache, 0, 0, $iLogicalW, $iLogicalH)
        RenderOutGameUi_DrawTopBar($hGfx, -$g_iChezSoiScrollY)
        Return
    EndIf

    ; Cible de rendu : le cache si disponible, sinon directement l'écran (secours).
    Local $hDst = ($g_hChezSoiPageCacheGfx <> 0) ? $g_hChezSoiPageCacheGfx : $hGfx

    _GDIPlus_GraphicsClear($hDst, $BG_COLOR)
    ; Fond + décorations : fixes derrière la page défilante.
    RenderOutGameUi_DrawBackground($hDst)

    ; Page defilante : bitmap en x1, dessin direct decale du defilement en zoom
    ; (issue #1340).
    Local $hPageGfx = ZoomedPage_BeginPage($hDst, $iPageH, $g_iChezSoiScrollY)
    If $hPageGfx = 0 Then
        Return
    EndIf

    ; Papier étendu à la hauteur du contenu.
    RenderOutGameUi_DrawSheet($hPageGfx, $OUT_UI_PAPER_Y, $iContentBottom - $OUT_UI_PAPER_Y)

    ; Le bandeau supérieur n'est plus dessiné dans le bitmap de page mis en cache :
    ; il est composé en overlay (offset -scrollY) après le blit pour que son survol
    ; ne reconstruise plus toute la page (issue #421).
    ChezSoi_DrawSidebar($hPageGfx, $iInnerX, $iBaseY, $iSidebarW)

    ; Home, onglets et contenu : partie agrandie par le zoom de la fenetre (issue
    ; #1340), dessinee en x1 dans son calque.
    Local $hZoneGfx = ZoomedPage_BeginZone($hPageGfx, $iBaseY, ChezSoi_GetZoneBottom(), $g_iChezSoiScrollY, True)
    Local $iHomeH = ChezSoi_DrawHomePanel($hZoneGfx, $iHomeX, $iBaseY)

    ; Onglets + contenu : alignés sous le home, à la largeur de la zone de jeu. Le
    ; bloc bordé est peint par ChezSoi_DrawTabs, donc avant le contenu.
    Local $iTabsY = $iBaseY + $iHomeH + 16
    Local $iContentY = ChezSoi_GetTabContentY($iTabsY)
    Local $iContentH = ChezSoi_GetTabContentHeight($hZoneGfx, $iHomeX, $iContentY, $GAME_VIEW_WIDTH)
    ChezSoi_DrawTabs($hZoneGfx, $iHomeX, $iTabsY, $GAME_VIEW_WIDTH, $iContentH)
    ; Interrupteur des silhouettes : repose seulement par l'onglet collection.
    $g_aChezSoiMissingToggleRect[0][2] = 0
    $g_aChezSoiMissingToggleRect[0][3] = 0

    If $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES Then
        ; La grille respecte la marge interieure du bloc ; les objets de collection
        ; ont leurs propres marges, comptees depuis la bordure (US #783).
        ChezSoi_DrawCompetenceGrid($hZoneGfx, $iHomeX + $CHEZ_SOI_TAB_BOX_PAD, $iContentY, $GAME_VIEW_WIDTH - (2 * $CHEZ_SOI_TAB_BOX_PAD))
    Else
        ChezSoi_LayoutCollectionTab($hZoneGfx, $iHomeX, $iContentY, $GAME_VIEW_WIDTH, True)
    EndIf
    ZoomedPage_EndZone($hPageGfx)

    ; Blit de la tranche visible (comme RenderOutGameUi_DrawMissionChoicePage).
    ZoomedPage_EndPage($hDst)

    ; Hit-rects de la partie agrandie : coordonnees de base -> page (issue #1340).
    ZoomedPage_ScaleRectCols($g_aChezSoiTabRects, 0, 1, 2, 3)
    ZoomedPage_ScaleRectCols($g_aChezSoiSkillRects, 0, 1, 2, 3)
    ZoomedPage_ScaleRectCols($g_aChezSoiCollectionRects, 0, 1, 2, 3)
    ZoomedPage_ScaleRectCols($g_aChezSoiMissingToggleRect, 0, 1, 2, 3)

    ; Les hit-rects (onglets + bandeau) passent en coordonnées écran.
    For $i = 0 To 1
        $g_aChezSoiTabRects[$i][1] = Int($g_aChezSoiTabRects[$i][1]) - $g_iChezSoiScrollY
    Next
    ; Idem pour la zone de survol du bloc XP enregistrée par DrawTopStatusAt
    ; (en coords page) : la popup d'expérience est testée en coords écran.
    $g_iOutUiXpRectY = Int($g_iOutUiXpRectY) - $g_iChezSoiScrollY
    ; Idem pour la zone de l'icone de grade (issue #419).
    $g_iOutUiGradeRectY = Int($g_iOutUiGradeRectY) - $g_iChezSoiScrollY
    ; Idem pour la zone du bouton « Grandes vacances » (issue #389).
    $g_iOutUiSeasonBreakY = Int($g_iOutUiSeasonBreakY) - $g_iChezSoiScrollY
    ; Les hit-rects du bandeau sont poses par l'overlay ChezSoi_DrawTopBarOverlay
    ; (avec son propre offset de scroll), plus besoin de les reajuster ici (#421).
    ; Idem pour les icones de la grille (survol + debug) : page -> ecran.
    For $i = 0 To UBound($g_aChezSoiSkillRects) - 1
        $g_aChezSoiSkillRects[$i][1] = Int($g_aChezSoiSkillRects[$i][1]) - $g_iChezSoiScrollY
    Next
    ; Idem pour les objets de collection (survol -> popup, US #783).
    For $i = 0 To UBound($g_aChezSoiCollectionRects) - 1
        $g_aChezSoiCollectionRects[$i][1] = Int($g_aChezSoiCollectionRects[$i][1]) - $g_iChezSoiScrollY
    Next
    ; Idem pour l'interrupteur des silhouettes (issue #1394).
    $g_aChezSoiMissingToggleRect[0][1] = Int($g_aChezSoiMissingToggleRect[0][1]) - $g_iChezSoiScrollY

    ChezSoi_DrawScrollBar($hDst)

    $g_sChezSoiCacheKey = $sKey
    If $g_hChezSoiPageCache <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hChezSoiPageCache, 0, 0, $iLogicalW, $iLogicalH)
    EndIf
    ; Bandeau dessine en overlay (hors cache de page) decale du scroll : defile
    ; avec le contenu sans reconstruire la page au survol (issue #421).
    RenderOutGameUi_DrawTopBar($hGfx, -$g_iChezSoiScrollY)
EndFunc

; Met a jour le survol du bloc XP (zone enregistree par DrawTopStatusAt, repassee
; en coords ecran par ChezSoi_Render). A appeler depuis le handler souris.
Func ChezSoi_UpdateXpHover($iMouseX, $iMouseY)
    If ChezSoi_IsActive() Then
        $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredSeasonBreak = RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY)
    Else
        $g_iOutUiHoveredXp = 0
        $g_iOutUiHoveredGrade = 0
        $g_iOutUiHoveredSeasonBreak = 0
    EndIf
EndFunc

; Popup d'experience au survol, dessinee hors cache plein ecran (comme le bilan,
; cf. MissionEnd_DrawXpPopup) : le cache est re-blitte chaque frame, le survol se
; rafraichit donc seul sans invalider la cle de cache.
Func ChezSoi_DrawXpPopup($hGraphics)
    If Not ChezSoi_IsActive() Then
        Return
    EndIf
    RenderOutGameUi_DrawXpPopup($hGraphics)
    RenderOutGameUi_DrawGradePopup($hGraphics)
    RenderOutGameUi_DrawSeasonBreakPopup($hGraphics)
EndFunc

; Met a jour la competence survolee (popup nom + description, issue #387). On ne
; reagit qu'a l'onglet Competences et qu'aux icones marquees survolables, soit
; debloquees ou deja vues (US #910). Les hit-rects sont en coords ecran apres
; ChezSoi_Render. A appeler depuis le handler souris, comme ChezSoi_UpdateXpHover.
Func ChezSoi_UpdateSkillHover($iMouseX, $iMouseY)
    $g_iChezSoiHoveredSkill = -1
    If Not ChezSoi_IsActive() Or $g_iChezSoiTab <> $CHEZ_SOI_TAB_COMPETENCES Then
        Return
    EndIf
    For $i = 0 To UBound($g_aChezSoiSkillRects) - 1
        If Int($g_aChezSoiSkillRects[$i][6]) = 0 Then
            ContinueLoop
        EndIf
        Local $iSx = Int($g_aChezSoiSkillRects[$i][0])
        Local $iSy = Int($g_aChezSoiSkillRects[$i][1])
        Local $iSw = Int($g_aChezSoiSkillRects[$i][2])
        Local $iSh = Int($g_aChezSoiSkillRects[$i][3])
        If $iSw <= 0 Or $iSh <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iSx, $iSy, $iSx + $iSw, $iSy + $iSh) Then
            $g_iChezSoiHoveredSkill = $i
            Return
        EndIf
    Next
EndFunc

; Index dans $g_aChezSoiSkillRects de l'icone sous le point (coords ecran), ou -1.
Func ChezSoi_GetSkillRectAt($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aChezSoiSkillRects) - 1
        Local $iSx = Int($g_aChezSoiSkillRects[$i][0])
        Local $iSy = Int($g_aChezSoiSkillRects[$i][1])
        Local $iSw = Int($g_aChezSoiSkillRects[$i][2])
        Local $iSh = Int($g_aChezSoiSkillRects[$i][3])
        If $iSw <= 0 Or $iSh <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iSx, $iSy, $iSx + $iSw, $iSy + $iSh) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Recupere nom + description d'une competence (active ou passive), meme source de
; donnees que SkillChoice_DrawRow.
Func ChezSoi_GetSkillNameDesc($sType, $iSkillId, ByRef $sName, ByRef $sDesc)
    $sName = ""
    $sDesc = ""
    If $sType = $SKILL_CHOICE_TYPE_PASSIVE Then
        Local $iDefIndex = SkillChoice_GetPassiveDefIndex($iSkillId)
        If $iDefIndex >= 0 Then
            $sName = String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_NAME])
            $sDesc = String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_DESC])
        EndIf
    Else
        Local $iSkillIndex = Skills_GetIndexById($iSkillId)
        If $iSkillIndex >= 0 Then
            $sName = String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_NAME])
            $sDesc = Skills_ResolveDescValueTokens(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_DESC]))
        EndIf
    EndIf
EndFunc

; Popup au survol d'une competence debloquee ou deja vue (US #910) : nom en dore +
; description en blanc, au format markup couleur (meme rendu que la popup XP).
; Contenu identique dans les deux cas. Dessinee hors cache plein ecran (re-blittee
; chaque frame) : le survol se rafraichit sans invalider la cle.
Func ChezSoi_DrawSkillPopup($hGraphics)
    If Not ChezSoi_IsActive() Then
        Return
    EndIf
    If $g_iChezSoiHoveredSkill < 0 Or $g_iChezSoiHoveredSkill >= UBound($g_aChezSoiSkillRects) Then
        Return
    EndIf

    Local $sType = $g_aChezSoiSkillRects[$g_iChezSoiHoveredSkill][4]
    Local $iSkillId = Int($g_aChezSoiSkillRects[$g_iChezSoiHoveredSkill][5])
    Local $sName, $sDesc
    ChezSoi_GetSkillNameDesc($sType, $iSkillId, $sName, $sDesc)
    If $sName = "" And $sDesc = "" Then
        Return
    EndIf
    ; Passif obtenu, hors debug : etat et action du clic (issue #1392).
    Local $sToggle = ""
    If $sType = $SKILL_CHOICE_TYPE_PASSIVE And Not $g_bChezSoiDebugMode And SkillChoice_IsPassiveSkillOwned($iSkillId) Then
        $sToggle = SkillChoice_IsPassiveDisabled($iSkillId) ? L10n_Get("ChezSoi_PassiveDisabledHint") : L10n_Get("ChezSoi_PassiveEnabledHint")
        $sDesc &= @LF & $sToggle
    EndIf

    Local $iSx = Int($g_aChezSoiSkillRects[$g_iChezSoiHoveredSkill][0])
    Local $iSy = Int($g_aChezSoiSkillRects[$g_iChezSoiHoveredSkill][1])
    Local $iSw = Int($g_aChezSoiSkillRects[$g_iChezSoiHoveredSkill][2])
    Local $iAnchorX = $iSx + Int($iSw / 2)
    Local $iAnchorY = $iSy

    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    ChezSoi_EnsurePopupCache($iLogicalW, $iLogicalH)
    ; Secours (allocation echouee) : dessin direct, sans cache.
    If $g_hChezSoiPopupCache = 0 Or $g_hChezSoiPopupCacheGfx = 0 Then
        ChezSoi_RenderSkillPopupContent($hGraphics, $iAnchorX, $iAnchorY, $sName, $sDesc)
        Return
    EndIf

    ; Cle = competence + ancrage (le defilement deplace l'icone). Tant qu'elle est
    ; stable, on re-blitte l'overlay sans rejouer le rendu texte de la popup.
    Local $sKey = $sType & "#" & $iSkillId & "|" & $iAnchorX & "|" & $iAnchorY & "|" & $sToggle
    If $sKey <> $g_sChezSoiPopupCacheKey Then
        _GDIPlus_GraphicsClear($g_hChezSoiPopupCacheGfx, 0x00000000)
        ChezSoi_RenderSkillPopupContent($g_hChezSoiPopupCacheGfx, $iAnchorX, $iAnchorY, $sName, $sDesc)
        $g_sChezSoiPopupCacheKey = $sKey
    EndIf
    ; Popup a ancre (non-HUD) : compositee via PopupAnim pour le fade-in + montee
    ; 5px + fade-out (issue #581). Le cache plein ecran (emprunte) reste la source ;
    ; PopupAnim en conserve la reference pour compositer le fade-out apres le survol.
    PopupAnim_BlitBitmap($hGraphics, "chezsoi_skill", $g_hChezSoiPopupCache, 0, 0, False)
EndFunc

; Rendu effectif de la popup de competence (nom dore + description blanche, tokens
; icone parses, enroulement a 200px). Cible = le bitmap overlay (cache) ou, en
; secours, directement l'ecran.
Func ChezSoi_RenderSkillPopupContent($hGfx, $iAnchorX, $iAnchorY, $sName, $sDesc)
    Local $sContent = "[0xFFC400]" & $sName & @LF & "[0xFFFFFF]" & $sDesc
    Render_DrawSimpleHelperPopupToGraphics($hGfx, $iAnchorX, $iAnchorY, $sContent, _
            $COLOR_POPUP_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 200)
EndFunc

; Met a jour l'objet de collection survole (US #783). Meme principe que le survol
; des competences : hit-rects en coords ecran apres ChezSoi_Render, et on ne
; reagit que dans l'onglet collection. A appeler depuis le handler souris.
Func ChezSoi_UpdateCollectionHover($iMouseX, $iMouseY)
    $g_iChezSoiHoveredItem = -1
    If Not ChezSoi_IsActive() Or $g_iChezSoiTab <> $CHEZ_SOI_TAB_COLLECTION Then
        Return
    EndIf
    For $i = 0 To UBound($g_aChezSoiCollectionRects) - 1
        Local $iSx = Int($g_aChezSoiCollectionRects[$i][0])
        Local $iSy = Int($g_aChezSoiCollectionRects[$i][1])
        Local $iSw = Int($g_aChezSoiCollectionRects[$i][2])
        Local $iSh = Int($g_aChezSoiCollectionRects[$i][3])
        If $iSw <= 0 Or $iSh <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iSx, $iSy, $iSx + $iSw, $iSy + $iSh) Then
            $g_iChezSoiHoveredItem = $i
            Return
        EndIf
    Next
EndFunc

; Popup au survol d'un objet de collection : exactement celle du bilan de cours
; (nom, description, points d'assistant, cf. US #781), les points valant la
; rarete + 1 comme a la confiscation. Le cache overlay est partage avec la popup
; de competence (les deux onglets s'excluent, une seule popup a la fois) : la cle
; distingue les deux contenus.
Func ChezSoi_DrawCollectionPopup($hGraphics)
    If Not ChezSoi_IsActive() Then
        Return
    EndIf
    If $g_iChezSoiHoveredItem < 0 Or $g_iChezSoiHoveredItem >= UBound($g_aChezSoiCollectionRects) Then
        Return
    EndIf

    Local $iItemId = Int($g_aChezSoiCollectionRects[$g_iChezSoiHoveredItem][4])
    ; En mode debug (issue #1403), le vrai contenu meme pour un objet manquant.
    Local $bMissing = (Int($g_aChezSoiCollectionRects[$g_iChezSoiHoveredItem][5]) = 1) And Not $g_bChezSoiDebugMode
    Local $sText
    If $bMissing Then
        ; Silhouette (issue #1394) : nom et description caches, rarete seule.
        Local $mParams[]
        $mParams["rarity"] = L10n_Get(CollectionListRules_GetRarityKey( _
                CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_RARITY, 0), $COLLECTION_ITEM_RARITY_MAX))
        $sText = StringReplace(L10n_Get("ChezSoi_MissingItemTip", $mParams), "|", @LF)
    Else
        $sText = MissionEnd_BuildItemTipText($iItemId, CollectionItems_GetConfiscationPoints($iItemId))
    EndIf
    If $sText = "" Then
        Return
    EndIf

    Local $iSx = Int($g_aChezSoiCollectionRects[$g_iChezSoiHoveredItem][0])
    Local $iSy = Int($g_aChezSoiCollectionRects[$g_iChezSoiHoveredItem][1])
    Local $iSw = Int($g_aChezSoiCollectionRects[$g_iChezSoiHoveredItem][2])
    Local $iAnchorX = $iSx + Int($iSw / 2)
    Local $iAnchorY = $iSy

    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    ChezSoi_EnsurePopupCache($iLogicalW, $iLogicalH)
    ; Secours (allocation echouee) : dessin direct, sans cache.
    If $g_hChezSoiPopupCache = 0 Or $g_hChezSoiPopupCacheGfx = 0 Then
        ChezSoi_RenderItemPopupContent($hGraphics, $iAnchorX, $iAnchorY, $sText)
        Return
    EndIf

    Local $sKey = ($bMissing ? "missing#" : "item#") & $iItemId & "|" & $iAnchorX & "|" & $iAnchorY
    If $sKey <> $g_sChezSoiPopupCacheKey Then
        _GDIPlus_GraphicsClear($g_hChezSoiPopupCacheGfx, 0x00000000)
        ChezSoi_RenderItemPopupContent($g_hChezSoiPopupCacheGfx, $iAnchorX, $iAnchorY, $sText)
        $g_sChezSoiPopupCacheKey = $sKey
    EndIf
    PopupAnim_BlitBitmap($hGraphics, "chezsoi_item", $g_hChezSoiPopupCache, 0, 0, False)
EndFunc

; Rendu effectif de la popup d'objet : memes reglages de chrome que le bilan de
; cours (largeur de contenu et espacement des blocs), pour une popup identique.
Func ChezSoi_RenderItemPopupContent($hGfx, $iAnchorX, $iAnchorY, $sText)
    Render_DrawSimpleHelperPopupToGraphics($hGfx, $iAnchorX, $iAnchorY, $sText, _
            $COLOR_POPUP_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, 220, _
            False, $MISSION_END_CONFISCATED_TIP_BLOCK_GAP)
EndFunc

; --- Survol des encarts Chapeaux / Assistants (issue #1396) ------------------
; Meme cartouche que la popup d'embauche de la salle des profs
; (Render_DrawAssistantTipPanelToGraphics) : titre dore puis texte blanc.

Func ChezSoi_ClearIconBlockHover()
    $g_iChezSoiHoveredIconBlock = $CHEZ_SOI_ICON_BLOCK_NONE
    $g_iChezSoiHoveredIconSlot = -1
    $g_sChezSoiIconTipTitle = ""
    $g_sChezSoiIconTipBody = ""
EndFunc

; Case des encarts sous la souris (coords ecran, la colonne de gauche n'est pas
; agrandie par le zoom : seul le defilement compte). Le texte de la popup n'est
; reconstruit que quand la case survolee change. A appeler depuis le handler
; souris, comme ChezSoi_UpdateCollectionHover.
Func ChezSoi_UpdateIconBlockHover($iMouseX, $iMouseY)
    Local $iBlock = $CHEZ_SOI_ICON_BLOCK_NONE, $iSlot = -1
    If ChezSoi_IsActive() Then
        Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
        ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)
        Local $iHatsY, $iAsstY
        ChezSoi_GetIconBlocksY($iBaseY, $iSidebarW, $iHatsY, $iAsstY)
        Local $iPageY = $iMouseY + $g_iChezSoiScrollY
        $iSlot = ChezSoi_GetIconBlockSlotAt($iMouseX, $iPageY, $iInnerX, $iHatsY, $iSidebarW, $HATS_ICON_COUNT)
        If $iSlot >= 0 Then
            $iBlock = $CHEZ_SOI_ICON_BLOCK_HATS
        Else
            $iSlot = ChezSoi_GetIconBlockSlotAt($iMouseX, $iPageY, $iInnerX, $iAsstY, $iSidebarW, $CHEZ_SOI_ASSISTANT_SLOTS)
            If $iSlot >= 0 Then $iBlock = $CHEZ_SOI_ICON_BLOCK_ASSISTANTS
        EndIf
    EndIf
    If $iBlock = $g_iChezSoiHoveredIconBlock And $iSlot = $g_iChezSoiHoveredIconSlot Then Return

    ChezSoi_ClearIconBlockHover()
    If $iBlock = $CHEZ_SOI_ICON_BLOCK_NONE Then Return
    Local $sTitle = "", $sBody = ""
    If $iBlock = $CHEZ_SOI_ICON_BLOCK_HATS Then
        ChezSoi_BuildHatTip($iSlot + 1, $sTitle, $sBody)
    Else
        ChezSoi_BuildAssistantTip($iSlot, $sTitle, $sBody)
    EndIf
    $g_iChezSoiHoveredIconBlock = $iBlock
    $g_iChezSoiHoveredIconSlot = $iSlot
    $g_sChezSoiIconTipTitle = $sTitle
    $g_sChezSoiIconTipBody = $sBody
EndFunc

; Case (0-based) de l'encart de $iCount cases pose en ($iX, $iY) sous le point
; ($iPx, $iPy) en coordonnees page, ou -1.
Func ChezSoi_GetIconBlockSlotAt($iPx, $iPy, $iX, $iY, $iW, $iCount)
    Local $iGridX, $iGridY
    ChezSoi_GetIconBlockSlotPos($iX, $iY, $iW, 0, $iGridX, $iGridY)
    Return ChezSoiIconTipRules_SlotAt($iPx, $iPy, $iGridX, $iGridY, ChezSoi_GetIconBlockPerRow($iW), _
            $CHEZ_SOI_ICON_BLOCK_ICON, $CHEZ_SOI_ICON_BLOCK_ICON_GAP, $iCount)
EndFunc

; Popup de la case $iSlot (1-based) de l'encart « Chapeaux ».
;  - chapeau de grade : l'ancetre qui le portait (table `valeurs`), son metier et
;    sa valeur ; verrouille, le grade qui le debloque ;
;  - chapeau de Noel : son nom et le sapin ou il etait cache ; verrouille, un
;    indice sans le lieu.
; Debloque, un rappel de la touche C pour le porter.
Func ChezSoi_BuildHatTip($iSlot, ByRef $sTitle, ByRef $sBody)
    Local $bUnlocked = Hats_IsIconUnlocked($iSlot)
    Local $mParams[]
    If $iSlot <= UBound($g_aHatKeys) Then
        If Not $bUnlocked Then
            $sTitle = L10n_Get("ChezSoi_LockedTipTitle")
            $mParams["grade"] = RenderOutGameUi_GetGradeName(ChezSoiIconTipRules_HatUnlockGrade($iSlot))
            $sBody = L10n_Get("ChezSoi_HatLockedGrade", $mParams)
            Return
        EndIf
        $mParams["name"] = Valeurs_GetFieldById($iSlot, $VALEUR_DEF_NOM)
        $sTitle = L10n_Get("ChezSoi_HatAncestorTitle", $mParams)
        Local $sJob = ChezSoiIconTipRules_CapitalizeFirst(Valeurs_GetFieldById($iSlot, $VALEUR_DEF_METIER))
        Local $sValue = String(Valeurs_GetFieldById($iSlot, $VALEUR_DEF_TITRE))
        If $sJob = "" Then
            $sBody = $sValue
        Else
            $mParams["job"] = $sJob
            $mParams["value"] = $sValue
            $sBody = L10n_Get("ChezSoi_HatJobValue", $mParams)
        EndIf
    Else
        If Not $bUnlocked Then
            $sTitle = L10n_Get("ChezSoi_LockedTipTitle")
            $sBody = L10n_Get("ChezSoi_XmasHatLocked")
            Return
        EndIf
        Local $sKey = "", $sPlace = ""
        XmasHats_GetSlotDef($iSlot, $sKey, $sPlace)
        $sTitle = L10n_Get("ChezSoi_XmasHatTitle_" & $sKey)
        $sBody = L10n_Get("ChezSoi_XmasHatFound_" & $sPlace)
    EndIf
    $sBody &= @LF & L10n_Get("ChezSoi_HatWearHint")
EndFunc

; Popup de la case $iSlot (0-based) de l'encart « Assistants » : debloque, nom et
; description de l'assistant (popup d'embauche, titre reduit au nom) ;
; jauge, les points qui manquent ; verrouille, comment en debloquer.
Func ChezSoi_BuildAssistantTip($iSlot, ByRef $sTitle, ByRef $sBody)
    Local $aUnlocked = AssistantUnlock_GetUnlockedRoster()
    Local $iPointsToNext = AssistantUnlock_GetPointsToNextUnlock()
    Local $iState = ChezSoiIconTipRules_AssistantSlotState($iSlot, UBound($aUnlocked), ($iPointsToNext > 0))
    If $iState = $CHEZ_SOI_ASSISTANT_SLOT_UNLOCKED Then
        Local $iRoster = Int($aUnlocked[$iSlot])
        $sTitle = Assistants_GetShortName($iRoster)
        $sBody = Assistants_GetDescription($iRoster)
        Return
    EndIf
    $sTitle = L10n_Get("ChezSoi_LockedTipTitle")
    $sBody = L10n_Get("MissionEnd_AssistantHint")
    If $iState = $CHEZ_SOI_ASSISTANT_SLOT_NEXT Then
        Local $mParams[]
        $mParams["n"] = $iPointsToNext
        $sBody = L10n_Get("ChezSoi_NextAssistantTip", $mParams) & @LF & $sBody
    EndIf
EndFunc

; Popup de la case survolee, dessinee hors cache de page. Non agrandie : a
; appeler avant ZoomedPage_BeginPopup, comme la popup d'experience.
Func ChezSoi_DrawIconBlockPopup($hGraphics)
    If Not ChezSoi_IsActive() Or $g_iChezSoiHoveredIconBlock = $CHEZ_SOI_ICON_BLOCK_NONE Then Return
    If $g_sChezSoiIconTipTitle = "" Or $g_sChezSoiIconTipBody = "" Then Return

    Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
    ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)
    Local $iHatsY, $iAsstY
    ChezSoi_GetIconBlocksY($iBaseY, $iSidebarW, $iHatsY, $iAsstY)
    Local $iBlockY = ($g_iChezSoiHoveredIconBlock = $CHEZ_SOI_ICON_BLOCK_HATS) ? $iHatsY : $iAsstY
    Local $iSlotX, $iSlotY
    ChezSoi_GetIconBlockSlotPos($iInnerX, $iBlockY, $iSidebarW, $g_iChezSoiHoveredIconSlot, $iSlotX, $iSlotY)
    Local $iCenterX = $iSlotX + Int($CHEZ_SOI_ICON_BLOCK_ICON / 2)
    $iSlotY -= $g_iChezSoiScrollY

    ; Meme case au meme endroit : le calque est repose sans refaire le texte.
    Local $sKey = $g_iChezSoiHoveredIconBlock & "|" & $g_iChezSoiHoveredIconSlot & "|" & $iCenterX & "|" & $iSlotY _
            & "|" & $g_sChezSoiIconTipTitle & "|" & $g_sChezSoiIconTipBody
    If PopupAnim_ReuseLayer($hGraphics, "chezsoi_icon", $sKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, "chezsoi_icon")
    Render_DrawAssistantTipPanelToGraphics($hLayer, $g_sChezSoiIconTipTitle, $g_sChezSoiIconTipBody, $iCenterX, $iSlotY)
    PopupAnim_EndLayer($hGraphics, "chezsoi_icon", False, $sKey)
EndFunc

; (Re)cree le bitmap overlay du cache popup si besoin (taille changee ou absent).
Func ChezSoi_EnsurePopupCache($iW, $iH)
    If $g_hChezSoiPopupCache <> 0 And $g_hChezSoiPopupCacheGfx <> 0 _
            And $g_iChezSoiPopupCacheW = $iW And $g_iChezSoiPopupCacheH = $iH Then
        Return
    EndIf
    ChezSoi_DisposePopupCache()

    $g_hChezSoiPopupCache = Render_CreateOffscreenBitmap($iW, $iH, $g_hChezSoiPopupCacheGfx)
    If $g_hChezSoiPopupCache = 0 Then
        Return
    EndIf
    Render_ConfigurePixelArtGraphics($g_hChezSoiPopupCacheGfx, False)
    $g_iChezSoiPopupCacheW = $iW
    $g_iChezSoiPopupCacheH = $iH
    $g_sChezSoiPopupCacheKey = ""
EndFunc

; Libere le bitmap overlay du cache popup.
Func ChezSoi_DisposePopupCache()
    If $g_hChezSoiPopupCacheGfx <> 0 Then
        _GDIPlus_GraphicsDispose($g_hChezSoiPopupCacheGfx)
        $g_hChezSoiPopupCacheGfx = 0
    EndIf
    If $g_hChezSoiPopupCache <> 0 Then
        _GDIPlus_BitmapDispose($g_hChezSoiPopupCache)
        $g_hChezSoiPopupCache = 0
    EndIf
    $g_iChezSoiPopupCacheW = 0
    $g_iChezSoiPopupCacheH = 0
    $g_sChezSoiPopupCacheKey = ""
EndFunc

; Force le re-rendu du popup de competence au prochain dessin (sans liberer le
; bitmap) : appelee quand une valeur affichee change, ex. le token ::FREEHEAL:: /
; ::XPBONUS:: apres l'acquisition du passif offclass_gain_up (issue #545).
Func ChezSoi_InvalidateSkillPopupCache()
    $g_sChezSoiPopupCacheKey = ""
EndFunc

; (Re)cree le bitmap de cache plein ecran si besoin (taille changee ou absent).
Func ChezSoi_EnsurePageCache($iW, $iH)
    If $g_hChezSoiPageCache <> 0 And $g_hChezSoiPageCacheGfx <> 0 _
            And $g_iChezSoiCacheW = $iW And $g_iChezSoiCacheH = $iH Then
        Return
    EndIf
    ChezSoi_DisposePageCache()

    $g_hChezSoiPageCache = Render_CreateOffscreenBitmap($iW, $iH, $g_hChezSoiPageCacheGfx)
    If $g_hChezSoiPageCache = 0 Then
        Return
    EndIf
    Render_ConfigurePixelArtGraphics($g_hChezSoiPageCacheGfx, False)
    $g_iChezSoiCacheW = $iW
    $g_iChezSoiCacheH = $iH
    $g_sChezSoiCacheKey = ""
EndFunc

; Cle d'invalidation du cache : tout ce qui change le rendu de l'ecran. Cle
; volontairement approximative (cf. RenderOutGameUi_Build*CacheKey) : pour la
; grille on se contente du compteur de competences possedees, qui change a chaque
; toggle debug.
Func ChezSoi_BuildCacheKey()
    Local $sKey = "chezsoi|t" & $g_iChezSoiTab & "|d" & ($g_bChezSoiDebugMode ? 1 : 0) & "|z" & ZoomedPage_GetZoom()
    $sKey &= "|s" & $g_iChezSoiScrollY & "|m" & $g_iChezSoiMaxScrollY
    $sKey &= "|lvl" & Int($g_tScene[$SCENE_PROF_LEVEL]) & "|xp" & Int($g_tScene[$SCENE_PROF_XP])
    ; Le grade debloque les chapeaux de l'encart « Chapeaux » (issue #1267).
    $sKey &= "|gr" & Int($g_tScene[$SCENE_PROF_GRADE])
    ; ... et l'etoile des sapins, ceux de Noel (issue #1268).
    $sKey &= "|xh" & XmasHats_GetOwnedCount()
    $sKey &= "|sb" & Int(RenderOutGameUi_GetSeasonBreakOffset()) & Int(Progression_IsEndless())
    $sKey &= "|bud" & Int($g_tScene[$SCENE_PROF_BUDGET])
    $sKey &= "|co" & ChezSoi_GetCompetenceOwned() & "/" & ChezSoi_GetCompetenceTotal()
    ; Passifs désactivés : rendu barré dans la grille (issue #1392).
    $sKey &= "|pd" & SkillChoice_GetPassiveDisabledSignature()
    $sKey &= "|cc" & ChezSoi_GetCollectionOwned()
    ; Silhouettes des objets manquants (issue #1394).
    $sKey &= "|cm" & Int($g_bChezSoiShowMissing)
    ; Objet force du mode debug, entoure d'un glow (issue #1403).
    $sKey &= "|cf" & CollectionItems_GetForcedNext()
    ; Bouton « Grandes vacances » dessine dans la page : son etat survole entre
    ; dans la cle pour reconstruire la page a chaque transition (issue #599).
    $sKey &= "|sbh" & Int($g_iOutUiHoveredSeasonBreak)
    ; Le survol du bandeau n'entre plus dans la cle : il est dessine en overlay
    ; hors du cache de page (issue #421).
    Return $sKey
EndFunc

Func ChezSoi_ClampScroll()
    If $g_iChezSoiScrollY < 0 Then $g_iChezSoiScrollY = 0
    If $g_iChezSoiScrollY > $g_iChezSoiMaxScrollY Then $g_iChezSoiScrollY = $g_iChezSoiMaxScrollY
EndFunc

; Scrollbar verticale à droite, calquée sur RenderOutGameUi_DrawMissionChoiceScrollBar.
Func ChezSoi_DrawScrollBar($hGfx)
    If $g_iChezSoiMaxScrollY <= 0 Then
        Return
    EndIf
    Local $iTrackW = 5
    Local $iTrackX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iTrackW - $OUT_UI_MISSION_CHOICE_SCROLLBAR_RIGHT_PAD
    Local $iTrackY = $OUT_UI_PAPER_Y
    Local $iTrackH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $OUT_UI_PAPER_Y
    Local $iContentH = $g_iChezSoiMaxScrollY + $iTrackH
    Local $iThumbH = Int(($iTrackH * $iTrackH) / $iContentH)
    If $iThumbH < 28 Then $iThumbH = 28
    If $iThumbH > $iTrackH Then $iThumbH = $iTrackH

    Local $iThumbTravel = $iTrackH - $iThumbH
    Local $iThumbY = $iTrackY
    If $iThumbTravel > 0 Then
        $iThumbY += Int(($iThumbTravel * $g_iChezSoiScrollY) / $g_iChezSoiMaxScrollY)
    EndIf

    RenderOutGameUi_FillRect($hGfx, $iTrackX, $iTrackY, $iTrackW, $iTrackH, $COLOR_BRAND_TEAL_FADED)
    RenderOutGameUi_FillRect($hGfx, $iTrackX, $iThumbY, $iTrackW, $iThumbH, $COLOR_BRAND_TEAL)
EndFunc

; Molette : défile le contenu de l'écran Chez soi. Retourne True si consommé.
Func ChezSoi_HandleScroll($iWheelDelta)
    If Not $g_bChezSoiActive Then
        Return False
    EndIf
    Local $iStep = $CHEZ_SOI_WHEEL_STEP * ZoomedPage_GetZoom()
    If $iWheelDelta > 0 Then
        $g_iChezSoiScrollY -= $iStep
    Else
        $g_iChezSoiScrollY += $iStep
    EndIf
    ChezSoi_ClampScroll()
    Return True
EndFunc

Func ChezSoi_DrawSidebar($hGfx, $iX, $iY, $iW)
    ; Bloc XP et bouton « Grandes vacances » : exactement les memes appels que
    ; l'ecran « Jouer » (reference, issue #393). La colonne ayant ete calee sur les
    ; constantes du hub ($OUT_UI_LEFT_X / $OUT_UI_LEFT_W / $OUT_UI_PAPER_MARGIN_TOP +
    ; $OUT_UI_CONTENT_Y, cf. ChezSoi_GetLayout), on reutilise directement les
    ; wrappers du hub : le bloc XP et le bouton tombent au meme endroit et a la
    ; meme taille. DrawTopStatus enregistre aussi la zone de survol partagee
    ; ($g_iOutUiXpRect*) ; le bloc etant dessine dans la page defilante, sa zone est
    ; en coordonnees page que ChezSoi_Render repasse en coordonnees ecran apres blit.
    RenderOutGameUi_DrawTopStatus($hGfx)
    RenderOutGameUi_DrawSeasonBreakButton($hGfx)

    ; Encarts a icones, de haut en bas : Chapeaux puis Assistants (issue #1267).
    ; Empilement repris par ChezSoi_GetSidebarBottom pour le defilement et par le
    ; survol des cases (issue #1396).
    Local $iHatsY, $iAsstY
    ChezSoi_GetIconBlocksY($iY, $iW, $iHatsY, $iAsstY)
    ChezSoi_DrawHatsBlock($hGfx, $iX, $iHatsY, $iW)
    ChezSoi_DrawAssistantsBlock($hGfx, $iX, $iAsstY, $iW)
EndFunc

; Haut du premier encart a icones de la colonne de gauche : sous le bloc XP et le
; bouton « Grandes vacances ».
Func ChezSoi_GetSidebarBlocksTopY($iY)
    Return $iY + RenderOutGameUi_GetTopStatusHeight() + $CHEZ_SOI_SIDEBAR_GAP + RenderOutGameUi_GetSeasonBreakOffset()
EndFunc

; Haut (coordonnees page) des encarts Chapeaux puis Assistants d'une colonne
; posee en $iY, de largeur $iW.
Func ChezSoi_GetIconBlocksY($iY, $iW, ByRef $iHatsY, ByRef $iAsstY)
    $iHatsY = ChezSoi_GetSidebarBlocksTopY($iY)
    $iAsstY = $iHatsY + ChezSoi_GetIconBlockHeight($iW, $HATS_ICON_COUNT) + $CHEZ_SOI_SIDEBAR_GAP
EndFunc

; Bas (coordonnees page) de la colonne de gauche : meme empilement que
; ChezSoi_DrawSidebar (Chapeaux puis Assistants), pour le defilement (#1267).
Func ChezSoi_GetSidebarBottom()
    Local $iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY
    ChezSoi_GetLayout($iInnerX, $iInnerW, $iSidebarW, $iHomeX, $iBaseY)
    Local $iHatsY, $iAsstY
    ChezSoi_GetIconBlocksY($iBaseY, $iSidebarW, $iHatsY, $iAsstY)
    Return $iAsstY + ChezSoi_GetIconBlockHeight($iSidebarW, $CHEZ_SOI_ASSISTANT_SLOTS)
EndFunc

; --- Encarts a icones (Chapeaux, Assistants), issue #1267 ---------------------
; Cadre jaune identique au bloc XP (cf. RenderOutGameUi_DrawTopStatusAt, meme
; couleur $COLOR_HIGHLIGHT_YELLOW), titre puis grille d'icones de 40 px.

; Nombre de cases par ligne pour un encart de largeur $iW.
Func ChezSoi_GetIconBlockPerRow($iW)
    Local $iInnerW = $iW - ($CHEZ_SOI_ICON_BLOCK_PAD * 2)
    Local $iPerRow = Int(($iInnerW + $CHEZ_SOI_ICON_BLOCK_ICON_GAP) / ($CHEZ_SOI_ICON_BLOCK_ICON + $CHEZ_SOI_ICON_BLOCK_ICON_GAP))
    If $iPerRow < 1 Then $iPerRow = 1
    Return $iPerRow
EndFunc

; Hauteur totale d'un encart de $iCount cases (marges, titre et grille).
Func ChezSoi_GetIconBlockHeight($iW, $iCount)
    Local $iPerRow = ChezSoi_GetIconBlockPerRow($iW)
    Local $iRows = Int(($iCount + $iPerRow - 1) / $iPerRow)
    Local $iGridH = ($iRows * ($CHEZ_SOI_ICON_BLOCK_ICON + $CHEZ_SOI_ICON_BLOCK_ICON_GAP)) - $CHEZ_SOI_ICON_BLOCK_ICON_GAP
    Return $CHEZ_SOI_ICON_BLOCK_PAD + $CHEZ_SOI_ICON_BLOCK_TITLE_H + $CHEZ_SOI_ICON_BLOCK_TITLE_GAP + $iGridH + $CHEZ_SOI_ICON_BLOCK_PAD
EndFunc

; Peint le cadre et le titre (cle i18n $sTitleKey) d'un encart de $iCount cases.
Func ChezSoi_DrawIconBlockFrame($hGfx, $iX, $iY, $iW, $iCount, $sTitleKey)
    RenderOutGameUi_FillRect($hGfx, $iX, $iY, $iW, ChezSoi_GetIconBlockHeight($iW, $iCount), $COLOR_HIGHLIGHT_YELLOW)
    RenderOutGameUi_DrawText($hGfx, L10n_Get($sTitleKey), $iX + $CHEZ_SOI_ICON_BLOCK_PAD, $iY + $CHEZ_SOI_ICON_BLOCK_PAD, 11, $SKILL_CHOICE_TEXT_COLOR, True, $iW - ($CHEZ_SOI_ICON_BLOCK_PAD * 2), $CHEZ_SOI_ICON_BLOCK_TITLE_H)
EndFunc

; Coin haut-gauche de la case $i (0-based) d'un encart pose en ($iX, $iY).
Func ChezSoi_GetIconBlockSlotPos($iX, $iY, $iW, $i, ByRef $iSlotX, ByRef $iSlotY)
    Local $iPerRow = ChezSoi_GetIconBlockPerRow($iW)
    Local $iStep = $CHEZ_SOI_ICON_BLOCK_ICON + $CHEZ_SOI_ICON_BLOCK_ICON_GAP
    $iSlotX = $iX + $CHEZ_SOI_ICON_BLOCK_PAD + (Mod($i, $iPerRow) * $iStep)
    $iSlotY = $iY + $CHEZ_SOI_ICON_BLOCK_PAD + $CHEZ_SOI_ICON_BLOCK_TITLE_H + $CHEZ_SOI_ICON_BLOCK_TITLE_GAP + (Int($i / $iPerRow) * $iStep)
EndFunc

; Case verrouillee : icone WHAT tres pale.
Func ChezSoi_DrawLockedSlot($hGfx, $iSlotX, $iSlotY)
    If $g_aAssets[$ASSET_WWW_ICON_WHAT] = 0 Then Return
    Render_DrawImageWithAlphaToGraphics($hGfx, $g_aAssets[$ASSET_WWW_ICON_WHAT], $iSlotX, $iSlotY, $CHEZ_SOI_ICON_BLOCK_ICON, $CHEZ_SOI_ICON_BLOCK_ICON, 0.1)
EndFunc

; Encart « Chapeaux » (issue #1267) : 11 cases fixes, la case N est toujours celle
; de hats/hatN.png ; icone si debloque, sinon case verrouillee.
Func ChezSoi_DrawHatsBlock($hGfx, $iX, $iY, $iW)
    ChezSoi_DrawIconBlockFrame($hGfx, $iX, $iY, $iW, $HATS_ICON_COUNT, "ChezSoi_HatsTitle")
    Local $iSlotX, $iSlotY
    For $i = 0 To $HATS_ICON_COUNT - 1
        ChezSoi_GetIconBlockSlotPos($iX, $iY, $iW, $i, $iSlotX, $iSlotY)
        If Hats_IsIconUnlocked($i + 1) Then
            ChezSoi_DrawAssetFit($hGfx, $ASSET_HAT_ICON_1 + $i, $iSlotX, $iSlotY, $CHEZ_SOI_ICON_BLOCK_ICON, $CHEZ_SOI_ICON_BLOCK_ICON)
        Else
            ChezSoi_DrawLockedSlot($hGfx, $iSlotX, $iSlotY)
        EndIf
    Next
EndFunc

; Encart « Assistants ».
Func ChezSoi_DrawAssistantsBlock($hGfx, $iX, $iY, $iW)
    ChezSoi_DrawIconBlockFrame($hGfx, $iX, $iY, $iW, $CHEZ_SOI_ASSISTANT_SLOTS, "ChezSoi_AssistantsTitle")
    Local $iIconBox = $CHEZ_SOI_ICON_BLOCK_ICON

    ; Les 8 emplacements refletent l'etat de deblocage du roster (issue #441) :
    ;  - les premiers : assistants debloques, dans l'ordre de deblocage (vrai sprite) ;
    ;  - un emplacement : assistant en cours de deblocage (jauge WHAT + WHAT_FULL,
    ;    comme le recap de cours, cf. MissionEnd_DrawNextAssistantBlock) ;
    ;  - le reste : assistants encore verrouilles (icone WHAT en semi-transparent).
    Local $aUnlocked = AssistantUnlock_GetUnlockedRoster()
    Local $iUnlockedCount = UBound($aUnlocked)
    Local $bHasNext = (AssistantUnlock_GetPointsToNextUnlock() > 0)
    Local $fProgress = AssistantUnlock_GetNextUnlockProgress()

    Local $iIx, $iIy, $iState
    For $i = 0 To $CHEZ_SOI_ASSISTANT_SLOTS - 1
        ChezSoi_GetIconBlockSlotPos($iX, $iY, $iW, $i, $iIx, $iIy)
        $iState = ChezSoiIconTipRules_AssistantSlotState($i, $iUnlockedCount, $bHasNext)
        If $iState = $CHEZ_SOI_ASSISTANT_SLOT_UNLOCKED Then
            ChezSoi_DrawAssetFit($hGfx, Teacher_GetAssistantAssetByRosterIndex(Int($aUnlocked[$i])), $iIx, $iIy, $iIconBox, $iIconBox)
        ElseIf $iState = $CHEZ_SOI_ASSISTANT_SLOT_NEXT Then
            ; Jauge de progression : WHAT « vide » en fond, portion gauche de WHAT_FULL.
            If $g_aAssets[$ASSET_WWW_ICON_WHAT] <> 0 Then
                Render_DrawAssetScreenToGraphics($hGfx, $ASSET_WWW_ICON_WHAT, $iIx, $iIy, 1)
                If $g_aAssets[$ASSET_WWW_ICON_WHAT_FULL] <> 0 Then
                    Render_DrawAssetClippedLeftToGraphics($hGfx, $ASSET_WWW_ICON_WHAT_FULL, $iIx, $iIy, $fProgress)
                EndIf
            EndIf
        Else
            ChezSoi_DrawLockedSlot($hGfx, $iIx, $iIy)
        EndIf
    Next
EndFunc

; Panneau home : titre + bitmap du décor à sa taille native (même format que le
; rendu du jeu : $GAME_VIEW_WIDTH x $GAME_VIEW_HEIGHT, sans réduction).
; Retourne la hauteur totale occupée (titre inclus).
Func ChezSoi_DrawHomePanel($hGfx, $iX, $iY)
    Local $sTitle = L10n_Get("ChezSoi_HomePanelTitle")
    RenderOutGameUi_DrawText($hGfx, $sTitle, $iX, $iY, 13, $SKILL_CHOICE_TEXT_COLOR, True, $GAME_VIEW_WIDTH, 20)

    Local $iPanelW = $GAME_VIEW_WIDTH
    Local $iPanelH = $GAME_VIEW_HEIGHT
    Local $iPanelY = $iY + 24

    RenderOutGameUi_DrawRect($hGfx, $iX - 2, $iPanelY - 2, $iPanelW + 4, $iPanelH + 4, $COLOR_BRAND_TEAL_MUTED)
    If $g_hChezSoiHomeBitmap <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hChezSoiHomeBitmap, $iX, $iPanelY, $iPanelW, $iPanelH)
    EndIf

    Return 24 + $iPanelH
EndFunc

; Onglets facon « tab » classique (US #783) : un bloc blanc dont la fine bordure
; grise fait le tour du contenu ET du titre de l'onglet actif, d'un seul trait
; continu (aucun trait entre ce titre et le contenu). L'onglet inactif n'a ni
; fond ni bordure : le papier reste visible derriere son titre.
; Le contour est trace en segments de 1 px plutot qu'avec deux rectangles dont on
; effacerait la ligne commune : la jonction reste nette quel que soit l'arrondi
; du stylo GDI+.
Func ChezSoi_DrawTabs($hGfx, $iX, $iY, $iW, $iContentH)
    Local $iTabW = Int(($iW - $CHEZ_SOI_TAB_GAP) / 2)
    Local $iBoxY = $iY + $CHEZ_SOI_TAB_H
    Local $iBoxH = $iContentH + (2 * $CHEZ_SOI_TAB_BOX_PAD)

    ; Ordre d'affichage (US #783) : collection a gauche, competences a droite.
    Local $iActiveSlot = ($g_iChezSoiTab = $CHEZ_SOI_TAB_COLLECTION) ? 0 : 1
    Local $iActiveX = $iX + ($iActiveSlot * ($iTabW + $CHEZ_SOI_TAB_GAP))

    ; Fonds blancs : le bloc et l'onglet actif n'en font qu'un.
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, $iW, $iBoxH, $COLOR_WHITE)
    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, $iTabW, $CHEZ_SOI_TAB_H, $COLOR_WHITE)

    ; Contour de l'onglet actif (haut, gauche, droite : pas de trait en bas).
    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, $iTabW, 1, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iActiveX, $iY, 1, $CHEZ_SOI_TAB_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iActiveX + $iTabW - 1, $iY, 1, $CHEZ_SOI_TAB_H, $COLOR_LIGHT_GREY)

    ; Contour du bloc : le haut est coupe sous l'onglet actif, les deux tronçons
    ; rejoignent ses montants.
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, ($iActiveX - $iX) + 1, 1, $COLOR_LIGHT_GREY)
    Local $iRightSegX = $iActiveX + $iTabW - 1
    RenderOutGameUi_FillRect($hGfx, $iRightSegX, $iBoxY, ($iX + $iW) - $iRightSegX, 1, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY, 1, $iBoxH, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX + $iW - 1, $iBoxY, 1, $iBoxH, $COLOR_LIGHT_GREY)
    RenderOutGameUi_FillRect($hGfx, $iX, $iBoxY + $iBoxH - 1, $iW, 1, $COLOR_LIGHT_GREY)

    Local $aLabels[2]
    Local $mSkills[], $mCollection[]
    $mSkills["owned"] = ChezSoi_GetCompetenceOwned()
    $mSkills["total"] = ChezSoi_GetCompetenceTotal()
    $mCollection["owned"] = ChezSoi_GetCollectionOwned()
    $mCollection["total"] = CollectionItems_GetCount()
    $aLabels[$CHEZ_SOI_TAB_COMPETENCES] = L10n_Get("ChezSoi_TabSkills", $mSkills)
    $aLabels[$CHEZ_SOI_TAB_COLLECTION] = L10n_Get("ChezSoi_TabCollection", $mCollection)

    ; Les hit-rects restent indexes par onglet, seul le slot visuel change.
    Local $aOrder[2] = [$CHEZ_SOI_TAB_COLLECTION, $CHEZ_SOI_TAB_COMPETENCES]

    For $iSlot = 0 To 1
        Local $i = $aOrder[$iSlot]
        Local $iTabX = $iX + ($iSlot * ($iTabW + $CHEZ_SOI_TAB_GAP))
        Local $bActive = ($g_iChezSoiTab = $i)
        Local $iFg = ($bActive ? $COLOR_BRAND_ORANGE : $COLOR_BRAND_TEAL_DARK)
        Local $iTw = RenderOutGameUi_MeasureTextWidth($hGfx, $aLabels[$i], 10, True)
        RenderOutGameUi_DrawText($hGfx, $aLabels[$i], $iTabX + Int(($iTabW - $iTw) / 2), $iY + 8, 10, $iFg, True, $iTw + 8, 16)

        $g_aChezSoiTabRects[$i][0] = $iTabX
        $g_aChezSoiTabRects[$i][1] = $iY
        $g_aChezSoiTabRects[$i][2] = $iTabW
        $g_aChezSoiTabRects[$i][3] = $CHEZ_SOI_TAB_H
    Next
EndFunc

; Nombre de colonnes de la grille pour une largeur donnée.
Func ChezSoi_GetGridCols($iW)
    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iCols = Int(($iW + $SKILL_CHOICE_GRID_ICON_GAP) / $iStep)
    If $iCols < 1 Then
        $iCols = 1
    EndIf
    Return $iCols
EndFunc

; Hauteur (mesure seule) de la grille des compétences pour une largeur donnée.
Func ChezSoi_GetCompetenceGridHeight($iW)
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()
    Local $iTotal = UBound($g_aSkillChoiceGridActives) + UBound($g_aPassiveSkillDefs)
    If $iTotal < 1 Then
        Return 0
    EndIf
    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iCols = ChezSoi_GetGridCols($iW)
    Local $iRows = Int(($iTotal + $iCols - 1) / $iCols)
    Return ($iRows * $iStep) - $SKILL_CHOICE_GRID_ICON_GAP
EndFunc

; Grille de toutes les compétences (actives puis passives), colonnes calculées
; selon la largeur disponible. Réutilise l'affichage par état de SkillChoice.
Func ChezSoi_DrawCompetenceGrid($hGfx, $iX, $iY, $iW)
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()

    Local $iActiveCount = UBound($g_aSkillChoiceGridActives)
    Local $iPassiveCount = UBound($g_aPassiveSkillDefs)
    Local $iTotal = $iActiveCount + $iPassiveCount
    If $iTotal < 1 Then
        Return 0
    EndIf

    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iCols = Int(($iW + $SKILL_CHOICE_GRID_ICON_GAP) / $iStep)
    If $iCols < 1 Then
        $iCols = 1
    EndIf

    ; On (re)constitue les hit-rects des icones a chaque rendu : ils pilotent le
    ; survol (popup nom + description des competences debloquees ou deja vues,
    ; issue #387 et US #910) et, en mode debug, le clic de toggle obtenu/vu.
    Local $bDebug = $g_bChezSoiDebugMode
    ReDim $g_aChezSoiSkillRects[$iTotal][7]

    For $i = 0 To $iTotal - 1
        Local $iIconX = $iX + (Mod($i, $iCols) * $iStep)
        Local $iIconY = $iY + (Int($i / $iCols) * $iStep)
        Local $sSkillType, $iSkillIdRect, $bOwned, $bSeen
        If $i < $iActiveCount Then
            Local $iSkillId = Int($g_aSkillChoiceGridActives[$i])
            Local $iAsset = -1
            Local $iSkillIndex = Skills_GetIndexById($iSkillId)
            If $iSkillIndex >= 0 Then
                $iAsset = Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ASSET_ID])
            EndIf
            $bOwned = Skills_IsUnlocked($iSkillId)
            ; Etat « deja vue » calcule ici (une seule fois) : il sert au rendu de
            ; l'icone et a l'eligibilite au survol. Le passer en $bForceSeen donne
            ; le meme rendu qu'avant sans second appel au predicat.
            $bSeen = $bDebug Or SkillChoice_HasSkillBeenSeen($SKILL_CHOICE_TYPE_ACTIVE, $iSkillId)
            SkillChoice_DrawGridSkillIcon($hGfx, $SKILL_CHOICE_TYPE_ACTIVE, $iSkillId, $iAsset, $bOwned, $iIconX, $iIconY, $bSeen)
            $sSkillType = $SKILL_CHOICE_TYPE_ACTIVE
            $iSkillIdRect = $iSkillId
        Else
            Local $iPassiveId = Int($g_aPassiveSkillDefs[$i - $iActiveCount][$PASSIVE_DEF_ID])
            $bOwned = SkillChoice_IsPassiveSkillOwned($iPassiveId)
            $bSeen = $bDebug Or SkillChoice_HasSkillBeenSeen($SKILL_CHOICE_TYPE_PASSIVE, $iPassiveId)
            If $bOwned And SkillChoice_IsPassiveDisabled($iPassiveId) Then
                ; Passif désactivé par le joueur (issue #1392).
                SkillChoice_DrawDisabledPassiveIcon($hGfx, $ASSET_SKILL_PASSIVE_0 + $iPassiveId, $iIconX, $iIconY, $SKILL_CHOICE_GRID_ICON_SIZE)
            Else
                SkillChoice_DrawGridSkillIcon($hGfx, $SKILL_CHOICE_TYPE_PASSIVE, $iPassiveId, $ASSET_SKILL_PASSIVE_0 + $iPassiveId, $bOwned, $iIconX, $iIconY, $bSeen)
            EndIf
            $sSkillType = $SKILL_CHOICE_TYPE_PASSIVE
            $iSkillIdRect = $iPassiveId
        EndIf
        $g_aChezSoiSkillRects[$i][0] = $iIconX
        $g_aChezSoiSkillRects[$i][1] = $iIconY
        $g_aChezSoiSkillRects[$i][2] = $SKILL_CHOICE_GRID_ICON_SIZE
        $g_aChezSoiSkillRects[$i][3] = $SKILL_CHOICE_GRID_ICON_SIZE
        $g_aChezSoiSkillRects[$i][4] = $sSkillType
        $g_aChezSoiSkillRects[$i][5] = $iSkillIdRect
        $g_aChezSoiSkillRects[$i][6] = (($bOwned Or $bSeen) ? 1 : 0)
    Next

    Local $iRows = Int(($iTotal + $iCols - 1) / $iCols)
    Return ($iRows * $iStep) - $SKILL_CHOICE_GRID_ICON_GAP
EndFunc

; === Onglet « Objets de collection » (US #783) ==============================

Func ChezSoi_GetCollectionTabHeight($hGfx, $iX, $iY, $iW)
    Local $sSig = $iW & "|" & ChezSoi_GetCollectionOwned() & "|" & Int(ChezSoi_IsShowingAllItems())
    If $g_iChezSoiCollectionHeightCache >= 0 And $sSig == $g_sChezSoiCollectionHeightSig Then
        Return $g_iChezSoiCollectionHeightCache
    EndIf

    Local $iH = ChezSoi_LayoutCollectionTab($hGfx, $iX, $iY, $iW, False)
    $g_iChezSoiCollectionHeightCache = $iH
    $g_sChezSoiCollectionHeightSig = $sSig
    Return $iH
EndFunc

; Listes des objets debloques, separees par rarete : les rares (3+) vont dans le
; cadre jaune, les autres (0..2) sous le cadre. Ordre du catalogue. Interrupteur
; allume : les objets manquants y restent a leur place, marques (issue #1394).
; Listes [n][2] : cf. CollectionListRules.au3.
Func ChezSoi_BuildCollectionIds(ByRef $aRare, ByRef $aCommon)
    Local $iCount = UBound($g_aCollectionItemDefs)
    Local $aIds[$iCount], $aRarities[$iCount]
    For $i = 0 To $iCount - 1
        $aIds[$i] = Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID])
        $aRarities[$i] = Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_RARITY])
    Next
    CollectionListRules_Split($aIds, $aRarities, $g_mCollectionItemUnlocked, ChezSoi_IsShowingAllItems(), _
            $CHEZ_SOI_COLLECTION_RARE_MIN, $aRare, $aCommon)
EndFunc

; Objets manquants affiches : interrupteur des silhouettes, ou mode debug qui
; montre tout le catalogue (issue #1403).
Func ChezSoi_IsShowingAllItems()
    Return $g_bChezSoiShowMissing Or $g_bChezSoiDebugMode
EndFunc

; Interrupteur pixel art « Afficher les objets manquants » (issue #1394) : rail
; a coins coupes (teal allume, gris eteint), curseur blanc borde a droite ou a
; gauche, libelle a droite. Pose son hit-rect (rail + libelle).
Func ChezSoi_DrawMissingToggle($hGfx, $iX, $iY)
    Local $u = $CHEZ_SOI_TOGGLE_PX
    Local $iW = $CHEZ_SOI_TOGGLE_W
    Local $iH = $CHEZ_SOI_TOGGLE_H
    Local $iTrack = ($g_bChezSoiShowMissing ? $COLOR_BRAND_TEAL : $COLOR_BUTTON_DISABLED)

    ; Rail : contour d'un gros pixel, coins coupes, fond plein.
    RenderOutGameUi_FillRect($hGfx, $iX + $u, $iY, $iW - (2 * $u), $u, $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iX + $u, $iY + $iH - $u, $iW - (2 * $u), $u, $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iX, $iY + $u, $u, $iH - (2 * $u), $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iX + $iW - $u, $iY + $u, $u, $iH - (2 * $u), $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iX + $u, $iY + $u, $iW - (2 * $u), $iH - (2 * $u), $iTrack)

    ; Curseur carre de la hauteur interieure du rail, meme contour a coins coupes.
    Local $iKnob = $iH - (2 * $u)
    Local $iKx = ($g_bChezSoiShowMissing ? ($iX + $iW - $u - $iKnob) : ($iX + $u))
    Local $iKy = $iY + $u
    RenderOutGameUi_FillRect($hGfx, $iKx + $u, $iKy, $iKnob - (2 * $u), $u, $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iKx + $u, $iKy + $iKnob - $u, $iKnob - (2 * $u), $u, $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iKx, $iKy + $u, $u, $iKnob - (2 * $u), $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iKx + $iKnob - $u, $iKy + $u, $u, $iKnob - (2 * $u), $COLOR_BRAND_TEAL_DARK)
    RenderOutGameUi_FillRect($hGfx, $iKx + $u, $iKy + $u, $iKnob - (2 * $u), $iKnob - (2 * $u), $COLOR_WHITE)

    Local $sLabel = L10n_Get("ChezSoi_ShowMissingItems")
    Local $iLabelX = $iX + $iW + $CHEZ_SOI_TOGGLE_LABEL_GAP
    Local $iLabelW = RenderOutGameUi_MeasureTextWidth($hGfx, $sLabel, $CHEZ_SOI_TOGGLE_LABEL_FONT, True)
    RenderOutGameUi_DrawText($hGfx, $sLabel, $iLabelX, $iY, $CHEZ_SOI_TOGGLE_LABEL_FONT, _
            $COLOR_BRAND_TEAL_DARK, True, $iLabelW + 8, $iH)

    $g_aChezSoiMissingToggleRect[0][0] = $iX
    $g_aChezSoiMissingToggleRect[0][1] = $iY
    $g_aChezSoiMissingToggleRect[0][2] = ($iLabelX + $iLabelW) - $iX
    $g_aChezSoiMissingToggleRect[0][3] = $iH
EndFunc

; Mise en page complete de l'onglet (mesure et dessin partagent le meme code, cf.
; RenderOutGameUi_DrawWrappedRichText) : texte d'accroche, interrupteur des
; silhouettes (issue #1394), cadre jaune des objets rares, puis le reste des
; objets. Retourne la hauteur totale.
; $bDraw a False ne fait que mesurer (et ne pose aucun hit-rect).
Func ChezSoi_LayoutCollectionTab($hGfx, $iX, $iY, $iW, $bDraw)
    If $bDraw Then
        ReDim $g_aChezSoiCollectionRects[0][6]
    EndIf

    ; Les objets sont a 15 px des bords de l'onglet, soit 10 px des bords du cadre ;
    ; l'accroche et le titre du cadre s'alignent dessus.
    Local $iItemsX = $iX + $CHEZ_SOI_COLLECTION_ITEM_MARGIN
    Local $iItemsW = $iW - (2 * $CHEZ_SOI_COLLECTION_ITEM_MARGIN)

    Local $iIntroH = RenderOutGameUi_DrawWrappedRichText($hGfx, L10n_Get("ChezSoi_CollectionIntro"), _
            $iItemsX, $iY, $iItemsW, $CHEZ_SOI_COLLECTION_INTRO_FONT, $COLOR_BRAND_TEAL_DARK, _
            $CHEZ_SOI_COLLECTION_INTRO_LINE_H, $bDraw)
    Local $iCurY = $iY + $iIntroH + $CHEZ_SOI_COLLECTION_INTRO_GAP

    If $bDraw Then
        ChezSoi_DrawMissingToggle($hGfx, $iItemsX, $iCurY)
    EndIf
    $iCurY += $CHEZ_SOI_TOGGLE_H + $CHEZ_SOI_TOGGLE_GAP

    Local $aRare[0][0], $aCommon[0][0]
    ChezSoi_BuildCollectionIds($aRare, $aCommon)

    ; Cadre jaune de hauteur dynamique, masque tant qu'aucun objet rare n'est
    ; debloque : titre en haut, objets 15 px dessous. On mesure d'abord ses lignes
    ; pour peindre le fond dessous.
    Local $iTitleY = $iCurY + $CHEZ_SOI_COLLECTION_FRAME_PAD_V
    Local $iRareY = $iTitleY + $CHEZ_SOI_COLLECTION_TITLE_H + $CHEZ_SOI_COLLECTION_TITLE_GAP
    Local $iRareH = ChezSoi_LayoutCollectionRows($hGfx, $aRare, $iItemsX, $iRareY, $iItemsW, False)
    If $iRareH > 0 Then
        Local $iFrameH = ($iRareY - $iCurY) + $iRareH + $CHEZ_SOI_COLLECTION_FRAME_PAD_V
        If $bDraw Then
            RenderOutGameUi_FillRect($hGfx, $iX + $CHEZ_SOI_COLLECTION_FRAME_MARGIN, $iCurY, _
                    $iW - (2 * $CHEZ_SOI_COLLECTION_FRAME_MARGIN), $iFrameH, $COLOR_BRAND_YELLOW_PALE)
            Local $mRare[]
            ; Silhouettes affichees (issue #1394) : seuls les possedes comptent.
            Local $iRareOwned = 0
            For $i = 0 To UBound($aRare) - 1
                If $aRare[$i][$COLLECTION_LIST_COL_MISSING] = 0 Then $iRareOwned += 1
            Next
            $mRare["owned"] = $iRareOwned
            $mRare["total"] = CollectionItems_GetCountFromRarity($CHEZ_SOI_COLLECTION_RARE_MIN)
            RenderOutGameUi_DrawText($hGfx, L10n_Get("ChezSoi_RareItemsTitle", $mRare), $iItemsX, $iTitleY, _
                    $CHEZ_SOI_COLLECTION_TITLE_FONT, $COLOR_BRAND_TEAL_DARK, True, $iItemsW, $CHEZ_SOI_COLLECTION_TITLE_H)
            ChezSoi_LayoutCollectionRows($hGfx, $aRare, $iItemsX, $iRareY, $iItemsW, True)
        EndIf
        $iCurY += $iFrameH + $CHEZ_SOI_COLLECTION_FRAME_GAP
    EndIf

    $iCurY += ChezSoi_LayoutCollectionRows($hGfx, $aCommon, $iItemsX, $iCurY, $iItemsW, $bDraw)
    Return $iCurY - $iY
EndFunc

; Range une liste d'objets en lignes de largeur $iW : les images gardent leur
; taille native, chaque ligne prend la hauteur de son plus grand objet et tous
; les objets d'une ligne sont centres verticalement entre eux. Retourne la
; hauteur totale (0 si rien a afficher). En mode dessin, empile les hit-rects de
; survol dans $g_aChezSoiCollectionRects (coordonnees page). $aIds : liste [n][2]
; (CollectionListRules.au3) ; un objet manquant est dessine en silhouette unie
; (issue #1394).
Func ChezSoi_LayoutCollectionRows($hGfx, ByRef $aIds, $iX, $iY, $iW, $bDraw)
    Local $iCount = UBound($aIds)
    If $iCount < 1 Then
        Return 0
    EndIf

    Local $aImages[$iCount], $aW[$iCount], $aH[$iCount], $aRow[$iCount]
    For $i = 0 To $iCount - 1
        $aImages[$i] = CollectionItems_GetImageById($aIds[$i][$COLLECTION_LIST_COL_ID])
        $aW[$i] = ($aImages[$i] <> 0) ? _GDIPlus_ImageGetWidth($aImages[$i]) : 0
        $aH[$i] = ($aImages[$i] <> 0) ? _GDIPlus_ImageGetHeight($aImages[$i]) : 0
        $aRow[$i] = -1
    Next

    ; Repartition en lignes : on passe a la ligne des que l'objet (precede de son
    ; ecart) deborde de la largeur disponible.
    Local $iRowCount = 0
    Local $iCurX = 0
    For $i = 0 To $iCount - 1
        If $aW[$i] < 1 Or $aH[$i] < 1 Then
            ContinueLoop
        EndIf
        If $iCurX > 0 And ($iCurX + $CHEZ_SOI_COLLECTION_ITEM_GAP + $aW[$i]) > $iW Then
            $iRowCount += 1
            $iCurX = 0
        EndIf
        If $iCurX > 0 Then
            $iCurX += $CHEZ_SOI_COLLECTION_ITEM_GAP
        EndIf
        $aRow[$i] = $iRowCount
        $iCurX += $aW[$i]
    Next
    ; Aucun objet place (images manquantes) : la section n'occupe aucune place.
    If $iCurX = 0 And $iRowCount = 0 Then
        Return 0
    EndIf
    $iRowCount += 1

    ; Hauteur de chaque ligne (plus grand objet) puis son ordonnee.
    Local $aRowH[$iRowCount], $aRowY[$iRowCount]
    For $iRow = 0 To $iRowCount - 1
        $aRowH[$iRow] = 0
    Next
    For $i = 0 To $iCount - 1
        If $aRow[$i] < 0 Then ContinueLoop
        If $aH[$i] > $aRowH[$aRow[$i]] Then $aRowH[$aRow[$i]] = $aH[$i]
    Next
    Local $iTotalH = 0
    For $iRow = 0 To $iRowCount - 1
        $aRowY[$iRow] = $iY + $iTotalH
        $iTotalH += $aRowH[$iRow] + $CHEZ_SOI_COLLECTION_ITEM_GAP
    Next
    $iTotalH -= $CHEZ_SOI_COLLECTION_ITEM_GAP

    If Not $bDraw Then
        Return $iTotalH
    EndIf

    Local $iRectIndex = UBound($g_aChezSoiCollectionRects)
    $iCurX = $iX
    Local $iPrevRow = -1
    For $i = 0 To $iCount - 1
        If $aRow[$i] < 0 Then ContinueLoop
        If $aRow[$i] <> $iPrevRow Then
            $iCurX = $iX
            $iPrevRow = $aRow[$i]
        ElseIf $iCurX > $iX Then
            $iCurX += $CHEZ_SOI_COLLECTION_ITEM_GAP
        EndIf

        ; Centrage vertical de l'objet dans sa ligne.
        Local $iItemY = $aRowY[$aRow[$i]] + Int(($aRowH[$aRow[$i]] - $aH[$i]) / 2)
        Local $iMissing = Int($aIds[$i][$COLLECTION_LIST_COL_MISSING])
        ; Objet force du mode debug (issue #1403) : glow derriere l'image.
        If $g_bChezSoiDebugMode And Int($aIds[$i][$COLLECTION_LIST_COL_ID]) = CollectionItems_GetForcedNext() Then
            ChezSoi_DrawForcedGlow($hGfx, Int($aIds[$i][$COLLECTION_LIST_COL_ID]), $aImages[$i], $iCurX, $iItemY)
        EndIf
        If $iMissing = 1 Then
            Render_DrawImageSilhouetteToGraphics($hGfx, $aImages[$i], $iCurX, $iItemY, $aW[$i], $aH[$i], _
                    $CHEZ_SOI_COLLECTION_SILHOUETTE_COLOR)
        Else
            Render_DrawImageWithAlphaToGraphics($hGfx, $aImages[$i], $iCurX, $iItemY, $aW[$i], $aH[$i])
        EndIf

        ReDim $g_aChezSoiCollectionRects[$iRectIndex + 1][6]
        $g_aChezSoiCollectionRects[$iRectIndex][0] = $iCurX
        $g_aChezSoiCollectionRects[$iRectIndex][1] = $iItemY
        $g_aChezSoiCollectionRects[$iRectIndex][2] = $aW[$i]
        $g_aChezSoiCollectionRects[$iRectIndex][3] = $aH[$i]
        $g_aChezSoiCollectionRects[$iRectIndex][4] = Int($aIds[$i][$COLLECTION_LIST_COL_ID])
        $g_aChezSoiCollectionRects[$iRectIndex][5] = $iMissing
        $iRectIndex += 1

        $iCurX += $aW[$i]
    Next
    Return $iTotalH
EndFunc

; Dessine un asset mis à l'échelle pour tenir dans une boîte en préservant son
; ratio (les sprites d'assistants ne sont pas carrés).
Func ChezSoi_DrawAssetFit($hGfx, $iAsset, $iBoxX, $iBoxY, $iBoxW, $iBoxH)
    If $iAsset < 0 Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iSrcW = Render_GetAssetWidth($iAsset)
    Local $iSrcH = Render_GetAssetHeight($iAsset)
    If $iSrcW < 1 Or $iSrcH < 1 Then
        Return
    EndIf
    Local $fScale = $iBoxW / $iSrcW
    If ($iBoxH / $iSrcH) < $fScale Then
        $fScale = $iBoxH / $iSrcH
    EndIf
    Local $iDrawW = Int($iSrcW * $fScale)
    Local $iDrawH = Int($iSrcH * $fScale)
    Local $iDrawX = $iBoxX + Int(($iBoxW - $iDrawW) / 2)
    Local $iDrawY = $iBoxY + Int(($iBoxH - $iDrawH) / 2)
    _GDIPlus_GraphicsDrawImageRect($hGfx, $g_aAssets[$iAsset], $iDrawX, $iDrawY, $iDrawW, $iDrawH)
EndFunc

; === Entrée souris ==========================================================
; Retourne True si le clic est consommé.
Func ChezSoi_HandleClick($iMouseX, $iMouseY)
    ; Bouton « Grandes vacances » (sidebar) : ouvre l'ecran Grandes vacances
    ; (issue #391). La zone cliquable est en coords ecran (repositionnee par
    ; ChezSoi_Render apres blit). Le retour se fera vers « Chez soi ».
    If RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY) Then
        ; Grise une fois toutes les competences possedees (issue #1367).
        If Not RenderOutGameUi_IsSeasonBreakEnabled() Then Return True
        ChezSoi_Exit()
        GrandesVacances_Enter(True)
        Return True
    EndIf

    ; Mode debug : clic sur une icone de la grille de competences = toggle obtenu/vu.
    If $g_bChezSoiDebugMode And $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES Then
        For $i = 0 To UBound($g_aChezSoiSkillRects) - 1
            Local $iSx = Int($g_aChezSoiSkillRects[$i][0])
            Local $iSy = Int($g_aChezSoiSkillRects[$i][1])
            Local $iSw = Int($g_aChezSoiSkillRects[$i][2])
            Local $iSh = Int($g_aChezSoiSkillRects[$i][3])
            If $iSw <= 0 Or $iSh <= 0 Then
                ContinueLoop
            EndIf
            If HitTest_PointInRect($iMouseX, $iMouseY, $iSx, $iSy, $iSx + $iSw, $iSy + $iSh) Then
                ; Ctrl+clic : toggle de masse sur tout le type ; sinon toggle unitaire.
                If Input_IsKeyDown(0x11) Then
                    ChezSoi_DebugToggleSkillType($g_aChezSoiSkillRects[$i][4], Int($g_aChezSoiSkillRects[$i][5]))
                Else
                    ChezSoi_DebugToggleSkill($g_aChezSoiSkillRects[$i][4], Int($g_aChezSoiSkillRects[$i][5]))
                EndIf
                Return True
            EndIf
        Next
    EndIf

    ; Mode debug, onglet collection (issue #1403) : clic sur un objet = possede <->
    ; manquant.
    If $g_bChezSoiDebugMode And $g_iChezSoiTab = $CHEZ_SOI_TAB_COLLECTION Then
        Local $iItemHit = ChezSoi_GetCollectionRectAt($iMouseX, $iMouseY)
        If $iItemHit >= 0 Then
            Local $iItemId = Int($g_aChezSoiCollectionRects[$iItemHit][4])
            CollectionItems_DebugSetOwned($iItemId, Not CollectionItems_IsUnlocked($iItemId))
            $g_iChezSoiHoveredItem = -1
            Return True
        EndIf
    EndIf

    ; Hors debug : clic sur un passif obtenu = activation / désactivation (issue #1392).
    If Not $g_bChezSoiDebugMode And $g_iChezSoiTab = $CHEZ_SOI_TAB_COMPETENCES Then
        Local $iSkillHit = ChezSoi_GetSkillRectAt($iMouseX, $iMouseY)
        If $iSkillHit >= 0 And $g_aChezSoiSkillRects[$iSkillHit][4] = $SKILL_CHOICE_TYPE_PASSIVE Then
            If SkillChoice_TogglePassive(Int($g_aChezSoiSkillRects[$iSkillHit][5])) Then
                Return True
            EndIf
        EndIf
    EndIf

    ; Interrupteur des silhouettes de l'onglet collection (issue #1394).
    If $g_iChezSoiTab = $CHEZ_SOI_TAB_COLLECTION Then
        Local $iTx = Int($g_aChezSoiMissingToggleRect[0][0])
        Local $iTy = Int($g_aChezSoiMissingToggleRect[0][1])
        Local $iTw = Int($g_aChezSoiMissingToggleRect[0][2])
        Local $iTh = Int($g_aChezSoiMissingToggleRect[0][3])
        If $iTw > 0 And $iTh > 0 And HitTest_PointInRect($iMouseX, $iMouseY, $iTx, $iTy, $iTx + $iTw, $iTy + $iTh) Then
            ChezSoi_ToggleShowMissing()
            Return True
        EndIf
    EndIf

    For $i = 0 To 1
        Local $iX = Int($g_aChezSoiTabRects[$i][0])
        Local $iY = Int($g_aChezSoiTabRects[$i][1])
        Local $iW = Int($g_aChezSoiTabRects[$i][2])
        Local $iH = Int($g_aChezSoiTabRects[$i][3])
        If $iW <= 0 Or $iH <= 0 Then
            ContinueLoop
        EndIf
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            ChezSoi_SetTab($i)
            Return True
        EndIf
    Next
    Return False
EndFunc

; Index dans $g_aChezSoiCollectionRects de l'objet sous la souris, -1 sinon.
Func ChezSoi_GetCollectionRectAt($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aChezSoiCollectionRects) - 1
        Local $iSx = Int($g_aChezSoiCollectionRects[$i][0])
        Local $iSy = Int($g_aChezSoiCollectionRects[$i][1])
        Local $iSw = Int($g_aChezSoiCollectionRects[$i][2])
        Local $iSh = Int($g_aChezSoiCollectionRects[$i][3])
        If $iSw <= 0 Or $iSh <= 0 Then ContinueLoop
        If HitTest_PointInRect($iMouseX, $iMouseY, $iSx, $iSy, $iSx + $iSw, $iSy + $iSh) Then Return $i
    Next
    Return -1
EndFunc

; Clic droit (issue #1403) : en mode debug, onglet collection, l'objet clique
; devient le prochain objet obtenu ; un second clic droit sur lui l'annule.
; True si le clic est consomme.
Func ChezSoi_HandleRightClick($iMouseX, $iMouseY)
    If Not $g_bChezSoiDebugMode Or $g_iChezSoiTab <> $CHEZ_SOI_TAB_COLLECTION Then Return False
    Local $iItemHit = ChezSoi_GetCollectionRectAt($iMouseX, $iMouseY)
    If $iItemHit < 0 Then Return False
    Local $iItemId = Int($g_aChezSoiCollectionRects[$iItemHit][4])
    CollectionItems_SetForcedNext(($iItemId = CollectionItems_GetForcedNext()) ? -1 : $iItemId)
    Return True
EndFunc

; Glow de l'objet force (issue #1403), autour de l'image $hImage posee en
; ($iX, $iY). Bitmap construit une fois par objet force.
Func ChezSoi_DrawForcedGlow($hGfx, $iItemId, $hImage, $iX, $iY)
    If $hImage = 0 Then Return
    If $g_hChezSoiForcedGlow = 0 Or $g_iChezSoiForcedGlowItem <> $iItemId Then
        ChezSoi_DisposeForcedGlow()
        Local $aKernel = Render_BuildGlowKernelOffsets($CHEZ_SOI_FORCED_ITEM_GLOW_RADIUS, $CHEZ_SOI_FORCED_ITEM_GLOW_RGB, True)
        $g_hChezSoiForcedGlow = Render_CreateGlowBitmapFromSource($hImage, $aKernel, $CHEZ_SOI_FORCED_ITEM_GLOW_RADIUS)
        $g_iChezSoiForcedGlowItem = $iItemId
        If $g_hChezSoiForcedGlow <> 0 Then Render_RegisterDisposer("ChezSoi_DisposeForcedGlow")
    EndIf
    If $g_hChezSoiForcedGlow = 0 Then Return
    ; Copie PARGB (issue #1039).
    _GDIPlus_GraphicsDrawImage($hGfx, Render_GetGlowBlitBitmap($g_hChezSoiForcedGlow), _
            $iX - $CHEZ_SOI_FORCED_ITEM_GLOW_RADIUS, $iY - $CHEZ_SOI_FORCED_ITEM_GLOW_RADIUS)
EndFunc

Func ChezSoi_DisposeForcedGlow()
    If $g_hChezSoiForcedGlow <> 0 Then
        ; Glow passe par le cache des copies fondues (issue #1077).
        Render_DisposeGlowBitmap($g_hChezSoiForcedGlow)
        $g_hChezSoiForcedGlow = 0
    EndIf
    $g_iChezSoiForcedGlowItem = -1
EndFunc
