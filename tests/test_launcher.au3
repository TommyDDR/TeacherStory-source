#include-once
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

Global $g_sTestLauncherDir = ""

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

    DirCreate($sInstall & "\game.old")
    Launcher_CleanupLeftovers($sInstall, $sSelf)
    _ok(Not FileExists($sInstall & "\game.old") And Not FileExists($sSelf & ".old") And Not FileExists($sStaging), _
            "restes nettoyes (game.old, .old, update.tmp)")
    _ok(Launcher_IsDirWritable($g_sTestLauncherDir), "dossier modifiable detecte")

    _eq(Log_GetArchiveName("launcher.log"), "launcher.1.log", "archive du journal du launcher")
    _eq(Log_GetArchiveName("game.log"), "game.1.log", "archive du journal du jeu")

    DirRemove($g_sTestLauncherDir, 1)
EndFunc
