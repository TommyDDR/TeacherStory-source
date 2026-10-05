#include-once

; Souris dans le repere de la zone de jeu (issue #1127).
;
; $g_tEngine[$ENGINE_MOUSE_X/Y] change de repere selon la position du curseur :
; local a la zone de jeu quand il est dedans, coordonnee UI (client / echelle
; d'affichage) quand il est dehors. L'UI hors-jeu (bandeau, boutons de volume,
; Grandes vacances, titre de ciblage) lit ce second cas tel quel.
;
; Un hit-test de la zone de jeu qui lit ENGINE_MOUSE_X/Y sans regarder ou est le
; curseur prend donc le (0, 0) de la fenetre pour le (0, 0) de la zone de jeu :
; AVANT cette issue, survoler le coin haut gauche de la fenetre allumait le
; bouton orange du chrono, dessine en (2, 2) de la zone de jeu. Les hit-tests
; faits au rendu passent desormais par Input_GetGameMousePoint (main.au3), qui
; branche GameMouse_Resolve sur l'etat du moteur. Ceux de Input_HandleMouse sont
; deja proteges par $bMouseInGameView.
;
; POURQUOI UN MODULE A PART : meme raison que TapScatter.au3 (US #1121) -- il ne
; lit aucun global de jeu, et c'est la seule facon de le couvrir depuis tests\.

; Coordonnee renvoyee hors zone de jeu : assez loin pour qu'aucun hit-test
; (rectangle, losange, distance a un noeud) ne la touche, quelle que soit la
; camera.
Global Const $GAME_MOUSE_OUTSIDE = -99999

; Point souris dans le repere de la zone de jeu. $bInGameView : le curseur est
; dans la zone de jeu ; $iMouseX/$iMouseY : ENGINE_MOUSE_X/Y. Renvoie True et le
; point tel quel si le curseur est dans la zone, sinon False et un point hors
; d'atteinte ($GAME_MOUSE_OUTSIDE sur les deux axes).
Func GameMouse_Resolve($bInGameView, $iMouseX, $iMouseY, ByRef $iGameX, ByRef $iGameY)
    If Not $bInGameView Then
        $iGameX = $GAME_MOUSE_OUTSIDE
        $iGameY = $GAME_MOUSE_OUTSIDE
        Return False
    EndIf
    $iGameX = $iMouseX
    $iGameY = $iMouseY
    Return True
EndFunc
