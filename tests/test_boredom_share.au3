#include-once
#include "..\src\BoredomShare.au3"
#include "_assert.au3"

; Tests de la regle de partage du skill « Transfert » (US #960).
;
; Contrat teste : le pot vaut 50 % de l'ennui de la cible ARRONDI AU SUPERIEUR,
; et il est reparti INTEGRALEMENT entre les voisins actifs -- le reste de la
; division entiere part a raison de +1 point aux premiers de la liste, jamais a
; la poubelle. La regression que ces tests attrapent est muette en jeu : des
; points d'ennui qui s'evaporent (ou qui se creent) au moment du transfert ne se
; voient qu'en recomptant les jauges de la table.

; Somme des parts distribuees a $iCount beneficiaires.
Func _Test_BsSum($iPot, $iCount)
    Local $iSum = 0
    For $i = 0 To $iCount - 1
        $iSum += BoredomShare_GetShare($iPot, $iCount, $i)
    Next
    Return $iSum
EndFunc

; Parts sous forme "a+b+c", pour comparer l'ORDRE de distribution du reste.
Func _Test_BsShares($iPot, $iCount)
    Local $sOut = ""
    For $i = 0 To $iCount - 1
        If $i > 0 Then $sOut &= "+"
        $sOut &= BoredomShare_GetShare($iPot, $iCount, $i)
    Next
    Return $sOut
EndFunc

Func Test_BoredomShare()
    _Test_Section("BoredomShare (Transfert #960)")

    ; --- Pot : moitie arrondie au superieur ---------------------------------
    _eq(BoredomShare_GetPot(5), 3, "Pot : ennui 5 -> 3 (arrondi au superieur)")
    _eq(BoredomShare_GetPot(4), 2, "Pot : ennui 4 -> 2")
    _eq(BoredomShare_GetPot(1), 1, "Pot : ennui 1 -> 1 (jamais arrondi a 0)")
    _eq(BoredomShare_GetPot(3), 2, "Pot : ennui 3 -> 2")
    _eq(BoredomShare_GetPot(100), 50, "Pot : ennui 100 -> 50")
    ; Sans ennui, rien ne part : le skill se contente de vider une jauge deja vide.
    _eq(BoredomShare_GetPot(0), 0, "Pot : ennui 0 -> 0")
    _eq(BoredomShare_GetPot(-3), 0, "Pot : ennui negatif -> 0")

    ; --- Cas de reference de l'US : ennui 5, 2 voisins ----------------------
    _eq(_Test_BsShares(BoredomShare_GetPot(5), 2), "2+1", "Ennui 5 / 2 voisins : 2 puis 1")

    ; --- Repartition exacte : le reste va aux PREMIERS ----------------------
    _eq(_Test_BsShares(3, 2), "2+1", "Pot 3 / 2 : le reste au premier")
    _eq(_Test_BsShares(4, 3), "2+1+1", "Pot 4 / 3 : le reste au premier")
    _eq(_Test_BsShares(5, 3), "2+2+1", "Pot 5 / 3 : le reste aux deux premiers")
    _eq(_Test_BsShares(6, 3), "2+2+2", "Pot 6 / 3 : division juste")
    _eq(_Test_BsShares(1, 1), "1", "Pot 1 / 1 voisin : tout au voisin")
    ; Pot plus petit que le nombre de voisins : les derniers repartent bredouilles
    ; plutot que de recevoir un point plancher qui gonflerait le total.
    _eq(_Test_BsShares(2, 3), "1+1+0", "Pot 2 / 3 : le troisieme ne recoit rien")
    _eq(_Test_BsShares(1, 4), "1+0+0+0", "Pot 1 / 4 : un seul voisin servi")

    ; --- Conservation : la somme des parts vaut exactement le pot ------------
    Local $bConserved = True
    For $iPot = 0 To 12
        For $iCount = 1 To 5
            If _Test_BsSum($iPot, $iCount) <> $iPot Then
                $bConserved = False
            EndIf
        Next
    Next
    _ok($bConserved, "Conservation : somme des parts = pot (pots 0-12, 1 a 5 voisins)")

    ; --- Garde-fous ---------------------------------------------------------
    _eq(BoredomShare_GetShare(3, 0, 0), 0, "Part : aucun voisin -> 0")
    _eq(BoredomShare_GetShare(0, 2, 0), 0, "Part : pot nul -> 0")
    _eq(BoredomShare_GetShare(3, 2, 2), 0, "Part : indice hors liste -> 0")
    _eq(BoredomShare_GetShare(3, 2, -1), 0, "Part : indice negatif -> 0")
EndFunc
