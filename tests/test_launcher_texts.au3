#include-once
#include "..\launcher\LauncherTexts.au3"
#include "..\launcher\LauncherLayout.au3"
#include "..\src\Locale.au3"
#include "..\tools\launcher_texts_gen.au3"
#include "_assert.au3"

; Tests des textes du launcher (issue #1467).
;
; Contrat teste :
;   1. LauncherTextsData.au3 A JOUR avec lang\<locale>\ui.txt, sans cle vide :
;      chaque cle francaise existe dans les trois langues.
;   2. CLES CITEES par launcher\*.au3 : toutes existent, et plus aucune MsgBox ni
;      aucun controle n'a de texte en dur.
;   3. LECTURE : langue active, parametre, repli francais, cle inconnue.
;   4. LANGUE SANS LA SAUVEGARDE : copie du choix relue, choix retire, fichier
;      absent ou abime, langue de Windows, francais.
;   5. MESURE DES TEXTES : un texte plus long prend plus de hauteur, les boutons
;      tiennent cote a cote dans leur fenetre dans chaque langue.

Func _Test_LauncherTextsRead($sPath)
    Local $hFile = FileOpen($sPath, 256)
    Local $sText = FileRead($hFile)
    FileClose($hFile)
    Return $sText
EndFunc

Func Test_LauncherTexts()
    _Test_Section("Textes du launcher (#1467)")
    Local $sRoot = @ScriptDir & "\.."

    ; --- 1. Fichier genere -------------------------------------------------------------
    Local $sData = StringStripCR(_Test_LauncherTextsRead($sRoot & "\launcher\LauncherTextsData.au3"))
    _ok($sData == StringStripCR(LauncherTextsGen_Build($sRoot & "\lang")), _
            "LauncherTextsData.au3 a jour (sinon relancer tools\dump_launcher_texts.au3)")
    Local $mFr[]
    LauncherTextsData_Fill($mFr, "fr")
    Local $aKeys = MapKeys($mFr)
    _ok(UBound($aKeys) >= 40, "textes francais embarques (" & UBound($aKeys) & ")")
    Local $aLocales = L10n_GetLocales()
    For $l = 1 To UBound($aLocales) - 1
        Local $mLoc[]
        LauncherTextsData_Fill($mLoc, $aLocales[$l])
        Local $sMissing = ""
        For $i = 0 To UBound($aKeys) - 1
            If Not MapExists($mLoc, $aKeys[$i]) Then $sMissing &= " " & $aKeys[$i]
        Next
        _eq($sMissing, "", $aLocales[$l] & " : tous les textes embarques")
    Next

    ; --- 2. Sources du launcher ----------------------------------------------------------
    Local $sSource = _Test_LauncherTextsRead($sRoot & "\launcher\Launcher.au3")
    Local $aCited = StringRegExp($sSource, '"((?:Launcher|BugReport)_[A-Z]\w+)"', 3)
    _ok(UBound($aCited) >= 30, "cles citees par le launcher extraites (" & UBound($aCited) & ")")
    Local $sUnknown = ""
    For $i = 0 To UBound($aCited) - 1
        ; Un nom de fonction passe en rappel ("Launcher_OnDownloadProgress") n'est pas une cle.
        If StringInStr($sSource, "Func " & $aCited[$i] & "(") Then ContinueLoop
        If Not MapExists($mFr, $aCited[$i]) Then $sUnknown &= " " & $aCited[$i]
    Next
    _eq($sUnknown, "", "toutes les cles citees existent")
    _ok(Not StringRegExp($sSource, '(?:MsgBox\([^,]*,\s*\$LAUNCHER_TITLE,|GUICtrlCreate(?:Label|Button|Checkbox)\(|Launcher_AddButton\(|Launcher_SetStatus\()\s*"[^"]'), _
            "aucun texte en dur dans les fenetres du launcher")

    ; --- 3. Lecture ------------------------------------------------------------------------
    LauncherTexts_Init("en")
    _eq(LauncherTexts_Get("Launcher_Later"), "Later", "texte anglais")
    _eq(LauncherTexts_Get("Launcher_InstalledVersion", "version", "1.2.0"), "Installed version: 1.2.0", "parametre substitue")
    _eq(LauncherTexts_GetReference("Launcher_Later"), "Plus tard", "texte francais des journaux")
    _eq(LauncherTexts_Get("Launcher_Inconnue"), "[Launcher_Inconnue]", "cle inconnue")
    LauncherTexts_Init("es")
    _eq(LauncherTexts_Get("BugReport_Cancel"), "Cancelar", "texte commun avec le signalement en jeu")
    LauncherTexts_Init("de")
    _eq(LauncherTexts_Get("Launcher_Later"), "Plus tard", "langue inconnue : francais")
    LauncherTexts_Init("fr")
    _eq(LauncherTexts_Get("Launcher_Update"), "Mettre " & ChrW(0xE0) & " jour", "accents francais intacts")

    ; --- 4. Langue sans la sauvegarde --------------------------------------------------------
    Local $sIni = @TempDir & "\teacherstory_test_settings_" & @AutoItPID & ".ini"
    FileDelete($sIni)
    _eq(L10n_ReadPreferredLocale($sIni), "", "fichier absent : pas de choix")
    _eq(L10n_ResolveEarlyLocale($sIni, "0409"), "en", "sans choix : langue de Windows")
    _eq(L10n_ResolveEarlyLocale($sIni, "0407"), "fr", "langue de Windows non jouable : francais")
    L10n_WritePreferredLocale($sIni, "")
    _ok(Not FileExists($sIni), "aucun choix : aucun fichier cree")
    L10n_WritePreferredLocale($sIni, "es")
    _eq(L10n_ReadPreferredLocale($sIni), "es", "choix relu")
    _eq(L10n_ResolveEarlyLocale($sIni, "0409"), "es", "le choix prime sur Windows")
    L10n_WritePreferredLocale($sIni, "")
    _eq(L10n_ReadPreferredLocale($sIni), "", "choix retire")
    IniWrite($sIni, $L10N_PREFERRED_SECTION, $L10N_PREFERRED_KEY, "klingon")
    _eq(L10n_ResolveEarlyLocale($sIni, "0409"), "en", "choix illisible : langue de Windows")
    FileDelete($sIni)

    ; --- 5. Mesure -----------------------------------------------------------------------------
    Local $iOne = LauncherLayout_GetTextHeight("Teacher Story", 400)
    _ok($iOne > 8 And $iOne < 40, "hauteur d'une ligne mesuree (" & $iOne & ")")
    _ok(LauncherLayout_GetTextHeight("Teacher Story Teacher Story Teacher Story", 80) > $iOne, "un texte coupe prend plusieurs lignes")
    For $l = 0 To UBound($aLocales) - 1
        LauncherTexts_Init($aLocales[$l])
        Local $sTooWide = ""
        Local $aPairs[4][2] = [["BugReport_Send", "Launcher_Close"], ["BugReport_Retry", "BugReport_Cancel"], ["Launcher_Update", "Launcher_Later"], ["BugReport_Retry", "Launcher_Play"]]
        For $i = 0 To UBound($aPairs) - 1
            If LauncherLayout_GetButtonWidth(LauncherTexts_Get($aPairs[$i][0])) + LauncherLayout_GetButtonWidth(LauncherTexts_Get($aPairs[$i][1])) + 8 > 388 Then _
                    $sTooWide &= " " & $aPairs[$i][0]
        Next
        _eq($sTooWide, "", $aLocales[$l] & " : boutons cote a cote dans la plus petite fenetre")
    Next
    LauncherTexts_Init("fr")
EndFunc
