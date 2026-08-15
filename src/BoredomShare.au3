#include-once

; Repartition d'un pot de points d'ennui entre N eleves (US #960).
;
; Regle du skill « Transfert » : le pot vaut 50 % de l'ennui de la cible ARRONDI
; AU SUPERIEUR, et il est reparti INTEGRALEMENT entre les voisins de table
; actifs. La division entiere laisse un reste, qui n'est pas perdu : il part a
; raison de +1 point aux PREMIERS de la liste. Ennui 5 pour 2 voisins -> pot 3,
; donc 2 puis 1.
;
; Module volontairement isole et SANS aucune dependance (pas de global, pas
; d'etat de scene) : c'est la seule facon de couvrir la regle dans la suite de
; tests, SkillsLogic.au3 n'etant pas incluable hors du jeu (ses constantes
; vivent dans main.au3, qui demarre la partie des qu'on l'inclut).

; Pot transfere pour un ennui donne : la moitie, arrondie au superieur.
; Un ennui nul ou negatif ne transfere rien.
Func BoredomShare_GetPot($iBoredom)
    If $iBoredom <= 0 Then
        Return 0
    EndIf
    Return Ceiling($iBoredom / 2)
EndFunc

; Part du $iIndex-ieme beneficiaire (0-based) quand $iPot points sont repartis
; entre $iCount beneficiaires. La somme des parts vaut exactement $iPot.
Func BoredomShare_GetShare($iPot, $iCount, $iIndex)
    If $iCount <= 0 Or $iPot <= 0 Or $iIndex < 0 Or $iIndex >= $iCount Then
        Return 0
    EndIf

    Local $iShare = Int($iPot / $iCount)
    If $iIndex < Mod($iPot, $iCount) Then
        $iShare += 1
    EndIf
    Return $iShare
EndFunc
