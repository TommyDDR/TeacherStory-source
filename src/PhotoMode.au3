#include-once
#include <GDIPlus.au3>
#include "PhotoModeRules.au3"

; ============================================================================
; Mode photo de developpement (issue #1413)
; ----------------------------------------------------------------------------
; Refait les quatre photos polaroid des images de fond du site (bg_top_left /
; bg_top_right), dont le contenu d'origine est compresse. Jamais en release :
; les touches passent par Input_HandleDevKeyboard.
;
;   F7         scene suivante (canape, tableau, salle des profs, scooter, puis
;              retour au jeu) ; Maj+F7 : retour au jeu.
;   F11        nouvelle rafale de la scene en cours (le scooter repasse).
;
; Chaque scene est mise en place (piece, salle, pose de James, camera), puis
; une rafale de $PHOTO_BURST_FRAMES images part d'elle-meme apres
; $PHOTO_SETTLE_MS ; le scooter, lui, est photographie pendant tout son
; passage. Les images sont la vue de jeu juste apres le dessin de la scene
; (PhotoMode_OnSceneDrawn) : sans HUD, bulles, voiles, particules ni fenetre
; agrandie. tools/build_border_photos.py en tire les nouvelles photos.
;
; Les changements de piece passent par Scene_SetActiveScene, comme les touches
; F5 / F6 : sauvegarder savegame.db avant une seance. Les cinematiques d'entree
; sont avancees a leur fin. Le canape et la table basse de la maison sont
; remplaces le temps de la photo sans toucher a la sauvegarde
; (PhotoMode_GetHomeDecoFrame) ; le trophee est masque.
; ============================================================================

; Maison de la photo : canape rouge (frame 3) et table basse en verre sans lampe
; (frame 3).
Global Const $PHOTO_HOME_CANAPE_FRAME = 3
Global Const $PHOTO_HOME_TABLE_BASSE_FRAME = 3
; Salles des photos (Mission_GetCourseClassroomIndex) : histoire-geo (salle 1)
; pour le tableau, sciences (salle 3) pour le scooter. Le trajet du scooter part
; de la salle active (StreetActor_GetLineOrigin) : depuis la salle 3, il passe
; devant l'abri de bus.
Global Const $PHOTO_CLASSROOM_BOARD = 0
Global Const $PHOTO_CLASSROOM_SCOOTER = 2
; Salle des profs de la photo : canape decale le long du mur jusqu'au tableau
; de liege, a la place de la pile de dossiers (cale sur l'ancienne photo) ;
; chaise de correction et James decales (unites monde).
Global Const $PHOTO_STAFF_COUCH_X = 53
Global Const $PHOTO_STAFF_COUCH_Y = 47
Global Const $PHOTO_STAFF_CHAIR_DX = -14
Global Const $PHOTO_STAFF_CHAIR_DY = 7
Global Const $PHOTO_STAFF_TEACHER_DX = -12
Global Const $PHOTO_STAFF_TEACHER_DY = 6
; Cinematiques du mode photo, reconnues a leur callback.
Global Const $PHOTO_CUTSCENE_CALLBACK = "PhotoMode_OnCutsceneEnd"

Global $g_iPhotoModeScene = $PHOTO_SCENE_NONE
; Rafale automatique apres la mise en place (0 = aucune en attente).
Global $g_hPhotoModeSettleTimer = 0
; Images de la rafale encore a prendre ; -1 = jusqu'a PhotoMode_CbEndBurst.
Global $g_iPhotoModeBurstLeft = 0
Global $g_iPhotoModeBurstIndex = 0
Global $g_sPhotoModeBurstDir = ""

Func PhotoMode_IsActive()
    Return $g_iPhotoModeScene <> $PHOTO_SCENE_NONE
EndFunc

; ============================================================================
; Clavier (dev)
; ============================================================================

Func PhotoMode_HandleKeyboard()
    Static $bF7Down = False
    Static $bF11Down = False
    Local $bF7Now = Input_IsKeyDown(0x76)
    Local $bF11Now = Input_IsKeyDown(0x7A)
    If $bF7Now And Not $bF7Down Then
        If Input_IsKeyDown(0x10) Then
            PhotoMode_Exit()
        Else
            Local $iNext = PhotoModeRules_NextScene($g_iPhotoModeScene)
            If $iNext = $PHOTO_SCENE_NONE Then
                PhotoMode_Exit()
            Else
                PhotoMode_Stage($iNext)
            EndIf
        EndIf
    EndIf
    If $bF11Now And Not $bF11Down And PhotoMode_IsActive() Then
        If $g_iPhotoModeScene = $PHOTO_SCENE_SCOOTER Then
            PhotoMode_StartScooterCutscene()
        Else
            PhotoMode_StartBurst($PHOTO_BURST_FRAMES)
        EndIf
    EndIf
    $bF7Down = $bF7Now
    $bF11Down = $bF11Now
EndFunc

; ============================================================================
; Mise en place des scenes
; ============================================================================

Func PhotoMode_Stage($iScene)
    PhotoMode_ClearStage()
    $g_iPhotoModeScene = $iScene
    Log_Info("Mode photo : " & PhotoModeRules_SceneFolder($iScene))
    Switch $iScene
        Case $PHOTO_SCENE_HOME_SOFA
            PhotoMode_EnterScene($SCENE_TYPE_HOME)
            PhotoMode_StartSofaCutscene()
            $g_hPhotoModeSettleTimer = TimerInit()
        Case $PHOTO_SCENE_CLASS_BOARD
            PhotoMode_EnterScene($SCENE_TYPE_SCHOOL)
            PhotoMode_EnterClassroom($PHOTO_CLASSROOM_BOARD)
            ; Au tableau, James ecrit (Teacher_StopSpecialAnimation), tourne a
            ; gauche : la feuille le montre tourne a droite, on la retourne.
            PhotoMode_PlaceTeacher(NavClass_SpotFeetX($NAV_SPOT_BOARD), NavClass_SpotFeetY($NAV_SPOT_BOARD), True)
            $g_hPhotoModeSettleTimer = TimerInit()
        Case $PHOTO_SCENE_STAFF_CHAIR
            PhotoMode_EnterScene($SCENE_TYPE_STAFF_ROOM)
            ; Debout pres de la chaise de correction, de face.
            Local $fX = 0, $fY = 0
            NavRoom_SpotWorld($SCENE_TYPE_STAFF_ROOM, $NAV_STAFF_SPOT_CORRECT_CHAIR, $fX, $fY)
            PhotoMode_PlaceTeacher(Round($fX) + $PHOTO_STAFF_TEACHER_DX, Round($fY) + $PHOTO_STAFF_TEACHER_DY)
            $g_hPhotoModeSettleTimer = TimerInit()
        Case $PHOTO_SCENE_SCOOTER
            PhotoMode_EnterScene($SCENE_TYPE_SCHOOL)
            PhotoMode_EnterClassroom($PHOTO_CLASSROOM_SCOOTER)
            PhotoMode_StartScooterCutscene()
    EndSwitch
    ; Canape, table basse et trophee : lus au dessin du decor.
    HomeDeco_MarkStaticDirty()
    Render_InvalidateAllCaches()
EndFunc

; Retour au jeu : James reprend la main la ou il est.
Func PhotoMode_Exit()
    If Not PhotoMode_IsActive() Then Return
    PhotoMode_ClearStage()
    $g_iPhotoModeScene = $PHOTO_SCENE_NONE
    Teacher_StopSpecialAnimation()
    HomeDeco_MarkStaticDirty()
    Render_InvalidateAllCaches()
    Log_Info("Mode photo : fin")
EndFunc

; Defait ce que la scene precedente a pose.
Func PhotoMode_ClearStage()
    $g_hPhotoModeSettleTimer = 0
    $g_iPhotoModeBurstLeft = 0
    If TeacherCutscene_IsRunningWithCallback($PHOTO_CUTSCENE_CALLBACK) Then TeacherCutscene_Stop()
    Room_ResetCutsceneCamera()
    JamesScooter_Reset()
    Teacher_SetShadowHidden(False)
EndFunc

; Entre dans la piece si besoin. Sa cinematique d'entree (arrivee en classe...)
; est avancee a sa fin, et son voile retire tout de suite.
Func PhotoMode_EnterScene($iSceneType)
    If Int($g_tScene[$SCENE_ACTIVE_TYPE]) <> $iSceneType Then Scene_SetActiveScene($iSceneType)
    If TeacherCutscene_IsActive() Then TeacherCutscene_SkipToEnd()
    TeacherCutscene_ForceSceneFadeOverlay(0, $SCS_SHADOW_RGB)
    SceneArrivalFade_Stop()
    Room_ResetCutsceneCamera()
EndFunc

; Salle de cours de la photo.
Func PhotoMode_EnterClassroom($iClassroom)
    If Int($g_tScene[$SCENE_ACTIVE_CLASSROOM]) = $iClassroom Then Return
    Scene_SetActiveClassroom($iClassroom)
    NavClass_Invalidate()
EndFunc

; Pose James debout, de face, sur un point du sol ; $bFlip : feuille retournee.
Func PhotoMode_PlaceTeacher($iWorldX, $iWorldY, $bFlip = False)
    NavClass_TeacherCancel()
    ScenePath_ClearCurrentPath()
    $g_tScene[$SCENE_PROF_X] = $iWorldX
    $g_tScene[$SCENE_PROF_Y] = $iWorldY
    $g_tScene[$SCENE_PROF_FACING_BACK] = False
    $g_tScene[$SCENE_PROF_FLIP_X] = $bFlip
    Teacher_StopSpecialAnimation()
EndFunc

; Assis sur le canape : la pose de la fin de la montee de la cinematique de
; repos (Room_BuildRestCutscene), tenue.
Func PhotoMode_StartSofaCutscene()
    Local $fX = 0, $fY = 0
    NavRoom_SpotWorld($SCENE_TYPE_HOME, $NAV_HOME_SPOT_REST_COUCH, $fX, $fY)
    Local $iSitFlip = (SkillScoreUnits_DirIsFlipped(1) ? 1 : 0)
    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddStep($aSteps, $iRow, $TCS_TELEPORT, Round($fX), Round($fY))
    SceneScore_AddStep($aSteps, $iRow, $TCS_FACE, 0, $iSitFlip)
    SceneScore_AddStep($aSteps, $iRow, $TCS_ANIM, $JAMES_ANIM_FRONT_RELAX, 0, 0, 0, $iSitFlip)
    SceneScore_AddStep($aSteps, $iRow, $TCS_PULL, $SCENE_TYPE_HOME, $NAV_HOME_SPOT_REST_COUCH, 0.2, -1.2, 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "Room_SetTeacherShadow", 0)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $PHOTO_HOLD_MS)
    SceneScore_AddEnd($aSteps, $iRow)
    NavClass_TeacherCancel()
    TeacherCutscene_Start($aSteps, $PHOTO_CUTSCENE_CALLBACK)
EndFunc

; Camera centree sur l'abri de bus (Render_DrawAbriToGraphics) : le scooter
; passe devant.
Func PhotoMode_GetBusStopCamera(ByRef $iX, ByRef $iY)
    Local $iViewWidth = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH]
    If $iViewWidth <= 0 Then $iViewWidth = $GAME_VIEW_WIDTH
    Local $iAbriX = Int($g_tScene[$SCENE_ROOM_3_X]) + $STREET_ABRI_OFFSET_X + Int(Render_GetAssetWidth($ASSET_ABRI) / 2)
    Local $iAbriY = Int($g_tScene[$SCENE_ROOM_3_Y]) + $STREET_ABRI_OFFSET_Y + Int(Render_GetAssetHeight($ASSET_ABRI) / 2)
    $iX = $iAbriX - Int(($iViewWidth / $WORLD_RENDER_SCALE) / 2)
    $iY = $iAbriY - Int($g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] / 2)
EndFunc

; Passage du scooter de l'arrivee du matin devant l'abri de bus, photographie
; de bout en bout.
Func PhotoMode_StartScooterCutscene()
    If TeacherCutscene_IsRunningWithCallback($PHOTO_CUTSCENE_CALLBACK) Then TeacherCutscene_Stop()
    JamesScooter_Reset()
    Local $iCameraX = 0, $iCameraY = 0
    PhotoMode_GetBusStopCamera($iCameraX, $iCameraY)
    Local $aSteps[10][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddStep($aSteps, $iRow, $TCS_CAMERA_JUMP, $iCameraX, $iCameraY)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $PHOTO_SETTLE_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "PhotoMode_CbBeginBurst")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "JamesScooter_ArrivalBegin")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "JamesScooter_IsPassFinished", 8000)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "PhotoMode_CbEndBurst")
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "JamesScooter_End")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $PHOTO_HOLD_MS)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, $PHOTO_CUTSCENE_CALLBACK)
EndFunc

Func PhotoMode_OnCutsceneEnd()
EndFunc

; ============================================================================
; Decor de la maison
; ============================================================================

; Frame imposee a une categorie de deco de la maison pendant la photo du
; canape, 0 sinon (HomeDeco_GetFrame, HomeDeco_GetColor). Le choix du joueur
; reste en memoire et en sauvegarde.
Func PhotoMode_GetHomeDecoFrame($iCategory)
    If $g_iPhotoModeScene <> $PHOTO_SCENE_HOME_SOFA Then Return 0
    Switch $iCategory
        Case $HOMEDECO_CANAPE
            Return $PHOTO_HOME_CANAPE_FRAME
        Case $HOMEDECO_TABLE_BASSE
            Return $PHOTO_HOME_TABLE_BASSE_FRAME
    EndSwitch
    Return 0
EndFunc

Func PhotoMode_HidesHomeTrophy()
    Return $g_iPhotoModeScene = $PHOTO_SCENE_HOME_SOFA
EndFunc

; Photo de la salle des profs : sans les copies a corriger ni le paquet de BN
; du bloc reunion, sans la pile de dossiers pres du tableau de liege, ou le
; canape est deplace (PhotoMode_GetStaffCouchOffset).
Func PhotoMode_IsStaffRoomPhoto()
    Return $g_iPhotoModeScene = $PHOTO_SCENE_STAFF_CHAIR
EndFunc

; Decalage de la chaise de correction pendant la photo de la salle des profs
; (0, 0 sinon).
Func PhotoMode_GetStaffChairShift(ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If Not PhotoMode_IsStaffRoomPhoto() Then Return False
    $iDx = $PHOTO_STAFF_CHAIR_DX
    $iDy = $PHOTO_STAFF_CHAIR_DY
    Return True
EndFunc

; Coin du canape pendant la photo de la salle des profs (relatif au coin de la
; piece) ; laisse $iX / $iY intacts hors de cette photo.
Func PhotoMode_GetStaffCouchOffset(ByRef $iX, ByRef $iY)
    If Not PhotoMode_IsStaffRoomPhoto() Then Return False
    $iX = $PHOTO_STAFF_COUCH_X
    $iY = $PHOTO_STAFF_COUCH_Y
    Return True
EndFunc

; ============================================================================
; Rafales
; ============================================================================

; $iFrames images a partir de la prochaine ; -1 = jusqu'a PhotoMode_CbEndBurst.
Func PhotoMode_StartBurst($iFrames)
    $g_hPhotoModeSettleTimer = 0
    $g_sPhotoModeBurstDir = Game_UserDataPath($PHOTO_DIR_NAME & "\" & PhotoModeRules_SceneFolder($g_iPhotoModeScene))
    DirCreate($g_sPhotoModeBurstDir)
    FileDelete($g_sPhotoModeBurstDir & "\*.png")
    $g_iPhotoModeBurstIndex = 0
    $g_iPhotoModeBurstLeft = $iFrames
EndFunc

Func PhotoMode_CbBeginBurst($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    PhotoMode_StartBurst(-1)
EndFunc

Func PhotoMode_CbEndBurst($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    PhotoMode_EndBurst()
EndFunc

Func PhotoMode_EndBurst()
    If $g_iPhotoModeBurstLeft = 0 Then Return
    $g_iPhotoModeBurstLeft = 0
    PhotoMode_LogBurst()
EndFunc

Func PhotoMode_LogBurst()
    Log_Info("Mode photo : " & $g_iPhotoModeBurstIndex & " images dans " & $g_sPhotoModeBurstDir)
EndFunc

; Appele par RenderOutGameUi_DrawGameView juste apres le dessin de la scene,
; avant le HUD et tout ce qui se pose dessus : $hBitmap est la vue de jeu.
Func PhotoMode_OnSceneDrawn($hBitmap)
    If $g_iPhotoModeScene = $PHOTO_SCENE_NONE Then Return
    If $g_hPhotoModeSettleTimer <> 0 And TimerDiff($g_hPhotoModeSettleTimer) >= $PHOTO_SETTLE_MS Then
        PhotoMode_StartBurst($PHOTO_BURST_FRAMES)
    EndIf
    If $g_iPhotoModeBurstLeft = 0 Then Return
    _GDIPlus_ImageSaveToFile($hBitmap, $g_sPhotoModeBurstDir & "\" & PhotoModeRules_FrameFileName($g_iPhotoModeBurstIndex))
    $g_iPhotoModeBurstIndex += 1
    If $g_iPhotoModeBurstLeft > 0 Then
        $g_iPhotoModeBurstLeft -= 1
        If $g_iPhotoModeBurstLeft = 0 Then PhotoMode_LogBurst()
    EndIf
EndFunc
