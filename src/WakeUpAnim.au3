#include-once

; Mise en scene du skill « Debout là-dedans ! » ($g_aWakeUpSkillIds, US #842).
; Neuvieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806) et « Coup de pouce » (#840).
;
; C'est la plus courte de l'epic : James avance jusqu'au node ATTACK, se tourne
; vers la rangee visee, et c'est tout -- aucun geste d'attaque n'est joue a
; l'arrivee (la mise en scene generique, elle, jouerait $JAMES_ANIM_BACK_TALK). Le
; skill n'inflige rien : la rangee devient « attentive » des l'application de
; l'effet, sans Fx a attendre.
;
; « Bombe académique » (US #868, AcademicBombAnim.au3) reprend ces steps a une
; attente pres, pour laisser lire l'etat « Bombe 3 » avant le retour au tableau.
; « Contre attaque » (US #870, CounterAttackAnim.au3) les reprend a l'identique.
;
; Ce module n'a donc ni etat, ni horloge, ni reaction d'eleve : pas de
; WakeUp_Reset a appeler dans SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone. Il ne porte que ses steps, pour que le
; branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aWakeUpSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; WakeUp_BuildCutscene.

;--- Cinematique de James ---------------------------------------------------

Func WakeUp_IsSkill($iSkillId)
    Return SkillAnim_IsSkillInList($g_aWakeUpSkillIds, $iSkillId)
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Ce skill n'a
; aucun geste a montrer : sa mise en scene est le gabarit nu, decrit dans
; SkillAnimKit.au3.
Func WakeUp_BuildCutscene($bFlipX)
    Return SkillAnim_BuildPlainCutscene($bFlipX)
EndFunc
