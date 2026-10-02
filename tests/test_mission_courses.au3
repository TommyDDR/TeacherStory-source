#include-once
#include "..\src\MissionCourses.au3"
#include "_assert.au3"

; Tests du nombre de cours d'une offre de mission (issue #1073).
;
; Contrat teste (bonus par rang 2/1/0, 2 tables par rang, marge 0) :
;   1. LE 1ER RANG : un eleve seul concerne gagne 2 points par cours.
;   2. LA CAPACITE DE LA SALLE : au-dela de 2 concernes, les suivants passent au
;      2e rang (+1) puis au 3e (+0) ; plusieurs eleves en retard prennent plus
;      de cours que le plus grand ecart seul.
;   3. LES CONCERNES : les N eleves les plus proches de la note visee, pas les
;      plus en retard de la classe.
;   4. LES BORNES : 2 cours minimum (objectif deja atteint compris), 8 maximum
;      (une table de bonus nulle ne boucle pas).
;   5. LES NOTES DECIMALES : ecart compte en dixiemes.
;
; Le module est sans dependance a l'etat du jeu, ce qui permet de l'inclure seul
; ici -- MissionModel.au3, lui, n'est pas incluable hors du jeu.

Func Test_MissionCourses()
    _Test_Section("MissionCourses")

    Local $aBonus[3] = [2, 1, 0]

    ; --- 1er rang : un seul concerne, toujours devant --------------------------
    Local $aOne[3] = [3, 15, 15]
    _eq(MissionCourses_Compute($aOne, 10, 3, $aBonus), 4, "aucun redoublant, un eleve a 3 : 7 points a +2 = 4 cours")
    Local $aCloser[5] = [2, 2, 2, 11, 11]
    _eq(MissionCourses_Compute($aCloser, 16, 2, $aBonus), 3, "2 mentions TB : les deux eleves a 11 (5 points chacun), pas ceux a 2")

    ; --- Capacite de la salle : 2 tables par rang --------------------------------
    Local $aFour[4] = [7, 7, 7, 7]
    _eq(MissionCourses_Compute($aFour, 10, 4, $aBonus), 2, "4 eleves a 7 : 2 au 1er rang, 2 au 2e, on alterne")
    Local $aSix[6] = [6, 6, 6, 6, 6, 6]
    _eq(MissionCourses_Compute($aSix, 10, 6, $aBonus), 4, "6 eleves a 6 : 24 points, 6 par cours = 4 cours")
    Local $aSpread[6] = [4, 5, 6, 7, 8, 9]
    _eq(MissionCourses_Compute($aSpread, 10, 6, $aBonus), 4, "ecarts 6 a 1 : la salle limite, pas le plus grand ecart (3 cours)")
    Local $aMixed[6] = [8, 8, 8, 5, 3, 2]
    _eq(MissionCourses_Compute($aMixed, 12, 3, $aBonus), 3, "3 mentions AB : les trois eleves a 8, le 3e passe au 2e rang")

    ; --- Bornes ----------------------------------------------------------------
    Local $aReached[5] = [12, 12, 12, 12, 12]
    _eq(MissionCourses_Compute($aReached, 10, 5, $aBonus), $MISSION_COURSES_MIN, "objectif deja atteint : minimum 2")
    Local $aAlmost[5] = [9, 9, 9, 9, 9]
    _eq(MissionCourses_Compute($aAlmost, 10, 5, $aBonus), $MISSION_COURSES_MIN, "1 cours calcule : minimum 2")
    Local $aWorst[8] = [2, 2, 2, 2, 2, 2, 2, 2]
    _eq(MissionCourses_Compute($aWorst, 16, 8, $aBonus), $MISSION_COURSES_MAX, "8 eleves a 2 pour 16 : maximum 8")
    Local $aNoBonus[3] = [0, 0, 0]
    Local $aLow[1] = [5]
    _eq(MissionCourses_Compute($aLow, 10, 1, $aNoBonus), $MISSION_COURSES_MAX, "aucun bonus de rang : maximum, sans boucle infinie")
    _eq(MissionCourses_Compute($aLow, 10, 0, $aBonus), $MISSION_COURSES_MIN, "aucun concerne : minimum")
    _eq(MissionCourses_Compute($aLow, 10, 4, $aBonus), 3, "concernes > effectif : ramenes a l'effectif")
    Local $aEmpty[0]
    _eq(MissionCourses_Compute($aEmpty, 10, 5, $aBonus), $MISSION_COURSES_MIN, "classe vide : minimum")

    ; --- Notes decimales ---------------------------------------------------------
    Local $aHalf[1] = [3.5]
    _eq(MissionCourses_Compute($aHalf, 10, 1, $aBonus), 4, "3,5 pour 10 : 6,5 points, 3 cours ne suffisent pas")

    ; --- Les notes de depart ne sont pas modifiees -------------------------------
    _eq($aMixed[0] & "," & $aMixed[3] & "," & $aMixed[5], "8,5,2", "notes de depart intactes apres le calcul")

    ; --- Tri des ecarts ----------------------------------------------------------
    Local $aGaps[5] = [30, 10, 50, 20, 40]
    MissionCourses_SortGaps($aGaps, 5, True)
    _eq($aGaps[0] & "," & $aGaps[1] & "," & $aGaps[2] & "," & $aGaps[3] & "," & $aGaps[4], "10,20,30,40,50", "tri croissant")
    MissionCourses_SortGaps($aGaps, 3, False)
    _eq($aGaps[0] & "," & $aGaps[1] & "," & $aGaps[2] & "," & $aGaps[3] & "," & $aGaps[4], "30,20,10,40,50", "tri decroissant des 3 premiers seulement")
EndFunc
