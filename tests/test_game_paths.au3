#include-once
#include <Misc.au3>
#include "..\src\engine\GamePaths.au3"
#include "_assert.au3"

; Tests de la resolution des chemins du jeu (issue #1087).
;
; Contrat teste :
;   1. LE DOSSIER DU JEU : celui de l'exe en compile, le parent de src\ en dev.
;   2. LES DONNEES DU JOUEUR : %LOCALAPPDATA%\TeacherStory en compile (le dossier
;      du jeu est remplace a chaque mise a jour), le dossier du jeu en dev.
;   3. LA DLL SQLITE : chemin complet a cote du script ou de l'exe, variante x64
;      en x64 -- jamais un nom nu, qui dependrait du repertoire de travail.
;   4. LE RESOLVEUR REEL : depuis tests\ (script non compile, un cran sous la
;      racine comme src\), Game_ProjectPath trouve assets\ et lang\.
;   5. L'INSTANCE UNIQUE (#1441) : un mutex par dossier des donnees du joueur,
;      sans antislash ni casse ; un second _Singleton sur le meme nom echoue
;      avec @error = 183 (le jeu en double sort au lieu d'ouvrir la sauvegarde).

Func Test_GamePaths()
    _Test_Section("GamePaths")

    ; --- Dossier du jeu --------------------------------------------------------
    _eq(Game_ResolveBaseDir(True, "C:\Jeux\TeacherStory\game"), "C:\Jeux\TeacherStory\game", _
            "compile : dossier du jeu = dossier de l'exe")
    _eq(Game_ResolveBaseDir(False, "C:\dev\TeacherStory\src"), "C:\dev\TeacherStory\src\..", _
            "dev : dossier du jeu = parent de src")

    ; --- Donnees du joueur -----------------------------------------------------
    _eq(Game_ResolveUserDataDir(True, "C:\Jeux\TeacherStory\game", "C:\Users\X\AppData\Local"), _
            "C:\Users\X\AppData\Local\TeacherStory", _
            "compile : donnees joueur dans %LOCALAPPDATA%\TeacherStory")
    _eq(Game_ResolveUserDataDir(False, "C:\dev\TeacherStory\src", "C:\Users\X\AppData\Local"), _
            "C:\dev\TeacherStory\src\..", _
            "dev : donnees joueur a la racine du depot")

    ; --- DLL SQLite ------------------------------------------------------------
    _eq(Game_ResolveSqliteDllPath("C:\Jeux\TeacherStory\game", True), "C:\Jeux\TeacherStory\game\sqlite3_x64.dll", _
            "x64 : sqlite3_x64.dll a cote de l'exe")
    _eq(Game_ResolveSqliteDllPath("C:\Jeux\TeacherStory\game", False), "C:\Jeux\TeacherStory\game\sqlite3.dll", _
            "x86 : sqlite3.dll a cote de l'exe")
    _ok(FileExists(Game_ResolveSqliteDllPath(@ScriptDir & "\..\src", True)), "src contient sqlite3_x64.dll")
    _ok(FileExists(Game_ResolveSqliteDllPath(@ScriptDir & "\..\src", False)), "src contient sqlite3.dll")

    ; --- Resolveur reel (script non compile lance depuis tests\) ---------------
    _eq(Game_ProjectPath("assets/fonts"), @ScriptDir & "\..\assets\fonts", "slashes convertis en antislashs")
    _ok(FileExists(Game_ProjectPath("assets/fonts/1893_small.ttf")), "Game_ProjectPath trouve assets")
    _ok(FileExists(Game_ProjectPath("lang/fr/ui.txt")), "Game_ProjectPath trouve lang")
    _eq(Game_UserDataPath("savegame.db"), @ScriptDir & "\..\savegame.db", "dev : savegame.db a la racine")

    ; --- Instance unique (#1441) -----------------------------------------------
    _eq(Game_ResolveSingleInstanceMutexName("C:\Users\X\AppData\Local\TeacherStory"), _
            "Local\TeacherStory.c:_users_x_appdata_local_teacherstory", _
            "mutex : prefixe Local\, antislashs remplaces, casse ignoree")
    _eq(Game_ResolveSingleInstanceMutexName("C:\USERS\x\AppData\Local\TeacherStory"), _
            Game_ResolveSingleInstanceMutexName("c:\users\X\appdata\local\teacherstory"), _
            "mutex : meme dossier en casse differente = meme verrou")
    _ok(Game_ResolveSingleInstanceMutexName("C:\dev\TeacherStory\src\..") <> _
            Game_ResolveSingleInstanceMutexName("C:\Users\X\AppData\Local\TeacherStory"), _
            "mutex : dev et jeu installe ont chacun leur verrou")
    Local $sMutex = Game_ResolveSingleInstanceMutexName(@ScriptDir & "\test_" & @AutoItPID)
    Local $hFirst = _Singleton($sMutex, 1)
    _ok($hFirst <> 0, "1re instance : verrou pris")
    Local $hSecond = _Singleton($sMutex, 1)
    Local $iError = @error
    _ok($hSecond = 0, "2e instance : verrou refuse")
    _eq($iError, 183, "2e instance : @error = ERROR_ALREADY_EXISTS")
    DllCall("kernel32.dll", "bool", "CloseHandle", "handle", $hFirst)
    Local $hAfter = _Singleton($sMutex, 1)
    _ok($hAfter <> 0, "verrou libere : nouvelle instance acceptee")
    DllCall("kernel32.dll", "bool", "CloseHandle", "handle", $hAfter)
EndFunc
