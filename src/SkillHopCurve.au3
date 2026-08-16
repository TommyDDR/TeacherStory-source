#include-once

; Mecanique pure du saut des eleves (US #977).
;
; CE QUE FAIT UN SAUT : un demi-sinus. La progression va de 0 a 1 sur la duree
; du saut, l'arc vaut Sin(PI * progression) -- donc 0 au depart, 1 au sommet,
; 0 exactement a l'arrivee. C'est ce "exactement" qui compte : l'eleve doit
; retrouver son pixel de depart, sinon la table ne peut pas repasser par le
; cache de composite.
;
; POURQUOI UN MODULE A PART : une quinzaine de modules d'animation recopiaient
; ces quatre lignes, chacun avec sa propre constante PI et sa propre copie de
; l'arrondi signe. Le module est SANS aucune dependance a l'etat du jeu -- il ne
; lit ni $WORLD_RENDER_SCALE ni une quelconque horloge, tout lui est passe en
; parametre. C'est la seule facon de le couvrir depuis tests\ (meme forme que
; HitTest.au3 et SequencedQueue.au3), et donc de tenir enfin sous CI l'arrondi
; signe de l'issue #591, jusqu'ici verifie a l'oeil.
;
; DUPLICATION ASSUMEE : SkillHop_RoundSigned refait ce que fait Utils_Round.
; C'est le prix de l'isolement -- gfx\Utils.au3 tire tout le moteur graphique
; avec lui et n'est pas incluable seul depuis un test. Les deux fonctions sont
; bit-a-bit identiques, cf. le commentaire de SkillHop_RoundSigned.

Global Const $ANIM_PI = 3.14159265358979

; Arrondi signe : Int() tronque vers ZERO, donc Int(x + 0.5) rabote la moitie
; negative des courbes -- un saut de -0.5 px tombait a 0 alors que +0.5 px
; montait a 1 (cf. issue #591).
;
; La forme -Int(-$f + 0.5) utilisee par les modules d'animation et la forme
; Int($f - 0.5) utilisee par Utils_Round donnent le meme entier pour tout
; $f < 0 : la negation IEEE-754 est exacte (elle ne touche que le bit de signe),
; les deux expressions arrondissent donc la meme valeur du meme cote.
Func SkillHop_RoundSigned($fValue)
    If $fValue >= 0 Then Return Int($fValue + 0.5)
    Return -Int(-$fValue + 0.5)
EndFunc

; Progression bornee a [0, 1] : une frame longue peut depasser la fin de la
; phase avant que l'Update du module ne la solde, et Sin() repasserait alors
; sous zero -- l'eleve s'enfoncerait dans sa table.
Func SkillHop_Clamp01($fProgress)
    If $fProgress < 0 Then Return 0
    If $fProgress > 1 Then Return 1
    Return $fProgress
EndFunc

; Arc du saut, dans [0, 1] : 0 au depart, 1 au sommet, 0 a l'arrivee.
Func SkillHop_Arc($fProgress)
    Return Sin($ANIM_PI * SkillHop_Clamp01($fProgress))
EndFunc

; Decalage d'un axe, en pixels ECRAN, pour une amplitude donnee en pixels MONDE.
;
; L'ordre des multiplications est celui du code d'origine -- ($fAmplitude * arc)
; puis * $fScale. La multiplication flottante n'est pas associative : regrouper
; autrement changerait le dernier bit, donc parfois le pixel.
Func SkillHop_OffsetAxis($fProgress, $fAmplitude, $fScale)
    Return SkillHop_RoundSigned($fAmplitude * SkillHop_Arc($fProgress) * $fScale)
EndFunc

; Decalage VERTICAL d'un saut de $iHopPx pixels monde, en pixels ecran. Negatif
; pendant tout le saut : l'axe Y de l'ecran descend, l'eleve monte.
Func SkillHop_OffsetY($fProgress, $iHopPx, $fScale)
    Return SkillHop_OffsetAxis($fProgress, -$iHopPx, $fScale)
EndFunc
