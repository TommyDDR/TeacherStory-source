#include-once
#include <WinAPIGdi.au3>
#include "..\src\BugReport.au3"
#include "..\src\BugReportCapture.au3"
#include "..\src\BugReportUpload.au3"
#include "..\launcher\LauncherCore.au3"
#include "..\src\Localization.au3"
#include "_assert.au3"

; Tests des rapports de bug (issues #1095, #1096 et #1097).
;
; Contrat teste :
;   1. LE JSON : echappements (guillemets, barres obliques inverses, retours a
;      la ligne, caracteres de controle), relus a l'identique par le lecteur
;      JSON du launcher ; nombres, null, booleens et liste des fichiers ; etat
;      du jeu d'un signalement, vide (fps null) pour un crash.
;   2. L'HORODATAGE : ISO 8601 avec decalage UTC, positif, negatif ou nul.
;   3. LE NOM DU ZIP : type, version, horodatage ; version douteuse omise.
;   4. LES CHEMINS : dossier du profil Windows (nom d'utilisateur) masque.
;   5. LA CREATION, sur un vrai zip relu par tar : report.json et fichiers
;      presents (meme ouverts en ecriture, comme launcher.log), absents ignores,
;      dossier de travail supprime, deux rapports de la meme seconde distincts,
;      dossier au nom accentue.
;   6. L'ETAT DU JEU : cours et tour au format "N/M" selon la scene.
;   7. L'IMAGE DU JEU : PNG tire d'un HBITMAP encore selectionne dans son DC
;      (comme le backbuffer), aux memes dimensions, sans inversion.
;   8. L'ENVOI EN LIGNE (#1097), sans le Worker : adresse par defaut en HTTPS,
;      surcharge acceptee en HTTPS ou vers localhost seulement ; issue selon le
;      code HTTP ; reference lue dans la reponse ; zip absent ou trop gros
;      refuse avant tout envoi ; Worker injoignable = echec signale, sans
;      erreur COM fatale. Contre un serveur HTTP local (#1469) : rapport recu,
;      serveur en panne, reponse d'un proxy, refus, envoi annule.
;   9. LE RELEVE D'UN ECHEC (#1473) : etape, duree, taille, code et texte COM,
;      erreur du Worker, en-tetes ; echec du poste distinct d'un echec reseau ;
;      ni chemin, ni corps ou nom venu d'une reponse etrangere. Le zip garde
;      recoit le journal a jour, sans rien perdre.

Global $g_sTestBugReportDir = ""

; Serveur HTTP minimal, servi par le rappel d'attente de l'envoi.
Global $g_iTestBugReportListen = -1
Global $g_iTestBugReportSocket = -1
Global $g_sTestBugReportResponse = ""
Global $g_iTestBugReportReceived = 0

Func _Test_BugReportServe()
    If $g_iTestBugReportSocket = -1 Then
        $g_iTestBugReportSocket = TCPAccept($g_iTestBugReportListen)
        Return True
    EndIf
    Local $bData = TCPRecv($g_iTestBugReportSocket, 65536, 1)
    If @error Then Return True
    ; Corps entierement lu (plus rien a recevoir) avant de repondre.
    If BinaryLen($bData) > 0 Then
        $g_iTestBugReportReceived += BinaryLen($bData)
        Return True
    EndIf
    If $g_iTestBugReportReceived > 0 And $g_sTestBugReportResponse <> "" Then
        TCPSend($g_iTestBugReportSocket, $g_sTestBugReportResponse)
        $g_sTestBugReportResponse = ""
    EndIf
    Return True
EndFunc

Func _Test_BugReportCancel()
    Return False
EndFunc

; Envoie $sZip a un serveur qui repond $iStatus et $sBody. Renvoie l'issue, le
; code HTTP dans @extended.
Func _Test_BugReportSendTo($sZip, $iStatus, $sBody, ByRef $sRef, $sHeaders = "Content-Type: application/json")
    $g_iTestBugReportSocket = -1
    $g_iTestBugReportReceived = 0
    $g_sTestBugReportResponse = "HTTP/1.1 " & $iStatus & " Test" & @CRLF & $sHeaders & @CRLF & _
            "Content-Length: " & StringLen($sBody) & @CRLF & "Connection: close" & @CRLF & @CRLF & $sBody
    Local $iResult = BugReportUpload_Send($sZip, "test", $sRef, "_Test_BugReportServe")
    Local $iHttp = @extended
    If $g_iTestBugReportSocket <> -1 Then TCPCloseSocket($g_iTestBugReportSocket)
    Return SetExtended($iHttp, $iResult)
EndFunc

Func _Test_BugReportWrite($sPath, $sText)
    Local $hFile = FileOpen($sPath, 2 + 8 + 256)
    FileWrite($hFile, $sText)
    FileClose($hFile)
EndFunc

Func _Test_BugReportRead($sPath)
    Local $hFile = FileOpen($sPath, 256)
    If $hFile = -1 Then Return "<absent>"
    Local $sText = FileRead($hFile)
    FileClose($hFile)
    Return $sText
EndFunc

; Rapport de reference, horodatage fixe.
Func _Test_BugReportSample()
    Local $aInfo = BugReport_NewInfo($BUGREPORT_TYPE_CRASH, "0.2.0", "0.2.1")
    $aInfo[$BUGREPORT_CREATED_AT] = "2026-10-03T21:55:01+02:00"
    Return $aInfo
EndFunc

Func Test_BugReport()
    _Test_Section("Rapports de bug (#1095, #1096, #1097)")

    ; --- 1. JSON ------------------------------------------------------------------------
    Local $sTricky = 'Il a dit "non" \ fin' & @CRLF & @TAB & "suite" & Chr(1) & " " & ChrW(0xE9) & "t" & ChrW(0xE9)
    _eq(BugReport_JsonEscape($sTricky), 'Il a dit \"non\" \\ fin\r\n\tsuite\u0001 ' & ChrW(0xE9) & "t" & ChrW(0xE9), _
            "echappements JSON (accents gardes tels quels)")
    _eq(Launcher_JsonUnescape(BugReport_JsonEscape($sTricky)), $sTricky, "chaine relue a l'identique par le lecteur du launcher")

    Local $aInfo = _Test_BugReportSample()
    _ok(StringLen($aInfo[$BUGREPORT_OS]) > 0, "rapport vierge : OS renseigne")
    $aInfo[$BUGREPORT_MESSAGE] = '"TeacherStoryGame.exe" (41234) : ==> Variable used without being declared.:'
    $aInfo[$BUGREPORT_EXIT_CODE] = 1
    $aInfo[$BUGREPORT_LANGUAGE] = "es"
    $aInfo[$BUGREPORT_FILES] = "game.log|launcher.log"
    Local $sJson = BugReport_BuildJson($aInfo)
    _ok(StringInStr($sJson, '"format": 1,') > 0, "json : format 1")
    _eq(__Launcher_JsonString($sJson, "type"), "crash", "json : type")
    _eq(__Launcher_JsonString($sJson, "created_at"), "2026-10-03T21:55:01+02:00", "json : horodatage")
    _eq(__Launcher_JsonString($sJson, "game_version"), "0.2.0", "json : version du jeu")
    _eq(__Launcher_JsonString($sJson, "launcher_version"), "0.2.1", "json : version du launcher")
    _eq(__Launcher_JsonString($sJson, "message"), $aInfo[$BUGREPORT_MESSAGE], "json : message relu (guillemets echappes)")
    _eq(__Launcher_JsonString($sJson, "language"), "es", "json : langue du joueur")
    _eq(__Launcher_JsonString($sJson, "description"), "", "json : description vide pour un crash")
    _ok(StringInStr($sJson, '"exit_code": 1,') > 0, "json : code de sortie numerique")
    _ok(StringInStr($sJson, '"save_included": false,') > 0, "json : sauvegarde non jointe")
    _ok(StringInStr($sJson, '"files": ["game.log", "launcher.log"]') > 0, "json : liste des fichiers")
    $aInfo[$BUGREPORT_EXIT_CODE] = ""
    $aInfo[$BUGREPORT_SAVE_INCLUDED] = True
    $aInfo[$BUGREPORT_FILES] = ""
    $sJson = BugReport_BuildJson($aInfo)
    _ok(StringInStr($sJson, '"exit_code": null,') > 0, "json : code de sortie absent = null")
    _ok(StringInStr($sJson, '"save_included": true,') > 0, "json : sauvegarde jointe")
    _ok(StringInStr($sJson, '"files": []') > 0, "json : liste de fichiers vide")
    _ok(StringInStr($sJson, '"fps": null,') > 0, "json : fps inconnu d'un crash = null")
    _eq(__Launcher_JsonString($sJson, "scene"), "", "json : scene vide pour un crash")
    _eq(__Launcher_JsonString($sJson, "contact"), "", "json : contact vide pour un crash")

    $aInfo = BugReport_NewInfo($BUGREPORT_TYPE_PLAYER, "0.2.0", "")
    $aInfo[$BUGREPORT_DESCRIPTION] = "Le bouton " & '"Valider"' & " ne repond plus" & @CRLF & "apres un clic droit."
    $aInfo[$BUGREPORT_CONTACT] = "Bob#1234"
    $aInfo[$BUGREPORT_SCENE] = "ecole"
    $aInfo[$BUGREPORT_SCREEN] = "bilan"
    $aInfo[$BUGREPORT_MISSION] = "6e B, Maths, difficulte 2"
    $aInfo[$BUGREPORT_COURSE] = "2/5"
    $aInfo[$BUGREPORT_TURN] = "4/10"
    $aInfo[$BUGREPORT_FPS] = 487
    $sJson = BugReport_BuildJson($aInfo)
    _eq(__Launcher_JsonString($sJson, "type"), "player", "signalement : type player")
    _eq(__Launcher_JsonString($sJson, "description"), $aInfo[$BUGREPORT_DESCRIPTION], "signalement : description relue")
    _eq(__Launcher_JsonString($sJson, "contact"), "Bob#1234", "signalement : contact")
    _eq(__Launcher_JsonString($sJson, "scene"), "ecole", "signalement : scene")
    _eq(__Launcher_JsonString($sJson, "screen"), "bilan", "signalement : ecran")
    _eq(__Launcher_JsonString($sJson, "mission"), "6e B, Maths, difficulte 2", "signalement : mission")
    _eq(__Launcher_JsonString($sJson, "course"), "2/5", "signalement : cours")
    _eq(__Launcher_JsonString($sJson, "turn"), "4/10", "signalement : tour")
    _ok(StringInStr($sJson, '"fps": 487,') > 0, "signalement : fps numerique")
    _ok(StringInStr($sJson, '"exit_code": null,') > 0, "signalement : pas de code de sortie")
    _ok(StringInStr($sJson, '"format": 1,') > 0, "signalement : cles ajoutees sans changer de format")

    ; --- 2. Horodatage ------------------------------------------------------------------
    _eq(BugReport_FormatTimestamp(2026, 10, 3, 21, 55, 1, 120), "2026-10-03T21:55:01+02:00", "horodatage UTC+2")
    _eq(BugReport_FormatTimestamp(2026, 1, 9, 7, 5, 0, -330), "2026-01-09T07:05:00-05:30", "horodatage UTC-5:30")
    _eq(BugReport_FormatTimestamp(2026, 12, 31, 23, 59, 59, 0), "2026-12-31T23:59:59+00:00", "horodatage UTC")
    _ok(StringRegExp(BugReport_Now(), '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d[+-]\d\d:\d\d$'), "horodatage courant au format ISO 8601")

    ; --- 3. Nom du zip ------------------------------------------------------------------
    $aInfo = _Test_BugReportSample()
    _eq(BugReport_GetFileName($aInfo), "TeacherStory-crash-0.2.0-20261003-215501.zip", "nom du zip")
    $aInfo[$BUGREPORT_GAME_VERSION] = ""
    _eq(BugReport_GetFileName($aInfo), "TeacherStory-crash-20261003-215501.zip", "nom du zip sans version connue")
    $aInfo[$BUGREPORT_GAME_VERSION] = "..\x"
    _eq(BugReport_GetFileName($aInfo), "TeacherStory-crash-20261003-215501.zip", "version douteuse omise du nom")

    ; --- 4. Chemins -----------------------------------------------------------------------
    _eq(BugReport_SanitizePaths("Echec : C:\USERS\Bob\AppData\Local\TeacherStory", "C:\Users\Bob"), _
            "Echec : %USERPROFILE%\AppData\Local\TeacherStory", "profil Windows masque (casse ignoree)")
    _eq(BugReport_SanitizePaths("C:\Users\Bob", ""), "C:\Users\Bob", "profil inconnu : texte inchange")

    ; --- 5. Creation ------------------------------------------------------------------------
    $g_sTestBugReportDir = @TempDir & "\TeacherStory test rapports " & ChrW(0xE9) & "l" & ChrW(0xE8) & "ve"
    DirRemove($g_sTestBugReportDir, 1)
    Local $sData = $g_sTestBugReportDir & "\data"
    _Test_BugReportWrite($sData & "\logs\game.log", "journal du jeu")
    _Test_BugReportWrite($sData & "\logs\launcher.log", "journal du launcher")
    _Test_BugReportWrite($sData & "\savegame.db", "sauvegarde")
    ; launcher.log reste ouvert par le launcher pendant la creation du rapport.
    Local $hLauncherLog = FileOpen($sData & "\logs\launcher.log", 1 + 256)
    Local $aFiles[4] = [$sData & "\logs\game.log", $sData & "\logs\game.1.log", $sData & "\logs\launcher.log", $sData & "\savegame.db"]

    Local $sReports = $g_sTestBugReportDir & "\reports"
    $aInfo = _Test_BugReportSample()
    $aInfo[$BUGREPORT_MESSAGE] = "erreur"
    Local $sZip = BugReport_Create($sReports, $aInfo, $aFiles)
    FileClose($hLauncherLog)
    _eq($sZip, $sReports & "\TeacherStory-crash-0.2.0-20261003-215501.zip", "zip cree dans reports\")
    _ok(FileExists($sZip), "zip present")
    _eq($aInfo[$BUGREPORT_FILES], "game.log|launcher.log|savegame.db", "fichiers joints : presents seulement (ouverts compris)")
    _ok(Not FileExists($sZip & ".tmp"), "dossier de travail supprime")

    Local $sExtract = $g_sTestBugReportDir & "\extrait"
    DirCreate($sExtract)
    RunWait('"' & @SystemDir & '\tar.exe" -x -f "' & $sZip & '"', $sExtract, @SW_HIDE)
    Local $sReportJson = _Test_BugReportRead($sExtract & "\report.json")
    _eq(__Launcher_JsonString($sReportJson, "message"), "erreur", "report.json dans le zip")
    _ok(StringInStr($sReportJson, '"files": ["game.log", "launcher.log", "savegame.db"]') > 0, "report.json liste les fichiers joints")
    _eq(_Test_BugReportRead($sExtract & "\game.log"), "journal du jeu", "game.log dans le zip")
    _eq(_Test_BugReportRead($sExtract & "\launcher.log"), "journal du launcher", "launcher.log ouvert copie dans le zip")
    _eq(_Test_BugReportRead($sExtract & "\savegame.db"), "sauvegarde", "sauvegarde dans le zip")
    _ok(Not FileExists($sExtract & "\game.1.log"), "fichier absent ignore")

    Local $sZip2 = BugReport_Create($sReports, $aInfo, $aFiles)
    _eq($sZip2, $sReports & "\TeacherStory-crash-0.2.0-20261003-215501-2.zip", "rapport de la meme seconde : nom distinct")

    ; Journal d'un rapport garde mis a jour, ouvert en ecriture comme en jeu.
    Local $hGameLog = FileOpen($sData & "\logs\game.log", 1 + 256)
    FileWrite($hGameLog, ", envoi en echec")
    FileFlush($hGameLog)
    _ok(BugReport_RefreshFile($sZip2, $sData & "\logs\game.log"), "journal du rapport garde mis a jour")
    FileClose($hGameLog)
    DirRemove($sExtract, 1)
    DirCreate($sExtract)
    RunWait('"' & @SystemDir & '\tar.exe" -x -f "' & $sZip2 & '"', $sExtract, @SW_HIDE)
    _eq(_Test_BugReportRead($sExtract & "\game.log"), "journal du jeu, envoi en echec", "rapport garde : ligne de l'echec presente")
    _ok(StringInStr(_Test_BugReportRead($sExtract & "\report.json"), '"message": "erreur"') > 0 _
            And _Test_BugReportRead($sExtract & "\launcher.log") = "journal du launcher" _
            And _Test_BugReportRead($sExtract & "\savegame.db") = "sauvegarde", "rapport garde : autres fichiers inchanges")
    _ok(Not FileExists($sZip2 & ".tmp") And Not FileExists($sZip2 & ".new.zip"), "rapport garde : fichiers de travail supprimes")
    Local $iZip2Size = FileGetSize($sZip2)
    _ok(Not BugReport_RefreshFile($sZip2, $sData & "\logs\absent.log") And FileGetSize($sZip2) = $iZip2Size, "rapport garde : journal absent, zip intact")
    _Test_BugReportWrite($sData & "\logs\autre.log", "autre")
    _ok(Not BugReport_RefreshFile($sZip2, $sData & "\logs\autre.log") And FileGetSize($sZip2) = $iZip2Size, "rapport garde : fichier hors du rapport refuse, zip intact")

    $aInfo[$BUGREPORT_TYPE] = $BUGREPORT_TYPE_PLAYER
    _eq(BugReport_GetFileName($aInfo), "TeacherStory-player-0.2.0-20261003-215501.zip", "nom du zip d'un signalement")

    ; --- 6. Etat du jeu ----------------------------------------------------------------
    _eq(BugReport_FormatCourse(1, 5, True), "2/5", "cours : en classe, celui en cours")
    _eq(BugReport_FormatCourse(1, 5, False), "1/5", "cours : en pause, le dernier joue")
    _eq(BugReport_FormatCourse(5, 5, True), "6/5", "cours : heures sup au-dela du total")
    _eq(BugReport_FormatCourse(0, 0, True), "", "cours : aucun cours prevu")
    _eq(BugReport_FormatTurn(0, 10), "1/10", "tour : premier tour")
    _eq(BugReport_FormatTurn(3, 12), "4/12", "tour : tour en cours")
    _eq(BugReport_FormatTurn(10, 10), "10/10", "tour : borne au dernier en fin de cours")
    _eq(BugReport_FormatTurn(0, 0), "", "tour : aucun tour prevu")

    ; --- 7. Image du jeu ---------------------------------------------------------------
    _Test_BugReportCapture()

    ; --- 8. Envoi en ligne ---------------------------------------------------------------
    _Test_BugReportUpload($sZip)

    DirRemove($g_sTestBugReportDir, 1)
EndFunc

Func _Test_BugReportUpload($sZip)
    Local $sSavedUrl = EnvGet($BUGREPORTUPLOAD_URL_ENV)
    _ok(BugReportUpload_IsAllowedUrl($BUGREPORTUPLOAD_DEFAULT_URL), "envoi : adresse par defaut en HTTPS")
    _ok(BugReportUpload_IsAllowedUrl("http://localhost:8787/report") And BugReportUpload_IsAllowedUrl("http://127.0.0.1/report"), _
            "envoi : HTTP vers localhost accepte (wrangler dev)")
    _ok(Not BugReportUpload_IsAllowedUrl("http://example.com/report"), "envoi : HTTP vers un autre hote refuse")
    _ok(Not BugReportUpload_IsAllowedUrl("ftp://example.com/report") And Not BugReportUpload_IsAllowedUrl("C:\report"), _
            "envoi : autre protocole ou chemin local refuse")

    EnvSet($BUGREPORTUPLOAD_URL_ENV, "")
    _eq(BugReportUpload_GetUrl(), $BUGREPORTUPLOAD_DEFAULT_URL, "envoi : sans surcharge, adresse par defaut")
    EnvSet($BUGREPORTUPLOAD_URL_ENV, "http://localhost:8787/report")
    _eq(BugReportUpload_GetUrl(), "http://localhost:8787/report", "envoi : surcharge localhost retenue")
    EnvSet($BUGREPORTUPLOAD_URL_ENV, "http://example.com/report")
    _eq(BugReportUpload_GetUrl(), "", "envoi : surcharge refusee, aucune adresse")

    _eq(BugReportUpload_ResultFromStatus(201), $BUGREPORTUPLOAD_SENT, "envoi : 201 = envoye")
    _eq(BugReportUpload_ResultFromStatus(413), $BUGREPORTUPLOAD_TOO_LARGE, "envoi : 413 = trop gros")
    _eq(BugReportUpload_ResultFromStatus(429), $BUGREPORTUPLOAD_BUSY, "envoi : 429 = trop d'envois")
    _ok(BugReportUpload_ResultFromStatus(400) = $BUGREPORTUPLOAD_REFUSED And BugReportUpload_ResultFromStatus(404) = $BUGREPORTUPLOAD_REFUSED, _
            "envoi : autres 4xx = refuse")
    _ok(BugReportUpload_ResultFromStatus(502) = $BUGREPORTUPLOAD_SERVER And BugReportUpload_ResultFromStatus(503) = $BUGREPORTUPLOAD_SERVER _
            And BugReportUpload_ResultFromStatus(302) = $BUGREPORTUPLOAD_SERVER, "envoi : 5xx ou code inattendu = serveur en panne")
    _eq(BugReportUpload_ResultFromError($BUGREPORTUPLOAD_ERR_NETWORK, "80072EFD"), $BUGREPORTUPLOAD_FAILED, "envoi : connexion impossible")
    _eq(BugReportUpload_ResultFromError($BUGREPORTUPLOAD_ERR_NETWORK, "80072EE2"), $BUGREPORTUPLOAD_TIMEOUT, "envoi : delai WinHttp depasse")
    _eq(BugReportUpload_ResultFromError($BUGREPORTUPLOAD_ERR_TIMEOUT, ""), $BUGREPORTUPLOAD_TIMEOUT, "envoi : delai total depasse")
    _eq(BugReportUpload_ResultFromError($BUGREPORTUPLOAD_ERR_CANCELLED, ""), $BUGREPORTUPLOAD_CANCELLED, "envoi : annule")
    _Test_BugReportTrace()
    ; Chaque echec a sa raison, dans les textes de toutes les langues.
    L10n_Init("fr")
    Local $sMissingKeys = "", $mFailureKeys[]
    For $iResult = $BUGREPORTUPLOAD_FAILED To $BUGREPORTUPLOAD_CANCELLED
        Local $sFailureKey = BugReportUpload_GetFailureKey($iResult)
        $mFailureKeys[$sFailureKey] = True
        If Not L10n_Has($sFailureKey) Then $sMissingKeys &= " " & $sFailureKey
    Next
    _eq($sMissingKeys, "", "envoi : textes des echecs presents")
    _eq(UBound(MapKeys($mFailureKeys)), $BUGREPORTUPLOAD_CANCELLED, "envoi : un texte par echec")
    _eq(BugReportUpload_ParseRef('{"ref":"0a1b2c3d"}'), "0a1b2c3d", "envoi : reference lue")
    _eq(BugReportUpload_ParseRef('{"error": "issue_failed"}'), "", "envoi : reponse sans reference")

    Local $sRef = "ancienne"
    EnvSet($BUGREPORTUPLOAD_URL_ENV, "http://127.0.0.1:9/report")
    _eq(BugReportUpload_Send($g_sTestBugReportDir & "\absent.zip", "test", $sRef), $BUGREPORTUPLOAD_FAILED, "envoi : zip absent = echec")
    _ok(StringInStr(_Test_BugReportFailure($BUGREPORTUPLOAD_FAILED), "echec sur le poste, etape lecture du zip, ") = 1, "releve : zip absent = echec du poste")
    _eq($sRef, "", "envoi : reference videe")
    Local $sBig = $g_sTestBugReportDir & "\gros.zip"
    Local $bData = Binary("0x504B0304")
    While BinaryLen($bData) <= $BUGREPORTUPLOAD_MAX_BYTES
        $bData &= $bData
    WEnd
    Local $hBig = FileOpen($sBig, 2 + 16)
    FileWrite($hBig, BinaryMid($bData, 1, $BUGREPORTUPLOAD_MAX_BYTES + 1))
    FileClose($hBig)
    $bData = 0
    _eq(BugReportUpload_Send($sBig, "test", $sRef), $BUGREPORTUPLOAD_TOO_LARGE, "envoi : zip au-dela de 10 Mo refuse sans envoi")
    ; Port ferme : WinHttp leve une erreur COM, qui doit revenir en echec.
    _eq(BugReportUpload_Send($sZip, "test", $sRef), $BUGREPORTUPLOAD_FAILED, "envoi : Worker injoignable = echec, sans crash")
    Local $sFailure = _Test_BugReportFailure($BUGREPORTUPLOAD_FAILED)
    _ok(StringRegExp($sFailure, "^serveur injoignable, etape attente de la reponse, erreur 0x80072EFD \(.+\), \d+ ms, zip \d+ Ko, proxy Windows \S+, proxy WinHttp \S+$"), _
            "releve : port ferme, " & $sFailure)
    _ok(Not StringInStr($sFailure, @TempDir) And Not StringInStr($sFailure, ":\"), "releve : aucun chemin")
    EnvSet($BUGREPORTUPLOAD_URL_ENV, "http://example.com/report")
    _eq(BugReportUpload_Send($sZip, "test", $sRef), $BUGREPORTUPLOAD_FAILED, "envoi : adresse refusee = echec")
    _ok($g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_COM_CODE] = "" And $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_NETWORK] = "", _
            "envoi : pas d'erreur reseau sans tentative")
    _ok(StringInStr(_Test_BugReportFailure($BUGREPORTUPLOAD_FAILED), "echec sur le poste, etape adresse du serveur, ") = 1, "releve : adresse refusee = echec du poste")

    TCPStartup()
    Local $iPort = 0
    For $i = 0 To 19
        $iPort = Random(20000, 60000, 1)
        $g_iTestBugReportListen = TCPListen("127.0.0.1", $iPort)
        If $g_iTestBugReportListen > 0 Then ExitLoop
    Next
    EnvSet($BUGREPORTUPLOAD_URL_ENV, "http://127.0.0.1:" & $iPort & "/report")
    Local $iResult = _Test_BugReportSendTo($sZip, 201, '{"ref":"0a1b2c3d"}', $sRef)
    Local $iHttp = @extended
    _ok($iResult = $BUGREPORTUPLOAD_SENT And $iHttp = 201 And $sRef = "0a1b2c3d", "envoi : rapport recu, reference lue")
    _ok($g_iTestBugReportReceived > FileGetSize($sZip), "envoi : zip entier recu")
    $iResult = _Test_BugReportSendTo($sZip, 503, '{"error":"not_configured"}', $sRef)
    $iHttp = @extended
    _ok($iResult = $BUGREPORTUPLOAD_SERVER And $iHttp = 503, "envoi : serveur en panne")
    $iResult = _Test_BugReportSendTo($sZip, 400, '{"error":"invalid_report"}', $sRef)
    _eq($iResult, $BUGREPORTUPLOAD_REFUSED, "envoi : rapport refuse")
    $iResult = _Test_BugReportSendTo($sZip, 400, '{"error":"invalid_report","detail":"contact invalide"}', $sRef, _
            "Content-Type: application/json; charset=utf-8" & @CRLF & "Server: cloudflare" & @CRLF & "CF-RAY: a5fa32623ca13d7b-CDG")
    _ok(StringRegExp(_Test_BugReportFailure($iResult), "^rapport refuse par le serveur, etape lecture de la reponse, HTTP 400, " & _
            "reponse invalid_report \(contact invalide\), serveur cloudflare, CF-RAY a5fa32623ca13d7b-CDG, type application/json, \d+ ms, zip \d+ Ko$"), _
            "releve : refus du Worker, " & _Test_BugReportFailure($iResult))
    $iResult = _Test_BugReportSendTo($sZip, 403, '<html>Bob, 10.0.0.12, page bloquee</html>', $sRef, _
            "Content-Type: text/html" & @CRLF & "Server: squid/3.5 (proxy.bob.lan)")
    _ok(StringRegExp(_Test_BugReportFailure($iResult), "^rapport refuse par le serveur, etape lecture de la reponse, HTTP 403, " & _
            "serveur squid, type text/html, \d+ ms, zip \d+ Ko$"), "releve : page d'un proxy, sans son contenu, " & _Test_BugReportFailure($iResult))
    $iResult = _Test_BugReportSendTo($sZip, 200, '<html>portail</html>', $sRef)
    _ok($iResult = $BUGREPORTUPLOAD_SERVER And $sRef = "", "envoi : 200 sans reference (proxy) n'est pas un envoi")
    _eq(BugReportUpload_Send($sZip, "test", $sRef, "_Test_BugReportCancel"), $BUGREPORTUPLOAD_CANCELLED, "envoi : annule par le joueur")
    TCPCloseSocket($g_iTestBugReportListen)
    TCPShutdown()
    _ok(FileExists($sZip), "envoi : zip local jamais supprime par l'envoi")
    EnvSet($BUGREPORTUPLOAD_URL_ENV, $sSavedUrl)
EndFunc

; Ligne de journal du dernier envoi.
Func _Test_BugReportFailure($iResult)
    Return BugReportUpload_DescribeFailure($iResult, $g_aBugReportUploadTrace)
EndFunc

; Releve d'un echec, sans envoi.
Func _Test_BugReportTrace()
    Local $aTrace = BugReportUpload_NewTrace()
    $aTrace[$BUGREPORTUPLOAD_TRACE_STAGE] = $BUGREPORTUPLOAD_STAGE_RESPONSE
    $aTrace[$BUGREPORTUPLOAD_TRACE_STATUS] = 503
    $aTrace[$BUGREPORTUPLOAD_TRACE_ELAPSED_MS] = 240
    $aTrace[$BUGREPORTUPLOAD_TRACE_ZIP_BYTES] = 1025
    _eq(BugReportUpload_DescribeFailure($BUGREPORTUPLOAD_SERVER, $aTrace), _
            "serveur en panne ou reponse inattendue, etape lecture de la reponse, HTTP 503, 240 ms, zip 2 Ko", "releve : code HTTP")
    $aTrace = BugReportUpload_NewTrace()
    $aTrace[$BUGREPORTUPLOAD_TRACE_STAGE] = $BUGREPORTUPLOAD_STAGE_WAIT
    $aTrace[$BUGREPORTUPLOAD_TRACE_COM_CODE] = "80072EE7"
    $aTrace[$BUGREPORTUPLOAD_TRACE_COM_TEXT] = "nom non resolu"
    $aTrace[$BUGREPORTUPLOAD_TRACE_NETWORK] = "DNS echec 9003"
    _eq(BugReportUpload_DescribeFailure($BUGREPORTUPLOAD_FAILED, $aTrace), _
            "serveur injoignable, etape attente de la reponse, erreur 0x80072EE7 (nom non resolu), 0 ms, DNS echec 9003", "releve : erreur reseau")
    $aTrace[$BUGREPORTUPLOAD_TRACE_STAGE] = $BUGREPORTUPLOAD_STAGE_OBJECT
    _ok(StringInStr(BugReportUpload_DescribeFailure($BUGREPORTUPLOAD_FAILED, $aTrace), "echec sur le poste, etape objet WinHttp") = 1, "releve : WinHttp absent = echec du poste")
    _ok(BugReportUpload_IsNetworkFailure($BUGREPORTUPLOAD_TIMEOUT, $BUGREPORTUPLOAD_STAGE_WAIT) _
            And Not BugReportUpload_IsNetworkFailure($BUGREPORTUPLOAD_FAILED, $BUGREPORTUPLOAD_STAGE_OBJECT) _
            And Not BugReportUpload_IsNetworkFailure($BUGREPORTUPLOAD_CANCELLED, $BUGREPORTUPLOAD_STAGE_WAIT) _
            And Not BugReportUpload_IsNetworkFailure($BUGREPORTUPLOAD_REFUSED, $BUGREPORTUPLOAD_STAGE_RESPONSE), "releve : reseau examine apres un echec reseau seulement")

    _eq(BugReportUpload_ParseError('{"error":"issue_failed"}'), "issue_failed", "releve : erreur du Worker")
    _eq(BugReportUpload_ParseError('{"error":"invalid_report","detail":"report.json n' & "'" & 'est pas du JSON"}'), _
            "invalid_report (report.json n'est pas du JSON)", "releve : erreur du Worker et sa raison")
    _eq(BugReportUpload_ParseError('{"error":"denied","detail":"bob@10.0.0.12"}'), "denied", "releve : raison etrangere ignoree")
    _eq(BugReportUpload_ParseError('<html>{"error":"x"}</html>'), "", "releve : page etrangere ignoree")

    _eq(BugReportUpload_ResolveHost("127.0.0.1"), "", "releve : adresse deja connue, pas de DNS")
    _eq(BugReportUpload_ResolveHost("localhost"), "127.0.0.1", "releve : adresse donnee par le DNS")
    _ok(StringRegExp(BugReportUpload_ResolveHost("teacherstory.invalid"), "^echec \d+$"), "releve : nom inconnu du DNS")
    _ok(StringRegExp(BugReportUpload_GetWindowsProxy(), "^(oui|script|non)$"), "releve : proxy de Windows")
    _ok(StringRegExp(BugReportUpload_GetWinHttpProxy(), "^(oui|non)$"), "releve : proxy de WinHttp")
EndFunc

; DIB 32 bits dessinee par GDI+ via son DC, comme le backbuffer du jeu : fond
; bleu, coin haut-gauche rouge (verifie que l'image n'est pas retournee).
Func _Test_BugReportCapture()
    _GDIPlus_Startup()
    Local $hDC = _WinAPI_CreateCompatibleDC(0)
    Local $hDib = _WinAPI_CreateDIB(64, 32)
    Local $hOld = _WinAPI_SelectObject($hDC, $hDib)
    Local $hGfx = _GDIPlus_GraphicsCreateFromHDC($hDC)
    _GDIPlus_GraphicsClear($hGfx, 0xFF336699)
    Local $hBrush = _GDIPlus_BrushCreateSolid(0xFFCC0000)
    _GDIPlus_GraphicsFillRect($hGfx, 0, 0, 8, 8, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
    _GDIPlus_GraphicsDispose($hGfx)

    DirCreate($g_sTestBugReportDir)
    Local $sPng = $g_sTestBugReportDir & "\" & $BUGREPORT_SCREENSHOT_NAME
    FileWrite($sPng, "ancienne image")
    _ok(BugReportCapture_SavePng($hDib, $sPng), "image : PNG ecrit depuis le HBITMAP selectionne, ancien fichier remplace")
    Local $hRead = _GDIPlus_BitmapCreateFromFile($sPng)
    _eq(_GDIPlus_ImageGetWidth($hRead) & "x" & _GDIPlus_ImageGetHeight($hRead), "64x32", "image : dimensions du backbuffer")
    _eq(Hex(_GDIPlus_BitmapGetPixel($hRead, 40, 20), 8), "FF336699", "image : couleur du fond, opaque")
    _eq(Hex(_GDIPlus_BitmapGetPixel($hRead, 2, 2), 8), "FFCC0000", "image : coin haut-gauche en place")
    _GDIPlus_ImageDispose($hRead)
    _ok(Not BugReportCapture_SavePng(0, $sPng), "image : sans bitmap, echec signale")

    _WinAPI_SelectObject($hDC, $hOld)
    _WinAPI_DeleteObject($hDib)
    _WinAPI_DeleteDC($hDC)
    _GDIPlus_Shutdown()
EndFunc
