#include-once

; Resolution des chemins du jeu (issue #1087).
;
; Deux dispositions coexistent :
;   - dev : main.au3 lance par AutoIt3 depuis src\ ; assets\ et lang\ vivent un
;     cran au-dessus (racine du depot), la sauvegarde aussi ;
;   - paquet distribue : exe compile a cote de assets\ et lang\. La sauvegarde
;     vit dans %LOCALAPPDATA%\TeacherStory\ : le dossier du jeu est remplace a
;     chaque mise a jour et peut etre non inscriptible (Program Files).
;
; Module sans dependance : inclus par GraphicsAssets, Localization et SaveDb, et
; donc par les suites de tests qui chargent ces modules seuls. Les resolveurs
; Game_Resolve* sont purs (mode de lancement et dossiers en parametres) pour
; que les deux dispositions soient testables depuis un script non compile.

Global Const $GAME_USER_DATA_DIR_NAME = "TeacherStory"
; Contenu du dossier des donnees du joueur, partage par le jeu et le launcher.
Global Const $GAME_SAVE_FILE_NAME = "savegame.db"
Global Const $GAME_LOGS_DIR_NAME = "logs"
Global Const $GAME_REPORTS_DIR_NAME = "reports"
; Journal du launcher (#1093), a cote de game.log : joint aux rapports de bug du
; launcher comme du jeu.
Global Const $GAME_LAUNCHER_LOG_FILE_NAME = "launcher.log"
; Copie de la langue du joueur, lisible sans ouvrir la sauvegarde (#1467).
Global Const $GAME_SETTINGS_FILE_NAME = "settings.ini"

; Dossier du jeu : celui de l'exe en compile, le parent de src\ en dev.
Func Game_ResolveBaseDir($bCompiled, $sScriptDir)
    If $bCompiled Then Return $sScriptDir
    Return $sScriptDir & "\.."
EndFunc

; Dossier des donnees du joueur : %LOCALAPPDATA%\TeacherStory en compile, le
; dossier du jeu en dev (savegame.db reste a la racine du depot).
Func Game_ResolveUserDataDir($bCompiled, $sScriptDir, $sLocalAppDataDir)
    If $bCompiled Then Return $sLocalAppDataDir & "\" & $GAME_USER_DATA_DIR_NAME
    Return Game_ResolveBaseDir($bCompiled, $sScriptDir)
EndFunc

; DLL SQLite a cote du script ou de l'exe. Chemin complet obligatoire : un nom
; nu fait chercher DllOpen dans le repertoire de travail, et le jeu lance hors
; de src\ ne trouvait plus la DLL.
Func Game_ResolveSqliteDllPath($sScriptDir, $bX64)
    Return $sScriptDir & "\" & ($bX64 ? "sqlite3_x64.dll" : "sqlite3.dll")
EndFunc

; Nom du mutex d'instance unique (issue #1441) : un verrou par dossier des
; donnees du joueur, donc par sauvegarde. Le dev (donnees a la racine du depot)
; et le jeu installe (%LOCALAPPDATA%) peuvent ainsi tourner ensemble. Prefixe
; Local\ : verrou propre a la session Windows ; les antislashs du chemin sont
; remplaces car Windows les reserve dans un nom de mutex, et la casse est
; ignoree comme dans les chemins Windows.
Func Game_ResolveSingleInstanceMutexName($sUserDataDir)
    Return "Local\TeacherStory." & StringReplace(StringLower($sUserDataDir), "\", "_")
EndFunc

Func Game_BaseDir()
    Return Game_ResolveBaseDir(@Compiled = 1, @ScriptDir)
EndFunc

Func Game_ProjectPath($sRelativePath)
    Return Game_BaseDir() & "\" & StringReplace($sRelativePath, "/", "\")
EndFunc

Func Game_UserDataDir()
    Return Game_ResolveUserDataDir(@Compiled = 1, @ScriptDir, @LocalAppDataDir)
EndFunc

Func Game_UserDataPath($sRelativePath)
    Return Game_UserDataDir() & "\" & StringReplace($sRelativePath, "/", "\")
EndFunc

; Cree le dossier des donnees du joueur s'il manque. False si impossible.
Func Game_EnsureUserDataDir()
    Local $sDir = Game_UserDataDir()
    If FileExists($sDir) Then Return True
    Return DirCreate($sDir) = 1
EndFunc

Func Game_SqliteDllPath()
    Return Game_ResolveSqliteDllPath(@ScriptDir, @AutoItX64 = 1)
EndFunc
