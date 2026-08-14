#include-once

; Mise en scene du skill « Coup de coude » ($g_aElbowNudgeSkillIds, US #922).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Un peu de sérieux ! » (#916) et « Pichenette éducative » (#918), et la
; premiere a mettre en scene une action de CHOUCHOU (celle d'un eleve au
; caractere Brutal, recuperee par « Choisir un chouchou »).
;
; James avance jusqu'au node ATTACK et se tourne vers l'eleve vise : aucun geste
; d'attaque n'est joue a l'arrivee (la mise en scene generique, elle, jouerait
; $JAMES_ANIM_TALK), comme « Debout là-dedans ! » ou « Travail personnel ». Tout
; tombe sur la meme frame, celle ou il se plante : UNE entaille jaune
; (Fx_Slices, $ELBOW_NUDGE_SLICE_COUNT = 1) sur l'eleve, le gros hit et le cri de
; l'eleve. Pas de hop, pas d'yeux etonnes, pas de bouche O : l'US n'en demande
; pas -- le coup de coude est sec, il ne se lit que dans l'entaille.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; Ce module n'a donc ni etat, ni horloge, ni reaction d'eleve : l'entaille est
; posee et vit sa vie. Il n'y a pas d'ElbowNudge_Reset a appeler dans
; SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone -- il ne porte que ses steps et son
; declencheur, pour que le branchement par skill de SkillCast_BuildCutscene reste
; uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aElbowNudgeSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; ElbowNudge_BuildCutscene.

; UNE seule entaille, la ou l'eventail du source en compte six : le meme coup sec
; que « Un peu de sérieux ! », cf. $SERIOUS_SLICE_COUNT. Le nombre passe par le
; $iParam de Gfx_PlayAtStudent.
Global Const $ELBOW_NUDGE_SLICE_COUNT = 1
; Le jaune de l'entaille. Un emetteur ne prend pas un ARGB libre mais un INDEX de
; palette : $FX_COL_RAINDOTS est l'entree 0xFFFF00, le jaune pur demande -- meme
; choix que l'averse de « Grand menage ». La couleur source de slices
; ($FX_COL_SLICES, orange) ne conviendrait pas.
Global Const $ELBOW_NUDGE_FX_COLOR = $FX_COL_RAINDOTS
; Le coup porte : le gros hit et le cri de l'eleve, joues ensemble avec
; l'entaille. La polyphonie de Sound_PlaySfx (US #846) evite que le second coupe
; le premier.
Global Const $ELBOW_NUDGE_HIT_SFX = "assets/sounds/sfx/107__SFX_bigHit01.wav"
Global Const $ELBOW_NUDGE_STUDENT_SFX = "assets/sounds/sfx/106__SFX_studentHit01.wav"

;--- Cinematique de James ---------------------------------------------------

Func ElbowNudge_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aElbowNudgeSkillIds) - 1
        If Int($g_aElbowNudgeSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique. Le MOVE_NODE de l'aller est
; bloquant, comme tout step de deplacement : l'entaille ne part donc pas pendant
; le trajet, mais bien une fois James plante face a l'eleve.
Func ElbowNudge_BuildCutscene($bFlipX)
    Local $aSteps[8][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ElbowNudge_OnHit", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Le point d'entree du step CALL. Un step CALL passe TOUJOURS quatre arguments :
; cette fonction les porte meme si elle n'en lit aucun.
Func ElbowNudge_OnHit($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ElbowNudge_PlaySlice($g_iSkillCastArg1)
EndFunc

; L'entaille sur l'eleve vise et ses deux sons, ensemble. Cible unique : « Coup
; de coude » est un target_type 'student'. Sans cible valide rien n'est joue --
; l'effet, lui, reste applique.
Func ElbowNudge_PlaySlice($iStudent)
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    ; slices attend la TETE de l'eleve, l'ancre par defaut d'un effet pose sur un
    ; eleve : aucun offset a regler.
    Gfx_PlayAtStudent($TCS_GFX_SLICES, $iStudent, 0, 0, $ELBOW_NUDGE_SLICE_COUNT, $ELBOW_NUDGE_FX_COLOR)
    Sound_PlaySfx($ELBOW_NUDGE_HIT_SFX)
    Sound_PlaySfx($ELBOW_NUDGE_STUDENT_SFX)
EndFunc
