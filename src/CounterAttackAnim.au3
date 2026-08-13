#include-once

; Mise en scene du skill « Contre attaque » ($g_aCounterAttackSkillIds, US #870).
; Seizieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854), « Reflechis un peu ! » (#862),
; « Transfert vital » (#864), « Apprentissage avancé » (#866) et
; « Bombe académique » (#868).
;
; Steps IDENTIQUES a ceux de « Debout là-dedans ! » (WakeUpAnim.au3), la plus
; depouillee de l'epic : James avance jusqu'au node ATTACK, se tourne vers
; l'eleve vise, et c'est tout -- aucun geste d'attaque n'est joue a l'arrivee
; (la mise en scene generique, elle, jouerait $JAMES_ANIM_TALK), aucun Fx, aucun
; texte tap, aucun son, aucune attente supplementaire. La riposte ne se lit que
; dans les icones de perte de points de vie de l'eleve.
;
; TOUT eleve est ciblable, et la mise en scene est la meme pour tous : c'est le
; seul EFFET du skill qui ne porte que sur l'eleve ayant frappe James juste avant
; (Skills_HandleCounterAttackAction, SkillsLogic.au3). Sur n'importe quel autre
; eleve, James fait donc l'aller-retour sans que rien ne se passe -- le skill est
; consomme (self-control, cooldown, tour) et aucun message n'est affiche.
;
; Ce module n'a ni etat, ni horloge, ni reaction d'eleve : pas de
; CounterAttack_Reset a appeler dans SkillCast_Reset, ni de condition a ajouter
; dans SkillCast_ArePostAnimationsDone. Il ne porte que ses steps, pour que le
; branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aCounterAttackSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; CounterAttack_BuildCutscene.

;--- Cinematique de James ---------------------------------------------------

Func CounterAttack_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aCounterAttackSkillIds) - 1
        If Int($g_aCounterAttackSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func CounterAttack_BuildCutscene($bFlipX)
    Local $aSteps[6][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc
