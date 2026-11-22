#include-once

; Gestion des scenes (issue #505) : etat/creation de scene, layouts, generation
; d'eleves, geometrie de grille iso, clics scene. Fonctions Scene_* extraites de
; main.au3 sans modification. Les globals ($g_tScene, $g_aStudents, $g_aTables...)
; et constantes ($SCENE_*, $STUDENT_*...) restent declares dans main.au3
; (references massivement ailleurs) et sont vus au runtime par ces fonctions.

Func Scene_CreateState()
    Local $tState[$SCENE_MAX]

    $tState[$SCENE_ACTIVE_CLASSROOM] = 0
    ; Grid basis aligned to the reference classroom:
    ; X axis = top-left -> bottom-right
    ; Y axis = bottom-left -> top-right
    ; Internal world coordinates are rendered at x2 on screen, so:
    ; screen delta (28, 14) => logical delta (14, 7)
    ; screen delta (56, -28) => logical delta (28, -14)
    $tState[$SCENE_GRID_STEP_X] = 28
    $tState[$SCENE_GRID_STEP_Y] = -14
    $tState[$SCENE_COLUMN_STEP_X] = 14
    $tState[$SCENE_COLUMN_STEP_Y] = 7
    $tState[$SCENE_SELECTION_MODE] = 0
    $tState[$SCENE_PROF_ANIM] = $JAMES_ANIM_FRONT_STAND
    $tState[$SCENE_PROF_FRAME] = 0
    $tState[$SCENE_PROF_ANIM_TIMER] = TimerInit()
    $tState[$SCENE_PROF_FACING_BACK] = False
    $tState[$SCENE_PROF_FLIP_X] = False
    $tState[$SCENE_PROF_LEVEL] = 1
    $tState[$SCENE_PROF_GRADE] = 1
    $tState[$SCENE_PROF_XP] = 0
    $tState[$SCENE_PROF_MONEY_SPENT] = 0
    $tState[$SCENE_PROF_BUDGET] = 100
    $tState[$SCENE_PROF_SKILL_COUNT] = 3
    $tState[$SCENE_PROF_HP] = $TEACHER_BASE_SELF_CONTROL_MAX
    $tState[$SCENE_PROF_HP_MAX] = $TEACHER_BASE_SELF_CONTROL_MAX
    $tState[$SCENE_PROF_DRINK_TYPE] = $PROF_DRINK_TYPE_GLASS
    $tState[$SCENE_PROF_DRINK_COUNT] = 4
    $tState[$SCENE_PROF_SPONGE_COUNT] = 6
    $tState[$SCENE_PROF_PILL_COUNT] = 5
    $tState[$SCENE_PROF_AUTO_TARGET_X] = 0
    $tState[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $tState[$SCENE_PROF_RESTING] = False
    $tState[$SCENE_PROF_REST_TIMER] = 0
    $tState[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $tState[$SCENE_PROF_ACTION_TIMER] = 0
    $tState[$SCENE_PROF_GLOW_ACTIVE] = False
    $tState[$SCENE_TURN_ELAPSED] = 0
    $tState[$SCENE_CLASS_DIFFICULTY] = 1
    $tState[$SCENE_BONAPARTE_ALT_HEAD] = False
    $tState[$SCENE_SKULLY_FLIP] = False
    $tState[$SCENE_VIDEOPROJECTEUR_ON] = False
    $tState[$SCENE_VIDEOPROJECTEUR_ON_2] = False
    $tState[$SCENE_ARMOIRE_DOUBLE_OPEN_1] = False
    $tState[$SCENE_ARMOIRE_DOUBLE_OPEN_2] = False
    $tState[$SCENE_ARMOIRE_DOUBLE_OPEN_3] = False
    $tState[$SCENE_FOREIGN_ASSISTANT_VARIANT] = -1
    $tState[$SCENE_FOREIGN_ASSISTANT_HP] = 0
    $tState[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = 0
    $tState[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False
    Scene_ApplySchoolLayout($tState, $tState[$SCENE_ACTIVE_CLASSROOM])
    Return $tState
EndFunc

; Les trois Scene_Apply*Layout vident les pools du moteur de particules (US
; #787) : un effet en vol ne doit pas reapparaitre par-dessus la scene suivante.
; C'est le point de passage commun de tous les changements de scene ; l'appel du
; boot (Scene_CreateState, avant Gfx_Startup) est un no-op.
Func Scene_ApplySchoolLayout(ByRef $tState, $iClassroomIndex)
    Gfx_Clear()
    $tState[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_SCHOOL
    $tState[$SCENE_TURN_MAX] = Mission_GetSchoolTurnMax()
    $tState[$SCENE_WORLD_WIDTH] = 1024
    $tState[$SCENE_WORLD_HEIGHT] = 576
    $tState[$SCENE_ROOM_WIDTH] = 354
    $tState[$SCENE_ROOM_HEIGHT] = 199
    $tState[$SCENE_ROOM_1_X] = 428
    $tState[$SCENE_ROOM_1_Y] = 96
    $tState[$SCENE_ROOM_2_X] = 198
    $tState[$SCENE_ROOM_2_Y] = 212
    $tState[$SCENE_ROOM_3_X] = 30
    $tState[$SCENE_ROOM_3_Y] = 296
    Scene_ApplyClassroomCoordinates($tState, $iClassroomIndex)
EndFunc

Func Scene_ApplyStaffRoomLayout(ByRef $tState)
    Gfx_Clear()
    $tState[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM
    $tState[$SCENE_WORLD_WIDTH] = $STAFF_ROOM_WORLD_WIDTH
    $tState[$SCENE_WORLD_HEIGHT] = $STAFF_ROOM_WORLD_HEIGHT
    $tState[$SCENE_ACTIVE_ROOM_X] = 0
    $tState[$SCENE_ACTIVE_ROOM_Y] = 0
    $tState[$SCENE_ROOM_CENTER_X] = $STAFF_ROOM_CENTER_X
    $tState[$SCENE_ROOM_CENTER_Y] = $STAFF_ROOM_CENTER_Y
    $tState[$SCENE_PROF_X] = $STAFF_ROOM_PROF_X
    $tState[$SCENE_PROF_Y] = $STAFF_ROOM_PROF_Y
    $tState[$SCENE_PROF_AUTO_TARGET_X] = 0
    $tState[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $tState[$SCENE_PROF_RESTING] = False
    $tState[$SCENE_PROF_REST_TIMER] = 0
    $tState[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $tState[$SCENE_PROF_ACTION_TIMER] = 0
    $tState[$SCENE_TURN_ELAPSED] = 0
    $tState[$SCENE_TURN_MAX] = 1
    $tState[$SCENE_SELECTION_MODE] = 0
    $tState[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False
    $g_bStaffRoomDoorOpen = False
EndFunc

Func Scene_ApplyHomeLayout(ByRef $tState)
    Gfx_Clear()
    $tState[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_HOME
    $tState[$SCENE_WORLD_WIDTH] = $HOME_WORLD_WIDTH
    $tState[$SCENE_WORLD_HEIGHT] = $HOME_WORLD_HEIGHT
    $tState[$SCENE_ACTIVE_ROOM_X] = 0
    $tState[$SCENE_ACTIVE_ROOM_Y] = 0
    $tState[$SCENE_ROOM_CENTER_X] = $HOME_CENTER_X
    $tState[$SCENE_ROOM_CENTER_Y] = $HOME_CENTER_Y
    $tState[$SCENE_PROF_X] = $HOME_PROF_X
    $tState[$SCENE_PROF_Y] = $HOME_PROF_Y
    $tState[$SCENE_PROF_AUTO_TARGET_X] = 0
    $tState[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $tState[$SCENE_PROF_RESTING] = False
    $tState[$SCENE_PROF_REST_TIMER] = 0
    $tState[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $tState[$SCENE_PROF_ACTION_TIMER] = 0
    $tState[$SCENE_TURN_ELAPSED] = 0
    $tState[$SCENE_TURN_MAX] = 1
    $tState[$SCENE_SELECTION_MODE] = 0
    $tState[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] = False
EndFunc

Func Scene_IsSchool()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_SCHOOL)
EndFunc

Func Scene_IsStaffRoom()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM)
EndFunc

Func Scene_IsHome()
    Return ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_HOME)
EndFunc

; Arrivee en salle des profs ou a la maison : « Choisissez 1 action »
; (onBeginTurn de l'original, 1er tour hors classe, sauf en arret maladie ;
; issue #1201).
Func Scene_AnnounceOffClassFirstTurn()
    If Mission_IsCurrentSceneSickLeave() Then Return
    TurnAnnounce_TriggerOneAction()
EndFunc

; Vrai si on est dans une scene de pause off-class (salle des profs ou home).
; Staff_room et home partagent la meme mecanique : chrono, offres d'assistants,
; skills off-class, items de stock unique, etc. Seuls le rendu, les nodes de
; pathing et les cinematiques de sortie different.
Func Scene_IsRestRoom()
    Return (Scene_IsStaffRoom() Or Scene_IsHome())
EndFunc

Func Scene_GetClassDifficulty()
    Local $iDifficulty = Int($g_tScene[$SCENE_CLASS_DIFFICULTY])
    If $iDifficulty < 1 Then
        Return 1
    EndIf
    If $iDifficulty > 4 Then
        Return 4
    EndIf
    Return $iDifficulty
EndFunc

Func Scene_ProcessTurnAdvance($iTurnCount)
    If $iTurnCount <= 0 Or Not Scene_IsSchool() Then
        Return
    EndIf

    Local $tContext = State_CreateContext()
    For $i = 1 To $iTurnCount
        ; Plus aucun eleve actif apres l'action de James : l'original en remet un
        ; en jeu (issue #1217).
        ClassRevive_Check()
        ; « Contre attaque » vise le premier eleve qui blesse James apres son
        ; action : la memoire repart a vide avant le tour des etats (Solver,
        ; methode 4781 ; issue #1212).
        Skills_ClearTeacherDamageMemory()
        State_ProcessAllStudentsTiming("turn_end", $tContext)
        State_ProcessTeacherTiming("turn_end", $tContext)
        State_ProcessAllStudentsTiming("next_turn", $tContext)
        State_ProcessTeacherTiming("next_turn", $tContext)
        State_ProcessAllStudentsTiming("turn_start", $tContext)
        State_ProcessTeacherTiming("turn_start", $tContext)
        ; Tour des etats (issue #1196) : coups portes sur James, tirages de chute,
        ; durees fixes, deplacement des invisibles. Apres les effets de debut de
        ; tour -- un etat a duree fixe joue donc son dernier effet avant de
        ; tomber -- et avant l'action des eleves.
        StateTurn_ProcessTurn()
        ; La duree d'un etat est consommee ICI (US #878), une fois TOUS ses effets
        ; du tour appliques -- et non dans la passe "turn_end", qui tombe avant
        ; celle de "turn_start" et mangeait donc le dernier tick de tout etat a
        ; effet de debut de tour : « Exercice » (2 tours annonces) ne retirait
        ; qu'un point de vie, « Reflexion » et « Reconfort » (3 tours) qu'un tick
        ; sur deux annonces. C'est le piege que la bombe contournait en se posant
        ; SANS duree (cf. State_ResolveBombAdvance) ; elle reste soldee par son
        ; chapelet, ce changement ne la touche pas.
        Scene_DecrementStateDurations()
        Student_ProcessTurnActions()
        LateStudent_OnTurnAdvance(1)
        RaiseHand_OnTurnAdvance(1)
        ; Meme test apres le tour des etats et des absences (issue #1217).
        ClassRevive_Check()
        ; Objet au sol (US #745) : l'eleve vise le ramasse si James a joue autre
        ; chose et qu'il est toujours disponible a sa place.
        ClassroomObject_OnTurnAdvance(1)
    Next
EndFunc

; Fin d'une avancee de tour (US #878) : les durees des etats de la classe puis
; celles du prof. Un seul point d'appel, apres toutes les passes d'effets du tour
; -- un etat vit donc bien le nombre de tours annonce par sa description.
Func Scene_DecrementStateDurations()
    For $i = 0 To UBound($g_aStudents) - 1
        State_DecrementStudentDurations($i)
    Next
    State_DecrementTeacherDurations()
EndFunc

Func Scene_HasForeignAssistant()
    Return (Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT]) >= 0 And Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP]) > 0)
EndFunc

Func Scene_ResetForeignAssistant()
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_VARIANT] = -1
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] = 0
    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP_MAX] = 0
    ForeignAssistant_ResetIdle()
EndFunc

; Invocation (issue #686, mise en scene de l'original depuis l'issue #1138) :
; l'assistant tire au sort reste invisible jusqu'a ce que la partition
; d'invocation le revele dans sa fumee lavande (SceneScore_CbForeignReveal).
Func Scene_SummonForeignAssistant()
    If Not Scene_IsSchool() Then
        Return False
    EndIf

    Local $iVariant = Random(0, $FOREIGN_ASSISTANT_VARIANT_COUNT - 1, 1)
    If ForeignAssistant_GetAssetByVariant($iVariant) < 0 Then
        Return False
    EndIf

    Local $iHpMax = Random($FOREIGN_ASSISTANT_MIN_HP, $FOREIGN_ASSISTANT_MAX_HP, 1)
    If $iHpMax < $FOREIGN_ASSISTANT_MIN_HP Then
        $iHpMax = $FOREIGN_ASSISTANT_MIN_HP
    EndIf

    ForeignAssistant_StartSummon($iVariant, $iHpMax)
    Return True
EndFunc

; L'assistant absorbe des degats a la place de James. Le coup (et, au KO, sa
; defaite) est un retour de jeu de l'original (L_TriggerObject LangageAid,
; Manager.hx l. 5039) : sa partition passe par la file des retours. Au KO,
; l'assistant n'absorbe plus rien mais reste montre jusqu'a sa disparition dans
; la partition.
Func Scene_AbsorbDamageWithForeignAssistant($iDamage)
    $iDamage = Int($iDamage)
    If $iDamage <= 0 Or Not Scene_HasForeignAssistant() Then
        Return 0
    EndIf

    Local $iAbsorbed = $iDamage
    If $iAbsorbed > Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP]) Then
        $iAbsorbed = Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP])
    EndIf
    If $iAbsorbed <= 0 Then
        Return 0
    EndIf

    $g_tScene[$SCENE_FOREIGN_ASSISTANT_HP] -= $iAbsorbed
    Local $bKilled = (Int($g_tScene[$SCENE_FOREIGN_ASSISTANT_HP]) <= 0)
    If $bKilled Then
        ForeignAssistant_BeginGhost()
        Scene_ResetForeignAssistant()
    EndIf
    GameFeedback_Enqueue(SceneScoreBook_ForeignAssistantHit($iAbsorbed, $bKilled ? 1 : 0))

    Return $iAbsorbed
EndFunc

Func Scene_SyncCameraWorldBounds()
    $g_tCamera[$CAMERA_WORLD_WIDTH] = $g_tScene[$SCENE_WORLD_WIDTH]
    $g_tCamera[$CAMERA_WORLD_HEIGHT] = $g_tScene[$SCENE_WORLD_HEIGHT]
EndFunc

; Nom d'un type de scene pour le journal (#1092).
Func Scene_GetLogName($iSceneType)
    Switch $iSceneType
        Case $SCENE_TYPE_SCHOOL
            Return "ecole"
        Case $SCENE_TYPE_STAFF_ROOM
            Return "salle des profs"
        Case $SCENE_TYPE_HOME
            Return "maison"
    EndSwitch
    Return "scene " & $iSceneType
EndFunc

Func Scene_SetActiveScene($iSceneType)
    Local $iPreviousSceneType = Int($g_tScene[$SCENE_ACTIVE_TYPE])
    Log_FlushFpsAverage(Scene_GetLogName($iPreviousSceneType))
    Log_Info("Scene : " & Scene_GetLogName($iPreviousSceneType) & " -> " & Scene_GetLogName($iSceneType))
    Room_ResetCutsceneCamera()
    $g_bSchoolIntroDoorOpen = False
    $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = 0
    $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = 0
    $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
    ; Carte et detail d'eleve : pas de fondu d'une scene a l'autre (issue #1315).
    StudentInfo_Reset()
    $g_iHudHoverType = $HUD_SLOT_NONE
    $g_iHudHoverIndex = -1
    $g_iRestRoomHoveredActionSkillId = -1
    $g_iHomeHoveredValeurId = -1
    $g_bClassWindowHovered = False
    $g_bClassLightSwitchHovered = False
    ; Le voile du focus ne suit pas James hors de la classe (issue #1200).
    FocusVeil_Reset()
    ; Changement de scene : masquer toutes les popups (issue #577). Survols de
    ; l'UI hors-jeu + popups d'evenement temporisees (leur minuteur ne tourne
    ; qu'en classe : sans reset elles ressurgissent au retour en cours).
    RenderOutGameUi_ResetHover()
    StudentAttacks_ResetPopup()
    ; Mise en scene d'attaque en cours (US #1006) : sa partition n'avance qu'en
    ; classe. Soldee ici, effets appliques -- sinon elle gelerait et reprendrait
    ; au retour en cours, devant une classe qui a change.
    StudentAttackAnim_Reset()
    ; Main levee en attente / echange en cours (US #735) : soldes au changement
    ; de scene, comme la popup d'attaque (leurs minuteurs ne tournent qu'en classe).
    RaiseHand_Reset()
    ; Crise de nerfs en attente (issue #749) : elle ne se joue qu'en classe, une
    ; attente laissee en place ressortirait au retour en cours.
    CrisisCutscene_Reset()
    ; Objet lance (US #745) : il ne survit pas au changement de scene (son vol
    ; et ses particules ne sont mis a jour qu'en classe).
    ClassroomObject_Reset()
    GameTip_Reset()
    ; Dessin d'enfant affiche (issue #1177) : il ne survit pas a la scene.
    KidsDrawing_Close(False)
    ; Vide les animations de popup en cours (fade-in/out) : sinon une popup en train
    ; de disparaitre pourrait etre compositee par-dessus la nouvelle scene (#581).
    PopupAnim_Reset()
    ; Bulles de dialogue (issue #1309) : aucune ne survit a la scene.
    SpeechBubble_Reset()
    $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_NONE
    $g_hTeacherSpecialAnimTimer = 0
    $g_iTeacherSpecialTargetStudent = -1
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    ; Buff twinoide (issue #1041) : il ne vaut que pour le cours en cours. En
    ; quittant la classe le glow s'eteint et le buff est PERDU, il ne revient pas
    ; au prochain cours (les compteurs d'actions sont soldes par
    ; CourseAssistant_ResetRuntime dans les branches ci-dessous).
    If $iSceneType <> $SCENE_TYPE_SCHOOL Then
        $g_tScene[$SCENE_PROF_GLOW_ACTIVE] = False
    EndIf
    ; Pile de papier de la chambre (issue #1373) : renversee, elle revient au
    ; prochain retour chez soi apres un passage en classe (pas apres les ecrans
    ; hors jeu, qui ne changent pas de scene).
    If $iSceneType = $SCENE_TYPE_SCHOOL Then HomePaperPile_Reset()
    $g_bReplayTextPending = False ; pas de "Rejouez !" en attente d'une scene a l'autre (#463)
    $g_hReplayTextTimer = 0
    $g_tScene[$SCENE_PROF_AUTO_TARGET_X] = 0
    $g_tScene[$SCENE_PROF_AUTO_TARGET_Y] = 0
    $g_tScene[$SCENE_PROF_RESTING] = False
    $g_tScene[$SCENE_PROF_REST_TIMER] = 0
    $g_bHomePyjama = False
    ; Etat fatigue (issue #1153) : l'original recree James a chaque page. Il
    ; arrive fatigue a la maison, en forme ailleurs, quel que soit son
    ; self-control (le prochain changement de self-control le recalcule).
    TeacherTired_OnSceneEnter($iSceneType)
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    ScenePath_ClearCurrentPath()
    ; Grille de la classe (US #1160) : James s'arrete, la salle peut changer.
    NavClass_TeacherCancel()
    NavClass_Invalidate()
    Hud_ClearSelection()
    Student_ClearActiveGlowSelection()
    ; Changement de scene : les eleves en deplacement (issue #583) terminent
    ; leur marche instantanement, avant que le layout de la scene ne change.
    StudentWalk_FinishAll()

    Switch $iSceneType
        Case $SCENE_TYPE_STAFF_ROOM
            ; Einstein reveille a chaque entree en salle des profs : il ne dort que
            ; le temps de la scene courante, une fois que James lui a parle (#687).
            StaffRoom_ResetEinsteinState()
            ; Peggy : compteur de repliques remis a zero a chaque entree (#688).
            StaffRoom_ResetPeggyState()
            ; Un seul cafe par visite (t.cd.set("coffee", 99999), issue #1177).
            StaffRoom_ResetCoffeeState()
            ; Eddy : compteur de repliques remis a zero a chaque entree (#696).
            StaffRoom_ResetEddyState()
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL And Mission_HasActive() Then
                $g_tMission[$MISSION_COURSES_ELAPSED] = Int($g_tMission[$MISSION_COURSES_ELAPSED]) + 1
                Save_PersistMissionEndCause()
            EndIf
            Scene_ResetForeignAssistant()
            CourseAssistant_ResetRuntime()
            ; Sortie de cours : l'assistant invoque a ete consomme par le cours
            ; joue, on solde l'invocation. Une transition offclass -> offclass
            ; (fin de mission via « corriger les copies » -> hub post-mission) la
            ; PRESERVE, pour reporter l'assistant au 1er cours de la mission
            ; suivante (US #624).
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL Then
                $g_iStaffRoomSelectedAssistant = -1
            EndIf
            $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
            Student_CaptureBeatenLastCourse()
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL Then
                StaffRoom_StartChrono() ; sortie de classe : reset complet, meme si deja actif
            Else
                StaffRoom_EnsureChronoStarted()
            EndIf
            ; Transition vers le repos = nouveau tirage du pool d'assistants. Le
            ; choix d'assistant, lui, n'est solde qu'a la sortie d'un cours
            ; (ci-dessus). Le chargement d'une partie deja en repos passe par
            ; Game_FinalizeLoadedState et ne re-tire pas.
            StaffRoom_RollAssistantOffers()
            ; Eddy ou Peggy, d'apres les assistants proposes (issue #1200).
            StaffRoom_RollResident()
            Scene_ApplyStaffRoomLayout($g_tScene)
            Scene_AnnounceOffClassFirstTurn()
        Case $SCENE_TYPE_HOME
            ; Lumiere allumee a chaque arrivee (setHomeLight(true), issue #1177).
            HomeLight_Reset()
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL And Mission_HasActive() Then
                $g_tMission[$MISSION_COURSES_ELAPSED] = Int($g_tMission[$MISSION_COURSES_ELAPSED]) + 1
                Save_PersistMissionEndCause()
            EndIf
            Scene_ResetForeignAssistant()
            CourseAssistant_ResetRuntime()
            ; Sortie de cours : l'assistant invoque a ete consomme par le cours
            ; joue, on solde l'invocation. Une transition offclass -> offclass
            ; (fin de mission via « corriger les copies » -> hub post-mission) la
            ; PRESERVE, pour reporter l'assistant au 1er cours de la mission
            ; suivante (US #624).
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL Then
                $g_iStaffRoomSelectedAssistant = -1
            EndIf
            $g_iSchoolTurnElapsedBeforeStaffRoom = $g_tScene[$SCENE_TURN_ELAPSED]
            Student_CaptureBeatenLastCourse()
            If $iPreviousSceneType = $SCENE_TYPE_SCHOOL Then
                StaffRoom_StartChrono() ; sortie de classe : reset complet, meme si deja actif
            Else
                StaffRoom_EnsureChronoStarted()
            EndIf
            ; Idem cote home : nouveau passage au repos = nouveau tirage. Le choix
            ; d'assistant n'est solde qu'a la sortie d'un cours (ci-dessus).
            StaffRoom_RollAssistantOffers()
            ; Le menu de deco (et son nuancier) doit etre referme a l'arrivee dans
            ; la home, meme s'il etait ouvert avant le depart en cours (issue #371),
            ; sans fondu ni decalage de camera restant (issue #1380).
            HomeDecoMenu_Reset()
            Scene_ApplyHomeLayout($g_tScene)
            Scene_AnnounceOffClassFirstTurn()
        Case Else
            Local $bComingFromRest = ($iPreviousSceneType = $SCENE_TYPE_STAFF_ROOM Or $iPreviousSceneType = $SCENE_TYPE_HOME)
            Local $bNewCourse = ($bComingFromRest And Mission_HasActive())
            ; Le cours se deroule dans la salle de sa matiere (issue #628). On
            ; applique le layout de cette salle AVANT de repositionner les eleves :
            ; leurs places (et celles des tables) sont calculees sur la grille de
            ; la salle active. Hors mission active (exploration/debug), on garde la
            ; salle courante pour que les touches pave num. 1/2/3 restent operantes.
            Local $iCourseClassroom = $g_tScene[$SCENE_ACTIVE_CLASSROOM]
            If Mission_HasActive() Then $iCourseClassroom = Mission_GetCourseClassroomIndex()
            Scene_ApplySchoolLayout($g_tScene, $iCourseClassroom)
            If $bComingFromRest Then
                Student_ResetForNewCourse()
                Scene_RepositionExistingStudents()
                ; Eleve recu hors cours (issue #1187) : il attend dehors et entre
                ; des le debut du cours.
                BonusStudent_OnCourseStart()
                Skills_ResetAllCooldowns()
                ; « Plus de choix » redemande sa confirmation au premier achat
                ; de chaque cours (issue #1198).
                Skills_ResetMoreChoicesPurchase()
            EndIf
            CourseAssistant_ActivateSelectedAssistant()
            ; Presence visuelle (issue #615) : l'assistant entre par la porte
            ; et marche jusqu'a son poste.
            AssistVisual_OnCourseStart()
            If $bComingFromRest Then
                $g_tScene[$SCENE_TURN_ELAPSED] = 0
            ElseIf $g_iSchoolTurnElapsedBeforeStaffRoom >= 0 Then
                $g_tScene[$SCENE_TURN_ELAPSED] = $g_iSchoolTurnElapsedBeforeStaffRoom
            EndIf
            If $bNewCourse Then
                ; Nouveau cours d'une meme mission : on remet a zero les compteurs
                ; « gagne en cours » (XP du prof + evolution de note par eleve), sinon
                ; ils tireraient du cours precedent (XP residuelle au bilan, tampon
                ; vert d'evolution sur des eleves non travailles). Fait avant la
                ; sauvegarde pour que le save reflete les compteurs remis a zero.
                Mission_ResetInClassCounters()
                ; Nouvelle fenetre de suivi des deblocages d'assistants : le bilan
                ; de fin de cours n'annoncera que les paliers franchis pendant ce
                ; cours (issue #369).
                AssistantUnlock_BeginUnlockBatch()
                Save_SaveGame()
            EndIf
    EndSwitch

    Scene_SyncCameraWorldBounds()
    $g_tCamera[$CAMERA_INTRO_TIMER] = TimerInit()
    ; Le contexte (ecole/salle des profs/home) determine la main de skills
    ; visible (cours vs off-class) ; sans invalidation immediate, le filet
    ; periodique de Skills_RefreshVisibilityCache (jusqu'a 12 frames) peut ne
    ; pas encore avoir rafraichi $g_aSkillsCachedOffClassSkills au moment ou
    ; Render_InvalidateAllCaches() force le rebuild du bitmap HUD juste apres :
    ; celui-ci fige alors une main perimee (icones invisibles mais restant
    ; cliquables, le hit-test relisant l'etat a jour a chaque frame).
    Skills_InvalidateVisibilityCache()
    Render_InvalidateAllCaches()
    If $iSceneType = $SCENE_TYPE_SCHOOL Then
        ; Le tirage de la main est differe jusqu'a la fin de la cinematique
        ; d'arrivee (issue #325) : les slots restent vides pendant l'entree.
        School_BeginCourseArrival()
    EndIf
EndFunc

Func Scene_ApplyClassroomCoordinates(ByRef $tState, $iClassroomIndex)
    Local $iRoomX = 0
    Local $iRoomY = 0

    Switch $iClassroomIndex
        Case 1
            $iRoomX = $tState[$SCENE_ROOM_2_X]
            $iRoomY = $tState[$SCENE_ROOM_2_Y]
        Case 2
            $iRoomX = $tState[$SCENE_ROOM_3_X]
            $iRoomY = $tState[$SCENE_ROOM_3_Y]
        Case Else
            $iClassroomIndex = 0
            $iRoomX = $tState[$SCENE_ROOM_1_X]
            $iRoomY = $tState[$SCENE_ROOM_1_Y]
    EndSwitch

    $tState[$SCENE_ACTIVE_CLASSROOM] = $iClassroomIndex
    $tState[$SCENE_ACTIVE_ROOM_X] = $iRoomX
    $tState[$SCENE_ACTIVE_ROOM_Y] = $iRoomY
    $tState[$SCENE_ROOM_CENTER_X] = $iRoomX + 177
    $tState[$SCENE_ROOM_CENTER_Y] = $iRoomY + 104
    $tState[$SCENE_PROF_X] = $iRoomX + 105
    $tState[$SCENE_PROF_Y] = $iRoomY + 135
EndFunc

Func Scene_SetActiveClassroom($iClassroomIndex)
    $g_tCamera[$CAMERA_MANUAL_OFFSET_X] = 0
    $g_tCamera[$CAMERA_MANUAL_OFFSET_Y] = 0
    Student_ClearActiveGlowSelection()
    Scene_ResetForeignAssistant()
    Scene_ApplySchoolLayout($g_tScene, $iClassroomIndex)
    Scene_SyncCameraWorldBounds()
    Scene_InvalidateTableLayoutCache()
    Scene_RefreshStudentSeatWorldPositions()
    Render_RebuildStaticScene()
EndFunc

Func Scene_BuildClassroom()
    Scene_GenerateTables()
    Scene_GenerateStudents()
    Student_BuildTintLayers()
    Skills_EnsureTeacherState()
    Skills_RollTurnHand()

    Scene_SyncCameraWorldBounds()
EndFunc

Func Scene_GenerateTables()
    ReDim $g_aTables[0][$TABLE_MAX]
    Scene_InvalidateTableLayoutCache()
    Local $aSeatMask[$CLASSROOM_LAYOUT_ROWS][$CLASSROOM_LAYOUT_COLS]
    Local $iRequiredSeats = Scene_GetRequiredStudentCount()

    For $iTry = 0 To 24
        ReDim $g_aTables[0][$TABLE_MAX]
        Scene_GenerateSeatMask($aSeatMask)

        For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
            For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
                If $aSeatMask[$iRow][$iCol] Then
                    Scene_AddTableFixed($iRow, $iCol)
                EndIf
            Next
        Next

        If UBound($g_aTables) >= $iRequiredSeats Then
            Return
        EndIf
    Next
EndFunc

Func Scene_GetRequiredStudentCount()
    If Mission_HasActive() And UBound($g_aMissionStudents) > 0 Then
        Return UBound($g_aMissionStudents)
    EndIf
    Return 0
EndFunc

Func Scene_GenerateSeatMask(ByRef $aSeatMask)
    Local $aColumnPatterns[11] = [ _
        "00XX0X00", _
        "00X0XX00", _
        "00XX0XX0", _
        "0X0XX0X0", _
        "XX0XX0XX", _
        "XX0XX0X0", _
        "X0XX0XX0", _
        "0XXX0X00", _
        "00X0XXX0", _
        "0XXX0XX0", _
        "0XX0XXX0" _
    ]
    Local $sPattern = $aColumnPatterns[Random(0, UBound($aColumnPatterns) - 1, 1)]

    For $iTry = 0 To 32
        For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
            For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
                $aSeatMask[$iRow][$iCol] = False
            Next
        Next

        Local $iSingleTableColumns = 0

        For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
            If StringMid($sPattern, $iCol + 1, 1) <> "X" Then
                ContinueLoop
            EndIf

            Local $iTableCount = Scene_RollColumnTableCount()
            If $iTableCount = 1 Then
                $iSingleTableColumns += 1
            EndIf
            Scene_ApplyColumnSeatMask($aSeatMask, $iCol, $iTableCount)
        Next

        If $iSingleTableColumns < 3 Then
            Return
        EndIf
    Next

    ; Fallback if all retries hit the mono-table constraint.
    For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
        If StringMid($sPattern, $iCol + 1, 1) = "X" Then
            Scene_ApplyColumnSeatMask($aSeatMask, $iCol, 2)
        EndIf
    Next
EndFunc

Func Scene_RollColumnTableCount()
    Local $iRoll = Random(1, 100, 1)
    If $iRoll <= 20 Then
        Return 1
    ElseIf $iRoll <= 75 Then
        Return 2
    EndIf
    Return 3
EndFunc

Func Scene_ApplyColumnSeatMask(ByRef $aSeatMask, $iCol, $iTableCount)
    Switch $iTableCount
        Case 1
            $aSeatMask[Random(0, $CLASSROOM_LAYOUT_ROWS - 1, 1)][$iCol] = True

        Case 2
            Local $iPair = Random(0, 2, 1)
            Switch $iPair
                Case 0
                    $aSeatMask[0][$iCol] = True
                    $aSeatMask[1][$iCol] = True
                Case 1
                    $aSeatMask[0][$iCol] = True
                    $aSeatMask[2][$iCol] = True
                Case 2
                    $aSeatMask[1][$iCol] = True
                    $aSeatMask[2][$iCol] = True
            EndSwitch

        Case Else
            For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
                $aSeatMask[$iRow][$iCol] = True
            Next
    EndSwitch
EndFunc

Func Scene_AddTableFixed($iRow, $iCol)
    Local $iSize = UBound($g_aTables)
    ReDim $g_aTables[$iSize + 1][$TABLE_MAX]

    $g_aTables[$iSize][$TABLE_ROW] = $iRow
    $g_aTables[$iSize][$TABLE_COL] = $iCol
    $g_aTables[$iSize][$TABLE_OCCUPANT] = -1
    Scene_InvalidateTableLayoutCache()
EndFunc

Func Scene_GenerateStudents()
    ; Nouvelle classe : chaque eleve tire sa vitesse de marche (US #1160).
    NavClass_ResetStudentSpeeds()
    Local $bUseMissionStudents = (Mission_HasActive() And UBound($g_aMissionStudents) > 0)
    Local $iStudentCount = 3 + Int($g_tScene[$SCENE_PROF_LEVEL] / 5) + Random(0, 3, 1)
    If $bUseMissionStudents Then
        $iStudentCount = UBound($g_aMissionStudents)
    EndIf
    If $iStudentCount > UBound($g_aTables) Then
        $iStudentCount = UBound($g_aTables)
    EndIf
    If Not $bUseMissionStudents And $iStudentCount > 8 Then
        $iStudentCount = 8
    EndIf
    If $iStudentCount > UBound($g_aStudentFirstNames) Then
        $iStudentCount = UBound($g_aStudentFirstNames)
    EndIf
    If $iStudentCount > UBound($g_aStudentLastNames) Then
        $iStudentCount = UBound($g_aStudentLastNames)
    EndIf
    If $iStudentCount < 0 Then
        $iStudentCount = 0
    EndIf

    ReDim $g_aStudents[$iStudentCount][$STUDENT_MAX]
    State_ResetActiveStates()
    Local $aFirstNamePool[0]
    Local $aLastNamePool[0]
    Local $aCharacterIndexPool[0]
    Local $aUsedUniqueCharacterIds[0]
    Data_BuildShuffledNamePool($g_aStudentLastNames, $aLastNamePool)
    If $bUseMissionStudents Then
        ReDim $aFirstNamePool[$iStudentCount]
        For $i = 0 To $iStudentCount - 1
            $aFirstNamePool[$i] = String($g_aMissionStudents[$i][$MISSION_STUDENT_FIRST_NAME])
        Next
    Else
        Data_BuildShuffledNamePool($g_aStudentFirstNames, $aFirstNamePool)
        Data_BuildAvailableCharacterIndexPool(Int($g_tScene[$SCENE_PROF_LEVEL]), $aCharacterIndexPool)
    EndIf

    Local $aSeatOrder[UBound($g_aTables)]
    For $i = 0 To UBound($aSeatOrder) - 1
        $aSeatOrder[$i] = $i
    Next
    For $i = UBound($aSeatOrder) - 1 To 1 Step -1
        Local $iSwapIndex = Random(0, $i, 1)
        Local $iTempSeatIndex = $aSeatOrder[$i]
        $aSeatOrder[$i] = $aSeatOrder[$iSwapIndex]
        $aSeatOrder[$iSwapIndex] = $iTempSeatIndex
    Next

    For $i = 0 To $iStudentCount - 1
        Local $iSeatIndex = $aSeatOrder[$i]

        $g_aStudents[$i][$STUDENT_NAME] = $aFirstNamePool[$i]
        $g_aStudents[$i][$STUDENT_LAST_NAME] = $aLastNamePool[$i]
        If $bUseMissionStudents Then
            $g_aStudents[$i][$STUDENT_CHARACTER_ID] = Int($g_aMissionStudents[$i][$MISSION_STUDENT_CHARACTER_ID])
            $g_aStudents[$i][$STUDENT_GRADE] = Number($g_aMissionStudents[$i][$MISSION_STUDENT_BASE_GRADE])
        Else
            Local $iCharIndex = Data_GetRandomCharacterIndexFromPool($aCharacterIndexPool, $aUsedUniqueCharacterIds)
            If $iCharIndex < 0 Then
                Game_FatalStartupError("Le tirage des caracteres est impossible avec les contraintes rarete et unicite.")
            EndIf
            $g_aStudents[$i][$STUDENT_CHARACTER_ID] = Int($g_aCharacters[$iCharIndex][$CHARACTER_DEF_ID])
            $g_aStudents[$i][$STUDENT_GRADE] = Data_GetRandomBaseGrade()
        EndIf
        Scene_RollStudentBody($i)
        $g_aStudents[$i][$STUDENT_ROW] = $g_aTables[$iSeatIndex][$TABLE_ROW]
        $g_aStudents[$i][$STUDENT_COL] = $g_aTables[$iSeatIndex][$TABLE_COL]
        $g_aStudents[$i][$STUDENT_SEATED] = True
        Scene_ApplyStudentSeatWorldPosition($i)

        $g_aTables[$iSeatIndex][$TABLE_OCCUPANT] = $i
    Next
    If Not $bUseMissionStudents Then
        Mission_SyncStudentsFromClass()
    EndIf

    ; Tirage eventuel d'un eleve en retard (US #711), apres le placement.
    LateStudent_RollAtBuild()
    ; Premier cours de la classe : hostiles et comptes a rebours (issue #1195).
    StudentTurn_ResetForNewCourse()
EndFunc

; Tire la vie, l'ennui et l'apparence de l'eleve $i (prenom deja pose : il donne
; le sexe). Partage par la generation de la classe et l'eleve recu (issue #1187).
Func Scene_RollStudentBody($i)
    ; Betise (issue #1260) : iq tire une fois pour toutes, note d'arrivee = note
    ; posee juste avant par l'appelant ; la betise en decoule a chaque cours.
    Local $iCharacterId = Int($g_aStudents[$i][$STUDENT_CHARACTER_ID])
    $g_aStudents[$i][$STUDENT_IQ] = LifeBarRules_RollIq(Random(), Data_GetCharacterModIqById($iCharacterId))
    $g_aStudents[$i][$STUDENT_FROM_GRADE] = Number($g_aStudents[$i][$STUDENT_GRADE])
    Student_ApplyCourseLifeBar($i)
    $g_aStudents[$i][$STUDENT_BOREDOM_MAX] = Random(0, 4, 1)
    If $g_aStudents[$i][$STUDENT_BOREDOM_MAX] > 0 Then
        $g_aStudents[$i][$STUDENT_BASE_BOREDOM] = Random(0, $g_aStudents[$i][$STUDENT_BOREDOM_MAX], 1)
    Else
        $g_aStudents[$i][$STUDENT_BASE_BOREDOM] = 0
    EndIf
    $g_aStudents[$i][$STUDENT_BOREDOM] = $g_aStudents[$i][$STUDENT_BASE_BOREDOM]
    StudentTurn_InitStudent($i)
    $g_aStudents[$i][$STUDENT_SPRITE_ID] = Mod($i, 8)
    $g_aStudents[$i][$STUDENT_SEX] = BonusStudent_SexForFirstName($g_aStudents[$i][$STUDENT_NAME])
    ; Look tire comme l'original (iso/Student.hx, initSkin), cf. StudentLook.au3 :
    ; meme tirage que le bouton « Au hasard » de l'editeur de skin (#1266).
    Student_ApplyLook($i, StudentLook_Roll(Int($g_aStudents[$i][$STUDENT_SEX])))
EndFunc

; Pose un look (StudentLook_Roll) sur l'eleve $i. Les teintes sont stockees en ARGB
; opaque, comme les a toujours lues le rendu.
Func Student_ApplyLook($i, $aLook)
    $g_aStudents[$i][$STUDENT_SEX] = $aLook[$SLOOK_SEX]
    $g_aStudents[$i][$STUDENT_HEAD_ID] = $aLook[$SLOOK_HEAD]
    $g_aStudents[$i][$STUDENT_BOTTOM_ID] = $aLook[$SLOOK_BOTTOM]
    $g_aStudents[$i][$STUDENT_HAIR_ID] = $aLook[$SLOOK_HAIR]
    $g_aStudents[$i][$STUDENT_TOP_ID] = $aLook[$SLOOK_TOP]
    $g_aStudents[$i][$STUDENT_MOUTH_IDLE_ID] = $aLook[$SLOOK_MOUTH]
    $g_aStudents[$i][$STUDENT_EYES_ID] = $aLook[$SLOOK_EYES]
    $g_aStudents[$i][$STUDENT_BOTTOM_TINT] = BitOR(0xFF000000, $aLook[$SLOOK_BOTTOM_TINT])
    $g_aStudents[$i][$STUDENT_HAIR_TINT] = BitOR(0xFF000000, $aLook[$SLOOK_HAIR_TINT])
    $g_aStudents[$i][$STUDENT_TOP_TINT] = BitOR(0xFF000000, $aLook[$SLOOK_TOP_TINT])
    $g_aStudents[$i][$STUDENT_SKIN_TINT] = BitOR(0xFF000000, $aLook[$SLOOK_SKIN_TINT])
EndFunc

Func Scene_RepositionExistingStudents()
    Scene_GenerateTables()

    Local $iStudentCount = UBound($g_aStudents)
    Local $iTableCount = UBound($g_aTables)
    If $iStudentCount <= 0 Or $iTableCount <= 0 Then
        Return
    EndIf

    Local $aSeatOrder[$iTableCount]
    For $i = 0 To $iTableCount - 1
        $aSeatOrder[$i] = $i
    Next
    For $i = $iTableCount - 1 To 1 Step -1
        Local $iSwapIndex = Random(0, $i, 1)
        Local $iTempSeatIndex = $aSeatOrder[$i]
        $aSeatOrder[$i] = $aSeatOrder[$iSwapIndex]
        $aSeatOrder[$iSwapIndex] = $iTempSeatIndex
    Next

    Local $iAssignCount = $iStudentCount
    If $iAssignCount > $iTableCount Then
        $iAssignCount = $iTableCount
    EndIf

    For $i = 0 To $iAssignCount - 1
        Local $iSeatIndex = $aSeatOrder[$i]
        $g_aStudents[$i][$STUDENT_ROW] = $g_aTables[$iSeatIndex][$TABLE_ROW]
        $g_aStudents[$i][$STUDENT_COL] = $g_aTables[$iSeatIndex][$TABLE_COL]
        $g_aStudents[$i][$STUDENT_SEATED] = True
        Scene_ApplyStudentSeatWorldPosition($i)
        $g_aTables[$iSeatIndex][$TABLE_OCCUPANT] = $i
    Next
EndFunc

Func Scene_GetHoveredStudent($iMouseX, $iMouseY)
    For $i = UBound($g_aStudents) - 1 To 0 Step -1
        ; Un eleve au coin reste survolable : sa fiche reste consultable (issue
        ; #1230). Sa position monde est celle de son marcheur.
        If Not $g_aStudents[$i][$STUDENT_SEATED] And Not StudentCorner_IsHeldInCorner($i) Then
            ContinueLoop
        EndIf

        Local $iScreenX = Render_WorldToScreenX($g_aStudents[$i][$STUDENT_WORLD_X])
        Local $iScreenY = Render_WorldToScreenY($g_aStudents[$i][$STUDENT_WORLD_Y])

        ; Bornes inclusives d'origine -> HitTest_PointInRect (et non _PointInRectWH).
        If HitTest_PointInRect($iMouseX, $iMouseY, $iScreenX, $iScreenY, $iScreenX + Render_ScaledSize(12), $iScreenY + Render_ScaledSize(22)) Then
            Return $i
        EndIf
    Next

    Return -1
EndFunc

Func Scene_FindTableIndex($iRow, $iCol)
    Scene_EnsureTableLayoutCache()
    If $iRow < 0 Or $iRow >= $CLASSROOM_LAYOUT_ROWS Or $iCol < 0 Or $iCol >= $CLASSROOM_LAYOUT_COLS Then
        Return -1
    EndIf
    Return $g_aTableIndexGrid[$iRow][$iCol]
EndFunc

; Place libre choisie au hasard parmi les tables marquees libres dans
; $aOccupied (issue #658, deplacement d'un eleve invisible). Le tableau
; d'occupation est fourni par l'appelant (et non relu depuis $g_aTables) pour
; pouvoir reserver localement les places deja attribuees dans la meme passe,
; cf. Skills_HandleLeaderAction. Retourne -1 s'il n'en reste aucune.
Func Scene_FindRandomFreeTableIndex(ByRef $aOccupied)
    Local $aFree[0]
    For $i = 0 To UBound($aOccupied) - 1
        If Not $aOccupied[$i] Then
            ReDim $aFree[UBound($aFree) + 1]
            $aFree[UBound($aFree) - 1] = $i
        EndIf
    Next
    If UBound($aFree) = 0 Then
        Return -1
    EndIf
    Return $aFree[Random(0, UBound($aFree) - 1, 1)]
EndFunc

; Ancre monde de la place (rangee, colonne), independamment de l'eleve qui
; l'occupe : permet de replacer un decor sur une place vide ou dont l'occupant
; s'est deplace. Retourne False si aucune table n'occupe cette case.
Func Scene_GetSeatAnchor($iRow, $iCol, ByRef $iWorldX, ByRef $iWorldY)
    Local $iTableIndex = Scene_FindTableIndex($iRow, $iCol)
    If $iTableIndex < 0 Then Return False
    $iWorldX = Scene_GetTableWorldX($iTableIndex) + $CLASSROOM_SEAT_ANCHOR_OFFSET_X
    $iWorldY = Scene_GetTableWorldY($iTableIndex) + $CLASSROOM_SEAT_ANCHOR_OFFSET_Y
    Return True
EndFunc

Func Scene_ApplyStudentSeatWorldPosition($iStudentIndex)
    Local $iSeatX = 0
    Local $iSeatY = 0
    If Not Scene_GetSeatAnchor($g_aStudents[$iStudentIndex][$STUDENT_ROW], $g_aStudents[$iStudentIndex][$STUDENT_COL], $iSeatX, $iSeatY) Then
        $g_aStudents[$iStudentIndex][$STUDENT_WORLD_X] = 0
        $g_aStudents[$iStudentIndex][$STUDENT_WORLD_Y] = 0
        Return False
    EndIf

    $g_aStudents[$iStudentIndex][$STUDENT_WORLD_X] = $iSeatX
    $g_aStudents[$iStudentIndex][$STUDENT_WORLD_Y] = $iSeatY
    Return True
EndFunc

Func Scene_RefreshStudentSeatWorldPositions()
    For $i = 0 To UBound($g_aStudents) - 1
        Scene_ApplyStudentSeatWorldPosition($i)
    Next
    ; L'objet au sol est ancre a une place, lui aussi : il suit la disposition
    ; de la salle qui vient d'etre (re)calculee.
    ClassroomObject_RefreshWorldPosition()
EndFunc

Func Scene_MoveStudentToTable($iStudent, $iTableIndex)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return False
    EndIf

    Local $iOldTableIndex = Scene_FindTableIndex($g_aStudents[$iStudent][$STUDENT_ROW], $g_aStudents[$iStudent][$STUDENT_COL])
    If $iOldTableIndex >= 0 And $iOldTableIndex < UBound($g_aTables) Then
        $g_aTables[$iOldTableIndex][$TABLE_OCCUPANT] = -1
    EndIf

    $g_aStudents[$iStudent][$STUDENT_ROW] = $g_aTables[$iTableIndex][$TABLE_ROW]
    $g_aStudents[$iStudent][$STUDENT_COL] = $g_aTables[$iTableIndex][$TABLE_COL]
    $g_aTables[$iTableIndex][$TABLE_OCCUPANT] = $iStudent
    ; Deplacement anime (issue #583) : la logique est deja resolue, l'eleve
    ; marche vers sa nouvelle place (L_SwapTo : goto(seat, 0.5), US #1161) ;
    ; placement instantane en repli.
    If Not StudentWalk_StartSwap($iStudent) Then
        Scene_ApplyStudentSeatWorldPosition($iStudent)
    EndIf
    Return True
EndFunc

; Avance une table d'un rang vers le tableau (skill chouchou « Déménageur »,
; US #775). La case visee doit etre libre de TOUTE table : c'est a l'appelant de
; le verifier (MoveTableAnim_CanMoveTable). La rangee de l'occupant suit celle
; de sa table, mais sa position visuelle n'est PAS recalculee ici : il est debout
; a cote et rejoint sa place a pied a la fin de la glisse. Une place surveillee
; par Dwayne suit la table (issue #1212).
Func Scene_MoveTableForward($iTableIndex)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return False
    EndIf

    Local $iRow = Int($g_aTables[$iTableIndex][$TABLE_ROW])
    If $iRow <= 0 Then
        Return False
    EndIf

    $g_aTables[$iTableIndex][$TABLE_ROW] = $iRow - 1
    Local $iCol = Int($g_aTables[$iTableIndex][$TABLE_COL])
    CourseAssistant_OnTableMoved($iRow, $iCol, $iRow - 1, $iCol)
    Local $iOccupant = Int($g_aTables[$iTableIndex][$TABLE_OCCUPANT])
    If $iOccupant >= 0 And $iOccupant < UBound($g_aStudents) Then
        $g_aStudents[$iOccupant][$STUDENT_ROW] = $iRow - 1
    EndIf

    ; Grille d'index, positions monde et ordre de tri refaits au prochain acces.
    $g_bTableCacheDirty = True
    Return True
EndFunc

; Une place est-elle occupee du point de vue des deplacements d'eleves
; (Meneur) ? Un eleve exclu (skill Exclusion) dont l'animation de sortie est
; terminee a quitte la classe : sa place redevient une cible valide, meme si son
; cartable reste affiche (occupation visuelle conservee via TABLE_OCCUPANT,
; US #711/#727). Tant qu'il marche encore vers la porte (walker vivant), la
; place reste consideree occupee -> elle n'est liberee qu'a la fin du fondu.
Func Scene_IsTableOccupiedForMovement($iTableIndex)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return False
    EndIf
    Local $iOccupant = Int($g_aTables[$iTableIndex][$TABLE_OCCUPANT])
    If $iOccupant < 0 Then
        Return False
    EndIf
    If Student_IsExcluded($iOccupant) And Not StudentWalk_IsWalking($iOccupant) Then
        Return False
    EndIf
    Return True
EndFunc

Func Scene_SwapStudentsTables($iStudentA, $iStudentB)
    If $iStudentA < 0 Or $iStudentA >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $iStudentB < 0 Or $iStudentB >= UBound($g_aStudents) Then
        Return False
    EndIf
    If $iStudentA = $iStudentB Then
        Return False
    EndIf

    Local $iTableA = Scene_FindTableIndex($g_aStudents[$iStudentA][$STUDENT_ROW], $g_aStudents[$iStudentA][$STUDENT_COL])
    Local $iTableB = Scene_FindTableIndex($g_aStudents[$iStudentB][$STUDENT_ROW], $g_aStudents[$iStudentB][$STUDENT_COL])
    If $iTableA < 0 Or $iTableB < 0 Then
        Return False
    EndIf

    Local $iRowA = $g_aStudents[$iStudentA][$STUDENT_ROW]
    Local $iColA = $g_aStudents[$iStudentA][$STUDENT_COL]
    $g_aStudents[$iStudentA][$STUDENT_ROW] = $g_aStudents[$iStudentB][$STUDENT_ROW]
    $g_aStudents[$iStudentA][$STUDENT_COL] = $g_aStudents[$iStudentB][$STUDENT_COL]
    $g_aStudents[$iStudentB][$STUDENT_ROW] = $iRowA
    $g_aStudents[$iStudentB][$STUDENT_COL] = $iColA

    $g_aTables[$iTableA][$TABLE_OCCUPANT] = $iStudentB
    $g_aTables[$iTableB][$TABLE_OCCUPANT] = $iStudentA

    ; Deplacement anime (issue #583) : les deux eleves marchent vers leur
    ; nouvelle place, au plancher, le second 200 ms apres le premier (L_SwapTo,
    ; US #1161) ; placement instantane en repli.
    If Not StudentWalk_StartSwap($iStudentA) Then
        Scene_ApplyStudentSeatWorldPosition($iStudentA)
    EndIf
    If Not StudentWalk_StartSwap($iStudentB, $SMR_SWAP_NEXT_DELAY_MS) Then
        Scene_ApplyStudentSeatWorldPosition($iStudentB)
    EndIf
    Return True
EndFunc

Func Scene_InvalidateTableLayoutCache()
    $g_bTableCacheDirty = True
    $g_iTableCacheClassroom = -1
    $g_iTableCacheCount = -1
EndFunc

Func Scene_GetActiveClassroomGridOrigin(ByRef $iGridOriginX, ByRef $iGridOriginY)
    Local $iRoomX = 0
    Local $iRoomY = 0

    Switch $g_tScene[$SCENE_ACTIVE_CLASSROOM]
        Case 1
            $iRoomX = $g_tScene[$SCENE_ROOM_2_X]
            $iRoomY = $g_tScene[$SCENE_ROOM_2_Y]
        Case 2
            $iRoomX = $g_tScene[$SCENE_ROOM_3_X]
            $iRoomY = $g_tScene[$SCENE_ROOM_3_Y]
        Case Else
            $iRoomX = $g_tScene[$SCENE_ROOM_1_X]
            $iRoomY = $g_tScene[$SCENE_ROOM_1_Y]
    EndSwitch

    $iGridOriginX = $iRoomX + 114
    $iGridOriginY = $iRoomY + 111
EndFunc

; Coin monde d'une table posee a (rang, colonne) de la grille, hors decalage
; d'animation. La colonne peut etre fractionnaire (milieu theorique d'un rang).
Func Scene_GridTableWorldPoint($iGridOriginX, $iGridOriginY, $iRow, $fCol, ByRef $fWorldX, ByRef $fWorldY)
    $fWorldX = $iGridOriginX + ($iRow * $g_tScene[$SCENE_GRID_STEP_X]) + ($fCol * $g_tScene[$SCENE_COLUMN_STEP_X]) - 16
    $fWorldY = $iGridOriginY + ($iRow * $g_tScene[$SCENE_GRID_STEP_Y]) + ($fCol * $g_tScene[$SCENE_COLUMN_STEP_Y]) - 38
EndFunc

; Ancre d'une place de la salle active, qu'une table y soit posee ou non (meme
; point que Scene_GetSeatAnchor sur une table posee, hors animation).
Func Scene_GetTheoreticalSeatAnchor($iRow, $fCol, ByRef $fWorldX, ByRef $fWorldY)
    Local $iGridOriginX = 0, $iGridOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iGridOriginX, $iGridOriginY)
    Scene_GridTableWorldPoint($iGridOriginX, $iGridOriginY, $iRow, $fCol, $fWorldX, $fWorldY)
    $fWorldX += $CLASSROOM_SEAT_ANCHOR_OFFSET_X
    $fWorldY += $CLASSROOM_SEAT_ANCHOR_OFFSET_Y
EndFunc

Func Scene_EnsureTableLayoutCache()
    Local $iTableCount = UBound($g_aTables)
    If Not $g_bTableCacheDirty And $g_iTableCacheClassroom = $g_tScene[$SCENE_ACTIVE_CLASSROOM] And $g_iTableCacheCount = $iTableCount Then
        Return
    EndIf

    ReDim $g_aTableWorldX[$iTableCount]
    ReDim $g_aTableWorldY[$iTableCount]
    ReDim $g_aTableDepthY[$iTableCount]
    ReDim $g_aTableOrder[$iTableCount]
    For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
        For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
            $g_aTableIndexGrid[$iRow][$iCol] = -1
        Next
    Next

    Local $iGridOriginX = 0
    Local $iGridOriginY = 0
    Local $iTableAsset = Render_GetClassroomTableAsset()
    Local $iTableHeight = Render_GetAssetHeight($iTableAsset)
    Scene_GetActiveClassroomGridOrigin($iGridOriginX, $iGridOriginY)

    ; Table en cours de deplacement (skill « Déménageur », US #775) : son
    ; decalage visuel entre dans la position ET dans la profondeur, pour que le
    ; tri suive la table pendant sa glisse. Tableaux vides hors animation.
    Local $bAnimOffsets = (UBound($g_aTableAnimOffsetX) = $iTableCount)

    For $i = 0 To $iTableCount - 1
        Local $iWorldX = 0, $iWorldY = 0
        Scene_GridTableWorldPoint($iGridOriginX, $iGridOriginY, $g_aTables[$i][$TABLE_ROW], $g_aTables[$i][$TABLE_COL], $iWorldX, $iWorldY)
        If $bAnimOffsets Then
            $iWorldX += $g_aTableAnimOffsetX[$i]
            $iWorldY += $g_aTableAnimOffsetY[$i]
        EndIf

        $g_aTableWorldX[$i] = $iWorldX
        $g_aTableWorldY[$i] = $iWorldY
        $g_aTableDepthY[$i] = ($iWorldY - 1) + $iTableHeight
        $g_aTableOrder[$i] = $i
        If $g_aTables[$i][$TABLE_ROW] >= 0 And $g_aTables[$i][$TABLE_ROW] < $CLASSROOM_LAYOUT_ROWS And $g_aTables[$i][$TABLE_COL] >= 0 And $g_aTables[$i][$TABLE_COL] < $CLASSROOM_LAYOUT_COLS Then
            $g_aTableIndexGrid[$g_aTables[$i][$TABLE_ROW]][$g_aTables[$i][$TABLE_COL]] = $i
        EndIf
    Next

    For $i = 0 To $iTableCount - 2
        For $j = $i + 1 To $iTableCount - 1
            Local $iTableA = $g_aTableOrder[$i]
            Local $iTableB = $g_aTableOrder[$j]
            If Render_CompareDepth($g_aTableDepthY[$iTableA], $g_aTableWorldX[$iTableA], $g_aTableDepthY[$iTableB], $g_aTableWorldX[$iTableB]) > 0 Then
                Local $iTemp = $g_aTableOrder[$i]
                $g_aTableOrder[$i] = $g_aTableOrder[$j]
                $g_aTableOrder[$j] = $iTemp
            EndIf
        Next
    Next

    $g_bTableCacheDirty = False
    $g_iTableCacheClassroom = $g_tScene[$SCENE_ACTIVE_CLASSROOM]
    $g_iTableCacheCount = $iTableCount
EndFunc

Func Scene_GetTableWorldX($iTableIndex)
    Scene_EnsureTableLayoutCache()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableWorldX) Then
        Return 0
    EndIf
    Return $g_aTableWorldX[$iTableIndex]
EndFunc

Func Scene_GetTableWorldY($iTableIndex)
    Scene_EnsureTableLayoutCache()
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTableWorldY) Then
        Return 0
    EndIf
    Return $g_aTableWorldY[$iTableIndex]
EndFunc

; Clic en arret maladie (issue #1179) : « Se lever ! », le menu de deco (hors
; visite de l'infirmiere) et les objets de la chambre, qui repondent par une
; replique de delire (Iso.setAmbiantDesc). Les actions restent bloquees
; (allowClick = !sick de l'original).
Func Scene_HandleSickLeaveClick($iMouseX, $iMouseY)
    If Scene_HandleRoomGoToClassButtonClick($iMouseX, $iMouseY) Then Return True
    If Not HomeMedic_IsSickAtHome() Then Return False
    If HomeMedic_IsLockingActions() Or TeacherCutscene_IsActive() Then Return False
    If HomeDecoMenu_HandleClick($iMouseX, $iMouseY) Then Return True
    If Scene_HandleHomeValeurFrameClick($iMouseX, $iMouseY) Then Return True
    Return Scene_HandleHomeClick($iMouseX, $iMouseY)
EndFunc

Func Scene_HandleDecorClick($iMouseX, $iMouseY)
    If HomeDecoMenu_HandleClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleRoomGoToClassButtonClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If Scene_HandleStaffRoomClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    ; Cadres "valeur" du mur : priorite propre (verifies avant le decor/actions).
    If Scene_HandleHomeValeurFrameClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    ; Chambre : dispatch unifie par l'objet du dessus (issue #721).
    If Scene_HandleHomeClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    ; Hors classe, un clic sur le sol deplace James (US #1165).
    If NavRoom_HandleFloorClick() Then
        Return True
    EndIf

    If Scene_HandleSwapSeatClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    ; Fenetre de rue : priorite propre, avant le decor (comme au survol).
    If Scene_HandleWallStreetWindowClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    ; Interrupteur des neons (issue #1200), meme regime.
    If ClassLight_HandleSwitchClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    ; Decor de classe : dispatch unifie par l'objet du dessus (issue #721).
    If Scene_HandleClassDecorClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    Return False
EndFunc

; Survol des objets d'action en rest room (issue #427) : renvoie l'id du skill
; off-class correspondant a l'objet survole (canape = repos, copies = correction,
; ordinateur = partage), ou -1. Mutualise les hitboxes des handlers de clic ;
; le mapping passe par la main off-class reelle, donc une action indisponible
; (ex. correction dans le hub post-mission) ne renvoie aucun skill.
Func Scene_GetHoveredRestRoomActionSkillId($iMouseX, $iMouseY)
    ; Occlusion unifiee (issue #721) : l'objet d'action sous le curseur vient du
    ; resolveur de la scene (cache rafraichi en tete du hover block), pas de
    ; hitbox bbox independantes. Une action n'est retenue que si elle est l'objet
    ; du DESSUS (un decor devant, ou une zone transparente de la boite du bureau,
    ; ne declenche plus la popup). Le mapping passe par la main off-class reelle :
    ; une action indisponible (correction en hub post-mission) est deja absente
    ; des candidats (cf. Scene_BuildHomeHitCandidates), donc aucun skill renvoye.
    Local $iKind = -1
    If Scene_IsStaffRoom() Then
        Switch $g_iStaffRoomHoverKind
            Case $SR_HIT_COUCH
                $iKind = 0
            Case $SR_HIT_COPIES
                $iKind = 1
            Case $SR_HIT_COMPUTER
                $iKind = 2
        EndSwitch
    ElseIf Scene_IsHome() Then
        Switch $g_iHomeHoverKind
            Case $HOME_HIT_COUCH
                $iKind = 0
            Case $HOME_HIT_COPIES
                $iKind = 1
            Case $HOME_HIT_COMPUTER
                $iKind = 2
        EndSwitch
    EndIf

    Switch $iKind
        Case 0
            Return Skills_GetOffClassSkillIdByLogicKey("offclass_rest")
        Case 1
            Return Skills_GetOffClassSkillIdByLogicKey("offclass_correct_copies")
        Case 2
            Return Skills_GetOffClassSkillIdByLogicKey("offclass_share_experience")
    EndSwitch
    Return -1
EndFunc

; 1ere selection du changement de place posee sur un siege VIDE (US #994).
; -1 tant qu'aucune place n'est retenue ; le filet sur
; Scene_IsTableOccupiedForMovement evite de garder une place devenue occupee.
Func Scene_GetSwapSelectedEmptyTable()
    If $g_iSwapSelectedEmptyTable < 0 Or $g_iSwapSelectedEmptyTable >= UBound($g_aTables) Then
        Return -1
    EndIf
    If Scene_IsTableOccupiedForMovement($g_iSwapSelectedEmptyTable) Then
        Return -1
    EndIf

    Return $g_iSwapSelectedEmptyTable
EndFunc

Func Scene_SelectSwapEmptyTable($iTableIndex)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return False
    EndIf

    Student_ClearActiveGlowSelection()
    $g_iSwapSelectedEmptyTable = Int($iTableIndex)
    Return True
EndFunc

Func Scene_ClearSwapEmptyTableSelection()
    $g_iSwapSelectedEmptyTable = -1
EndFunc

Func Scene_HandleSwapSeatClick($iMouseX, $iMouseY)
    Local $bSeat = Hud_IsSeatActionSelected()
    If Not Hud_IsSwapActionSelected() And Not $bSeat Then
        Return False
    EndIf

    Local $iTableIndex = Scene_GetHoveredEmptySeatTableIndex($iMouseX, $iMouseY)
    If $iTableIndex < 0 Then
        Return False
    EndIf
    If Scene_IsTableOccupiedForMovement($iTableIndex) Then
        Return False
    EndIf

    ; « Déménageur » sur une table vide (issue #1212).
    If $bSeat Then Return Skills_UseSelectedHudActionSkillOnSeat($iTableIndex)
    Return Skills_UseSelectedHudActionSkillOnEmptyTable($iTableIndex)
EndFunc

Func Scene_HandleWallStreetWindowClick($iMouseX, $iMouseY)
    Local $aWallWorldX[3] = [$g_tScene[$SCENE_ROOM_1_X] + 48, $g_tScene[$SCENE_ROOM_2_X] + 48, $g_tScene[$SCENE_ROOM_3_X] + 48]
    Local $aWallWorldY[3] = [$g_tScene[$SCENE_ROOM_1_Y] + 32, $g_tScene[$SCENE_ROOM_2_Y] + 31, $g_tScene[$SCENE_ROOM_3_Y] + 32]
    Local $iWindowWidth = 20
    Local $iWindowHeight = 15

    For $iWall = 0 To 2
        Local $iBaseScreenX = Render_WorldToScreenX($aWallWorldX[$iWall])
        Local $iBaseScreenY = Render_WorldToScreenY($aWallWorldY[$iWall])

        For $iWindow = 0 To 3
            Local $iBottomLeftX = $iBaseScreenX + Render_ScaledSize($g_aWallStreetWindowX[$iWindow])
            Local $iBottomLeftY = $iBaseScreenY + Render_ScaledSize($g_aWallStreetWindowY[$iWindow])

            If Scene_IsPointInsideIsoWallWindow($iMouseX, $iMouseY, $iBottomLeftX, $iBottomLeftY, $iWindowWidth, $iWindowHeight) Then
                Scene_ToggleWallStreetWindow($iWall, $iWindow, $aWallWorldX[$iWall], $aWallWorldY[$iWall], $iWindowWidth, $iWindowHeight)
                Return True
            EndIf
        Next
    Next

    Return False
EndFunc

; Clic sur une fenetre (Manager.hx l. 2121) : ouverte, elle se ferme en jouant
; son clip (faisceau etroit, puis plus rien) ; fermee, elle se rouvre d'un coup.
; Bruit de rideau (« Frout. ») au-dessus de la fenetre et vent a Lib.rnd(0.1, 0.2).
; La lumiere de la salle active est dessinee a chaque image ; celle d'une autre
; salle est cuite dans les couches statiques, a reconstruire.
Func Scene_ToggleWallStreetWindow($iWall, $iWindow, $iWallWorldX, $iWallWorldY, $iWindowWidth, $iWindowHeight)
    Local $bOpen = ($g_aWallStreetWindowSun[$iWall][$iWindow] <> 0)
    $g_aWallStreetWindowSun[$iWall][$iWindow] = ($bOpen ? 0 : 1)
    $g_aWallStreetWindowCloseTimer[$iWall][$iWindow] = ($bOpen ? TimerInit() : 0)
    Teacher_SpawnTapTextAtWorld($iWallWorldX + $g_aWallStreetWindowX[$iWindow] + Int($iWindowWidth / 2), _
            $iWallWorldY + $g_aWallStreetWindowY[$iWindow] - Int($iWindowWidth / 4) - $iWindowHeight, _
            L10n_Get("CurtainNoise"), 0xFFFFFF)
    Sound_PlaySfxEx("assets/sounds/sfx/70__SFX_windDouble.wav", Random($DECOR_WINDOW_SFX_VOLUME_MIN, $DECOR_WINDOW_SFX_VOLUME_MAX))
    If $iWall <> Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) Then Render_RebuildStaticScene()
EndFunc

; Fenetres ouvertes ou fermees au hasard a chaque cours (Manager.hx l. 2102 :
; open = rseed.random(2) == 0), dans la salle du cours seulement : celles des
; salles non actives sont fermees (issue #1199). Leurs videoprojecteurs aussi
; sont eteints : seule la salle du cours garde l'etat que James lui laisse.
Func Scene_PrepareCourseRoomDecor()
    Local $iActiveWall = Int($g_tScene[$SCENE_ACTIVE_CLASSROOM])
    ; Videoprojecteurs : salle 2 (index 1) et salle 3 (index 2).
    If $iActiveWall <> 1 Then $g_tScene[$SCENE_VIDEOPROJECTEUR_ON] = False
    If $iActiveWall <> 2 Then $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2] = False
    For $iWall = 0 To 2
        For $iWindow = 0 To 3
            $g_aWallStreetWindowSun[$iWall][$iWindow] = (($iWall = $iActiveWall) ? Random(0, 1, 1) : 0)
            $g_aWallStreetWindowCloseTimer[$iWall][$iWindow] = 0
        Next
    Next
EndFunc

; Vrai si le point ecran survole une fenetre de classe (wall street), sans effet
; de bord. Meme geometrie iso que Scene_HandleWallStreetWindowClick : pilote la
; popup de survol "Fenetre".
Func Scene_IsPointOnWallStreetWindow($iMouseX, $iMouseY)
    Local $aWallWorldX[3] = [$g_tScene[$SCENE_ROOM_1_X] + 48, $g_tScene[$SCENE_ROOM_2_X] + 48, $g_tScene[$SCENE_ROOM_3_X] + 48]
    Local $aWallWorldY[3] = [$g_tScene[$SCENE_ROOM_1_Y] + 32, $g_tScene[$SCENE_ROOM_2_Y] + 31, $g_tScene[$SCENE_ROOM_3_Y] + 32]
    Local $iWindowWidth = 20
    Local $iWindowHeight = 15

    For $iWall = 0 To 2
        Local $iBaseScreenX = Render_WorldToScreenX($aWallWorldX[$iWall])
        Local $iBaseScreenY = Render_WorldToScreenY($aWallWorldY[$iWall])

        For $iWindow = 0 To 3
            Local $iBottomLeftX = $iBaseScreenX + Render_ScaledSize($g_aWallStreetWindowX[$iWindow])
            Local $iBottomLeftY = $iBaseScreenY + Render_ScaledSize($g_aWallStreetWindowY[$iWindow])

            If Scene_IsPointInsideIsoWallWindow($iMouseX, $iMouseY, $iBottomLeftX, $iBottomLeftY, $iWindowWidth, $iWindowHeight) Then
                Return True
            EndIf
        Next
    Next

    Return False
EndFunc

Func Scene_IsPointInsideIsoWallWindow($iPointX, $iPointY, $iBottomLeftX, $iBottomLeftY, $iWidth, $iHeight)
    Local $fU1 = Render_ScaledSize($iWidth)
    Local $fU2 = -Render_ScaledSize($iWidth / 2)
    Local $fV1 = 0
    Local $fV2 = -Render_ScaledSize($iHeight)
    Local $fDx = $iPointX - $iBottomLeftX
    Local $fDy = $iPointY - $iBottomLeftY

    If $fU1 = 0 Or $fV2 = 0 Then
        Return False
    EndIf

    Local $fA = $fDx / $fU1
    Local $fB = ($fDy - ($fA * $fU2)) / $fV2

    Return ($fA >= 0 And $fA <= 1 And $fB >= 0 And $fB <= 1)
EndFunc

Func Scene_HandleSkullyClick($iMouseX, $iMouseY)
    If Not Scene_IsPointInsideSkully($iMouseX, $iMouseY) Then
        Return False
    EndIf

    $g_tScene[$SCENE_SKULLY_FLIP] = Not $g_tScene[$SCENE_SKULLY_FLIP]
    ; Petit saut sur place + son ; DecorFx_TriggerSkullyHop force le rebuild
    ; (skully exclu du bake pendant l'animation), issue #719.
    DecorFx_TriggerSkullyHop()
    Return True
EndFunc

Func Scene_IsPointInsideSkully($iMouseX, $iMouseY)
    Local $iLeft = 0
    Local $iTop = 0
    Local $iRight = 0
    Local $iBottom = 0

    Render_GetSkullyScreenBounds($iLeft, $iTop, $iRight, $iBottom)
    Return HitTest_PointInRect($iMouseX, $iMouseY, $iLeft, $iTop, $iRight, $iBottom)
EndFunc

Func Scene_HandleBonaparteClick($iMouseX, $iMouseY)
    If Not Scene_IsPointInsideBonaparte($iMouseX, $iMouseY) Then
        Return False
    EndIf

    $g_tScene[$SCENE_BONAPARTE_ALT_HEAD] = Not $g_tScene[$SCENE_BONAPARTE_ALT_HEAD]
    ; Petit saut sur place + son (issue #719). Le rebuild est force par le trigger.
    DecorFx_TriggerBonaparteHop()
    Return True
EndFunc

Func Scene_IsPointInsideBonaparte($iMouseX, $iMouseY)
    Local $iLeft = 0
    Local $iTop = 0
    Local $iRight = 0
    Local $iBottom = 0

    Render_GetBonaparteScreenBounds($iLeft, $iTop, $iRight, $iBottom)
    Return HitTest_PointInRect($iMouseX, $iMouseY, $iLeft, $iTop, $iRight, $iBottom)
EndFunc

; Videoprojecteur : bascule desormais dispatchee par salle
; (Scene_ToggleVideoprojecteurByRoom) depuis le resolveur d'occlusion (#721).

Global Const $SCENE_FISH_TANK_SFX_COOLDOWN_MS = 1000
Global $g_hSceneFishTankSfxTimer = 0

Func Scene_HandleAquariumClick($iMouseX, $iMouseY)
    Local $iLeft = 0
    Local $iTop = 0
    Local $iRight = 0
    Local $iBottom = 0

    Render_GetAquariumScreenBounds($iLeft, $iTop, $iRight, $iBottom)
    If HitTest_PointInRect($iMouseX, $iMouseY, $iLeft, $iTop, $iRight, $iBottom) Then
        ; cd.hasSet("fishTank", 30) de l'original : une fois par seconde au plus.
        If $g_hSceneFishTankSfxTimer = 0 Or TimerDiff($g_hSceneFishTankSfxTimer) >= $SCENE_FISH_TANK_SFX_COOLDOWN_MS Then
            $g_hSceneFishTankSfxTimer = TimerInit()
            Sound_PlaySfx("assets/sounds/sfx/38__SFX_fishTank.wav")
        EndIf
        Return True
    EndIf

    Return False
EndFunc

; Armoire double cliquable (#557, #721) : ouverture/fermeture desormais
; dispatchee par salle (Scene_ToggleArmoireDoubleByRoom) depuis le resolveur
; d'occlusion, en pixel-perfect sur l'asset reellement dessine (miroir salle 1,
; variante ouverte). L'echange de sprite passe par la cle de cache de piece.

; Hamster cliquable (issue #719) : clip lib.Hamster de l'original et ses deux
; sons (issue #1179).
Func Scene_HandleHamsterClick($iMouseX, $iMouseY)
    If Not Scene_IsSchool() Then
        Return False
    EndIf
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    Render_GetWorldAssetScreenBoundsAt($ASSET_HAMSTER, $g_tScene[$SCENE_ROOM_2_X] + 189, $g_tScene[$SCENE_ROOM_2_Y] + 23, $iLeft, $iTop, $iRight, $iBottom)
    If Not HitTest_PointInRect($iMouseX, $iMouseY, $iLeft, $iTop, $iRight, $iBottom) Then
        Return False
    EndIf
    DecorFx_TriggerHamsterShake()
    Return True
EndFunc

; Interrupteur cliquable (issue #719) : inclus dans la texture du mur (pas
; d'asset propre), hitbox rectangulaire en coordonnees monde locales 62,70->63,73
; (mur dessine a roomX+3, roomY-3) elargie d'une petite marge de confort. Present
; dans les 3 salles. Clic : son + onomatopee flottante "Clic." (mode tap).
Func Scene_HandleInterrupteurClick($iMouseX, $iMouseY)
    If Not Scene_IsSchool() Then
        Return False
    EndIf
    Local $aRoomX[3] = [$g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_2_X], $g_tScene[$SCENE_ROOM_3_X]]
    Local $aRoomY[3] = [$g_tScene[$SCENE_ROOM_1_Y], $g_tScene[$SCENE_ROOM_2_Y], $g_tScene[$SCENE_ROOM_3_Y]]
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    For $i = 0 To 2
        Render_GetWorldRectScreenBounds($aRoomX[$i] + 63, $aRoomY[$i] + 65, $aRoomX[$i] + 68, $aRoomY[$i] + 72, $iLeft, $iTop, $iRight, $iBottom)
        If HitTest_PointInRect($iMouseX, $iMouseY, $iLeft, $iTop, $iRight, $iBottom) Then
            ; setNeon : SBANK.click().play(0.6) (Manager.hx l. 2886, issue #1342).
            Sound_PlaySfxEx("assets/sounds/sfx/54__SFX_click.wav", $LIGHT_SWITCH_SFX_VOLUME)
            Teacher_SpawnTapText($iMouseX, $iMouseY, L10n_Get("LightSwitchNoise"), 0xFFFFFF)
            Return True
        EndIf
    Next
    Return False
EndFunc

; Globe cliquable (issue #719) : le clip « globe » de l'original (issue #1258).
Func Scene_HandleGlobeClick($iMouseX, $iMouseY)
    If Not Scene_IsSchool() Then
        Return False
    EndIf
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    Render_GetWorldAssetScreenBoundsAt($ASSET_DECO_GLOBE, $g_tScene[$SCENE_ROOM_1_X] + 182, $g_tScene[$SCENE_ROOM_1_Y] + 141, $iLeft, $iTop, $iRight, $iBottom)
    If Not HitTest_PointInRect($iMouseX, $iMouseY, $iLeft, $iTop, $iRight, $iBottom) Then
        Return False
    EndIf
    DecorFx_TriggerGlobe()
    Return True
EndFunc

; =====================================================================
;  Resolveur d'occlusion UNIFIE de la classe / ecole (issue #721)
;  ------------------------------------------------------------------
;  Le decor de classe (13 types sur 3 salles) etait teste par une cascade
;  survol "specifique->general" ET par des handlers de clic dans un ordre
;  DIFFERENT. On construit une seule liste de candidats et survol-nom + clic
;  la consomment -> ordre unique. Tout est rectangulaire (meme les composites
;  Skully/Bonaparte via leurs bounds dedies) : testeur vide, la boite suffit.
;  La liste est l'INVERSE EXACT de la priorite de l'ancienne cascade (Skully
;  le plus prioritaire => dessine "devant" => resolu en premier), donc le
;  survol reste identique. Fenetres de rue et eleves gardent leur chemin
;  propre (priorite geree en amont dans main.au3 / le routeur de clic).
; =====================================================================
Global Enum $CLS_HIT_SKULLY, $CLS_HIT_BONAPARTE, $CLS_HIT_AQUARIUM, $CLS_HIT_HAMSTER, $CLS_HIT_GLOBE, $CLS_HIT_COUCOU, $CLS_HIT_COFFRE, $CLS_HIT_MATH, $CLS_HIT_VIDEOPROJ, $CLS_HIT_ARMOIRE, $CLS_HIT_DRAWINGS, $CLS_HIT_LIGHTSWITCH, $CLS_HIT_XMAS_STAR
Global Const $CLS_CAND_ASSET = $HT_COL_USER0
Global Const $CLS_CAND_WX = $HT_COL_USER0 + 1
Global Const $CLS_CAND_WY = $HT_COL_USER0 + 2
Global Const $CLS_CAND_ROOM = $HT_COL_USER0 + 3 ; salle 0..2 pour les objets multi-instances (armoire, videoprojecteur), -1 sinon
Global Const $CLS_CAND_COLS = $HT_COL_USER0 + 4

; Candidat purement rectangulaire (boite = test) : composites Skully/Bonaparte
; (union corps+tete+chapeau) et interrupteur (rect mural sans asset propre).
Func __ClassAddRectCand(ByRef $aCand, ByRef $iRow, $iKind, $iLeft, $iTop, $iRight, $iBottom, $iRoom = -1)
    $aCand[$iRow][$HT_COL_TESTER] = ""
    $aCand[$iRow][$HT_COL_L] = $iLeft
    $aCand[$iRow][$HT_COL_T] = $iTop
    $aCand[$iRow][$HT_COL_R] = $iRight
    $aCand[$iRow][$HT_COL_B] = $iBottom
    $aCand[$iRow][$HT_COL_ID] = $iKind
    $aCand[$iRow][$CLS_CAND_ROOM] = $iRoom
    $iRow += 1
EndFunc

; Candidat pixel-perfect (alpha) pour un objet de decor a asset unique dessine
; a (wx,wy) : la popup ne se declenche plus sur la zone transparente de la
; boite englobante (ex. mur au-dessus de l'armoire, issue #721). La boite reste
; renseignee comme pre-filtre.
Func __ClassAddAssetCand(ByRef $aCand, ByRef $iRow, $iKind, $iAsset, $iWorldX, $iWorldY, $iRoom = -1)
    Local $iLeft = 0, $iTop = 0, $iRight = 0, $iBottom = 0
    Render_GetWorldAssetScreenBoundsAt($iAsset, $iWorldX, $iWorldY, $iLeft, $iTop, $iRight, $iBottom)
    $aCand[$iRow][$HT_COL_TESTER] = "HitTest_TesterWorldAssetOpaque"
    $aCand[$iRow][$HT_COL_L] = $iLeft
    $aCand[$iRow][$HT_COL_T] = $iTop
    $aCand[$iRow][$HT_COL_R] = $iRight
    $aCand[$iRow][$HT_COL_B] = $iBottom
    $aCand[$iRow][$HT_COL_ID] = $iKind
    $aCand[$iRow][$CLS_CAND_ASSET] = $iAsset
    $aCand[$iRow][$CLS_CAND_WX] = $iWorldX
    $aCand[$iRow][$CLS_CAND_WY] = $iWorldY
    $aCand[$iRow][$CLS_CAND_ROOM] = $iRoom
    $iRow += 1
EndFunc

; Liste des candidats de decor de classe, ordonnee ARRIERE->AVANT (inverse de
; la priorite de l'ancienne cascade). 20 instances, plus l'etoile du sapin de
; la salle active a Noel (issue #1268) ; sans elle, la derniere ligne reste vide
; (boite degeneree : aucun hit, cf. HitTest_ResolveTopmost).
Func Scene_BuildClassHitCandidates()
    Local $aCand[21][$CLS_CAND_COLS]
    Local $iRow = 0
    Local $iL = 0, $iT = 0, $iR = 0, $iB = 0
    Local $aRoomX[3] = [$g_tScene[$SCENE_ROOM_1_X], $g_tScene[$SCENE_ROOM_2_X], $g_tScene[$SCENE_ROOM_3_X]]
    Local $aRoomY[3] = [$g_tScene[$SCENE_ROOM_1_Y], $g_tScene[$SCENE_ROOM_2_Y], $g_tScene[$SCENE_ROOM_3_Y]]

    ; --- Arriere : interrupteurs (3 salles) : rect mural (pas d'asset propre) ---
    For $i = 0 To 2
        Render_GetWorldRectScreenBounds($aRoomX[$i] + 63, $aRoomY[$i] + 65, $aRoomX[$i] + 68, $aRoomY[$i] + 72, $iL, $iT, $iR, $iB)
        __ClassAddRectCand($aCand, $iRow, $CLS_HIT_LIGHTSWITCH, $iL, $iT, $iR, $iB)
    Next
    ; --- Dessins d'enfants (3) : pixel-perfect ---
    Local $aDrawX[3] = [$g_tScene[$SCENE_ROOM_1_X] + 295, $g_tScene[$SCENE_ROOM_2_X] + 239, $g_tScene[$SCENE_ROOM_3_X] + 211]
    Local $aDrawY[3] = [$g_tScene[$SCENE_ROOM_1_Y] + 67, $g_tScene[$SCENE_ROOM_2_Y] + 39, $g_tScene[$SCENE_ROOM_3_Y] + 25]
    For $i = 0 To 2
        __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_DRAWINGS, $ASSET_DECO_DRAWINGS, $aDrawX[$i], $aDrawY[$i])
    Next
    ; --- Armoires doubles (3) : pixel-perfect sur l'asset REELLEMENT dessine.
    ; Salle 1 = sprite MIROIR (_FLIP), variante ouverte selon l'etat : ce sont de
    ; vrais bitmaps pre-miroir/ouverts, donc lecture alpha directe (pas de miroir
    ; par colonne). Fin du survol/clic sur le mur transparent au-dessus. La salle
    ; est memorisee pour cibler la bonne armoire au clic (dimensions ouverte
    ; possiblement differentes). ---
    Local $iArmoire1 = $g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_1] ? $ASSET_ARMOIRE_DOUBLE_OPEN_FLIP : $ASSET_ARMOIRE_DOUBLE_FLIP
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_ARMOIRE, $iArmoire1, $g_tScene[$SCENE_ROOM_1_X] + 317, $g_tScene[$SCENE_ROOM_1_Y] + 78, 0)
    Local $iArmoire2 = $g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_2] ? $ASSET_ARMOIRE_DOUBLE_OPEN : $ASSET_ARMOIRE_DOUBLE
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_ARMOIRE, $iArmoire2, $g_tScene[$SCENE_ROOM_2_X] + 86, $g_tScene[$SCENE_ROOM_2_Y] + 43, 1)
    Local $iArmoire3 = $g_tScene[$SCENE_ARMOIRE_DOUBLE_OPEN_3] ? $ASSET_ARMOIRE_DOUBLE_OPEN : $ASSET_ARMOIRE_DOUBLE
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_ARMOIRE, $iArmoire3, $g_tScene[$SCENE_ROOM_3_X] + 30, $g_tScene[$SCENE_ROOM_3_Y] + 71, 2)
    ; --- Videoprojecteurs (salles 2 et 3) : pixel-perfect, salle memorisee ---
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_VIDEOPROJ, $ASSET_DECO_VIDEOPROJECTEUR, $g_tScene[$SCENE_ROOM_2_X] + 174, $g_tScene[$SCENE_ROOM_2_Y] + 132, 1)
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_VIDEOPROJ, $ASSET_DECO_VIDEOPROJECTEUR, $g_tScene[$SCENE_ROOM_3_X] + 76, $g_tScene[$SCENE_ROOM_3_Y] + 94, 2)
    ; --- Portraits de maths (2) : pixel-perfect ---
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_MATH, $ASSET_MATH_CARDE_1_FLIP, $g_tScene[$SCENE_ROOM_2_X] + 28, $g_tScene[$SCENE_ROOM_2_Y] + 80)
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_MATH, $ASSET_MATH_CARDE_2_FLIP, $g_tScene[$SCENE_ROOM_2_X] + 37, $g_tScene[$SCENE_ROOM_2_Y] + 72)
    ; --- Objets uniques (du plus general au plus prioritaire) : pixel-perfect ---
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_COFFRE, $ASSET_COFFRE_FORT, $g_tScene[$SCENE_ROOM_1_X] + 114, $g_tScene[$SCENE_ROOM_1_Y] + 29)
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_COUCOU, $ASSET_COUCOU, $g_tScene[$SCENE_ROOM_1_X] + 210, $g_tScene[$SCENE_ROOM_1_Y] + 24)
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_GLOBE, $ASSET_DECO_GLOBE, $g_tScene[$SCENE_ROOM_1_X] + 182, $g_tScene[$SCENE_ROOM_1_Y] + 141)
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_HAMSTER, $ASSET_HAMSTER, $g_tScene[$SCENE_ROOM_2_X] + 189, $g_tScene[$SCENE_ROOM_2_Y] + 23)
    __ClassAddAssetCand($aCand, $iRow, $CLS_HIT_AQUARIUM, $ASSET_AQUARIUM, $g_tScene[$SCENE_ROOM_2_X] + 261, $g_tScene[$SCENE_ROOM_2_Y] + 48)
    ; --- Etoile du sapin de la salle active (issue #1268) : rectangle de
    ; l'etoile croise avec l'alpha du sapin ---
    XmasHats_AddStarCandidate($aCand, $iRow, $CLS_HIT_XMAS_STAR, $XMAS_HAT_PLACE_CLASS)
    ; --- Avant : Bonaparte puis Skully : composites (union corps+tete+chapeau),
    ; restent rectangulaires ---
    Render_GetBonaparteScreenBounds($iL, $iT, $iR, $iB)
    __ClassAddRectCand($aCand, $iRow, $CLS_HIT_BONAPARTE, $iL, $iT, $iR, $iB)
    Render_GetSkullyScreenBounds($iL, $iT, $iR, $iB)
    __ClassAddRectCand($aCand, $iRow, $CLS_HIT_SKULLY, $iL, $iT, $iR, $iB)

    Return $aCand
EndFunc

; Objet de decor de classe du dessus sous le curseur. Renvoie via ByRef le type
; ($CLS_HIT_*, -1 si aucun) et, pour un objet multi-instances, la salle (0..2).
Func Scene_ResolveClassHit($iMouseX, $iMouseY, ByRef $iKind, ByRef $iRoom)
    $iKind = -1
    $iRoom = -1
    If Not Scene_IsSchool() Then
        Return
    EndIf
    Local $aCand = Scene_BuildClassHitCandidates()
    Local $iTop = HitTest_ResolveTopmost($aCand, $iMouseX, $iMouseY)
    If $iTop < 0 Then
        Return
    EndIf
    $iKind = $aCand[$iTop][$HT_COL_ID]
    $iRoom = $aCand[$iTop][$CLS_CAND_ROOM]
EndFunc

; Nom (cle L10n) de l'objet de decor de classe survole, ou "" (issue #719/#721).
Func Scene_GetClassDecorHoverName($iMouseX, $iMouseY)
    Local $iKind = -1, $iRoom = -1
    Scene_ResolveClassHit($iMouseX, $iMouseY, $iKind, $iRoom)
    Switch $iKind
        Case $CLS_HIT_SKULLY
            Return "Skully"
        Case $CLS_HIT_BONAPARTE
            Return "Skully2"
        Case $CLS_HIT_AQUARIUM
            Return "FishTank"
        Case $CLS_HIT_HAMSTER
            Return "Hamster"
        Case $CLS_HIT_GLOBE
            Return "Earth"
        Case $CLS_HIT_COUCOU
            Return "Cuckoo"
        Case $CLS_HIT_COFFRE
            Return "Safe"
        Case $CLS_HIT_MATH
            Return "MathPortraits"
        Case $CLS_HIT_VIDEOPROJ
            Return "Projector"
        Case $CLS_HIT_ARMOIRE
            Return "Closet"
        Case $CLS_HIT_DRAWINGS
            Return "KidsDrawing"
        Case $CLS_HIT_LIGHTSWITCH
            Return "LightSwitch"
        Case $CLS_HIT_XMAS_STAR
            Return "XmasStar"
    EndSwitch
    Return ""
EndFunc

; Bascule le videoprojecteur de la salle donnee (1 = salle 2, 2 = salle 3).
Func Scene_ToggleVideoprojecteurByRoom($iRoom)
    If $iRoom = 1 Then
        $g_tScene[$SCENE_VIDEOPROJECTEUR_ON] = Not $g_tScene[$SCENE_VIDEOPROJECTEUR_ON]
    ElseIf $iRoom = 2 Then
        $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2] = Not $g_tScene[$SCENE_VIDEOPROJECTEUR_ON_2]
    Else
        Return False
    EndIf
    ; Clic sur le projecteur : SBANK.click(0.6) (Manager.hx l. 2179 et 2225,
    ; issue #1342).
    Sound_PlaySfxEx("assets/sounds/sfx/54__SFX_click.wav", $LIGHT_SWITCH_SFX_VOLUME)
    Render_RebuildStaticScene()
    Return True
EndFunc

; Ouvre/ferme l'armoire double de la salle donnee (0..2) + SFX + rebuild.
; Volumes du placard de l'original (Manager.hx l. 2237, issue #1342) :
; doorCreek a 0.4 a l'ouverture, doorClose a 0.5 a la fermeture.
Func Scene_ToggleArmoireDoubleByRoom($iRoom)
    Local $iField
    Switch $iRoom
        Case 0
            $iField = $SCENE_ARMOIRE_DOUBLE_OPEN_1
        Case 1
            $iField = $SCENE_ARMOIRE_DOUBLE_OPEN_2
        Case 2
            $iField = $SCENE_ARMOIRE_DOUBLE_OPEN_3
        Case Else
            Return False
    EndSwitch
    $g_tScene[$iField] = Not $g_tScene[$iField]
    If $g_tScene[$iField] Then
        Sound_PlaySfxEx("assets/sounds/sfx/58__SFX_doorCreek.wav", 0.4)
    Else
        Sound_PlaySfxEx("assets/sounds/sfx/39__SFX_doorClose.wav", $SCS_VOL_DOOR_CLOSE)
    EndIf
    Render_RebuildStaticScene()
    Return True
EndFunc

; Dispatch du clic de decor de classe par l'objet du dessus (issue #721) :
; remplace la cascade de handlers du routeur. Seul le type du DESSUS est active,
; l'occlusion vient de la liste ordonnee. Skully/Bonaparte/aquarium/hamster/
; globe/interrupteur reutilisent leur handler ; armoire et videoprojecteur sont
; dispatches par salle (asset ouvert/miroir de dimensions possiblement
; differentes, la boite du handler d'origine ne suffirait pas). Les objets non
; cliquables (coucou, coffre, portraits) renvoient False.
Func Scene_HandleClassDecorClick($iMouseX, $iMouseY)
    Local $iKind = -1, $iRoom = -1
    Scene_ResolveClassHit($iMouseX, $iMouseY, $iKind, $iRoom)
    Switch $iKind
        Case $CLS_HIT_SKULLY
            Return Scene_HandleSkullyClick($iMouseX, $iMouseY)
        Case $CLS_HIT_BONAPARTE
            Return Scene_HandleBonaparteClick($iMouseX, $iMouseY)
        Case $CLS_HIT_AQUARIUM
            Return Scene_HandleAquariumClick($iMouseX, $iMouseY)
        Case $CLS_HIT_HAMSTER
            Return Scene_HandleHamsterClick($iMouseX, $iMouseY)
        Case $CLS_HIT_GLOBE
            Return Scene_HandleGlobeClick($iMouseX, $iMouseY)
        Case $CLS_HIT_LIGHTSWITCH
            Return Scene_HandleInterrupteurClick($iMouseX, $iMouseY)
        Case $CLS_HIT_VIDEOPROJ
            Return Scene_ToggleVideoprojecteurByRoom($iRoom)
        Case $CLS_HIT_ARMOIRE
            Return Scene_ToggleArmoireDoubleByRoom($iRoom)
        Case $CLS_HIT_DRAWINGS
            ; Un dessin d'enfant s'affiche (issue #1177).
            Return KidsDrawing_HandleClick()
        Case $CLS_HIT_XMAS_STAR
            Return XmasHats_HandleStarClick($XMAS_HAT_PLACE_CLASS)
    EndSwitch
    Return False
EndFunc

; Changement de tour differe (issue #810) : tant que l'action de James n'est pas
; entierement resolue (mise en scene encore en cours depuis #920, file d'attaques
; sequencees, icones de perte, notes flottantes, gain d'XP), on ne change pas de
; tour et on ne verifie pas la fin de cours. Le dernier eleve peut tomber plusieurs centaines de ms apres le clic :
; verifier tout de suite le voyait encore debout, le tour avancait, ses effets
; (etats, DoT, eleve en retard) et la riposte des eleves etaient joues, et la
; victoire n'etait detectee qu'au changement de tour suivant.
; Le tour en attente est solde par Scene_UpdatePendingTurnAdvance, appele par
; Game_Update AVANT le dispatch de la riposte des eleves : l'ordre est donc
; « skill resolu -> verification de fin de cours -> riposte -> changement de tour ».
; $bForceNow : le report est saute (fermeture du jeu / sauvegarde, ou tour deja
; en attente qu'on solde), sinon le delta serait re-empile en boucle.
Func Scene_AdjustTurnElapsed($iDelta, $bForceNow = False)
    If Not $bForceNow And $iDelta > 0 And Scene_IsSchool() And Mission_HasActive() And Not MissionEnd_IsActive() _
            And StudentAttacks_HasPendingAnimations() Then
        $g_iScenePendingTurnDelta += $iDelta
        Return
    EndIf

    If $iDelta > 0 And Scene_IsSchool() And Mission_HasActive() And Not MissionEnd_IsActive() Then
        Local $iCause = Mission_ResolveEndOfCourse($iDelta)
        If $iCause <> $MISSION_END_CAUSE_NONE Then
            ; Fin par sablier epuise : le tour qui declenche la sonnerie est bien
            ; consomme (issue #749). Sans ca, le compteur reste un cran en
            ; dessous du maximum et le HUD affiche encore « 1 tour » pendant
            ; toute la cinematique de fin, puis sur le bilan. On ne touche QUE le
            ; compteur : les effets de tour (Scene_ProcessTurnAdvance, skills,
            ; assistants) ne doivent pas jouer une fois le cours fini, et le
            ; marqueur de main suit pour ne pas retirer une main au passage
            ; (Skills_EnsureTurnHand compare marqueur et tour ecoule).
            If $iCause = $MISSION_END_CAUSE_VICTORY_TIMEOUT Then
                $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
                $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
            EndIf
            $g_iMissionPendingEndCause = $iCause
            Return
        EndIf
    EndIf
    Local $iPreviousTurn = $g_tScene[$SCENE_TURN_ELAPSED]
    $g_tScene[$SCENE_TURN_ELAPSED] += $iDelta

    If $g_tScene[$SCENE_TURN_ELAPSED] < 0 Then
        $g_tScene[$SCENE_TURN_ELAPSED] = 0
    ElseIf $g_tScene[$SCENE_TURN_ELAPSED] > $g_tScene[$SCENE_TURN_MAX] Then
        $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
    EndIf

        If $g_tScene[$SCENE_TURN_ELAPSED] <> $iPreviousTurn Then
            Local $iTurnDelta = Abs($g_tScene[$SCENE_TURN_ELAPSED] - $iPreviousTurn)
            If $g_tScene[$SCENE_TURN_ELAPSED] > $iPreviousTurn Then
                ; Lot d'eleves battus de l'action precedente clos avant le tour
                ; des etats, qui ouvre le sien (Peggy / Nuke, issue #1216).
                CourseAssistant_BeforeTurnAdvance()
                Scene_ProcessTurnAdvance($g_tScene[$SCENE_TURN_ELAPSED] - $iPreviousTurn)
                Skills_OnTurnAdvance($iTurnDelta)
                CourseAssistant_OnTurnAdvance($iTurnDelta)
                ; Un effet de fin/debut de tour (bombe, DoT...) applique dans
                ; Scene_ProcessTurnAdvance a pu mettre le dernier eleve a 0 PV :
                ; re-verifier la fin de cours tout de suite pour ne pas la detecter
                ; seulement au tour suivant (issue #630). Le timeout est deja gere
                ; en amont (retour anticipe avant l'increment), d'ou Willadd = 0.
                If Scene_IsSchool() And Mission_HasActive() And Not MissionEnd_IsActive() _
                        And $g_iMissionPendingEndCause = $MISSION_END_CAUSE_NONE Then
                    Local $iPostCause = Mission_ResolveEndOfCourse(0)
                    If $iPostCause <> $MISSION_END_CAUSE_NONE Then $g_iMissionPendingEndCause = $iPostCause
                EndIf
            EndIf
        Hud_ResetTurnItemUsage()
        Hud_ClearSelection()
    EndIf
EndFunc

; Le cours perd $iTurns tours sans qu'aucun ne soit joue (« Morphée », Solver
; 4779 l. 4609 : le temps restant baisse de min(2, temps restant)). Ni effets de
; tour ni tour des eleves : seul le sablier descend. A zero, le cours se termine
; comme a la sonnerie.
Func Scene_LoseCourseTurns($iTurns)
    Local $iLeft = Int($g_tScene[$SCENE_TURN_MAX]) - Int($g_tScene[$SCENE_TURN_ELAPSED])
    If $iTurns > $iLeft Then $iTurns = $iLeft
    If $iTurns <= 0 Then Return

    If Scene_IsSchool() And Mission_HasActive() And Not MissionEnd_IsActive() Then
        Local $iCause = Mission_ResolveEndOfCourse($iTurns)
        If $iCause = $MISSION_END_CAUSE_VICTORY_TIMEOUT Then
            $g_tScene[$SCENE_TURN_ELAPSED] = $g_tScene[$SCENE_TURN_MAX]
            $g_iProfSkillHandTurnMarker = $g_tScene[$SCENE_TURN_ELAPSED]
            $g_iMissionPendingEndCause = $iCause
            Return
        EndIf
    EndIf
    $g_tScene[$SCENE_TURN_ELAPSED] += $iTurns
EndFunc

; Solde le changement de tour mis en attente par Scene_AdjustTurnElapsed (issue
; #810), une fois toutes les animations de degats retombees : la verification de
; fin de cours se fait alors sur l'etat final de la classe.
; $bForce : fermeture du jeu / sauvegarde, le tour en attente est applique tout
; de suite sans attendre les animations (le flush des degats l'a precede).
Func Scene_UpdatePendingTurnAdvance($bForce = False)
    If $g_iScenePendingTurnDelta <= 0 Then
        Return
    EndIf

    ; Cours deja fini (bilan ouvert, cause posee par un autre chemin) ou classe
    ; quittee : le tour en attente n'a plus lieu d'etre.
    If Not Scene_IsSchool() Or MissionEnd_IsActive() Or $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Then
        $g_iScenePendingTurnDelta = 0
        Return
    EndIf

    If Not $bForce And StudentAttacks_HasPendingAnimations() Then
        Return
    EndIf

    Local $iDelta = $g_iScenePendingTurnDelta
    $g_iScenePendingTurnDelta = 0
    Scene_AdjustTurnElapsed($iDelta, True)
EndFunc

; Purge sans appliquer : le tour en attente vise le cours qui vient de s'achever.
Func Scene_ClearPendingTurnAdvance()
    $g_iScenePendingTurnDelta = 0
EndFunc

; Verification de fin de cours declenchee par une defaite (issue #810) et non
; plus par le seul changement de tour : le dernier eleve peut tomber en dehors de
; toute avancee de tour (cible differee d'une attaque sequencee, action gratuite
; du chouchou qui ne consomme pas le tour, DoT d'un etat...). Appelee en fin de
; Student_HandleDefeat, donc APRES l'entree d'un eventuel retardataire ou le
; retour d'un absent aux toilettes, qui empechent justement la victoire.
; Ne fait que poser la cause : le bilan n'est declenche qu'a l'accalmie des
; animations et des cinematiques (Game_Update), et le changement de tour reste en
; attente est annule par Scene_UpdatePendingTurnAdvance.
Func Scene_CheckEndOfCourseAfterDefeat()
    If Not Scene_IsSchool() Or Not Mission_HasActive() Then
        Return
    EndIf
    If MissionEnd_IsActive() Or $g_iMissionPendingEndCause <> $MISSION_END_CAUSE_NONE Then
        Return
    EndIf

    ; Willadd = 0 : aucun tour n'est consomme ici, seul l'etat courant compte.
    Local $iCause = Mission_ResolveEndOfCourse(0)
    If $iCause <> $MISSION_END_CAUSE_NONE Then
        $g_iMissionPendingEndCause = $iCause
    EndIf
EndFunc

; $bSilentHeal : regain sans retour de jeu (l'arret maladie, « Se lever ! », qui a
; sa propre mise en scene : l'original y remplit la jauge sans log de soin).
; $bStudentSource : degats dont un eleve est a l'origine, attaque directe comme
; tick d'un etat negatif porte par James (issue #896). Seul le retour de jeu du
; coup en depend, pas les regles de degats : la resistance de James (Eddy
; compris) et le critique de l'eleve sont tires en amont, par l'attaque
; (StudentAttacks_DealTeacherDamage, issue #1197).
; $iHitType : nature du coup deja tiree ($GFB_HIT_*), pour son retour de jeu
; (« -n!! » d'un critique).
Func Scene_AdjustProfHp($iDelta, $bSilentHeal = False, $bStudentSource = False, $iHitType = $GFB_HIT_NORMAL)
    $iDelta = Int($iDelta)
    If $iDelta < 0 And Scene_IsSchool() And Scene_HasForeignAssistant() Then
        Scene_AbsorbDamageWithForeignAssistant(-$iDelta)
        Return
    EndIf

    Local $iOldHp = $g_tScene[$SCENE_PROF_HP]
    $g_tScene[$SCENE_PROF_HP] += $iDelta

    If $g_tScene[$SCENE_PROF_HP] < 0 Then
        $g_tScene[$SCENE_PROF_HP] = 0
    ElseIf $g_tScene[$SCENE_PROF_HP] > $g_tScene[$SCENE_PROF_HP_MAX] Then
        $g_tScene[$SCENE_PROF_HP] = $g_tScene[$SCENE_PROF_HP_MAX]
    EndIf

    Local $bTizocSaved = False
    If Scene_IsSchool() And CourseAssistant_IsActive($COURSE_ASSISTANT_TIZOC) And Not $g_bCourseAssistantTizocUsed And $g_tScene[$SCENE_PROF_HP] <= 0 Then
        $g_bCourseAssistantTizocUsed = True
        $g_tScene[$SCENE_PROF_HP] = $COURSE_ASSISTANT_TIZOC_SAVE_HP
        If $g_tScene[$SCENE_PROF_HP] > $g_tScene[$SCENE_PROF_HP_MAX] Then
            $g_tScene[$SCENE_PROF_HP] = $g_tScene[$SCENE_PROF_HP_MAX]
        EndIf
        $g_iCourseAssistantActive = -1
        ; Presence visuelle (issue #615) : le pigeon reste en classe le temps de
        ; sa mise en scene (L_TriggerHelper(Einstein) de l'original, issue
        ; #1138), qui le fait ensuite repartir par la porte.
        AssistVisual_HoldForScene()
        $bTizocSaved = True
    EndIf

    Local $iAppliedDelta = $g_tScene[$SCENE_PROF_HP] - $iOldHp
    ; Statistiques de carriere (issue #1317) : self-control reellement perdu,
    ; toutes sources confondues (coups d'eleves, couts, renvois).
    If $iAppliedDelta < 0 Then CareerStats_Add($CAREER_STAT_SELF_CONTROL_LOST, -$iAppliedDelta)
    ; Etat fatigue (issue #1153) : L_SelfControl de l'original, qui accompagne
    ; tout changement de self-control (coup, soin, cout) et recalcule la fatigue.
    If $iAppliedDelta <> 0 Then TeacherTired_OnSelfControlChanged()
    ; La jauge (setLife de l'original, issue #948 puis #1137) : trainee de perte et
    ; etincelles jaunes a la perte, etincelles blanches au gain. Basee sur le delta
    ; REELLEMENT applique : rien quand les degats sont annules en amont ou que le
    ; self-control est deja a zero.
    If $iAppliedDelta < 0 Then
        HudLifeLossFx_TriggerLoss()
    ElseIf $iAppliedDelta > 0 Then
        HudLifeLossFx_TriggerGain()
    EndIf
    ; Retours de jeu (issue #1137), sur le meme delta reellement applique :
    ;   - un regain est un L_TeacherHeal (eclat, heal01 puis heal02, « +n ») ;
    ;   - une perte venue d'un eleve est un L_TeacherHit (« -n », et James
    ;     encaisse, sauf si l'attaque a deja mis le coup en scene) ;
    ;   - toute autre perte est un L_SelfControl : la seule jauge en classe, un
    ;     « -n » au-dessus de James hors de la classe.
    ; Sauvetage de Tizoc : le coup qui a vide la jauge, puis sa mise en scene
    ; (qui porte le « +3 » vert de l'original).
    If $bTizocSaved Then
        If $iOldHp > 0 And $bStudentSource Then GameFeedback_PlayTeacherHit($iOldHp, $iHitType)
        GameFeedback_Enqueue(SceneScoreBook_TizocTriggered(Int($g_tScene[$SCENE_PROF_HP])))
    ElseIf $iAppliedDelta > 0 And Not $bSilentHeal Then
        GameFeedback_PlayTeacherHeal($iAppliedDelta)
    ElseIf $iAppliedDelta < 0 And $bStudentSource Then
        GameFeedback_PlayTeacherHit(-$iAppliedDelta, $iHitType)
    ElseIf $iAppliedDelta < 0 Then
        GameFeedback_PlaySelfControlChange($iAppliedDelta)
    EndIf

    ; Self-control bas (issue #820) : on invite le joueur a boire une Batoit,
    ; une fois par cours (gameTip("theal") de L_SelfControl, issue #1291). Place
    ; ici pour la meme raison que le check de crise : toutes les sources de
    ; degats passent par cette fonction. PV a zero exclu, la crise de nerfs prend
    ; alors le relais.
    If $iAppliedDelta <> 0 And GameTipRules_IsHealDue($g_tScene[$SCENE_PROF_HP]) And Scene_IsSchool() And Mission_HasActive() Then
        GameTip_Request($GAME_TIP_HEAL)
    EndIf

    ; Crise de nerfs : le self-control vient de tomber a zero en classe. Check
    ; centralise ici (apres la sauvegarde Tizoc) pour couvrir toutes les sources
    ; de degats : attaques directes des eleves, mais aussi degats indirects qui
    ; ne passaient par aucun declencheur (etats par tour type Supplice vaudou,
    ; couts de skills en self-control).
    If $iOldHp > 0 And Int($g_tScene[$SCENE_PROF_HP]) <= 0 And Scene_IsSchool() And Mission_HasActive() Then
        CrisisCutscene_Trigger()
    EndIf
EndFunc

Func Scene_GetProfItemCount($iIndex)
    Switch $iIndex
        Case 0
            Return $g_tScene[$SCENE_PROF_DRINK_COUNT]
        Case 1
            Return $g_tScene[$SCENE_PROF_SPONGE_COUNT]
        Case 2
            Return $g_tScene[$SCENE_PROF_PILL_COUNT]
    EndSwitch

    Return 0
EndFunc

Func Scene_SetProfItemCount($iIndex, $iValue)
    If $iValue < 0 Then
        $iValue = 0
    EndIf

    Switch $iIndex
        Case 0
            $g_tScene[$SCENE_PROF_DRINK_COUNT] = $iValue
        Case 1
            $g_tScene[$SCENE_PROF_SPONGE_COUNT] = $iValue
        Case 2
            $g_tScene[$SCENE_PROF_PILL_COUNT] = $iValue
    EndSwitch
EndFunc

Func Scene_HandleStudentItemClick($iStudent)
    If $iStudent < 0 Then
        Return False
    EndIf

    ; Skill a cible colonne (US #750) ou rangee (US #844) : la cible est la BANDE
    ; entiere, jamais un eleve. Le clic est traite en amont par
    ; Scene_HandleColumnSelectionClick / Scene_HandleRowSelectionClick ; on coupe
    ; ici pour qu'aucun chemin ne puisse selectionner un eleve dans ce mode.
    If Hud_IsColumnActionSelected() Or Hud_IsRowActionSelected() Then
        Return False
    EndIf

    ; Slot debug (US #1016) : l'eleve clique LANCE l'attaque choisie dans le
    ; selecteur. A tester avant le ciblage de skill, dont le slot debug emprunte
    ; le mode selection sans porter de skill.
    If DebugAttackPicker_IsAwaitingStudent() Then
        Return DebugAttackPicker_LaunchOnStudent($iStudent)
    EndIf

    If Skills_IsSelectedHudSkillAwaitingStudentTarget() Then
        Return Skills_UseSelectedHudSkillOnStudent($iStudent)
    EndIf

    If Skills_IsSelectedHudActionSkillAwaitingStudentTarget() Or Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
        Return Skills_UseSelectedHudActionSkillOnStudent($iStudent)
    EndIf

    If Hud_IsSwapActionSelected() Then
        Return Skills_UseSelectedHudActionSkillOnStudent($iStudent)
    EndIf

    If $g_iHudSelectedType <> $HUD_SLOT_ITEM Then
        Return False
    EndIf

    Switch $g_iHudSelectedIndex
        Case 1
            Return Teacher_StartSpongeAnimation($iStudent)
    EndSwitch

    Return False
EndFunc

Func Scene_IsStudentSelectionMode()
    ; Cible colonne (US #750) ou rangee (US #844) : seule la grille de la bande est
    ; affichee, l'eleve n'est plus une cible cliquable -> ni glow "selectionnable"
    ; ni glow de survol.
    If Hud_IsColumnActionSelected() Or Hud_IsRowActionSelected() Then
        Return False
    EndIf

    If Skills_IsSelectedHudSkillAwaitingStudentTarget() Then
        Return True
    EndIf

    If Skills_IsSelectedHudActionSkillAwaitingStudentTarget() Or Skills_IsSelectedHudActionSkillAwaitingStudentPairTarget() Then
        Return True
    EndIf

    If $g_iHudSelectedType = $HUD_SLOT_ITEM Then
        Switch $g_iHudSelectedIndex
            Case 1
                Return True
        EndSwitch
    EndIf

    If Hud_IsSwapActionSelected() Then
        Return True
    EndIf

    Return False
EndFunc

Func Scene_IsEmptySeatHovered($iTableIndex)
    ; Souris dans le repere de la zone de jeu (issue #1127).
    Local $iMouseX = 0, $iMouseY = 0
    If Not Input_GetGameMousePoint($iMouseX, $iMouseY) Then
        Return False
    EndIf
    Return Scene_IsPointInsideEmptySeatGhost($iTableIndex, $iMouseX, $iMouseY)
EndFunc

Func Scene_IsPointInsideEmptySeatGhost($iTableIndex, $iMouseX, $iMouseY)
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aTables) Then
        Return False
    EndIf

    If $g_aAssets[$ASSET_STUDENT_GHOST] = 0 Then
        Return False
    EndIf

    Local $iX = Scene_GetTableWorldX($iTableIndex) + 11
    Local $iY = Scene_GetTableWorldY($iTableIndex) - 12
    Local $iScreenX = Render_WorldToScreenX($iX)
    Local $iScreenY = Render_WorldToScreenY($iY)
    Local $iFrameWidth = Int(Render_GetAssetWidth($ASSET_STUDENT_GHOST) / 2)
    Local $iWidth = Render_ScaledSize($iFrameWidth)
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_STUDENT_GHOST))
    If $iWidth < 1 Or $iHeight < 1 Then
        Return False
    EndIf

    Local $iDrawX = $iScreenX + Int((Render_ScaledOffset(12) - $iWidth) / 2)
    Local $iDrawY = $iScreenY + Render_ScaledOffset(-2)

    Return HitTest_PointInRectWH($iMouseX, $iMouseY, $iDrawX, $iDrawY, $iWidth, $iHeight)
EndFunc

Func Scene_GetHoveredEmptySeatTableIndex($iMouseX, $iMouseY)
    For $i = 0 To UBound($g_aTables) - 1
        If Scene_IsTableOccupiedForMovement($i) Then
            ContinueLoop
        EndIf
        If Scene_IsPointInsideEmptySeatGhost($i, $iMouseX, $iMouseY) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Vrai si la colonne contient au moins un eleve CIBLABLE (US #750). Meme predicat
; que la colonne des skills (Skills_GetLineStudentsByRule) : un eleve battu, exclu, en retard ou aux toilettes
; garde sa colonne mais ne peut plus etre touche -> la colonne n'est ni affichee
; ni survolable. Rendu (Render_DrawGridSelection) et hit-test
; (Scene_GetHoveredSelectionColumn) partagent cette fonction, donc restent alignes.
Func Scene_ColumnHasStudent($iCol)
    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_COL]) <> Int($iCol) Then
            ContinueLoop
        EndIf
        If State_IsStudentActive($i) Then
            Return True
        EndIf
    Next

    Return False
EndFunc

; Ancre d'un skill colonne (US #750) : premier eleve ciblable de la colonne, du
; 1er rang vers le dernier. La colonne est resolue geometriquement, jamais depuis
; l'eleve clique -> l'attaque part toujours du 1er rang.
Func Scene_GetColumnAnchorStudent($iCol)
    Local $iBestStudent = -1
    Local $iBestRow = 0

    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_COL]) <> Int($iCol) Then
            ContinueLoop
        EndIf
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf

        Local $iRow = Int($g_aStudents[$i][$STUDENT_ROW])
        If $iBestStudent < 0 Or $iRow < $iBestRow Then
            $iBestStudent = $i
            $iBestRow = $iRow
            ; Premier rang atteint : aucun eleve ne peut etre plus en avant.
            If $iBestRow <= 0 Then
                ExitLoop
            EndIf
        EndIf
    Next

    Return $iBestStudent
EndFunc

; Vrai si la rangee contient au moins un eleve CIBLABLE (US #844). Meme predicat
; que Skills_GetLineStudentsByRule, meme role que Scene_ColumnHasStudent pour la colonne :
; rendu et hit-test le partagent, donc restent alignes.
Func Scene_RowHasStudent($iRow)
    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_ROW]) <> Int($iRow) Then
            ContinueLoop
        EndIf
        If State_IsStudentActive($i) Then
            Return True
        EndIf
    Next

    Return False
EndFunc

; Ancre d'un skill rangee (US #844) : eleve ciblable le plus a gauche de la
; rangee. La rangee est resolue geometriquement, jamais depuis un eleve clique --
; l'ancre ne sert plus qu'a resoudre la rangee (Skills_GetLineStudentsByRule) et a
; orienter James pendant sa mise en scene.
Func Scene_GetRowAnchorStudent($iRow)
    Local $iBestStudent = -1
    Local $iBestCol = 0

    For $i = 0 To UBound($g_aStudents) - 1
        If Int($g_aStudents[$i][$STUDENT_ROW]) <> Int($iRow) Then
            ContinueLoop
        EndIf
        If Not State_IsStudentActive($i) Then
            ContinueLoop
        EndIf

        Local $iCol = Int($g_aStudents[$i][$STUDENT_COL])
        If $iBestStudent < 0 Or $iCol < $iBestCol Then
            $iBestStudent = $i
            $iBestCol = $iCol
            ; Colonne 0 atteinte : aucun eleve ne peut etre plus a gauche.
            If $iBestCol <= 0 Then
                ExitLoop
            EndIf
        EndIf
    Next

    Return $iBestStudent
EndFunc

; Clic en mode "cible rangee" (US #844) : jumeau du clic colonne ci-dessous. La
; rangee survolee est resolue depuis la grille (case vide comprise), puis le skill
; part sur l'ancre = eleve le plus a gauche.
Func Scene_HandleRowSelectionClick()
    If Not Hud_IsRowActionSelected() Then
        Return False
    EndIf

    Local $iRow = Scene_GetHoveredSelectionRow(True)
    If $iRow < 0 Then
        Return False
    EndIf

    Local $iAnchorStudent = Scene_GetRowAnchorStudent($iRow)
    If $iAnchorStudent < 0 Then
        Return False
    EndIf

    If $g_iHudSelectedType = $HUD_SLOT_ACTION Then
        Return Skills_UseSelectedHudActionSkillOnStudent($iAnchorStudent)
    EndIf

    Return Skills_UseSelectedHudSkillOnStudent($iAnchorStudent)
EndFunc

; Clic en mode "cible colonne" (US #750) : la colonne survolee est resolue depuis
; la grille (case vide comprise), puis le skill part sur l'ancre = 1er rang.
Func Scene_HandleColumnSelectionClick()
    If Not Hud_IsColumnActionSelected() Then
        Return False
    EndIf

    Local $iCol = Scene_GetHoveredSelectionColumn(True)
    If $iCol < 0 Then
        Return False
    EndIf

    Local $iAnchorStudent = Scene_GetColumnAnchorStudent($iCol)
    If $iAnchorStudent < 0 Then
        Return False
    EndIf

    If $g_iHudSelectedType = $HUD_SLOT_ACTION Then
        Return Skills_UseSelectedHudActionSkillOnStudent($iAnchorStudent)
    EndIf

    Return Skills_UseSelectedHudSkillOnStudent($iAnchorStudent)
EndFunc

Func Scene_GetHoveredSelectionColumn($bAllowEmptyGridCell)
    Local $iHitRow = -1
    Local $iHitCol = -1
    If Not Scene_GetHoveredSelectionCell($bAllowEmptyGridCell, False, $iHitRow, $iHitCol) Then
        Return -1
    EndIf
    Return $iHitCol
EndFunc

Func Scene_GetHoveredSelectionRow($bAllowEmptyGridCell)
    Local $iHitRow = -1
    Local $iHitCol = -1
    If Not Scene_GetHoveredSelectionCell($bAllowEmptyGridCell, True, $iHitRow, $iHitCol) Then
        Return -1
    EndIf
    Return $iHitRow
EndFunc

; Case de grille survolee : la geometrie du losange est la meme pour le mode
; colonne (US #750) et le mode rangee (US #844), seul le predicat "cette bande
; porte un eleve ciblable" change. Les deux modes partagent donc ce hit-test, et
; restent alignes sur ce que Render_DrawGridSelection dessine.
Func Scene_GetHoveredSelectionCell($bAllowEmptyGridCell, $bByRow, ByRef $iHitRow, ByRef $iHitCol)
    $iHitRow = -1
    $iHitCol = -1

    ; Souris dans le repere de la zone de jeu (issue #1127).
    Local $iMouseX = 0, $iMouseY = 0
    If Not Input_GetGameMousePoint($iMouseX, $iMouseY) Then
        Return False
    EndIf

    Local $iWidth = Render_ScaledSize(Render_GetAssetWidth($ASSET_SELECTION))
    Local $iHeight = Render_ScaledSize(Render_GetAssetHeight($ASSET_SELECTION))

    For $iRow = 0 To $CLASSROOM_LAYOUT_ROWS - 1
        If $bByRow And Not Scene_RowHasStudent($iRow) Then
            ContinueLoop
        EndIf

        For $iCol = 0 To $CLASSROOM_LAYOUT_COLS - 1
            If (Not $bByRow) And Not Scene_ColumnHasStudent($iCol) Then
                ContinueLoop
            EndIf

            Local $iWorldX = 0
            Local $iWorldY = 0
            If $bAllowEmptyGridCell Then
                Scene_GetGridCellWorldPosition($iRow, $iCol, $iWorldX, $iWorldY)
            ElseIf Not Scene_GetTableWorldPosition($iRow, $iCol, $iWorldX, $iWorldY) Then
                ContinueLoop
            EndIf

            Local $iScreenX = Render_WorldToScreenX($iWorldX) + Render_ScaledSize(2)
            Local $iScreenY = Render_WorldToScreenY($iWorldY) + Render_ScaledSize(6)
            If Scene_IsPointInIsoDiamond($iMouseX, $iMouseY, $iScreenX, $iScreenY, $iWidth, $iHeight) Then
                $iHitRow = $iRow
                $iHitCol = $iCol
                Return True
            EndIf
        Next
    Next

    Return False
EndFunc

Func Scene_IsPointInIsoDiamond($iPointX, $iPointY, $iDiamondX, $iDiamondY, $iDiamondWidth, $iDiamondHeight)
    Local $fHalfWidth = $iDiamondWidth / 2
    Local $fHalfHeight = $iDiamondHeight / 2
    If $fHalfWidth <= 0 Or $fHalfHeight <= 0 Then
        Return False
    EndIf

    Local $fCenterX = $iDiamondX + $fHalfWidth
    Local $fCenterY = $iDiamondY + $fHalfHeight
    Local $fNormX = Abs($iPointX - $fCenterX) / $fHalfWidth
    Local $fNormY = Abs($iPointY - $fCenterY) / $fHalfHeight

    Return ($fNormX + $fNormY) <= 1
EndFunc

Func Scene_GetGridCellWorldPosition($iRow, $iCol, ByRef $iWorldX, ByRef $iWorldY)
    Local $iGridOriginX = 0
    Local $iGridOriginY = 0
    Scene_GetActiveClassroomGridOrigin($iGridOriginX, $iGridOriginY)
    $iWorldX = $iGridOriginX + ($iRow * $g_tScene[$SCENE_GRID_STEP_X]) + ($iCol * $g_tScene[$SCENE_COLUMN_STEP_X]) - 17
    $iWorldY = $iGridOriginY + ($iRow * $g_tScene[$SCENE_GRID_STEP_Y]) + ($iCol * $g_tScene[$SCENE_COLUMN_STEP_Y]) - 43
EndFunc

Func Scene_GetTableWorldPosition($iRow, $iCol, ByRef $iWorldX, ByRef $iWorldY)
    Local $iTableIndex = Scene_FindTableIndex($iRow, $iCol)
    If $iTableIndex >= 0 Then
        $iWorldX = Scene_GetTableWorldX($iTableIndex)
        $iWorldY = Scene_GetTableWorldY($iTableIndex)
        Return True
    EndIf
    Return False
EndFunc
