#include-once

; Envoi en ligne des rapports de bug (issue #1097).
;
; Le zip cree par BugReport_Create part tel quel vers le Worker Cloudflare des
; rapports (worker\README.md), en POST application/zip : le Worker lit
; report.json dans le zip, range le zip et cree l'issue. Aucun secret ici :
; l'exe peut etre extrait, il ne contient que l'adresse du Worker.
;
; Utilise par le signalement en jeu (BugReportUi.au3) et la fenetre de crash du
; launcher. Rapport envoye : l'appelant supprime le zip local. Echec : le zip
; reste dans reports\, le joueur peut l'envoyer lui-meme.
;
; Tests contre un Worker local (npx wrangler dev) : variable d'environnement
; TEACHERSTORY_REPORT_URL=http://localhost:8787/report. Comme pour le manifest
; du launcher, une adresse surchargee n'est acceptee qu'en HTTPS ou vers
; localhost.
;
; Module sans dependance locale : inclus par le launcher depuis son propre
; dossier (cf. BugReport.au3).

Global Const $BUGREPORTUPLOAD_DEFAULT_URL = "https://teacherstory-reports.teacherstory.workers.dev/report"
Global Const $BUGREPORTUPLOAD_URL_ENV = "TEACHERSTORY_REPORT_URL"
; Limite du Worker (MAX_REPORT_BYTES de worker\wrangler.toml) : au-dela, le
; zip n'est pas envoye.
Global Const $BUGREPORTUPLOAD_MAX_BYTES = 10485760
; Delais WinHttp (resolution DNS, connexion, envoi, reception), et attente
; totale au-dela de laquelle l'envoi est abandonne.
Global Const $BUGREPORTUPLOAD_RESOLVE_TIMEOUT_MS = 10000
Global Const $BUGREPORTUPLOAD_CONNECT_TIMEOUT_MS = 10000
Global Const $BUGREPORTUPLOAD_SEND_TIMEOUT_MS = 60000
Global Const $BUGREPORTUPLOAD_RECEIVE_TIMEOUT_MS = 30000
Global Const $BUGREPORTUPLOAD_TOTAL_TIMEOUT_MS = 120000

; Issue d'un envoi.
Global Enum _
        $BUGREPORTUPLOAD_SENT, _      ; rapport recu, issue creee
        $BUGREPORTUPLOAD_FAILED, _    ; reseau : Worker injoignable
        $BUGREPORTUPLOAD_BUSY, _      ; trop d'envois depuis cette connexion
        $BUGREPORTUPLOAD_TOO_LARGE, _ ; zip au-dela de la limite
        $BUGREPORTUPLOAD_TIMEOUT, _   ; pas de reponse dans les delais
        $BUGREPORTUPLOAD_SERVER, _    ; Worker en panne, ou reponse inattendue
        $BUGREPORTUPLOAD_REFUSED, _   ; rapport refuse par le Worker
        $BUGREPORTUPLOAD_CANCELLED    ; annule par le joueur

; Erreurs de BugReportUpload_Post (@error).
Global Enum $BUGREPORTUPLOAD_ERR_NETWORK = 1, $BUGREPORTUPLOAD_ERR_TIMEOUT, $BUGREPORTUPLOAD_ERR_CANCELLED

; Delai depasse, vu de WinHttp (ERROR_WINHTTP_TIMEOUT).
Global Const $BUGREPORTUPLOAD_COM_TIMEOUT = "80072EE2"

; Etape d'un envoi, la derniere atteinte etant celle de l'echec.
Global Enum _
        $BUGREPORTUPLOAD_STAGE_ZIP, _      ; lecture du zip
        $BUGREPORTUPLOAD_STAGE_URL, _      ; choix de l'adresse
        $BUGREPORTUPLOAD_STAGE_OBJECT, _   ; creation de l'objet WinHttp
        $BUGREPORTUPLOAD_STAGE_OPEN, _     ; preparation de la requete
        $BUGREPORTUPLOAD_STAGE_SEND, _     ; debut de l'envoi
        $BUGREPORTUPLOAD_STAGE_WAIT, _     ; resolution, connexion, envoi, attente
        $BUGREPORTUPLOAD_STAGE_RESPONSE    ; lecture de la reponse

; Releve du dernier envoi, pour les journaux (issue #1473). Il part avec les bug
; reports : ni chemin, ni adresse de proxy, ni corps d'une reponse (la page d'un
; proxy ou d'un portail peut nommer le joueur).
Global Enum _
        $BUGREPORTUPLOAD_TRACE_STAGE, _        ; $BUGREPORTUPLOAD_STAGE_*
        $BUGREPORTUPLOAD_TRACE_ZIP_BYTES, _    ; taille du zip, 0 si inconnue
        $BUGREPORTUPLOAD_TRACE_ELAPSED_MS, _   ; duree de l'envoi
        $BUGREPORTUPLOAD_TRACE_STATUS, _       ; code HTTP recu, 0 si aucun
        $BUGREPORTUPLOAD_TRACE_WORKER_ERROR, _ ; erreur du Worker et sa raison
        $BUGREPORTUPLOAD_TRACE_SERVER, _       ; en-tete Server (le Worker : cloudflare)
        $BUGREPORTUPLOAD_TRACE_CF_RAY, _       ; en-tete CF-RAY (absent : autre serveur)
        $BUGREPORTUPLOAD_TRACE_CONTENT_TYPE, _ ; type de la reponse (le Worker : json)
        $BUGREPORTUPLOAD_TRACE_COM_CODE, _     ; derniere erreur COM, en hexadecimal
        $BUGREPORTUPLOAD_TRACE_COM_TEXT, _     ; son texte, donne par Windows
        $BUGREPORTUPLOAD_TRACE_NETWORK, _      ; etat du reseau, apres un echec reseau
        $BUGREPORTUPLOAD_TRACE_MAX

Global $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_MAX]

; Envoie le zip $sZip. $sUserAgent : "TeacherStory/<version> (jeu|launcher)".
; $sRef recoit la reference du rapport renvoyee par le Worker ("" sinon).
; $sWaitFunc : nom d'une fonction appelee pendant l'attente, qui renvoie False
; pour annuler ("" = aucune). @extended : code HTTP recu, 0 si aucun. Le detail
; de l'envoi est dans $g_aBugReportUploadTrace.
; Bloquant jusqu'a la reponse ; les fenetres AutoIt restent dessinees (Sleep
; traite leurs messages), sauf pendant le releve du reseau qui suit un echec.
Func BugReportUpload_Send($sZip, $sUserAgent, ByRef $sRef, $sWaitFunc = "")
    $g_aBugReportUploadTrace = BugReportUpload_NewTrace()
    Local $hTimer = TimerInit()
    Local $iResult = __BugReportUpload_SendZip($sZip, $sUserAgent, $sRef, $sWaitFunc)
    $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_ELAPSED_MS] = Round(TimerDiff($hTimer))
    If BugReportUpload_IsNetworkFailure($iResult, $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_STAGE]) Then
        $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_NETWORK] = BugReportUpload_DescribeNetwork(BugReportUpload_GetUrl())
    EndIf
    Return SetExtended($g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_STATUS], $iResult)
EndFunc

; Releve vierge.
Func BugReportUpload_NewTrace()
    Local $aTrace[$BUGREPORTUPLOAD_TRACE_MAX]
    $aTrace[$BUGREPORTUPLOAD_TRACE_STAGE] = $BUGREPORTUPLOAD_STAGE_ZIP
    $aTrace[$BUGREPORTUPLOAD_TRACE_ZIP_BYTES] = 0
    $aTrace[$BUGREPORTUPLOAD_TRACE_ELAPSED_MS] = 0
    $aTrace[$BUGREPORTUPLOAD_TRACE_STATUS] = 0
    Return $aTrace
EndFunc

Func __BugReportUpload_SendZip($sZip, $sUserAgent, ByRef $sRef, $sWaitFunc)
    $sRef = ""
    Local $iSize = FileGetSize($sZip)
    If @error Or $iSize <= 0 Then Return $BUGREPORTUPLOAD_FAILED
    $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_ZIP_BYTES] = $iSize
    If $iSize > $BUGREPORTUPLOAD_MAX_BYTES Then Return $BUGREPORTUPLOAD_TOO_LARGE
    Local $hFile = FileOpen($sZip, 16)
    If $hFile = -1 Then Return $BUGREPORTUPLOAD_FAILED
    Local $bData = FileRead($hFile)
    FileClose($hFile)
    If BinaryLen($bData) <> $iSize Then Return $BUGREPORTUPLOAD_FAILED

    __BugReportUpload_SetStage($BUGREPORTUPLOAD_STAGE_URL)
    Local $sUrl = BugReportUpload_GetUrl()
    If $sUrl = "" Then Return $BUGREPORTUPLOAD_FAILED

    Local $iStatus = 0
    Local $sBody = ""
    If Not BugReportUpload_Post($sUrl, $bData, $sUserAgent, $iStatus, $sBody, $sWaitFunc) Then
        Return BugReportUpload_ResultFromError(@error, $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_COM_CODE])
    EndIf
    $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_STATUS] = $iStatus
    $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_WORKER_ERROR] = BugReportUpload_ParseError($sBody)
    Local $iResult = BugReportUpload_ResultFromStatus($iStatus)
    If $iResult = $BUGREPORTUPLOAD_SENT Then
        $sRef = BugReportUpload_ParseRef($sBody)
        ; Sans reference, la reponse ne vient pas du Worker (proxy, portail) : le
        ; rapport n'est pas recu, le zip local doit rester.
        If $sRef = "" Then $iResult = $BUGREPORTUPLOAD_SERVER
    EndIf
    Return $iResult
EndFunc

Func __BugReportUpload_SetStage($iStage)
    $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_STAGE] = $iStage
EndFunc

; L'echec vient-il du reseau (requete partie, aucune reponse lue) ?
Func BugReportUpload_IsNetworkFailure($iResult, $iStage)
    If $iStage < $BUGREPORTUPLOAD_STAGE_SEND Then Return False
    Return ($iResult = $BUGREPORTUPLOAD_FAILED Or $iResult = $BUGREPORTUPLOAD_TIMEOUT)
EndFunc

; Issue d'un envoi sans reponse HTTP : $iError d'un BugReportUpload_Post,
; $sComError la derniere erreur COM.
Func BugReportUpload_ResultFromError($iError, $sComError)
    If $iError = $BUGREPORTUPLOAD_ERR_CANCELLED Then Return $BUGREPORTUPLOAD_CANCELLED
    If $iError = $BUGREPORTUPLOAD_ERR_TIMEOUT Or $sComError = $BUGREPORTUPLOAD_COM_TIMEOUT Then Return $BUGREPORTUPLOAD_TIMEOUT
    Return $BUGREPORTUPLOAD_FAILED
EndFunc

; Adresse du Worker : surcharge de $BUGREPORTUPLOAD_URL_ENV si elle est
; autorisee, sinon l'adresse par defaut. "" si la surcharge est refusee.
Func BugReportUpload_GetUrl()
    Local $sOverride = EnvGet($BUGREPORTUPLOAD_URL_ENV)
    If $sOverride = "" Then Return $BUGREPORTUPLOAD_DEFAULT_URL
    If Not BugReportUpload_IsAllowedUrl($sOverride) Then Return ""
    Return $sOverride
EndFunc

; HTTPS, ou HTTP vers la machine elle-meme (Worker lance par wrangler dev).
Func BugReportUpload_IsAllowedUrl($sUrl)
    If StringRegExp($sUrl, '(?i)^https://[^/\s]+/\S*$') Then Return True
    Return StringRegExp($sUrl, '(?i)^http://(localhost|127\.0\.0\.1)(:\d+)?/\S*$') = 1
EndFunc

; Issue d'un envoi selon le code HTTP du Worker.
Func BugReportUpload_ResultFromStatus($iStatus)
    Switch $iStatus
        Case 200, 201
            Return $BUGREPORTUPLOAD_SENT
        Case 413
            Return $BUGREPORTUPLOAD_TOO_LARGE
        Case 429
            Return $BUGREPORTUPLOAD_BUSY
        Case 400 To 499
            Return $BUGREPORTUPLOAD_REFUSED
    EndSwitch
    Return $BUGREPORTUPLOAD_SERVER
EndFunc

; Cle de localisation de la raison d'un envoi en echec, pour le joueur (memes
; textes dans le jeu et le launcher).
Func BugReportUpload_GetFailureKey($iResult)
    Switch $iResult
        Case $BUGREPORTUPLOAD_BUSY
            Return "BugReport_SendBusy"
        Case $BUGREPORTUPLOAD_TOO_LARGE
            Return "BugReport_SendTooLarge"
        Case $BUGREPORTUPLOAD_TIMEOUT
            Return "BugReport_SendTimeout"
        Case $BUGREPORTUPLOAD_SERVER
            Return "BugReport_SendServer"
        Case $BUGREPORTUPLOAD_REFUSED
            Return "BugReport_SendRefused"
        Case $BUGREPORTUPLOAD_CANCELLED
            Return "BugReport_SendCancelled"
    EndSwitch
    Return "BugReport_SendFailed"
EndFunc

; Echec d'un envoi pour les journaux, en une ligne : issue, puis ce que le releve
; $aTrace contient.
Func BugReportUpload_DescribeFailure($iResult, $aTrace)
    Local $iStage = $aTrace[$BUGREPORTUPLOAD_TRACE_STAGE]
    Local $sText = BugReportUpload_DescribeResult($iResult)
    ; Rien n'est parti : la cause est sur le poste, pas sur le reseau.
    If $iResult = $BUGREPORTUPLOAD_FAILED And $iStage < $BUGREPORTUPLOAD_STAGE_SEND Then $sText = "echec sur le poste"
    $sText &= ", etape " & BugReportUpload_DescribeStage($iStage)
    If $aTrace[$BUGREPORTUPLOAD_TRACE_STATUS] <> 0 Then
        $sText &= ", HTTP " & $aTrace[$BUGREPORTUPLOAD_TRACE_STATUS] & _
                __BugReportUpload_Field("reponse", $aTrace[$BUGREPORTUPLOAD_TRACE_WORKER_ERROR]) & _
                __BugReportUpload_Field("serveur", $aTrace[$BUGREPORTUPLOAD_TRACE_SERVER]) & _
                __BugReportUpload_Field("CF-RAY", $aTrace[$BUGREPORTUPLOAD_TRACE_CF_RAY]) & _
                __BugReportUpload_Field("type", $aTrace[$BUGREPORTUPLOAD_TRACE_CONTENT_TYPE])
    EndIf
    If $aTrace[$BUGREPORTUPLOAD_TRACE_COM_CODE] <> "" Then
        $sText &= ", erreur 0x" & $aTrace[$BUGREPORTUPLOAD_TRACE_COM_CODE]
        If $aTrace[$BUGREPORTUPLOAD_TRACE_COM_TEXT] <> "" Then $sText &= " (" & $aTrace[$BUGREPORTUPLOAD_TRACE_COM_TEXT] & ")"
    EndIf
    $sText &= ", " & $aTrace[$BUGREPORTUPLOAD_TRACE_ELAPSED_MS] & " ms"
    If $aTrace[$BUGREPORTUPLOAD_TRACE_ZIP_BYTES] > 0 Then
        $sText &= ", zip " & Ceiling($aTrace[$BUGREPORTUPLOAD_TRACE_ZIP_BYTES] / 1024) & " Ko"
    EndIf
    If $aTrace[$BUGREPORTUPLOAD_TRACE_NETWORK] <> "" Then $sText &= ", " & $aTrace[$BUGREPORTUPLOAD_TRACE_NETWORK]
    Return $sText
EndFunc

Func __BugReportUpload_Field($sLabel, $sValue)
    Return ($sValue = "" ? "" : ", " & $sLabel & " " & $sValue)
EndFunc

Func BugReportUpload_DescribeStage($iStage)
    Switch $iStage
        Case $BUGREPORTUPLOAD_STAGE_ZIP
            Return "lecture du zip"
        Case $BUGREPORTUPLOAD_STAGE_URL
            Return "adresse du serveur"
        Case $BUGREPORTUPLOAD_STAGE_OBJECT
            Return "objet WinHttp"
        Case $BUGREPORTUPLOAD_STAGE_OPEN
            Return "preparation de la requete"
        Case $BUGREPORTUPLOAD_STAGE_SEND
            Return "envoi"
        Case $BUGREPORTUPLOAD_STAGE_WAIT
            Return "attente de la reponse"
    EndSwitch
    Return "lecture de la reponse"
EndFunc

; Issue d'un envoi en clair, pour les journaux.
Func BugReportUpload_DescribeResult($iResult)
    Switch $iResult
        Case $BUGREPORTUPLOAD_SENT
            Return "envoye"
        Case $BUGREPORTUPLOAD_BUSY
            Return "trop d'envois depuis cette connexion"
        Case $BUGREPORTUPLOAD_TOO_LARGE
            Return "rapport trop gros"
        Case $BUGREPORTUPLOAD_TIMEOUT
            Return "delai depasse"
        Case $BUGREPORTUPLOAD_SERVER
            Return "serveur en panne ou reponse inattendue"
        Case $BUGREPORTUPLOAD_REFUSED
            Return "rapport refuse par le serveur"
        Case $BUGREPORTUPLOAD_CANCELLED
            Return "annule par le joueur"
    EndSwitch
    Return "serveur injoignable"
EndFunc

; Reference du rapport dans la reponse {"ref": "0a1b2c3d"}, "" si absente.
Func BugReportUpload_ParseRef($sBody)
    Local $aMatch = StringRegExp($sBody, '"ref"\s*:\s*"([0-9a-f]{8})"', 1)
    If @error Then Return ""
    Return $aMatch[0]
EndFunc

; Erreur du Worker dans sa reponse {"error": "code", "detail": "raison"} :
; "code" ou "code (raison)", "" si la reponse n'en est pas une. Lettres
; seulement : rien d'autre ne peut venir d'une reponse etrangere.
Func BugReportUpload_ParseError($sBody)
    Local $aCode = StringRegExp($sBody, '^\s*\{"error"\s*:\s*"([a-z_]{1,40})"', 1)
    If @error Then Return ""
    Local $aDetail = StringRegExp($sBody, '"detail"\s*:\s*"([A-Za-z_.'' ]{1,60})"', 1)
    If @error Then Return $aCode[0]
    Return $aCode[0] & " (" & $aDetail[0] & ")"
EndFunc

; En-tetes d'une reponse utiles au releve, reduits a leur forme attendue : nom
; de logiciel sans la suite (un proxy peut y mettre son nom), identifiant
; Cloudflare, type sans parametres.
Func BugReportUpload_ReadHeaders($sHeaders, ByRef $aTrace)
    $aTrace[$BUGREPORTUPLOAD_TRACE_SERVER] = __BugReportUpload_Header($sHeaders, "Server", "[A-Za-z][A-Za-z_-]{0,39}")
    $aTrace[$BUGREPORTUPLOAD_TRACE_CF_RAY] = __BugReportUpload_Header($sHeaders, "CF-RAY", "[0-9a-f]{8,32}(?:-[A-Z]{3})?")
    $aTrace[$BUGREPORTUPLOAD_TRACE_CONTENT_TYPE] = __BugReportUpload_Header($sHeaders, "Content-Type", "[a-z]{1,20}/[a-z0-9.+-]{1,40}")
EndFunc

Func __BugReportUpload_Header($sHeaders, $sName, $sPattern)
    Local $aMatch = StringRegExp($sHeaders, "(?im)^" & $sName & ":[ \t]*(" & $sPattern & ")", 1)
    If @error Then Return ""
    Return $aMatch[0]
EndFunc

; Etat du reseau apres un echec : ce que le DNS donne pour l'hote de $sUrl, et la
; presence (jamais l'adresse) d'un proxy. WinHttp n'utilise pas le proxy de
; Windows, que le navigateur et les telechargements du launcher utilisent. Une
; adresse 0.0.0.0, 127.0.0.1 ou privee trahit un filtre DNS.
Func BugReportUpload_DescribeNetwork($sUrl)
    Local $sDns = ""
    Local $aHost = StringRegExp($sUrl, "(?i)^https?://([^/:\s]+)", 1)
    If Not @error Then $sDns = BugReportUpload_ResolveHost($aHost[0])
    Return ($sDns = "" ? "" : "DNS " & $sDns & ", ") & "proxy Windows " & BugReportUpload_GetWindowsProxy() & _
            ", proxy WinHttp " & BugReportUpload_GetWinHttpProxy()
EndFunc

; Adresses IPv4 de $sHost separees par " + ", ou "echec <code Windows>" (9003 :
; nom inconnu, 1460 : DNS muet). "" si $sHost est deja une adresse. Bloquant :
; quelques secondes si le DNS ne repond pas.
Func BugReportUpload_ResolveHost($sHost)
    If StringRegExp($sHost, "^[\d.]+$") Then Return ""
    ; 1 = DNS_TYPE_A.
    Local $aRet = DllCall("dnsapi.dll", "long", "DnsQuery_W", "wstr", $sHost, "word", 1, "dword", 0, "ptr", 0, "ptr*", 0, "ptr", 0)
    If @error Then Return "illisible"
    If $aRet[0] <> 0 Then Return "echec " & $aRet[0]

    Local $sAddresses = ""
    Local $pRecord = $aRet[5]
    While $pRecord <> 0
        ; DNS_RECORD ; un alias (CNAME) peut preceder les adresses.
        Local $tRecord = DllStructCreate("ptr Next;ptr Name;word Type;word DataLength;dword Flags;dword Ttl;dword Reserved;byte Ip[4]", $pRecord)
        If DllStructGetData($tRecord, "Type") = 1 Then
            $sAddresses &= ($sAddresses = "" ? "" : " + ") & DllStructGetData($tRecord, "Ip", 1) & "." & DllStructGetData($tRecord, "Ip", 2) & _
                    "." & DllStructGetData($tRecord, "Ip", 3) & "." & DllStructGetData($tRecord, "Ip", 4)
        EndIf
        $pRecord = DllStructGetData($tRecord, "Next")
    WEnd
    ; 1 = DnsFreeRecordList.
    DllCall("dnsapi.dll", "none", "DnsFree", "ptr", $aRet[5], "int", 1)
    Return ($sAddresses = "" ? "sans adresse" : $sAddresses)
EndFunc

; Proxy de Windows (celui du navigateur) : "oui", "script" ou "non".
Func BugReportUpload_GetWindowsProxy()
    Local Const $sKey = "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings"
    If RegRead($sKey, "ProxyEnable") = 1 Then Return "oui"
    If RegRead($sKey, "AutoConfigURL") <> "" Then Return "script"
    Return "non"
EndFunc

; Proxy de WinHttp (netsh winhttp), celui que l'envoi utilise : "oui", "non" ou
; "illisible".
Func BugReportUpload_GetWinHttpProxy()
    Local $tInfo = DllStructCreate("dword AccessType;ptr Proxy;ptr Bypass")
    Local $aRet = DllCall("winhttp.dll", "bool", "WinHttpGetDefaultProxyConfiguration", "struct*", $tInfo)
    If @error Then Return "illisible"
    If Not $aRet[0] Then Return "illisible"
    Local $aStrings[2] = [DllStructGetData($tInfo, "Proxy"), DllStructGetData($tInfo, "Bypass")]
    For $i = 0 To 1
        If $aStrings[$i] <> 0 Then DllCall("kernel32.dll", "ptr", "GlobalFree", "ptr", $aStrings[$i])
    Next
    ; 3 = WINHTTP_ACCESS_TYPE_NAMED_PROXY.
    Return (DllStructGetData($tInfo, "AccessType") = 3 ? "oui" : "non")
EndFunc

; POST de $bData par WinHttp en mode asynchrone : l'attente se fait par petits
; Sleep, pendant lesquels AutoIt traite les messages des fenetres. True si une
; reponse HTTP est arrivee ($iStatus, $sBody), False sinon, @error disant
; pourquoi ($BUGREPORTUPLOAD_ERR_*).
;
; Gestionnaire d'erreur COM local : sans lui, une coupure reseau (erreur COM
; levee par Send ou WaitForResponse) serait une erreur fatale AutoIt, donc un
; crash. Il est actif jusqu'a la fin de la fonction, ou chaque appel COM est
; suivi d'un test de @error.
Func BugReportUpload_Post($sUrl, $bData, $sUserAgent, ByRef $iStatus, ByRef $sBody, $sWaitFunc = "")
    Local $oComError = ObjEvent("AutoIt.Error", "__BugReportUpload_OnComError")
    #forceref $oComError
    __BugReportUpload_SetStage($BUGREPORTUPLOAD_STAGE_OBJECT)
    Local $oHttp = ObjCreate("WinHttp.WinHttpRequest.5.1")
    If @error Or Not IsObj($oHttp) Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)

    __BugReportUpload_SetStage($BUGREPORTUPLOAD_STAGE_OPEN)
    $oHttp.Open("POST", $sUrl, True)
    If @error Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)
    $oHttp.SetTimeouts($BUGREPORTUPLOAD_RESOLVE_TIMEOUT_MS, $BUGREPORTUPLOAD_CONNECT_TIMEOUT_MS, _
            $BUGREPORTUPLOAD_SEND_TIMEOUT_MS, $BUGREPORTUPLOAD_RECEIVE_TIMEOUT_MS)
    $oHttp.SetRequestHeader("Content-Type", "application/zip")
    $oHttp.SetRequestHeader("User-Agent", $sUserAgent)
    __BugReportUpload_SetStage($BUGREPORTUPLOAD_STAGE_SEND)
    $oHttp.Send($bData)
    If @error Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)
    __BugReportUpload_SetStage($BUGREPORTUPLOAD_STAGE_WAIT)

    Local $hTimer = TimerInit()
    While 1
        Local $bDone = $oHttp.WaitForResponse(0)
        If @error Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)
        If $bDone Then ExitLoop
        If TimerDiff($hTimer) > $BUGREPORTUPLOAD_TOTAL_TIMEOUT_MS Then
            $oHttp.Abort()
            Return SetError($BUGREPORTUPLOAD_ERR_TIMEOUT, 0, False)
        EndIf
        If $sWaitFunc <> "" Then
            If Not Call($sWaitFunc) Then
                $oHttp.Abort()
                Return SetError($BUGREPORTUPLOAD_ERR_CANCELLED, 0, False)
            EndIf
        EndIf
        Sleep(50)
    WEnd

    __BugReportUpload_SetStage($BUGREPORTUPLOAD_STAGE_RESPONSE)
    $iStatus = $oHttp.Status
    If @error Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)
    ; Tous les en-tetes d'un coup : en demander un absent leverait une erreur COM.
    Local $sHeaders = $oHttp.GetAllResponseHeaders()
    If Not @error Then BugReportUpload_ReadHeaders($sHeaders, $g_aBugReportUploadTrace)
    $sBody = $oHttp.ResponseText
    If @error Then $sBody = ""
    Return True
EndFunc

; L'erreur est lue par l'appelant dans @error ; son code et son texte vont au
; releve.
Func __BugReportUpload_OnComError($oError)
    ; Le code de WinHttp est dans retcode ; number vaut 0x80020009 (exception) et
    ; scode reste nul.
    Local $iCode = $oError.retcode
    If $iCode = 0 Then $iCode = $oError.number
    $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_COM_CODE] = Hex($iCode, 8)
    Local $sText = StringStripWS($oError.description, 3)
    If $sText = "" Then $sText = StringStripWS($oError.windescription, 3)
    $g_aBugReportUploadTrace[$BUGREPORTUPLOAD_TRACE_COM_TEXT] = StringLeft(StringRegExpReplace($sText, "\s+", " "), 120)
EndFunc
