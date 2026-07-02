#include-once

; === Personnalisation de la deco de la scene Home ===========================
;
; Permet au joueur de choisir la variante d'asset de chaque element de deco de
; la scene Home (mur, sol, mobilier...). Le choix est conserve dans
; $g_aHomeDecoVariant (un index de variante par categorie) et persiste dans la
; colonne TEXT `home_decoration` de la table `teacher` (cf. SavePersistence.au3).
;
; Les enums d'assets $ASSET_HOME_*_0..N etant consecutifs (cf. le Global Enum
; des assets dans main.au3), l'asset effectif d'une categorie vaut simplement
; `asset_de_base + index_de_variante`.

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

; Asset de base (variante 0) de chaque categorie.
Global $g_aHomeDecoBaseAsset[$HOMEDECO_COUNT] = [ _
    $ASSET_HOME_APPART_WALLPAPER_0, _
    $ASSET_HOME_APPART_GROUND_0, _
    $ASSET_HOME_SDB_MUR_0, _
    $ASSET_HOME_SDB_GROUND_0, _
    $ASSET_HOME_APPART_BAIGNOIRE_0, _
    $ASSET_HOME_APPART_LAVABO_0, _
    $ASSET_HOME_WC_0, _
    $ASSET_HOME_TABLE_BASSE_0, _
    $ASSET_HOME_CANAPE_0, _
    $ASSET_HOME_LIT_0, _
    $ASSET_HOME_SDB_MUR_EXT_0]

; Nombre de variantes disponibles par categorie.
;  - Mur chambre = papier peint (WALLPAPER_0..7), 8 variantes.
;  - Mur SdB : papier peint de la SdB, TOUJOURS affiche en overlay (2 variantes :
;    WALLPAPER_ALT_1 par defaut, WALLPAPER_ALT_2). Independant de la base du mur.
;    Cf. HomeDeco_GetSdbWallpaperAsset.
;  - Murs exterieurs : pilote (meme index, 2 variantes) le fond de mur appart
;    (MUR_FOND), le mur de la SdB (SDB_MUR) ET le mur exterieur de la SdB
;    (SDB_MUR_EXT). Ils basculent ensemble. Cf. HomeDeco_GetMurFondAsset /
;    HomeDeco_GetSdbMurAsset / HomeDeco_GetSdbMurExtAsset.
Global $g_aHomeDecoVariantCount[$HOMEDECO_COUNT] = [8, 4, 2, 3, 3, 2, 3, 4, 5, 6, 2]

; Variante par defaut : une nouvelle partie demarre avec toutes les categories
; sur l'index 0 (asset _0). Pour les categories composites, l'index 0 vaut
; WALLPAPER_0 (mur chambre), aucun papier peint de SdB (mur SdB),
; MUR_FOND_0 / SDB_MUR_0 / SDB_MUR_EXT_0 (murs exterieurs) et CANAPE_0 sans
; surcouche (canape).
Global $g_aHomeDecoDefault[$HOMEDECO_COUNT] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

; Variante actuellement selectionnee par categorie (initialisee aux defauts ;
; ecrasee par le chargement de la sauvegarde si une partie existe).
Global $g_aHomeDecoVariant[$HOMEDECO_COUNT] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

; Couleur (teinte) appliquee par categorie. -1 = aucune teinte (texture brute) ;
; sinon RGB packe 0xRRGGBB issu du nuancier (cf. HomeDeco_HslToRgb). Seules les
; categories disposant d'une ligne "> Couleur" dans le menu sont teintables, mais
; on garde un emplacement par categorie pour rester aligne sur $g_aHomeDecoVariant.
Global $g_aHomeDecoColor[$HOMEDECO_COUNT] = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]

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
        $g_aHomeDecoVariant[$i] = $g_aHomeDecoDefault[$i]
    Next
EndFunc

Func HomeDeco_ResetColorsToDefaults()
    For $i = 0 To $HOMEDECO_COUNT - 1
        HomeDeco_InvalidateTintAttr($i)
        $g_aHomeDecoColor[$i] = -1
    Next
EndFunc

Func HomeDeco_GetVariant($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return 0
    EndIf
    Local $iIndex = Int($g_aHomeDecoVariant[$iCategory])
    If $iIndex < 0 Or $iIndex >= $g_aHomeDecoVariantCount[$iCategory] Then
        $iIndex = $g_aHomeDecoDefault[$iCategory]
    EndIf
    Return $iIndex
EndFunc

Func HomeDeco_SetVariant($iCategory, $iIndex)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return
    EndIf
    Local $iCount = $g_aHomeDecoVariantCount[$iCategory]
    $iIndex = Mod(Int($iIndex), $iCount)
    If $iIndex < 0 Then
        $iIndex += $iCount
    EndIf
    $g_aHomeDecoVariant[$iCategory] = $iIndex
EndFunc

; Asset effectif a dessiner pour une categorie (base + variante selectionnee).
Func HomeDeco_GetAsset($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return 0
    EndIf
    Return $g_aHomeDecoBaseAsset[$iCategory] + HomeDeco_GetVariant($iCategory)
EndFunc

; === Murs : categories composites ==========================================
; Mur chambre = papier peint uniquement (WALLPAPER_0..7), via HomeDeco_GetAsset
; ($HOMEDECO_MUR_CHAMBRE, base WALLPAPER_0). Le fond de mur de l'appart n'est
; PAS pilote par cette categorie.
;
; Mur SdB : cette categorie ne pilote QUE l'overlay de papier peint, TOUJOURS
; dessine par-dessus le mur de la SdB (variante 0 = WALLPAPER_ALT_1 par defaut,
; variante 1 = WALLPAPER_ALT_2). Independant de la base du mur. Cf.
; HomeDeco_GetSdbWallpaperAsset et le rendu dans RenderHome.
;
; Murs exterieurs applique le meme index au fond de l'appart (MUR_FOND), au mur de
; la salle de bain (SDB_MUR) et a son mur exterieur (SDB_MUR_EXT). Ils basculent
; donc ensemble via les fonctions ci-dessous.

; Papier peint de la salle de bain : TOUJOURS affiche en overlay. Pilote par
; "Mur SdB" : variante 0 = WALLPAPER_ALT_1 (defaut), variante 1 = WALLPAPER_ALT_2.
Func HomeDeco_GetSdbWallpaperAsset()
    Return $ASSET_HOME_APPART_WALLPAPER_ALT_1 + HomeDeco_GetVariant($HOMEDECO_MUR_SDB)
EndFunc

; Fond de mur de l'appart, pilote par Murs exterieurs.
Func HomeDeco_GetMurFondAsset()
    Return $ASSET_HOME_MUR_FOND_0 + HomeDeco_GetVariant($HOMEDECO_MUR_EXT)
EndFunc

; Mur exterieur de la salle de bain, pilote par Murs exterieurs.
Func HomeDeco_GetSdbMurExtAsset()
    Return $ASSET_HOME_SDB_MUR_EXT_0 + HomeDeco_GetVariant($HOMEDECO_MUR_EXT)
EndFunc

; Mur de la salle de bain, pilote par Murs exterieurs.
Func HomeDeco_GetSdbMurAsset()
    Return $ASSET_HOME_SDB_MUR_0 + HomeDeco_GetVariant($HOMEDECO_MUR_EXT)
EndFunc

; === Canape : rotation composite ===========================================
; 5 etats : 0..3 -> CANAPE_0..3 ; 4 -> CANAPE_3 + CANAP_SUPER (surcouche).
Func HomeDeco_GetCanapeAsset()
    Local $iVariant = HomeDeco_GetVariant($HOMEDECO_CANAPE)
    If $iVariant >= 4 Then
        Return $ASSET_HOME_CANAPE_3
    EndIf
    Return $ASSET_HOME_CANAPE_0 + $iVariant
EndFunc

Func HomeDeco_CanapeHasSuper()
    Return (HomeDeco_GetVariant($HOMEDECO_CANAPE) = 4)
EndFunc

; === Couleur (teinte) ======================================================
; Une couleur choisie dans le nuancier teinte la texture de l'element tout en
; conservant ses motifs (teinte par multiplication, cf.
; Render_CreateTintImageAttributes). La couleur est persistee en base.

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

; ImageAttributes de teinte de la categorie (0 si aucune couleur). Construit a la
; demande et mis en cache pour eviter une allocation par frame sur les elements
; dessines en direct (mur SdB exterieur).
Func HomeDeco_GetTintAttr($iCategory)
    If Not HomeDeco_HasColor($iCategory) Then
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

    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight, $GDIP_PXF32PARGB)
    If $hBitmap = 0 Then
        Return 0
    EndIf
    Local $hGfx = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    If $hGfx = 0 Then
        _GDIPlus_BitmapDispose($hBitmap)
        Return 0
    EndIf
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

; Passe a la variante DEBLOQUEE suivante (avec retour au debut), persiste et
; invalide le cache du decor statique. Les variantes verrouillees (cf.
; HomeUnlocks) sont ignorees. Si aucune autre variante n'est debloquee, ne fait
; rien (la categorie reste sur la variante courante).
Func HomeDeco_Cycle($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return
    EndIf
    Local $iCount = $g_aHomeDecoVariantCount[$iCategory]
    Local $iCurrent = HomeDeco_GetVariant($iCategory)
    For $iStep = 1 To $iCount - 1
        Local $iNext = Mod($iCurrent + $iStep, $iCount)
        If HomeUnlocks_IsVariantUnlocked($iCategory, $iNext) Then
            HomeDeco_SetVariant($iCategory, $iNext)
            HomeDeco_MarkStaticDirty()
            Save_SaveTeacherState()
            Return
        EndIf
    Next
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

; Serialisation pour la persistance : liste d'index separes par des virgules.
Func HomeDeco_Serialize()
    Return Save_JoinIntList($g_aHomeDecoVariant)
EndFunc

; Chargement depuis la chaine persistee. Une chaine vide (nouvelle partie ou
; ancienne sauvegarde) conserve les variantes par defaut.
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
        HomeDeco_SetVariant($i, Number($aParts[$i]))
    Next
    HomeDeco_ClampVariantsToUnlocked()
EndFunc

; Ramene a la variante de base toute categorie dont la variante selectionnee est
; desormais verrouillee (sauvegardes anterieures au deblocage progressif, ou
; coherence apres rechargement). Cf. HomeUnlocks.
Func HomeDeco_ClampVariantsToUnlocked()
    For $i = 0 To $HOMEDECO_COUNT - 1
        If Not HomeUnlocks_IsVariantUnlocked($i, HomeDeco_GetVariant($i)) Then
            $g_aHomeDecoVariant[$i] = $g_aHomeDecoDefault[$i]
        EndIf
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
