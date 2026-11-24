#include-once
#include <Crypt.au3>
#include <InetConstants.au3>
#include <AutoItConstants.au3>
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
Global Const $LAUNCHER_DEFAULT_MANIFEST_URL = "https://github.com/TommyDDR/TeacherStory-releases/releases/latest/download/latest.json"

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
; renvoie False pour annuler ("" = aucune). True si le fichier est complet.
Func Launcher_Download($sSource, $sDest, $iTimeoutMs = 0, $sProgressFunc = "")
    FileDelete($sDest)
    If Launcher_IsLocalSource($sSource) Then
        Return FileCopy(Launcher_LocalPath($sSource), $sDest, 1 + 8) = 1
    EndIf

    Local $hDownload = InetGet($sSource, $sDest, $INET_FORCERELOAD, $INET_DOWNLOADBACKGROUND)
    If $hDownload = 0 Then Return False
    Local $hTimer = TimerInit()
    While Not InetGetInfo($hDownload, $INET_DOWNLOADCOMPLETE)
        If $iTimeoutMs > 0 And TimerDiff($hTimer) > $iTimeoutMs Then
            InetClose($hDownload)
            FileDelete($sDest)
            Return False
        EndIf
        If $sProgressFunc <> "" Then
            If Not Call($sProgressFunc, InetGetInfo($hDownload, $INET_DOWNLOADREAD), InetGetInfo($hDownload, $INET_DOWNLOADSIZE)) Then
                InetClose($hDownload)
                FileDelete($sDest)
                Return False
            EndIf
        EndIf
        Sleep(20)
    WEnd
    Local $bSuccess = InetGetInfo($hDownload, $INET_DOWNLOADSUCCESS)
    InetClose($hDownload)
    If Not $bSuccess Then FileDelete($sDest)
    Return $bSuccess And FileExists($sDest)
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
; suivant (Launcher_CleanupLeftovers). False si le jeu n'a pas ete remplace.
Func Launcher_ApplyUpdate($sInstallDir, $sStagingDir)
    Local $sGame = $sInstallDir & "\" & $LAUNCHER_GAME_DIR
    Local $sOld = $sGame & $LAUNCHER_OLD_SUFFIX
    Local $sStagedRoot = Launcher_GetStagedRoot($sStagingDir)
    Local $sNewGame = $sStagedRoot & "\" & $LAUNCHER_GAME_DIR
    If Not FileExists($sNewGame & "\" & $LAUNCHER_GAME_EXE) Then Return False

    If FileExists($sOld) Then DirRemove($sOld, 1)
    If FileExists($sOld) Then Return False
    If FileExists($sGame) Then
        ; Echoue si un fichier du jeu est ouvert (jeu lance a cote du launcher).
        If Not DirMove($sGame, $sOld) Then Return False
    EndIf
    If Not DirMove($sNewGame, $sGame) Then
        If FileExists($sOld) Then DirMove($sOld, $sGame)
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
; autorise de le renommer. L'ancien devient <exe>.old (supprime au lancement
; suivant), le nouveau prend sa place. En cas d'echec, l'ancien est remis.
Func Launcher_ReplaceSelf($sCurrentExe, $sStagingDir)
    Local $sNewExe = Launcher_GetStagedRoot($sStagingDir) & "\" & $LAUNCHER_EXE
    Local $sOld = $sCurrentExe & $LAUNCHER_OLD_SUFFIX
    FileDelete($sOld)
    If Not FileMove($sCurrentExe, $sOld, 1) Then Return False
    If Not FileCopy($sNewExe, $sCurrentExe, 1) Then
        FileMove($sOld, $sCurrentExe, 1)
        Return False
    EndIf
    Return True
EndFunc

; Restes d'une mise a jour precedente : game.old\, ancien launcher, dossier
; d'extraction. Sans effet s'il n'y en a pas.
Func Launcher_CleanupLeftovers($sInstallDir, $sSelfExe)
    DirRemove($sInstallDir & "\" & $LAUNCHER_GAME_DIR & $LAUNCHER_OLD_SUFFIX, 1)
    FileDelete($sSelfExe & $LAUNCHER_OLD_SUFFIX)
    DirRemove($sInstallDir & "\" & $LAUNCHER_STAGING_DIR, 1)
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
