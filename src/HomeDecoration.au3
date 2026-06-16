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
    $HOMEDECO_SOL_SDB, _
    $HOMEDECO_MUR_SDB, _
    $HOMEDECO_BAIGNOIRE, _
    $HOMEDECO_LAVABO, _
    $HOMEDECO_WC, _
    $HOMEDECO_TABLE_BASSE, _
    $HOMEDECO_CANAPE, _
    $HOMEDECO_LIT, _
    $HOMEDECO_COUNT

; Asset de base (variante 0) de chaque categorie.
Global $g_aHomeDecoBaseAsset[$HOMEDECO_COUNT] = [ _
    $ASSET_HOME_APPART_WALLPAPER_0, _
    $ASSET_HOME_APPART_GROUND_0, _
    $ASSET_HOME_SDB_GROUND_0, _
    $ASSET_HOME_SDB_MUR_0, _
    $ASSET_HOME_APPART_BAIGNOIRE_0, _
    $ASSET_HOME_APPART_LAVABO_0, _
    $ASSET_HOME_WC_0, _
    $ASSET_HOME_TABLE_BASSE_0, _
    $ASSET_HOME_CANAPE_0, _
    $ASSET_HOME_LIT_0]

; Nombre de variantes disponibles par categorie.
;  - Mur chambre = papier peint (WALLPAPER_0..7), 8 variantes.
;  - Mur SdB pilote 3 murs a la fois (MUR_FOND, SDB_MUR, SDB_MUR_EXT), tous a
;    2 variantes : on cycle donc sur 2 etats. Cf. HomeDeco_GetMurFondAsset /
;    HomeDeco_GetSdbMurExtAsset ; le mur SdB lui-meme passe par HomeDeco_GetAsset.
Global $g_aHomeDecoVariantCount[$HOMEDECO_COUNT] = [8, 4, 3, 2, 3, 2, 3, 4, 5, 6]

; Variante par defaut : une nouvelle partie demarre avec toutes les categories
; sur l'index 0 (asset _0). Pour les categories composites, l'index 0 vaut
; WALLPAPER_0 (mur chambre), MUR_FOND_0 / SDB_MUR_0 / SDB_MUR_EXT_0 (mur SdB) et
; CANAPE_0 sans surcouche (canape).
Global $g_aHomeDecoDefault[$HOMEDECO_COUNT] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

; Variante actuellement selectionnee par categorie (initialisee aux defauts ;
; ecrasee par le chargement de la sauvegarde si une partie existe).
Global $g_aHomeDecoVariant[$HOMEDECO_COUNT] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

; Marque le decor statique Home a reconstruire apres un changement de variante
; (le decor de la piece est mis en cache dans un bitmap statique, cf.
; Render_DrawStaticScene).
Global $g_bHomeDecoStaticDirty = False

Func HomeDeco_ResetToDefaults()
    For $i = 0 To $HOMEDECO_COUNT - 1
        $g_aHomeDecoVariant[$i] = $g_aHomeDecoDefault[$i]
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
; NB : ne pas utiliser pour $HOMEDECO_MUR_CHAMBRE (rotation composite, cf.
; HomeDeco_GetMurChambre*).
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
; Mur SdB applique le meme index a tous les murs structurels : fond de l'appart
; (MUR_FOND), mur de la salle de bain (SDB_MUR) et son mur exterieur
; (SDB_MUR_EXT). Ils basculent donc ensemble. Le SDB_MUR passe directement par
; HomeDeco_GetAsset($HOMEDECO_MUR_SDB) (base SDB_MUR_0) ; les deux autres murs
; reutilisent ce meme index via les fonctions ci-dessous.

; Fond de mur de l'appart, pilote par Mur SdB.
Func HomeDeco_GetMurFondAsset()
    Return $ASSET_HOME_MUR_FOND_0 + HomeDeco_GetVariant($HOMEDECO_MUR_SDB)
EndFunc

; Mur exterieur de la salle de bain, pilote par Mur SdB.
Func HomeDeco_GetSdbMurExtAsset()
    Return $ASSET_HOME_SDB_MUR_EXT_0 + HomeDeco_GetVariant($HOMEDECO_MUR_SDB)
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

; Passe a la variante suivante (avec retour au debut), persiste et invalide le
; cache du decor statique.
Func HomeDeco_Cycle($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then
        Return
    EndIf
    HomeDeco_SetVariant($iCategory, HomeDeco_GetVariant($iCategory) + 1)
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
EndFunc
