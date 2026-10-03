#include-once
#include <ButtonConstants.au3>
#include <EditConstants.au3>
#include "BugReport.au3"
#include "BugReportCapture.au3"

; Signalement de bug par le joueur (issue #1096).
;
; F12, ou le bouton « Signaler un bug » a gauche des boutons de volume :
;   1. image du backbuffer en PNG, AVANT d'ouvrir la fenetre : la derniere frame
;      presentee, rien d'autre de l'ecran du joueur (BugReportCapture.au3) ;
;   2. releve de l'etat du jeu au meme moment : scene, ecran, mission, cours,
;      tour, FPS ;
;   3. fenetre AutoIt native : description obligatoire, contact facultatif,
;      sauvegarde a joindre ou non, liste de ce qui sera joint ;
;   4. zip de type "player" dans reports\ (format : BugReport.au3), message,
;      puis ouverture du dossier. L'envoi en ligne viendra avec #1097.
;
; Pause : la fenetre est modale et sa boucle bloque Game_Run, donc ni mise a
; jour ni rendu. Le son est suspendu puis repris, l'horloge de frame repart a la
; fermeture. Les modules qui mesurent une duree sur l'horloge reelle (TimerDiff)
; voient en revanche le temps passe, comme apres un deplacement de la fenetre :
; une animation en cours peut se retrouver a sa fin au retour.
;
; Ce module lit l'etat du jeu : il n'est inclus que par main.au3. Sa partie
; testable seule vit dans BugReport.au3 et BugReportCapture.au3.

; F12 : libre, F1 a F9 servent aux outils de developpement, F10 fait entrer
; Windows dans le menu de la fenetre et Impr. ecran est capte par Windows 11.
Global Const $BUGREPORTUI_KEY = 0x7B

Global Const $BUGREPORTUI_WIDTH = 480
Global Const $BUGREPORTUI_HEIGHT = 430

; Front montant de F12 : ouvre le signalement. True s'il vient d'etre ouvert (et
; referme : la fenetre est modale), la saisie de la frame s'arrete alors la.
Func BugReportUi_HandleKeyboard()
    Static $bKeyDown = False
    Local $bKeyNow = Input_IsKeyDown($BUGREPORTUI_KEY)
    Local $bPressed = ($bKeyNow And Not $bKeyDown)
    $bKeyDown = $bKeyNow
    If Not $bPressed Then Return False
    BugReportUi_Open()
    Return True
EndFunc

; Signalement complet : image, fenetre, rapport. Bloquant jusqu'a la fermeture
; de la fenetre et du message de fin.
Func BugReportUi_Open()
    ; Image et etat du jeu d'abord : rien n'a encore bouge depuis l'appui.
    Local $sStaging = BugReportUi_CreateStagingDir()
    Local $sScreenshot = ""
    If $sStaging <> "" Then
        $sScreenshot = $sStaging & "\" & $BUGREPORT_SCREENSHOT_NAME
        If Not BugReportCapture_SavePng($g_tEngine[$ENGINE_LOGICAL_BITMAP], $sScreenshot) Then
            Log_Warn("Signalement : image du jeu impossible a enregistrer")
            $sScreenshot = ""
        EndIf
    EndIf
    ; Version du launcher inconnue du jeu : "" (cf. BugReport.au3).
    Local $aInfo = BugReport_NewInfo($BUGREPORT_TYPE_PLAYER, $GAME_VERSION, "")
    BugReportUi_FillGameContext($aInfo)
    Log_Info("Signalement de bug ouvert : " & $aInfo[$BUGREPORT_SCENE] & _
            ($aInfo[$BUGREPORT_SCREEN] = "" ? "" : ", ecran " & $aInfo[$BUGREPORT_SCREEN]))

    Sound_SuspendForModal()
    ; La boucle de la fenetre lit ses evenements par GUIGetMsg, inactif en mode
    ; evenementiel (celui du jeu).
    Local $iEventMode = Opt("GUIOnEventMode", 0)
    Local $hGame = $g_tEngine[$ENGINE_GUI]

    Local $sZip = ""
    Local $bIncludeSave = False
    If BugReportUi_RunDialog($hGame, $sScreenshot <> "", $aInfo, $bIncludeSave) Then
        $sZip = BugReportUi_CreateReport($aInfo, $sStaging, $sScreenshot, $bIncludeSave)
        If $sZip = "" Then
            MsgBox(16, L10n_Get("BugReport_Title"), L10n_Get("BugReport_Failed"), 0, $hGame)
        Else
            MsgBox(64, L10n_Get("BugReport_Title"), L10n_Get("BugReport_Created", __L10n_P("file", Log_FileName($sZip))) & _
                    @CRLF & @CRLF & L10n_Get("BugReport_CreatedHint"), 0, $hGame)
        EndIf
    Else
        Log_Info("Signalement de bug annule")
    EndIf

    Opt("GUIOnEventMode", $iEventMode)
    If $sStaging <> "" Then DirRemove($sStaging, 1)
    Sound_ResumeAfterModal()
    BugReportUi_ResumeGameClock()
    If $sZip <> "" Then
        Run('explorer.exe /select,"' & $sZip & '"')
    Else
        WinActivate($hGame)
    EndIf
EndFunc

; Dossier de travail des pieces jointes (image, copie de la sauvegarde) dans le
; dossier temporaire de Windows, supprime a la fermeture. "" si impossible : le
; rapport se fait alors sans elles.
Func BugReportUi_CreateStagingDir()
    Local $sDir = @TempDir & "\TeacherStory-report-" & @AutoItPID
    DirRemove($sDir, 1)
    If Not DirCreate($sDir) Then Return ""
    Return $sDir
EndFunc

; Etat du jeu au moment de l'appui (cles scene a fps de report.json).
Func BugReportUi_FillGameContext(ByRef $aInfo)
    Local $bInClass = Scene_IsSchool()
    $aInfo[$BUGREPORT_SCENE] = Scene_GetLogName(Int($g_tScene[$SCENE_ACTIVE_TYPE]))
    $aInfo[$BUGREPORT_SCREEN] = BugReportUi_GetScreenName()
    If Mission_HasActive() Then
        $aInfo[$BUGREPORT_MISSION] = Mission_GetClassDisplayName() & ", " & _
                Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE]) & _
                ", difficulte " & Int($g_tMission[$MISSION_DIFFICULTY])
        $aInfo[$BUGREPORT_COURSE] = BugReport_FormatCourse(Int($g_tMission[$MISSION_COURSES_ELAPSED]), _
                Int($g_tMission[$MISSION_MAX_ROUNDS]), $bInClass)
        If $bInClass Then
            $aInfo[$BUGREPORT_TURN] = BugReport_FormatTurn(Int($g_tScene[$SCENE_TURN_ELAPSED]), Int($g_tScene[$SCENE_TURN_MAX]))
        EndIf
    EndIf
    $aInfo[$BUGREPORT_FPS] = Int($g_tEngine[$ENGINE_LAST_FPS])
EndFunc

; Ecran plein ecran affiche par-dessus la scene, dans l'ordre de priorite de
; Render_Frame. "" : la scene elle-meme.
Func BugReportUi_GetScreenName()
    If GrandesVacances_IsActive() Then Return "grandes vacances"
    If ChezSoi_IsActive() Then Return "chez soi"
    If SkillChoice_IsActive() Then Return "choix de competence"
    If MissionEnd_IsActive() Then Return "bilan"
    If Mission_ShouldChooseOffer() Then Return "choix de mission"
    Return ""
EndFunc

; Fenetre de saisie, modale sur celle du jeu. Remplit la description et le
; contact de $aInfo et $bIncludeSave. True si le joueur cree le rapport.
Func BugReportUi_RunDialog($hGame, $bHasScreenshot, ByRef $aInfo, ByRef $bIncludeSave)
    ; Centree sur la fenetre du jeu plutot que sur l'ecran.
    Local $iX = -1
    Local $iY = -1
    Local $aGamePos = WinGetPos($hGame)
    If IsArray($aGamePos) Then
        $iX = $aGamePos[0] + Int(($aGamePos[2] - $BUGREPORTUI_WIDTH) / 2)
        $iY = $aGamePos[1] + Int(($aGamePos[3] - $BUGREPORTUI_HEIGHT) / 2)
    EndIf

    GUISetState(@SW_DISABLE, $hGame)
    Local $hDialog = GUICreate(L10n_Get("BugReport_Title"), $BUGREPORTUI_WIDTH, $BUGREPORTUI_HEIGHT, $iX, $iY, -1, -1, $hGame)
    GUICtrlCreateLabel(L10n_Get("BugReport_DescriptionLabel"), 16, 14, 448, 32)
    Local $idDescription = GUICtrlCreateEdit("", 16, 48, 448, 130, BitOR($ES_MULTILINE, $ES_WANTRETURN, $WS_VSCROLL, $ES_AUTOVSCROLL))
    GUICtrlCreateLabel(L10n_Get("BugReport_ContactLabel"), 16, 190, 448, 18)
    Local $idContact = GUICtrlCreateInput("", 16, 210, 448, 22)
    Local $idSave = GUICtrlCreateCheckbox(L10n_Get("BugReport_IncludeSave"), 16, 242, 448, 20)
    Local $idAttached = GUICtrlCreateLabel(BugReportUi_BuildAttachedList($bHasScreenshot, False), 16, 272, 448, 100)
    Local $idCreate = GUICtrlCreateButton(L10n_Get("BugReport_Create"), 208, 384, 136, 30, $BS_DEFPUSHBUTTON)
    Local $idCancel = GUICtrlCreateButton(L10n_Get("BugReport_Cancel"), 352, 384, 112, 30)
    GUICtrlSetState($idCreate, $GUI_DISABLE)
    GUISetState(@SW_SHOW, $hDialog)
    GUICtrlSetState($idDescription, $GUI_FOCUS)

    Local $bCreate = False
    Local $bCanCreate = False
    While 1
        Local $aMsg = GUIGetMsg(1)
        If $aMsg[1] = $hDialog Then
            Switch $aMsg[0]
                Case $idCreate
                    If $bCanCreate Then
                        $bCreate = True
                        ExitLoop
                    EndIf
                Case $idCancel, $GUI_EVENT_CLOSE
                    ExitLoop
                Case $idSave
                    GUICtrlSetData($idAttached, BugReportUi_BuildAttachedList($bHasScreenshot, _
                            BitAND(GUICtrlRead($idSave), $GUI_CHECKED) = $GUI_CHECKED))
            EndSwitch
        EndIf
        ; Description obligatoire : bouton grise tant qu'elle est vide.
        Local $bFilled = (StringStripWS(GUICtrlRead($idDescription), 8) <> "")
        If $bFilled <> $bCanCreate Then
            $bCanCreate = $bFilled
            GUICtrlSetState($idCreate, ($bCanCreate ? $GUI_ENABLE : $GUI_DISABLE))
        EndIf
    WEnd

    $aInfo[$BUGREPORT_DESCRIPTION] = StringStripWS(GUICtrlRead($idDescription), 3)
    $aInfo[$BUGREPORT_CONTACT] = StringStripWS(GUICtrlRead($idContact), 3)
    $bIncludeSave = (BitAND(GUICtrlRead($idSave), $GUI_CHECKED) = $GUI_CHECKED)
    ; Fenetre du jeu reactivee AVANT la destruction de la boite : Windows lui
    ; rend alors le focus au lieu de l'envoyer a une autre application.
    GUISetState(@SW_ENABLE, $hGame)
    GUIDelete($hDialog)
    Return $bCreate
EndFunc

; Liste affichee de ce qui sera joint au rapport.
Func BugReportUi_BuildAttachedList($bHasScreenshot, $bIncludeSave)
    Local $sList = L10n_Get("BugReport_AttachedTitle")
    If $bHasScreenshot Then $sList &= @CRLF & "- " & L10n_Get("BugReport_AttachedScreenshot")
    $sList &= @CRLF & "- " & L10n_Get("BugReport_AttachedLogs")
    $sList &= @CRLF & "- " & L10n_Get("BugReport_AttachedInfo")
    If $bIncludeSave Then $sList &= @CRLF & "- " & L10n_Get("BugReport_AttachedSave")
    Return $sList
EndFunc

; Zip du rapport dans reports\ : report.json, image du jeu, journaux du jeu et
; du launcher, copie coherente de la sauvegarde si le joueur l'accepte (jamais
; d'enregistrement de la partie en cours : l'etat du moment peut etre un etat
; intermediaire). Renvoie le chemin du zip, "" en cas d'echec.
Func BugReportUi_CreateReport(ByRef $aInfo, $sStaging, $sScreenshot, $bIncludeSave)
    Local $sUserDir = Game_UserDataDir()
    Local $sLogDir = $sUserDir & "\" & $GAME_LOGS_DIR_NAME
    Local $sSaveCopy = ""
    If $bIncludeSave And $sStaging <> "" Then
        $sSaveCopy = $sStaging & "\" & $GAME_SAVE_FILE_NAME
        If Not Save_SnapshotTo($sSaveCopy) Then
            Log_Warn("Signalement : copie de la sauvegarde impossible")
            $sSaveCopy = ""
        EndIf
    EndIf
    $aInfo[$BUGREPORT_SAVE_INCLUDED] = ($sSaveCopy <> "")

    ; Ligne ecrite avant la copie du journal : elle figure dans le rapport.
    Log_Info("Signalement de bug : creation du rapport")
    Local $aFiles[5] = [$sScreenshot, $sLogDir & "\" & $LOG_FILE_NAME, $sLogDir & "\" & Log_GetArchiveName($LOG_FILE_NAME), _
            $sLogDir & "\" & $GAME_LAUNCHER_LOG_FILE_NAME, $sSaveCopy]
    Local $sZip = BugReport_Create($sUserDir & "\" & $GAME_REPORTS_DIR_NAME, $aInfo, $aFiles)
    If $sZip = "" Then
        Log_Error("Rapport de signalement non cree")
        Return ""
    EndIf
    Log_Info("Rapport de signalement cree : " & Log_FileName($sZip) & " (" & StringReplace($aInfo[$BUGREPORT_FILES], "|", ", ") & ")")
    Return $sZip
EndFunc

; Reprise apres la fenetre : l'horloge de frame repart de maintenant, pour que
; la duree de la saisie ne tombe pas dans le delta de la frame suivante, et la
; seconde de FPS en cours recommence (elle aurait journalise une mesure fausse).
; Les survols sont soldes : la souris a bouge pendant la saisie.
Func BugReportUi_ResumeGameClock()
    $g_tEngine[$ENGINE_FRAME_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FPS_TIMER] = TimerInit()
    $g_tEngine[$ENGINE_FRAME_COUNTER] = 0
    Input_ResetSceneHover()
EndFunc
