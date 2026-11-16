#include-once

; Mise en scene du skill « Volonté de fer » ($g_aIronWillSkillIds, US #924).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Pichenette éducative » (#918) et « Coup de coude » (#922), la deuxieme action
; de CHOUCHOU mise en scene -- et le PREMIER skill de l'epic a viser James
; lui-meme (target_type 'self') et non un eleve.
;
; James avance jusqu'au node ATTACK, il est soigne SUR PLACE, puis il repart au
; tableau. Aucun geste d'attaque n'est joue a l'arrivee (la mise en scene
; generique, elle, jouerait $JAMES_ANIM_BACK_TALK, un geste de parole qui n'a aucun
; sens pour un skill qui ne s'adresse a personne), et aucun Fx n'est pose : le
; soin ne se lit QUE dans ce que l'application de l'effet produit deja
; d'elle-meme, cote Scene_AdjustProfHp -- le retour de jeu du soin (issue #1137 :
; eclat, heal01 puis heal02, « +1 » au-dessus de sa tete).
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
    Return SkillAnim_IsSkillInList($g_aIronWillSkillIds, $iSkillId)
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Ce skill n'a
; aucun geste a montrer : sa mise en scene est le gabarit nu, decrit dans
; SkillAnimKit.au3, tenu $IRON_WILL_HOLD_MS le temps que l'effet se voie.
Func IronWill_BuildCutscene($bFlipX)
    Return SkillAnim_BuildPlainHoldCutscene($bFlipX, $IRON_WILL_HOLD_MS)
EndFunc
