#include-once

; Partage de l'ennui du skill « Transfert » (66 ; Solver, methode 4783, issue
; #1212) :
;   - la cible perd la moitie de son ennui, arrondie (Math.round : une moitie
;     .5 monte) ;
;   - chaque voisin de table recoit cette moitie divisee par le nombre de
;     voisins, arrondie EN DESSOUS : le reste de la division est perdu, et un pot
;     plus petit que le nombre de voisins ne donne rien a personne ;
;   - sans voisin de table, la cible recupere sa moitie.
;
; Module volontairement isole et SANS aucune dependance (pas de global, pas
; d'etat de scene) : c'est la seule facon de couvrir la regle dans la suite de
; tests, SkillsLogic.au3 n'etant pas incluable hors du jeu (ses constantes
; vivent dans main.au3, qui demarre la partie des qu'on l'inclut).

; Points que perd la cible pour un ennui donne : la moitie, arrondie.
; Un ennui nul ou negatif ne transfere rien.
Func BoredomShare_GetPot($iBoredom)
    If $iBoredom <= 0 Then
        Return 0
    EndIf
    Return Floor($iBoredom / 2 + 0.5)
EndFunc

; Part de CHAQUE voisin quand $iPot points sont partages entre $iCount voisins.
Func BoredomShare_GetShare($iPot, $iCount)
    If $iCount <= 0 Or $iPot <= 0 Then
        Return 0
    EndIf
    Return Floor($iPot / $iCount)
EndFunc
