#include-once

; Mise en scene du skill « Documentaire » ($g_aDocumentarySkillIds, US #876).
; Dix-septieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854), « Reflechis un peu ! » (#862),
; « Transfert vital » (#864), « Apprentissage avancé » (#866),
; « Bombe académique » (#868) et « Contre attaque » (#870).
;
; James projette des diapositives : il annonce la projection, cherche l'ecran du
; regard, pointe le projecteur, puis la salle s'eteint. Le noir couvre la
; projection elle-meme -- on ne la montre pas : quand la lumiere revient, James
; est deja fige dans sa pose de tableau, et il conclut face a la classe.
;
; Le skill vise 'all_students' : sans eleve cible, le $bFlipX calcule par
; SkillCast_BuildCutscene vaut 0 (meme cas que « Punition generale »). Les
; regards ne viennent donc PAS de lui : chaque pose porte son propre flip_x.
;
; Ce module n'a ni etat, ni horloge, ni reaction d'eleve : pas de
; Documentary_Reset a appeler dans SkillCast_Reset, ni de condition a ajouter
; dans SkillCast_ArePostAnimationsDone. Il ne porte que ses steps, pour que le
; branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aDocumentarySkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Documentary_BuildCutscene.

; Duree des deux bulles, la meme que partout dans l'epic.
Global Const $DOCUMENTARY_SAY_MS = 2000
; Temps de la premiere bulle avant que James ne commence a chercher l'ecran.
Global Const $DOCUMENTARY_SAY_TO_LOOK_MS = 1000
; Duree de chaque pose de regard : trois temps courts qui se lisent comme un
; balayage de la salle, pas comme trois poses distinctes.
Global Const $DOCUMENTARY_BEAT_MS = 150
; Extinction et rallumage de la salle.
Global Const $DOCUMENTARY_FADE_MS = 1000
; Noir tenu entre les deux fondus : c'est la projection, hors champ.
Global Const $DOCUMENTARY_DARK_HOLD_MS = 500
; Couleur du fondu, en RGB (et non en ARGB : $TCS_SCENE_FADE porte son alpha).
Global Const $DOCUMENTARY_FADE_COLOR = 0x000000
; 4e image de $JAMES_ANIM_BACKBOARD (qui en compte 8), en base 0.
Global Const $DOCUMENTARY_BACKBOARD_FRAME = 3
; flip_x des poses : le sprite non retourne regarde vers la droite.
Global Const $DOCUMENTARY_LOOK_RIGHT = 0
Global Const $DOCUMENTARY_LOOK_LEFT = 1

;--- Cinematique de James ---------------------------------------------------

Func Documentary_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aDocumentarySkillIds) - 1
        If Int($g_aDocumentarySkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func Documentary_BuildCutscene($bFlipX)
    Local $aSteps[22][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_Projector1"), $DOCUMENTARY_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_WAIT, $DOCUMENTARY_SAY_TO_LOOK_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_STAND_FACE, 0, 0, 0, $DOCUMENTARY_LOOK_RIGHT, 0, 0], _
            [$TCS_WAIT, $DOCUMENTARY_BEAT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_STAND_FACE, 0, 0, 0, $DOCUMENTARY_LOOK_LEFT, 0, 0], _
            [$TCS_WAIT, $DOCUMENTARY_BEAT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FINGER_FACE, 0, 0, 0, $DOCUMENTARY_LOOK_LEFT, 0, 0], _
            [$TCS_WAIT, $DOCUMENTARY_BEAT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_OUT, $DOCUMENTARY_FADE_MS, $DOCUMENTARY_FADE_COLOR, 0, 0, 0, 0], _
            [$TCS_WAIT, $DOCUMENTARY_DARK_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_BACKBOARD, $DOCUMENTARY_BACKBOARD_FRAME, 0, 0, $DOCUMENTARY_LOOK_LEFT, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_IN, $DOCUMENTARY_FADE_MS, $DOCUMENTARY_FADE_COLOR, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_STAND_FACE, 0, 0, 0, $DOCUMENTARY_LOOK_RIGHT, 0, 0], _
            [$TCS_WAIT, $DOCUMENTARY_BEAT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_STAND_BACK, 0, 0, 0, $DOCUMENTARY_LOOK_RIGHT, 0, 0], _
            [$TCS_SAY, L10n_Get("T_Projector2"), $DOCUMENTARY_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Notes de lecture des steps ci-dessus, qui ne se devinent pas :
;
; - les deux $TCS_SAY sont ASYNCHRONES (col 3 = 1) : le step rend la main tout de
;   suite et la bulle expire seule. C'est ce qui permet a James de bouger PENDANT
;   qu'il parle, et de faire tenir la pose 17 et la bulle 18 sur la meme frame --
;   les deux steps sont instantanes, ils se lisent comme un seul temps.
;
; - le step 13 est joue SOUS LE NOIR, entre les deux fondus : la pose de tableau
;   est posee alors que rien n'est visible, et c'est le fondu retour (14) qui la
;   revele. $TCS_ANIM_FRAME gele la frame ; le $TCS_ANIM du step 15 la degele.
;
; - la pose de tableau garde le sens du dernier regard d'avant le noir (gauche) :
;   c'est le step 15 qui ramene James vers la droite, une fois la salle rallumee.
;
; - l'effet est applique APRES la derniere bulle (step 19) : les icones de perte
;   d'ennui des eleves montent pendant que James conclut.
