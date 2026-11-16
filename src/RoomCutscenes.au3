#include-once

Global Const $FADE_MS = 800
Global Const $FADE_COLOR = 0x2B1E41

Global $g_bRoomCutsceneCameraActive = False
Global $g_iRoomCutsceneCameraTargetX = 0
Global $g_iRoomCutsceneCameraTargetY = 0
Global $g_iRoomCutsceneCameraStartX = 0
Global $g_iRoomCutsceneCameraStartY = 0
Global $g_iRoomCutsceneCameraDurationMs = 0
Global $g_hRoomCutsceneCameraTimer = 0

; Cinematiques scriptees pour les actions de scene "room" (staff_room et
; home). Chaque action publique remplace l'ancienne logique deroulante codee
; dans Teacher_UpdateSpecialAnimation par un appel a TeacherCutscene_Start
; avec une sequence definie ici.
;
; REST/CORRECT/SHARE_EXPERIENCE sont generiques :
; Room_Start*Cutscene($iSceneType, ...) partage le meme code entre staff_room
; et home, parametre uniquement par le scene_type et les nodes specifiques.
;
; GO_TO_CLASS reste staff-only (logique de porte specifique). GO_TO_BED
; est home-only (sequence interrupteur + saut + lit + sprite override).
;
; Les wrappers TCS_CALL (Room_RestEffect, Room_CorrectEffect, etc.)
; acceptent 4 arguments par defaut et delegent aux fonctions metier
; existantes (Scene_AdjustProfHp, Teacher_StartCorrectCopiesGrades,
; Teacher_AddExperience...).
;
; PILL et SPONGE restent natives : leur rendu (anim frame-perfect,
; sprite volant) est trop couple a $g_iTeacherSpecialAnim pour etre
; converti dans le scope de cette US. DRINK reste egalement nativement
; geree comme prevu par le moteur.

; Wrapper TCS_CALL : avance la phase d'action visible par le rendu (les
; hooks RenderStaffRoom et RenderTeacher s'appuient sur SCENE_PROF_ACTION_PHASE
; pour declencher des effets graphiques contextuels comme la chaise repoussee
; ou l'ecran d'ordi animes). Scene-agnostique : utilise par staff_room et home.
Func Room_SetActionPhase($iPhase = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $iPhase
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = TimerInit()
EndFunc

Func Room_ResetShareChairAnimation($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = -1
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_NONE
    $g_hShareChairAnimTimer = 0
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_StartShareChairPush($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_PUSHING
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_StartShareChairReturn($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_RETURNING_TO_COMPUTER
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_StartShareChairExitPush($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_REPUSHING
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_StartShareChairReturnToBase($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_RETURNING_TO_BASE
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_ResetShareChairDrawOrder($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairDrawOrderSceneType = -1
    $g_iShareChairDrawOrderState = $SHARE_CHAIR_DRAW_ORDER_NORMAL
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_SetTeacherBehindShareChair($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairDrawOrderSceneType = Int($iSceneType)
    $g_iShareChairDrawOrderState = $SHARE_CHAIR_DRAW_ORDER_TEACHER_BEHIND
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_IsTeacherBehindShareChairForScene($iSceneType)
    Return ($g_iShareChairDrawOrderSceneType = $iSceneType And _
            $g_iShareChairDrawOrderState = $SHARE_CHAIR_DRAW_ORDER_TEACHER_BEHIND)
EndFunc

; Pendant la phase de boucle de la correction, James passe par-dessus la table.
Func Room_SetCorrectOverTable($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bCorrectCopiesOverTable = True
EndFunc

Func Room_ResetCorrectOverTable($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bCorrectCopiesOverTable = False
EndFunc

Func Room_IsShareChairVisualStateDirty()
    Return $g_bShareChairVisualStateDirty
EndFunc

Func Room_ClearShareChairVisualStateDirty()
    $g_bShareChairVisualStateDirty = False
EndFunc

Func Room_GetShareChairAnimationState($iSceneType, ByRef $iAnimState, ByRef $fProgress)
    $iAnimState = $SHARE_CHAIR_ANIM_NONE
    $fProgress = 0.0

    If $g_iShareChairSceneType <> $iSceneType Then
        Return False
    EndIf

    $iAnimState = $g_iShareChairAnimState
    Switch $g_iShareChairAnimState
        Case $SHARE_CHAIR_ANIM_PUSHING
            If $g_hShareChairAnimTimer = 0 Then
                $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_PUSHED
                $iAnimState = $SHARE_CHAIR_ANIM_PUSHED
                $fProgress = 1.0
                Return True
            EndIf
            $fProgress = TimerDiff($g_hShareChairAnimTimer) / $SHARE_CHAIR_ANIM_DURATION_MS
            If $fProgress >= 1.0 Then
                $fProgress = 1.0
                $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_PUSHED
                $iAnimState = $SHARE_CHAIR_ANIM_PUSHED
            EndIf
            Return True

        Case $SHARE_CHAIR_ANIM_PUSHED
            $fProgress = 1.0
            Return True

        Case $SHARE_CHAIR_ANIM_RETURNING_TO_COMPUTER
            If $g_hShareChairAnimTimer = 0 Then
                Room_ResetShareChairAnimation()
                Return False
            EndIf
            $fProgress = TimerDiff($g_hShareChairAnimTimer) / $SHARE_CHAIR_ANIM_DURATION_MS
            If $fProgress >= 1.0 Then
                $fProgress = 1.0
                $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_NONE
                $iAnimState = $SHARE_CHAIR_ANIM_NONE
                $g_bShareChairVisualStateDirty = True
                Return False
            EndIf
            Return True

        Case $SHARE_CHAIR_ANIM_REPUSHING
            If $g_hShareChairAnimTimer = 0 Then
                $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_PUSHED
                $iAnimState = $SHARE_CHAIR_ANIM_PUSHED
                $fProgress = 1.0
                Return True
            EndIf
            $fProgress = TimerDiff($g_hShareChairAnimTimer) / $SHARE_CHAIR_ANIM_DURATION_MS
            If $fProgress >= 1.0 Then
                $fProgress = 1.0
                $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_PUSHED
                $iAnimState = $SHARE_CHAIR_ANIM_PUSHED
            EndIf
            Return True

        Case $SHARE_CHAIR_ANIM_RETURNING_TO_BASE
            If $g_hShareChairAnimTimer = 0 Then
                Room_ResetShareChairAnimation()
                Return False
            EndIf
            $fProgress = TimerDiff($g_hShareChairAnimTimer) / $SHARE_CHAIR_ANIM_DURATION_MS
            If $fProgress >= 1.0 Then
                Room_ResetShareChairAnimation()
                Return False
            EndIf
            Return True
    EndSwitch

    Return False
EndFunc

Func Room_IsShareChairAnimationActiveForScene($iSceneType)
    Local $iAnimState = $SHARE_CHAIR_ANIM_NONE
    Local $fProgress = 0.0
    Return Room_GetShareChairAnimationState($iSceneType, $iAnimState, $fProgress)
EndFunc

;--- REST (generique staff_room + home) -------------------------------------

; Demarre la cutscene REST sur la scene donnee, vers le node de canape donne.
; Comportement identique entre staff_room et home : marche jusqu'au canape,
; effet (heal HP, eventuellement arret maladie), face avant, anim RELAX
; pendant le repos, puis descente du canape vers le node REST_EXIT.
; Deroule : James s'installe (RELAX) et se repose toute la duree du repos
; ($TEACHER_REST_DURATION_MS) via un TCS_WAIT, prof_resting arme pendant ce
; laps (pose RELAX + pas de drain de vie au HUD). A la fin du repos il DESCEND
; du canape : on desarme prof_resting AVANT de repartir, sinon
; Teacher_StopSpecialAnimation (appele par Room_OnRestEnd) reforcerait RELAX
; puisque prof_resting serait encore arme, et James commenterait assis. Il
; marche jusqu'a REST_EXIT ($iArg3 = exit_node), donc c'est seulement une fois
; descendu et debout que Room_OnRestEnd enchaine la transition pyjama et son
; TCS_SAY de fin de journee (prononce debout, hors du canape).
Func Room_BuildRestCutscene($iSceneType = 0, $iCouchNode = 0, $iArg3 = 0, $iArg4 = 0)
    Local $aSteps[9][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $iSceneType, $iCouchNode, 0, 0, 0], _
            [$TCS_CALL, "Room_RestEffect", 0, 0, 0, 0], _
            [$TCS_FACE, 0, 1, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_RELAX, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "prof_resting", 1, 0, 0, 0], _
            [$TCS_WAIT, $TEACHER_REST_DURATION_MS, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "prof_resting", 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iArg3, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func Room_StartRestCutscene($iSceneType, $iCouchNode, $iExitNode)
    Local $aSteps = Room_BuildRestCutscene($iSceneType, $iCouchNode, $iExitNode)
    TeacherCutscene_Start($aSteps, "Room_OnRestEnd")
EndFunc

Func Room_OnRestEnd()
    ; Fin commune des actions d'intercours (issue #812) : termine le mode
    ; "special anim" et consomme le tour. James a deja quitte le canape (marche
    ; jusqu'a REST_EXIT) et prof_resting a ete desarme en fin de cinematique de
    ; repos, donc il reste debout (Teacher_StopSpecialAnimation ne reforce plus
    ; RELAX).
    OffClass_FinishAction()
    ; Chez soi : une fois l'action terminee, James "passe en pyjama" via une breve
    ; transition (anim RAMASSE + nuage de fumee) qui arme home_pyjama a la fin de
    ; l'animation, et non plus a son debut (issue #539).
    If Scene_IsHome() Then Home_StartPyjamaTransition()
EndFunc

; Applique l'effet de REST normal (heal fixe). L'effet est independant de la scene.
Func Room_RestEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Scene_AdjustProfHp(Teacher_GetRestHealAmount())
EndFunc

;--- CORRECT COPIES (generique staff_room + home) --------------------------

Func Room_BuildCorrectCutscene($iSceneType = 0, $iChairNode = 0, $iExitNode = 0, $iArg4 = 0)
    ; James reste assis pendant l'apparition sequentielle des prenoms "+0.5"
    ; (un par eleve recompense), avant de repartir vers la sortie. La duree
    ; couvre le dernier prenom seme + son fondu.
    Local $iNamesCount = UBound($g_aStudentsBeatenLastCourse)
    Local $iNamesHoldMs = 0
    If $iNamesCount > 0 Then
        $iNamesHoldMs = ($iNamesCount - 1) * $TEACHER_CORRECT_NAME_STAGGER_MS + $TCS_TAP_TEXT_LIFE_MS
    EndIf

    ; Correction des copies : clip « correct » de l'original (#1141), qui pose la
    ; copie (1re image) puis boucle sur le geste du stylo, avec ses durees. La
    ; pose est prise, les notes apparaissent, la boucle tourne le temps des noms,
    ; puis James repose la copie (1re image) avant de repartir.
    Local $aSteps[13][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $iSceneType, $iChairNode, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_CORRECT, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_CorrectEffect", 0, 0, 0, 0], _
            [$TCS_CALL, "Room_SetCorrectOverTable", 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_CORRECT, 0, 0, 0, 0], _
            [$TCS_WAIT, $iNamesHoldMs, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_ResetCorrectOverTable", 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_CORRECT, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iExitNode, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func Room_StartCorrectCutscene($iSceneType, $iChairNode, $iExitNode)
    Local $aSteps = Room_BuildCorrectCutscene($iSceneType, $iChairNode, $iExitNode)
    TeacherCutscene_Start($aSteps, "Room_OnCorrectEnd")
EndFunc

Func Room_CorrectEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Les notes montent une par une, synchronisees avec l'apparition des prenoms
    ; (meme stagger), chacune accompagnee du SFX levelUp ; le SFX d'ecriture tourne
    ; en boucle pendant la correction. Prenoms "Prenom +0.5" flottants au-dessus de
    ; James (un par eleve recompense), en remplacement de l'ancien popup global "+0.5".
    Teacher_StartCorrectCopiesGrades()
    Teacher_SpawnCorrectCopiesNames()
EndFunc

Func Room_OnCorrectEnd()
    ; Fin commune des actions d'intercours (issue #812) : termine le mode
    ; "special anim", libere la phase d'action et consomme le tour.
    OffClass_FinishAction()
    ; Fin de la correction : on coupe le SFX d'ecriture en boucle (no-op si non
    ; demarre). Les dernieres notes sont deja appliquees avant la fin de l'attente.
    Sound_StopSfxLoop()

    ; Objectif de mission valide grace a la correction des copies (issue #271) :
    ; on bascule directement sur le recapitulatif de fin de mission, sans attendre
    ; la fin d'un cours. Vrai en home comme en salle des profs (cutscene commune).
    ; Sinon, chez soi, James enchaine la transition en pyjama (issue #539) : on ne
    ; la declenche pas quand on part au recap, qui quitte la scene home.
    If Mission_HasActive() And Mission_IsObjectiveReached() Then
        MissionEnd_TriggerObjectiveValidatedFromHub()
    ElseIf Scene_IsHome() Then
        Home_StartPyjamaTransition()
    EndIf
EndFunc

;--- SHARE EXPERIENCE (generique staff_room + home) ------------------------

Func Room_BuildShareExperienceCutscene($iSceneType = 0, $iComputerExitNode = 0, $iComputerNode = 0, $iArg4 = 0)
    Local $aSteps[24][$TCS_COLS] = [ _
            [$TCS_CALL, "Room_ResetShareChairAnimation", 0, 0, 0, 0], _
            [$TCS_CALL, "Room_ResetShareChairDrawOrder", 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iComputerExitNode, 0, 0, 0], _
            [$TCS_CALL, "Room_SetTeacherBehindShareChair", $iSceneType, 0, 0, 0], _
            [$TCS_CALL, "Room_StartShareChairPush", $iSceneType, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iComputerNode, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_StartShareChairReturn", $iSceneType, 0, 0, 0], _
            [$TCS_WAIT, $SHARE_CHAIR_ANIM_DURATION_MS, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_ORDI, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/41__SFX_keyboard.wav", 0, 0, 0], _
            [$TCS_TAP_TEXT, L10n_Get("KeyboardTypeSound"), 0, $iComputerNode, 20, -15, 10, 5], _
            [$TCS_WAIT, $TEACHER_SHARE_EXPERIENCE_HOLD_MS, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_ShareExperienceEffect", 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_StartShareChairExitPush", $iSceneType, 0, 0, 0], _
            [$TCS_WAIT, $SHARE_CHAIR_ANIM_DURATION_MS, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_StartShareChairReturnToBase", $iSceneType, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iComputerExitNode, 0, 0, 0], _
            [$TCS_CALL, "Room_ResetShareChairDrawOrder", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func Room_StartShareExperienceCutscene($iSceneType, $iComputerExitNode, $iComputerNode)
    Local $aSteps = Room_BuildShareExperienceCutscene($iSceneType, $iComputerExitNode, $iComputerNode)
    TeacherCutscene_Start($aSteps, "Room_OnShareExperienceEnd")
EndFunc

Func Room_ShareExperienceEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Teacher_AddExperience(Teacher_GetShareExperienceGain())
EndFunc

Func Room_OnShareExperienceEnd()
    Room_ResetShareChairAnimation()
    Room_ResetShareChairDrawOrder()
    ; Fin commune des actions d'intercours (issue #812) : termine le mode
    ; "special anim", libere la phase d'action et consomme le tour.
    OffClass_FinishAction()
    ; Chez soi : transition en pyjama apres l'action (RAMASSE + fumee, issue #539).
    If Scene_IsHome() Then Home_StartPyjamaTransition()
EndFunc

;--- TRANSITION PYJAMA (home only) ----------------------------------------

; Chez soi, apres une action, James "passe en pyjama" : au lieu de basculer le
; flag home_pyjama instantanement, il joue une breve animation JAMES_ANIM_RAMASSE ;
; a la DERNIERE frame de RAMASSE, un nuage de fumee jaillit et le flag s'arme dans
; la foulee => James apparait en pyjama pendant que la fumee se dissipe (issue
; #539). Le CALL de spawn est place apres l'ANIM_ONCE (qui se termine sur sa
; derniere frame), juste avant le SET_FLAG.
Func Home_BuildPyjamaTransitionCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Avant de se baisser (RAMASSE) puis le nuage de fumee, James lache une
    ; replique de fin de journee tiree au hasard du groupe m_endOfDay, debout et
    ; face a la camera (issue #579). SAY synchrone : la bulle est tenue le temps
    ; de la replique avant la suite ; duree 0 si le groupe est vide (pas de bulle
    ; vide, le rendu ignore un texte vide).
    Local $sLine = L10n_Random("m_endOfDay")
    Local $iSayMs = 0
    If $sLine <> "" Then $iSayMs = TeacherCutscene_SayDurationMs($sLine)

    ; James se met face camera pour la replique, mais CONSERVE son orientation
    ; gauche/droite courante (flip_x) : il vient d'arriver a l'issue de l'action
    ; (ex. descente du canape vers REST_EXIT, tourne a gauche) et un flip_x force
    ; a 0 le ferait pivoter brusquement a droite. On propage ce flip au FACE (SAY)
    ; ET au RAMASSE (transformation pyjama), sinon il repivoterait a droite lors du
    ; passage en pyjama.
    Local $iKeepFlipX = ($g_tScene[$SCENE_PROF_FLIP_X]) ? 1 : 0

    Local $aSteps[6][$TCS_COLS] = [ _
            [$TCS_FACE, 0, $iKeepFlipX, 0, 0, 0], _
            [$TCS_SAY, $sLine, $iSayMs, 0, 0, 0], _
            [$TCS_ANIM_ONCE, $JAMES_ANIM_FRONT_RAMASSE, 0, $JAMES_PYJAMA_RAMASSE_FRAME_MS, 0, $iKeepFlipX], _
            [$TCS_CALL, "Home_SpawnPyjamaSmoke", 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "home_pyjama", 1, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Spawn du nuage de fumee, declenche par le step CALL a la fin de RAMASSE : la
; fumee jaillit pile sur sa derniere frame, centree sur le corps de James (immobile
; pendant l'anim). Les particules sont dessinees par-dessus James en scene home.
Func Home_SpawnPyjamaSmoke($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iSmokeX = 0
    Local $iSmokeY = 0
    If Teacher_GetBodyCenterScreenPoint($iSmokeX, $iSmokeY) Then
        Particles_SpawnSmokePuff($iSmokeX, $iSmokeY + 10)
    EndIf
EndFunc

Func Home_StartPyjamaTransition()
    Local $aSteps = Home_BuildPyjamaTransitionCutscene()
    TeacherCutscene_Start($aSteps, "")
EndFunc

Func Room_ResetCutsceneCamera($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bRoomCutsceneCameraActive = False
    $g_iRoomCutsceneCameraDurationMs = 0
    $g_hRoomCutsceneCameraTimer = 0
EndFunc

Func Room_CutsceneCameraJump($iTargetX = 0, $iTargetY = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bRoomCutsceneCameraActive = True
    $g_iRoomCutsceneCameraTargetX = Int($iTargetX)
    $g_iRoomCutsceneCameraTargetY = Int($iTargetY)
    $g_iRoomCutsceneCameraStartX = $g_iRoomCutsceneCameraTargetX
    $g_iRoomCutsceneCameraStartY = $g_iRoomCutsceneCameraTargetY
    $g_iRoomCutsceneCameraDurationMs = 0
    $g_hRoomCutsceneCameraTimer = 0
EndFunc

Func Room_CutsceneCameraTravel($iTargetX = 0, $iTargetY = 0, $iDurationMs = 0, $iArg4 = 0)
    $iDurationMs = Int($iDurationMs)
    If $iDurationMs <= 0 Then
        Room_CutsceneCameraJump($iTargetX, $iTargetY)
        Return
    EndIf

    Local $iCurrentX = Int($g_tCamera[$CAMERA_X])
    Local $iCurrentY = Int($g_tCamera[$CAMERA_Y])
    If $g_bRoomCutsceneCameraActive Then
        Room_GetCutsceneCameraTarget($iCurrentX, $iCurrentY)
    EndIf

    $g_bRoomCutsceneCameraActive = True
    $g_iRoomCutsceneCameraStartX = $iCurrentX
    $g_iRoomCutsceneCameraStartY = $iCurrentY
    $g_iRoomCutsceneCameraTargetX = Int($iTargetX)
    $g_iRoomCutsceneCameraTargetY = Int($iTargetY)
    $g_iRoomCutsceneCameraDurationMs = $iDurationMs
    $g_hRoomCutsceneCameraTimer = TimerInit()
EndFunc

Func Room_HasCutsceneCameraOverride()
    Return $g_bRoomCutsceneCameraActive
EndFunc

Func Room_IsCutsceneCameraTravelRunning()
    Return ($g_bRoomCutsceneCameraActive And $g_iRoomCutsceneCameraDurationMs > 0 And $g_hRoomCutsceneCameraTimer <> 0)
EndFunc

Func Room_GetCutsceneCameraTarget(ByRef $iCameraX, ByRef $iCameraY)
    If Not $g_bRoomCutsceneCameraActive Then
        Return False
    EndIf

    If $g_iRoomCutsceneCameraDurationMs <= 0 Or $g_hRoomCutsceneCameraTimer = 0 Then
        $iCameraX = $g_iRoomCutsceneCameraTargetX
        $iCameraY = $g_iRoomCutsceneCameraTargetY
        Return True
    EndIf

    Local $fRatio = TimerDiff($g_hRoomCutsceneCameraTimer) / $g_iRoomCutsceneCameraDurationMs
    If $fRatio >= 1.0 Then
        $g_iRoomCutsceneCameraStartX = $g_iRoomCutsceneCameraTargetX
        $g_iRoomCutsceneCameraStartY = $g_iRoomCutsceneCameraTargetY
        $g_iRoomCutsceneCameraDurationMs = 0
        $g_hRoomCutsceneCameraTimer = 0
        $iCameraX = $g_iRoomCutsceneCameraTargetX
        $iCameraY = $g_iRoomCutsceneCameraTargetY
        Return True
    EndIf

    $iCameraX = Int($g_iRoomCutsceneCameraStartX + (($g_iRoomCutsceneCameraTargetX - $g_iRoomCutsceneCameraStartX) * $fRatio))
    $iCameraY = Int($g_iRoomCutsceneCameraStartY + (($g_iRoomCutsceneCameraTargetY - $g_iRoomCutsceneCameraStartY) * $fRatio))
    Return True
EndFunc

;--- GO TO CLASS ------------------------------------------------------------

Func StaffRoom_BuildGoToClassCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iThrowFrames = Teacher_GetAnimationFrameCount($JAMES_ANIM_BACK_FINGER)
    If $iThrowFrames < 1 Then $iThrowFrames = 1
    Local $iLastFrameIndex = $iThrowFrames - 1
    Local $iLastFrameStartMs = $iLastFrameIndex * $JAMES_SPONGE_THROW_FRAME_MS
    Local $iThrowDoorOpenMs = $iLastFrameStartMs + $JAMES_GO_TO_CLASS_THROW_LAST_FRAME_MS

    ; James lache une replique "retour au combat" tiree au hasard du groupe
    ; m_skipStaffRoom (issue #579), prononcee PENDANT l'anim BACK_FINGER (ouverture de
    ; la porte) : SAY async (col 3 = 1), le step rend la main aussitot et la bulle
    ; survit par-dessus le finger le temps de la replique, expirant seule (ou
    ; effacee a la fin de la cinematique). Duree 0 si le groupe est vide.
    Local $sLine = L10n_Random("m_skipStaffRoom")
    Local $iSayMs = 0
    If $sLine <> "" Then $iSayMs = TeacherCutscene_SayDurationMs($sLine)

    Local $aSteps[17][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_SAY, $sLine, $iSayMs, 1, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_FINGER, $iLastFrameIndex, $iThrowDoorOpenMs, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_MUSIC_PAUSE, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/27__SFX_jingle.wav", 0, 0, 0], _
            [$TCS_WAIT, $iThrowDoorOpenMs, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "staff_room_door_open", 1, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_GO_TO_CLASS_EXIT, 0, 0, 0], _
            [$TCS_FACE, 1, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, 0], _
            [$TCS_FADE, $TCS_FADE_OUT, $TEACHER_GO_TO_CLASS_FADE_OUT_MS, 0, 0, 0], _
            [$TCS_SET_FLAG, "staff_room_door_open", 0, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func StaffRoom_StartGoToClassCutscene()
    ; Reproduit la sequence native :
    ;  1) marche jusqu'a la porte
    ;  2) anim THROW (ouverture de la porte) + flag door_open=1 a la fin
    ;  3) marche jusqu'a la sortie en STAND_BACK
    ;  4) fade out, attente porte fermee, transition vers la classe
    Local $aSteps = StaffRoom_BuildGoToClassCutscene()
    TeacherCutscene_Start($aSteps, "StaffRoom_OnGoToClassEnd")
EndFunc

Func StaffRoom_OnGoToClassEnd()
    Teacher_StopSpecialAnimation()
    ; Level-up : le choix de skill s'intercale APRÈS l'animation de James,
    ; juste avant le départ en cours. La transition vers la classe est alors
    ; différée jusqu'à la fermeture du choix (continuation GO_TO_CLASS).
    If SkillChoice_HasPending() Then
        If SkillChoice_Open($SKILL_CHOICE_CONT_GO_TO_CLASS) Then
            Return
        EndIf
    EndIf
    Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
EndFunc

;--- GO TO BED (home only) -------------------------------------------------

; Cinematique de fin de soiree home : marche jusqu'a l'interrupteur, saute
; sur place, marche au pied du lit, se tourne, s'asseoit, puis le sprite
; James est remplace par James_dort-1 (100ms) puis James_dort-2 (persistant
; jusqu'a la fin du fade). Fade scene-wide vers 0x2B1E41 puis transition
; vers la scene school.
Global Const $HOME_GO_TO_BED_HOP_HEIGHT = 1
Global Const $HOME_GO_TO_BED_HOP_MS = 250
Global Const $HOME_GO_TO_BED_SIT_BED_MS = 500
Global Const $HOME_GO_TO_BED_DORT_1_MS = 100
; Extinction de la lumiere : calque sombre sous le HUD pose juste apres
; l'appui sur l'interrupteur (HOP). Noir, fondu court ; James rejoint
; ensuite le lit dans une chambre assombrie.
Global Const $HOME_GO_TO_BED_LIGHTS_OFF_COLOR = 0x000000
Global Const $HOME_GO_TO_BED_LIGHTS_OFF_ALPHA = 40   ; %
Global Const $HOME_GO_TO_BED_LIGHTS_OFF_MS = 10

Func Home_BuildGoToBedCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $aSteps[15][$TCS_COLS] = [ _
            [$TCS_SET_FLAG, "home_pyjama", 1, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_HOME, $HOME_PATH_NODE_INTERRUPTEUR, 0, 0, 0], _
            [$TCS_HOP, $HOME_GO_TO_BED_HOP_HEIGHT, $HOME_GO_TO_BED_HOP_MS, 1, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/54__SFX_click.wav", 0, 0, 0], _
            [$TCS_TAP_TEXT, L10n_Get("LightSwitchNoise"), 0, $HOME_PATH_NODE_INTERRUPTEUR, 0, -12, 1, 0], _
            [$TCS_OVERLAY, $TCS_OVERLAY_UNDER_HUD, $HOME_GO_TO_BED_LIGHTS_OFF_ALPHA, $HOME_GO_TO_BED_LIGHTS_OFF_COLOR, $HOME_GO_TO_BED_LIGHTS_OFF_MS, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, 0, 0, 0], _
            [$TCS_FACE, 1, 1, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_BED, 0, $HOME_GO_TO_BED_SIT_BED_MS, 1, 0], _
            [$TCS_SPRITE_OVERRIDE, $ASSET_JAMES_DORT_1, 17, -9, 0, 0], _
            [$TCS_WAIT, $HOME_GO_TO_BED_DORT_1_MS, 0, 0, 0, 0], _
            [$TCS_SPRITE_OVERRIDE, $ASSET_JAMES_DORT_2, 17, -9, 0, 0], _
            [$TCS_WAIT, 1000, 0, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func Home_StartGoToBedCutscene($bNewMission = False)
    Local $aSteps = Home_BuildGoToBedCutscene()
    Local $sCallback = "Home_OnGoToBedEnd"
    If $bNewMission Then
        $sCallback = "Home_OnGoToBedNewMissionEnd"
    EndIf
    TeacherCutscene_Start($aSteps, $sCallback)
EndFunc

Func Home_OnGoToBedEnd()
    Teacher_StopSpecialAnimation()
    ; Level-up en inter-cours : choix de skill après l'animation, puis cours.
    If SkillChoice_HasPending() Then
        If SkillChoice_Open($SKILL_CHOICE_CONT_GO_TO_CLASS) Then
            Return
        EndIf
    EndIf
    Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
EndFunc

; Fin de la cinematique « aller au lit » declenchee par « Nouvelle mission » :
; on reste dans le home (pas de transition de scene), on efface le fondu au noir
; laisse par la cinematique, puis on genere un nouveau pool d'offres et on ouvre
; l'ecran de choix de mission.
Func Home_OnGoToBedNewMissionEnd()
    Teacher_StopSpecialAnimation()
    ; Level-up post-mission : choix de skill après l'animation, puis ouverture
    ; du choix de mission (finalisation différée via continuation NEW_MISSION).
    If SkillChoice_HasPending() Then
        If SkillChoice_Open($SKILL_CHOICE_CONT_NEW_MISSION) Then
            Return
        EndIf
    EndIf
    Home_FinalizeNewMission()
EndFunc

; Finalisation de « Nouvelle mission » : on efface le fondu au noir laissé par la
; cinématique, on génère un nouveau pool d'offres et on ouvre l'écran de choix de
; mission. Appelée directement en fin de cinématique, ou après la fermeture du
; choix de skill (level-up) le cas échéant.
Func Home_FinalizeNewMission()
    TeacherCutscene_ForceSceneFadeOverlay(0, $FADE_COLOR)
    Mission_GenerateDefaultOffers()
    Save_SaveMissionOffers()
    Render_InvalidateAllCaches()
EndFunc

; Cinematique "Se lever !" depuis l'arret maladie (game over ou volontaire,
; toutes deux basees sur une cellule de cours "defaite" suivie de sa pause) :
; James bondit du lit vers le node 9 (ENTER_BED) en parabole (1er frame de
; SUPERJAMES fige, sprite flippe), lance sa replique, attend 2s, recupere
; toute sa vie, joue le reste de l'animation, puis la cape super-pij apparait
; derriere lui (frame 1 puis frame 2 figee). A la fin, on enchaine sur le
; prochain cours (school) : dans le cas d'un arret maladie volontaire, le
; cours saute a deja ete traite au clic sur "Se mettre en arret-maladie" (cf.
; SickLeave_OnVoluntaryFadeOutEnd), donc ce "prochain cours" est bien le
; premier cours reellement joue depuis le declenchement.
Global Const $SICK_LEAVE_JUMP_MS = 700
Global Const $SICK_LEAVE_JUMP_ARC = 20
Global Const $SICK_LEAVE_ANIM_FRAME_MS = 130
Global Const $SICK_LEAVE_PIJ_1_MS = 80
Global Const $SICK_LEAVE_PIJ_2_HOLD_MS = 1000

; TCS_CALL : soigne James a fond (gain de vie de l'arret maladie). Le heal se
; fait en mode silencieux ($bSilentHeal) : comme dans l'original (TA_SuperWakeUp),
; la jauge se remplit sans retour de soin, et le power-up 30__SFX_powerUp04.wav
; sonne a la place.
Func SickLeave_FullHeal($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iHeal = Int($g_tScene[$SCENE_PROF_HP_MAX]) - Int($g_tScene[$SCENE_PROF_HP])
    If $iHeal > 0 Then
        Scene_AdjustProfHp($iHeal, True)
        Sound_PlaySfx("assets/sounds/sfx/30__SFX_powerUp04.wav")
    EndIf
EndFunc

Func SickLeave_BuildGetUpCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Au clic sur "Se lever !", on coupe la musique d'ambiance et on joue le
    ; jingle (comme "Aller en cours") ; la scene school relancera sa musique.
    ; Replique tiree au hasard (m_superjames) ; duree = ~1 s pour 3 mots.
    Local $sSay = L10n_Random("m_superjames")
    Local $iSayMs = TeacherCutscene_SayDurationMs($sSay)
    Local $aSteps[14][$TCS_COLS] = [ _
            [$TCS_SOUND, $TCS_SOUND_MUSIC_PAUSE, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/27__SFX_jingle.wav", 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_SUPER_PIJ, 0, 0, 0, 1], _
            [$TCS_JUMP_NODE, $SCENE_TYPE_HOME, $HOME_PATH_NODE_ENTER_BED, $SICK_LEAVE_JUMP_MS, $SICK_LEAVE_JUMP_ARC, 0], _
            [$TCS_WAIT, 500, 0, 0, 0, 0], _
            [$TCS_SAY, $sSay, $iSayMs, 0, 0, 0], _
            [$TCS_CALL, "SickLeave_FullHeal", 0, 0, 0, 0], _
            [$TCS_ANIM_ONCE, $JAMES_ANIM_FRONT_SUPER_PIJ, 1, $SICK_LEAVE_ANIM_FRAME_MS, 0, 1], _
            [$TCS_BEHIND_SPRITE, $ASSET_JAMES_SUPER_PIJ_1, 0, 0, 0, 0], _
            [$TCS_WAIT, $SICK_LEAVE_PIJ_1_MS, 0, 0, 0, 0], _
            [$TCS_BEHIND_SPRITE, $ASSET_JAMES_SUPER_PIJ_2, 0, 0, 0, 0], _
            [$TCS_WAIT, $SICK_LEAVE_PIJ_2_HOLD_MS, 0, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SickLeave_StartGetUpCutscene()
    Local $aSteps = SickLeave_BuildGetUpCutscene()
    TeacherCutscene_Start($aSteps, "SickLeave_OnGetUpEnd")
EndFunc

Func SickLeave_OnGetUpEnd()
    Teacher_StopSpecialAnimation()
    Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
EndFunc

; "Se mettre en arret-maladie" (action volontaire, skill offclass_sick_leave,
; HP < 50%, hors cours) : petit fondu (sans jingle, contrairement a "Aller en
; cours") depuis la salle des profs ou home, puis le cours suivant est saute
; immediatement (pas d'attente d'un "Se lever !" a ce stade) et marque
; "defaite" sur la timeline (4e sprite de cell_cours.png, exactement comme un
; cours perdu par craquage nerveux, cf. Mission_RecordDefeatedCourseCell). On
; atterrit directement a l'intercours d'apres, a home, alite : cette pause
; herite automatiquement de la tuile "Arret Maladie" (cf.
; Mission_IsSickLeaveRestCell, qui la derive du cours defaite qui precede).
; Un second fondu revele la scene. Le "Se lever !" qui suivra a cet intercours
; est le flux normal, inchange (SickLeave_OnGetUpEnd), et enchaine sur le
; premier cours reellement joue.
Func SickLeave_BuildVoluntaryFadeOutCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $aSteps[2][$TCS_COLS] = [ _
            [$TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SickLeave_StartVoluntaryCutscene()
    Local $aSteps = SickLeave_BuildVoluntaryFadeOutCutscene()
    TeacherCutscene_Start($aSteps, "SickLeave_OnVoluntaryFadeOutEnd")
EndFunc

Func SickLeave_OnVoluntaryFadeOutEnd()
    ; Marque la pause d'ou l'arret a ete declenche (4e sprite de sa tuile
    ; normale, cf. RenderOutGameUi_DrawTimelineCellSprite) : a calculer avant
    ; tout changement de scene/COURSES_ELAPSED ci-dessous.
    Mission_RecordSickLeaveTriggerCell(RenderOutGameUi_GetActiveTimelineCell())
    ; Saute le prochain cours (marque "defaite", meme tuile qu'un cours perdu
    ; par craquage nerveux) pour atterrir directement a l'intercours suivant,
    ; alite.
    Local $iSkippedCourseCell = Int($g_tMission[$MISSION_COURSES_ELAPSED]) * 2
    Mission_RecordDefeatedCourseCell($iSkippedCourseCell)
    $g_tMission[$MISSION_COURSES_ELAPSED] = Int($g_tMission[$MISSION_COURSES_ELAPSED]) + 1
    ; Force home (et non Mission_GetNextSceneAfterCourse, qui alternerait avec
    ; la salle des profs) : le lit n'existe qu'a home, comme pour le craquage
    ; nerveux (cf. MissionEnd_Continue).
    Scene_SetActiveScene($SCENE_TYPE_HOME)
    $g_tScene[$SCENE_PROF_X] = 185
    $g_tScene[$SCENE_PROF_Y] = 100
    SickLeave_StartVoluntaryFadeInCutscene()
EndFunc

Func SickLeave_BuildVoluntaryFadeInCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Le sprite "malade" est normalement applique automatiquement par
    ; Render_DrawTeacherSprite (Mission_IsCurrentSceneSickLeave), mais cette
    ; regle se desactive tant qu'une cutscene tourne (Teacher_HasSpecialAnimation).
    ; Sans cet override explicite, James apparaitrait debout pendant tout le
    ; fondu d'entree et ne passerait sous la couette qu'a la toute fin.
    Local $aSteps[3][$TCS_COLS] = [ _
            [$TCS_SPRITE_OVERRIDE, $ASSET_JAMES_MALADE, 0, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_IN, $FADE_MS, $FADE_COLOR, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

Func SickLeave_StartVoluntaryFadeInCutscene()
    ; Force le fondu a 1.0 avant de le faire disparaitre, comme School_BuildArrivalCutscene :
    ; evite un flash si l'overlay orphelin s'etait deja mis a se resorber seul.
    TeacherCutscene_ForceSceneFadeOverlay(1.0, $FADE_COLOR)
    Local $aSteps = SickLeave_BuildVoluntaryFadeInCutscene()
    TeacherCutscene_Start($aSteps, "SickLeave_OnVoluntaryFadeInEnd")
EndFunc

Func SickLeave_OnVoluntaryFadeInEnd()
    Teacher_StopSpecialAnimation()
EndFunc

; Clic sur la machine a cafe (salle des profs, issue #475 puis #593) : James
; marche jusqu'au node COFFEE, achete un cafe (BUY_COFFE, de dos face au
; distributeur : SFX click au debut, courte pause pendant que le cafe coule,
; whoosh a la prise du gobelet en 3e frame), le boit (DRINK_GLASS, "Slurp !" +
; gorgee a la 6e frame), puis jette le gobelet dans la corbeille (whoosh + chute ;
; le gobelet decrit une parabole jusqu'a la corbeille, cf. StaffRoom_LaunchCoffeeCup :
; a l'impact 59__SFX_fall01 est coupe et une chute de SfxVariants joue), revient debout et
; commente avec une replique tiree au hasard du groupe random "m_cafejames". Le
; step SAY (synchrone) maintient la bulle ancree sur sa tete pendant
; $STAFF_ROOM_COFFEE_SAY_MS puis l'efface : pas de WAIT separe. Ignoree si une
; cutscene tourne deja (evite d'empiler les bulles). BUY_COFFE / DRINK_GLASS /
; THROW ne sont pas flippes (col7=0) : le sprite fait deja face au distributeur.
Global Const $STAFF_ROOM_COFFEE_SAY_MS = 2000
Global Const $STAFF_ROOM_COFFEE_DRINK_FRAME_MS = 300
Global Const $STAFF_ROOM_COFFEE_BUY_FRAME_MS = 220
Global Const $STAFF_ROOM_COFFEE_THROW_FRAME_MS = 130
Global Const $STAFF_ROOM_COFFEE_THROW_HOLD_MS = 220
Global Const $STAFF_ROOM_COFFEE_WAIT_MS = 1000

Func StaffRoom_StartCoffeeSay()
    If TeacherCutscene_IsActive() Then
        Return False
    EndIf

    Local $sLine = L10n_Random("m_cafejames")
    If $sLine = "" Then
        Return False
    EndIf

    Local $sSwallow = L10n_Get("T_Swallow")

    Local $aSteps[19][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_COFFEE, 0, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/54__SFX_click.wav", 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_GAME_BUY_COFFEE, 0, 1, $STAFF_ROOM_COFFEE_BUY_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, 0], _
            [$TCS_WAIT, $STAFF_ROOM_COFFEE_WAIT_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_GAME_BUY_COFFEE, 2, 2, $STAFF_ROOM_COFFEE_BUY_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/45__SFX_windShort.wav", 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_GAME_BUY_COFFEE, 2, 3, $STAFF_ROOM_COFFEE_BUY_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FRONT_CAFE, 0, 4, $STAFF_ROOM_COFFEE_DRINK_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, 0], _
            [$TCS_TAP_TEXT, $sSwallow, 0, $STAFF_ROOM_PATH_NODE_COFFEE, 0, -28, 1, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/76__SFX_swallow.wav", 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FRONT_CAFE, 4, 5, $STAFF_ROOM_COFFEE_DRINK_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/45__SFX_windShort.wav", 0, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/59__SFX_fall01.wav", 0, 0, 0, 0, 0], _
            [$TCS_ANIM_RANGE, $JAMES_ANIM_FRONT_LANCE, 0, 2, $STAFF_ROOM_COFFEE_THROW_FRAME_MS, $TCS_ANIM_RANGE_FORWARD, 0, 0], _
            [$TCS_CALL, "StaffRoom_LaunchCoffeeCup", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $STAFF_ROOM_COFFEE_THROW_HOLD_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, 0, 0, 0], _
            [$TCS_SAY, $sLine, $STAFF_ROOM_COFFEE_SAY_MS, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur la machine a cafe, item interactif (issue #603) ;
    ; distinct du 54__SFX_click joue plus tard a l'achat dans la cutscene.
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
    TeacherCutscene_Start($aSteps)
    Return True
EndFunc

; Lance le gobelet en vol (issue #593), appele par le step $TCS_CALL au sommet
; du geste de lancer ($JAMES_ANIM_FRONT_LANCE, image 2). Le gobelet part de la main de
; James (position monde courante + offset) et vise l'ouverture de la corbeille.
; No-op pendant un fast-forward de fermeture (aucun rendu) ou hors salle des profs.
Func StaffRoom_LaunchCoffeeCup($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If TeacherCutscene_IsSkippingToEnd() Then
        Return
    EndIf
    ; Animations coupees (US #1075) : le gobelet n'est pas lance.
    If Anim_IsDisabled() Then
        Return
    EndIf
    If Not Scene_IsStaffRoom() Then
        Return
    EndIf

    $g_iStaffRoomCupStartX = Int($g_tScene[$SCENE_PROF_X]) + $STAFF_ROOM_CUP_HAND_OFFSET_X
    $g_iStaffRoomCupStartY = Int($g_tScene[$SCENE_PROF_Y]) + $STAFF_ROOM_CUP_HAND_OFFSET_Y
    $g_iStaffRoomCupTargetX = $STAFF_ROOM_CUP_TARGET_X
    $g_iStaffRoomCupTargetY = $STAFF_ROOM_CUP_TARGET_Y
    $g_iStaffRoomCupWorldX = $g_iStaffRoomCupStartX
    $g_iStaffRoomCupWorldY = $g_iStaffRoomCupStartY
    $g_iStaffRoomCupFrame = 0
    $g_hStaffRoomCupTimer = TimerInit()
    $g_bStaffRoomCupFlying = True
EndFunc

; Avance le gobelet en vol : position monde interpolee (sol) + arc parabolique
; (pic a mi-course), 4 sprites en rotation. Le gobelet disparait a l'arrivee
; dans la corbeille. Appelee chaque frame ; no-op quand aucun gobelet ne vole.
Func StaffRoom_UpdateCoffeeCup()
    If Not $g_bStaffRoomCupFlying Then
        Return
    EndIf

    Local $iElapsed = TimerDiff($g_hStaffRoomCupTimer)
    Local $fT = 1.0
    If $STAFF_ROOM_CUP_FLIGHT_MS > 0 Then
        $fT = $iElapsed / $STAFF_ROOM_CUP_FLIGHT_MS
    EndIf
    If $fT < 0 Then $fT = 0
    If $fT >= 1 Then
        ; Arrivee dans la corbeille : le gobelet disparait. On coupe le whoosh de
        ; chute (encore en cours) et on joue l'impact dans la poubelle.
        Sound_StopSfx("assets/sounds/sfx/59__SFX_fall01.wav")
        Sound_PlaySfx(SfxVariants_PickDrop())
        $g_bStaffRoomCupFlying = False
        $g_hStaffRoomCupTimer = 0
        Return
    EndIf

    Local $fBaseX = $g_iStaffRoomCupStartX + ($g_iStaffRoomCupTargetX - $g_iStaffRoomCupStartX) * $fT
    Local $fBaseY = $g_iStaffRoomCupStartY + ($g_iStaffRoomCupTargetY - $g_iStaffRoomCupStartY) * $fT
    Local $fArc = $STAFF_ROOM_CUP_ARC_PX * 4 * $fT * (1 - $fT)
    $g_iStaffRoomCupWorldX = Int($fBaseX)
    $g_iStaffRoomCupWorldY = Int($fBaseY - $fArc)
    $g_iStaffRoomCupFrame = Mod(Int($iElapsed / $STAFF_ROOM_CUP_SPIN_FRAME_MS), $STAFF_ROOM_CUP_FRAME_COUNT)
EndFunc

; Clic sur un objet de decor sans action de gameplay (range-dossiers/casier de la
; salle des profs issue #477, cadre vide de la chambre issue #601...) : James
; commente la replique fournie sans se deplacer. On affiche une bulle SAY AUTONOME
; (TeacherCutscene_ShowSayBubble) sans demarrer de script de cutscene : James n'est
; donc PAS pilote par une cinematique et reste sous son update d'idle normal
; (Teacher_Update). Indispensable chez soi ou l'idle pyjama n'a pas d'anim dediee et
; reutilise l'anim de MARCHE gelee frame 0 : une cutscene ferait avancer cette anim
; chaque frame et James "marcherait sur place" (issue #723). La bulle expire seule
; via TeacherCutscene_UpdateAsyncOverlays (tickee meme hors cutscene, cf.
; Teacher_UpdateSpecialAnimation). $iMs <= 0 => duree auto (TeacherCutscene_SayDurationMs).
Func Room_StartDecorSay($sSayKey, $iMs = 0, $mParams = Default)
    ; Une cutscene tourne deja : on ne peut pas en empiler une seconde. Seule
    ; exception, la mise en scene d'un skill (issue #684) : la replique est jouee
    ; dans le step CALL de cette cutscene, on affiche donc directement la bulle.
    If TeacherCutscene_IsActive() And Not SkillCast_IsActive() Then
        Return False
    EndIf

    Local $sLine = L10n_Get($sSayKey, $mParams)
    If $sLine = "" Then
        Return False
    EndIf

    If $iMs <= 0 Then $iMs = TeacherCutscene_SayDurationMs($sLine)

    ; Bip de retour au clic sur un item interactif ou James commente (issue #603).
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
    TeacherCutscene_ShowSayBubble($sLine, $iMs)
    Return True
EndFunc

; Clic sur le tableau de liege (issue #618) : James se rend devant le panneau
; (mini-cutscene MOVE_NODE vers le node RANKING) et se tourne vers le mur pour le
; consulter (STAND_BACK). Pas de replique : le futur ecran de classement s'ouvrira
; a partir de la. Ignoree si une cutscene tourne deja.
Func StaffRoom_StartRankingBoardWalk()
    If TeacherCutscene_IsActive() Then
        Return False
    EndIf

    Local $aSteps[3][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_RANKING, 0, 0, 0], _
            [$TCS_FACE, 1, 1, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
    TeacherCutscene_Start($aSteps)
    Return True
EndFunc

; Clic sur Einstein (salle des profs, issue #687) : James se deplace d'abord
; jusqu'a lui (MOVE_NODE vers le node EINSTEIN), puis Einstein prend la parole
; (step CALL vers StaffRoom_EinsteinSpeak). Ignoree pendant une cutscene de James
; ou s'il parle deja. La bulle/bouche d'Einstein vit dans ses propres globals
; (RenderStaffRoom.au3) : elle survit a la fin de la mini-cutscene declencheuse.
Func StaffRoom_StartEinsteinSay()
    If TeacherCutscene_IsActive() Or StaffRoom_IsEinsteinSaying() Then
        Return False
    EndIf

    Local $aSteps[3][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_EINSTEIN, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_EinsteinSpeak", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
    TeacherCutscene_Start($aSteps)
    Return True
EndFunc

; Declenche la replique d'Einstein (step CALL, une fois James arrive). Duree auto
; sur le nombre de mots, comme les repliques de decor. La mini-cutscene se termine
; juste apres (step END) : la bulle et la bouche animee continuent seules.
Func StaffRoom_EinsteinSpeak($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $sLine = L10n_Random("m_einstein")
    If $sLine = "" Then
        Return
    EndIf

    ; James fait face a Einstein (assis au-dessus de lui a l'ecran) : on l'affiche
    ; de dos (STAND_BACK) pour qu'il le regarde pendant qu'il parle.
    $g_tScene[$SCENE_PROF_FACING_BACK] = True
    $g_tScene[$SCENE_PROF_FLIP_X] = True

    $g_sStaffRoomEinsteinSayText = $sLine
    $g_hStaffRoomEinsteinSayTimer = TimerInit()
    $g_iStaffRoomEinsteinSayMs = TeacherCutscene_SayDurationMs($sLine)
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")

    ; James lui a parle : Einstein s'endort pour le reste de la scene (la bulle de
    ; sommeil apparait des la fin de la replique, cf. StaffRoom_IsEinsteinBubbleVisible).
    StaffRoom_PutEinsteinToSleep()
EndFunc

; --- Peggy en salle des profs (issue #688) ------------------------------------
; Clic sur Peggy : James se rend au node PEGGY, puis (step CALL) Peggy prononce sa
; replique. Meme mecanique que StaffRoom_StartEinsteinSay ; la mini-cutscene se
; termine juste apres (step END), la bulle et la bouche animee continuent seules.
Func StaffRoom_StartPeggySay()
    If TeacherCutscene_IsActive() Or StaffRoom_IsPeggySaying() Then
        Return False
    EndIf

    Local $aSteps[3][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_PEGGY, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_PeggySpeak", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
    TeacherCutscene_Start($aSteps)
    Return True
EndFunc

; Declenche la replique de Peggy (step CALL, une fois James arrive). Les 3
; premiers clics de la scene tirent une replique du groupe "m_peggy" ; a partir
; du 4e, elle dit "m_peggyend" (repete). Le compteur est remis a zero a l'entree
; en salle des profs (StaffRoom_ResetPeggyState). Duree auto sur le nombre de mots.
Func StaffRoom_PeggySpeak($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iStaffRoomPeggySayCount += 1

    Local $sLine
    If $g_iStaffRoomPeggySayCount <= $STAFF_ROOM_PEGGY_INTRO_LINES Then
        $sLine = L10n_Random("m_peggy")
    Else
        $sLine = L10n_Random("m_peggyend")
    EndIf
    If $sLine = "" Then
        Return
    EndIf

    ; James fait face a Peggy (assise au-dessus de lui a l'ecran) : de dos pour la
    ; regarder pendant qu'elle parle.
    $g_tScene[$SCENE_PROF_FACING_BACK] = True
    $g_tScene[$SCENE_PROF_FLIP_X] = True

    $g_sStaffRoomPeggySayText = $sLine
    $g_hStaffRoomPeggySayTimer = TimerInit()
    $g_iStaffRoomPeggySayMs = TeacherCutscene_SayDurationMs($sLine)
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
EndFunc

; --- Eddy en salle des profs (issue #696) -------------------------------------
; Clic sur Eddy : James se rend au node EDDY, puis (step CALL) Eddy prononce sa
; replique. Meme mecanique que StaffRoom_StartPeggySay ; la mini-cutscene se
; termine juste apres (step END), la bulle et la bouche animee continuent seules.
Func StaffRoom_StartEddySay()
    If TeacherCutscene_IsActive() Or StaffRoom_IsEddySaying() Then
        Return False
    EndIf

    Local $aSteps[3][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $STAFF_ROOM_PATH_NODE_EDDY, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_EddySpeak", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
    TeacherCutscene_Start($aSteps)
    Return True
EndFunc

; Declenche la replique d'Eddy (step CALL, une fois James arrive). Les 3 premiers
; clics de la scene tirent une replique du groupe "m_eddy" ; a partir du 4e, il
; dit "m_eddyend" (repete). Le compteur est remis a zero a l'entree en salle des
; profs (StaffRoom_ResetEddyState). Duree auto sur le nombre de mots.
Func StaffRoom_EddySpeak($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iStaffRoomEddySayCount += 1

    Local $sLine
    If $g_iStaffRoomEddySayCount <= $STAFF_ROOM_EDDY_INTRO_LINES Then
        $sLine = L10n_Random("m_eddy")
    Else
        $sLine = L10n_Random("m_eddyend")
    EndIf
    If $sLine = "" Then
        Return
    EndIf

    ; James fait face a Eddy (a sa gauche a l'ecran) pendant qu'il parle.
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = True

    $g_sStaffRoomEddySayText = $sLine
    $g_hStaffRoomEddySayTimer = TimerInit()
    $g_iStaffRoomEddySayMs = TeacherCutscene_SayDurationMs($sLine)
    Sound_PlaySfx("assets/sounds/sfx/96__SFX_bip01.wav")
EndFunc

; Cinematique d'appel telephonique a l'invocation d'un assistant (issue #547) :
; James joue le clip tel de l'original : compose (colonnes 0..7), fait sonner en bouclant la
; plage 8-9 six fois (un "Bip" a la tete a chaque entree dans la colonne 8), puis
; se fige sur la colonne 10 ou il prononce sa replique HelperCall_* (decoupee sur
; "|" : plusieurs dialogues enchaines, duree = nb_mots/3 s, min 1 s), avant de
; raccrocher (clip tel2) et de revenir debout. Le composit et le texte
; "Invocation : [nom] !" restent joues en parallele. Ignoree si une cutscene
; tourne deja ou hors salle des profs / home.
Global Const $ASSIST_PHONE_FRAME_MS = 130
; Colonnes du clip « tel » de l'original ($JAMES_ANIM_FRONT_TEL, #1141) : 0..7 James
; sort le telephone de sa poche et compose, 8-9 la sonnerie (defilement x2 plus
; rapide que le reste de l'anim), 10 il parle.
Global Const $ASSIST_PHONE_DIAL_FRAME_MS = 60
Global Const $ASSIST_PHONE_DIAL_START = 8
Global Const $ASSIST_PHONE_DIAL_END = 9
Global Const $ASSIST_PHONE_DIAL_LOOPS = 6
Global Const $ASSIST_PHONE_TALK_FRAME = 10
Global Const $ASSIST_PHONE_BIP_SFX = "assets/sounds/sfx/95__SFX_bip02.wav"

; Mise en scene de l'invocation, jouee APRES les dialogues (issue #705) : une
; fois les repliques finies, la carte (composit) glisse depuis la gauche, on
; joue un vent long a son arrivee, l'ecran tremble verticalement 4 fois (avec un
; SFX d'explosion), puis le texte « Invocation : [nom] ! » apparait (SFX main,
; tire parmi les mains levees de SfxVariants).
Global Const $ASSIST_SUMMON_WIND_SFX = "assets/sounds/sfx/93__SFX_windLong.wav"
Global Const $ASSIST_SUMMON_SHAKE_SFX = "assets/sounds/sfx/101__SFX_explosion02.wav"
Global Const $ASSIST_SUMMON_SHAKE_DELTA_Y = 6
Global Const $ASSIST_SUMMON_SHAKE_DURATION_MS = 520
Global Const $ASSIST_SUMMON_SHAKE_OSCILLATIONS = 4 ; haut/bas 4 fois (col4 = sync)

; Wrappers 4-args pour TCS_CALL : lisent l'assistant selectionne courant.
Func AssistantInvocation_ShowComposit($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    AssistantComposit_Show($g_iStaffRoomSelectedAssistant)
EndFunc

Func AssistantInvocation_ShowText($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    AssistantComposit_ShowInvocation($g_iStaffRoomSelectedAssistant)
EndFunc

; Cle de replique "HelperCall_*" (bulle telephone) selon le roster invoque.
; Renvoie "" si le roster est inconnu.
Func AssistantInvocation_GetHelperCallKey($iRoster)
    Switch $iRoster
        Case $COURSE_ASSISTANT_DWAYNE
            Return "HelperCall_Supervisor"
        Case $COURSE_ASSISTANT_EDDY
            Return "HelperCall_Eddy"
        Case $COURSE_ASSISTANT_MUZOT
            Return "HelperCall_Director"
        Case $COURSE_ASSISTANT_NUKE
            Return "HelperCall_Duke"
        Case $COURSE_ASSISTANT_PEGGY
            Return "HelperCall_Peggy"
        Case $COURSE_ASSISTANT_SHERLOCK
            Return "HelperCall_Inspector"
        Case $COURSE_ASSISTANT_TIPPEX
            Return "HelperCall_Dog"
        Case $COURSE_ASSISTANT_TIZOC
            Return "HelperCall_Tizoc"
    EndSwitch
    Return ""
EndFunc

Func AssistantInvocation_StartPhoneCall($iRoster)
    If TeacherCutscene_IsActive() Then
        Return False
    EndIf
    If Not Scene_IsRestRoom() Then
        Return False
    EndIf

    Local $sKey = AssistantInvocation_GetHelperCallKey($iRoster)
    If $sKey = "" Then
        Return False
    EndIf
    Local $sLine = L10n_Get($sKey)
    If $sLine = "" Then
        Return False
    EndIf

    ; Une replique peut contenir plusieurs dialogues separes par "|" : chacun
    ; est enchaine, avec une duree fonction du nombre de mots (min 1 s).
    Local $aSegments = StringSplit($sLine, "|", 2) ; 2 = pas de compteur en [0]
    Local $iSegCount = UBound($aSegments)
    Local $sBip = L10n_Get("PhoneDialNoise")

    ; 3 steps d'anim (compose / sonne / parle) + un SAY par segment + raccroche
    ; + retour debout + 7 steps de mise en scene (carte/vent/tremblement/texte,
    ; issue #705) + END.
    Local $iRows = 3 + $iSegCount + 3 + 7
    Local $aSteps[$iRows][$TCS_COLS]
    Local $iR = 0

    ; 1) Composition : colonnes 0..DIAL_START-1 du clip tel (synchrone).
    $aSteps[$iR][0] = $TCS_ANIM_RANGE
    $aSteps[$iR][1] = $JAMES_ANIM_FRONT_TEL
    $aSteps[$iR][2] = 0
    $aSteps[$iR][3] = $ASSIST_PHONE_DIAL_START - 1
    $aSteps[$iR][4] = $ASSIST_PHONE_FRAME_MS
    $aSteps[$iR][5] = $TCS_ANIM_RANGE_FORWARD
    $iR += 1

    ; 2) Sonnerie : plage DIAL_START-DIAL_END bouclee 6 fois, "Bip" + SFX au debut de chaque boucle.
    $aSteps[$iR][0] = $TCS_ANIM_LOOP
    $aSteps[$iR][1] = $JAMES_ANIM_FRONT_TEL
    $aSteps[$iR][2] = $ASSIST_PHONE_DIAL_START
    $aSteps[$iR][3] = $ASSIST_PHONE_DIAL_END
    $aSteps[$iR][4] = $ASSIST_PHONE_DIAL_FRAME_MS
    $aSteps[$iR][5] = $ASSIST_PHONE_DIAL_LOOPS
    $aSteps[$iR][6] = $sBip
    $aSteps[$iR][7] = $ASSIST_PHONE_BIP_SFX
    $iR += 1

    ; 3) James parle : fige sur la colonne TALK_FRAME (jouee une fois depuis elle).
    $aSteps[$iR][0] = $TCS_ANIM_ONCE
    $aSteps[$iR][1] = $JAMES_ANIM_FRONT_TEL
    $aSteps[$iR][2] = $ASSIST_PHONE_TALK_FRAME
    $aSteps[$iR][3] = $ASSIST_PHONE_FRAME_MS
    $iR += 1

    ; 4) Un dialogue synchrone par segment (James reste fige sur TALK_FRAME).
    For $i = 0 To $iSegCount - 1
        Local $sSeg = StringStripWS($aSegments[$i], 3) ; 3 = trim gauche + droite
        $aSteps[$iR][0] = $TCS_SAY
        $aSteps[$iR][1] = $sSeg
        $aSteps[$iR][2] = TeacherCutscene_SayDurationMs($sSeg)
        $iR += 1
    Next

    ; 5) Raccrochage : clip tel2 joue une fois.
    $aSteps[$iR][0] = $TCS_ANIM_ONCE
    $aSteps[$iR][1] = $JAMES_ANIM_FRONT_TEL2
    $aSteps[$iR][2] = 0
    $aSteps[$iR][3] = $ASSIST_PHONE_FRAME_MS
    $iR += 1

    ; 6) Retour a la posture debout, face.
    $aSteps[$iR][0] = $TCS_ANIM
    $aSteps[$iR][1] = $JAMES_ANIM_FRONT_STAND
    $iR += 1

    ; 7) Mise en scene de l'invocation, une fois les dialogues finis (issue #705).
    ; 7a) La carte (composit) glisse depuis la gauche.
    $aSteps[$iR][0] = $TCS_CALL
    $aSteps[$iR][1] = "AssistantInvocation_ShowComposit"
    $iR += 1

    ; 7b) Attend la fin du slide pour jouer le vent a la position finale.
    $aSteps[$iR][0] = $TCS_WAIT
    $aSteps[$iR][1] = $ASSIST_SLIDE_DURATION_MS
    $iR += 1

    ; 7c) Vent long a l'arrivee de la carte.
    $aSteps[$iR][0] = $TCS_SOUND
    $aSteps[$iR][1] = $TCS_SOUND_SFX
    $aSteps[$iR][2] = $ASSIST_SUMMON_WIND_SFX
    $iR += 1

    ; 7d) SFX d'explosion (une fois) puis tremblement vertical bloquant (4 osc).
    $aSteps[$iR][0] = $TCS_SOUND
    $aSteps[$iR][1] = $TCS_SOUND_SFX
    $aSteps[$iR][2] = $ASSIST_SUMMON_SHAKE_SFX
    $iR += 1

    $aSteps[$iR][0] = $TCS_SCREEN_SHAKE
    $aSteps[$iR][1] = 0
    $aSteps[$iR][2] = $ASSIST_SUMMON_SHAKE_DELTA_Y
    $aSteps[$iR][3] = $ASSIST_SUMMON_SHAKE_DURATION_MS
    $aSteps[$iR][4] = $ASSIST_SUMMON_SHAKE_OSCILLATIONS
    $iR += 1

    ; 7e) Texte « Invocation : [nom] ! » + SFX main, une fois l'ecran tremble.
    $aSteps[$iR][0] = $TCS_CALL
    $aSteps[$iR][1] = "AssistantInvocation_ShowText"
    $iR += 1

    $aSteps[$iR][0] = $TCS_SOUND
    $aSteps[$iR][1] = $TCS_SOUND_SFX
    ; Tire a la construction : la cutscene est reconstruite a chaque invocation.
    $aSteps[$iR][2] = SfxVariants_PickHandUp()
    $iR += 1

    $aSteps[$iR][0] = $TCS_END

    TeacherCutscene_Start($aSteps)
    Return True
EndFunc

; Delai (ms) entre le debut du jingle « Enseignez ! » et la reprise de la
; musique d'ambiance de l'ecole pendant l'arrivee en classe (issue #561).
Global Const $SCHOOL_ARRIVAL_MUSIC_DELAY_MS = 2000

; Appelee par la cinematique d'arrivee au moment de la banniere « Enseignez ! » :
; joue le jingle et programme la reprise de la musique de scene 2 s plus tard
; (la musique ayant ete coupee au debut de l'arrivee via Sound_HoldSceneMusic).
Func School_ArrivalPlayFightJingle($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($COURSE_ARRIVAL_JINGLE_SFX)
    Sound_ReleaseSceneMusicAfter($SCHOOL_ARRIVAL_MUSIC_DELAY_MS)
EndFunc

; Appelee par la cinematique d'arrivee juste apres que James dit T_GoodMorning
; (issue #652) : affiche le sprite "bonjour" et fait trembler l'ecran, comme
; a l'ouverture/fermeture de la porte (meme profil de shake, cf.
; TeacherCutscene_SetFlag / $SCHOOL_DOOR_SHAKE_*).
Func School_ArrivalShowGoodMorning($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    GoodMorningSplash_Trigger()
    TeacherCutscene_StartScreenShake(0, $SCHOOL_DOOR_SHAKE_DELTA_Y, $SCHOOL_DOOR_SHAKE_DURATION_MS, $SCHOOL_DOOR_SHAKE_OSCILLATIONS)
EndFunc

; Decalage (espace ancre eleve) entre la place assise et la position debout a
; cote de la chaise pendant l'attente de l'arrivee en classe (issue #652).
Global Const $SCHOOL_ARRIVAL_STAND_OFFSET_X = 11
Global Const $SCHOOL_ARRIVAL_STAND_OFFSET_Y = 3

; Leve tous les eleves de la classe active, debout a cote de leur chaise
; (issue #652). Appelee en synchrone au tout debut de la cinematique
; d'arrivee, cachee par le fondu noir initial.
Func School_ArrivalStandAllStudents()
    ; Regard par defaut a gauche au debut de l'attente (issue #707) : reset avant
    ; que la cinematique ne le passe a droite (scooter) ou le laisse (couloir).
    StudentArrival_SetHeadLookRight(False)
    For $i = 0 To UBound($g_aStudents) - 1
        StudentWalk_StandBeside($i, $SCHOOL_ARRIVAL_STAND_OFFSET_X, $SCHOOL_ARRIVAL_STAND_OFFSET_Y)
    Next
EndFunc

; Rassoit tous les eleves debout depuis School_ArrivalStandAllStudents : le
; cours commence vraiment (issue #652). Depart echelonne (StudentSit_EnqueueAll,
; fourchette $STUDENT_SIT_STAGGER_MAX_MS) pour un mouvement plus organique.
Func School_ArrivalSeatAllStudents($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentSit_EnqueueAll()
EndFunc

; Fin de la mise en scene d'entree (US #900) : le cours commence, le bandeau
; vie/ennui reapparait en meme temps que le splash « Enseignez ! ». Le drapeau
; n'entre pas dans la cle de fraicheur du cache de groupe, la bascule impose
; donc une invalidation (deux bascules par cours, hors boucle de rendu).
; Idempotent : sert aussi de filet de securite en fin de cinematique.
Func School_ArrivalRevealStudentBars($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bStudentBarsHiddenUntilFight Then Return
    $g_bStudentBarsHiddenUntilFight = False
    Render_InvalidateAllCaches()
EndFunc

; Regards des eleves debout pendant l'arrivee (issue #707) : au passage du
; scooter ils regardent a droite (tete flippee), quand James marche dans le
; couloir ils regardent a gauche (orientation par defaut). Seule la tete pivote
; (corps fixe), tous en meme temps. Wrappers TCS_CALL (4 args, ignores).
Func School_ArrivalStudentsLookLeft($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentArrival_SetHeadLookRight(False)
EndFunc

Func School_ArrivalStudentsLookRight($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentArrival_SetHeadLookRight(True)
EndFunc

; Cinematique d'arrivee en classe. Les coords ci-dessous sont volontaires-
; ment locales a la fonction pour etre retouchees facilement.
Func School_BuildArrivalCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iRoomX = Int($g_tScene[$SCENE_ACTIVE_ROOM_X])
    Local $iRoomY = Int($g_tScene[$SCENE_ACTIVE_ROOM_Y])
    Local $iViewWidth = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH]
    If $iViewWidth <= 0 Then
        $iViewWidth = $GAME_VIEW_WIDTH
    EndIf
    Local $iBaseCameraX = $g_tScene[$SCENE_ROOM_CENTER_X] - Int(($iViewWidth / $WORLD_RENDER_SCALE) / 2) + 12
    Local $iBaseCameraY = $g_tScene[$SCENE_ROOM_CENTER_Y] - Int($g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] / 2) - 21

    Local $iFadeInMs = 800
    Local $iCameraTravelMs = 2000
    Local $iDoorOpenMs = 350
    Local $iJamesFadeMs = 180
    Local $iSayMs = 1200
    Local $iSplashMs = 1200
    Local $iStandBackMs = 100

    ; Replique de debut de cours tiree au hasard (m_start_native) ; duree = ~1 s
    ; pour 3 mots (les phrases sont plus longues que l'ancien "Allons-y.").
    Local $sStartNativeSay = L10n_Random("m_start_native")
    Local $iStartNativeSayMs = TeacherCutscene_SayDurationMs($sStartNativeSay)

    Local $iCameraIntroX = $iBaseCameraX + 42
    Local $iCameraIntroY = $iBaseCameraY
    Local $iCameraDoorX = $iBaseCameraX - 70
    Local $iCameraDoorY = $iBaseCameraY - 19
    Local $iCameraBoardX = $iBaseCameraX
    Local $iCameraBoardY = $iBaseCameraY

    ; Arrivee en scooter (issue #701) : une fois sur deux (cible ; force a 100%
    ; pour l'instant, cf. $JAMES_SCOOTER_ARRIVAL_CHANCE), James debarque en
    ; scooter. Avant le traveling classique vers la porte, la camera fait un
    ; petit traveling bas-droite (+40, +20), joue le passage du scooter, puis
    ; repart vers la porte (position de l'intro classique).
    Local $bScooterArrival = (Random(1, 100, 1) <= $JAMES_SCOOTER_ARRIVAL_CHANCE)
    Local $iCameraScooterX = $iCameraIntroX + 40
    Local $iCameraScooterY = $iCameraIntroY + 20
    Local $iScooterCamTravelMs = 700
    Local $iScooterPassMs = 2800
    ; Masque James (sprite pieton) des le fondu d'entree en variante scooter :
    ; il ne reapparait qu'a la porte, apres le passage (JamesScooter_End).
    JamesScooter_SetTeacherHidden($bScooterArrival)

    Local $iJamesCorridorStartX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_JAMES_COULOIR)
    Local $iJamesCorridorStartY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_JAMES_COULOIR)
    Local $iJamesInsideX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR)
    Local $iJamesInsideY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR)

    Room_ResetCutsceneCamera()
    $g_bSchoolIntroDoorOpen = False
    $g_tScene[$SCENE_PROF_X] = $iJamesCorridorStartX
    $g_tScene[$SCENE_PROF_Y] = $iJamesCorridorStartY
    Teacher_SetAnimation($JAMES_ANIM_BACK_STAND)
    $g_tScene[$SCENE_PROF_FRAME] = 0
    TeacherCutscene_ForceSceneFadeOverlay(1.0, $FADE_COLOR)
    ; Les eleves attendent debout a cote de leur chaise jusqu'au "bonjour"
    ; (issue #652) ; masque par le fondu noir initial ci-dessus.
    School_ArrivalStandAllStudents()

    ; Arrivee de l'assistant de cours (issue #615) : peu apres James, la porte
    ; se rouvre (sfx), l'assistant apparait en fondu cote classe, la porte se
    ; referme, puis il attend a gauche de James. Entierement ASYNCHRONE : le
    ; TCS_CALL AssistVisual_ArrivalBegin arme une timeline geree par
    ; AssistVisual_Update, la cinematique de James n'est jamais mise en pause
    ; (no-op sans assistant).
    Local $aSteps[39][$TCS_COLS] = [ _
            [$TCS_CAMERA_JUMP, $iCameraIntroX, $iCameraIntroY, 0, 0, 0], _
            [$TCS_TELEPORT, $iJamesCorridorStartX, $iJamesCorridorStartY, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_IN, $iFadeInMs, $FADE_COLOR, 0, 0], _
            [$TCS_CALL, "CourseArrivalBanner_Trigger", 0, 0, 0, 0], _
            [$TCS_CALL, "School_ArrivalStudentsLookLeft", 0, 0, 0, 0], _
            [$TCS_CAMERA_TRAVEL, $iCameraDoorX, $iCameraDoorY, $iCameraTravelMs, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR_EXT, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_CRAVATE, 0, 0, 1, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "school_intro_door_open", 1, 0, 0, 0], _
            [$TCS_WAIT, $iDoorOpenMs, 0, 0, 0, 0], _
            [$TCS_FADE, $TCS_FADE_OUT, $iJamesFadeMs, 0, 0, 0], _
            [$TCS_TELEPORT, $iJamesInsideX, $iJamesInsideY, 0, 0, 0], _
            [$TCS_SET_FLAG, "school_intro_door_open", 0, 0, 0, 0], _
            [$TCS_FADE, $TCS_FADE_IN, $iJamesFadeMs, 0, 0, 0], _
            [$TCS_CAMERA_TRAVEL, $iCameraBoardX, $iCameraBoardY, $iCameraTravelMs, 0, 0], _
            [$TCS_CALL, "AssistVisual_ArrivalBegin", 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BONJOUR, 0, 0, 0], _
            [$TCS_WAIT, 100, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_GoodMorning"), $iSayMs, 1, 0, 0], _
            [$TCS_WAIT, 1000, 0, 0, 0, 0], _
            [$TCS_CALL, "School_ArrivalShowGoodMorning", 0, 0, 0, 0], _
            [$TCS_WAIT, 1000, 0, 0, 0, 0], _
            [$TCS_CALL, "School_ArrivalSeatAllStudents", 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DESKTOP, 0, 0, 0], _
            [$TCS_SAY, $sStartNativeSay, $iStartNativeSayMs, 1, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_CROISE, 0, 0, 1, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, 0], _
            [$TCS_WAIT, $iStandBackMs, 0, 0, 0, 0], _
            [$TCS_SCREEN_SHAKE, 0, 2, 500, 0, 0], _
            [$TCS_CALL, "School_ArrivalPlayFightJingle", 0, 0, 0, 0], _
            [$TCS_CALL, "School_ArrivalRevealStudentBars", 0, 0, 0, 0], _
            [$TCS_SPLASH_SCREEN, L10n_Get("Fight"), $iSplashMs, 0xFFE82D1B, 0xFF400700, $TCS_SPLASH_EDGE_LEFT, $TCS_SPLASH_MODE_CENTER], _
            [$TCS_CALL, "AssistVisual_ArrivalGoPost", 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_SCRIBE, 0, 0, 0, 1], _
            [$TCS_WAIT, 1000, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]

    If $bScooterArrival Then
        ; Inseres juste apres le fondu d'entree (index 2), AVANT le CALL du banner
        ; "cours de X / salle 42" : detour camera bas-droite, passage du scooter
        ; (+ SFX + masquage de James via JamesScooter_ArrivalBegin), attente du
        ; passage, puis JamesScooter_End (re-affiche James). Le banner et le
        ; traveling vers la porte suivent : le banner se declenche donc au moment
        ; ou James se met a marcher dans le couloir, comme en arrivee classique.
        ; WAIT_CALL : on attend en plus la fin du SFX du scooter (timeout de
        ; securite) avant de re-afficher James, pour que le son ne deborde pas sur
        ; la marche dans le couloir.
        Local $aScooterSteps[6][$TCS_COLS] = [ _
                [$TCS_CAMERA_TRAVEL, $iCameraScooterX, $iCameraScooterY, $iScooterCamTravelMs, 1, 0], _
                [$TCS_CALL, "JamesScooter_ArrivalBegin", 0, 0, 0, 0], _
                [$TCS_CALL, "School_ArrivalStudentsLookRight", 0, 0, 0, 0], _
                [$TCS_WAIT, $iScooterPassMs, 0, 0, 0, 0], _
                [$TCS_WAIT_CALL, "JamesScooter_IsSfxFinished", 8000, 0, 0, 0], _
                [$TCS_CALL, "JamesScooter_End", 0, 0, 0, 0] _
                ]
        $aSteps = School_InsertCutsceneSteps($aSteps, 2, $aScooterSteps)
    EndIf

    Return $aSteps
EndFunc

; Insere $aInsert dans $aSteps juste apres l'index $iAfter (les deux tableaux
; ont $TCS_COLS colonnes). Utilise pour greffer la variante scooter (issue #701)
; dans la timeline d'arrivee sans dupliquer le bloc de steps classique.
Func School_InsertCutsceneSteps($aSteps, $iAfter, $aInsert)
    Local $iOld = UBound($aSteps, 1)
    Local $iAdd = UBound($aInsert, 1)
    Local $aMerged[$iOld + $iAdd][$TCS_COLS]
    Local $iWrite = 0
    For $iRow = 0 To $iOld - 1
        For $iCol = 0 To $TCS_COLS - 1
            $aMerged[$iWrite][$iCol] = $aSteps[$iRow][$iCol]
        Next
        $iWrite += 1
        If $iRow = $iAfter Then
            For $iIns = 0 To $iAdd - 1
                For $iCol = 0 To $TCS_COLS - 1
                    $aMerged[$iWrite][$iCol] = $aInsert[$iIns][$iCol]
                Next
                $iWrite += 1
            Next
        EndIf
    Next
    Return $aMerged
EndFunc

; Sequence d'entree en cours : arme le passage de bus, differe le tirage de la
; main jusqu'a la fin de la cinematique (issue #325, slots vides pendant l'entree)
; puis lance la cinematique d'arrivee. Appelee a chaque passage en classe, que ce
; soit via Scene_SetActiveScene ou directement au tout premier choix de mission
; d'une sauvegarde (scene deja l'ecole, issue #417).
Func School_BeginCourseArrival()
    Log_Info("Debut de cours " & (Int($g_tMission[$MISSION_COURSES_ELAPSED]) + 1) & "/" & Int($g_tMission[$MISSION_MAX_ROUNDS]) & _
            ", " & Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE]))
    ; Coupe la musique d'ambiance des l'entree en classe (issue #561) : silence
    ; jusqu'au jingle « Enseignez ! », qui reprogramme la reprise a +2 s. Fait
    ; ici (avant la 1re frame en scene) pour eviter tout blip de la musique ecole.
    Sound_HoldSceneMusic()
    Bus_ResetForCourse()
    ; Cadences des acteurs de rue (passant, skateboarder, voleur, vieux, motard)
    ; et scooter de James remis a zero pour le cours qui demarre (issue #1021) :
    ; leurs automates ne tournent qu'en scene ecole, sans ce rearmement les
    ; timers armes avant le off-class sont tous echus a l'arrivee et les cinq
    ; acteurs surgissent dans la meme frame. Avant la cinematique d'arrivee, qui
    ; relance le scooter (JamesScooter_ArrivalBegin) dans la variante concernee.
    StreetActor_ResetAll()
    JamesScooter_Reset()
    ; Coupe toute roulette encore en cours (et son SFX) avant l'entree : sinon
    ; une roulette residuelle finirait son animation/ses sons pendant la
    ; cinematique. La seule roulette doit etre celle du tirage de fin (#417).
    SkillRoulette_Finish()
    SkillRoulette_FinishActionSlot()
    Skills_BeginArrivalRollDefer()
    ; Masque le bandeau vie/ennui des eleves (US #900) : il ne revient qu'au
    ; splash « Enseignez ! ». Invalidation pour purger les composites de table
    ; ou il etait cuit.
    $g_bStudentBarsHiddenUntilFight = True
    Render_InvalidateAllCaches()
    School_StartArrivalCutscene()
EndFunc

Func School_StartArrivalCutscene()
    Local $aSteps = School_BuildArrivalCutscene()
    TeacherCutscene_Start($aSteps, "School_OnArrivalCutsceneEnd")
EndFunc

Func School_OnArrivalCutsceneEnd()
    Room_ResetCutsceneCamera()
    $g_bSchoolIntroDoorOpen = False
    ; Filet de securite (issue #701) : si la variante scooter a ete ecourtee
    ; avant JamesScooter_End, on re-affiche James et on nettoie le scooter.
    JamesScooter_Reset()
    ; Filet de securite (issue #561) : normalement la reprise de la musique est
    ; programmee par le jingle « Enseignez ! » (+2 s) et s'applique meme apres la
    ; fin de la cinematique. Si la retenue est encore active sans reprise
    ; programmee (cinematique ecourtee avant le splash), on la leve ici.
    Sound_ReleaseSceneMusicIfUnscheduled()
    ; Meme logique pour le bandeau vie/ennui (US #900) : normalement revele par
    ; le step qui precede le splash, on le remet ici si la cinematique a ete
    ; ecourtee avant.
    School_ArrivalRevealStudentBars()
    Render_InvalidateAllCaches()
    Teacher_StopSpecialAnimation()
    ; Maintenant seulement, on tire la main : Skills_RollTurnHand lance la
    ; roulette dans la foulee (issue #325).
    Skills_EndArrivalRollDefer()
    Skills_RollTurnHand()
EndFunc

; ============================================================================
; Cinematique de fin de cours (issue #638) : la cloche sonne, James libere la
; classe, les eleves sortent en courant par la porte, James range son cours et
; repart dans le couloir, puis le bilan s'affiche (callback de fin).
; Deux variantes selon la cause de fin : sablier epuise (VICTORY_TIMEOUT,
; teintes rouges, splash [TimeOut], repliques m_endGameLose) ou victoire
; parfaite (VICTORY_PERFECT, teintes jaunes, splash [Win], repliques
; m_endGameWin). Le craquage nerveux (GAMEOVER) garde sa propre cinematique
; (CrisisCutscene) et ne passe pas par ici.
; ============================================================================

; Splash type [Fight] : texte / contour selon la variante.
Global Const $COURSE_END_SPLASH_TIMEOUT_COLOR = 0xFFF1365B
Global Const $COURSE_END_SPLASH_TIMEOUT_OUTLINE_COLOR = 0xFF4B0A15
Global Const $COURSE_END_SPLASH_WIN_COLOR = 0xFFFFD515
Global Const $COURSE_END_SPLASH_WIN_OUTLINE_COLOR = 0xFF665600

; Voile colore sur toute la zone de jeu (HUD non affecte : calque UNDER_HUD) :
; couleur selon la variante, opacite fixe (equivalent du canal alpha 0x20 de
; l'US) et fondu de disparition des le depart.
Global Const $COURSE_END_VEIL_TIMEOUT_COLOR = 0xFF0000
Global Const $COURSE_END_VEIL_WIN_COLOR = 0xFFFF00
Global Const $COURSE_END_VEIL_ALPHA_PCT = 30    ; ~ 0x20/255
Global Const $COURSE_END_VEIL_FADE_MS = 2000

; « Driiiing !!! » au-dessus de la porte (style [Resist] : texte + contour) :
; couleurs fixes quelle que soit la variante, montee de 4 px en fondu sur 2 s.
Global Const $COURSE_END_RING_TEXT_COLOR = 0xFFFFD515
Global Const $COURSE_END_RING_OUTLINE_COLOR = 0xFF665600
Global Const $COURSE_END_RING_RISE_PX = 4
Global Const $COURSE_END_RING_LIFE_MS = 2000
Global Const $COURSE_END_RING_OFFSET_Y = -10     ; au-dessus du haut de la porte

; Sortie des eleves : tremblement vertical de l'ecran arme large puis coupe
; explicitement des que la classe est vide (duree reelle inconnue a l'avance),
; et garde-fou sur l'attente si un eleve n'atteignait jamais la porte.
Global Const $COURSE_END_SHAKE_DELTA_Y = 2
Global Const $COURSE_END_SHAKE_MAX_MS = 60000
Global Const $COURSE_END_EXIT_TIMEOUT_MS = 30000

Global $g_bCourseEndCutsceneRunning = False
; Cause de fin memorisee pour le callback (0 = $MISSION_END_CAUSE_NONE).
Global $g_iCourseEndCutsceneCause = 0

; Lance la cinematique si la cause s'y prete (fins victorieuses uniquement).
; Retourne False si le bilan doit etre declenche directement, comme avant
; cette US : game over, hors classe, ou autre cinematique deja en cours.
Func School_TryStartCourseEndCutscene($iCause)
    If $iCause <> $MISSION_END_CAUSE_VICTORY_TIMEOUT And $iCause <> $MISSION_END_CAUSE_VICTORY_PERFECT Then
        Return False
    EndIf
    If Not Scene_IsSchool() Then
        Return False
    EndIf
    If TeacherCutscene_IsActive() Then
        Return False
    EndIf

    $g_bCourseEndCutsceneRunning = True
    $g_iCourseEndCutsceneCause = $iCause
    ; Une animation native encore en cours (pilule, eponge...) bloquerait le
    ; tick de la cinematique dans Teacher_UpdateSpecialAnimation.
    Teacher_StopSpecialAnimation()
    Local $aSteps = School_BuildCourseEndCutscene($iCause)
    TeacherCutscene_Start($aSteps, "School_OnCourseEndCutsceneEnd")
    Return True
EndFunc

Func School_IsCourseEndCutsceneRunning()
    ; Filet : une cinematique stoppee sans passer par son callback (ex.
    ; TeacherCutscene_Stop via l'editeur de cinematiques) ne doit pas retenir
    ; indefiniment le bilan — la cause pendante reprend alors le circuit direct.
    If $g_bCourseEndCutsceneRunning And Not TeacherCutscene_IsActive() Then
        $g_bCourseEndCutsceneRunning = False
    EndIf
    Return $g_bCourseEndCutsceneRunning
EndFunc

Func School_BuildCourseEndCutscene($iCause)
    Local $bTimeout = ($iCause = $MISSION_END_CAUSE_VICTORY_TIMEOUT)
    Local $sSplashText = L10n_Get($bTimeout ? "TimeOut" : "Win")
    Local $iSplashColor = ($bTimeout ? $COURSE_END_SPLASH_TIMEOUT_COLOR : $COURSE_END_SPLASH_WIN_COLOR)
    Local $iSplashOutline = ($bTimeout ? $COURSE_END_SPLASH_TIMEOUT_OUTLINE_COLOR : $COURSE_END_SPLASH_WIN_OUTLINE_COLOR)
    Local $iVeilColor = ($bTimeout ? $COURSE_END_VEIL_TIMEOUT_COLOR : $COURSE_END_VEIL_WIN_COLOR)

    Local $iSplashMs = 2000
    Local $iJamesFadeMs = 180

    Local $sAllowExitSay = L10n_Get("T_AllowExit")
    Local $iAllowExitSayMs = TeacherCutscene_SayDurationMs($sAllowExitSay)
    ; Replique de sortie tiree au hasard selon la variante.
    Local $sFinalSay = L10n_Random($bTimeout ? "m_endGameLose" : "m_endGameWin")
    Local $iFinalSayMs = TeacherCutscene_SayDurationMs($sFinalSay)

    Local $iJamesOutsideX = ScenePath_GetNodeWorldX($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR_EXT)
    Local $iJamesOutsideY = ScenePath_GetNodeWorldY($SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR_EXT)

    ; Deroule (synchronicite de l'US #638) : sonnerie + voile poses
    ; instantanement, malus de la classe dissipes par la cloche (issue #889),
    ; fondu du voile en 2 s ASYNC (l'attente de 500 ms court en
    ; parallele), Driiiing au-dessus de la porte (async), splash TimeOut/Win
    ; (async), James devant son bureau annonce la sortie (async : la porte
    ; s'ouvre pendant qu'il parle), les eleves courent dehors (sync : foule +
    ; tremblement vertical jusqu'a la classe vide), derniere replique (async :
    ; James part vers la porte en parlant), sortie par la porte (fondu +
    ; teleportation couloir, porte refermee) puis descente du couloir le long
    ; de la salle (ligne de CorridorProf).
    Local $aSteps[29][$TCS_COLS] = [ _
            [$TCS_SOUND, $TCS_SOUND_MUSIC_PAUSE, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/42__SFX_ring.wav", 0, 0, 0], _
            [$TCS_OVERLAY, $TCS_OVERLAY_UNDER_HUD, $COURSE_END_VEIL_ALPHA_PCT, $iVeilColor, 0, 0], _
            [$TCS_CALL, "School_CourseEndSpawnRingText", 0, 0, 0, 0], _
            [$TCS_CALL, "School_CourseEndClearStudentStates", 0, 0, 0, 0], _
            [$TCS_WAIT, 500, 0, 0, 0, 0], _
            [$TCS_OVERLAY, $TCS_OVERLAY_UNDER_HUD, 0, $iVeilColor, $COURSE_END_VEIL_FADE_MS, 1], _
            [$TCS_WAIT, 500, 0, 0, 0, 0], _
            [$TCS_SPLASH_SCREEN, $sSplashText, $iSplashMs, $iSplashColor, $iSplashOutline, $TCS_SPLASH_EDGE_LEFT, $TCS_SPLASH_MODE_CENTER], _
            [$TCS_WAIT, 1000, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DESKTOP, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, 0], _
            [$TCS_SAY, $sAllowExitSay, $iAllowExitSayMs, 1, 0, 0], _
            [$TCS_SET_FLAG, "school_intro_door_open", 1, 0, 0, 0], _
            [$TCS_CALL, "StudentExit_BeginAll", 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/66__SFX_crowd.wav", 0, 0, 0], _
            [$TCS_SCREEN_SHAKE, 0, $COURSE_END_SHAKE_DELTA_Y, $COURSE_END_SHAKE_MAX_MS, 0, 0], _
            [$TCS_WAIT_CALL, "StudentExit_AllGone", $COURSE_END_EXIT_TIMEOUT_MS, 0, 0, 0], _
            [$TCS_CALL, "School_CourseEndStopScreenShake", 0, 0, 0, 0], _
            [$TCS_SAY, $sFinalSay, $iFinalSayMs, 1, 0, 0], _
            [$TCS_WAIT, 500, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_DOOR, 0, 0, 0], _
            [$TCS_FADE, $TCS_FADE_OUT, $iJamesFadeMs, 0, 0, 0], _
            [$TCS_TELEPORT, $iJamesOutsideX, $iJamesOutsideY, 0, 0, 0], _
            [$TCS_SET_FLAG, "school_intro_door_open", 0, 0, 0, 0], _
            [$TCS_FADE, $TCS_FADE_IN, $iJamesFadeMs, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_JAMES_COULOIR, 0, 0, 0], _
            [$TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Wrapper TCS_CALL : « Driiiing !!! » au-dessus de la porte de la salle active,
; style [Resist] (texte + contour), montee de $COURSE_END_RING_RISE_PX px en
; fondu sur $COURSE_END_RING_LIFE_MS (asynchrone, sans derive horizontale).
Func School_CourseEndSpawnRingText($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iDoorWorldX = Int($g_tScene[$SCENE_ACTIVE_ROOM_X]) + $CLASSROOM_DOOR_OFFSET_X + Render_GetAssetWidth($ASSET_DOOR_CLOSE_2)
    Local $iDoorWorldY = Int($g_tScene[$SCENE_ACTIVE_ROOM_Y]) + $CLASSROOM_DOOR_OFFSET_Y + $COURSE_END_RING_OFFSET_Y
    Teacher_SpawnFloatingTextAt(Render_WorldToScreenX($iDoorWorldX), Render_WorldToScreenY($iDoorWorldY), _
            L10n_Get("RingSound"), $COURSE_END_RING_TEXT_COLOR, $COURSE_END_RING_OUTLINE_COLOR, _
            $COURSE_END_RING_RISE_PX, 0, $COURSE_END_RING_LIFE_MS, 0)
EndFunc

; Wrapper TCS_CALL : la cloche dissipe les malus de toute la classe (KO,
; Endormi et tout autre etat de type <= 0, issue #889) — les eleves retrouvent
; leur visage normal avant le splash de fin. Aucune invalidation explicite :
; Student_InvalidateStatusVisuals (appele par le retrait d'etat) perime les
; icones d'etat, et Student_EnsureCompositeLower/Upper voient le changement
; d'yeux / bouche / pose de bras des la frame suivante.
Func School_CourseEndClearStudentStates($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    For $i = 0 To UBound($g_aStudents) - 1
        Student_ClearNegativeAndCriticalEffects($i)
    Next
EndFunc

; Wrapper TCS_CALL : coupe le tremblement d'ecran arme pour la sortie des
; eleves (sa duree reelle depend du dernier eleve arrive a la porte).
Func School_CourseEndStopScreenShake($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_hTeacherCutsceneScreenShakeTimer = 0
    $g_iTeacherCutsceneScreenShakeDurationMs = 0
EndFunc

; Fin de la cinematique : declenche le bilan de fin de cours avec la cause
; memorisee (meme patron que CrisisCutscene_OnEnd). Passe aussi par le
; fast-forward de fermeture du jeu (TeacherCutscene_SkipToEnd), qui execute
; les steps porteurs d'etat puis ce callback avant la sauvegarde.
Func School_OnCourseEndCutsceneEnd()
    $g_bCourseEndCutsceneRunning = False
    $g_bSchoolIntroDoorOpen = False
    Render_InvalidateAllCaches()
    Local $iCause = $g_iCourseEndCutsceneCause
    $g_iCourseEndCutsceneCause = $MISSION_END_CAUSE_NONE
    $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE
    If MissionEnd_IsActive() Then Return
    MissionEnd_Trigger($iCause)
EndFunc
