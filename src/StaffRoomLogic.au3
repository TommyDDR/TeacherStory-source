#include-once

; Logique de la salle des profs (issue #511) : chrono, tirage/selection des
; assistants, assets, slots. Fonctions StaffRoom_* extraites de main.au3 sans
; modification ; distinctes du rendu (RenderStaffRoom). Globals/constantes
; restent declares dans main.au3 et sont vus au runtime.

; === Eddy ou Peggy (issue #1200) ===========================================
; Manager.hx l. 2358 : a l'arrivee, 50 % Eddy s'il n'est pas propose comme
; assistant, sinon 50 % Peggy si elle ne l'est pas (LightRules_StaffRoomResident).
; Au plus l'un des deux, parfois aucun. Tire une fois par passage, d'apres les
; assistants proposes a l'arrivee : changer les assistants ne le refait pas.

; Index du roster (StaffRoom_GetAssistantNameByRosterIndex).
Global Const $STAFF_ROOM_ROSTER_EDDY = 1
Global Const $STAFF_ROOM_ROSTER_PEGGY = 4
; $STAFF_RESIDENT_*, -1 = pas encore tire (partie rechargee en salle des profs).
Global $g_iStaffRoomResident = -1
; Place de Peggy parmi les cinq de l'original (LightRules_PeggyPos, issue
; #1286), tiree avec le resident. -1 = pas encore tiree.
Global $g_iStaffRoomPeggyPos = -1

; Vrai si l'assistant $iRosterIndex est propose.
Func StaffRoom_IsAssistantOffered($iRosterIndex)
    For $i = 0 To UBound($g_aStaffRoomAssistantSlots) - 1
        If Int($g_aStaffRoomAssistantSlots[$i]) = Int($iRosterIndex) Then Return True
    Next
    Return False
EndFunc

; Tirage de l'arrivee, apres celui des assistants proposes.
Func StaffRoom_RollResident()
    ; Graine du cours (issue #1313) : meme resident et meme place de Peggy pour
    ; tout l'inter-cours, rechargement compris.
    Local $iRoll1 = 0, $iRoll2 = 0, $iPeggyPos = 0
    LightRules_StaffRoomDraws(LightRules_StaffRoomSeed($g_tMission[$MISSION_ID], $g_tMission[$MISSION_COURSES_ELAPSED]), _
            $iRoll1, $iRoll2, $iPeggyPos)
    $g_iStaffRoomResident = LightRules_StaffRoomResident($iRoll1, $iRoll2, _
            StaffRoom_IsAssistantOffered($STAFF_ROOM_ROSTER_EDDY), StaffRoom_IsAssistantOffered($STAFF_ROOM_ROSTER_PEGGY))
    $g_iStaffRoomPeggyPos = $iPeggyPos
    ; La case de Peggy ne bloque que si elle est la (NavRoom_Build).
    NavClass_Invalidate()
EndFunc

; Place de Peggy pour ce passage en salle des profs (0..4).
Func StaffRoom_GetPeggyPos()
    If $g_iStaffRoomPeggyPos < 0 Then StaffRoom_RollResident()
    Return $g_iStaffRoomPeggyPos
EndFunc

; Case de Peggy et sens (« f » de l'original).
Func StaffRoom_GetPeggyCell(ByRef $iCx, ByRef $iCy, ByRef $bFlip)
    LightRules_PeggyPos(StaffRoom_GetPeggyPos(), $iCx, $iCy, $bFlip)
EndFunc

Func StaffRoom_GetResident()
    If $g_iStaffRoomResident < 0 Then StaffRoom_RollResident()
    Return $g_iStaffRoomResident
EndFunc

Func StaffRoom_IsEddyPresent()
    Return (StaffRoom_GetResident() = $STAFF_RESIDENT_EDDY)
EndFunc

Func StaffRoom_IsPeggyPresent()
    Return (StaffRoom_GetResident() = $STAFF_RESIDENT_PEGGY)
EndFunc

Func StaffRoom_StartChrono()
    $g_sStaffRoomDeadline = _DateAdd("h", $STAFF_ROOM_CHRONO_DURATION_HOURS, _NowCalc())
EndFunc

Func StaffRoom_GetRemainingSeconds()
    If $g_sStaffRoomDeadline = "" Then
        Return 0
    EndIf

    Local $iRemaining = _DateDiff("s", _NowCalc(), $g_sStaffRoomDeadline)
    If $iRemaining < 0 Then
        $iRemaining = 0
    EndIf
    Return $iRemaining
EndFunc

; Heure de fin du chrono au format « HH:MM » (DateTools.format(d, "%H:%M") de
; l'original, Manager.hx l. 686), pour l'infobulle ChronoTip (issue #1321).
; "" sans echeance lisible.
Func StaffRoom_FormatDeadlineHourMinute()
    Local $aMatch = StringRegExp($g_sStaffRoomDeadline, "^\d{4}/\d{2}/\d{2} (\d{2}:\d{2})", 1)
    If Not IsArray($aMatch) Then
        Return ""
    EndIf
    Return $aMatch[0]
EndFunc

Func StaffRoom_HasActiveChrono()
    Return ($g_sStaffRoomDeadline <> "" And StaffRoom_GetRemainingSeconds() > 0)
EndFunc

; Chrono demarre et arrive a 0 (issue #1461).
Func StaffRoom_IsChronoExpired()
    Return RestChronoRules_IsExpired($g_sStaffRoomDeadline, StaffRoom_GetRemainingSeconds())
EndFunc

Func StaffRoom_EnsureChronoStarted()
    If Not StaffRoom_HasActiveChrono() Then
        StaffRoom_StartChrono()
    EndIf
EndFunc

Func StaffRoom_GetAssistantAsset($iSlotIndex)
    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aStaffRoomAssistantSlots) Then
        Return -1
    EndIf

    Local $iAssistantIndex = $g_aStaffRoomAssistantSlots[$iSlotIndex]
    Return Teacher_GetAssistantAssetByRosterIndex($iAssistantIndex)
EndFunc

Func StaffRoom_GetAssistantNameByRosterIndex($iAssistantIndex)
    Local $aAssistantNames[8] = ["Dwayne", "Eddy", "Muzot", "Nuke", "Peggy", "Sherlock", "Tippex", "Tizoc"]
    If $iAssistantIndex < 0 Or $iAssistantIndex >= UBound($aAssistantNames) Then
        Return ""
    EndIf

    Return $aAssistantNames[$iAssistantIndex]
EndFunc

Func StaffRoom_HasAssistantInSlot($iSlotIndex)
    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aStaffRoomAssistantSlots) Then
        Return False
    EndIf

    Local $iAssistantIndex = Int($g_aStaffRoomAssistantSlots[$iSlotIndex])
    Return ($iAssistantIndex >= 0 And $iAssistantIndex < 8)
EndFunc

; extra_assistant : nombre d'assistants proposes en inter-cours (2 de base,
; +1 par niveau du passif), plafonne a la taille du roster (8).
Func StaffRoom_GetDesiredAssistantCount()
    Local $iCount = 2 + SkillChoice_GetPassiveTotal("extra_assistant")
    If $iCount < 2 Then $iCount = 2
    If $iCount > 8 Then $iCount = 8
    ; Plafonne au nombre d'assistants debloques (issue #367) : on ne propose
    ; jamais plus d'assistants que ceux disponibles (0 si aucun debloque).
    Local $iUnlocked = AssistantUnlock_GetUnlockedCount()
    If $iCount > $iUnlocked Then $iCount = $iUnlocked
    Return $iCount
EndFunc

; Tirage d'arrivee en inter-cours. Le nouveau tirage demande par le joueur, lui,
; passe par StaffRoom_RerollAssistantOffers.
Func StaffRoom_RollAssistantOffers()
    Local $iCount = StaffRoom_GetDesiredAssistantCount()
    ReDim $g_aStaffRoomAssistantSlots[$iCount]

    ; Tirage sans remise de $iCount assistants distincts parmi ceux debloques.
    Local $aPool = AssistantUnlock_GetUnlockedRoster()
    Local $iPoolSize = UBound($aPool)
    For $i = 0 To $iCount - 1
        Local $iPick = Random($i, $iPoolSize - 1, 1)
        Local $iTmp = $aPool[$i]
        $aPool[$i] = $aPool[$iPick]
        $aPool[$iPick] = $iTmp
        $g_aStaffRoomAssistantSlots[$i] = $aPool[$i]
    Next

    ; Le choix d'assistant n'est PAS remis a -1 ici : il l'est a la sortie d'un
    ; cours (Scene_SetActiveScene). Ainsi un assistant invoque en inter-cours
    ; puis « perdu » par une fin de mission via corriger les copies (transition
    ; offclass -> hub, sans cours joue) est reporte au 1er cours de la mission
    ; suivante (US #624).
    Render_InvalidateAllCaches()
    Return True
EndFunc

; === Assistants payants (issue #1198) ========================================
; Engager un assistant et changer les assistants proposes coutent du budget
; (BudgetRules.au3). Les deux passent par la popup d'achat ancree a James
; (BuyPopup.au3) ; le budget n'est debite qu'une fois l'action faite. Une fois un
; assistant engage, il n'y a plus rien a acheter jusqu'au cours suivant.

; Vrai si au moins un assistant est propose.
Func StaffRoom_HasAssistantOffers()
    For $i = 0 To UBound($g_aStaffRoomAssistantSlots) - 1
        If StaffRoom_HasAssistantInSlot($i) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Slot d'action du bouton « Changer les assistants » : le dernier de la rangee,
; juste apres les assistants proposes. -1 quand aucun assistant n'est propose
; (il n'y aurait rien a changer).
Func StaffRoom_GetRerollSlotIndex()
    If Not StaffRoom_HasAssistantOffers() Then
        Return -1
    EndIf
    Return UBound($g_aStaffRoomAssistantSlots)
EndFunc

Func StaffRoom_IsRerollSlot($iSlotIndex)
    Return ($iSlotIndex >= 0 And $iSlotIndex = StaffRoom_GetRerollSlotIndex())
EndFunc

; Skill « Changer les assistants » du lieu courant (salle des profs ou maison),
; ou -1 : il porte le nom et la description affiches au survol du bouton.
Func StaffRoom_GetRerollSkillId()
    Return Skills_GetOffClassSkillIdByLogicKey("offclass_change_assistants")
EndFunc

; Clic sur un slot d'action de la rangee basse, hors classe : un assistant
; propose, le bouton « Changer les assistants » ou « Ouvrir un cadeau ».
; Renvoie True si le clic est consomme.
Func StaffRoom_HandleActionSlotClick($iSlotIndex)
    ; « Ouvrir un cadeau » (issue #1271), assistant engage ou non.
    If XmasGift_IsSlot($iSlotIndex) Then
        Return XmasGift_HandleSlotClick()
    EndIf
    Local $bReroll = StaffRoom_IsRerollSlot($iSlotIndex)
    If Not $bReroll And Not StaffRoom_HasAssistantInSlot($iSlotIndex) Then
        Return False
    EndIf

    ; Un assistant est deja engage : plus rien ne s'achete, le clic reste sans
    ; effet (il est consomme, pour ne pas tomber sur le decor derriere le HUD).
    If $g_iStaffRoomSelectedAssistant >= 0 Then
        Return True
    EndIf

    ; Une action en attente de cible est abandonnee avant d'ouvrir la popup.
    Hud_ClearSelection()
    If $bReroll Then
        Return BuyPopup_OpenRerollHelpers()
    EndIf
    Return BuyPopup_OpenChooseHelper($iSlotIndex)
EndFunc

; Engage l'assistant du slot $iSlotIndex contre du budget. Budget insuffisant :
; refus avec le message d'erreur, rien n'est debite.
Func StaffRoom_HireAssistantSlot($iSlotIndex)
    If Not Scene_IsRestRoom() Then
        Return False
    EndIf
    If Not StaffRoom_HasAssistantInSlot($iSlotIndex) Or $g_iStaffRoomSelectedAssistant >= 0 Then
        Return False
    EndIf

    If Not BudgetRules_CanAfford(Int($g_tScene[$SCENE_PROF_BUDGET]), $BUDGET_COST_CHOOSE_HELPER) Then
        ErrorOverlay_Show("_Err_NotEnoughMoney")
        Return False
    EndIf
    If Not StaffRoom_SelectAssistantSlot($iSlotIndex) Then
        Return False
    EndIf

    Budget_Spend($BUDGET_COST_CHOOSE_HELPER)
    ActionLock_OnActionSent()
    Return True
EndFunc

; Change les assistants proposes contre du budget. Refuse une fois un assistant
; engage, ou si rien n'est propose. Budget insuffisant : refus avec le message
; d'erreur, rien n'est debite.
Func StaffRoom_BuyAssistantReroll()
    If Not Scene_IsRestRoom() Then
        Return False
    EndIf
    If $g_iStaffRoomSelectedAssistant >= 0 Or Not StaffRoom_HasAssistantOffers() Then
        Return False
    EndIf

    If Not BudgetRules_CanAfford(Int($g_tScene[$SCENE_PROF_BUDGET]), $BUDGET_COST_REROLL_HELPERS) Then
        ErrorOverlay_Show("_Err_NotEnoughMoney")
        Return False
    EndIf

    StaffRoom_RerollAssistantOffers()
    Budget_Spend($BUDGET_COST_REROLL_HELPERS)
    ActionLock_OnActionSent()
    ; L_RerollHelpers : for (h in av) mainBar.shuffleAnim(h); (issue #1211). Les
    ; assistants proposes occupent les premiers slots d'action.
    Local $aReels[UBound($g_aStaffRoomAssistantSlots)]
    For $i = 0 To UBound($aReels) - 1
        $aReels[$i] = $i
    Next
    SkillRoulette_StartSlots($HUD_SLOT_ACTION, $aReels)
    Return True
EndFunc

; Nouveau tirage demande par le joueur : un des assistants proposes est ecarte,
; pour que le tirage change toujours quelque chose, et deux assistants sont
; proposes quel que soit le nombre propose a l'arrivee (HelperOfferRules.au3). Le
; tirage d'arrivee en inter-cours reste StaffRoom_RollAssistantOffers.
; A appeler AVANT de debiter le budget : il entre dans la graine du tirage.
Func StaffRoom_RerollAssistantOffers()
    Local $aPool = AssistantUnlock_GetUnlockedRoster()
    Local $aCurrent = $g_aStaffRoomAssistantSlots
    Local $iSeed = HelperOfferRules_Seed(StaffRoom_GetRerollSeedBase(), Int($g_tScene[$SCENE_PROF_BUDGET]), $aCurrent)
    $g_aStaffRoomAssistantSlots = HelperOfferRules_Reroll($aPool, $aCurrent, $HELPER_OFFER_REROLL_COUNT, $iSeed)
    Render_InvalidateAllCaches()
EndFunc

; Base de la graine du nouveau tirage. Dans l'original c'est la graine du cours,
; fournie par le serveur ; ici, un nombre tire de la progression : il ne bouge
; pas quand on recharge la partie, et change d'un inter-cours au suivant.
Func StaffRoom_GetRerollSeedBase()
    Return Int($g_tScene[$SCENE_PROF_XP]) + (Int($g_tScene[$SCENE_PROF_LEVEL]) * 1000) + _
            (Int($g_tMission[$MISSION_COURSES_ELAPSED]) * 100000)
EndFunc

Func StaffRoom_SelectAssistantSlot($iSlotIndex)
    If Not StaffRoom_HasAssistantInSlot($iSlotIndex) Then
        Return False
    EndIf

    $g_iStaffRoomSelectedAssistant = Int($g_aStaffRoomAssistantSlots[$iSlotIndex])
    ; La cinematique d'appel telephonique orchestre desormais toute la mise en
    ; scene : dialogues d'abord, PUIS carte + vent + tremblement + texte (issue
    ; #705). En cas d'echec du demarrage (cutscene deja active, hors rest room,
    ; roster inconnu), on retombe sur l'affichage immediat carte + texte.
    ; Cache la carte jusqu'a la mise en scene (fin des dialogues) : sinon le
    ; rendu persistant du composit l'afficherait des que le roster est pose,
    ; avant l'appel telephonique (issue #705).
    AssistantComposit_Hide()
    If Not AssistantInvocation_StartPhoneCall($g_iStaffRoomSelectedAssistant) Then
        AssistantComposit_Show($g_iStaffRoomSelectedAssistant)
        AssistantComposit_ShowInvocation($g_iStaffRoomSelectedAssistant)
    EndIf
    Render_InvalidateAllCaches()
    Return True
EndFunc
