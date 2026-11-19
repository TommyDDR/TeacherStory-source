#include-once
#include "..\src\GameTipRules.au3"
#include "_assert.au3"

; Alertes de jeu (issue #1291) : gameTip de l'original.
Func Test_GameTipRules()
    _Test_Section("GameTipRules")

    ; --- Une alerte par sujet, une seule en attente --------------------------
    _eq(GameTipRules_Accepts($GAME_TIP_NONE, False), True, "rien en attente, sujet neuf : retenue")
    _eq(GameTipRules_Accepts($GAME_TIP_NONE, True), False, "sujet deja annonce dans le cours : ignoree")
    _eq(GameTipRules_Accepts($GAME_TIP_TIME, False), False, "une autre alerte attend : ignoree")
    _eq(GameTipRules_Accepts($GAME_TIP_HEAL, True), False, "en attente et deja vue : ignoree")

    ; --- Declencheurs --------------------------------------------------------
    _eq(GameTipRules_IsTimeDue(4), False, "temps : quatre tours, pas d'alerte")
    _eq(GameTipRules_IsTimeDue(3), True, "temps : trois tours")
    _eq(GameTipRules_IsTimeDue(1), True, "temps : encore vrai sous trois tours")
    _eq(GameTipRules_IsHealDue(6), False, "self-control : six points, pas d'alerte")
    _eq(GameTipRules_IsHealDue(5), True, "self-control : cinq points")
    _eq(GameTipRules_IsHealDue(1), True, "self-control : un point")
    _eq(GameTipRules_IsHealDue(0), False, "self-control : a zero, c'est la crise")

    ; --- Attente avant l'affichage -------------------------------------------
    _eq(GameTipRules_AdvanceWait(100, 16, False), 116, "le joueur a la main : l'attente court")
    _eq(GameTipRules_AdvanceWait(500, 16, True), 0, "interactions verrouillees : l'attente repart de zero")
    _eq(GameTipRules_IsWaitOver(599), False, "pas encore 600 ms")
    _eq(GameTipRules_IsWaitOver(600), True, "600 ms : l'alerte s'affiche")

    ; --- Glissement d'entree -------------------------------------------------
    _eq(GameTipRules_SlideRemaining(0), 1, "depart : tout le glissement reste a faire")
    _eq(GameTipRules_SlideRemaining(250), 0.25, "a mi-duree : deja les trois quarts du chemin (ease-out)")
    _eq(GameTipRules_SlideRemaining(500), 0, "500 ms : en place")
    _eq(GameTipRules_SlideRemaining(900), 0, "ensuite : en place")
    _eq(GameTipRules_SlideRemaining(-10), 1, "avant le depart : pas encore descendue")

    ; --- Cours recharge ------------------------------------------------------
    _eq(GameTipRules_IsSeenOnLoad($GAME_TIP_TIME, 2, 20), True, "recharge a 2 tours : l'alerte de temps est consommee")
    _eq(GameTipRules_IsSeenOnLoad($GAME_TIP_TIME, 4, 20), False, "recharge a 4 tours : elle reste a venir")
    _eq(GameTipRules_IsSeenOnLoad($GAME_TIP_HEAL, 8, 4), True, "recharge a 4 de self-control : alerte consommee")
    _eq(GameTipRules_IsSeenOnLoad($GAME_TIP_HEAL, 8, 12), False, "recharge a 12 de self-control : elle reste a venir")

    ; --- Tout envoi d'action passe par ActionLock_OnActionSent ---------------
    ; sendAction de l'original ferme la bulle d'alerte ; un son d'envoi joue a la
    ; main la laisserait a l'ecran. Hors de la liste : ce qui n'est pas un envoi
    ; d'action (ouverture du nuancier, selecteur du mode debug).
    Local $sSfx = "21__SFX_actionSend.wav"
    Local $sOffenders = ""
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\src\*.au3")
    If $hSearch <> -1 Then
        While True
            Local $sFile = FileFindNextFile($hSearch)
            If @error Then ExitLoop
            If $sFile = "ActionLock.au3" Or $sFile = "HomeDecoMenu.au3" Or $sFile = "DebugAttackPicker.au3" Then ContinueLoop
            If StringInStr(FileRead(@ScriptDir & "\..\src\" & $sFile), $sSfx, 1) > 0 Then $sOffenders &= " " & $sFile
        WEnd
        FileClose($hSearch)
    EndIf
    _eq($sOffenders, "", "le son d'envoi d'action n'est joue que par ActionLock_OnActionSent")
EndFunc
