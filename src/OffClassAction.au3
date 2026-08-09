;===============================================================================
; OffClassAction.au3 -- Chemin commun des actions d'intercours (issue #812)
;
;  Les trois actions d'intercours -- REPOS (canape), CORRECTION DES COPIES et
;  PARTAGE D'EXPERIENCE (ordinateur) -- ont deux points de declenchement : le
;  slot du HUD (skills scripted offclass_*) et le clic direct sur l'asset de la
;  piece (Scene_HandleStaffRoomClick / Scene_HandleHomeClick). Les deux passent
;  par ce module : memes gardes, meme mise en scene, meme SFX de validation au
;  clic et surtout MEME consommation de tour. Avant, chaque entree comptait le
;  tour de son cote : le clic sur le canape ne le consommait pas du tout, et le
;  HUD le consommait deux fois pour les copies et l'ordinateur.
;
;  Cycle de vie d'une action :
;    OffClass_TryStartAction($iKind)
;        gardes -> etat special anim -> cinematique -> SFX de validation
;    OffClass_FinishAction()
;        appele par le callback de fin de cinematique (Room_On*End) :
;        libere l'etat d'action et consomme LE tour, une seule fois.
;
;  Le tour est consomme a la FIN de l'animation et non au clic : le decompte et
;  le drain du sablier tombent alors au meme instant (cf. la derogation
;  intercours dans Hud_UpdateDisplayedResources). Fermer le jeu pendant la
;  cinematique ne fait pas perdre le tour : Game_Shutdown fast-forward la
;  cinematique en cours (TeacherCutscene_SkipToEnd), ce qui execute son callback
;  de fin -- donc OffClass_FinishAction -- avant la sauvegarde. A la
;  reouverture, le tour est bien ecoule.
;===============================================================================

Global Enum $OFFCLASS_ACTION_REST, $OFFCLASS_ACTION_CORRECT, $OFFCLASS_ACTION_SHARE

; Cout en tours d'une action d'intercours. Aligne sur la colonne "cost" des
; skills offclass_* (table skills), qui vaut 1 pour les trois.
Global Const $OFFCLASS_ACTION_TURN_COST = 1

; SFX de validation d'une action d'intercours (issue #603), joue au clic, que
; l'action vienne du HUD ou de l'asset de la piece.
Global Const $OFFCLASS_ACTION_SFX = "assets/sounds/sfx/21__SFX_actionSend.wav"

; Arme par OffClass_TryStartAction : signale que le tour de l'action est deja
; pris en charge ici (a la fin de la cinematique) et que le cout du skill ne
; doit donc pas etre consomme une seconde fois par
; Skills_FinalizeAppliedSkillByIndex. Sa portee est une utilisation de skill :
; Skills_ApplySkillByIndex le desarme avant d'appliquer la logique, Finalize le
; lit puis le desarme. Un clic sur l'asset l'arme aussi, sans consequence : le
; drapeau est remis a zero avant le prochain skill joue.
Global $g_bOffClassTurnHandled = False

; Resout le contexte de scene (staff_room ou home) de l'action : type de scene
; et les deux nodes de chemin utilises par sa cinematique. False si la scene
; courante ne supporte pas les actions d'intercours.
Func OffClass_ResolveActionContext($iKind, ByRef $iSceneType, ByRef $iNodeA, ByRef $iNodeB)
    Switch $iKind
        Case $OFFCLASS_ACTION_REST
            Return Teacher_ResolveCurrentRestContext($iSceneType, $iNodeA, $iNodeB)
        Case $OFFCLASS_ACTION_CORRECT
            Return Teacher_ResolveCurrentCorrectContext($iSceneType, $iNodeA, $iNodeB)
        Case $OFFCLASS_ACTION_SHARE
            Return Teacher_ResolveCurrentShareContext($iSceneType, $iNodeA, $iNodeB)
    EndSwitch
    Return False
EndFunc

; Il reste au moins un tour a depenser dans l'intercours.
Func OffClass_HasTurnLeft()
    Return (($g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED]) >= $OFFCLASS_ACTION_TURN_COST)
EndFunc

; Etat "special anim" commun aux trois actions. Le REPOS ne passe pas par une
; phase d'action (James s'installe sur le canape via la cinematique et rien
; d'autre ne le suit), les deux autres demarrent en MOVE_TO_TARGET.
Func OffClass_BeginSpecialAnim($iKind)
    Hud_ClearSelection()
    $g_bTeacherSpecialImpactTriggered = False
    $g_bTeacherSpecialThrowSoundTriggered = False
    $g_hTeacherSpecialAnimTimer = TimerInit()

    Switch $iKind
        Case $OFFCLASS_ACTION_REST
            ; Repos hors cinematique (ancien timer de repos) : on repart d'un
            ; etat propre pour que Teacher_Update ne croie pas a un repos deja
            ; en cours.
            $g_tScene[$SCENE_PROF_RESTING] = False
            $g_tScene[$SCENE_PROF_REST_TIMER] = 0
            $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_REST
        Case $OFFCLASS_ACTION_CORRECT
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
            $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
            $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_CORRECT
        Case $OFFCLASS_ACTION_SHARE
            $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_MOVE_TO_TARGET
            $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
            $g_iTeacherSpecialAnim = $TEACHER_SPECIAL_ANIM_SHARE_EXPERIENCE
    EndSwitch
EndFunc

Func OffClass_StartCutscene($iKind, $iSceneType, $iNodeA, $iNodeB)
    Switch $iKind
        Case $OFFCLASS_ACTION_REST
            Room_StartRestCutscene($iSceneType, $iNodeA, $iNodeB)
        Case $OFFCLASS_ACTION_CORRECT
            Room_StartCorrectCutscene($iSceneType, $iNodeA, $iNodeB)
        Case $OFFCLASS_ACTION_SHARE
            Room_StartShareExperienceCutscene($iSceneType, $iNodeA, $iNodeB)
    EndSwitch
EndFunc

; Point d'entree unique des actions d'intercours (HUD et clic sur l'asset).
Func OffClass_TryStartAction($iKind)
    If Teacher_HasSpecialAnimation() Then
        Return False
    EndIf
    Local $iSceneType, $iNodeA, $iNodeB
    If Not OffClass_ResolveActionContext($iKind, $iSceneType, $iNodeA, $iNodeB) Then
        Return False
    EndIf
    If Not OffClass_HasTurnLeft() Then
        Return False
    EndIf

    OffClass_BeginSpecialAnim($iKind)
    OffClass_StartCutscene($iKind, $iSceneType, $iNodeA, $iNodeB)
    ; Le tour, lui, n'est consomme qu'a la fin de la cinematique
    ; (OffClass_FinishAction) : ici on ne fait que confirmer le clic.
    Sound_PlaySfx($OFFCLASS_ACTION_SFX)
    $g_bOffClassTurnHandled = True
    Return True
EndFunc

; Fin d'une action d'intercours, appelee par le callback de fin de cinematique.
; Consomme le tour et libere l'etat d'action. L'ordre compte : on relache
; d'abord la special anim, puis on consomme -- le sablier n'est alors plus fige
; et son drain accompagne le decompte.
;
; On libere aussi la phase d'action, laissee a MOVE_TO_EXIT par les
; cinematiques CORRECT et SHARE : sans ca, Hud_AreInteractionsLocked garde tout
; le HUD verrouille alors qu'on reste dans la piece, et le choix d'assistant
; devient impossible jusqu'au depart en cours (issue #373).
Func OffClass_FinishAction()
    Teacher_StopSpecialAnimation()
    $g_tScene[$SCENE_PROF_ACTION_PHASE] = $TEACHER_ACTION_PHASE_NONE
    $g_tScene[$SCENE_PROF_ACTION_TIMER] = 0
    Scene_AdjustTurnElapsed($OFFCLASS_ACTION_TURN_COST)
EndFunc
