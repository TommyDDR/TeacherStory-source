#include-once

; Depenses de budget des actions (issue #1198).
;
; POURQUOI UN MODULE A PART : ces regles ne lisent aucun etat de jeu. Elles
; prennent un budget et un cout, et rendent une decision. Isolees ici, elles sont
; couvertes par tests\test_budget_rules.au3 -- alors que SkillsLogic.au3,
; StaffRoomLogic.au3 et BuyPopup.au3, qui les appellent, ne sont pas incluables
; hors du jeu.
;
; Trois actions coutent du budget, en plus de l'achat d'objets (dont les prix
; vivent dans la table items) :
;   - « Plus de choix » : 2 actions de plus pour le tour en cours ;
;   - engager un assistant pour le cours suivant ;
;   - changer les assistants proposes.
; Le budget n'est debite que si l'action a lieu : un budget insuffisant la refuse
; avec le message _Err_NotEnoughMoney, sans rien changer.
;
; En jeu, toute depense passe par Budget_Spend (SkillsLogic.au3), seul appelant
; de BudgetRules_Spend : il retire le budget et debloque l'emplacement au cadenas
; a la premiere depense (issue #1269). tests\test_budget_rules.au3 verifie
; qu'aucun autre fichier ne retire de budget.

;--- Couts --------------------------------------------------------------------

Global Const $BUDGET_COST_MORE_SLOTS = 10
Global Const $BUDGET_COST_CHOOSE_HELPER = 10
Global Const $BUDGET_COST_REROLL_HELPERS = 5

; Nombre d'actions ajoutees a la main par « Plus de choix ».
Global Const $BUDGET_MORE_SLOTS_COUNT = 2

; Le budget couvre-t-il le cout ? Un budget egal au cout suffit.
Func BudgetRules_CanAfford($iBudget, $iCost)
    Return (Int($iBudget) >= Int($iCost))
EndFunc

; Budget restant apres la depense. A n'appeler qu'apres BudgetRules_CanAfford :
; un budget insuffisant est rendu tel quel, jamais negatif.
Func BudgetRules_Spend($iBudget, $iCost)
    If Not BudgetRules_CanAfford($iBudget, $iCost) Then Return Int($iBudget)
    Return Int($iBudget) - Int($iCost)
EndFunc

;--- Emplacement au cadenas (issue #1269) ----------------------------------------

; Dans l'original, la case de gauche de la rangee des skills (skill 74, cadenas)
; se debloquait a vie au premier achat en banque (UnlockSlot, Manager.hx). La
; banque n'existe pas ici : la premiere depense de budget, quelle qu'elle soit,
; la remplace.

; Cette depense debloque-t-elle la case ? Seulement si elle ne l'etait pas encore
; et que la depense retire vraiment du budget : un cout nul ne compte pas.
Func BudgetRules_SpendUnlocksSlot($bSlotUnlocked, $iCost)
    If $bSlotUnlocked Then Return False
    Return (Int($iCost) > 0)
EndFunc

; Etat « case debloquee » apres une depense. Acquis a vie : il ne repasse jamais
; a faux.
Func BudgetRules_SlotUnlockedAfter($bSlotUnlocked, $iCost)
    If $bSlotUnlocked Then Return True
    Return BudgetRules_SpendUnlocksSlot($bSlotUnlocked, $iCost)
EndFunc

;--- « Plus de choix » : confirmation au premier achat du cours ------------------

; Le clic doit-il passer par la popup de confirmation ? Seulement tant que
; « Plus de choix » n'a pas encore ete achete pendant ce cours : les clics
; suivants achetent directement.
Func BudgetRules_MoreSlotsNeedsConfirm($bBoughtThisCourse)
    Return (Not $bBoughtThisCourse)
EndFunc

; Etat « deja achete pendant ce cours » apres une demande d'achat. Il ne passe a
; vrai que si le budget couvrait l'achat : un achat refuse faute de budget
; redemandera la confirmation.
Func BudgetRules_MoreSlotsBoughtAfter($bBoughtThisCourse, $iBudget)
    If $bBoughtThisCourse Then Return True
    Return BudgetRules_CanAfford($iBudget, $BUDGET_COST_MORE_SLOTS)
EndFunc
