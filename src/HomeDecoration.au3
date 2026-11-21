#include-once

; === Personnalisation de la deco de la scene Home ===========================
;
; Permet au joueur de choisir la frame de chaque element de deco de la scene
; Home (mur, sol, mobilier...), comme le HomeCustomizer de l'original. Le choix
; est conserve dans $g_aHomeDecoFrame (la frame de l'original, 1..N, par
; categorie) et persiste dans la colonne TEXT `home_decoration` de la table
; `teacher` (cf. SavePersistence.au3). Frames disponibles, couleur et frames
; teintables : HomeUnlocks.au3 / HomeCustomRules.au3 (issue #1378).
;
; Asset d'une frame : `asset_de_base + frame - 1` (enums $ASSET_HOME_*_0..N
; consecutifs dans main.au3), sauf mur chambre et canape (cf.
; HomeDeco_GetFrameAsset).

; Categories de deco (index dans les tableaux paralleles ci-dessous).
Global Enum _
    $HOMEDECO_MUR_CHAMBRE, _
    $HOMEDECO_SOL_CHAMBRE, _
    $HOMEDECO_MUR_SDB, _
    $HOMEDECO_SOL_SDB, _
    $HOMEDECO_BAIGNOIRE, _
    $HOMEDECO_LAVABO, _
    $HOMEDECO_WC, _
    $HOMEDECO_TABLE_BASSE, _
    $HOMEDECO_CANAPE, _
    $HOMEDECO_LIT, _
    $HOMEDECO_MUR_EXT, _
    $HOMEDECO_COUNT

; Id de l'element dans l'original (tables home_custom / home_custom_frames).
Global $g_aHomeDecoElementId[$HOMEDECO_COUNT] = [ _
    "roomWall", "roomGround", "bathWall", "bathGround", "bath", "sink", _
    "wc", "smallTable", "sofa", "bed", "base"]

; Asset de base (frame 1) de chaque categorie.
Global $g_aHomeDecoBaseAsset[$HOMEDECO_COUNT] = [ _
    $ASSET_HOME_APPART_WALLPAPER_0, _
    $ASSET_HOME_APPART_GROUND_0, _
    $ASSET_HOME_APPART_WALLPAPER_ALT_1, _
    $ASSET_HOME_SDB_GROUND_0, _
    $ASSET_HOME_APPART_BAIGNOIRE_0, _
    $ASSET_HOME_APPART_LAVABO_0, _
    $ASSET_HOME_WC_0, _
    $ASSET_HOME_TABLE_BASSE_0, _
    $ASSET_HOME_CANAPE_0, _
    $ASSET_HOME_LIT_0, _
    $ASSET_HOME_SDB_MUR_EXT_0]

; Nombre de frames du clip de l'original par categorie (sprites du SWF). La
; frame 8 du mur chambre, que le XML ne donne jamais, reste dessinable mais
; n'est jamais proposee ; la frame 4 du sol chambre (parquet fonce) l'est,
; par ecart voulu (cf. Save_EnsureHomeCustom).
;  - Mur SdB : papier peint de la SdB, TOUJOURS affiche en overlay (frame 1 =
;    WALLPAPER_ALT_1, frame 2 = WALLPAPER_ALT_2).
;  - Murs exterieurs : pilote (meme frame) le fond de mur appart (MUR_FOND), le
;    mur de la SdB (SDB_MUR) ET le mur exterieur de la SdB (SDB_MUR_EXT), comme
;    les replications de `base` dans l'original (Appart._base, MurBain._wall).
Global $g_aHomeDecoFrameCount[$HOMEDECO_COUNT] = [9, 4, 2, 3, 3, 2, 3, 4, 4, 6, 2]

; Frame actuellement selectionnee par categorie (frame 1 = initialisation ;
; ecrasee par le chargement de la sauvegarde si une partie existe).
Global $g_aHomeDecoFrame[$HOMEDECO_COUNT] = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]

; Couleur (teinte) memorisee par categorie (curColor). -1 = aucune teinte ;
; sinon RGB packe 0xRRGGBB issu du nuancier (cf. HomeDeco_HslToRgb). Elle n'est
; appliquee que sur une frame teintable (HomeDeco_GetTintAttr) et reste
; memorisee sur une frame qui ne l'est pas.
Global $g_aHomeDecoColor[$HOMEDECO_COUNT] = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]

; Frames teintables par categorie (index = frame), construit au chargement des
; tables de reference (HomeDeco_BuildColorableTable) : le rendu l'interroge a
; chaque dessin.
Global Const $HOMEDECO_MAX_FRAMES = 10
Global $g_abHomeDecoColorable[$HOMEDECO_COUNT][$HOMEDECO_MAX_FRAMES]

; Cache des ImageAttributes de teinte (un par categorie). Construit a la demande
; et invalide a chaque changement de couleur. 0 / "" = non construit.
Global $g_ahHomeDecoTintAttr[$HOMEDECO_COUNT]

; Variantes teintees pre-rendues, indexees par asset (issue #565) : la teinte
; par matrice couleur est le chemin lent de GDI+ ; appliquee chaque frame sur
; les elements dessines en direct (canape...), elle coutait ~0,2 ms par draw.
; On la cuit une fois dans un bitmap PARGB a la taille source, le dessin par
; frame redevient un DrawImage rapide. Invalide en bloc au changement de
; couleur (rare). Tableau redimensionne paresseusement sur $g_aAssets.
Global $g_ahHomeDecoTintedAssets[1]

; Marque le decor statique Home a reconstruire apres un changement de variante
; (le decor de la piece est mis en cache dans un bitmap statique, cf.
; Render_DrawStaticScene).
Global $g_bHomeDecoStaticDirty = False

Func HomeDeco_ResetToDefaults()
    For $i = 0 To $HOMEDECO_COUNT - 1
        $g_aHomeDecoFrame[$i] = 1
    Next
EndFunc

Func HomeDeco_ResetColorsToDefaults()
    For $i = 0 To $HOMEDECO_COUNT - 1
        HomeDeco_InvalidateTintAttr($i)
        $g_aHomeDecoColor[$i] = -1
    Next
EndFunc

Func HomeDeco_GetElementId($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then Return ""
    Return $g_aHomeDecoElementId[$iCategory]
EndFunc

; Frame courante (1..N) d'une categorie.
Func HomeDeco_GetFrame($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return 1
    EndIf
    Local $iFrame = Int($g_aHomeDecoFrame[$iCategory])
    If $iFrame < 1 Or $iFrame > $g_aHomeDecoFrameCount[$iCategory] Then
        $iFrame = 1
    EndIf
    Return $iFrame
EndFunc

; Fixe la frame d'une categorie (hors bornes du clip : frame 1).
Func HomeDeco_SetFrame($iCategory, $iFrame)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return
    EndIf
    $iFrame = Int($iFrame)
    If $iFrame < 1 Or $iFrame > $g_aHomeDecoFrameCount[$iCategory] Then
        $iFrame = 1
    EndIf
    $g_aHomeDecoFrame[$iCategory] = $iFrame
EndFunc

; Asset d'une frame de categorie. Mur chambre : la frame 3 (platre peint) a son
; propre asset, les frames suivantes decalent d'un cran. Canape : la frame 4
; reprend le corps de la frame 3 (+ surcouche, cf. HomeDeco_CanapeHasSuper).
Func HomeDeco_GetFrameAsset($iCategory, $iFrame)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return 0
    EndIf
    Switch $iCategory
        Case $HOMEDECO_MUR_CHAMBRE
            If $iFrame = 3 Then Return $ASSET_HOME_APPART_WALLPAPER_PEINT
            If $iFrame > 3 Then Return $ASSET_HOME_APPART_WALLPAPER_0 + $iFrame - 2
        Case $HOMEDECO_CANAPE
            If $iFrame >= 4 Then Return $ASSET_HOME_CANAPE_2
    EndSwitch
    Return $g_aHomeDecoBaseAsset[$iCategory] + $iFrame - 1
EndFunc

; Asset effectif a dessiner pour une categorie (frame courante).
Func HomeDeco_GetAsset($iCategory)
    Return HomeDeco_GetFrameAsset($iCategory, HomeDeco_GetFrame($iCategory))
EndFunc

; Remplit $g_abHomeDecoColorable depuis la reference home_custom_frames
; (appele par HomeUnlocks_LoadDefinitions).
Func HomeDeco_BuildColorableTable(ByRef $aColorable)
    For $i = 0 To $HOMEDECO_COUNT - 1
        For $f = 0 To $HOMEDECO_MAX_FRAMES - 1
            $g_abHomeDecoColorable[$i][$f] = HomeCustomRules_IsColorable($aColorable, $g_aHomeDecoElementId[$i], $f)
        Next
    Next
EndFunc

; La frame courante de la categorie est-elle teintable (skinnableCanBeColored) ?
Func HomeDeco_IsCurrentFrameColorable($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then Return False
    Local $iFrame = HomeDeco_GetFrame($iCategory)
    If $iFrame >= $HOMEDECO_MAX_FRAMES Then Return False
    Return $g_abHomeDecoColorable[$iCategory][$iFrame]
EndFunc

; === Murs : categories composites ==========================================
; Mur chambre = papier peint uniquement, via HomeDeco_GetAsset. Le fond de mur
; de l'appart n'est PAS pilote par cette categorie.
;
; Mur SdB : cette categorie ne pilote QUE l'overlay de papier peint, TOUJOURS
; dessine par-dessus le mur de la SdB. Cf. RenderHome.
;
; Murs exterieurs applique la meme frame au fond de l'appart (MUR_FOND), au mur
; de la salle de bain (SDB_MUR) et a son mur exterieur (SDB_MUR_EXT), teinte
; comprise (replications de `base`).

; Papier peint de la salle de bain, pilote par "Mur SdB".
Func HomeDeco_GetSdbWallpaperAsset()
    Return HomeDeco_GetAsset($HOMEDECO_MUR_SDB)
EndFunc

; Fond de mur de l'appart, pilote par Murs exterieurs.
Func HomeDeco_GetMurFondAsset()
    Return $ASSET_HOME_MUR_FOND_0 + HomeDeco_GetFrame($HOMEDECO_MUR_EXT) - 1
EndFunc

; Mur exterieur de la salle de bain, pilote par Murs exterieurs.
Func HomeDeco_GetSdbMurExtAsset()
    Return $ASSET_HOME_SDB_MUR_EXT_0 + HomeDeco_GetFrame($HOMEDECO_MUR_EXT) - 1
EndFunc

; Mur de la salle de bain, pilote par Murs exterieurs.
Func HomeDeco_GetSdbMurAsset()
    Return $ASSET_HOME_SDB_MUR_0 + HomeDeco_GetFrame($HOMEDECO_MUR_EXT) - 1
EndFunc

; === Canape ================================================================
; 4 frames : CANAPE_0..2, puis la frame 4 = corps de la frame 3 + CANAP_SUPER
; (surcouche), teintes ensemble.
Func HomeDeco_GetCanapeAsset()
    Return HomeDeco_GetAsset($HOMEDECO_CANAPE)
EndFunc

Func HomeDeco_CanapeHasSuper()
    Return (HomeDeco_GetFrame($HOMEDECO_CANAPE) = 4)
EndFunc

; === Couleur (teinte) ======================================================
; Une couleur choisie dans le nuancier teinte la texture de l'element tout en
; conservant ses motifs (teinte par multiplication, cf.
; Render_CreateTintImageAttributes). La couleur est persistee en base, et
; appliquee seulement si la frame courante est teintable (applyColor).

Func HomeDeco_GetColor($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return -1
    EndIf
    Return $g_aHomeDecoColor[$iCategory]
EndFunc

Func HomeDeco_HasColor($iCategory)
    Return (HomeDeco_GetColor($iCategory) >= 0)
EndFunc

; Definit (ou retire si $iRgb < 0) la couleur d'une categorie, invalide le cache
; de teinte + le decor statique, puis persiste.
Func HomeDeco_SetColor($iCategory, $iRgb)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return
    EndIf
    If $iRgb < 0 Then
        $iRgb = -1
    EndIf
    $g_aHomeDecoColor[$iCategory] = $iRgb
    HomeDeco_InvalidateTintAttr($iCategory)
    HomeDeco_MarkStaticDirty()
    Save_SaveTeacherState()
EndFunc

Func HomeDeco_ClearColor($iCategory)
    HomeDeco_SetColor($iCategory, -1)
EndFunc

; ImageAttributes de teinte de la categorie (0 si aucune couleur ou si la frame
; courante n'est pas teintable : la couleur memorisee n'est alors pas
; appliquee). Construit a la demande et mis en cache pour eviter une allocation
; par frame sur les elements dessines en direct (mur SdB exterieur).
Func HomeDeco_GetTintAttr($iCategory)
    If HomeCustomRules_AppliedColor(HomeDeco_GetColor($iCategory), HomeDeco_IsCurrentFrameColorable($iCategory)) < 0 Then
        Return 0
    EndIf
    Local $hAttr = $g_ahHomeDecoTintAttr[$iCategory]
    If $hAttr <> 0 And $hAttr <> "" Then
        Return $hAttr
    EndIf
    $hAttr = Render_CreateTintImageAttributes(HomeDeco_GetColor($iCategory))
    $g_ahHomeDecoTintAttr[$iCategory] = $hAttr
    Return $hAttr
EndFunc

Func HomeDeco_InvalidateTintAttr($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return
    EndIf
    Local $hAttr = $g_ahHomeDecoTintAttr[$iCategory]
    If $hAttr <> 0 And $hAttr <> "" Then
        _GDIPlus_ImageAttributesDispose($hAttr)
    EndIf
    $g_ahHomeDecoTintAttr[$iCategory] = 0
    ; Une teinte a change : les variantes teintees pre-rendues sont perimees.
    HomeDeco_DisposeTintedAssets()
EndFunc

Func HomeDeco_DisposeTintedAssets()
    For $i = 0 To UBound($g_ahHomeDecoTintedAssets) - 1
        If $g_ahHomeDecoTintedAssets[$i] <> 0 Then
            _GDIPlus_BitmapDispose($g_ahHomeDecoTintedAssets[$i])
            $g_ahHomeDecoTintedAssets[$i] = 0
        EndIf
    Next
EndFunc

; Bitmap teinte pre-rendu de l'asset (construit a la demande). 0 si echec :
; l'appelant retombe sur le dessin teinte direct.
Func HomeDeco_GetTintedAssetBitmap($iAsset, $hAttr)
    If UBound($g_ahHomeDecoTintedAssets) < UBound($g_aAssets) Then
        ReDim $g_ahHomeDecoTintedAssets[UBound($g_aAssets)]
    EndIf
    If $iAsset < 0 Or $iAsset >= UBound($g_ahHomeDecoTintedAssets) Then
        Return 0
    EndIf
    If $g_ahHomeDecoTintedAssets[$iAsset] <> 0 Then
        Return $g_ahHomeDecoTintedAssets[$iAsset]
    EndIf

    Local $iWidth = Render_GetAssetWidth($iAsset)
    Local $iHeight = Render_GetAssetHeight($iAsset)
    If $iWidth < 1 Or $iHeight < 1 Then
        Return 0
    EndIf

    Local $hGfx = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hGfx)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    ; Aucun mode pose ici (simple recopie teintee) : allocation seule mutualisee.
    _GDIPlus_GraphicsClear($hGfx, 0x00000000)
    ; Teinte appliquee une seule fois, a l'echelle source (la mise a l'echelle
    ; du blit par frame est en NearestNeighbor : resultat identique).
    _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_aAssets[$iAsset], 0, 0, $iWidth, $iHeight, 0, 0, $iWidth, $iHeight, $hAttr)
    _GDIPlus_GraphicsDispose($hGfx)

    $g_ahHomeDecoTintedAssets[$iAsset] = $hBitmap
    Return $hBitmap
EndFunc

; Dessine un asset en appliquant la teinte de la categorie (ou sans teinte si
; aucune couleur n'est definie).
Func HomeDeco_DrawAsset($hGraphics, $iCategory, $iAsset, $iWorldX, $iWorldY)
    Local $hAttr = HomeDeco_GetTintAttr($iCategory)
    If $hAttr = 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $iWorldX, $iWorldY)
        Return
    EndIf

    ; Variante teintee pre-rendue (issue #565) : blit rapide au lieu de la
    ; matrice couleur par frame. Fallback en dessin teinte direct si echec.
    Local $hTinted = HomeDeco_GetTintedAssetBitmap($iAsset, $hAttr)
    If $hTinted = 0 Then
        Render_DrawAssetWorldToGraphicsTinted($hGraphics, $iAsset, $iWorldX, $iWorldY, $hAttr)
        Return
    EndIf

    If Not Render_IsWorldAssetVisible($iAsset, $iWorldX, $iWorldY) Then
        Return
    EndIf
    Local $iWidth = Render_GetAssetWidth($iAsset)
    Local $iHeight = Render_GetAssetHeight($iAsset)
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hTinted, 0, 0, $iWidth, $iHeight, _
            Render_WorldToScreenX($iWorldX), Render_WorldToScreenY($iWorldY), _
            Render_ScaledSize($iWidth), Render_ScaledSize($iHeight))
EndFunc

; Conversion HSL -> RGB packe 0xRRGGBB. $fH dans [0,360], $fS et $fL dans [0,1].
Func HomeDeco_HslToRgb($fH, $fS, $fL)
    Local $fC = (1 - Abs(2 * $fL - 1)) * $fS
    Local $fHp = $fH / 60
    Local $fX = $fC * (1 - Abs(Mod($fHp, 2) - 1))
    Local $fR1 = 0, $fG1 = 0, $fB1 = 0
    If $fHp < 1 Then
        $fR1 = $fC
        $fG1 = $fX
    ElseIf $fHp < 2 Then
        $fR1 = $fX
        $fG1 = $fC
    ElseIf $fHp < 3 Then
        $fG1 = $fC
        $fB1 = $fX
    ElseIf $fHp < 4 Then
        $fG1 = $fX
        $fB1 = $fC
    ElseIf $fHp < 5 Then
        $fR1 = $fX
        $fB1 = $fC
    Else
        $fR1 = $fC
        $fB1 = $fX
    EndIf
    Local $fM = $fL - $fC / 2
    Local $iR = Int(($fR1 + $fM) * 255 + 0.5)
    Local $iG = Int(($fG1 + $fM) * 255 + 0.5)
    Local $iB = Int(($fB1 + $fM) * 255 + 0.5)
    If $iR < 0 Then $iR = 0
    If $iR > 255 Then $iR = 255
    If $iG < 0 Then $iG = 0
    If $iG > 255 Then $iG = 255
    If $iB < 0 Then $iB = 0
    If $iB > 255 Then $iB = 255
    Return BitOR(BitShift($iR, -16), BitShift($iG, -8), $iB)
EndFunc

; Passe a la frame disponible suivante (nextFrame, retour au debut apres la
; derniere), persiste et invalide le cache du decor statique. La couleur
; memorisee reste : elle se reapplique d'elle-meme sur une frame teintable.
Func HomeDeco_Cycle($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return
    EndIf
    Local $aFrames = HomeUnlocks_GetFrames($iCategory)
    If UBound($aFrames) < 2 Then
        Return
    EndIf
    HomeDeco_SetFrame($iCategory, HomeCustomRules_NextFrame($aFrames, HomeDeco_GetFrame($iCategory)))
    HomeDeco_MarkStaticDirty()
    Save_SaveTeacherState()
EndFunc

Func HomeDeco_MarkStaticDirty()
    $g_bHomeDecoStaticDirty = True
EndFunc

Func HomeDeco_IsStaticDirty()
    Return $g_bHomeDecoStaticDirty
EndFunc

Func HomeDeco_ClearStaticDirty()
    $g_bHomeDecoStaticDirty = False
EndFunc

; Serialisation pour la persistance : frames (1..N) separees par des virgules.
Func HomeDeco_Serialize()
    Return Save_JoinIntList($g_aHomeDecoFrame)
EndFunc

; Chargement depuis la chaine persistee. Une chaine vide (nouvelle partie)
; conserve la frame 1 partout.
Func HomeDeco_Deserialize($sValue)
    If StringStripWS(String($sValue), 8) = "" Then
        HomeDeco_ResetToDefaults()
        Return
    EndIf
    Local $aParts = StringSplit($sValue, ",", 2)
    HomeDeco_ResetToDefaults()
    For $i = 0 To UBound($aParts) - 1
        If $i >= $HOMEDECO_COUNT Then
            ExitLoop
        EndIf
        HomeDeco_SetFrame($i, Number($aParts[$i]))
    Next
    HomeDeco_ClampFramesToUnlocked()
EndFunc

; Ramene a la premiere frame disponible toute categorie dont la frame
; enregistree n'est pas disponible au niveau courant (l'original refuse une
; frame hors allowedFrames).
Func HomeDeco_ClampFramesToUnlocked()
    For $i = 0 To $HOMEDECO_COUNT - 1
        Local $aFrames = HomeUnlocks_GetFrames($i)
        HomeDeco_SetFrame($i, HomeCustomRules_ValidFrame($aFrames, HomeDeco_GetFrame($i)))
    Next
EndFunc

; Serialisation des couleurs : liste d'entiers (RGB packe ou -1) separes par des
; virgules, alignee sur les categories.
Func HomeDeco_SerializeColors()
    Return Save_JoinIntList($g_aHomeDecoColor)
EndFunc

Func HomeDeco_DeserializeColors($sValue)
    HomeDeco_ResetColorsToDefaults()
    If StringStripWS(String($sValue), 8) = "" Then
        Return
    EndIf
    Local $aParts = StringSplit($sValue, ",", 2)
    For $i = 0 To UBound($aParts) - 1
        If $i >= $HOMEDECO_COUNT Then
            ExitLoop
        EndIf
        Local $iRgb = Int(Number($aParts[$i]))
        If $iRgb < 0 Then
            $iRgb = -1
        EndIf
        $g_aHomeDecoColor[$i] = $iRgb
    Next
    HomeDeco_ClampColorsToUnlocked()
EndFunc

; Retire la teinte de toute categorie dont la couleur n'est pas (ou plus)
; debloquee (sauvegardes anterieures / coherence apres rechargement).
Func HomeDeco_ClampColorsToUnlocked()
    For $i = 0 To $HOMEDECO_COUNT - 1
        If $g_aHomeDecoColor[$i] >= 0 And Not HomeUnlocks_IsColorUnlocked($i) Then
            HomeDeco_InvalidateTintAttr($i)
            $g_aHomeDecoColor[$i] = -1
        EndIf
    Next
EndFunc
