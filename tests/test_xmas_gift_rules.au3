#include-once
#include "..\src\CollectionItemsDb.au3"
#include "_assert.au3"
#include "_db.au3"

; Cadeaux de Noel hors-ligne (issue #1271).
;
; Contrat teste :
;
;   1. LE GAIN : une mission terminee pendant Noel rapporte un cadeau, aucun hors
;      de Noel.
;   2. LE STOCK : l'action n'existe qu'avec au moins un cadeau ; ouvrir en retire
;      un, jamais en dessous de zero ; un stock relu est un entier positif.
;   3. LE TIRAGE : seuls les objets de l'evenement « xmas » sortent, au poids de
;      leur rarete (table commune de #1272).
;   4. LA BASE : les skills 84 / 85 sont proposes en salle des profs / a la
;      maison sous la condition has_xmas_gift, et la sauvegarde porte le stock.

Func Test_XmasGiftRules()
    _Test_Section("Cadeaux de Noel hors-ligne (#1271)")

    ; --- 1. Gain ---------------------------------------------------------------
    _eq(XmasGiftRules_GiftsForMission(True), 1, "mission terminee a Noel : un cadeau")
    _eq(XmasGiftRules_GiftsForMission(False), 0, "mission terminee hors de Noel : rien")
    _eq(XmasGiftRules_StockAfterMission(2, True), 3, "a Noel : le cadeau rejoint le stock")
    _eq(XmasGiftRules_StockAfterMission(2, False), 2, "hors de Noel : stock inchange")
    _eq(XmasGiftRules_StockAfterMission(-4, True), 1, "stock negatif ramene a zero avant le gain")

    ; --- 2. Stock --------------------------------------------------------------
    _ok(Not XmasGiftRules_CanOpen(0), "aucun cadeau : rien a ouvrir")
    _ok(XmasGiftRules_CanOpen(1), "un cadeau : ouvrable")
    _ok(XmasGiftRules_CanOpen(7), "plusieurs cadeaux : ouvrable")
    _eq(XmasGiftRules_StockAfterOpen(3), 2, "ouvrir retire un cadeau")
    _eq(XmasGiftRules_StockAfterOpen(1), 0, "dernier cadeau ouvert : stock vide")
    _eq(XmasGiftRules_StockAfterOpen(0), 0, "jamais de stock negatif")
    _eq(XmasGiftRules_Normalize("5"), 5, "stock relu en texte")
    _eq(XmasGiftRules_Normalize(""), 0, "stock absent : zero")
    _eq(XmasGiftRules_Normalize(-2), 0, "stock negatif : zero")

    ; --- 3. Poids --------------------------------------------------------------
    Local $iCommon = XmasGiftRules_ItemWeight(0, "xmas")
    Local $iUncommon = XmasGiftRules_ItemWeight(1, "xmas")
    Local $iRare = XmasGiftRules_ItemWeight(2, "xmas")
    _ok($iCommon > 0 And $iUncommon > 0 And $iRare > 0, "objets de Noel : tous tirables")
    _eq($iCommon / 50 & "," & $iUncommon / 40 & "," & $iRare / 30, "3,3,3", "poids des raretes 50 / 40 / 30 (meme facteur)")
    _ok(XmasGiftRules_ItemWeight(5, "xmas") > 0, "legendaire de Noel : tirable")
    _eq(XmasGiftRules_ItemWeight(1, ""), 0, "objet sans evenement : jamais dans un cadeau")
    _eq(XmasGiftRules_ItemWeight(1, "halloween"), 0, "objet d'un autre evenement : jamais")
    _eq(XmasGiftRules_ItemWeight(9, "xmas"), 0, "rarete hors table : jamais")

    _Test_XmasGiftRules_Catalog()
    _Test_XmasGiftRules_Seed()
EndFunc

; Tirage sur un petit catalogue fabrique (le vrai est restaure ensuite).
Func _Test_XmasGiftRules_Catalog()
    Local $aSavedDefs = $g_aCollectionItemDefs

    ; id, code, nom, desc, rarete, evenement, asset
    Local $aDefs[4][$COLLECTION_ITEM_DEF_MAX] = [ _
            [10, "a", "", "", 0, "", ""], _
            [11, "b", "", "", 0, "xmas", ""], _
            [12, "c", "", "", 2, "xmas", ""], _
            [13, "d", "", "", 1, "halloween", ""]]
    $g_aCollectionItemDefs = $aDefs

    Local $aW = CollectionItems_BuildXmasGiftWeights()
    _eq(($aW[0] = 0) & "," & ($aW[1] > 0) & "," & ($aW[2] > 0) & "," & ($aW[3] = 0), "True,True,True,True", _
            "seuls les objets de Noel pesent")
    _eq($aW[1] / $aW[2], 50 / 30, "commun contre rare : 50 contre 30")

    Local $bOnlyXmas = True
    For $i = 1 To 200
        Local $iItem = CollectionItems_DrawXmasGift()
        If $iItem <> 11 And $iItem <> 12 Then $bOnlyXmas = False
    Next
    _ok($bOnlyXmas, "200 cadeaux : toujours un objet de Noel")

    Local $aNoXmas[1][$COLLECTION_ITEM_DEF_MAX] = [[10, "a", "", "", 0, "", ""]]
    $g_aCollectionItemDefs = $aNoXmas
    _eq(CollectionItems_DrawXmasGift(), -1, "aucun objet de Noel au catalogue : rien")

    $g_aCollectionItemDefs = $aSavedDefs
EndFunc

; Base seedee partagee : disponibilite des skills et colonne de sauvegarde.
Func _Test_XmasGiftRules_Seed()
    _Test_OpenSharedSeededDb()
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE id IN (84, 85) AND logic_key = 'offclass_open_gift' AND quick = 1 AND cost = 0"), 2, _
            "skills 84 / 85 : ouvrir un cadeau, rapide et gratuit")
    _eq(_Test_ScalarText("SELECT context FROM skill_availability WHERE skill_id = 84 AND condition_key = 'has_xmas_gift' AND enabled = 1"), _
            "teacher_lounge", "skill 84 : salle des profs, s'il reste un cadeau")
    _eq(_Test_ScalarText("SELECT context FROM skill_availability WHERE skill_id = 85 AND condition_key = 'has_xmas_gift' AND enabled = 1"), _
            "home", "skill 85 : maison, s'il reste un cadeau")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM pragma_table_info('teacher', 'save') WHERE name = 'xmas_gifts'"), 1, _
            "sauvegarde : colonne xmas_gifts")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE event = 'xmas'"), 8, "catalogue : huit objets de Noel")
EndFunc
