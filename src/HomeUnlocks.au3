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

Global $g_aHomeUnlocks[28][$HOMEUNLOCK_FIELD_COUNT] = [ _
    [1,   $HOMEDECO_WC,          1, -1,                  -1, -1,                  "C'est tout de même mieux qu'un trou non?"], _
    [3,   $HOMEDECO_LIT,         1, -1,                  -1, -1,                  "Nouveau lit disponible ! Ok, ce sont des cartons, mais c'est quand même mieux que de la paille qui pique."], _
    [5,   $HOMEDECO_BAIGNOIRE,   1, -1,                  -1, -1,                  "Douche disponible ! Mais il y a encore du boulot pour que ça ressemble à une vraie salle de bain…"], _
    [8,   $HOMEDECO_SOL_CHAMBRE, 1, -1,                  -1, $HOMEDECO_SOL_CHAMBRE, "Moquette disponible pour votre chambre ! Vous pouvez même changer la couleur."], _
    [11,  $HOMEDECO_MUR_CHAMBRE, 1, -1,                  -1, -1,                  "Mur rénové en plâtre disponible !"], _
    [15,  $HOMEDECO_LAVABO,      1, -1,                  -1, -1,                  "Lavabo disponible ! C'est plus pratique pour se brosser les dents."], _
    [19,  -1,                    -1, -1,                 -1, $HOMEDECO_MUR_CHAMBRE, "Peinture disponible ! Vous pouvez changer la couleur de votre mur en plâtre."], _
    [24,  $HOMEDECO_LIT,         2, -1,                  -1, -1,                  "Nouveau lit disponible ! Cette fois, c'est un vrai matelas."], _
    [29,  $HOMEDECO_SOL_SDB,     1, -1,                  -1, $HOMEDECO_SOL_SDB,   "Carrelage de salle de bain disponible ! Vous pouvez même choisir la couleur."], _
    [35,  $HOMEDECO_TABLE_BASSE, 1, -1,                  -1, -1,                  "Table basse disponible ! C'est tout de même mieux que des cartons."], _
    [41,  $HOMEDECO_CANAPE,      1, -1,                  -1, -1,                  "Nouveau canapé disponible ! Enfin, nouveau… C'est juste un vieux canapé usé récupéré en bas."], _
    [48,  $HOMEDECO_MUR_SDB,     1, -1,                  -1, $HOMEDECO_MUR_SDB,   "Nouveaux murs disponibles ! Vous pouvez changer la couleur extérieure et les plinthes."], _
    [55,  $HOMEDECO_MUR_CHAMBRE, 2, -1,                  -1, -1,                  "Papier peint motif fleurs disponible ! Vous pouvez même changer la couleur."], _
    [63,  $HOMEDECO_CANAPE,      2, -1,                  -1, $HOMEDECO_CANAPE,    "Nouveau canapé disponible ! En cuir synthétique, mais c'est mieux que rien. Vous pouvez quand même changer la couleur."], _
    [71,  $HOMEDECO_MUR_CHAMBRE, 3, -1,                  -1, -1,                  "Papier peint motif coeurs disponible ! Vous pouvez même changer la couleur."], _
    [80,  $HOMEDECO_BAIGNOIRE,   2, -1,                  -1, -1,                  "Baignoire disponible !"], _
    [89,  $HOMEDECO_LIT,         3, -1,                  -1, -1,                  "Nouveau lit disponible ! En chêne massif noir laqué, la classe totale."], _
    [99,  $HOMEDECO_MUR_CHAMBRE, 4, -1,                  -1, -1,                  "Papier peint motif bandes disponible ! Vous pouvez même changer la couleur."], _
    [109, $HOMEDECO_SOL_CHAMBRE, 2, $HOMEDECO_SOL_CHAMBRE, 3, -1,                "Nouveau sol disponible pour votre chambre ! Du plancher. Vous pouvez même choisir la couleur."], _
    [120, $HOMEDECO_TABLE_BASSE, 2, -1,                  -1, -1,                  "Table basse de luxe disponible ! Une table basse en verre. Ca rendra bien dans votre appartement."], _
    [131, $HOMEDECO_MUR_CHAMBRE, 5, $HOMEDECO_MUR_CHAMBRE, 6, -1,                "Mur plancher disponible ! Vous pouvez même changer la couleur."], _
    [143, $HOMEDECO_LIT,         4, -1,                  -1, -1,                  "Nouveau lit disponible ! Celui-ci est en chêne avec des barres dorées."], _
    [155, $HOMEDECO_CANAPE,      3, $HOMEDECO_CANAPE,    4, -1,                  "Nouveau canapé disponible ! La structure est renforcée en alliage de titane et d'or. Le nano-cuir est à la fois très résistant et souple. Vous pouvez même choisir la couleur !"], _
    [168, $HOMEDECO_TABLE_BASSE, 3, -1,                  -1, -1,                  "Nouvelle table basse disponible ! Elle est composée d'une plaque de cristal de roche qui lui assure une grande resistance aux rayures. Une maginfique lampe à auto-alimentation Tesla est offerte."], _
    [181, $HOMEDECO_MUR_CHAMBRE, 7, -1,                  -1, -1,                  "Nouveau mur disponible ! Le plancher du mur est orné d'une plinthe doré."], _
    [195, $HOMEDECO_SOL_SDB,     2, -1,                  -1, -1,                  "Nouveau carrelage de salle de bain disponible ! Il est composé de lingots d'or massif et résiste de ce fait à toute oxidation."], _
    [209, $HOMEDECO_LIT,         5, -1,                  -1, -1,                  "Nouveau lit disponible ! Taillé dans un bloc de shungite originaire de Carélie, il assure une grande protection physique et mentale contre les mauvaises ondes de l'école."], _
    [224, $HOMEDECO_WC,          2, -1,                  -1, -1,                  "Nouveaux WC disponibles ! Ils sont entièrement recouverts de diamants véritables, et la chasse d'eau est un rubis d'un kilo."]]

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
            $aDescs[UBound($aDescs) - 1] = $g_aHomeUnlocks[$i][$HOMEUNLOCK_DESC]
        EndIf
    Next
    Return $aDescs
EndFunc
