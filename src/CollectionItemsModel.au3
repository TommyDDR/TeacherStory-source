#include-once
#include "CollectionItemWeights.au3"
#include "XmasGiftRules.au3"
#include "CollectionCraftRules.au3"

; Objets de collection (issue #743) : catalogue de reference charge une fois au
; demarrage depuis la table `collection_items`, puis lu en memoire (aucune
; requete SQL en cours de partie).
; `code` est le nom court unique de l'objet (phone, totoJ, gortT...), utilise
; comme cle stable par le reste du jeu ; `rarity` va de 0 (commun) a 5
; (legendaire) ; `event` vaut "" ou "xmas" pour les objets saisonniers ;
; `asset` est le nom du PNG sous assets/images/items/ (sous-dossier compris) :
; les fichiers historiques ne portent pas le nom du `code`, la base fait donc
; foi (US #781).

Global Enum _
    $COLLECTION_ITEM_DEF_ID = 0, _
    $COLLECTION_ITEM_DEF_CODE, _
    $COLLECTION_ITEM_DEF_NAME, _
    $COLLECTION_ITEM_DEF_DESC, _
    $COLLECTION_ITEM_DEF_RARITY, _
    $COLLECTION_ITEM_DEF_EVENT, _
    $COLLECTION_ITEM_DEF_ASSET, _
    $COLLECTION_ITEM_DEF_MAX

; Dossier des images d'objets ; `asset` en donne le nom de fichier.
Global Const $COLLECTION_ITEM_ASSET_DIR = "assets/images/items/"

; Rarete maximale presente dans le catalogue (bornes 0..5).
Global Const $COLLECTION_ITEM_RARITY_MAX = 5

; Etiquettes d'evenement saisonnier (colonne `event`) : CollectionItemWeights.au3.

Global $g_aCollectionItemDefs[0][$COLLECTION_ITEM_DEF_MAX]
; Index id -> ligne de $g_aCollectionItemDefs (-1 si id inconnu).
Global $g_aCollectionItemIdToIndex[0]
; Index code -> ligne de $g_aCollectionItemDefs. Map : les cles sont des chaines.
Global $g_mCollectionItemCodeToIndex[]
; Objets debloques par le joueur (US #745), miroir memoire de la table
; `collection_items_unlocked`. Cle = id d'objet en chaine (cf. regle des cles de
; Map AutoIt), valeur = True.
Global $g_mCollectionItemUnlocked[]
; Elements des objets assembles (issue #1401), [n][2] : code de l'objet
; assemble, code d'un element (table de reference `collection_item_parts`).
Global $g_aCollectionItemParts[0][$COLLECTION_CRAFT_COL_MAX]
; Objet assemble debloque par le dernier CollectionItems_Unlock, -1 : aucun.
Global $g_iCollectionItemLastCrafted = -1
; Outil de dev (issue #1403, F1 dans Chez soi) : objet rendu par le prochain
; tirage, quel qu'il soit, jusqu'a ce que le joueur le recoive. -1 : aucun. En
; memoire seulement.
Global $g_iCollectionItemForcedNext = -1

Func CollectionItems_LoadDefinitions()
    ReDim $g_aCollectionItemDefs[0][$COLLECTION_ITEM_DEF_MAX]
    ReDim $g_aCollectionItemIdToIndex[0]
    Local $mEmpty[]
    $g_mCollectionItemCodeToIndex = $mEmpty

    Local $aRows[0][$COLLECTION_ITEM_DEF_MAX]
    If Not CollectionItemsDb_LoadDefinitions($aRows) Then
        Return False
    EndIf

    ReDim $g_aCollectionItemDefs[UBound($aRows)][$COLLECTION_ITEM_DEF_MAX]
    For $i = 0 To UBound($aRows) - 1
        For $j = 0 To $COLLECTION_ITEM_DEF_MAX - 1
            $g_aCollectionItemDefs[$i][$j] = $aRows[$i][$j]
        Next
    Next

    Local $iMaxId = -1
    For $i = 0 To UBound($g_aCollectionItemDefs) - 1
        If Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID]) > $iMaxId Then
            $iMaxId = Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID])
        EndIf
    Next
    If $iMaxId >= 0 Then
        ReDim $g_aCollectionItemIdToIndex[$iMaxId + 1]
        For $i = 0 To UBound($g_aCollectionItemIdToIndex) - 1
            $g_aCollectionItemIdToIndex[$i] = -1
        Next
        For $i = 0 To UBound($g_aCollectionItemDefs) - 1
            $g_aCollectionItemIdToIndex[Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID])] = $i
        Next
    EndIf

    For $i = 0 To UBound($g_aCollectionItemDefs) - 1
        $g_mCollectionItemCodeToIndex[String($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_CODE])] = $i
    Next

    ; Recettes des objets assembles : sans elles, aucun ne se debloque (le
    ; catalogue reste utilisable).
    CollectionItemsDb_LoadParts($g_aCollectionItemParts)

    Return (UBound($g_aCollectionItemDefs) > 0)
EndFunc

; Nombre total d'objets du catalogue (denominateur de la collection du joueur).
Func CollectionItems_GetCount()
    Return UBound($g_aCollectionItemDefs)
EndFunc

; Nombre d'objets du catalogue dont la rarete atteint au moins $iMinRarity
; (denominateur du bloc « Objets rares » de l'ecran Chez soi, US #783).
Func CollectionItems_GetCountFromRarity($iMinRarity)
    Local $iCount = 0
    For $i = 0 To UBound($g_aCollectionItemDefs) - 1
        If Int($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_RARITY]) >= Int($iMinRarity) Then
            $iCount += 1
        EndIf
    Next
    Return $iCount
EndFunc

Func CollectionItems_GetIndexById($iItemId)
    $iItemId = Int($iItemId)
    If $iItemId < 0 Or $iItemId >= UBound($g_aCollectionItemIdToIndex) Then
        Return -1
    EndIf
    Return Int($g_aCollectionItemIdToIndex[$iItemId])
EndFunc

Func CollectionItems_GetIndexByCode($sCode)
    $sCode = String($sCode)
    If Not MapExists($g_mCollectionItemCodeToIndex, $sCode) Then
        Return -1
    EndIf
    Return Int($g_mCollectionItemCodeToIndex[$sCode])
EndFunc

Func CollectionItems_GetValueByIndex($iIndex, $iField, $vDefault = "")
    $iIndex = Int($iIndex)
    If $iIndex < 0 Or $iIndex >= UBound($g_aCollectionItemDefs) Then
        Return $vDefault
    EndIf
    Return $g_aCollectionItemDefs[$iIndex][$iField]
EndFunc

Func CollectionItems_GetValueById($iItemId, $iField, $vDefault = "")
    Return CollectionItems_GetValueByIndex(CollectionItems_GetIndexById($iItemId), $iField, $vDefault)
EndFunc

Func CollectionItems_GetValueByCode($sCode, $iField, $vDefault = "")
    Return CollectionItems_GetValueByIndex(CollectionItems_GetIndexByCode($sCode), $iField, $vDefault)
EndFunc

; Id de l'objet portant ce nom court, -1 si inconnu.
Func CollectionItems_GetIdByCode($sCode)
    Return Int(CollectionItems_GetValueByCode($sCode, $COLLECTION_ITEM_DEF_ID, -1))
EndFunc

Func CollectionItems_GetNameById($iItemId)
    Return String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_NAME, ""))
EndFunc

Func CollectionItems_GetDescById($iItemId)
    Return String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_DESC, ""))
EndFunc

Func CollectionItems_GetRarityById($iItemId)
    Return Int(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_RARITY, 0))
EndFunc

; Points d'assistant rapportes par la confiscation de cet objet : rarete + 1
; (commun = 1 pt, legendaire = 6). Meme valeur au ramassage (US #781) et dans la
; popup de l'onglet « Objets de collection » (US #783). Un objet assemble ne se
; confisque pas : 0 (issue #1401).
Func CollectionItems_GetConfiscationPoints($iItemId)
    If CollectionItems_IsCraft($iItemId) Then Return 0
    Return CollectionItems_GetRarityById($iItemId) + 1
EndFunc

; Objet assemble a partir d'elements (issue #1401) ?
Func CollectionItems_IsCraft($iItemId)
    Return CollectionItems_GetEventById($iItemId) = $COLLECTION_ITEM_EVENT_CRAFT
EndFunc

Func CollectionItems_GetEventById($iItemId)
    Return String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_EVENT, $COLLECTION_ITEM_EVENT_NONE))
EndFunc

Func CollectionItems_GetAssetById($iItemId)
    Return String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_ASSET, ""))
EndFunc

; --- Images d'objets (US #781) ----------------------------------------------

; Bitmaps charges a la demande (un seul objet est affiche par bilan de cours :
; tout precharger couterait 211 images pour une seule utile). Cle = id d'objet
; en chaine (cf. regle des cles de Map AutoIt), valeur = handle GDI+ ou 0 quand
; l'image manque (l'echec est memorise pour ne pas retenter chaque frame).
Global $g_mCollectionItemImages[]

Func CollectionItems_GetImageById($iItemId)
    Local $sKey = String(Int($iItemId))
    If MapExists($g_mCollectionItemImages, $sKey) Then
        Return $g_mCollectionItemImages[$sKey]
    EndIf

    Local $hImage = 0
    Local $sAsset = CollectionItems_GetAssetById($iItemId)
    If $sAsset <> "" Then
        $hImage = Render_LoadImage($COLLECTION_ITEM_ASSET_DIR & $sAsset)
    EndIf

    $g_mCollectionItemImages[$sKey] = $hImage
    ; Enregistrement a la premiere image chargee (le registre deduplique) : le
    ; module est inclus avant le moteur de rendu, un appel au niveau racine ne
    ; pourrait pas s'appuyer sur ses globals.
    Render_RegisterDisposer("CollectionItems_DisposeImages")
    Return $hImage
EndFunc

Func CollectionItems_DisposeImages()
    Local $aKeys = MapKeys($g_mCollectionItemImages)
    For $i = 0 To UBound($aKeys) - 1
        If $g_mCollectionItemImages[$aKeys[$i]] <> 0 Then
            _GDIPlus_ImageDispose($g_mCollectionItemImages[$aKeys[$i]])
        EndIf
    Next
    Local $mEmpty[]
    $g_mCollectionItemImages = $mEmpty
EndFunc

; --- Collection du joueur (US #745) -----------------------------------------

; Charge la liste des objets deja debloques. Une collection vide est un etat
; normal (nouvelle partie) : pas d'echec.
Func CollectionItems_LoadUnlocked()
    Local $mEmpty[]
    $g_mCollectionItemUnlocked = $mEmpty

    Local $aIds[0]
    If Not CollectionItemsDb_LoadUnlocked($aIds) Then
        Return False
    EndIf

    For $i = 0 To UBound($aIds) - 1
        $g_mCollectionItemUnlocked[String(Int($aIds[$i]))] = True
    Next

    ; Sauvegarde qui possedait deja tous les elements d'un objet assemble avant
    ; son arrivee (issue #1401) : il est debloque sans annonce, sinon il ne le
    ; serait jamais (un element possede ne se debloque plus).
    Local $mOwned = __CollectionItems_GetOwnedCodes()
    Local $aCrafts = CollectionCraftRules_AllCompleted($g_aCollectionItemParts, $mOwned)
    For $i = 0 To UBound($aCrafts) - 1
        __CollectionItems_Store(CollectionItems_GetIdByCode($aCrafts[$i]))
    Next
    Return True
EndFunc

Func CollectionItems_IsUnlocked($iItemId)
    Return MapExists($g_mCollectionItemUnlocked, String(Int($iItemId)))
EndFunc

; Debloque l'objet et le persiste immediatement (le deblocage ne doit pas
; dependre d'une sauvegarde ulterieure). S'il complete un objet assemble (issue
; #1401), celui-ci est debloque aussi : CollectionItems_GetLastCrafted le donne
; a l'appelant, qui l'annonce sous l'objet gagne.
Func CollectionItems_Unlock($iItemId)
    $g_iCollectionItemLastCrafted = -1
    $iItemId = Int($iItemId)
    ; Objet force recu (issue #1403) : le tirage suivant redevient normal.
    If $iItemId = $g_iCollectionItemForcedNext Then $g_iCollectionItemForcedNext = -1
    If Not __CollectionItems_UnlockAnnounced($iItemId) Then Return False

    Local $mOwned = __CollectionItems_GetOwnedCodes()
    Local $aCrafts = CollectionCraftRules_CompletedBy($g_aCollectionItemParts, $mOwned, _
            String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_CODE, "")))
    For $i = 0 To UBound($aCrafts) - 1
        Local $iCrafted = CollectionItems_GetIdByCode($aCrafts[$i])
        If __CollectionItems_UnlockAnnounced($iCrafted) Then $g_iCollectionItemLastCrafted = $iCrafted
    Next
    Return True
EndFunc

; Objet assemble debloque par le dernier CollectionItems_Unlock, -1 : aucun.
Func CollectionItems_GetLastCrafted()
    Return $g_iCollectionItemLastCrafted
EndFunc

; Deblocage persiste d'un objet, et le forum de l'ecole en parlera peut-etre
; (issue #1265). False si l'objet est inconnu ou deja possede.
Func __CollectionItems_UnlockAnnounced($iItemId)
    If Not __CollectionItems_Store($iItemId) Then Return False
    ; Appel par nom : ce module est aussi inclus seul par les tests, sans le forum.
    Local $sForumHook = "Forum_OnItemUnlocked"
    Call($sForumHook, $iItemId)
    Return True
EndFunc

; Marque l'objet possede, en memoire et en base. False si l'objet est inconnu ou
; deja possede.
Func __CollectionItems_Store($iItemId)
    $iItemId = Int($iItemId)
    If CollectionItems_GetIndexById($iItemId) < 0 Then Return False
    If CollectionItems_IsUnlocked($iItemId) Then Return False
    $g_mCollectionItemUnlocked[String($iItemId)] = True
    CollectionItemsDb_InsertUnlocked($iItemId)
    Return True
EndFunc

; Objets possedes, cles = codes (format attendu par CollectionCraftRules).
Func __CollectionItems_GetOwnedCodes()
    Local $mOwned[]
    For $sKey In MapKeys($g_mCollectionItemUnlocked)
        Local $sCode = String(CollectionItems_GetValueById(Int($sKey), $COLLECTION_ITEM_DEF_CODE, ""))
        If $sCode <> "" Then $mOwned[$sCode] = True
    Next
    Return $mOwned
EndFunc

; Poids de chaque ligne du catalogue dans un tirage borne a [$iMinRarity,
; $iMaxRarity] (regle unique : CollectionItemWeights_Get, issue #1272).
; $sCurrentEvent : evenement en cours (Xmas_GetCurrentItemEvent en jeu).
; $bLockedOnly : les objets deja debloques pesent 0.
Func CollectionItems_BuildWeights($iMinRarity, $iMaxRarity, $sCurrentEvent, $bLockedOnly)
    Local $iCount = UBound($g_aCollectionItemDefs)
    Local $aWeights[$iCount]
    For $i = 0 To $iCount - 1
        $aWeights[$i] = CollectionItemWeights_Get($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_RARITY], _
                $g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_EVENT], $sCurrentEvent, $iMinRarity, $iMaxRarity)
        If $bLockedOnly And $aWeights[$i] > 0 And _
                CollectionItems_IsUnlocked($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_ID]) Then $aWeights[$i] = 0
    Next
    Return $aWeights
EndFunc

; Id d'un objet tire au poids de sa rarete dans [$iMinRarity, $iMaxRarity], -1
; si aucun ne peut sortir. Les doublons sont possibles d'un tirage a l'autre.
Func CollectionItems_DrawWeighted($iMinRarity, $iMaxRarity, $sCurrentEvent, $bLockedOnly = False)
    If $g_iCollectionItemForcedNext >= 0 Then Return $g_iCollectionItemForcedNext
    Local $aWeights = CollectionItems_BuildWeights($iMinRarity, $iMaxRarity, $sCurrentEvent, $bLockedOnly)
    Local $iDrawn = CollectionItemWeights_Draw($aWeights)
    If $iDrawn < 0 Then Return -1
    Return Int($g_aCollectionItemDefs[$iDrawn][$COLLECTION_ITEM_DEF_ID])
EndFunc

; Poids de chaque ligne du catalogue dans le tirage d'un cadeau de Noel (issue
; #1271) : seuls les objets de l'evenement « xmas » sortent (XmasGiftRules).
Func CollectionItems_BuildXmasGiftWeights()
    Local $iCount = UBound($g_aCollectionItemDefs)
    Local $aWeights[$iCount]
    For $i = 0 To $iCount - 1
        $aWeights[$i] = XmasGiftRules_ItemWeight($g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_RARITY], _
                $g_aCollectionItemDefs[$i][$COLLECTION_ITEM_DEF_EVENT])
    Next
    Return $aWeights
EndFunc

; Id de l'objet de Noel trouve dans un cadeau, -1 si le catalogue n'en a aucun.
; Les doublons sont possibles d'un cadeau a l'autre.
Func CollectionItems_DrawXmasGift()
    If $g_iCollectionItemForcedNext >= 0 Then Return $g_iCollectionItemForcedNext
    Local $aWeights = CollectionItems_BuildXmasGiftWeights()
    Local $iDrawn = CollectionItemWeights_Draw($aWeights)
    If $iDrawn < 0 Then Return -1
    Return Int($g_aCollectionItemDefs[$iDrawn][$COLLECTION_ITEM_DEF_ID])
EndFunc

; --- Outil de dev (issue #1403) ----------------------------------------------

; Objet que rendra le prochain tirage (objet passe en classe, recompense
; d'objectif bonus, cadeau de Noel), -1 : aucun.
Func CollectionItems_GetForcedNext()
    Return $g_iCollectionItemForcedNext
EndFunc

; Force le prochain objet obtenu ($iItemId, -1 : plus aucun). Il le reste
; jusqu'a sa reception (CollectionItems_Unlock). False si l'objet est inconnu.
Func CollectionItems_SetForcedNext($iItemId)
    $iItemId = Int($iItemId)
    If $iItemId >= 0 And CollectionItems_GetIndexById($iItemId) < 0 Then Return False
    $g_iCollectionItemForcedNext = $iItemId
    Return True
EndFunc

; Possession posee a la main, persistee, sans rien declencher d'autre (ni forum,
; ni objet force consomme). La possession des objets assembles suit celle de
; leurs elements (issue #1405) : le dernier element coche debloque l'objet
; assemble sans annonce, un element decoche le retire. Basculer l'objet
; assemble lui-meme ne touche pas ses elements. False si l'objet est inconnu.
Func CollectionItems_DebugSetOwned($iItemId, $bOwned)
    $iItemId = Int($iItemId)
    If CollectionItems_GetIndexById($iItemId) < 0 Then Return False
    Local $sCode = String(CollectionItems_GetValueById($iItemId, $COLLECTION_ITEM_DEF_CODE, ""))
    Local $mOwned, $aCrafts, $i
    If $bOwned Then
        $g_mCollectionItemUnlocked[String($iItemId)] = True
        If Not CollectionItemsDb_InsertUnlocked($iItemId) Then Return False
        $mOwned = __CollectionItems_GetOwnedCodes()
        $aCrafts = CollectionCraftRules_CompletedBy($g_aCollectionItemParts, $mOwned, $sCode)
        For $i = 0 To UBound($aCrafts) - 1
            __CollectionItems_Store(CollectionItems_GetIdByCode($aCrafts[$i]))
        Next
        Return True
    EndIf
    $mOwned = __CollectionItems_GetOwnedCodes()
    $aCrafts = CollectionCraftRules_OwnedUsing($g_aCollectionItemParts, $mOwned, $sCode)
    For $i = 0 To UBound($aCrafts) - 1
        __CollectionItems_Forget(CollectionItems_GetIdByCode($aCrafts[$i]))
    Next
    Return __CollectionItems_Forget($iItemId)
EndFunc

; Retire l'objet de la collection, en memoire et en base (outil de dev).
Func __CollectionItems_Forget($iItemId)
    MapRemove($g_mCollectionItemUnlocked, String(Int($iItemId)))
    Return CollectionItemsDb_DeleteUnlocked(Int($iItemId))
EndFunc
