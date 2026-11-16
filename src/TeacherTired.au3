#include-once

; Etat « fatigue » de James (issue #1153). Regles et sources de l'original :
; cf. TeacherTiredRules.au3.
;
; Effets : Hats_SyncBodySheet installe la feuille fatiguee (cheveux en bataille)
; du chapeau porte, Teacher_MoveTowardTarget ralentit sa marche. Rien n'est
; sauvegarde : comme l'original, l'etat se deduit de la scene a l'arrivee
; (Scene_SetActiveScene, chargement d'une partie), puis suit le self-control.
;
; TeacherTired_Set est le seul ecrivain de $g_bTeacherTired
; (tests/test_teacher_tired.au3).

Global $g_bTeacherTired = False

Func TeacherTired_IsTired()
    Return $g_bTeacherTired
EndFunc

Func TeacherTired_Set($bTired)
    $g_bTeacherTired = ($bTired ? True : False)
EndFunc

; Arrivee dans une scene (ou partie chargee dans cette scene).
Func TeacherTired_OnSceneEnter($iSceneType)
    TeacherTired_Set(TeacherTiredRules_OnSceneEnter($iSceneType))
EndFunc

; Self-control modifie (L_SelfControl de l'original).
Func TeacherTired_OnSelfControlChanged()
    TeacherTired_Set(TeacherTiredRules_FromSelfControl($g_tScene[$SCENE_PROF_HP], $g_tScene[$SCENE_PROF_HP_MAX]))
EndFunc

; Pas de cinematique ou de partition (TCS_CALL / $SKS_CALL) : t.setTired(b).
Func TeacherTired_CbSet($iOn = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TeacherTired_Set(Int($iOn) <> 0)
EndFunc

; Facteur de vitesse de marche de James.
Func TeacherTired_GetWalkSpeedMult()
    Return TeacherTiredRules_WalkSpeedMult($g_bTeacherTired, $g_bSceneScoreCrazy)
EndFunc
