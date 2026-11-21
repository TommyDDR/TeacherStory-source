#include-once
#include "..\src\HomeValeurRules.au3"
#include "_assert.au3"

; Cadres "valeur" du mur de la chambre : emplacements et regles d'affichage
; (issues #399, #1373).
;
; Contrat teste :
;
;   1. LES EMPLACEMENTS : neuf cadres, le dernier (retourne) cache derriere la
;      pile de papier.
;   2. LE DEBLOCAGE : grade - 1 cadres debloques, le neuvieme au grade 10.
;   3. L'AFFICHAGE : dans la chambre, le cadre cache n'existe qu'une fois la
;      pile partie ; la vue « Chez soi » dessine tout.

Func Test_HomeValeurRules()
    _Test_Section("Cadres valeur de la chambre (#1373)")

    ; --- 1. Emplacements --------------------------------------------------------
    _eq($HOME_VALEUR_SLOT_COUNT, 9, "neuf emplacements")
    _eq(UBound($HOME_VALEUR_SLOT_X), $HOME_VALEUR_SLOT_COUNT, "une abscisse par emplacement")
    _eq(UBound($HOME_VALEUR_SLOT_Y), $HOME_VALEUR_SLOT_COUNT, "une ordonnee par emplacement")
    _eq(UBound($HOME_VALEUR_SLOT_FLIP), $HOME_VALEUR_SLOT_COUNT, "un sens par emplacement")
    _eq($HOME_VALEUR_PILE_SLOT, 8, "le cadre cache est le dernier")
    _ok($HOME_VALEUR_SLOT_FLIP[$HOME_VALEUR_PILE_SLOT], "le cadre cache est retourne (valeur flip)")

    ; --- 2. Deblocage -----------------------------------------------------------
    _eq(HomeValeurRules_UnlockedCount(1), 0, "grade 1 : aucun cadre")
    _eq(HomeValeurRules_UnlockedCount(0), 0, "grade invalide : jamais negatif")
    _eq(HomeValeurRules_UnlockedCount(10), 9, "grade 10 : neuf cadres")
    _ok(Not HomeValeurRules_IsSlotUnlocked($HOME_VALEUR_PILE_SLOT, 9), "grade 9 : cadre cache encore vide")
    _ok(HomeValeurRules_IsSlotUnlocked($HOME_VALEUR_PILE_SLOT, 10), "grade 10 : cadre cache debloque")
    _ok(HomeValeurRules_IsSlotUnlocked(7, 9), "grade 9 : huitieme cadre debloque")
    _ok(Not HomeValeurRules_IsSlotUnlocked(9, 99), "emplacement hors liste : jamais debloque")
    _ok(Not HomeValeurRules_IsSlotUnlocked(-1, 99), "emplacement negatif : jamais debloque")

    ; --- 3. Affichage -----------------------------------------------------------
    _ok(Not HomeValeurRules_IsSlotShown($HOME_VALEUR_PILE_SLOT, False), "chambre, pile debout : cadre cache absent")
    _ok(HomeValeurRules_IsSlotShown($HOME_VALEUR_PILE_SLOT, True), "chambre, pile partie : cadre cache visible")
    _ok(HomeValeurRules_IsSlotShown(0, False), "chambre, pile debout : les autres cadres restent")
    _ok(HomeValeurRules_IsSlotShown($HOME_VALEUR_PILE_SLOT, False, True), "Chez soi : cadre cache toujours dessine")
    _ok(Not HomeValeurRules_IsSlotShown($HOME_VALEUR_SLOT_COUNT, True, True), "emplacement hors liste : jamais dessine")
EndFunc
