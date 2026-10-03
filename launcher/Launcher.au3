#NoTrayIcon
#include <GUIConstantsEx.au3>
#include <ButtonConstants.au3>
#include <ProgressConstants.au3>
#include <EditConstants.au3>
#include <WindowsConstants.au3>
#include <StaticConstants.au3>
#include "LauncherCore.au3"
#include "..\src\engine\GamePaths.au3"
#include "..\src\BugReport.au3"

; Launcher de Teacher Story (issue #1093), compile en TeacherStory.exe a la
; racine de l'installation par tools\build_release.ps1.
;
;   1. nettoie les restes d'une mise a jour precedente ;
;   2. lit latest.json (3 s au plus ; hors ligne : le jeu demarre directement) ;
;   3. version plus recente : propose la mise a jour (notes, Mettre a jour /
;      Plus tard), puis telecharge, verifie, installe et, si besoin, se remplace
;      lui-meme avant de se relancer ;
;   4. lance game\TeacherStoryGame.exe /ErrorStdOut et attend sa fin, en vidant
;      sa sortie ;
;   5. si le jeu a plante (erreur fatale AutoIt sur sa sortie, code de sortie
;      non nul), propose de creer un rapport (issue #1095) : zip dans reports\
;      des donnees du joueur, puis ouverture du dossier.
;
; Tout echec de mise a jour laisse la version installee intacte et la demarre.
; Journal : launcher.log, a cote de game.log.
;
; Tests contre un serveur ou un fichier local : launcher.ini a cote de l'exe
; ([update] manifest_url=...) ou argument /manifest <url ou fichier>. Une adresse
; surchargee autorise aussi http://localhost et les chemins locaux ; l'adresse
; par defaut n'accepte que HTTPS.
;
; Textes en francais ecrits ici, et non lus dans game\lang : le launcher doit
; fonctionner meme si game\ est absent ou abime.

Opt("MustDeclareVars", 1)

Global Const $LAUNCHER_TITLE = "Teacher Story"
Global Const $LAUNCHER_MANIFEST_TIMEOUT_MS = 3000
Global Const $LAUNCHER_OUTPUT_TAIL = 65536
Global Const $LAUNCHER_LOG_FILE_NAME = "launcher.log"

Global $g_hLauncherGui = 0
Global $g_idLauncherStatus = 0
Global $g_idLauncherProgress = 0
Global $g_idLauncherCancel = 0
Global $g_iLauncherExpectedSize = 0

Launcher_Main()
Exit

Func Launcher_Main()
    Local $sInstallDir = @ScriptDir
    Local $sUserDir = Game_ResolveUserDataDir(True, $sInstallDir, @LocalAppDataDir)
    DirCreate($sUserDir)
    Log_Open($sUserDir & "\" & $GAME_LOGS_DIR_NAME, $LAUNCHER_LOG_FILE_NAME)
    Local $sInstalled = Launcher_GetInstalledGameVersion($sInstallDir)
    Log_Info("Launcher " & Launcher_GetOwnVersion() & ", jeu installe : " & ($sInstalled = "" ? "absent" : $sInstalled))
    Launcher_CleanupLeftovers($sInstallDir, @ScriptFullPath)

    Launcher_CheckForUpdate($sInstallDir, $sUserDir)
    Launcher_StartGame($sInstallDir, $sUserDir)
    Log_Close()
EndFunc

Func Launcher_GetOwnVersion()
    If Not @Compiled Then Return "dev"
    Return Launcher_VersionFromFileVersion(FileGetVersion(@ScriptFullPath))
EndFunc

; Adresse du manifest : argument /manifest, sinon launcher.ini, sinon GitHub.
Func Launcher_GetManifestSource($sInstallDir)
    For $i = 1 To $CmdLine[0] - 1
        If $CmdLine[$i] = "/manifest" Then Return $CmdLine[$i + 1]
    Next
    Return IniRead($sInstallDir & "\launcher.ini", "update", "manifest_url", $LAUNCHER_DEFAULT_MANIFEST_URL)
EndFunc

; --- Mise a jour -----------------------------------------------------------------

Func Launcher_CheckForUpdate($sInstallDir, $sUserDir)
    Local $sSource = Launcher_GetManifestSource($sInstallDir)
    Local $bOverride = ($sSource <> $LAUNCHER_DEFAULT_MANIFEST_URL)
    If $bOverride Then Log_Info("Manifest surcharge : " & Log_FileName($sSource))
    If Not Launcher_IsAllowedUrl($sSource, $bOverride) Then
        Log_Warn("Adresse du manifest refusee (HTTPS exige)")
        Return
    EndIf

    Local $sJson = Launcher_FetchText($sSource, $LAUNCHER_MANIFEST_TIMEOUT_MS)
    If $sJson = "" Then
        Log_Info("Manifest injoignable (hors ligne ?) : pas de mise a jour")
        Return
    EndIf
    Local $aManifest[$MANIFEST_MAX]
    If Not Launcher_ParseManifest($sJson, $aManifest) Then
        Log_Warn("Manifest invalide : pas de mise a jour")
        Return
    EndIf
    If Not Launcher_IsAllowedUrl($aManifest[$MANIFEST_URL], $bOverride) Then
        Log_Warn("Adresse du paquet refusee (HTTPS exige)")
        Return
    EndIf

    Local $sInstalled = Launcher_GetInstalledGameVersion($sInstallDir)
    If $sInstalled <> "" And Launcher_CompareVersions($aManifest[$MANIFEST_VERSION], $sInstalled) <= 0 Then
        Log_Info("Jeu a jour (" & $sInstalled & ")")
        Return
    EndIf
    Log_Info("Version disponible : " & $aManifest[$MANIFEST_VERSION])
    If Not Launcher_AskUpdate($aManifest, $sInstalled) Then
        Log_Info("Mise a jour reportee par le joueur")
        Return
    EndIf
    Launcher_RunUpdate($sInstallDir, $sUserDir, $aManifest)
EndFunc

; Fenetre « nouvelle version » : True si le joueur choisit de mettre a jour.
Func Launcher_AskUpdate(ByRef $aManifest, $sInstalled)
    Local $hGui = GUICreate($LAUNCHER_TITLE, 460, 300)
    GUICtrlCreateLabel("Une nouvelle version de Teacher Story est disponible : " & $aManifest[$MANIFEST_VERSION] & _
            ($sInstalled = "" ? "" : @CRLF & "Version installée : " & $sInstalled), 16, 14, 428, 34)
    Local $sNotes = $aManifest[$MANIFEST_NOTES]
    If $sNotes = "" Then $sNotes = "(pas de notes de version)"
    GUICtrlCreateEdit(StringReplace(StringReplace($sNotes, @CRLF, @LF), @LF, @CRLF), 16, 56, 428, 184, _
            BitOR($ES_READONLY, $ES_MULTILINE, $WS_VSCROLL, $ES_AUTOVSCROLL))
    Local $idUpdate = GUICtrlCreateButton("Mettre à jour", 228, 254, 104, 30, $BS_DEFPUSHBUTTON)
    Local $idLater = GUICtrlCreateButton("Plus tard", 340, 254, 104, 30)
    GUISetState(@SW_SHOW, $hGui)
    GUICtrlSetState($idUpdate, $GUI_FOCUS)

    Local $bUpdate = False
    While 1
        Switch GUIGetMsg()
            Case $idUpdate
                $bUpdate = True
                ExitLoop
            Case $idLater, $GUI_EVENT_CLOSE
                ExitLoop
        EndSwitch
    WEnd
    GUIDelete($hGui)
    Return $bUpdate
EndFunc

Func Launcher_RunUpdate($sInstallDir, $sUserDir, ByRef $aManifest)
    Local $sVersion = $aManifest[$MANIFEST_VERSION]
    If Not Launcher_IsDirWritable($sInstallDir) Then
        Log_Warn("Dossier d'installation non modifiable : mise a jour impossible")
        MsgBox(48, $LAUNCHER_TITLE, "Teacher Story est installé dans un dossier qui ne peut pas être modifié " & _
                "(Program Files, par exemple). Déplacez le dossier du jeu ailleurs, dans Documents par exemple, " & _
                "pour recevoir les mises à jour." & @CRLF & @CRLF & "La version installée va démarrer.")
        Return
    EndIf
    If ProcessExists($LAUNCHER_GAME_EXE) Then
        Log_Warn("Jeu deja en cours d'execution : mise a jour impossible")
        MsgBox(48, $LAUNCHER_TITLE, "Teacher Story est déjà ouvert. Fermez-le, puis relancez Teacher Story pour installer la mise à jour.")
        Return
    EndIf

    Local $sUpdateDir = $sUserDir & "\update"
    DirCreate($sUpdateDir)
    Local $sZip = $sUpdateDir & "\TeacherStory-" & $sVersion & ".zip"
    Local $sStaging = $sInstallDir & "\" & $LAUNCHER_STAGING_DIR

    $g_iLauncherExpectedSize = $aManifest[$MANIFEST_SIZE]
    Launcher_ShowProgress("Téléchargement de la version " & $sVersion & "...")
    Log_Info("Telechargement de " & Log_FileName($aManifest[$MANIFEST_URL]))
    If Not Launcher_Download($aManifest[$MANIFEST_URL], $sZip, 0, "Launcher_OnDownloadProgress") Then
        Return Launcher_UpdateFailed("téléchargement interrompu", $sZip, $sStaging)
    EndIf

    Launcher_SetStatus("Vérification...", -1)
    If Not Launcher_VerifyPackage($sZip, $aManifest[$MANIFEST_SIZE], $aManifest[$MANIFEST_SHA256]) Then
        Return Launcher_UpdateFailed("fichier téléchargé incomplet ou altéré", $sZip, $sStaging)
    EndIf

    Launcher_SetStatus("Installation...", -1)
    If Not Launcher_ExtractPackage($sZip, $sStaging) Then
        Return Launcher_UpdateFailed("extraction impossible", $sZip, $sStaging)
    EndIf
    If Not Launcher_ApplyUpdate($sInstallDir, $sStaging) Then
        Return Launcher_UpdateFailed("remplacement du jeu impossible (un fichier du jeu est-il ouvert ?)", $sZip, $sStaging)
    EndIf
    Log_Info("Jeu mis a jour en " & $sVersion)

    ; Le launcher ne se remplace qu'une fois compile : lance depuis ses sources,
    ; il ecraserait son .au3 par un exe.
    Local $bRelaunch = False
    If @Compiled And Launcher_NeedsSelfUpdate(@ScriptFullPath, $sStaging) Then
        If Launcher_ReplaceSelf(@ScriptFullPath, $sStaging) Then
            $bRelaunch = True
        Else
            Log_Warn("Launcher non remplace : il le sera a la prochaine mise a jour")
        EndIf
    EndIf
    DirRemove($sStaging, 1)
    FileDelete($sZip)
    Launcher_HideProgress()

    If $bRelaunch Then
        Log_Info("Launcher mis a jour : relance")
        Log_Close()
        Run('"' & @ScriptFullPath & '" ' & $CmdLineRaw, $sInstallDir)
        Exit
    EndIf
EndFunc

Func Launcher_UpdateFailed($sReason, $sZip, $sStaging)
    Log_Error("Mise a jour en echec : " & $sReason)
    DirRemove($sStaging, 1)
    FileDelete($sZip)
    Launcher_HideProgress()
    MsgBox(48, $LAUNCHER_TITLE, "La mise à jour a échoué : " & $sReason & "." & @CRLF & @CRLF & "La version installée va démarrer.")
EndFunc

; --- Fenetre de progression ------------------------------------------------------

Func Launcher_ShowProgress($sStatus)
    $g_hLauncherGui = GUICreate($LAUNCHER_TITLE, 420, 130)
    $g_idLauncherStatus = GUICtrlCreateLabel($sStatus, 16, 16, 388, 20)
    $g_idLauncherProgress = GUICtrlCreateProgress(16, 44, 388, 20)
    $g_idLauncherCancel = GUICtrlCreateButton("Annuler", 300, 82, 104, 30)
    GUISetState(@SW_SHOW, $g_hLauncherGui)
EndFunc

; $iPercent < 0 : la barre ne bouge pas, le bouton Annuler est desactive (les
; etapes apres le telechargement ne s'interrompent pas).
Func Launcher_SetStatus($sStatus, $iPercent)
    If $g_hLauncherGui = 0 Then Return
    GUICtrlSetData($g_idLauncherStatus, $sStatus)
    If $iPercent >= 0 Then
        GUICtrlSetData($g_idLauncherProgress, $iPercent)
    Else
        GUICtrlSetState($g_idLauncherCancel, $GUI_DISABLE)
    EndIf
EndFunc

Func Launcher_HideProgress()
    If $g_hLauncherGui = 0 Then Return
    GUIDelete($g_hLauncherGui)
    $g_hLauncherGui = 0
EndFunc

; Rappel de Launcher_Download : progression, et False si le joueur annule.
Func Launcher_OnDownloadProgress($iRead, $iTotal)
    If $iTotal <= 0 Then $iTotal = $g_iLauncherExpectedSize
    If $iTotal > 0 Then GUICtrlSetData($g_idLauncherProgress, Int($iRead * 100 / $iTotal))
    Switch GUIGetMsg()
        Case $g_idLauncherCancel, $GUI_EVENT_CLOSE
            Log_Info("Telechargement annule par le joueur")
            Return False
    EndSwitch
    Return True
EndFunc

; --- Lancement du jeu --------------------------------------------------------------

Func Launcher_StartGame($sInstallDir, $sUserDir)
    Local $sGameDir = $sInstallDir & "\" & $LAUNCHER_GAME_DIR
    Local $sExe = $sGameDir & "\" & $LAUNCHER_GAME_EXE
    If Not FileExists($sExe) Then
        Log_Error("Jeu introuvable : " & $LAUNCHER_GAME_DIR & "\" & $LAUNCHER_GAME_EXE)
        MsgBox(16, $LAUNCHER_TITLE, "Le jeu est introuvable (dossier game). Téléchargez à nouveau Teacher Story.")
        Return
    EndIf

    Log_Info("Lancement du jeu")
    ; /ErrorStdOut, PREMIER argument de l'exe (place apres un autre, il serait
    ; ignore) : une erreur fatale AutoIt part sur la sortie standard au lieu
    ; d'une MsgBox.
    Local $sOutput = ""
    Local $iExitCode = Launcher_RunAndCapture('"' & $sExe & '" /ErrorStdOut', $sGameDir, @SW_SHOW, $LAUNCHER_OUTPUT_TAIL, $sOutput)
    If @error Then
        Log_Error("Lancement du jeu impossible")
        MsgBox(16, $LAUNCHER_TITLE, "Impossible de lancer le jeu.")
        Return
    EndIf
    If Not Launcher_IsCrash($iExitCode, $sOutput) Then
        Log_Info("Fin du jeu")
        Return
    EndIf

    Local $sMessage = BugReport_SanitizePaths(Launcher_GetCrashMessage($sOutput), @UserProfileDir)
    Log_Error("Le jeu a plante (" & Launcher_DescribeExitCode($iExitCode) & ")" & ($sMessage = "" ? "" : " : " & $sMessage))
    Launcher_ShowCrashWindow($sInstallDir, $sUserDir, $iExitCode, $sMessage)
EndFunc

; --- Crash du jeu (issue #1095) --------------------------------------------------------

; Fenetre « Le jeu a planté » : message capte, sauvegarde a joindre ou non,
; [Créer un rapport] / [Fermer].
Func Launcher_ShowCrashWindow($sInstallDir, $sUserDir, $iExitCode, $sMessage)
    Local $sShown = $sMessage
    If $sShown = "" Then $sShown = "Le jeu s'est arrêté brutalement (" & Launcher_DescribeExitCode($iExitCode) & ")."

    Local $hGui = GUICreate($LAUNCHER_TITLE, 480, 330)
    GUICtrlCreateLabel("Le jeu a planté." & @CRLF & "Un rapport aide à corriger le problème : il contient le message " & _
            "ci-dessous et le journal du jeu.", 16, 14, 448, 46)
    GUICtrlCreateEdit(StringRegExpReplace($sShown, "\r?\n", @CRLF), 16, 66, 448, 150, _
            BitOR($ES_READONLY, $ES_MULTILINE, $WS_VSCROLL, $ES_AUTOVSCROLL))
    Local $idSave = GUICtrlCreateCheckbox("Joindre ma sauvegarde (aide à reproduire le problème)", 16, 228, 448, 20)
    Local $idReport = GUICtrlCreateButton("Créer un rapport", 208, 282, 136, 30, $BS_DEFPUSHBUTTON)
    Local $idClose = GUICtrlCreateButton("Fermer", 352, 282, 112, 30)
    GUISetState(@SW_SHOW, $hGui)
    GUICtrlSetState($idReport, $GUI_FOCUS)

    Local $bReport = False
    Local $bIncludeSave = False
    While 1
        Switch GUIGetMsg()
            Case $idReport
                $bReport = True
                $bIncludeSave = (BitAND(GUICtrlRead($idSave), $GUI_CHECKED) = $GUI_CHECKED)
                ExitLoop
            Case $idClose, $GUI_EVENT_CLOSE
                ExitLoop
        EndSwitch
    WEnd
    GUIDelete($hGui)
    If $bReport Then Launcher_CreateCrashReport($sInstallDir, $sUserDir, $iExitCode, $sMessage, $bIncludeSave)
EndFunc

; Rapport de crash : report.json, journaux du jeu et du launcher, sauvegarde si
; le joueur l'accepte (fichier WAL compris : apres un crash, il peut contenir les
; dernieres ecritures). Puis consigne d'envoi et ouverture du dossier.
Func Launcher_CreateCrashReport($sInstallDir, $sUserDir, $iExitCode, $sMessage, $bIncludeSave)
    Local $aInfo = BugReport_NewInfo($BUGREPORT_TYPE_CRASH, Launcher_GetInstalledGameVersion($sInstallDir), Launcher_GetOwnVersion())
    If $iExitCode <> $LAUNCHER_EXIT_CODE_UNKNOWN Then $aInfo[$BUGREPORT_EXIT_CODE] = $iExitCode
    $aInfo[$BUGREPORT_MESSAGE] = $sMessage

    Local $sLogDir = $sUserDir & "\" & $GAME_LOGS_DIR_NAME
    Local $sSave = $sUserDir & "\" & $GAME_SAVE_FILE_NAME
    $aInfo[$BUGREPORT_SAVE_INCLUDED] = ($bIncludeSave And FileExists($sSave) = 1)
    Local $aFiles[($aInfo[$BUGREPORT_SAVE_INCLUDED] ? 5 : 3)]
    $aFiles[0] = $sLogDir & "\" & $LOG_FILE_NAME
    $aFiles[1] = $sLogDir & "\" & Log_GetArchiveName($LOG_FILE_NAME)
    $aFiles[2] = $sLogDir & "\" & $LAUNCHER_LOG_FILE_NAME
    If $aInfo[$BUGREPORT_SAVE_INCLUDED] Then
        $aFiles[3] = $sSave
        $aFiles[4] = $sSave & "-wal"
    EndIf

    Local $sZip = BugReport_Create($sUserDir & "\" & $GAME_REPORTS_DIR_NAME, $aInfo, $aFiles)
    If $sZip = "" Then
        Log_Error("Rapport de crash non cree")
        MsgBox(16, $LAUNCHER_TITLE, "Le rapport n'a pas pu être créé.")
        Return
    EndIf
    Log_Info("Rapport de crash cree : " & Log_FileName($sZip) & " (" & StringReplace($aInfo[$BUGREPORT_FILES], "|", ", ") & ")")
    MsgBox(64, $LAUNCHER_TITLE, "Rapport créé : " & Log_FileName($sZip) & @CRLF & @CRLF & _
            "Le dossier des rapports va s'ouvrir : envoyez ce fichier à l'auteur du jeu, avec quelques mots " & _
            "sur ce que vous faisiez au moment du plantage.")
    Run('explorer.exe /select,"' & $sZip & '"')
EndFunc
