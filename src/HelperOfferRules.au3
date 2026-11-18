#include-once

; Nouveau tirage des assistants proposes (issue #1198).
;
; POURQUOI UN MODULE A PART : la regle ne lit aucun etat de jeu. Elle prend les
; assistants disponibles, ceux deja proposes et une graine, et rend la nouvelle
; proposition. Isolee ici, elle est couverte par
; tests\test_helper_offer_rules.au3 -- alors que StaffRoomLogic.au3, qui
; l'appelle, n'est pas incluable hors du jeu.
;
; La regle : « Changer les assistants » se paie, il doit donc changer quelque
; chose. Un des assistants deja proposes est ecarte du tirage ; les autres
; peuvent revenir. On tire ensuite, sans remise, $HELPER_OFFER_REROLL_COUNT
; assistants parmi ceux qui restent -- moins s'il n'en reste pas assez. La
; proposition retombe donc a deux, meme quand l'arrivee en inter-cours en
; proposait davantage (passif « Assistant bonus »).
;
; Le tirage n'est pas laisse au hasard du moment : il sort d'un generateur
; initialise par une graine (HelperOfferRules_Seed). Meme budget et memes
; assistants proposes : meme resultat, y compris apres avoir recharge la partie.
; Comme chaque tirage coute du budget, la graine change d'un tirage au suivant.

Global Const $HELPER_OFFER_REROLL_COUNT = 2

;--- Generateur --------------------------------------------------------------
; Suite de Lehmer (x 16807 modulo 2^31 - 1), precedee d'un brassage de la graine.
; Tout le calcul tient sur des entiers positifs de moins de 2^31 : les operations
; binaires d'AutoIt (32 bits signes) n'y debordent jamais.

Global Const $HELPER_OFFER_RAND_MUL = 16807
Global Const $HELPER_OFFER_RAND_MOD = 2147483647
Global Const $HELPER_OFFER_RAND_MASK = 1073741823      ; 30 bits
Global Const $HELPER_OFFER_RAND_BASE = 131
Global Const $HELPER_OFFER_SEED_ROUNDS = 5

; Etat initial du generateur pour la graine $iSeed.
Func HelperOfferRules_RandInit($iSeed)
    ; Une graine negative ou trop grande est ramenee sur 30 bits.
    Local $iN = Mod(Abs(Int($iSeed)), $HELPER_OFFER_RAND_MASK + 1)
    For $iRound = 1 To $HELPER_OFFER_SEED_ROUNDS
        ; Les masques tiennent sous 2^31 : seuls les 31 bits bas du decalage
        ; comptent, d'ou le modulo avant le ET.
        $iN = BitXOR($iN, BitAND(Mod($iN * 128, 2147483648), 727393536))
        $iN = BitXOR($iN, BitAND(Mod($iN * 32768, 2147483648), 462094336))
        $iN = BitXOR($iN, BitShift($iN, 16))
        $iN = BitAND($iN, $HELPER_OFFER_RAND_MASK)

        ; Hachage des quatre octets (x 33 + octet, sur 32 bits).
        Local $iHash = 5381
        $iHash = Mod(($iHash * 33) + BitAND($iN, 255), 4294967296)
        $iHash = Mod(($iHash * 33) + BitAND(BitShift($iN, 8), 255), 4294967296)
        $iHash = Mod(($iHash * 33) + BitAND(BitShift($iN, 16), 255), 4294967296)
        $iHash = Mod(($iHash * 33) + BitShift($iN, 24), 4294967296)
        $iN = Mod($iHash, $HELPER_OFFER_RAND_MASK + 1)
    Next
    Return Mod($iN, 536870912) + $HELPER_OFFER_RAND_BASE
EndFunc

; Entier de 0 a $iCount - 1, et avance le generateur. $iCount < 1 rend 0 (le
; generateur avance quand meme).
Func HelperOfferRules_RandNext(ByRef $iState, $iCount)
    $iState = Mod($iState * $HELPER_OFFER_RAND_MUL, $HELPER_OFFER_RAND_MOD)
    If Int($iCount) < 1 Then Return 0
    Return Mod(BitAND($iState, $HELPER_OFFER_RAND_MASK), Int($iCount))
EndFunc

;--- Graine ------------------------------------------------------------------

; Graine d'un tirage : une base propre a l'inter-cours, le budget du moment et
; les assistants proposes.
Func HelperOfferRules_Seed($iBase, $iBudget, ByRef $aCurrent)
    Local $iSeed = Int($iBase) + Int($iBudget)
    For $i = 0 To UBound($aCurrent) - 1
        If Int($aCurrent[$i]) >= 0 Then $iSeed += Int($aCurrent[$i])
    Next
    Return $iSeed
EndFunc

;--- Tirage ------------------------------------------------------------------

; Retire de $aList sa premiere case egale a $iValue, en gardant l'ordre du reste.
Func HelperOfferRules_RemoveValue(ByRef $aList, $iValue)
    Local $iCount = UBound($aList)
    For $i = 0 To $iCount - 1
        If Int($aList[$i]) <> Int($iValue) Then ContinueLoop
        For $j = $i To $iCount - 2
            $aList[$j] = $aList[$j + 1]
        Next
        ReDim $aList[$iCount - 1]
        Return True
    Next
    Return False
EndFunc

; Nouvelle proposition : au plus $iWanted assistants distincts de $aPool, un des
; assistants de $aCurrent etant ecarte. $aPool et $aCurrent ne sont pas modifies.
Func HelperOfferRules_Reroll(ByRef $aPool, ByRef $aCurrent, $iWanted, $iSeed)
    Local $iState = HelperOfferRules_RandInit($iSeed)
    Local $aCandidates = $aPool

    ; L'ecarte : un des assistants proposes. Rien de propose : personne n'est
    ; ecarte, mais le generateur avance tout de meme d'un cran.
    Local $iDrop = HelperOfferRules_RandNext($iState, UBound($aCurrent))
    If UBound($aCurrent) > 0 Then
        HelperOfferRules_RemoveValue($aCandidates, $aCurrent[$iDrop])
    EndIf

    Local $aOut[0]
    For $iDraw = 1 To Int($iWanted)
        If UBound($aCandidates) = 0 Then ExitLoop
        Local $iPick = $aCandidates[HelperOfferRules_RandNext($iState, UBound($aCandidates))]
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $iPick
        HelperOfferRules_RemoveValue($aCandidates, $iPick)
    Next
    Return $aOut
EndFunc
