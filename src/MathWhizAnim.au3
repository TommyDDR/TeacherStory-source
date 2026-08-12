#include-once

; Mise en scene du skill « La bosse des maths » ($g_aMathWhizSkillIds, US #854).
; Douzieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850) et
; « Inculquer » (#852), dont ce module reprend la structure.
;
; James souffle, l'eleve part en fumee :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers l'eleve vise.
;
;   2. Il charge : $JAMES_ANIM_CHARGE en entier (5 frames, figee sur la
;      derniere), et AU MEME INSTANT un Fx_AirWave devant lui plus
;      45__SFX_windShort.wav -- le meme souffle que « Grand nettoyage ». La bande
;      de veste au vent souffle pendant toute la pose sans que ce module ne
;      l'arme : le rendu la joue sur toute $JAMES_ANIM_CHARGE (US #848). La pose
;      est tenue jusqu'a $MATH_WHIZ_CHARGE_HOLD_MS depuis le DEBUT de la charge.
;
;   3. L'impact tombe sur l'eleve : un Fx_SmokeBomb sur sa tete et
;      107__SFX_bigHit01.wav, ensemble.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; Ce module n'a ni etat, ni horloge, ni reaction d'eleve : les deux effets sont
; poses et vivent leur vie. Il n'y a donc pas de MathWhiz_Reset a appeler dans
; SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone -- il ne porte que ses steps et ses deux
; declencheurs, pour que le branchement par skill de SkillCast_BuildCutscene
; reste uniforme.
;
; L'etalement des etats, lui, n'est PAS ici : le KO de l'eleve vise puis les
; « attentif » un par un sont poses par le pipeline de skills
; (Skills_HandleMathWhizAction, file sequencee), $BAND_EFFECT_TO_EFFECT_MS
; d'ecart.
;
; La direction du souffle est FIXE ($FX_DIR_UP_RIGHT, le dir 0) : seul son point
; de depart suit l'orientation de James, pose devant lui.

;--- Constantes -------------------------------------------------------------

; $g_aMathWhizSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; MathWhiz_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $MATH_WHIZ_FRAME_MS = 90

; La charge : $JAMES_ANIM_CHARGE en entier (5 frames), figee sur la derniere.
Global Const $MATH_WHIZ_CHARGE_FRAME_FIRST = 0
Global Const $MATH_WHIZ_CHARGE_FRAME_LAST = 4
; Temps total de la charge, compte depuis son DEBUT : les frames d'animation sont
; deja consommees par le step $TCS_ANIM_RANGE, on n'attend ensuite que le reste
; (cf. MathWhiz_BuildCutscene). C'est ce temps qui dit quand l'impact tombe. Les
; 4 frames d'animation en occupent deja 360 ms, il ne reste donc qu'un souffle de
; battement apres la pose finale -- le souffle ne doit pas etre retombe quand la
; fumee part.
Global Const $MATH_WHIZ_CHARGE_HOLD_MS = 500

; Le souffle, lance en meme temps que la charge : memes valeurs que
; « Grand nettoyage », c'est le meme geste.
Global Const $MATH_WHIZ_WIND_SFX = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $MATH_WHIZ_WIND_DIR = $FX_DIR_UP_RIGHT
; Point de depart du souffle, compte depuis l'ancre de TETE de James (celle que
; prennent tous les effets joues sur un personnage) : devant lui, dans le sens ou
; il regarde. airWave descend lui-meme son lot de $CFG_AIRWAVE_OFFSET_Y, il n'y a
; pas de correction de hauteur a ajouter ici.
Global Const $MATH_WHIZ_WIND_OFFSET_X = 12
Global Const $MATH_WHIZ_WIND_OFFSET_Y = 0

; L'impact sur l'eleve.
Global Const $MATH_WHIZ_HIT_SFX = "assets/sounds/sfx/107__SFX_bigHit01.wav"

;--- Cinematique de James ---------------------------------------------------

Func MathWhiz_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aMathWhizSkillIds) - 1
        If Int($g_aMathWhizSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func MathWhiz_BuildCutscene($bFlipX)
    ; Le step d'animation tient deja les frames de la charge : on ne fait patienter
    ; James que du reste, pour que l'impact parte bien $MATH_WHIZ_CHARGE_HOLD_MS
    ; apres le DEBUT de la charge.
    Local $iChargeAnimMs = ($MATH_WHIZ_CHARGE_FRAME_LAST - $MATH_WHIZ_CHARGE_FRAME_FIRST) * $MATH_WHIZ_FRAME_MS
    Local $iChargeWaitMs = $MATH_WHIZ_CHARGE_HOLD_MS - $iChargeAnimMs
    If $iChargeWaitMs < 0 Then $iChargeWaitMs = 0

    Local $aSteps[11][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "MathWhiz_OnWind", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_CHARGE, $MATH_WHIZ_CHARGE_FRAME_FIRST, _
                    $MATH_WHIZ_CHARGE_FRAME_LAST, $MATH_WHIZ_FRAME_MS, _
                    $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iChargeWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "MathWhiz_OnHit", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; Le souffle, lance avec la premiere frame de la charge.
Func MathWhiz_OnWind($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($MATH_WHIZ_WIND_SFX)
    MathWhiz_PlayWind()
EndFunc

; L'impact : la fumee sur l'eleve vise et son son, ensemble.
Func MathWhiz_OnHit($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($MATH_WHIZ_HIT_SFX)
    MathWhiz_PlaySmoke($g_iSkillCastArg1)
EndFunc

; Le souffle part devant James, a hauteur de son ancre de tete. Son offset X est
; compte dans le sens ou il regarde ; sa DIRECTION, elle, ne bouge pas. Couleur
; laissee a la SOURCE de l'effet, comme partout ailleurs.
Func MathWhiz_PlayWind()
    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return

    Local $iWindX = $MATH_WHIZ_WIND_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iWindX = -$iWindX

    Gfx_PlayAtWorld($TCS_GFX_AIRWAVE, $iHeadX + $iWindX, $iHeadY + $MATH_WHIZ_WIND_OFFSET_Y, $MATH_WHIZ_WIND_DIR)
EndFunc

; La fumee sur l'eleve vise. Cible unique : « La bosse des maths » est un
; target_type 'student'. Sans cible valide rien n'est joue -- l'effet, lui, reste
; applique.
Func MathWhiz_PlaySmoke($iStudent)
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    ; smokeBomb attend la TETE de l'eleve, l'ancre par defaut d'un effet pose sur
    ; un eleve : aucun offset a regler. Couleur laissee a la SOURCE.
    Gfx_PlayAtStudent($TCS_GFX_SMOKE_BOMB, $iStudent)
EndFunc
