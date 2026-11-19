#include-once
#include "..\src\GameTipRules.au3"
#include "_assert.au3"

; Alertes de jeu (issue #1291) : gameTip de l'original.
Func Test_GameTipRules()
    _Test_Section("GameTipRules")

    ; --- Une alerte par sujet, une seule en attente --------------------------
    _eq(GameTipRules_Accepts($GAME_TIP_NONE, False), True, "rien en attente, sujet neuf : retenue")
    _eq(GameTipRules_Accepts($GAME_TIP_NONE, True), False, "sujet deja annonce dans le cours : ignoree")
    _eq(GameTipRules_Accepts($GAME_TIP_TIME, False), False, "une autre alerte attend : ignoree")
    _eq(GameTipRules_Accepts($GAME_TIP_HEAL, True), False, "en attente et deja vue : ignoree")

    ; --- Declencheurs --------------------------------------------------------
    _eq(GameTipRules_IsTimeDue(4), False, "temps : quatre tours, pas d'alerte")
    _eq(GameTipRules_IsTimeDue(3), True, "temps : trois tours")
    _eq(GameTipRules_IsTimeDue(1), True, "temps : encore vrai sous trois tours")
    _eq(GameTipRules_IsHealDue(6), False, "self-control : six points, pas d'alerte")
    _eq(GameTipRules_IsHealDue(5), True, "self-control : cinq points")
    _eq(GameTipRules_IsHealDue(1), True, "self-control : un point")
    _eq(GameTipRules_IsHealDue(0), False, "self-control : a zero, c'est la crise")

    ; --- Attente avant l'affichage -------------------------------------------
    _eq(GameTipRules_AdvanceWait(100, 16, False), 116, "le joueur a la main : l'attente court")
    _eq(GameTipRules_AdvanceWait(500, 16, True), 0, "interactions verrouillees : l'attente repart de zero")
    _eq(GameTipRules_IsWaitOver(599), False, "pas encore 600 ms")
    _eq(GameTipRules_IsWaitOver(600), True, "600 ms : l'alerte s'affiche")
EndFunc
