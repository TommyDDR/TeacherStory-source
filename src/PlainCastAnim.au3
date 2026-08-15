#include-once

; Mise en scene SOBRE, partagee par onze skills de CHOUCHOU ($g_aPlainCastSkillIds,
; US #954) : Alzheimer (54), Gourdin (55), Gros cerveau (57), Electrochoc (58),
; Antiseche (60), Synergie (61), Chatouilles (62), Réconfort (64), Transfert (66),
; Même pas drôle (67) et Chut ! (68).
;
; Steps IDENTIQUES a ceux de « Travail personnel » (PersonalWorkAnim.au3), de
; « Debout là-dedans ! » (WakeUpAnim.au3) et de « Contre attaque »
; (CounterAttackAnim.au3) : James avance jusqu'au node ATTACK, se tourne vers sa
; cible, l'effet tombe, et il repart au tableau. Aucun geste d'attaque n'est joue a
; l'arrivee -- la mise en scene generique, elle, jouerait $JAMES_ANIM_TALK, un
; geste de parole qui n'a de sens pour aucun des onze --, aucun Fx, aucune
; replique, aucun son, aucune attente supplementaire. Chaque skill ne se lit que
; dans ce que l'application de son effet produit deja d'elle-meme : l'etat pose sur
; l'eleve, les points d'ennui qui tombent, les icones de perte...
;
; UN SEUL module pour les onze, et non onze fichiers au contenu identique : rien
; ici ne depend du skill. Le jour ou l'un d'eux merite sa propre mise en scene, il
; sort de $g_aPlainCastSkillIds et prend son module, sans toucher aux autres -- le
; branchement par skill de SkillCast_BuildCutscene reste uniforme dans les deux cas.
;
; Les trois natures de cible de la liste sont couvertes sans code particulier :
; $bFlipX est calcule par l'appelant (SkillCast_ShouldFlipTowardStudent), qui rend
; 0 quand il n'y a pas d'eleve vise. James se tourne donc vers sa cible pour les
; skills a cible unique et pour les cibles 'table' (l'eleve clique), et reste face
; aux tables pour « Alzheimer » (target_type 'none') et « Réconfort » ('self').
;
; « Réconfort » ne fait pas exception non plus : son effet est deja joue en fin de
; tour, et non au lancement -- il pose l'etat 40 sur James, dont le tick
; 'turn_start' rend 1 point de self-control pendant 3 tours, et dont les tours
; restants sont deja persistes (teacher_active_states.remaining_turns). Il n'y a
; donc rien a montrer a l'arrivee de James, et cette US ne touche pas a sa logique.
;
; Ce module n'a ni etat, ni horloge, ni reaction d'eleve : pas de PlainCast_Reset a
; appeler dans SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone, ni de PlainCast_Update dans Game_Update. Il ne
; porte que ses steps.

;--- Constantes -------------------------------------------------------------

; $g_aPlainCastSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; PlainCast_BuildCutscene.

;--- Cinematique de James ---------------------------------------------------

Func PlainCast_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aPlainCastSkillIds) - 1
        If Int($g_aPlainCastSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique. Le MOVE_NODE de l'aller est
; bloquant, comme tout step de deplacement : l'effet ne tombe donc pas pendant le
; trajet, mais bien une fois James plante au node ATTACK.
Func PlainCast_BuildCutscene($bFlipX)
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
