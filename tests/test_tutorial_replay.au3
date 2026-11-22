#include-once
#include "..\src\SaveDb.au3"
#include "..\src\TutorialRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Rejouer le tutoriel depuis le bouton « Aide » (issue #1435).
;
; Contrat teste :
;
;   1. LA SAUVEGARDE : l'oubli, joue par Save_Exec, vide la table des
;      bulles vues et laisse la sauvegarde signee.
;   2. LA MEMOIRE : apres TutorialRules_Reset, une bulle deja vue s'affiche de
;      nouveau.
;   3. LE CABLAGE : bouton cliquable, popup modale dessinee et accessible a la
;      manette, oubli par Save_Exec puis rechargement, textes traduits.

Func Test_TutorialReplay()
    _Test_Section("Rejouer le tutoriel (#1435)")
    _Test_OpenSharedSeededDb()

    ; --- 1. La sauvegarde -------------------------------------------------------
    Save_BeginTx()
    Save_Exec("INSERT OR IGNORE INTO tutorial_seen (tuto_key) VALUES ('Tuto_Intro1')")
    Save_Exec("INSERT OR IGNORE INTO tutorial_seen (tuto_key) VALUES ('Tuto_HQ1')")
    Save_CommitTx()
    _eq(_Test_Count("tutorial_seen"), 2, "deux bulles vues en sauvegarde")
    Save_Exec("DELETE FROM tutorial_seen")
    _eq(_Test_Count("tutorial_seen"), 0, "bulles vues oubliees")
    _ok(SaveIntegrity_Verify($g_hSaveDb), "sauvegarde toujours signee apres l'oubli")

    ; --- 2. La memoire ----------------------------------------------------------
    TutorialRules_Reset()
    TutorialRules_Request("Tuto_Intro1")
    TutorialRules_Hide()
    _ok(TutorialRules_HasSeen("Tuto_Intro1"), "bulle vue")
    TutorialRules_Reset()
    _ok(Not TutorialRules_HasSeen("Tuto_Intro1"), "remise a zero : plus vue")
    _ok(TutorialRules_Request("Tuto_Intro1"), "elle s'affiche de nouveau")
    TutorialRules_Reset()

    ; --- 3. Le cablage ----------------------------------------------------------
    Local $sTuto = FileRead(@ScriptDir & "\..\src\Tutorial.au3")
    _ok(StringRegExp($sTuto, '(?s)Func Tutorial_ReplayFromStart\(\).*?Save_Exec\("DELETE FROM tutorial_seen"\).*?Tutorial_LoadFromDb\(\).*?EndFunc'), _
            "oubli par Save_Exec puis rechargement")
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    _ok(StringInStr($sMain, '#include "HelpTutoPopup.au3"') > 0, "module inclus")
    _ok(StringInStr($sMain, "RenderOutGameUi_IsHelpButtonHit(") > 0, "bouton Aide cliquable")
    _ok(StringInStr($sMain, "If HelpTutoPopup_IsOpen() Then") > 0, "popup modale")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\HelpTutoPopup.au3"), "Tutorial_ReplayFromStart()") > 0, "Oui rejoue le tutoriel")
    Local $sOutUi = FileRead(@ScriptDir & "\..\src\RenderOutGameUi.au3")
    _ok(StringInStr($sOutUi, "HelpTutoPopup_Render(") > 0, "popup dessinee")
    _ok(StringInStr($sOutUi, "$g_aOutUiHelpHit) ?") > 0, "survol du bouton dans la cle de redessin")
    Local $sPad = FileRead(@ScriptDir & "\..\src\PadTargets.au3")
    _ok(StringInStr($sPad, '"panel.help"') > 0, "bouton Aide : cible manette")
    _ok(StringInStr($sPad, "__PadTargets_AddHelpTutoPopup()") > 0, "popup : cibles manette")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\ScreenNav.au3"), "HelpTutoPopup_Cancel()") > 0, "retour arriere ferme la popup")
    Local $aLangs[3] = ["fr", "en", "es"]
    For $i = 0 To 2
        _ok(StringRegExp(FileRead(@ScriptDir & "\..\lang\" & $aLangs[$i] & "\ui.txt"), "(?m)^HelpTuto_Question=\S"), _
                "question traduite (" & $aLangs[$i] & ")")
    Next
EndFunc
