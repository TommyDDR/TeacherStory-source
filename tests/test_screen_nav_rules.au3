#include-once
#include "..\src\ScreenNavRules.au3"
#include "_assert.au3"

; Touche Retour arriere : historique des ecrans hors jeu (issue #1319).
;
; Contrat teste :
;
;   1. L'HISTORIQUE : chaque ecran quitte est empile ; au-dela de la profondeur
;      maximale, le plus ancien tombe.
;   2. LE RETOUR : depile le premier ecran different de l'ecran courant, jamais
;      « Grandes vacances » ; -1 quand l'historique est epuise.

Func Test_ScreenNavRules()
    _Test_Section("Retour arriere : historique des ecrans (#1319)")

    ; --- 1. Historique --------------------------------------------------------
    Local $aStack[0]
    ScreenNavRules_Push($aStack, $SCREEN_NAV_GAME)
    ScreenNavRules_Push($aStack, $SCREEN_NAV_FORUM)
    _eq(UBound($aStack), 2, "deux ecrans quittes : deux entrees")
    _eq($aStack[1], $SCREEN_NAV_FORUM, "le dernier quitte en haut")

    Local $aFull[0]
    For $i = 1 To $SCREEN_NAV_HISTORY_MAX + 3
        ScreenNavRules_Push($aFull, Mod($i, 2) = 0 ? $SCREEN_NAV_RANKING : $SCREEN_NAV_FORUM)
    Next
    _eq(UBound($aFull), $SCREEN_NAV_HISTORY_MAX, "profondeur bornee")
    _eq($aFull[$SCREEN_NAV_HISTORY_MAX - 1], $SCREEN_NAV_FORUM, "le plus recent garde")

    ; --- 2. Retour ------------------------------------------------------------
    ; Jeu -> Forum -> Classement : depuis le classement, retour au forum, puis au jeu.
    Local $aNav[0]
    ScreenNavRules_Push($aNav, $SCREEN_NAV_GAME)
    ScreenNavRules_Push($aNav, $SCREEN_NAV_FORUM)
    _eq(ScreenNavRules_PopTarget($aNav, $SCREEN_NAV_RANKING), $SCREEN_NAV_FORUM, "classement : retour au forum")
    _eq(ScreenNavRules_PopTarget($aNav, $SCREEN_NAV_FORUM), $SCREEN_NAV_GAME, "forum : retour au jeu")
    _eq(ScreenNavRules_PopTarget($aNav, $SCREEN_NAV_FORUM), -1, "historique epuise : -1")

    ; L'ecran courant deja en haut de la pile est saute.
    Local $aSame[0]
    ScreenNavRules_Push($aSame, $SCREEN_NAV_CHEZ_SOI)
    ScreenNavRules_Push($aSame, $SCREEN_NAV_FORUM)
    _eq(ScreenNavRules_PopTarget($aSame, $SCREEN_NAV_FORUM), $SCREEN_NAV_CHEZ_SOI, "ecran courant saute")

    ; « Grandes vacances » n'est jamais une destination.
    Local $aGv[0]
    ScreenNavRules_Push($aGv, $SCREEN_NAV_CHEZ_SOI)
    ScreenNavRules_Push($aGv, $SCREEN_NAV_GRANDES_VACANCES)
    _eq(ScreenNavRules_PopTarget($aGv, $SCREEN_NAV_FORUM), $SCREEN_NAV_CHEZ_SOI, "grandes vacances sautees")
    _eq(UBound($aGv), 0, "pile videe jusqu'a la destination")
EndFunc
