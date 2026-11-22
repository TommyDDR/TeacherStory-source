#include-once
#include "..\src\ChezSoiIconTipRules.au3"
#include "_assert.au3"

; Tests des regles des popups de survol des encarts Chapeaux / Assistants de
; l'ecran Chez soi (issue #1396).
;
; Contrat teste :
;   1. ETAT d'une case d'assistant : debloque, jauge (s'il reste un palier),
;      verrouille.
;   2. GRADE de deblocage d'un chapeau : case N -> grade N + 1.
;   3. MAJUSCULE initiale du metier, accents compris.
;   4. CASE sous le point : grille, interstices et cases hors total exclus.

Func Test_ChezSoiIconTipRules()
    _Test_Section("ChezSoiIconTipRules")

    ; --- Etat d'une case d'assistant -------------------------------------------
    _eq(ChezSoiIconTipRules_AssistantSlotState(0, 2, True), $CHEZ_SOI_ASSISTANT_SLOT_UNLOCKED, "case 0 sur 2 debloques : debloquee")
    _eq(ChezSoiIconTipRules_AssistantSlotState(1, 2, True), $CHEZ_SOI_ASSISTANT_SLOT_UNLOCKED, "case 1 sur 2 debloques : debloquee")
    _eq(ChezSoiIconTipRules_AssistantSlotState(2, 2, True), $CHEZ_SOI_ASSISTANT_SLOT_NEXT, "case suivante : jauge")
    _eq(ChezSoiIconTipRules_AssistantSlotState(3, 2, True), $CHEZ_SOI_ASSISTANT_SLOT_LOCKED, "au-dela de la jauge : verrouillee")
    _eq(ChezSoiIconTipRules_AssistantSlotState(2, 2, False), $CHEZ_SOI_ASSISTANT_SLOT_LOCKED, "plus de palier : pas de jauge")
    _eq(ChezSoiIconTipRules_AssistantSlotState(0, 0, True), $CHEZ_SOI_ASSISTANT_SLOT_NEXT, "aucun debloque : jauge en case 0")

    ; --- Grade de deblocage d'un chapeau ---------------------------------------
    _eq(ChezSoiIconTipRules_HatUnlockGrade(1), 2, "chapeau 1 : grade 2")
    _eq(ChezSoiIconTipRules_HatUnlockGrade(8), 9, "chapeau 8 : grade 9")

    ; --- Majuscule initiale ----------------------------------------------------
    _eq(ChezSoiIconTipRules_CapitalizeFirst("shérif"), "Shérif", "metier simple")
    _eq(ChezSoiIconTipRules_CapitalizeFirst("grand prêtre"), "Grand prêtre", "seule la 1re lettre")
    _eq(ChezSoiIconTipRules_CapitalizeFirst("écuyer"), "Écuyer", "initiale accentuee")
    _eq(ChezSoiIconTipRules_CapitalizeFirst("  "), "", "vide")

    ; --- Case sous le point ----------------------------------------------------
    ; Grille en (10, 20), 3 cases par ligne de 40 px espacees de 6 px, 5 cases.
    _eq(ChezSoiIconTipRules_SlotAt(10, 20, 10, 20, 3, 40, 6, 5), 0, "coin de la 1re case")
    _eq(ChezSoiIconTipRules_SlotAt(49, 59, 10, 20, 3, 40, 6, 5), 0, "dernier pixel de la 1re case")
    _eq(ChezSoiIconTipRules_SlotAt(52, 30, 10, 20, 3, 40, 6, 5), -1, "interstice horizontal")
    _eq(ChezSoiIconTipRules_SlotAt(56, 30, 10, 20, 3, 40, 6, 5), 1, "2e case")
    _eq(ChezSoiIconTipRules_SlotAt(30, 62, 10, 20, 3, 40, 6, 5), -1, "interstice vertical")
    _eq(ChezSoiIconTipRules_SlotAt(56, 66, 10, 20, 3, 40, 6, 5), 4, "2e ligne, 2e case")
    _eq(ChezSoiIconTipRules_SlotAt(102, 66, 10, 20, 3, 40, 6, 5), -1, "case hors total")
    _eq(ChezSoiIconTipRules_SlotAt(148, 30, 10, 20, 3, 40, 6, 5), -1, "au-dela de la derniere colonne")
    _eq(ChezSoiIconTipRules_SlotAt(9, 30, 10, 20, 3, 40, 6, 5), -1, "a gauche de la grille")
EndFunc
