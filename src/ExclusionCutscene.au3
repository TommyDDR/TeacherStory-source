#include-once

; Cutscene d'exclusion (US #727, remaniee US #952) : mise en scene du skill
; chouchou « Exclusion » (id 65). James marche au node ATTACK, pointe l'eleve
; (2 premieres frames de BACK_FINGER_COOL, fige la 2eme) en lancant « ::name::, tu sors ! »
; sur une rafale de vent, et une gerbe de surprise part de la tete de l'eleve.
; L'eleve sursaute (petit saut en arriere, visage effraye, « !! »), marque une
; pause d'une seconde, est reajuste a sa place, puis s'effondre : yeux fermes,
; son de debuff, visage qui tremble et pleurs. Il refait un petit saut sur place
; puis sort par la porte (StudentExclude_StartRunner, cf. la sortie deja en
; place). Les pleurs continuent jusqu'au depart.
;
; La timeline est portee par une cinematique TeacherCutscene dediee (steps
; SAY / SOUND / WAIT / CALL). Les VFX passent par le moteur de particules
; (Fx_Surprise, Fx_Cry via Gfx_PlayAtStudent) ; le deplacement fin de l'eleve
; (sauts, reajustement) et le tremblement de son visage sont animes frame par
; frame par ce module (ExclusionCutscene_Update), declenches par les wrappers
; TCS_CALL.
; L'eleve est « detache » du composite de sa table (StudentWalk_StandBeside, mode
; STANDING, table rendue vide) pour pouvoir bouger sa position monde.
; Toutes les tailles sont en px MONDE, mises a l'echelle via $WORLD_RENDER_SCALE.

;--- Constantes -------------------------------------------------------------

; Skill chouchou « Exclusion » (SaveSchema : INSERT skills id 65).
Global Const $EXCLUSION_SKILL_ID = 65

; James : 2 premieres frames de BACK_FINGER_COOL (0 -> 1), fige la 2eme.
Global Const $EXCL_FINGER_FRAME_MS = 90

; --- Pointage : replique, vent et gerbe de surprise (US #952) ---------------
Global Const $EXCL_SAY_SFX = "assets/sounds/sfx/93__SFX_windLong.wav"
Global Const $EXCL_SAY_MS = 1500
; Temps laisse a la gerbe de surprise avant que l'eleve sursaute.
Global Const $EXCL_SURPRISE_HOLD_MS = 500

; --- Saut en arriere (petite parabole) -------------------------------------
Global Const $EXCL_HOPBACK_MS = 250
Global Const $EXCL_HOPBACK_RISE = 2         ; hauteur du pic (monde)
Global Const $EXCL_HOPBACK_BACK = 2         ; recul horizontal total (monde)
Global Const $EXCL_HOPBACK_END_UP = 1       ; hauteur finale vs depart (monde)

; --- Pauses ----------------------------------------------------------------
; Temps de sideration entre le sursaut et l'effondrement (US #952).
Global Const $EXCL_PAUSE_AFTER_HOP_MS = 1000
Global Const $EXCL_PAUSE_BEFORE_HOP2_MS = 500
Global Const $EXCL_PAUSE_AFTER_HOP2_MS = 500

; --- Saut sur place --------------------------------------------------------
Global Const $EXCL_HOP_MS = 100
Global Const $EXCL_HOP_RISE = 1             ; hauteur (monde)

; --- Effondrement : pleurs et tremblement du visage (US #952) --------------
Global Const $EXCL_CRY_SFX = "assets/sounds/sfx/73__SFX_debuff03.wav"
; Fx_Cry est une gerbe d'environ 1,3 s : on la rejoue tant que l'eleve pleure,
; a la cadence des effets d'etat ($STATE_VFX_FX_INTERVAL_MS).
Global Const $EXCL_CRY_INTERVAL_MS = 1200
Global Const $EXCL_SHAKE_OFFSET_X = -1      ; 1 px vers la gauche (monde)
Global Const $EXCL_SHAKE_STEP_MS = 50       ; duree d'un mouvement
Global Const $EXCL_SHAKE_CYCLES = 8         ; 8 aller-retours = 16 pas = 800 ms

; Type de mouvement fin de l'eleve pilote par ce module.
Global Enum _
        $EXCL_MOTION_NONE = 0, _
        $EXCL_MOTION_HOPBACK, _
        $EXCL_MOTION_HOP

;--- Etat -------------------------------------------------------------------

Global $g_bExclCutsceneActive = False
Global $g_iExclSkillIndex = -1
Global $g_iExclStudent = -1
Global $g_fExclSeatX = 0
Global $g_fExclSeatY = 0
Global $g_fExclBackSign = -1

Global $g_iExclMotion = $EXCL_MOTION_NONE
Global $g_fExclMotionMs = 0

; Pleurs : relance periodique de Fx_Cry sur la tete de l'eleve.
Global $g_bExclCrying = False
Global $g_fExclCryAccMs = 0

; Tremblement du visage : horloge et pas courant (cf. _UpdateFaceShake).
Global $g_bExclShaking = False
Global $g_fExclShakeMs = 0

; Vrai apres le declenchement de la sortie : les pleurs continuent tant que
; l'eleve marche vers la porte (independamment de la fin de la cinematique).
Global $g_bExclExiting = False

;--- API --------------------------------------------------------------------

Func ExclusionCutscene_IsActive()
    Return $g_bExclCutsceneActive
EndFunc

; True pour l'eleve exclu tant qu'il est detache (debout/sauts) : son rendu doit
; alors intercaler le bureau de sa table entre son bas et son haut de corps
; (comme l'assise : derriere la table, devant la chaise). Faux des qu'il part
; vers la porte (redevient un marcheur normal).
Func ExclusionCutscene_IsDeskInterleaveStudent($iStudent)
    Return ($g_bExclCutsceneActive And $iStudent >= 0 And $iStudent = $g_iExclStudent _
            And StudentWalk_IsStanding($iStudent))
EndFunc

; True pour la table de l'eleve exclu detache : son composite ne dessine PAS son
; plateau (le bureau est redessine une seule fois dans la passe acteur, entre le
; bas et le haut du corps -- cf. ExclusionCutscene_DrawSeatDeskOver). Evite le
; double dessin du plateau (pixels semi-transparents cumules). Faux des que
; l'eleve n'est plus detache (il part vers la porte) : la table reprend son
; plateau normalement.
Func ExclusionCutscene_IsSeatTable($iTableIndex)
    If Not $g_bExclCutsceneActive Then Return False
    If $g_iExclStudent < 0 Or $g_iExclStudent >= UBound($g_aStudents) Then Return False
    If Not StudentWalk_IsStanding($g_iExclStudent) Then Return False
    Local $iTable = Scene_FindTableIndex($g_aStudents[$g_iExclStudent][$STUDENT_ROW], $g_aStudents[$g_iExclStudent][$STUDENT_COL])
    Return ($iTable >= 0 And $iTable = $iTableIndex)
EndFunc

; Redessine le plateau (bureau) puis le sac de la table de l'eleve exclu,
; par-dessus son bas de corps deja dessine : le bas passe ainsi DERRIERE le
; bureau (le haut, dessine ensuite, reste devant). Le sac reste a sa place au
; bureau (il ne suit pas l'eleve). Meme ordre que le composite d'assise
; (Render_DrawTableGroupDirect : chaise -> bas -> plateau -> sac -> haut).
Func ExclusionCutscene_DrawSeatDeskOver($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    Local $iTable = Scene_FindTableIndex($g_aStudents[$iStudent][$STUDENT_ROW], $g_aStudents[$iStudent][$STUDENT_COL])
    If $iTable < 0 Then Return
    Local $iTableX = Scene_GetTableWorldX($iTable)
    Local $iTableY = Scene_GetTableWorldY($iTable)
    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Render_DrawTableTopForStudent($hGfx, Render_GetClassroomTableAsset(), $iTableX, $iTableY - 1, -1, False)
    Render_DrawStudentBagToGraphics($hGfx, $iTableX + 17, $iTableY + 9, $iStudent)
EndFunc

; Tente de lancer la cinematique d'exclusion a la place de la mise en scene
; generique (SkillCast). Retourne True si elle a demarre (l'appelant ne doit
; alors PAS appliquer l'effet ni passer par SkillCast). No-op (False) si ce
; n'est pas le skill Exclusion, hors ecole, ou si une animation tourne deja :
; l'appelant retombe alors sur le circuit normal (repli #727).
Func ExclusionCutscene_TryStart($iSkillIndex, $iSkillId, $iTargetStudent)
    If Int($iSkillId) <> $EXCLUSION_SKILL_ID Then Return False
    If Not Scene_IsSchool() Then Return False
    If $g_bExclCutsceneActive Then Return False
    If Teacher_HasSpecialAnimation() Then Return False
    If $iTargetStudent < 0 Or $iTargetStudent >= UBound($g_aStudents) Then Return False
    If Not State_IsStudentActive($iTargetStudent) Then Return False

    $g_iExclSkillIndex = $iSkillIndex
    $g_iExclStudent = $iTargetStudent
    $g_iExclMotion = $EXCL_MOTION_NONE
    $g_fExclMotionMs = 0
    $g_bExclCrying = False
    $g_fExclCryAccMs = 0
    $g_bExclShaking = False
    $g_fExclShakeMs = 0
    $g_bExclCutsceneActive = True

    ; La selection HUD est soldee des le clic (comme SkillCast) : elle resterait
    ; sinon surlignee pendant tout l'aller-retour de James.
    Hud_ClearSelection()

    Local $bFlip = SkillCast_ShouldFlipTowardStudent($iTargetStudent)
    Local $aSteps = ExclusionCutscene_BuildSteps($bFlip)
    TeacherCutscene_Start($aSteps, "ExclusionCutscene_OnCutsceneEnd")
    Return True
EndFunc

Func ExclusionCutscene_BuildSteps($bFlip)
    ; La replique part en meme temps que le doigt et n'attend pas : la bulle vit
    ; sur les steps suivants (col 3 = 1, asynchrone), le temps que l'eleve
    ; sursaute.
    Local $sSayLine = L10n_Get("T_ExcludeStudent", __L10n_P("name", Render_GetStudentFirstName($g_iExclStudent)))
    Local $aSteps[21][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlip, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_BACK_FINGER_COOL, 0, 1, $EXCL_FINGER_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlip], _
            [$TCS_CALL, "ExclusionCutscene_CbApply", 0, 0, 0, 0, 0, 0], _
            [$TCS_SAY, $sSayLine, $EXCL_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $EXCL_SAY_SFX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ExclusionCutscene_CbBeginSurprise", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXCL_SURPRISE_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ExclusionCutscene_CbBeginHopBack", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXCL_HOPBACK_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXCL_PAUSE_AFTER_HOP_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ExclusionCutscene_CbReadjust", 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ExclusionCutscene_CbBeginCry", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXCL_PAUSE_BEFORE_HOP2_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ExclusionCutscene_CbBeginHop", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXCL_HOP_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXCL_PAUSE_AFTER_HOP2_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ExclusionCutscene_CbBeginExit", 0, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func ExclusionCutscene_OnCutsceneEnd()
    $g_bExclCutsceneActive = False
    $g_iExclMotion = $EXCL_MOTION_NONE
    ; NB : on ne coupe PAS les pleurs ici. La cinematique se termine quand James
    ; est reparti au tableau, mais l'eleve marche encore vers la porte : les
    ; pleurs continuent jusqu'a sa disparition (gere dans ExclusionCutscene_Update).
    ; De retour au tableau : Teacher_StopSpecialAnimation retombe sur WRITE.
    Teacher_StopSpecialAnimation()
EndFunc

;--- Wrappers TCS_CALL ------------------------------------------------------

; Applique reellement l'effet (meme circuit que SkillCast_ApplyPending) : le
; skill met $STUDENT_EXCLUDED a 1 et, comme la cinematique est active,
; Skills_HandleExcludeStudent detache l'eleve (StudentWalk_StandBeside) au lieu
; de lancer sa sortie tout de suite.
Func ExclusionCutscene_CbApply($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bExclCutsceneActive Then Return
    If Skills_ApplySkillByIndex($g_iExclSkillIndex, $g_iExclStudent) Then
        Skills_FinalizeAppliedSkillByIndex($g_iExclSkillIndex)
    EndIf
EndFunc

; Detache l'eleve cible de sa table et memorise sa place d'origine. Appele par
; Skills_HandleExcludeStudent quand la cinematique est active.
Func ExclusionCutscene_DetachTarget()
    Local $iStudent = $g_iExclStudent
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    $g_fExclSeatX = Number($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    $g_fExclSeatY = Number($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    ; Mode STANDING (table rendue vide, corps dessine en direct) : on pilotera
    ; ensuite sa position monde pour les sauts.
    StudentWalk_StandBeside($iStudent, 0, 0)
EndFunc

; Gerbe de surprise sur la tete de l'eleve, au moment ou James le pointe. Elle a
; remplace l'eventail de traits de la premiere version (US #952) ; le module
; StudentHeadTraits reste en place, l'objet recu en classe l'utilise toujours.
Func ExclusionCutscene_CbBeginSurprise($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Gfx_PlayAtStudent($TCS_GFX_SURPRISE, $g_iExclStudent)
EndFunc

Func ExclusionCutscene_CbBeginHopBack($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Sursaut : visage effraye et cri, poses avec le saut (US #952).
    Student_SetExpression($g_iExclStudent, $STUDENT_MOUTH_EFFRAYE, $STUDENT_EYES_ETONNE, -1)
    StudentSay_Show($g_iExclStudent, L10n_Get("S_Shock"))
    ; Recule a l'oppose de la porte (l'eleve « recule » loin de la sortie).
    Local $fDoorX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR)
    $g_fExclBackSign = ($g_fExclSeatX < $fDoorX) ? -1 : 1
    $g_iExclMotion = $EXCL_MOTION_HOPBACK
    $g_fExclMotionMs = 0
EndFunc

Func ExclusionCutscene_CbReadjust($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ExclusionCutscene_SnapToSeat()
    $g_iExclMotion = $EXCL_MOTION_NONE
EndFunc

; Effondrement (US #952) : l'eleve ferme les yeux, garde sa bouche effrayee, et
; son visage se met a trembler pendant qu'il pleure.
; $STUDENT_EYES_ASLEEP est la colonne des yeux fermes : elle sert ici aussi, il
; n'y a pas deux colonnes de yeux fermes dans la feuille.
Func ExclusionCutscene_CbBeginCry($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Student_SetExpression($g_iExclStudent, $STUDENT_MOUTH_EFFRAYE, $STUDENT_EYES_ASLEEP, -1)
    Sound_PlaySfx($EXCL_CRY_SFX)
    $g_bExclShaking = True
    $g_fExclShakeMs = 0
    $g_bExclCrying = True
    ; Premiere gerbe de larmes des le prochain Update.
    $g_fExclCryAccMs = $EXCL_CRY_INTERVAL_MS
EndFunc

Func ExclusionCutscene_CbBeginHop($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iExclMotion = $EXCL_MOTION_HOP
    $g_fExclMotionMs = 0
EndFunc

; Dernier temps : l'eleve part pour de bon (marche vers la porte, porte, fondu,
; siege libere : cf. StudentExclude_StartRunner). On garde $g_iExclStudent et
; $g_bExclCrying : les pleurs continuent d'etre emis depuis sa tete pendant la
; marche vers la porte ; ExclusionCutscene_Update les coupe a sa disparition.
Func ExclusionCutscene_CbBeginExit($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iExclMotion = $EXCL_MOTION_NONE
    If $g_iExclStudent < 0 Then Return
    $g_bExclExiting = True
    StudentExclude_StartRunner($g_iExclStudent)
    If Not StudentWalk_IsWalking($g_iExclStudent) Then
        $g_aStudents[$g_iExclStudent][$STUDENT_SEATED] = False
    EndIf
EndFunc

;--- Mise a jour ------------------------------------------------------------

Func ExclusionCutscene_SnapToSeat()
    If $g_iExclStudent < 0 Or $g_iExclStudent >= UBound($g_aStudents) Then Return
    $g_aStudents[$g_iExclStudent][$STUDENT_WORLD_X] = $g_fExclSeatX
    $g_aStudents[$g_iExclStudent][$STUDENT_WORLD_Y] = $g_fExclSeatY
EndFunc

; Appele chaque frame en classe (meme quand la cinematique n'est plus active : les
; pleurs et le tremblement debordent volontairement sur la marche vers la porte).
Func ExclusionCutscene_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $fDeltaMs <= 0 Then Return

    ExclusionCutscene_UpdateStudentMotion($fDeltaMs)
    ExclusionCutscene_UpdateFaceShake($fDeltaMs)
    ExclusionCutscene_UpdateCry($fDeltaMs)

    ; Sortie terminee (l'eleve a atteint la porte et a disparu en fondu : son
    ; marcheur a ete retire) : on coupe les pleurs et on cesse de le suivre. Son
    ; visage est rendu a son etat de jeu : sa place sera reprise par un autre
    ; eleve au cours suivant, elle ne doit rien garder de l'exclusion.
    If $g_bExclExiting And $g_iExclStudent >= 0 And Not StudentWalk_IsWalking($g_iExclStudent) Then
        Student_ClearExpression($g_iExclStudent)
        Student_SetFaceShakeX($g_iExclStudent, 0)
        $g_bExclShaking = False
        $g_bExclCrying = False
        $g_bExclExiting = False
        $g_iExclStudent = -1
    EndIf
EndFunc

Func ExclusionCutscene_UpdateStudentMotion($fDeltaMs)
    If $g_iExclMotion = $EXCL_MOTION_NONE Then Return
    If $g_iExclStudent < 0 Or $g_iExclStudent >= UBound($g_aStudents) Then Return

    $g_fExclMotionMs += $fDeltaMs
    Local $iDurMs = ($g_iExclMotion = $EXCL_MOTION_HOPBACK) ? $EXCL_HOPBACK_MS : $EXCL_HOP_MS
    Local $fP = $g_fExclMotionMs / $iDurMs
    If $fP > 1 Then $fP = 1

    Local $fDx = 0
    Local $fDy = 0
    If $g_iExclMotion = $EXCL_MOTION_HOPBACK Then
        ; Parabole : pic a -RISE au milieu, fin a -END_UP ; recul horizontal lineaire.
        Local $fArc = 1 - ((2 * $fP) - 1) * ((2 * $fP) - 1)
        $fDy = -($EXCL_HOPBACK_RISE * $fArc) - ($EXCL_HOPBACK_END_UP * $fP)
        $fDx = $g_fExclBackSign * $EXCL_HOPBACK_BACK * $fP
    Else
        ; Saut sur place : simple aller-retour vertical.
        $fDy = -($EXCL_HOP_RISE * (4 * $fP * (1 - $fP)))
    EndIf

    $g_aStudents[$g_iExclStudent][$STUDENT_WORLD_X] = $g_fExclSeatX + $fDx
    $g_aStudents[$g_iExclStudent][$STUDENT_WORLD_Y] = $g_fExclSeatY + $fDy

    If $fP >= 1 Then
        ; Saut sur place : retour exact au siege. Saut en arriere : reste a sa
        ; position finale (recule + 1px plus haut) jusqu'au reajustement explicite.
        If $g_iExclMotion = $EXCL_MOTION_HOP Then
            ExclusionCutscene_SnapToSeat()
        EndIf
        $g_iExclMotion = $EXCL_MOTION_NONE
    EndIf
EndFunc

; Pleurs (US #952) : Fx_Cry est une gerbe d'environ 1,3 s, on la rejoue tant que
; l'eleve pleure. Elle est reancree sur sa tete a chaque relance, les larmes le
; suivent donc pendant sa marche vers la porte (les particules maison de la
; premiere version restaient sur place).
Func ExclusionCutscene_UpdateCry($fDeltaMs)
    If Not $g_bExclCrying Or $g_iExclStudent < 0 Then Return
    $g_fExclCryAccMs += $fDeltaMs
    If $g_fExclCryAccMs < $EXCL_CRY_INTERVAL_MS Then Return
    $g_fExclCryAccMs = 0
    Gfx_PlayAtStudent($TCS_GFX_CRY, $g_iExclStudent)
EndFunc

; Tremblement du visage (US #952) : les yeux et la bouche glissent d'1 px vers la
; gauche puis reviennent a leur place, $EXCL_SHAKE_CYCLES fois. Un pas dure
; $EXCL_SHAKE_STEP_MS : les pas pairs sont decales, les impairs a la place. La
; tete, elle, ne bouge pas (cf. Student_SetFaceShakeX).
Func ExclusionCutscene_UpdateFaceShake($fDeltaMs)
    If Not $g_bExclShaking Then Return
    If $g_iExclStudent < 0 Then
        $g_bExclShaking = False
        Return
    EndIf

    $g_fExclShakeMs += $fDeltaMs
    Local $iStep = Int($g_fExclShakeMs / $EXCL_SHAKE_STEP_MS)
    If $iStep >= $EXCL_SHAKE_CYCLES * 2 Then
        $g_bExclShaking = False
        Student_SetFaceShakeX($g_iExclStudent, 0)
        Return
    EndIf
    Student_SetFaceShakeX($g_iExclStudent, (Mod($iStep, 2) = 0) ? $EXCL_SHAKE_OFFSET_X : 0)
EndFunc
