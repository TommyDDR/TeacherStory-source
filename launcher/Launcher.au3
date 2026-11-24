#NoTrayIcon
#include <GUIConstantsEx.au3>
#include <ButtonConstants.au3>
#include <ProgressConstants.au3>
#include <EditConstants.au3>
#include <WindowsConstants.au3>
#include <StaticConstants.au3>
#include "LauncherCore.au3"
#include "LauncherTexts.au3"
#include "LauncherLayout.au3"
#include "..\src\Locale.au3"
#include "..\src\engine\GamePaths.au3"
#include "..\src\BugReport.au3"
#include "..\src\BugReportUpload.au3"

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
;      non nul), propose d'envoyer un rapport (issues #1095, #1097) : zip dans
;      reports\ des donnees du joueur, envoye en ligne ; s'il ne part pas, le
;      joueur peut reessayer, et a defaut il reste dans reports\ et le dossier
;      s'ouvre.
;
; Tout echec de mise a jour laisse la version installee intacte, et le joueur
; choisit de reessayer ou de jouer avec elle. Les etapes 1 a 3 sont reservees a un
; seul launcher a la fois (issue #1469) : un second passe la main au premier.
; Journal : launcher.log, a cote de game.log.
;
; Tests contre un serveur ou un fichier local : launcher.ini a cote de l'exe
; ([update] manifest_url=...) ou argument /manifest <url ou fichier>. Une adresse
; surchargee autorise aussi http://localhost et les chemins locaux ; l'adresse
; par defaut n'accepte que HTTPS.
;
; Textes dans la langue du joueur (issue #1467) : /lang, sinon celle choisie en
; jeu (copiee dans settings.ini), sinon celle de Windows. Ils sont embarques
; (LauncherTexts.au3) et non lus dans game\lang : le launcher doit fonctionner
; meme si game\ est absent ou abime. Les journaux restent en francais.

Opt("MustDeclareVars", 1)

Global Const $LAUNCHER_TITLE = "Teacher Story"
Global Const $LAUNCHER_MANIFEST_TIMEOUT_MS = 3000
Global Const $LAUNCHER_OUTPUT_TAIL = 65536
Global Const $LAUNCHER_MARGIN = 16
Global Const $LAUNCHER_BUTTON_HEIGHT = 30
Global Const $LAUNCHER_BUTTON_GAP = 8

Global $g_hLauncherGui = 0
Global $g_idLauncherStatus = 0
Global $g_idLauncherProgress = 0
Global $g_idLauncherCancel = 0
Global $g_iLauncherExpectedSize = 0
Global $g_hLauncherLock = 0
; Bouton qui annule l'envoi en cours d'un rapport.
Global $g_idLauncherSendCancel = 0
Global $g_sLauncherLocale = $L10N_DEFAULT_LOCALE

Launcher_Main()
Exit

Func Launcher_Main()
    Local $sInstallDir = @ScriptDir
    Local $sUserDir = Game_ResolveUserDataDir(True, $sInstallDir, @LocalAppDataDir)
    DirCreate($sUserDir)
    Log_Open($sUserDir & "\" & $GAME_LOGS_DIR_NAME, $GAME_LAUNCHER_LOG_FILE_NAME)
    $g_sLauncherLocale = L10n_ResolveEarlyLocale($sUserDir & "\" & $GAME_SETTINGS_FILE_NAME)
    LauncherTexts_Init($g_sLauncherLocale)
    Local $sInstalled = Launcher_GetInstalledGameVersion($sInstallDir)
    Log_Info("Launcher " & Launcher_GetOwnVersion() & ", jeu installe : " & ($sInstalled = "" ? "absent" : $sInstalled) & _
            ", langue : " & $g_sLauncherLocale)
    If Not Launcher_AcquireLock($sInstallDir, $g_hLauncherLock) Then
        ; L'autre lancera le jeu : sa fenetre, s'il en a une, passe devant.
        Log_Info("Un autre launcher est deja ouvert : arret")
        WinActivate("[REGEXPTITLE:^" & $LAUNCHER_TITLE & "$; CLASS:AutoIt v3 GUI]")
        Log_Close()
        Return
    EndIf
    Launcher_CleanupLeftovers($sInstallDir, @ScriptFullPath)

    Launcher_CheckForUpdate($sInstallDir, $sUserDir)
    Launcher_ReleaseLock($g_hLauncherLock)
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
    If Not Launcher_ParseManifest($sJson, $aManifest, $g_sLauncherLocale) Then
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
    Local Const $iWidth = 460, $iNotesHeight = 184
    Local $iInner = $iWidth - 2 * $LAUNCHER_MARGIN
    Local $sHeader = LauncherTexts_Get("Launcher_UpdateAvailable", "version", $aManifest[$MANIFEST_VERSION]) & _
            ($sInstalled = "" ? "" : @CRLF & LauncherTexts_Get("Launcher_InstalledVersion", "version", $sInstalled))
    Local $iHeaderHeight = LauncherLayout_GetTextHeight($sHeader, $iInner)
    Local $iNotesY = $LAUNCHER_MARGIN + $iHeaderHeight + 8
    Local $iButtonsY = $iNotesY + $iNotesHeight + 14

    Local $hGui = Launcher_CreateWindow($iWidth, $iButtonsY + $LAUNCHER_BUTTON_HEIGHT + $LAUNCHER_MARGIN)
    GUICtrlCreateLabel($sHeader, $LAUNCHER_MARGIN, $LAUNCHER_MARGIN, $iInner, $iHeaderHeight)
    Local $sNotes = $aManifest[$MANIFEST_NOTES]
    If $sNotes = "" Then $sNotes = LauncherTexts_Get("Launcher_NoNotes")
    GUICtrlCreateEdit(StringReplace(StringReplace($sNotes, @CRLF, @LF), @LF, @CRLF), $LAUNCHER_MARGIN, $iNotesY, $iInner, $iNotesHeight, _
            BitOR($ES_READONLY, $ES_MULTILINE, $WS_VSCROLL, $ES_AUTOVSCROLL))
    Local $iRight = $iWidth - $LAUNCHER_MARGIN
    Local $idLater = Launcher_AddButton(LauncherTexts_Get("Launcher_Later"), $iRight, $iButtonsY)
    Local $idUpdate = Launcher_AddButton(LauncherTexts_Get("Launcher_Update"), $iRight, $iButtonsY, $BS_DEFPUSHBUTTON)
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

; Mise a jour, reprise tant que le joueur choisit de reessayer.
Func Launcher_RunUpdate($sInstallDir, $sUserDir, ByRef $aManifest)
    If Not Launcher_IsDirWritable($sInstallDir) Then
        Log_Warn("Dossier d'installation non modifiable : mise a jour impossible")
        Local $sText = LauncherTexts_Get("Launcher_FolderNotWritable")
        If Launcher_GetInstalledGameVersion($sInstallDir) <> "" Then $sText &= @CRLF & @CRLF & LauncherTexts_Get("Launcher_InstalledWillStart")
        MsgBox(48, $LAUNCHER_TITLE, $sText)
        Return
    EndIf

    While 1
        Local $sFailure = Launcher_TryUpdate($sInstallDir, $sUserDir, $aManifest)
        Local $bCancelled = (@error <> 0)
        If $bCancelled Or $sFailure = "" Then Return
        If Not Launcher_AskRetry($sFailure, Launcher_GetInstalledGameVersion($sInstallDir) <> "") Then Return
        Log_Info("Mise a jour relancee par le joueur")
    WEnd
EndFunc

; Un essai de mise a jour. "" si elle est faite (le launcher se relance s'il a ete
; remplace), sinon le texte de l'echec pour le joueur ; @error = 1 si le joueur a
; annule.
Func Launcher_TryUpdate($sInstallDir, $sUserDir, ByRef $aManifest)
    Local $sVersion = $aManifest[$MANIFEST_VERSION]
    If ProcessExists($LAUNCHER_GAME_EXE) Then
        Log_Warn("Jeu deja en cours d'execution : mise a jour impossible")
        Return LauncherTexts_Get("Launcher_GameRunning")
    EndIf

    Local $sUpdateDir = $sUserDir & "\update"
    DirCreate($sUpdateDir)
    Local $sZip = $sUpdateDir & "\TeacherStory-" & $sVersion & ".zip"
    Local $sStaging = $sInstallDir & "\" & $LAUNCHER_STAGING_DIR
    ; Reste d'un launcher tue pendant un telechargement.
    FileDelete($sUpdateDir & "\TeacherStory-*.zip")

    Local $iMissingMb = Launcher_GetMissingSpaceMb($aManifest[$MANIFEST_SIZE], $sUpdateDir, $sInstallDir)
    If $iMissingMb > 0 Then
        Log_Error("Espace disque insuffisant : il manque " & $iMissingMb & " Mo")
        Return LauncherTexts_Get("Launcher_NotEnoughSpace", "size", $iMissingMb)
    EndIf

    $g_iLauncherExpectedSize = $aManifest[$MANIFEST_SIZE]
    Launcher_ShowProgress(LauncherTexts_Get("Launcher_Downloading", "version", $sVersion))
    Log_Info("Telechargement de " & Log_FileName($aManifest[$MANIFEST_URL]))
    If Not Launcher_DownloadWithRetries($aManifest[$MANIFEST_URL], $sZip, $LAUNCHER_DOWNLOAD_ATTEMPTS, $LAUNCHER_DOWNLOAD_RETRY_MS, _
            $LAUNCHER_DOWNLOAD_STALL_MS, "Launcher_OnDownloadProgress", "Launcher_OnDownloadAttempt") Then
        If @error = $LAUNCHER_DOWNLOAD_ERR_CANCELLED Then
            Launcher_DiscardUpdate($sZip, $sStaging)
            Return SetError(1, 0, "")
        EndIf
        Return Launcher_UpdateFailed("Launcher_FailDownload", $sZip, $sStaging)
    EndIf

    Launcher_SetStatus(LauncherTexts_Get("Launcher_Verifying"), -1)
    If Not Launcher_VerifyPackage($sZip, $aManifest[$MANIFEST_SIZE], $aManifest[$MANIFEST_SHA256]) Then
        Return Launcher_UpdateFailed("Launcher_FailVerify", $sZip, $sStaging)
    EndIf

    Launcher_SetStatus(LauncherTexts_Get("Launcher_Installing"), -1)
    If Not Launcher_ExtractPackage($sZip, $sStaging) Then
        Return Launcher_UpdateFailed("Launcher_FailExtract", $sZip, $sStaging)
    EndIf
    If Not Launcher_ApplyUpdate($sInstallDir, $sStaging) Then
        ; Jeu precedent deja renomme et non remis : seconde chance immediate.
        Launcher_RestoreInterruptedUpdate($sInstallDir)
        Return Launcher_UpdateFailed("Launcher_FailReplace", $sZip, $sStaging)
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
    Launcher_DiscardUpdate($sZip, $sStaging)

    If $bRelaunch Then
        Log_Info("Launcher mis a jour : relance")
        Log_Close()
        ; Verrou rendu avant : le nouveau launcher le prend aussitot.
        Launcher_ReleaseLock($g_hLauncherLock)
        Run('"' & @ScriptFullPath & '" ' & $CmdLineRaw, $sInstallDir)
        Exit
    EndIf
    Return ""
EndFunc

; Fichiers de travail supprimes, fenetre de progression fermee.
Func Launcher_DiscardUpdate($sZip, $sStaging)
    DirRemove($sStaging, 1)
    FileDelete($sZip)
    Launcher_HideProgress()
EndFunc

; Echec d'un essai : travail supprime, texte pour le joueur. $sReasonKey : cle du
; texte de la raison.
Func Launcher_UpdateFailed($sReasonKey, $sZip, $sStaging)
    Log_Error("Mise a jour en echec : " & LauncherTexts_GetReference($sReasonKey))
    Launcher_DiscardUpdate($sZip, $sStaging)
    Return LauncherTexts_Get("Launcher_UpdateFailed", "reason", LauncherTexts_Get($sReasonKey))
EndFunc

; Fenetre d'echec : True pour reessayer, False pour jouer avec la version
; installee (ou fermer, s'il n'y en a pas).
Func Launcher_AskRetry($sFailure, $bInstalled)
    Local Const $iWidth = 420
    Local $iInner = $iWidth - 2 * $LAUNCHER_MARGIN
    Local $iTextHeight = LauncherLayout_GetTextHeight($sFailure, $iInner)
    Local $iButtonsY = $LAUNCHER_MARGIN + $iTextHeight + 22
    Local $hGui = Launcher_CreateWindow($iWidth, $iButtonsY + $LAUNCHER_BUTTON_HEIGHT + $LAUNCHER_MARGIN)
    GUICtrlCreateLabel($sFailure, $LAUNCHER_MARGIN, $LAUNCHER_MARGIN, $iInner, $iTextHeight)
    Local $iRight = $iWidth - $LAUNCHER_MARGIN
    Local $idPlay = Launcher_AddButton(LauncherTexts_Get($bInstalled ? "Launcher_Play" : "Launcher_Close"), $iRight, $iButtonsY)
    Local $idRetry = Launcher_AddButton(LauncherTexts_Get("BugReport_Retry"), $iRight, $iButtonsY, $BS_DEFPUSHBUTTON)
    GUISetState(@SW_SHOW, $hGui)
    GUICtrlSetState($idRetry, $GUI_FOCUS)

    Local $bRetry = False
    While 1
        Switch GUIGetMsg()
            Case $idRetry
                $bRetry = True
                ExitLoop
            Case $idPlay, $GUI_EVENT_CLOSE
                ExitLoop
        EndSwitch
    WEnd
    GUIDelete($hGui)
    Return $bRetry
EndFunc

; --- Fenetres ------------------------------------------------------------------------

; Fenetre du launcher, dans la police des mesures de LauncherLayout.au3.
Func Launcher_CreateWindow($iWidth, $iHeight)
    Local $hGui = GUICreate($LAUNCHER_TITLE, $iWidth, $iHeight)
    GUISetFont($LAUNCHER_FONT_SIZE, 400, 0, $LAUNCHER_FONT_NAME, $hGui)
    Return $hGui
EndFunc

; Bouton a la largeur de son texte, cale a droite sur $iRight, qui passe a la
; place du bouton suivant (a sa gauche). $sOtherText : autre texte qu'il prendra,
; pour qui il doit aussi etre assez large.
Func Launcher_AddButton($sText, ByRef $iRight, $iY, $iStyle = -1, $sOtherText = "")
    Local $iWidth = LauncherLayout_GetButtonWidth($sText)
    If $sOtherText <> "" Then
        Local $iOtherWidth = LauncherLayout_GetButtonWidth($sOtherText)
        If $iOtherWidth > $iWidth Then $iWidth = $iOtherWidth
    EndIf
    Local $idButton = GUICtrlCreateButton($sText, $iRight - $iWidth, $iY, $iWidth, $LAUNCHER_BUTTON_HEIGHT, $iStyle)
    $iRight -= $iWidth + $LAUNCHER_BUTTON_GAP
    Return $idButton
EndFunc

; --- Fenetre de progression ------------------------------------------------------

Func Launcher_ShowProgress($sStatus)
    $g_hLauncherGui = Launcher_CreateWindow(420, 130)
    $g_idLauncherStatus = GUICtrlCreateLabel($sStatus, 16, 16, 388, 20)
    $g_idLauncherProgress = GUICtrlCreateProgress(16, 44, 388, 20)
    Local $iRight = 420 - $LAUNCHER_MARGIN
    $g_idLauncherCancel = Launcher_AddButton(LauncherTexts_Get("BugReport_Cancel"), $iRight, 82)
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

; Rappel de Launcher_DownloadWithRetries, avant chaque nouvel essai.
Func Launcher_OnDownloadAttempt($iAttempt, $iAttempts)
    Launcher_SetStatus(LauncherTexts_Get("Launcher_DownloadRetry", "attempt", $iAttempt & "/" & $iAttempts), 0)
EndFunc

; --- Lancement du jeu --------------------------------------------------------------

Func Launcher_StartGame($sInstallDir, $sUserDir)
    Local $sGameDir = $sInstallDir & "\" & $LAUNCHER_GAME_DIR
    Local $sExe = $sGameDir & "\" & $LAUNCHER_GAME_EXE
    If Not FileExists($sExe) Then
        Log_Error("Jeu introuvable : " & $LAUNCHER_GAME_DIR & "\" & $LAUNCHER_GAME_EXE)
        MsgBox(16, $LAUNCHER_TITLE, LauncherTexts_Get("Launcher_GameMissing"))
        Return
    EndIf

    Log_Info("Lancement du jeu")
    ; /ErrorStdOut, PREMIER argument de l'exe (place apres un autre, il serait
    ; ignore) : une erreur fatale AutoIt part sur la sortie standard au lieu
    ; d'une MsgBox.
    Local $sOutput = ""
    Local $sLang = L10n_GetCommandLineLocale()
    Local $iExitCode = Launcher_RunAndCapture('"' & $sExe & '" /ErrorStdOut' & ($sLang = "" ? "" : " /lang " & $sLang), $sGameDir, @SW_SHOW, $LAUNCHER_OUTPUT_TAIL, $sOutput)
    If @error Then
        Log_Error("Lancement du jeu impossible")
        MsgBox(16, $LAUNCHER_TITLE, LauncherTexts_Get("Launcher_CannotStart"))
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

; Fenetre « Le jeu a planté » : message capte, ce que faisait le joueur et son
; contact (facultatifs), sauvegarde a joindre ou non, [Envoyer le rapport] /
; [Fermer]. Le rapport est cree et envoye fenetre ouverte (« Envoi en
; cours... », annulable) ; en echec, la fenetre reste et propose de reessayer.
Func Launcher_ShowCrashWindow($sInstallDir, $sUserDir, $iExitCode, $sMessage)
    Local $sShown = $sMessage
    If $sShown = "" Then $sShown = LauncherTexts_Get("Launcher_CrashNoMessage", "code", Launcher_GetExitCodeText($iExitCode))

    Local Const $iWidth = 480, $iX = $LAUNCHER_MARGIN
    Local $iInner = $iWidth - 2 * $iX
    Local $sIntro = LauncherTexts_Get("Launcher_CrashTitle") & @CRLF & LauncherTexts_Get("Launcher_CrashIntro")
    Local $sDescriptionLabel = LauncherTexts_Get("Launcher_CrashDescription")
    Local $sContactLabel = LauncherTexts_Get("BugReport_ContactLabel")
    Local $iIntroHeight = LauncherLayout_GetTextHeight($sIntro, $iInner)
    Local $iDescriptionLabelHeight = LauncherLayout_GetTextHeight($sDescriptionLabel, $iInner)
    Local $iContactLabelHeight = LauncherLayout_GetTextHeight($sContactLabel, $iInner)
    ; Ordonnees de haut en bas : chaque hauteur de texte depend de la langue.
    Local $iMessageY = $LAUNCHER_MARGIN + $iIntroHeight + 8
    Local $iDescriptionLabelY = $iMessageY + 110 + 12
    Local $iDescriptionY = $iDescriptionLabelY + $iDescriptionLabelHeight + 2
    Local $iContactLabelY = $iDescriptionY + 70 + 10
    Local $iContactY = $iContactLabelY + $iContactLabelHeight + 2
    Local $iSaveY = $iContactY + 24 + 10
    ; Etat de l'envoi, sur toute la largeur : la raison d'un echec peut etre longue.
    Local $iStatusY = $iSaveY + 20 + 10
    Local $iStatusHeight = Launcher_GetStatusHeight($iInner)
    Local $iButtonsY = $iStatusY + $iStatusHeight + 8

    Local $hGui = Launcher_CreateWindow($iWidth, $iButtonsY + $LAUNCHER_BUTTON_HEIGHT + $LAUNCHER_MARGIN)
    GUICtrlCreateLabel($sIntro, $iX, $LAUNCHER_MARGIN, $iInner, $iIntroHeight)
    GUICtrlCreateEdit(StringRegExpReplace($sShown, "\r?\n", @CRLF), $iX, $iMessageY, $iInner, 110, _
            BitOR($ES_READONLY, $ES_MULTILINE, $WS_VSCROLL, $ES_AUTOVSCROLL))
    GUICtrlCreateLabel($sDescriptionLabel, $iX, $iDescriptionLabelY, $iInner, $iDescriptionLabelHeight)
    Local $idDescription = GUICtrlCreateEdit("", $iX, $iDescriptionY, $iInner, 70, BitOR($ES_MULTILINE, $ES_WANTRETURN, $WS_VSCROLL, $ES_AUTOVSCROLL))
    GUICtrlCreateLabel($sContactLabel, $iX, $iContactLabelY, $iInner, $iContactLabelHeight)
    Local $idContact = GUICtrlCreateInput("", $iX, $iContactY, $iInner, 24)
    Local $idSave = GUICtrlCreateCheckbox(LauncherTexts_Get("BugReport_IncludeSave"), $iX, $iSaveY, $iInner, 20)
    Local $idStatus = GUICtrlCreateLabel("", $iX, $iStatusY, $iInner, $iStatusHeight)
    Local $iRight = $iWidth - $iX
    ; Boutons larges assez pour leurs deux textes (Fermer / Annuler, Envoyer / Reessayer).
    Local $idClose = Launcher_AddButton(LauncherTexts_Get("Launcher_Close"), $iRight, $iButtonsY, -1, LauncherTexts_Get("BugReport_Cancel"))
    Local $idSend = Launcher_AddButton(LauncherTexts_Get("BugReport_Send"), $iRight, $iButtonsY, $BS_DEFPUSHBUTTON, LauncherTexts_Get("BugReport_Retry"))
    GUISetState(@SW_SHOW, $hGui)
    GUICtrlSetState($idSend, $GUI_FOCUS)

    Local $aFields[4] = [$idDescription, $idContact, $idSave, $idSend]
    Local $sZip = ""
    Local $iUpload = $BUGREPORTUPLOAD_CANCELLED
    Local $sRef = ""
    While 1
        Switch GUIGetMsg()
            Case $idSend
                Local $bIncludeSave = (BitAND(GUICtrlRead($idSave), $GUI_CHECKED) = $GUI_CHECKED)
                Local $sDescription = StringStripWS(GUICtrlRead($idDescription), 3)
                Local $sContact = StringStripWS(GUICtrlRead($idContact), 3)
                Launcher_SetControlsState($aFields, $GUI_DISABLE)
                GUICtrlSetData($idClose, LauncherTexts_Get("BugReport_Cancel"))
                GUICtrlSetData($idStatus, LauncherTexts_Get("BugReport_Sending"))
                $g_idLauncherSendCancel = $idClose
                Local $sPreviousZip = $sZip
                Local $bCreated = False
                While 1
                    Local $sNewZip = Launcher_CreateCrashReport($sInstallDir, $sUserDir, $iExitCode, $sMessage, $sDescription, $sContact, $bIncludeSave)
                    $bCreated = ($sNewZip <> "")
                    If Not $bCreated Then ExitLoop
                    ; Le rapport d'un essai precedent ne sert plus.
                    If $sPreviousZip <> "" Then FileDelete($sPreviousZip)
                    $sZip = $sNewZip
                    $sPreviousZip = $sZip
                    $iUpload = Launcher_SendReport($sZip, $sUserDir, $sRef)
                    If $iUpload <> $BUGREPORTUPLOAD_TOO_LARGE Or Not $bIncludeSave Then ExitLoop
                    ; 4 + 32 = question Oui / Non ; 6 = Oui.
                    If MsgBox(4 + 32, $LAUNCHER_TITLE, LauncherTexts_Get("BugReport_TooLargeWithoutSave"), 0, $hGui) <> 6 Then ExitLoop
                    $bIncludeSave = False
                    GUICtrlSetState($idSave, $GUI_UNCHECKED)
                WEnd
                If $bCreated And $iUpload = $BUGREPORTUPLOAD_SENT Then ExitLoop
                ; Echec : la fenetre reste, texte saisi compris.
                GUICtrlSetData($idStatus, LauncherTexts_Get($bCreated ? BugReportUpload_GetFailureKey($iUpload) : "BugReport_Failed"))
                GUICtrlSetData($idSend, LauncherTexts_Get("BugReport_Retry"))
                GUICtrlSetData($idClose, LauncherTexts_Get("Launcher_Close"))
                Launcher_SetControlsState($aFields, $GUI_ENABLE)
            Case $idClose, $GUI_EVENT_CLOSE
                ExitLoop
        EndSwitch
    WEnd
    GUIDelete($hGui)
    If $sZip <> "" Then Launcher_ShowReportOutcome($sZip, $iUpload, $sRef)
EndFunc

Func Launcher_SetControlsState(ByRef $aControls, $iState)
    For $i = 0 To UBound($aControls) - 1
        GUICtrlSetState($aControls[$i], $iState)
    Next
EndFunc

; Hauteur de l'etat d'un envoi : celle du plus long de ses textes.
Func Launcher_GetStatusHeight($iWidth)
    Local $iMax = LauncherLayout_GetTextHeight(LauncherTexts_Get("BugReport_Failed"), $iWidth)
    For $iResult = $BUGREPORTUPLOAD_FAILED To $BUGREPORTUPLOAD_CANCELLED
        Local $iHeight = LauncherLayout_GetTextHeight(LauncherTexts_Get(BugReportUpload_GetFailureKey($iResult)), $iWidth)
        If $iHeight > $iMax Then $iMax = $iHeight
    Next
    Return $iMax
EndFunc

; Rappel de BugReportUpload_Send : False si le joueur annule l'envoi.
Func Launcher_OnUploadWait()
    Switch GUIGetMsg()
        Case $g_idLauncherSendCancel, $GUI_EVENT_CLOSE
            Return False
    EndSwitch
    Return True
EndFunc

; Fin de la fenetre de crash, pour un rapport cree. Envoye ou envoi annule : le
; zip local est supprime (il peut contenir la sauvegarde). Sinon il reste dans
; reports\, dont le dossier s'ouvre.
Func Launcher_ShowReportOutcome($sZip, $iUpload, $sRef)
    If $iUpload = $BUGREPORTUPLOAD_CANCELLED Then
        FileDelete($sZip)
        Return
    EndIf
    If $iUpload = $BUGREPORTUPLOAD_SENT Then
        FileDelete($sZip)
        MsgBox(64, $LAUNCHER_TITLE, LauncherTexts_Get("BugReport_Sent") & @CRLF & @CRLF & LauncherTexts_Get("BugReport_SentRef", "ref", $sRef))
        Return
    EndIf
    MsgBox(48, $LAUNCHER_TITLE, LauncherTexts_Get("BugReport_KeptLocally", "file", Log_FileName($sZip)))
    Run('explorer.exe /select,"' & $sZip & '"')
EndFunc

; Code de sortie pour le joueur (Launcher_DescribeExitCode : pour les journaux).
Func Launcher_GetExitCodeText($iExitCode)
    If $iExitCode = $LAUNCHER_EXIT_CODE_UNKNOWN Then Return LauncherTexts_Get("Launcher_ExitCodeUnknown")
    Return LauncherTexts_Get("Launcher_ExitCode", "code", Launcher_FormatExitCode($iExitCode))
EndFunc

; Envoi en ligne du zip (BugReportUpload.au3). Renvoie l'issue de l'envoi
; ($BUGREPORTUPLOAD_*), $sRef la reference du rapport.
Func Launcher_SendReport($sZip, $sUserDir, ByRef $sRef)
    Local $iUpload = BugReportUpload_Send($sZip, "TeacherStory/" & Launcher_GetOwnVersion() & " (launcher)", $sRef, "Launcher_OnUploadWait")
    If $iUpload = $BUGREPORTUPLOAD_SENT Then
        Log_Info("Rapport envoye" & ($sRef = "" ? "" : ", reference " & $sRef))
    Else
        Log_Warn("Envoi du rapport en echec (" & BugReportUpload_DescribeFailure($iUpload, $g_aBugReportUploadTrace) & ") : garde dans " & $GAME_REPORTS_DIR_NAME)
        ; Le zip date d'avant l'envoi : son journal recoit la ligne de l'echec.
        If $iUpload <> $BUGREPORTUPLOAD_CANCELLED And Not BugReport_RefreshFile($sZip, $sUserDir & "\" & $GAME_LOGS_DIR_NAME & "\" & $GAME_LAUNCHER_LOG_FILE_NAME) Then
            Log_Warn("Journal du rapport garde non mis a jour")
        EndIf
    EndIf
    Return $iUpload
EndFunc

; Rapport de crash : report.json, journaux du jeu et du launcher, sauvegarde si
; le joueur l'accepte (fichier WAL compris : apres un crash, il peut contenir les
; dernieres ecritures). Renvoie le chemin du zip, "" en cas d'echec.
Func Launcher_CreateCrashReport($sInstallDir, $sUserDir, $iExitCode, $sMessage, $sDescription, $sContact, $bIncludeSave)
    Local $aInfo = BugReport_NewInfo($BUGREPORT_TYPE_CRASH, Launcher_GetInstalledGameVersion($sInstallDir), Launcher_GetOwnVersion())
    $aInfo[$BUGREPORT_LANGUAGE] = $g_sLauncherLocale
    If $iExitCode <> $LAUNCHER_EXIT_CODE_UNKNOWN Then $aInfo[$BUGREPORT_EXIT_CODE] = $iExitCode
    $aInfo[$BUGREPORT_MESSAGE] = $sMessage
    $aInfo[$BUGREPORT_DESCRIPTION] = $sDescription
    $aInfo[$BUGREPORT_CONTACT] = $sContact

    Local $sLogDir = $sUserDir & "\" & $GAME_LOGS_DIR_NAME
    Local $sSave = $sUserDir & "\" & $GAME_SAVE_FILE_NAME
    $aInfo[$BUGREPORT_SAVE_INCLUDED] = ($bIncludeSave And FileExists($sSave) = 1)
    Local $aFiles[($aInfo[$BUGREPORT_SAVE_INCLUDED] ? 5 : 3)]
    $aFiles[0] = $sLogDir & "\" & $LOG_FILE_NAME
    $aFiles[1] = $sLogDir & "\" & Log_GetArchiveName($LOG_FILE_NAME)
    $aFiles[2] = $sLogDir & "\" & $GAME_LAUNCHER_LOG_FILE_NAME
    If $aInfo[$BUGREPORT_SAVE_INCLUDED] Then
        $aFiles[3] = $sSave
        $aFiles[4] = $sSave & "-wal"
    EndIf

    Local $sZip = BugReport_Create($sUserDir & "\" & $GAME_REPORTS_DIR_NAME, $aInfo, $aFiles)
    If $sZip = "" Then
        Log_Error("Rapport de crash non cree")
        Return ""
    EndIf
    Log_Info("Rapport de crash cree : " & Log_FileName($sZip) & " (" & StringReplace($aInfo[$BUGREPORT_FILES], "|", ", ") & ")")
    Return $sZip
EndFunc
