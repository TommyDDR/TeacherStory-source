#include-once

; Mise en scene du skill « Explications » ($g_aExplanationsSkillIds, US #930).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Coup de coude » (#922), « Volonté de fer » (#924) et « Méditation » (#928),
; la quatrieme action de CHOUCHOU mise en scene.
;
; C'est la premiere de l'epic a DEUX acteurs cote eleves : James ne fait que
; designer, c'est le CHOUCHOU qui explique, et c'est son explication qui porte le
; coup sur l'eleve vise.
;
;   1. James marche jusqu'au node ATTACK et se tourne vers l'eleve vise. Aucun
;      geste d'attaque n'est joue a l'arrivee (la mise en scene generique, elle,
;      jouerait $JAMES_ANIM_TALK), comme « Coup de coude » ou « Méditation ».
;
;   2. L'eleve vise est cueilli sur place : un Fx_Surprise, et rien d'autre --
;      pas de hop, l'US n'en demande pas.
;
;   3. $EXPLANATIONS_SURPRISE_TO_TALK_MS plus tard, le chouchou prend la parole :
;      il leve la main, $EXPLANATIONS_TALK_COUNT « bla » montent au-dessus de sa
;      tete, et tant qu'il parle sa bouche alterne entre $STUDENT_MOUTH_OH et
;      $STUDENT_MOUTH_SOURIRE. Comme dans « Interroger », la suite de la sequence
;      n'attend PAS la fin de la tirade : elle part $EXPLANATIONS_TALK_MS apres
;      son debut, et les derniers « bla » continuent de monter par-dessus.
;
;   4. Le chouchou se tait -- bouche et bras rendus au jeu -- et l'explication
;      porte : UNE entaille (Fx_Slices, $EXPLANATIONS_SLICE_COUNT = 1) en BLANC
;      sur l'eleve vise, et le son d'attaque.
;
;   5. $EXPLANATIONS_SLICE_TO_HIT_MS plus tard, le coup touche : le cri de
;      l'eleve.
;
; Comme toute attaque mise en scene, la perte de points ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard, et James ne repart au tableau qu'une fois
; toutes les animations declenchees finies.
;
; La cible est unique (target_type 'student') : $bFlipX est reellement calcule et
; James se tourne vers l'eleve, comme « Méditation ». Le chouchou, lui, n'est pas
; la cible du skill mais l'eleve porteur de $STUDENT_ETAT_ID_FAVORITE -- les deux
; peuvent d'ailleurs etre le MEME eleve, auquel cas surprise, tirade et entaille
; se superposent sur lui, ce qui se lit tres bien.
;
; Sans chouchou actif -- ce que le jeu n'autorise pas, « Explications » etant une
; action recuperee par « Choisir un chouchou », mais que rien ici ne garantit --
; l'etape 3 n'est pas armee et la sequence enchaine sans tirade. L'effet, lui,
; reste applique.
;
; Ce module porte donc, en plus de ses steps, une machine a etats avancee par
; frame (la tirade du chouchou) : Explanations_Reset est appelee par
; SkillCast_Reset et Explanations_ResetForNewCourse par le changement de cours,
; sans quoi le chouchou garderait bouche et bras figes. Rien a ajouter en
; revanche dans SkillCast_ArePostAnimationsDone : la phase s'eteint au meme
; $EXPLANATIONS_TALK_MS que le step d'attente, donc bien avant que James ne
; reparte -- et les « bla » qui montent encore ne retiennent personne, pas plus
; que ceux d'« Interroger ».

;--- Constantes -------------------------------------------------------------

; $g_aExplanationsSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Explanations_BuildCutscene.

; Les deux respirations de l'US : entre la surprise de l'eleve vise et la prise
; de parole du chouchou, puis entre l'entaille et le cri.
Global Const $EXPLANATIONS_SURPRISE_TO_TALK_MS = 100
Global Const $EXPLANATIONS_SLICE_TO_HIT_MS = 100

; La main levee du chouchou, l'explication qui porte, le coup encaisse. La
; polyphonie de Sound_PlaySfx (US #846) evite qu'un son coupe le precedent.
Global Const $EXPLANATIONS_HAND_UP_SFX = "assets/sounds/sfx/47__SFX_handUp01.wav"
Global Const $EXPLANATIONS_SLICE_SFX = "assets/sounds/sfx/57__SFX_teacherAttack03.wav"
Global Const $EXPLANATIONS_HIT_SFX = "assets/sounds/sfx/53__SFX_studentHit02.wav"

; La tirade du chouchou : une rafale de « bla » semee au-dessus de sa tete, au
; rythme commun des textes "tap" ($TCS_TAP_TEXT_STAGGER_MS). Dix, la ou
; « Interroger » en met six : le chouchou EXPLIQUE, il ne baragouine pas.
Global Const $EXPLANATIONS_TALK_COUNT = 10
Global Const $EXPLANATIONS_TALK_SCATTER = 4
Global Const $EXPLANATIONS_TALK_RGB = 0xFFFFFF
; Point de depart des textes, compte depuis le HAUT du composite de l'eleve
; (meme repere que la reponse d'« Interroger »).
Global Const $EXPLANATIONS_TALK_OFFSET_X = 0
Global Const $EXPLANATIONS_TALK_OFFSET_Y = -6
; Temps que la sequence laisse au chouchou avant d'enchainer. Il est plus COURT
; que la rafale elle-meme -- dont le dernier « bla » part a
; ($TALK_COUNT * $TCS_TAP_TEXT_STAGGER_MS) et vit $STUDENT_TAP_TEXT_LIFE_MS, soit
; 3750 ms au total : le coup part par-dessus la fin de l'explication, comme James
; coupe la parole dans « Interroger » (cf. $QUESTION_ATTACK_TAP_FOOT_MS).
;
; C'est aussi ce qui borne la main levee et la bouche qui parle : passe ce delai
; le chouchou repose son bras et retrouve sa bouche, meme si des « bla » montent
; encore au-dessus de sa tete. Les textes "tap" sont semes d'un coup, avec leurs
; delais : ils vivent leur vie sans la machine a etats.
Global Const $EXPLANATIONS_TALK_MS = 1000
; Cadence a laquelle la bouche bascule entre les deux expressions de parole.
Global Const $EXPLANATIONS_MOUTH_MS = 140

; UNE seule entaille, la ou l'eventail du source en compte six : le meme coup sec
; que « Un peu de sérieux ! » et « Coup de coude », cf. $SERIOUS_SLICE_COUNT. Le
; nombre passe par le $iParam de Gfx_PlayAtStudent.
Global Const $EXPLANATIONS_SLICE_COUNT = 1
; Le moteur de particules ne prend pas un ARGB libre mais un INDEX de palette :
; $PAL_WHITE est son entree blanche, la meme que la craie de « Rappel a l'ordre »
; et le glow d'« Interroger ». La couleur source de slices ($FX_COL_SLICES,
; orange) ne conviendrait pas.
Global Const $EXPLANATIONS_FX_COLOR = $PAL_WHITE

Global Enum _
        $EXPLANATIONS_PHASE_IDLE = 0, _
        $EXPLANATIONS_PHASE_TALK

;--- Etat -------------------------------------------------------------------

; Le chouchou qui parle, la phase de sa tirade et son horloge.
Global $g_iExplanationsPhase = $EXPLANATIONS_PHASE_IDLE
Global $g_fExplanationsPhaseMs = 0
Global $g_iExplanationsStudent = -1

;--- Cinematique de James ---------------------------------------------------

Func Explanations_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aExplanationsSkillIds) - 1
        If Int($g_aExplanationsSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique. Le MOVE_NODE de l'aller est
; bloquant, comme tout step de deplacement : rien ne part pendant le trajet, mais
; bien une fois James plante face a l'eleve.
Func Explanations_BuildCutscene($bFlipX)
    Local $aSteps[14][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Explanations_OnSurprise", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXPLANATIONS_SURPRISE_TO_TALK_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Explanations_OnPetTalk", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXPLANATIONS_TALK_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Explanations_OnSlice", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXPLANATIONS_SLICE_TO_HIT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $EXPLANATIONS_HIT_SFX, 0, 0, 0, 0, 0], _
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

; L'eleve vise est cueilli sur place.
Func Explanations_OnSurprise($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Explanations_PlayAtTarget($TCS_GFX_SURPRISE, 0, -1)
EndFunc

; Le chouchou prend la parole.
Func Explanations_OnPetTalk($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Explanations_StartTalk(Skills_GetFavoriteStudentIndex())
EndFunc

; Le chouchou se tait et l'explication porte. Explanations_Reset rend d'abord sa
; bouche et ses bras au jeu : la phase s'eteint d'elle-meme au meme
; $EXPLANATIONS_TALK_MS que le step d'attente, mais rien ne garantit laquelle des
; deux horloges tombe la premiere -- et une sortie de scene aurait pu la solder
; avant. Les « bla » encore en vol, eux, ne sont pas concernes.
Func Explanations_OnSlice($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Explanations_Reset()
    Explanations_PlayAtTarget($TCS_GFX_SLICES, $EXPLANATIONS_SLICE_COUNT, $EXPLANATIONS_FX_COLOR)
    Sound_PlaySfx($EXPLANATIONS_SLICE_SFX)
EndFunc

; Effet pose sur l'ELEVE VISE (et non sur le chouchou). Cible unique :
; « Explications » est un target_type 'student'. Sans cible valide rien n'est
; joue -- l'effet, lui, reste applique. L'ancre par defaut d'un effet pose sur un
; eleve est sa TETE, ce qu'attendent surprise comme slices : aucun offset a
; regler.
Func Explanations_PlayAtTarget($sName, $iParam, $iColor)
    If Not Scene_IsSchool() Then Return
    If $g_iSkillCastArg1 < 0 Or $g_iSkillCastArg1 >= UBound($g_aStudents) Then Return

    Gfx_PlayAtStudent($sName, Int($g_iSkillCastArg1), 0, 0, $iParam, $iColor)
EndFunc

;--- Tirade du chouchou -----------------------------------------------------

Func Explanations_IsActive()
    Return ($g_iExplanationsPhase <> $EXPLANATIONS_PHASE_IDLE)
EndFunc

; Arme la tirade sur le chouchou. Skills_GetFavoriteStudentIndex rend -1 quand
; aucun eleve actif ne porte $STUDENT_ETAT_ID_FAVORITE : rien n'est alors joue.
Func Explanations_StartTalk($iStudent)
    Explanations_Reset()
    If Not Scene_IsSchool() Then Return
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    $g_iExplanationsStudent = Int($iStudent)
    Sound_PlaySfx($EXPLANATIONS_HAND_UP_SFX)
    Explanations_SpawnTalkTexts($g_iExplanationsStudent)
    $g_iExplanationsPhase = $EXPLANATIONS_PHASE_TALK
    $g_fExplanationsPhaseMs = 0
    Explanations_UpdateMouth()
EndFunc

Func Explanations_Update()
    If $g_iExplanationsPhase = $EXPLANATIONS_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        Explanations_Reset()
        Return
    EndIf

    $g_fExplanationsPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fExplanationsPhaseMs >= $EXPLANATIONS_TALK_MS Then
        Explanations_Reset()
        Return
    EndIf

    Explanations_UpdateMouth()
EndFunc

; La bouche bascule entre les deux expressions de parole toutes les
; $EXPLANATIONS_MOUTH_MS, la main reste levee tout du long : la surcharge
; d'expression passe AVANT la pose de bras deduite de l'etat de jeu
; (Student_GetCurrentArmsIndex), c'est donc elle qui doit reposer
; $STUDENT_ARMS_RAISE_HAND a chaque bascule. Les yeux sont laisses au jeu (-1).
Func Explanations_UpdateMouth()
    If $g_iExplanationsStudent < 0 Then Return

    Local $iMouth = $STUDENT_MOUTH_OH
    If Mod(Int($g_fExplanationsPhaseMs / $EXPLANATIONS_MOUTH_MS), 2) = 1 Then
        $iMouth = $STUDENT_MOUTH_SOURIRE
    EndIf
    Student_SetExpression($g_iExplanationsStudent, $iMouth, -1, $STUDENT_ARMS_RAISE_HAND)
EndFunc

; La rafale de « bla ». Teacher_SpawnTapTextBurst part d'un NODE de la scene :
; l'eleve n'en est pas un, on seme donc les textes nous-memes sur son composite,
; comme la reponse d'« Interroger ». Les textes "tap" vivent en coordonnees
; ECRAN : ils sont fixes des leur ponte, ce qui convient a un chouchou assis --
; il ne bouge pas de sa chaise, il ne fait que lever la main.
Func Explanations_SpawnTalkTexts($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iBaseX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X]) _
            + Render_ScaledOffset($STUDENT_COMPOSITE_LEFT + Int($STUDENT_COMPOSITE_WIDTH / 2) _
            + $EXPLANATIONS_TALK_OFFSET_X)
    Local $iBaseY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y]) _
            + Render_ScaledOffset($STUDENT_COMPOSITE_TOP + $EXPLANATIONS_TALK_OFFSET_Y)

    Local $sText = L10n_Get("T_Speach")
    For $i = 0 To $EXPLANATIONS_TALK_COUNT - 1
        Local $iSpawnX = $iBaseX
        Local $iSpawnY = $iBaseY
        If $EXPLANATIONS_TALK_SCATTER > 0 Then
            $iSpawnX += Render_ScaledOffset(Random(-$EXPLANATIONS_TALK_SCATTER, $EXPLANATIONS_TALK_SCATTER, 1))
            $iSpawnY += Render_ScaledOffset(Random(-$EXPLANATIONS_TALK_SCATTER, $EXPLANATIONS_TALK_SCATTER, 1))
        EndIf
        Teacher_SpawnTapText($iSpawnX, $iSpawnY, $sText, $EXPLANATIONS_TALK_RGB, _
                ($i * $TCS_TAP_TEXT_STAGGER_MS) / 1000, -1, $TCS_TAP_TEXT_FONT_SIZE, _
                $STUDENT_TAP_TEXT_RISE_PX, $STUDENT_TAP_TEXT_LIFE_MS)
    Next
EndFunc

; Tirade finie ou soldee en cours de route : le chouchou ne garde ni la bouche
; figee en pleine parole, ni la main en l'air.
Func Explanations_Reset()
    If $g_iExplanationsStudent >= 0 And $g_iExplanationsStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iExplanationsStudent)
    EndIf

    $g_iExplanationsStudent = -1
    $g_iExplanationsPhase = $EXPLANATIONS_PHASE_IDLE
    $g_fExplanationsPhaseMs = 0
EndFunc

; Nouveau cours : la tirade vise l'ancienne classe, on la jette sans jouer.
Func Explanations_ResetForNewCourse()
    Explanations_Reset()
EndFunc
