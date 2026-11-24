#include-once
#include <ButtonConstants.au3>
#include <EditConstants.au3>
#include <StaticConstants.au3>
#include "BugReport.au3"
#include "BugReportCapture.au3"
#include "BugReportUpload.au3"

; Signalement de bug par le joueur (issue #1096).
;
; F12, ou le bouton « Signaler un bug » a gauche des boutons de volume :
;   1. image du backbuffer en PNG, AVANT d'ouvrir la fenetre : la derniere frame
;      presentee, rien d'autre de l'ecran du joueur (BugReportCapture.au3) ;
;   2. releve de l'etat du jeu au meme moment : scene, ecran, mission, cours,
;      tour, FPS ;
;   3. fenetre AutoIt native : description obligatoire, contact facultatif,
;      sauvegarde a joindre ou non, liste de ce qui sera envoye ;
;   4. « Envoyer le rapport » : zip de type "player" dans reports\ (format :
;      BugReport.au3), envoye en ligne (BugReportUpload.au3, issue #1097).
;      L'envoi s'annule ; en echec, la fenetre reste et propose de reessayer
;      (issue #1469). Envoye ou annule : le zip local est supprime. Sinon, a la
;      fermeture, il reste dans reports\, le dossier s'ouvre et le joueur peut
;      l'envoyer lui-meme.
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
Global Const $BUGREPORTUI_HEIGHT = 510
; Habillage aux couleurs de l'UI hors jeu : texture de fond, feuille de papier
; en retrait de $BUGREPORTUI_PAPER_MARGIN, contenu en retrait de
; $BUGREPORTUI_CONTENT_X, police Arial comme les textes hors jeu.
Global Const $BUGREPORTUI_PAPER_MARGIN = 10
Global Const $BUGREPORTUI_CONTENT_X = 26
Global Const $BUGREPORTUI_CONTENT_W = $BUGREPORTUI_WIDTH - 2 * $BUGREPORTUI_CONTENT_X
Global Const $BUGREPORTUI_FONT = "Arial"

; Fenetre ouverte et bouton qui annule l'envoi en cours (BugReportUi_OnUploadWait).
Global $g_hBugReportUiDialog = 0
Global $g_idBugReportUiCancel = 0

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
    $aInfo[$BUGREPORT_LANGUAGE] = L10n_Locale()
    BugReportUi_FillGameContext($aInfo)
    Log_Info("Signalement de bug ouvert : " & $aInfo[$BUGREPORT_SCENE] & _
            ($aInfo[$BUGREPORT_SCREEN] = "" ? "" : ", ecran " & $aInfo[$BUGREPORT_SCREEN]))

    Sound_SuspendForModal()
    ; La boucle de la fenetre lit ses evenements par GUIGetMsg, inactif en mode
    ; evenementiel (celui du jeu).
    Local $iEventMode = Opt("GUIOnEventMode", 0)
    Local $hGame = $g_tEngine[$ENGINE_GUI]

    Local $sZip = ""
    Local $iUpload = $BUGREPORTUPLOAD_CANCELLED
    Local $sRef = ""
    Local $bOpenFolder = False
    BugReportUi_RunDialog($hGame, $sStaging, $sScreenshot, $aInfo, $sZip, $iUpload, $sRef)
    If $sZip = "" Then
        Log_Info("Signalement de bug annule")
    ElseIf $iUpload = $BUGREPORTUPLOAD_SENT Then
        ; Envoye, le zip local ne sert plus (il peut contenir la sauvegarde).
        FileDelete($sZip)
        MsgBox(64, L10n_Get("BugReport_Title"), L10n_Get("BugReport_Sent") & _
                @CRLF & @CRLF & L10n_Get("BugReport_SentRef", __L10n_P("ref", $sRef)), 0, $hGame)
    ElseIf $iUpload = $BUGREPORTUPLOAD_CANCELLED Then
        FileDelete($sZip)
        Log_Info("Signalement de bug annule pendant l'envoi")
    Else
        MsgBox(48, L10n_Get("BugReport_Title"), L10n_Get("BugReport_KeptLocally", __L10n_P("file", Log_FileName($sZip))), 0, $hGame)
        $bOpenFolder = True
    EndIf

    Opt("GUIOnEventMode", $iEventMode)
    If $sStaging <> "" Then DirRemove($sStaging, 1)
    Sound_ResumeAfterModal()
    BugReportUi_ResumeGameClock()
    If $bOpenFolder Then
        Run('explorer.exe /select,"' & $sZip & '"')
    Else
        WinActivate($hGame)
    EndIf
EndFunc

; Rappel de BugReportUpload_Send : False si le joueur annule l'envoi.
Func BugReportUi_OnUploadWait()
    Local $aMsg = GUIGetMsg(1)
    If $aMsg[1] <> $g_hBugReportUiDialog Then Return True
    Switch $aMsg[0]
        Case $g_idBugReportUiCancel, $GUI_EVENT_CLOSE
            Return False
    EndSwitch
    Return True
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
    If RankingScreen_IsActive() Then Return "classement"
    If ForumScreen_IsActive() Then Return "forums"
    If SkillChoice_IsActive() Then Return "choix de competence"
    If MissionEnd_IsActive() Then Return "bilan"
    If Mission_ShouldChooseOffer() Then Return "choix de mission"
    Return ""
EndFunc

; Fenetre de saisie, modale sur celle du jeu. « Envoyer le rapport » : la
; description et le contact passent dans $aInfo, puis le rapport est cree et
; envoye SANS fermer la fenetre, qui affiche « Envoi en cours... » ; en echec,
; elle reste ouverte, saisie comprise, et propose de reessayer. Au retour : $sZip
; le dernier rapport cree ("" si aucun), $iUpload et $sRef l'issue de son envoi.
Func BugReportUi_RunDialog($hGame, $sStaging, $sScreenshot, ByRef $aInfo, ByRef $sZip, ByRef $iUpload, ByRef $sRef)
    Local $bHasScreenshot = ($sScreenshot <> "")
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
    GUISetBkColor(BugReportUi_ToRgb($COLOR_WHITE), $hDialog)
    GUISetFont(10, 400, 0, $BUGREPORTUI_FONT, $hDialog)

    ; Fond peint par GDI+ dans un controle image cree EN PREMIER et desactive :
    ; les controles suivants passent devant, et il ne prend aucun clic.
    Local $idBackground = GUICtrlCreatePic("", 0, 0, $BUGREPORTUI_WIDTH, $BUGREPORTUI_HEIGHT)
    GUICtrlSetState($idBackground, $GUI_DISABLE)
    Local $hBackground = BugReportUi_CreateBackground($BUGREPORTUI_WIDTH, $BUGREPORTUI_HEIGHT)
    If $hBackground <> 0 Then GUICtrlSendMsg($idBackground, $STM_SETIMAGE, $IMAGE_BITMAP, $hBackground)

    Local $iX0 = $BUGREPORTUI_CONTENT_X
    Local $iW0 = $BUGREPORTUI_CONTENT_W
    Local $idTitle = BugReportUi_CreateLabel(L10n_Get("BugReport_Title"), $iX0, 22, $iW0, 26, $COLOR_BRAND_ORANGE)
    GUICtrlSetFont($idTitle, 15, 700, 0, $BUGREPORTUI_FONT)
    BugReportUi_CreateLabel(L10n_Get("BugReport_DescriptionLabel"), $iX0, 56, $iW0, 34, $COLOR_BRAND_TEAL)
    Local $idDescription = GUICtrlCreateEdit("", $iX0, 92, $iW0, 120, BitOR($ES_MULTILINE, $ES_WANTRETURN, $WS_VSCROLL, $ES_AUTOVSCROLL))
    BugReportUi_CreateLabel(L10n_Get("BugReport_ContactLabel"), $iX0, 224, $iW0, 18, $COLOR_BRAND_TEAL)
    Local $idContact = GUICtrlCreateInput("", $iX0, 244, $iW0, 22)
    ; Case sans texte suivie d'un libelle cliquable : un libelle de case a cocher
    ; ignore la couleur de texte quand les styles visuels de Windows sont actifs.
    Local $idSave = GUICtrlCreateCheckbox("", $iX0, 276, 16, 20)
    Local $idSaveLabel = BugReportUi_CreateLabel(L10n_Get("BugReport_IncludeSave"), $iX0 + 20, 278, $iW0 - 20, 18, $COLOR_BRAND_TEAL)
    Local $idAttached = BugReportUi_CreateLabel(BugReportUi_BuildAttachedList($bHasScreenshot, False), $iX0, 308, $iW0, 104, _
            $COLOR_BRAND_TEAL_MUTED)
    Local $iSendX = $BUGREPORTUI_WIDTH - $iX0 - 272
    ; Etat de l'envoi, sur deux lignes : « Envoi en cours... » ou la raison d'un
    ; echec.
    Local $idStatus = BugReportUi_CreateLabel("", $iX0, 416, $iW0, 36, $COLOR_BRAND_ORANGE)
    Local $idSend = BugReportUi_CreateButton(L10n_Get("BugReport_Send"), $iSendX, 460, 156, 30, _
            $COLOR_BRAND_BUTTON, $BS_DEFPUSHBUTTON)
    Local $idCancel = BugReportUi_CreateButton(L10n_Get("BugReport_Cancel"), $BUGREPORTUI_WIDTH - $iX0 - 108, 460, 108, 30, _
            $COLOR_BRAND_TEAL_MUTED)
    GUICtrlSetState($idSend, $GUI_DISABLE)
    GUISetState(@SW_SHOW, $hDialog)
    GUICtrlSetState($idDescription, $GUI_FOCUS)

    $g_hBugReportUiDialog = $hDialog
    $g_idBugReportUiCancel = $idCancel
    Local $aFields[5] = [$idDescription, $idContact, $idSave, $idSaveLabel, $idSend]
    Local $bCanCreate = False
    While 1
        Local $aMsg = GUIGetMsg(1)
        If $aMsg[1] = $hDialog Then
            Switch $aMsg[0]
                Case $idSend
                    If $bCanCreate Then
                        $aInfo[$BUGREPORT_DESCRIPTION] = StringStripWS(GUICtrlRead($idDescription), 3)
                        $aInfo[$BUGREPORT_CONTACT] = StringStripWS(GUICtrlRead($idContact), 3)
                        Local $bIncludeSave = BugReportUi_IsChecked($idSave)
                        BugReportUi_SetControlsState($aFields, $GUI_DISABLE)
                        GUICtrlSetData($idStatus, L10n_Get("BugReport_Sending"))
                        Local $bCreated = BugReportUi_CreateAndSend($aInfo, $sStaging, $sScreenshot, $bIncludeSave, $sZip, $iUpload, $sRef)
                        If $bCreated And $iUpload = $BUGREPORTUPLOAD_TOO_LARGE And $bIncludeSave Then
                            ; 4 + 32 = question Oui / Non ; 6 = Oui.
                            If MsgBox(4 + 32, L10n_Get("BugReport_Title"), L10n_Get("BugReport_TooLargeWithoutSave"), 0, $hDialog) = 6 Then
                                GUICtrlSetState($idSave, $GUI_UNCHECKED)
                                GUICtrlSetData($idAttached, BugReportUi_BuildAttachedList($bHasScreenshot, False))
                                $bCreated = BugReportUi_CreateAndSend($aInfo, $sStaging, $sScreenshot, False, $sZip, $iUpload, $sRef)
                            EndIf
                        EndIf
                        If $bCreated And $iUpload = $BUGREPORTUPLOAD_SENT Then ExitLoop
                        ; Echec : la fenetre reste, texte saisi compris.
                        GUICtrlSetData($idStatus, L10n_Get($bCreated ? BugReportUpload_GetFailureKey($iUpload) : "BugReport_Failed"))
                        GUICtrlSetData($idSend, L10n_Get("BugReport_Retry"))
                        BugReportUi_SetControlsState($aFields, $GUI_ENABLE)
                    EndIf
                Case $idCancel, $GUI_EVENT_CLOSE
                    ExitLoop
                Case $idSave, $idSaveLabel
                    If $aMsg[0] = $idSaveLabel Then
                        GUICtrlSetState($idSave, (BugReportUi_IsChecked($idSave) ? $GUI_UNCHECKED : $GUI_CHECKED))
                    EndIf
                    GUICtrlSetData($idAttached, BugReportUi_BuildAttachedList($bHasScreenshot, BugReportUi_IsChecked($idSave)))
            EndSwitch
        EndIf
        ; Description obligatoire : bouton grise tant qu'elle est vide.
        Local $bFilled = (StringStripWS(GUICtrlRead($idDescription), 8) <> "")
        If $bFilled <> $bCanCreate Then
            $bCanCreate = $bFilled
            GUICtrlSetState($idSend, ($bCanCreate ? $GUI_ENABLE : $GUI_DISABLE))
        EndIf
    WEnd

    ; Fenetre du jeu reactivee AVANT la destruction de la boite : Windows lui
    ; rend alors le focus au lieu de l'envoyer a une autre application.
    GUISetState(@SW_ENABLE, $hGame)
    ; Le controle image garde une COPIE d'un bitmap a canal alpha : on la reprend
    ; pour la liberer, en plus de l'original.
    If $hBackground <> 0 Then
        Local $hShown = GUICtrlSendMsg($idBackground, $STM_SETIMAGE, $IMAGE_BITMAP, 0)
        If $hShown <> 0 And $hShown <> $hBackground Then _WinAPI_DeleteObject($hShown)
        _WinAPI_DeleteObject($hBackground)
    EndIf
    GUIDelete($hDialog)
EndFunc

Func BugReportUi_SetControlsState(ByRef $aControls, $iState)
    For $i = 0 To UBound($aControls) - 1
        GUICtrlSetState($aControls[$i], $iState)
    Next
EndFunc

; Cree le rapport et l'envoie. Le zip d'un essai precedent ($sZip) est remplace
; par le nouveau ; il reste si celui-ci ne peut pas etre cree. True si le rapport
; a ete cree.
Func BugReportUi_CreateAndSend(ByRef $aInfo, $sStaging, $sScreenshot, $bIncludeSave, ByRef $sZip, ByRef $iUpload, ByRef $sRef)
    Local $sNewZip = BugReportUi_CreateReport($aInfo, $sStaging, $sScreenshot, $bIncludeSave)
    If $sNewZip = "" Then Return False
    If $sZip <> "" Then FileDelete($sZip)
    $sZip = $sNewZip
    $iUpload = BugReportUi_SendReport($sZip, $sRef)
    Return True
EndFunc

; Fond de la fenetre : texture de l'UI hors jeu, et la feuille de papier sur
; laquelle le contenu est pose. HBITMAP a liberer par l'appelant, 0 si GDI+
; echoue (le fond blanc de la fenetre reste alors).
Func BugReportUi_CreateBackground($iWidth, $iHeight)
    Local $hBitmap = _GDIPlus_BitmapCreateFromScan0($iWidth, $iHeight)
    If @error Or $hBitmap = 0 Then Return 0
    Local $hGraphics = _GDIPlus_ImageGetGraphicsContext($hBitmap)
    _GDIPlus_GraphicsClear($hGraphics, $COLOR_WHITE)
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_BG, 0, 0, $iWidth, $iHeight)
    Local $iMargin = $BUGREPORTUI_PAPER_MARGIN
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_PAPER, $iMargin, $iMargin, $iWidth - 2 * $iMargin, $iHeight - 2 * $iMargin)
    _GDIPlus_GraphicsDispose($hGraphics)
    Local $hHBitmap = _GDIPlus_BitmapCreateHBITMAPFromBitmap($hBitmap)
    _GDIPlus_BitmapDispose($hBitmap)
    Return $hHBitmap
EndFunc

; Libelle a fond transparent (il laisse voir le papier), couleur ARGB de marque.
Func BugReportUi_CreateLabel($sText, $iX, $iY, $iW, $iH, $iColor)
    Local $idLabel = GUICtrlCreateLabel($sText, $iX, $iY, $iW, $iH)
    GUICtrlSetBkColor($idLabel, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetColor($idLabel, BugReportUi_ToRgb($iColor))
    Return $idLabel
EndFunc

; Bouton plat comme ceux de l'UI hors jeu : fond de marque, texte blanc en gras.
Func BugReportUi_CreateButton($sText, $iX, $iY, $iW, $iH, $iBgColor, $iStyle = -1)
    Local $idButton = GUICtrlCreateButton($sText, $iX, $iY, $iW, $iH, $iStyle)
    GUICtrlSetBkColor($idButton, BugReportUi_ToRgb($iBgColor))
    GUICtrlSetColor($idButton, BugReportUi_ToRgb($COLOR_WHITE))
    GUICtrlSetFont($idButton, 10, 700, 0, $BUGREPORTUI_FONT)
    Return $idButton
EndFunc

Func BugReportUi_IsChecked($idCheckbox)
    Return (BitAND(GUICtrlRead($idCheckbox), $GUI_CHECKED) = $GUI_CHECKED)
EndFunc

; Couleur ARGB de la palette ($COLOR_*) vers le RGB des controles AutoIt.
Func BugReportUi_ToRgb($iArgb)
    Return BitAND($iArgb, 0xFFFFFF)
EndFunc

; Liste affichee de ce qui sera envoye : le joueur la voit avant de confirmer.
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

; Envoi en ligne du zip (BugReportUpload.au3). Renvoie l'issue de l'envoi
; ($BUGREPORTUPLOAD_*), $sRef la reference du rapport.
Func BugReportUi_SendReport($sZip, ByRef $sRef)
    Local $iUpload = BugReportUpload_Send($sZip, "TeacherStory/" & $GAME_VERSION & " (jeu)", $sRef, "BugReportUi_OnUploadWait")
    If $iUpload = $BUGREPORTUPLOAD_SENT Then
        Log_Info("Rapport envoye" & ($sRef = "" ? "" : ", reference " & $sRef))
    Else
        Log_Warn("Envoi du rapport en echec (" & BugReportUpload_DescribeFailure($iUpload, $g_aBugReportUploadTrace) & ") : garde dans " & $GAME_REPORTS_DIR_NAME)
        ; Le zip date d'avant l'envoi : son journal recoit la ligne de l'echec.
        If $iUpload <> $BUGREPORTUPLOAD_CANCELLED And Not BugReport_RefreshFile($sZip, Game_UserDataDir() & "\" & $GAME_LOGS_DIR_NAME & "\" & $LOG_FILE_NAME) Then
            Log_Warn("Journal du rapport garde non mis a jour")
        EndIf
    EndIf
    Return $iUpload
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
