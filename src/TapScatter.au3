#include-once

; Eparpillement des rafales de textes "tap" (issue #1121).
;
; Une rafale seme plusieurs exemplaires du meme texte au meme point de depart.
; Pour qu'ils ne se recouvrent pas, chaque exemplaire est DECALE A DROITE d'un
; nombre de pas qui suit son rang dans la rafale : 0, 1, 2 pas, puis le cycle
; reboucle (0, 1, 2...). Avec le pas de 5 px de design des rafales du jeu :
; x += 0, x += 5, x += 10, x += 0...
;
; AVANT cette issue, chaque exemplaire etait tire au hasard dans [-pas, pas] en X
; ET en Y. Il n'y a plus d'eparpillement vertical : seule la montee du texte
; ($TCS_TAP_TEXT_RISE_PX) le deplace en Y.
;
; Toutes les rafales du jeu passent par ici : Teacher_SpawnTapTextBurst (bla de
; James, tap du clavier hors classe, cinematiques), Teacher_SpawnStudentTapText
; (rafales des attaques d'eleves : Hin, Bip, Pssst) et les bla semes a la main
; par Explications et Interroger.
;
; POURQUOI UN MODULE A PART : meme raison que SkillHopCurve.au3 (US #977) -- il
; ne lit aucun global de jeu, tout lui est passe en parametre, et c'est la seule
; facon de le couvrir depuis tests\.

; Nombre de positions du cycle : 0, 1 et 2 pas.
Global Const $TAP_SCATTER_CYCLE = 3

; Decalage horizontal, en px de DESIGN, de l'exemplaire $iIndex (0 = le premier)
; d'une rafale dont le pas vaut $iStep. Un pas nul ou negatif = pas d'eparpillement.
Func TapScatter_OffsetX($iIndex, $iStep)
    If $iStep <= 0 Or $iIndex < 0 Then Return 0
    Return Mod(Int($iIndex), $TAP_SCATTER_CYCLE) * $iStep
EndFunc
