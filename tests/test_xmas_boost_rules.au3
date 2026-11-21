#include-once
#include "..\src\XmasBoostRules.au3"
#include "_assert.au3"

; Bonus de gains de Noel (issue #1390).
;
; Contrat teste :
;
;   1. HORS NOEL : aucun montant n'est modifie.
;   2. A NOEL : montant x 1,2, arrondi a l'entier le plus proche.
;   3. MONTANT NUL OU NEGATIF : jamais majore.

Func Test_XmasBoostRules()
    _Test_Section("Bonus de gains de Noel (#1390)")

    ; --- 1. Hors Noel ----------------------------------------------------------
    _eq(XmasBoostRules_Apply(50, False), 50, "hors Noel : XP de mission inchangee")
    _eq(XmasBoostRules_Apply(7, False), 7, "hors Noel : budget inchange")

    ; --- 2. A Noel -------------------------------------------------------------
    _eq(XmasBoostRules_Apply(50, True), 60, "a Noel : 50 devient 60")
    _eq(XmasBoostRules_Apply(120, True), 144, "a Noel : 120 devient 144")
    _eq(XmasBoostRules_Apply(3, True), 4, "a Noel : 3,6 arrondi a 4")
    _eq(XmasBoostRules_Apply(6, True), 7, "a Noel : 7,2 arrondi a 7")
    _eq(XmasBoostRules_Apply(1, True), 1, "a Noel : 1,2 arrondi a 1")
    _eq(XmasBoostRules_Apply("15", True), 18, "montant en texte")

    ; --- 3. Nul ou negatif -----------------------------------------------------
    _eq(XmasBoostRules_Apply(0, True), 0, "a Noel : zero reste zero")
    _eq(XmasBoostRules_Apply(-5, True), -5, "a Noel : negatif jamais majore")
EndFunc
