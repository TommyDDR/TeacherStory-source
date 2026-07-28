#include-once

; Cutscene d'exclusion (US #727) : mise en scene du skill chouchou « Exclusion »
; (id 65). James marche au node ATTACK, pointe l'eleve (2 premieres frames de
; FINGER, fige la 2eme), 6 traits jaillissent en eventail au-dessus de la tete,
; l'eleve fait un petit saut en arriere, marque une pause, est reajuste a sa
; place, se met a pleurer (particules paraboliques asynchrones), refait un petit
; saut sur place, puis sort par la porte (StudentExclude_StartRunner, cf. la
; sortie deja en place). Les pleurs continuent jusqu'au depart.
;
; La timeline est portee par une cinematique TeacherCutscene dediee (steps
; WAIT / CALL). Les VFX (traits, pleurs) et le deplacement fin de l'eleve
; (sauts, reajustement) sont anismes frame par frame par ce module
; (ExclusionCutscene_Update / _Draw), declenches par les wrappers TCS_CALL.
; L'eleve est « detache » du composite de sa table (StudentWalk_StandBeside, mode
; STANDING, table rendue vide) pour pouvoir bouger sa position monde.
; Toutes les tailles sont en px MONDE, mises a l'echelle via $WORLD_RENDER_SCALE.

;--- Constantes -------------------------------------------------------------

; Skill chouchou « Exclusion » (SaveSchema : INSERT skills id 65).
Global Const $EXCLUSION_SKILL_ID = 65

Global Const $EXCL_PI = 3.14159265358979

; James : 2 premieres frames de FINGER (0 -> 1), fige la 2eme.
Global Const $EXCL_FINGER_FRAME_MS = 90

; --- Traits autour de la tete (eventail sur le haut du cercle) --------------
; 6 traits a 36deg, symetriques autour de la verticale haute : offsets depuis le
; haut = -90, -54, -18, +18, +54, +90 degres (offset(k) = -90 + k*36).
Global Const $EXCL_TRAIT_COUNT = 6
Global Const $EXCL_TRAIT_STEP_DEG = 36
Global Const $EXCL_TRAIT_LEN = 3            ; longueur monde du trait
Global Const $EXCL_TRAIT_WIDTH = 1          ; largeur monde du trait
Global Const $EXCL_TRAIT_START_DIST = 8     ; distance de depart au centre (monde)
Global Const $EXCL_TRAIT_TRAVEL = 3         ; deplacement vers l'exterieur (monde)
Global Const $EXCL_TRAIT_MOVE_MS = 400
Global Const $EXCL_TRAIT_FADE_MS = 100
Global Const $EXCL_TRAIT_RGB = 0x00FFFFFF   ; 0xFFFFFF (canal alpha ajoute au rendu)

; --- Saut en arriere (petite parabole) -------------------------------------
Global Const $EXCL_HOPBACK_MS = 250
Global Const $EXCL_HOPBACK_RISE = 2         ; hauteur du pic (monde)
Global Const $EXCL_HOPBACK_BACK = 2         ; recul horizontal total (monde)
Global Const $EXCL_HOPBACK_END_UP = 1       ; hauteur finale vs depart (monde)

; --- Pauses ----------------------------------------------------------------
Global Const $EXCL_PAUSE_AFTER_HOP_MS = 500
Global Const $EXCL_PAUSE_BEFORE_HOP2_MS = 500
Global Const $EXCL_PAUSE_AFTER_HOP2_MS = 500

; --- Saut sur place --------------------------------------------------------
Global Const $EXCL_HOP_MS = 100
Global Const $EXCL_HOP_RISE = 1             ; hauteur (monde)

; --- Pleurs (particules paraboliques) --------------------------------------
Global Const $EXCL_TEAR_RGB = 0x00D0D0D0    ; 0xD0D0D0
Global Const $EXCL_TEAR_SIZE = 1            ; taille monde de la particule
Global Const $EXCL_TEAR_LIFE_MS = 750       ; duree de vie d'une particule
Global Const $EXCL_TEAR_EMIT_MS = 40        ; intervalle d'emission
Global Const $EXCL_TEAR_ANGLE_MIN_DEG = 30  ; direction (depuis l'horizontale)
Global Const $EXCL_TEAR_ANGLE_MAX_DEG = 80
Global Const $EXCL_TEAR_POWER_MIN = 30      ; vitesse initiale (px monde / s)
Global Const $EXCL_TEAR_POWER_MAX = 70
Global Const $EXCL_TEAR_GRAVITY = 150       ; acceleration (px monde / s^2)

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

; Traits : [offset_rad, elapsed_ms]. Actifs tant que UBound > 0.
Global $g_aExclTraits[0][2]

; Pleurs (espace ECRAN, camera de classe fixe -> fixes au monde apres spawn) :
; [x, y, vx, vy, elapsed_ms] (vitesses en px ecran / s).
Global $g_aExclTears[0][5]
Global $g_bExclCrying = False
Global $g_fExclTearEmitAcc = 0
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
    $g_fExclTearEmitAcc = 0
    ReDim $g_aExclTraits[0][2]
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
    Local $aSteps[18][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlip, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FINGER, 0, 1, $EXCL_FINGER_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, $bFlip], _
            [$TCS_CALL, "ExclusionCutscene_CbApply", 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "ExclusionCutscene_CbBeginTraits", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $EXCL_TRAIT_MOVE_MS + $EXCL_TRAIT_FADE_MS, 0, 0, 0, 0, 0, 0], _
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

Func ExclusionCutscene_CbBeginTraits($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ReDim $g_aExclTraits[$EXCL_TRAIT_COUNT][2]
    For $k = 0 To $EXCL_TRAIT_COUNT - 1
        Local $fOffsetDeg = -90 + ($k * $EXCL_TRAIT_STEP_DEG)
        $g_aExclTraits[$k][0] = $fOffsetDeg * $EXCL_PI / 180
        $g_aExclTraits[$k][1] = 0
    Next
EndFunc

Func ExclusionCutscene_CbBeginHopBack($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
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

Func ExclusionCutscene_CbBeginCry($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bExclCrying = True
    ; Emet une premiere particule des le prochain Update.
    $g_fExclTearEmitAcc = $EXCL_TEAR_EMIT_MS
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

; Appele chaque frame en classe (meme quand la cinematique n'est plus active, le
; temps que les pleurs deja emis finissent leur vie).
Func ExclusionCutscene_Update()
    Local $fDeltaMs = $g_tEngine[$ENGINE_DELTA_MS]
    If $fDeltaMs <= 0 Then Return

    ExclusionCutscene_UpdateStudentMotion($fDeltaMs)
    ExclusionCutscene_UpdateTraits($fDeltaMs)
    ExclusionCutscene_UpdateTears($fDeltaMs)

    ; Sortie terminee (l'eleve a atteint la porte et a disparu en fondu : son
    ; marcheur a ete retire) : on coupe les pleurs et on cesse de le suivre.
    If $g_bExclExiting And $g_iExclStudent >= 0 And Not StudentWalk_IsWalking($g_iExclStudent) Then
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

Func ExclusionCutscene_UpdateTraits($fDeltaMs)
    Local $iCount = UBound($g_aExclTraits)
    If $iCount = 0 Then Return

    Local $iLifeMs = $EXCL_TRAIT_MOVE_MS + $EXCL_TRAIT_FADE_MS
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_aExclTraits[$i][1] + $fDeltaMs
        If $fElapsed >= $iLifeMs Then ContinueLoop
        $g_aExclTraits[$i][1] = $fElapsed
        If $iWrite <> $i Then
            $g_aExclTraits[$iWrite][0] = $g_aExclTraits[$i][0]
            $g_aExclTraits[$iWrite][1] = $g_aExclTraits[$i][1]
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aExclTraits[$iWrite][2]
EndFunc

Func ExclusionCutscene_UpdateTears($fDeltaMs)
    ; Emission tant que l'eleve pleure et qu'il est encore pilote.
    If $g_bExclCrying And $g_iExclStudent >= 0 Then
        $g_fExclTearEmitAcc += $fDeltaMs
        While $g_fExclTearEmitAcc >= $EXCL_TEAR_EMIT_MS
            $g_fExclTearEmitAcc -= $EXCL_TEAR_EMIT_MS
            ExclusionCutscene_SpawnTear()
        WEnd
    EndIf

    Local $iCount = UBound($g_aExclTears)
    If $iCount = 0 Then Return

    Local $fDt = $fDeltaMs / 1000
    Local $fGravity = $EXCL_TEAR_GRAVITY * $WORLD_RENDER_SCALE
    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_aExclTears[$i][4] + $fDeltaMs
        If $fElapsed >= $EXCL_TEAR_LIFE_MS Then ContinueLoop

        ; Integration d'Euler : la particule vit sa vie a l'endroit ou elle est
        ; apparue (position ecran memorisee, independante de l'eleve).
        Local $fVx = $g_aExclTears[$i][2]
        Local $fVy = $g_aExclTears[$i][3]
        Local $fX = $g_aExclTears[$i][0] + ($fVx * $fDt)
        Local $fY = $g_aExclTears[$i][1] + ($fVy * $fDt)
        $fVy += $fGravity * $fDt

        $g_aExclTears[$iWrite][0] = $fX
        $g_aExclTears[$iWrite][1] = $fY
        $g_aExclTears[$iWrite][2] = $fVx
        $g_aExclTears[$iWrite][3] = $fVy
        $g_aExclTears[$iWrite][4] = $fElapsed
        $iWrite += 1
    Next
    ReDim $g_aExclTears[$iWrite][5]
EndFunc

Func ExclusionCutscene_SpawnTear()
    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Student_GetHeadScreenPoint($g_iExclStudent, $iHeadX, $iHeadY) Then Return

    Local $fAngle = Random($EXCL_TEAR_ANGLE_MIN_DEG, $EXCL_TEAR_ANGLE_MAX_DEG) * $EXCL_PI / 180
    Local $fPower = Random($EXCL_TEAR_POWER_MIN, $EXCL_TEAR_POWER_MAX)
    Local $fSide = (Random(0, 1, 1) = 0) ? -1 : 1
    ; Vitesses en px ecran / s (jet vers le haut, ecran Y vers le bas).
    Local $fVx = $fSide * $fPower * Cos($fAngle) * $WORLD_RENDER_SCALE
    Local $fVy = -$fPower * Sin($fAngle) * $WORLD_RENDER_SCALE

    Local $iBase = UBound($g_aExclTears)
    ReDim $g_aExclTears[$iBase + 1][5]
    $g_aExclTears[$iBase][0] = $iHeadX
    $g_aExclTears[$iBase][1] = $iHeadY
    $g_aExclTears[$iBase][2] = $fVx
    $g_aExclTears[$iBase][3] = $fVy
    $g_aExclTears[$iBase][4] = 0
EndFunc

;--- Rendu ------------------------------------------------------------------

Func ExclusionCutscene_Draw()
    ExclusionCutscene_DrawTraits()
    ExclusionCutscene_DrawTears()
EndFunc

Func ExclusionCutscene_DrawTraits()
    Local $iCount = UBound($g_aExclTraits)
    If $iCount = 0 Then Return
    If $g_iExclStudent < 0 Then Return

    Local $iCenterX = 0
    Local $iCenterY = 0
    If Not Student_GetHeadScreenPoint($g_iExclStudent, $iCenterX, $iCenterY) Then Return

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iWidth = Render_ScaledSize($EXCL_TRAIT_WIDTH)
    If $iWidth < 1 Then $iWidth = 1
    Local $fHalfLen = ($EXCL_TRAIT_LEN * $WORLD_RENDER_SCALE) / 2

    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_aExclTraits[$i][1]
        Local $fProgress = $fElapsed / $EXCL_TRAIT_MOVE_MS
        If $fProgress > 1 Then $fProgress = 1
        Local $fAlpha = 1
        If $fElapsed > $EXCL_TRAIT_MOVE_MS Then
            $fAlpha = 1 - (($fElapsed - $EXCL_TRAIT_MOVE_MS) / $EXCL_TRAIT_FADE_MS)
        EndIf
        If $fAlpha <= 0 Then ContinueLoop

        ; Direction radiale : verticale haute (0,-1) tournee de l'offset memorise.
        Local $fOffset = $g_aExclTraits[$i][0]
        Local $fDirX = Sin($fOffset)
        Local $fDirY = -Cos($fOffset)

        Local $fDistWorld = $EXCL_TRAIT_START_DIST + ($EXCL_TRAIT_TRAVEL * $fProgress)
        Local $fDistScreen = $fDistWorld * $WORLD_RENDER_SCALE
        Local $fPosX = $iCenterX + ($fDirX * $fDistScreen)
        Local $fPosY = $iCenterY + ($fDirY * $fDistScreen)

        Local $iX1 = Int($fPosX - ($fDirX * $fHalfLen))
        Local $iY1 = Int($fPosY - ($fDirY * $fHalfLen))
        Local $iX2 = Int($fPosX + ($fDirX * $fHalfLen))
        Local $iY2 = Int($fPosY + ($fDirY * $fHalfLen))

        Local $iA = Int(255 * $fAlpha)
        Local $hPen = _GDIPlus_PenCreate(BitOR(BitShift($iA, -24), $EXCL_TRAIT_RGB), $iWidth)
        _GDIPlus_GraphicsDrawLine($hGfx, $iX1, $iY1, $iX2, $iY2, $hPen)
        _GDIPlus_PenDispose($hPen)
    Next
EndFunc

Func ExclusionCutscene_DrawTears()
    Local $iCount = UBound($g_aExclTears)
    If $iCount = 0 Then Return

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iSize = Render_ScaledSize($EXCL_TEAR_SIZE)
    If $iSize < 1 Then $iSize = 1
    Local $iColor = BitOR(0xFF000000, $EXCL_TEAR_RGB)

    For $i = 0 To $iCount - 1
        Local $iX = Int($g_aExclTears[$i][0])
        Local $iY = Int($g_aExclTears[$i][1])
        Local $hBrush = Render_CreateSolidBrush($iColor)
        _GDIPlus_GraphicsFillRect($hGfx, $iX, $iY, $iSize, $iSize, $hBrush)
        _GDIPlus_BrushDispose($hBrush)
    Next
EndFunc
