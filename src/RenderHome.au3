; =====================================================================
;  Resolveur d'occlusion UNIFIE de la chambre / rest room (issue #721)
;  ------------------------------------------------------------------
;  Meme principe qu'en salle des profs : une liste de candidats ordonnee
;  arriere->avant (ordre de dessin reel : statique, glows, groupe mur SdB)
;  et HitTest_ResolveTopmost pour l'objet du dessus. Ici survol du nom de
;  decor et dispatch du clic partagent ce resultat -> hover et clic
;  coherents, plus de garde ad-hoc "objet devant" sur le canape.
;  Les cadres "valeur" (mur, priorite propre) et le survol d'action HUD
;  (skill repos/copies/partage) restent sur leur chemin existant.
;  Declarations en tete (visibles du hover block main.au3) ; fonctions en
;  fin de fichier.
; =====================================================================
Global Enum $HOME_HIT_DECOR, $HOME_HIT_COUCH, $HOME_HIT_COPIES, $HOME_HIT_COMPUTER, $HOME_HIT_LIGHT_SWITCH, $HOME_HIT_XMAS_STAR, _
        $HOME_HIT_TROPHY, $HOME_HIT_PAPER_PILE
Global Const $HOME_CAND_ASSET = $HT_COL_USER0
Global Const $HOME_CAND_WX = $HT_COL_USER0 + 1
Global Const $HOME_CAND_WY = $HT_COL_USER0 + 2
Global Const $HOME_CAND_DECOR_IDX = $HT_COL_USER0 + 3
Global Const $HOME_CAND_COLS = $HT_COL_USER0 + 4
; Trophee de la fete (issue #1367) : son coin, depuis celui de la table basse.
; Son pied (bas-centre) se pose au milieu du plateau.
Global Const $HOME_TROPHY_OFFSET_X = 0
Global Const $HOME_TROPHY_OFFSET_Y = -4
; Glow bleu de survol du trophee : le meme bleu que l'objet lance en classe,
; 1 px monde autour du sprite, construit a la demande.
Global Const $HOME_TROPHY_HOVER_GLOW_RGB = $CLASS_OBJECT_HOVER_GLOW_COLOR_RGB
Global Const $HOME_TROPHY_HOVER_GLOW_RADIUS = 1
Global $g_hHomeTrophyHoverGlow = 0
; Pile de papier au pied du mur des cadres (issue #1373) : elle cache le
; dernier cadre "valeur". Un clic la renverse (papiers qui volent) ; elle
; revient a chaque passage en classe, jamais sauvegardee (relance = pile).
Global Const $HOME_PAPER_PILE_OFFSET_X = 88
Global Const $HOME_PAPER_PILE_OFFSET_Y = -5
; Point d'eclatement des papiers : le haut de la pile.
Global Const $HOME_PAPER_PILE_FX_DX = 7
Global Const $HOME_PAPER_PILE_FX_DY = 2
Global $g_bHomePaperPileGone = False

; Cache de survol : mis a jour une fois par frame (Scene_UpdateHomeHover),
; dans le hover block. -1 = rien sous le curseur.
Global $g_iHomeHoverKind = -1
Global $g_iHomeHoverDecorIndex = -1

; Etapes de l'ordre de dessin pendant la correction des copies (issue #1043),
; cf. Render_GetHomeCorrectZOrderStage.
Global Enum $HOME_CORRECT_ZORDER_NORMAL, $HOME_CORRECT_ZORDER_CHAIR_BEHIND, $HOME_CORRECT_ZORDER_ALL_BEHIND

; Mobilier du bureau trie element par element contre James (issue #1382),
; dans l'ordre de dessin du groupe mur SdB. Cases de l'original (Manager.hx,
; scene Home) : chaise (5, 4), bureau et copies (6, 4), piles (6, 5) et (7, 4).
Global Enum $HOME_DESK_ITEM_CHAIR, $HOME_DESK_ITEM_DESK, $HOME_DESK_ITEM_PILE_LEFT, _
        $HOME_DESK_ITEM_PILE_RIGHT, $HOME_DESK_ITEM_COPIES, $HOME_DESK_ITEM_COUNT
Global Const $HOME_DESK_ITEM_CASE[$HOME_DESK_ITEM_COUNT][2] = [[5, 4], [6, 4], [6, 5], [7, 4], [6, 4]]

Func Render_DrawHomeInteractiveGlows($hGraphics)
    Local $bSharingExperience = ($g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And _
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD And _
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_BACK_ORDI)
    Local $bReturningChair = False
    Local $iComputerChairWorldX = $HOME_RENDER_X + 117
    Local $iComputerChairWorldY = $HOME_RENDER_Y + 18
    Render_GetHomeShareExperienceChairWorldPosition($iComputerChairWorldX, $iComputerChairWorldY, $bReturningChair)

    ; Le canape et la table basse sont dessines ici (et non dans la couche
    ; statique) pour que le glow pulse chaque frame juste derriere le canape.
    Local $iCanapeAsset = HomeDeco_GetCanapeAsset()
    If Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 0) Then
        ; Survol lu dans le cache d'occlusion de la scene (issue #721/#737).
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $iCanapeAsset, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21, 80, _
                ($g_iHomeHoverKind = $HOME_HIT_COUCH))
    EndIf
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_CANAPE, $iCanapeAsset, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    If HomeDeco_CanapeHasSuper() Then
        HomeDeco_DrawAsset($hGraphics, $HOMEDECO_CANAPE, $ASSET_HOME_CANAP_SUPER, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    EndIf
    If Not Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher() Then
        Render_DrawHomeCoffeeTableToGraphics($hGraphics, False)
    EndIf
    If Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1) And Not $bSharingExperience Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8, 80, _
                ($g_iHomeHoverKind = $HOME_HIT_COMPUTER))
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8)
    Local $bChairInFront = Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_HOME, $bSharingExperience, $bReturningChair, $iComputerChairWorldY)
    If Render_IsShareExperienceChairVisible($bSharingExperience, $bReturningChair) And Not $bChairInFront Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iComputerChairWorldX, $iComputerChairWorldY)
    EndIf
    ; Trophee toujours apres la chaise de l'ordinateur.
    If Not Render_IsHomeTrophyInFrontLayer($bChairInFront) Then Render_DrawHomeTrophyToGraphics($hGraphics, True)
EndFunc

Func Render_DrawHomeToGraphics($hGraphics)
    ; Pas de fond : le plasma de l.original passe dessous (OffClassAmbience,
    ; issue #1177).
    Render_DrawHomeDoorToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_1, $HOME_RENDER_X + 8, $HOME_RENDER_Y + 5)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_SOL_CHAMBRE, HomeDeco_GetAsset($HOMEDECO_SOL_CHAMBRE), $HOME_RENDER_X, $HOME_RENDER_Y)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_SOL_SDB, HomeDeco_GetAsset($HOMEDECO_SOL_SDB), $HOME_RENDER_X - 26, $HOME_RENDER_Y + 54)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetMurFondAsset(), $HOME_RENDER_X + -2, $HOME_RENDER_Y + -24)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_CHAMBRE, HomeDeco_GetAsset($HOMEDECO_MUR_CHAMBRE), $HOME_RENDER_X + 2, $HOME_RENDER_Y - 20)
    Render_DrawHomeValeurFrameToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_CHEVET, $HOME_RENDER_X + 65, $HOME_RENDER_Y - 6)
    If HomePaperPile_IsPresent() Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2_FLIP, $HOME_RENDER_X + $HOME_PAPER_PILE_OFFSET_X, $HOME_RENDER_Y + $HOME_PAPER_PILE_OFFSET_Y)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 8)

    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_LIT), $HOME_RENDER_X + 41, $HOME_RENDER_Y - 7)
EndFunc

; Pile de papier du mur des cadres (issue #1373) : encore debout ?
Func HomePaperPile_IsPresent()
    Return Not $g_bHomePaperPileGone
EndFunc

; Clic sur la pile : elle disparait (decor statique reconstruit) et des papiers
; volent, comme le gobelet qui tombe dans la corbeille de la salle des profs
; (StaffRoom_CbCoffeePapers). Le dernier cadre apparait derriere.
Func HomePaperPile_Knock()
    If $g_bHomePaperPileGone Then Return False
    $g_bHomePaperPileGone = True
    Gfx_PlayAtWorld($TCS_GFX_PAPERS, $HOME_RENDER_X + $HOME_PAPER_PILE_OFFSET_X + $HOME_PAPER_PILE_FX_DX, _
            $HOME_RENDER_Y + $HOME_PAPER_PILE_OFFSET_Y + $HOME_PAPER_PILE_FX_DY)
    If Scene_IsHome() Then Render_RebuildStaticScene()
    Return True
EndFunc

; La pile revient (passage en classe, cf. Scene_SetActiveScene).
Func HomePaperPile_Reset()
    $g_bHomePaperPileGone = False
EndFunc

; Point sur la pile (pixel opaque) ? Elle passe devant le dernier cadre et
; masque les cadres voisins qu'elle chevauche.
Func HomePaperPile_IsPointOver($iMouseX, $iMouseY)
    If Not HomePaperPile_IsPresent() Then Return False
    Return Render_IsPointOverWorldAssetOpaque($ASSET_PAPER_2_FLIP, $HOME_RENDER_X + $HOME_PAPER_PILE_OFFSET_X, _
            $HOME_RENDER_Y + $HOME_PAPER_PILE_OFFSET_Y, $iMouseX, $iMouseY)
EndFunc

; $bWithTrophy : False quand l'appelant dessine le trophee lui-meme, plus tard
; (scene maison : toujours apres la chaise de l'ordinateur, cf.
; Render_DrawHomeTrophyToGraphics).
Func Render_DrawHomeCoffeeTableToGraphics($hGraphics, $bWithTrophy = True)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_TABLE_BASSE), $HOME_TABLE_BASSE_RENDER_X, $HOME_TABLE_BASSE_RENDER_Y)
    If $bWithTrophy Then Render_DrawHomeTrophyToGraphics($hGraphics)
EndFunc

; Trophee pose sur la table une fois la fete vue (issue #1367).
; $bHover : scene maison, le survol du trophee y pose son glow bleu. Chez soi
; (vue figee) le dessine sans.
Func Render_DrawHomeTrophyToGraphics($hGraphics, $bHover = False)
    If Not Celebration_IsUnlocked() Then Return
    ; Photo du canape (mode photo, issue #1413) : sans le trophee.
    If PhotoMode_HidesHomeTrophy() Then Return
    Local $iTrophyX = $HOME_TABLE_BASSE_RENDER_X + $HOME_TROPHY_OFFSET_X
    Local $iTrophyY = $HOME_TABLE_BASSE_RENDER_Y + $HOME_TROPHY_OFFSET_Y
    If $bHover And $g_iHomeHoverKind = $HOME_HIT_TROPHY Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetHomeTrophyHoverGlow(), $ASSET_HOME_TROPHY, $iTrophyX, $iTrophyY)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TROPHY, $iTrophyX, $iTrophyY)
EndFunc

; Couche du trophee en scene maison : il suit la chaise de l'ordinateur, et la
; table basse quand celle-ci passe dans une couche plus tardive. Renvoie True
; s'il se dessine dans la couche avant (Render_DrawHomeFrontLayerToGraphics),
; False dans celle des glows (Render_DrawHomeInteractiveGlows).
Func Render_IsHomeTrophyInFrontLayer($bChairInFront)
    Return $bChairInFront Or Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher()
EndFunc

Func Render_GetHomeTrophyHoverGlow()
    If $g_hHomeTrophyHoverGlow = 0 Then
        Local $aKernel = Render_BuildGlowKernelOffsets($HOME_TROPHY_HOVER_GLOW_RADIUS, $HOME_TROPHY_HOVER_GLOW_RGB, True)
        $g_hHomeTrophyHoverGlow = Render_CreateWorldGlowBitmapForAsset($ASSET_HOME_TROPHY, $aKernel)
        If $g_hHomeTrophyHoverGlow <> 0 Then Render_RegisterDisposer("Render_DisposeHomeTrophyHoverGlow")
    EndIf
    Return $g_hHomeTrophyHoverGlow
EndFunc

Func Render_DisposeHomeTrophyHoverGlow()
    If $g_hHomeTrophyHoverGlow = 0 Then Return
    ; Glow passe par le cache des copies fondues (issue #1077).
    Render_DisposeGlowBitmap($g_hHomeTrophyHoverGlow)
    $g_hHomeTrophyHoverGlow = 0
EndFunc

; Cadres "valeur" accroches sur le mur du fond (issue #397). Helper commun a la
; scene home (Render_DrawHomeToGraphics) et a la vue read-only "Chez soi"
; (ChezSoi_DrawHomeRoomToGraphics) : un seul endroit a ajuster pour la position.
; A appeler juste apres le dessin du mur du fond. Emplacements et regles dans
; HomeValeurRules.au3.
; $bChezSoi : la vue « Chez soi » dessine aussi le cadre cache derriere la pile
; de papier (pile par-dessus), la chambre seulement une fois la pile partie.
Func Render_DrawHomeValeurFrameToGraphics($hGraphics, $bChezSoi = False)
    ; Deblocage des tableaux (issue #399) : chaque cadre "valeur" est debloque par
    ; un grade obtenu au-dela du grade 1. Grade 1 -> aucun tableau, grade 3 -> les
    ; 2 premiers, etc. (nb de tableaux = grade - 1). Les emplacements encore
    ; verrouilles gardent le cadre vide "valeur_empty". L'image valeur represente
    ; un tableau.
    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    Local $bPileGone = Not HomePaperPile_IsPresent()

    For $i = 0 To $HOME_VALEUR_SLOT_COUNT - 1
        If Not HomeValeurRules_IsSlotShown($i, $bPileGone, $bChezSoi) Then ContinueLoop
        Local $iAsset
        If HomeValeurRules_IsSlotUnlocked($i, $iGrade) Then
            If $HOME_VALEUR_SLOT_FLIP[$i] Then
                $iAsset = $ASSET_HOME_VALEUR_FLIP
            Else
                $iAsset = $ASSET_HOME_VALEUR
            EndIf
        Else
            If $HOME_VALEUR_SLOT_FLIP[$i] Then
                $iAsset = $ASSET_HOME_VALEUR_EMPTY_FLIP
            Else
                $iAsset = $ASSET_HOME_VALEUR_EMPTY
            EndIf
        EndIf
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $HOME_RENDER_X + $HOME_VALEUR_SLOT_X[$i], $HOME_RENDER_Y + $HOME_VALEUR_SLOT_Y[$i])
    Next
EndFunc

; Contenu pur du groupe mur SdB (chaise, bureau, papiers, murs, sanitaires), SANS
; le glow pulse. L'ordre de dessin est celui d'origine. Decoupe en quatre
; morceaux pour la correction des copies (issue #1043), ou James s'intercale
; entre eux selon l'etape. Dessin direct de secours, quand les calques mobilier
; n'existent pas.
Func Render_DrawHomeSdbWallGroupToGraphics($hGraphics)
    Render_DrawHomeSdbWallFurnitureToGraphics($hGraphics)
    Render_DrawHomeSdbWallRoomToGraphics($hGraphics)
EndFunc

; Mobilier du groupe mur SdB (chaise, bureau, papiers) : builder du calque
; mobilier A (issue #565), appele a la reconstruction de la scene statique. Les
; murs et sanitaires vont dans le calque B (issue #1386) : devant James, ils se
; dessinent troues autour de lui.
Func Render_DrawHomeSdbWallFurnitureToGraphics($hGraphics)
    Render_DrawHomeSdbWallChairToGraphics($hGraphics)
    Render_DrawHomeSdbWallDeskToGraphics($hGraphics)
    Render_DrawHomeSdbWallPapersToGraphics($hGraphics)
EndFunc

; Chaise du bureau.
Func Render_DrawHomeSdbWallChairToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $HOME_RENDER_X + 93, $HOME_RENDER_Y + 51)
EndFunc

; Bureau et son bazar.
Func Render_DrawHomeSdbWallDeskToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_FLIP, $HOME_RENDER_X + 95, $HOME_RENDER_Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF_FLIP, $HOME_RENDER_X + 101, $HOME_RENDER_Y + 56)
EndFunc

; Papiers du bureau : les deux piles du decor posees a cote du bureau, puis les
; copies a corriger posees dessus.
Func Render_DrawHomeSdbWallPapersToGraphics($hGraphics)
    Render_DrawHomeSdbWallPilesToGraphics($hGraphics)
    Render_DrawHomeSdbWallCopiesToGraphics($hGraphics)
EndFunc

; Piles de papiers du decor, au pied du bureau (cases (6, 5) et (7, 4) de
; l'original). Elles restent sous les murs de la salle de bain.
Func Render_DrawHomeSdbWallPilesToGraphics($hGraphics)
    Render_DrawHomeSdbWallPileLeftToGraphics($hGraphics)
    Render_DrawHomeSdbWallPileRightToGraphics($hGraphics)
EndFunc

; Pile de papiers de la case (6, 5), retournee.
Func Render_DrawHomeSdbWallPileLeftToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + 61)
EndFunc

; Pile de papiers de la case (7, 4).
Func Render_DrawHomeSdbWallPileRightToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 62)
EndFunc

; Copies a corriger posees sur le bureau : toujours devant James pendant la
; correction, meme quand il est "sur le bureau".
Func Render_DrawHomeSdbWallCopiesToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
EndFunc

; Murs de la SdB et sanitaires : le clip MurAppart de l'original (base, papier
; peint, WC, lavabo, baignoire). Liste [asset, x monde, y monde, categorie de
; teinte ou -1], dans l'ordre de dessin ; partagee par le dessin et par la boite
; du mur troue (issue #1386).
; Mur de la SdB : la base (SDB_MUR) tourne avec "Murs exterieurs" ; le papier
; peint est un overlay TOUJOURS affiche, independant, pilote/teinte uniquement
; par "Mur SdB" (boucle WALLPAPER_ALT_1 <-> WALLPAPER_ALT_2).
Func Render_GetHomeSdbWallRoomPieces()
    Local $aPieces[5][4] = [ _
            [HomeDeco_GetSdbMurAsset(), $HOME_SDB_MUR_RENDER_X, $HOME_SDB_MUR_RENDER_Y, $HOMEDECO_MUR_EXT], _
            [HomeDeco_GetSdbWallpaperAsset(), $HOME_SDB_MUR_RENDER_X + 1, $HOME_SDB_MUR_RENDER_Y + 19, $HOMEDECO_MUR_SDB], _
            [HomeDeco_GetAsset($HOMEDECO_WC), $HOME_RENDER_X + 157, $HOME_RENDER_Y + 60, -1], _
            [HomeDeco_GetAsset($HOMEDECO_LAVABO), $HOME_RENDER_X + 36, $HOME_RENDER_Y + 46, -1], _
            [HomeDeco_GetAsset($HOMEDECO_BAIGNOIRE), $HOME_RENDER_X - 13, $HOME_RENDER_Y + 48, -1]]
    Return $aPieces
EndFunc

Func Render_DrawHomeSdbWallRoomToGraphics($hGraphics)
    Local $aPieces = Render_GetHomeSdbWallRoomPieces()
    For $i = 0 To UBound($aPieces) - 1
        If $aPieces[$i][3] >= 0 Then
            HomeDeco_DrawAsset($hGraphics, $aPieces[$i][3], $aPieces[$i][0], $aPieces[$i][1], $aPieces[$i][2])
        Else
            Render_DrawAssetWorldToGraphics($hGraphics, $aPieces[$i][0], $aPieces[$i][1], $aPieces[$i][2])
        EndIf
    Next
EndFunc

; Boite monde (coin + taille) qui englobe les murs et sanitaires de la SdB :
; c'est le "mur" troue de la maison (issue #1386).
Func Render_GetHomeSdbWallRoomBounds(ByRef $iWorldX, ByRef $iWorldY, ByRef $iWorldWidth, ByRef $iWorldHeight)
    Local $aPieces = Render_GetHomeSdbWallRoomPieces()
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    Local $bAny = False
    For $i = 0 To UBound($aPieces) - 1
        Local $iWidth = Render_GetAssetWidth($aPieces[$i][0])
        Local $iHeight = Render_GetAssetHeight($aPieces[$i][0])
        If $iWidth < 1 Or $iHeight < 1 Then ContinueLoop
        If Not $bAny Or $aPieces[$i][1] < $iLeft Then $iLeft = $aPieces[$i][1]
        If Not $bAny Or $aPieces[$i][2] < $iTop Then $iTop = $aPieces[$i][2]
        If Not $bAny Or $aPieces[$i][1] + $iWidth > $iRight Then $iRight = $aPieces[$i][1] + $iWidth
        If Not $bAny Or $aPieces[$i][2] + $iHeight > $iBottom Then $iBottom = $aPieces[$i][2] + $iHeight
        $bAny = True
    Next
    $iWorldX = $iLeft
    $iWorldY = $iTop
    $iWorldWidth = $iRight - $iLeft
    $iWorldHeight = $iBottom - $iTop
EndFunc

; Cuit le mur troue $iSlot de la maison dans $hGraphics, coin du mur en (0, 0) :
; murs et sanitaires de la SdB ($MASKED_WALL_SLOT_ROOM) ou mur exterieur de la
; SdB ($MASKED_WALL_SLOT_HOME_EXT), teintes compris (issue #1386). La camera est
; posee sur le coin le temps du dessin, et le culling coupe (le mur peut
; depasser la vue).
Func Render_DrawHomeMaskedWallSourceToGraphics($iSlot, $hGraphics, $iWorldX, $iWorldY)
    Local $fSavedCameraX = $g_tCamera[$CAMERA_X]
    Local $fSavedCameraY = $g_tCamera[$CAMERA_Y]
    Local $bSavedSkipCulling = $g_bRenderSkipWorldCulling
    $g_tCamera[$CAMERA_X] = $iWorldX
    $g_tCamera[$CAMERA_Y] = $iWorldY
    $g_bRenderSkipWorldCulling = True
    If $iSlot = $MASKED_WALL_SLOT_HOME_EXT Then
        Render_DrawHomeSdbMurExtToGraphics($hGraphics)
    Else
        Render_DrawHomeSdbWallRoomToGraphics($hGraphics)
    EndIf
    $g_bRenderSkipWorldCulling = $bSavedSkipCulling
    $g_tCamera[$CAMERA_X] = $fSavedCameraX
    $g_tCamera[$CAMERA_Y] = $fSavedCameraY
EndFunc

; Mur exterieur de la SdB (MurBain de l'original), toujours devant James.
Func Render_DrawHomeSdbMurExtToGraphics($hGraphics)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetSdbMurExtAsset(), $HOME_SDB_MUR_EXT_RENDER_X, $HOME_SDB_MUR_EXT_RENDER_Y)
EndFunc

; Mur exterieur de la SdB troue autour de James (issue #1386, meme ecart avec
; l'original que les murs de la SdB). Qualite basse ou composite indisponible :
; mur plein.
Func Render_DrawHomeSdbMurExtHoledToGraphics($hGraphics)
    If Quality_IsLow() Then
        Render_DrawHomeSdbMurExtToGraphics($hGraphics)
        Return
    EndIf
    Local $iAsset = HomeDeco_GetSdbMurExtAsset()
    Local $hMaskedBitmap = Render_EnsureMaskedWall($MASKED_WALL_SLOT_HOME_EXT, $iAsset, $HOME_SDB_MUR_EXT_RENDER_X, $HOME_SDB_MUR_EXT_RENDER_Y, _
            Render_GetAssetWidth($iAsset), Render_GetAssetHeight($iAsset))
    If $hMaskedBitmap = 0 Then
        Render_DrawHomeSdbMurExtToGraphics($hGraphics)
        Return
    EndIf
    _GDIPlus_GraphicsDrawImage($hGraphics, $hMaskedBitmap, Render_WorldToScreenX($HOME_SDB_MUR_EXT_RENDER_X), _
            Render_WorldToScreenY($HOME_SDB_MUR_EXT_RENDER_Y))
EndFunc

; Murs et sanitaires pleins (derriere James) : blit du calque mobilier B,
; dessin direct si le calque n'existe pas.
Func Render_DrawHomeSdbWallRoomPlainToGraphics($hGraphics)
    If Not Render_DrawSceneFurnitureLayerToGraphics($hGraphics, $g_hSceneFurnitureLayerBBitmap) Then
        Render_DrawHomeSdbWallRoomToGraphics($hGraphics)
    EndIf
EndFunc

; Murs et sanitaires devant James, troues autour de lui comme le mur de la
; classe et celui de la salle des profs (issue #1386). Ecart volontaire avec
; l'original, ou aucun mur de la maison n'appelle Iso.enableHole. Qualite basse
; ou composite indisponible : murs pleins.
Func Render_DrawHomeSdbWallRoomHoledToGraphics($hGraphics)
    If Quality_IsLow() Then
        Render_DrawHomeSdbWallRoomPlainToGraphics($hGraphics)
        Return
    EndIf
    Local $hMaskedBitmap = Render_EnsureActiveRoomMaskedWall(0, 0, 0, 0)
    If $hMaskedBitmap = 0 Then
        Render_DrawHomeSdbWallRoomPlainToGraphics($hGraphics)
        Return
    EndIf
    Local $iWorldX = 0, $iWorldY = 0, $iWorldWidth = 0, $iWorldHeight = 0
    Render_GetHomeSdbWallRoomBounds($iWorldX, $iWorldY, $iWorldWidth, $iWorldHeight)
    _GDIPlus_GraphicsDrawImage($hGraphics, $hMaskedBitmap, Render_WorldToScreenX($iWorldX), Render_WorldToScreenY($iWorldY))
EndFunc

; Glow pulse des copies a corriger + redessin de paper_2 par-dessus. Corriger
; les copies n'est proposee que pendant une mission active : dans le hub
; post-mission (maison, mission validee), seuls le canape et l'ordinateur
; restent interactifs, donc pas de glow sur le bureau. Le glow pulse chaque
; frame : il reste hors calque, et paper_2 est redessine par-dessus pour
; conserver l'ordre glow-derriere-objet.
Func Render_DrawHomeSdbWallPaperGlowToGraphics($hGraphics)
    If Mission_HasActive() And Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1) Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48, 80, _
                ($g_iHomeHoverKind = $HOME_HIT_COPIES))
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
    EndIf
EndFunc

; Groupe mur SdB dans le pipeline home, en deux appels par frame : couche
; arriere (avant James) puis couche avant (apres James).
;
; Hors correction, le groupe entier est dessine dans une seule des deux couches
; (blit du calque), selon Render_ShouldDrawHomeSdbWallInFrontOfTeacher.
; Pendant la correction des copies, James s'intercale dans le groupe, en
; dessin direct hors calque (rare), comme le bloc reunion de la salle des
; profs :
;   CHAIR_BEHIND : chaise derriere ; bureau, copies, murs et glow devant ;
;   ALL_BEHIND   : chaise, bureau, piles de papiers et murs derriere ; copies
;                  et glow devant (les copies restent toujours devant James).
;                  Les piles du decor gardent leur place sous les murs : dans
;                  la couche avant, elles passaient devant (issue #1175). James
;                  passe devant elles, comme dans l'original (zpriority 2).
Func Render_DrawHomeSdbWallLayerToGraphics($hGraphics, $bFrontLayer)
    If $hGraphics = 0 Then
        Return
    EndIf

    Switch Render_GetHomeCorrectZOrderStage()
        Case $HOME_CORRECT_ZORDER_CHAIR_BEHIND
            If $bFrontLayer Then
                Render_DrawHomeSdbWallDeskToGraphics($hGraphics)
                Render_DrawHomeSdbWallPapersToGraphics($hGraphics)
                Render_DrawHomeSdbWallRoomHoledToGraphics($hGraphics)
                Render_DrawHomeSdbWallPaperGlowToGraphics($hGraphics)
            Else
                Render_DrawHomeSdbWallChairToGraphics($hGraphics)
            EndIf
            Return
        Case $HOME_CORRECT_ZORDER_ALL_BEHIND
            If $bFrontLayer Then
                Render_DrawHomeSdbWallCopiesToGraphics($hGraphics)
                Render_DrawHomeSdbWallPaperGlowToGraphics($hGraphics)
            Else
                Render_DrawHomeSdbWallChairToGraphics($hGraphics)
                Render_DrawHomeSdbWallDeskToGraphics($hGraphics)
                Render_DrawHomeSdbWallPilesToGraphics($hGraphics)
                Render_DrawHomeSdbWallRoomPlainToGraphics($hGraphics)
            EndIf
            Return
    EndSwitch

    Local $bWallInFront = Render_ShouldDrawHomeSdbWallInFrontOfTeacher()

    ; Mur devant James mais James plus profond qu'une partie du mobilier du
    ; bureau (colonne 7, case (5, 5), issue #1382) : le mobilier est trie
    ; element par element, les murs restent devant. Dessin direct, rare.
    If $bWallInFront And Render_GetHomeTeacherDepth() > Render_GetHomeDeskItemDepth($HOME_DESK_ITEM_CHAIR) Then
        Render_DrawHomeDeskItemsSortedToGraphics($hGraphics, $bFrontLayer)
        Return
    EndIf

    If $bFrontLayer <> $bWallInFront Then
        Return
    EndIf

    ; Groupe non anime : 1 blit du calque mobilier au lieu de ~11 draws par
    ; frame (issue #565). Fallback en dessin direct si le calque n'existe pas.
    ; Murs et sanitaires ensuite : troues autour de James quand ils sont devant
    ; lui (issue #1386), calque B plein sinon.
    If Not Render_DrawSceneFurnitureLayerToGraphics($hGraphics, $g_hSceneFurnitureLayerABitmap) Then
        Render_DrawHomeSdbWallFurnitureToGraphics($hGraphics)
    EndIf
    If $bWallInFront Then
        Render_DrawHomeSdbWallRoomHoledToGraphics($hGraphics)
    Else
        Render_DrawHomeSdbWallRoomPlainToGraphics($hGraphics)
    EndIf
    Render_DrawHomeSdbWallPaperGlowToGraphics($hGraphics)
EndFunc

Func Render_GetHomeShareExperienceChairWorldPosition(ByRef $iChairWorldX, ByRef $iChairWorldY, ByRef $bReturningChair)
    ; Cible de retour editable pour ajuster visuellement la position finale.
    Local Const $HOME_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_X = $HOME_SHARE_EXPERIENCE_CHAIR_BASE_X + $HOME_SHARE_EXPERIENCE_CHAIR_PUSH_X + $SHARE_EXPERIENCE_CHAIR_PUSH2_X
    Local Const $HOME_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_Y = $HOME_SHARE_EXPERIENCE_CHAIR_BASE_Y + $HOME_SHARE_EXPERIENCE_CHAIR_PUSH_Y + $SHARE_EXPERIENCE_CHAIR_PUSH2_Y
    Render_GetShareExperienceChairWorldPosition($SCENE_TYPE_HOME, _
            $HOME_SHARE_EXPERIENCE_CHAIR_BASE_X, $HOME_SHARE_EXPERIENCE_CHAIR_BASE_Y, _
            $HOME_SHARE_EXPERIENCE_CHAIR_PUSH_X, $HOME_SHARE_EXPERIENCE_CHAIR_PUSH_Y, _
            $HOME_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_X, $HOME_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_Y, _
            $iChairWorldX, $iChairWorldY, $bReturningChair)
EndFunc

Func Render_DrawHomeDoorToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf

    ;Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_2_FLIP, $iDoorX, $iDoorY)
EndFunc

Func Render_DrawHomeFrontLayerToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf

    Local $bSharingExperience = ($g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And _
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD And _
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_BACK_ORDI)
    Local $bReturningChair = False
    Local $bDrawCoffeeTableInFrontOfTeacher = Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher()
    Local $iChairWorldX = $HOME_SHARE_EXPERIENCE_CHAIR_BASE_X
    Local $iChairWorldY = $HOME_SHARE_EXPERIENCE_CHAIR_BASE_Y
    Render_GetHomeShareExperienceChairWorldPosition($iChairWorldX, $iChairWorldY, $bReturningChair)
    Local $bChairInFront = Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_HOME, $bSharingExperience, $bReturningChair, $iChairWorldY)
    If $bDrawCoffeeTableInFrontOfTeacher Then
        Render_DrawHomeCoffeeTableToGraphics($hGraphics, False)
        ; Chaise derriere (couche des glows) : trophee avec la table, avant le mur.
        If Not $bChairInFront Then Render_DrawHomeTrophyToGraphics($hGraphics, True)
    EndIf
    Render_DrawHomeSdbWallLayerToGraphics($hGraphics, True)
    Render_DrawHomeSdbMurExtHoledToGraphics($hGraphics)
    If $bChairInFront Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iChairWorldX, $iChairWorldY)
        ; Trophee toujours apres la chaise de l'ordinateur.
        Render_DrawHomeTrophyToGraphics($hGraphics, True)
    EndIf
EndFunc

Func Render_IsTeacherInFrontOfHomeCoffeeTable()
    Return Render_IsTeacherInFrontOfHomeObstacle($HOME_TABLE_BASSE_RENDER_X + 3, $HOME_TABLE_BASSE_RENDER_Y + 18, _
            $HOME_TABLE_BASSE_RENDER_X + 29, $HOME_TABLE_BASSE_RENDER_Y + 12)
EndFunc

; La pile locale home doit toujours respecter l'ordre table -> mur.
; James peut seulement s'inserer avant la table, entre table et mur, ou
; apres les deux. Si la table passe devant James, le mur doit aussi rester
; devant lui, meme si son test geometrique seul dirait l'inverse.
Func Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher()
    ; Phase de boucle de la correction : James passe par-dessus la table basse.
    If $g_bCorrectCopiesOverTable Then Return False
    Return Not Render_IsTeacherInFrontOfHomeCoffeeTable()
EndFunc

; Ordre de dessin de James par rapport au bureau pendant la correction des
; copies chez soi (issue #1043). Le trajet vers CORRECT_CHAIR passe forcement
; par CORRECT_CHAIR_EXIT (seul lien entrant du node) :
;   NORMAL       : hors correction, ou trajet aller avant CORRECT_CHAIR_EXIT
;                  (tri geometrique habituel) ;
;   CHAIR_BEHIND : James a passe CORRECT_CHAIR_EXIT et marche vers le bureau
;                  (dernier segment du chemin), s'assoit (intro), se releve
;                  (outro) ou repart vers la sortie : devant la chaise,
;                  derriere le bureau ;
;   ALL_BEHIND   : phase de boucle de l'animation de correction
;                  ($g_bCorrectCopiesOverTable, frames 4+) : James "sur le
;                  bureau", devant la chaise, le bureau et les murs ; seules
;                  les copies restent devant lui.
; L'arrivee a CORRECT_CHAIR_EXIT au retour termine la cinematique, donc le
; retour a NORMAL est implicite. Enum declare en tete de fichier.

Func Render_GetHomeCorrectZOrderStage()
    If $g_iTeacherSpecialAnim <> $TEACHER_SPECIAL_ANIM_CORRECT Then Return $HOME_CORRECT_ZORDER_NORMAL
    Switch $g_tScene[$SCENE_PROF_ACTION_PHASE]
        Case $TEACHER_ACTION_PHASE_HOLD
            If $g_bCorrectCopiesOverTable Then Return $HOME_CORRECT_ZORDER_ALL_BEHIND
            Return $HOME_CORRECT_ZORDER_CHAIR_BEHIND
        Case $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
            ; James a atteint CORRECT_CHAIR_EXIT par la grille et glisse vers
            ; la chaise (US #1165).
            If $g_iSceneMovePathCount > 0 And Not NavClass_TeacherIsMoving() Then Return $HOME_CORRECT_ZORDER_CHAIR_BEHIND
        Case $TEACHER_ACTION_PHASE_MOVE_TO_EXIT
            Return $HOME_CORRECT_ZORDER_CHAIR_BEHIND
    EndSwitch
    Return $HOME_CORRECT_ZORDER_NORMAL
EndFunc

Func Render_ShouldDrawHomeSdbWallInFrontOfTeacher()
    If Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher() Then
        Return True
    EndIf
    Return Not Render_IsTeacherInFrontOfHomeSdbWall()
EndFunc

Func Render_IsTeacherInFrontOfHomeSdbWall()
    Local $iNodeX = $HOME_SDB_WALL_REF_X
    Local $iNodeY = $HOME_SDB_WALL_REF_Y
    Local $iTeacherIsoX = 0
    Local $iTeacherIsoY = 0
    Local $iNodeIsoX = 0
    Local $iNodeIsoY = 0
    Render_PosToIsoSortPos($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y], $iTeacherIsoX, $iTeacherIsoY)
    Render_PosToIsoSortPos($iNodeX, $iNodeY, $iNodeIsoX, $iNodeIsoY)
    Return ($iTeacherIsoY > $iNodeIsoY)
EndFunc

; Profondeur de l'original (Iso.calcDepth, sans zpriority ni uid) :
; Std.int(100 + (cx - 0.5 + xr) * 7 + (cy - 0.5 + yr) * 7). Nos cases ont leur
; centre aux entiers, donc (cx - 0.5 + xr) est directement la position en cases.
Func Render_GetHomeDepthFromCase($fX, $fY)
    Return Int(100 + ($fX * 7) + ($fY * 7))
EndFunc

; Profondeur de James, depuis ses pieds.
Func Render_GetHomeTeacherDepth()
    Local $fOx = 0, $fOy = 0, $fX = 0, $fY = 0
    NavRoom_GetOrigin($SCENE_TYPE_HOME, $fOx, $fOy)
    NavGrid_FeetToCase($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y], $fOx, $fOy, $fX, $fY)
    Return Render_GetHomeDepthFromCase($fX, $fY)
EndFunc

; Profondeur d'un element du mobilier du bureau (centre de sa case).
Func Render_GetHomeDeskItemDepth($iItem)
    Return Render_GetHomeDepthFromCase($HOME_DESK_ITEM_CASE[$iItem][0], $HOME_DESK_ITEM_CASE[$iItem][1])
EndFunc

; Un element du mobilier du bureau.
Func Render_DrawHomeDeskItemToGraphics($hGraphics, $iItem)
    Switch $iItem
        Case $HOME_DESK_ITEM_CHAIR
            Render_DrawHomeSdbWallChairToGraphics($hGraphics)
        Case $HOME_DESK_ITEM_DESK
            Render_DrawHomeSdbWallDeskToGraphics($hGraphics)
        Case $HOME_DESK_ITEM_PILE_LEFT
            Render_DrawHomeSdbWallPileLeftToGraphics($hGraphics)
        Case $HOME_DESK_ITEM_PILE_RIGHT
            Render_DrawHomeSdbWallPileRightToGraphics($hGraphics)
        Case $HOME_DESK_ITEM_COPIES
            Render_DrawHomeSdbWallCopiesToGraphics($hGraphics)
    EndSwitch
EndFunc

; Groupe mur SdB quand le mobilier du bureau est trie contre James (issue
; #1382) : un element passe devant James si sa profondeur est superieure ou
; egale a celle de James (a egalite, James, cree avant le mobilier dans
; l'original, a le plus petit uid et passe derriere). Les murs restent devant.
; Le glow pulse des copies suit la couche des copies.
Func Render_DrawHomeDeskItemsSortedToGraphics($hGraphics, $bFrontLayer)
    Local $iTeacherDepth = Render_GetHomeTeacherDepth()
    Local $bCopiesInFront = (Render_GetHomeDeskItemDepth($HOME_DESK_ITEM_COPIES) >= $iTeacherDepth)
    For $iItem = 0 To $HOME_DESK_ITEM_COUNT - 1
        If (Render_GetHomeDeskItemDepth($iItem) >= $iTeacherDepth) = $bFrontLayer Then
            Render_DrawHomeDeskItemToGraphics($hGraphics, $iItem)
        EndIf
    Next
    If $bFrontLayer Then Render_DrawHomeSdbWallRoomHoledToGraphics($hGraphics)
    If $bCopiesInFront = $bFrontLayer Then Render_DrawHomeSdbWallPaperGlowToGraphics($hGraphics)
EndFunc

Func Render_IsTeacherInFrontOfHomeObstacle($iLeftX, $iLeftY, $iRightX, $iRightY)
    Render_EnsureTeacherSortCache()
    Return (Render_CompareGroundSegments($g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], _
            $iLeftX, $iLeftY, $iRightX, $iRightY) >= 0)
EndFunc

; Cadre "valeur" sous le curseur en home. Renvoie l'id du tableau (1..9) pour un
; cadre debloque, $VALEUR_HOVER_EMPTY (0) pour un cadre vide ("Marque sur le mur",
; issue #541), ou $VALEUR_HOVER_NONE (-1) si aucun. La geometrie et la regle de
; deblocage sont alignees sur Render_DrawHomeValeurFrameToGraphics : le slot i
; (debloque quand grade > i+1) affiche le tableau d'id i+1. Mutualise entre le clic
; (ouverture de l'overlay, cadres debloques seulement, issue #429) et le survol
; (popup nom pour les debloques issue #431, "Marque sur le mur" pour les vides #541).
; Priorite aux cadres debloques : ils renvoient leur id immediatement, un cadre vide
; n'est retenu que si aucun cadre debloque n'est sous le curseur.
; La pile de papier (issue #1373) passe devant : sur elle, aucun cadre (ni
; infobulle), et le cadre qu'elle cache n'existe qu'une fois la pile partie.
Func Scene_GetHomeValeurIdAt($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return $VALEUR_HOVER_NONE
    EndIf
    If HomePaperPile_IsPointOver($iMouseX, $iMouseY) Then
        Return $VALEUR_HOVER_NONE
    EndIf

    Local $iGrade = Int($g_tScene[$SCENE_PROF_GRADE])
    Local $bPileGone = Not HomePaperPile_IsPresent()

    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HOME_VALEUR))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HOME_VALEUR))

    Local $iEmptyHit = $VALEUR_HOVER_NONE
    For $i = 0 To $HOME_VALEUR_SLOT_COUNT - 1
        If Not HomeValeurRules_IsSlotShown($i, $bPileGone) Then ContinueLoop
        Local $iScreenX = Render_WorldToScreenX($HOME_RENDER_X + $HOME_VALEUR_SLOT_X[$i])
        Local $iScreenY = Render_WorldToScreenY($HOME_RENDER_Y + $HOME_VALEUR_SLOT_Y[$i])
        If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or _
                $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
            ContinueLoop
        EndIf
        If HomeValeurRules_IsSlotUnlocked($i, $iGrade) Then
            Return $i + 1
        EndIf
        $iEmptyHit = $VALEUR_HOVER_EMPTY
    Next

    Return $iEmptyHit
EndFunc

; Clic sur un cadre "valeur" du mur de la chambre : cadre debloque -> ouvre
; l'overlay du tableau correspondant (issue #429) ; cadre vide -> James commente
; sans se deplacer ("UnknownAncestorDesc", issue #601).
Func Scene_HandleHomeValeurFrameClick($iMouseX, $iMouseY)
    Local $iId = Scene_GetHomeValeurIdAt($iMouseX, $iMouseY)
    If $iId >= 1 Then
        ValeurTableau_Open($iId)
        Return True
    EndIf
    If $iId = $VALEUR_HOVER_EMPTY Then
        ; Arret maladie : replique de delire (Iso.setAmbiantDesc, issue #1177).
        If HomeMedic_IsSickAtHome() Then Return OffClassAmbience_SickDecorSay()
        Return Room_StartDecorSay("UnknownAncestorDesc")
    EndIf
    Return False
EndFunc

; ============================================================================
; Decor interactif de la chambre (issue #719) : survol -> nom, clic -> James
; commente une courte description (meme mecanique que le decor de la salle des
; profs, Room_StartDecorSay). Un objet = {worldX, worldY, asset, cleNom, cleDesc}.
; Coordonnees monde absolues (le sprite est dessine a ces coords, cf.
; Render_DrawHomeToGraphics / ...CoffeeTable / ...SdbWallGroup).
; ============================================================================
Global Enum $HOME_DECOR_WX, $HOME_DECOR_WY, $HOME_DECOR_ASSET, $HOME_DECOR_NAME_KEY, $HOME_DECOR_DESC_KEY, $HOME_DECOR_COLS

Func Scene_BuildHomeDecorItems()
    Local $aItems[6][$HOME_DECOR_COLS] = [ _
            [$HOME_TABLE_BASSE_RENDER_X, $HOME_TABLE_BASSE_RENDER_Y, HomeDeco_GetAsset($HOMEDECO_TABLE_BASSE), "TableHome", "TableHomeDesc"], _
            [$HOME_RENDER_X + 41, $HOME_RENDER_Y - 7, HomeDeco_GetAsset($HOMEDECO_LIT), "Bed", "BedDesc"], _
            [$HOME_RENDER_X + 65, $HOME_RENDER_Y - 6, $ASSET_HOME_TABLE_CHEVET, "NightTable", "NightTableDesc"], _
            [$HOME_RENDER_X + 157, $HOME_RENDER_Y + 60, HomeDeco_GetAsset($HOMEDECO_WC), "WC", "WCDesc"], _
            [$HOME_RENDER_X + 36, $HOME_RENDER_Y + 46, HomeDeco_GetAsset($HOMEDECO_LAVABO), "Lavabo", "LavaboDesc"], _
            [$HOME_RENDER_X - 13, $HOME_RENDER_Y + 48, HomeDeco_GetAsset($HOMEDECO_BAIGNOIRE), "Bath", "BathDesc"] _
            ]
    Return $aItems
EndFunc

; =====================================================================
;  Resolveur d'occlusion UNIFIE de la chambre (issue #721) - fonctions
;  Ordre de dessin reel (arriere->avant) : cadres valeur (mur, exclus, gere
;  a part) < table de chevet < lit < CANAPE < table basse < ORDINATEUR <
;  copies (bureau) < WC < lavabo < baignoire. Le groupe mur SdB (bureau +
;  sanitaires) est dessine apres les glows (canape/table/ordi), donc devant.
; =====================================================================

; Ajoute un candidat (calcule sa boite englobante ecran = pre-filtre).
Func __HomeAddHitCand(ByRef $aCand, ByRef $iRow, $iKind, $iAsset, $iWorldX, $iWorldY, $bOpaque, $iDecorIndex = -1)
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    Render_GetWorldAssetScreenBoundsAt($iAsset, $iWorldX, $iWorldY, $iLeft, $iTop, $iRight, $iBottom)
    $aCand[$iRow][$HT_COL_TESTER] = $bOpaque ? "HitTest_TesterWorldAssetOpaque" : ""
    $aCand[$iRow][$HT_COL_L] = $iLeft
    $aCand[$iRow][$HT_COL_T] = $iTop
    $aCand[$iRow][$HT_COL_R] = $iRight
    $aCand[$iRow][$HT_COL_B] = $iBottom
    $aCand[$iRow][$HT_COL_ID] = $iKind
    $aCand[$iRow][$HOME_CAND_ASSET] = $iAsset
    $aCand[$iRow][$HOME_CAND_WX] = $iWorldX
    $aCand[$iRow][$HOME_CAND_WY] = $iWorldY
    $aCand[$iRow][$HOME_CAND_DECOR_IDX] = $iDecorIndex
    $iRow += 1
EndFunc

; Interrupteur : boite seule (il est peint dans le mur), sans asset.
Func __HomeAddSwitchCand(ByRef $aCand, ByRef $iRow)
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    HomeLight_GetSwitchScreenBounds($iLeft, $iTop, $iRight, $iBottom)
    $aCand[$iRow][$HT_COL_TESTER] = ""
    $aCand[$iRow][$HT_COL_L] = $iLeft
    $aCand[$iRow][$HT_COL_T] = $iTop
    $aCand[$iRow][$HT_COL_R] = $iRight
    $aCand[$iRow][$HT_COL_B] = $iBottom
    $aCand[$iRow][$HT_COL_ID] = $HOME_HIT_LIGHT_SWITCH
    $aCand[$iRow][$HOME_CAND_ASSET] = 0
    $aCand[$iRow][$HOME_CAND_WX] = 0
    $aCand[$iRow][$HOME_CAND_WY] = 0
    $aCand[$iRow][$HOME_CAND_DECOR_IDX] = -1
    $iRow += 1
EndFunc

Func __HomeAddDecorCand(ByRef $aCand, ByRef $iRow, $aItems, $iDecorIndex)
    __HomeAddHitCand($aCand, $iRow, $HOME_HIT_DECOR, $aItems[$iDecorIndex][$HOME_DECOR_ASSET], _
            $aItems[$iDecorIndex][$HOME_DECOR_WX], $aItems[$iDecorIndex][$HOME_DECOR_WY], True, $iDecorIndex)
EndFunc

; Construit la liste des candidats interactifs de la chambre, arriere->avant.
Func Scene_BuildHomeHitCandidates()
    Local $aItems = Scene_BuildHomeDecorItems()
    Local $aCand[13][$HOME_CAND_COLS]
    Local $iRow = 0

    ; Interrupteur (issue #1177) : sur le mur, derriere tout le mobilier.
    __HomeAddSwitchCand($aCand, $iRow)
    __HomeAddDecorCand($aCand, $iRow, $aItems, 2) ; table de chevet
    ; Pile de papier du mur des cadres (issue #1373), dessinee entre la table de
    ; chevet et le lit. Sans nom de decor : aucune infobulle.
    If HomePaperPile_IsPresent() Then
        __HomeAddHitCand($aCand, $iRow, $HOME_HIT_PAPER_PILE, $ASSET_PAPER_2_FLIP, $HOME_RENDER_X + $HOME_PAPER_PILE_OFFSET_X, _
                $HOME_RENDER_Y + $HOME_PAPER_PILE_OFFSET_Y, True)
    EndIf
    __HomeAddDecorCand($aCand, $iRow, $aItems, 1) ; lit
    __HomeAddHitCand($aCand, $iRow, $HOME_HIT_COUCH, HomeDeco_GetCanapeAsset(), $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21, True) ; canape (repos)
    __HomeAddDecorCand($aCand, $iRow, $aItems, 0) ; table basse (devant le canape)
    __HomeAddHitCand($aCand, $iRow, $HOME_HIT_COMPUTER, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8, False) ; ordinateur (partage)
    ; Trophee pose sur la table (issue #1367) : rejoue la fete. Pas en arret
    ; maladie. Dessine apres l'ordinateur et sa chaise, donc candidat apres eux.
    If Celebration_IsUnlocked() And Not HomeMedic_IsSickAtHome() Then
        __HomeAddHitCand($aCand, $iRow, $HOME_HIT_TROPHY, $ASSET_HOME_TROPHY, $HOME_TABLE_BASSE_RENDER_X + $HOME_TROPHY_OFFSET_X, _
                $HOME_TABLE_BASSE_RENDER_Y + $HOME_TROPHY_OFFSET_Y, True)
    EndIf
    ; Copies : seulement pendant une mission active (indispo dans le hub
    ; post-mission). Candidat sur les COPIES elles-memes (paper_2, 111,48) et non
    ; sur le bureau entier : c'est le sprite qui porte le glow d'action, et le
    ; bureau descend nettement plus bas que lui — la zone active paraissait donc
    ; decalee vers le bas. Meme couple asset/position que le glow ci-dessus, et
    ; meme choix qu'en salle des profs (paper_1, cf. Scene_BuildStaffRoomHitCandidates).
    If Mission_HasActive() Then
        __HomeAddHitCand($aCand, $iRow, $HOME_HIT_COPIES, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48, False)
    EndIf
    ; Etoile du sapin (issue #1268) : le sapin est dessine apres le mobilier de
    ; la piece. Pas en arret maladie : seuls les objets de decor y repondent.
    If Not HomeMedic_IsSickAtHome() Then XmasHats_AddStarCandidate($aCand, $iRow, $HOME_HIT_XMAS_STAR, $XMAS_HAT_PLACE_HOME)
    __HomeAddDecorCand($aCand, $iRow, $aItems, 3) ; WC (groupe mur SdB, devant)
    __HomeAddDecorCand($aCand, $iRow, $aItems, 4) ; lavabo
    __HomeAddDecorCand($aCand, $iRow, $aItems, 5) ; baignoire

    ; La liste peut avoir des lignes de moins (copies, etoile absentes) : renvoyer le
    ; sous-tableau reellement rempli pour ne pas laisser une ligne vide (asset 0)
    ; que le resolveur interpreterait comme un candidat sans boite.
    If $iRow < UBound($aCand, 1) Then
        ReDim $aCand[$iRow][$HOME_CAND_COLS]
    EndIf
    Return $aCand
EndFunc

; Resout l'objet interactif du dessus. Renvoie via ByRef le type ($HOME_HIT_*,
; -1 si rien) et, pour un objet de decor, son index dans Scene_BuildHomeDecorItems.
Func Scene_ResolveHomeHit($iMouseX, $iMouseY, ByRef $iKind, ByRef $iDecorIndex)
    $iKind = -1
    $iDecorIndex = -1
    If Not Scene_IsHome() Then
        Return
    EndIf
    Local $aCand = Scene_BuildHomeHitCandidates()
    Local $iTop = HitTest_ResolveTopmost($aCand, $iMouseX, $iMouseY)
    If $iTop < 0 Then
        Return
    EndIf
    $iKind = $aCand[$iTop][$HT_COL_ID]
    $iDecorIndex = $aCand[$iTop][$HOME_CAND_DECOR_IDX]
EndFunc

; Rafraichit le cache de survol de la chambre (une resolution par frame).
Func Scene_UpdateHomeHover($iMouseX, $iMouseY)
    Scene_ResolveHomeHit($iMouseX, $iMouseY, $g_iHomeHoverKind, $g_iHomeHoverDecorIndex)
EndFunc

; Nom (cle L10n) de l'objet de decor du dessus, ou "" si l'objet du dessus
; n'est pas un decor (canape/ordi/copies) ou rien. Consomme le cache.
Func Scene_GetHomeDecorHoverNameResolved()
    If $g_iHomeHoverKind = $HOME_HIT_LIGHT_SWITCH Then Return "LightSwitch"
    If $g_iHomeHoverKind = $HOME_HIT_XMAS_STAR Then Return "XmasStar"
    If $g_iHomeHoverKind = $HOME_HIT_TROPHY Then Return "Trophy"
    If $g_iHomeHoverKind <> $HOME_HIT_DECOR Or $g_iHomeHoverDecorIndex < 0 Then
        Return ""
    EndIf
    Local $aItems = Scene_BuildHomeDecorItems()
    Return $aItems[$g_iHomeHoverDecorIndex][$HOME_DECOR_NAME_KEY]
EndFunc

; Dispatch du clic en chambre par l'objet du dessus (issue #721) : remplace la
; cascade de handlers + le gate ad-hoc "decor devant" du canape.
Func Scene_HandleHomeClick($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf
    Local $iKind = -1, $iDecorIndex = -1
    Scene_ResolveHomeHit($iMouseX, $iMouseY, $iKind, $iDecorIndex)
    ; Arret maladie : seuls les objets de decor repondent (issue #1179).
    If HomeMedic_IsSickAtHome() And $iKind <> $HOME_HIT_DECOR Then Return False

    Switch $iKind
        Case $HOME_HIT_COUCH
            Return Teacher_StartRestAction()
        Case $HOME_HIT_COPIES
            Return Teacher_StartCorrectCopiesAction()
        Case $HOME_HIT_COMPUTER
            Return Teacher_StartShareExperienceAction()
        Case $HOME_HIT_LIGHT_SWITCH
            Return HomeLight_StartSwitch()
        Case $HOME_HIT_XMAS_STAR
            Return XmasHats_HandleStarClick($XMAS_HAT_PLACE_HOME)
        Case $HOME_HIT_TROPHY
            ; Rejoue la fete (issue #1367), retour a la maison a sa fin.
            Return Celebration_Start()
        Case $HOME_HIT_PAPER_PILE
            Return HomePaperPile_Knock()
        Case $HOME_HIT_DECOR
            If $iDecorIndex < 0 Then
                Return False
            EndIf
            If HomeMedic_IsSickAtHome() Then Return OffClassAmbience_SickDecorSay()
            Local $aItems = Scene_BuildHomeDecorItems()
            Return Room_StartDecorSay($aItems[$iDecorIndex][$HOME_DECOR_DESC_KEY])
    EndSwitch
    Return False
EndFunc
