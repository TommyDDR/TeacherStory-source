#include-once

; Mise en scene du skill « Question vicieuse » ($g_aTrickQuestionSkillIds,
; US #893). Vingt-deuxieme US de l'epic « animations des attaques de James »,
; apres « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse »
; (#798), « Hurler le cours » (#800), « Rappel a l'ordre » (#802),
; « Interroger » (#804), « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854), « Reflechis un peu ! » (#862),
; « Transfert vital » (#864), « Apprentissage avancé » (#866),
; « Bombe académique » (#868), « Contre attaque » (#870), « Documentaire » (#876),
; « Exercice » (#878), « Explication apaisante » (#883), « Grand menage » (#885)
; et « Hypnotisme » (#891), dont ce module reprend la structure : une cinematique
; branchee sur le pipeline SkillCast d'un cote, une machine a etats avancee par
; frame de l'autre.
;
; James pose une colle, l'eleve seche puis trouve :
;
;   1. Il marche jusqu'au node ATTACK, se tourne vers l'eleve et le pointe du
;      doigt : $JAMES_ANIM_FINGER, ses deux premieres frames, figee sur la
;      seconde.
;
;   2. Il l'interpelle : [T_Exclamation] (le ::word:: est le PRENOM de l'eleve
;      vise), en SYNCHRONE -- la question ne part qu'une fois le nom lu.
;
;   3. La question, tout sur la MEME frame : $JAMES_ANIM_TALK en boucle
;      (asynchrone), une rafale de $TRICK_QUESTION_TALK_COUNT [T_Speach] au-dessus
;      de sa tete, le son de debuff, la tete surprise de l'eleve (bouche
;      $STUDENT_MOUTH_OH, yeux $STUDENT_EYES_ETONNE) et [HardQuestion] dans une
;      bulle SOMBRE, la seule de la sequence a imposer son fond.
;
;   4. L'eleve encaisse : Fx_Surprise, un hop STRICTEMENT vertical, bouche
;      $STUDENT_MOUTH_OOH, et il ne trouve rien a repondre -- [S_Silence], en
;      SYNCHRONE.
;
;   5. Il cherche : il tremble de gauche a droite $TRICK_QUESTION_SHAKE_CYCLES
;      fois, sur place.
;
;   6. Il trouve : [S_Illumination], le son d'explosion longue, une gerbe de
;      points jaunes (Fx_DotsExplosion) et une fumee cramoisie (Fx_SmokeBomb),
;      bouche $STUDENT_MOUTH_SOURIRE.
;
; Comme toute attaque mise en scene, la perte de points ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies -- la tete de l'eleve comprise, tenue
; $TRICK_QUESTION_HOLD_MS apres l'illumination.
;
; L'id unique du skill vise un eleve UNIQUE (target_type 'student') : la reaction
; n'en tient donc qu'un, celui que le joueur a clique.
;
; Rendu du hop et du tremblement : un eleve assis est cuit dans le composite de sa
; table. Les deux sortent donc sa table du cache le temps de la reaction (meme
; echappatoire que les US precedentes, cf. Render_DrawTableGroup) et ne sont
; appliques qu'aux couches de l'eleve : chaise, plateau et sac ne bougent pas.

;--- Constantes -------------------------------------------------------------

; $g_aTrickQuestionSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; TrickQuestion_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $TRICK_QUESTION_FRAME_MS = 90

; Le doigt pointe : les deux premieres frames de $JAMES_ANIM_FINGER (3 au total),
; figee sur la seconde -- meme calage que « Interroger », qui ouvre de la meme
; facon.
Global Const $TRICK_QUESTION_FINGER_FRAME_FIRST = 0
Global Const $TRICK_QUESTION_FINGER_FRAME_LAST = 1

; L'interpellation, SYNCHRONE : James attend d'avoir dit le nom avant de poser sa
; question.
Global Const $TRICK_QUESTION_NAME_SAY_MS = 1200

; La question, SYNCHRONE elle aussi : sa duree couvre l'emission complete de la
; rafale de [T_Speach] ($TRICK_QUESTION_TALK_COUNT * $TCS_TAP_TEXT_STAGGER_MS),
; les derniers « bla » finissant de monter par-dessus la reaction de l'eleve.
Global Const $TRICK_QUESTION_QUESTION_SAY_MS = 2500

; Fond de la bulle de [HardQuestion], impose par l'US : bleu nuit, donc texte
; clair. C'est la seule bulle SAY de la sequence a ne pas prendre le gris commun.
Global Const $TRICK_QUESTION_SAY_BG_COLOR = 0xFF1B597D

; Rafale de « bla » au-dessus de James, semee au node ATTACK. Meme habillage et
; meme calage que « Explication apaisante », qui part du meme node : l'offset Y
; est compte depuis les PIEDS de James.
Global Const $TRICK_QUESTION_TALK_COUNT = 10
Global Const $TRICK_QUESTION_TALK_SCATTER = 5
Global Const $TRICK_QUESTION_TALK_RGB = 0xFFFFFF
Global Const $TRICK_QUESTION_TALK_OFFSET_X = 0
Global Const $TRICK_QUESTION_TALK_OFFSET_Y = -34

; Le son de la question : celui du gain d'ennui, la colle en est une dose.
Global Const $TRICK_QUESTION_QUESTION_SFX = "assets/sounds/sfx/73__SFX_debuff03.wav"

; Le son de l'illumination.
Global Const $TRICK_QUESTION_ILLUMINATION_SFX = "assets/sounds/sfx/18__SFX_explosionLong.wav"

; Hop de l'eleve cueilli par la question : hauteur en px monde et duree d'un
; aller-retour complet (courbe sinus, pic a mi-parcours). Memes valeurs que les US
; precedentes, c'est la meme surprise. Pas de composante horizontale, il est
; souleve sur place.
Global Const $TRICK_QUESTION_HOP_PX = 3
Global Const $TRICK_QUESTION_HOP_MS = 220

; Le tremblement : amplitude en px monde, nombre d'allers-retours gauche-droite et
; duree totale. Sinus COMPLET par cycle -- l'eleve part a droite, passe a gauche
; et revient exactement a sa place a chaque tour, et a la fin de la phase.
; C'est un frisson, pas une secousse : amplitude d'un seul pixel monde et cycles
; courts (90 ms l'aller-retour). Le nombre de cycles, lui, est celui de l'US.
Global Const $TRICK_QUESTION_SHAKE_PX = 1
Global Const $TRICK_QUESTION_SHAKE_CYCLES = 4
Global Const $TRICK_QUESTION_SHAKE_MS = 360

; Gerbe de points de l'illumination : le jaune pur demande par l'US, qui est
; justement l'entree $FX_COL_RAINDOTS de la palette. Le moteur de particules ne
; prend pas d'ARGB libre mais un index : la couleur est nommee ici plutot que
; laissee implicite, l'appel dit alors quelle teinte il joue.
Global Const $TRICK_QUESTION_DOTS_COLOR = $FX_COL_RAINDOTS

; Fumee de l'illumination. L'US la veut ROUGE SOMBRE ; aucune entree de la palette
; ne l'est vraiment, et la plus proche est celle de projLines ($FX_COL_PROJLINES,
; le cramoisi 0xDB2456). Elle passe d'autant mieux que smokeBomb rend la couleur
; NUE (variante $PAL_VAR_SURPRISE, coeur = halo = col) sous un remplissage a 40-80
; pour cent d'alpha, qui l'assombrit encore a l'ecran.
Global Const $TRICK_QUESTION_SMOKE_COLOR = $FX_COL_PROJLINES

; Temps pendant lequel l'eleve garde sa tete de l'illumination : il laisse les
; points et la fumee respirer avant que la tete ne soit rendue au jeu.
Global Const $TRICK_QUESTION_HOLD_MS = 700

Global Const $TRICK_QUESTION_PI = 3.14159265358979

Global Enum _
        $TRICK_QUESTION_PHASE_IDLE = 0, _
        $TRICK_QUESTION_PHASE_HOP, _
        $TRICK_QUESTION_PHASE_WAIT, _
        $TRICK_QUESTION_PHASE_SHAKE, _
        $TRICK_QUESTION_PHASE_HOLD

;--- Etat -------------------------------------------------------------------

; L'eleve interroge, la phase de sa reaction et son horloge.
Global $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_IDLE
Global $g_fTrickQuestionPhaseMs = 0
Global $g_iTrickQuestionStudent = -1

;--- Cinematique de James ---------------------------------------------------

Func TrickQuestion_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aTrickQuestionSkillIds) - 1
        If Int($g_aTrickQuestionSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
;
; Les steps 5 a 9 sont tous INSTANTANES -- la rafale de tap-text est semee d'un
; coup, le $TCS_ANIM est asynchrone (col 4 = 0), le son et le step CALL rendent la
; main tout de suite : ils tombent donc sur la meme frame que la bulle de question
; et se lisent comme un seul temps.
;
; Les deux repliques de l'eleve sont posees par des steps CALL et attendues par un
; $TCS_WAIT_CALL sur StudentSay_IsDone : la bulle d'un eleve n'a pas de step a
; elle, seule celle de James en a un.
Func TrickQuestion_BuildCutscene($bFlipX)
    ; [T_Exclamation] porte le PRENOM de l'eleve vise. Sans cible resolvable (ce
    ; que SkillCast n'interdit pas), la replique tombe sur un nom vide plutot que
    ; de faire echouer la mise en scene.
    Local $sNameLine = L10n_Get("T_Exclamation", __L10n_P("word", TrickQuestion_GetTargetName($g_iSkillCastArg1)))

    Local $aSteps[19][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FINGER, $TRICK_QUESTION_FINGER_FRAME_FIRST, $TRICK_QUESTION_FINGER_FRAME_LAST, _
                    $TRICK_QUESTION_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_SAY, $sNameLine, $TRICK_QUESTION_NAME_SAY_MS, 0, 0, 0, 0, 0], _
            [$TCS_TAP_TEXT, L10n_Get("T_Speach"), $TRICK_QUESTION_TALK_RGB, $SCHOOL_PATH_NODE_ATTACK, _
                    $TRICK_QUESTION_TALK_OFFSET_X, $TRICK_QUESTION_TALK_OFFSET_Y, _
                    $TRICK_QUESTION_TALK_COUNT, $TRICK_QUESTION_TALK_SCATTER], _
            [$TCS_ANIM, $JAMES_ANIM_TALK, 0, $TRICK_QUESTION_FRAME_MS, 0, $bFlipX, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $TRICK_QUESTION_QUESTION_SFX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "TrickQuestion_OnQuestion", 0, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("HardQuestion"), $TRICK_QUESTION_QUESTION_SAY_MS, 0, _
                    $TRICK_QUESTION_SAY_BG_COLOR, $COLOR_WHITE, 0, 0], _
            [$TCS_CALL, "TrickQuestion_OnReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "StudentSay_IsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "TrickQuestion_OnShake", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "TrickQuestion_IsShakeDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "TrickQuestion_OnIllumination", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Prenom de l'eleve vise, tel que l'attend le ::word:: de [T_Exclamation].
Func TrickQuestion_GetTargetName($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return ""
    Return Render_GetStudentFirstName($iStudent)
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; La question tombe : l'eleve la prend en pleine tete avant meme d'avoir a
; repondre. La bulle sombre est posee par le step suivant, sur la meme frame.
Func TrickQuestion_OnQuestion($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TrickQuestion_StartReaction($g_iSkillCastArg1)
EndFunc

; Il seche : etincelles de surprise, hop sur place, bouche ouverte et « ... ».
Func TrickQuestion_OnReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iTrickQuestionStudent < 0 Then Return

    Gfx_PlayAtStudent($TCS_GFX_SURPRISE, $g_iTrickQuestionStudent)
    Student_SetExpression($g_iTrickQuestionStudent, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, -1)
    StudentSay_Show($g_iTrickQuestionStudent, L10n_Get("S_Silence"))

    $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_HOP
    $g_fTrickQuestionPhaseMs = 0
EndFunc

; Il cherche : le tremblement part une fois le « ... » retombe.
Func TrickQuestion_OnShake($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iTrickQuestionStudent < 0 Then Return

    $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_SHAKE
    $g_fTrickQuestionPhaseMs = 0
EndFunc

; Il trouve : replique, son, points et fumee ensemble, et le sourire avec.
Func TrickQuestion_OnIllumination($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If $g_iTrickQuestionStudent < 0 Then Return

    Student_SetExpression($g_iTrickQuestionStudent, $STUDENT_MOUTH_SOURIRE, $STUDENT_EYES_ETONNE, -1)
    StudentSay_Show($g_iTrickQuestionStudent, L10n_Get("S_Illumination"))
    TrickQuestion_PlayIllumination()

    $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_HOLD
    $g_fTrickQuestionPhaseMs = 0
EndFunc

; Vrai quand le tremblement est fini : predicat du $TCS_WAIT_CALL qui le rend
; synchrone. Vrai aussi quand il n'a jamais demarre (cible non resolvable), pour
; ne pas bloquer la cinematique sur une reaction qui ne viendra pas.
Func TrickQuestion_IsShakeDone()
    Return ($g_iTrickQuestionPhase <> $TRICK_QUESTION_PHASE_SHAKE)
EndFunc

;--- Effets -----------------------------------------------------------------

; L'illumination sur l'eleve. L'ancre d'un eleve est deja sa tete, celle que les
; deux emetteurs attendent : aucun offset a regler.
Func TrickQuestion_PlayIllumination()
    If Not Scene_IsSchool() Then Return
    If $g_iTrickQuestionStudent < 0 Or $g_iTrickQuestionStudent >= UBound($g_aStudents) Then Return

    Gfx_PlayAtStudent($TCS_GFX_DOTS_EXPLOSION, $g_iTrickQuestionStudent, 0, 0, 0, $TRICK_QUESTION_DOTS_COLOR)
    Gfx_PlayAtStudent($TCS_GFX_SMOKE_BOMB, $g_iTrickQuestionStudent, 0, 0, 0, $TRICK_QUESTION_SMOKE_COLOR)
    Sound_PlaySfx($TRICK_QUESTION_ILLUMINATION_SFX)
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

; Vrai tant que la reaction joue, mouvement ET tete : lu par
; SkillCast_ArePostAnimationsDone, James ne repart donc pas au tableau avant que
; l'eleve n'ait retrouve sa tete.
Func TrickQuestion_IsActive()
    Return ($g_iTrickQuestionPhase <> $TRICK_QUESTION_PHASE_IDLE)
EndFunc

; Arme la reaction. Cible unique : « Question vicieuse » est un target_type
; 'student'. Sans cible valide rien n'est joue -- l'effet, lui, reste applique.
Func TrickQuestion_StartReaction($iStudent)
    TrickQuestion_ResetStudent()
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iTrickQuestionStudent = Int($iStudent)
    Student_SetExpression($g_iTrickQuestionStudent, $STUDENT_MOUTH_OH, $STUDENT_EYES_ETONNE, -1)

    ; La tete est posee tout de suite, le mouvement ne vient qu'au step suivant :
    ; l'attente n'a pas d'horloge propre, elle tient jusqu'a ce que la cinematique
    ; l'avance -- avec le filet ci-dessous si elle ne le fait jamais.
    $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_WAIT
    $g_fTrickQuestionPhaseMs = 0
EndFunc

Func TrickQuestion_Update()
    If $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        TrickQuestion_Reset()
        Return
    EndIf

    $g_fTrickQuestionPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iTrickQuestionPhase
        Case $TRICK_QUESTION_PHASE_HOP
            If $g_fTrickQuestionPhaseMs < $TRICK_QUESTION_HOP_MS Then Return
            ; Retombe sur sa chaise : il garde sa tete le temps que la cinematique
            ; lance le tremblement.
            $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_WAIT
            $g_fTrickQuestionPhaseMs = 0

        Case $TRICK_QUESTION_PHASE_WAIT
            ; Filet d'une cinematique qui n'avancerait plus (elle a ete ecrasee
            ; entre deux steps) : l'eleve ne garde pas sa tete figee indefiniment.
            If $g_fTrickQuestionPhaseMs < $SKILL_CAST_WAIT_TIMEOUT_MS Then Return
            TrickQuestion_ResetStudent()

        Case $TRICK_QUESTION_PHASE_SHAKE
            If $g_fTrickQuestionPhaseMs < $TRICK_QUESTION_SHAKE_MS Then Return
            ; Le tremblement retombe pile a sa place : le sinus est boucle.
            $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_WAIT
            $g_fTrickQuestionPhaseMs = 0

        Case $TRICK_QUESTION_PHASE_HOLD
            If $g_fTrickQuestionPhaseMs < $TRICK_QUESTION_HOLD_MS Then Return
            TrickQuestion_ResetStudent()
    EndSwitch
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas sa tete figee.
Func TrickQuestion_Reset()
    TrickQuestion_ResetStudent()
EndFunc

Func TrickQuestion_ResetStudent()
    If $g_iTrickQuestionStudent >= 0 And $g_iTrickQuestionStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iTrickQuestionStudent)
    EndIf

    $g_iTrickQuestionStudent = -1
    $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_IDLE
    $g_fTrickQuestionPhaseMs = 0
EndFunc

; Nouveau cours : la reaction vise l'ancienne classe, on la jette sans jouer.
Func TrickQuestion_ResetForNewCourse()
    TrickQuestion_Reset()
EndFunc

;--- Rendu du mouvement de l'eleve ------------------------------------------

; True tant que la table porte l'eleve en mouvement, hop OU tremblement : elle est
; alors dessinee en direct (hors cache de composite), le temps du mouvement
; seulement.
Func TrickQuestion_IsMovingTable($iTableIndex)
    If $g_iTrickQuestionPhase <> $TRICK_QUESTION_PHASE_HOP And _
            $g_iTrickQuestionPhase <> $TRICK_QUESTION_PHASE_SHAKE Then Return False
    If $iTableIndex < 0 Then Return False
    If $g_iTrickQuestionStudent < 0 Or $g_iTrickQuestionStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$g_iTrickQuestionStudent][$STUDENT_SEATED] Then Return False

    Return (Scene_FindTableIndex(Int($g_aStudents[$g_iTrickQuestionStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$g_iTrickQuestionStudent][$STUDENT_COL])) = $iTableIndex)
EndFunc

; Decalage, en pixels ECRAN, a appliquer aux couches de l'eleve de cette table
; (0 quand elle ne bouge pas). Le hop est un demi-sinus vertical, le tremblement
; un sinus COMPLET horizontal repete $TRICK_QUESTION_SHAKE_CYCLES fois : les deux
; ramenent l'eleve exactement a sa place a la fin de leur courbe.
;
; Retourne True des que la phase est active, meme quand le decalage vaut zero : le
; sinus du tremblement passe par zero a chaque demi-cycle, et rendre la table au
; cache a ces instants-la la ferait clignoter.
Func TrickQuestion_GetTableMoveOffset($iTableIndex, ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If Not TrickQuestion_IsMovingTable($iTableIndex) Then Return False

    If $g_iTrickQuestionPhase = $TRICK_QUESTION_PHASE_HOP Then
        Local $fHopProgress = TrickQuestion_Progress($g_fTrickQuestionPhaseMs / $TRICK_QUESTION_HOP_MS)
        $iDy = TrickQuestion_RoundSigned(-$TRICK_QUESTION_HOP_PX * Sin($TRICK_QUESTION_PI * $fHopProgress) * $WORLD_RENDER_SCALE)
        Return True
    EndIf

    Local $fShakeProgress = TrickQuestion_Progress($g_fTrickQuestionPhaseMs / $TRICK_QUESTION_SHAKE_MS)
    $iDx = TrickQuestion_RoundSigned($TRICK_QUESTION_SHAKE_PX * _
            Sin(2 * $TRICK_QUESTION_PI * $TRICK_QUESTION_SHAKE_CYCLES * $fShakeProgress) * $WORLD_RENDER_SCALE)
    Return True
EndFunc

; Avancement borne a [0, 1] : une frame longue peut depasser la fin de la phase
; avant que Update ne la solde.
Func TrickQuestion_Progress($fProgress)
    If $fProgress < 0 Then Return 0
    If $fProgress > 1 Then Return 1
    Return $fProgress
EndFunc

; Arrondi signe : Int() tronque vers zero et ecraserait la moitie negative des
; courbes (cf. issue #591).
Func TrickQuestion_RoundSigned($fValue)
    If $fValue >= 0 Then Return Int($fValue + 0.5)
    Return -Int(-$fValue + 0.5)
EndFunc
