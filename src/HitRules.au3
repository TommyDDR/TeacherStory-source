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

;--- Degats d'une attaque d'eleve (issue #1213) ----------------------------
;
; Original : St, methode 4850. Une attaque « par niveau » vaut niveau + 1, puis
; grandit avec le niveau de James ; les attaques a degats fixes (Démotivation,
; coups portes par un etat, renvoi de Dissipé) n'ont pas ce multiplicateur. Les
; etats de l'attaquant jouent ensuite sur TOUTES ses attaques, y compris celles a
; 0 degat -- seuls le tick de la Bombe et son souffle y echappent, et ils ne
; passent pas par ici.

; Pente du multiplicateur : + 3 % par niveau de James au-dela du premier
; (constante Data de l'original).
Global Const $HIT_STUDENT_LEVEL_DAMAGE_STEP = 0.03
; Enervé : +1 degat et +3 % de critique.
Global Const $HIT_ANGRY_DAMAGE_BONUS = 1
Global Const $HIT_ANGRY_CRIT_BONUS = 3

; Degats d'une attaque « par niveau » de base $iBase pour un James de niveau
; $iTeacherLevel : base x (1 + 0,03 x (niveau - 1)), arrondie au plus proche. Le
; calcul suit l'ordre de l'original et arrondit comme Math.round (la moitie
; monte) : Floor(x + 0,5).
Func HitRules_StudentAttackDamage($iBase, $iTeacherLevel)
    Local $fFactor = 1.0 + ((Int($iTeacherLevel) - 1) * $HIT_STUDENT_LEVEL_DAMAGE_STEP)
    Return Int(Floor(Int($iBase) * $fFactor + 0.5))
EndFunc

; Etats de l'attaquant, dans l'ordre de l'original : Enervé (+1, +3 % de
; critique), puis Ramollo (-1, jamais sous 0), puis Inoffensif (0).
Func HitRules_ApplyAttackerStates(ByRef $iDamage, ByRef $iCritPct, $bAngry, $bSoftened, $bHarmless)
    If $bAngry Then
        $iDamage = Int($iDamage) + $HIT_ANGRY_DAMAGE_BONUS
        $iCritPct = Int($iCritPct) + $HIT_ANGRY_CRIT_BONUS
    EndIf
    If $bSoftened Then
        $iDamage = Int($iDamage) - 1
        If $iDamage < 0 Then $iDamage = 0
    EndIf
    If $bHarmless Then $iDamage = 0
EndFunc

;--- Coup recu par un eleve (issue #1213) ------------------------------------
;
; Original : St, methodes 4824 (etats de l'eleve) et 4836 (coup recu). Les etats
; de l'eleve sont lus DANS L'ORDRE OU IL LES A RECUS, et cet ordre compte :
; Débile puis Largué rend -(d - 1), Largué puis Débile rend 0. Ils s'appliquent
; AVANT le jet : le critique double le resultat.

; Les etats lus par le coup (index de l'enum SState, = etats.id).
Global Const $HIT_ETAT_DUMB = 3             ; « Débile » : -1, jamais sous 0
Global Const $HIT_ETAT_IN_LOVE = 13         ; « Amoureux » : +200 % de resistance, amoureux tout pres
Global Const $HIT_ETAT_BROKEN_HEART = 14    ; « Coeur brisé » : +80 % de resistance
Global Const $HIT_ETAT_LOST = 18            ; « Largué » : signe inverse
Global Const $HIT_ETAT_ILLUMINATION = 20    ; « Illumination » : critique force, resistance annulee
Global Const $HIT_ETAT_CHAT = 21            ; « Discute » : +30 % de resistance
Global Const $HIT_ETAT_ATTENTIVE = 22       ; « Attentif » : +1 si le coup porte
Global Const $HIT_ETAT_VERY_ATTENTIVE = 23  ; « Très attentif » : +2 si le coup porte

Global Const $HIT_IN_LOVE_RESIST_BONUS = 200
Global Const $HIT_BROKEN_HEART_RESIST_BONUS = 80
Global Const $HIT_CHAT_RESIST_BONUS = 30
; Illumination : une chance de critique hors de portee du jet, et le coup ne
; peut plus etre resiste -- sauf si un etat lu APRES elle en remet.
Global Const $HIT_ILLUMINATION_CRIT_PCT = 200

; Applique les etats de l'eleve touche ($aEtats : ses etats, dans l'ordre de
; pose) a un coup de base $iBase. $iDamage, $iCritPct et $iResistPct arrivent
; avec les valeurs du coup (degats = base) et repartent modifies. $bLoverNear :
; son amoureux est dans les 8 cases autour. $aConsumed rend les etats que le coup
; consomme (Illumination, Attentif, Très attentif), a retirer par l'appelant.
Func HitRules_ApplyTargetStates($aEtats, $iBase, $bLoverNear, ByRef $iDamage, ByRef $iCritPct, ByRef $iResistPct, ByRef $aConsumed)
    Local $aOut[0]
    For $i = 0 To UBound($aEtats) - 1
        Switch Int($aEtats[$i])
            Case $HIT_ETAT_BROKEN_HEART
                $iResistPct += $HIT_BROKEN_HEART_RESIST_BONUS
            Case $HIT_ETAT_IN_LOVE
                If $bLoverNear Then $iResistPct += $HIT_IN_LOVE_RESIST_BONUS
            Case $HIT_ETAT_DUMB
                $iDamage -= 1
                If $iDamage < 0 Then $iDamage = 0
            Case $HIT_ETAT_CHAT
                $iResistPct += $HIT_CHAT_RESIST_BONUS
            Case $HIT_ETAT_ILLUMINATION
                $iCritPct = $HIT_ILLUMINATION_CRIT_PCT
                $iResistPct = 0
                __HitRules_Append($aOut, $HIT_ETAT_ILLUMINATION)
            Case $HIT_ETAT_LOST
                $iDamage = -$iDamage
            ; Attentif et Très attentif testent la BASE du coup, pas les degats
            ; deja modifies : ils ne jouent (et ne tombent) que si le coup porte.
            Case $HIT_ETAT_ATTENTIVE
                If Int($iBase) > 0 Then
                    $iDamage += 1
                    __HitRules_Append($aOut, $HIT_ETAT_ATTENTIVE)
                EndIf
            Case $HIT_ETAT_VERY_ATTENTIVE
                If Int($iBase) > 0 Then
                    $iDamage += 2
                    __HitRules_Append($aOut, $HIT_ETAT_VERY_ATTENTIVE)
                EndIf
        EndSwitch
    Next
    $aConsumed = $aOut
EndFunc

Func __HitRules_Append(ByRef $aArr, $vValue)
    ReDim $aArr[UBound($aArr) + 1]
    $aArr[UBound($aArr) - 1] = $vValue
EndFunc

; Nature d'un coup sur un eleve : le jet unique, la resistance ignoree si le coup
; ne l'admet pas ($bNoResist : Exercice). Un coup nul ou negatif (Largué) n'est
; jamais critique, mais une resistance peut encore l'annuler.
Func HitRules_ResolveStudentHit($iRoll, $iDamage, $iCritPct, $iResistPct, $bNoResist = False)
    Return HitRules_Resolve($iRoll, $iDamage, $iCritPct, ($bNoResist ? 0 : $iResistPct))
EndFunc

; Soin d'un objet : sa valeur de base majoree de $iBoostPct pour cent (les niveaux
; de « Fin gourmet »), arrondie au plus proche -- la moitie monte : 15 a +10 %
; rend 17, pas 16.
Func HitRules_HealAmount($iBase, $iBoostPct)
    If Int($iBase) <= 0 Then Return 0
    If Int($iBoostPct) <= 0 Then Return Int($iBase)
    Return Int((Int($iBase) * (100 + Int($iBoostPct)) + 50) / 100)
EndFunc
