#include-once

; Mise en scene du skill « Transfert vital » ($g_aVitalTransferSkillIds, US #864).
; Quatorzieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854) et « Reflechis un peu ! » (#862), dont ce module
; reprend la structure.
;
; James branche l'eleve sur lui :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers l'eleve vise.
;
;   2. Il pointe le doigt : $JAMES_ANIM_FINGER en ENTIER, une fois.
;
;   3. Les deux volees partent AU MEME INSTANT, dans les deux sens : un
;      Fx_ProjLines de la main de James vers la tete de l'eleve (cyan) et un
;      autre de l'eleve vers la main de James (rouge). Les traits se croisent en
;      route -- c'est l'echange lui-meme qui se lit, pas un aller puis un retour.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; Ce module n'a ni etat, ni horloge, ni reaction d'eleve : les deux volees sont
; posees et vivent leur vie. Il n'y a donc pas de VitalTransfer_Reset a appeler
; dans SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone -- il ne porte que ses steps et son
; declencheur, pour que le branchement par skill de SkillCast_BuildCutscene reste
; uniforme.
;
; L'id unique du skill vise un eleve UNIQUE (target_type 'student') : les deux
; volees ne relient donc que James et l'eleve clique, meme si l'effet, lui,
; compte les voisins de sa table.

;--- Constantes -------------------------------------------------------------

; $g_aVitalTransferSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; VitalTransfer_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $VITAL_TRANSFER_FRAME_MS = 90

; Bout de la main de James, compte depuis son ancre de TETE (celle que prennent
; tous les effets joues sur un personnage) : dans le sens ou il regarde. Memes
; offsets que les points de « Reflechis un peu ! » et les craies de « Rappel a
; l'ordre » -- c'est la meme main. Il sert aux DEUX volees : depart de l'une,
; arrivee de l'autre.
Global Const $VITAL_TRANSFER_HAND_OFFSET_X = 6
Global Const $VITAL_TRANSFER_HAND_OFFSET_Y = 0

; Les deux teintes, cablees dans la palette (cf. $FX_COL_VITAL_* dans Utils.au3) :
; l'emetteur ne prend pas d'ARGB libre mais un index de couleur de base. La
; variante de la famille projectile ($PAL_VAR_PROJ) fait du halo la couleur NUE,
; ce sont donc bien ces valeurs-la qui ressortent en glow. Le meme parametre sert
; aussi a l'anneau d'impact que chaque trait seme en mourant ($PRJ_END_HIT), qui
; partage ainsi le halo de sa volee au lieu de retomber sur l'orange de Fx_Hit.
Global Const $VITAL_TRANSFER_GIVE_COLOR = $FX_COL_VITAL_GIVE   ; prof -> eleve
Global Const $VITAL_TRANSFER_TAKE_COLOR = $FX_COL_VITAL_TAKE   ; eleve -> prof

; Temps laisse aux traits pour couvrir la distance avant que l'effet ne tombe.
; L'emetteur etale ses departs (delai tire jusqu'a
; $CFG_PROJLINES_COUNT * $CFG_PROJLINES_DELAY_RATIO frames de simulation, soit un
; demi-seconde a $CFG_SIM_FPS) : le vol lui-meme est bref, c'est cet etalement
; qui donne sa duree a la sequence.
Global Const $VITAL_TRANSFER_FLIGHT_MS = 700

;--- Cinematique de James ---------------------------------------------------

Func VitalTransfer_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aVitalTransferSkillIds) - 1
        If Int($g_aVitalTransferSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func VitalTransfer_BuildCutscene($bFlipX)
    Local $aSteps[10][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_ONCE, $JAMES_ANIM_FINGER, 0, $VITAL_TRANSFER_FRAME_MS, 0, $bFlipX, 0, 0], _
            [$TCS_CALL, "VitalTransfer_OnLines", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $VITAL_TRANSFER_FLIGHT_MS, 0, 0, 0, 0, 0, 0], _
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

; Les deux volees, dans le meme appel : elles partent donc a la meme frame.
Func VitalTransfer_OnLines($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    VitalTransfer_PlayLines($g_iSkillCastArg1)
EndFunc

;--- Effets -----------------------------------------------------------------

; Les deux volees croisees. Cible unique : « Transfert vital » est un target_type
; 'student'. Sans cible valide rien n'est joue -- l'effet, lui, reste applique.
;
; Couleurs passees EXPLICITEMENT : c'est tout l'objet de la mise en scene, les
; deux sens ne se distinguent que par elles. Le meme parametre porte aussi les
; anneaux d'impact de chaque bout (cf. le pave des constantes).
Func VitalTransfer_PlayLines($iStudent)
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iStudentX = 0
    Local $iStudentY = 0
    If Not Gfx_GetStudentAnchorPoint($iStudent, $iStudentX, $iStudentY) Then Return

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return

    ; La main de James, en coordonnees de COUCHE comme l'ancre de l'eleve :
    ; l'offset X est compte dans le sens ou il regarde.
    Local $iHandOffsetX = $VITAL_TRANSFER_HAND_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iHandOffsetX = -$iHandOffsetX
    Local $iHandX = Gfx_WorldToLayerX($iHeadX + $iHandOffsetX)
    Local $iHandY = Gfx_WorldToLayerY($iHeadY + $VITAL_TRANSFER_HAND_OFFSET_Y)

    Gfx_PlayFromTo($TCS_GFX_PROJ_LINES, $iHandX, $iHandY, $iStudentX, $iStudentY, _
            $VITAL_TRANSFER_GIVE_COLOR)
    Gfx_PlayFromTo($TCS_GFX_PROJ_LINES, $iStudentX, $iStudentY, $iHandX, $iHandY, _
            $VITAL_TRANSFER_TAKE_COLOR)
EndFunc
