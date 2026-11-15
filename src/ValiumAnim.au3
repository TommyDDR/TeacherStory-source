#include-once

; Mise en scene du skill « Valium » ($g_aValiumSkillIds, US #938).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Volonté de fer » (#924), « Méditation » (#928) et « Explications » (#930), la
; cinquieme action de CHOUCHOU mise en scene.
;
; James avance jusqu'au node ATTACK, se tourne vers l'eleve vise, les effets
; tombent SUR PLACE, puis il repart au tableau. Aucun geste d'attaque n'est joue
; a l'arrivee (la mise en scene generique, elle, jouerait $JAMES_ANIM_BACK_TALK, un
; geste de parole qui n'a rien a faire ici), et aucun Fx ni SFX n'est pose : le
; valium ne se lit QUE dans ce que l'application de l'effet produit deja
; d'elle-meme -- l'etat « Inoffensif » pose sur l'eleve, et surtout le visage qui
; bascule d'un coup, yeux vitreux et bouche ouverte ($STATE_VFX_TABLE, ligne
; $STATE_VFX_ROW_HARMLESS).
;
; Les steps sont ceux de « Méditation » a l'identique -- meme target_type
; 'student', donc $bFlipX est reellement calcule (SkillCast_ShouldFlipTowardStudent
; sur la cible) et James se tourne vers l'eleve au lieu de rester face aux tables.
;
; Ce module n'a donc ni etat, ni horloge, ni reaction d'eleve : pas de Valium_Reset
; a appeler dans SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone. Il ne porte que ses steps et son declencheur,
; pour que le branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aValiumSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Valium_BuildCutscene.

; Le temps que James tient sa place apres l'effet, avant de repartir. Il n'est PAS
; decoratif : SkillCast_ArePostAnimationsDone ne surveille que les files
; d'animations des eleves et de l'XP, jamais le visage d'un eleve -- sans cette
; pose, James tournerait les talons dans la frame ou l'eleve s'affaisse, et le
; joueur ne verrait pas ce que son skill a fait.
;
; Ce n'est pas non plus $ATTACK_FX_TO_LOSS_MS : ce delai-la separe un Fx d'attaque
; de la perte de points qu'il provoque. Ici il n'y a aucun Fx, l'effet est
; l'evenement lui-meme -- la pose vient donc APRES lui, pas avant.
;
; Meme valeur que $MEDITATION_HOLD_MS, mais une constante par module : les deux
; mises en scene ne sont pas liees, chacune doit pouvoir bouger de son cote.
Global Const $VALIUM_HOLD_MS = 700

;--- Cinematique de James ---------------------------------------------------

Func Valium_IsSkill($iSkillId)
    Return SkillAnim_IsSkillInList($g_aValiumSkillIds, $iSkillId)
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Ce skill n'a
; aucun geste a montrer : sa mise en scene est le gabarit nu, decrit dans
; SkillAnimKit.au3, tenu $VALIUM_HOLD_MS le temps que l'effet se voie.
Func Valium_BuildCutscene($bFlipX)
    Return SkillAnim_BuildPlainHoldCutscene($bFlipX, $VALIUM_HOLD_MS)
EndFunc
