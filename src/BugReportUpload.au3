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

; Derniere erreur COM d'un envoi, en hexadecimal ("" si aucune) : ecrite par le
; gestionnaire d'erreur COM, lue pour le resultat et les journaux.
Global $g_sBugReportUploadComError = ""

; Envoie le zip $sZip. $sUserAgent : "TeacherStory/<version> (jeu|launcher)".
; $sRef recoit la reference du rapport renvoyee par le Worker ("" sinon).
; $sWaitFunc : nom d'une fonction appelee pendant l'attente, qui renvoie False
; pour annuler ("" = aucune). @extended : code HTTP recu, 0 si aucun.
; Bloquant jusqu'a la reponse ; les fenetres AutoIt restent dessinees (Sleep
; traite leurs messages).
Func BugReportUpload_Send($sZip, $sUserAgent, ByRef $sRef, $sWaitFunc = "")
    $sRef = ""
    $g_sBugReportUploadComError = ""
    Local $iSize = FileGetSize($sZip)
    If @error Or $iSize <= 0 Then Return $BUGREPORTUPLOAD_FAILED
    If $iSize > $BUGREPORTUPLOAD_MAX_BYTES Then Return $BUGREPORTUPLOAD_TOO_LARGE
    Local $sUrl = BugReportUpload_GetUrl()
    If $sUrl = "" Then Return $BUGREPORTUPLOAD_FAILED

    Local $hFile = FileOpen($sZip, 16)
    If $hFile = -1 Then Return $BUGREPORTUPLOAD_FAILED
    Local $bData = FileRead($hFile)
    FileClose($hFile)
    If BinaryLen($bData) <> $iSize Then Return $BUGREPORTUPLOAD_FAILED

    Local $iStatus = 0
    Local $sBody = ""
    If Not BugReportUpload_Post($sUrl, $bData, $sUserAgent, $iStatus, $sBody, $sWaitFunc) Then
        Return BugReportUpload_ResultFromError(@error, $g_sBugReportUploadComError)
    EndIf
    Local $iResult = BugReportUpload_ResultFromStatus($iStatus)
    If $iResult = $BUGREPORTUPLOAD_SENT Then
        $sRef = BugReportUpload_ParseRef($sBody)
        ; Sans reference, la reponse ne vient pas du Worker (proxy, portail) : le
        ; rapport n'est pas recu, le zip local doit rester.
        If $sRef = "" Then $iResult = $BUGREPORTUPLOAD_SERVER
    EndIf
    Return SetExtended($iStatus, $iResult)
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

; Echec d'un envoi pour les journaux : issue, code HTTP ou erreur COM.
Func BugReportUpload_DescribeFailure($iResult, $iStatus, $sComError)
    Local $sDetail = ""
    If $iStatus <> 0 Then
        $sDetail = ", HTTP " & $iStatus
    ElseIf $sComError <> "" Then
        $sDetail = ", erreur 0x" & $sComError
    EndIf
    Return BugReportUpload_DescribeResult($iResult) & $sDetail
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
    Local $oHttp = ObjCreate("WinHttp.WinHttpRequest.5.1")
    If @error Or Not IsObj($oHttp) Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)

    $oHttp.Open("POST", $sUrl, True)
    If @error Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)
    $oHttp.SetTimeouts($BUGREPORTUPLOAD_RESOLVE_TIMEOUT_MS, $BUGREPORTUPLOAD_CONNECT_TIMEOUT_MS, _
            $BUGREPORTUPLOAD_SEND_TIMEOUT_MS, $BUGREPORTUPLOAD_RECEIVE_TIMEOUT_MS)
    $oHttp.SetRequestHeader("Content-Type", "application/zip")
    $oHttp.SetRequestHeader("User-Agent", $sUserAgent)
    $oHttp.Send($bData)
    If @error Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)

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

    $iStatus = $oHttp.Status
    If @error Then Return SetError($BUGREPORTUPLOAD_ERR_NETWORK, 0, False)
    $sBody = $oHttp.ResponseText
    If @error Then $sBody = ""
    Return True
EndFunc

; L'erreur est lue par l'appelant dans @error ; seul son code est retenu.
Func __BugReportUpload_OnComError($oError)
    $g_sBugReportUploadComError = Hex($oError.scode, 8)
EndFunc
