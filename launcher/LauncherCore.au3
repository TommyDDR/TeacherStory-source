#include-once
#include <Crypt.au3>
#include <InetConstants.au3>
#include <AutoItConstants.au3>
#include <Misc.au3>
#include <WinAPIHObj.au3>
#include "..\src\Log.au3"

; Coeur du launcher de Teacher Story (issue #1093) : toute la logique de mise a
; jour et de capture des crashs du jeu (#1095), sans interface, pour etre testee
; hors du launcher (tests\test_launcher).
;
; Installation (dossier choisi par le joueur, qui doit etre modifiable) :
;
;   TeacherStory\
;     TeacherStory.exe        ce launcher
;     LICENCE.txt
;     launcher.ini            facultatif : [update] manifest_url=... (tests)
;     game\                   le jeu : TeacherStoryGame.exe, DLL, assets, lang
;
; Une mise a jour telecharge le zip complet d'une version (meme structure, sous
; un dossier racine TeacherStory\), verifie taille et SHA-256, l'extrait dans
; update.tmp\ A COTE de game\ (meme disque : la bascule n'est qu'un renommage),
; puis remplace game\ et, si sa version differe, le launcher lui-meme. Chaque
; zip contient le launcher : il ne peut jamais etre trop ancien pour installer
; une version, d'ou l'absence de version minimale de launcher dans le manifest.

Global Const $LAUNCHER_EXE = "TeacherStory.exe"
Global Const $LAUNCHER_GAME_DIR = "game"
Global Const $LAUNCHER_GAME_EXE = "TeacherStoryGame.exe"
Global Const $LAUNCHER_PACKAGE_ROOT = "TeacherStory"
Global Const $LAUNCHER_STAGING_DIR = "update.tmp"
Global Const $LAUNCHER_OLD_SUFFIX = ".old"
Global Const $LAUNCHER_NEW_SUFFIX = ".new"
; Releases compilees et attestees par GitHub Actions dans le depot public des
; sources (issue #1511). Les launchers anterieurs lisent encore l'ancien depot
; TeacherStory-releases, archive sur la version de transition qui installe
; celui-ci.
Global Const $LAUNCHER_DEFAULT_MANIFEST_URL = "https://github.com/TommyDDR/TeacherStory-source/releases/latest/download/latest.json"

; Telechargement (issue #1469) : causes d'un echec (@error de Launcher_Download),
; delai sans octet recu avant abandon, nombre d'essais et pause entre eux.
Global Enum $LAUNCHER_DOWNLOAD_ERR_FAILED = 1, $LAUNCHER_DOWNLOAD_ERR_CANCELLED, $LAUNCHER_DOWNLOAD_ERR_TIMEOUT, $LAUNCHER_DOWNLOAD_ERR_STALLED
Global Const $LAUNCHER_DOWNLOAD_STALL_MS = 30000
Global Const $LAUNCHER_DOWNLOAD_ATTEMPTS = 3
Global Const $LAUNCHER_DOWNLOAD_RETRY_MS = 2000

; Place d'un jeu extrait, en multiple de la taille du zip (1,2 mesure pour la
; 1.2.0 : les ressources sont deja compressees), marge comprise.
Global Const $LAUNCHER_EXTRACT_RATIO = 2

; Capture des crashs (issue #1095).
Global Const $LAUNCHER_EXIT_CODE_UNKNOWN = -1
Global Const $LAUNCHER_PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
Global Const $LAUNCHER_CRASH_MESSAGE_LINES = 20

; Manifest latest.json, une fois lu.
Global Enum _
        $MANIFEST_VERSION, _
        $MANIFEST_URL, _
        $MANIFEST_SHA256, _
        $MANIFEST_SIZE, _
        $MANIFEST_NOTES, _
        $MANIFEST_MAX

; --- Versions ------------------------------------------------------------------

Func Launcher_IsValidVersion($sVersion)
    Return StringRegExp($sVersion, '^\d+\.\d+\.\d+$') = 1
EndFunc

; Compare deux versions x.y.z : -1, 0 ou 1 (comparaison numerique par champ).
Func Launcher_CompareVersions($sA, $sB)
    Local $aA = StringSplit($sA, ".", 2)
    Local $aB = StringSplit($sB, ".", 2)
    For $i = 0 To 2
        Local $iA = ($i < UBound($aA) ? Int($aA[$i]) : 0)
        Local $iB = ($i < UBound($aB) ? Int($aB[$i]) : 0)
        If $iA > $iB Then Return 1
        If $iA < $iB Then Return -1
    Next
    Return 0
EndFunc

; Version x.y.z d'une FileVersion d'exe (x.y.z.0), "" si illisible.
Func Launcher_VersionFromFileVersion($sFileVersion)
    Local $aMatch = StringRegExp($sFileVersion, '^(\d+\.\d+\.\d+)(\.\d+)?$', 1)
    If @error Then Return ""
    Return $aMatch[0]
EndFunc

; Version du jeu installe dans $sInstallDir, "" si absent.
Func Launcher_GetInstalledGameVersion($sInstallDir)
    Local $sExe = $sInstallDir & "\" & $LAUNCHER_GAME_DIR & "\" & $LAUNCHER_GAME_EXE
    If Not FileExists($sExe) Then Return ""
    Return Launcher_VersionFromFileVersion(FileGetVersion($sExe))
EndFunc

; --- Manifest ------------------------------------------------------------------

; Lit le JSON plat de latest.json dans $aManifest. False si une cle manque ou
; si une valeur est invalide (version x.y.z, URL, SHA-256 hexadecimal, taille).
; Pas de lecteur JSON en AutoIt : le format, produit par tools\build_release.ps1,
; est fixe, et chaque cle est lue par motif. Notes : celles de la langue $sLocale
; ("notes_en", "notes_es", facultatives), sinon "notes" (francais).
Func Launcher_ParseManifest($sJson, ByRef $aManifest, $sLocale = "")
    Local $aOut[$MANIFEST_MAX]
    $aOut[$MANIFEST_VERSION] = __Launcher_JsonString($sJson, "version")
    $aOut[$MANIFEST_URL] = __Launcher_JsonString($sJson, "url")
    $aOut[$MANIFEST_SHA256] = StringLower(__Launcher_JsonString($sJson, "sha256"))
    $aOut[$MANIFEST_NOTES] = ($sLocale = "" ? "" : __Launcher_JsonString($sJson, "notes_" & $sLocale))
    If $aOut[$MANIFEST_NOTES] = "" Then $aOut[$MANIFEST_NOTES] = __Launcher_JsonString($sJson, "notes")
    Local $aSize = StringRegExp($sJson, '"size"\s*:\s*(\d+)', 1)
    $aOut[$MANIFEST_SIZE] = (@error ? 0 : Number($aSize[0]))

    If Not Launcher_IsValidVersion($aOut[$MANIFEST_VERSION]) Then Return False
    If $aOut[$MANIFEST_URL] = "" Then Return False
    If Not StringRegExp($aOut[$MANIFEST_SHA256], '^[0-9a-f]{64}$') Then Return False
    If $aOut[$MANIFEST_SIZE] <= 0 Then Return False
    $aManifest = $aOut
    Return True
EndFunc

; Valeur chaine de la cle $sKey (echappements JSON decodes), "" si absente.
Func __Launcher_JsonString($sJson, $sKey)
    Local $aMatch = StringRegExp($sJson, '"' & $sKey & '"\s*:\s*"((?:[^"\\]|\\.)*)"', 1)
    If @error Then Return ""
    Return Launcher_JsonUnescape($aMatch[0])
EndFunc

; Decode les echappements JSON : \n \r \t \" \\ \/ et \uXXXX.
Func Launcher_JsonUnescape($sValue)
    Local $sOut = ""
    Local $iLen = StringLen($sValue)
    Local $i = 1
    While $i <= $iLen
        Local $sChar = StringMid($sValue, $i, 1)
        If $sChar <> "\" Or $i = $iLen Then
            $sOut &= $sChar
            $i += 1
            ContinueLoop
        EndIf
        Local $sNext = StringMid($sValue, $i + 1, 1)
        Switch $sNext
            Case "n"
                $sOut &= @LF
            Case "r"
                $sOut &= @CR
            Case "t"
                $sOut &= @TAB
            Case "u"
                $sOut &= ChrW(Dec(StringMid($sValue, $i + 2, 4)))
                $i += 4
            Case Else
                $sOut &= $sNext
        EndSwitch
        $i += 2
    WEnd
    Return $sOut
EndFunc

; HTTPS toujours. Avec $bAllowLocal (adresse de manifest surchargee pour les
; tests), aussi http://localhost, http://127.0.0.1 et les chemins locaux.
Func Launcher_IsAllowedUrl($sUrl, $bAllowLocal)
    If StringRegExp($sUrl, '(?i)^https://[^/\s]+/') Then Return True
    If Not $bAllowLocal Then Return False
    If StringRegExp($sUrl, '(?i)^http://(localhost|127\.0\.0\.1)(:\d+)?/') Then Return True
    Return Launcher_IsLocalSource($sUrl)
EndFunc

; Chemin local (pas une URL http/https).
Func Launcher_IsLocalSource($sSource)
    Return Not StringRegExp($sSource, '(?i)^https?://')
EndFunc

; Chemin disque d'une source locale ("file:///C:/..." accepte).
Func Launcher_LocalPath($sSource)
    Return StringReplace(StringRegExpReplace($sSource, '(?i)^file:/{2,3}', ""), "/", "\")
EndFunc

; --- Telechargement et verification ---------------------------------------------

; Telecharge $sSource dans $sDest (copie si source locale). $iTimeoutMs : delai
; maximal sans fin de transfert (0 = aucun). $sProgressFunc : nom d'une fonction
; appelee avec (octets recus, octets attendus) pendant le transfert, et qui
; renvoie False pour annuler ("" = aucune). $iStallMs : delai maximal sans octet
; recu (0 = aucun). True si le fichier est complet, False sinon, @error disant
; pourquoi ($LAUNCHER_DOWNLOAD_ERR_*).
Func Launcher_Download($sSource, $sDest, $iTimeoutMs = 0, $sProgressFunc = "", $iStallMs = 0)
    FileDelete($sDest)
    If Launcher_IsLocalSource($sSource) Then
        If FileCopy(Launcher_LocalPath($sSource), $sDest, 1 + 8) = 1 Then Return True
        Return SetError($LAUNCHER_DOWNLOAD_ERR_FAILED, 0, False)
    EndIf

    Local $hDownload = InetGet($sSource, $sDest, $INET_FORCERELOAD, $INET_DOWNLOADBACKGROUND)
    If $hDownload = 0 Then Return SetError($LAUNCHER_DOWNLOAD_ERR_FAILED, 0, False)
    Local $hTimer = TimerInit()
    Local $hStallTimer = TimerInit()
    Local $iLastRead = 0
    Local $iError = 0
    While Not InetGetInfo($hDownload, $INET_DOWNLOADCOMPLETE)
        Local $iRead = InetGetInfo($hDownload, $INET_DOWNLOADREAD)
        If $iRead <> $iLastRead Then
            $iLastRead = $iRead
            $hStallTimer = TimerInit()
        EndIf
        If $iTimeoutMs > 0 And TimerDiff($hTimer) > $iTimeoutMs Then
            $iError = $LAUNCHER_DOWNLOAD_ERR_TIMEOUT
        ElseIf $iStallMs > 0 And TimerDiff($hStallTimer) > $iStallMs Then
            $iError = $LAUNCHER_DOWNLOAD_ERR_STALLED
        ElseIf $sProgressFunc <> "" Then
            If Not Call($sProgressFunc, $iRead, InetGetInfo($hDownload, $INET_DOWNLOADSIZE)) Then $iError = $LAUNCHER_DOWNLOAD_ERR_CANCELLED
        EndIf
        If $iError <> 0 Then ExitLoop
        Sleep(20)
    WEnd
    If $iError = 0 And Not InetGetInfo($hDownload, $INET_DOWNLOADSUCCESS) Then $iError = $LAUNCHER_DOWNLOAD_ERR_FAILED
    InetClose($hDownload)
    If $iError = 0 And Not FileExists($sDest) Then $iError = $LAUNCHER_DOWNLOAD_ERR_FAILED
    If $iError <> 0 Then
        FileDelete($sDest)
        Return SetError($iError, 0, False)
    EndIf
    Return True
EndFunc

; Launcher_Download en $iAttempts essais au plus, separes de $iRetryMs.
; $sAttemptFunc : nom d'une fonction appelee avec (numero, nombre d'essais) avant
; chaque nouvel essai ("" = aucune). $sProgressFunc est aussi appelee pendant la
; pause, pour pouvoir annuler. @error : cause du dernier echec.
Func Launcher_DownloadWithRetries($sSource, $sDest, $iAttempts, $iRetryMs, $iStallMs, $sProgressFunc = "", $sAttemptFunc = "")
    For $iAttempt = 1 To $iAttempts
        If $iAttempt > 1 Then
            If $sAttemptFunc <> "" Then Call($sAttemptFunc, $iAttempt, $iAttempts)
            Local $hPause = TimerInit()
            While TimerDiff($hPause) < $iRetryMs
                If $sProgressFunc <> "" Then
                    If Not Call($sProgressFunc, 0, 0) Then Return SetError($LAUNCHER_DOWNLOAD_ERR_CANCELLED, 0, False)
                EndIf
                Sleep(20)
            WEnd
        EndIf
        If Launcher_Download($sSource, $sDest, 0, $sProgressFunc, $iStallMs) Then Return True
        Local $iError = @error
        If $iError = $LAUNCHER_DOWNLOAD_ERR_CANCELLED Then Return SetError($iError, 0, False)
        Log_Warn("Telechargement : essai " & $iAttempt & "/" & $iAttempts & " en echec (" & Launcher_DescribeDownloadError($iError) & ")")
    Next
    Return SetError($iError, 0, False)
EndFunc

; Cause d'un telechargement en echec, pour les journaux.
Func Launcher_DescribeDownloadError($iError)
    Switch $iError
        Case $LAUNCHER_DOWNLOAD_ERR_CANCELLED
            Return "annule"
        Case $LAUNCHER_DOWNLOAD_ERR_TIMEOUT
            Return "delai depasse"
        Case $LAUNCHER_DOWNLOAD_ERR_STALLED
            Return "plus aucune donnee recue"
    EndSwitch
    Return "connexion impossible ou interrompue"
EndFunc

; Espace disque manquant, en Mo (0 : il y en a assez), pour telecharger un zip
; de $iZipBytes octets dans $sUpdateDir et l'extraire dans $sInstallDir. Espace
; illisible (partage reseau...) : suppose suffisant.
Func Launcher_GetMissingSpaceMb($iZipBytes, $sUpdateDir, $sInstallDir)
    Local $nFreeUpdate = DriveSpaceFree($sUpdateDir)
    If @error Then $nFreeUpdate = -1
    Local $nFreeInstall = DriveSpaceFree($sInstallDir)
    If @error Then $nFreeInstall = -1
    Return Launcher_ComputeMissingSpaceMb($iZipBytes, (StringLeft($sUpdateDir, 2) = StringLeft($sInstallDir, 2)), $nFreeUpdate, $nFreeInstall)
EndFunc

; Calcul de Launcher_GetMissingSpaceMb : espaces libres en Mo, -1 si inconnus.
Func Launcher_ComputeMissingSpaceMb($iZipBytes, $bSameDrive, $nFreeUpdate, $nFreeInstall)
    Local $nZip = $iZipBytes / 1048576
    Local $nExtracted = $nZip * $LAUNCHER_EXTRACT_RATIO
    If $bSameDrive Then Return __Launcher_MissingMb($nZip + $nExtracted, $nFreeInstall)
    Local $iUpdate = __Launcher_MissingMb($nZip, $nFreeUpdate)
    Local $iInstall = __Launcher_MissingMb($nExtracted, $nFreeInstall)
    Return ($iUpdate > $iInstall ? $iUpdate : $iInstall)
EndFunc

Func __Launcher_MissingMb($nNeeded, $nFree)
    If $nFree < 0 Or $nFree >= $nNeeded Then Return 0
    Return Ceiling($nNeeded - $nFree)
EndFunc

; Texte d'une source (manifest), "" en cas d'echec ou de delai depasse.
Func Launcher_FetchText($sSource, $iTimeoutMs)
    Local $sTemp = @TempDir & "\teacherstory_manifest_" & @AutoItPID & ".json"
    If Not Launcher_Download($sSource, $sTemp, $iTimeoutMs) Then Return ""
    Local $hFile = FileOpen($sTemp, 256)
    Local $sText = FileRead($hFile)
    FileClose($hFile)
    FileDelete($sTemp)
    Return $sText
EndFunc

; SHA-256 d'un fichier en hexadecimal minuscule, "" si illisible.
Func Launcher_HashFileSha256($sPath)
    Local $bHash = _Crypt_HashFile($sPath, $CALG_SHA_256)
    If @error Then Return ""
    Return StringLower(StringTrimLeft(String($bHash), 2))
EndFunc

; Le fichier a la taille et l'empreinte annoncees par le manifest.
Func Launcher_VerifyPackage($sZip, $iExpectedSize, $sExpectedSha256)
    If Not FileExists($sZip) Then Return False
    If FileGetSize($sZip) <> $iExpectedSize Then Return False
    Return Launcher_HashFileSha256($sZip) = StringLower($sExpectedSha256)
EndFunc

; --- Installation ------------------------------------------------------------------

; Extrait le zip dans $sStagingDir (vide au prealable) par le tar.exe de Windows.
; True si le paquet extrait contient bien le jeu.
Func Launcher_ExtractPackage($sZip, $sStagingDir)
    DirRemove($sStagingDir, 1)
    If Not DirCreate($sStagingDir) Then Return False
    Local $iExit = RunWait('"' & @SystemDir & '\tar.exe" -xf "' & $sZip & '" -C "' & $sStagingDir & '"', "", @SW_HIDE)
    If @error Or $iExit <> 0 Then Return False
    Return (FileExists(Launcher_GetStagedRoot($sStagingDir) & "\" & $LAUNCHER_GAME_DIR & "\" & $LAUNCHER_GAME_EXE) = 1)
EndFunc

Func Launcher_GetStagedRoot($sStagingDir)
    Return $sStagingDir & "\" & $LAUNCHER_PACKAGE_ROOT
EndFunc

; Remplace game\ par celui du paquet extrait. game\ est d'abord renomme en
; game.old\ : en cas d'echec du remplacement, il est remis en place et rien n'a
; change. game.old\ est supprime aussitot si possible, sinon au lancement
; suivant (Launcher_CleanupLeftovers). Une coupure entre les deux renommages est
; reparee au lancement suivant (Launcher_RestoreInterruptedUpdate). False si le
; jeu n'a pas ete remplace.
Func Launcher_ApplyUpdate($sInstallDir, $sStagingDir)
    Local $sGame = $sInstallDir & "\" & $LAUNCHER_GAME_DIR
    Local $sOld = $sGame & $LAUNCHER_OLD_SUFFIX
    Local $sStagedRoot = Launcher_GetStagedRoot($sStagingDir)
    Local $sNewGame = $sStagedRoot & "\" & $LAUNCHER_GAME_DIR
    If Not FileExists($sNewGame & "\" & $LAUNCHER_GAME_EXE) Then Return False

    If FileExists($sGame & "\" & $LAUNCHER_GAME_EXE) Then
        If FileExists($sOld) Then DirRemove($sOld, 1)
        If FileExists($sOld) Then Return False
        ; Echoue si un fichier du jeu est ouvert (jeu lance a cote du launcher).
        If Not DirMove($sGame, $sOld) Then Return False
    ElseIf FileExists($sGame) Then
        ; Sans son exe, game\ n'est pas un jeu ; game.old\, s'il existe, en est
        ; alors la seule copie et n'est pas touche.
        DirRemove($sGame, 1)
        If FileExists($sGame) Then Return False
    EndIf
    If Not DirMove($sNewGame, $sGame) Then
        If FileExists($sOld) Then
            If FileExists($sGame) Then DirRemove($sGame, 1)
            If Not DirMove($sOld, $sGame) Then Log_Error("Jeu precedent non remis en place : il le sera au prochain lancement")
        EndIf
        Return False
    EndIf

    If FileExists($sStagedRoot & "\LICENCE.txt") Then FileCopy($sStagedRoot & "\LICENCE.txt", $sInstallDir & "\LICENCE.txt", 1)
    DirRemove($sOld, 1)
    Return True
EndFunc

; Le launcher du paquet extrait differe-t-il de celui en cours ($sCurrentExe) ?
Func Launcher_NeedsSelfUpdate($sCurrentExe, $sStagingDir)
    Local $sNewExe = Launcher_GetStagedRoot($sStagingDir) & "\" & $LAUNCHER_EXE
    If Not FileExists($sNewExe) Then Return False
    Return FileGetVersion($sNewExe) <> FileGetVersion($sCurrentExe)
EndFunc

; Remplace l'exe en cours d'execution : Windows interdit de l'ecraser mais
; autorise de le renommer. Le nouveau est d'abord copie en entier en <exe>.new :
; la bascule ne tient plus qu'a deux renommages. L'ancien devient <exe>.old
; (supprime au lancement suivant). En cas d'echec, l'ancien est remis.
Func Launcher_ReplaceSelf($sCurrentExe, $sStagingDir)
    Local $sNewExe = Launcher_GetStagedRoot($sStagingDir) & "\" & $LAUNCHER_EXE
    Local $sOld = $sCurrentExe & $LAUNCHER_OLD_SUFFIX
    Local $sReady = $sCurrentExe & $LAUNCHER_NEW_SUFFIX
    If Not FileCopy($sNewExe, $sReady, 1) Or FileGetSize($sReady) <> FileGetSize($sNewExe) Then
        FileDelete($sReady)
        Return False
    EndIf
    FileDelete($sOld)
    If Not FileMove($sCurrentExe, $sOld, 1) Then
        FileDelete($sReady)
        Return False
    EndIf
    If Not FileMove($sReady, $sCurrentExe, 1) Then
        FileMove($sOld, $sCurrentExe, 1)
        FileDelete($sReady)
        Return False
    EndIf
    Return True
EndFunc

; Mise a jour coupee (launcher tue, panne de courant) entre le renommage de
; game\ en game.old\ et l'arrivee du nouveau jeu : game.old\ est la seule copie
; du jeu, elle est remise en place. True si c'est fait.
Func Launcher_RestoreInterruptedUpdate($sInstallDir)
    Local $sGame = $sInstallDir & "\" & $LAUNCHER_GAME_DIR
    Local $sOld = $sGame & $LAUNCHER_OLD_SUFFIX
    If FileExists($sGame & "\" & $LAUNCHER_GAME_EXE) Then Return False
    If Not FileExists($sOld & "\" & $LAUNCHER_GAME_EXE) Then Return False
    If FileExists($sGame) Then DirRemove($sGame, 1)
    If FileExists($sGame) Then Return False
    Return DirMove($sOld, $sGame) = 1
EndFunc

; Restes d'une mise a jour precedente : game.old\, ancien launcher, dossier
; d'extraction. Sans effet s'il n'y en a pas. game.old\ n'est supprime que si le
; jeu est bien la.
Func Launcher_CleanupLeftovers($sInstallDir, $sSelfExe)
    Launcher_RestoreInterruptedUpdate($sInstallDir)
    Local $sGame = $sInstallDir & "\" & $LAUNCHER_GAME_DIR
    If FileExists($sGame & "\" & $LAUNCHER_GAME_EXE) Then DirRemove($sGame & $LAUNCHER_OLD_SUFFIX, 1)
    FileDelete($sSelfExe & $LAUNCHER_OLD_SUFFIX)
    FileDelete($sSelfExe & $LAUNCHER_NEW_SUFFIX)
    DirRemove($sInstallDir & "\" & $LAUNCHER_STAGING_DIR, 1)
EndFunc

; --- Verrou de la mise a jour (issue #1469) -----------------------------------------

; Un seul launcher a la fois nettoie et met a jour une installation : un second
; effacerait le dossier d'extraction du premier. Mutex nomme d'apres le dossier
; d'installation, libere par Windows meme apres un crash. True si le verrou est
; pris ($hLock, a rendre par Launcher_ReleaseLock), False si un autre launcher le
; tient. Mutex impossible a creer : pas de verrou, mais pas de blocage non plus.
Func Launcher_AcquireLock($sInstallDir, ByRef $hLock)
    ; Flag 1 : _Singleton renvoie 0 avec @error = 183 au lieu de faire Exit -1.
    $hLock = _Singleton(Launcher_GetLockName($sInstallDir), 1)
    Return Not ($hLock = 0 And @error = 183)
EndFunc

; Antislashs remplaces (reserves dans un nom de mutex), casse ignoree.
Func Launcher_GetLockName($sInstallDir)
    Return "Local\TeacherStoryLauncher." & StringReplace(StringLower($sInstallDir), "\", "_")
EndFunc

Func Launcher_ReleaseLock(ByRef $hLock)
    If $hLock <> 0 Then _WinAPI_CloseHandle($hLock)
    $hLock = 0
EndFunc

; --- Capture des crashs du jeu (issue #1095) ---------------------------------------

; Lance $sCommand, sortie d'erreur fusionnee dans la sortie standard, et attend
; sa fin en vidant la sortie en continu (un tampon plein bloquerait le jeu).
; $sOutput recoit les $iTailChars derniers caracteres de la sortie. Renvoie le
; code de sortie, $LAUNCHER_EXIT_CODE_UNKNOWN s'il est illisible ; @error = 1 si
; le lancement echoue.
Func Launcher_RunAndCapture($sCommand, $sWorkDir, $iShowFlag, $iTailChars, ByRef $sOutput)
    $sOutput = ""
    Local $iPid = Run($sCommand, $sWorkDir, $iShowFlag, $STDERR_MERGED)
    If @error Or $iPid = 0 Then Return SetError(1, 0, $LAUNCHER_EXIT_CODE_UNKNOWN)
    ; Handle ouvert aussitot : il garde le code de sortie lisible une fois le
    ; processus termine.
    Local $aOpen = DllCall("kernel32.dll", "handle", "OpenProcess", "dword", $LAUNCHER_PROCESS_QUERY_LIMITED_INFORMATION, "bool", False, "dword", $iPid)
    Local $hProcess = (@error ? 0 : $aOpen[0])

    While ProcessExists($iPid)
        $sOutput = Launcher_KeepTail($sOutput & StdoutRead($iPid), $iTailChars)
        Sleep(100)
    WEnd
    While 1
        Local $sChunk = StdoutRead($iPid)
        If @error Then ExitLoop
        $sOutput = Launcher_KeepTail($sOutput & $sChunk, $iTailChars)
    WEnd

    Local $iExitCode = $LAUNCHER_EXIT_CODE_UNKNOWN
    If $hProcess Then
        Local $aCode = DllCall("kernel32.dll", "bool", "GetExitCodeProcess", "handle", $hProcess, "dword*", 0)
        If Not @error And $aCode[0] Then $iExitCode = $aCode[2]
        DllCall("kernel32.dll", "bool", "CloseHandle", "handle", $hProcess)
    EndIf
    Return $iExitCode
EndFunc

; Garde les $iMaxChars derniers caracteres de $sText (fin de la sortie du jeu).
Func Launcher_KeepTail($sText, $iMaxChars)
    If StringLen($sText) <= $iMaxChars Then Return $sText
    Return StringRight($sText, $iMaxChars)
EndFunc

; Erreur fatale AutoIt dans la sortie du jeu, lance avec /ErrorStdOut : la
; derniere ligne '"<chemin>" (<ligne>) : ==> <message>' et ce qui la suit (rien
; pour un exe compile, la ligne de code fautive pour un script lance par
; AutoIt3.exe), le chemin reduit au nom du fichier : il contient le nom
; d'utilisateur. "" si la sortie n'en contient pas.
;
; Le numero de ligne d'un exe compile n'est pas celui du script fusionne :
; tools\crash_line.ps1 retrouve la ligne (RELEASING.md).
Func Launcher_ExtractFatalError($sOutput)
    ; .*\n gourmand essaye avant ^ : la derniere erreur l'emporte.
    Local $aMatch = StringRegExp($sOutput, '(?s)(?:.*\n|^)"([^"\r\n]*)" (\(\d+\) : ==> .*)$', 1)
    If @error Then Return ""
    Return StringStripWS('"' & Log_FileName($aMatch[0]) & '" ' & $aMatch[1], 3)
EndFunc

; Les $iMaxLines dernieres lignes non vides de $sText (message d'un arret sans
; erreur AutoIt : erreur de demarrage ecrite par le jeu, par exemple).
Func Launcher_GetLastLines($sText, $iMaxLines)
    Local $aLines = StringSplit(StringStripCR($sText), @LF, 2)
    Local $sOut = ""
    Local $iKept = 0
    For $i = UBound($aLines) - 1 To 0 Step -1
        If StringStripWS($aLines[$i], 3) = "" Then ContinueLoop
        $sOut = StringStripWS($aLines[$i], 2) & ($sOut = "" ? "" : @CRLF & $sOut)
        $iKept += 1
        If $iKept >= $iMaxLines Then ExitLoop
    Next
    Return $sOut
EndFunc

; Message d'un arret du jeu : l'erreur fatale AutoIt, sinon la fin de la sortie.
Func Launcher_GetCrashMessage($sOutput)
    Local $sFatal = Launcher_ExtractFatalError($sOutput)
    If $sFatal <> "" Then Return $sFatal
    Return Launcher_GetLastLines($sOutput, $LAUNCHER_CRASH_MESSAGE_LINES)
EndFunc

; Le jeu a-t-il plante ? Erreur fatale AutoIt captee, ou code de sortie connu
; et non nul (crash natif, processus tue, erreur de demarrage).
Func Launcher_IsCrash($iExitCode, $sOutput)
    If Launcher_ExtractFatalError($sOutput) <> "" Then Return True
    Return ($iExitCode <> 0 And $iExitCode <> $LAUNCHER_EXIT_CODE_UNKNOWN)
EndFunc

; Code de sortie lisible, pour les journaux.
Func Launcher_DescribeExitCode($iExitCode)
    If $iExitCode = $LAUNCHER_EXIT_CODE_UNKNOWN Then Return "code inconnu"
    Return "code " & Launcher_FormatExitCode($iExitCode)
EndFunc

; Code de sortie en decimal, ou en hexadecimal pour un code d'exception Windows
; (0xC0000005 = acces memoire invalide).
Func Launcher_FormatExitCode($iExitCode)
    If $iExitCode > 0xFFFF Then Return "0x" & Hex($iExitCode, 8)
    Return String($iExitCode)
EndFunc

; Le dossier accepte-t-il l'ecriture (pas Program Files, pas en lecture seule) ?
Func Launcher_IsDirWritable($sDir)
    Local $sProbe = $sDir & "\.teacherstory_write_test"
    Local $hFile = FileOpen($sProbe, 2)
    If $hFile = -1 Then Return False
    FileClose($hFile)
    FileDelete($sProbe)
    Return True
EndFunc
