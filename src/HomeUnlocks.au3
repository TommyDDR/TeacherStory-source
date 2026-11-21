#include-once
#include "HomeCustomRules.au3"

; === Deblocage progressif de la personnalisation de l'appartement ===========
;
; Donnees : tables de reference home_levels / home_custom / home_custom_frames
; (cf. Save_EnsureHomeCustom), reprises du XML `_xml_customizer` et du SWF de
; l'original (issue #1378). Regles : HomeCustomRules.au3.
;
; Le niveau d'appartement de l'original (fourni par le serveur) est derive du
; nombre TOTAL de missions terminees (Save_GetCompletedMissionCount, spec #301) :
; aucun etat supplementaire n'est persiste.
;
; Les frames disponibles et la couleur par categorie sont mises en cache pour le
; niveau courant : le menu les interroge a chaque frame (survol, rendu).

Global $g_aHomeUnlockLevels[0][$HCR_LEVEL_FIELDS]
Global $g_aHomeUnlockCustom[0][$HCR_CUSTOM_FIELDS]
Global $g_aHomeUnlockColorable[0][$HCR_COLORABLE_FIELDS]

; Cache du niveau courant : -1 = a recalculer.
Global $g_iHomeUnlockCacheLevel = -1
Global $g_aHomeUnlockCacheFrames[$HOMEDECO_COUNT]
Global $g_abHomeUnlockCacheColors[$HOMEDECO_COUNT]

; Chargement des trois tables de reference (au demarrage, cf. main.au3).
Func HomeUnlocks_LoadDefinitions()
    ReDim $g_aHomeUnlockLevels[0][$HCR_LEVEL_FIELDS]
    ReDim $g_aHomeUnlockCustom[0][$HCR_CUSTOM_FIELDS]
    ReDim $g_aHomeUnlockColorable[0][$HCR_COLORABLE_FIELDS]
    $g_iHomeUnlockCacheLevel = -1
    If $g_hSaveDb = 0 Then Return False

    Local $hQuery = 0, $aRow, $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT niveau, missions FROM home_levels ORDER BY niveau", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aHomeUnlockLevels[$iCount + 1][$HCR_LEVEL_FIELDS]
            $g_aHomeUnlockLevels[$iCount][$HCR_LEVEL_NIVEAU] = Int(Number($aRow[0]))
            $g_aHomeUnlockLevels[$iCount][$HCR_LEVEL_MISSIONS] = Int(Number($aRow[1]))
            $iCount += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT niveau, element, frame, couleur, texte FROM home_custom ORDER BY id", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aHomeUnlockCustom[$iCount + 1][$HCR_CUSTOM_FIELDS]
            $g_aHomeUnlockCustom[$iCount][$HCR_CUSTOM_NIVEAU] = Int(Number($aRow[0]))
            $g_aHomeUnlockCustom[$iCount][$HCR_CUSTOM_ELEMENT] = String($aRow[1])
            $g_aHomeUnlockCustom[$iCount][$HCR_CUSTOM_FRAME] = Int(Number($aRow[2]))
            $g_aHomeUnlockCustom[$iCount][$HCR_CUSTOM_COLORS] = Int(Number($aRow[3]))
            $g_aHomeUnlockCustom[$iCount][$HCR_CUSTOM_TEXT] = String($aRow[4])
            $iCount += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT element, frame FROM home_custom_frames", $hQuery) = $SQLITE_OK Then
        While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
            ReDim $g_aHomeUnlockColorable[$iCount + 1][$HCR_COLORABLE_FIELDS]
            $g_aHomeUnlockColorable[$iCount][$HCR_COLORABLE_ELEMENT] = String($aRow[0])
            $g_aHomeUnlockColorable[$iCount][$HCR_COLORABLE_FRAME] = Int(Number($aRow[1]))
            $iCount += 1
        WEnd
        _SQLite_QueryFinalize($hQuery)
    EndIf

    HomeDeco_BuildColorableTable($g_aHomeUnlockColorable)
    Return (UBound($g_aHomeUnlockCustom) > 0)
EndFunc

; Niveau d'appartement courant (derive des missions terminees).
Func HomeUnlocks_GetLevel()
    Return HomeCustomRules_LevelForMissions($g_aHomeUnlockLevels, Save_GetCompletedMissionCount())
EndFunc

; (Re)calcule le cache si le niveau a change.
Func HomeUnlocks_EnsureCache()
    Local $iLevel = HomeUnlocks_GetLevel()
    If $iLevel = $g_iHomeUnlockCacheLevel Then Return
    For $i = 0 To $HOMEDECO_COUNT - 1
        Local $sId = HomeDeco_GetElementId($i)
        $g_aHomeUnlockCacheFrames[$i] = HomeCustomRules_Frames($g_aHomeUnlockCustom, $sId, $iLevel)
        $g_abHomeUnlockCacheColors[$i] = HomeCustomRules_AllowColors($g_aHomeUnlockCustom, $sId, $iLevel)
    Next
    $g_iHomeUnlockCacheLevel = $iLevel
EndFunc

; Frames disponibles d'une categorie, dans l'ordre de defilement.
Func HomeUnlocks_GetFrames($iCategory)
    Local $aEmpty[0]
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then Return $aEmpty
    HomeUnlocks_EnsureCache()
    Return $g_aHomeUnlockCacheFrames[$iCategory]
EndFunc

; True si la couleur (teinte) de la categorie est debloquee (allowColors).
Func HomeUnlocks_IsColorUnlocked($iCategory)
    If $iCategory < 0 Or $iCategory >= $HOMEDECO_COUNT Then Return False
    HomeUnlocks_EnsureCache()
    Return $g_abHomeUnlockCacheColors[$iCategory]
EndFunc

; True si la categorie propose plus d'une frame : seule condition de creation de
; sa ligne dans le menu (allowedFrames.length > 1).
Func HomeUnlocks_HasUnlockedVariantBeyondBase($iCategory)
    Return (UBound(HomeUnlocks_GetFrames($iCategory)) > 1)
EndFunc

; Descriptions (tableau, eventuellement vide) des deblocages du niveau dont le
; palier vaut exactement $iThreshold missions. Sert au bloc « Niveau de vie
; augmente : » du recap.
Func HomeUnlocks_GetDescriptionsForThreshold($iThreshold)
    Local $aDescs[0]
    Local $iLevel = HomeCustomRules_LevelReachedAt($g_aHomeUnlockLevels, $iThreshold)
    If $iLevel <= 0 Then Return $aDescs
    Local $aKeys = HomeCustomRules_TextKeys($g_aHomeUnlockCustom, $iLevel)
    ReDim $aDescs[UBound($aKeys)]
    For $i = 0 To UBound($aKeys) - 1
        $aDescs[$i] = L10n_Get($aKeys[$i])
    Next
    Return $aDescs
EndFunc
