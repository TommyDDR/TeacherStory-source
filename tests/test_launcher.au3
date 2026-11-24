#include-once
#include <WinAPIFiles.au3>
#include "..\launcher\LauncherCore.au3"
#include "_assert.au3"

; Tests du coeur du launcher (issue #1093).
;
; Contrat teste :
;   1. LES VERSIONS : format x.y.z, comparaison numerique par champ (0.10.0 >
;      0.9.0), FileVersion d'exe ramenee a x.y.z.
;   2. LE MANIFEST : lecture du JSON produit par le build, echappements decodes,
;      refus si une valeur manque ou est invalide.
;   3. LES ADRESSES : HTTPS seul par defaut ; localhost et chemins locaux
;      seulement avec une adresse de manifest surchargee (tests).
;   4. L'INTEGRITE : SHA-256 de reference, taille et empreinte controlees.
;   5. LA MISE A JOUR COMPLETE, sur un vrai zip cree par tar : extraction,
;      remplacement de game\ (anciens fichiers retires), licence copiee ; puis
;      un fichier du jeu ouvert fait echouer le remplacement sans rien abimer.
;   6. LE LAUNCHER LUI-MEME : detection d'une version differente, remplacement
;      de l'exe avec conservation de l'ancien en .old, nettoyage des restes.
;      Une mise a jour coupee en plein remplacement est reparee (#1469).
;   6 bis. LE TELECHARGEMENT (#1469), contre un vrai serveur HTTP local : complet,
;      fige, annule, plusieurs essais ; espace disque ; verrou.
;   7. LA CAPTURE DES CRASHS (#1095) : erreur fatale extraite de la sortie (sans
;      le chemin), crash decide par l'erreur ou le code de sortie, code de
;      sortie et sortie de vrais processus, dont un script AutoIt qui plante.

Global $g_sTestLauncherDir = ""

; Serveur HTTP minimal, dans le meme script : les rappels du telechargement
; (_Test_LauncherServe) acceptent la connexion et repondent.
Global $g_iTestLauncherListen = -1
Global $g_aTestLauncherSockets[0]
Global $g_bTestLauncherStall = False ; reponse incomplete, connexion gardee ouverte
Global $g_iTestLauncherAttempts = 0

Func _Test_LauncherServe($iRead, $iTotal)
    #forceref $iRead, $iTotal
    Local $iSocket = TCPAccept($g_iTestLauncherListen)
    If $iSocket <> -1 Then
        Sleep(50)
        TCPRecv($iSocket, 4096)
        TCPSend($iSocket, "HTTP/1.1 200 OK" & @CRLF & "Content-Length: 10" & @CRLF & "Connection: close" & @CRLF & @CRLF & _
                ($g_bTestLauncherStall ? "01234" : "0123456789"))
        If $g_bTestLauncherStall Then
            ReDim $g_aTestLauncherSockets[UBound($g_aTestLauncherSockets) + 1]
            $g_aTestLauncherSockets[UBound($g_aTestLauncherSockets) - 1] = $iSocket
        Else
            TCPCloseSocket($iSocket)
        EndIf
    EndIf
    Return True
EndFunc

Func _Test_LauncherCancel($iRead, $iTotal)
    #forceref $iRead, $iTotal
    Return False
EndFunc

Func _Test_LauncherCountAttempt($iAttempt, $iAttempts)
    #forceref $iAttempts
    $g_iTestLauncherAttempts = $iAttempt
EndFunc

Func _Test_LauncherWrite($sPath, $sText)
    Local $hFile = FileOpen($sPath, 2 + 8 + 256)
    FileWrite($hFile, $sText)
    FileClose($hFile)
EndFunc

Func _Test_LauncherRead($sPath)
    Local $hFile = FileOpen($sPath, 256)
    If $hFile = -1 Then Return "<absent>"
    Local $sText = FileRead($hFile)
    FileClose($hFile)
    Return $sText
EndFunc

Func Test_Launcher()
    _Test_Section("Launcher (#1093)")

    ; --- 1. Versions -----------------------------------------------------------------
    _ok(Launcher_IsValidVersion("0.1.0") And Launcher_IsValidVersion("12.0.345"), "versions x.y.z valides")
    _ok(Not Launcher_IsValidVersion("0.1") And Not Launcher_IsValidVersion("0.1.0-dev") And Not Launcher_IsValidVersion(""), "versions invalides refusees")
    _eq(Launcher_CompareVersions("0.2.0", "0.1.9"), 1, "0.2.0 > 0.1.9")
    _eq(Launcher_CompareVersions("0.10.0", "0.9.0"), 1, "comparaison numerique : 0.10.0 > 0.9.0")
    _eq(Launcher_CompareVersions("1.0.0", "1.0.0"), 0, "versions egales")
    _eq(Launcher_CompareVersions("1.0.0", "1.0.1"), -1, "1.0.0 < 1.0.1")
    _eq(Launcher_VersionFromFileVersion("0.1.0.0"), "0.1.0", "FileVersion x.y.z.0 ramenee a x.y.z")
    _eq(Launcher_VersionFromFileVersion(""), "", "FileVersion illisible")

    ; --- 2. Manifest --------------------------------------------------------------------
    Local $sSha = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    Local $sJson = '{' & @CRLF & '  "version": "0.2.0",' & @CRLF & _
            '  "url": "https://github.com/TommyDDR/TeacherStory-releases/releases/download/v0.2.0/TeacherStory-0.2.0.zip",' & @CRLF & _
            '  "sha256": "' & StringUpper($sSha) & '",' & @CRLF & '  "size": 1234,' & @CRLF & _
            '  "notes": "Nouveaut\u00e9s :\n- \"Sonnerie\" corrig\u00e9e\\fin"' & @CRLF & '}'
    Local $aManifest[$MANIFEST_MAX]
    _ok(Launcher_ParseManifest($sJson, $aManifest), "manifest lu")
    _eq($aManifest[$MANIFEST_VERSION], "0.2.0", "manifest : version")
    _eq($aManifest[$MANIFEST_SHA256], $sSha, "manifest : empreinte ramenee en minuscules")
    _eq($aManifest[$MANIFEST_SIZE], 1234, "manifest : taille")
    _eq($aManifest[$MANIFEST_NOTES], "Nouveaut" & ChrW(0xE9) & "s :" & @LF & "- ""Sonnerie"" corrig" & ChrW(0xE9) & "e\fin", _
            "manifest : notes decodees (\n, \"", \\, \u00e9)")
    Local $sMultiJson = StringReplace($sJson, '  "notes":', '  "notes_en": "News",' & @CRLF & '  "notes":')
    _ok(Launcher_ParseManifest($sMultiJson, $aManifest, "en"), "manifest a notes par langue lu")
    _eq($aManifest[$MANIFEST_NOTES], "News", "manifest : notes de la langue")
    Launcher_ParseManifest($sMultiJson, $aManifest, "es")
    _ok(StringLeft($aManifest[$MANIFEST_NOTES], 8) == "Nouveaut", "manifest : langue sans notes = notes communes")
    Local $aBad[$MANIFEST_MAX]
    _ok(Not Launcher_ParseManifest(StringReplace($sJson, '"0.2.0"', '"0.2"'), $aBad), "manifest refuse : version invalide")
    _ok(Not Launcher_ParseManifest(StringReplace($sJson, StringUpper($sSha), "abc"), $aBad), "manifest refuse : empreinte invalide")
    _ok(Not Launcher_ParseManifest(StringReplace($sJson, '1234', '0'), $aBad), "manifest refuse : taille nulle")
    _ok(Not Launcher_ParseManifest("<html>404</html>", $aBad), "manifest refuse : contenu sans rapport")

    ; --- 3. Adresses ----------------------------------------------------------------------
    _ok(Launcher_IsAllowedUrl("https://github.com/x/y.zip", False), "HTTPS accepte")
    _ok(Not Launcher_IsAllowedUrl("http://github.com/x/y.zip", False), "HTTP refuse")
    _ok(Not Launcher_IsAllowedUrl("http://localhost:8000/latest.json", False), "localhost refuse sans surcharge")
    _ok(Launcher_IsAllowedUrl("http://localhost:8000/latest.json", True), "localhost accepte avec surcharge")
    _ok(Not Launcher_IsAllowedUrl("C:\builds\latest.json", False), "chemin local refuse sans surcharge")
    _ok(Launcher_IsAllowedUrl("C:\builds\latest.json", True), "chemin local accepte avec surcharge")
    _eq(Launcher_LocalPath("file:///C:/builds/latest.json"), "C:\builds\latest.json", "file:/// ramene a un chemin Windows")

    ; --- 4. Integrite -----------------------------------------------------------------------
    $g_sTestLauncherDir = @TempDir & "\TeacherStory test launcher"
    DirRemove($g_sTestLauncherDir, 1)
    DirCreate($g_sTestLauncherDir)
    Local $sAbc = $g_sTestLauncherDir & "\abc.bin"
    Local $hAbc = FileOpen($sAbc, 2 + 16)
    FileWrite($hAbc, Binary("abc"))
    FileClose($hAbc)
    _eq(Launcher_HashFileSha256($sAbc), $sSha, "SHA-256 de reference (« abc »)")
    _ok(Launcher_VerifyPackage($sAbc, 3, StringUpper($sSha)), "paquet conforme")
    _ok(Not Launcher_VerifyPackage($sAbc, 4, $sSha), "paquet refuse : taille")
    _ok(Not Launcher_VerifyPackage($sAbc, 3, StringReplace($sSha, "b", "c", 1)), "paquet refuse : empreinte")
    _eq(Launcher_KeepTail("abcdef", 3), "def", "fin de sortie conservee")
    _eq(Launcher_KeepTail("ab", 3), "ab", "sortie courte gardee entiere")

    Local $sCopy = $g_sTestLauncherDir & "\copie\abc.bin"
    _ok(Launcher_Download($sAbc, $sCopy), "source locale copiee")
    _eq(Launcher_HashFileSha256($sCopy), $sSha, "copie identique")
    _Test_LauncherWrite($g_sTestLauncherDir & "\latest.json", $sJson)
    _ok(StringInStr(Launcher_FetchText("file:///" & StringReplace($g_sTestLauncherDir, "\", "/") & "/latest.json", 1000), '"0.2.0"') > 0, _
            "manifest lu depuis un fichier local")

    ; --- 5. Mise a jour complete ------------------------------------------------------------
    Local $sPkgRoot = $g_sTestLauncherDir & "\pkg\TeacherStory"
    _Test_LauncherWrite($sPkgRoot & "\game\TeacherStoryGame.exe", "jeu v2")
    _Test_LauncherWrite($sPkgRoot & "\game\assets\a.txt", "nouveau")
    _Test_LauncherWrite($sPkgRoot & "\LICENCE.txt", "licence v2")
    _Test_LauncherWrite($sPkgRoot & "\TeacherStory.exe", "launcher v2")
    Local $sZip = $g_sTestLauncherDir & "\TeacherStory-0.2.0.zip"
    RunWait('"' & @SystemDir & '\tar.exe" -a -c -f "' & $sZip & '" -C "' & $g_sTestLauncherDir & '\pkg" TeacherStory', "", @SW_HIDE)
    _ok(FileExists($sZip), "zip de test cree par tar")

    Local $sInstall = $g_sTestLauncherDir & "\install"
    _Test_LauncherWrite($sInstall & "\game\TeacherStoryGame.exe", "jeu v1")
    _Test_LauncherWrite($sInstall & "\game\assets\a.txt", "ancien")
    _Test_LauncherWrite($sInstall & "\game\retire.txt", "fichier supprime par la v2")
    Local $sStaging = $sInstall & "\" & $LAUNCHER_STAGING_DIR

    _ok(Launcher_ExtractPackage($sZip, $sStaging), "paquet extrait")
    _ok(Launcher_ApplyUpdate($sInstall, $sStaging), "jeu remplace")
    _eq(_Test_LauncherRead($sInstall & "\game\assets\a.txt"), "nouveau", "fichiers du jeu a jour")
    _ok(Not FileExists($sInstall & "\game\retire.txt"), "fichiers absents de la nouvelle version retires")
    _eq(_Test_LauncherRead($sInstall & "\LICENCE.txt"), "licence v2", "licence copiee")
    _ok(Not FileExists($sInstall & "\game.old"), "game.old supprime")

    ; Un fichier du jeu ouvert (jeu lance a cote du launcher) bloque le renommage.
    _ok(Launcher_ExtractPackage($sZip, $sStaging), "paquet extrait a nouveau")
    _Test_LauncherWrite($sInstall & "\game\assets\a.txt", "en cours")
    Local $hLock = FileOpen($sInstall & "\game\assets\a.txt", 0)
    _ok(Not Launcher_ApplyUpdate($sInstall, $sStaging), "remplacement refuse si un fichier du jeu est ouvert")
    FileClose($hLock)
    _eq(_Test_LauncherRead($sInstall & "\game\assets\a.txt"), "en cours", "jeu installe intact apres l'echec")
    _ok(Not FileExists($sInstall & "\game.old"), "aucun game.old laisse par l'echec")

    ; --- 6. Launcher lui-meme ----------------------------------------------------------------
    _ok(Launcher_NeedsSelfUpdate(@AutoItExe, $sStaging), "launcher du paquet de version differente detecte")
    Local $sSelf = $g_sTestLauncherDir & "\self\TeacherStory.exe"
    _Test_LauncherWrite($sSelf, "launcher v1")
    _ok(Launcher_ReplaceSelf($sSelf, $sStaging), "launcher remplace")
    _eq(_Test_LauncherRead($sSelf), "launcher v2", "nouveau launcher en place")
    _eq(_Test_LauncherRead($sSelf & ".old"), "launcher v1", "ancien launcher conserve en .old")

    _ok(Not FileExists($sSelf & ".new"), "copie de travail du launcher retiree")
    ; Ouvert sans aucun partage : ni lecture, ni renommage possibles.
    Local $hSelfLock = _WinAPI_CreateFile($sSelf, 2, 2, 0)
    FileDelete($sSelf & ".old")
    _ok(Not Launcher_ReplaceSelf($sSelf, $sStaging), "launcher verrouille : remplacement refuse")
    _WinAPI_CloseHandle($hSelfLock)
    _eq(_Test_LauncherRead($sSelf), "launcher v2", "launcher verrouille : toujours en place")
    _ok(Not FileExists($sSelf & ".new"), "launcher verrouille : copie de travail retiree")
    _Test_LauncherWrite($sSelf & ".old", "ancien")
    _Test_LauncherWrite($sSelf & ".new", "interrompu")

    ; Coupure entre les deux renommages : game.old est la seule copie du jeu.
    DirMove($sInstall & "\game", $sInstall & "\game.old")
    Launcher_CleanupLeftovers($sInstall, $sSelf & ".absent")
    _eq(_Test_LauncherRead($sInstall & "\game\assets\a.txt"), "en cours", "mise a jour coupee : jeu remis en place")
    _ok(Not FileExists($sInstall & "\game.old"), "mise a jour coupee : game.old renomme")
    ; Meme coupure, game\ recree sans son exe (copie partielle).
    DirMove($sInstall & "\game", $sInstall & "\game.old")
    _Test_LauncherWrite($sInstall & "\game\assets\b.txt", "partiel")
    _ok(Launcher_RestoreInterruptedUpdate($sInstall), "game sans exe : jeu precedent remis en place")
    _ok(FileExists($sInstall & "\game\TeacherStoryGame.exe") And Not FileExists($sInstall & "\game\assets\b.txt"), "game sans exe : remplace en entier")
    ; game.old sans jeu et game absent : rien a restaurer, rien de supprime.
    DirMove($sInstall & "\game", $sInstall & "\ailleurs")
    _Test_LauncherWrite($sInstall & "\game.old\assets\c.txt", "reste")
    Launcher_CleanupLeftovers($sInstall, $sSelf & ".absent")
    _ok(FileExists($sInstall & "\game.old\assets\c.txt"), "sans jeu installe, game.old n'est jamais supprime")
    DirRemove($sInstall & "\game.old", 1)
    ; Jeu absent, precedent en game.old : installer ne touche pas a cette copie avant la fin.
    _ok(Launcher_ExtractPackage($sZip, $sStaging), "paquet extrait pour une installation sans jeu")
    _ok(Launcher_ApplyUpdate($sInstall, $sStaging), "jeu installe dans un dossier sans jeu")
    _ok(Launcher_ExtractPackage($sZip, $sStaging), "paquet extrait a nouveau (nettoyage)")

    DirCreate($sInstall & "\game.old")
    Launcher_CleanupLeftovers($sInstall, $sSelf)
    _ok(Not FileExists($sInstall & "\game.old") And Not FileExists($sSelf & ".old") And Not FileExists($sSelf & ".new") And Not FileExists($sStaging), _
            "restes nettoyes (game.old, .old, .new, update.tmp)")
    _ok(Launcher_IsDirWritable($g_sTestLauncherDir), "dossier modifiable detecte")

    _eq(Log_GetArchiveName("launcher.log"), "launcher.1.log", "archive du journal du launcher")
    _eq(Log_GetArchiveName("game.log"), "game.1.log", "archive du journal du jeu")

    ; --- 6 bis. Telechargement, espace disque, verrou (#1469) -------------------------
    TCPStartup()
    Local $iPort = 0
    For $i = 0 To 19
        $iPort = Random(20000, 60000, 1)
        $g_iTestLauncherListen = TCPListen("127.0.0.1", $iPort)
        If $g_iTestLauncherListen > 0 Then ExitLoop
    Next
    Local $sUrl = "http://127.0.0.1:" & $iPort & "/paquet.zip"
    Local $sDownloaded = $g_sTestLauncherDir & "\telecharge.zip"
    _ok(Launcher_Download($sUrl, $sDownloaded, 10000, "_Test_LauncherServe", 5000), "telechargement complet")
    _eq(_Test_LauncherRead($sDownloaded), "0123456789", "contenu telecharge")
    $g_bTestLauncherStall = True
    Local $bDownloaded = Launcher_Download($sUrl, $sDownloaded, 15000, "_Test_LauncherServe", 700)
    _eq(@error, $LAUNCHER_DOWNLOAD_ERR_STALLED, "telechargement fige : abandonne sans attendre le delai total")
    _ok(Not $bDownloaded And Not FileExists($sDownloaded), "telechargement fige : fichier partiel supprime")
    Launcher_Download($sUrl, $sDownloaded, 700, "_Test_LauncherServe")
    _eq(@error, $LAUNCHER_DOWNLOAD_ERR_TIMEOUT, "delai total depasse")
    $g_bTestLauncherStall = False
    Launcher_Download($sUrl, $sDownloaded, 10000, "_Test_LauncherCancel")
    _eq(@error, $LAUNCHER_DOWNLOAD_ERR_CANCELLED, "telechargement annule : distinct d'un echec")

    $g_iTestLauncherAttempts = 0
    Launcher_DownloadWithRetries($g_sTestLauncherDir & "\absent.zip", $sDownloaded, 3, 10, 0, "", "_Test_LauncherCountAttempt")
    _eq(@error, $LAUNCHER_DOWNLOAD_ERR_FAILED, "echec definitif apres tous les essais")
    _eq($g_iTestLauncherAttempts, 3, "trois essais annonces")
    $g_iTestLauncherAttempts = 0
    Launcher_DownloadWithRetries($sUrl, $sDownloaded, 3, 10, 0, "_Test_LauncherCancel", "_Test_LauncherCountAttempt")
    _eq(@error, $LAUNCHER_DOWNLOAD_ERR_CANCELLED, "annulation : erreur transmise")
    _eq($g_iTestLauncherAttempts, 0, "annulation : pas de nouvel essai")
    _ok(Launcher_DownloadWithRetries($sAbc, $sDownloaded, 3, 10, 0), "essai reussi : telechargement termine")
    For $i = 0 To UBound($g_aTestLauncherSockets) - 1
        TCPCloseSocket($g_aTestLauncherSockets[$i])
    Next
    TCPCloseSocket($g_iTestLauncherListen)
    TCPShutdown()

    _eq(Launcher_ComputeMissingSpaceMb(50 * 1048576, True, 1000, 1000), 0, "espace suffisant")
    _eq(Launcher_ComputeMissingSpaceMb(50 * 1048576, True, 100, 100), 50, "meme disque : zip et extraction additionnes")
    _eq(Launcher_ComputeMissingSpaceMb(50 * 1048576, False, 60, 110), 0, "deux disques : chacun sa part")
    _eq(Launcher_ComputeMissingSpaceMb(50 * 1048576, False, 20, 1000), 30, "deux disques : manque sur celui du zip")
    _eq(Launcher_ComputeMissingSpaceMb(50 * 1048576, False, 1000, 90.5), 10, "deux disques : manque sur celui du jeu, arrondi au-dessus")
    _eq(Launcher_ComputeMissingSpaceMb(50 * 1048576, True, -1, -1), 0, "espace illisible : suppose suffisant")
    _eq(Launcher_GetMissingSpaceMb(1, @TempDir, @TempDir), 0, "espace reel lu")

    Local $hLock1 = 0, $hLock2 = 0
    _ok(Launcher_AcquireLock("C:\Jeux\Test " & @AutoItPID, $hLock1), "verrou pris")
    _ok(Not Launcher_AcquireLock("c:\jeux\test " & @AutoItPID, $hLock2), "second launcher de la meme installation refuse (casse ignoree)")
    _ok(Launcher_AcquireLock("C:\Jeux\Autre " & @AutoItPID, $hLock2), "autre installation : verrou distinct")
    Launcher_ReleaseLock($hLock2)
    Launcher_ReleaseLock($hLock1)
    _ok(Launcher_AcquireLock("C:\Jeux\Test " & @AutoItPID, $hLock1), "verrou rendu puis repris")
    Launcher_ReleaseLock($hLock1)

    ; --- 7. Capture des crashs (#1095) ---------------------------------------------------------
    ; Sortie reelle d'un exe compile lance avec /ErrorStdOut (mesuree avec
    ; Aut2Exe x64) : une seule ligne, chemin complet compris.
    Local $sCompiledError = '"C:\Users\Bob\Jeux\TeacherStory\game\TeacherStoryGame.exe" (41234) : ==> ' & _
            'Array variable has incorrect number of subscripts or subscript dimension range exceeded.:'
    Local $sGameOutput = "[Save] bruit" & @CRLF & $sCompiledError & @CRLF
    _eq(Launcher_ExtractFatalError($sGameOutput), '"TeacherStoryGame.exe" (41234) : ==> ' & _
            'Array variable has incorrect number of subscripts or subscript dimension range exceeded.:', _
            "erreur fatale extraite, chemin reduit au nom de l'exe")
    _eq(Launcher_ExtractFatalError($sCompiledError), Launcher_ExtractFatalError($sGameOutput), "erreur fatale en tout debut de sortie")
    _eq(Launcher_ExtractFatalError('"a.exe" (1) : ==> premiere.:' & @CRLF & '"b.exe" (2) : ==> derniere.:'), '"b.exe" (2) : ==> derniere.:', _
            "derniere erreur fatale retenue")
    _eq(Launcher_ExtractFatalError("ligne 1" & @CRLF & "ligne 2"), "", "sortie sans erreur fatale")
    _eq(Launcher_GetCrashMessage("bruit" & @CRLF & @CRLF & "Impossible de creer le dossier" & @CRLF), "bruit" & @CRLF & "Impossible de creer le dossier", _
            "sans erreur fatale : fin de la sortie, lignes vides retirees")
    _eq(Launcher_GetLastLines("1" & @LF & "2" & @LF & "3" & @LF, 2), "2" & @CRLF & "3", "seules les dernieres lignes gardees")
    _eq(Launcher_GetCrashMessage(""), "", "sortie vide : aucun message")

    _ok(Not Launcher_IsCrash(0, "bruit"), "code 0 sans erreur : pas de crash")
    _ok(Launcher_IsCrash(0, $sGameOutput), "erreur fatale captee : crash")
    _ok(Launcher_IsCrash(1, ""), "code non nul : crash")
    _ok(Launcher_IsCrash(3221225477, ""), "crash natif (0xC0000005) : crash")
    _ok(Not Launcher_IsCrash($LAUNCHER_EXIT_CODE_UNKNOWN, ""), "code illisible sans erreur : pas de crash")
    _eq(Launcher_DescribeExitCode(1), "code 1", "code de sortie decimal")
    _eq(Launcher_DescribeExitCode(3221225477), "code 0xC0000005", "code d'exception en hexadecimal")
    _eq(Launcher_DescribeExitCode($LAUNCHER_EXIT_CODE_UNKNOWN), "code inconnu", "code de sortie illisible")

    ; Processus reels : code de sortie lu, sortie videe.
    Local $sOutput = ""
    Local $iCode = Launcher_RunAndCapture('"' & @ComSpec & '" /c echo bonjour& exit 3', @TempDir, @SW_HIDE, 1000, $sOutput)
    _eq($iCode, 3, "code de sortie d'un processus lu")
    _ok(StringInStr($sOutput, "bonjour") > 0, "sortie du processus capturee")
    $iCode = Launcher_RunAndCapture('"' & @ComSpec & '" /c echo erreur 1>&2', @TempDir, @SW_HIDE, 1000, $sOutput)
    _eq($iCode, 0, "processus termine normalement : code 0")
    _ok(StringInStr($sOutput, "erreur") > 0, "sortie d'erreur fusionnee")
    Launcher_RunAndCapture('"' & $g_sTestLauncherDir & '\absent.exe"', @TempDir, @SW_HIDE, 1000, $sOutput)
    _eq(@error, 1, "lancement impossible signale")

    ; Bout en bout : un script AutoIt qui plante, lance comme le jeu.
    Local $sCrashScript = $g_sTestLauncherDir & "\plante.au3"
    _Test_LauncherWrite($sCrashScript, 'ConsoleWrite("avant" & @CRLF)' & @CRLF & 'Local $a[1]' & @CRLF & '$a[5] = 1' & @CRLF)
    $iCode = Launcher_RunAndCapture('"' & @AutoItExe & '" /ErrorStdOut "' & $sCrashScript & '"', $g_sTestLauncherDir, @SW_HIDE, 65536, $sOutput)
    _eq($iCode, 1, "erreur fatale AutoIt : code de sortie 1")
    _ok(Launcher_IsCrash($iCode, $sOutput), "erreur fatale AutoIt : crash detecte")
    _ok(StringLeft(Launcher_GetCrashMessage($sOutput), 39) == '"plante.au3" (3) : ==> Array variable h', _
            "erreur fatale AutoIt : message capte, chemin retire")

    DirRemove($g_sTestLauncherDir, 1)
EndFunc
