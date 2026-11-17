#include-once
#include "GameFeedbackRules.au3"

; Regles pures d'un coup : critique, resistance, degats (issue #1197).
;
; POURQUOI UN MODULE A PART : le tirage d'un coup ne lit aucun etat de jeu. Il
; prend un jet, des degats et deux chances, et rend la nature du coup. Isole ici,
; sans dependance au jeu, il est couvert par tests\test_hit_rules.au3 -- alors que
; SkillsLogic.au3 et StudentAttacksLogic.au3, qui l'appellent, ne sont pas
; incluables hors du jeu.
;
; La regle : UN SEUL jet de 0 a 99 decide a la fois du critique et de la
; resistance. Le critique occupe le haut de la plage, la resistance le bas : un
; coup n'est jamais les deux a la fois, et le critique passe en premier quand les
; deux plages se recouvrent.

;--- Chances de base, en pourcentage ------------------------------------------

; James frappe un eleve : critique de base, puis par niveau de « Coup critique
; amélioré » (la valeur des passifs crit_chance_up).
Global Const $HIT_TEACHER_CRIT_PCT = 1
; Un eleve frappe James : critique fixe, et resistance de base de James, a
; laquelle s'ajoutent les niveaux de « Résistance améliorée » (damage_resist_pct).
Global Const $HIT_STUDENT_CRIT_PCT = 1
Global Const $HIT_TEACHER_RESIST_PCT = 2
; Un eleve ne resiste pas aux coups de James : seuls ses etats l'en protegent.
Global Const $HIT_STUDENT_RESIST_PCT = 0

;--- Degats d'un critique -----------------------------------------------------

; Critique de James : degats doubles. Critique d'un eleve : une fois et demie,
; arrondi au plus proche (la moitie monte : 1 -> 2, 3 -> 5).
Global Const $HIT_TEACHER_CRIT_FACTOR = 2
Global Const $HIT_STUDENT_CRIT_FACTOR = 1.5

; Un jet valide : 0 a $HIT_ROLL_SIDES - 1.
Global Const $HIT_ROLL_SIDES = 100

; Tire le jet d'un coup.
Func HitRules_Roll()
    Return Random(0, $HIT_ROLL_SIDES - 1, 1)
EndFunc

; Nature du coup pour le jet $iRoll (0 a 99) : $GFB_HIT_CRITIC, $GFB_HIT_RESIST ou
; $GFB_HIT_NORMAL.
;   - critique : le coup porte ($iDamage > 0) et le jet tombe dans les $iCritPct
;     valeurs du haut ;
;   - sinon resiste : le jet tombe dans les $iResistPct valeurs du bas, ou -- si
;     $bZeroIsResist -- le coup ne fait aucun degat (un coup nul est un coup
;     resiste : il s'affiche « Résiste », pas « -0 »).
Func HitRules_Resolve($iRoll, $iDamage, $iCritPct, $iResistPct, $bZeroIsResist = False)
    If Int($iDamage) > 0 And Int($iRoll) >= $HIT_ROLL_SIDES - Int($iCritPct) Then Return $GFB_HIT_CRITIC
    If Int($iRoll) < Int($iResistPct) Then Return $GFB_HIT_RESIST
    If $bZeroIsResist And Int($iDamage) = 0 Then Return $GFB_HIT_RESIST
    Return $GFB_HIT_NORMAL
EndFunc

; Degats d'un coup de James selon sa nature : doubles s'il est critique, nuls
; s'il est resiste.
Func HitRules_TeacherDamage($iDamage, $iType)
    Return HitRules_ApplyType($iDamage, $iType, $HIT_TEACHER_CRIT_FACTOR)
EndFunc

; Degats d'un coup d'eleve sur James selon sa nature : une fois et demie s'il est
; critique, nuls s'il est resiste.
Func HitRules_StudentDamage($iDamage, $iType)
    Return HitRules_ApplyType($iDamage, $iType, $HIT_STUDENT_CRIT_FACTOR)
EndFunc

Func HitRules_ApplyType($iDamage, $iType, $fCritFactor)
    Switch $iType
        Case $GFB_HIT_RESIST
            Return 0
        Case $GFB_HIT_CRITIC
            ; Degats positifs : Round arrondit la moitie vers le haut.
            Return Int(Round(Int($iDamage) * $fCritFactor))
    EndSwitch
    Return Int($iDamage)
EndFunc

; Chance de critique de James : la base, ses passifs, et le bonus d'un assistant
; ($iHelperBonusPct, 0 sans assistant concerne).
Func HitRules_TeacherCritChance($iPassivePct, $iHelperBonusPct = 0)
    Return $HIT_TEACHER_CRIT_PCT + Int($iPassivePct) + Int($iHelperBonusPct)
EndFunc

; Chance de James de resister au coup d'un eleve : la base, ses passifs, et le
; bonus d'un assistant.
Func HitRules_TeacherResistChance($iPassivePct, $iHelperBonusPct = 0)
    Return $HIT_TEACHER_RESIST_PCT + Int($iPassivePct) + Int($iHelperBonusPct)
EndFunc

; Soin d'un objet : sa valeur de base majoree de $iBoostPct pour cent (les niveaux
; de « Fin gourmet »), arrondie au plus proche -- la moitie monte : 15 a +10 %
; rend 17, pas 16.
Func HitRules_HealAmount($iBase, $iBoostPct)
    If Int($iBase) <= 0 Then Return 0
    If Int($iBoostPct) <= 0 Then Return Int($iBase)
    Return Int((Int($iBase) * (100 + Int($iBoostPct)) + 50) / 100)
EndFunc
