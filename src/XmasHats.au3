#include-once
#include "XmasHatRules.au3"

; ============================================================================
; Chapeaux de Noel debloques par l'etoile des sapins (issue #1268)
; ----------------------------------------------------------------------------
; Regles : XmasHatRules.au3. Ici, l'etat du joueur et son cablage :
;   - reference : table `xmas_hats` (id = case 9..11 de l'encart « Chapeaux »,
;     cle du chapeau, lieu de son sapin), chargee au demarrage ;
;   - sauvegarde : table save.hats_unlocked, une ligne par chapeau obtenu ; le
;     deblocage est definitif, il reste acquis apres Noel ;
;   - etoile : candidat de hit-test de chaque scene (maison, salle des profs,
;     sapin de la salle de classe active), present seulement a Noel
;     (Xmas_IsActive) et tant que le chapeau du lieu n'est pas obtenu. Survol =
;     popup de nom « XmasStar », clic = XmasHats_HandleStarClick, par les
;     dispatchers de decor de chaque scene (memes blocages que le decor) ;
;   - clic : chapeau obtenu et enregistre, James le met tout de suite, son de
;     ramassage et message modal.
; ============================================================================

Global Enum $XMAS_HAT_DEF_ID = 0, $XMAS_HAT_DEF_KEY, $XMAS_HAT_DEF_PLACE, $XMAS_HAT_DEF_MAX

Global $g_aXmasHatDefs[0][$XMAS_HAT_DEF_MAX]
; Chapeaux de Noel obtenus : cle -> True.
Global $g_mXmasHatsOwned[]

Global Const $XMAS_HAT_UNLOCK_SFX = "assets/sounds/sfx/85__SFX_grabItem.wav"

;--- Donnees -----------------------------------------------------------------

; Reference `xmas_hats`, ordonnee par case.
Func XmasHats_LoadDefinitions()
    ReDim $g_aXmasHatDefs[0][$XMAS_HAT_DEF_MAX]
    If $g_hSaveDb = 0 Then Return False
    Local $hQuery = 0, $aRow, $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, chapeau, lieu FROM xmas_hats ORDER BY id", $hQuery) <> $SQLITE_OK Then Return False
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aXmasHatDefs[$iCount + 1][$XMAS_HAT_DEF_MAX]
        $g_aXmasHatDefs[$iCount][$XMAS_HAT_DEF_ID] = Int(Number($aRow[0]))
        $g_aXmasHatDefs[$iCount][$XMAS_HAT_DEF_KEY] = String($aRow[1])
        $g_aXmasHatDefs[$iCount][$XMAS_HAT_DEF_PLACE] = String($aRow[2])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc

; Chapeaux obtenus de la sauvegarde (Save_LoadGame).
Func XmasHats_LoadOwned()
    Local $mEmpty[]
    $g_mXmasHatsOwned = $mEmpty
    If $g_hSaveDb = 0 Then Return
    Local $hQuery = 0, $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT chapeau FROM hats_unlocked", $hQuery) <> $SQLITE_OK Then Return
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        If String($aRow[0]) <> "" Then $g_mXmasHatsOwned[String($aRow[0])] = True
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

; Cles des chapeaux de Noel, dans l'ordre des cases.
Func XmasHats_GetKeys()
    Local $aKeys[UBound($g_aXmasHatDefs)]
    For $i = 0 To UBound($g_aXmasHatDefs) - 1
        $aKeys[$i] = $g_aXmasHatDefs[$i][$XMAS_HAT_DEF_KEY]
    Next
    Return $aKeys
EndFunc

Func XmasHats_GetOwnedMap()
    Return $g_mXmasHatsOwned
EndFunc

Func XmasHats_GetOwnedCount()
    Return UBound(MapKeys($g_mXmasHatsOwned))
EndFunc

Func XmasHats_IsOwned($sKey)
    If $sKey = "" Then Return False
    Return MapExists($g_mXmasHatsOwned, $sKey)
EndFunc

; Case $iSlot de l'encart (9..11) : chapeau de Noel obtenu ?
Func XmasHats_IsSlotOwned($iSlot)
    For $i = 0 To UBound($g_aXmasHatDefs) - 1
        If $g_aXmasHatDefs[$i][$XMAS_HAT_DEF_ID] = $iSlot Then Return XmasHats_IsOwned($g_aXmasHatDefs[$i][$XMAS_HAT_DEF_KEY])
    Next
    Return False
EndFunc

; Cle et lieu du chapeau de Noel de la case $iSlot (9..11) de l'encart ; False
; (et cles vides) si la case n'est pas un chapeau de Noel.
Func XmasHats_GetSlotDef($iSlot, ByRef $sKey, ByRef $sPlace)
    $sKey = ""
    $sPlace = ""
    For $i = 0 To UBound($g_aXmasHatDefs) - 1
        If $g_aXmasHatDefs[$i][$XMAS_HAT_DEF_ID] = $iSlot Then
            $sKey = $g_aXmasHatDefs[$i][$XMAS_HAT_DEF_KEY]
            $sPlace = $g_aXmasHatDefs[$i][$XMAS_HAT_DEF_PLACE]
            Return True
        EndIf
    Next
    Return False
EndFunc

; Chapeau du sapin de $sPlace ($XMAS_HAT_PLACE_*), "" si aucun.
Func XmasHats_GetKeyForPlace($sPlace)
    For $i = 0 To UBound($g_aXmasHatDefs) - 1
        If $g_aXmasHatDefs[$i][$XMAS_HAT_DEF_PLACE] = $sPlace Then Return $g_aXmasHatDefs[$i][$XMAS_HAT_DEF_KEY]
    Next
    Return ""
EndFunc

;--- Etoile ------------------------------------------------------------------

; Etoile cliquable de $sPlace : sapin pose (Noel) et chapeau du lieu pas encore
; obtenu. Renvoie l'asset du sapin et son coin monde, ceux de son dessin.
Func XmasHats_GetStar($sPlace, ByRef $iAsset, ByRef $iWorldX, ByRef $iWorldY)
    If Not Xmas_IsActive() Then Return False
    Local $sKey = XmasHats_GetKeyForPlace($sPlace)
    If $sKey = "" Or XmasHats_IsOwned($sKey) Then Return False
    Switch $sPlace
        Case $XMAS_HAT_PLACE_HOME
            $iAsset = $ASSET_XMAS_TREE_1
            $iWorldX = $HOME_RENDER_X + $XMAS_HOME_TREE_X
            $iWorldY = $HOME_RENDER_Y + $XMAS_HOME_TREE_Y
        Case $XMAS_HAT_PLACE_STAFF
            $iAsset = $ASSET_XMAS_TREE_2
            $iWorldX = $STAFF_ROOM_RENDER_X + $XMAS_STAFF_TREE_X
            $iWorldY = $STAFF_ROOM_RENDER_Y + $XMAS_STAFF_TREE_Y
        Case $XMAS_HAT_PLACE_CLASS
            ; Sapin de la salle active : mural en sciences (salle 0) et en
            ; histoire-geo (salle 2), au sol en maths (salle 1).
            $iAsset = $ASSET_XMAS_TREE_1
            Switch Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
                Case 0
                    $iWorldX = $g_tScene[$SCENE_ROOM_1_X] + $XMAS_CLASS_WALL_TREE_X
                    $iWorldY = $g_tScene[$SCENE_ROOM_1_Y] + $XMAS_CLASS_WALL_TREE_Y
                Case 1
                    $iWorldX = $g_tScene[$SCENE_ROOM_2_X] + $XMAS_CLASS_FLOOR_TREE_X
                    $iWorldY = $g_tScene[$SCENE_ROOM_2_Y] + $XMAS_CLASS_FLOOR_TREE_Y
                Case 2
                    $iWorldX = $g_tScene[$SCENE_ROOM_3_X] + $XMAS_CLASS_WALL_TREE_X
                    $iWorldY = $g_tScene[$SCENE_ROOM_3_Y] + $XMAS_CLASS_WALL_TREE_Y
                Case Else
                    Return False
            EndSwitch
        Case Else
            Return False
    EndSwitch
    Return True
EndFunc

; Ajoute l'etoile de $sPlace a une liste de candidats HitTest (#721) si elle est
; cliquable. Colonnes communes aux trois scenes : asset, wx, wy en USER0..2,
; USER0 + 3 (index de decor / salle) a -1. La boite est le rectangle de
; l'etoile, le testeur l'alpha du sapin : seuls les pixels de l'etoile comptent.
Func XmasHats_AddStarCandidate(ByRef $aCand, ByRef $iRow, $iKind, $sPlace)
    Local $iAsset = 0, $iWorldX = 0, $iWorldY = 0
    If Not XmasHats_GetStar($sPlace, $iAsset, $iWorldX, $iWorldY) Then Return False
    $aCand[$iRow][$HT_COL_TESTER] = "HitTest_TesterWorldAssetOpaque"
    $aCand[$iRow][$HT_COL_L] = Render_WorldToScreenX($iWorldX + $XMAS_STAR_SRC_X)
    $aCand[$iRow][$HT_COL_T] = Render_WorldToScreenY($iWorldY + $XMAS_STAR_SRC_Y)
    ; Bornes droite/bas inclusives (HitTest_PointInRect) : dernier pixel ecran.
    $aCand[$iRow][$HT_COL_R] = Render_WorldToScreenX($iWorldX + $XMAS_STAR_SRC_X + $XMAS_STAR_SRC_W) - 1
    $aCand[$iRow][$HT_COL_B] = Render_WorldToScreenY($iWorldY + $XMAS_STAR_SRC_Y + $XMAS_STAR_SRC_H) - 1
    $aCand[$iRow][$HT_COL_ID] = $iKind
    $aCand[$iRow][$HT_COL_USER0] = $iAsset
    $aCand[$iRow][$HT_COL_USER0 + 1] = $iWorldX
    $aCand[$iRow][$HT_COL_USER0 + 2] = $iWorldY
    $aCand[$iRow][$HT_COL_USER0 + 3] = -1
    $iRow += 1
    Return True
EndFunc

; Clic sur l'etoile de $sPlace : le chapeau du lieu est obtenu, enregistre, et
; James le met. Renvoie True si le clic est consomme.
Func XmasHats_HandleStarClick($sPlace)
    Local $iAsset = 0, $iWorldX = 0, $iWorldY = 0
    If Not XmasHats_GetStar($sPlace, $iAsset, $iWorldX, $iWorldY) Then Return False
    Local $sKey = XmasHats_GetKeyForPlace($sPlace)

    $g_mXmasHatsOwned[$sKey] = True
    If $g_hSaveDb <> 0 Then
        _SQLite_Exec($g_hSaveDb, "INSERT OR IGNORE INTO hats_unlocked (chapeau) VALUES (" & Save_Quote($sKey) & ")")
    EndIf
    ; James le met tout de suite (Hats_SyncBodySheet installe la feuille).
    $g_sSelectedHat = $sKey
    Save_SaveTeacherState()
    Log_Info("Chapeau de Noel obtenu : " & $sKey)

    Sound_PlaySfx($XMAS_HAT_UNLOCK_SFX)
    MessageOverlay_Show(HtmlText_ToColorMarkup(L10n_Get("XmasHat_Unlocked"), "[0xAFBAC7]", "[0xFFFFFF]"))
    Return True
EndFunc
