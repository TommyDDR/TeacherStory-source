; Harnais de mesure de performances (issue #565).
; Deroule automatiquement des scenarios reproductibles (idle par scene, survol
; HUD, traveling camera, arrivee en classe, fenetre en arriere-plan) avec le
; profiler F4 actif,
; et logge "phase | fps | sections" toutes les 500 ms dans perf_log.txt a la
; racine du projet. Sans interaction : utilisable depuis une session ou le
; focus ne peut pas etre donne au jeu (verrou foreground Windows).
;
; Activation : creer le fichier "perf_autopilot.flag" a la racine du projet
; puis lancer le jeu (workdir=src). Le flag n'est lu qu'au premier frame.
; Pendant la mesure, Engine_IsGameWindowActive est force a True (sauf pour la
; phase arriere-plan) afin que le cout input/survol soit mesure comme en jeu.
#include-once

Global $g_bPerfApChecked = False
Global $g_bPerfApActive = False
Global $g_bPerfApForceActive = False
Global $g_hPerfApTimer = 0
Global $g_hPerfApLogTimer = 0
Global $g_sPerfApLastPhase = ""
Global $g_iPerfApTravelDir = 1

Func PerfAutopilot_Log($sText)
    FileWrite(Game_ProjectPath("perf_log.txt"), @HOUR & ":" & @MIN & ":" & @SEC & " | " & $sText & @CRLF)
EndFunc

Func PerfAutopilot_ClearHover()
    $g_iHudHoverType = $HUD_SLOT_NONE
    $g_iHudHoverIndex = -1
    $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
    $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
EndFunc

Func PerfAutopilot_ReleaseCameraTravel()
    $g_bRoomCutsceneCameraActive = False
    $g_iRoomCutsceneCameraDurationMs = 0
    $g_hRoomCutsceneCameraTimer = 0
EndFunc

; Relance une etape de traveling des que la precedente est finie : legs
; alternes gauche/droite via le vrai chemin cutscene (Room_CutsceneCameraTravel),
; a la vitesse du regime "traveling d'entree en cours" (~100-120 px/s).
Func PerfAutopilot_KeepTravelling($iDistance, $iLegMs)
    If Room_IsCutsceneCameraTravelRunning() Then
        Return
    EndIf
    $g_iPerfApTravelDir = -$g_iPerfApTravelDir
    Room_CutsceneCameraTravel(Render_GetSnappedCameraX() + ($g_iPerfApTravelDir * $iDistance), _
            Render_GetSnappedCameraY(), $iLegMs)
EndFunc

; A appeler une fois par frame en tete de Game_Update. Ne fait rien tant que
; le fichier flag n'existait pas au premier frame, ni jamais en release (#1090) :
; un flag pose dans le dossier du jeu piloterait la partie d'un joueur.
Func PerfAutopilot_Update()
    If $GAME_IS_RELEASE Then Return
    If Not $g_bPerfApChecked Then
        $g_bPerfApChecked = True
        $g_bPerfApActive = FileExists(Game_ProjectPath("perf_autopilot.flag"))
        If $g_bPerfApActive Then
            $g_hPerfApTimer = TimerInit()
            $g_hPerfApLogTimer = TimerInit()
            $g_bPerfApForceActive = True
            If Not Perf_IsEnabled() Then Perf_Toggle()
            PerfAutopilot_Log("AUTOPILOT | start")
        EndIf
    EndIf
    If Not $g_bPerfApActive Then
        Return
    EndIf

    Local $iMs = TimerDiff($g_hPerfApTimer)
    Local $sPhase = ""

    Select
        Case $iMs < 3000
            $sPhase = "warmup"
            PerfAutopilot_ClearHover()
        Case $iMs < 13000
            $sPhase = "classroom-idle"
            PerfAutopilot_ClearHover()
        Case $iMs < 23000
            $sPhase = "classroom-hover-hud"
            $g_tEngine[$ENGINE_HOVER_STUDENT] = -1
            $g_tEngine[$ENGINE_DETAIL_STUDENT] = -1
            $g_iHudHoverType = $HUD_SLOT_SKILL
            $g_iHudHoverIndex = 0
        Case $iMs < 31000
            $sPhase = "classroom-travel"
            PerfAutopilot_ClearHover()
            PerfAutopilot_KeepTravelling(72, 600)
        Case $iMs < 33000
            $sPhase = "settle-1"
            PerfAutopilot_ReleaseCameraTravel()
        Case $iMs < 43000
            $sPhase = "home-idle"
            PerfAutopilot_ClearHover()
            If Not Scene_IsHome() Then Scene_SetActiveScene($SCENE_TYPE_HOME)
        Case $iMs < 51000
            $sPhase = "home-travel"
            PerfAutopilot_ClearHover()
            PerfAutopilot_KeepTravelling(40, 400)
        Case $iMs < 53000
            $sPhase = "settle-2"
            PerfAutopilot_ReleaseCameraTravel()
        Case $iMs < 63000
            $sPhase = "staff-idle"
            PerfAutopilot_ClearHover()
            If Not Scene_IsStaffRoom() Then Scene_SetActiveScene($SCENE_TYPE_STAFF_ROOM)
        Case $iMs < 71000
            $sPhase = "staff-travel"
            PerfAutopilot_ClearHover()
            PerfAutopilot_KeepTravelling(40, 400)
        Case $iMs < 73000
            $sPhase = "settle-3"
            PerfAutopilot_ReleaseCameraTravel()
        Case $iMs < 103000
            ; Retour en classe : la cinematique d'arrivee se joue en entier (issue
            ; #1295). Trente secondes couvrent la variante du matin, la plus longue
            ; (scooter, cravate, « Bonjour ») ; l'apres-midi, la fin de la phase
            ; mesure la classe au repos, les jauges revenues.
            $sPhase = "classroom-arrival"
            PerfAutopilot_ClearHover()
            If Not Scene_IsSchool() Then
                ; Graine fixe juste avant de composer la classe : memes places et
                ; memes tables d'un lancement a l'autre, sans quoi les sections
                ; tab / prs de deux journaux ne se comparent pas.
                SRandom(1295)
                Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
            EndIf
        Case $iMs < 113000
            ; Fenetre reellement inactive + bypass coupe = mesure "arriere-plan".
            $sPhase = "classroom-bg"
            If Not Scene_IsSchool() Then Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
            $g_bPerfApForceActive = False
        Case Else
            PerfAutopilot_Log("DONE")
            $g_bPerfApActive = False
            $g_bPerfApForceActive = False
            Return
    EndSelect

    If $sPhase <> $g_sPerfApLastPhase Then
        $g_sPerfApLastPhase = $sPhase
        ; Effectif et nombre de tables de la scene mesuree : la classe d'un cours
        ; n'a pas toujours autant de tables, et les sections tab / prs en
        ; dependent -- sans eux deux journaux ne se comparent pas (issue #1295).
        PerfAutopilot_Log("PHASE | " & $sPhase & " | " & UBound($g_aStudents) & " eleves, " & UBound($g_aTables) & " tables")
    EndIf

    If TimerDiff($g_hPerfApLogTimer) >= 500 Then
        $g_hPerfApLogTimer = TimerInit()
        PerfAutopilot_Log($sPhase & " | " & $g_tEngine[$ENGINE_LAST_FPS] & "fps | " & Perf_GetFullSummary())
    EndIf
EndFunc
