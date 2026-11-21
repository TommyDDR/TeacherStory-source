#include-once
#include "..\src\XpBarFxRules.au3"
#include "_assert.au3"

; Jauge d'XP pleine : alternance de couleurs (issue #1365).
;
; Contrat teste :
;
;   1. LE FONDU : part du second etat a 0 au depart, 1 apres 500 ms, de nouveau
;      0 apres 1 s ; lineaire ; periodique ; temps negatif ou duree nulle sans
;      erreur.
;   2. LE MELANGE : bornes exactes, canal par canal, alpha compris, arrondi.

Func Test_XpBarFxRules()
    _Test_Section("Jauge d'XP pleine (#1365)")

    ; --- 1. Fondu -------------------------------------------------------------
    _eq(XpBarFxRules_GetBlend(0), 0, "fondu : premier etat au depart")
    _eq(XpBarFxRules_GetBlend(250), 0.5, "fondu : moitie a 250 ms")
    _eq(XpBarFxRules_GetBlend(500), 1, "fondu : second etat a 500 ms")
    _eq(XpBarFxRules_GetBlend(750), 0.5, "fondu retour : moitie a 750 ms")
    _eq(XpBarFxRules_GetBlend(1000), 0, "fondu retour : premier etat a 1 s")
    _eq(XpBarFxRules_GetBlend(1250), 0.5, "fondu : periodique (1,25 s)")
    _eq(XpBarFxRules_GetBlend(10500), 1, "fondu : periodique (10,5 s)")
    _eq(XpBarFxRules_GetBlend(-100), 0, "fondu : temps negatif = depart")
    _eq(XpBarFxRules_GetBlend(300, 0), 0, "fondu : duree nulle sans erreur")
    _eq(XpBarFxRules_GetBlend(100, 200), 0.5, "fondu : duree en parametre")

    ; --- 2. Melange -----------------------------------------------------------
    _eq(XpBarFxRules_LerpArgb(0xFFFFC400, 0xFFACE400, 0), 0xFFFFC400, "melange a 0 : premiere couleur")
    _eq(XpBarFxRules_LerpArgb(0xFFFFC400, 0xFFACE400, 1), 0xFFACE400, "melange a 1 : seconde couleur")
    _eq(XpBarFxRules_LerpArgb(0xFF000000, 0xFF0A1420, 0.5), 0xFF050A10, "melange a mi-chemin, canal par canal")
    _eq(XpBarFxRules_LerpArgb(0x00000000, 0xFF000000, 0.5), 0x80000000, "melange de l'alpha, arrondi")
    _eq(XpBarFxRules_LerpArgb(0xFF000000, 0xFF000003, 0.5), 0xFF000002, "arrondi a l'entier le plus proche")
EndFunc
