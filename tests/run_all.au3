; Runner UNIQUE de tous les tests automatises (issue #515).
; Lance toute la suite sans demarrer le jeu :
;   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tests\run_all.au3
; (ou double-clic, ou tests\run_tests.bat).
; Resultats : console + tests\last_results.txt. Code de sortie : 0 si tout passe,
; sinon le nombre d'echecs. Pour ajouter une suite : creer tests\test_xxx.au3
; avec une Func Test_Xxx(), l'#include ici, et l'appeler ci-dessous.

#include "_assert.au3"
#include "test_localization.au3"
#include "test_save_serialize.au3"
#include "test_seed_db.au3"

; SQLite demarre une fois (les tests DB ouvrent des bases temporaires).
_SQLite_Startup(_Test_SqliteDllPath(), False, 1)

Test_Localization()
Test_SaveSerialize()
Test_SeedDb()

_SQLite_Shutdown()

Local $sOut = _Test_Report()
FileDelete(@ScriptDir & "\last_results.txt")
FileWrite(@ScriptDir & "\last_results.txt", $sOut)
ConsoleWrite($sOut)
Exit ($g_iTestFail > 0 ? 1 : 0)
