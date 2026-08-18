#include-once

; Geometrie du confinement de l'orbe de self-control (issue #1004).
;
; Deux fonctions PURES, sorties de l'emetteur Fx_Orb pour ce qu'elles sont : le seul
; morceau du confinement qui s'eprouve hors du jeu. Le reste du moteur gfx ne s'inclut
; pas seul -- Utils.au3 lit des globals de main.au3 -- alors que ce module ne depend de
; rien, exactement comme SkillHopCurve.au3 pour les animations, et il a sa suite de tests
; (tests/test_orb_confine.au3).
;
; Le disque de l'orbe (rayon $CFG_ORB_RADIUS) ne bornait jusqu'ici que la NAISSANCE des
; particules, et sur leur seul centre : elles en sortaient ensuite en montant. Le pave
; ORB d'Utils.au3 raconte pourquoi cela ne se voyait pas avant.

; Frames avant qu'une particule montante ait parcouru $fRise vers le HAUT, sous une
; vitesse $fDy et une acceleration $fGy toutes deux comptees vers le bas (donc <= 0
; quand elles font monter). -1 quand elle ne monte pas : il n'y a alors pas de sortie
; a prevoir.
;
; C'est le meme calcul-a-l'emission que le plafond des bulles, etendu au cas accelere
; des gouttes et de la fumee. Le moteur integre en Euler semi-implicite (dy += gy PUIS
; y += dy, cf. Particle_Step) : il monte donc d'une DEMI-FRAME d'avance sur la solution
; continue, et c'est pourquoi la vitesse porte ce demi-pas d'acceleration.
;
; Il reste deux sources de depassement, toutes deux sous l'unite de couche et toutes
; deux en fin de vie, quand la particule s'eteint : la vie est decomptee par pas entiers
; (une vie de 0,2 frame laisse quand meme passer un pas complet), et la particule
; continue d'avancer pendant son fondu. La marge prise sur le rayon les absorbe -- le
; rayon retire est celui de la plus grosse particule du lot, pas celui, souvent plus
; petit, qui sera tire.
Func Fx_OrbFramesToRise($fRise, $fDy, $fGy)
	If $fRise <= 0 Then Return 0
	Local $fV = -$fDy                                  ; vitesse ascendante
	Local $fA = -$fGy                                  ; acceleration ascendante
	If $fA <= 0 Then
		If $fV <= 0 Then Return -1                     ; ne monte pas : jamais dehors
		Return $fRise / $fV
	EndIf
	$fV += $fA / 2                                     ; le demi-pas de l'Euler du moteur
	Return (Sqrt($fV * $fV + 2 * $fA * $fRise) - $fV) / $fA
EndFunc   ;==>Fx_OrbFramesToRise

; Ordonnee du bord HAUT du disque de rayon $fRadius centre a l'ordonnee $fCy, pour une
; abscisse donnee par son ecart au centre $fDx. C'est le toit que voit une particule qui
; monte a cette abscisse : plus elle est loin du centre, plus il est bas. Hors du disque,
; le centre lui-meme : il n'y a plus de hauteur a parcourir.
Func Fx_OrbTopY($fDx, $fCy, $fRadius)
	Local $fInside = $fRadius * $fRadius - $fDx * $fDx
	If $fInside <= 0 Then Return $fCy
	Return $fCy - Sqrt($fInside)
EndFunc   ;==>Fx_OrbTopY
