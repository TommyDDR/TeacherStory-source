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
; (hidePointer dans sendAction, l. 4151). Elle arrive en glissant de 20 px vers
; le bas en 500 ms (pointAt, l. 3027 : wrapper.y -= 20 ; tw.create(wrapper, "y",
; wrapper.y + 20, TEaseOut, 500)).
;
; Cours rechargé : l'original rejoue en accéléré les actions déjà faites
; (onInit, l. 1387), ce qui consomme les sujets dont le seuil avait déjà été
; franchi, puis jette l'alerte en attente (delayedTip = null). Une alerte déjà
; due au chargement ne s'affiche donc plus de tout le cours.
;
; Module sans dépendance au jeu : couvert par tests\test_game_tip_rules.au3.
; ============================================================================

Global Enum $GAME_TIP_NONE = -1, $GAME_TIP_TIME = 0, $GAME_TIP_HEAL, $GAME_TIP_COUNT

Global Const $GAME_TIP_TIME_TURNS = 3
Global Const $GAME_TIP_HEAL_SELF_CONTROL = 5
Global Const $GAME_TIP_SHOW_DELAY_MS = 600
Global Const $GAME_TIP_SLIDE_MS = 500
; 20 px d'écran de l'original, soit 10 px du dessin du HUD.
Global Const $GAME_TIP_SLIDE_HUD_PX = 10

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

; Part du glissement d'entrée qui reste à parcourir, de 1 (bulle 20 px plus haut)
; à 0 (en place). TEaseOut : la bulle ralentit en arrivant.
Func GameTipRules_SlideRemaining($fElapsedMs)
    If $fElapsedMs <= 0 Then Return 1
    If $fElapsedMs >= $GAME_TIP_SLIDE_MS Then Return 0
    Local $fT = 1 - ($fElapsedMs / $GAME_TIP_SLIDE_MS)
    Return $fT * $fT
EndFunc

; Cours rechargé : ce sujet a-t-il déjà été consommé avant la sauvegarde ?
Func GameTipRules_IsSeenOnLoad($iKind, $iRemainingTurns, $iSelfControl)
    If Int($iKind) = $GAME_TIP_TIME Then Return GameTipRules_IsTimeDue($iRemainingTurns)
    If Int($iKind) = $GAME_TIP_HEAL Then Return GameTipRules_IsHealDue($iSelfControl)
    Return False
EndFunc
