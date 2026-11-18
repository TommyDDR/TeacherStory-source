#include-once
#include "SaveDb.au3"

; ============================================================================
; Definitions statiques des assistants (nom, nom court, description), chargees
; depuis la table `assistants` de la base. Le nom court est celui qu'on insere
; dans une phrase (« Engager le surveillant pour le cours suivant »). Indexees par roster_index (0..7), aligne sur
; $COURSE_ASSISTANT_* et StaffRoom_GetAssistantNameByRosterIndex.
; ============================================================================

Global Enum _
    $ASSISTANT_DEF_NAME = 0, _
    $ASSISTANT_DEF_SHORT_NAME, _
    $ASSISTANT_DEF_DESC, _
    $ASSISTANT_DEF_MAX

Global $g_aAssistantDefs[0][$ASSISTANT_DEF_MAX]

Func Assistants_LoadDefinitions()
    ReDim $g_aAssistantDefs[0][$ASSISTANT_DEF_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    If _SQLite_Query($g_hSaveDb, "SELECT roster_index, name, short_name, description FROM assistants ORDER BY roster_index", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    Local $aRow
    Local $aLoaded[0][4]
    Local $iCount = 0
    Local $iMaxIndex = -1
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aLoaded[$iCount + 1][4]
        $aLoaded[$iCount][0] = Int(Number($aRow[0]))
        $aLoaded[$iCount][1] = String($aRow[1])
        $aLoaded[$iCount][2] = String($aRow[2])
        $aLoaded[$iCount][3] = String($aRow[3])
        If $aLoaded[$iCount][0] > $iMaxIndex Then
            $iMaxIndex = $aLoaded[$iCount][0]
        EndIf
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)

    If $iMaxIndex < 0 Then
        Return False
    EndIf

    ReDim $g_aAssistantDefs[$iMaxIndex + 1][$ASSISTANT_DEF_MAX]
    For $i = 0 To $iCount - 1
        Local $iIdx = $aLoaded[$i][0]
        $g_aAssistantDefs[$iIdx][$ASSISTANT_DEF_NAME] = $aLoaded[$i][1]
        $g_aAssistantDefs[$iIdx][$ASSISTANT_DEF_SHORT_NAME] = $aLoaded[$i][2]
        $g_aAssistantDefs[$iIdx][$ASSISTANT_DEF_DESC] = $aLoaded[$i][3]
    Next
    Return True
EndFunc

Func Assistants_GetName($iRoster)
    If $iRoster < 0 Or $iRoster >= UBound($g_aAssistantDefs) Then
        Return ""
    EndIf
    Return $g_aAssistantDefs[$iRoster][$ASSISTANT_DEF_NAME]
EndFunc

; Nom court, a inserer dans une phrase. "" si l'assistant est inconnu.
Func Assistants_GetShortName($iRoster)
    If $iRoster < 0 Or $iRoster >= UBound($g_aAssistantDefs) Then
        Return ""
    EndIf
    Return $g_aAssistantDefs[$iRoster][$ASSISTANT_DEF_SHORT_NAME]
EndFunc

Func Assistants_GetDescription($iRoster)
    If $iRoster < 0 Or $iRoster >= UBound($g_aAssistantDefs) Then
        Return ""
    EndIf
    Return $g_aAssistantDefs[$iRoster][$ASSISTANT_DEF_DESC]
EndFunc
