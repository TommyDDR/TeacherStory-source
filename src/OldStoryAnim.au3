#include-once

; Mise en scene du skill « Anecdote captivante » ($g_aOldStorySkillIds, US #968),
; dans l'epic « animations des attaques de James ».
;
; James lance une histoire qui n'en finit pas : il annonce son anecdote au node
; ATTACK, la salle s'eteint -- et quand la lumiere revient il est A L'AUTRE BOUT
; de la classe, au videoprojecteur, en train de la conclure. Le noir ne couvre pas
; une action qu'on ne montre pas (comme la projection de « Documentaire ») mais du
; TEMPS : c'est l'ellipse qui raconte la longueur de l'anecdote, et le saut de
; position qui la rend lisible.
;
; Le skill vise une TABLE : $bFlipX est calcule par SkillCast_BuildCutscene sur
; l'eleve clique, James se tourne donc vers sa cible a l'aller. Au retour du noir
; en revanche l'orientation est FIXE : arrive a l'extreme droite de la salle, il
; regarde vers la gauche, face au joueur.
;
; La teleportation passe par $TCS_TELEPORT et non par $TCS_MOVE_NODE : le premier
; replace James d'un coup, le second le ferait MARCHER jusqu'au videoprojecteur --
; sous le noir, donc invisible, mais en prenant tout le temps du trajet. Les
; coordonnees du node sont resolues ici, a la construction des steps : le graphe
; ScenePath est deja initialise a ce moment (meme lecture que Livreur.au3).
;
; Le retour au tableau, lui, reste un vrai deplacement : le lien
; VIDEOPROJ -> BACKBOARD existe dans le graphe, James refait le chemin a pied.
;
; Ce module n'a ni etat, ni horloge, ni reaction d'eleve : pas de OldStory_Reset a
; appeler dans SkillCast_Reset, ni de condition a ajouter dans
; SkillCast_ArePostAnimationsDone. Il ne porte que ses steps, pour que le
; branchement par skill de SkillCast_BuildCutscene reste uniforme.

;--- Constantes -------------------------------------------------------------

; $g_aOldStorySkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; OldStory_BuildCutscene.

; Duree des deux bulles, la meme que partout dans l'epic.
Global Const $OLD_STORY_SAY_MS = 2000
; Temps tenu APRES la premiere bulle, avant que la salle ne s'eteigne : la
; premiere replique est synchrone, ce battement s'ajoute donc a ses 2000 ms.
Global Const $OLD_STORY_SAY_TO_FADE_MS = 1000
; Extinction et rallumage de la salle.
Global Const $OLD_STORY_FADE_MS = 500
; Couleur du fondu, en RGB (et non en ARGB : $TCS_SCENE_FADE porte son alpha).
Global Const $OLD_STORY_FADE_COLOR = 0x000000
; Duree d'une frame de $JAMES_ANIM_TALK, alignee sur $g_aSkillCastAnims.
Global Const $OLD_STORY_FRAME_MS = 90
; Pose tenue au videoprojecteur : 5e image de $JAMES_ANIM_BACKBOARD (qui en
; compte 8), en base 0. Figee, pas jouee -- l'anecdote se conclut sur une pose.
Global Const $OLD_STORY_BACKBOARD_FRAME = 4
; flip_x au videoprojecteur : le sprite non retourne regarde vers la droite, et
; James est a l'extreme droite de la salle -- il se retourne donc vers la gauche.
Global Const $OLD_STORY_LOOK_LEFT = 1

;--- Cinematique de James ---------------------------------------------------

Func OldStory_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aOldStorySkillIds) - 1
        If Int($g_aOldStorySkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func OldStory_BuildCutscene($bFlipX)
    Local $iVideoProjX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_VIDEOPROJ)
    Local $iVideoProjY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_VIDEOPROJ)

    Local $aSteps[15][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_TALK, 0, $OLD_STORY_FRAME_MS, 0, $bFlipX, 0, 0], _
            [$TCS_SAY, L10n_Get("T_OldStory1"), $OLD_STORY_SAY_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $OLD_STORY_SAY_TO_FADE_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_OUT, $OLD_STORY_FADE_MS, $OLD_STORY_FADE_COLOR, 0, 0, 0, 0], _
            [$TCS_TELEPORT, $iVideoProjX, $iVideoProjY, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $OLD_STORY_LOOK_LEFT, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_BACKBOARD, $OLD_STORY_BACKBOARD_FRAME, 0, 0, $OLD_STORY_LOOK_LEFT, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_IN, $OLD_STORY_FADE_MS, $OLD_STORY_FADE_COLOR, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_OldStory2"), $OLD_STORY_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Notes de lecture des steps ci-dessus, qui ne se devinent pas :
;
; - la premiere bulle est SYNCHRONE (col 3 = 0) : le step ne rend la main qu'une
;   fois la bulle expiree, et l'attente qui suit s'ajoute a sa duree. La seconde
;   est ASYNCHRONE (col 3 = 1) : elle laisse les steps suivants tomber pendant
;   qu'elle est encore a l'ecran, ce qui fait monter les icones de perte de vie
;   des eleves PENDANT que James conclut.
;
; - le $TCS_ANIM du step 3 est instantane et laisse $JAMES_ANIM_TALK TOURNER : il
;   parle donc encore pendant l'attente et l'extinction. C'est voulu, l'anecdote
;   continue hors bulle -- c'est meme tout le propos de l'ellipse.
;
; - les steps 7 a 9 sont joues SOUS LE NOIR, entre les deux fondus : James change
;   de bout de salle, se retourne et prend sa pose alors que rien n'est visible,
;   et c'est le fondu retour (10) qui le revele a sa nouvelle place.
;
; - au videoprojecteur il ne joue AUCUNE animation : $TCS_ANIM_FRAME gele une
;   image de $JAMES_ANIM_BACKBOARD, et il conclut son anecdote sur cette pose
;   figee. Le $TCS_MOVE_NODE du retour (step 14) degele le frame et lui rend sa
;   marche.
;
; - le retour au tableau (step 14) part du videoprojecteur et non du node ATTACK :
;   le graphe ScenePath porte le lien VIDEOPROJ -> BACKBOARD, le trajet se
;   construit tout seul.
