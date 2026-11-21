#include-once

; ============================================================================
; Cadeaux de Noel hors-ligne (issue #1271)
; ----------------------------------------------------------------------------
; Regles : XmasGiftRules.au3. Ici, le stock du joueur et son cablage :
;   - gain : Mission_ValidateAndGoHome, seul point de cloture d'une mission
;     terminee (un cadeau pendant Noel, Xmas_IsActive) ; le recap « Mission
;     accomplie ! » l'annonce, et le bouton est surligne au retour a la maison ;
;   - bouton : « Ouvrir un cadeau » (skills 84 / 85, salle des profs / maison)
;     est present tant qu'il reste un cadeau (condition `has_xmas_gift` de
;     skill_availability). Il prend place dans la rangee basse hors classe,
;     apres « Changer les assistants » (priorite -30 de l'original, apres -20),
;     avec le nombre de cadeaux sur l'icone, comme les objets ;
;   - ouverture (issue #1390) : une categorie tiree parmi trois, puis un lot
;     de cette categorie (XmasGiftRules) : de l'XP, un objet de la barre, ou un
;     objet de collection de Noel debloque avec ses points d'assistant comme un
;     objet ramasse. Le message modal annonce la categorie, le nom et l'icone
;     (taille native).
; Le stock est persiste dans save.teacher (colonne xmas_gifts).
; ============================================================================

Global $g_iXmasGiftStock = 0

Func XmasGift_GetStock()
    Return $g_iXmasGiftStock
EndFunc

; Chargement de la sauvegarde.
Func XmasGift_SetStock($iStock)
    $g_iXmasGiftStock = XmasGiftRules_Normalize($iStock)
    XmasGift_InvalidateCaches()
EndFunc

; La main hors classe (presence du bouton) et le HUD (compteur) suivent le stock.
Func XmasGift_InvalidateCaches()
    Skills_InvalidateVisibilityCache()
    Render_InvalidateHudCache()
EndFunc

; Cadeaux que rapporte la mission en train d'etre close (affiches au recap).
Func XmasGift_GetMissionReward()
    Return XmasGiftRules_GiftsForMission(Xmas_IsActive())
EndFunc

; Mission terminee : le cadeau eventuel rejoint le stock. Appele une seule fois
; par mission (Mission_ValidateAndGoHome) ; la sauvegarde complete qui suit
; l'enregistre. Renvoie le nombre de cadeaux gagnes.
Func XmasGift_GrantForMission()
    Local $iGained = XmasGift_GetMissionReward()
    If $iGained <= 0 Then Return 0
    $g_iXmasGiftStock = XmasGiftRules_StockAfterMission($g_iXmasGiftStock, True)
    XmasGift_InvalidateCaches()
    Log_Info("Cadeau de Noel gagne : " & $g_iXmasGiftStock & " en stock")
    Return $iGained
EndFunc

; Skill « Ouvrir un cadeau » du lieu courant, -1 s'il n'est pas disponible (pas
; de cadeau, ou hors salle des profs / maison).
Func XmasGift_GetSkillId()
    If Not Scene_IsRestRoom() Then Return -1
    Return Skills_GetOffClassSkillIdByLogicKey("offclass_open_gift")
EndFunc

; Slot d'action du bouton, -1 s'il n'est pas affiche : apres les assistants
; proposes et le bouton « Changer les assistants » s'il y en a un. En arret
; maladie, la rangee n'a aucun slot d'action (Hud_GetActionSlotCount).
Func XmasGift_GetSlotIndex()
    If Mission_IsCurrentSceneSickLeave() Then Return -1
    If XmasGift_GetSkillId() < 0 Then Return -1
    Local $iIndex = UBound($g_aStaffRoomAssistantSlots)
    If StaffRoom_GetRerollSlotIndex() >= 0 Then $iIndex += 1
    Return $iIndex
EndFunc

Func XmasGift_IsSlot($iSlotIndex)
    Return ($iSlotIndex >= 0 And $iSlotIndex = XmasGift_GetSlotIndex())
EndFunc

; Retour a la maison apres une mission qui a rapporte un cadeau : le bouton est
; surligne (halo de l'objet livre, HudItemHighlight) jusqu'a son survol.
Func XmasGift_HighlightButton()
    ; La main hors classe du nouveau lieu n'est peut-etre pas encore construite
    ; dans cette frame (garde par frame de Skills_RefreshVisibilityCache).
    Skills_InvalidateVisibilityCache()
    Local $iSlot = XmasGift_GetSlotIndex()
    If $iSlot >= 0 Then HudItemHighlight_Set($iSlot, $HUD_SLOT_ACTION)
EndFunc

; Ouvre un cadeau (issue #1390) : une categorie tiree a chances egales, puis un
; lot de cette categorie, credite tout de suite ; le message modal annonce la
; categorie, le nom du lot et son icone.
Func XmasGift_Open()
    If Not XmasGiftRules_CanOpen($g_iXmasGiftStock) Then Return False

    ; Le halo du bouton tombe a son ouverture (le bouton peut disparaitre).
    Local $iSlot = XmasGift_GetSlotIndex()
    If $iSlot >= 0 And HudItemHighlight_IsOn($iSlot, $HUD_SLOT_ACTION) Then HudItemHighlight_Clear()

    $g_iXmasGiftStock = XmasGiftRules_StockAfterOpen($g_iXmasGiftStock)

    Local $iKind = XmasGiftRules_DrawKind(Random())
    Local $sName = "", $hIcon = 0
    ; Catalogue sans objet de Noel : le cadeau donne de l'XP a la place.
    If $iKind = $XMAS_GIFT_KIND_COLLECTION And Not XmasGift_GrantCollectionItem($sName, $hIcon) Then $iKind = $XMAS_GIFT_KIND_XP
    Switch $iKind
        Case $XMAS_GIFT_KIND_ITEM
            XmasGift_GrantItem(XmasGiftRules_DrawItemSlot(Random()), $sName, $hIcon)
        Case $XMAS_GIFT_KIND_XP
            XmasGift_GrantXp(XmasGiftRules_DrawXp(Random()), $sName, $hIcon)
    EndSwitch

    ; Persiste tout de suite (stock, XP, objets, points gagnes) ; l'objet de
    ; collection, lui, est deja enregistre par CollectionItems_Unlock.
    If $g_hSaveDb <> 0 Then Save_SaveTeacherState()
    XmasGift_InvalidateCaches()
    Log_Info("Cadeau de Noel ouvert : categorie " & $iKind & " (" & $sName & "), " & $g_iXmasGiftStock & " en stock")

    Local $mParams[]
    $mParams["kind"] = L10n_Get(XmasGiftRules_KindLabelKey($iKind))
    $mParams["name"] = $sName
    MessageOverlay_Show(HtmlText_ToColorMarkup(L10n_Get("XmasGift_Opened", $mParams), "[0xAFBAC7]", "[0xFFFFFF]"), "", $hIcon)
    Return True
EndFunc

; Objet de collection de Noel tire au poids de sa rarete : debloque, ses points
; d'assistant (rarete + 1) sont credites comme pour un objet ramasse
; (ClassroomObject_CbGrab). False si le catalogue n'en a aucun.
Func XmasGift_GrantCollectionItem(ByRef $sName, ByRef $hIcon)
    Local $iItem = CollectionItems_DrawXmasGift()
    If $iItem < 0 Then Return False
    CollectionItems_Unlock($iItem)
    AssistantUnlock_AddPoints(CollectionItems_GetConfiscationPoints($iItem))
    $sName = CollectionItems_GetNameById($iItem)
    $hIcon = CollectionItems_GetImageById($iItem)
    Return True
EndFunc

; Objet de la barre ($iItemSlot : Batoit, Eponge, Twinoide). Le Batoit est celui
; du niveau de James (Teacher_GetDrinkType, via la definition active). La case
; est surlignee comme apres une livraison.
Func XmasGift_GrantItem($iItemSlot, ByRef $sName, ByRef $hIcon)
    Scene_SetProfItemCount($iItemSlot, Scene_GetProfItemCount($iItemSlot) + 1)
    HudItemHighlight_Set($iItemSlot)
    Render_InvalidateHudCache()
    $sName = Items_GetPopupNameByHudIndex($iItemSlot)
    $hIcon = $g_aAssets[XmasGift_GetItemAsset($iItemSlot)]
EndFunc

; Icone de la barre d'objets pour une case (meme table que le HUD).
Func XmasGift_GetItemAsset($iItemSlot)
    Switch Int($iItemSlot)
        Case 1
            Return $ASSET_HUD_ITEM_EPONGE
        Case 2
            Return $ASSET_HUD_ITEM_TWINOIDE
    EndSwitch
    Return Teacher_GetDrinkHudAsset()
EndFunc

; XP d'un cadeau, sans le bonus de Noel (seule l'XP de fin de mission en a un).
Func XmasGift_GrantXp($iXp, ByRef $sName, ByRef $hIcon)
    Teacher_AddExperience($iXp, False)
    $sName = L10n_Get("XmasGift_XpName", __L10n_P("xp", $iXp))
    $hIcon = $g_aAssets[$ASSET_WWW_ICON_SMALL_XP]
EndFunc

; Clic sur le bouton de la rangee basse. Le clic est toujours consomme.
Func XmasGift_HandleSlotClick()
    ; Une action en attente de cible est abandonnee.
    Hud_ClearSelection()
    XmasGift_Open()
    Return True
EndFunc
