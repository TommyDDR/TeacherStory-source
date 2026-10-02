#include-once

; Tirage INDIVIDUEL des eleves touches par une attaque d'eleve (US #1059).
;
; Regle de « Gaz hilarant », « Concert privé » et « Malaise vagal » : chaque
; candidat a SA chance d'etre touche, independamment des autres. Ce n'est plus
; « toute la classe ou personne » : deux, trois ou quatre eleves peuvent etre
; touches. Le lanceur, quand il fait partie des candidats, n'a pas de sort a part.
;
; Un tirage ou personne ne sort retient malgre tout UN candidat au hasard :
; l'attaque ne tombe jamais a vide.
;
; Module volontairement isole et SANS aucune dependance (pas de global, pas
; d'etat de scene) : c'est la seule facon de couvrir la regle dans la suite de
; tests, StudentAttacksLogic.au3 n'etant pas incluable hors du jeu (ses
; constantes vivent dans main.au3, qui demarre la partie des qu'on l'inclut).

; Remplit $aOut avec les candidats touches, dans l'ORDRE de $aCandidates -- c'est
; l'ordre dans lequel l'appelant etalera ensuite les effets.
; $iChancePct : chance de chaque candidat, en pourcentage (0 a 100).
; Renvoie le nombre de candidats retenus : 0 seulement si la liste est vide.
Func AttackTargetRoll_Pick(ByRef $aCandidates, $iChancePct, ByRef $aOut)
    Local $iCount = UBound($aCandidates)
    Local $aHits[$iCount]
    Local $iHits = 0

    For $i = 0 To $iCount - 1
        If AttackTargetRoll_IsHit(Random(1, 100, 1), $iChancePct) Then
            $aHits[$iHits] = $aCandidates[$i]
            $iHits += 1
        EndIf
    Next

    ; Personne n'est sorti : un candidat au hasard, pour que l'attaque ait lieu.
    If $iHits = 0 And $iCount > 0 Then
        $aHits[0] = $aCandidates[Random(0, $iCount - 1, 1)]
        $iHits = 1
    EndIf

    ReDim $aHits[$iHits]
    $aOut = $aHits
    Return $iHits
EndFunc

; Vrai si un jet de 1 a 100 touche a $iChancePct % : a 20 %, les jets 1 a 20.
Func AttackTargetRoll_IsHit($iRoll, $iChancePct)
    Return $iRoll <= $iChancePct
EndFunc
