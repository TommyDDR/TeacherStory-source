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
Global Enum $HOME_HIT_DECOR, $HOME_HIT_COUCH, $HOME_HIT_COPIES, $HOME_HIT_COMPUTER
Global Const $HOME_CAND_ASSET = $HT_COL_USER0
Global Const $HOME_CAND_WX = $HT_COL_USER0 + 1
Global Const $HOME_CAND_WY = $HT_COL_USER0 + 2
Global Const $HOME_CAND_DECOR_IDX = $HT_COL_USER0 + 3
Global Const $HOME_CAND_COLS = $HT_COL_USER0 + 4

; Cache de survol : mis a jour une fois par frame (Scene_UpdateHomeHover),
; dans le hover block. -1 = rien sous le curseur.
Global $g_iHomeHoverKind = -1
Global $g_iHomeHoverDecorIndex = -1

Func Render_DrawHomeInteractiveGlows($hGraphics)
    Local $bSharingExperience = ($g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And _
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD And _
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_COMPUTER)
    Local $bReturningChair = False
    Local $iComputerChairWorldX = $HOME_RENDER_X + 117
    Local $iComputerChairWorldY = $HOME_RENDER_Y + 18
    Render_GetHomeShareExperienceChairWorldPosition($iComputerChairWorldX, $iComputerChairWorldY, $bReturningChair)

    ; Le canape et la table basse sont dessines ici (et non dans la couche
    ; statique) pour que le glow pulse chaque frame juste derriere le canape.
    Local $iCanapeAsset = HomeDeco_GetCanapeAsset()
    If Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 0) Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $iCanapeAsset, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21, 80)
    EndIf
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_CANAPE, $iCanapeAsset, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    If HomeDeco_CanapeHasSuper() Then
        HomeDeco_DrawAsset($hGraphics, $HOMEDECO_CANAPE, $ASSET_HOME_CANAP_SUPER, $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21)
    EndIf
    If Not Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher() Then
        Render_DrawHomeCoffeeTableToGraphics($hGraphics)
    EndIf
    If Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1) And Not $bSharingExperience Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8, 80)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8)
    If Render_IsShareExperienceChairVisible($bSharingExperience, $bReturningChair) And _
            Not Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_HOME, $bSharingExperience, $bReturningChair) Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iComputerChairWorldX, $iComputerChairWorldY)
    EndIf
EndFunc

Func Render_DrawHomeToGraphics($hGraphics)
    Local $hBG = Render_CreateSolidBrush($COLOR_DARK_NAVY)

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBG)

    Render_DrawHomeDoorToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_1, $HOME_RENDER_X + 8, $HOME_RENDER_Y + 5)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_SOL_CHAMBRE, HomeDeco_GetAsset($HOMEDECO_SOL_CHAMBRE), $HOME_RENDER_X, $HOME_RENDER_Y)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_SOL_SDB, HomeDeco_GetAsset($HOMEDECO_SOL_SDB), $HOME_RENDER_X - 26, $HOME_RENDER_Y + 54)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetMurFondAsset(), $HOME_RENDER_X + -2, $HOME_RENDER_Y + -24)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_CHAMBRE, HomeDeco_GetAsset($HOMEDECO_MUR_CHAMBRE), $HOME_RENDER_X + 2, $HOME_RENDER_Y - 20)
    Render_DrawHomeValeurFrameToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HOME_TABLE_CHEVET, $HOME_RENDER_X + 65, $HOME_RENDER_Y - 6)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + -5)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 8)

    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_LIT), $HOME_RENDER_X + 41, $HOME_RENDER_Y - 7)
    _GDIPlus_BrushDispose($hBG)
EndFunc

Func Render_DrawHomeCoffeeTableToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_TABLE_BASSE), $HOME_TABLE_BASSE_RENDER_X, $HOME_TABLE_BASSE_RENDER_Y)
EndFunc

; Cadre decoratif "valeur_empty" accroche sur le mur du fond, a gauche de la porte
; (issue #397). Helper commun a la scene home (Render_DrawHomeToGraphics) et a la
; vue read-only "Chez soi" (ChezSoi_DrawHomeRoomToGraphics) : un seul endroit a
; ajuster pour la position. A appeler juste apres le dessin du mur du fond.
; Position de depart "hauteur du regard" ; a affiner manuellement.
Func Render_DrawHomeValeurFrameToGraphics($hGraphics)
    ; Deblocage des tableaux (issue #399) : chaque cadre "valeur" est debloque par
    ; un grade obtenu au-dela du grade 1. Grade 1 -> aucun tableau, grade 3 -> les
    ; 2 premiers, etc. (nb de tableaux = grade - 1). Les emplacements encore
    ; verrouilles gardent le cadre vide "valeur_empty". L'image valeur represente
    ; un tableau. Pas de borne haute : si on ajoute des grades, il suffira d'ajouter
    ; des emplacements ici (la boucle ne parcourt que les slots declares).
    Local Const $iValeurSlots = 8
    Local $aValeurX[$iValeurSlots] = [12, 45, 55, 66, 76, 86, 107, 116]
    Local $aValeurY[$iValeurSlots] = [16, -2, -7, -13, -16, -14, -2, 0]
    Local $aValeurFlip[$iValeurSlots] = [False, False, False, False, False, True, True, True]

    Local $iUnlocked = Int($g_tScene[$SCENE_PROF_GRADE]) - 1
    If $iUnlocked < 0 Then $iUnlocked = 0

    For $i = 0 To $iValeurSlots - 1
        Local $iAsset
        If $i < $iUnlocked Then
            If $aValeurFlip[$i] Then
                $iAsset = $ASSET_HOME_VALEUR_FLIP
            Else
                $iAsset = $ASSET_HOME_VALEUR
            EndIf
        Else
            If $aValeurFlip[$i] Then
                $iAsset = $ASSET_HOME_VALEUR_EMPTY_FLIP
            Else
                $iAsset = $ASSET_HOME_VALEUR_EMPTY
            EndIf
        EndIf
        Render_DrawAssetWorldToGraphics($hGraphics, $iAsset, $HOME_RENDER_X + $aValeurX[$i], $HOME_RENDER_Y + $aValeurY[$i])
    Next
EndFunc

; Contenu pur du groupe mur SdB (bureau, papiers, murs, sanitaires), SANS le
; glow pulse : c'est le builder du calque mobilier (issue #565), appele a la
; reconstruction de la scene statique. L'ordre de dessin est celui d'origine.
Func Render_DrawHomeSdbWallGroupToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $HOME_RENDER_X + 93, $HOME_RENDER_Y + 51)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_FLIP, $HOME_RENDER_X + 95, $HOME_RENDER_Y + 55)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_STUFF_FLIP, $HOME_RENDER_X + 101, $HOME_RENDER_Y + 53)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $HOME_RENDER_X + 88, $HOME_RENDER_Y + 61)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $HOME_RENDER_X + 119, $HOME_RENDER_Y + 62)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
    ; Mur de la SdB : la base (SDB_MUR) tourne avec "Murs exterieurs" ; le papier
    ; peint est un overlay TOUJOURS affiche, independant, pilote/teinte uniquement
    ; par "Mur SdB" (boucle WALLPAPER_ALT_1 <-> WALLPAPER_ALT_2).
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetSdbMurAsset(), $HOME_SDB_MUR_RENDER_X, $HOME_SDB_MUR_RENDER_Y)
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_SDB, HomeDeco_GetSdbWallpaperAsset(), $HOME_SDB_MUR_RENDER_X + 1, $HOME_SDB_MUR_RENDER_Y + 19)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_WC), $HOME_RENDER_X + 157, $HOME_RENDER_Y + 60)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_LAVABO), $HOME_RENDER_X + 36, $HOME_RENDER_Y + 46)
    Render_DrawAssetWorldToGraphics($hGraphics, HomeDeco_GetAsset($HOMEDECO_BAIGNOIRE), $HOME_RENDER_X - 13, $HOME_RENDER_Y + 48)
EndFunc

Func Render_DrawHomeSdbWallToGraphics($hGraphics)
    ; Groupe non anime : 1 blit du calque mobilier au lieu de ~11 draws par
    ; frame (issue #565). Fallback en dessin direct si le calque n'existe pas.
    If Not Render_DrawSceneFurnitureLayerToGraphics($hGraphics, $g_hSceneFurnitureLayerABitmap) Then
        Render_DrawHomeSdbWallGroupToGraphics($hGraphics)
    EndIf
    ; Corriger les copies n'est proposee que pendant une mission active : dans le
    ; hub post-mission (maison, mission validee), seuls le canape et l'ordinateur
    ; restent interactifs, donc pas de glow sur le bureau. Le glow pulse chaque
    ; frame : il reste hors calque, et paper_2 est redessine par-dessus pour
    ; conserver l'ordre glow-derriere-objet.
    If Mission_HasActive() And Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1) Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48, 80)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_2, $HOME_RENDER_X + 111, $HOME_RENDER_Y + 48)
    EndIf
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
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_COMPUTER)
    Local $bReturningChair = False
    Local $bDrawCoffeeTableInFrontOfTeacher = Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher()
    Local $bDrawSdbWallInFrontOfTeacher = Render_ShouldDrawHomeSdbWallInFrontOfTeacher()
    Local $iChairWorldX = $HOME_SHARE_EXPERIENCE_CHAIR_BASE_X
    Local $iChairWorldY = $HOME_SHARE_EXPERIENCE_CHAIR_BASE_Y
    Render_GetHomeShareExperienceChairWorldPosition($iChairWorldX, $iChairWorldY, $bReturningChair)
    If $bDrawCoffeeTableInFrontOfTeacher Then
        Render_DrawHomeCoffeeTableToGraphics($hGraphics)
    EndIf
    If $bDrawSdbWallInFrontOfTeacher Then
        Render_DrawHomeSdbWallToGraphics($hGraphics)
    EndIf
    HomeDeco_DrawAsset($hGraphics, $HOMEDECO_MUR_EXT, HomeDeco_GetSdbMurExtAsset(), $HOME_SDB_MUR_EXT_RENDER_X, $HOME_SDB_MUR_EXT_RENDER_Y)
    If Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_HOME, $bSharingExperience, $bReturningChair) Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iChairWorldX, $iChairWorldY)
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

Func Render_ShouldDrawHomeSdbWallInFrontOfTeacher()
    If Render_ShouldDrawHomeCoffeeTableInFrontOfTeacher() Then
        Return True
    EndIf
    Return Not Render_IsTeacherInFrontOfHomeSdbWall()
EndFunc

Func Render_IsTeacherInFrontOfHomeSdbWall()
    ScenePath_EnsureGraphsInitialized()
    Local $iNodeX = ScenePath_GetNodeWorldX($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB)
    Local $iNodeY = ScenePath_GetNodeWorldY($SCENE_TYPE_HOME, $HOME_PATH_NODE_SDB)
    Local $iTeacherIsoX = 0
    Local $iTeacherIsoY = 0
    Local $iNodeIsoX = 0
    Local $iNodeIsoY = 0
    Render_PosToIsoSortPos($g_tScene[$SCENE_PROF_X], $g_tScene[$SCENE_PROF_Y], $iTeacherIsoX, $iTeacherIsoY)
    Render_PosToIsoSortPos($iNodeX, $iNodeY, $iNodeIsoX, $iNodeIsoY)
    Return ($iTeacherIsoY > $iNodeIsoY)
EndFunc

Func Render_IsTeacherInFrontOfHomeObstacle($iLeftX, $iLeftY, $iRightX, $iRightY)
    Render_EnsureTeacherSortCache()
    Return (Render_CompareGroundSegments($g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], _
            $iLeftX, $iLeftY, $iRightX, $iRightY) >= 0)
EndFunc

; Hitbox du canape (repos) chez soi. Mutualisee entre le clic et le survol
; (popup d'action, issue #427).
Func Scene_IsHomeRestCouchHovered($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf

    ; Survol pixel-perfect (issue #719) : seuls les pixels opaques du canape
    ; declenchent l'action, pas les zones transparentes de sa boite englobante.
    Return Scene_PointHitsWorldAsset(HomeDeco_GetCanapeAsset(), $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21, $iMouseX, $iMouseY)
EndFunc

Func Scene_HandleHomeRestCouchClick($iMouseX, $iMouseY)
    If Not Scene_IsHomeRestCouchHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf
    ; Objet de decor devant (mobilier) : il prend le clic, pas l'action repos.
    If Scene_GetHomeDecorHoveredIndex($iMouseX, $iMouseY) >= 0 Then
        Return False
    EndIf

    Return Teacher_StartRestAction()
EndFunc

Func Scene_IsHomeCorrectCopiesHovered($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf

    ; Hub post-mission : corriger les copies est indisponible (plus de mission /
    ; d'eleves a noter). Seuls canape (repos) et ordinateur (partage) subsistent.
    If Not Mission_HasActive() Then
        Return False
    EndIf

    ; Hitbox sur le bureau (chair + desk + paper) en home : bornes alignees
    ; sur les assets dessines dans Render_DrawHomeToGraphics.
    Local $iDeskWorldX = $HOME_RENDER_X + 93
    Local $iDeskWorldY = $HOME_RENDER_Y + 51
    Local $iScreenX = Render_WorldToScreenX($iDeskWorldX)
    Local $iScreenY = Render_WorldToScreenY($iDeskWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_DESK_FLIP))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_DESK_FLIP))
    Return Not ($iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight)
EndFunc

Func Scene_HandleHomeCorrectCopiesClick($iMouseX, $iMouseY)
    If Not Scene_IsHomeCorrectCopiesHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf

    Return Teacher_StartCorrectCopiesAction()
EndFunc

Func Scene_IsHomeShareExperienceHovered($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return False
    EndIf

    Local $iOrdiWorldX = $HOME_RENDER_X + 124
    Local $iOrdiWorldY = $HOME_RENDER_Y + 8
    Local $iScreenX = Render_WorldToScreenX($iOrdiWorldX)
    Local $iScreenY = Render_WorldToScreenY($iOrdiWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HOME_ORDI))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HOME_ORDI))
    Return Not ($iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight)
EndFunc

Func Scene_HandleHomeShareExperienceClick($iMouseX, $iMouseY)
    If Not Scene_IsHomeShareExperienceHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf

    Return Teacher_StartShareExperienceAction()
EndFunc

; Cadre "valeur" sous le curseur en home. Renvoie l'id du tableau (1..8) pour un
; cadre debloque, $VALEUR_HOVER_EMPTY (0) pour un cadre vide ("Marque sur le mur",
; issue #541), ou $VALEUR_HOVER_NONE (-1) si aucun. La geometrie et la regle de
; deblocage sont alignees sur Render_DrawHomeValeurFrameToGraphics : le slot i
; (debloque quand grade > i+1) affiche le tableau d'id i+1. Mutualise entre le clic
; (ouverture de l'overlay, cadres debloques seulement, issue #429) et le survol
; (popup nom pour les debloques issue #431, "Marque sur le mur" pour les vides #541).
; Priorite aux cadres debloques : ils renvoient leur id immediatement, un cadre vide
; n'est retenu que si aucun cadre debloque n'est sous le curseur.
Func Scene_GetHomeValeurIdAt($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return $VALEUR_HOVER_NONE
    EndIf

    Local Const $iValeurSlots = 8
    Local $aValeurX[$iValeurSlots] = [12, 45, 55, 66, 76, 86, 107, 116]
    Local $aValeurY[$iValeurSlots] = [16, -2, -7, -13, -16, -14, -2, 0]

    Local $iUnlocked = Int($g_tScene[$SCENE_PROF_GRADE]) - 1
    If $iUnlocked < 0 Then $iUnlocked = 0

    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HOME_VALEUR))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HOME_VALEUR))

    Local $iEmptyHit = $VALEUR_HOVER_NONE
    For $i = 0 To $iValeurSlots - 1
        Local $iScreenX = Render_WorldToScreenX($HOME_RENDER_X + $aValeurX[$i])
        Local $iScreenY = Render_WorldToScreenY($HOME_RENDER_Y + $aValeurY[$i])
        If $iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or _
                $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight Then
            ContinueLoop
        EndIf
        If $i < $iUnlocked Then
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

; Index de l'objet de decor home survole, ou -1.
Func Scene_GetHomeDecorHoveredIndex($iMouseX, $iMouseY)
    If Not Scene_IsHome() Then
        Return -1
    EndIf
    Local $aItems = Scene_BuildHomeDecorItems()
    For $i = 0 To UBound($aItems) - 1
        ; Survol pixel-perfect : evite qu'une zone transparente d'un sprite (ex. le
        ; lit au-dessus de la table basse) capture le survol a la place du sprite
        ; reellement visible dessous (issue #719).
        If Scene_PointHitsWorldAsset($aItems[$i][$HOME_DECOR_ASSET], $aItems[$i][$HOME_DECOR_WX], $aItems[$i][$HOME_DECOR_WY], $iMouseX, $iMouseY) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Nom (cle L10n) de l'objet de decor home survole, ou "".
Func Scene_GetHomeDecorHoverName($iMouseX, $iMouseY)
    Local $iIndex = Scene_GetHomeDecorHoveredIndex($iMouseX, $iMouseY)
    If $iIndex < 0 Then
        Return ""
    EndIf
    Local $aItems = Scene_BuildHomeDecorItems()
    Return $aItems[$iIndex][$HOME_DECOR_NAME_KEY]
EndFunc

; Clic sur un objet de decor home : James commente la description associee.
Func Scene_HandleHomeDecorClick($iMouseX, $iMouseY)
    Local $iIndex = Scene_GetHomeDecorHoveredIndex($iMouseX, $iMouseY)
    If $iIndex < 0 Then
        Return False
    EndIf
    Local $aItems = Scene_BuildHomeDecorItems()
    Return Room_StartDecorSay($aItems[$iIndex][$HOME_DECOR_DESC_KEY])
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

Func __HomeAddDecorCand(ByRef $aCand, ByRef $iRow, $aItems, $iDecorIndex)
    __HomeAddHitCand($aCand, $iRow, $HOME_HIT_DECOR, $aItems[$iDecorIndex][$HOME_DECOR_ASSET], _
            $aItems[$iDecorIndex][$HOME_DECOR_WX], $aItems[$iDecorIndex][$HOME_DECOR_WY], True, $iDecorIndex)
EndFunc

; Construit la liste des candidats interactifs de la chambre, arriere->avant.
Func Scene_BuildHomeHitCandidates()
    Local $aItems = Scene_BuildHomeDecorItems()
    Local $aCand[9][$HOME_CAND_COLS]
    Local $iRow = 0

    __HomeAddDecorCand($aCand, $iRow, $aItems, 2) ; table de chevet
    __HomeAddDecorCand($aCand, $iRow, $aItems, 1) ; lit
    __HomeAddHitCand($aCand, $iRow, $HOME_HIT_COUCH, HomeDeco_GetCanapeAsset(), $HOME_RENDER_X + 137, $HOME_RENDER_Y + 21, True) ; canape (repos)
    __HomeAddDecorCand($aCand, $iRow, $aItems, 0) ; table basse (devant le canape)
    __HomeAddHitCand($aCand, $iRow, $HOME_HIT_COMPUTER, $ASSET_HOME_ORDI, $HOME_RENDER_X + 124, $HOME_RENDER_Y + 8, False) ; ordinateur (partage)
    ; Copies : seulement pendant une mission active (indispo dans le hub
    ; post-mission). Pixel-perfect sur le bureau reellement dessine (95,55) : la
    ; boite englobante rectangulaire debordait a gauche du bureau visible et
    ; declenchait la popup dans le vide (issue #721).
    If Mission_HasActive() Then
        __HomeAddHitCand($aCand, $iRow, $HOME_HIT_COPIES, $ASSET_DESK_FLIP, $HOME_RENDER_X + 95, $HOME_RENDER_Y + 55, True)
    EndIf
    __HomeAddDecorCand($aCand, $iRow, $aItems, 3) ; WC (groupe mur SdB, devant)
    __HomeAddDecorCand($aCand, $iRow, $aItems, 4) ; lavabo
    __HomeAddDecorCand($aCand, $iRow, $aItems, 5) ; baignoire

    ; La liste peut avoir une ligne de moins (copies absentes) : renvoyer le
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

    Switch $iKind
        Case $HOME_HIT_COUCH
            Return Teacher_StartRestAction()
        Case $HOME_HIT_COPIES
            Return Teacher_StartCorrectCopiesAction()
        Case $HOME_HIT_COMPUTER
            Return Teacher_StartShareExperienceAction()
        Case $HOME_HIT_DECOR
            If $iDecorIndex < 0 Then
                Return False
            EndIf
            Local $aItems = Scene_BuildHomeDecorItems()
            Return Room_StartDecorSay($aItems[$iDecorIndex][$HOME_DECOR_DESC_KEY])
    EndSwitch
    Return False
EndFunc
