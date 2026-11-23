#include-once
#include "RestChronoRules.au3"

; ============================================================================
; Fin du chrono hors classe (issue #1461)
; ----------------------------------------------------------------------------
;   - EN JEU : a 0, la mise en scene du bouton orange se lance seule (depart par
;     la porte, coucher, reveil d'arret maladie), 1,5 s plus tard. L'original
;     changeait de page sans la jouer : ecart voulu. Elle attend que rien
;     n'occupe l'ecran (mise en scene, popup, menu, ecran du bandeau).
;   - AU CHARGEMENT : chrono deja a 0, la partie s'ouvre directement sur
;     l'arrivee en cours (ou sur le choix de mission, entre deux missions).
;
; Regles : RestChronoRules.au3. Rien n'est persiste ici : l'echeance vit dans
; $g_sStaffRoomDeadline (StaffRoomLogic.au3).
; ============================================================================

; Temps passe a 0 sans rien qui retienne le depart.
Global $g_fRestChronoElapsedMs = 0

; Depart a faire dans la scene active ($REST_CHRONO_*), chrono ecoule ou non.
Func RestChrono_GetDeparture()
    Return RestChronoRules_Departure(Scene_IsRestRoom(), Scene_IsHome(), Mission_IsCurrentSceneSickLeave(), _
            Mission_HasActive(), $g_tScene[$SCENE_TURN_MAX] - $g_tScene[$SCENE_TURN_ELAPSED])
EndFunc

; Quelque chose occupe l'ecran : le depart attend. Les ecrans du bandeau (Chez
; soi, Classement...) et la fete n'arrivent pas ici : Game_Update rend la main
; avant RestChrono_Update.
Func RestChrono_IsBlocked()
    If Teacher_HasSpecialAnimation() Then Return True
    If ActionLock_IsOn() Or ActionLock_IsRawLocked() Or Hud_AreInteractionsLocked() Then Return True
    ; Choix de mission, bilan de fin de cours, choix de competence.
    If Game_IsMusicBlocked() Then Return True
    If HomeMedic_IsLockingActions() Then Return True
    If Livreur_IsActive() Then Return True
    ; Menu de personnalisation ouvert : le chrono est cache.
    If Render_IsRoomChronoHidden() Then Return True
    If Tutorial_IsVisible() Then Return True
    If MessageOverlay_IsOpen() Or ErrorOverlay_IsOpen() Or PetUnlockOverlay_IsOpen() Then Return True
    If ControlsHelp_IsOpen() Or HelpTutoPopup_IsOpen() Or StudentInfo_IsDetailOpen() Then Return True
    ; Outils de developpement qui posent eux-memes leurs scenes.
    If PhotoMode_IsActive() Or $g_bPerfApActive Then Return True
    Return False
EndFunc

; Chaque image (Game_Update), apres ActionLock_Update et Tutorial_Update.
Func RestChrono_Update()
    $g_fRestChronoElapsedMs = RestChronoRules_AdvanceDelay($g_fRestChronoElapsedMs, _
            $g_tEngine[$ENGINE_DELTA_MS], RestChrono_IsReady())
    If $g_fRestChronoElapsedMs < $REST_CHRONO_LAUNCH_DELAY_MS Then Return

    $g_fRestChronoElapsedMs = 0
    Log_Info("Chrono hors classe ecoule : depart automatique")
    If RestChrono_GetDeparture() = $REST_CHRONO_WAKE_UP Then
        Teacher_StartSickLeaveGetUpAction()
    Else
        ; Porte, coucher ou nouvelle mission selon la scene et la mission.
        Teacher_StartGoToClassAction()
    EndIf
EndFunc

; Chrono affiche et a 0, rien ne retient le depart. Tests du moins couteux au
; plus couteux : presque toujours faux des les premiers.
Func RestChrono_IsReady()
    If Not Scene_IsRestRoom() Then Return False
    ; Depart deja lance dans ce passage.
    If $g_tScene[$SCENE_STAFF_ROOM_GO_TO_CLASS_USED] Then Return False
    Local $iDeparture = RestChrono_GetDeparture()
    If $iDeparture = $REST_CHRONO_NONE Then Return False
    If Not StaffRoom_IsChronoExpired() Then Return False
    ; Le sablier du HUD finit de se vider avant que le chrono n'apparaisse
    ; (Render_DrawRoomChrono).
    If $iDeparture <> $REST_CHRONO_WAKE_UP And _
            Abs($g_fHudDisplayedTurnElapsed - $g_tScene[$SCENE_TURN_ELAPSED]) > 0.05 Then Return False
    Return Not RestChrono_IsBlocked()
EndFunc

; Fin de Game_Init, partie chargee : chrono ecoule pendant l'absence du joueur,
; la page suivante s'ouvre sans repasser par la salle des profs ou la maison.
; Memes suites que les fins de cinematique (StaffRoom_OnGoToClassEnd,
; Home_OnGoToBedEnd, Home_OnGoToBedNewMissionEnd, SickLeave_OnGetUpEnd).
Func RestChrono_OnGameLoaded()
    ; Bilan restaure ou choix de mission deja ouvert : il passe avant.
    If Game_IsMusicBlocked() Then Return
    If Not StaffRoom_IsChronoExpired() Then Return

    Local $iDeparture = RestChrono_GetDeparture()
    If $iDeparture = $REST_CHRONO_NONE Then Return
    Log_Info("Chrono hors classe ecoule avant le chargement : suite directe")

    Switch $iDeparture
        Case $REST_CHRONO_WAKE_UP
            ; Reveil sans sa mise en scene : arret consomme, self-control rendu.
            Mission_RecordConsumedSickLeaveCell(RenderOutGameUi_GetActiveTimelineCell())
            SickLeave_FullHeal()
            Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
        Case $REST_CHRONO_CLASS
            If SkillChoice_HasPending() And SkillChoice_Open($SKILL_CHOICE_CONT_GO_TO_CLASS) Then Return
            Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
        Case $REST_CHRONO_NEW_MISSION
            If SkillChoice_HasPending() And SkillChoice_Open($SKILL_CHOICE_CONT_NEW_MISSION) Then Return
            Home_FinalizeNewMission()
    EndSwitch
    ; Jauge et sablier de la nouvelle scene, sans animation depuis l'ancienne.
    Hud_SyncDisplayedResources()
EndFunc
