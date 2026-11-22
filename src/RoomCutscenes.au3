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
    $g_iShareChairAnimDurationMs = $SHARE_CHAIR_ANIM_DURATION_MS
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_NONE
    $g_hShareChairAnimTimer = 0
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_StartShareChairPush($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimDurationMs = $SHARE_CHAIR_ANIM_DURATION_MS
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_PUSHING
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_StartShareChairReturn($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimDurationMs = $SHARE_CHAIR_RETURN_DURATION_MS
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_RETURNING_TO_COMPUTER
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

; Sortie de la chaise (l. 6516, issue #1355) : chair.pull(0, 0.5) la pose d'un
; coup, reculee d'une demi-case, puis « 500 >> chair.pull(0,0, 300) » la remet
; en place pendant que James s'en va. Les deux temps tiennent dans l'etat
; REPUSHING (pose, $SHARE_CHAIR_EXIT_HOLD_MS) puis RETURNING_TO_BASE.
Func Room_StartShareChairExitPush($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimDurationMs = $SHARE_CHAIR_EXIT_HOLD_MS
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_REPUSHING
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

Func Room_StartShareChairReturnToBase($iSceneType = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_iShareChairSceneType = Int($iSceneType)
    $g_iShareChairAnimDurationMs = $SHARE_CHAIR_EXIT_RETURN_MS
    $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_RETURNING_TO_BASE
    $g_hShareChairAnimTimer = TimerInit()
    $g_bShareChairVisualStateDirty = True
EndFunc

; La chaise est-elle sortie ou en route vers sa place, apres l'action ?
Func Room_IsShareChairLeaving()
    Return ($g_iShareChairAnimState = $SHARE_CHAIR_ANIM_REPUSHING Or $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_RETURNING_TO_BASE)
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

; En sortant de la chaise, James passe devant elle des que ses pieds sont plus
; bas que le seuil $iChairBottomY (monde, mi-hauteur de la chaise) (issue #1179).
; Un changement de reponse invalide la couche statique, ou la chaise est cuite
; quand elle passe derriere James.
Global $g_iShareChairBehindLast = -1
Func Room_IsTeacherBehindShareChairAt($iSceneType, $iChairBottomY)
    Local $bBehind = Room_IsTeacherBehindShareChairForScene($iSceneType)
    If $bBehind And $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_EXIT Then
        $bBehind = ($g_tScene[$SCENE_PROF_Y] < $iChairBottomY)
    EndIf
    Local $iBehind = ($bBehind ? 1 : 0)
    If $iBehind <> $g_iShareChairBehindLast Then
        $g_iShareChairBehindLast = $iBehind
        $g_bShareChairVisualStateDirty = True
    EndIf
    Return $bBehind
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
            $fProgress = TimerDiff($g_hShareChairAnimTimer) / $g_iShareChairAnimDurationMs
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
            $fProgress = TimerDiff($g_hShareChairAnimTimer) / $g_iShareChairAnimDurationMs
            If $fProgress >= 1.0 Then
                $fProgress = 1.0
                $g_iShareChairAnimState = $SHARE_CHAIR_ANIM_NONE
                $iAnimState = $SHARE_CHAIR_ANIM_NONE
                $g_bShareChairVisualStateDirty = True
                Return False
            EndIf
            Return True

        Case $SHARE_CHAIR_ANIM_REPUSHING
            ; Posee a pull(0, 0.5) ; le delai ecoule, elle repart vers sa place.
            If $g_hShareChairAnimTimer = 0 Or TimerDiff($g_hShareChairAnimTimer) >= $g_iShareChairAnimDurationMs Then
                Room_StartShareChairReturnToBase($g_iShareChairSceneType)
                $iAnimState = $SHARE_CHAIR_ANIM_RETURNING_TO_BASE
            EndIf
            $fProgress = 0.0
            Return True

        Case $SHARE_CHAIR_ANIM_RETURNING_TO_BASE
            If $g_hShareChairAnimTimer = 0 Then
                Room_ResetShareChairAnimation()
                Return False
            EndIf
            $fProgress = TimerDiff($g_hShareChairAnimTimer) / $g_iShareChairAnimDurationMs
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

; Demarre la cutscene REST sur la scene donnee, vers le node de canape donne :
; marche jusqu'au pied du canape, installation, soin, puis descente.
; Le deroule suit les deux partitions de l'original, pull compris (issues #1343,
; #1348).
;
; Chez soi (TAction.Rest, Manager.hx l. 6388) :
;     t.goto(sofa.getStandPoint()) > end;
;     t.setDir(2); t.pull(0, -0.3, 100); 100;
;     t.setAnim(TA_UpSofa); 300;
;     t.setDir(1); t.setAnim(TA_SitSofa);
;     200>>t.setShadow(false); t.pull(0.2, -1.2, 300); 1000;
; puis, le soin joue (L_TeacherHeal : 500 + 500 ms) :
;     600; t.setDir(2); t.pull(-0.5, -0.7); t.pull(-0.1, -0.5, 200);
;     t.setAnim(TA_UpSofa); 200>>t.setShadow(true); 200;
;     t.pull(0,0,100); t.setAnim(); 200;
;
; En salle des profs (TAction.Coffee, l. 6419) :
;     t.goto(sofa.getStandPoint()); end;
;     t.setDir(1); 200; t.setAnim(TA_SitSofa);
;     200>>t.setShadow(false); 300>>SBANK.teacherHit01().play(0.3); 1000;
; puis, le soin joue :
;     600; t.setDir(1); t.pull(-0.5, 0.2); t.pull(-0.1, 0.2, 200);
;     t.setAnim(TA_UpSofa); 200>>t.setShadow(true); 200;
;     t.pull(0,0,100); t.setAnim(); 200;
;
; James reste donc au pied du canape : chez soi il lui tourne le dos (dir 2),
; recule d'un tiers de case, prend la pose « up », puis glisse sur l'assise en
; s'asseyant (dir 1). Les pull sont des $TCS_PULL, comptes depuis le point d'arret
; du canape ; pull(0, 0) l'y ramene, il n'y a plus de marche de retour.
;
; Direction des poses : SkillScoreUnits_DirIsFlipped (issue #1350). Sans miroir,
; la feuille montre dir 1 ; dir 2 est la feuille retournee. Recoupe par
; L_TeacherHeal (l. 5027) : assis en dir 1, le corps de James est 15 px a GAUCHE
; de son point (dx = -15), comme la pose « relax » de la feuille sans miroir.
;
; prof_resting est arme tant que James est assis (pose RELAX, HUD bloque, soin
; decale sur son corps) et desarme AVANT qu'il se releve : sinon
; Teacher_StopSpecialAnimation (appele par Room_OnRestEnd) reforcerait RELAX.
; C'est seulement une fois descendu et debout que Room_OnRestEnd enchaine la
; transition pyjama.
Global Const $ROOM_REST_SFX_SIT = "assets/sounds/sfx/64__SFX_teacherHit01.wav"
Global Const $ROOM_REST_SIT_VOLUME = 0.3
; Duree du retour de soin de l'original (L_TeacherHeal l. 5026 : 500 puis 500).
Global Const $ROOM_REST_HEAL_MS = 1000

Func Room_BuildRestCutscene($iSceneType = 0, $iCouchNode = 0, $iArg3 = 0, $iArg4 = 0)
    Local $bHome = (Int($iSceneType) = $SCENE_TYPE_HOME)
    ; La montee et la descente : setDir(2) chez soi, setDir(1) en salle des profs.
    Local $iUpFlip = (SkillScoreUnits_DirIsFlipped($bHome ? 2 : 1) ? 1 : 0)
    ; Assis : setDir(1) dans les deux pieces.
    Local $iSitFlip = (SkillScoreUnits_DirIsFlipped(1) ? 1 : 0)
    Local $aSteps[36][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $iSceneType, $iCouchNode)
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, $iUpFlip)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, $iUpFlip)
    If $bHome Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iCouchNode, 0, -0.3, 100)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 100)
        SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_UP, 0, 0, 0, $iUpFlip)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
    Else
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, $iSitFlip)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_RELAX, 0, 0, 0, $iSitFlip)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SET_FLAG, "prof_resting", 1)
    If $bHome Then SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iCouchNode, 0.2, -1.2, 300)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetTeacherShadow", 0)
    If $bHome Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $TEACHER_REST_DURATION_MS - 200)
    Else
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 100)
        SceneScore_AddStep($aSteps, $iRow, $TCS_SOUND, $TCS_SOUND_SFX, $ROOM_REST_SFX_SIT, $ROOM_REST_SIT_VOLUME)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $TEACHER_REST_DURATION_MS - 300)
    EndIf
    ; Le soin (L_TeacherHeal), entre le debut et la fin de l'action.
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_RestEffect")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $ROOM_REST_HEAL_MS)
    ; Fin de l'action.
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 600)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SET_FLAG, "prof_resting", 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, $iUpFlip)
    If $bHome Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iCouchNode, -0.5, -0.7, 0)
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iCouchNode, -0.1, -0.5, 200)
    Else
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iCouchNode, -0.5, 0.2, 0)
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iCouchNode, -0.1, 0.2, 200)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_UP, 0, 0, 0, $iUpFlip)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetTeacherShadow", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iCouchNode, 0, 0, 100)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, $iUpFlip)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

; t.setShadow(b) d'une cinematique : $iVisible = 0 coupe l'ombre de James.
Func Room_SetTeacherShadow($iVisible = 1, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Teacher_SetShadowHidden(Int($iVisible) = 0)
EndFunc

Func Room_StartRestCutscene($iSceneType, $iCouchNode, $iExitNode)
    Local $aSteps = Room_BuildRestCutscene($iSceneType, $iCouchNode, $iExitNode)
    TeacherCutscene_Start($aSteps, "Room_OnRestEnd")
EndFunc

Func Room_OnRestEnd()
    ; Fin commune des actions d'intercours (issue #812) : termine le mode
    ; "special anim" et consomme le tour. James a deja quitte le canape (revenu
    ; sur son point d'arret) et prof_resting a ete desarme en fin de cinematique de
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

; Durees du clip « colis » (TA_Pocket) a l'aller et au retour, et volume du
; premier bruit d'ecriture (SBANK.write().play(0.3)).
Global Const $ROOM_CORRECT_POCKET_IN_MS = 400
Global Const $ROOM_CORRECT_POCKET_OUT_MS = 800
Global Const $ROOM_CORRECT_WRITE_VOLUME = 0.3
; Retour sur sa case, en glisse : t.pull(0,0, 600); ...; 600;
Global Const $ROOM_CORRECT_LEAVE_MS = 600

Func Room_BuildCorrectCutscene($iSceneType = 0, $iChairNode = 0, $iExitNode = 0, $iArg4 = 0)
    ; James reste assis pendant l'apparition sequentielle des prenoms "+0.5"
    ; (un par eleve recompense), avant de repartir vers la sortie. La duree
    ; couvre le dernier prenom seme + son fondu.
    Local $iNamesCount = UBound($g_aStudentsBeatenLastCourse)
    Local $iNamesHoldMs = 0
    If $iNamesCount > 0 Then
        $iNamesHoldMs = ($iNamesCount - 1) * $TEACHER_CORRECT_NAME_STAGGER_MS + $TCS_TAP_TEXT_LIFE_MS
    EndIf

    ; Correction des copies (TAction.HBonusReward / SRBonusReward, Manager.hx
    ; l. 6446, issues #1343, #1355). Debut :
    ;     t.gotoXY(2,5) > end;                (chez soi : t.gotoXY(5,3))
    ;     t.setDir(2); 100; 200 >> t.setDir(1);
    ;     t.pull(0.2, 0.8, 500); 500; t.pull(0.4, 1, 150); 200;
    ;                      (chez soi : pull(0.3, 1, 500); 500; pull(0.5, 1.2, 200); 200;)
    ;     t.setAnim(TA_Pocket); 400;
    ;     t.setAnim(TA_WriteDesk); SBANK.write().play(0.3); t.setShadow(false); 200;
    ; puis les notes (L_ExtraReward, Room_CorrectEffect), puis la fin :
    ;     500; t.setShadow(true); t.setAnim(TA_Pocket); 800;
    ;     t.setAnim(); t.pull(0,0, 600); 200 >> t.setDir(0); 600;
    ; Les pull sont des $TCS_PULL comptes depuis le point d'arret de la case :
    ; James ne marche pas pour repartir, il glisse vers sa case. TA_Pocket est le
    ; clip « colis » : James sort ses copies, puis les range. Le clip « correct »
    ; (#1141) pose la copie (1re image) puis boucle sur le geste du stylo ; son
    ; ombre est coupee par le rendu tant qu'il le joue.
    Local $bHome = ($iSceneType = $SCENE_TYPE_HOME)
    Local $aSteps[40][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $iSceneType, $iChairNode)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD)
    ; setDir(2) ; 100 ; puis setDir(1) 200 ms plus tard, pendant la 1re glisse.
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 100)
    If $bHome Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iChairNode, 0.3, 1, 500)
    Else
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iChairNode, 0.2, 0.8, 500)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
    If $bHome Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iChairNode, 0.5, 1.2, 200)
    Else
        SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iChairNode, 0.4, 1, 150)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_COLIS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $ROOM_CORRECT_POCKET_IN_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_CORRECT)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SOUND, $TCS_SOUND_SFX, $TEACHER_CORRECT_WRITE_SFX, $ROOM_CORRECT_WRITE_VOLUME)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_CorrectEffect")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetCorrectOverTable")
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_CORRECT)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $iNamesHoldMs)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_ResetCorrectOverTable")
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_CORRECT)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 500)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_COLIS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $ROOM_CORRECT_POCKET_OUT_MS)
    ; t.setAnim(); t.pull(0,0, 600); 200 >> t.setDir(0); 600;
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT)
    SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $iSceneType, $iExitNode, 0, 0, $ROOM_CORRECT_LEAVE_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 1, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_STAND)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $ROOM_CORRECT_LEAVE_MS - 200)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

Func Room_StartCorrectCutscene($iSceneType, $iChairNode, $iExitNode)
    Local $aSteps = Room_BuildCorrectCutscene($iSceneType, $iChairNode, $iExitNode)
    TeacherCutscene_Start($aSteps, "Room_OnCorrectEnd")
EndFunc

Func Room_CorrectEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Les notes montent une par une, synchronisees avec l'apparition des prenoms
    ; (meme stagger), chacune accompagnee de levelUp puis d'un bruit d'ecriture,
    ; comme L_ExtraReward (Teacher_UpdateCorrectCopiesGrades). Prenoms
    ; "Prenom +0.5" flottants au-dessus de James, un par eleve recompense.
    Teacher_StartCorrectCopiesGrades()
    Teacher_SpawnCorrectCopiesNames()
EndFunc

Func Room_OnCorrectEnd()
    ; Fin commune des actions d'intercours (issue #812) : termine le mode
    ; "special anim", libere la phase d'action et consomme le tour.
    OffClass_FinishAction()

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

; Partager son experience (TAction.SRMoreXp / HMoreXp, Manager.hx l. 6492, issue
; #1343). Debut :
;     t.goto( chair.getStandPoint() ) > end;
;     SBANK.windShort().play(0.2); chair.pull(0, 0.65, 500);
;     t.goto(chair.getPoint()) > end; t.setDir(0);
;     SBANK.windShort().play(0.1); chair.pull(0, 0.4, 100); 100;
;     chair.fl_visible = false; t.setAnim(TA_Type); 100;
;     SBANK.keyboard().play(0.5); 1200 >> SBANK.keyboard().play(0.5);
;     fx.symbols(t, Tx.KeyboardTypeSound, 8, true, 34); 1800;
; puis le gain d'XP, puis la fin :
;     600; chair.pull(0,0.5); SBANK.windShort().play(0.2); chair.fl_visible = true;
;     500 >> SBANK.windShort().play(0.1); 500 >> chair.pull(0,0, 300);
;     t.goto( chair.getStandPoint(), 1.2 ) > end;
; James repart aussitot la chaise sortie, a x 1.2 ; elle revient pendant qu'il
; marche (issue #1355).
; La chaise garde l'animation du jeu a la sortie ; sous James, elle revient en
; 100 ms comme dans l'original (issue #1348). Sons, volumes, frappe et attentes
; sont ceux de l'original.
; Entre le debut et la fin de l'action, l'original joue le gain d'XP (L_XP,
; l. 5963 : 800 ms, fx.xp, 700 ms -- GameFeedbackBook_Xp) : James reste assis ce
; temps-la, et le second bruit de clavier (2,6 s, parti a 1200 ms) s'eteint
; avant qu'il se leve.
Global Const $ROOM_SHARE_SFX_CHAIR = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $ROOM_SHARE_CHAIR_OUT_VOLUME = 0.2
Global Const $ROOM_SHARE_CHAIR_IN_VOLUME = 0.1
Global Const $ROOM_SHARE_SFX_KEYBOARD = "assets/sounds/sfx/41__SFX_keyboard.wav"
Global Const $ROOM_SHARE_KEYBOARD_VOLUME = 0.5
Global Const $ROOM_SHARE_KEYBOARD_SECOND_MS = 1200
; fx.symbols(..., 8, ...) : huit symboles de frappe.
Global Const $ROOM_SHARE_TAP_COUNT = 8
; Les symboles partent de l'ecran, comptes depuis le repere de la chaise.
Global Const $ROOM_SHARE_TAP_DX = 20
Global Const $ROOM_SHARE_TAP_DY = -22
; Duree du retour de jeu du gain d'XP (L_XP : 800 puis 700).
Global Const $ROOM_SHARE_XP_FEEDBACK_MS = 1500
; t.goto( chair.getStandPoint(), 1.2 ).
Global Const $ROOM_SHARE_LEAVE_MUL = 1.2

Func Room_BuildShareExperienceCutscene($iSceneType = 0, $iComputerExitNode = 0, $iComputerNode = 0, $iArg4 = 0)
    Local $aSteps[30][$TCS_COLS] = [ _
            [$TCS_CALL, "Room_ResetShareChairAnimation", 0, 0, 0, 0], _
            [$TCS_CALL, "Room_ResetShareChairDrawOrder", 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iComputerExitNode, 0, 0, 0], _
            [$TCS_CALL, "Room_SetTeacherBehindShareChair", $iSceneType, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $ROOM_SHARE_SFX_CHAIR, $ROOM_SHARE_CHAIR_OUT_VOLUME, 0, 0], _
            [$TCS_CALL, "Room_StartShareChairPush", $iSceneType, 0, 0, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iComputerNode, 0, 0, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD, 0, 0, 0], _
            [$TCS_FACE, 0, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_STAND, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $ROOM_SHARE_SFX_CHAIR, $ROOM_SHARE_CHAIR_IN_VOLUME, 0, 0], _
            [$TCS_CALL, "Room_StartShareChairReturn", $iSceneType, 0, 0, 0], _
            [$TCS_WAIT, $SHARE_CHAIR_RETURN_DURATION_MS, 0, 0, 0, 0], _
            [$TCS_ANIM, $JAMES_ANIM_BACK_ORDI, 0, 0, 0, 0], _
            [$TCS_WAIT, 100, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $ROOM_SHARE_SFX_KEYBOARD, $ROOM_SHARE_KEYBOARD_VOLUME, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $ROOM_SHARE_SFX_KEYBOARD, $ROOM_SHARE_KEYBOARD_VOLUME, $ROOM_SHARE_KEYBOARD_SECOND_MS, 0], _
            [$TCS_TAP_TEXT, L10n_Get("KeyboardTypeSound"), 0, $iComputerNode, $ROOM_SHARE_TAP_DX, $ROOM_SHARE_TAP_DY, $ROOM_SHARE_TAP_COUNT, 5], _
            [$TCS_WAIT, $TEACHER_SHARE_EXPERIENCE_HOLD_MS, 0, 0, 0, 0], _
            [$TCS_CALL, "Room_ShareExperienceEffect", 0, 0, 0, 0], _
            [$TCS_WAIT, $ROOM_SHARE_XP_FEEDBACK_MS, 0, 0, 0, 0], _
            [$TCS_WAIT, 600, 0, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $ROOM_SHARE_SFX_CHAIR, $ROOM_SHARE_CHAIR_OUT_VOLUME, 0, 0], _
            [$TCS_CALL, "Room_StartShareChairExitPush", $iSceneType, 0, 0, 0], _
            [$TCS_SOUND, $TCS_SOUND_SFX, $ROOM_SHARE_SFX_CHAIR, $ROOM_SHARE_CHAIR_IN_VOLUME, $SHARE_CHAIR_EXIT_HOLD_MS, 0], _
            [$TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT, 0, 0, 0], _
            [$TCS_MOVE_RESOLVED, "Room_ResolveShareExitPath", $iSceneType, $iComputerExitNode, $ROOM_SHARE_LEAVE_MUL, 0], _
            [$TCS_MOVE_NODE, $iSceneType, $iComputerExitNode, 0, $ROOM_SHARE_LEAVE_MUL, 0], _
            [$TCS_CALL, "Room_ResetShareChairDrawOrder", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Sortie de la chaise (issue #1179) : James descend en ligne droite du siege a
; son point d'arret, devant la chaise. Par la grille, le chemin partait de la
; case du siege et contournait la chaise par le haut.
Func Room_ResolveShareExitPath($iSceneType = 0, $iSpot = 0)
    Local $fX = 0, $fY = 0
    If Not NavRoom_SpotWorld(Int($iSceneType), Int($iSpot), $fX, $fY) Then
        Local $aNone[0][2]
        Return $aNone
    EndIf
    Local $aPath[1][2] = [[$fX, $fY]]
    Return $aPath
EndFunc

Func Room_StartShareExperienceCutscene($iSceneType, $iComputerExitNode, $iComputerNode)
    Local $aSteps = Room_BuildShareExperienceCutscene($iSceneType, $iComputerExitNode, $iComputerNode)
    TeacherCutscene_Start($aSteps, "Room_OnShareExperienceEnd")
EndFunc

Func Room_ShareExperienceEffect($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Teacher_AddExperience(Teacher_GetShareExperienceGain())
EndFunc

Func Room_OnShareExperienceEnd()
    ; La chaise finit son retour seule (500 >> chair.pull(0,0, 300)) : James a
    ; pu arriver avant elle.
    If Not Room_IsShareChairLeaving() Then Room_ResetShareChairAnimation()
    Room_ResetShareChairDrawOrder()
    ; Fin commune des actions d'intercours (issue #812) : termine le mode
    ; "special anim", libere la phase d'action et consomme le tour.
    OffClass_FinishAction()
    ; Passage de niveau verifie des la fin de l'action, comme le checkLevelUp()
    ; de l'original (Manager.hx, TAction.SRMoreXp / HMoreXp, issue #1365) : la
    ; jauge pleine ouvre aussitot le choix de skill. A la maison, le passage en
    ; pyjama reprend a sa fermeture.
    If SkillChoice_HasPending() Then
        If SkillChoice_Open(Scene_IsHome() ? $SKILL_CHOICE_CONT_HOME_PYJAMA : $SKILL_CHOICE_CONT_NONE) Then Return
    EndIf
    ; Chez soi : transition en pyjama apres l'action (RAMASSE + fumee, issue #539).
    If Scene_IsHome() Then Home_StartPyjamaTransition()
EndFunc

;--- TRANSITION PYJAMA (home only) ----------------------------------------

; Chez soi, apres une action, James "passe en pyjama" (issue #539) : il lache une
; replique de fin de journee tiree au hasard du groupe m_endOfDay, face a la
; camera (issue #579), puis joue le setPyjama de l'original (Manager.hx l. 4842,
; issue #1138) : il se tourne, ramasse, windTriple, fumee gris-bleu et
; explosion01, et apparait en pyjama (SceneScoreBook_Pyjama).
Global Const $HOME_END_OF_DAY_SAY_WAIT_MS = 1000

Func Home_BuildPyjamaTransitionCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; « teacher.say(tg.m_endOfDay()); 1000; setPyjama(); » (Manager.hx l. 6107,
    ; issue #1291) : la bulle part sans retenir la cinematique, qui attend une
    ; seconde ; elle s'efface d'elle-meme a sa duree. Duree 0 si le groupe est
    ; vide (pas de bulle vide).
    Local $sLine = L10n_Random("m_endOfDay")
    Local $iSayMs = 0
    If $sLine <> "" Then $iSayMs = TeacherCutscene_SayDurationMs($sLine)

    ; Face camera pour la replique, en gardant l'orientation gauche/droite
    ; courante (il vient d'arriver de son action).
    Local $iKeepFlipX = ($g_tScene[$SCENE_PROF_FLIP_X]) ? 1 : 0

    Local $aSteps[9][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, $iKeepFlipX)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SAY, $sLine, $iSayMs, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $HOME_END_OF_DAY_SAY_WAIT_MS)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_Pyjama")
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

Func Home_StartPyjamaTransition()
    Local $aSteps = Home_BuildPyjamaTransitionCutscene()
    TeacherCutscene_Start($aSteps, "SceneScore_OnSceneEnd")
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

; Depart en cours depuis la salle des profs : skipChrono de l'original
; (Manager.hx l. 1537, issue #1354). James gagne la case devant la porte
; (EXIT.x, EXIT.y + 1), pointe le doigt et lance sa replique
; (SceneScoreBook_GoToClassPoint), marche jusqu'a la porte, qui s'ouvre et se
; referme sur lui (SceneScoreBook_GoToClassExit), puis l'ecran fond en 2 s vers
; Const.SHADOW_COLOR. Les phases d'action pilotent le HUD (bouton qui s'en va,
; interactions verrouillees).
Func StaffRoom_BuildGoToClassCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $aSteps[14][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_GO_TO_CLASS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_HOLD)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_GoToClassPoint")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetActionPhase", $TEACHER_ACTION_PHASE_MOVE_TO_EXIT)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_GO_TO_CLASS_EXIT)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_GoToClassExit")
    SceneScore_AddStep($aSteps, $iRow, $TCS_SCENE_FADE, $TCS_FADE_OUT, $SCS_SKIP_FADE_MS, $SCS_SHADOW_RGB)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

Func StaffRoom_StartGoToClassCutscene()
    Local $aSteps = StaffRoom_BuildGoToClassCutscene()
    TeacherCutscene_Start($aSteps, "StaffRoom_OnGoToClassEnd")
EndFunc

Func StaffRoom_OnGoToClassEnd()
    SceneScore_End()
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

; Mise au lit de James, sur la case (1, 4) au pied du lit (node ENTER_BED), en
; pyjama : commune a la fin de soiree (Manager.hx l. 1524) et a l'arret maladie
; volontaire (L_GoToIll, l. 5930, issue #1156) :
;
;     [t.setDir(1);]            (fin de soiree seulement, $bFaceSide)
;     t.pull(0.65, -0.1, 250); 250;
;     t.setDir(2); 250;
;     t.setShadow(false); t.setAnim(TA_Bed);
;
; La glisse sur le lit est un $TCS_PULL anime (issue #1355). setDir(1) = de
; face sans miroir, setDir(2) = de face retourne : debout (« standPij »), puis
; le clip « bed » (TA_Bed, joue une fois a ses durees, reste couche), dessine
; sans ombre par Render_DrawTeacherSprite (issue #1099).
Global Const $HOME_LIE_DOWN_PULL_X = 0.65
Global Const $HOME_LIE_DOWN_PULL_Y = -0.1
Global Const $HOME_LIE_DOWN_PULL_MS = 250
Global Const $HOME_LIE_DOWN_TURN_MS = 250

Func Home_AddLieDownSteps(ByRef $aSteps, ByRef $iRow, $bFaceSide = False)
    If $bFaceSide Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, 0)
        SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND_PIJ, 0, 0, 0, 0)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_ENTER_BED, _
            $HOME_LIE_DOWN_PULL_X, $HOME_LIE_DOWN_PULL_Y, $HOME_LIE_DOWN_PULL_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $HOME_LIE_DOWN_PULL_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND_PIJ, 0, 0, 0, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $HOME_LIE_DOWN_TURN_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_BED, 0, 0, 0, 1)
EndFunc

; Cinematique de fin de soiree home (skipChrono, Manager.hx l. 1507) :
;
;     t.gotoXY(1,4); end;
;     if( homeLight ) { click; fx.word; t.jump(2); setHomeLight(false); 400; }
;     t.setDir(1); [coucher, Home_AddLieDownSteps]
;     1000; fx.fadeOut(Const.SHADOW_COLOR, 2000); 2000;
;
; L'interrupteur et le pied du lit sont la meme case (1, 4) : James n'y marche
; qu'une fois. Le fondu final mene a la scene school.
Global Const $HOME_GO_TO_BED_ASLEEP_MS = 1000
; Extinction de la lumiere : calque sombre sous le HUD pose juste apres
; l'appui sur l'interrupteur (HOP), le meme que celui de l'interrupteur clique
; a la main (HomeLight.au3) ; James rejoint ensuite le lit dans une chambre
; assombrie.
Global Const $HOME_GO_TO_BED_LIGHTS_OFF_COLOR = 0x000000
Global Const $HOME_GO_TO_BED_LIGHTS_OFF_ALPHA = 40   ; %

Func Home_BuildGoToBedCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $aSteps[20][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SET_FLAG, "home_pyjama", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_ENTER_BED)
    ; Lumiere deja eteinte a la main : James passe par l'interrupteur sans y
    ; toucher (issue #1242). Les actions sont bloquees pendant la cinematique :
    ; l'etat lu ici ne change plus.
    If Not HomeLight_IsOff() Then SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_GoToBedLight")
    Home_AddLieDownSteps($aSteps, $iRow, True)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $HOME_GO_TO_BED_ASLEEP_MS)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR)
    SceneScore_AddEnd($aSteps, $iRow)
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
    SceneScore_End()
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
    SceneScore_End()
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
    ; Nouvelle journee : la lumiere eteinte au coucher se rallume.
    HomeLight_Reset()
    Mission_GenerateDefaultOffers()
    Save_SaveMissionOffers()
    Render_InvalidateAllCaches()
EndFunc

; Cinematique "Se lever !" depuis l'arret maladie (game over ou volontaire,
; toutes deux basees sur une cellule de cours "defaite" suivie de sa pause) :
; skipChrono de l'original (Manager.hx l. 1450, issue #1354). James bondit de
; son lit -- t.pull(0,-1); t.pull(0,0, 400); : pose une case plus haut que le
; pied du lit, il y glisse en 400 ms --, lance sa replique, arrache son pyjama
; et recupere toute sa vie (SceneScoreBook_SickWakeUp), puis l'ecran fond en 2 s
; vers Const.SHADOW_COLOR. Arret maladie volontaire ($iAuto, le sickInfos.auto
; de l'original) : il part sitot sa replique dite, sans pyjama arrache ni
; fondu. A la fin, on enchaine sur le prochain cours
; (school) : dans le cas d'un arret maladie volontaire, le cours saute a deja
; ete traite au clic sur "Se mettre en arret-maladie" (cf.
; SickLeave_OnVoluntaryFadeOutEnd), donc ce "prochain cours" est bien le
; premier cours reellement joue depuis le declenchement.

; $SKS_CALL : soigne James a fond (setLife(maxSelfControl) de l'original), sans
; retour de soin -- la partition joue powerUp04 a la place.
Func SickLeave_FullHeal($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iHeal = Int($g_tScene[$SCENE_PROF_HP_MAX]) - Int($g_tScene[$SCENE_PROF_HP])
    If $iHeal > 0 Then Scene_AdjustProfHp($iHeal, True)
EndFunc

Func SickLeave_BuildGetUpCutscene($iAuto = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $bAuto = (Int($iAuto) <> 0)
    Local $aSteps[10][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_ENTER_BED, 0, -1, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_ENTER_BED, 0, 0, 400)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_SickWakeUp", ($bAuto ? 1 : 0))
    If Not $bAuto Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_SCENE_FADE, $TCS_FADE_OUT, $SCS_SKIP_FADE_MS, $SCS_SHADOW_RGB)
    EndIf
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

; $bAuto : arret maladie volontaire, a lire AVANT que l'arret soit consomme.
Func SickLeave_StartGetUpCutscene($bAuto = False)
    Local $aSteps = SickLeave_BuildGetUpCutscene($bAuto ? 1 : 0)
    TeacherCutscene_Start($aSteps, "SickLeave_OnGetUpEnd")
EndFunc

Func SickLeave_OnGetUpEnd()
    SceneScore_End()
    Teacher_SetShadowHidden(False)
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
;
; Avant le fondu, L_GoToIll de l'original (Manager.hx l. 5916, issue #1138) :
; James sursaute, annonce [T_GoToIll], puis chez lui passe en pyjama, va au lit
; et s'y couche comme en fin de soiree (Home_AddLieDownSteps, issue #1156) ; en
; salle des profs, il sort par la porte. L'original quitte la page des qu'il est
; couche (gotoUrl) : on le laisse voir couche le meme temps qu'en fin de soiree
; avant le fondu.
Func SickLeave_BuildVoluntaryFadeOutCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $aSteps[20][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_GoToIll")
    If Scene_IsHome() Then
        If Not $g_bHomePyjama Then SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_Pyjama")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 800)
        SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_ENTER_BED)
        Home_AddLieDownSteps($aSteps, $iRow)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $HOME_GO_TO_BED_ASLEEP_MS)
    ElseIf Scene_IsStaffRoom() Then
        ; teacher.goto(Const.EXIT) > end; openDoor(); teacher.fl_visible = false;
        ; 500; closeDoor(); (issue #1355)
        SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_GO_TO_CLASS_EXIT)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbStaffDoor", 1)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherVisible", 0)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 500)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbStaffDoor", 0)
    EndIf
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

Func SickLeave_StartVoluntaryCutscene()
    Local $aSteps = SickLeave_BuildVoluntaryFadeOutCutscene()
    TeacherCutscene_Start($aSteps, "SickLeave_OnVoluntaryFadeOutEnd")
EndFunc

Func SickLeave_OnVoluntaryFadeOutEnd()
    SceneScore_End()
    ; James quitte le clip « bed » : laisse en place, son decalage sur le lit
    ; s'ajouterait a celui de l'alitement pendant le fondu d'entree (#1156).
    Teacher_StopSpecialAnimation()
    ; Marque la pause d'ou l'arret a ete declenche (4e sprite de sa tuile
    ; normale, cf. RenderOutGameUi_DrawTimelineCellSprite) : a calculer avant
    ; tout changement de scene/COURSES_ELAPSED ci-dessous.
    Mission_RecordSickLeaveTriggerCell(RenderOutGameUi_GetActiveTimelineCell())
    CareerStats_Add($CAREER_STAT_SICK_LEAVES)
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

; Clic sur la machine a cafe de la salle des profs (Manager.hx l. 2473, issue
; #1177) : James marche jusqu'a la machine, boit son cafe de dos puis de face,
; commente (« m_cafejames ») et lance son gobelet dans la corbeille, comme dans
; l'original (partition SceneScoreBook_StaffCoffee). Un seul cafe par visite
; (t.cd.set("coffee", 99999)) : ensuite, « m_noMoreCoffee » et error01.
; Ignoree si une cinematique tourne deja.
Global $g_bStaffRoomCoffeeDrunk = False
; Vol du gobelet : instant d'arrivee dans la corbeille (TimerInit du lancer +
; duree estimee), le end("projEnd") de l'original.
Global $g_hStaffRoomCupTimer = 0
Global $g_iStaffRoomCupFlightMs = 0

Func StaffRoom_ResetCoffeeState()
    $g_bStaffRoomCoffeeDrunk = False
    $g_hStaffRoomCupTimer = 0
    $g_iStaffRoomCupFlightMs = 0
    $g_iStaffRoomTrashDx = 0
    $g_iStaffRoomTrashDy = 0
EndFunc

Func StaffRoom_StartCoffeeSay()
    If TeacherCutscene_IsActive() Then
        Return False
    EndIf
    Local $sBuilder = "SceneScoreBook_StaffCoffee"
    If $g_bStaffRoomCoffeeDrunk Then $sBuilder = "SceneScoreBook_StaffNoMoreCoffee"
    $g_bStaffRoomCoffeeDrunk = True

    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_COFFEE)
    SceneScore_AddPart($aSteps, $iRow, $sBuilder)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    ; Bip de retour au clic sur la machine a cafe, item interactif (issue #603).
    Sound_PlayUiBip()
    TeacherCutscene_Start($aSteps, "SceneScore_OnItemSceneEnd")
    Return True
EndFunc

; _launch() : fx.projLaunch(t, trash, 0xE2E2E2, 3, 2, 0.7, 5, 0), p.speed = 2.5,
; de la tete de James vers la corbeille.
Func StaffRoom_CbLaunchCoffeeCup($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_hStaffRoomCupTimer = TimerInit()
    $g_iStaffRoomCupFlightMs = 0
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    Local $iHeadX = 0, $iHeadY = 0
    SkillScore_GetTeacherHead($iHeadX, $iHeadY)
    Local $fFromX = Gfx_WorldToLayerX($iHeadX)
    Local $fFromY = Gfx_WorldToLayerY($iHeadY)
    ; La cible du jeu est l'ouverture de la corbeille ; l'original vise 6 px
    ; sous la tete de l'Iso de la corbeille.
    Local $fToX = Gfx_WorldToLayerX($STAFF_ROOM_CUP_TARGET_X)
    Local $fToY = Gfx_WorldToLayerY($STAFF_ROOM_CUP_TARGET_Y - $CFG_PROJLAUNCH_TARGET_DY)
    Local $iProj = Fx_ProjLaunch($fFromX, $fFromY, $fToX, $fToY, $FX_COL_ORIG_COFFEE_CUP, _
            $SCS_COFFEE_CUP_W, $SCS_COFFEE_CUP_H, $SCS_COFFEE_CUP_CURVE, $SCS_COFFEE_CUP_LAUNCH_DX, 0)
    If $iProj < 0 Then Return
    Projectile_SetSpeed($iProj, $SCS_COFFEE_CUP_SPEED)
    $g_iStaffRoomCupFlightMs = Projectile_EstimateFlightMs($fFromX + $SCS_COFFEE_CUP_LAUNCH_DX, $fFromY, _
            $fToX, $fToY + $CFG_PROJLAUNCH_TARGET_DY, $SCS_COFFEE_CUP_SPEED)
EndFunc

; end("projEnd") : le gobelet est arrive dans la corbeille.
Func StaffRoom_IsCoffeeCupLanded()
    If $g_hStaffRoomCupTimer = 0 Then Return True
    Return TimerDiff($g_hStaffRoomCupTimer) >= $g_iStaffRoomCupFlightMs
EndFunc

; fx.papers(trash, 3) : les papiers qui volent de la corbeille.
Func StaffRoom_CbCoffeePapers($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Gfx_PlayAtWorld($TCS_GFX_PAPERS, $STAFF_ROOM_CUP_TARGET_X, $STAFF_ROOM_CUP_TARGET_Y)
EndFunc

; trash.pull(dx, dy) : la corbeille tressaille. Elle est cuite dans le decor
; statique, reconstruit quand elle change de place. Animations coupees ou
; cinematique soldee : elle reste a sa place.
Func StaffRoom_CbTrashPull($fDx = 0, $fDy = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iDx = 0, $iDy = 0
    If Not (Anim_IsMuted() Or TeacherCutscene_IsSkippingToEnd()) Then
        SceneScoreRules_TrashPullPx(Number($fDx), Number($fDy), $iDx, $iDy)
    EndIf
    If $iDx = $g_iStaffRoomTrashDx And $iDy = $g_iStaffRoomTrashDy Then Return
    $g_iStaffRoomTrashDx = $iDx
    $g_iStaffRoomTrashDy = $iDy
    If Scene_IsStaffRoom() Then Render_RebuildStaticScene()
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
    Sound_PlayUiBip()
    TeacherCutscene_ShowSayBubble($sLine, $iMs)
    Return True
EndFunc

; Clic sur le tableau de liege (issue #618) : James se rend devant le panneau
; (mini-cutscene MOVE_NODE vers le node RANKING) et se tourne vers le mur pour le
; consulter (STAND_BACK), puis l'ecran « Classement » s'ouvre (issue #1264).
; Ignoree si une cutscene tourne deja.
Func StaffRoom_StartRankingBoardWalk()
    If TeacherCutscene_IsActive() Then
        Return False
    EndIf

    Local $aSteps[4][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_RANKING, 0, 0, 0], _
            [$TCS_FACE, 1, 1, 0, 0, 0], _
            [$TCS_CALL, "RankingScreen_OpenFromBoard", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlayUiBip()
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
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_EINSTEIN, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_EinsteinSpeak", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlayUiBip()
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
    $g_iStaffRoomEinsteinSayMs = BubbleRules_AmbiantMs($sLine)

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
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_PEGGY, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_PeggySpeak", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlayUiBip()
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
        $sLine = L10n_RandomDistinct("m_peggy", $g_aStaffRoomPeggyUsedLines)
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
    $g_iStaffRoomPeggySayMs = BubbleRules_AmbiantMs($sLine)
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
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_EDDY, 0, 0, 0], _
            [$TCS_CALL, "StaffRoom_EddySpeak", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    ; Bip de retour au clic sur un item interactif (issue #603).
    Sound_PlayUiBip()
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
        $sLine = L10n_RandomDistinct("m_eddy", $g_aStaffRoomEddyUsedLines)
    Else
        $sLine = L10n_Random("m_eddyend")
    EndIf
    If $sLine = "" Then
        Return
    EndIf

    ; James fait face a Eddy, de son point d'arret vers sa case (issue #1311).
    Local $iDx = $NAV_STAFF_EDDY_X - $NAV_STAFF_EDDY_STAND_X
    Local $iDy = $NAV_STAFF_EDDY_Y - $NAV_STAFF_EDDY_STAND_Y
    $g_tScene[$SCENE_PROF_FACING_BACK] = NavClass_StepGoesUp($iDx, $iDy)
    $g_tScene[$SCENE_PROF_FLIP_X] = Not NavClass_StepGoesRight($iDx, $iDy)

    $g_sStaffRoomEddySayText = $sLine
    $g_hStaffRoomEddySayTimer = TimerInit()
    $g_iStaffRoomEddySayMs = BubbleRules_AmbiantMs($sLine)
EndFunc

; Appel telephonique a l'invocation d'un assistant (issue #547) : la mise en
; scene de l'original (L_ChooseHelper, Manager.hx l. 5146, issue #1138), jouee
; par SceneScoreBook_HelperCall : James sort son telephone, compose (windShort,
; rafale de « Bip »), dit ses repliques HelperCall_* (decoupees sur « | »), un
; flash, le vent, la carte de l'assistant qui entre avec son explosion et son
; tremblement, le texte « Invocation : [nom] ! », puis il raccroche. Ignoree si
; une cutscene tourne deja ou hors salle des profs / home.

; Wrappers 4-args pour les CALL : lisent l'assistant selectionne courant.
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
    If L10n_Get($sKey) = "" Then
        Return False
    EndIf

    SceneScore_StartHelperCall($iRoster)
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
; (issue #652) : affiche le sprite "bonjour" et fait trembler l'ecran comme
; l'original (shake(2, 300), issue #1183).
Func School_ArrivalShowGoodMorning($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    GoodMorningSplash_Trigger()
    TeacherCutscene_StartScreenShake(0, SkillScoreUnits_ShakePx($SCHOOL_HELLO_SHAKE_POW), $SCHOOL_HELLO_SHAKE_MS)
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
        ; Devant sa chaise, derriere sa table : s.pull(0.6, 0.3) de l'original ne
        ; deplace que le dessin, l'eleve reste trie a sa place assise, qui est
        ; devant la chaise (issue #1199).
        StudentWalk_StandBeside($i, $SCHOOL_ARRIVAL_STAND_OFFSET_X, $SCHOOL_ARRIVAL_STAND_OFFSET_Y, True)
    Next
EndFunc

; Rassoit tous les eleves debout depuis School_ArrivalStandAllStudents : le
; cours commence vraiment (issue #652). « s.canSit = true; s.pull(0, 0,
; Std.random(700)); s.updatePose(); » : chacun prend sa pose assise aussitot et
; glisse jusqu'a sa place (US #1161, issue #1295, StudentSit_EnqueueAll).
Func School_ArrivalSeatAllStudents($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentSit_EnqueueAll()
EndFunc

; teacher.setDir(0); teacher.pull(0, -0.2, 400) : arrive au bureau, James se
; penche vers la classe (US #1161).
Func School_ArrivalDeskPull($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_StartTeacherPull(0, $SMR_ARRIVAL_DESK_PULL_DY, $SMR_ARRIVAL_DESK_PULL_MS)
EndFunc

; teacher.back() : il se redresse en repartant au tableau (le decalage ne
; survit pas a la cinematique, qui seule le rend).
Func School_ArrivalBackPull($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SkillScore_StartTeacherPull(0, 0, $SMR_ARRIVAL_BACK_PULL_MS)
EndFunc

; Fin de la mise en scene d'entree (US #900) : le cours commence, le bandeau
; vie/ennui reapparait en meme temps que le splash « Enseignez ! ». Le drapeau
; n'entre pas dans la cle de fraicheur du cache de groupe, la bascule impose
; donc de perimer les groupes de tables, seuls a cuire le bandeau : la version
; globale des visuels d'eleve les fait tous recuire a la frame suivante (issue
; #1295). Jusque-la un Render_InvalidateAllCaches jetait aussi le decor
; statique, les plans des salles et le HUD, en plein milieu de la cinematique.
; Idempotent : sert aussi de filet de securite en fin de cinematique.
Func School_ArrivalRevealStudentBars($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not $g_bStudentBarsHiddenUntilFight Then Return
    $g_bStudentBarsHiddenUntilFight = False
    Render_BumpStudentVisualVersion()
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

; Cinematique d'arrivee en classe : l'arrivee de Manager.hx (l. 1085 a 1244),
; en deux variantes (issue #1199). Le matin (premier cours de la journee,
; newDay de l'original) : radio, passage du scooter (et parfois son crash),
; porte de l'ecole, mallette a la main, noeud de cravate, « Bonjour » et
; reponse des eleves, mallette posee au bureau. L'apres-midi : James entre
; directement, et la scene est teintee jusqu'a la fin du cours (AfternoonTint).
; Les « N >> x » de l'original passent par des morceaux de partition
; (SceneScore_AddPart) : ils tombent pendant que James continue.
; Les coords ci-dessous sont volontairement locales a la fonction pour etre
; retouchees facilement.
; Camera de la cinematique d'arrivee : le cadrage du tableau, dont se deduisent
; l'ouverture (decalee a droite) et le passage du scooter. tweenScroll(RWID *
; 0.7, scroll.cy, 1500) : le petit traveling bas-droite qui montre la rue au
; passage du scooter (issue #701). Le mode photo (issue #1413) reprend ce
; cadrage pour la photo du scooter.
Global Const $ARRIVAL_CAMERA_INTRO_DX = 42
Global Const $ARRIVAL_CAMERA_SCOOTER_DX = 40
Global Const $ARRIVAL_CAMERA_SCOOTER_DY = 20

Func School_GetArrivalCameraBase(ByRef $iX, ByRef $iY)
    Local $iViewWidth = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH]
    If $iViewWidth <= 0 Then
        $iViewWidth = $GAME_VIEW_WIDTH
    EndIf
    $iX = $g_tScene[$SCENE_ROOM_CENTER_X] - Int(($iViewWidth / $WORLD_RENDER_SCALE) / 2) + 12
    $iY = $g_tScene[$SCENE_ROOM_CENTER_Y] - Int($g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] / 2) - 21
EndFunc

Func School_GetArrivalScooterCamera(ByRef $iX, ByRef $iY)
    School_GetArrivalCameraBase($iX, $iY)
    $iX += $ARRIVAL_CAMERA_INTRO_DX + $ARRIVAL_CAMERA_SCOOTER_DX
    $iY += $ARRIVAL_CAMERA_SCOOTER_DY
EndFunc

Func School_BuildArrivalCutscene($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $bMorning = Mission_IsMorningCourse()
    Local $bCrash = $bMorning And ArrivalRules_IsCrash(Random(0, 99, 1))

    Local $iBaseCameraX = 0, $iBaseCameraY = 0
    School_GetArrivalCameraBase($iBaseCameraX, $iBaseCameraY)

    Local $iFadeInMs = 800
    Local $iCameraTravelMs = 2000
    Local $iSplashMs = 1200

    ; Replique de debut de cours, tiree dans la liste de la matiere du cours.
    Local $sStartSay = L10n_Random(ArrivalRules_StartSayGroup($g_tMission[$MISSION_COURSE_TYPE]))
    Local $iStartSayMs = TeacherCutscene_SayDurationMs($sStartSay)

    Local $iCameraIntroX = $iBaseCameraX + $ARRIVAL_CAMERA_INTRO_DX
    Local $iCameraIntroY = $iBaseCameraY
    Local $iCameraDoorX = $iBaseCameraX - 70
    Local $iCameraDoorY = $iBaseCameraY - 19
    Local $iCameraBoardX = $iBaseCameraX
    Local $iCameraBoardY = $iBaseCameraY
    Local $iCameraScooterX = 0, $iCameraScooterY = 0
    School_GetArrivalScooterCamera($iCameraScooterX, $iCameraScooterY)
    Local $iScooterCamTravelMs = 1500

    Local $iJamesCorridorStartX = NavClass_SpotFeetX($NAV_SPOT_CORRIDOR)
    Local $iJamesCorridorStartY = NavClass_SpotFeetY($NAV_SPOT_CORRIDOR)
    Local $iJamesInsideX = NavClass_SpotFeetX($NAV_SPOT_EXIT)
    Local $iJamesInsideY = NavClass_SpotFeetY($NAV_SPOT_EXIT)

    Room_ResetCutsceneCamera()
    $g_bSchoolIntroDoorOpen = False
    $g_tScene[$SCENE_PROF_X] = $iJamesCorridorStartX
    $g_tScene[$SCENE_PROF_Y] = $iJamesCorridorStartY
    Teacher_SetAnimation($JAMES_ANIM_BACK_STAND)
    $g_tScene[$SCENE_PROF_FRAME] = 0
    TeacherCutscene_ForceSceneFadeOverlay(1.0, $FADE_COLOR)
    ; teacher.setSuitcase(newDay) : mallette a la main le matin, sur le bureau
    ; l'apres-midi.
    TeacherSuitcase_Set($bMorning)
    ; Le matin, James est sur le scooter : son sprite pieton est masque des le
    ; fondu d'entree et ne reapparait qu'apres le passage (JamesScooter_End).
    JamesScooter_SetTeacherHidden($bMorning)
    ; Les eleves attendent debout a cote de leur chaise jusqu'au "bonjour"
    ; (issue #652) ; masque par le fondu noir initial ci-dessus.
    School_ArrivalStandAllStudents()

    Local $aSteps[0][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddStep($aSteps, $iRow, $TCS_CAMERA_JUMP, $iCameraIntroX, $iCameraIntroY)
    SceneScore_AddStep($aSteps, $iRow, $TCS_TELEPORT, $iJamesCorridorStartX, $iJamesCorridorStartY)
    ; if( newDay ) radio.playOnChannel(...) : la radio part avec la cinematique.
    If $bMorning Then SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "JamesScooter_StartRadio")
    ; Le fondu d'entree du jeu tient lieu du « 500; » initial.
    SceneScore_AddStep($aSteps, $iRow, $TCS_SCENE_FADE, $TCS_FADE_IN, $iFadeInMs, $FADE_COLOR)

    If $bMorning Then
        ; tweenScroll(RWID*0.7, scroll.cy, 1500); 1100; _startScooter();
        ; 1000 >> _turnHeads(1); end; [scooter retire]; 500;
        SceneScore_AddStep($aSteps, $iRow, $TCS_CAMERA_TRAVEL, $iCameraScooterX, $iCameraScooterY, $iScooterCamTravelMs, 0)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 1100)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "JamesScooter_ArrivalBegin")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 1000)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalStudentsLookRight")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "JamesScooter_IsPassFinished", 8000)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "JamesScooter_End")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 500)
        If $bCrash Then
            ; SBANK.crash().play(0.4, -0.8); 800 >> shake(1, 1000); 2000;
            SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalScooterCrashSfx")
            SceneScore_AddStep($aSteps, $iRow, $TCS_SCREEN_SHAKE, 0, SkillScoreUnits_ShakePx($ARRIVAL_CRASH_SHAKE_POW), _
                    $ARRIVAL_CRASH_SHAKE_MS, 0, $ARRIVAL_CRASH_SHAKE_DELAY_MS)
            SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $ARRIVAL_CRASH_WAIT_MS)
        EndIf
        ; radio.tweenVolume(0, 2000); 300; doorOpen + doorCreek; 300;
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "JamesScooter_FadeOutRadio")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalBuildingDoorSfx")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
    EndIf

    ; 500; _turnHeads(-1); 300; announcePlace();
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 500)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalStudentsLookLeft")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "CourseArrivalBanner_Trigger")
    ; tweenScroll(EXIT, 2000); teacher.gotoXY(EXIT.x - 2, EXIT.y, 1.2) > end;
    ; teacher.setDir(1); helper.arrival();
    ; Arrivee de l'assistant de cours (Helper.arrival, US #1164) : entierement
    ; asynchrone (AssistVisual_Update), sans effet sans assistant ;
    ; AssistVisual_OnGameStarted, au retour de James au tableau apres « Fight »,
    ; lance rondes et balades. Multiplicateurs de l'original (US #1161).
    SceneScore_AddStep($aSteps, $iRow, $TCS_CAMERA_TRAVEL, $iCameraDoorX, $iCameraDoorY, $iCameraTravelMs, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_DOOR_OUTSIDE, 0, $SMR_ARRIVAL_CORRIDOR_MUL)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "AssistVisual_ArrivalBegin")
    If $bMorning Then
        ; teacher.setAnim(TA_Tie); 1300; teacher.setAnim();
        SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_CRAVATE)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 1300)
        SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_STAND)
    EndIf
    ; teacher.fl_visible = false; shake(1, 300); openDoor(); 200;
    ; teacher.setPos(EXIT); 800 >> closeDoor(); 400 >> centerScroll(1000);
    ; teacher.fl_visible = true; teacher.gotoXY(EXIT.x + 2, EXIT.y, 2) > end;
    ; fl_visible : fondus de 250 ms qui ne retiennent pas la scene (issue #1355).
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherVisible", 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_SCREEN_SHAKE, 0, SkillScoreUnits_ShakePx($SCHOOL_DOOR_OPEN_SHAKE_POW), $SCHOOL_DOOR_OPEN_SHAKE_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbDoor", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_TELEPORT, $iJamesInsideX, $iJamesInsideY)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_ArrivalInside", $iCameraBoardX, $iCameraBoardY)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherVisible", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BONJOUR, 0, $SMR_ARRIVAL_AFTER_DOOR_MUL)
    If $bMorning Then
        ; 300; teacher.setDir(0); 100; teacher.say(Tx.T_GoodMorning); 600;
        ; for(s in students) { s.setAnim(SA_Talk); 700 >> s.setAnim(); }
        ; 100; shake(2, 300); fx.hello(); 1500;
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
        SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_STAND)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 100)
        Local $sHello = L10n_Get("T_GoodMorning")
        SceneScore_AddStep($aSteps, $iRow, $TCS_SAY, $sHello, TeacherCutscene_SayDurationMs($sHello), 1)
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 600)
        SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_ArrivalHello")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 100)
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalShowGoodMorning")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 1500)
    EndIf
    ; teacher.goto(DESK) > end; teacher.setDir(0); teacher.pull(0, -0.2, 400); 300;
    ; if( newDay ) { teacher.setSuitcase(false); SBANK.drop01().play(0.2); } 300;
    ; for(s in students) { s.canSit = true; s.pull(0, 0, Std.random(700)); } 200;
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_DESK)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_STAND)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalDeskPull")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
    If $bMorning Then SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "TeacherSuitcase_CbDrop")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 300)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalSeatAllStudents")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    ; 200 >> teacher.setAnim(TA_Wait); 1600 >> teacher.setAnim();
    ; teacher.say(m_start_<matiere>); 2000;
    SceneScore_AddStep($aSteps, $iRow, $TCS_SAY, $sStartSay, $iStartSayMs, 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_CROISE)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 1400)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_BACK_STAND)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 400)
    ; fx.bigText(Tx.Fight, 0xD70000); 200 >> fx.flashBang(0.5, 1700);
    ; 200 >> shake(0.6, 500); 200 >> SBANK.explosion02().play();
    ; SBANK.jingle().playOnChannel(...); teacher.back() > end;
    ; teacher.back() = goto(Const.BOARD) : la scene finit a son arrivee au
    ; tableau (l. 1236, issue #1355).
    ; Le bandeau vie/ennui des eleves revient avec le « Fight » (US #900).
    SceneScore_AddStep($aSteps, $iRow, $TCS_SPLASH_SCREEN, L10n_Get("Fight"), $iSplashMs, $ARRIVAL_FIGHT_TEXT_COLOR, _
            $ARRIVAL_FIGHT_OUTLINE_COLOR, $TCS_SPLASH_EDGE_LEFT, $TCS_SPLASH_MODE_CENTER)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_ArrivalFight")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalPlayFightJingle")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalRevealStudentBars")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "School_ArrivalBackPull")
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "AssistVisual_OnGameStarted")
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

; SBANK.crash().play(0.4, -0.8) : le scooter s'ecrase hors champ.
Func School_ArrivalScooterCrashSfx($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfxEx($ARRIVAL_SFX_CRASH, $ARRIVAL_CRASH_VOLUME, $ARRIVAL_CRASH_PAN)
EndFunc

; SBANK.doorOpen().play(0.2, -1); SBANK.doorCreek().play(0.1, -1) : la porte de
; l'ecole, hors champ a gauche, quand James entre dans le batiment.
Func School_ArrivalBuildingDoorSfx($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfxEx($ARRIVAL_SFX_DOOR_OPEN, $ARRIVAL_BUILDING_DOOR_OPEN_VOLUME, $ARRIVAL_BUILDING_DOOR_PAN)
    Sound_PlaySfxEx($ARRIVAL_SFX_DOOR_CREEK, $ARRIVAL_BUILDING_DOOR_CREEK_VOLUME, $ARRIVAL_BUILDING_DOOR_PAN)
EndFunc

; centerScroll(1000) : la camera se recentre sur la classe.
Func School_ArrivalCenterCamera($iCameraX = 0, $iCameraY = 0, $iArg3 = 0, $iArg4 = 0)
    Room_CutsceneCameraTravel(Int($iCameraX), Int($iCameraY), 1000)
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
    ; Tours d'eleves restes en file au cours precedent : jetes (issue #1199).
    StudentAttacks_ClearPendingTurns()
    ; Fenetres ouvertes ou fermees au hasard pour ce cours (issue #1177) ; celles
    ; et les videoprojecteurs des autres salles fermes (issue #1199).
    Scene_PrepareCourseRoomDecor()
    ; Neons allumes pour le cours (setNeon(true) de la fin d'init, issue #1200).
    ClassLight_OnCourseStart()
    ; Cours de l'apres-midi : scene teintee jusqu'a la fin du cours (issue #1199).
    AfternoonTint_Set(Not Mission_IsMorningCourse())
    ; Coupe toute roulette encore en cours (et son SFX) avant l'entree : sinon
    ; une roulette residuelle finirait son animation/ses sons pendant la
    ; cinematique. La seule roulette doit etre celle du tirage de fin (#417).
    SkillRoulette_Finish()
    SkillRoulette_FinishSlots()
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

; Vrai pendant la cinematique d'arrivee en classe.
Func School_IsArrivalCutsceneRunning()
    Return TeacherCutscene_IsRunningWithCallback("School_OnArrivalCutsceneEnd")
EndFunc

Func School_OnArrivalCutsceneEnd()
    ; Cinematique ecourtee (issue #1295) ? Deroulee jusqu'au bout, elle a referme
    ; la porte et rendu les jauges par ses propres pas ; ecourtee, elle laisse
    ; l'un ou l'autre en plan. Releve AVANT les remises en ordre ci-dessous.
    Local $bCutShort = ($g_bSchoolIntroDoorOpen Or $g_bStudentBarsHiddenUntilFight)
    Room_ResetCutsceneCamera()
    $g_bSchoolIntroDoorOpen = False
    ; Filet de securite (issue #701) : si la variante scooter a ete ecourtee
    ; avant JamesScooter_End, on re-affiche James et on nettoie le scooter.
    JamesScooter_Reset()
    ; Filets de securite (issue #1199) : cinematique ecourtee, la mallette finit
    ; sur le bureau et les morceaux de partition sont ranges.
    TeacherSuitcase_Set(False)
    SceneScore_End()
    ; Filet de securite (issue #561) : normalement la reprise de la musique est
    ; programmee par le jingle « Enseignez ! » (+2 s) et s'applique meme apres la
    ; fin de la cinematique. Si la retenue est encore active sans reprise
    ; programmee (cinematique ecourtee avant le splash), on la leve ici.
    Sound_ReleaseSceneMusicIfUnscheduled()
    ; Meme logique pour le bandeau vie/ennui (US #900) : normalement revele par
    ; le step qui precede le splash, on le remet ici si la cinematique a ete
    ; ecourtee avant.
    School_ArrivalRevealStudentBars()
    ; Filet de securite : tous les caches refaits, mais seulement apres une
    ; cinematique ecourtee (issue #1295). Au bout d'une cinematique complete il
    ; n'y a rien a refaire -- la porte a reconstruit le decor en se refermant,
    ; les jauges ont perime les groupes de tables en revenant -- et cette
    ; reconstruction complete faisait un a-coup au moment ou le joueur reprend
    ; la main.
    If $bCutShort Then Render_InvalidateAllCaches()
    Teacher_StopSpecialAnimation()
    ; Maintenant seulement, on tire la main : Skills_RollTurnHand lance la
    ; roulette dans la foulee (issue #325).
    Skills_EndArrivalRollDefer()
    Skills_RollTurnHand()
EndFunc

; ============================================================================
; Cinematique de fin de cours : ring() de l'original (Manager.hx l. 4654, issue
; #1138). La cloche sonne, James libere la classe, les eleves sortent un par un
; en parlant ou en riant, James sort a son tour et descend le couloir, puis le
; bilan s'affiche (callback de fin). Deux variantes : cours GAGNE (victoire
; parfaite, VICTORY_PERFECT : voile jaune, [Win], applaudissements, repliques
; m_endGameWin) ou sablier epuise (VICTORY_TIMEOUT : voile rouge, [TimeOut],
; repliques m_endGameLose). Le craquage nerveux (GAMEOVER) a sa propre
; cinematique (CrisisCutscene) et ne passe pas par ici.
;
; Les gestes, sons et effets sont deux morceaux de partition
; (SceneScoreBook_RingStart, SceneScoreBook_RingDismiss) ; la cinematique ne
; garde que les deplacements de James et sa sortie par la porte.
; ============================================================================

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

; Deroule de ring() :
;   - premier morceau (voile, « Driiing », cloche, bandeau, saut de James) ;
;   - teacher.goto(Const.DESK) > end ;
;   - second morceau (T_AllowExit, porte ouverte, sortie des eleves, foule,
;     derniere replique) ;
;   - teacher.goto(Const.EXIT, 0.6) ; end("teacher") ; teacher.fl_visible =
;     false ; 200 ; teacher.setPos(cx - 2, cy) (le couloir) ; visible ; 200 ;
;     closeDoor() ; 200 ; teacher.gotoXY(cx, cy + 8) (il descend le couloir).
; James sorti, il eteint les neons s'ils sont allumes : « if(
; lightSources.get("neon") ) { setNeon(false); 300; } » (issue #1200).
; Dernier temps, en salle de sciences : « if( Std.random(100)<10 &&
; iso.Skully.CURRENT!=null ) { saySomething(); 3500; } » (issue #1286).
Func School_BuildCourseEndCutscene($iCause)
    Local $iWin = ($iCause = $MISSION_END_CAUSE_VICTORY_PERFECT) ? 1 : 0
    Local $iOutsideX = NavClass_SpotFeetX($NAV_SPOT_DOOR_OUTSIDE)
    Local $iOutsideY = NavClass_SpotFeetY($NAV_SPOT_DOOR_OUTSIDE)

    Local $aSteps[28][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_RingStart", $iWin)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_DESK)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_RingDismiss", $iWin)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_EXIT, 0, $SMR_COURSE_END_EXIT_MUL)
    ; fl_visible : fondus de 250 ms qui ne retiennent pas la scene (issue #1355).
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherVisible", 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    If ClassLight_IsNeonOn() Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "ClassLight_CbExitSwitchOff")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $LIGHT_EXIT_SWITCH_WAIT_MS)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_TELEPORT, $iOutsideX, $iOutsideY)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbTeacherVisible", 1)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbDoor", 0, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, 200)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_RESOLVED, "NavClass_ResolveTeacherCellOffset", 0, $SMR_COURSE_END_CORRIDOR_CELLS)
    If DecorFx_RollSkullySay() Then
        SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "DecorFx_SkullySaySomething")
        SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $DECORFX_SKULLY_SAY_WAIT_MS)
    EndIf
    SceneScore_AddStep($aSteps, $iRow, $TCS_SCENE_FADE, $TCS_FADE_OUT, $FADE_MS, $FADE_COLOR)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

; Fin de la cinematique : declenche le bilan de fin de cours avec la cause
; memorisee (meme patron que CrisisCutscene_OnEnd). Passe aussi par le
; fast-forward de fermeture du jeu (TeacherCutscene_SkipToEnd), qui execute
; les steps porteurs d'etat puis ce callback avant la sauvegarde.
Func School_OnCourseEndCutsceneEnd()
    SceneScore_End()
    $g_bCourseEndCutsceneRunning = False
    $g_bSchoolIntroDoorOpen = False
    Render_InvalidateAllCaches()
    Local $iCause = $g_iCourseEndCutsceneCause
    $g_iCourseEndCutsceneCause = $MISSION_END_CAUSE_NONE
    $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE
    If MissionEnd_IsActive() Then Return
    MissionEnd_Trigger($iCause)
EndFunc

; ============================================================================
; Entrees (Manager.hx l. 1246 et l. 1353)
; ============================================================================

; Salle des profs : James invisible sur EXIT, 1,5 s, porte ouverte (200 ms), il
; descend d'une case a x 0.5, porte refermee. Maison : sur EXIT, il avance
; jusqu'a (EXIT.x + 2, EXIT.y). Pas d'entree en arret maladie ni pendant une
; autre cinematique.
; Le nom du lieu s'annonce comme dans l'original (announcePlace, issue #1286) :
; a l'ouverture de la porte en salle des profs, une seconde apres le depart a la
; maison.
Func Room_BeginEntrance()
    If TeacherCutscene_IsActive() Then Return
    If Scene_IsHome() Then
        If Mission_IsCurrentSceneSickLeave() Then Return
        NavClass_TeacherPlaceCell($NAV_HOME_EXIT_X, $NAV_HOME_EXIT_Y)
        $g_tScene[$SCENE_PROF_FACING_BACK] = NavClass_StepGoesUp(1, 0)
        $g_tScene[$SCENE_PROF_FLIP_X] = Not NavClass_StepGoesRight(1, 0)
        Local $aHomeSteps[3][$TCS_COLS] = [ _
                [$TCS_CALL, "CourseArrivalBanner_TriggerHome", 0, 0, 0, 0], _
                [$TCS_MOVE_NODE, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_SPAWN, 0, 0, 0], _
                [$TCS_END, 0, 0, 0, 0, 0] _
                ]
        TeacherCutscene_Start($aHomeSteps)
        Return
    EndIf
    If Not Scene_IsStaffRoom() Then Return
    NavClass_TeacherPlaceCell($NAV_STAFF_EXIT_X, $NAV_STAFF_EXIT_Y)
    Local $aSteps[9][$TCS_COLS] = [ _
            [$TCS_FADE, $TCS_FADE_OUT, 0, 0, 0, 0], _
            [$TCS_WAIT, 1500, 0, 0, 0, 0], _
            [$TCS_SET_FLAG, "staff_room_door_open", 1, 0, 0, 0], _
            [$TCS_WAIT, 200, 0, 0, 0, 0], _
            [$TCS_CALL, "CourseArrivalBanner_TriggerStaffRoom", 0, 0, 0, 0], _
            [$TCS_FADE, $TCS_FADE_IN, 250, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_SPAWN, 0, 0.5, 0], _
            [$TCS_SET_FLAG, "staff_room_door_open", 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0] _
            ]
    TeacherCutscene_Start($aSteps)
EndFunc
