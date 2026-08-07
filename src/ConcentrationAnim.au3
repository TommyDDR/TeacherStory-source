#include-once

; Mise en scene des skills « Concentration ! » et « Hyper concentration »
; (ids $g_aConcentrationSkillIds, US #796). Deuxieme US de l'epic « animations
; des attaques de James », apres « Enseigner » (#785) dont ce module reprend la
; structure : une cinematique branchee sur le pipeline SkillCast d'un cote, une
; machine a etats avancee par frame de l'autre.
;
;   1. James (Concentration_BuildCutscene) : marche jusqu'au node ATTACK, lance
;      sa replique [T_Concentrate] en asynchrone, marque un temps, pointe le
;      doigt (frames 1 et 2 de $JAMES_ANIM_FINGER, figee sur la 2), puis fait
;      jaillir la lumiere magenta au bout de sa main.
;
;   2. La reaction, en deux temps :
;      - l'eleve CLIQUE encaisse trois salves d'impacts sur la tete, a
;        $CONCENTRATION_HIT_INTERVAL_MS d'intervalle ;
;      - puis TOUS les eleves cibles (le groupe de tables contigu, comme le
;        pipeline de degats) : un glow magenta clignote autour d'eux tous en
;        meme temps, pendant que chacun a son tour ($CONCENTRATION_STAGGER_MS
;        entre deux) joue TOUT son bloc d'un coup -- son de concentration, halo
;        sacre sur sa tete, regard neutre et pose d'ecriture partent ensemble,
;        sans attente entre eux. Une fois le dernier lance et sa pose tenue, tout
;        revient a la normale.
;
; Comme toute attaque mise en scene, la perte de points d'ennui ne tombe qu'une
; fois les Fx finis, $ATTACK_FX_TO_LOSS_MS plus tard (cf. $ATTACK_FX_TO_LOSS_MS
; dans main.au3), et James ne repart au tableau qu'apres tout le reste.
;
; Deux couts a garder en tete, tous deux traites ici :
;   - l'animation d'ecriture change la pose de bras toutes les
;     $CONCENTRATION_WRITE_FRAME_MS : elle suspend le recuit des contours de glow
;     ($g_bStudentGlowRebuildSuspended), sinon chaque frame paierait trois
;     convolutions par eleve ;
;   - le son est joue en POLYPHONIE (Sound_PlaySfxPoly) : deux eleves consecutifs
;     sonnent a 500 ms d'intervalle, et un alias MCI unique couperait le premier.

;--- Constantes -------------------------------------------------------------

; $g_aConcentrationSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Concentration_BuildCutscene.

; Duree d'une frame des animations de James, alignee sur $g_aSkillCastAnims.
Global Const $CONCENTRATION_FRAME_MS = 90

; Replique lancee en asynchrone des l'arrivee au node ATTACK : elle reste
; affichee pendant que le doigt se leve et que la lumiere part.
Global Const $CONCENTRATION_SAY_MS = 2000
; Temps mort entre la replique et le doigt pointe.
Global Const $CONCENTRATION_SAY_TO_FINGER_MS = 250

; Doigt pointe : sous-plage de $JAMES_ANIM_FINGER, figee sur la derniere frame.
Global Const $CONCENTRATION_FINGER_FRAME_FIRST = 1
Global Const $CONCENTRATION_FINGER_FRAME_LAST = 2

; Delai entre le DEBUT du geste et la lumiere a la main. Le step d'animation
; consomme deja les frames de la plage : on n'attend ensuite que le reste, pour
; que la lumiere parte bien a ce delai-la et pas plus tard.
Global Const $CONCENTRATION_FINGER_TO_PALM_MS = 500

; Le moteur de particules ne prend pas d'ARGB libre mais un index de sa palette :
; $FX_COL_SACREDHALO est son magenta (0xE70C9A), celui du halo joue plus bas dans
; la meme sequence. C'est la teinte la plus proche du magenta du glow des eleves
; ($STUDENT_CONCENTRATION_GLOW_COLOR_RGB, lui dessine en GDI+ et donc exact).
Global Const $CONCENTRATION_FX_COLOR = $FX_COL_SACREDHALO

; Rafale de salves d'impacts (multiHits) sur la tete de l'eleve clique.
Global Const $CONCENTRATION_HIT_COUNT = 3
Global Const $CONCENTRATION_HIT_INTERVAL_MS = 150

; Decalage entre deux eleves cibles pour tout ce qui est joue « chacun son
; tour » : le son, le regard et la pose d'ecriture.
Global Const $CONCENTRATION_STAGGER_MS = 500

; Son de concentration, joue une fois par eleve. Deux voix suffisent : deux
; eleves consecutifs sont a 500 ms l'un de l'autre, le premier son n'est donc
; jamais encore en cours quand le troisieme part.
Global Const $CONCENTRATION_SFX = "assets/sounds/sfx/30__SFX_powerUp04.wav"
Global Const $CONCENTRATION_SFX_VOICES = 2

; Glow magenta autour des cibles : allume/eteint toutes les
; $CONCENTRATION_GLOW_BLINK_MS, trois fois (donc six changements d'etat).
Global Const $CONCENTRATION_GLOW_BLINK_COUNT = 3
Global Const $CONCENTRATION_GLOW_BLINK_MS = 250

; Cadence de l'animation d'ecriture ($STUDENT_ARMS_WRITE_FIRST, 6 frames).
Global Const $CONCENTRATION_WRITE_FRAME_MS = 120

; Temps pendant lequel le DERNIER eleve lance garde sa pose, avant le retour a
; la normale des bras et des yeux (qui, lui, se fait pour tous en meme temps).
Global Const $CONCENTRATION_HOLD_MS = 800

; Le halo sacre remonte sa couronne de $CFG_SACREDHALO_OFFSET_Y (-4) : c'est du
; source (new Particle(pt.x, pt.y-4)), et l'emetteur reste litteral. On le rend
; donc ici, sans quoi le halo tomberait 4 px plus haut que tout autre effet pose
; sur la meme ancre -- et la correction commune de l'ancre passerait inapercue.
Global Const $CONCENTRATION_HALO_OFFSET_Y = -$CFG_SACREDHALO_OFFSET_Y

Global Enum _
        $CONCENTRATION_PHASE_IDLE = 0, _
        $CONCENTRATION_PHASE_HITS, _
        $CONCENTRATION_PHASE_TARGETS

;--- Etat -------------------------------------------------------------------

Global $g_iConcentrationPhase = $CONCENTRATION_PHASE_IDLE
Global $g_fConcentrationPhaseMs = 0
; Rafale d'impacts : eleve clique et nombre d'anneaux deja semes.
Global $g_iConcentrationHitStudent = -1
Global $g_iConcentrationHitsDone = 0
; Cibles, dans l'ordre du pipeline de degats, et nombre de celles qui ont deja
; pris leur pose.
Global $g_aConcentrationStudents[0]
Global $g_iConcentrationStartedCount = 0
; Frame d'ecriture courante, commune a tous les eleves qui ecrivent : ils sont
; lances en decale mais partagent l'horloge, ce qui evite un tableau de plus
; pour un detail invisible a l'ecran.
Global $g_iConcentrationWriteFrame = 0
Global $g_fConcentrationWriteMs = 0

;--- Cinematique de James ---------------------------------------------------

Func Concentration_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aConcentrationSkillIds) - 1
        If Int($g_aConcentrationSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
Func Concentration_BuildCutscene($bFlipX)
    ; Le step d'animation tient la plage de frames : on ne fait patienter James
    ; que du reste, pour que la lumiere parte bien $CONCENTRATION_FINGER_TO_PALM_MS
    ; apres le DEBUT du geste.
    Local $iFingerMs = ($CONCENTRATION_FINGER_FRAME_LAST - $CONCENTRATION_FINGER_FRAME_FIRST) * $CONCENTRATION_FRAME_MS
    Local $iPalmWaitMs = $CONCENTRATION_FINGER_TO_PALM_MS - $iFingerMs
    If $iPalmWaitMs < 0 Then $iPalmWaitMs = 0

    Local $aSteps[16][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_Concentrate"), $CONCENTRATION_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_WAIT, $CONCENTRATION_SAY_TO_FINGER_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FINGER, $CONCENTRATION_FINGER_FRAME_FIRST, $CONCENTRATION_FINGER_FRAME_LAST, _
                    $CONCENTRATION_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlipX], _
            [$TCS_WAIT, $iPalmWaitMs, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Concentration_OnPalmLight", 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Concentration_OnHits", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Concentration_AreHitsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Concentration_OnStudentsReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Concentration_AreFxDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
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

Func Concentration_OnPalmLight($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Concentration_PlayPalmLight()
EndFunc

Func Concentration_OnHits($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Concentration_StartHits($g_iSkillCastArg1)
EndFunc

Func Concentration_OnStudentsReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Concentration_StartTargets($g_iSkillCastArg1)
EndFunc

; Lumiere magenta au bout de la main tendue. L'emetteur decale la tete de
; +$CFG_PALMLIGHT_OFFSET_X vers la droite pour tomber sur la main : James
; retourne tend la main de l'AUTRE cote, on recule alors l'ancre de deux fois
; cet offset (meme calcul que TeachAttack_PlayPalmLight, US #785).
Func Concentration_PlayPalmLight()
    Local $iHeadX = 0
    Local $iHeadY = 0
    Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY)
    If $g_tScene[$SCENE_PROF_FLIP_X] Then
        $iHeadX -= (2 * $CFG_PALMLIGHT_OFFSET_X)
    EndIf

    Gfx_PlayAtWorld($TCS_GFX_PALM_LIGHT, $iHeadX, $iHeadY, 0, $CONCENTRATION_FX_COLOR)
EndFunc

;--- Reaction des eleves ----------------------------------------------------

Func Concentration_IsActive()
    Return ($g_iConcentrationPhase <> $CONCENTRATION_PHASE_IDLE)
EndFunc

; Step WAIT_CALL : la rafale d'impacts sur l'eleve clique est finie.
Func Concentration_AreHitsDone()
    Return ($g_iConcentrationPhase <> $CONCENTRATION_PHASE_HITS)
EndFunc

; Step WAIT_CALL : plus aucun Fx a jouer. C'est ce qui separe les deux moities
; de la sequence -- les effets d'abord, tous, puis $ATTACK_FX_TO_LOSS_MS plus
; tard le flux de perte habituel.
Func Concentration_AreFxDone()
    Return ($g_iConcentrationPhase = $CONCENTRATION_PHASE_IDLE)
EndFunc

; Vrai quand le glow magenta doit etre dessine autour de cet eleve : il clignote
; $CONCENTRATION_GLOW_BLINK_COUNT fois pendant la phase des cibles. Appelee par
; frame et par eleve (Render_GetStudentGlowKind) : le test de phase sort tout de
; suite hors sequence, et la file des cibles tient en quelques entrees.
Func Concentration_IsStudentGlowing($iIndex)
    If $g_iConcentrationPhase <> $CONCENTRATION_PHASE_TARGETS Then Return False
    If $iIndex < 0 Then Return False

    Local $iState = Int($g_fConcentrationPhaseMs / $CONCENTRATION_GLOW_BLINK_MS)
    If $iState >= ($CONCENTRATION_GLOW_BLINK_COUNT * 2) Then Return False
    If Mod($iState, 2) <> 0 Then Return False

    For $i = 0 To UBound($g_aConcentrationStudents) - 1
        If Int($g_aConcentrationStudents[$i]) = $iIndex Then Return True
    Next
    Return False
EndFunc

; Arme la rafale d'impacts sur l'eleve clique. Sans eleve valide la phase est
; sautee : les degats, eux, restent appliques.
Func Concentration_StartHits($iTargetStudent)
    Concentration_Reset()
    If Not Scene_IsSchool() Then Return
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then Return
    If Not $g_aStudents[$iTargetStudent][$STUDENT_SEATED] Then Return

    $g_iConcentrationHitStudent = $iTargetStudent
    $g_iConcentrationHitsDone = 0
    $g_iConcentrationPhase = $CONCENTRATION_PHASE_HITS
    $g_fConcentrationPhaseMs = 0
    Concentration_PlayNextHit()
EndFunc

; multiHits disperse deja ses impacts autour du point vise
; ($CFG_MULTIHITS_SPREAD_X/_Y) et les etale dans le temps : rien a regler ici.
; Aucun offset non plus, l'ancre d'un eleve est deja sa tete
; ($GFX_STUDENT_ANCHOR_OFFSET_X/_Y). Couleur laissee a la SOURCE de l'effet,
; comme partout ailleurs dans le jeu.
Func Concentration_PlayNextHit()
    Gfx_PlayAtStudent($TCS_GFX_MULTI_HITS, $g_iConcentrationHitStudent)
    $g_iConcentrationHitsDone += 1
EndFunc

; Arme la file des cibles. Elle rejoue EXACTEMENT la resolution du pipeline de
; degats -- meme groupe de tables contigu (Skills_GetContiguousTableStudents),
; puis meme ordonnancement (Skills_OrderSequencedTargets) : les eleves prennent
; leur pose dans l'ordre ou leurs points d'ennui tomberont.
Func Concentration_StartTargets($iTargetStudent)
    If Not Scene_IsSchool() Then
        Concentration_Reset()
        Return
    EndIf

    Local $aStudents[0]
    If Not Skills_GetContiguousTableStudents($iTargetStudent, $aStudents) Or UBound($aStudents) = 0 Then
        Concentration_Reset()
        Return
    EndIf
    Skills_OrderSequencedTargets($g_iSkillCastSkillId, $iTargetStudent, $aStudents)

    $g_aConcentrationStudents = $aStudents
    $g_iConcentrationStartedCount = 0
    $g_iConcentrationWriteFrame = 0
    $g_fConcentrationWriteMs = 0
    $g_iConcentrationPhase = $CONCENTRATION_PHASE_TARGETS
    $g_fConcentrationPhaseMs = 0

    ; Contours magenta cuits ici, tous d'affilee : la convolution n'a pas sa
    ; place dans la boucle de rendu, et le noyau de glow est memoise PAR COULEUR
    ; (une cuisson par-ci par-la le ferait rebasculer a chaque fois).
    For $i = 0 To UBound($g_aConcentrationStudents) - 1
        Student_EnsureConcentrationGlowBitmap(Int($g_aConcentrationStudents[$i]))
    Next

    ; L'ecriture change la pose de bras toutes les
    ; $CONCENTRATION_WRITE_FRAME_MS : on suspend le recuit des contours de glow
    ; jusqu'au retour a la normale (cf. Student_EnsureCompositeUpper).
    $g_bStudentGlowRebuildSuspended = True
    Concentration_BeginNextStudent()
EndFunc

; Duree de la phase des cibles : le temps de lancer tout le monde (un decalage
; par eleve) plus la tenue de pose du dernier, SANS jamais couper le clignotement
; du glow -- une table d'un seul eleve tiendrait sinon 800 ms pour 1500 ms de
; clignotement.
Func Concentration_GetTargetsPhaseMs()
    Local $iCount = UBound($g_aConcentrationStudents)
    If $iCount < 1 Then $iCount = 1
    Local $iStaggerMs = (($iCount - 1) * $CONCENTRATION_STAGGER_MS) + $CONCENTRATION_HOLD_MS
    Local $iBlinkMs = $CONCENTRATION_GLOW_BLINK_COUNT * 2 * $CONCENTRATION_GLOW_BLINK_MS
    Return ($iStaggerMs > $iBlinkMs ? $iStaggerMs : $iBlinkMs)
EndFunc

Func Concentration_Update()
    If $g_iConcentrationPhase = $CONCENTRATION_PHASE_IDLE Then Return
    If Not Scene_IsSchool() Then
        Concentration_Reset()
        Return
    EndIf

    $g_fConcentrationPhaseMs += $g_tEngine[$ENGINE_DELTA_MS]

    Switch $g_iConcentrationPhase
        Case $CONCENTRATION_PHASE_HITS
            ; Un anneau toutes les $CONCENTRATION_HIT_INTERVAL_MS ; la phase se
            ; termine un intervalle apres le dernier, le temps qu'il se voie.
            Local $iDue = Int($g_fConcentrationPhaseMs / $CONCENTRATION_HIT_INTERVAL_MS) + 1
            If $iDue > $CONCENTRATION_HIT_COUNT Then $iDue = $CONCENTRATION_HIT_COUNT
            While $g_iConcentrationHitsDone < $iDue
                Concentration_PlayNextHit()
            WEnd
            If $g_iConcentrationHitsDone >= $CONCENTRATION_HIT_COUNT _
                    And $g_fConcentrationPhaseMs >= ($CONCENTRATION_HIT_COUNT * $CONCENTRATION_HIT_INTERVAL_MS) Then
                $g_iConcentrationPhase = $CONCENTRATION_PHASE_IDLE
                $g_fConcentrationPhaseMs = 0
            EndIf

        Case $CONCENTRATION_PHASE_TARGETS
            Concentration_UpdateWriteFrame()
            ; Les eleves jouent leur bloc l'un apres l'autre.
            While $g_iConcentrationStartedCount < UBound($g_aConcentrationStudents) _
                    And $g_fConcentrationPhaseMs >= ($g_iConcentrationStartedCount * $CONCENTRATION_STAGGER_MS)
                Concentration_BeginNextStudent()
            WEnd
            ; Le dernier a tenu sa pose : bras et yeux rendus a l'etat de jeu,
            ; pour tous en meme temps.
            If $g_fConcentrationPhaseMs < Concentration_GetTargetsPhaseMs() Then Return
            Concentration_Reset()
    EndSwitch
EndFunc

; Avance la frame d'ecriture commune et la repose sur les eleves qui ecrivent.
; Rien n'est fait tant que la frame ne change pas : le composite haut n'est
; recuit qu'aux six changements de pose par boucle, pas a chaque frame de jeu.
Func Concentration_UpdateWriteFrame()
    If $g_iConcentrationStartedCount < 1 Then Return

    $g_fConcentrationWriteMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fConcentrationWriteMs < $CONCENTRATION_WRITE_FRAME_MS Then Return

    $g_fConcentrationWriteMs -= $CONCENTRATION_WRITE_FRAME_MS
    $g_iConcentrationWriteFrame = Mod($g_iConcentrationWriteFrame + 1, $STUDENT_ARMS_WRITE_FRAME_COUNT)

    For $i = 0 To $g_iConcentrationStartedCount - 1
        Concentration_ApplyStudentPose(Int($g_aConcentrationStudents[$i]))
    Next
EndFunc

; Regard neutre + frame d'ecriture courante. La bouche reste celle deduite de
; l'etat de jeu (-1).
Func Concentration_ApplyStudentPose($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return
    Student_SetExpression($iStudent, -1, $STUDENT_EYES_NEUTRE, $STUDENT_ARMS_WRITE_FIRST + $g_iConcentrationWriteFrame)
EndFunc

; Lance le bloc de l'eleve suivant de la file, d'un seul coup et sans attente
; entre ses quatre parties : son son, son halo sacre, son regard et sa pose
; d'ecriture. C'est le decalage d'un eleve a l'autre qui fait le rythme, pas
; l'ordre a l'interieur du bloc.
; Un eleve peut avoir quitte la classe entre l'armement de la file et son tour
; (exclusion, toilettes) : il est saute, mais compte comme lance pour ne pas
; decaler le rythme des suivants.
Func Concentration_BeginNextStudent()
    If $g_iConcentrationStartedCount >= UBound($g_aConcentrationStudents) Then Return

    Local $iStudent = Int($g_aConcentrationStudents[$g_iConcentrationStartedCount])
    $g_iConcentrationStartedCount += 1
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return

    Sound_PlaySfxPoly($CONCENTRATION_SFX, $CONCENTRATION_SFX_VOICES)
    ; L'ancre d'un eleve EST sa tete, celle qu'attend l'emetteur ; l'offset ne
    ; fait que rendre le -4 que le halo prend au source. Couleur laissee a la
    ; source : celle du halo sacre EST ce magenta.
    Gfx_PlayAtStudent($TCS_GFX_SACRED_HALO, $iStudent, 0, $CONCENTRATION_HALO_OFFSET_Y)
    Concentration_ApplyStudentPose($iStudent)
EndFunc

Func Concentration_Reset()
    ; Bras et yeux rendus a l'etat de jeu. Le recuit des contours de glow est
    ; relache AVANT : le retour a la pose normale est un changement de
    ; silhouette comme un autre, il doit recuire.
    $g_bStudentGlowRebuildSuspended = False
    For $i = 0 To UBound($g_aConcentrationStudents) - 1
        Local $iStudent = Int($g_aConcentrationStudents[$i])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
            Student_ClearExpression($iStudent)
        EndIf
    Next

    ReDim $g_aConcentrationStudents[0]
    $g_iConcentrationStartedCount = 0
    $g_iConcentrationHitStudent = -1
    $g_iConcentrationHitsDone = 0
    $g_iConcentrationWriteFrame = 0
    $g_fConcentrationWriteMs = 0
    $g_iConcentrationPhase = $CONCENTRATION_PHASE_IDLE
    $g_fConcentrationPhaseMs = 0
EndFunc

; Nouveau cours : la file vise l'ancienne classe, on la jette sans jouer.
Func Concentration_ResetForNewCourse()
    Concentration_Reset()
EndFunc
