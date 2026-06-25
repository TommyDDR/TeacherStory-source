#include-once

; === Deblocage progressif des recompenses de personnalisation du Home =======
;
; Par defaut, seule la variante de base (_0) de chaque categorie de deco est
; disponible. Les variantes et couleurs supplementaires se debloquent selon le
; nombre TOTAL de missions terminees (lignes 'completed' de la table missions,
; cf. Save_GetCompletedMissionCount). Cf. issue #301.
;
; Chaque entree du tableau ci-dessous correspond a une ligne de la spec :
;   - un palier = nombre total de missions terminees requis (deja cumule) ;
;   - jusqu'a deux couples (categorie, variante) deverrouilles ;
;   - une categorie dont la COULEUR (teinte) devient disponible (-1 si aucune) ;
;   - la description affichee sur l'ecran « Mission accomplie ! » au franchissement.
;
; Le deblocage est entierement derive du compteur de missions : aucun etat
; supplementaire n'est persiste (le compteur l'est deja via la table missions).
; Les variantes d'une meme categorie se debloquant toujours dans l'ordre
; croissant, l'ensemble debloque d'une categorie est un prefixe 0..k.

Global Enum _
    $HOMEUNLOCK_THRESHOLD, _
    $HOMEUNLOCK_CAT1, _
    $HOMEUNLOCK_VAR1, _
    $HOMEUNLOCK_CAT2, _
    $HOMEUNLOCK_VAR2, _
    $HOMEUNLOCK_COLOR_CAT, _
    $HOMEUNLOCK_DESC, _
    $HOMEUNLOCK_FIELD_COUNT

; La derniere colonne stocke la CLE L10n du message (resolu au rendu, cf.
; HomeUnlocks_GetDescriptionsForThreshold). Les cles CustUnlock_* viennent de
; lang/fr/ui.txt (texte canonique : il corrige au passage quelques coquilles de
; l'ancien texte en dur). Le palier 48 combine deux deblocages en un message
; unique sans equivalent CustUnlock_* : cle manuelle CustUnlock_bathWallExt_1.
Global $g_aHomeUnlocks[28][$HOMEUNLOCK_FIELD_COUNT] = [ _
    [1,   $HOMEDECO_WC,          1, -1,                  -1, -1,                  "CustUnlock_wc_1"], _
    [3,   $HOMEDECO_LIT,         1, -1,                  -1, -1,                  "CustUnlock_bed_1"], _
    [5,   $HOMEDECO_BAIGNOIRE,   1, -1,                  -1, -1,                  "CustUnlock_bath_1"], _
    [8,   $HOMEDECO_SOL_CHAMBRE, 1, -1,                  -1, $HOMEDECO_SOL_CHAMBRE, "CustUnlock_roomGround_1"], _
    [11,  $HOMEDECO_MUR_CHAMBRE, 1, -1,                  -1, -1,                  "CustUnlock_roomWall_1"], _
    [15,  $HOMEDECO_LAVABO,      1, -1,                  -1, -1,                  "CustUnlock_sink_1"], _
    [19,  -1,                    -1, -1,                 -1, $HOMEDECO_MUR_CHAMBRE, "CustUnlock_roomWall_2"], _
    [24,  $HOMEDECO_LIT,         2, -1,                  -1, -1,                  "CustUnlock_bed_2"], _
    [29,  $HOMEDECO_SOL_SDB,     1, -1,                  -1, $HOMEDECO_SOL_SDB,   "CustUnlock_bathGround_1"], _
    [35,  $HOMEDECO_TABLE_BASSE, 1, -1,                  -1, -1,                  "CustUnlock_smallTable_1"], _
    [41,  $HOMEDECO_CANAPE,      1, -1,                  -1, -1,                  "CustUnlock_sofa_1"], _
    [48,  $HOMEDECO_MUR_SDB,     1, $HOMEDECO_MUR_EXT,    1, $HOMEDECO_MUR_SDB,   "CustUnlock_bathWallExt_1"], _
    [55,  $HOMEDECO_MUR_CHAMBRE, 2, -1,                  -1, -1,                  "CustUnlock_roomWall_3"], _
    [63,  $HOMEDECO_CANAPE,      2, -1,                  -1, -1,                  "CustUnlock_sofa_2"], _
    [71,  $HOMEDECO_MUR_CHAMBRE, 3, -1,                  -1, -1,                  "CustUnlock_roomWall_4"], _
    [80,  $HOMEDECO_BAIGNOIRE,   2, -1,                  -1, -1,                  "CustUnlock_bath_2"], _
    [89,  $HOMEDECO_LIT,         3, -1,                  -1, -1,                  "CustUnlock_bed_3"], _
    [99,  $HOMEDECO_MUR_CHAMBRE, 4, -1,                  -1, -1,                  "CustUnlock_roomWall_5"], _
    [109, $HOMEDECO_SOL_CHAMBRE, 2, $HOMEDECO_SOL_CHAMBRE, 3, -1,                "CustUnlock_roomGround_2"], _
    [120, $HOMEDECO_TABLE_BASSE, 2, -1,                  -1, -1,                  "CustUnlock_smallTable_2"], _
    [131, $HOMEDECO_MUR_CHAMBRE, 5, $HOMEDECO_MUR_CHAMBRE, 6, -1,                "CustUnlock_roomWall_6"], _
    [143, $HOMEDECO_LIT,         4, -1,                  -1, -1,                  "CustUnlock_bed_4"], _
    [155, $HOMEDECO_CANAPE,      3, $HOMEDECO_CANAPE,    4, -1,                  "CustUnlock_sofa_3"], _
    [168, $HOMEDECO_TABLE_BASSE, 3, -1,                  -1, -1,                  "CustUnlock_smallTable_3"], _
    [181, $HOMEDECO_MUR_CHAMBRE, 7, -1,                  -1, -1,                  "CustUnlock_roomWall_7"], _
    [195, $HOMEDECO_SOL_SDB,     2, -1,                  -1, -1,                  "CustUnlock_bathGround_2"], _
    [209, $HOMEDECO_LIT,         5, -1,                  -1, -1,                  "CustUnlock_bed_5"], _
    [224, $HOMEDECO_WC,          2, -1,                  -1, -1,                  "CustUnlock_wc_2"]]

; True si la variante $iVariant de la categorie $iCategory est debloquee. La
; variante de base (0) l'est toujours.
Func HomeUnlocks_IsVariantUnlocked($iCategory, $iVariant)
    If $iVariant <= 0 Then
        Return True
    EndIf
    Local $iCount = Save_GetCompletedMissionCount()
    For $i = 0 To UBound($g_aHomeUnlocks) - 1
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_THRESHOLD]) > $iCount Then
            ContinueLoop
        EndIf
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_CAT1]) = $iCategory And Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_VAR1]) = $iVariant Then
            Return True
        EndIf
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_CAT2]) = $iCategory And Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_VAR2]) = $iVariant Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; True si la couleur (teinte) de la categorie $iCategory est debloquee.
Func HomeUnlocks_IsColorUnlocked($iCategory)
    Local $iCount = Save_GetCompletedMissionCount()
    For $i = 0 To UBound($g_aHomeUnlocks) - 1
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_THRESHOLD]) > $iCount Then
            ContinueLoop
        EndIf
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_COLOR_CAT]) = $iCategory Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; True si au moins une variante au-dela de la base est debloquee pour cette
; categorie (sert a griser les lignes du menu sans choix possible).
Func HomeUnlocks_HasUnlockedVariantBeyondBase($iCategory)
    Local $iCount = Save_GetCompletedMissionCount()
    For $i = 0 To UBound($g_aHomeUnlocks) - 1
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_THRESHOLD]) > $iCount Then
            ContinueLoop
        EndIf
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_CAT1]) = $iCategory And Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_VAR1]) >= 1 Then
            Return True
        EndIf
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_CAT2]) = $iCategory And Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_VAR2]) >= 1 Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Descriptions (tableau, eventuellement vide) des deblocages dont le palier vaut
; exactement $iThreshold. Sert au bloc « Niveau de vie augmenté : » du recap.
Func HomeUnlocks_GetDescriptionsForThreshold($iThreshold)
    Local $aDescs[0]
    For $i = 0 To UBound($g_aHomeUnlocks) - 1
        If Int($g_aHomeUnlocks[$i][$HOMEUNLOCK_THRESHOLD]) = $iThreshold Then
            ReDim $aDescs[UBound($aDescs) + 1]
            $aDescs[UBound($aDescs) - 1] = L10n_Get($g_aHomeUnlocks[$i][$HOMEUNLOCK_DESC])
        EndIf
    Next
    Return $aDescs
EndFunc
