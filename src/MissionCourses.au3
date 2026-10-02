#include-once

; Nombre de cours d'une offre de mission (issue #1073).
;
; Sans aide, la note d'un eleve ne monte qu'a sa defaite, selon son rang
; ($g_aGradeBonusByRow : +2 au 1er rang, +1 au 2e, +0 au 3e). Le nombre de cours
; est celui qu'il faut a un joueur qui place, a chaque cours, les eleves les plus
; en retard aux premiers rangs :
;
;   1. ecart de chaque eleve = note visee - note de depart (0 si deja atteinte) ;
;   2. eleves concernes = les N plus proches de la note visee (ceux que le joueur
;      choisira de faire progresser) ;
;   3. hypothese de salle : $MISSION_COURSES_SEATS_PER_ROW tables par rang et par
;      cours (la generation reelle en donne ~3 au 1er rang, 2 reste prudent) ;
;   4. cours par cours, les concernes tries du plus en retard au moins en retard
;      remplissent les rangs dans l'ordre et gagnent le bonus de leur rang ;
;   5. cours = cours simules + marge, bornes entre 2 et 8.
;
; Les places sont retirees au hasard a chaque cours : tenir ce rythme demande de
; deplacer les eleves (skills d'echange, de table vers l'avant, de place libre).
;
; Les notes sont comptees en dixiemes pour que tout le calcul reste entier (une
; note de depart en sauvegarde est un REAL).
;
; Module sans dependance a l'etat du jeu, pour etre couvert depuis tests\
; (meme forme que MissionXp.au3) : les bonus par rang sont passes en parametre.

Global Const $MISSION_COURSES_MIN = 2
Global Const $MISSION_COURSES_MAX = 8
Global Const $MISSION_COURSES_MARGIN = 0
Global Const $MISSION_COURSES_SEATS_PER_ROW = 2

; $aBaseGrades : notes de depart de tous les eleves de l'offre.
; $iConcerned : eleves concernes par l'objectif (MissionXp_GetConcernedStudentCount).
; $aBonusByRow : points de note gagnes a la defaite, par rang (1er rang d'abord).
Func MissionCourses_Compute(ByRef $aBaseGrades, $iMinGrade, $iConcerned, $aBonusByRow)
    Local $iStudentCount = UBound($aBaseGrades)
    $iConcerned = Int($iConcerned)
    If $iConcerned > $iStudentCount Then
        $iConcerned = $iStudentCount
    EndIf
    If $iConcerned <= 0 Then
        Return $MISSION_COURSES_MIN
    EndIf

    ; Ecarts de toute la classe, du plus petit au plus grand : les concernes
    ; sont les $iConcerned premiers.
    Local $iTarget10 = Int($iMinGrade) * 10
    Local $aGaps[$iStudentCount]
    For $i = 0 To $iStudentCount - 1
        $aGaps[$i] = $iTarget10 - Round(Number($aBaseGrades[$i]) * 10)
        If $aGaps[$i] < 0 Then
            $aGaps[$i] = 0
        EndIf
    Next
    MissionCourses_SortGaps($aGaps, $iStudentCount, True)

    ; Simulation cours par cours. Arretee au maximum : au-dela, le resultat est
    ; borne de toute facon (et une table de bonus nulle ne boucle pas).
    Local $iCourses = 0
    While $iCourses < $MISSION_COURSES_MAX
        MissionCourses_SortGaps($aGaps, $iConcerned, False)
        If $aGaps[0] <= 0 Then
            ExitLoop
        EndIf
        For $i = 0 To $iConcerned - 1
            Local $iRow = Int($i / $MISSION_COURSES_SEATS_PER_ROW)
            If $iRow >= UBound($aBonusByRow) Then
                ExitLoop
            EndIf
            $aGaps[$i] -= Round(Number($aBonusByRow[$iRow]) * 10)
        Next
        $iCourses += 1
    WEnd

    $iCourses += $MISSION_COURSES_MARGIN
    If $iCourses < $MISSION_COURSES_MIN Then Return $MISSION_COURSES_MIN
    If $iCourses > $MISSION_COURSES_MAX Then Return $MISSION_COURSES_MAX
    Return $iCourses
EndFunc

; Tri par insertion des $iCount premiers ecarts (8 eleves au plus).
Func MissionCourses_SortGaps(ByRef $aGaps, $iCount, $bAscending)
    For $i = 1 To $iCount - 1
        Local $iValue = $aGaps[$i]
        Local $j = $i - 1
        While $j >= 0
            If $bAscending Then
                If $aGaps[$j] <= $iValue Then ExitLoop
            Else
                If $aGaps[$j] >= $iValue Then ExitLoop
            EndIf
            $aGaps[$j + 1] = $aGaps[$j]
            $j -= 1
        WEnd
        $aGaps[$j + 1] = $iValue
    Next
EndFunc
