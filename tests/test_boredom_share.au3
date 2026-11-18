#include-once
#include "..\src\BoredomShare.au3"
#include "_assert.au3"

; Tests de la regle de partage du skill « Transfert » (issue #1212, Solver
; methode 4783) : la cible perd la moitie arrondie de son ennui, chaque voisin
; de table en recoit la part entiere, le reste est perdu.

Func Test_BoredomShare()
    _Test_Section("BoredomShare (Transfert #1212)")

    ; --- Moitie perdue par la cible : Math.round(ennui / 2) ------------------
    _eq(BoredomShare_GetPot(5), 3, "Pot : ennui 5 -> 3 (2,5 arrondi vers le haut)")
    _eq(BoredomShare_GetPot(4), 2, "Pot : ennui 4 -> 2")
    _eq(BoredomShare_GetPot(1), 1, "Pot : ennui 1 -> 1 (0,5 arrondi vers le haut)")
    _eq(BoredomShare_GetPot(3), 2, "Pot : ennui 3 -> 2")
    _eq(BoredomShare_GetPot(100), 50, "Pot : ennui 100 -> 50")
    _eq(BoredomShare_GetPot(0), 0, "Pot : ennui 0 -> 0")
    _eq(BoredomShare_GetPot(-3), 0, "Pot : ennui negatif -> 0")

    ; --- Part de chaque voisin : arrondie en dessous, le reste est perdu -----
    _eq(BoredomShare_GetShare(3, 2), 1, "Pot 3 / 2 voisins : 1 chacun, 1 point perdu")
    _eq(BoredomShare_GetShare(4, 2), 2, "Pot 4 / 2 voisins : 2 chacun")
    _eq(BoredomShare_GetShare(5, 3), 1, "Pot 5 / 3 voisins : 1 chacun")
    _eq(BoredomShare_GetShare(6, 3), 2, "Pot 6 / 3 voisins : division juste")
    _eq(BoredomShare_GetShare(1, 1), 1, "Pot 1 / 1 voisin : tout au voisin")
    _eq(BoredomShare_GetShare(1, 2), 0, "Pot 1 / 2 voisins : personne ne recoit rien")
    _eq(BoredomShare_GetShare(2, 3), 0, "Pot 2 / 3 voisins : personne ne recoit rien")

    ; --- Garde-fous ---------------------------------------------------------
    _eq(BoredomShare_GetShare(3, 0), 0, "Part : aucun voisin -> 0")
    _eq(BoredomShare_GetShare(0, 2), 0, "Part : pot nul -> 0")
EndFunc
