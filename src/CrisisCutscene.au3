#include-once

; Cinematique de crise de nerfs : declenchee des que le self-control de James
; tombe a 0 en classe, quelle que soit la source des degats (check centralise
; dans Scene_AdjustProfHp : attaque directe, etat par tour type Supplice
; vaudou, cout d'un skill). Elle prend la main jusqu'a la fin, puis declenche
; la resolution GAMEOVER de la mission via son callback de fin.

Global Const $CRISIS_FLOAT_TEXT_COLOR = 0xFFFFD27A

; Crise declenchee alors qu'une autre cinematique tient James : elle est mise en
; attente ici et demarre des qu'il est libre (cf. CrisisCutscene_UpdatePending).
Global $g_bCrisisCutscenePending = False

Func CrisisCutscene_Trigger()
    If MissionEnd_IsActive() Then Return
    ; Lancer de skill, echange avec un eleve qui leve la main... : la crise ne
    ; peut pas demarrer par-dessus, mais elle ne doit pas etre perdue pour
    ; autant (issue #749). Sans cette mise en attente, la cause de fin GAMEOVER
    ; posee dans la foulee ouvrait le bilan directement, sans craquage nerveux.
    If TeacherCutscene_IsActive() Then
        $g_bCrisisCutscenePending = True
        Return
    EndIf

    $g_bCrisisCutscenePending = False
    CrisisCutscene_Start()
EndFunc

; Demarre la crise mise en attente des que plus aucune cinematique ne tient
; James. Appelee chaque frame en classe (Game_Update), AVANT la consommation de
; la cause de fin de cours et le tirage de la main du tour suivant.
Func CrisisCutscene_UpdatePending()
    If Not $g_bCrisisCutscenePending Then Return
    If MissionEnd_IsActive() Or Not Scene_IsSchool() Or Not Mission_HasActive() Then
        $g_bCrisisCutscenePending = False
        Return
    EndIf
    If TeacherCutscene_IsActive() Then Return
    ; Self-control remonte entre-temps (soin, sauvegarde Tizoc) : plus de crise.
    If Int($g_tScene[$SCENE_PROF_HP]) > 0 Then
        $g_bCrisisCutscenePending = False
        Return
    EndIf

    $g_bCrisisCutscenePending = False
    CrisisCutscene_Start()
EndFunc

Func CrisisCutscene_IsPending()
    Return $g_bCrisisCutscenePending
EndFunc

Func CrisisCutscene_Reset()
    $g_bCrisisCutscenePending = False
EndFunc

Func CrisisCutscene_Start()

Local $aSteps[29][$TCS_COLS] = [ _
    [$TCS_SOUND, $TCS_SOUND_MUSIC_PAUSE, 0, 0, 0, 0], _
    [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/43__SFX_death01.wav", 0, 0, 0], _
    [$TCS_SAY, L10n_Get("T_Death1"), 1000, 1, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_BACK, 0, 100, 0, 0], _
    [$TCS_MOVE_TO, 151, 428, 0, 2, 1], _
    [$TCS_ANIM, $JAMES_ANIM_CHARGE, 0, 150, 1, 0], _
    [$TCS_SAY, L10n_Get("T_Death2"), 1500, 1, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX, 0, 1000, 1, 1], _
    [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/60__SFX_deathCry01.wav", 0, 0, 0], _
    [$TCS_SOUND, $TCS_SOUND_SFX, "assets/sounds/sfx/78__SFX_death03.wav", 0, 0, 0], _
    [$TCS_SAY, L10n_Get("T_DeathCry"), 2000, 1, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_BAD, 0, 100, 0, 0], _
    [$TCS_CHARACTER_SHAKE, 1, 0, 2000, 0, 0], _
    [$TCS_SCREEN_SHAKE, 0, 2, 2000, 1, 0], _
    [$TCS_SPLASH_SCREEN, L10n_Get("GameOver"), 6000, 0xFFFF1A00, 0xFF6E0B02, $TCS_SPLASH_EDGE_NONE, $TCS_SPLASH_MODE_CENTER], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_BACK, 0, 0, 0, 0], _
    [$TCS_MOVE_TO, 96, 408, 0, 2, 1], _
    [$TCS_MOVE_TO, 93, 386, 0, 2, 1], _
    [$TCS_ANIM, $JAMES_ANIM_STAND_BACK, 0, 0, 0, 1], _
    [$TCS_SET_FLAG, "school_intro_door_open", 1, 0, 0, 0], _
    [$TCS_FADE, 0, 500, 0, 0, 0], _
    [$TCS_TELEPORT, 74, 357, 0, 0, 0], _
    [$TCS_FADE, 1, 0, 0, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_FACE, 0, 0, 0, 1], _
    [$TCS_MOVE_REL, -44, 22, 0, 2, 1], _
    [$TCS_TELEPORT, 168, 529, 0, 0, 0], _
    [$TCS_ANIM, $JAMES_ANIM_FURAX_RUN_BACK, 0, 0, 0, 0], _
    [$TCS_MOVE_REL, 240, -120, 0, 2, 1], _
    [$TCS_END, 0, 0, 0, 0, 0] _
]

    ; Les coordonnees absolues ci-dessus ont ete calees pour la classe 3
    ; (coin de salle $SCENE_ROOM_3_X/Y). On translate les steps a coords monde
    ; (MOVE_TO / TELEPORT) vers la salle du cours en cours via le delta entre la
    ; salle active et la salle 3. Les MOVE_REL restent inchanges (relatifs a la
    ; position courante de James). Delta nul en classe 3 -> aucun changement.
    Local $iRoomDeltaX = Int($g_tScene[$SCENE_ACTIVE_ROOM_X]) - Int($g_tScene[$SCENE_ROOM_3_X])
    Local $iRoomDeltaY = Int($g_tScene[$SCENE_ACTIVE_ROOM_Y]) - Int($g_tScene[$SCENE_ROOM_3_Y])
    If $iRoomDeltaX <> 0 Or $iRoomDeltaY <> 0 Then
        For $iStep = 0 To UBound($aSteps) - 1
            Switch $aSteps[$iStep][0]
                Case $TCS_MOVE_TO, $TCS_TELEPORT
                    $aSteps[$iStep][1] = Int($aSteps[$iStep][1]) + $iRoomDeltaX
                    $aSteps[$iStep][2] = Int($aSteps[$iStep][2]) + $iRoomDeltaY
            EndSwitch
        Next
    EndIf

    TeacherCutscene_Start($aSteps, "CrisisCutscene_OnEnd")
EndFunc

Func CrisisCutscene_OnEnd()
    If MissionEnd_IsActive() Then Return
    MissionEnd_Trigger($MISSION_END_CAUSE_GAMEOVER)
EndFunc
