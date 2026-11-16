#include-once
#include "SceneTypes.au3"

; Etat « fatigue » de James (issue #1153) : regles pures, sans dependance au jeu
; (tests/test_teacher_tired.au3). L'etat lui-meme vit dans TeacherTired.au3.
;
; Dans l'original (iso/Teacher.hx), James fatigue a les cheveux en bataille
; (calque « _vrac » de ses clips, updateMC) et marche moins vite (goto). Il est
; pilote par Manager.hx :
;   - a l'arrivee a la maison, fatigue (l. 1266) ;
;   - a chaque L_SelfControl, fatigue tant qu'il est sous la moitie du maximum
;     (l. 5903) ;
;   - a l'arret maladie volontaire, fatigue (L_GoToIll, l. 5921) ;
;   - au reveil de l'arret maladie, plus fatigue (l. 1468, l. 1487).
; Ailleurs (classe, salle des profs), l'original recree James : il arrive en
; forme et ne le redevient qu'au prochain changement de self-control.

; Teacher.goto : tmpSpeedMul *= 0.7 quand il est fatigue.
Global Const $TEACHER_TIRED_WALK_SPEED_MULT = 0.7
; Suffixe des feuilles de James fatigue (james[_<chapeau>]_fatigue.png, generees
; par tools\build_james_sheet.au3).
Global Const $TEACHER_TIRED_SHEET_SUFFIX = "_fatigue"

; Fatigue a l'arrivee dans une scene : seulement a la maison.
Func TeacherTiredRules_OnSceneEnter($iSceneType)
    Return (Int($iSceneType) = $SCENE_TYPE_HOME)
EndFunc

; Fatigue apres un changement de self-control : strictement sous la moitie du
; maximum (selfControl < maxSelfControl * 0.5).
Func TeacherTiredRules_FromSelfControl($fSelfControl, $fSelfControlMax)
    Return (Number($fSelfControl) < Number($fSelfControlMax) * 0.5)
EndFunc

; Facteur de vitesse de marche. En crise de nerfs, James court (x2 de la
; cinematique) et la fatigue ne compte plus : « if( crazy ) ... else if( tired ) ».
Func TeacherTiredRules_WalkSpeedMult($bTired, $bCrazy)
    If $bCrazy Or Not $bTired Then Return 1
    Return $TEACHER_TIRED_WALK_SPEED_MULT
EndFunc

; Suffixe de la feuille de James selon son etat ("" en forme).
Func TeacherTiredRules_SheetSuffix($bTired)
    If $bTired Then Return $TEACHER_TIRED_SHEET_SUFFIX
    Return ""
EndFunc
