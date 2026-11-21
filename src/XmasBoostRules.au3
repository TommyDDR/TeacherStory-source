#include-once

; ============================================================================
; Bonus de gains de Noel (issue #1390) -- regles pures.
;
; Pendant l'evenement de Noel, deux gains de James sont majores de 20 % :
;   - l'XP de fin de mission (recompense de l'offre ; pas l'XP gagnee sur les
;     eleves ni les autres gains d'XP), cf. Mission_GetBoostedXpReward ;
;   - tout budget gagne, quelle qu'en soit la source, cf. Budget_Earn.
; Absent des sources de l'original : regle propre a cette version.
; Le montant majore est arrondi a l'entier le plus proche ; un montant nul ou
; negatif n'est jamais majore.
; ============================================================================

Global Const $XMAS_BOOST_PERCENT = 20

; Montant apres le bonus de Noel ($bXmas : evenement actif).
Func XmasBoostRules_Apply($iAmount, $bXmas)
    Local $iValue = Int(Number($iAmount))
    If Not $bXmas Or $iValue <= 0 Then Return $iValue
    Return Int(Round($iValue * (100 + $XMAS_BOOST_PERCENT) / 100))
EndFunc
