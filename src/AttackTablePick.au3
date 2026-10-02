#include-once

; Table visee par « Calomnie » (US #1061).
;
; Regle : le lanceur calomnie UNE AUTRE TABLE que la sienne, tiree au hasard parmi
; celles ou au moins un eleve est disponible, et tous les eleves de cette table
; sont touches. Les tables sont tirees a chances egales, quel que soit leur nombre
; d'eleves.
;
; S'il n'existe aucune autre table, le lanceur se rabat sur la sienne : ses voisins
; de table sont touches, LUI JAMAIS. Seul dans la classe, il ne touche personne.
;
; Module volontairement isole et SANS aucune dependance (pas de global, pas d'etat
; de scene) : c'est la seule facon de couvrir la regle dans la suite de tests,
; StudentAttacksLogic.au3 n'etant pas incluable hors du jeu (ses constantes vivent
; dans main.au3, qui demarre la partie des qu'on l'inclut). La classe est donc
; fournie a plat par l'appelant (StudentAttacks_BuildClassTables).

; $aSeats      : les eleves disponibles, regroupes table par table.
; $aSeatTables : pour chaque entree de $aSeats, l'identifiant (>= 0) de sa table.
; Remplit $aOut avec les eleves touches, dans l'ORDRE de $aSeats -- c'est l'ordre
; dans lequel l'appelant etalera ensuite les etats.
; Renvoie le nombre d'eleves touches.
Func AttackTablePick_Pick(ByRef $aSeats, ByRef $aSeatTables, $iAttacker, ByRef $aOut)
    Local $iCount = UBound($aSeats)

    ; Table du lanceur : aucune (-1) s'il ne figure pas dans la liste.
    Local $iOwnTable = -1
    For $i = 0 To $iCount - 1
        If $aSeats[$i] = $iAttacker Then
            $iOwnTable = $aSeatTables[$i]
            ExitLoop
        EndIf
    Next

    ; Les autres tables, chacune une seule fois : le tirage se fait par table, pas
    ; par eleve, sinon une table pleine sortirait plus souvent qu'une table a moitie
    ; vide.
    Local $aOtherTables[$iCount]
    Local $iOtherCount = 0
    For $i = 0 To $iCount - 1
        If $aSeatTables[$i] = $iOwnTable Then ContinueLoop
        If AttackTablePick_HasTable($aOtherTables, $iOtherCount, $aSeatTables[$i]) Then ContinueLoop
        $aOtherTables[$iOtherCount] = $aSeatTables[$i]
        $iOtherCount += 1
    Next

    ; Une autre table au hasard ; a defaut, celle du lanceur.
    Local $iTargetTable = $iOwnTable
    If $iOtherCount > 0 Then $iTargetTable = $aOtherTables[Random(0, $iOtherCount - 1, 1)]

    Local $aHits[$iCount]
    Local $iHits = 0
    For $i = 0 To $iCount - 1
        If $aSeatTables[$i] <> $iTargetTable Then ContinueLoop
        ; Le lanceur n'est jamais touche par sa propre calomnie.
        If $aSeats[$i] = $iAttacker Then ContinueLoop
        $aHits[$iHits] = $aSeats[$i]
        $iHits += 1
    Next

    ReDim $aHits[$iHits]
    $aOut = $aHits
    Return $iHits
EndFunc

; Vrai si $iTable figure parmi les $iCount premieres entrees de $aTables.
Func AttackTablePick_HasTable(ByRef $aTables, $iCount, $iTable)
    For $i = 0 To $iCount - 1
        If $aTables[$i] = $iTable Then Return True
    Next
    Return False
EndFunc
