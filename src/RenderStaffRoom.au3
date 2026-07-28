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
Global Enum $SR_HIT_DECOR, $SR_HIT_COFFEE, $SR_HIT_COUCH, $SR_HIT_COPIES, $SR_HIT_COMPUTER, $SR_HIT_EINSTEIN, $SR_HIT_PEGGY, $SR_HIT_EDDY
; Colonnes utilisateur du descripteur de candidat (au-dela des colonnes
; reservees au coeur HitTest.au3).
Global Const $SR_CAND_ASSET = $HT_COL_USER0
Global Const $SR_CAND_WX = $HT_COL_USER0 + 1
Global Const $SR_CAND_WY = $HT_COL_USER0 + 2
Global Const $SR_CAND_DECOR_IDX = $HT_COL_USER0 + 3
Global Const $SR_CAND_COLS = $HT_COL_USER0 + 4

; Cache de survol : mis a jour une fois par frame (Scene_UpdateStaffRoomHover)
; avant le dessin des glows et des popups. -1 = rien sous le curseur.
Global $g_iStaffRoomHoverKind = -1
Global $g_iStaffRoomHoverDecorIndex = -1

Func Render_DrawStaffRoomInteractiveGlows($hGraphics)
    Local $iStaffRoomGlowPulseMs = 80
    Local $bSharingExperience = ($g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE And _
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_HOLD And _
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_COMPUTER)
    Local $bReturningChair = False
    Local $bCanGlowRest = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 0)
    Local $bCanGlowShare = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 1)
    Local $bCanGlowCorrect = Hud_CanDrawSlotGlow($HUD_SLOT_SKILL, 2)
    Local $iChairWorldX = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X
    Local $iChairWorldY = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y

    Render_GetStaffRoomShareExperienceChairWorldPosition($iChairWorldX, $iChairWorldY, $bReturningChair)

    If $bCanGlowShare And Not $bSharingExperience Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_ORDI, $STAFF_ROOM_RENDER_X + 166, $STAFF_ROOM_RENDER_Y + 18, $iStaffRoomGlowPulseMs)
    EndIf
    If $bCanGlowRest Then
        Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_CANAPE3_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54, $iStaffRoomGlowPulseMs)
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
    ElseIf Not Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_STAFF_ROOM, $bSharingExperience, $bReturningChair) Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAISE_PROF, $iChairWorldX, $iChairWorldY)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CANAPE3_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54)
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
            $bReturningChair = True
            Local $fChairX = $iReturnTargetX + (($iPushedChairX - $iReturnTargetX) * $fProgress)
            Local $fChairY = $iReturnTargetY + (($iPushedChairY - $iReturnTargetY) * $fProgress)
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
            $bReturningChair = True
            Local $fChairX = $iPushedChairX + (($iBaseX - $iPushedChairX) * $fProgress)
            Local $fChairY = $iPushedChairY + (($iBaseY - $iPushedChairY) * $fProgress)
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

Func Render_ShouldDrawShareExperienceChairInFrontOfTeacher($iSceneType, $bSharingExperience, $bReturningChair)
    If Not Render_IsShareExperienceChairVisible($bSharingExperience, $bReturningChair) Then
        Return False
    EndIf
    Return Room_IsTeacherBehindShareChairForScene($iSceneType)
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

; Hitbox du canape (repos) en salle des profs. Mutualisee entre le clic et le
; survol (popup d'action, issue #427).
Func Scene_IsStaffRoomRestCouchHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    ; Survol pixel-perfect (issue #719) : seuls les pixels opaques du canape
    ; declenchent l'action, pas les zones transparentes de sa boite englobante.
    Return Scene_PointHitsWorldAsset($ASSET_CANAPE3_FLIP, $STAFF_ROOM_RENDER_X + 39, $STAFF_ROOM_RENDER_Y + 54, $iMouseX, $iMouseY)
EndFunc

Func Scene_HandleStaffRoomRestCouchClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoomRestCouchHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf
    ; Objet de decor devant (casier...) : il prend le clic, pas l'action repos.
    If Scene_GetStaffRoomDecorHovered($iMouseX, $iMouseY) >= 0 Then
        Return False
    EndIf

    Return Teacher_StartRestAction()
EndFunc

Func Scene_IsStaffRoomCorrectCopiesHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iPaperWorldX = $STAFF_ROOM_RENDER_X + 109
    Local $iPaperWorldY = $STAFF_ROOM_RENDER_Y + 59
    Local $iScreenX = Render_WorldToScreenX($iPaperWorldX)
    Local $iScreenY = Render_WorldToScreenY($iPaperWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_PAPER_1))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_PAPER_1))
    Return Not ($iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight)
EndFunc

Func Scene_HandleStaffRoomCorrectCopiesClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoomCorrectCopiesHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf

    Return Teacher_StartCorrectCopiesAction()
EndFunc

Func Scene_IsStaffRoomShareExperienceHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iComputerWorldX = $STAFF_ROOM_RENDER_X + 166
    Local $iComputerWorldY = $STAFF_ROOM_RENDER_Y + 18
    Local $iScreenX = Render_WorldToScreenX($iComputerWorldX)
    Local $iScreenY = Render_WorldToScreenY($iComputerWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_ORDI))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_ORDI))
    Return Not ($iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight)
EndFunc

Func Scene_HandleStaffRoomShareExperienceClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoomShareExperienceHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf

    Return Teacher_StartShareExperienceAction()
EndFunc

; Hitbox de la machine a cafe en salle des profs. Mutualisee entre le glow de
; survol, la popup "DrinkCoffee" et le clic (replique de James, issue #475).
Func Scene_IsStaffRoomCoffeeHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + 226
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + 45
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_MACHINE_CAFE))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_MACHINE_CAFE))
    Return Not ($iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight)
EndFunc

; Clic sur la machine a cafe : James commente avec une replique tiree au hasard
; du groupe random "m_cafejames", via une mini-cutscene SAY (issue #475).
Func Scene_HandleStaffRoomCoffeeClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoomCoffeeHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf

    Return StaffRoom_StartCoffeeSay()
EndFunc

; --- Popup "DrinkCoffee" au survol de la machine a cafe (issue #475) ----------
; Reprend le style de la popup "nom" des valeurs (cf. ValeurTableau) : petit
; cartouche fond noir / texte blanc (police small) ancre sur la souris. Texte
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

; (Re)construit le cache du popup (fond noir + texte blanc) si le texte a change.
Func Render_EnsureStaffRoomCoffeePopupCache($hMeasureGfx, $sText)
    If $g_hStaffRoomCoffeePopupBmp <> 0 And $g_sStaffRoomCoffeePopupCacheText = $sText Then Return

    Render_DisposeStaffRoomCoffeePopupCache()

    Local $aMeasure = Render_MeasureSmallText($hMeasureGfx, $sText, $FONT_SMALL)
    If Not IsArray($aMeasure) Then Return
    Local $iW = Int($aMeasure[0])
    Local $iH = Int($aMeasure[1])
    If $iW < 1 Or $iH < 1 Then Return

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
    If $hBmp = 0 Then Return
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hG = 0 Then
        _GDIPlus_BitmapDispose($hBmp)
        Return
    EndIf
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    ; Fond noir opaque.
    Local $hBg = Render_CreateSolidBrush(0xFF000000)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Texte blanc opaque.
    Render_DrawSmallTextOnGraphics($hG, $sText, 0, 0, $FONT_SMALL, 0xFFFFFFFF, $iW, $iH)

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
;           replique. Tableau de liege (#618, futur ecran de classement).
; Meme cartouche texte au survol (cle L10n "hover") que la machine a cafe (#475).
; Table des objets, une ligne par element :
;   {offsetX, offsetY, asset, cleHover, action, cleSay, dureeSayMs, injecteNom}
; - offsets relatifs a $STAFF_ROOM_RENDER_X/Y, alignes sur les
;   Render_DrawAssetWorldToGraphics du decor (cf. Render_DrawStaffRoomToGraphics).
; - dureeSayMs : 0 => duree auto (nb de mots) ; sinon duree fixe.
; - injecteNom : True => resout ::name:: avec un prenom d'eleve aleatoire.
; Ordre des lignes = ordre de dessin des assets : le parcours inverse de
; Scene_GetStaffRoomDecorHovered fait gagner l'element dessine en dernier (donc
; affiche au-dessus) quand deux hitboxes se chevauchent.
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

; Renvoie l'index (dans $g_aStaffRoomDecorItems) de l'objet survole, ou -1. Parcours
; en sens inverse de l'ordre de dessin (cf. Render_DrawStaffRoomToGraphics) : quand
; deux hitboxes se chevauchent, c'est l'element dessine en dernier, donc affiche
; au-dessus, qui doit etre considere sous la souris. Hitbox identique au cafe.
Func Scene_GetStaffRoomDecorHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return -1
    EndIf

    For $i = UBound($g_aStaffRoomDecorItems) - 1 To 0 Step -1
        Local $iAsset = $g_aStaffRoomDecorItems[$i][$STAFF_ITEM_ASSET]
        Local $iScreenX = Render_WorldToScreenX($STAFF_ROOM_RENDER_X + $g_aStaffRoomDecorItems[$i][$STAFF_ITEM_OFFX])
        Local $iScreenY = Render_WorldToScreenY($STAFF_ROOM_RENDER_Y + $g_aStaffRoomDecorItems[$i][$STAFF_ITEM_OFFY])
        Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($iAsset))
        Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($iAsset))
        If Not ($iMouseX < $iScreenX Or $iMouseX > $iScreenX + $iWidth Or $iMouseY < $iScreenY Or $iMouseY > $iScreenY + $iHeight) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Clic sur un objet de decor : action WALK (tableau de liege, James se deplace
; devant) ou SAY (James commente la replique associee sur place, duree fixe ou auto,
; avec injection d'un prenom d'eleve pour ::name:: si demande). Issue #618.
Func Scene_HandleStaffRoomDecorClick($iMouseX, $iMouseY)
    Return Scene_HandleStaffRoomDecorClickByIndex(Scene_GetStaffRoomDecorHovered($iMouseX, $iMouseY))
EndFunc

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
    If $g_iStaffRoomHoverKind <> $SR_HIT_DECOR Then Return
    Local $iIndex = $g_iStaffRoomHoverDecorIndex
    If $iIndex < 0 Then Return

    Local $sText = L10n_Get($g_aStaffRoomDecorItems[$iIndex][$STAFF_ITEM_HOVER_KEY])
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

; (Re)construit le cache du popup (fond noir + texte blanc) si le texte a change.
Func Render_EnsureStaffRoomDecorPopupCache($hMeasureGfx, $sText)
    If $g_hStaffRoomDecorPopupBmp <> 0 And $g_sStaffRoomDecorPopupCacheText = $sText Then Return

    Render_DisposeStaffRoomDecorPopupCache()

    Local $aMeasure = Render_MeasureSmallText($hMeasureGfx, $sText, $FONT_SMALL)
    If Not IsArray($aMeasure) Then Return
    Local $iW = Int($aMeasure[0])
    Local $iH = Int($aMeasure[1])
    If $iW < 1 Or $iH < 1 Then Return

    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iW, $iH, $GDIP_PXF32PARGB)
    If $hBmp = 0 Then Return
    Local $hG = _GDIPlus_ImageGetGraphicsContext($hBmp)
    If $hG = 0 Then
        _GDIPlus_BitmapDispose($hBmp)
        Return
    EndIf
    _GDIPlus_GraphicsSetPixelOffsetMode($hG, 2)
    _GDIPlus_GraphicsSetSmoothingMode($hG, 0)
    _GDIPlus_GraphicsSetTextRenderingHint($hG, $TEXT_RENDER_HINT)
    _GDIPlus_GraphicsClear($hG, 0x00000000)

    ; Fond noir opaque.
    Local $hBg = Render_CreateSolidBrush(0xFF000000)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iW, $iH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    ; Texte blanc opaque.
    Render_DrawSmallTextOnGraphics($hG, $sText, 0, 0, $FONT_SMALL, 0xFFFFFFFF, $iW, $iH)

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

    Local $iButtonWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_HUD_ORANGE_BUTTON))
    Local $iButtonX = Render_ScaledOffset(2)
    Local $iButtonY = Render_ScaledOffset(2)
    If $iMouseX < $iButtonX Or $iMouseX > $iButtonX + $iButtonWidth Or $iMouseY < $iButtonY Or $iMouseY > $iButtonY + $iButtonHeight Then
        Return False
    EndIf

    ; Arret maladie (game over) : le bouton "Se lever !" soigne entierement
    ; James puis enchaine directement sur le prochain cours.
    If Mission_IsCurrentSceneSickLeave() Then
        Return Teacher_StartSickLeaveGetUpAction()
    EndIf

    Return Teacher_StartGoToClassAction()
EndFunc

; Chrono + bouton "Aller en cours" (staff_room) / "Aller au lit" (home),
; affiches quand le compteur de tours arrive a 0. Code mutualise entre les
; deux scenes : le flag $SCENE_STAFF_ROOM_GO_TO_CLASS_USED sert pour les
; deux (set par Teacher_StartGoToClassAction et Teacher_StartGoToBedAction).
;
; Affichage gate sur :
;  - Teacher_HasSpecialAnimation : tant qu'une cinematique special anim
;    (REST/CORRECT/SHARE/GO_TO_CLASS) est en cours, le chrono reste cache
;  - le sablier (lerp de $g_fHudDisplayedTurnElapsed) doit avoir rattrape
;    le compteur reel : evite que le chrono apparaisse pendant que le
;    sablier est encore en train de drainer son animation visuelle
Func Render_DrawRoomChrono()
    If Not (Scene_IsStaffRoom() Or Scene_IsHome()) Then
        Return
    EndIf
    ; Tant qu'une bulle de dialogue est a l'ecran (replique de James / du decor, ou
    ; d'Einstein en salle des profs), on masque le chrono et le bouton orange.
    If TeacherCutscene_IsSaying() Or StaffRoom_IsEinsteinSaying() Or StaffRoom_IsPeggySaying() Or StaffRoom_IsEddySaying() Then
        Return
    EndIf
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
    ; Hub post-mission (maison, mission validee) : le bouton relance la selection
    ; d'une nouvelle mission au lieu d'enchainer sur un cours.
    Local $sButtonText = L10n_Get("SkipChronoLabel")
    If $bSickLeave Then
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

    $iButtonY += $iHudOffsetY
    $iY += $iHudOffsetY
    Local $bButtonHovered = ($g_tEngine[$ENGINE_MOUSE_X] >= $iButtonX And $g_tEngine[$ENGINE_MOUSE_X] <= ($iButtonX + $iButtonWidth) And _
            $g_tEngine[$ENGINE_MOUSE_Y] >= $iButtonY And $g_tEngine[$ENGINE_MOUSE_Y] <= ($iButtonY + $iButtonHeight))
    Local $iAlphaByte = Int(255 * $fHudAlpha)
    If $iAlphaByte < 0 Then
        $iAlphaByte = 0
    ElseIf $iAlphaByte > 255 Then
        $iAlphaByte = 255
    EndIf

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
    ; Popup d'aide au survol du bouton orange : "Se lever !" (arret maladie) ou
    ; "Aller en cours" affichent l'explication associee. Le cartouche suit la
    ; souris (centre horizontalement, 10px sous le curseur) ; il est mis en cache
    ; (Render_EnsureOffClassTipCache) pour ne pas remesurer/rerendre chaque frame.
    If $bButtonHovered And $fHudAlpha > 0.01 Then
        Local $sTipText = L10n_Get("SkipChrono")
        If $bSickLeave Then
            $sTipText = L10n_Get("HealChrono")
        EndIf
        Render_EnsureOffClassTipCache($sTipText)
        If $g_hOffClassTipBitmap <> 0 Then
            Local $iTipX = $g_tEngine[$ENGINE_MOUSE_X] - Int($g_iOffClassTipW / 2)
            Local $iTipY = $g_tEngine[$ENGINE_MOUSE_Y] + Render_HudScaled(10)
            Local $iTipMaxX = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $g_iOffClassTipW
            If $iTipX < 0 Then
                $iTipX = 0
            ElseIf $iTipX > $iTipMaxX Then
                $iTipX = $iTipMaxX
            EndIf
            Local $iTipMaxY = $g_tEngine[$ENGINE_LOGICAL_HEIGHT] - $g_iOffClassTipH
            If $iTipY > $iTipMaxY Then
                $iTipY = $iTipMaxY
            EndIf
            Render_DrawImageWithAlphaToGraphics($g_tEngine[$ENGINE_LOGICAL_GFX], $g_hOffClassTipBitmap, $iTipX, $iTipY, $g_iOffClassTipW, $g_iOffClassTipH, $fHudAlpha)
        EndIf
    EndIf
EndFunc

Func Render_DrawStaffRoomToGraphics($hGraphics)
    Local $hBG = Render_CreateSolidBrush(0xFF353973)

    _GDIPlus_GraphicsFillRect($hGraphics, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT], $hBG)

    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EARTH, $STAFF_ROOM_RENDER_X + 0, $STAFF_ROOM_RENDER_Y - 6)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_HORLOGE, $STAFF_ROOM_RENDER_X + 215, $STAFF_ROOM_RENDER_Y + 90)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_SALLE_PROF, $STAFF_ROOM_RENDER_X, $STAFF_ROOM_RENDER_Y)
    Render_DrawStaffRoomDoorToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CORBEILLE, $STAFF_ROOM_RENDER_X + 151, $STAFF_ROOM_RENDER_Y + 23)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL, $STAFF_ROOM_RENDER_X + 158, $STAFF_ROOM_RENDER_Y + 9)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DESK_ORDI, $STAFF_ROOM_RENDER_X + 161, $STAFF_ROOM_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DECO_DISTRIBUTEUR, $STAFF_ROOM_RENDER_X + 212, $STAFF_ROOM_RENDER_Y + 37)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_MACHINE_CAFE, $STAFF_ROOM_RENDER_X + 226, $STAFF_ROOM_RENDER_Y + 45)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1_FLIP, $STAFF_ROOM_RENDER_X + 132, $STAFF_ROOM_RENDER_Y + 17)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 118, $STAFF_ROOM_RENDER_Y + 18)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 108, $STAFF_ROOM_RENDER_Y + 22)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLEAU_LIEGE, $STAFF_ROOM_RENDER_X + 84, $STAFF_ROOM_RENDER_Y + 30)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 70, $STAFF_ROOM_RENDER_Y + 43)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 22, $STAFF_ROOM_RENDER_Y + 76)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_DOSSIER_METAL_FLIP, $STAFF_ROOM_RENDER_X + 6, $STAFF_ROOM_RENDER_Y + 74)
    _GDIPlus_BrushDispose($hBG)
EndFunc

; Gobelet en vol apres le cafe (issue #593) : dessine le sprite courant (parmi
; les 4 de gobelet.png) centre sur la position monde du gobelet, a l'echelle
; monde. No-op tant qu'aucun gobelet ne vole. Dessine par-dessus le mobilier et
; James (projectile aerien) dans le pipeline de la salle des profs.
Func Render_DrawStaffRoomCoffeeCup($hGraphics)
    If $hGraphics = 0 Then
        Return
    EndIf
    If Not $g_bStaffRoomCupFlying Then
        Return
    EndIf
    If $g_aAssets[$ASSET_GOBELET] = 0 Then
        Return
    EndIf

    Local $iDstW = $STAFF_ROOM_CUP_FRAME_W * $WORLD_RENDER_SCALE
    Local $iDstH = $STAFF_ROOM_CUP_FRAME_H * $WORLD_RENDER_SCALE
    Local $iScreenX = Render_WorldToScreenX($g_iStaffRoomCupWorldX) - Int($iDstW / 2)
    Local $iScreenY = Render_WorldToScreenY($g_iStaffRoomCupWorldY) - Int($iDstH / 2)
    Local $iSrcX = $g_iStaffRoomCupFrame * $STAFF_ROOM_CUP_FRAME_W

    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$ASSET_GOBELET], _
            $iSrcX, 0, $STAFF_ROOM_CUP_FRAME_W, $STAFF_ROOM_CUP_FRAME_H, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc

; Contenu pur du bloc reunion (chaise, table, BN, copies, chaises metal), SANS
; le glow pulse : builder du calque mobilier (issue #565), appele a la
; reconstruction de la scene statique. L'ordre de dessin est celui d'origine.
Func Render_DrawStaffRoomMeetingBlockToGraphics($hGraphics)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR, $STAFF_ROOM_RENDER_X + 93, $STAFF_ROOM_RENDER_Y + 65)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_CHAIR_FLIP, $STAFF_ROOM_RENDER_X + 139, $STAFF_ROOM_RENDER_Y + 56)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_TABLE_REU, $STAFF_ROOM_RENDER_X + 76, $STAFF_ROOM_RENDER_Y + 65)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_BN, $STAFF_ROOM_RENDER_X + 125, $STAFF_ROOM_RENDER_Y + 56)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59)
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
    Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59, 80)
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59)
EndFunc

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
            Render_DrawSelectableWorldGlowToGraphics($hGraphics, $ASSET_PAPER_1, $STAFF_ROOM_RENDER_X + 109, $STAFF_ROOM_RENDER_Y + 59, $iStaffRoomGlowPulseMs)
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

    ; Bloc non anime : 1 blit du calque mobilier au lieu de ~8 draws par frame
    ; (issue #565). Fallback en dessin direct si le calque n'existe pas.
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
    Local $hBrushPoint = Render_CreateSolidBrush(0xFFFFFFFF)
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
            $g_tScene[$SCENE_PROF_ANIM] = $JAMES_ANIM_COMPUTER)
    Local $bReturningChair = False
    Local $iChairWorldX = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_X
    Local $iChairWorldY = $STAFF_ROOM_SHARE_EXPERIENCE_CHAIR_BASE_Y
    Render_GetStaffRoomShareExperienceChairWorldPosition($iChairWorldX, $iChairWorldY, $bReturningChair)
    If Render_ShouldDrawShareExperienceChairInFrontOfTeacher($SCENE_TYPE_STAFF_ROOM, $bSharingExperience, $bReturningChair) Then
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
; (le meme que James/twinoid : Render_GetSelectedWorldGlowAsset, construit une
; seule fois puis mis en cache, affiche/masque selon le survol). Au clic : il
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
    Local $iIdx = Mod(Int(TimerDiff($g_hStaffRoomEinsteinSayTimer) / $STAFF_ROOM_EINSTEIN_MOUTH_FRAME_MS), $STAFF_ROOM_EINSTEIN_MOUTH_FRAME_COUNT)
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

; Dessine la frame courante de la bulle de sommeil (feuille pre-miroir), ancree
; a la bouche d'Einstein, a l'echelle monde. No-op si asset absent.
Func Render_DrawStaffRoomEinsteinBubble($hGraphics, $iWorldX, $iWorldY)
    If $g_aAssets[$ASSET_EINSTEIN_BUBBLE_FLIP] = 0 Then
        Return
    EndIf

    ; Timeline de l'animation (index de frame 0-based ; duree de maintien en ms) :
    ; 1|150, 2|150, 3|1500, 2|150, 1|500, puis boucle.
    Local $aSeq[5][2] = [[0, 150], [1, 150], [2, 1500], [1, 150], [0, 500]]
    Local $iFrame = 0
    If $g_hStaffRoomEinsteinBubbleFrameTimer <> 0 Then
        Local $iTotalMs = 0
        For $i = 0 To UBound($aSeq) - 1
            $iTotalMs += $aSeq[$i][1]
        Next
        Local $iElapsed = Mod(Int(TimerDiff($g_hStaffRoomEinsteinBubbleFrameTimer)), $iTotalMs)
        Local $iAcc = 0
        For $i = 0 To UBound($aSeq) - 1
            $iAcc += $aSeq[$i][1]
            If $iElapsed < $iAcc Then
                $iFrame = $aSeq[$i][0]
                ExitLoop
            EndIf
        Next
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

; Hitbox d'Einstein (rect du sprite a l'echelle monde), mutualisee entre le clic
; et la suppression du popup "nom" du casier au survol.
Func Scene_IsStaffRoomEinsteinHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EINSTEIN_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EINSTEIN_OFFSET_Y
    ; Pixel-perfect sur la silhouette (issue #721) : plus de survol/clic/glow
    ; sur les coins transparents du sprite. Overlay bouche/clin ignore.
    Return HitTest_PointOnWorldAsset($ASSET_EINSTEIN, $iWorldX, $iWorldY, $iMouseX, $iMouseY)
EndFunc

Func Scene_HandleStaffRoomEinsteinClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoomEinsteinHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf

    ; Deja endormi (on lui a parle) : re-clic = onomatopees de ronflement, sans
    ; redeplacer James ni relancer une replique.
    If StaffRoom_IsEinsteinAsleep() Then
        StaffRoom_SpawnEinsteinSleepNoise()
        Return True
    EndIf

    Return StaffRoom_StartEinsteinSay()
EndFunc

; Dessin d'Einstein : glow de survol (le meme que James/twinoid, cache), sprite de
; base, puis bouche animee par-dessus le visage pendant la replique. Le decor
; statique etant en cache, le glow se dessine par frame dans le calque dynamique.
Func Render_DrawStaffRoomEinstein($hGraphics)
    If $hGraphics = 0 Or $g_aAssets[$ASSET_EINSTEIN] = 0 Then
        Return
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EINSTEIN_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EINSTEIN_OFFSET_Y

    ; Ombre au sol (issue #690), sous le sprite d'Einstein.
    Render_DrawCharacterShadow($hGraphics, _
            Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($ASSET_EINSTEIN) / 2) + $STAFF_ROOM_EINSTEIN_OMBRE_OFFSET_X), _
            Render_WorldToScreenY($iWorldY + Render_GetAssetHeight($ASSET_EINSTEIN) + $STAFF_ROOM_EINSTEIN_OMBRE_OFFSET_Y))

    If $g_iStaffRoomHoverKind = $SR_HIT_EINSTEIN Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($ASSET_EINSTEIN), $ASSET_EINSTEIN, $iWorldX, $iWorldY, 1.0)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EINSTEIN, $iWorldX, $iWorldY)

    ; Yeux fermes : en continu quand il dort (une fois sa bulle de replique
    ; disparue, cf. StaffRoom_IsEinsteinBubbleVisible), sinon clignement periodique
    ; quand il est reveille / en train de parler. Meme mecanique que Peggy (#688).
    Local $bEinsteinEyesClosed = StaffRoom_IsEinsteinBubbleVisible()
    If Not $bEinsteinEyesClosed Then
        StaffRoom_UpdateEinsteinBlink()
        $bEinsteinEyesClosed = $g_bStaffRoomEinsteinBlinking
    EndIf
    If $bEinsteinEyesClosed And $g_aAssets[$ASSET_EINSTEIN_BLINK] <> 0 Then
        Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EINSTEIN_BLINK, $iWorldX + $STAFF_ROOM_EINSTEIN_BLINK_OFFSET_X, $iWorldY + $STAFF_ROOM_EINSTEIN_BLINK_OFFSET_Y)
    EndIf

    If StaffRoom_IsEinsteinSaying() Then
        Local $iMouthAsset = StaffRoom_GetEinsteinMouthAsset()
        If $iMouthAsset >= 0 And $iMouthAsset < UBound($g_aAssets) And $g_aAssets[$iMouthAsset] <> 0 Then
            Render_DrawAssetWorldToGraphics($hGraphics, $iMouthAsset, $iWorldX + $STAFF_ROOM_EINSTEIN_MOUTH_OFFSET_X, $iWorldY + $STAFF_ROOM_EINSTEIN_MOUTH_OFFSET_Y)
        EndIf
    ElseIf StaffRoom_IsEinsteinBubbleVisible() Then
        Render_DrawStaffRoomEinsteinBubble($hGraphics, $iWorldX, $iWorldY)
    EndIf
EndFunc

; Bulle de replique d'Einstein, ancree au-dessus de sa tete (meme cartouche que
; les bulles SAY de James / des assistants). Overlay hors calque, dessine apres
; James dans le pipeline de la salle des profs.
Func Render_DrawStaffRoomEinsteinSayBubble($hGfx)
    If $hGfx = 0 Or Not Scene_IsStaffRoom() Then
        Return
    EndIf
    If Not StaffRoom_IsEinsteinSaying() Then
        Return
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EINSTEIN_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EINSTEIN_OFFSET_Y
    Local $iAnchorX = Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($ASSET_EINSTEIN) / 2))
    Local $iAnchorY = Render_WorldToScreenY($iWorldY)
    Render_DrawSimpleHelperPopupToGraphics($hGfx, $iAnchorX, $iAnchorY - 4, $g_sStaffRoomEinsteinSayText, _
            $TCS_SAY_BG_COLOR, True, $TCS_SAY_BORDER_COLOR, True, $TCS_SAY_TEXT_COLOR, 2)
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
; Au survol : glow (le meme que James/twinoid : Render_GetSelectedWorldGlowAsset,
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
; Clignement : phase courante (attente ou clin en cours) chronometree.
Global $g_hStaffRoomPeggyBlinkTimer = 0
Global $g_bStaffRoomPeggyBlinking = False
Global $g_iStaffRoomPeggyBlinkNextMs = 0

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
; (issue #688). True => James devant Peggy (Peggy dessinee AVANT James, en couche
; arriere) ; False => Peggy devant James (dessinee APRES la couche avant du bloc).
Func Render_IsTeacherInFrontOfPeggy()
    Render_EnsureTeacherSortCache()
    Local $iFeetX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_PEGGY_OFFSET_X + Int($STAFF_ROOM_PEGGY_FRAME_W / 2)
    Local $iFeetY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_PEGGY_OFFSET_Y + $STAFF_ROOM_PEGGY_FRAME_H
    Return (Render_CompareGroundSegments( _
            $g_iTeacherSortCacheSegment[0], $g_iTeacherSortCacheSegment[1], $g_iTeacherSortCacheSegment[2], $g_iTeacherSortCacheSegment[3], _
            $iFeetX - 5, $iFeetY, $iFeetX + 7, $iFeetY) >= 0)
EndFunc

; James est-il venu parler a Peggy ? Vrai pendant sa replique, ou tant qu'il se
; tient assez pres d'elle (il vient de la rejoindre). Sinon Peggy reste flippee.
Func StaffRoom_IsTeacherTalkingToPeggy()
    If StaffRoom_IsPeggySaying() Then
        Return True
    EndIf
    Local $iFeetX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_PEGGY_OFFSET_X + Int($STAFF_ROOM_PEGGY_FRAME_W / 2)
    Local $iFeetY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_PEGGY_OFFSET_Y + $STAFF_ROOM_PEGGY_FRAME_H
    Local $iDx = Int($g_tScene[$SCENE_PROF_X]) - $iFeetX
    Local $iDy = Int($g_tScene[$SCENE_PROF_Y]) - $iFeetY
    Return (($iDx * $iDx + $iDy * $iDy) <= $STAFF_ROOM_PEGGY_TALK_DISTANCE * $STAFF_ROOM_PEGGY_TALK_DISTANCE)
EndFunc

; Dessine une feuille de sprites (frame $iFrame) a l'echelle monde, ancree a la
; position monde donnee. Mutualise le dessin de la bouche et du clin.
Func Render_DrawStaffRoomPeggySheetFrame($hGraphics, $iAsset, $iFrame, $iFrameW, $iFrameH, $iWorldX, $iWorldY)
    If $iAsset < 0 Or $iAsset >= UBound($g_aAssets) Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iScreenX = Render_WorldToScreenX($iWorldX)
    Local $iScreenY = Render_WorldToScreenY($iWorldY)
    Local $iDstW = $iFrameW * $WORLD_RENDER_SCALE
    Local $iDstH = $iFrameH * $WORLD_RENDER_SCALE
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], _
            $iFrame * $iFrameW, 0, $iFrameW, $iFrameH, _
            $iScreenX, $iScreenY, $iDstW, $iDstH)
EndFunc

; Dessin de Peggy : glow de survol (cache, le meme que James/twinoid), sprite de
; base, puis bouche animee pendant la replique et clin par-dessus le visage. Le
; decor statique etant en cache, le glow se dessine par frame dans le calque
; dynamique. Fait aussi avancer le cycle de clignement.
Func Render_DrawStaffRoomPeggy($hGraphics)
    If $hGraphics = 0 Or $g_aAssets[$ASSET_PEGGY] = 0 Then
        Return
    EndIf

    StaffRoom_UpdatePeggyBlink()

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_PEGGY_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_PEGGY_OFFSET_Y

    ; Peggy est flippee par defaut ; a l'endroit quand James vient lui parler. La
    ; bouche ne s'anime que pendant la replique (donc toujours a l'endroit) et le
    ; clin, centre sur le visage, est symetrique : leurs offsets restent valables.
    Local $iBaseAsset = ($g_aAssets[$ASSET_PEGGY_FLIP] <> 0 And Not StaffRoom_IsTeacherTalkingToPeggy()) ? $ASSET_PEGGY_FLIP : $ASSET_PEGGY

    ; Ombre au sol (issue #690), sous le sprite de Peggy.
    Render_DrawCharacterShadow($hGraphics, _
            Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($iBaseAsset) / 2) + $STAFF_ROOM_PEGGY_OMBRE_OFFSET_X), _
            Render_WorldToScreenY($iWorldY + Render_GetAssetHeight($iBaseAsset) + $STAFF_ROOM_PEGGY_OMBRE_OFFSET_Y))

    If $g_iStaffRoomHoverKind = $SR_HIT_PEGGY Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($iBaseAsset), $iBaseAsset, $iWorldX, $iWorldY, 1.0)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $iBaseAsset, $iWorldX, $iWorldY)

    If StaffRoom_IsPeggySaying() Then
        Local $iMouthFrame = Mod(Int(TimerDiff($g_hStaffRoomPeggySayTimer) / $STAFF_ROOM_PEGGY_MOUTH_FRAME_MS), $STAFF_ROOM_PEGGY_MOUTH_FRAME_COUNT)
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_PEGGY_MOUTH, $iMouthFrame, _
                $STAFF_ROOM_PEGGY_MOUTH_FRAME_W, $STAFF_ROOM_PEGGY_MOUTH_FRAME_H, _
                $iWorldX + $STAFF_ROOM_PEGGY_MOUTH_OFFSET_X, $iWorldY + $STAFF_ROOM_PEGGY_MOUTH_OFFSET_Y)
    EndIf

    If $g_bStaffRoomPeggyBlinking Then
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_PEGGY_BLINK, 0, _
                $STAFF_ROOM_PEGGY_BLINK_FRAME_W, $STAFF_ROOM_PEGGY_BLINK_FRAME_H, _
                $iWorldX + $STAFF_ROOM_PEGGY_BLINK_OFFSET_X, $iWorldY + $STAFF_ROOM_PEGGY_BLINK_OFFSET_Y)
    EndIf
EndFunc

; Hitbox de Peggy (rect du sprite a l'echelle monde), mutualisee entre le clic,
; le popup "nom" au survol et la suppression du popup decor.
Func Scene_IsStaffRoomPeggyHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_PEGGY_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_PEGGY_OFFSET_Y
    ; Pixel-perfect (issue #721) sur l'asset REELLEMENT dessine : Peggy est
    ; flippee par defaut (vrai bitmap miroir -> lecture directe), a l'endroit
    ; quand James lui parle. Meme selection de base que Render_DrawStaffRoomPeggy.
    Local $iBaseAsset = ($g_aAssets[$ASSET_PEGGY_FLIP] <> 0 And Not StaffRoom_IsTeacherTalkingToPeggy()) ? $ASSET_PEGGY_FLIP : $ASSET_PEGGY
    Return HitTest_PointOnWorldAsset($iBaseAsset, $iWorldX, $iWorldY, $iMouseX, $iMouseY)
EndFunc

Func Scene_HandleStaffRoomPeggyClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoomPeggyHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf
    Return StaffRoom_StartPeggySay()
EndFunc

; Bulle de replique de Peggy, ancree au-dessus de sa tete (meme cartouche que les
; bulles SAY de James / des assistants). Overlay hors calque, dessine apres James
; dans le pipeline de la salle des profs.
Func Render_DrawStaffRoomPeggySayBubble($hGfx)
    If $hGfx = 0 Or Not Scene_IsStaffRoom() Then
        Return
    EndIf
    If Not StaffRoom_IsPeggySaying() Then
        Return
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_PEGGY_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_PEGGY_OFFSET_Y
    Local $iAnchorX = Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($ASSET_PEGGY) / 2))
    Local $iAnchorY = Render_WorldToScreenY($iWorldY)
    Render_DrawSimpleHelperPopupToGraphics($hGfx, $iAnchorX, $iAnchorY - 4, $g_sStaffRoomPeggySayText, _
            $TCS_SAY_BG_COLOR, True, $TCS_SAY_BORDER_COLOR, True, $TCS_SAY_TEXT_COLOR, 2)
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
; eddy_prof.png (sprite unique 28x26). Au survol : glow (le meme que James/twinoid :
; Render_GetSelectedWorldGlowAsset, construit une seule fois puis mis en cache,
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
; Offsets de l'ombre generique d'Eddy (issue #690), relatifs au bas-centre de son
; sprite.
Global Const $STAFF_ROOM_EDDY_OMBRE_OFFSET_X = 0
Global Const $STAFF_ROOM_EDDY_OMBRE_OFFSET_Y = 0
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
    __StaffRoomAddDecorCand($aCand, $iRow, 5) ; dossier 70,43
    __StaffRoomAddDecorCand($aCand, $iRow, 6) ; dossier 6,74
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_COPIES, $ASSET_PAPER_1, $iRX + 109, $iRY + 59, False) ; copies (bloc reunion)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_COMPUTER, $ASSET_ORDI, $iRX + 166, $iRY + 18, False) ; ordi (partager experience)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_COUCH, $ASSET_CANAPE3_FLIP, $iRX + 39, $iRY + 54, True) ; canape (repos)
    __StaffRoomAddDecorCand($aCand, $iRow, 7) ; casier jaune 31,61 (devant le canape)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_EINSTEIN, $ASSET_EINSTEIN, $iRX + $STAFF_ROOM_EINSTEIN_OFFSET_X, $iRY + $STAFF_ROOM_EINSTEIN_OFFSET_Y, True)
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_EDDY, $ASSET_EDDY, $iRX + $STAFF_ROOM_EDDY_OFFSET_X, $iRY + $STAFF_ROOM_EDDY_OFFSET_Y, True)
    Local $iPeggyAsset = ($g_aAssets[$ASSET_PEGGY_FLIP] <> 0 And Not StaffRoom_IsTeacherTalkingToPeggy()) ? $ASSET_PEGGY_FLIP : $ASSET_PEGGY
    __StaffRoomAddHitCand($aCand, $iRow, $SR_HIT_PEGGY, $iPeggyAsset, $iRX + $STAFF_ROOM_PEGGY_OFFSET_X, $iRY + $STAFF_ROOM_PEGGY_OFFSET_Y, True)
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

; Dessin d'Eddy : glow de survol (cache, le meme que James/twinoid), sprite de
; base, puis bouche animee pendant la replique. Le decor statique etant en cache,
; le glow se dessine par frame dans le calque dynamique.
Func Render_DrawStaffRoomEddy($hGraphics)
    If $hGraphics = 0 Or $g_aAssets[$ASSET_EDDY] = 0 Then
        Return
    EndIf

    StaffRoom_UpdateEddyBlink()

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EDDY_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EDDY_OFFSET_Y

    ; Ombre au sol (issue #690), sous le sprite d'Eddy.
    Render_DrawCharacterShadow($hGraphics, _
            Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($ASSET_EDDY) / 2) + $STAFF_ROOM_EDDY_OMBRE_OFFSET_X), _
            Render_WorldToScreenY($iWorldY + Render_GetAssetHeight($ASSET_EDDY) + $STAFF_ROOM_EDDY_OMBRE_OFFSET_Y))

    If $g_iStaffRoomHoverKind = $SR_HIT_EDDY Then
        Render_DrawWorldGlowBitmapToGraphics($hGraphics, Render_GetSelectedWorldGlowAsset($ASSET_EDDY), $ASSET_EDDY, $iWorldX, $iWorldY, 1.0)
    EndIf
    Render_DrawAssetWorldToGraphics($hGraphics, $ASSET_EDDY, $iWorldX, $iWorldY)

    If StaffRoom_IsEddySaying() Then
        Local $iMouthFrame = Mod(Int(TimerDiff($g_hStaffRoomEddySayTimer) / $STAFF_ROOM_EDDY_MOUTH_FRAME_MS), $STAFF_ROOM_EDDY_MOUTH_FRAME_COUNT)
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_EDDY_MOUTH, $iMouthFrame, _
                $STAFF_ROOM_EDDY_MOUTH_FRAME_W, $STAFF_ROOM_EDDY_MOUTH_FRAME_H, _
                $iWorldX + $STAFF_ROOM_EDDY_MOUTH_OFFSET_X, $iWorldY + $STAFF_ROOM_EDDY_MOUTH_OFFSET_Y)
    EndIf

    If $g_bStaffRoomEddyBlinking Then
        Render_DrawStaffRoomPeggySheetFrame($hGraphics, $ASSET_EDDY_BLINK, 0, _
                $STAFF_ROOM_EDDY_BLINK_FRAME_W, $STAFF_ROOM_EDDY_BLINK_FRAME_H, _
                $iWorldX + $STAFF_ROOM_EDDY_BLINK_OFFSET_X, $iWorldY + $STAFF_ROOM_EDDY_BLINK_OFFSET_Y)
    EndIf
EndFunc

; Hitbox d'Eddy (rect du sprite a l'echelle monde), mutualisee entre le clic, le
; popup "nom" au survol et la suppression du popup decor.
Func Scene_IsStaffRoomEddyHovered($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoom() Then
        Return False
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EDDY_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EDDY_OFFSET_Y
    ; Pixel-perfect sur la silhouette (issue #721). Overlay bouche/clin ignore.
    Return HitTest_PointOnWorldAsset($ASSET_EDDY, $iWorldX, $iWorldY, $iMouseX, $iMouseY)
EndFunc

Func Scene_HandleStaffRoomEddyClick($iMouseX, $iMouseY)
    If Not Scene_IsStaffRoomEddyHovered($iMouseX, $iMouseY) Then
        Return False
    EndIf
    Return StaffRoom_StartEddySay()
EndFunc

; Bulle de replique d'Eddy, ancree au-dessus de sa tete (meme cartouche que les
; bulles SAY de James / des assistants). Overlay hors calque, dessine apres James
; dans le pipeline de la salle des profs.
Func Render_DrawStaffRoomEddySayBubble($hGfx)
    If $hGfx = 0 Or Not Scene_IsStaffRoom() Then
        Return
    EndIf
    If Not StaffRoom_IsEddySaying() Then
        Return
    EndIf

    Local $iWorldX = $STAFF_ROOM_RENDER_X + $STAFF_ROOM_EDDY_OFFSET_X
    Local $iWorldY = $STAFF_ROOM_RENDER_Y + $STAFF_ROOM_EDDY_OFFSET_Y
    Local $iAnchorX = Render_WorldToScreenX($iWorldX + Int(Render_GetAssetWidth($ASSET_EDDY) / 2))
    Local $iAnchorY = Render_WorldToScreenY($iWorldY)
    Render_DrawSimpleHelperPopupToGraphics($hGfx, $iAnchorX, $iAnchorY - 4, $g_sStaffRoomEddySayText, _
            $TCS_SAY_BG_COLOR, True, $TCS_SAY_BORDER_COLOR, True, $TCS_SAY_TEXT_COLOR, 2)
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
