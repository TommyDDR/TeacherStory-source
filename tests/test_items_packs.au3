#include-once
#include "..\src\ItemsDb.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests des prix et quantites d'achat d'objets (popup d'achat #830, livraison
; #831). Le montant debite et la quantite livree viennent de ItemsModel : une
; erreur y passe inapercue en jeu (le joueur ne voit qu'un budget qui bouge).
;
; ItemsModel appelle SkillChoice_GetPassiveTotal pour la remise. SkillChoice
; n'est pas incluable dans la suite (il tire toute la couche de rendu), donc on
; en fournit un bouchon pilote par $g_iTestPassiveDiscount / $g_iTestPassiveHeal.
; A RETIRER si SkillChoice.au3 entre un jour dans la suite (doublon de Func).
Global $g_iTestPassiveDiscount = 0
Global $g_iTestPassiveHeal = 0

Func SkillChoice_GetPassiveTotal($sLogicKey)
    Switch $sLogicKey
        Case "buy_price_discount_pct"
            Return $g_iTestPassiveDiscount
        Case "heal_item_boost_pct"
            Return $g_iTestPassiveHeal
    EndSwitch
    Return 0
EndFunc

Func Test_ItemsPacks()
    _Test_Section("Items packs")
    _Test_OpenSharedSeededDb()

    _ok(Items_LoadDefinitions(), "Items_LoadDefinitions() sur la base seedee")
    _ok(UBound($g_aItemDefs) >= 6, "au moins 6 definitions d'objets chargees")

    ; --- Index par id : bornes ----------------------------------------------
    _ok(Items_GetIndexById(0) >= 0, "GetIndexById(0) trouve le verre de Batoit")
    _eq(Items_GetIndexById(-1), -1, "GetIndexById(-1) -> -1")
    _eq(Items_GetIndexById(9999), -1, "GetIndexById(hors table) -> -1")
    _eq(Items_GetValueById(9999, $ITEM_DEF_NAME, "defaut"), "defaut", "GetValueById(id inconnu) -> valeur par defaut")

    ; --- Quantites livrees par pack -----------------------------------------
    Local $iPack1 = Int(Items_GetValueById(0, $ITEM_DEF_PACK_1, 0))
    Local $iPack2 = Int(Items_GetValueById(0, $ITEM_DEF_PACK_2, 0))
    _eq(Items_GetBuyQtyByIdAndPack(0, 1), $iPack1, "GetBuyQtyByIdAndPack pack 1 = colonne pack_1")
    _eq(Items_GetBuyQtyByIdAndPack(0, 2), $iPack2, "GetBuyQtyByIdAndPack pack 2 = colonne pack_2")
    ; Tout numero de pack autre que 2 retombe sur le pack 1 (garde-fou appelants).
    _eq(Items_GetBuyQtyByIdAndPack(0, 0), $iPack1, "GetBuyQtyByIdAndPack pack 0 -> pack 1")
    _eq(Items_GetBuyQtyByIdAndPack(0, 3), $iPack1, "GetBuyQtyByIdAndPack pack 3 -> pack 1")
    _eq(Items_GetBuyQtyByIdAndPack(9999, 1), 0, "GetBuyQtyByIdAndPack(id inconnu) -> 0")

    ; --- Prix sans remise ---------------------------------------------------
    $g_iTestPassiveDiscount = 0
    Local $iCost1 = Int(Items_GetValueById(0, $ITEM_DEF_COST_1, 0))
    Local $iCost2 = Int(Items_GetValueById(0, $ITEM_DEF_COST_2, 0))
    _eq(Items_GetBuyCostByIdAndPack(0, 1), $iCost1, "prix pack 1 sans remise = cost_1")
    _eq(Items_GetBuyCostByIdAndPack(0, 2), $iCost2, "prix pack 2 sans remise = cost_2")
    _eq(Items_GetBuyCostById(0), $iCost1, "GetBuyCostById = prix du pack 1")
    _eq(Items_GetBuyCostByIdAndPack(0, 3), $iCost1, "prix d'un numero de pack inconnu -> pack 1")
    _eq(Items_GetBuyCostByIdAndPack(9999, 1), 0, "prix d'un id inconnu -> 0")

    ; --- Prix avec remise (passif buy_price_discount_pct) -------------------
    ; Remise en % cumules, resultat tronque par Int (jamais arrondi au-dessus).
    $g_iTestPassiveDiscount = 30
    _eq(Items_GetBuyCostByIdAndPack(0, 1), Int(($iCost1 * 70) / 100), "remise 30 % sur le pack 1")
    _eq(Items_GetBuyCostByIdAndPack(0, 2), Int(($iCost2 * 70) / 100), "remise 30 % sur le pack 2")
    $g_iTestPassiveDiscount = 33
    _eq(Items_GetBuyCostByIdAndPack(0, 1), Int(($iCost1 * 67) / 100), "remise 33 % tronquee vers le bas")
    ; Plancher : un objet reste payant meme avec une remise extreme.
    $g_iTestPassiveDiscount = 99
    _ok(Items_GetBuyCostByIdAndPack(0, 1) >= 1, "remise 99 % : prix plancher a 1")
    $g_iTestPassiveDiscount = 100
    _eq(Items_GetBuyCostByIdAndPack(0, 1), 1, "remise 100 % : prix plancher a 1")
    $g_iTestPassiveDiscount = 0

    ; --- Coherence economique du seed ---------------------------------------
    ; Le pack 2 est le "gros" pack : plus d'unites, plus cher au total, mais
    ; moins cher a l'unite (sinon la popup d'achat propose un mauvais deal).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE pack_1 < 1 OR pack_2 <= pack_1"), 0, "items : pack_2 livre plus d'unites que pack_1")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE cost_1 < 1 OR cost_2 <= cost_1"), 0, "items : pack_2 coute plus cher au total que pack_1")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE cost_2 * pack_1 >= cost_1 * pack_2"), 0, "items : pack_2 moins cher a l'unite que pack_1")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE name = '' OR desc = ''"), 0, "items : nom et description non vides")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE always_use NOT IN (0, 1)"), 0, "items : always_use booleen")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE hud_slot < 0 OR variant < 0 OR frame < 0"), 0, "items : hud_slot, variant et frame positifs")
    ; Les 3 boissons (slot 0) soignent, et leur description porte ::OBJHEAL::.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE hud_slot = 0 AND heal_base < 1"), 0, "items : toute boisson a un soin de base")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM items WHERE hud_slot = 0 AND desc NOT LIKE '%::OBJHEAL::%'"), 0, "items : la description des boissons porte ::OBJHEAL::")
    ; Un seul objet par couple (hud_slot, variant) : le HUD indexe la-dessus.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM (SELECT hud_slot, variant FROM items GROUP BY hud_slot, variant HAVING COUNT(*) > 1)"), 0, "items : couple (hud_slot, variant) unique")
EndFunc
