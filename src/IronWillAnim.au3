#include-once

; Mise en scene du skill « Volonté de fer » ($g_aIronWillSkillIds, US #924).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Pichenette éducative » (#918) et « Coup de coude » (#922), la deuxieme action
; de CHOUCHOU mise en scene -- et le PREMIER skill de l'epic a viser James
; lui-meme (target_type 'self') et non un eleve.
;
; James avance jusqu'au node ATTACK, il est soigne SUR PLACE, puis il repart au
; tableau. Aucun geste d'attaque n'est joue a l'arrivee (la mise en scene
; generique, elle, jouerait $JAMES_ANIM_TALK, un geste de parole qui n'a aucun
; sens pour un skill qui ne s'adresse a personne), et aucun Fx n'est pose : le
; soin ne se lit QUE dans ce que l'application de l'effet produit deja
; d'elle-meme, cote Scene_AdjustProfHp -- le « +1 » flottant au-dessus de sa
; tete, le jet de particules de soin et 69__SFX_heal01.wav.
;
; Le skill ne vise aucun eleve : $bFlipX vaut 0 (SkillCast_ShouldFlipTowardStudent
; sans cible) et James reste face aux tables.
;
; Ce module n'a donc ni etat, ni horloge, ni reaction d'eleve : pas d'IronWill_Reset
; a appeler dans SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone. Il ne porte que ses steps et son declencheur,
; pour que le branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aIronWillSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; IronWill_BuildCutscene.

; Le temps que James tient sa place apres le soin, avant de repartir. Il n'est
; PAS decoratif : SkillCast_ArePostAnimationsDone n'inspecte que les files des
; eleves et de l'XP, jamais $g_aTeacherHpChanges -- sans cette pose, James
; repartirait au tableau pendant que son « +1 » flotte encore.
;
; Ce n'est pas non plus $ATTACK_FX_TO_LOSS_MS : ce delai-la separe un Fx
; d'attaque de la perte de points qu'il provoque. Ici il n'y a ni Fx ni perte,
; le soin est l'evenement lui-meme -- la pose vient donc APRES lui, pas avant.
Global Const $IRON_WILL_HOLD_MS = 700

;--- Cinematique de James ---------------------------------------------------

Func IronWill_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aIronWillSkillIds) - 1
        If Int($g_aIronWillSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique. Le MOVE_NODE de l'aller est
; bloquant, comme tout step de deplacement : le soin ne tombe donc pas pendant le
; trajet, mais bien une fois James plante au node ATTACK.
;
; Le step FACE est garde bien que $bFlipX vaille toujours 0 ici : tous les modules
; de l'epic ont la meme forme, et l'orientation par defaut est ainsi posee
; explicitement.
Func IronWill_BuildCutscene($bFlipX)
    Local $aSteps[7][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $IRON_WILL_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc
