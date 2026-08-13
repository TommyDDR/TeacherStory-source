#include-once

; Mise en scene du skill « Explication apaisante » ($g_aSoothingSkillIds, US #883).
; Dix-neuvieme US de l'epic « animations des attaques de James », apres
; « Enseigner » (#785), « Concentration » (#796), « Pointe de sagesse » (#798),
; « Hurler le cours » (#800), « Rappel a l'ordre » (#802), « Interroger » (#804),
; « Punition generale » (#806), « Coup de pouce » (#840),
; « Debout là-dedans ! » (#842), « Grand nettoyage » (#850), « Inculquer » (#852),
; « La bosse des maths » (#854), « Reflechis un peu ! » (#862),
; « Transfert vital » (#864), « Apprentissage avancé » (#866),
; « Bombe académique » (#868), « Contre attaque » (#870), « Documentaire » (#876)
; et « Exercice » (#878), dont ce module reprend la structure : une cinematique
; branchee sur le pipeline SkillCast d'un cote, une machine a etats avancee par
; frame de l'autre.
;
; James explique calmement, l'eleve encaisse la lecon :
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers l'eleve vise.
;
;   2. Tout part sur la MEME frame, et tout est ASYNCHRONE -- l'explication est un
;      seul temps, pas une suite de gestes :
;        - une rafale de dix [T_Speach] au-dessus de sa tete (tap-text, meme
;          habillage que « Enseigner » : les departs sont etales de
;          $TCS_TAP_TEXT_STAGGER_MS, la rafale couvre donc toute la sequence) ;
;        - $JAMES_ANIM_TALK en boucle, laissee tourner ($TCS_ANIM asynchrone) :
;          c'est le retour au tableau (step MOVE_NODE) qui la solde, en reprenant
;          l'animation de marche ;
;        - un Fx_PsyAttackTeacher sur sa tete, et son son avec lui.
;
;   3. $SOOTHING_PSY_TO_REACT_MS plus tard, l'eleve reagit, et la cinematique
;      l'attend : un hop sur place, bouche $STUDENT_MOUTH_OUVERTE et yeux
;      $STUDENT_EYES_ETONNE, avec un Fx_Shine jaune sur lui.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies -- la tete surprise comprise, tenue
; $SOOTHING_HOLD_MS apres la retombee de l'eleve.
;
; L'id unique du skill vise un eleve UNIQUE (target_type 'student') : la reaction
; n'en tient donc qu'un, celui que le joueur a clique.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps du saut (meme echappatoire que les US
; precedentes, cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas.

;--- Constantes -------------------------------------------------------------

; $g_aSoothingSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Soothing_BuildCutscene.

; Duree d'une frame de $JAMES_ANIM_TALK, alignee sur $g_aSkillCastAnims.
Global Const $SOOTHING_FRAME_MS = 90

; Rafale de repliques flottantes au-dessus de James, semee au node ATTACK. Meme
; habillage et meme calage que le « bla » de « Enseigner », qui part du meme node :
; l'offset Y est compte depuis les PIEDS de James.
Global Const $SOOTHING_TAP_TEXT_COUNT = 10
Global Const $SOOTHING_TAP_TEXT_SCATTER = 5
Global Const $SOOTHING_TAP_TEXT_RGB = 0xFFFFFF
Global Const $SOOTHING_TAP_TEXT_OFFSET_X = 0
Global Const $SOOTHING_TAP_TEXT_OFFSET_Y = -34

; Teinte de l'anneau psy de James. Le moteur de particules ne prend pas d'ARGB
; libre mais un index de sa palette : la couleur demandee par l'US (0xFFD2AE)
; n'y figure pas, et l'entree la PLUS PROCHE est celle d'itemRain (0xD9CEB9).
; Sans elle l'effet retomberait sur sa couleur source, le cyan 0x00C6FF de
; $FX_COL_PSYATTACK_T.
Global Const $SOOTHING_PSY_COLOR = $FX_COL_ITEMRAIN

; Le son de l'explication, joue avec l'anneau psy.
Global Const $SOOTHING_PSY_SFX = "assets/sounds/sfx/86__SFX_powerUp05.wav"

; Temps entre l'anneau psy de James et la reaction de l'eleve.
Global Const $SOOTHING_PSY_TO_REACT_MS = 250

; Hop de l'eleve : hauteur en px monde et duree d'un aller-retour complet (courbe
; sinus, pic a mi-parcours). Memes valeurs que « Reflechis un peu ! », c'est la
; meme surprise. Pas de composante horizontale, il est souleve sur place.
Global Const $SOOTHING_HOP_PX = 3
Global Const $SOOTHING_HOP_MS = 220

; Temps pendant lequel l'eleve garde sa tete surprise une fois retombe : il
; couvre le Fx_Shine et le laisse respirer avant que la tete ne soit rendue au
; jeu. Meme duree que les yeux etonnes de « Enseigner ».
Global Const $SOOTHING_HOLD_MS = 600

; Hauteur du Fx_Shine au-dessus de l'ancre de l'eleve, en unites MONDE : l'ancre
; est sa tete, les etincelles sont posees un peu plus haut, au-dessus de lui.
; Meme calage que « Reflechis un peu ! ».
Global Const $SOOTHING_SHINE_OFFSET_Y = -8

; Teinte du Fx_Shine : le jaune du flux d'XP qui monte vers James
; ($GRADE_CHANGE_COLOR, 0xFFC90E). Meme regle que l'anneau psy ci-dessus -- c'est
; un index de palette, et l'entree la plus proche est celle de shineMC (0xFFC600),
; a un cheveu de la couleur voulue. La couleur SOURCE de l'effet, elle, est le
; rose de soin ($FX_COL_SHINE) : il faut donc bien la passer explicitement.
Global Const $SOOTHING_SHINE_COLOR = $FX_COL_SHINEMC

Global Const $SOOTHING_PI = 3.14159265358979

Global Enum _
        $SOOTHING_PHASE_IDLE = 0, _
        $SOOTHING_PHASE_HOP, _
        $SOOTHING_PHASE_HOLD

;--- Etat -------------------------------------------------------------------

; L'eleve vise, la phase de sa reaction et son horloge.
Global $g_iSoothingPhase = $SOOTHING_PHASE_IDLE
Global $g_fSoothingPhaseMs = 0
Global $g_iSoothingStudent = -1

;--- Cinematique de James ---------------------------------------------------

Func Soothing_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aSoothingSkillIds) - 1
        If Int($g_aSoothingSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
;
; Les steps 3 a 5 sont tous INSTANTANES -- la rafale de tap-text est semee d'un
; coup, le $TCS_ANIM est asynchrone (col 4 = 0) et le step CALL rend la main tout
; de suite : ils tombent donc sur la meme frame et se lisent comme un seul temps.
Func Soothing_BuildCutscene($bFlipX)
    Local $aSteps[13][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_TAP_TEXT, L10n_Get("T_Speach"), $SOOTHING_TAP_TEXT_RGB, $SCHOOL_PATH_NODE_ATTACK, _
                    $SOOTHING_TAP_TEXT_OFFSET_X, $SOOTHING_TAP_TEXT_OFFSET_Y, _
                    $SOOTHING_TAP_TEXT_COUNT, $SOOTHING_TAP_TEXT_SCATTER], _
            [$TCS_ANIM, $JAMES_ANIM_TALK, 0, $SOOTHING_FRAME_MS, 0, $bFlipX, 0, 0], _
            [$TCS_CALL, "Soothing_OnPsy", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $SOOTHING_PSY_TO_REACT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Soothing_OnReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Soothing_IsHopDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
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

; L'anneau psy sur la tete de James, et son son.
Func Soothing_OnPsy($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Soothing_PlayPsy()
EndFunc

; La reaction de l'eleve : hop, tete surprise et etincelles, ensemble.
Func Soothing_OnReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Soothing_StartReaction($g_iSkillCastArg1)
EndFunc

;--- Effets -----------------------------------------------------------------

; L'emetteur attend la TETE de James et pose lui-meme le decalage vers la droite
; ($CFG_PSYTEACH_OFFSET_X/_Y, cf. Fx_PsyAttackTeacher). James retourne regarde de
; l'AUTRE cote : on recule alors l'ancre de deux fois cet offset pour que le
; decalage interne la ramene a la meme distance, a gauche de sa tete (meme
; traitement que la lumiere de paume de « Enseigner »).
Func Soothing_PlayPsy()
    If Not Scene_IsSchool() Then Return

    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iHeadX -= (2 * $CFG_PSYTEACH_OFFSET_X)

    Gfx_PlayAtWorld($TCS_GFX_PSY_TEACHER, $iHeadX, $iHeadY, 0, $SOOTHING_PSY_COLOR)
    Sound_PlaySfx($SOOTHING_PSY_SFX)
EndFunc

; Les etincelles sur l'eleve. L'ancre d'un eleve est deja sa tete : le seul
; reglage est la hauteur, $SOOTHING_SHINE_OFFSET_Y au-dessus d'elle.
Func Soothing_PlayShine()
    If $g_iSoothingStudent < 0 Or $g_iSoothingStudent >= UBound($g_aStudents) Then Return

    Gfx_PlayAtStudent($TCS_GFX_SHINE, $g_iSoothingStudent, 0, $SOOTHING_SHINE_OFFSET_Y, 0, _
            $SOOTHING_SHINE_COLOR)
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

; Vrai tant que la reaction joue, hop ET tete surprise : lu par
; SkillCast_ArePostAnimationsDone, James ne repart donc pas au tableau avant que
; l'eleve n'ait retrouve sa tete.
Func Soothing_IsActive()
    Return ($g_iSoothingPhase <> $SOOTHING_PHASE_IDLE)
EndFunc

; Step WAIT_CALL : vrai quand l'eleve est retombe sur sa chaise. Sans cible
; valide la reaction n'est jamais armee et la phase reste IDLE : la cinematique
; enchaine alors sans attendre.
Func Soothing_IsHopDone()
    Return ($g_iSoothingPhase <> $SOOTHING_PHASE_HOP)
EndFunc

; Arme la reaction. Cible unique : « Explication apaisante » est un target_type
; 'student'. Sans cible valide rien n'est joue -- l'effet, lui, reste applique.
Func Soothing_StartReaction($iStudent)
    Soothing_Reset()
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iSoothingStudent = Int($iStudent)
    Student_SetExpression($g_iSoothingStudent, $STUDENT_MOUTH_OUVERTE, $STUDENT_EYES_ETONNE, -1)

    $g_iSoothingPhase = $SOOTHING_PHASE_HOP
    $g_fSoothingPhaseMs = 0

    ; Les etincelles partent AVEC le hop : c'est le meme temps de la mise en scene.
    Soothing_PlayShine()
EndFunc

Func Soothing_Update()
    If $g_iSoothingPhase = $SOOTHING_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        Soothing_Reset()
        Return
    EndIf

    $g_fSoothingPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iSoothingPhase
        Case $SOOTHING_PHASE_HOP
            If $g_fSoothingPhaseMs < $SOOTHING_HOP_MS Then Return
            ; Retombe sur sa chaise : il garde sa tete surprise le temps que les
            ; etincelles finissent.
            $g_iSoothingPhase = $SOOTHING_PHASE_HOLD
            $g_fSoothingPhaseMs = 0

        Case $SOOTHING_PHASE_HOLD
            If $g_fSoothingPhaseMs < $SOOTHING_HOLD_MS Then Return
            Soothing_Reset()
    EndSwitch
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas sa tete
; surprise figee.
Func Soothing_Reset()
    If $g_iSoothingStudent >= 0 And $g_iSoothingStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iSoothingStudent)
    EndIf

    $g_iSoothingStudent = -1
    $g_iSoothingPhase = $SOOTHING_PHASE_IDLE
    $g_fSoothingPhaseMs = 0
EndFunc

; Nouveau cours : la reaction vise l'ancienne classe, on la jette sans jouer.
Func Soothing_ResetForNewCourse()
    Soothing_Reset()
EndFunc

;--- Rendu du hop de l'eleve ------------------------------------------------

; True tant que la table porte l'eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps du hop seulement.
Func Soothing_IsHoppingTable($iTableIndex)
    If $g_iSoothingPhase <> $SOOTHING_PHASE_HOP Then Return False
    If $iTableIndex < 0 Then Return False
    If $g_iSoothingStudent < 0 Or $g_iSoothingStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$g_iSoothingStudent][$STUDENT_SEATED] Then Return False

    Return (Scene_FindTableIndex(Int($g_aStudents[$g_iSoothingStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$g_iSoothingStudent][$STUDENT_COL])) = $iTableIndex)
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de cette
; table (0 quand elle ne saute pas). Demi-sinus, sans composante horizontale :
; l'eleve est souleve sur place. Arrondi signe : Int() tronque vers zero et
; ecraserait la moitie basse de la courbe (cf. issue #591).
Func Soothing_GetTableHopOffsetY($iTableIndex)
    If Not Soothing_IsHoppingTable($iTableIndex) Then Return 0

    Local $fProgress = $g_fSoothingPhaseMs / $SOOTHING_HOP_MS
    If $fProgress < 0 Then
        $fProgress = 0
    ElseIf $fProgress > 1 Then
        $fProgress = 1
    EndIf

    Local $fScaled = -$SOOTHING_HOP_PX * Sin($SOOTHING_PI * $fProgress) * $WORLD_RENDER_SCALE
    If $fScaled >= 0 Then Return Int($fScaled + 0.5)
    Return -Int(-$fScaled + 0.5)
EndFunc
