#include-once
#include "..\src\StreetRules.au3"
#include "..\src\NavGrid.au3"
#include "_assert.au3"

; Cadences et vitesses des acteurs de rue (US #1166) : vitesses converties,
; delais tires dans leurs bornes, exclusions de la moto, horaires du bus.

Func Test_StreetRules()
    _Test_Section("Acteurs de rue (#1166)")

    ; --- Vitesses -------------------------------------------------------------
    _eq($STREET_CASE_PX, $NAV_CASE_WORLD_LENGTH, "une case : la meme longueur que la grille")
    _eq(Round(StreetRules_CasesPerFrameToPxPerSec($STREET_BUS_ARRIVE_SPEED)), 61, "bus a l'arrivee : 0.13 ~ 61 unites/s")
    _eq(Round(StreetRules_CasesPerFrameToPxPerSec($STREET_BUS_LEAVE_SPEED)), 117, "bus au depart : 0.25 ~ 117 unites/s")
    _eq(Round(StreetRules_CasesPerFrameToPxPerSec($STREET_MOTO_SPEED)), 94, "moto : 0.2 ~ 94 unites/s")
    _eq(Round(StreetRules_CasesPerFrameToPxPerSec($STREET_DIRLO_SPEED)), 13, "dirlo : 0.028 ~ 13 unites/s")
    _eq(Round(StreetRules_CasesPerFrameToPxPerSec(StreetRules_PedestrianSpeed(0))), 19, "pieton le plus lent : ~ 19 unites/s")
    _eq(Round(StreetRules_CasesPerFrameToPxPerSec(StreetRules_PedestrianSpeed(0.999))), 38, "pieton le plus rapide : ~ 38 unites/s")

    ; --- Cadences : toujours dans les bornes ----------------------------------
    Local $bBus = True, $bMoto = True, $bPed = True, $bDirlo = True
    For $k = 0 To 99
        Local $f = $k / 100
        Local $iMs = StreetRules_DelayMs($STREET_BUS_CADENCE_MIN_S, $STREET_BUS_CADENCE_MAX_S, $f)
        If $iMs < 40000 Or $iMs >= 120000 Then $bBus = False
        $iMs = StreetRules_DelayMs($STREET_MOTO_CADENCE_MIN_S, $STREET_MOTO_CADENCE_MAX_S, $f)
        If $iMs < 80000 Or $iMs >= 150000 Then $bMoto = False
        $iMs = StreetRules_DelayMs($STREET_PEDESTRIAN_FIRST_MIN_S, $STREET_PEDESTRIAN_FIRST_MAX_S, $f)
        If $iMs < 30000 Or $iMs >= 60000 Then $bPed = False
        $iMs = StreetRules_DelayMs($STREET_PEDESTRIAN_NEXT_MIN_S, $STREET_PEDESTRIAN_NEXT_MAX_S, $f)
        If $iMs < 40000 Or $iMs >= 90000 Then $bPed = False
        $iMs = StreetRules_DelayMs($STREET_DIRLO_NEXT_MIN_S, $STREET_DIRLO_NEXT_MAX_S, $f)
        If $iMs < 1000 Or $iMs >= 2000 Then $bDirlo = False
        Local $fSpeed = StreetRules_PedestrianSpeed($f)
        If $fSpeed < 0.04 Or $fSpeed >= 0.08 Then $bPed = False
    Next
    _ok($bBus, "bus : 40 a 120 s")
    _ok($bMoto, "moto : 80 a 150 s")
    _ok($bPed, "pietons : 30 a 60 s puis 40 a 90 s, vitesse 0.04 a 0.08")
    _ok($bDirlo, "dirlo : 1 a 2 s apres chaque arrivee")
    _eq(StreetRules_DelayMs($STREET_DIRLO_FIRST_MIN_S, $STREET_DIRLO_FIRST_MAX_S, 0), 10000, "dirlo : premier depart a 10 s au plus tot")
    _eq(StreetRules_PickPedestrian(2, 0) & StreetRules_PickPedestrian(2, 0.6) & StreetRules_PickPedestrian(1, 0.9), "010", _
            "apparence du pieton tiree parmi les acteurs")

    ; --- Exclusions -------------------------------------------------------------
    _ok(StreetRules_CanStartMoto(False, False, False), "moto : libre")
    _ok(Not StreetRules_CanStartMoto(False, True, False), "moto : jamais en sciences")
    _ok(Not StreetRules_CanStartMoto(False, False, True), "moto : jamais avec Eddy")
    _ok(Not StreetRules_CanStartMoto(True, False, False), "moto : attend la fin du bus")
    _ok(Not StreetRules_CanStartBus(True) And StreetRules_CanStartBus(False), "bus : attend la fin de la moto")

    ; --- Montee en vitesse et horaires du bus ---------------------------------
    _eq(StreetRules_AccelMul(0, 0.03, 1), 0.03, "accel 0.03 : 3 % de la vitesse a la 1re image")
    _eq(StreetRules_AccelMul(0.99, 0.03, 1), 1, "... plafonnee a 100 %")
    _eq(StreetRules_AccelMul(0, 0, 1), 1, "sans accel : pleine vitesse")
    _eq(Round(StreetRules_TravelCases(34, 1, 0.03), 2), 17.83, "34 images : la rampe puis une image pleine")
    Local $iArrive = StreetRules_TravelFrames($STREET_BUS_ROUTE_CASES, $STREET_BUS_ARRIVE_SPEED, $STREET_VEHICLE_ACCEL)
    _eq($iArrive, 86, "bus : 9 cases a 0.13 depuis l'arret en 86 images (~2,9 s)")
    _ok(StreetRules_BusStopHoldMs() > 2000 And StreetRules_BusStopHoldMs() < 2300, "bus : ~2,1 s a l'arret (depart 5 s apres l'arrivee en rue)")
    _ok(StreetRules_BusBrake1RemainingCases() > 3 And StreetRules_BusBrake1RemainingCases() < 3.6, "bus : 1er frein a ~3,3 cases de l'arret")
    _eq(Round(StreetRules_BusStopHoldMs() - StreetRules_BusBrake2AtStopMs()), 500, "bus : 2e frein 500 ms avant de repartir")
EndFunc
