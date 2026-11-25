#include-once

; Scenes hors skills fideles a l'original (issue #1138).
;
; POURQUOI : la fin de cours (ring, Manager.hx l. 4654), la crise de nerfs
; (death, l. 4753), les assistants, les objets et les allees et venues de la
; classe sont, dans l'original, des cm.create comme les skills : pose, effet,
; son, attente, deplacement. Ce module les joue sur le moteur des partitions de
; skill (SkillScore.au3, contexte $SKS_CTX_SCENE), avec les memes verbes $SKS_*.
;
; DECOUPAGE : James marche par sa cinematique ($TCS_MOVE_*), pas par la
; partition. Une scene est donc une cinematique ou s'intercalent des MORCEAUX de
; partition : SceneScore_AddPart ajoute un CALL qui arme le morceau et un
; WAIT_CALL qui attend la fin de ses pas. Les « N >> x » d'un morceau ne retiennent
; pas la cinematique : James repart pendant qu'ils tombent, comme dans l'original.
; Ce qu'un morceau pose sur les personnages (poses, regards, sauts) reste en
; place jusqu'a la fin de la scene (SceneScore_End).
;
; Les partitions vivent dans SceneScoreBook.au3, leurs choix purs dans
; SceneScoreRules.au3.

;--- Reglages ---------------------------------------------------------------

; Garde-fou de l'attente d'un morceau de partition : la marge laissee au-dela de
; sa duree prevue (SceneScore_PartPlannedMs). Un delai fixe coupait les morceaux
; plus longs que lui : la visite de l'infirmiere, 20,9 s, etait rangee 100 ms
; apres son premier pas vers la porte (issue #1356).
Global Const $SCS_PART_TIMEOUT_MS = 20000

; Crise de nerfs : la poussiere que James souleve en courant (Teacher.update de
; l'original : fx.dustGround(pieds, 5) toutes les 6 images a 30 i/s).
Global Const $SCS_CRAZY_DUST_MS = 200
Global Const $SCS_CRAZY_DUST_COUNT = 5

; closeDoor(true) (l. 2863) : shake(0.5, 900) et la poussiere du plafond au-dessus
; devant la porte : dustCeil(door.iso.sprite.x - 5, door.iso.sprite.y + 20, 15).
; door.iso est la case EXIT, dans la salle, pas le coin du dessin de la porte : celui-ci
; (lib.Porte, pose a (-16, 17) de l'iso, porte ouverte a (-12, -24) dans le clip) est a
; (-28, -7) de l'iso (issue #1485).
Global Const $SCS_SLAM_SHAKE_POW = 0.5
Global Const $SCS_SLAM_SHAKE_MS = 900
Global Const $SCS_DOOR_ISO_DX = 28
Global Const $SCS_DOOR_ISO_DY = 7
Global Const $SCS_SLAM_DUST_DX = $SCS_DOOR_ISO_DX - 5
Global Const $SCS_SLAM_DUST_DY = $SCS_DOOR_ISO_DY + 20
Global Const $SCS_SLAM_DUST_RADIUS = 15

; death (l. 4777) : fx.dustCeil(200, 100, 200), en pixels d'ecran de l'original
; (convertis vers la salle active par SceneScore_CbDustCeil).
Global Const $SCS_DEATH_DUST_X = 200
Global Const $SCS_DEATH_DUST_Y = 100
Global Const $SCS_DEATH_DUST_RADIUS = 200
; Calage en unites monde du point d'emission, applique apres conversion vers la
; salle active : la projection seule tombait trop a droite et trop bas.
Global Const $SCS_DEATH_DUST_WORLD_DX = -30
Global Const $SCS_DEATH_DUST_WORLD_DY = -20

; Bandeaux de fin de cours et de crise de nerfs (issue #1175) : le splash du jeu
; d'avant #1138 (texte + contour) remplace le fx.bigText de l'original, illisible.
; Cours reussi et temps ecoule entrent par la gauche, 2 s ; le craquage nerveux
; s'affiche au centre, 6 s.
Global Const $SCS_SPLASH_WIN_COLOR = 0xFFFFD515
Global Const $SCS_SPLASH_WIN_OUTLINE_COLOR = 0xFF665600
Global Const $SCS_SPLASH_TIMEOUT_COLOR = 0xFFF1365B
Global Const $SCS_SPLASH_TIMEOUT_OUTLINE_COLOR = 0xFF4B0A15
Global Const $SCS_SPLASH_RING_MS = 2000
Global Const $SCS_SPLASH_GAMEOVER_COLOR = 0xFFFF1A00
Global Const $SCS_SPLASH_GAMEOVER_OUTLINE_COLOR = 0xFF6E0B02
Global Const $SCS_SPLASH_GAMEOVER_MS = 6000

; « Driiing » au-dessus de la porte de la salle (popAt de ring).
Global Const $SCS_RING_POP_OFFSET_Y = -10
; Les « toc » de L_StudentGoBack, au-dessus du node de la porte.
Global Const $SCS_DOOR_SYMBOLS_DY = -18

;--- Etat -------------------------------------------------------------------

; Crise de nerfs : James court en soulevant la poussiere.
Global $g_bSceneScoreCrazy = False
Global $g_fSceneScoreCrazyDustMs = 0
Global $g_iSceneScoreCrazyLastX = 0
Global $g_iSceneScoreCrazyLastY = 0
; Garde-fou du morceau en cours : son depart et le delai au-dela duquel la
; cinematique ne l'attend plus.
Global $g_hSceneScorePartTimer = 0
Global $g_iSceneScorePartGuardMs = 0

;--- Cinematique ------------------------------------------------------------

; Premier step de toute scene : la scene precedente, si elle n'a pas ete rangee,
; l'est maintenant.
Func SceneScore_AddBegin(ByRef $aSteps, ByRef $iRow)
    SceneScore_EnsureRows($aSteps, $iRow + 1)
    SkillAnim_SetStep($aSteps, $iRow, $TCS_CALL, "SceneScore_Begin")
    $iRow += 1
EndFunc

; Un morceau de partition : $sBuilder($vArg1, $vArg2) rend ses pas. $iStudent :
; l'eleve de la scene ($SKS_WHO_TARGET), -1 si aucun. Le WAIT_CALL n'a pas de
; delai a lui : le garde-fou est celui de SceneScore_IsPartDone, regle sur la
; duree du morceau.
Func SceneScore_AddPart(ByRef $aSteps, ByRef $iRow, $sBuilder, $vArg1 = 0, $vArg2 = 0, $iStudent = -1)
    SceneScore_EnsureRows($aSteps, $iRow + 2)
    SkillAnim_SetStep($aSteps, $iRow, $TCS_CALL, "SceneScore_StartPart", $sBuilder, $vArg1, $vArg2, $iStudent)
    SkillAnim_SetStep($aSteps, $iRow + 1, $TCS_WAIT_CALL, "SceneScore_IsPartDone", 0)
    $iRow += 2
EndFunc

; Un step de cinematique quelconque.
Func SceneScore_AddStep(ByRef $aSteps, ByRef $iRow, $iType, $vArg1 = 0, $vArg2 = 0, $vArg3 = 0, $vArg4 = 0, _
        $vArg5 = 0, $vArg6 = 0, $vArg7 = 0)
    SceneScore_EnsureRows($aSteps, $iRow + 1)
    SkillAnim_SetStep($aSteps, $iRow, $iType, $vArg1, $vArg2, $vArg3, $vArg4, $vArg5, $vArg6, $vArg7)
    $iRow += 1
EndFunc

; Ferme la cinematique : un $TCS_END, et le tableau a sa taille.
Func SceneScore_AddEnd(ByRef $aSteps, ByRef $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_END)
    ReDim $aSteps[$iRow][$TCS_COLS]
EndFunc

Func SceneScore_EnsureRows(ByRef $aSteps, $iRows)
    If UBound($aSteps) >= $iRows Then Return
    ReDim $aSteps[$iRows + 8][$TCS_COLS]
EndFunc

;--- Points d'entree des steps CALL (quatre arguments) ----------------------

Func SceneScore_Begin($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    SceneScore_End()
EndFunc

Func SceneScore_StartPart($sBuilder, $vArg1 = 0, $vArg2 = 0, $iStudent = -1)
    Local $aSteps = Call($sBuilder, $vArg1, $vArg2)
    If @error Or Not IsArray($aSteps) Then Return
    ; Fermeture du jeu : la cinematique est soldee d'un coup, rien a montrer ;
    ; seuls ses effets de jeu ($SKS_CALL : soin, buff, pyjama...) sont appliques.
    If TeacherCutscene_IsSkippingToEnd() Then
        For $i = 0 To UBound($aSteps) - 1
            If Int($aSteps[$i][$SAT_KIND]) = $SKS_CALL Then SkillScore_Exec($aSteps, $i, Int($iStudent))
        Next
        Return
    EndIf
    $g_iSceneScorePartGuardMs = SceneScore_PartPlannedMs($aSteps) + $SCS_PART_TIMEOUT_MS
    $g_hSceneScorePartTimer = TimerInit()
    SkillScore_StartScene($aSteps, Int($iStudent))
EndFunc

; Duree prevue d'un morceau : la somme de ses attentes ($SKS_WAIT) et des
; garde-fous de ses $SKS_WAIT_UNTIL.
Func SceneScore_PartPlannedMs(ByRef $aPart)
    Local $iSum = 0
    For $i = 0 To UBound($aPart) - 1
        Switch Int($aPart[$i][$SAT_KIND])
            Case $SKS_WAIT
                $iSum += Int($aPart[$i][$SAT_A1])
            Case $SKS_WAIT_UNTIL
                $iSum += Int($aPart[$i][$SAT_A2])
        EndSwitch
    Next
    Return $iSum
EndFunc

; Le morceau a fini ses pas -- ou depasse de $SCS_PART_TIMEOUT_MS sa duree prevue
; (etat de jeu inattendu) : la cinematique ne l'attend plus.
Func SceneScore_IsPartDone()
    If Not SkillScore_IsSceneContext() Then Return True
    If SkillScore_IsTimelineIdle() Then Return True
    If $g_hSceneScorePartTimer = 0 Then Return False
    Return (TimerDiff($g_hSceneScorePartTimer) >= $g_iSceneScorePartGuardMs)
EndFunc

; Fin d'une scene (callback de fin de sa cinematique, ou nouvelle scene).
Func SceneScore_End()
    $g_bSceneScoreCrazy = False
    SkillScore_StopScene()
EndFunc

;--- Mise a jour ------------------------------------------------------------

; Hook « toujours » du registre : hors de la classe, le moteur des partitions
; n'est pas mis a jour par le bloc « ecole » ; une scene qui joue chez soi ou en
; salle des profs (boisson, pyjama, livraison) l'avance ici.
Func SceneScore_UpdateAway()
    If Scene_IsSchool() Then Return
    If Not SkillScore_IsSceneContext() Then Return
    SkillScore_Update()
EndFunc

; Hook « ecole » du registre : la poussiere de la course folle de James.
Func SceneScore_Update()
    If Not $g_bSceneScoreCrazy Then Return
    Local $iX = Int($g_tScene[$SCENE_PROF_X])
    Local $iY = Int($g_tScene[$SCENE_PROF_Y])
    Local $bMoved = ($iX <> $g_iSceneScoreCrazyLastX Or $iY <> $g_iSceneScoreCrazyLastY)
    $g_iSceneScoreCrazyLastX = $iX
    $g_iSceneScoreCrazyLastY = $iY
    $g_fSceneScoreCrazyDustMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fSceneScoreCrazyDustMs < $SCS_CRAZY_DUST_MS Then Return
    $g_fSceneScoreCrazyDustMs = 0
    If Not $bMoved Then Return
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    If $g_fTeacherCutsceneCharAlpha <= 0 Then Return
    Fx_DustGround(Gfx_WorldToLayerX($iX), Gfx_WorldToLayerY($iY), -1, $SCS_CRAZY_DUST_COUNT)
EndFunc

;--- Gestes communs (cibles de $SKS_CALL, quatre arguments) ------------------

; openDoor() / closeDoor(violent) de l'original (l. 2846) : la porte de la salle,
; son son, un tremblement a la fermeture (leger, ou fort avec la poussiere du
; plafond pour une porte claquee).
Func SceneScore_CbDoor($iOpen = 0, $iViolent = 0, $iArg3 = 0, $iArg4 = 0)
    If Not Scene_IsSchool() Then Return
    Local $bOpen = (Int($iOpen) <> 0)
    If $bOpen = $g_bSchoolIntroDoorOpen Then Return
    $g_bSchoolIntroDoorOpen = $bOpen
    Render_RefreshClassroomDoor()
    If $bOpen Then
        Sound_PlaySfxEx($SCS_SFX_DOOR_OPEN)
        Return
    EndIf
    If Int($iViolent) = 0 Then
        Sound_PlaySfxEx($SCS_SFX_DOOR_CLOSE, $SCS_VOL_DOOR_CLOSE)
        If Not Anim_IsMuted() Then
            TeacherCutscene_StartScreenShake(0, SkillScoreUnits_ShakePx($SCHOOL_DOOR_CLOSE_SHAKE_POW), $SCHOOL_DOOR_CLOSE_SHAKE_MS)
        EndIf
        Return
    EndIf
    Sound_PlaySfxEx($SCS_SFX_DOOR_SLAM)
    If Anim_IsMuted() Then Return
    ; furns.get("earth").furnMc.play().
    DecorFx_TriggerGlobeHop()
    TeacherCutscene_StartScreenShake(0, SkillScoreUnits_ShakePx($SCS_SLAM_SHAKE_POW), $SCS_SLAM_SHAKE_MS)
    If Not $g_bGfxReady Then Return
    Local $iDoorX = 0, $iDoorY = 0
    SceneScore_GetDoorWorldPoint($iDoorX, $iDoorY)
    Fx_DustCeil(Gfx_WorldToLayerX($iDoorX + $SCS_SLAM_DUST_DX), Gfx_WorldToLayerY($iDoorY + $SCS_SLAM_DUST_DY), _
            $SCS_SLAM_DUST_RADIUS)
EndFunc

; Le coin haut-gauche du dessin de la porte de la salle active, en coordonnees monde.
; L'iso de la porte (door.iso.sprite de l'original) est a ($SCS_DOOR_ISO_DX, _DY) de la.
Func SceneScore_GetDoorWorldPoint(ByRef $iX, ByRef $iY)
    $iX = Int($g_tScene[$SCENE_ACTIVE_ROOM_X]) + $CLASSROOM_DOOR_OFFSET_X
    $iY = Int($g_tScene[$SCENE_ACTIVE_ROOM_Y]) + $CLASSROOM_DOOR_OFFSET_Y
EndFunc

; music.stop() : la musique d'ambiance se tait.
Func SceneScore_CbMusicStop($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PauseMusic()
EndFunc

; openDoor() / closeDoor() de la salle des profs (le drapeau joue le son).
Func SceneScore_CbStaffDoor($iOpen = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TeacherCutscene_SetFlag("staff_room_door_open", Int($iOpen))
EndFunc

; t.fl_visible = ... : James disparait ou reparait en fondu de 250 ms, comme tout
; personnage de l'original (Iso.setVisible -> applyVisibility(250)), sans retenir
; la partition. D'un coup quand la cinematique est soldee ou les animations
; coupees. La fin de la cinematique le rend visible (TeacherCutscene_Stop).
Func SceneScore_CbTeacherVisible($iVisible = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Local $iMs = $SCS_VISIBILITY_MS
    If Anim_IsMuted() Or TeacherCutscene_IsSkippingToEnd() Then $iMs = 0
    TeacherCutscene_StartCharFade((Int($iVisible) <> 0), $iMs)
EndFunc

; t.say(tg.groupe()) : une replique tiree au hasard d'un groupe de random.txt.
Func SceneScore_CbSayRandom($sGroup = "", $iMs = 0, $iArg3 = 0, $iArg4 = 0)
    If Anim_IsMuted() Then Return
    Local $sLine = L10n_Random(String($sGroup))
    If $sLine = "" Then Return
    TeacherCutscene_ShowSayBubble($sLine, Int($iMs))
EndFunc

; fx.dustCeil(x, y, r), x et y en pixels d'ecran de l'original. Ce point est
; ramene a sa position en cases (projection de l'original), puis sur la grille
; de la salle active : la poussiere tombe sur la classe, quelle que soit la
; salle et la camera (issue #1175 ; passe tel quel, il visait un coin de
; l'ecran). Le rayon, lui, est deja en unites monde (1 px de l'original).
Func SceneScore_CbDustCeil($iX = 0, $iY = 0, $iRadius = 0, $iArg4 = 0)
    If Not $g_bGfxReady Or Anim_IsMuted() Then Return
    Local $fCaseX = 0, $fCaseY = 0
    SkillScoreUnits_OrigScreenToCase(Number($iX), Number($iY), $fCaseX, $fCaseY)
    Local $iOx = 0, $iOy = 0
    NavClass_GetOrigin($iOx, $iOy)
    Local $fWorldX = 0, $fWorldY = 0
    NavGrid_CaseToFeet($fCaseX, $fCaseY, $iOx, $iOy, $fWorldX, $fWorldY)
    $fWorldX += $SCS_DEATH_DUST_WORLD_DX
    $fWorldY += $SCS_DEATH_DUST_WORLD_DY
    Fx_DustCeil(Gfx_WorldToLayerX($fWorldX), Gfx_WorldToLayerY($fWorldY), Int($iRadius))
EndFunc

;--- Fin de cours (ring, l. 4654) -------------------------------------------

; popAt(porte, Tx.RingSound, 0xFFFF00) : « Driiing » au-dessus de la porte.
Func SceneScore_CbRingPop($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Anim_IsMuted() Then Return
    Local $iDoorX = 0, $iDoorY = 0
    SceneScore_GetDoorWorldPoint($iDoorX, $iDoorY)
    $iDoorX += Render_GetAssetWidth($ASSET_DOOR_CLOSE_2)
    $iDoorY += $SCS_RING_POP_OFFSET_Y
    Teacher_SpawnFloatingTextAt(Render_WorldToScreenX($iDoorX), Render_WorldToScreenY($iDoorY), _
            L10n_Get("RingSound"), SkillScoreUnits_Lighten($SCS_RING_POP_RGB, 0.4), _
            SkillScoreUnits_Darken($SCS_RING_POP_RGB, 0.5), _
            $SKS_POP_RISE_PX, $SKS_POP_DASH_MS, $SKS_POP_FADE_MS, $SKS_POP_DRIFT_PX, 0, True)
EndFunc

; ringRun() : les eleves presents sortent un par un (n x 100 ms + hasard), en
; parlant ou en riant.
Func SceneScore_CbRingRun($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    StudentExit_ClearQueues()
    Local $iIndex = 0
    For $i = 0 To UBound($g_aStudents) - 1
        If Not StudentExit_IsInClass($i) Then ContinueLoop
        Local $iPose = SceneScoreRules_RingExitTalks(Random()) ? $SKS_SA_TALK : $SKS_SA_LAUGH
        StudentExit_Enqueue($i, SceneScoreRules_RingExitDelayMs($iIndex, Random()), $iPose)
        $iIndex += 1
    Next
EndFunc

; La cloche dissipe les malus de toute la classe (issue #889) : les eleves
; retrouvent leur visage normal avant de sortir.
Func SceneScore_CbRingClearStates($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    For $i = 0 To UBound($g_aStudents) - 1
        ; Toute la classe est nettoyee : pas de coeur brise pose en route.
        Student_ClearNegativeAndCriticalEffects($i, False)
    Next
EndFunc

;--- Crise de nerfs (death, l. 4753) ----------------------------------------

; t.setCrazy(b) : James court (deux fois plus vite, cf. la cinematique) en
; soulevant la poussiere.
Func SceneScore_CbSetCrazy($iOn = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    $g_bSceneScoreCrazy = (Int($iOn) <> 0)
    $g_fSceneScoreCrazyDustMs = 0
    $g_iSceneScoreCrazyLastX = Int($g_tScene[$SCENE_PROF_X])
    $g_iSceneScoreCrazyLastY = Int($g_tScene[$SCENE_PROF_Y])
EndFunc

; James arrive dans la rue (fuite de la crise de nerfs) ou en sort : il est alors
; dessine devant le decor de la rue (Teacher_IsInStreet, issue #1175).
Func SceneScore_CbTeacherInStreet($iOn = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Teacher_SetInStreet(Int($iOn) <> 0)
EndFunc

; s.pull(0, -Lib.rnd(0.1, 0.3), Lib.irnd(100, 300)) de chaque eleve.
Func SceneScore_CbDeathLift($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iStudent = -1)
    SkillScore_StartStudentPull(Int($iStudent), 0, SceneScoreRules_DeathLiftDy(Random()), _
            SceneScoreRules_DeathLiftMs(Random()))
EndFunc

;--- Fin d'une scene courte -------------------------------------------------

; Avant de rendre James : la partition a fini ses retards, plus rien ne saute ni
; ne clignote (la remise a plat de fin de scene les couperait).
Func SceneScore_AddSettle(ByRef $aSteps, ByRef $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT_CALL, "SceneScore_IsSettled", $SCS_PART_TIMEOUT_MS)
EndFunc

Func SceneScore_IsSettled()
    If Not SkillScore_IsSceneContext() Then Return True
    Return Not SkillScore_IsActive()
EndFunc

; Fin commune d'une action en classe (Manager.hx l. 7573, issue #1495) :
;
;     t.setAnim(); 300; t.pull(0,0, 300); t.back(); end;
;     t.setDir(2); t.setAnim(TA_WriteBoard);
;
; Deja sur la case du tableau, la marche ne dure rien : le setDir(2) vient de la
; fin de la cinematique (Teacher_StopSpecialAnimation). Hors classe, rien.
Func SceneScore_AddBackToBoard(ByRef $aSteps, ByRef $iRow)
    If Not Scene_IsSchool() Then Return
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SkillScore_OnEndPose")
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $SKS_END_POSE_HOLD_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SkillScore_OnEndPull")
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
EndFunc

; Fin d'une scene d'objet : la scene est rangee, James reprend sa pose.
Func SceneScore_OnItemSceneEnd()
    SceneScore_End()
    Teacher_StopSpecialAnimation()
EndFunc

;--- Plus de choix (TAction.MoreSlots, l. 6257, issue #1211) ----------------

; James met la main a la poche, sur place, pendant que les nouvelles actions
; tournent. Ignore si une cinematique tourne deja.
;
; Dans l'original, la reponse du serveur debloque les actions (onBeginTurn) des
; que les nouvelles actions apparaissent, alors que le geste et les roues
; tournent encore : ce geste ne verrouille donc pas le HUD (Hud_AreInteractionsLocked),
; et toute action lancee pendant ce temps le solde d'abord
; (SceneScore_EndMoreSlotsScene).
Func SceneScore_StartMoreSlots()
    If TeacherCutscene_IsActive() Then Return False
    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_MoreSlots")
    SceneScore_AddBackToBoard($aSteps, $iRow)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "SceneScore_OnMoreSlotsSceneEnd")
    Return True
EndFunc

Func SceneScore_OnMoreSlotsSceneEnd()
    SceneScore_OnItemSceneEnd()
EndFunc

; Vrai pendant le geste de « Plus de choix ».
Func SceneScore_IsMoreSlotsScene()
    Return TeacherCutscene_IsRunningWithCallback("SceneScore_OnMoreSlotsSceneEnd")
EndFunc

; Solde le geste de « Plus de choix » avant une nouvelle action : James la
; commence d'aplomb.
Func SceneScore_EndMoreSlotsScene()
    If Not SceneScore_IsMoreSlotsScene() Then Return
    TeacherCutscene_FinishAndCallback()
EndFunc

;--- Objets (UseObject, l. 7066) --------------------------------------------

; Eponge lancee sur un eleve.
Func SceneScore_StartSponge($iStudent)
    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_Sponge", 0, 0, $iStudent)
    SceneScore_AddBackToBoard($aSteps, $iRow)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "SceneScore_OnItemSceneEnd")
EndFunc

; Twinoide : son geste (start), puis le nom de l'objet (fin d'action).
Func SceneScore_StartTwinoid()
    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_TwinoidStart")
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_TwinoidEnd")
    SceneScore_AddBackToBoard($aSteps, $iRow)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "SceneScore_OnItemSceneEnd")
EndFunc

; Boisson : le geste (start), le soin (la resolution), puis la fin d'action.
; $iDrinkAnim : le clip de la boisson du joueur ($JAMES_ANIM_FRONT_HEAL1..3).
Func SceneScore_StartDrink($iDrinkAnim)
    Local $iPose = $SKS_TA_DRINK_HEAL1
    If $iDrinkAnim = $JAMES_ANIM_FRONT_HEAL2 Then $iPose = $SKS_TA_DRINK_HEAL2
    If $iDrinkAnim = $JAMES_ANIM_FRONT_HEAL3 Then $iPose = $SKS_TA_DRINK_HEAL3
    Local $iPyjama = ($g_bHomePyjama And Scene_IsHome()) ? 1 : 0

    Local $aSteps[10][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_DrinkStart", $iPose, $iPyjama)
    SceneScore_AddStep($aSteps, $iRow, $TCS_CALL, "SceneScore_CbDrinkHeal", $iDrinkAnim)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_DrinkEnd")
    SceneScore_AddBackToBoard($aSteps, $iRow)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "SceneScore_OnItemSceneEnd")
EndFunc

; Impact de l'eponge : l'effet de jeu.
Func SceneScore_CbSpongeHit($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iStudent = -1)
    ; L'eleve passe en argument quand la scene est soldee sans jouer.
    If Int($iStudent) < 0 Then $iStudent = $g_iSkillScoreTarget
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    Student_ApplySpongeEffect($iStudent)
EndFunc

; t.setBuff(true) du Twinoide.
Func SceneScore_CbTwinoidBuff($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Teacher_ApplyTwinoidBuff()
EndFunc

; Le soin de la boisson (L_TeacherHeal, joue par les retours de jeu).
Func SceneScore_CbDrinkHeal($iDrinkAnim = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Scene_AdjustProfHp(Teacher_GetDrinkHealAmount(Int($iDrinkAnim)))
EndFunc

;--- Assistant etranger (l. 7485, l. 5039) ----------------------------------

; assistant.fl_visible = true.
Func SceneScore_CbForeignReveal($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ForeignAssistant_Reveal()
EndFunc

; assistant.jump(n).
Func SceneScore_CbForeignJump($fPower = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ForeignAssistant_StartJump(Number($fPower))
EndFunc

; assistant.destroy().
Func SceneScore_CbForeignDestroy($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ForeignAssistant_EndGhost()
EndFunc

;--- Assistants de cours (L_ChooseHelper l. 5146, L_TriggerHelper l. 5205) ---

; L'appel d'un assistant en salle des profs ou chez soi.
Func SceneScore_StartHelperCall($iRoster)
    Local $aSteps[8][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_HelperCall", $iRoster)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    TeacherCutscene_Start($aSteps, "SceneScore_OnItemSceneEnd")
EndFunc

; t.say(str) avec un texte deja construit (une replique de l'appel).
Func SceneScore_CbSayText($sText = "", $iMs = 0, $iArg3 = 0, $iArg4 = 0)
    If Anim_IsMuted() Or String($sText) = "" Then Return
    TeacherCutscene_ShowSayBubble(String($sText), Int($iMs))
EndFunc

; _phone() : les six bip02, le n-ieme n x Lib.rnd(80, 100) ms apres le premier,
; a un volume tire au hasard (les « Bip » sont le $SKS_WORDS de la partition).
Func SceneScore_CbPhoneBips($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Anim_IsMuted() Then Return
    For $i = 0 To $SCS_PHONE_BIPS - 1
        Local $fVolume = SfxVariants_PickVolumeIn($SFX_VOLUME_RANGE_BIP02)
        Local $iDelay = SceneScoreRules_PhoneBipDelayMs($i, Random())
        If $iDelay <= 0 Then
            Sound_PlaySfxEx($SCS_SFX_BIP_02, $fVolume)
        Else
            Sound_PlaySfxAfter($SCS_SFX_BIP_02, $iDelay, $fVolume, 0, $SOUND_OWNER_SCENE)
        EndIf
    Next
EndFunc

; helper.say(str) ; $iEvent = 1 : helper.event(str), la bulle d'evenement.
Func SceneScore_CbHelperSay($sKey = "", $iEvent = 0, $iArg3 = 0, $iArg4 = 0)
    If Anim_IsMuted() Then Return
    AssistVisual_Say(L10n_Get(String($sKey)), (Int($iEvent) <> 0))
EndFunc

; helper.jump(n).
Func SceneScore_CbHelperJump($fPower = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Anim_IsMuted() Then Return
    AssistVisual_StartJump(Number($fPower))
EndFunc

; fx.blink(helper, col, count, duration).
Func SceneScore_CbHelperBlink($iRgb = 0, $iCount = 1, $iDurationMs = 700, $iArg4 = 0)
    If Anim_IsMuted() Then Return
    AssistVisual_StartBlink(Int($iRgb), Int($iCount), Int($iDurationMs))
EndFunc

; helper.gotoXY(teacher.cx - 1, teacher.cy).
Func SceneScore_CbHelperGoToTeacher($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    AssistVisual_GoNextToTeacher()
EndFunc

; « end » du deplacement de l'assistant.
Func SceneScore_IsHelperArrived()
    Return Not AssistVisual_IsWalking()
EndFunc

; helper.leave() : Tizoc apres le soin, et tout assistant en fin de cours.
Func SceneScore_CbHelperLeave($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    AssistVisual_Leave()
EndFunc

;--- Classe et couloir ------------------------------------------------------

; L_StudentGoOut : l'eleve part pour la porte (aux toilettes), au pas presse.
Func SceneScore_CbStudentGoOut($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iStudent = -1)
    $iStudent = Int($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    StudentExclude_StartRunner($iStudent, $STUDENT_EXCLUDE_RUNNER_HURRIED)
    If Not StudentWalk_IsWalking($iStudent) Then $g_aStudents[$iStudent][$STUDENT_SEATED] = False
EndFunc

; fx.symbols(door.iso, Tx.DoorKnockSound, 3, true) : les « toc » au-dessus de la
; porte de la salle.
Func SceneScore_CbDoorSymbols($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    If Not Scene_IsSchool() Or Anim_IsMuted() Then Return
    Local $iX = NavClass_SpotFeetX($NAV_SPOT_EXIT)
    Local $iY = NavClass_SpotFeetY($NAV_SPOT_EXIT) + $SCS_DOOR_SYMBOLS_DY
    Gfx_PlaySymbolsAtWorld($iX, $iY, L10n_Get("DoorKnockSound"), $SCS_KNOCK_SYMBOLS, True)
EndFunc

; s.goto(obj.getPoint(), 1.5) : l'eleve vise rejoint la case de l'objet passe
; (L_GrabItem, US #1161).
Global $g_iSceneScoreGrabStudent = -1

Func SceneScore_CbStudentGoToObject($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iStudent = -1)
    $g_iSceneScoreGrabStudent = -1
    $iStudent = Int($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    Local $iX = 0, $iY = 0
    If Not ClassroomObject_GetCell($iX, $iY) Then Return
    If StudentWalk_GotoCell($iStudent, $iX, $iY, $STUDENT_EXIT_MODE_STAND_ON_ARRIVAL, $SMR_GRAB_ITEM_MUL) Then
        $g_iSceneScoreGrabStudent = $iStudent
    EndIf
EndFunc

; Predicat du $SKS_WAIT_UNTIL : l'eleve est arrive sur la case de l'objet.
Func SceneScore_IsStudentAtObject()
    If $g_iSceneScoreGrabStudent < 0 Then Return True
    Return StudentWalk_IsStanding($g_iSceneScoreGrabStudent) Or Not StudentWalk_IsWalking($g_iSceneScoreGrabStudent)
EndFunc

; s.seatBack() : il regagne sa chaise.
Func SceneScore_CbStudentSeatBack($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iStudent = -1)
    $iStudent = Int($iStudent)
    $g_iSceneScoreGrabStudent = -1
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return
    If Not StudentWalk_IsWalking($iStudent) Then Return
    If Not StudentWalk_Start($iStudent) Then StudentWalk_SeatStudent($iStudent)
EndFunc

; obj.destroy() : l'eleve a ramasse l'objet passe.
Func SceneScore_CbGrabObject($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ClassroomObject_Reset()
EndFunc

; James ramasse l'objet passe (TAction.Grab, Manager.hx l. 6319, issue #1352) :
; il rejoint sa case a x 1.5 (t.goto(obj.getPoint(), 1.5) > end), joue la
; partition SceneScoreBook_TeacherGrab, puis regagne le tableau par la fin
; d'action commune (l. 7573) :
;
;     t.setAnim(); 300; t.back(); end;
;
; James est deja debout a la fin de la partition : il ne reste que l'attente.
; $iItemId : l'objet de collection ramasse.
Func SceneScore_BuildTeacherGrab($iItemId)
    Local $aSteps[10][$TCS_COLS]
    Local $iRow = 0
    SceneScore_AddBegin($aSteps, $iRow)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_RESOLVED, "ClassroomObject_ResolveWalkPath", 0, 0, $SMR_TEACHER_GRAB_MUL)
    SceneScore_AddPart($aSteps, $iRow, "SceneScoreBook_TeacherGrab", Int($iItemId))
    SceneScore_AddStep($aSteps, $iRow, $TCS_WAIT, $SKS_END_POSE_HOLD_MS)
    SceneScore_AddStep($aSteps, $iRow, $TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $NAV_SPOT_BOARD)
    SceneScore_AddSettle($aSteps, $iRow)
    SceneScore_AddEnd($aSteps, $iRow)
    Return $aSteps
EndFunc

; t.setPyjama(true).
Func SceneScore_CbSetPyjama($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    TeacherCutscene_SetFlag("home_pyjama", 1)
EndFunc

; Fin d'une scene qui rend James a son jeu sans autre suite.
Func SceneScore_OnSceneEnd()
    SceneScore_End()
EndFunc
