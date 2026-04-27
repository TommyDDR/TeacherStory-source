#include-once

; Cinematique de crise de nerfs : declenchee quand une attaque d'eleve met les
; HP de James a 0. Elle prend la main jusqu'a la fin, puis declenche la
; resolution GAMEOVER de la mission via son callback de fin.

Global Const $CRISIS_FLOAT_TEXT_COLOR = 0xFFFFD27A

Func CrisisCutscene_TriggerForAttacker($iAttacker)
    If MissionEnd_IsActive() Then Return
    If TeacherCutscene_IsActive() Then Return

    Local $aSteps[8][$TCS_COLS]

    ; 0 : face camera, sans flip
    $aSteps[0][0] = $TCS_FACE
    $aSteps[0][1] = 0
    $aSteps[0][2] = 0

    ; 1 : sprite de crise
    $aSteps[1][0] = $TCS_ANIM
    $aSteps[1][1] = $JAMES_ANIM_CRISIS
    $aSteps[1][2] = 0

    ; 2 : exclamation visuelle
    $aSteps[2][0] = $TCS_FLOAT_TEXT
    $aSteps[2][1] = "CRISE !"
    $aSteps[2][2] = $CRISIS_FLOAT_TEXT_COLOR

    ; 3 : pause sur place pour laisser voir la pose
    $aSteps[3][0] = $TCS_WAIT
    $aSteps[3][1] = 600

    ; 4 : marche jusqu'a cote de l'eleve coupable, par la rangee libre
    $aSteps[4][0] = $TCS_MOVE_PATH
    $aSteps[4][1] = "ClassroomNav_PathToStudentSide"
    $aSteps[4][2] = $iAttacker
    $aSteps[4][3] = 0

    ; 5 : reprend la pose de crise une fois arrive
    $aSteps[5][0] = $TCS_ANIM
    $aSteps[5][1] = $JAMES_ANIM_CRISIS
    $aSteps[5][2] = 0

    ; 6 : tient la pose un instant face a l'eleve
    $aSteps[6][0] = $TCS_WAIT
    $aSteps[6][1] = 800

    ; 7 : fin (callback declenche le GAMEOVER)
    $aSteps[7][0] = $TCS_END

    TeacherCutscene_Start($aSteps, "CrisisCutscene_OnEnd")
EndFunc

Func CrisisCutscene_OnEnd()
    If MissionEnd_IsActive() Then Return
    MissionEnd_Trigger($MISSION_END_CAUSE_GAMEOVER)
EndFunc
