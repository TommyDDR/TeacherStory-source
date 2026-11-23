#include-once

; ============================================================================
; Fin du chrono hors classe (issue #1461) : regles pures
; ----------------------------------------------------------------------------
; updateGlobalTimer de l'original (Manager.hx l. 738-757) : a 0, la page suivante
; s'ouvre seule 1,5 s plus tard (autoRedir). Le chrono n'y existe qu'une fois les
; actions epuisees (L_Wait, l. 6104 ; _leftActions <= 0, l. 1251 et 1270) ou en
; arret maladie : il ne coupe jamais une action restante.
;
; Sans dependance au jeu (tests/test_rest_chrono.au3). RestChrono.au3 la branche
; sur le jeu.
; ============================================================================

; Depart a faire a la fin du chrono.
Global Enum $REST_CHRONO_NONE = 0, _
        $REST_CHRONO_CLASS, _       ; prochain cours (porte, ou coucher a la maison)
        $REST_CHRONO_NEW_MISSION, _ ; entre deux missions : choix de mission
        $REST_CHRONO_WAKE_UP        ; arret maladie : reveil, puis prochain cours

; haxe.Timer.delay( ..., 1500 ).
Global Const $REST_CHRONO_LAUNCH_DELAY_MS = 1500
; Image plus longue (fenetre deplacee, veille du PC) : elle ne compte pas plus.
Global Const $REST_CHRONO_MAX_DELTA_MS = 100

; $bRest : salle des profs ou maison ; $bHome : maison ; $bSick : pause d'arret
; maladie ; $bMission : mission en cours ; $iTurnsLeft : actions restantes.
Func RestChronoRules_Departure($bRest, $bHome, $bSick, $bMission, $iTurnsLeft)
    If Not $bRest Then Return $REST_CHRONO_NONE
    If $bSick Then Return ($bMission ? $REST_CHRONO_WAKE_UP : $REST_CHRONO_NONE)
    If $iTurnsLeft > 0 Then Return $REST_CHRONO_NONE
    If $bMission Then Return $REST_CHRONO_CLASS
    Return ($bHome ? $REST_CHRONO_NEW_MISSION : $REST_CHRONO_NONE)
EndFunc

; Sans echeance lisible (partie neuve), le chrono n'est pas ecoule : il n'a
; jamais demarre.
Func RestChronoRules_IsExpired($sDeadline, $iRemainingSeconds)
    If Not StringRegExp($sDeadline, "^\d{4}/\d{2}/\d{2} \d{2}:\d{2}:\d{2}$") Then Return False
    Return ($iRemainingSeconds <= 0)
EndFunc

; Attente avant le depart : elle repart de 0 tant qu'il n'est pas du, ou que
; quelque chose occupe l'ecran ($bReady faux).
Func RestChronoRules_AdvanceDelay($fElapsedMs, $fDeltaMs, $bReady)
    If Not $bReady Then Return 0
    If $fDeltaMs > $REST_CHRONO_MAX_DELTA_MS Then $fDeltaMs = $REST_CHRONO_MAX_DELTA_MS
    Return $fElapsedMs + $fDeltaMs
EndFunc
