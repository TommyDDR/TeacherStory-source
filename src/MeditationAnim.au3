#include-once

; Mise en scene du skill « Méditation » ($g_aMeditationSkillIds, US #928).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Coup de coude » (#922) et « Volonté de fer » (#924), la troisieme action de
; CHOUCHOU mise en scene.
;
; James avance jusqu'au node ATTACK, se tourne vers l'eleve vise, les effets
; tombent SUR PLACE, puis il repart au tableau. Aucun geste d'attaque n'est joue
; a l'arrivee (la mise en scene generique, elle, jouerait $JAMES_ANIM_TALK, un
; geste de parole qui n'a rien a faire dans une meditation), et aucun Fx ni SFX
; n'est pose : la meditation ne se lit QUE dans ce que l'application des effets
; produit deja d'elle-meme -- l'icone d'ennui posee sur l'eleve d'un cote, et de
; l'autre, cote Scene_AdjustProfHp, le « +2 » flottant au-dessus de la tete de
; James, le jet de particules de soin et 69__SFX_heal01.wav.
;
; C'est la difference avec « Volonté de fer », dont ce module reprend sinon les
; steps a l'identique : « Méditation » est un target_type 'student', donc $bFlipX
; est reellement calcule (SkillCast_ShouldFlipTowardStudent sur la cible) et
; James se tourne vers l'eleve au lieu de rester face aux tables.
;
; Ce module n'a donc ni etat, ni horloge, ni reaction d'eleve : pas de
; Meditation_Reset a appeler dans SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone. Il ne porte que ses steps et son declencheur,
; pour que le branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aMeditationSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Meditation_BuildCutscene.

; Le temps que James tient sa place apres les effets, avant de repartir. Il n'est
; PAS decoratif : SkillCast_ArePostAnimationsDone n'inspecte que les files des
; eleves et de l'XP, jamais $g_aTeacherHpChanges -- sans cette pose, James
; repartirait au tableau pendant que son « +2 » flotte encore.
;
; Ce n'est pas non plus $ATTACK_FX_TO_LOSS_MS : ce delai-la separe un Fx
; d'attaque de la perte de points qu'il provoque. Ici il n'y a aucun Fx, les
; effets sont l'evenement lui-meme -- la pose vient donc APRES eux, pas avant.
;
; Meme valeur que $IRON_WILL_HOLD_MS, mais une constante par module : les deux
; mises en scene ne sont pas liees, chacune doit pouvoir bouger de son cote.
Global Const $MEDITATION_HOLD_MS = 700

;--- Cinematique de James ---------------------------------------------------

Func Meditation_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aMeditationSkillIds) - 1
        If Int($g_aMeditationSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application des effets, attente des animations, retour au tableau)
; sont les memes que la cinematique generique. Le MOVE_NODE de l'aller est
; bloquant, comme tout step de deplacement : les effets ne tombent donc pas
; pendant le trajet, mais bien une fois James plante au node ATTACK.
Func Meditation_BuildCutscene($bFlipX)
    Local $aSteps[7][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $MEDITATION_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc
