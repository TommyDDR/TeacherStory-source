#include-once
#include "..\src\LifeBarRules.au3"
#include "_assert.au3"

; Tests de la betise d'un eleve d'un cours a l'autre (issue #1260).
;
; Contrat teste :
;   1. LA BASE suit l'iq : [2, 2, 3, 3, 4, 4, 5] pour -3..+3.
;   2. LA PROGRESSION : +1 par tranche de 3 points de note gagnes depuis la note
;      de depart (tronque), rien pour une note qui baisse.
;   3. LES CARACTERES : modKnow s'ajoute, jamais sous 1.
;   4. LE TIRAGE DE L'IQ : uniforme -3..+3 sur [0, 1[, decale par le
;      modificateur d'iq des caracteres, borne a -3..+3.

Func Test_LifeBarRules()
    _Test_Section("LifeBarRules")

    ; --- Base par iq ------------------------------------------------------------
    Local $aBase[7] = [2, 2, 3, 3, 4, 4, 5]
    For $iIq = -3 To 3
        _eq(LifeBarRules_Next(10, 10, $iIq, 0), $aBase[$iIq + 3], "base, iq " & $iIq)
    Next
    _eq(LifeBarRules_Next(10, 10, -9, 0), 2, "iq hors bornes ramene a -3")
    _eq(LifeBarRules_Next(10, 10, 9, 0), 5, "iq hors bornes ramene a +3")

    ; --- Progression de la note ----------------------------------------------------
    _eq(LifeBarRules_Next(12.9, 10, 0, 0), 3, "2,9 points gagnes : rien de plus")
    _eq(LifeBarRules_Next(13, 10, 0, 0), 4, "3 points gagnes : +1")
    _eq(LifeBarRules_Next(15.5, 10, 0, 0), 4, "5,5 points gagnes : +1")
    _eq(LifeBarRules_Next(16, 10, 0, 0), 5, "6 points gagnes : +2")
    _eq(LifeBarRules_Next(19, 10, 3, 0), 8, "9 points gagnes, iq +3 : 5 + 3")
    _eq(LifeBarRules_Next(7, 10, 0, 0), 3, "note qui baisse : base seule")

    ; --- Caracteres (modKnow) ---------------------------------------------------
    _eq(LifeBarRules_Next(10, 10, 0, 2), 5, "Lent : +2")
    _eq(LifeBarRules_Next(13, 10, 0, 1), 5, "+1 de note et +1 de caractere")
    _eq(LifeBarRules_Next(10, 10, -3, -5), 1, "jamais moins d'un point")

    ; --- Tirage de l'iq ---------------------------------------------------------
    _eq(LifeBarRules_RollIq(0, 0), -3, "tirage 0 : -3")
    _eq(LifeBarRules_RollIq(0.5, 0), 0, "tirage 0,5 : 0")
    _eq(LifeBarRules_RollIq(0.9999, 0), 3, "tirage presque 1 : +3")
    _eq(LifeBarRules_RollIq(1, 0), 3, "tirage 1 (hors contrat) : +3")
    _eq(LifeBarRules_RollIq(0, 2), -1, "Nul : tirage + 2")
    _eq(LifeBarRules_RollIq(0.9999, 2), 3, "Nul : borne a +3")
    _eq(LifeBarRules_RollIq(0.5, -1), -1, "Intello : tirage - 1")
    _eq(LifeBarRules_RollIq(0, -1), -3, "Intello : borne a -3")

    ; Chaque valeur de -3 a +3 sort pour une meme largeur de tirage.
    Local $aCount[7] = [0, 0, 0, 0, 0, 0, 0]
    For $i = 0 To 699
        $aCount[LifeBarRules_RollIq($i / 700, 0) + 3] += 1
    Next
    For $i = 0 To 6
        _eq($aCount[$i], 100, "tirage uniforme, iq " & ($i - 3))
    Next
EndFunc
