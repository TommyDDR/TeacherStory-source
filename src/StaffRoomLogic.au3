#include-once

; Logique de la salle des profs (issue #511) : chrono, tirage/selection des
; assistants, assets, slots. Fonctions StaffRoom_* extraites de main.au3 sans
; modification ; distinctes du rendu (RenderStaffRoom). Globals/constantes
; restent declares dans main.au3 et sont vus au runtime.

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

Func StaffRoom_HasActiveChrono()
    Return ($g_sStaffRoomDeadline <> "" And StaffRoom_GetRemainingSeconds() > 0)
EndFunc

Func StaffRoom_EnsureChronoStarted()
    If Not StaffRoom_HasActiveChrono() Then
        StaffRoom_StartChrono()
    EndIf
EndFunc

Func StaffRoom_GetSkillAsset($iIndex)
    Local $aSkillAssets[4] = [$ASSET_SKILL_OFFCLASS_REPOS, $ASSET_SKILL_OFFCLASS_CORRECT, $ASSET_SKILL_OFFCLASS_REDIGER_COURS_2, $ASSET_SKILL_OFFCLASS_MALADIE]
    If ($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) <= 0 Then
        Return -1
    EndIf
    If $iIndex < 0 Or $iIndex >= UBound($aSkillAssets) Then
        Return -1
    EndIf
    Return $aSkillAssets[$iIndex]
EndFunc

Func StaffRoom_GetAssistantAsset($iSlotIndex)
    If $iSlotIndex < 0 Or $iSlotIndex >= UBound($g_aStaffRoomAssistantSlots) Then
        Return -1
    EndIf

    Local $iAssistantIndex = $g_aStaffRoomAssistantSlots[$iSlotIndex]
    Return Teacher_GetAssistantAssetByRosterIndex($iAssistantIndex)
EndFunc

Func StaffRoom_GetSelectedAssistantIndex()
    Return Int($g_iStaffRoomSelectedAssistant)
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

Func StaffRoom_RollAssistantOffers($bShowFeedback = True)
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
    If $bShowFeedback Then
        Teacher_ShowFloatingText("ASSISTANTS", $COLOR_FLOAT_BLUE)
    EndIf
    Return True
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

Func StaffRoom_IsAssistantSlotChosen($iSlotIndex)
    If Not StaffRoom_HasAssistantInSlot($iSlotIndex) Then
        Return False
    EndIf

    Return (Int($g_aStaffRoomAssistantSlots[$iSlotIndex]) = Int($g_iStaffRoomSelectedAssistant))
EndFunc
