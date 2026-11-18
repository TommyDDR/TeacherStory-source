#include-once
#include "..\src\BudgetRules.au3"
#include "..\src\Localization.au3"
#include "_assert.au3"

; Depenses de budget des actions (issue #1198) : couts de « Plus de choix », de
; l'engagement d'un assistant et du changement d'assistants, refus quand le budget
; manque, et confirmation de « Plus de choix » au premier achat du cours.

Func Test_BudgetRules()
    _Test_Section("Couts en budget des actions (#1198)")

    ; --- Couts ---------------------------------------------------------------
    _eq($BUDGET_COST_MORE_SLOTS, 10, "« Plus de choix » coute 10")
    _eq($BUDGET_COST_CHOOSE_HELPER, 10, "engager un assistant coute 10")
    _eq($BUDGET_COST_REROLL_HELPERS, 5, "changer les assistants coute 5")
    _eq($BUDGET_MORE_SLOTS_COUNT, 2, "« Plus de choix » ajoute 2 actions")

    ; --- Le budget couvre-t-il le cout ? ---------------------------------------
    _ok(BudgetRules_CanAfford(10, 10), "un budget egal au cout suffit")
    _ok(BudgetRules_CanAfford(250, 10), "un budget superieur suffit")
    _ok(Not BudgetRules_CanAfford(9, 10), "il manque 1 : refus")
    _ok(Not BudgetRules_CanAfford(0, 5), "budget vide : refus")
    _ok(BudgetRules_CanAfford(0, 0), "un cout nul est toujours couvert")
    _ok(BudgetRules_CanAfford("12", "10"), "les valeurs lues en base (chaines) sont comparees en nombres")
    _ok(Not BudgetRules_CanAfford("9", "10"), "9 < 10 meme en chaines (pas de comparaison alphabetique)")

    ; --- Depense ---------------------------------------------------------------
    _eq(BudgetRules_Spend(100, $BUDGET_COST_MORE_SLOTS), 90, "100 - 10 = 90")
    _eq(BudgetRules_Spend(10, $BUDGET_COST_CHOOSE_HELPER), 0, "le budget peut tomber a 0")
    _eq(BudgetRules_Spend(5, $BUDGET_COST_REROLL_HELPERS), 0, "5 - 5 = 0")
    _eq(BudgetRules_Spend(4, $BUDGET_COST_REROLL_HELPERS), 4, "budget insuffisant : rien n'est debite")
    _eq(BudgetRules_Spend(0, $BUDGET_COST_MORE_SLOTS), 0, "le budget ne devient jamais negatif")

    ; --- « Plus de choix » : confirmation au premier achat du cours -------------
    _ok(BudgetRules_MoreSlotsNeedsConfirm(False), "premier achat du cours : popup de confirmation")
    _ok(Not BudgetRules_MoreSlotsNeedsConfirm(True), "achats suivants : sans popup")

    _ok(BudgetRules_MoreSlotsBoughtAfter(False, 10), "achat couvert par le budget : compte comme fait")
    _ok(Not BudgetRules_MoreSlotsBoughtAfter(False, 9), "achat refuse faute de budget : la popup sera redemandee")
    _ok(BudgetRules_MoreSlotsBoughtAfter(True, 0), "deja achete pendant ce cours : le reste, meme budget vide")

    ; Un cours entier : popup, achat, puis achats directs jusqu'a epuisement.
    Local $bBought = False
    Local $iBudget = 25
    Local $sTrace = ""
    For $iTurn = 1 To 4
        $sTrace &= (BudgetRules_MoreSlotsNeedsConfirm($bBought) ? "P" : "D")
        $bBought = BudgetRules_MoreSlotsBoughtAfter($bBought, $iBudget)
        If BudgetRules_CanAfford($iBudget, $BUDGET_COST_MORE_SLOTS) Then
            $iBudget = BudgetRules_Spend($iBudget, $BUDGET_COST_MORE_SLOTS)
            $sTrace &= "+"
        Else
            $sTrace &= "x"
        EndIf
    Next
    _eq($sTrace, "P+D+DxDx", "25 de budget : popup puis achat, achat direct, puis refus sans popup")
    _eq($iBudget, 5, "deux achats debites, les refus ne coutent rien")

    ; --- Textes des lignes de la popup -----------------------------------------
    ; Chaque ligne porte son cout (::cost::) et le marqueur _{budget}, que le
    ; rendu remplace par l'icone de budget dans le fil du texte.
    L10n_Init("fr")
    Local $aKeys[3] = ["BuyMoreSlots", "ChooseHelperCost", "RerollHelpers"]
    Local $aCosts[3] = [$BUDGET_COST_MORE_SLOTS, $BUDGET_COST_CHOOSE_HELPER, $BUDGET_COST_REROLL_HELPERS]
    For $i = 0 To 2
        Local $mParams[]
        $mParams["cost"] = $aCosts[$i]
        Local $sLine = L10n_Get($aKeys[$i], $mParams)
        _ok(StringInStr($sLine, " " & $aCosts[$i] & "_{budget}") > 0, $aKeys[$i] & " : cout suivi de l'icone de budget (" & $sLine & ")")
        _ok(StringInStr($sLine, "::") = 0, $aKeys[$i] & " : tous les ::param:: substitues")
    Next

    ; Messages lies : « deja engage » nomme l'assistant, la bulle aussi.
    Local $mName[]
    $mName["sname"] = "Tizoc"
    _ok(StringInStr(L10n_Get("HelperAlreadyChosen", $mName), "Tizoc") > 0, "HelperAlreadyChosen nomme l'assistant")
    _eq(L10n_Get("ChooseHelperTitle", $mName), "Engager Tizoc pour le cours suivant", "ChooseHelperTitle nomme l'assistant")
    _ok(L10n_Has("_Err_NotEnoughMoney"), "le message de budget insuffisant existe")
EndFunc
