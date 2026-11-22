; =====================================================================
;  Resolveur d'occlusion UNIFIE de la salle des profs (issue #721)
;  ------------------------------------------------------------------
;  Declarations (en tete pour etre visibles des glows/popups en debut de
;  fichier). Les fonctions du resolveur sont en fin de fichier, apres les
;  constantes d'offset des PNJ dont elles dependent.
;
;  Une seule liste de candidats ordonnee ARRIERE->AVANT (ordre de dessin
;  reel : cf. Render_DrawStaffRoomToGraphics, Render_DrawStaffRoomMeeting*,
;  Render_DrawStaffRoomInteractiveGlows et le pipeline main.au3). Le coeur
;  generique HitTest_ResolveTopmost renvoie l'objet du dessus sous le
;  curseur ; survol, popup, glow ET clic consomment ce meme resultat ->
;  fini les doubles popups et les desaccords glow/popup (ex. machine a
;  cafe dessinee devant le distributeur).
; =====================================================================
Global Enum $SR_HIT_DECOR, $SR_HIT_COFFEE, $SR_HIT_COUCH, $SR_HIT_COPIES, $SR_HIT_COMPUTER, $SR_HIT_EINSTEIN, $SR_HIT_PEGGY, $SR_HIT_EDDY, $SR_HIT_XMAS_STAR
; Colonnes utilisateur du descripteur de candidat (au-dela des colonnes
; reservees au coeur HitTest.au3).
Global Const $SR_CAND_ASSET = $HT_COL_USER0
Global Const $SR_CAND_WX = $HT_COL_USER0 + 1
Global Const $SR_CAND_WY = $HT_COL_USER0 + 2
Global Const $SR_CAND_DECOR_IDX = $HT_COL_USER0 + 3
Global Const $SR_CAND_COLS = $HT_COL_USER0 + 4
; Coin du canape noir, relatif au coin de la piece (deplace par le mode photo,
; PhotoMode_GetStaffCouchOffset).
Global Const $STAFF_ROOM_COUCH_OFFSET_X = 39
Global Const $STAFF_ROOM_COUCH_OFFSET_Y = 54

; Cache de survol : mis a jour une fois par frame (Scene_UpdateStaffRoomHover)
; avant le dessin des glows et des popups. -1 = rien sous le curseur.
Global $g_iStaffRoomHoverKind = -1
Global $g_iStaffRoomHoverDecorIndex = -1

Func Render_DrawStaffRoomInteractiveGlows($hGraphics)
    Local $iStaffRoomGlowPulseMs = 80
    Local $bSharingExperience = ($g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And _
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD And _
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_BACK_ORDI)
    Local $bReturningChair = False
    Local $bCanGlowRest = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 0)
    Local $bCanGlowShare = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1)
    Local $bCanGlowCorrect = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 2)
    Local $iChairWorldX = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X
    Local $iChairWorldY = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y

    Render_GetStaffRoomShareExperienceChairWorldPosition($iChairWorldX, $iChairWorldY, $bReturningChair)

    ; Survol lu dans $g_iStaffRoomHoverKind, deja resolu une fois pour cette
    ; frame par Scene_UpdateStaffRoomHover (issue #721/#737) : chaque glow
    ; refaisait sinon son propre LockBits pixel-perfect PLUS un balayage complet
    ; des 9 objets de decor.
    If $bCanGlowShare And Not $bSharingExperience Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_ORDI, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18, $iStaffRoomGlowPulseMs, _
                ($g_iStaffRoomHoverKind = $SR_HIT_COMPUTER))
    EndIf
    ; Canape : deplace pres du tableau de liege pour la photo de la salle des
    ; profs (mode photo, issue #1413).
    Local $iCouchX = $STAFF_ROOM_COUCH_OFFSET_X, $iCouchY = $STAFF_ROOM_COUCH_OFFSET_Y
    PhotoMode_GetStaffCouchOffset($iCouchX, $iCouchY)
    If $bCanGlowRest Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_CANAPE3_FLIP, $STAFF_ROOM_RENDER_X + $iCouchX, $STAFF_ROOM_RENDER_Y + $iCouchY, $iStaffRoomGlowPulseMs, _
                ($g_iStaffRoomHoverKind = $SR_HIT_COUCH))
    EndIf

    ; Glow de survol sur la machine a cafe : feedback visuel pur (pas une action
    ; d'inter-cours), donc seulement la version "selectionnee" au survol, sans
    ; pulsation permanente. Dessine dans la couche dynamique (par-frame) car le
    ; rendu statique de la machine est mis en cache et ne reagit pas a la souris ;
    ; on redessine la machine par-dessus son glow, comme l'ORDI et le canape.
    If $g_iStaffRoomHoverKind = $SR_HIT_COFFEE Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($ASSET_MACHINE_CAFE), $ASSET_MACHINE_CAFE, $STAFF_ROOM_RENDER_X + 226, $STAFF_ROOM_RENDER_Y + 45, 1.0)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MACHINE_CAFE, $STAFF_ROOM_RENDER_X + 226, $STAFF_ROOM_RENDER_Y + 45)
    EndIf

    ; Meme glow de survol pur sur le tableau de liege (issue #618) : redessine le
    ; tableau par-dessus son glow, le decor statique etant en cache.
    ; Tableau de liege = objet de decor index 4 (cf. $g_aStaffRoomDecorItems).
    If $g_iStaffRoomHoverKind = $SR_HIT_DECOR And $g_iStaffRoomHoverDecorIndex = 4 Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($ASSET_TABLEAU_LIEGE), $ASSET_TABLEAU_LIEGE, $STAFF_ROOM_RENDER_X + 84, $STAFF_ROOM_RENDER_Y + 30, 1.0)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLEAU_LIEGE, $STAFF_ROOM_RENDER_X + 84, $STAFF_ROOM_RENDER_Y + 30)
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_ORDI, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18)
    If $bSharingExperience And Not $bReturningChair Then
        Render_DrawStaffRoomComputerScreenToGraphics($hGraphics, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18)
    ElseIf Not Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_STAFF_ROOM, $bSharingExperience, $bReturningChair, $iChairWorldY) Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iChairWorldX, $iChairWorldY)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CANAPE3_FLIP, $STAFF_ROOM_RENDER_X + $iCouchX, $STAFF_ROOM_RENDER_Y + $iCouchY)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_LOCKER_YELLOW, $STAFF_ROOM_RENDER_X + 31, $STAFF_ROOM_RENDER_Y + 61)
    Render_DrawStaffRoomEinstein($hGraphics)
EndFunc

Func Render_GetStaffRoomShareExperienceChairWorldPosition(ByRef $iChairWorldX, ByRef $iChairWorldY, ByRef $bReturningChair)
    ; Cible de retour editable pour ajuster visuellement la position finale.
    Local Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_X = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X + $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_X + $SHARE_EXPERIENCE_CHAIR_PUSH2_X
    Local Const $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_Y = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y + $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_Y + $SHARE_EXPERIENCE_CHAIR_PUSH2_Y
    Render_GetShareExperienceChairWorldPosition($SCENE_TYPE_STAFF_ROOM, _
            $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X, $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y, _
            $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_X, $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_PUSH_Y, _
            $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_X, $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_RETURN_TARGET_Y, _
            $iChairWorldX, $iChairWorldY, $bReturningChair)
EndFunc

Func Render_GetShareExperienceChairWorldPosition($iSceneType, $iBaseX, $iBaseY, $iPushX, $iPushY, $iReturnTargetX, $iReturnTargetY, ByRef $iChairWorldX, ByRef $iChairWorldY, ByRef $bReturningChair)
    Local $iAnimState = $SHARE_CHAIR_ANIM_NONE
    Local $fProgress = 0.0

    $bReturningChair = False
    If Not Room_GetShareChairAnimationState($iSceneType, $iAnimState, $fProgress) Then
        Return
    EndIf

    Local $iPushedChairX = $iBaseX + $iPushX
    Local $iPushedChairY = $iBaseY + $iPushY
    Switch $iAnimState
        Case $SHARE_CHAIR_ANIM_PUSHING, $SHARE_CHAIR_ANIM_PUSHED
            If $iAnimState = $SHARE_CHAIR_ANIM_PUSHED Then
                $fProgress = 1.0
            EndIf
            Local $fChairX = $iBaseX + ($iPushX * $fProgress)
            Local $fChairY = $iBaseY + ($iPushY * $fProgress)
            If $fChairX >= 0 Then
                $iChairWorldX = Int($fChairX + 0.5)
            Else
                $iChairWorldX = Int($fChairX - 0.5)
            EndIf
            If $fChairY >= 0 Then
                $iChairWorldY = Int($fChairY + 0.5)
            Else
                $iChairWorldY = Int($fChairY - 0.5)
            EndIf

        Case $SHARE_CHAIR_ANIM_RETURNING_TO_COMPUTER
            $bReturningChair = True
            Local $fChairX = $iPushedChairX + (($iReturnTargetX - $iPushedChairX) * $fProgress)
            Local $fChairY = $iPushedChairY + (($iReturnTargetY - $iPushedChairY) * $fProgress)
            If $fChairX >= 0 Then
                $iChairWorldX = Int($fChairX + 0.5)
            Else
                $iChairWorldX = Int($fChairX - 0.5)
            EndIf
            If $fChairY >= 0 Then
                $iChairWorldY = Int($fChairY + 0.5)
            Else
                $iChairWorldY = Int($fChairY - 0.5)
            EndIf

        Case $SHARE_CHAIR_ANIM_REPUSHING
            ; chair.pull(0, 0.5) : posee d'un coup, reculee d'une demi-case.
            $bReturningChair = True
            Local $fChairX = $iBaseX + ($iPushX * $SHARE_CHAIR_EXIT_PULL_RATIO)
            Local $fChairY = $iBaseY + ($iPushY * $SHARE_CHAIR_EXIT_PULL_RATIO)
            If $fChairX >= 0 Then
                $iChairWorldX = Int($fChairX + 0.5)
            Else
                $iChairWorldX = Int($fChairX - 0.5)
            EndIf
            If $fChairY >= 0 Then
                $iChairWorldY = Int($fChairY + 0.5)
            Else
                $iChairWorldY = Int($fChairY - 0.5)
            EndIf

        Case $SHARE_CHAIR_ANIM_RETURNING_TO_BASE
            ; chair.pull(0,0, 300) : de la demi-case vers sa place, en TBurnIn.
            $bReturningChair = True
            Local $fExitRatio = $SHARE_CHAIR_EXIT_PULL_RATIO * (1 - SkillScoreUnits_BurnIn($fProgress))
            Local $fChairX = $iBaseX + ($iPushX * $fExitRatio)
            Local $fChairY = $iBaseY + ($iPushY * $fExitRatio)
            If $fChairX >= 0 Then
                $iChairWorldX = Int($fChairX + 0.5)
            Else
                $iChairWorldX = Int($fChairX - 0.5)
            EndIf
            If $fChairY >= 0 Then
                $iChairWorldY = Int($fChairY + 0.5)
            Else
                $iChairWorldY = Int($fChairY - 0.5)
            EndIf
    EndSwitch
EndFunc

Func Render_IsShareExperienceChairVisible($bSharingExperience, $bReturningChair)
    Return (Not $bSharingExperience Or $bReturningChair)
EndFunc

; $iChairWorldY : coin haut de la chaise (monde) ; $SHARE_CHAIR_FRONT_THRESHOLD_DY
; plus bas, le seuil quand James en sort (Room_IsTeacherBehindShareChairAt, issue
; #1179) : sur la case de la chaise, ses pieds sont au-dessus ; des qu'il
; descend, il passe devant (le pied de la chaise etait trop bas, elle le
; couvrait jusqu'a la fin de la sortie).
Func Render_ShouldDrawShareExperienceChairInFrontOfTeacher($iSceneType, $bSharingExperience, $bReturningChair, $iChairWorldY)
    If Not Render_IsShareExperienceChairVisible($bSharingExperience, $bReturningChair) Then
        Return False
    EndIf
    Return Room_IsTeacherBehindShareChairAt($iSceneType, $iChairWorldY + $SHARE_CHAIR_FRONT_THRESHOLD_DY)
EndFunc

Func Render_DrawStaffRoomComputerScreenToGraphics($hGraphics, $iWorldX, $iWorldY)
    Local $iScreenAsset = $ASSET_SCREEN_1
    If $g_tScene[$SCENE_PROF_ACTION_TIMER] <> 0 Then
        If Mod(Int(TimerDiff($g_tScene[$SCENE_PROF_ACTION_TIMER]) / 140), 2) = 1 Then
            $iScreenAsset = $ASSET_SCREEN_2
        EndIf
    EndIf
    If $g_aAssets[$iScreenAsset] = 0 Then
        Return
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $iScreenAsset, $iWorldX, $iWorldY - 1)
EndFunc

; Porte de la salle des profs, cote decor statique : seulement fermee. Ouverte,
; le battant pivote dans la piece DEVANT le passage : James le traverse par
; derriere, la porte ouverte se dessine donc apres James en passe avant-plan
; (Render_DrawStaffRoomOpenDoorToGraphics, issue #607).
Func Render_DrawStaffRoomDoorToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf
    If $g_bStaffRoomDoorOpen Then
        Return
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_CLOSE_2_FLIP, $STAFF_ROOM_RENDER_X + 198, $STAFF_ROOM_RENDER_Y + 28)
EndFunc

; Passe avant-plan de la porte ouverte (battant + encadrement), par-dessus
; James. No-op porte fermee.
Func Render_DrawStaffRoomOpenDoorToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf
    If Not $g_bStaffRoomDoorOpen Then
        Return
    EndIf

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOOR_OPEN_2_FLIP, $STAFF_ROOM_RENDER_X + 198, $STAFF_ROOM_RENDER_Y + 28)
EndFunc

; --- Popup "DrinkCoffee" au survol de la machine a cafe (issue #475) ----------
; Reprend le style de la popup "nom" des valeurs (cf. ValeurTableau) : petit
; cartouche fond noir / texte #86A4B5 (police small) ancre sur la souris. Texte
; constant (cle L10n DrinkCoffee) : cache 1 entree, reconstruit seulement quand
; le texte resolu change (changement de langue).
Global $g_hStaffRoomCoffeePopupBmp = 0
Global $g_sStaffRoomCoffeePopupCacheText = ""
Global $g_iStaffRoomCoffeePopupW = 0
Global $g_iStaffRoomCoffeePopupH = 0

Func Render_DrawStaffRoomCoffeeHoverPopup($hGfx)
    If $hGfx = 0 Then Return
    If Not Scene_IsStaffRoom() Then Return
    ; Pas de popup pendant que James parle deja (bulle du clic).
    If TeacherCutscene_IsActive() Then Return
    ; Occlusion unifiee (issue #721) : popup seulement si la machine a cafe est
    ; l'objet du dessus sous le curseur.
    If $g_iStaffRoomHoverKind <> $SR_HIT_COFFEE Then Return

    Local $sText = L10n_Get("DrinkCoffee")
    If $sText = "" Then Return

    Render_EnsureStaffRoomCoffeePopupCache($hGfx, $sText)
    If $g_hStaffRoomCoffeePopupBmp = 0 Then Return

    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iX = $iMouseX - Int($g_iStaffRoomCoffeePopupW / 2)
    Local $iY = $iMouseY + Render_HudScaled(15)

    ; Clamp dans la zone logique pour ne pas deborder sous les bords.
    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $g_iStaffRoomCoffeePopupW
    If $iX > $iMaxX Then $iX = $iMaxX
    If $iX < 0 Then $iX = 0
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_iStaffRoomCoffeePopupH
    If $iY > $iMaxY Then $iY = $iMaxY
    If $iY < 0 Then $iY = 0

    PopupAnim_BlitBitmapHud($hGfx, "staff_coffee", $g_hStaffRoomCoffeePopupBmp, $iX, $iY)
EndFunc

; (Re)construit le cache du popup (fond noir + texte #86A4B5) si le texte a change.
Func Render_EnsureStaffRoomCoffeePopupCache($hMeasureGfx, $sText)
    If $g_hStaffRoomCoffeePopupBmp <> 0 And $g_sStaffRoomCoffeePopupCacheText = $sText Then Return

    Render_DisposeStaffRoomCoffeePopupCache()

    Local $aMeasure = Render_MeasureSmallText($hMeasureGfx, $sText, $FONT_SMALL)
    If Not IsArray($aMeasure) Then Return
    Local $iW = Int($aMeasure[0])
    Local $iH = Int($aMeasure[1])
    If $iW < 1 Or $iH < 1 Then Return

    Local $hG = 0
    Local $hBmp = Render_CreateOffscreenBitmap($iW, $iH, $hG)
    If $hBmp = 0 Then Return
    ; Sous-ensemble de modes (pas d'InterpolationMode) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    ; Fond noir opaque.
    Local $hBg = Render_CreateSolidBrush($COLOR_BLACK)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Texte blanc opaque.
    Render_DrawSmallTextOnGraphics($hG, $sText, 0, 0, $FONT_SMALL, $COLOR_DECOR_TIP_TEXT, $iW, $iH)

    _GDIPlus_GraphicsDispose($hG)
    $g_hStaffRoomCoffeePopupBmp = $hBmp
    $g_sStaffRoomCoffeePopupCacheText = $sText
    $g_iStaffRoomCoffeePopupW = $iW
    $g_iStaffRoomCoffeePopupH = $iH
EndFunc

Func Render_DisposeStaffRoomCoffeePopupCache()
    If $g_hStaffRoomCoffeePopupBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hStaffRoomCoffeePopupBmp)
        $g_hStaffRoomCoffeePopupBmp = 0
    EndIf
    $g_sStaffRoomCoffeePopupCacheText = ""
    $g_iStaffRoomCoffeePopupW = 0
    $g_iStaffRoomCoffeePopupH = 0
EndFunc

; --- Objets de decor interactifs de la salle des profs : popup au survol +
; action au clic. Deux familles d'action :
;  - SAY  : James commente sur place (mini-cutscene SAY, cle "say"). Range-dossiers
;           + casier jaune (#477), distributeur et piles de copies (#618).
;  - WALK : James se deplace devant l'objet (mini-cutscene MOVE_NODE + FACE), sans
;           replique. Tableau de liege (#618), qui ouvre ensuite le classement (#1264).
; Meme cartouche texte au survol (cle L10n "hover") que la machine a cafe (#475).
; Table des objets, une ligne par element :
;   {offsetX, offsetY, asset, cleHover, action, cleSay, dureeSayMs, injecteNom}
; - offsets relatifs a $STAFF_ROOM_RENDER_X/Y, alignes sur les
;   Render_DrawAssetWorldToGraphics du decor (cf. Render_DrawStaffRoomToGraphics).
; - dureeSayMs : 0 => duree auto (nb de mots) ; sinon duree fixe.
; - injecteNom : True => resout ::name:: avec un prenom d'eleve aleatoire.
; Ordre des lignes = ordre de dessin des assets : le resolveur d'occlusion
; (HitTest_ResolveTopmost, alimente par Scene_BuildStaffRoomHitCandidates)
; parcourt les candidats de l'avant vers l'arriere, donc l'element dessine en
; dernier (affiche au-dessus) gagne quand deux hitboxes se chevauchent.
Global Const $STAFF_ROOM_FILE_SAY_MS = 1500 ; duree fixe historique des range-dossiers (#477)
Global Enum $STAFF_ITEM_ACTION_SAY, $STAFF_ITEM_ACTION_WALK
Global Enum $STAFF_ITEM_OFFX, $STAFF_ITEM_OFFY, $STAFF_ITEM_ASSET, $STAFF_ITEM_HOVER_KEY, $STAFF_ITEM_ACTION, $STAFF_ITEM_SAY_KEY, $STAFF_ITEM_SAY_MS, $STAFF_ITEM_NAME_PARAM, $STAFF_ITEM_COLS
Global $g_aStaffRoomDecorItems[9][$STAFF_ITEM_COLS] = [ _
        [212, 37, $ASSET_DECO_DISTRIBUTEUR, "VendingMachine", $STAFF_ITEM_ACTION_SAY, "VendingMachineDesc", 0, False], _
        [132, 17, $ASSET_PAPER_1_FLIP, "Papers", $STAFF_ITEM_ACTION_SAY, "PapersDesc2", 0, False], _
        [118, 18, $ASSET_DOSSIER_METAL_FLIP, "File", $STAFF_ITEM_ACTION_SAY, "FileDesc1", $STAFF_ROOM_FILE_SAY_MS, False], _
        [108, 22, $ASSET_DOSSIER_METAL_FLIP, "File", $STAFF_ITEM_ACTION_SAY, "FileDesc2", $STAFF_ROOM_FILE_SAY_MS, False], _
        [84, 30, $ASSET_TABLEAU_LIEGE, "RankingLink", $STAFF_ITEM_ACTION_WALK, "", 0, False], _
        [70, 43, $ASSET_DOSSIER_METAL_FLIP, "File", $STAFF_ITEM_ACTION_SAY, "FileDesc3", $STAFF_ROOM_FILE_SAY_MS, False], _
        [6, 74, $ASSET_DOSSIER_METAL_FLIP, "File", $STAFF_ITEM_ACTION_SAY, "FileDesc4", $STAFF_ROOM_FILE_SAY_MS, False], _
        [31, 61, $ASSET_LOCKER_YELLOW, "FileYellow", $STAFF_ITEM_ACTION_SAY, "FileYellowDesc", $STAFF_ROOM_FILE_SAY_MS, False], _
        [189, 64, $ASSET_PAPER_1, "Papers", $STAFF_ITEM_ACTION_SAY, "PapersDesc1", 0, True] _
        ]

; Action au clic d'un objet de decor identifie par son index (issue #618/#721) :
; WALK (James se deplace, tableau de liege) ou SAY (replique sur place, avec
; injection d'un prenom d'eleve pour ::name:: si demande).
Func Scene_HandleStaffRoomDecorClickByIndex($iIndex)
    If $iIndex < 0 Then
        Return False
    EndIf

    If $g_aStaffRoomDecorItems[$iIndex][$STAFF_ITEM_ACTION] = $STAFF_ITEM_ACTION_WALK Then
        Return StaffRoom_StartRankingBoardWalk()
    EndIf

    Local $mParams = Default
    If $g_aStaffRoomDecorItems[$iIndex][$STAFF_ITEM_NAME_PARAM] Then
        $mParams = __L10n_P("name", Data_GetRandomStudentFirstName())
    EndIf
    Return Room_StartDecorSay($g_aStaffRoomDecorItems[$iIndex][$STAFF_ITEM_SAY_KEY], _
            $g_aStaffRoomDecorItems[$iIndex][$STAFF_ITEM_SAY_MS], $mParams)
EndFunc

; Popup "nom de l'objet" au survol des objets de decor (issue #477/#618). Reprend
; a l'identique le style et le cache du popup cafe : un seul cartouche a la fois,
; cache texte-keye (reconstruit seulement quand le texte resolu change, ex.
; changement de langue ou survol d'un objet a libelle different).
Global $g_hStaffRoomDecorPopupBmp = 0
Global $g_sStaffRoomDecorPopupCacheText = ""
Global $g_iStaffRoomDecorPopupW = 0
Global $g_iStaffRoomDecorPopupH = 0

Func Render_DrawStaffRoomDecorHoverPopup($hGfx)
    If $hGfx = 0 Then Return
    If Not Scene_IsStaffRoom() Then Return
    ; Pas de popup pendant que James parle deja (bulle du clic).
    If TeacherCutscene_IsActive() Then Return
    ; Occlusion unifiee (issue #721) : popup "nom" seulement si l'objet du dessus
    ; est bien un objet de decor. Les priorites ad-hoc (Einstein/Peggy/Eddy, cafe
    ; devant le distributeur...) sont desormais gerees par le resolveur.
    ; Etoile du sapin (issue #1268) : meme cartouche.
    Local $sText = ""
    If $g_iStaffRoomHoverKind = $SR_HIT_XMAS_STAR Then
        $sText = L10n_Get("XmasStar")
    Else
        If $g_iStaffRoomHoverKind <> $SR_HIT_DECOR Then Return
        Local $iIndex = $g_iStaffRoomHoverDecorIndex
        If $iIndex < 0 Then Return
        $sText = L10n_Get($g_aStaffRoomDecorItems[$iIndex][$STAFF_ITEM_HOVER_KEY])
    EndIf
    If $sText = "" Then Return

    Render_EnsureStaffRoomDecorPopupCache($hGfx, $sText)
    If $g_hStaffRoomDecorPopupBmp = 0 Then Return

    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iX = $iMouseX - Int($g_iStaffRoomDecorPopupW / 2)
    Local $iY = $iMouseY + Render_HudScaled(15)

    ; Clamp dans la zone logique pour ne pas deborder sous les bords.
    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $g_iStaffRoomDecorPopupW
    If $iX > $iMaxX Then $iX = $iMaxX
    If $iX < 0 Then $iX = 0
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_iStaffRoomDecorPopupH
    If $iY > $iMaxY Then $iY = $iMaxY
    If $iY < 0 Then $iY = 0

    PopupAnim_BlitBitmapHud($hGfx, "staff_decor", $g_hStaffRoomDecorPopupBmp, $iX, $iY)
EndFunc

; (Re)construit le cache du popup (fond noir + texte #86A4B5) si le texte a change.
Func Render_EnsureStaffRoomDecorPopupCache($hMeasureGfx, $sText)
    If $g_hStaffRoomDecorPopupBmp <> 0 And $g_sStaffRoomDecorPopupCacheText = $sText Then Return

    Render_DisposeStaffRoomDecorPopupCache()

    Local $aMeasure = Render_MeasureSmallText($hMeasureGfx, $sText, $FONT_SMALL)
    If Not IsArray($aMeasure) Then Return
    Local $iW = Int($aMeasure[0])
    Local $iH = Int($aMeasure[1])
    If $iW < 1 Or $iH < 1 Then Return

    Local $hG = 0
    Local $hBmp = Render_CreateOffscreenBitmap($iW, $iH, $hG)
    If $hBmp = 0 Then Return
    ; Sous-ensemble de modes (pas d'InterpolationMode) : allocation seule mutualisee.
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    ; Fond noir opaque.
    Local $hBg = Render_CreateSolidBrush($COLOR_BLACK)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Texte blanc opaque.
    Render_DrawSmallTextOnGraphics($hG, $sText, 0, 0, $FONT_SMALL, $COLOR_DECOR_TIP_TEXT, $iW, $iH)

    _GDIPlus_GraphicsDispose($hG)
    $g_hStaffRoomDecorPopupBmp = $hBmp
    $g_sStaffRoomDecorPopupCacheText = $sText
    $g_iStaffRoomDecorPopupW = $iW
    $g_iStaffRoomDecorPopupH = $iH
EndFunc

Func Render_DisposeStaffRoomDecorPopupCache()
    If $g_hStaffRoomDecorPopupBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hStaffRoomDecorPopupBmp)
        $g_hStaffRoomDecorPopupBmp = 0
    EndIf
    $g_sStaffRoomDecorPopupCacheText = ""
    $g_iStaffRoomDecorPopupW = 0
    $g_iStaffRoomDecorPopupH = 0
EndFunc

; Click handler partage entre staff_room et home : meme bouton "Aller en
; cours" / "Aller au lit", meme hitbox, meme dispatcher Teacher_StartGoToClassAction
; (qui route vers staff GO_TO_CLASS ou home GO_TO_BED selon la scene active).
Func Scene_HandleRoomGoToClassButtonClick($iMouseX, $iMouseY)
    If Not (Scene_IsStaffRoom() Or Scene_IsHome()) Then
        Return False
    EndIf
    ; Bouton cache (menu de personnalisation ouvert) ou inerte (verrou
    ; d'actions) : cf. Render_IsRoomChronoHidden / setLockActions.
    If Render_IsRoomChronoHidden() Or ActionLock_IsOn() Then
        Return False
    EndIf

    Local $iButtonWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonX = Render_ScaledOffset(2)
    Local $iButtonY = Render_ScaledOffset(2)
    ; Bornes inclusives d'origine -> HitTest_PointInRect (et non _PointInRectWH).
    If Not HitTest_PointInRect($iMouseX, $iMouseY, $iButtonX, $iButtonY, $iButtonX + $iButtonWidth, $iButtonY + $iButtonHeight) Then
        Return False
    EndIf

    ; Arret maladie (game over) : le bouton "Se lever !" soigne entierement
    ; James puis enchaine directement sur le prochain cours.
    If Mission_IsCurrentSceneSickLeave() Then
        Return Teacher_StartSickLeaveGetUpAction()
    EndIf

    Return Teacher_StartGoToClassAction()
EndFunc

; Infobulle du bouton orange ou du chrono (issue #1321) : texte HTML note par
; Render_DrawRoomChrono a chaque image ("" = aucune), cartouche en cache.
Global $g_sRoomChronoTipText = ""
Global $g_hRoomChronoTipBmp = 0
Global $g_sRoomChronoTipCacheText = ""
Global $g_iRoomChronoTipW = 0
Global $g_iRoomChronoTipH = 0
Global Const $ROOM_CHRONO_TIP_MAX_W = 122    ; largeur max, comme les popups d'objet

; Chrono + bouton "Aller en cours" (staff_room) / "Aller au lit" (home),
; affiches quand le compteur de tours arrive a 0. Code mutualise entre les
; deux scenes : le flag $SCENE_STAFF_ROOM_GO_TO_CLASS_USED sert pour les
; deux (set par Teacher_StartGoToClassAction et Teacher_StartGoToBedAction).
;
; Affichage gate sur :
;  - Teacher_HasSpecialAnimation : tant qu'une cinematique special anim
;    (REST/CORRECT/SHARE/GO_TO_CLASS) est en cours, le chrono reste cache
;  - le sablier (tween de $g_fHudDisplayedTurnElapsed) doit avoir rattrape
;    le compteur reel : evite que le chrono apparaisse pendant que le
;    sablier est encore en train de drainer son animation visuelle
;
; Les infobulles du bouton et du chrono ne sont pas dessinees ici : la fonction
; note le texte a afficher ($g_sRoomChronoTipText) et Render_DrawMouseTips le
; pose au-dessus de toute l'interface, comme le man.tip de l'original (DP_TIP).
; Verrou d'actions : chrono et bouton a 10 % d'opacite et inertes
; (setLockActions : globalTimer.wrapper.alpha = 0.1, mouseEnabled = false).
Global Const $ROOM_CHRONO_LOCK_ALPHA = 0.1

; Menu de personnalisation ouvert : chrono et bouton caches, donc inertes
; (HomeCustomizer : globalTimer.wrapper.visible = !open).
Func Render_IsRoomChronoHidden()
    Return Scene_IsHome() And HomeDecoMenu_IsOpen()
EndFunc

Func Render_DrawRoomChrono()
    $g_sRoomChronoTipText = ""
    If Not (Scene_IsStaffRoom() Or Scene_IsHome()) Then
        Return
    EndIf
    If Render_IsRoomChronoHidden() Then
        Return
    EndIf
    ; Une bulle de dialogue a l'ecran ne masque plus le chrono ni le bouton
    ; orange (retour de jeu, issue #1179).
    If $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] Then
        Return
    EndIf
    ; Arret maladie (game over) : le bouton "Se lever !" est disponible
    ; immediatement, sans attendre l'epuisement des tours ni le sablier HUD
    ; (aucun tour n'est consomme dans cette pause forcee).
    Local $bSickLeave = Mission_IsCurrentSceneSickLeave()
    If Not $bSickLeave Then
        If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) > 0 Then
            Return
        EndIf
    EndIf
    If Teacher_HasSpecialAnimation() Then
        Return
    EndIf
    ; Sync avec le sablier HUD : on attend que le lerp visuel ait rejoint
    ; la cible. La marge de 0.05 correspond au seuil de snap dans
    ; Hud_UpdateDisplayedResources (settle a 0.02 + tolerance).
    If Not $bSickLeave Then
        If Abs($g_fHudDisplayedTurnElapsed - $g_tScene[$SCENE_TURN_ELAPSED]) > 0.05 Then
            Return
        EndIf
    EndIf
    If $g_aAssets[$ASSET_HUD_CHRONO] = 0 Or $g_aAssets[$ASSET_HUD_ORANGE_BUTTON] = 0 Then
        Return
    EndIf
    Local $iX = -2
    Local $iMainSize = 30
    Local $iSmallSize = 20
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_CHRONO))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_CHRONO))
    Local $iButtonWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonX = Render_ScaledOffset(2)
    Local $iButtonY = Render_ScaledOffset(2)
    Local $iY = $iButtonY + $iButtonHeight
    Local $sTime = Room_FormatRemainingTime()
    ; « Se lever ! » seulement apres une crise de nerfs : l'arret volontaire
    ; garde « Aller en cours » (sick && !sickInfos.auto de l'original, l. 661,
    ; issue #1321).
    Local $bHealButton = $bSickLeave And Not Mission_IsCurrentSceneVoluntarySickLeave()
    ; Hub post-mission (maison, mission validee) : le bouton relance la selection
    ; d'une nouvelle mission au lieu d'enchainer sur un cours.
    Local $sButtonText = L10n_Get("SkipChronoLabel")
    If $bHealButton Then
        $sButtonText = L10n_Get("HealChronoLabel")
    ElseIf Scene_IsHome() And Not Mission_HasActive() Then
        $sButtonText = L10n_Get("NewMissionChronoLabel")
    EndIf
    Local $iButtonTextSize = 2
    Local $aButtonTextMeasure = Render_MeasureSmallText($g_tEngine[$ENGINE_LOGICAL_GFX], $sButtonText, $iButtonTextSize)
    Local $iButtonTextWidth = 0
    Local $iButtonTextHeight = 0
    Local $fHudAlpha = 1.0
    Local $iHudOffsetY = 0
    If IsArray($aButtonTextMeasure) Then
        $iButtonTextWidth = $aButtonTextMeasure[0]
        $iButtonTextHeight = $aButtonTextMeasure[1]
    EndIf

    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_GO_TO_CLASS And $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET Then
        Local $fHudExitRatio = TimerDiff($g_hTeacherSpecialAnimTimer) / $TEACHER_GO_TO_CLASS_HUD_EXIT_MS
        If $fHudExitRatio < 0 Then
            $fHudExitRatio = 0
        ElseIf $fHudExitRatio > 1 Then
            $fHudExitRatio = 1
        EndIf
        $iHudOffsetY = -Int(Render_ScaledOffset($TEACHER_GO_TO_CLASS_HUD_EXIT_Y) * $fHudExitRatio)
        $fHudAlpha = 1 - $fHudExitRatio
    EndIf
    Local $bLocked = ActionLock_IsOn()
    If $bLocked Then $fHudAlpha *= $ROOM_CHRONO_LOCK_ALPHA

    $iButtonY += $iHudOffsetY
    $iY += $iHudOffsetY
    ; Souris dans le repere de la zone de jeu (issue #1127) : le bouton est en
    ; (2, 2), le coin haut gauche de la fenetre ne doit pas l'allumer.
    Local $iMouseX = 0, $iMouseY = 0
    Input_GetGameMousePoint($iMouseX, $iMouseY)
    Local $bButtonHovered = ($iMouseX >= $iButtonX And $iMouseX <= ($iButtonX + $iButtonWidth) And _
            $iMouseY >= $iButtonY And $iMouseY <= ($iButtonY + $iButtonHeight))
    Local $iAlphaByte = Int(255 * $fHudAlpha)
    If $iAlphaByte < 0 Then
        $iAlphaByte = 0
    ElseIf $iAlphaByte > 255 Then
        $iAlphaByte = 255
    EndIf

    If $bLocked Then $bButtonHovered = False
    If $bButtonHovered And $fHudAlpha > 0.01 Then
        Render_DrawScreenGlowBitmapToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], Render_GetHudOrangeButtonGlowAsset(), $iButtonX, $iButtonY, $iButtonWidth, $iButtonHeight)
    EndIf
    Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$ASSET_HUD_ORANGE_BUTTON], $iButtonX, $iButtonY, $iButtonWidth, $iButtonHeight, $fHudAlpha)
    If $iButtonTextWidth > 0 And $iButtonTextHeight > 0 Then
        Local $iButtonTextX = $iButtonX + Int(($iButtonWidth - $iButtonTextWidth) / 2)
        Local $iButtonTextY = $iButtonY + Int(($iButtonHeight - $iButtonTextHeight) / 2) - Render_ScaledOffset(1)
        Render_DrawSmallTextOnGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $sButtonText, $iButtonTextX, $iButtonTextY, $iButtonTextSize, BitOR(BitShift($iAlphaByte, -24), 0x00FFFFFF), $iButtonTextWidth, $iButtonTextHeight)
    EndIf
    Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aAssets[$ASSET_HUD_CHRONO], $iX, $iY, $iWidth, $iHeight, $fHudAlpha)
    Render_EnsureRoomChronoTextCache($sTime, $iWidth, $iHeight, $iMainSize, $iSmallSize)
    Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hRoomChronoTextBitmap, $iX, $iY, $iWidth, $iHeight, $fHudAlpha)
    ; Infobulles (Manager.hx l. 682-700) : HealChrono / SkipChrono au survol du
    ; bouton, ChronoTip (« Prochain cours : a partir de HH:MM ») au survol du
    ; chrono. Aucune pendant la sortie du HUD : le clic de l'original verrouille
    ; les actions et fait partir le chrono.
    If $fHudAlpha >= 1 Then
        If $bButtonHovered Then
            $g_sRoomChronoTipText = L10n_Get(($bHealButton ? "HealChrono" : "SkipChrono"))
        ElseIf Render_IsRoomChronoTimeHovered($iMouseX, $iMouseY, $iX, $iY, $iWidth) Then
            Local $sDeadline = StaffRoom_FormatDeadlineHourMinute()
            If $sDeadline <> "" Then
                $g_sRoomChronoTipText = L10n_Get("ChronoTip", __L10n_P("time", $sDeadline))
            EndIf
        EndIf
    EndIf
EndFunc

; Zone de survol du chrono : timerOver de l'original, rectangle (5, 70,
; bg.width - 25, 50) dans le wrapper ou le fond est pose en (4, 55). Soit
; (+1, +15, largeur - 25, 50) depuis le coin du fond, en pixels de chrono.png
; (lib.Chrono deja a l'echelle 2 de l'original, 81 x 66).
Global Const $ROOM_CHRONO_TIP_ZONE_X = 1
Global Const $ROOM_CHRONO_TIP_ZONE_Y = 15
Global Const $ROOM_CHRONO_TIP_ZONE_RIGHT_CUT = 25
Global Const $ROOM_CHRONO_TIP_ZONE_H = 50

Func Render_IsRoomChronoTimeHovered($iMouseX, $iMouseY, $iChronoX, $iChronoY, $iChronoW)
    Local $iLeft = $iChronoX + Render_ScaledOffset($ROOM_CHRONO_TIP_ZONE_X)
    Local $iTop = $iChronoY + Render_ScaledOffset($ROOM_CHRONO_TIP_ZONE_Y)
    Local $iRight = $iChronoX + $iChronoW - Render_ScaledOffset($ROOM_CHRONO_TIP_ZONE_RIGHT_CUT - $ROOM_CHRONO_TIP_ZONE_X)
    Local $iBottom = $iTop + Render_ScaledOffset($ROOM_CHRONO_TIP_ZONE_H)
    Return HitTest_PointInRectWH($iMouseX, $iMouseY, $iLeft, $iTop, $iRight - $iLeft, $iBottom - $iTop)
EndFunc

; Infobulle du bouton orange ou du chrono, notee par Render_DrawRoomChrono et
; posee par Render_DrawMouseTips (issue #1321) : meme cartouche et meme
; placement que les autres infobulles au curseur (MouseTip_BlitAtCursor). Le
; texte HTML de l'original est dessine ligne par ligne, chacune dans sa couleur
; (titre de ChronoTip en 0x439ECB). Cache keye par le texte. Renvoie True si
; une infobulle a ete posee.
Func RoomChronoTip_Draw($hGfx)
    ; Texte consomme : une image ou le chrono n'est pas dessine n'en herite pas.
    Local $sText = $g_sRoomChronoTipText
    $g_sRoomChronoTipText = ""
    If $hGfx = 0 Or $sText = "" Then
        Return False
    EndIf
    If Not (Scene_IsStaffRoom() Or Scene_IsHome()) Then
        Return False
    EndIf
    RoomChronoTip_EnsureCache($hGfx, $sText)
    If $g_hRoomChronoTipBmp = 0 Then
        Return False
    EndIf
    MouseTip_BlitAtCursor($hGfx, "room_chrono_tip", $g_hRoomChronoTipBmp, $g_iRoomChronoTipW, $g_iRoomChronoTipH)
    Return True
EndFunc

Func RoomChronoTip_EnsureCache($hMeasureGfx, $sHtml)
    If $g_hRoomChronoTipBmp <> 0 And $g_sRoomChronoTipCacheText = $sHtml Then Return

    RoomChronoTip_DisposeCache()

    Local $aLines = HtmlText_ToColoredLines($sHtml, $SKILLS_UI_POPUP_TEXT_COLOR)
    Local $iCount = UBound($aLines)
    If $iCount < 1 Then Return

    ; Largeur au contenu (+2 px anti-retour a la ligne), plafonnee pour que les
    ; longs textes s'enroulent.
    Local $iContentW = 0
    For $i = 0 To $iCount - 1
        Local $iLineW = SkillsUi_MeasureSmallTextWidth($hMeasureGfx, $aLines[$i][1], $FONT_SMALL)
        If $iLineW > $iContentW Then $iContentW = $iLineW
    Next
    $iContentW += 2
    Local $iMaxContentW = Render_HudScaled($ROOM_CHRONO_TIP_MAX_W) - ($SMALL_TEXT_PADDING_X * 2)
    If $iContentW > $iMaxContentW Then $iContentW = $iMaxContentW
    If $iContentW < 1 Then Return

    ; Lignes empilees avec le meme rapprochement que titre/corps des popups
    ; d'objet (AssistVisual_EnsureTipCache).
    Local $iGap = Render_HudScaled(2)
    Local $aLineH[$iCount]
    Local $iH = 0
    For $i = 0 To $iCount - 1
        $aLineH[$i] = SkillsUi_MeasureTokenizedSmallTextHeight($hMeasureGfx, $aLines[$i][1], $FONT_SMALL, $iContentW)
        $iH += $aLineH[$i]
        If $i > 0 Then $iH -= $iGap
    Next
    Local $iW = $iContentW + ($SMALL_TEXT_PADDING_X * 2)

    Local $hBmp = 0, $hG = 0
    If Not MouseTip_CreateBitmap($iW, $iH, $hBmp, $hG) Then Return

    Local $iY = 0
    For $i = 0 To $iCount - 1
        SkillsUi_DrawTokenizedSmallText($hG, $aLines[$i][1], 0, $iY, $FONT_SMALL, $aLines[$i][0], $iContentW)
        $iY += $aLineH[$i] - $iGap
    Next

    _GDIPlus_GraphicsDispose($hG)

    Render_RegisterDisposer("RoomChronoTip_DisposeCache")
    $g_hRoomChronoTipBmp = $hBmp
    $g_sRoomChronoTipCacheText = $sHtml
    $g_iRoomChronoTipW = $iW
    $g_iRoomChronoTipH = $iH
EndFunc

Func RoomChronoTip_DisposeCache()
    If $g_hRoomChronoTipBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hRoomChronoTipBmp)
        $g_hRoomChronoTipBmp = 0
    EndIf
    $g_sRoomChronoTipCacheText = ""
    $g_iRoomChronoTipW = 0
    $g_iRoomChronoTipH = 0
EndFunc

Func Render_DrawStaffRoomToGraphics($hGraphics)
    ; Pas de fond : le plasma de l.original passe dessous (OffClassAmbience,
    ; issue #1177).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EARTH, $STAFF_ROOM_RENDER_X + 0, $STAFF_ROOM_RENDER_Y - 6)
    ; L'horloge (et sa trotteuse) est animee : DecorAnim_DrawStaffRoomClock, a
    ; chaque image apres le statique (issue #1177).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y)
    Render_DrawStaffRoomDoorToGraphics($hGraphics)
    ; La corbeille tressaille quand le gobelet y tombe (StaffRoom_CbTrashPull).
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CORBEILLE, $STAFF_ROOM_RENDER_X + 151 + $g_iStaffRoomTrashDx, _
            $STAFF_ROOM_RENDER_Y + 23 + $g_iStaffRoomTrashDy)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL, $STAFF_ROOM_RENDER_X + 158, $STAFF_ROOM_RENDER_Y + 9)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $STAFF_ROOM_RENDER_X + 161, $STAFF_ROOM_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DISTRIBUTEUR, $STAFF_ROOM_RENDER_X + 212, $STAFF_ROOM_RENDER_Y + 37)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MACHINE_CAFE, $STAFF_ROOM_RENDER_X + 226, $STAFF_ROOM_RENDER_Y + 45)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $STAFF_ROOM_RENDER_X + 132, $STAFF_ROOM_RENDER_Y + 17)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 118, $STAFF_ROOM_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 108, $STAFF_ROOM_RENDER_Y + 22)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLEAU_LIEGE, $STAFF_ROOM_RENDER_X + 84, $STAFF_ROOM_RENDER_Y + 30)
    ; Pile de dossiers (0, 6) : remplacee par le sapin a Noel (issue #1200).
    ; Photo de la salle des profs (mode photo, issue #1413) : ni l'un ni l'autre,
    ; le canape prend leur place.
    If PhotoMode_IsStaffRoomPhoto() Then
        ; Rien.
    ElseIf Xmas_IsActive() Then
        Xmas_DrawStaffRoomTree($hGraphics)
    Else
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 70, $STAFF_ROOM_RENDER_Y + 43)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 22, $STAFF_ROOM_RENDER_Y + 76)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 6, $STAFF_ROOM_RENDER_Y + 74)
EndFunc

; Contenu pur du bloc reunion (chaise, table, BN, copies, chaises metal), SANS
; le glow pulse : builder du calque mobilier (issue #565), appele a la
; reconstruction de la scene statique. L'ordre de dessin est celui d'origine.
Func Render_DrawStaffRoomMeetingBlockToGraphics($hGraphics)
    ; Chaise de correction : decalee pour la photo de la salle des profs (mode
    ; photo, issue #1413).
    Local $iChairDx = 0, $iChairDy = 0
    PhotoMode_GetStaffChairShift($iChairDx, $iChairDy)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 93 + $iChairDx, $STAFF_ROOM_RENDER_Y + 65 + $iChairDy)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $STAFF_ROOM_RENDER_X + 139, $STAFF_ROOM_RENDER_Y + 56)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_REU, $STAFF_ROOM_RENDER_X + 76, $STAFF_ROOM_RENDER_Y + 65)
    ; Photo de la salle des profs (mode photo, issue #1413) : sans le paquet de
    ; BN ni les copies.
    If Not PhotoMode_IsStaffRoomPhoto() Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BN, $STAFF_ROOM_RENDER_X + 125, $STAFF_ROOM_RENDER_Y + 56)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 134, $STAFF_ROOM_RENDER_Y + 89)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 106, $STAFF_ROOM_RENDER_Y + 103)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL, $STAFF_ROOM_RENDER_X + 77, $STAFF_ROOM_RENDER_Y + 103)
EndFunc

; Glow pulse des copies a corriger + redessin de paper_1 par-dessus (le glow
; reste hors calque pour pulser chaque frame sans invalider le cache).
Func Render_DrawStaffRoomMeetingPaperGlowToGraphics($hGraphics)
    If Not Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1) Then
        Return
    EndIf
    If PhotoMode_IsStaffRoomPhoto() Then Return
    Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59, 80, _
            ($g_iStaffRoomHoverKind = $SR_HIT_COPIES))
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59)
EndFunc

; Tranche de la frame ou dessiner Eddy (issue #1311). Il est toujours dessine
; par-dessus le bloc reunion (ses pieds sont sur la table) :
;   FRONT        : devant James, apres la couche avant du bloc ;
;   BEFORE       : James devant lui et devant le bloc, juste avant James ;
;   SPLIT        : James devant lui mais derriere le bloc (cycle). Avant James :
;                  le bloc limite au rectangle d'Eddy, puis Eddy ; apres James :
;                  la couche avant du bloc hors de ce rectangle.
Global Enum $EDDY_SLOT_FRONT = 0, $EDDY_SLOT_BEFORE_TEACHER, $EDDY_SLOT_SPLIT

Func Render_DrawStaffRoomMeetingLayerToGraphics($hGraphics, $bFrontLayer)
    If $hGraphics = 0 Then
        Return
    EndIf

    Local $iStaffRoomGlowPulseMs = 80
    Local $bMeetingBlockInFront = Not Render_IsTeacherInFrontOfMeetingBlock()

    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_CORRECT Then
        ; Animation "corriger les copies" : entrelacement special chaise/bloc
        ; par phase, on garde le dessin direct d'origine (rare, hors calque).
        If Not $bFrontLayer Then
            Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 93, $STAFF_ROOM_RENDER_Y + 65)
            ; Phase de boucle : James par-dessus la table -> on dessine tout le
            ; bloc reunion en couche arriere. Sinon il reste en couche avant.
            If Not $g_bCorrectCopiesOverTable Then Return
        Else
            ; Couche avant : en phase de boucle la table est deja passee en
            ; arriere, on ne la redessine pas par-dessus James.
            If $g_bCorrectCopiesOverTable Then Return
        EndIf

        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $STAFF_ROOM_RENDER_X + 139, $STAFF_ROOM_RENDER_Y + 56)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_REU, $STAFF_ROOM_RENDER_X + 76, $STAFF_ROOM_RENDER_Y + 65)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BN, $STAFF_ROOM_RENDER_X + 125, $STAFF_ROOM_RENDER_Y + 56)
        If Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1) Then
            Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59, $iStaffRoomGlowPulseMs, _
                    ($g_iStaffRoomHoverKind = $SR_HIT_COPIES))
        EndIf
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 134, $STAFF_ROOM_RENDER_Y + 89)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL_FLIP, $STAFF_ROOM_RENDER_X + 106, $STAFF_ROOM_RENDER_Y + 103)
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_METAL, $STAFF_ROOM_RENDER_X + 77, $STAFF_ROOM_RENDER_Y + 103)
        Return
    EndIf

    If $bFrontLayer <> $bMeetingBlockInFront Then
        Return
    EndIf

    ; James devant Eddy mais derriere le bloc (issue #1311) : la partie du bloc
    ; sous Eddy est deja dessinee avant James, la couche avant l'evite.
    Local $bExcludeEddy = ($bFrontLayer And StaffRoom_IsEddyPresent() And Render_GetStaffRoomEddySlot() = $EDDY_SLOT_SPLIT)
    If $bExcludeEddy Then
        Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
        Render_GetStaffRoomEddyScreenRect($iX, $iY, $iW, $iH)
        ; Mode 4 : CombineModeExclude.
        _GDIPlus_GraphicsSetClipRect($hGraphics, $iX, $iY, $iW, $iH, 4)
    EndIf
    Render_DrawStaffRoomMeetingBlockLayer($hGraphics)
    If $bExcludeEddy Then _GDIPlus_GraphicsResetClip($hGraphics)
EndFunc

; Bloc reunion non anime : 1 blit du calque mobilier au lieu de ~8 draws par
; frame (issue #565). Fallback en dessin direct si le calque n'existe pas.
Func Render_DrawStaffRoomMeetingBlockLayer($hGraphics)
    If Not Render_DrawSceneFurnitureLayerToGraphics($hGraphics, $g_hSceneFurnitureLayerABitmap) Then
        Render_DrawStaffRoomMeetingBlockToGraphics($hGraphics)
    EndIf
    Render_DrawStaffRoomMeetingPaperGlowToGraphics($hGraphics)
EndFunc

Func Render_GetTeacherGroundSegment(ByRef $iLeftX, ByRef $iLeftY, ByRef $iRightX, ByRef $iRightY)
    $iLeftX = -5
    $iLeftY = 2
    $iRightX = 7
    $iRightY = 2
EndFunc

Func Render_EnsureMeetingBlockSortCache()
    If $g_bMeetingBlockSortCacheReady Then
        Return
    EndIf

    $g_iMeetingBlockSortCache[0] = $STAFF_ROOM_RENDER_X + 76 + 0
    $g_iMeetingBlockSortCache[1] = $STAFF_ROOM_RENDER_Y + 65 + 29
    $g_iMeetingBlockSortCache[2] = $STAFF_ROOM_RENDER_X + 76 + 72
    $g_iMeetingBlockSortCache[3] = $STAFF_ROOM_RENDER_Y + 65 + 22
    $g_bMeetingBlockSortCacheReady = True
EndFunc

Func Render_EnsureTeacherSortCache()
    Local $iWorldX = Int($g_tScene[$SCENE_PROF_X])
    Local $iWorldY = Int($g_tScene[$SCENE_PROF_Y])
    If $g_iTeacherSortCacheWorldX = $iWorldX And $g_iTeacherSortCacheWorldY = $iWorldY Then
        Return
    EndIf

    Local $iLeftX = 0
    Local $iLeftY = 0
    Local $iRightX = 0
    Local $iRightY = 0
    Render_GetTeacherGroundSegment($iLeftX, $iLeftY, $iRightX, $iRightY)
    $g_iTeacherSortCacheSegment[0] = $iWorldX + $iLeftX
    $g_iTeacherSortCacheSegment[1] = $iWorldY + $iLeftY
    $g_iTeacherSortCacheSegment[2] = $iWorldX + $iRightX
    $g_iTeacherSortCacheSegment[3] = $iWorldY + $iRightY
    Render_PosToIsoSortPos($g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheIso[0], $g_iTeacherSortCacheIso[1])
    Render_PosToIsoSortPos($g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], $g_iTeacherSortCacheIso[2], $g_iTeacherSortCacheIso[3])
    $g_iTeacherSortCacheWorldX = $iWorldX
    $g_iTeacherSortCacheWorldY = $iWorldY
EndFunc

Func Render_CompareGroundSegments($iLeft1X, $iLeft1Y, $iRight1X, $iRight1Y, $iLeft2X, $iLeft2Y, $iRight2X, $iRight2Y)
    Local $iIso11X = 0
    Local $iIso11Y = 0
    Local $iIso12X = 0
    Local $iIso12Y = 0
    Local $iIso21X = 0
    Local $iIso21Y = 0
    Local $iIso22X = 0
    Local $iIso22Y = 0
    Render_PosToIsoSortPos($iLeft1X, $iLeft1Y, $iIso11X, $iIso11Y)
    Render_PosToIsoSortPos($iRight1X, $iRight1Y, $iIso12X, $iIso12Y)
    Render_PosToIsoSortPos($iLeft2X, $iLeft2Y, $iIso21X, $iIso21Y)
    Render_PosToIsoSortPos($iRight2X, $iRight2Y, $iIso22X, $iIso22Y)

    If (($iIso11X >= $iIso22X And $iIso11Y >= $iIso22Y) Or ($iIso12X >= $iIso21X And $iIso12Y >= $iIso21Y)) Then
        Return 1
    EndIf
    If (($iIso11X < $iIso22X And $iIso11Y < $iIso22Y) Or ($iIso12X < $iIso21X And $iIso12Y < $iIso21Y)) Then
        Return -1
    EndIf
    If (($iIso11X > $iIso22X And $iIso11Y < $iIso22Y) Or ($iIso12X < $iIso21X And $iIso12Y > $iIso21Y)) Then
        Return 0
    EndIf

    Local $iMid1X = ($iIso11X + $iIso12X) / 2
    Local $iMid1Y = ($iIso11Y + $iIso12Y) / 2
    Local $iMid2X = ($iIso21X + $iIso22X) / 2
    Local $iMid2Y = ($iIso21Y + $iIso22Y) / 2
    Local $iDiffX = $iMid1X - $iMid2X
    Local $iDiffY = $iMid1Y - $iMid2Y

    If Abs($iDiffX) >= Abs($iDiffY) Then
        Return ($iDiffX >= 0) ? 1 : -1
    EndIf
    Return ($iDiffY >= 0) ? 1 : -1
EndFunc

Func Render_DrawIsoGroundSegmentDebug($hGraphics, $iLeftX, $iLeftY, $iRightX, $iRightY, $iColor)
    ; Left et Right sont 2 sommets opposes d'un parallelogramme iso 2:1 (cotes selon (2, +/-1)).
    ; Top et Bot se deduisent geometriquement sans supposer le segment horizontal.
    Local $iDeltaX = $iRightX - $iLeftX
    Local $iDeltaY = $iRightY - $iLeftY
    Local $iMidX = ($iLeftX + $iRightX) / 2
    Local $iMidY = ($iLeftY + $iRightY) / 2
    Local $iTopX = Int($iMidX - $iDeltaY)
    Local $iTopY = Int($iMidY - $iDeltaX / 4)
    Local $iBottomX = Int($iMidX + $iDeltaY)
    Local $iBottomY = Int($iMidY + $iDeltaX / 4)
    Local $hPen = _GDIPlus_PenCreate($iColor, 1)
    Local $hBrushPoint = Render_CreateSolidBrush($COLOR_WHITE)
    If $hPen <> 0 Then
        _GDIPlus_GraphicsDrawLine($hGraphics, Render_WorldToScreenX($iLeftX), Render_WorldToScreenY($iLeftY), Render_WorldToScreenX($iTopX), Render_WorldToScreenY($iTopY), $hPen)
        _GDIPlus_GraphicsDrawLine($hGraphics, Render_WorldToScreenX($iTopX), Render_WorldToScreenY($iTopY), Render_WorldToScreenX($iRightX), Render_WorldToScreenY($iRightY), $hPen)
        _GDIPlus_GraphicsDrawLine($hGraphics, Render_WorldToScreenX($iRightX), Render_WorldToScreenY($iRightY), Render_WorldToScreenX($iBottomX), Render_WorldToScreenY($iBottomY), $hPen)
        _GDIPlus_GraphicsDrawLine($hGraphics, Render_WorldToScreenX($iBottomX), Render_WorldToScreenY($iBottomY), Render_WorldToScreenX($iLeftX), Render_WorldToScreenY($iLeftY), $hPen)
        _GDIPlus_PenDispose($hPen)
    EndIf
    If $hBrushPoint <> 0 Then
        _GDIPlus_GraphicsFillEllipse($hGraphics, Render_WorldToScreenX($iLeftX) - 2, Render_WorldToScreenY($iLeftY) - 2, 4, 4, $hBrushPoint)
        _GDIPlus_GraphicsFillEllipse($hGraphics, Render_WorldToScreenX($iRightX) - 2, Render_WorldToScreenY($iRightY) - 2, 4, 4, $hBrushPoint)
        _GDIPlus_BrushDispose($hBrushPoint)
    EndIf
EndFunc

Func Render_DrawMeetingDepthDebug($hGraphics)
    If Not $g_bSceneZoneDebugEnabled Or Not Scene_IsStaffRoom() Then
        Return
    EndIf

    Render_EnsureMeetingBlockSortCache()
    Render_EnsureTeacherSortCache()
    Local $bTeacherInFront = Render_IsTeacherInFrontOfMeetingBlock()
    Local $iTeacherColor = $bTeacherInFront ? 0xFF22B14C : 0xFFFF0000
    Local $iMeetingColor = $bTeacherInFront ? 0xFFFF0000 : 0xFF22B14C
    Render_DrawIsoGroundSegmentDebug($hGraphics, $g_iMeetingBlockSortCache[0], $g_iMeetingBlockSortCache[1], $g_iMeetingBlockSortCache[2], $g_iMeetingBlockSortCache[3], $iMeetingColor)
    Render_DrawIsoGroundSegmentDebug($hGraphics, $g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], $iTeacherColor)
EndFunc

Func Render_IsTeacherInFrontOfMeetingBlock()
    Render_EnsureMeetingBlockSortCache()
    Render_EnsureTeacherSortCache()
    Return (Render_CompareGroundSegments($g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], _
            $g_iMeetingBlockSortCache[0], $g_iMeetingBlockSortCache[1], $g_iMeetingBlockSortCache[2], $g_iMeetingBlockSortCache[3]) >= 0)
EndFunc

; Contenu pur de la couche avant fixe (table d'appoint, copie, mur) : builder
; du calque mobilier B (issue #565), appele a la reconstruction du statique.
Func Render_DrawStaffRoomFrontTrioToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_2_FLIP, $STAFF_ROOM_RENDER_X + 187, $STAFF_ROOM_RENDER_Y + 74)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 189, $STAFF_ROOM_RENDER_Y + 64)
    ; Mur salle des profs masque autour de James (issue #595) : exclu du bake du
    ; calque mobilier B ($g_bRenderSkipActiveMaskedWall), dessine par frame en
    ; overlay masque. En fallback direct (calque absent) il se dessine ici.
    Render_DrawMaskedWallCompositeToGraphics($hGraphics, $ASSET_MUR_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y + 49, 0, 0, 0, 0)
EndFunc

Func Render_DrawStaffRoomFrontLayerToGraphics($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf

    Local $bSharingExperience = ($g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And _
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD And _
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_BACK_ORDI)
    Local $bReturningChair = False
    Local $iChairWorldX = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X
    Local $iChairWorldY = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y
    Render_GetStaffRoomShareExperienceChairWorldPosition($iChairWorldX, $iChairWorldY, $bReturningChair)
    If Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_STAFF_ROOM, $bSharingExperience, $bReturningChair, $iChairWorldY) Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iChairWorldX, $iChairWorldY)
    EndIf

    ; Trio non anime : 1 blit du calque mobilier B (issue #565), fallback direct.
    ; Le mur (ASSET_MUR_SALLE_PROF) est exclu du calque B : il se dessine par
    ; frame en overlay masque autour de James (issue #595). Le fallback direct
    ; le dessine deja (via Render_DrawStaffRoomFrontTrioToGraphics).
    If Render_DrawSceneFurnitureLayerToGraphics($hGraphics, $g_hSceneFurnitureLayerBBitmap) Then
        Render_DrawActiveRoomMaskedWallOverlay($hGraphics)
    Else
        Render_DrawStaffRoomFrontTrioToGraphics($hGraphics)
    EndIf
EndFunc

; --- Einstein en salle des profs (issue #687) ---------------------------------
; PNJ decoratif assis sur la chaise a cote du casier jaune. Au survol : glow jaune
; (le glow de selection generique : Render_GetSelectedWorldGlowAsset, construit
; une seule fois puis mis en cache, affiche/masque selon le survol). Au clic : il
; recite une replique aleatoire du groupe "m_einstein" dans une bulle au-dessus
; de sa tete, sa bouche s'anime avec les 3 frames einstein_mouth pendant la
; replique. Position editable via les offsets ci-dessous (repere sur le casier
; Render_DrawAssetWorldToGraphics ... $ASSET_LOCKER_YELLOW ... +31, +61).
Global Const $STAFF_ROOM_EINSTEIN_OFFSET_X = 27
Global Const $STAFF_ROOM_EINSTEIN_OFFSET_Y = 69
; Offsets de l'ombre generique d'Einstein (issue #690), relatifs au bas-centre de
; son sprite.
Global Const $STAFF_ROOM_EINSTEIN_OMBRE_OFFSET_X = 0
Global Const $STAFF_ROOM_EINSTEIN_OMBRE_OFFSET_Y = 0
; Offset de la bouche animee dans le sprite (16x25), relatif au coin haut-gauche.
Global Const $STAFF_ROOM_EINSTEIN_MOUTH_OFFSET_X = 8
Global Const $STAFF_ROOM_EINSTEIN_MOUTH_OFFSET_Y = 11
; Cadence des 3 frames de bouche pendant la replique.
Global Const $STAFF_ROOM_EINSTEIN_MOUTH_FRAME_MS = 130
Global Const $STAFF_ROOM_EINSTEIN_MOUTH_FRAME_COUNT = 3
; Clignement (frame unique de 6x2), meme mecanique que Peggy (#688). Offset
; relatif au coin haut-gauche du sprite (16x25). Seulement quand il est reveille.
Global Const $STAFF_ROOM_EINSTEIN_BLINK_FRAME_W = 6
Global Const $STAFF_ROOM_EINSTEIN_BLINK_FRAME_H = 2
Global Const $STAFF_ROOM_EINSTEIN_BLINK_OFFSET_X = 8
Global Const $STAFF_ROOM_EINSTEIN_BLINK_OFFSET_Y = 9
Global Const $STAFF_ROOM_EINSTEIN_BLINK_DURATION_MS = 250
Global Const $STAFF_ROOM_EINSTEIN_BLINK_MIN_INTERVAL_MS = 3000
Global Const $STAFF_ROOM_EINSTEIN_BLINK_MAX_INTERVAL_MS = 5000

; Bulle de sommeil (3 frames de 12x8, feuille pre-miroir $ASSET_EINSTEIN_BUBBLE_FLIP
; car Einstein regarde a droite). Ancre relative au coin haut-gauche du sprite :
; bouche a droite du visage, la bulle grossit vers l'exterieur.
Global Const $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_W = 12
Global Const $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_H = 8
Global Const $STAFF_ROOM_EINSTEIN_BUBBLE_OFFSET_X = 8
Global Const $STAFF_ROOM_EINSTEIN_BUBBLE_OFFSET_Y = 7
; Onomatopee de ronflement au re-clic sur Einstein endormi : 6 textes flottants
; ("SleepingNoiseShort") espaces de 150 ms, comme "KeyboardTypeSound".
Global Const $STAFF_ROOM_EINSTEIN_SLEEP_NOISE_COUNT = 6
Global Const $STAFF_ROOM_EINSTEIN_SLEEP_NOISE_INTERVAL_MS = 150

Global $g_sStaffRoomEinsteinSayText = ""
Global $g_hStaffRoomEinsteinSayTimer = 0
Global $g_iStaffRoomEinsteinSayMs = 0

; Einstein s'endort une fois que James lui a parle, et le reste toute la scene
; (jusqu'au depart). $g_hStaffRoomEinsteinBubbleFrameTimer pilote l'animation de
; la bulle de sommeil.
Global $g_bStaffRoomEinsteinAsleep = False
Global $g_hStaffRoomEinsteinBubbleFrameTimer = 0

; Clignement (meme mecanique que Peggy) : phase courante chronometree.
Global $g_hStaffRoomEinsteinBlinkTimer = 0
Global $g_bStaffRoomEinsteinBlinking = False
Global $g_iStaffRoomEinsteinBlinkNextMs = 0

; Replique active ? Expire paresseusement la bulle a l'echeance de sa duree.
Func StaffRoom_IsEinsteinSaying()
    If $g_sStaffRoomEinsteinSayText = "" Or $g_hStaffRoomEinsteinSayTimer = 0 Then
        Return False
    EndIf
    If TimerDiff($g_hStaffRoomEinsteinSayTimer) >= $g_iStaffRoomEinsteinSayMs Then
        $g_sStaffRoomEinsteinSayText = ""
        $g_hStaffRoomEinsteinSayTimer = 0
        Return False
    EndIf
    Return True
EndFunc

; Asset de la frame de bouche courante, cyclee par le temps (independant du reste).
Func StaffRoom_GetEinsteinMouthAsset()
    Return StaffRoom_GetEinsteinMouthAssetAt(TimerDiff($g_hStaffRoomEinsteinSayTimer))
EndFunc

; Asset de bouche $fElapsedMs apres le debut de la replique.
Func StaffRoom_GetEinsteinMouthAssetAt($fElapsedMs)
    Local $iIdx = Mod(Int($fElapsedMs / $STAFF_ROOM_EINSTEIN_MOUTH_FRAME_MS), $STAFF_ROOM_EINSTEIN_MOUTH_FRAME_COUNT)
    Return $ASSET_EINSTEIN_MOUTH_1 + $iIdx
EndFunc

; Endort Einstein (appele une fois James arrive et sa replique lancee). Il reste
; endormi jusqu'a la fin de la scene. Demarre l'animation de la bulle de sommeil.
Func StaffRoom_PutEinsteinToSleep()
    $g_bStaffRoomEinsteinAsleep = True
    $g_hStaffRoomEinsteinBubbleFrameTimer = TimerInit()
EndFunc

; Reset a l'entree en salle des profs : Einstein reveille, aucune replique en cours.
Func StaffRoom_ResetEinsteinState()
    $g_bStaffRoomEinsteinAsleep = False
    $g_hStaffRoomEinsteinBubbleFrameTimer = 0
    $g_sStaffRoomEinsteinSayText = ""
    $g_hStaffRoomEinsteinSayTimer = 0
    $g_iStaffRoomEinsteinSayMs = 0
    $g_hStaffRoomEinsteinBlinkTimer = 0
    $g_bStaffRoomEinsteinBlinking = False
    $g_iStaffRoomEinsteinBlinkNextMs = 0
EndFunc

; Fait avancer le cycle de clignement d'Einstein (meme mecanique que Peggy) :
; attente aleatoire (3-5 s) puis clin de 250 ms, en boucle.
Func StaffRoom_UpdateEinsteinBlink()
    If $g_hStaffRoomEinsteinBlinkTimer = 0 Then
        $g_hStaffRoomEinsteinBlinkTimer = TimerInit()
        $g_iStaffRoomEinsteinBlinkNextMs = Random($STAFF_ROOM_EINSTEIN_BLINK_MIN_INTERVAL_MS, $STAFF_ROOM_EINSTEIN_BLINK_MAX_INTERVAL_MS, 1)
        $g_bStaffRoomEinsteinBlinking = False
        Return
    EndIf

    If $g_bStaffRoomEinsteinBlinking Then
        If TimerDiff($g_hStaffRoomEinsteinBlinkTimer) >= $STAFF_ROOM_EINSTEIN_BLINK_DURATION_MS Then
            $g_bStaffRoomEinsteinBlinking = False
            $g_hStaffRoomEinsteinBlinkTimer = TimerInit()
            $g_iStaffRoomEinsteinBlinkNextMs = Random($STAFF_ROOM_EINSTEIN_BLINK_MIN_INTERVAL_MS, $STAFF_ROOM_EINSTEIN_BLINK_MAX_INTERVAL_MS, 1)
        EndIf
    Else
        If TimerDiff($g_hStaffRoomEinsteinBlinkTimer) >= $g_iStaffRoomEinsteinBlinkNextMs Then
            $g_bStaffRoomEinsteinBlinking = True
            $g_hStaffRoomEinsteinBlinkTimer = TimerInit()
        EndIf
    EndIf
EndFunc

Func StaffRoom_IsEinsteinAsleep()
    Return $g_bStaffRoomEinsteinAsleep
EndFunc

; La bulle de sommeil est-elle visible ? Seulement endormi, et cachee pendant la
; replique (il est encore en train de parler = reveille).
Func StaffRoom_IsEinsteinBubbleVisible()
    Return ($g_bStaffRoomEinsteinAsleep And Not StaffRoom_IsEinsteinSaying())
EndFunc

; Re-clic sur Einstein endormi : sem 6 onomatopees de ronflement au-dessus de sa
; tete, espacees de 150 ms (meme mecanique de texte flottant que KeyboardTypeSound).
Func StaffRoom_SpawnEinsteinSleepNoise()
    Local $sText = L10n_Get("SleepingNoiseShort")
    If $sText = "" Then
        Return
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EINSTEIN_OFFSET_X + Int(Render_GetAssetWidth($ASSET_EINSTEIN) / 2)
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EINSTEIN_OFFSET_Y
    Local $iBaseX = Render_WorldToScreenX($iWorldX)
    Local $iBaseY = Render_WorldToScreenY($iWorldY) - Render_ScaledOffset(4)

    For $i = 0 To $STAFF_ROOM_EINSTEIN_SLEEP_NOISE_COUNT - 1
        Local $iX = $iBaseX + Render_ScaledOffset(Random(-3, 3, 1))
        Local $iY = $iBaseY + Render_ScaledOffset(Random(-3, 3, 1))
        Local $fDelay = ($i * $STAFF_ROOM_EINSTEIN_SLEEP_NOISE_INTERVAL_MS) / 1000
        Teacher_SpawnTapText($iX, $iY, $sText, 0xFFFFFF, $fDelay)
    Next
EndFunc

; Image de la bulle de sommeil $fElapsedMs apres l'endormissement. Timeline (index
; de frame 0-based ; duree de maintien en ms) : 1|150, 2|150, 3|1500, 2|150,
; 1|500, puis boucle.
Func StaffRoom_GetEinsteinBubbleFrameAt($fElapsedMs)
    Local $aSeq[5][2] = [[0, 150], [1, 150], [2, 1500], [1, 150], [0, 500]]
    Local $iTotalMs = 0
    For $i = 0 To UBound($aSeq) - 1
        $iTotalMs += $aSeq[$i][1]
    Next
    Local $iElapsed = Mod(Int($fElapsedMs), $iTotalMs)
    Local $iAcc = 0
    For $i = 0 To UBound($aSeq) - 1
        $iAcc += $aSeq[$i][1]
        If $iElapsed < $iAcc Then Return $aSeq[$i][0]
    Next
    Return 0
EndFunc

; Image $iFrame de la bulle de sommeil (feuille pre-miroir), ancree a la bouche
; d'Einstein pose en ($iWorldX, $iWorldY), a l'echelle monde. No-op si asset absent.
Func Render_DrawStaffRoomEinsteinBubbleFrame($hGraphics, $iWorldX, $iWorldY, $iFrame)
    If $g_aAssets[$ASSET_EINSTEIN_BUBBLE_FLIP] = 0 Then
        Return
    EndIf
    Local $iScreenX = Render_WorldToScreenX($iWorldX + $STAFF_ROOM_EINSTEIN_BUBBLE_OFFSET_X)
    Local $iScreenY = Render_WorldToScreenY($iWorldY + $STAFF_ROOM_EINSTEIN_BUBBLE_OFFSET_Y)
    Local $iDstW = $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_W * $WORLD_RENDER_SCALE
    Local $iDstH = $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_H * $WORLD_RENDER_SCALE
    Local $iSrcX = $iFrame * $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_W

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_EINSTEIN_BUBBLE_FLIP], _
            $iSrcX, 0, $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_W, $STAFF_ROOM_EINSTEIN_BUBBLE_FRAME_H, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc

; Dessin d'Einstein : glow de survol (glow de selection generique, cache), sprite de
; base, puis bouche animee par-dessus le visage pendant la replique. Le decor
; statique etant en cache, le glow se dessine par frame dans le calque dynamique.
Func Render_DrawStaffRoomEinstein($hGraphics)
    If $hGraphics = 0 Or $g_aAssets[$ASSET_EINSTEIN] = 0 Then
        Return
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EINSTEIN_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EINSTEIN_OFFSET_Y

    ; Yeux fermes : en continu quand il dort (une fois sa bulle de replique
    ; disparue, cf. StaffRoom_IsEinsteinBubbleVisible), sinon clignement periodique
    ; quand il est reveille / en train de parler. Meme mecanique que Peggy (#688).
    Local $bEinsteinEyesClosed = StaffRoom_IsEinsteinBubbleVisible()
    If Not $bEinsteinEyesClosed Then
        StaffRoom_UpdateEinsteinBlink()
        $bEinsteinEyesClosed = $g_bStaffRoomEinsteinBlinking
    EndIf
    Local $iMouthAsset = -1
    Local $iBubbleFrame = -1
    If StaffRoom_IsEinsteinSaying() Then
        $iMouthAsset = StaffRoom_GetEinsteinMouthAsset()
    ElseIf StaffRoom_IsEinsteinBubbleVisible() Then
        $iBubbleFrame = 0
        If $g_hStaffRoomEinsteinBubbleFrameTimer <> 0 Then
            $iBubbleFrame = StaffRoom_GetEinsteinBubbleFrameAt(TimerDiff($g_hStaffRoomEinsteinBubbleFrameTimer))
        EndIf
    EndIf
    Render_DrawStaffRoomEinsteinAt($hGraphics, $iWorldX, $iWorldY, ($g_iStaffRoomHoverKind = $SR_HIT_EINSTEIN), _
            $bEinsteinEyesClosed, $iMouthAsset, $iBubbleFrame)
EndFunc

; Einstein pose en ($iWorldX, $iWorldY) (coin haut-gauche du sprite) : ombre, glow
; de survol, sprite, yeux fermes, bouche ($iMouthAsset, -1 : aucune) ou bulle de
; sommeil ($iBubbleFrame, -1 : aucune). Partage par la salle des profs et le
; bestiaire du forum (issue #1266).
Func Render_DrawStaffRoomEinsteinAt($hGraphics, $iWorldX, $iWorldY, $bGlow, $bEyesClosed, $iMouthAsset, $iBubbleFrame)
    ; Ombre au sol (issue #690), sous le sprite d'Einstein.
    Render_DrawCharacterShadow($hGraphics, _
            Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($ASSET_EINSTEIN) / 2) + $STAFF_ROOM_EINSTEIN_OMBRE_OFFSET_X), _
            Render_WorldToScreenY($iWorldY + Render_GetAssetHeight($ASSET_EINSTEIN) + $STAFF_ROOM_EINSTEIN_OMBRE_OFFSET_Y))

    If $bGlow Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($ASSET_EINSTEIN), $ASSET_EINSTEIN, $iWorldX, $iWorldY, 1.0)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EINSTEIN, $iWorldX, $iWorldY)

    If $bEyesClosed And $g_aAssets[$ASSET_EINSTEIN_BLINK] <> 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EINSTEIN_BLINK, $iWorldX + $STAFF_ROOM_EINSTEIN_BLINK_OFFSET_X, $iWorldY + $STAFF_ROOM_EINSTEIN_BLINK_OFFSET_Y)
    EndIf

    If $iMouthAsset >= 0 Then
        If $iMouthAsset < UBound($g_aAssets) And $g_aAssets[$iMouthAsset] <> 0 Then
            Render_DrawAssetWorldToGraphics($hGraphics, $iMouthAsset, $iWorldX + $STAFF_ROOM_EINSTEIN_MOUTH_OFFSET_X, $iWorldY + $STAFF_ROOM_EINSTEIN_MOUTH_OFFSET_Y)
        EndIf
    ElseIf $iBubbleFrame >= 0 Then
        Render_DrawStaffRoomEinsteinBubbleFrame($hGraphics, $iWorldX, $iWorldY, $iBubbleFrame)
    EndIf
EndFunc

; Bulle de replique d'Einstein, ancree au-dessus de sa tete (meme cartouche que
; les bulles SAY de James / des assistants). Overlay hors calque, dessine apres
; James dans le pipeline de la salle des profs.
Func StaffRoom_SubmitEinsteinSayBubble()
    If Not Scene_IsStaffRoom() Or Not StaffRoom_IsEinsteinSaying() Then Return
    ; ambiant(str, false) : a droite d'Einstein, headY = 10. Point du sprite :
    ; 24 unites au-dessus de ses pieds, le milieu du bas de son image.
    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EINSTEIN_OFFSET_X + Int(Render_GetAssetWidth($ASSET_EINSTEIN) / 2)
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EINSTEIN_OFFSET_Y + Render_GetAssetHeight($ASSET_EINSTEIN) - $BUBBLE_SPRITE_ABOVE_FEET
    SpeechBubble_Submit("einstein", $g_hStaffRoomEinsteinSayTimer, $BUBBLE_KIND_AMBIANT, $g_sStaffRoomEinsteinSayText, _
            $BUBBLE_SPEECH_DEFAULT_RGB, -1, False, False, _
            Render_WorldToScreenX($iWorldX), Render_WorldToScreenY($iWorldY), $BUBBLE_HEAD_Y_STAFF)
EndFunc

; Popup "nom" au survol d'Einstein (cle L10n "AskEinstein"). Reprend a l'identique
; le cartouche noir des objets de decor : on reutilise leur cache texte-keye (un
; seul cartouche a la fois, et le popup decor est justement supprime au survol
; d'Einstein). Pas de popup pendant une cutscene ou pendant qu'il parle.
Func Render_DrawStaffRoomEinsteinHoverPopup($hGfx)
    If $hGfx = 0 Or Not Scene_IsStaffRoom() Then Return
    If TeacherCutscene_IsActive() Or StaffRoom_IsEinsteinSaying() Then Return
    If $g_iStaffRoomHoverKind <> $SR_HIT_EINSTEIN Then Return

    Local $sText = L10n_Get("AskEinstein")
    If $sText = "" Then Return

    Render_EnsureStaffRoomDecorPopupCache($hGfx, $sText)
    If $g_hStaffRoomDecorPopupBmp = 0 Then Return

    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iX = $iMouseX - Int($g_iStaffRoomDecorPopupW / 2)
    Local $iY = $iMouseY + Render_HudScaled(15)

    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $g_iStaffRoomDecorPopupW
    If $iX > $iMaxX Then $iX = $iMaxX
    If $iX < 0 Then $iX = 0
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_iStaffRoomDecorPopupH
    If $iY > $iMaxY Then $iY = $iMaxY
    If $iY < 0 Then $iY = 0

    PopupAnim_BlitBitmapHud($hGfx, "staff_decor", $g_hStaffRoomDecorPopupBmp, $iX, $iY)
EndFunc

; --- Peggy en salle des profs (issue #688) ------------------------------------
; PNJ decoratif ancre en bas a droite de la chaise metal (repere sur
; Render_DrawAssetWorldToGraphics ... $ASSET_CHAISE_METAL ... +77, +103). On
; n'affiche que le 1er sprite (26x37) de peggy.png (extrait au chargement).
; Au survol : glow de selection generique (Render_GetSelectedWorldGlowAsset,
; construit une seule fois puis mis en cache, affiche/masque selon le survol) +
; popup "nom" (cle L10n "AskPeggy"). Au clic : James se rend au node PEGGY et
; Peggy recite une replique. Les 3 premiers clics tirent une replique du groupe
; "m_peggy", puis chaque clic suivant dit "m_peggyend". Le compteur repart a zero
; a chaque entree en salle des profs. Sa bouche s'anime (peggy_bouche.png, 4
; frames de 3x2) pendant la replique et elle cligne des yeux (peggy-cligne.png,
; 6x2) 250 ms de temps en temps (intervalle aleatoire 3-5 s), en continu.
; Positions/offsets editables ci-dessous pour l'ajustement visuel.
Global Const $STAFF_ROOM_PEGGY_FRAME_W = 26
Global Const $STAFF_ROOM_PEGGY_FRAME_H = 37
Global Const $STAFF_ROOM_PEGGY_OFFSET_X = 89
Global Const $STAFF_ROOM_PEGGY_OFFSET_Y = 81
; Offsets de l'ombre generique de Peggy (issue #690), relatifs au bas-centre de
; son sprite.
Global Const $STAFF_ROOM_PEGGY_OMBRE_OFFSET_X = 0
Global Const $STAFF_ROOM_PEGGY_OMBRE_OFFSET_Y = 0
; Bouche animee (feuille de 4 frames de 3x2), offset relatif au coin haut-gauche.
Global Const $STAFF_ROOM_PEGGY_MOUTH_FRAME_W = 3
Global Const $STAFF_ROOM_PEGGY_MOUTH_FRAME_H = 2
Global Const $STAFF_ROOM_PEGGY_MOUTH_FRAME_COUNT = 4
Global Const $STAFF_ROOM_PEGGY_MOUTH_FRAME_MS = 120
Global Const $STAFF_ROOM_PEGGY_MOUTH_OFFSET_X = 13
Global Const $STAFF_ROOM_PEGGY_MOUTH_OFFSET_Y = 23
; Clignement (frame unique de 6x2), offset relatif au coin haut-gauche.
Global Const $STAFF_ROOM_PEGGY_BLINK_FRAME_W = 6
Global Const $STAFF_ROOM_PEGGY_BLINK_FRAME_H = 2
Global Const $STAFF_ROOM_PEGGY_BLINK_OFFSET_X = 9
Global Const $STAFF_ROOM_PEGGY_BLINK_OFFSET_Y = 20
Global Const $STAFF_ROOM_PEGGY_BLINK_DURATION_MS = 250
Global Const $STAFF_ROOM_PEGGY_BLINK_MIN_INTERVAL_MS = 3000
Global Const $STAFF_ROOM_PEGGY_BLINK_MAX_INTERVAL_MS = 5000
; Nombre de repliques "m_peggy" avant de passer a "m_peggyend" (clics 1-3).
Global Const $STAFF_ROOM_PEGGY_INTRO_LINES = 3
; Distance (px monde) en deca de laquelle on considere que James est venu parler
; a Peggy : elle se remet alors a l'endroit pour lui faire face (issue #688).
Global Const $STAFF_ROOM_PEGGY_TALK_DISTANCE = 28

Global $g_sStaffRoomPeggySayText = ""
Global $g_hStaffRoomPeggySayTimer = 0
Global $g_iStaffRoomPeggySayMs = 0
; Nombre de fois que Peggy a parle depuis l'entree en salle des profs.
Global $g_iStaffRoomPeggySayCount = 0
; Repliques "m_peggy" deja dites depuis l'entree (usedReplicas d'iso/Peggy.hx) :
; les premieres ne se repetent pas (issue #1344).
Global $g_aStaffRoomPeggyUsedLines[0]
; Clignement : phase courante (attente ou clin en cours) chronometree.
Global $g_hStaffRoomPeggyBlinkTimer = 0
Global $g_bStaffRoomPeggyBlinking = False
Global $g_iStaffRoomPeggyBlinkNextMs = 0
; Coin haut-gauche du sprite pour la place du passage (issue #1286), memoise par
; indice de place. $STAFF_ROOM_PEGGY_OFFSET_X/Y valent pour la place (5, 9).
Global $g_iStaffRoomPeggyOffsetPos = -1
Global $g_iStaffRoomPeggyOffsetX = $STAFF_ROOM_PEGGY_OFFSET_X
Global $g_iStaffRoomPeggyOffsetY = $STAFF_ROOM_PEGGY_OFFSET_Y
; Tranches de dessin de Peggy dans la frame (Render_GetStaffRoomPeggySlot).
Global Enum $PEGGY_SLOT_BEHIND_ALL = 0, $PEGGY_SLOT_BEFORE_TEACHER, $PEGGY_SLOT_AFTER_TEACHER, $PEGGY_SLOT_FRONT

; Replique active ? Expire paresseusement la bulle a l'echeance de sa duree.
Func StaffRoom_IsPeggySaying()
    If $g_sStaffRoomPeggySayText = "" Or $g_hStaffRoomPeggySayTimer = 0 Then
        Return False
    EndIf
    If TimerDiff($g_hStaffRoomPeggySayTimer) >= $g_iStaffRoomPeggySayMs Then
        $g_sStaffRoomPeggySayText = ""
        $g_hStaffRoomPeggySayTimer = 0
        Return False
    EndIf
    Return True
EndFunc

; Reset a l'entree en salle des profs : compteur de repliques a zero, aucune
; replique en cours, cycle de clignement relance.
Func StaffRoom_ResetPeggyState()
    $g_sStaffRoomPeggySayText = ""
    $g_hStaffRoomPeggySayTimer = 0
    $g_iStaffRoomPeggySayMs = 0
    $g_iStaffRoomPeggySayCount = 0
    ReDim $g_aStaffRoomPeggyUsedLines[0]
    $g_hStaffRoomPeggyBlinkTimer = 0
    $g_bStaffRoomPeggyBlinking = False
    $g_iStaffRoomPeggyBlinkNextMs = 0
EndFunc

; Fait avancer le cycle de clignement (appele chaque frame en salle des profs).
; Alternance : attente aleatoire (3-5 s) puis clin de 250 ms, en boucle.
Func StaffRoom_UpdatePeggyBlink()
    If $g_hStaffRoomPeggyBlinkTimer = 0 Then
        $g_hStaffRoomPeggyBlinkTimer = TimerInit()
        $g_iStaffRoomPeggyBlinkNextMs = Random($STAFF_ROOM_PEGGY_BLINK_MIN_INTERVAL_MS, $STAFF_ROOM_PEGGY_BLINK_MAX_INTERVAL_MS, 1)
        $g_bStaffRoomPeggyBlinking = False
        Return
    EndIf

    If $g_bStaffRoomPeggyBlinking Then
        If TimerDiff($g_hStaffRoomPeggyBlinkTimer) >= $STAFF_ROOM_PEGGY_BLINK_DURATION_MS Then
            $g_bStaffRoomPeggyBlinking = False
            $g_hStaffRoomPeggyBlinkTimer = TimerInit()
            $g_iStaffRoomPeggyBlinkNextMs = Random($STAFF_ROOM_PEGGY_BLINK_MIN_INTERVAL_MS, $STAFF_ROOM_PEGGY_BLINK_MAX_INTERVAL_MS, 1)
        EndIf
    Else
        If TimerDiff($g_hStaffRoomPeggyBlinkTimer) >= $g_iStaffRoomPeggyBlinkNextMs Then
            $g_bStaffRoomPeggyBlinking = True
            $g_hStaffRoomPeggyBlinkTimer = TimerInit()
        EndIf
    EndIf
EndFunc

; Peggy est toujours devant le bloc reunion (ses pieds sont plus bas / plus pres
; que la table), mais le bloc bascule en couche avant quand James est derriere
; lui : on trie donc Peggy comme un acteur, contre le segment au sol de James
; Coin haut-gauche du sprite de Peggy, relatif au coin de rendu de la salle. Le
; calage d'origine est celui de la place (5, 9) ; les quatre autres places de
; l'original (issue #1286) s'en deduisent par l'ecart de cases.
Func StaffRoom_GetPeggyOffset(ByRef $iOffsetX, ByRef $iOffsetY)
    Local $iPos = StaffRoom_GetPeggyPos()
    If $iPos <> $g_iStaffRoomPeggyOffsetPos Then
        Local $iCx = 0, $iCy = 0, $bFlip = False
        LightRules_PeggyPos($iPos, $iCx, $iCy, $bFlip)
        Local $fRefX = 0, $fRefY = 0, $fX = 0, $fY = 0
        NavGrid_CaseToFeet($NAV_STAFF_PEGGY_X, $NAV_STAFF_PEGGY_Y, 0, 0, $fRefX, $fRefY)
        NavGrid_CaseToFeet($iCx, $iCy, 0, 0, $fX, $fY)
        $g_iStaffRoomPeggyOffsetX = $STAFF_ROOM_PEGGY_OFFSET_X + Round($fX - $fRefX)
        $g_iStaffRoomPeggyOffsetY = $STAFF_ROOM_PEGGY_OFFSET_Y + Round($fY - $fRefY)
        $g_iStaffRoomPeggyOffsetPos = $iPos
    EndIf
    $iOffsetX = $g_iStaffRoomPeggyOffsetX
    $iOffsetY = $g_iStaffRoomPeggyOffsetY
EndFunc

; Coin haut-gauche du sprite de Peggy, en monde.
Func StaffRoom_GetPeggyWorld(ByRef $iWorldX, ByRef $iWorldY)
    Local $iOffsetX = 0, $iOffsetY = 0
    StaffRoom_GetPeggyOffset($iOffsetX, $iOffsetY)
    $iWorldX = $STAFF_ROOM_RENDER_X + $iOffsetX
    $iWorldY = $STAFF_ROOM_RENDER_Y + $iOffsetY
EndFunc

; Pieds de Peggy, en monde : milieu du bas de son sprite.
Func StaffRoom_GetPeggyFeet(ByRef $iFeetX, ByRef $iFeetY)
    StaffRoom_GetPeggyWorld($iFeetX, $iFeetY)
    $iFeetX += Int($STAFF_ROOM_PEGGY_FRAME_W / 2)
    $iFeetY += $STAFF_ROOM_PEGGY_FRAME_H
EndFunc

; Sprite de Peggy a cette frame : retournee ou a l'endroit, selon sa place et
; selon qu'elle parle a James (LightRules_PeggyMirrored).
Func StaffRoom_GetPeggyAsset()
    Local $iCx = 0, $iCy = 0, $bFlip = False
    StaffRoom_GetPeggyCell($iCx, $iCy, $bFlip)
    If $g_aAssets[$ASSET_PEGGY_FLIP] <> 0 And LightRules_PeggyMirrored($bFlip, StaffRoom_IsTeacherTalkingToPeggy()) Then
        Return $ASSET_PEGGY_FLIP
    EndIf
    Return $ASSET_PEGGY
EndFunc

; (issue #688). True => James devant Peggy (Peggy dessinee AVANT James, en couche
; arriere) ; False => Peggy devant James (dessinee APRES la couche avant du bloc).
Func Render_IsTeacherInFrontOfPeggy()
    Render_EnsureTeacherSortCache()
    Local $iFeetX = 0, $iFeetY = 0
    StaffRoom_GetPeggyFeet($iFeetX, $iFeetY)
    Return (Render_CompareGroundSegments( _
            $g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], _
            $iFeetX - 5, $iFeetY, $iFeetX + 7, $iFeetY) >= 0)
EndFunc

; Peggy devant le bloc reunion (table et chaises) ? Meme tri que James contre le
; bloc. Vrai a sa place d'origine (5, 9) ; faux aux places (2, 7) et (1, 2), a
; gauche et au fond de la table.
Func Render_IsPeggyInFrontOfMeetingBlock()
    Render_EnsureMeetingBlockSortCache()
    Local $iFeetX = 0, $iFeetY = 0
    StaffRoom_GetPeggyFeet($iFeetX, $iFeetY)
    Return (Render_CompareGroundSegments($iFeetX - 5, $iFeetY, $iFeetX + 7, $iFeetY, _
            $g_iMeetingBlockSortCache[0], $g_iMeetingBlockSortCache[1], $g_iMeetingBlockSortCache[2], $g_iMeetingBlockSortCache[3]) >= 0)
EndFunc

; Tranche de la frame ou dessiner Peggy, d'apres ses deux tris : contre le bloc
; reunion (fixe pour une place) et contre James (issue #1286).
;   devant le bloc, James devant elle   : juste avant James ;
;   devant le bloc, elle devant James   : apres la couche avant du bloc ;
;   derriere le bloc, James devant elle : avant tout, bloc compris ;
;   derriere le bloc, elle devant James : entre James et la couche avant du bloc.
Func Render_GetStaffRoomPeggySlot()
    Local $bTeacherInFront = Render_IsTeacherInFrontOfPeggy()
    If Render_IsPeggyInFrontOfMeetingBlock() Then
        Return $bTeacherInFront ? $PEGGY_SLOT_BEFORE_TEACHER : $PEGGY_SLOT_FRONT
    EndIf
    Return $bTeacherInFront ? $PEGGY_SLOT_BEHIND_ALL : $PEGGY_SLOT_AFTER_TEACHER
EndFunc

; Dessine Peggy si $iSlot est sa tranche a cette frame.
Func Render_DrawStaffRoomPeggyInSlot($hGraphics, $iSlot)
    If Not StaffRoom_IsPeggyPresent() Then Return
    If Render_GetStaffRoomPeggySlot() <> $iSlot Then Return
    Render_DrawStaffRoomPeggy($hGraphics)
EndFunc

; James est-il venu parler a Peggy ? Vrai pendant sa replique, ou tant qu'il se
; tient assez pres d'elle (il vient de la rejoindre). Sinon Peggy reste flippee.
Func StaffRoom_IsTeacherTalkingToPeggy()
    If StaffRoom_IsPeggySaying() Then
        Return True
    EndIf
    Local $iFeetX = 0, $iFeetY = 0
    StaffRoom_GetPeggyFeet($iFeetX, $iFeetY)
    Local $iDx = Int($g_tScene[$SCENE_PROF_X]) - $iFeetX
    Local $iDy = Int($g_tScene[$SCENE_PROF_Y]) - $iFeetY
    Return (($iDx * $iDx + $iDy * $iDy) <= $STAFF_ROOM_PEGGY_TALK_DISTANCE * $STAFF_ROOM_PEGGY_TALK_DISTANCE)
EndFunc

; Dessine une feuille de sprites (frame $iFrame) a l'echelle monde, ancree a la
; position monde donnee. Mutualise le dessin de la bouche et du clin.
; $bMirror : la frame est dessinee en miroir dans son propre rectangle (bouche de
; Peggy retournee, issue #1286) ; le miroir est defait par son inverse exact, comme
; celui de la tete des eleves.
Func Render_DrawStaffRoomPeggySheetFrame($hGraphics, $iAsset, $iFrame, $iFrameW, $iFrameH, $iWorldX, $iWorldY, $bMirror = False)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iDstW = $iFrameW * $WORLD_RENDER_SCALE
    Local $iDstH = $iFrameH * $WORLD_RENDER_SCALE
    Local $iMirrorX = ($iScreenX * 2) + $iDstW
    If $bMirror Then
        _GDIPlus_GraphicsTranslateTransform($hGraphics, $iMirrorX, 0)
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], _
            $iFrame * $iFrameW, 0, $iFrameW, $iFrameH, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
    If $bMirror Then
        _GDIPlus_GraphicsScaleTransform($hGraphics, -1, 1)
        _GDIPlus_GraphicsTranslateTransform($hGraphics, -$iMirrorX, 0)
    EndIf
EndFunc

; Dessin de Peggy : glow de survol (cache, glow de selection generique), sprite de
; base, puis bouche animee pendant la replique et clin par-dessus le visage. Le
; decor statique etant en cache, le glow se dessine par frame dans le calque
; dynamique. Fait aussi avancer le cycle de clignement.
Func Render_DrawStaffRoomPeggy($hGraphics)
    If $hGraphics = 0 Or $g_aAssets[$ASSET_PEGGY] = 0 Then
        Return
    EndIf
    ; Eddy ou Peggy, au plus l'un des deux (issue #1200).
    If Not StaffRoom_IsPeggyPresent() Then Return

    StaffRoom_UpdatePeggyBlink()

    Local $iWorldX = 0, $iWorldY = 0
    StaffRoom_GetPeggyWorld($iWorldX, $iWorldY)

    ; A sa place d'origine Peggy est flippee par defaut, et a l'endroit quand James
    ; vient lui parler ; aux places « f » de l'original c'est l'inverse (issue
    ; #1286). La bouche, qui ne s'anime que pendant la replique, suit le sens du
    ; sprite (Render_DrawStaffRoomPeggyAt) ; le clin, centre sur le visage, est
    ; symetrique : son offset reste valable.
    Local $iBaseAsset = StaffRoom_GetPeggyAsset()
    Local $iMouthFrame = -1
    If StaffRoom_IsPeggySaying() Then
        $iMouthFrame = Mod(Int(TimerDiff($g_hStaffRoomPeggySayTimer) / $STAFF_ROOM_PEGGY_MOUTH_FRAME_MS), $STAFF_ROOM_PEGGY_MOUTH_FRAME_COUNT)
    EndIf
    Render_DrawStaffRoomPeggyAt($hGraphics, $iWorldX, $iWorldY, $iBaseAsset, ($g_iStaffRoomHoverKind = $SR_HIT_PEGGY), _
            $iMouthFrame, $g_bStaffRoomPeggyBlinking)
EndFunc

; Peggy posee en ($iWorldX, $iWorldY) avec le sprite $iBaseAsset (de face ou
; flippee) : ombre, glow de survol, sprite, bouche ($iMouthFrame, -1 : fermee) et
; clin. Partage par la salle des profs et le bestiaire du forum (issue #1266).
Func Render_DrawStaffRoomPeggyAt($hGraphics, $iWorldX, $iWorldY, $iBaseAsset, $bGlow, $iMouthFrame, $bBlink)
    ; Ombre au sol (issue #690), sous le sprite de Peggy.
    Render_DrawCharacterShadow($hGraphics, _
            Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($iBaseAsset) / 2) + $STAFF_ROOM_PEGGY_OMBRE_OFFSET_X), _
            Render_WorldToScreenY($iWorldY + Render_GetAssetHeight($iBaseAsset) + $STAFF_ROOM_PEGGY_OMBRE_OFFSET_Y))

    If $bGlow Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($iBaseAsset), $iBaseAsset, $iWorldX, $iWorldY, 1.0)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $iBaseAsset, $iWorldX, $iWorldY)

    If $iMouthFrame >= 0 Then
        ; Sprite retourne : la bouche passe de l'autre cote du cadre, en miroir.
        Local $bMouthMirror = ($iBaseAsset = $ASSET_PEGGY_FLIP)
        Local $iMouthX = $STAFF_ROOM_PEGGY_MOUTH_OFFSET_X
        If $bMouthMirror Then $iMouthX = $STAFF_ROOM_PEGGY_FRAME_W - $STAFF_ROOM_PEGGY_MOUTH_OFFSET_X - $STAFF_ROOM_PEGGY_MOUTH_FRAME_W
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_PEGGY_MOUTH, $iMouthFrame, _
                $STAFF_ROOM_PEGGY_MOUTH_FRAME_W, $STAFF_ROOM_PEGGY_MOUTH_FRAME_H, _
                $iWorldX + $iMouthX, $iWorldY + $STAFF_ROOM_PEGGY_MOUTH_OFFSET_Y, $bMouthMirror)
    EndIf

    If $bBlink Then
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_PEGGY_BLINK, 0, _
                $STAFF_ROOM_PEGGY_BLINK_FRAME_W, $STAFF_ROOM_PEGGY_BLINK_FRAME_H, _
                $iWorldX + $STAFF_ROOM_PEGGY_BLINK_OFFSET_X, $iWorldY + $STAFF_ROOM_PEGGY_BLINK_OFFSET_Y)
    EndIf
EndFunc

; Bulle de replique de Peggy, ancree au-dessus de sa tete (meme cartouche que les
; bulles SAY de James / des assistants). Overlay hors calque, dessine apres James
; dans le pipeline de la salle des profs.
Func StaffRoom_SubmitPeggySayBubble()
    If Not Scene_IsStaffRoom() Or Not StaffRoom_IsPeggySaying() Then Return
    ; ambiant(r, false) : a droite de Peggy, headY = 10, depuis ses pieds - 24.
    Local $iFeetX = 0, $iFeetY = 0
    StaffRoom_GetPeggyFeet($iFeetX, $iFeetY)
    SpeechBubble_Submit("peggy", $g_hStaffRoomPeggySayTimer, $BUBBLE_KIND_AMBIANT, $g_sStaffRoomPeggySayText, _
            $BUBBLE_SPEECH_DEFAULT_RGB, -1, False, False, _
            Render_WorldToScreenX($iFeetX), Render_WorldToScreenY($iFeetY - $BUBBLE_SPRITE_ABOVE_FEET), $BUBBLE_HEAD_Y_STAFF)
EndFunc

; Popup "nom" au survol de Peggy (cle L10n "AskPeggy"). Reprend a l'identique le
; cartouche noir des objets de decor (cache texte-keye mutualise). Pas de popup
; pendant une cutscene ou pendant qu'elle parle.
Func Render_DrawStaffRoomPeggyHoverPopup($hGfx)
    If $hGfx = 0 Or Not Scene_IsStaffRoom() Then Return
    If TeacherCutscene_IsActive() Or StaffRoom_IsPeggySaying() Then Return
    If $g_iStaffRoomHoverKind <> $SR_HIT_PEGGY Then Return

    Local $sText = L10n_Get("AskPeggy")
    If $sText = "" Then Return

    Render_EnsureStaffRoomDecorPopupCache($hGfx, $sText)
    If $g_hStaffRoomDecorPopupBmp = 0 Then Return

    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iX = $iMouseX - Int($g_iStaffRoomDecorPopupW / 2)
    Local $iY = $iMouseY + Render_HudScaled(15)

    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $g_iStaffRoomDecorPopupW
    If $iX > $iMaxX Then $iX = $iMaxX
    If $iX < 0 Then $iX = 0
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_iStaffRoomDecorPopupH
    If $iY > $iMaxY Then $iY = $iMaxY
    If $iY < 0 Then $iY = 0

    PopupAnim_BlitBitmapHud($hGfx, "staff_decor", $g_hStaffRoomDecorPopupBmp, $iX, $iY)
EndFunc

; --- Eddy en salle des profs (issue #696) -------------------------------------
; PNJ decoratif ancre a droite de $ASSET_BN (repere sur
; Render_DrawAssetWorldToGraphics ... $ASSET_BN ... +125, +56). On affiche
; eddy_prof.png (sprite unique 28x26). Au survol : glow de selection generique
; (Render_GetSelectedWorldGlowAsset, construit une seule fois puis mis en cache,
; affiche/masque selon le survol) + popup "nom" (cle L10n "AskEddy"). Au clic :
; James se rend au node EDDY et Eddy recite une replique. Les 3 premiers clics
; tirent une replique du groupe "m_eddy", puis chaque clic suivant dit "m_eddyend".
; Le compteur repart a zero a chaque entree en salle des profs. Sa bouche s'anime
; (eddy_mouth.png, 4 frames de 6x3) pendant la replique. Positions/offsets
; editables ci-dessous pour l'ajustement visuel.
; Sprite unique 28x26 ; miroir au chargement car eddy_prof.png regarde a gauche.
Global Const $STAFF_ROOM_EDDY_FRAME_W = 28
Global Const $STAFF_ROOM_EDDY_FRAME_H = 26
Global Const $STAFF_ROOM_EDDY_OFFSET_X = 125
Global Const $STAFF_ROOM_EDDY_OFFSET_Y = 46
; Case de l'Iso d'Eddy dans l'original (iso/Eddy.hx : cx = 3, cy = 4) : sa bulle
; s'y accroche (issue #1309).
Global Const $STAFF_ROOM_EDDY_ISO_CX = 3
Global Const $STAFF_ROOM_EDDY_ISO_CY = 4
; Eddy n'a pas d'ombre au sol (issue #814) : il est assis derriere son bureau.
; Bouche animee (feuille de 4 frames de 6x3), offset relatif au coin haut-gauche.
Global Const $STAFF_ROOM_EDDY_MOUTH_FRAME_W = 6
Global Const $STAFF_ROOM_EDDY_MOUTH_FRAME_H = 3
Global Const $STAFF_ROOM_EDDY_MOUTH_FRAME_COUNT = 4
Global Const $STAFF_ROOM_EDDY_MOUTH_FRAME_MS = 120
Global Const $STAFF_ROOM_EDDY_MOUTH_OFFSET_X = 14
Global Const $STAFF_ROOM_EDDY_MOUTH_OFFSET_Y = 10
; Clignement (frame unique de 6x1), meme mecanique que Peggy (#688). Offset
; relatif au coin haut-gauche du sprite.
Global Const $STAFF_ROOM_EDDY_BLINK_FRAME_W = 6
Global Const $STAFF_ROOM_EDDY_BLINK_FRAME_H = 1
Global Const $STAFF_ROOM_EDDY_BLINK_OFFSET_X = 15
Global Const $STAFF_ROOM_EDDY_BLINK_OFFSET_Y = 8
Global Const $STAFF_ROOM_EDDY_BLINK_DURATION_MS = 250
Global Const $STAFF_ROOM_EDDY_BLINK_MIN_INTERVAL_MS = 3000
Global Const $STAFF_ROOM_EDDY_BLINK_MAX_INTERVAL_MS = 5000
; Nombre de repliques "m_eddy" avant de passer a "m_eddyend" (clics 1-3).
Global Const $STAFF_ROOM_EDDY_INTRO_LINES = 3

Global $g_sStaffRoomEddySayText = ""
Global $g_hStaffRoomEddySayTimer = 0
Global $g_iStaffRoomEddySayMs = 0
; Nombre de fois qu'Eddy a parle depuis l'entree en salle des profs.
Global $g_iStaffRoomEddySayCount = 0
; Repliques "m_eddy" deja dites depuis l'entree (usedReplicas d'iso/Eddy.hx) :
; les premieres ne se repetent pas (issue #1344).
Global $g_aStaffRoomEddyUsedLines[0]
; Clignement : phase courante (attente ou clin en cours) chronometree.
Global $g_hStaffRoomEddyBlinkTimer = 0
Global $g_bStaffRoomEddyBlinking = False
Global $g_iStaffRoomEddyBlinkNextMs = 0

; Replique active ? Expire paresseusement la bulle a l'echeance de sa duree.
Func StaffRoom_IsEddySaying()
    If $g_sStaffRoomEddySayText = "" Or $g_hStaffRoomEddySayTimer = 0 Then
        Return False
    EndIf
    If TimerDiff($g_hStaffRoomEddySayTimer) >= $g_iStaffRoomEddySayMs Then
        $g_sStaffRoomEddySayText = ""
        $g_hStaffRoomEddySayTimer = 0
        Return False
    EndIf
    Return True
EndFunc

; Reset a l'entree en salle des profs : compteur de repliques a zero, aucune
; replique en cours, cycle de clignement relance.
Func StaffRoom_ResetEddyState()
    $g_sStaffRoomEddySayText = ""
    $g_hStaffRoomEddySayTimer = 0
    $g_iStaffRoomEddySayMs = 0
    $g_iStaffRoomEddySayCount = 0
    ReDim $g_aStaffRoomEddyUsedLines[0]
    $g_hStaffRoomEddyBlinkTimer = 0
    $g_bStaffRoomEddyBlinking = False
    $g_iStaffRoomEddyBlinkNextMs = 0
EndFunc

; =====================================================================
;  Resolveur d'occlusion UNIFIE de la salle des profs (issue #721) - suite
;  Fonctions placees ici, apres les constantes d'offset des PNJ
;  ($STAFF_ROOM_EINSTEIN/PEGGY/EDDY_OFFSET_*) qu'elles referencent.
;
;  James n'est pas une cible (c'est le joueur) : son tri iso par-frame
;  (Peggy avant/apres lui, bloc reunion couche A/B) ne change pas l'ordre
;  ENTRE objets interactifs -> une liste statique suffit.
;
;  Le cafe, le canape et les 3 PNJ sont testes en pixel-perfect (alpha) ;
;  les autres objets de decor et l'ordi/copies restent en rectangle (leur
;  boite englobante = pre-filtre du resolveur, colonne testeur vide).
; =====================================================================

; Ajoute un candidat a la liste (calcule sa boite englobante ecran = pre-filtre).
; $bOpaque = True : test alpha pixel-perfect ; False : rectangle (boite seule).
Func __StaffRoomAddHitCand(ByRef $aCand, ByRef $iRow, $iKind, $iAsset, $iWorldX, $iWorldY, $bOpaque, $iDecorIndex = -1)
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    Render_GetWorldAssetScreenBoundsAt($iAsset, $iWorldX, $iWorldY, $iLeft, $iTop, $iRight, $iBottom)
    $aCand[$iRow][$HT_COL_TESTER] = $bOpaque ? "HitTest_TesterWorldAssetOpaque" : ""
    $aCand[$iRow][$HT_COL_L] = $iLeft
    $aCand[$iRow][$HT_COL_T] = $iTop
    $aCand[$iRow][$HT_COL_R] = $iRight
    $aCand[$iRow][$HT_COL_B] = $iBottom
    $aCand[$iRow][$HT_COL_ID] = $iKind
    $aCand[$iRow][$SR_CAND_ASSET] = $iAsset
    $aCand[$iRow][$SR_CAND_WX] = $iWorldX
    $aCand[$iRow][$SR_CAND_WY] = $iWorldY
    $aCand[$iRow][$SR_CAND_DECOR_IDX] = $iDecorIndex
    $iRow += 1
EndFunc

Func __StaffRoomAddDecorCand(ByRef $aCand, ByRef $iRow, $iDecorIndex)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_DECOR, $g_aStaffRoomDecorItems[$iDecorIndex][$STAFF_ITEM_ASSET], _
            $STAFF_ROOM_RENDER_X + $g_aStaffRoomDecorItems[$iDecorIndex][$STAFF_ITEM_OFFX], _
            $STAFF_ROOM_RENDER_Y + $g_aStaffRoomDecorItems[$iDecorIndex][$STAFF_ITEM_OFFY], False, $iDecorIndex)
EndFunc

; Construit la liste des candidats interactifs, ordonnee arriere->avant.
Func Scene_BuildStaffRoomHitCandidates()
    Local $aCand[16][$SR_CAND_COLS]
    Local $iRow = 0
    Local $iRX = $STAFF_ROOM_RENDER_X, $iRY = $STAFF_ROOM_RENDER_Y

    __StaffRoomAddDecorCand($aCand, $iRow, 0) ; distributeur (dessine en 716, le plus en arriere)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_COFFEE, $ASSET_MACHINE_CAFE, $iRX + 226, $iRY + 45, True) ; cafe devant le distributeur (717)
    __StaffRoomAddDecorCand($aCand, $iRow, 1) ; papiers 132,17
    __StaffRoomAddDecorCand($aCand, $iRow, 2) ; dossier 118,18
    __StaffRoomAddDecorCand($aCand, $iRow, 3) ; dossier 108,22
    __StaffRoomAddDecorCand($aCand, $iRow, 4) ; tableau de liege 84,30
    ; Dossier 70,43 : remplace par le sapin a Noel, qui n'a pas de description ;
    ; seule son etoile repond, tant que le renne n'est pas obtenu (issue #1268).
    If Xmas_IsActive() Then
        XmasHats_AddStarCandidate($aCand, $iRow, $SR_HIT_XMAS_STAR, $XMAS_HAT_PLACE_STAFF)
    Else
        __StaffRoomAddDecorCand($aCand, $iRow, 5)
    EndIf
    __StaffRoomAddDecorCand($aCand, $iRow, 6) ; dossier 6,74
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_COPIES, $ASSET_PAPER_1, $iRX + 109, $iRY + 59, False) ; copies (bloc reunion)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_COMPUTER, $ASSET_ORDI, $iRX + 166, $iRY + 18, False) ; ordi (partager experience)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_COUCH, $ASSET_CANAPE3_FLIP, $iRX + 39, $iRY + 54, True) ; canape (repos)
    __StaffRoomAddDecorCand($aCand, $iRow, 7) ; casier jaune 31,61 (devant le canape)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_EINSTEIN, $ASSET_EINSTEIN, $iRX + $STAFF_ROOM_EINSTEIN_OFFSET_X, $iRY + $STAFF_ROOM_EINSTEIN_OFFSET_Y, True)
    ; Eddy ou Peggy, au plus l'un des deux (issue #1200).
    If StaffRoom_IsEddyPresent() Then
        __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_EDDY, $ASSET_EDDY, $iRX + $STAFF_ROOM_EDDY_OFFSET_X, $iRY + $STAFF_ROOM_EDDY_OFFSET_Y, True)
    EndIf
    If StaffRoom_IsPeggyPresent() Then
        Local $iPeggyOffsetX = 0, $iPeggyOffsetY = 0
        StaffRoom_GetPeggyOffset($iPeggyOffsetX, $iPeggyOffsetY)
        __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_PEGGY, StaffRoom_GetPeggyAsset(), $iRX + $iPeggyOffsetX, $iRY + $iPeggyOffsetY, True)
    EndIf
    __StaffRoomAddDecorCand($aCand, $iRow, 8) ; papiers 189,64 (couche avant fixe, le plus en avant)

    Return $aCand
EndFunc

; Resout l'objet interactif du dessus sous ($iMouseX,$iMouseY). Renvoie via
; ByRef le type ($SR_HIT_*, -1 si rien) et, pour un objet de decor, son index
; dans $g_aStaffRoomDecorItems (-1 sinon).
Func Scene_ResolveStaffRoomHit($iMouseX, $iMouseY, ByRef $iKind, ByRef $iDecorIndex)
    $iKind = -1
    $iDecorIndex = -1
    If Not Scene_IsStaffRoom() Then
        Return
    EndIf
    Local $aCand = Scene_BuildStaffRoomHitCandidates()
    Local $iTop = HitTest_ResolveTopmost($aCand, $iMouseX, $iMouseY)
    If $iTop < 0 Then
        Return
    EndIf
    $iKind = $aCand[$iTop][$HT_COL_ID]
    $iDecorIndex = $aCand[$iTop][$SR_CAND_DECOR_IDX]
EndFunc

; Rafraichit le cache de survol (une resolution par frame). Appele en tete du
; pipeline de la salle des profs, avant glows et popups.
Func Scene_UpdateStaffRoomHover()
    Scene_ResolveStaffRoomHit($g_tEngine[$ENGINE_MOUSE_X], $g_tEngine[$ENGINE_MOUSE_Y], _
            $g_iStaffRoomHoverKind, $g_iStaffRoomHoverDecorIndex)
EndFunc

; Dispatch du clic en salle des profs par l'objet du dessus (issue #721) :
; remplace la cascade de gardes ad-hoc. Un seul objet peut etre "topmost",
; donc l'ordre d'essai n'a plus d'importance.
Func Scene_HandleStaffRoomClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf
    Local $iKind = -1, $iDecorIndex = -1
    Scene_ResolveStaffRoomHit($iMouseX, $iMouseY, $iKind, $iDecorIndex)

    Switch $iKind
        Case $SR_HIT_COUCH
            Return Teacher_StartRestAction()
        Case $SR_HIT_COPIES
            Return Teacher_StartCorrectCopiesAction()
        Case $SR_HIT_COMPUTER
            Return Teacher_StartShareExperienceAction()
        Case $SR_HIT_COFFEE
            Return StaffRoom_StartCoffeeSay()
        Case $SR_HIT_EINSTEIN
            ; Deja endormi : re-clic = ronflement, sans relancer une replique.
            If StaffRoom_IsEinsteinAsleep() Then
                StaffRoom_SpawnEinsteinSleepNoise()
                Return True
            EndIf
            Return StaffRoom_StartEinsteinSay()
        Case $SR_HIT_PEGGY
            Return StaffRoom_StartPeggySay()
        Case $SR_HIT_EDDY
            Return StaffRoom_StartEddySay()
        Case $SR_HIT_DECOR
            Return Scene_HandleStaffRoomDecorClickByIndex($iDecorIndex)
        Case $SR_HIT_XMAS_STAR
            Return XmasHats_HandleStarClick($XMAS_HAT_PLACE_STAFF)
    EndSwitch
    Return False
EndFunc

; Fait avancer le cycle de clignement d'Eddy (appele chaque frame en salle des
; profs). Alternance : attente aleatoire (3-5 s) puis clin de 250 ms, en boucle.
Func StaffRoom_UpdateEddyBlink()
    If $g_hStaffRoomEddyBlinkTimer = 0 Then
        $g_hStaffRoomEddyBlinkTimer = TimerInit()
        $g_iStaffRoomEddyBlinkNextMs = Random($STAFF_ROOM_EDDY_BLINK_MIN_INTERVAL_MS, $STAFF_ROOM_EDDY_BLINK_MAX_INTERVAL_MS, 1)
        $g_bStaffRoomEddyBlinking = False
        Return
    EndIf

    If $g_bStaffRoomEddyBlinking Then
        If TimerDiff($g_hStaffRoomEddyBlinkTimer) >= $STAFF_ROOM_EDDY_BLINK_DURATION_MS Then
            $g_bStaffRoomEddyBlinking = False
            $g_hStaffRoomEddyBlinkTimer = TimerInit()
            $g_iStaffRoomEddyBlinkNextMs = Random($STAFF_ROOM_EDDY_BLINK_MIN_INTERVAL_MS, $STAFF_ROOM_EDDY_BLINK_MAX_INTERVAL_MS, 1)
        EndIf
    Else
        If TimerDiff($g_hStaffRoomEddyBlinkTimer) >= $g_iStaffRoomEddyBlinkNextMs Then
            $g_bStaffRoomEddyBlinking = True
            $g_hStaffRoomEddyBlinkTimer = TimerInit()
        EndIf
    EndIf
EndFunc

; Dessin d'Eddy : glow de survol (cache, glow de selection generique), sprite de
; base, puis bouche animee pendant la replique. Le decor statique etant en cache,
; le glow se dessine par frame dans le calque dynamique.
Func Render_DrawStaffRoomEddy($hGraphics)
    If $hGraphics = 0 Or $g_aAssets[$ASSET_EDDY] = 0 Then
        Return
    EndIf
    ; Eddy ou Peggy, au plus l'un des deux (issue #1200).
    If Not StaffRoom_IsEddyPresent() Then Return

    StaffRoom_UpdateEddyBlink()

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EDDY_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EDDY_OFFSET_Y

    Local $iMouthFrame = -1
    If StaffRoom_IsEddySaying() Then
        $iMouthFrame = Mod(Int(TimerDiff($g_hStaffRoomEddySayTimer) / $STAFF_ROOM_EDDY_MOUTH_FRAME_MS), $STAFF_ROOM_EDDY_MOUTH_FRAME_COUNT)
    EndIf
    Render_DrawStaffRoomEddyAt($hGraphics, $iWorldX, $iWorldY, ($g_iStaffRoomHoverKind = $SR_HIT_EDDY), $iMouthFrame, $g_bStaffRoomEddyBlinking)
EndFunc

; James devant Eddy ? Somme des cases comparee a celle ou Eddy est assis a
; l'ecran (issue #1311). Dans l'original, zpriority = 2 le fait passer devant
; James jusqu'a cx + cy = 9 ; ecart voulu, James en (4, 4) passe devant lui. La
; correction des copies garde son entrelacement propre avec le bloc reunion :
; Eddy reste alors devant.
Func Render_IsTeacherInFrontOfEddy()
    If $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_CORRECT Then Return False
    Local $fX = 0, $fY = 0
    NavClass_GetTeacherCase($fX, $fY)
    Return (($fX + $fY) > ($NAV_STAFF_EDDY_X + $NAV_STAFF_EDDY_Y))
EndFunc

Func Render_GetStaffRoomEddySlot()
    If Not Render_IsTeacherInFrontOfEddy() Then Return $EDDY_SLOT_FRONT
    If Render_IsTeacherInFrontOfMeetingBlock() Then Return $EDDY_SLOT_BEFORE_TEACHER
    Return $EDDY_SLOT_SPLIT
EndFunc

; Rectangle ecran du sprite d'Eddy.
Func Render_GetStaffRoomEddyScreenRect(ByRef $iX, ByRef $iY, ByRef $iW, ByRef $iH)
    $iX = Render_WorldToScreenX($STAFF_ROOM_RENDER_X + $STAFF_ROOM_EDDY_OFFSET_X)
    $iY = Render_WorldToScreenY($STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EDDY_OFFSET_Y)
    $iW = $STAFF_ROOM_EDDY_FRAME_W * $WORLD_RENDER_SCALE
    $iH = $STAFF_ROOM_EDDY_FRAME_H * $WORLD_RENDER_SCALE
EndFunc

; Dessine Eddy si $iSlot est sa tranche a cette frame. La tranche SPLIT se
; dessine a l'appel BEFORE_TEACHER : le bloc sous Eddy d'abord, Eddy ensuite.
Func Render_DrawStaffRoomEddyInSlot($hGraphics, $iSlot)
    If $hGraphics = 0 Or Not StaffRoom_IsEddyPresent() Then Return
    Local $iActual = Render_GetStaffRoomEddySlot()
    If $iActual = $EDDY_SLOT_SPLIT Then
        If $iSlot <> $EDDY_SLOT_BEFORE_TEACHER Then Return
        Local $iX = 0, $iY = 0, $iW = 0, $iH = 0
        Render_GetStaffRoomEddyScreenRect($iX, $iY, $iW, $iH)
        _GDIPlus_GraphicsSetClipRect($hGraphics, $iX, $iY, $iW, $iH)
        Render_DrawStaffRoomMeetingBlockLayer($hGraphics)
        _GDIPlus_GraphicsResetClip($hGraphics)
        Render_DrawStaffRoomEddy($hGraphics)
        Return
    EndIf
    If $iActual <> $iSlot Then Return
    Render_DrawStaffRoomEddy($hGraphics)
EndFunc

; Eddy pose en ($iWorldX, $iWorldY) : glow de survol, sprite, bouche ($iMouthFrame,
; -1 : fermee) et clin. Partage par la salle des profs et le bestiaire du forum
; (issue #1266).
Func Render_DrawStaffRoomEddyAt($hGraphics, $iWorldX, $iWorldY, $bGlow, $iMouthFrame, $bBlink)
    If $bGlow Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($ASSET_EDDY), $ASSET_EDDY, $iWorldX, $iWorldY, 1.0)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EDDY, $iWorldX, $iWorldY)

    If $iMouthFrame >= 0 Then
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_EDDY_MOUTH, $iMouthFrame, _
                $STAFF_ROOM_EDDY_MOUTH_FRAME_W, $STAFF_ROOM_EDDY_MOUTH_FRAME_H, _
                $iWorldX + $STAFF_ROOM_EDDY_MOUTH_OFFSET_X, $iWorldY + $STAFF_ROOM_EDDY_MOUTH_OFFSET_Y)
    EndIf

    If $bBlink Then
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_EDDY_BLINK, 0, _
                $STAFF_ROOM_EDDY_BLINK_FRAME_W, $STAFF_ROOM_EDDY_BLINK_FRAME_H, _
                $iWorldX + $STAFF_ROOM_EDDY_BLINK_OFFSET_X, $iWorldY + $STAFF_ROOM_EDDY_BLINK_OFFSET_Y)
    EndIf
EndFunc

; Bulle de replique d'Eddy, ancree au-dessus de sa tete (meme cartouche que les
; bulles SAY de James / des assistants). Overlay hors calque, dessine apres James
; dans le pipeline de la salle des profs.
Func StaffRoom_SubmitEddySayBubble()
    If Not Scene_IsStaffRoom() Or Not StaffRoom_IsEddySaying() Then Return
    ; ambiant(r, false) : a droite d'Eddy, headY = 10. Il est assis derriere son
    ; bureau : son Iso est celui de sa case de l'original (3, 4), pieds - 24.
    Local $fOriginX = 0, $fOriginY = 0, $fFeetX = 0, $fFeetY = 0
    NavRoom_GetOrigin($SCENE_TYPE_STAFF_ROOM, $fOriginX, $fOriginY)
    NavGrid_CaseToFeet($STAFF_ROOM_EDDY_ISO_CX, $STAFF_ROOM_EDDY_ISO_CY, $fOriginX, $fOriginY, $fFeetX, $fFeetY)
    SpeechBubble_Submit("eddy", $g_hStaffRoomEddySayTimer, $BUBBLE_KIND_AMBIANT, $g_sStaffRoomEddySayText, _
            $BUBBLE_SPEECH_DEFAULT_RGB, -1, False, False, _
            Render_WorldToScreenX(Round($fFeetX)), Render_WorldToScreenY(Round($fFeetY) - $BUBBLE_SPRITE_ABOVE_FEET), $BUBBLE_HEAD_Y_STAFF)
EndFunc

; Popup "nom" au survol d'Eddy (cle L10n "AskEddy"). Reprend a l'identique le
; cartouche noir des objets de decor (cache texte-keye mutualise). Pas de popup
; pendant une cutscene ou pendant qu'il parle.
Func Render_DrawStaffRoomEddyHoverPopup($hGfx)
    If $hGfx = 0 Or Not Scene_IsStaffRoom() Then Return
    If TeacherCutscene_IsActive() Or StaffRoom_IsEddySaying() Then Return
    If $g_iStaffRoomHoverKind <> $SR_HIT_EDDY Then Return

    Local $sText = L10n_Get("AskEddy")
    If $sText = "" Then Return

    Render_EnsureStaffRoomDecorPopupCache($hGfx, $sText)
    If $g_hStaffRoomDecorPopupBmp = 0 Then Return

    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Local $iX = $iMouseX - Int($g_iStaffRoomDecorPopupW / 2)
    Local $iY = $iMouseY + Render_HudScaled(15)

    Local $iMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $g_iStaffRoomDecorPopupW
    If $iX > $iMaxX Then $iX = $iMaxX
    If $iX < 0 Then $iX = 0
    Local $iMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_iStaffRoomDecorPopupH
    If $iY > $iMaxY Then $iY = $iMaxY
    If $iY < 0 Then $iY = 0

    PopupAnim_BlitBitmapHud($hGfx, "staff_decor", $g_hStaffRoomDecorPopupBmp, $iX, $iY)
EndFunc
