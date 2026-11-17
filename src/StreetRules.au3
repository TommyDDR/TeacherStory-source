#include-once

; Cadences et vitesses des acteurs de rue (US #1166) : regles de l'original
; (iso/Bus.hx, Bike.hx, Pedestrian.hx, Director.hx).
;
; POURQUOI UN MODULE A PART : ces regles ne lisent aucun etat de jeu ; elles se
; testent seules (tests/test_street_rules.au3). Les pilotes sont Bus.au3,
; StreetActorCommon.au3 (moto, pietons) et CorridorProf.au3 (le dirlo).
;
; Vitesses en cases par image de l'original (30 images/s, 1 case = 15,65 unites
; monde), montee en vitesse d'Iso.update (accelMul += accel a chaque image).
; - Bus : premier passage 40 a 120 s apres l'entree, puis 40 a 120 s apres
;   chaque passage. Arrive a 0.13 (accel 0.03) sur 9 cases, s'arrete, repart
;   5 s apres son depart a 0.25 ; freins 2 s puis 4,5 s apres son depart.
; - Moto : 0.2 (accel 0.03), toutes les 80 a 150 s ; jamais en sciences ni avec
;   Eddy ; jamais en meme temps que le bus (chacun attend que l'autre ait fini).
; - Pietons : un a la fois, vitesse tiree entre 0.04 et 0.08, apparence tiree ;
;   le premier 30 a 60 s apres l'entree, puis 40 a 90 s apres chaque passage.
;   (Pedestrian.newOne tire un sens puis force goingLeft : toujours le meme.)
; - Dirlo : 0.028 ; part 10 a 20 s apres l'entree, puis 1 a 2 s apres chaque
;   arrivee.

Global Const $STREET_FPS = 30
Global Const $STREET_CASE_PX = 15.652476
; Notre salle de sciences (troisieme salle de classe) : la rue sans moto.
Global Const $STREET_SCIENCE_CLASSROOM = 2

Global Const $STREET_VEHICLE_ACCEL = 0.03

Global Const $STREET_BUS_ARRIVE_SPEED = 0.13
Global Const $STREET_BUS_LEAVE_SPEED = 0.25
Global Const $STREET_BUS_CADENCE_MIN_S = 40
Global Const $STREET_BUS_CADENCE_MAX_S = 120
; Trajet d'arrivee de l'original : de y = -10 a y = -1.
Global Const $STREET_BUS_ROUTE_CASES = 9
Global Const $STREET_BUS_LEAVE_AT_MS = 5000
Global Const $STREET_BUS_BRAKE1_AT_MS = 2000
Global Const $STREET_BUS_BRAKE2_AT_MS = 4500
Global Const $STREET_BUS_BRAKE1_VOLUME = 0.3
Global Const $STREET_BUS_BRAKE2_VOLUME = 0.2
Global Const $STREET_BUS_START_VOLUME = 0.1
Global Const $STREET_BUS_PAN = 0.6

Global Const $STREET_MOTO_SPEED = 0.2
Global Const $STREET_MOTO_CADENCE_MIN_S = 80
Global Const $STREET_MOTO_CADENCE_MAX_S = 150

Global Const $STREET_PEDESTRIAN_SPEED_MIN = 0.04
Global Const $STREET_PEDESTRIAN_SPEED_MAX = 0.08
Global Const $STREET_PEDESTRIAN_FIRST_MIN_S = 30
Global Const $STREET_PEDESTRIAN_FIRST_MAX_S = 60
Global Const $STREET_PEDESTRIAN_NEXT_MIN_S = 40
Global Const $STREET_PEDESTRIAN_NEXT_MAX_S = 90

Global Const $STREET_DIRLO_SPEED = 0.028
Global Const $STREET_DIRLO_FIRST_MIN_S = 10
Global Const $STREET_DIRLO_FIRST_MAX_S = 20
Global Const $STREET_DIRLO_NEXT_MIN_S = 1
Global Const $STREET_DIRLO_NEXT_MAX_S = 2

; Vitesse en cases par image -> unites monde par seconde.
Func StreetRules_CasesPerFrameToPxPerSec($fCasesPerFrame)
    Return $fCasesPerFrame * $STREET_FPS * $STREET_CASE_PX
EndFunc

; Delai tire entre deux bornes en secondes (mt.deepnight.Lib.rnd), en ms ;
; $fRandom dans [0, 1[.
Func StreetRules_DelayMs($fMinS, $fMaxS, $fRandom)
    Return ($fMinS + $fRandom * ($fMaxS - $fMinS)) * 1000
EndFunc

; Vitesse d'un pieton pour un tirage $fRandom dans [0, 1[.
Func StreetRules_PedestrianSpeed($fRandom)
    Return $STREET_PEDESTRIAN_SPEED_MIN + $fRandom * ($STREET_PEDESTRIAN_SPEED_MAX - $STREET_PEDESTRIAN_SPEED_MIN)
EndFunc

; Apparence du prochain pieton parmi $iCount ; $fRandom dans [0, 1[.
Func StreetRules_PickPedestrian($iCount, $fRandom)
    If $iCount <= 1 Then Return 0
    Local $i = Int($fRandom * $iCount)
    If $i >= $iCount Then $i = $iCount - 1
    Return $i
EndFunc

; Bike : jamais en cours de sciences ni quand Eddy est l'assistant.
Func StreetRules_MotoAllowed($bScience, $bEddy)
    Return Not ($bScience Or $bEddy)
EndFunc

; Bus.start / Bike.start : chacun attend que l'autre ait fini son passage.
Func StreetRules_CanStartBus($bMotoRunning)
    Return Not $bMotoRunning
EndFunc

Func StreetRules_CanStartMoto($bBusRunning, $bScience, $bEddy)
    If Not StreetRules_MotoAllowed($bScience, $bEddy) Then Return False
    Return Not $bBusRunning
EndFunc

; Multiplicateur de montee en vitesse apres $fFrames images (accelMul).
Func StreetRules_AccelMul($fAccelMul, $fAccel, $fFrames)
    If $fAccel <= 0 Then Return 1
    $fAccelMul += $fAccel * $fFrames
    If $fAccelMul > 1 Then Return 1
    Return $fAccelMul
EndFunc

; Cases parcourues en $iFrames images depuis l'arret (minSpeed 0).
Func StreetRules_TravelCases($iFrames, $fSpeed, $fAccel)
    Local $fMul = 0
    Local $fCases = 0
    For $i = 1 To $iFrames
        $fMul = StreetRules_AccelMul($fMul, $fAccel, 1)
        $fCases += $fSpeed * $fMul
    Next
    Return $fCases
EndFunc

; Images pour parcourir $fCases depuis l'arret.
Func StreetRules_TravelFrames($fCases, $fSpeed, $fAccel)
    If $fSpeed <= 0 Then Return 0
    Local $fMul = 0
    Local $fDone = 0
    Local $iFrames = 0
    While $fDone < $fCases And $iFrames < 100000
        $fMul = StreetRules_AccelMul($fMul, $fAccel, 1)
        $fDone += $fSpeed * $fMul
        $iFrames += 1
    WEnd
    Return $iFrames
EndFunc

; Le bus de l'original arrive a l'arret en ~2,9 s et repart a 5 s : il y reste
; le temps restant.
Func StreetRules_BusStopHoldMs()
    Local $fArriveMs = StreetRules_TravelFrames($STREET_BUS_ROUTE_CASES, $STREET_BUS_ARRIVE_SPEED, $STREET_VEHICLE_ACCEL) * 1000 / $STREET_FPS
    Return $STREET_BUS_LEAVE_AT_MS - $fArriveMs
EndFunc

; Premier frein (2 s apres le depart) : il reste alors ce trajet jusqu'a l'arret.
; Notre rue est plus longue : le frein se cale sur la distance restante.
Func StreetRules_BusBrake1RemainingCases()
    Local $iFrames = Int($STREET_BUS_BRAKE1_AT_MS * $STREET_FPS / 1000)
    Return $STREET_BUS_ROUTE_CASES - StreetRules_TravelCases($iFrames, $STREET_BUS_ARRIVE_SPEED, $STREET_VEHICLE_ACCEL)
EndFunc

; Second frein, a l'arret : 500 ms avant de repartir.
Func StreetRules_BusBrake2AtStopMs()
    Return StreetRules_BusStopHoldMs() - ($STREET_BUS_LEAVE_AT_MS - $STREET_BUS_BRAKE2_AT_MS)
EndFunc
