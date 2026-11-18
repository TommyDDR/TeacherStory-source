#include-once
#include "StudentTurnRules.au3"

; Regles pures du tour des ETATS d'eleve (issue #1196) : quand un etat tombe, ce
; qu'il devient, ce qu'il coute a James.
;
; POURQUOI UN MODULE A PART : ces choix ne lisent aucun etat de jeu. Ils prennent
; des nombres (poids, anciennete, jets) et rendent un nombre. Isoles ici, sans
; dependance au jeu, ils sont couverts par tests\test_state_decay_rules.au3 --
; StateTurn.au3, qui les applique a la classe, n'est pas incluable hors du jeu.
;
; LE TOUR D'UN ETAT, EN BREF
;   - Chaque etat porte son ANCIENNETE : 0 a la pose, +1 a chaque tour joue.
;   - La plupart des etats negatifs tombent par TIRAGE : un poids fixe pour
;     « rester », un poids egal a l'anciennete pour « tomber ». Au tour de la
;     pose l'etat ne peut donc pas tomber, et plus il dure, plus il a de chances
;     de partir.
;   - Le passif Crainte ne retire rien lui-meme : il abaisse le poids « rester »
;     de certains etats.
;   - Quelques etats ont une DUREE FIXE : ils tombent quand leur anciennete
;     atteint un nombre de tours.
;   - Les poids par etat sont des donnees (table etat_turn_rules) ; ne vivent ici
;     que les regles qui n'ont pas la forme « rester / tomber ».

;--- Regles particulieres (colonne etat_turn_rules.rule) --------------------------

; Rit : le tirage et l'attaque n'ont lieu que si l'eleve est en etat d'agir.
Global Const $SDR_RULE_LAUGH = "laugh"
; Renvoie sur James la betise qu'il perd : son attaque ne part pas a chaque tour.
Global Const $SDR_RULE_REFLECT = "reflect"
; Invisible : rester, changer de place, ou reapparaitre.
Global Const $SDR_RULE_INVISIBLE = "invisible"
; Coeur brise : au lieu de tomber, l'eleve se tetanise.
Global Const $SDR_RULE_HEARTBREAK = "heartbreak"
; Discute : de temps en temps la discussion tourne autrement.
Global Const $SDR_RULE_CHAT = "chat"
; Demotivant : un point d'ennui a un camarade, n'importe ou dans la classe.
Global Const $SDR_RULE_DEMOTIVATE = "demotivate"
; Enrage : au tour suivant l'eleve lance son attaque, puis l'etat tombe.
Global Const $SDR_RULE_RAGE = "rage"

;--- Tirage « rester / tomber » ---------------------------------------------------

Global Enum _
        $SDR_OUT_STAY = 0, _    ; l'etat reste
        $SDR_OUT_FALL, _        ; l'etat tombe (ou se transforme, selon la regle)
        $SDR_OUT_MOVE           ; Invisible seulement : l'eleve change de place

; Poids « rester » de l'etat : celui de la table, ou sa valeur sous Crainte quand
; James a le passif et que l'etat en declare une.
Func StateDecayRules_StayWeight($iStay, $iStayFear, $bFear)
    If $bFear And Int($iStayFear) > 0 Then Return Int($iStayFear)
    Return Int($iStay)
EndFunc

; Poids « tomber » : l'anciennete de l'etat, jamais negative.
Func StateDecayRules_FallWeight($iAge)
    Return (Int($iAge) > 0) ? Int($iAge) : 0
EndFunc

; Nombre de jets possibles du tirage (le jet va de 0 a ce nombre - 1).
Func StateDecayRules_DecayTotal($iStay, $iAge)
    Return Int($iStay) + StateDecayRules_FallWeight($iAge)
EndFunc

; Issue du tirage pour le jet $iRoll : les $iStay premiers jets gardent l'etat.
; Un etat sans poids « rester » n'a pas de tirage : il reste.
Func StateDecayRules_DecayOutcome($iStay, $iAge, $iRoll)
    If Int($iStay) <= 0 Then Return $SDR_OUT_STAY
    Return (Int($iRoll) < Int($iStay)) ? $SDR_OUT_STAY : $SDR_OUT_FALL
EndFunc

Func StateDecayRules_DrawDecay($iStay, $iAge)
    Local $iTotal = StateDecayRules_DecayTotal($iStay, $iAge)
    If Int($iStay) <= 0 Or $iTotal <= 0 Then Return $SDR_OUT_STAY
    Return StateDecayRules_DecayOutcome($iStay, $iAge, Random(0, $iTotal - 1, 1))
EndFunc

;--- Invisible --------------------------------------------------------------------

; Trois issues : rester (poids de la table), changer de place (poids fixe),
; reapparaitre (deux fois l'anciennete).
Global Const $SDR_INVISIBLE_MOVE_WEIGHT = 3
Global Const $SDR_INVISIBLE_AGE_FACTOR = 2

Func StateDecayRules_InvisibleTotal($iStay, $iAge)
    Return Int($iStay) + $SDR_INVISIBLE_MOVE_WEIGHT + $SDR_INVISIBLE_AGE_FACTOR * StateDecayRules_FallWeight($iAge)
EndFunc

Func StateDecayRules_InvisibleOutcome($iStay, $iAge, $iRoll)
    Local $aWeights[3] = [Int($iStay), $SDR_INVISIBLE_MOVE_WEIGHT, $SDR_INVISIBLE_AGE_FACTOR * StateDecayRules_FallWeight($iAge)]
    Switch StudentTurnRules_PickWeighted($aWeights, Int($iRoll))
        Case 1
            Return $SDR_OUT_MOVE
        Case 2
            Return $SDR_OUT_FALL
    EndSwitch
    Return $SDR_OUT_STAY
EndFunc

Func StateDecayRules_DrawInvisible($iStay, $iAge)
    Local $iTotal = StateDecayRules_InvisibleTotal($iStay, $iAge)
    If $iTotal <= 0 Then Return $SDR_OUT_STAY
    Return StateDecayRules_InvisibleOutcome($iStay, $iAge, Random(0, $iTotal - 1, 1))
EndFunc

;--- Discute ----------------------------------------------------------------------

; Un tour sur $SDR_CHAT_SIDES, la discussion est rejouee : le plus souvent rien ne
; change, sinon elle s'arrete, ou les deux bavards basculent ensemble dans un
; autre etat.
Global Const $SDR_CHAT_SIDES = 5
Global Enum _
        $SDR_CHAT_NOTHING = 0, _     ; rien ne change
        $SDR_CHAT_END, _             ; la discussion s'arrete
        $SDR_CHAT_LAUGH, _           ; les deux deviennent Morts de rire
        $SDR_CHAT_SULK, _            ; les deux Boudent
        $SDR_CHAT_DISSIPATED, _      ; les deux deviennent Dissipes
        $SDR_CHAT_LOST, _            ; les deux deviennent Largues
        $SDR_CHAT_COUNT
; Poids de chaque issue, dans l'ordre de l'enum.
Global Const $SDR_CHAT_WEIGHTS = "80|6|20|12|8|6"

; La discussion est-elle rejouee ce tour-ci ? $iRoll : 0 a $SDR_CHAT_SIDES - 1.
Func StateDecayRules_ChatTriggers($iRoll)
    Return (Int($iRoll) = 0)
EndFunc

Func StateDecayRules_ChatWeights()
    Local $aParts = StringSplit($SDR_CHAT_WEIGHTS, "|", 2)
    Local $aWeights[UBound($aParts)]
    For $i = 0 To UBound($aParts) - 1
        $aWeights[$i] = Int($aParts[$i])
    Next
    Return $aWeights
EndFunc

Func StateDecayRules_ChatTotal()
    Local $aWeights = StateDecayRules_ChatWeights()
    Return StudentTurnRules_TotalWeight($aWeights)
EndFunc

; Issue ($SDR_CHAT_*) pour le jet $iRoll, 0 a ChatTotal - 1.
Func StateDecayRules_ChatOutcome($iRoll)
    Local $aWeights = StateDecayRules_ChatWeights()
    Local $iPick = StudentTurnRules_PickWeighted($aWeights, Int($iRoll))
    If $iPick < 0 Then Return $SDR_CHAT_NOTHING
    Return $iPick
EndFunc

; Tire le tour d'une discussion : le de d'abord, l'issue ensuite.
Func StateDecayRules_DrawChat()
    If Not StateDecayRules_ChatTriggers(Random(0, $SDR_CHAT_SIDES - 1, 1)) Then Return $SDR_CHAT_NOTHING
    Return StateDecayRules_ChatOutcome(Random(0, StateDecayRules_ChatTotal() - 1, 1))
EndFunc

;--- Durees fixes -----------------------------------------------------------------

; L'etat a-t-il fait son temps ? Il tombe quand son anciennete atteint sa duree :
; pose au tour T avec une duree de 3, il joue les tours T, T+1 et T+2 puis tombe
; au tour T+3, avant que les eleves n'agissent.
Func StateDecayRules_IsExpired($iFixedTurns, $iAge)
    If Int($iFixedTurns) <= 0 Then Return False
    Return (Int($iAge) >= Int($iFixedTurns))
EndFunc

;--- Enrage -----------------------------------------------------------------------

; L'attaque part au tour qui suit la pose, des que l'eleve est en etat d'agir.
Global Const $SDR_RAGE_MIN_AGE = 1

Func StateDecayRules_RageFires($iAge, $bAwake)
    Return ($bAwake And Int($iAge) >= $SDR_RAGE_MIN_AGE)
EndFunc

;--- Betise renvoyee --------------------------------------------------------------

; Degats que l'eleve renvoie sur James quand il perd $iLost points (ennui et
; betise confondus) : autant, et jamais moins d'un.
Func StateDecayRules_ReflectDamage($iLost)
    Return (Int($iLost) > 1) ? Int($iLost) : 1
EndFunc

;--- Anciennete -------------------------------------------------------------------

Func StateDecayRules_NextAge($iAge)
    Return ((Int($iAge) > 0) ? Int($iAge) : 0) + 1
EndFunc
