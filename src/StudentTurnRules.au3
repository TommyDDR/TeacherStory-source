#include-once

; Regles pures du tour des eleves (issue #1195) : qui est hostile, qui agit,
; quelle action sort.
;
; POURQUOI UN MODULE A PART : ces choix ne lisent aucun etat de jeu. Ils prennent
; des nombres (niveau, compteurs, poids, jets) et rendent un nombre. Isoles ici,
; sans dependance au jeu, ils sont couverts par tests\test_student_turn_rules.au3
; -- StudentAttacksLogic.au3, qui les appelle, n'est pas incluable hors du jeu.
;
; LE TOUR, EN BREF
;   - Un eleve HOSTILE attaque James avec les actions de son caractere. Un eleve
;     qui ne l'est pas ne fait que lever la main ou s'ennuyer.
;   - Chaque eleve porte un compteur d'initiative qui descend a chaque tour, bien
;     plus vite s'il est hostile. Celui dont le compteur est le plus bas agit,
;     puis son compteur repart du debut.
;   - L'action est tiree au poids dans la liste du caractere ; refaire la meme
;     action deux fois de suite pese moitie moins.

;--- Eleves hostiles au debut d'un cours ---------------------------------------

; L'original recoit l'hostilite de chaque eleve du serveur (champ `_h`) : la
; regle n'est pas dans le client. Regle maison (issue #1234), calee sur un cours
; observe a trois hostiles au niveau 14 :
;   - chaque eleve est hostile avec une chance de hostilite de son caractere (1
;     a 5) x ($STR_HOSTILE_LEVEL_OFFSET + niveau de James) %, au plus
;     $STR_HOSTILE_CHANCE_MAX % ;
;   - jamais plus de la moitie de la classe ;
;   - aucun minimum : une classe peut demarrer sans hostile.
Global Const $STR_HOSTILE_LEVEL_OFFSET = 2
Global Const $STR_HOSTILE_CHANCE_MAX = 75

; Chance (%) qu'un eleve du caractere d'hostilite $iHostility soit hostile au
; debut d'un cours, James etant au niveau $iTeacherLevel.
Func StudentTurnRules_HostileChancePct($iHostility, $iTeacherLevel)
    Local $iLevel = Int($iTeacherLevel)
    If $iLevel < 1 Then $iLevel = 1
    Local $iCharHostility = Int($iHostility)
    If $iCharHostility < 1 Then $iCharHostility = 1
    Local $iPct = $iCharHostility * ($STR_HOSTILE_LEVEL_OFFSET + $iLevel)
    If $iPct > $STR_HOSTILE_CHANCE_MAX Then $iPct = $STR_HOSTILE_CHANCE_MAX
    Return $iPct
EndFunc

; Hostiles de depart au plus, pour une classe de $iStudentCount eleves.
Func StudentTurnRules_MaxInitialHostiles($iStudentCount)
    If $iStudentCount <= 0 Then Return 0
    Return Int($iStudentCount / 2)
EndFunc

;--- Tirage au poids ------------------------------------------------------------

; Somme des poids strictement positifs : le nombre de jets possibles.
Func StudentTurnRules_TotalWeight(ByRef $aWeights)
    Local $iTotal = 0
    For $i = 0 To UBound($aWeights) - 1
        If $aWeights[$i] > 0 Then $iTotal += Int($aWeights[$i])
    Next
    Return $iTotal
EndFunc

; Index designe par le jet $iRoll (0 a TotalWeight - 1), les jets etant
; distribues dans l'ordre de la liste. Une entree de poids nul ou negatif ne sort
; jamais. -1 si rien ne peut sortir ou si le jet est hors bornes.
Func StudentTurnRules_PickWeighted(ByRef $aWeights, $iRoll)
    If $iRoll < 0 Then Return -1
    For $i = 0 To UBound($aWeights) - 1
        If $aWeights[$i] <= 0 Then ContinueLoop
        If $iRoll < $aWeights[$i] Then Return $i
        $iRoll -= Int($aWeights[$i])
    Next
    Return -1
EndFunc

; Tire un index au poids. -1 si rien ne peut sortir.
Func StudentTurnRules_DrawWeighted(ByRef $aWeights)
    Local $iTotal = StudentTurnRules_TotalWeight($aWeights)
    If $iTotal <= 0 Then Return -1
    Return StudentTurnRules_PickWeighted($aWeights, Random(0, $iTotal - 1, 1))
EndFunc

;--- Initiative -----------------------------------------------------------------

; Compteur de depart, et apres chaque action de l'eleve.
Global Const $STR_INITIATIVE_START = 20
; Pas de base tire a chaque tour : 1 ou 2.
Global Const $STR_INITIATIVE_STEP_MIN = 1
Global Const $STR_INITIATIVE_STEP_MAX = 2
; Ajoute au pas d'un eleve hostile, et a celui d'un eleve sous Acceleration.
Global Const $STR_INITIATIVE_BONUS = 4
; Poids d'un eleve dans le tirage de celui qui agit.
Global Const $STR_ACTOR_WEIGHT_HOSTILE = 5
Global Const $STR_ACTOR_WEIGHT_CALM = 1

; De combien descend le compteur d'un eleve ce tour-ci. $iBase : le pas tire (1 ou
; 2). Debile divise le tout par deux, arrondi vers le bas.
Func StudentTurnRules_InitiativeStep($iBase, $bHostile, $bAccelerated, $bDumb)
    Local $iStep = Int($iBase)
    If $bHostile Then $iStep += $STR_INITIATIVE_BONUS
    If $bAccelerated Then $iStep += $STR_INITIATIVE_BONUS
    If $bDumb Then $iStep = Int($iStep / 2)
    Return $iStep
EndFunc

; Compteur apres le pas : jamais sous zero.
Func StudentTurnRules_NextInitiative($iCurrent, $iStep)
    Local $iNext = Int($iCurrent) - Int($iStep)
    If $iNext < 0 Then $iNext = 0
    Return $iNext
EndFunc

Func StudentTurnRules_ActorWeight($bHostile)
    Return $bHostile ? $STR_ACTOR_WEIGHT_HOSTILE : $STR_ACTOR_WEIGHT_CALM
EndFunc

; Remplit $aOut avec les candidats de $aCandidates dont le compteur est le plus
; bas -- le groupe dans lequel on tire celui qui agit. $aInitiatives est indexe
; comme les eleves. Renvoie leur nombre.
Func StudentTurnRules_LowestInitiativeGroup(ByRef $aCandidates, ByRef $aInitiatives, ByRef $aOut)
    Local $iCount = UBound($aCandidates)
    Local $aGroup[$iCount]
    Local $iGroup = 0
    Local $iLowest = -1
    For $i = 0 To $iCount - 1
        Local $iValue = Int($aInitiatives[$aCandidates[$i]])
        If $iLowest < 0 Or $iValue < $iLowest Then
            $iLowest = $iValue
            $iGroup = 0
        EndIf
        If $iValue = $iLowest Then
            $aGroup[$iGroup] = $aCandidates[$i]
            $iGroup += 1
        EndIf
    Next
    ReDim $aGroup[$iGroup]
    $aOut = $aGroup
    Return $iGroup
EndFunc

;--- Action ---------------------------------------------------------------------

; Poids d'une action dans le tirage : son poids de table, divise par deux et
; arrondi au plus proche (la moitie monte : 1 reste 1, 3 donne 2) si c'est
; l'action que l'eleve vient de faire.
Func StudentTurnRules_AttackWeight($iWeight, $bRepeated)
    If $iWeight <= 0 Then Return 0
    If Not $bRepeated Then Return Int($iWeight)
    Return Int(Round(Int($iWeight) / 2))
EndFunc

;--- Ultime ---------------------------------------------------------------------

; Une seule attaque ultime par cours, pour toute la classe. Un compte a rebours
; descend a chaque tour ou un eleve disponible en porte une ; a zero, l'un d'eux,
; tire au hasard, la lance.
; (Sa valeur de depart n'est pas une donnee du jeu d'origine : elle est derivee
; du seuil de charge de l'attaque, un tour pour $STR_ULTIMA_CHARGE_PER_TURN
; points -- soit 6 a 10 tours.)
Global Const $STR_ULTIMA_CHARGE_PER_TURN = 5
; Compte a rebours solde : l'ultime du cours est partie, ou la classe n'en a pas.
Global Const $STR_COUNTDOWN_NONE = -1

; Compte a rebours de depart pour le plus petit seuil de charge de la classe.
Func StudentTurnRules_UltimaCountdown($iLowestThreshold)
    If $iLowestThreshold <= 0 Then Return $STR_COUNTDOWN_NONE
    Return Int(Ceiling($iLowestThreshold / $STR_ULTIMA_CHARGE_PER_TURN))
EndFunc

; Fait descendre un compte a rebours d'un tour. Vrai quand il vient d'arriver a
; zero : l'evenement part ce tour-ci. Un compte solde ne bouge plus.
Func StudentTurnRules_TickCountdown(ByRef $iCountdown)
    If $iCountdown = $STR_COUNTDOWN_NONE Then Return False
    If $iCountdown > 0 Then $iCountdown -= 1
    Return ($iCountdown <= 0)
EndFunc

;--- « Passe un truc » ----------------------------------------------------------

; L'objet n'est pas une action de caractere : il est lance une fois par cours, par
; un eleve disponible tire au hasard, au bout d'un compte a rebours en tours.
; (Meme remarque : la valeur de depart est une regle maison.)
Global Const $STR_PASS_OBJECT_DELAY_MIN = 2
Global Const $STR_PASS_OBJECT_DELAY_MAX = 6

Func StudentTurnRules_DrawPassObjectDelay()
    Return Random($STR_PASS_OBJECT_DELAY_MIN, $STR_PASS_OBJECT_DELAY_MAX, 1)
EndFunc

;--- Main levee -----------------------------------------------------------------

; Les demandes d'un eleve qui leve la main.
Global Enum _
        $STR_HAND_QUESTION = 0, _   ; il a une question
        $STR_HAND_OUT, _            ; il veut sortir
        $STR_HAND_HEAL, _           ; il rend du self-control a James
        $STR_HAND_NOTE, _           ; il a compris : « Note +1 »
        $STR_HAND_COUNT

; Une main levee qu'on laisse sans reponse retombe au bout de quelques tours :
; l'eleve s'enrage, et devient hostile si sa demande l'etait. Faces du de qui
; decide si la demande est hostile, par nature de demande.
; (Original, St methode 4814 : n° 63 = sortir, random(2) ; n° 64 = question,
; random(3) > 0 ; issue #1215 -- #1195 les avait lues dans l'autre sens.)
Global Const $STR_HAND_HOSTILE_SIDES_OUT = 2
Global Const $STR_HAND_HOSTILE_SIDES_OTHER = 3

; Nombre de faces du de pour cette demande : le jet va de 0 a faces - 1.
Func StudentTurnRules_HandHostileSides($iRequest)
    Return ($iRequest = $STR_HAND_OUT) ? $STR_HAND_HOSTILE_SIDES_OUT : $STR_HAND_HOSTILE_SIDES_OTHER
EndFunc

; La demande est-elle hostile pour ce jet ? Une sortie l'est une fois sur deux,
; une question deux fois sur trois, un soin ou une note une fois sur trois.
Func StudentTurnRules_IsHandHostile($iRequest, $iRoll)
    Switch $iRequest
        Case $STR_HAND_QUESTION
            Return ($iRoll > 0)
    EndSwitch
    Return ($iRoll = 0)
EndFunc

; Nombre de tours pendant lesquels la main reste levee : 1 a 3 pour une question
; ou une sortie, 1 a 2 pour un soin ou une note. Renvoie le maximum.
Func StudentTurnRules_HandMaxTurns($iRequest)
    Switch $iRequest
        Case $STR_HAND_QUESTION, $STR_HAND_OUT
            Return 3
    EndSwitch
    Return 2
EndFunc

Func StudentTurnRules_DrawHandTurns($iRequest)
    Return Random(1, StudentTurnRules_HandMaxTurns($iRequest), 1)
EndFunc

Func StudentTurnRules_DrawHandHostile($iRequest)
    Return StudentTurnRules_IsHandHostile($iRequest, Random(0, StudentTurnRules_HandHostileSides($iRequest) - 1, 1))
EndFunc
