#include-once

; ============================================================================
; Alertes de jeu : règles de gameTip (issue #1291)
; ----------------------------------------------------------------------------
; Manager.hx l. 3055 :
;
;     function gameTip(key, x, y, msg) {
;         if( delayedTip==null && !cd.hasSet(key, 999999) )
;             delayedTip = function() { pointAt(x, y, msg); }
;     }
;
; Une alerte par sujet et par cours, une seule en attente à la fois. Tant qu'une
; alerte attend, une autre demande est ignorée SANS être consommée : elle
; repassera à son prochain déclenchement.
;
; Déclencheurs (playLog) :
;   L_Time (l. 5951)        : teacher.data.pa <= 3 en classe ;
;   L_SelfControl (l. 5906) : pas en arrêt maladie, selfControl <= 5.
; L'alerte en attente s'affiche 600 ms après le début du tour (onBeginTurn,
; l. 4563) et reste jusqu'au clic sur la bulle ou à l'action suivante
; (hidePointer dans sendAction, l. 4151).
;
; Module sans dépendance au jeu : couvert par tests\test_game_tip_rules.au3.
; ============================================================================

Global Enum $GAME_TIP_NONE = -1, $GAME_TIP_TIME = 0, $GAME_TIP_HEAL, $GAME_TIP_COUNT

Global Const $GAME_TIP_TIME_TURNS = 3
Global Const $GAME_TIP_HEAL_SELF_CONTROL = 5
Global Const $GAME_TIP_SHOW_DELAY_MS = 600

; La demande d'alerte est-elle retenue ? $iPending : alerte déjà en attente
; ($GAME_TIP_NONE si aucune) ; $bSeen : ce sujet a déjà été annoncé dans le cours.
Func GameTipRules_Accepts($iPending, $bSeen)
    If Int($iPending) <> $GAME_TIP_NONE Then Return False
    Return Not $bSeen
EndFunc

; Alerte de temps : il reste trois tours ou moins.
Func GameTipRules_IsTimeDue($iRemainingTurns)
    Return (Int($iRemainingTurns) <= $GAME_TIP_TIME_TURNS)
EndFunc

; Alerte de self-control : cinq points ou moins. À zéro la crise de nerfs prend
; le relais, il n'y a plus rien à conseiller.
Func GameTipRules_IsHealDue($iSelfControl)
    Return (Int($iSelfControl) <= $GAME_TIP_HEAL_SELF_CONTROL And Int($iSelfControl) > 0)
EndFunc

; Temps d'attente cumulé d'une alerte en attente. Il ne court que si le joueur a
; la main : le compteur repart de zéro tant que les interactions sont verrouillées.
Func GameTipRules_AdvanceWait($fWaitMs, $fDeltaMs, $bLocked)
    If $bLocked Then Return 0
    Return $fWaitMs + $fDeltaMs
EndFunc

Func GameTipRules_IsWaitOver($fWaitMs)
    Return ($fWaitMs >= $GAME_TIP_SHOW_DELAY_MS)
EndFunc
