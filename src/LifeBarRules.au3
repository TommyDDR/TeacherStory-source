#include-once

; Betise d'un eleve au debut d'un cours (issue #1260).
;
; L'original recoit la betise de chaque eleve du serveur (champ _lf), qui la
; calcule avec la fonction getNextLifeBar presente dans le client (_St, methode
; 4801) mais jamais appelee par lui :
;
;   betise = base[iq + 3] + floor(max(0, note - note de depart) / 3) + modKnow
;   base   = [2, 2, 3, 3, 4, 4, 5], jamais moins de 1
;
; - iq : -3 a +3, fixe pour l'eleve ;
; - note de depart : la note de l'eleve a son arrivee dans la classe ; chaque
;   tranche de 3 points gagnes depuis donne un point de betise de plus au cours
;   suivant ;
; - modKnow : somme du champ des caracteres de l'eleve (Lent +2...).
;
; Le code serveur n'existe plus : le tirage de l'iq est une hypothese validee
; par l'utilisateur. Uniforme de -3 a +3, decale par le second champ inconnu des
; caracteres (lu comme un modificateur d'iq : Nul +2, Intello -1...), borne a
; -3..+3. L'init de test locale du SWF (methode 4730) tire _lf = 2 + random(4),
; soit la plage de la table de base.
;
; Sans dependance a l'etat du jeu (tests/test_life_bar_rules.au3).

Global Const $LIFEBAR_IQ_MIN = -3
Global Const $LIFEBAR_IQ_MAX = 3
; Points de note a gagner pour un point de betise de plus.
Global Const $LIFEBAR_NOTE_STEP = 3
Global Const $LIFEBAR_BASE[7] = [2, 2, 3, 3, 4, 4, 5]

; Betise du prochain cours (getNextLifeBar). $iModKnow : somme des modKnow des
; caracteres de l'eleve.
Func LifeBarRules_Next($fNote, $fFromNote, $iIq, $iModKnow)
    Local $iNext = Int(LifeBarRules_Max(0, Number($fNote) - Number($fFromNote)))
    Local $iRes = $LIFEBAR_BASE[LifeBarRules_ClampIq($iIq) - $LIFEBAR_IQ_MIN]
    $iRes += Floor($iNext / $LIFEBAR_NOTE_STEP)
    If Int($iModKnow) <> 0 Then $iRes = LifeBarRules_Max(1, $iRes + Int($iModKnow))
    Return Int(LifeBarRules_Max(1, $iRes))
EndFunc

; Iq d'un nouvel eleve : tirage uniforme de -3 a +3 ($fRandom dans [0, 1[)
; decale par la somme des modificateurs d'iq de ses caracteres, borne.
Func LifeBarRules_RollIq($fRandom, $iModIq)
    Local $iSpan = $LIFEBAR_IQ_MAX - $LIFEBAR_IQ_MIN + 1
    Local $iRoll = Int(Number($fRandom) * $iSpan)
    If $iRoll >= $iSpan Then $iRoll = $iSpan - 1
    If $iRoll < 0 Then $iRoll = 0
    Return LifeBarRules_ClampIq($LIFEBAR_IQ_MIN + $iRoll + Int($iModIq))
EndFunc

Func LifeBarRules_ClampIq($iIq)
    $iIq = Int($iIq)
    If $iIq < $LIFEBAR_IQ_MIN Then Return $LIFEBAR_IQ_MIN
    If $iIq > $LIFEBAR_IQ_MAX Then Return $LIFEBAR_IQ_MAX
    Return $iIq
EndFunc

Func LifeBarRules_Max($a, $b)
    If $a > $b Then Return $a
    Return $b
EndFunc
