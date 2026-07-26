#include-once

Global Enum _
    $ITEM_DEF_ID = 0, _
    $ITEM_DEF_HUD_SLOT, _
    $ITEM_DEF_VARIANT, _
    $ITEM_DEF_NAME, _
    $ITEM_DEF_DESC, _
    $ITEM_DEF_FLAVOR, _
    $ITEM_DEF_ALWAYS, _
    $ITEM_DEF_FRAME, _
    $ITEM_DEF_HEAL_BASE, _
    $ITEM_DEF_PACK_1, _
    $ITEM_DEF_PACK_2, _
    $ITEM_DEF_COST_1, _
    $ITEM_DEF_COST_2, _
    $ITEM_DEF_MAX

Global $g_aItemDefs[0][$ITEM_DEF_MAX]
Global $g_aItemIdToIndex[0]

Func Items_LoadDefinitions()
    ReDim $g_aItemDefs[0][$ITEM_DEF_MAX]
    ReDim $g_aItemIdToIndex[0]

    Local $aRows[0][$ITEM_DEF_MAX]
    If Not ItemsDb_LoadDefinitions($aRows) Then
        Return False
    EndIf

    ReDim $g_aItemDefs[UBound($aRows)][$ITEM_DEF_MAX]
    For $i = 0 To UBound($aRows) - 1
        For $j = 0 To $ITEM_DEF_MAX - 1
            $g_aItemDefs[$i][$j] = $aRows[$i][$j]
        Next
    Next

    Local $iMaxId = -1
    For $i = 0 To UBound($g_aItemDefs) - 1
        If Int($g_aItemDefs[$i][$ITEM_DEF_ID]) > $iMaxId Then
            $iMaxId = Int($g_aItemDefs[$i][$ITEM_DEF_ID])
        EndIf
    Next
    If $iMaxId >= 0 Then
        ReDim $g_aItemIdToIndex[$iMaxId + 1]
        For $i = 0 To UBound($g_aItemIdToIndex) - 1
            $g_aItemIdToIndex[$i] = -1
        Next
        For $i = 0 To UBound($g_aItemDefs) - 1
            $g_aItemIdToIndex[Int($g_aItemDefs[$i][$ITEM_DEF_ID])] = $i
        Next
    EndIf

    Return (UBound($g_aItemDefs) > 0)
EndFunc

Func Items_GetIndexById($iItemId)
    $iItemId = Int($iItemId)
    If $iItemId < 0 Or $iItemId >= UBound($g_aItemIdToIndex) Then
        Return -1
    EndIf
    Return Int($g_aItemIdToIndex[$iItemId])
EndFunc

Func Items_GetValueById($iItemId, $iField, $vDefault = "")
    Local $iIndex = Items_GetIndexById($iItemId)
    If $iIndex < 0 Then
        Return $vDefault
    EndIf
    Return $g_aItemDefs[$iIndex][$iField]
EndFunc

Func Items_GetActiveDefinitionIdByHudIndex($iHudItemIndex)
    Switch Int($iHudItemIndex)
        Case 0
            Return Teacher_GetDrinkType()
        Case 1
            Return 3
        Case 2
            Return 4
    EndSwitch
    Return -1
EndFunc

Func Items_GetPopupNameByHudIndex($iHudItemIndex)
    Local $iItemId = Items_GetActiveDefinitionIdByHudIndex($iHudItemIndex)
    If $iItemId < 0 Then
        Return ""
    EndIf
    Return String(Items_GetValueById($iItemId, $ITEM_DEF_NAME, ""))
EndFunc

Func Items_GetPopupDescByHudIndex($iHudItemIndex)
    Local $iItemId = Items_GetActiveDefinitionIdByHudIndex($iHudItemIndex)
    If $iItemId < 0 Then
        Return ""
    EndIf

    Local $sDesc = String(Items_GetValueById($iItemId, $ITEM_DEF_DESC, ""))
    If Int($iHudItemIndex) = 0 Then
        $sDesc = StringReplace($sDesc, "::OBJHEAL::", String(Items_GetDrinkHealAmountByDrinkType(Teacher_GetDrinkType())))
    EndIf
    Return $sDesc
EndFunc

Func Items_GetDrinkHealAmountByDrinkType($iDrinkType)
    Local $iItemId = Int($iDrinkType)
    If $iItemId < $PROF_DRINK_TYPE_GLASS Or $iItemId > $PROF_DRINK_TYPE_JERRICAN Then
        $iItemId = $PROF_DRINK_TYPE_GLASS
    EndIf

    ; Boost des objets de soin (passif heal_item_boost_pct), en % cumulés.
    Local $iHeal = Int(Items_GetValueById($iItemId, $ITEM_DEF_HEAL_BASE, 0))
    Local $iBoostPct = SkillChoice_GetPassiveTotal("heal_item_boost_pct")
    If $iHeal > 0 And $iBoostPct > 0 Then
        $iHeal = Int(($iHeal * (100 + $iBoostPct)) / 100)
    EndIf
    Return $iHeal
EndFunc

; Prix d'achat effectif d'un objet : cost_1 réduit par le passif
; buy_price_discount_pct (% cumulés), avec un minimum de 1.
Func Items_GetBuyCostById($iItemId)
    Return Items_GetBuyCostByIdAndPack($iItemId, 1)
EndFunc

; Prix d'achat effectif du pack demandé ($iPackNum = 1 ou 2) : cost_1/cost_2
; réduit par le passif buy_price_discount_pct (% cumulés), avec un minimum de 1.
Func Items_GetBuyCostByIdAndPack($iItemId, $iPackNum)
    Local $iField = ($iPackNum = 2) ? $ITEM_DEF_COST_2 : $ITEM_DEF_COST_1
    Local $iCost = Int(Items_GetValueById($iItemId, $iField, 0))
    If $iCost <= 0 Then
        Return $iCost
    EndIf

    Local $iDiscountPct = SkillChoice_GetPassiveTotal("buy_price_discount_pct")
    If $iDiscountPct > 0 Then
        $iCost = Int(($iCost * (100 - $iDiscountPct)) / 100)
        If $iCost < 1 Then
            $iCost = 1
        EndIf
    EndIf
    Return $iCost
EndFunc

; Quantité livrée par le pack demandé ($iPackNum = 1 ou 2).
Func Items_GetBuyQtyByIdAndPack($iItemId, $iPackNum)
    Local $iField = ($iPackNum = 2) ? $ITEM_DEF_PACK_2 : $ITEM_DEF_PACK_1
    Return Int(Items_GetValueById($iItemId, $iField, 0))
EndFunc
