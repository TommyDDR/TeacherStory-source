#include-once

; Mise en scene du skill « Bombe académique » ($g_aAcademicBombSkillIds, US #868).
; Quinzieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854), « Reflechis un peu ! » (#862),
; « Transfert vital » (#864) et « Apprentissage avancé » (#866).
;
; C'est, avec « Debout là-dedans ! » (WakeUpAnim.au3) et « Contre attaque »
; (#870, CounterAttackAnim.au3), la plus depouillee de l'epic : James avance jusqu'au node ATTACK, se tourne vers l'eleve vise, et
; c'est tout -- aucun geste d'attaque n'est joue a l'arrivee (la mise en scene
; generique, elle, jouerait $JAMES_ANIM_TALK), aucun Fx, aucun son. Le skill
; n'inflige rien sur le coup : il pose l'etat « Bombe 3 ».
;
; TOUT ce qui se voit de la bombe vient ensuite de ses ETATS, et de rien d'autre :
; l'eleve perd 1 point de vie par tour et descend d'un cran a chaque fois
; (« Bombe 2 », puis « Bombe 1 », puis plus rien), le nom du nouvel etat sortant
; en texte tap a chaque pose. L'explosion sur les 8 cases autour, quand la bombe
; abat l'eleve, n'a pas de Fx non plus : les voisins ne montrent que leur perte de
; points de vie. Le chapelet et le voisinage vivent dans State_ScriptBombe
; (StateScripted.au3).
;
; SEULE difference avec « Debout là-dedans ! » : l'attente qui suit l'application.
; James tient sa place le temps que « Bombe 3 » se lise, pour que le passage a
; « Bombe 2 » -- qui tombe au changement de tour, juste apres son retour au
; tableau -- n'arrive pas dans la foulee du premier.
;
; Ce module n'a donc ni etat, ni horloge, ni reaction d'eleve : pas de
; AcademicBomb_Reset a appeler dans SkillCast_Reset, ni de condition a ajouter
; dans SkillCast_ArePostAnimationsDone. Il ne porte que ses steps, pour que le
; branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aAcademicBombSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; AcademicBomb_BuildCutscene.

; Temps pendant lequel James reste en place apres avoir amorce la bombe, le temps
; que le texte tap « Bombe 3 » se lise.
Global Const $ACADEMIC_BOMB_ARMED_HOLD_MS = 1000

;--- Cinematique de James ---------------------------------------------------

Func AcademicBomb_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aAcademicBombSkillIds) - 1
        If Int($g_aAcademicBombSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func AcademicBomb_BuildCutscene($bFlipX)
    Local $aSteps[7][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ACADEMIC_BOMB_ARMED_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc
