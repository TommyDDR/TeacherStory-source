#include-once

; Mise en scene du skill « Travail personnel » ($g_aPersonalWorkSkillIds, US #914).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Sacrifice » (#908) et « Au tableau ! » (#912) -- dont elle est l'exact
; contrepied : la plus depouillee de l'epic apres la plus fournie.
;
; Steps IDENTIQUES a ceux de « Debout là-dedans ! » (WakeUpAnim.au3) et de
; « Contre attaque » (CounterAttackAnim.au3) : James avance jusqu'au node ATTACK,
; se tourne vers l'eleve vise, et c'est tout -- aucun geste d'attaque n'est joue a
; l'arrivee (la mise en scene generique, elle, jouerait $JAMES_ANIM_TALK), aucun
; Fx, aucune replique, aucun texte tap, aucun son, aucune attente supplementaire.
; Le skill ne se lit que dans l'etat « Travail personnel » pose sur l'eleve et
; dans ses pertes de points, tour apres tour.
;
; Ce module n'a donc ni etat, ni horloge, ni reaction d'eleve : pas de
; PersonalWork_Reset a appeler dans SkillCast_Reset, ni de condition a ajouter
; dans SkillCast_ArePostAnimationsDone. Il ne porte que ses steps, pour que le
; branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aPersonalWorkSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; PersonalWork_BuildCutscene.

;--- Cinematique de James ---------------------------------------------------

Func PersonalWork_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aPersonalWorkSkillIds) - 1
        If Int($g_aPersonalWorkSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique. Le MOVE_NODE de l'aller est
; bloquant, comme tout step de deplacement : rien ne se joue en parallele.
Func PersonalWork_BuildCutscene($bFlipX)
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
