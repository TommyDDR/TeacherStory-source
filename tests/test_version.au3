#include-once
#include "_assert.au3"

; Garde du fichier de version (issue #1090).
;
; src\Version.au3 est versionne avec les valeurs de developpement ; seul le
; build de release en ecrit une copie avec $GAME_IS_RELEASE = True. Passer le
; drapeau a True en local pour essayer le mode release est prevu : le commiter
; ne l'est pas (tout lancement depuis les sources se ferait sans outils de dev).
; Le fichier est lu comme du texte, et non inclus : un True commite doit faire
; echouer le test, pas changer le comportement de la suite.

Func Test_Version()
    _Test_Section("Version / mode release (#1090)")

    Local $sVersion = FileRead(@ScriptDir & "\..\src\Version.au3")
    _ok($sVersion <> "", "src\Version.au3 lisible")
    _ok(StringRegExp($sVersion, '(?m)^Global Const \$GAME_IS_RELEASE = False\s*$'), _
            "Version.au3 versionne en mode developpement ($GAME_IS_RELEASE = False)")
    _ok(StringRegExp($sVersion, '(?m)^Global Const \$GAME_VERSION = "0\.0\.0-dev"\s*$'), _
            "Version.au3 versionne avec la version de developpement")

    ; Inclus en tete de main.au3 : tout module peut lire le drapeau.
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    Local $iVersionInclude = StringInStr($sMain, '#include "Version.au3"')
    _ok($iVersionInclude > 0 And $iVersionInclude < StringInStr($sMain, '#include "SceneTypes.au3"'), _
            "main.au3 inclut Version.au3 avant tout module du jeu")
EndFunc
