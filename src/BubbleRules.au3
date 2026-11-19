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
; La bouche de celui qui parle, elle, ne remue pas tout ce temps (Iso.say
; l. 743 : cd.set("talking", str.length * 0.8), en images à 30 par seconde) : elle
; s'arrête bien avant que la bulle ne parte. Tant qu'elle remue, James change de
; bouche toutes les deux ou trois images (Teacher.hx l. 527 :
; m.gotoAndStop(Std.random(m.totalFrames) + 1); cd.set("mouth", Lib.irnd(2, 3))).
;
; Module sans dépendance au jeu : couvert par tests\test_bubble_rules.au3.
; ============================================================================

Global Const $BUBBLE_SAY_BASE_MS = 800
Global Const $BUBBLE_SAY_MS_PER_CHAR = 50
Global Const $BUBBLE_AMBIANT_BASE_MS = 900
Global Const $BUBBLE_AMBIANT_MS_PER_CHAR = 40
Global Const $BUBBLE_EVENT_BASE_MS = 1200
Global Const $BUBBLE_EVENT_MS_PER_CHAR = 50
Global Const $BUBBLE_FRAME_MS = 1000 / 30
Global Const $BUBBLE_TALK_FRAMES_PER_CHAR = 0.8
Global Const $BUBBLE_MOUTH_MIN_FRAMES = 2
Global Const $BUBBLE_MOUTH_MAX_FRAMES = 3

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

; Temps pendant lequel la bouche remue pour ce texte.
Func BubbleRules_TalkMs($sText)
    Return StringLen(String($sText)) * $BUBBLE_TALK_FRAMES_PER_CHAR * $BUBBLE_FRAME_MS
EndFunc

; La bouche remue-t-elle encore $fElapsedMs après le début de la réplique ?
Func BubbleRules_IsTalking($fElapsedMs, $fTalkMs)
    Return ($fElapsedMs >= 0 And $fElapsedMs < $fTalkMs)
EndFunc

; Durée d'une bouche avant la suivante, pour un tirage $fRandom dans [0, 1[ :
; deux ou trois images, à chances égales.
Func BubbleRules_MouthHoldMs($fRandom)
    Local $iSpan = $BUBBLE_MOUTH_MAX_FRAMES - $BUBBLE_MOUTH_MIN_FRAMES + 1
    Local $iFrames = $BUBBLE_MOUTH_MIN_FRAMES + Int($fRandom * $iSpan)
    If $iFrames > $BUBBLE_MOUTH_MAX_FRAMES Then $iFrames = $BUBBLE_MOUTH_MAX_FRAMES
    Return $iFrames * $BUBBLE_FRAME_MS
EndFunc
