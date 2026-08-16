#include-once
#include "..\src\SkillHopCurve.au3"
#include "_assert.au3"

; Tests de la mecanique de saut des eleves (US #977).
;
; Contrat teste, dans l'ordre d'importance :
;
;   1. L'ARRONDI SIGNE (issue #591). Int() tronque vers ZERO : Int(x + 0.5)
;      rabote toute la moitie negative des courbes -- un decalage de -0.5 px
;      tombait a 0 alors que +0.5 px montait a 1. Le bug etait invisible tant
;      qu'on ne regardait pas la camera d'une petite salle (valeurs negatives),
;      et il n'avait jusqu'ici AUCUNE couverture automatique.
;   2. LE RETOUR EXACT A LA PLACE. Sin(PI) ne vaut pas zero en flottant mais
;      1.22e-16 : l'arrondi doit ramener la fin de la courbe a 0 pile. Sinon
;      l'eleve finit son saut a un pixel de sa chaise, et sa table ne repasse
;      jamais par le cache de composite -- perte de FPS silencieuse.
;   3. LE BORNAGE de la progression : une frame longue peut depasser la fin de
;      la phase avant que l'Update du module ne la solde, et Sin() repasserait
;      alors sous zero (l'eleve s'enfoncerait dans sa table).
;
; Le module est volontairement sans dependance a l'etat du jeu, ce qui permet
; de l'inclure seul ici -- les modules d'animation, eux, ne sont pas incluables
; hors du jeu.

Func Test_SkillHopCurve()
    _Test_Section("SkillHopCurve")

    ; --- Arrondi signe (issue #591) -----------------------------------------
    ; Le cote positif se comporte comme l'arrondi usuel...
    _eq(SkillHop_RoundSigned(0), 0, "round(0) = 0")
    _eq(SkillHop_RoundSigned(0.4), 0, "round(0.4) = 0")
    _eq(SkillHop_RoundSigned(0.5), 1, "round(0.5) = 1")
    _eq(SkillHop_RoundSigned(2.4), 2, "round(2.4) = 2")
    _eq(SkillHop_RoundSigned(2.5), 3, "round(2.5) = 3")
    _eq(SkillHop_RoundSigned(2.6), 3, "round(2.6) = 3")

    ; ... et le cote negatif en est le MIROIR. C'est tout l'objet de #591 :
    ; Int(-0.5 + 0.5) rendait 0, et le demi-pixel vers le haut disparaissait.
    _eq(SkillHop_RoundSigned(-0.4), 0, "round(-0.4) = 0")
    _eq(SkillHop_RoundSigned(-0.5), -1, "round(-0.5) = -1 (et non 0)")
    _eq(SkillHop_RoundSigned(-2.4), -2, "round(-2.4) = -2")
    _eq(SkillHop_RoundSigned(-2.5), -3, "round(-2.5) = -3")
    _eq(SkillHop_RoundSigned(-2.6), -3, "round(-2.6) = -3")

    ; Miroir exact sur toute la plage utile : un saut qui monte de N pixels doit
    ; redescendre des memes N pixels, sinon l'eleve derive.
    Local $afMirror[6] = [0.5, 1.5, 2.5, 0.75, 3.2, 7.999]
    For $i = 0 To UBound($afMirror) - 1
        _eq(SkillHop_RoundSigned(-$afMirror[$i]), -SkillHop_RoundSigned($afMirror[$i]), _
                "round(-" & $afMirror[$i] & ") = -round(" & $afMirror[$i] & ")")
    Next

    ; --- Bornage de la progression ------------------------------------------
    _eq(SkillHop_Clamp01(-1), 0, "clamp(-1) = 0")
    _eq(SkillHop_Clamp01(0), 0, "clamp(0) = 0")
    _eq(SkillHop_Clamp01(0.42), 0.42, "clamp(0.42) = 0.42")
    _eq(SkillHop_Clamp01(1), 1, "clamp(1) = 1")
    _eq(SkillHop_Clamp01(2.5), 1, "clamp(2.5) = 1")

    ; --- Arc du saut ---------------------------------------------------------
    _eq(SkillHop_Arc(0), 0, "arc(0) = 0")
    _eq(SkillHop_Arc(0.5), 1, "arc(0.5) = 1 (sommet)")
    ; Sin(PI) vaut 1.22e-16 en flottant, pas zero : on borne au lieu d'egaler.
    _ok(Abs(SkillHop_Arc(1)) < 0.000000001, "arc(1) revient a zero")
    ; Symetrie : la montee et la descente sont le meme demi-sinus.
    _ok(Abs(SkillHop_Arc(0.25) - SkillHop_Arc(0.75)) < 0.000000000001, "arc symetrique 0.25 / 0.75")
    _ok(Abs(SkillHop_Arc(0.1) - SkillHop_Arc(0.9)) < 0.000000000001, "arc symetrique 0.1 / 0.9")
    ; L'arc ne sort jamais de [0, 1], meme hors phase (progression bornee).
    _eq(SkillHop_Arc(-0.5), 0, "arc(-0.5) = 0 (progression bornee)")
    _ok(Abs(SkillHop_Arc(1.5)) < 0.000000001, "arc(1.5) reste a zero (progression bornee)")

    ; --- Decalage vertical ---------------------------------------------------
    ; L'axe Y de l'ecran descend : un saut donne un decalage NEGATIF.
    _eq(SkillHop_OffsetY(0.5, 10, 1), -10, "sommet d'un saut de 10 px a l'echelle 1")
    _eq(SkillHop_OffsetY(0.5, 3, 2), -6, "sommet d'un saut de 3 px a l'echelle 2")
    _ok(SkillHop_OffsetY(0.25, 10, 1) < 0, "l'eleve est en l'air a la montee")
    _ok(SkillHop_OffsetY(0.75, 10, 1) < 0, "l'eleve est encore en l'air a la descente")

    ; Depart et arrivee EXACTEMENT a zero : c'est ce qui rend la table au cache.
    _eq(SkillHop_OffsetY(0, 10, 1), 0, "depart du saut a zero pile")
    _eq(SkillHop_OffsetY(1, 10, 1), 0, "arrivee du saut a zero pile")
    _eq(SkillHop_OffsetY(1.5, 10, 1), 0, "frame longue : toujours zero pile")
    _eq(SkillHop_OffsetY(0, 200, 4), 0, "depart a zero pile, grande amplitude")
    _eq(SkillHop_OffsetY(1, 200, 4), 0, "arrivee a zero pile, grande amplitude")

    ; --- Decalage d'un axe quelconque ---------------------------------------
    ; Une amplitude positive pousse vers les X croissants (recul de l'eleve),
    ; une amplitude negative vers les X decroissants.
    _eq(SkillHop_OffsetAxis(0.5, 4, 1), 4, "axe : amplitude positive")
    _eq(SkillHop_OffsetAxis(0.5, -5, 2), -10, "axe : amplitude negative a l'echelle 2")
    _eq(SkillHop_OffsetAxis(1, 4, 1), 0, "axe : retour exact a la place")

    ; Le decalage vertical n'est que l'axe avec l'amplitude inversee.
    Local $afProgress[5] = [0, 0.17, 0.5, 0.83, 1]
    For $i = 0 To UBound($afProgress) - 1
        _eq(SkillHop_OffsetY($afProgress[$i], 7, 3), SkillHop_OffsetAxis($afProgress[$i], -7, 3), _
                "offsetY = offsetAxis(-amplitude) a p=" & $afProgress[$i])
    Next
EndFunc
