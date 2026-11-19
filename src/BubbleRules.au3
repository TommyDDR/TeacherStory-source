#include-once

; ============================================================================
; Durée des bulles de parole (issue #1291)
; ----------------------------------------------------------------------------
; Dans l'original (Iso.hx), une bulle reste affichée un temps qui dépend de son
; type et du nombre de caractères de son texte, puis s'efface :
;
;   say     (l. 778)  : delayer.add(..., 800 + str.length * 50)
;   ambiant (l. 843)  : delayer.add(..., 900 + str.length * 40)
;   event   (l. 705)  : delayer.add(..., 1200 + str.length * 50)
;
; say est la parole de James, des élèves, des assistants et de Skully ; ambiant
; celle des personnages de décor (Einstein, Peggy, Eddy, livreur, infirmière) et
; de James quand il parle au tableau ; event la bulle d'événement.
;
; Module sans dépendance au jeu : couvert par tests\test_bubble_rules.au3.
; ============================================================================

Global Const $BUBBLE_SAY_BASE_MS = 800
Global Const $BUBBLE_SAY_MS_PER_CHAR = 50
Global Const $BUBBLE_AMBIANT_BASE_MS = 900
Global Const $BUBBLE_AMBIANT_MS_PER_CHAR = 40
Global Const $BUBBLE_EVENT_BASE_MS = 1200
Global Const $BUBBLE_EVENT_MS_PER_CHAR = 50

; Durée d'une bulle de parole. 0 pour un texte vide : pas de bulle.
Func BubbleRules_SayMs($sText)
    Return BubbleRules_DurationMs($sText, $BUBBLE_SAY_BASE_MS, $BUBBLE_SAY_MS_PER_CHAR)
EndFunc

; Durée d'une bulle d'ambiance.
Func BubbleRules_AmbiantMs($sText)
    Return BubbleRules_DurationMs($sText, $BUBBLE_AMBIANT_BASE_MS, $BUBBLE_AMBIANT_MS_PER_CHAR)
EndFunc

; Durée d'une bulle d'événement.
Func BubbleRules_EventMs($sText)
    Return BubbleRules_DurationMs($sText, $BUBBLE_EVENT_BASE_MS, $BUBBLE_EVENT_MS_PER_CHAR)
EndFunc

Func BubbleRules_DurationMs($sText, $iBaseMs, $iMsPerChar)
    Local $iLength = StringLen(String($sText))
    If $iLength = 0 Then Return 0
    Return $iBaseMs + $iLength * $iMsPerChar
EndFunc
