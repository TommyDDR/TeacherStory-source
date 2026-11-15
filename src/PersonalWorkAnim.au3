#include-once

; Mise en scene du skill « Travail personnel » ($g_aPersonalWorkSkillIds, US #914).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Sacrifice » (#908) et « Au tableau ! » (#912) -- dont elle est l'exact
; contrepied : la plus depouillee de l'epic apres la plus fournie.
;
; Steps IDENTIQUES a ceux de « Debout là-dedans ! » (WakeUpAnim.au3) et de
; « Contre attaque » (CounterAttackAnim.au3) : James avance jusqu'au node ATTACK,
; se tourne vers l'eleve vise, et c'est tout -- aucun geste d'attaque n'est joue a
; l'arrivee (la mise en scene generique, elle, jouerait $JAMES_ANIM_BACK_TALK), aucun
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
    Return SkillAnim_IsSkillInList($g_aPersonalWorkSkillIds, $iSkillId)
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Ce skill n'a
; aucun geste a montrer : sa mise en scene est le gabarit nu, decrit dans
; SkillAnimKit.au3.
Func PersonalWork_BuildCutscene($bFlipX)
    Return SkillAnim_BuildPlainCutscene($bFlipX)
EndFunc
