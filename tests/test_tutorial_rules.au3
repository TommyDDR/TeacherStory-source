#include-once
#include "..\src\TutorialRules.au3"
#include "_assert.au3"

; Tutoriel de l'original (issue #1204).
;
; Contrat teste :
;
;   1. UNE SEULE FOIS : une bulle affichee devient vue et ne revient plus ; elle
;      part dans la liste des cles a sauvegarder.
;   2. LA FILE : une bulle demandee pendant qu'une autre est affichee, ou pendant
;      la pause d'une action, attend en fin de file ; un clic en sort une seule ;
;      flushQueue leve la pause et passe a la suivante.
;   3. LES CAS LIMITES DE next() : une bulle de la file vue entre-temps ferme le
;      tutoriel et laisse le reste en file ; un clic pendant la pause remet la
;      bulle en fin de file.
;   4. LE VOILE : il garde son opacite d'une bulle a la suivante, repart de zero
;      apres une fermeture.
;   5. LA SAUVEGARDE : liste des cles vues relue et rendue.
;   6. LE PLACEMENT : boite au-dessus de la zone, dessous si elle sort par le
;      haut, bornee a l'ecran ; interpolation TEase.
;   7. LE TEXTE : le « _ » devant une icone est une espace.
;   8. LE CABLAGE : textes presents, table de sauvegarde, branchements du jeu.

Func Test_TutorialRules()
    _Test_Section("Tutoriel de l'original (#1204)")

    ; --- 1. Une seule fois -----------------------------------------------------
    TutorialRules_Reset()
    _ok(TutorialRules_Request("Tuto_A", "", 2, 10, 20, 30, 40), "premiere demande : affichee")
    _ok(TutorialRules_IsVisible(), "bulle visible")
    _ok(TutorialRules_HasSeen("Tuto_A"), "bulle affichee = vue")
    _eq(TutorialRules_GetCurrent($TUT_Q_KEY), "Tuto_A", "cle de la bulle affichee")
    _eq(TutorialRules_GetCurrent($TUT_Q_ANCHOR), 2, "ancrage conserve")
    _eq(TutorialRules_GetCurrent($TUT_Q_A4), 40, "valeurs d'ancrage conservees")
    Local $aNew = TutorialRules_TakeNewlySeen()
    _eq(UBound($aNew), 1, "une cle a sauvegarder")
    _eq($aNew[0], "Tuto_A", "la cle affichee")
    _eq(UBound(TutorialRules_TakeNewlySeen()), 0, "liste videe apres lecture")
    TutorialRules_Next()
    _ok(Not TutorialRules_IsVisible(), "clic sur la derniere bulle : ferme")
    _ok(Not TutorialRules_Request("Tuto_A"), "bulle vue : jamais redemandee")
    _eq(TutorialRules_QueueLength(), 0, "bulle vue : pas mise en file")

    ; --- 2. La file ------------------------------------------------------------
    TutorialRules_Reset()
    TutorialRules_Request("Tuto_1")
    _ok(Not TutorialRules_Request("Tuto_2", "value=2"), "bulle affichee : la suivante attend")
    TutorialRules_Request("Tuto_3")
    _eq(TutorialRules_QueueLength(), 2, "deux bulles en file")
    _ok(Not TutorialRules_HasSeen("Tuto_2"), "en file = pas encore vue")
    TutorialRules_Next()
    _eq(TutorialRules_GetCurrent($TUT_Q_KEY), "Tuto_2", "clic : la premiere de la file")
    _eq(TutorialRules_GetCurrent($TUT_Q_PARAM), "value=2", "parametre du texte conserve")
    _eq(TutorialRules_QueueLength(), 1, "une seule sortie par clic")
    TutorialRules_Next()
    _eq(TutorialRules_GetCurrent($TUT_Q_KEY), "Tuto_3", "puis la suivante")
    TutorialRules_Next()
    _ok(Not TutorialRules_IsVisible(), "file vide : fermeture")

    TutorialRules_Reset()
    TutorialRules_StartQueuing()
    _ok(Not TutorialRules_Request("Tuto_P1"), "pause : pas d'affichage")
    TutorialRules_Request("Tuto_P2")
    _ok(Not TutorialRules_IsVisible(), "pause : rien a l'ecran")
    _eq(TutorialRules_QueueLength(), 2, "pause : tout en file")
    TutorialRules_Flush()
    _ok(Not TutorialRules_IsPaused(), "flushQueue leve la pause")
    _eq(TutorialRules_GetCurrent($TUT_Q_KEY), "Tuto_P1", "flushQueue : premiere bulle de la file")
    _eq(TutorialRules_QueueLength(), 1, "le reste attend un clic")
    TutorialRules_Flush()
    _eq(TutorialRules_GetCurrent($TUT_Q_KEY), "Tuto_P2", "flushQueue sur une bulle affichee : la suivante")
    TutorialRules_Flush()
    _ok(Not TutorialRules_IsVisible(), "flushQueue sur file vide : fermeture de la bulle affichee")

    ; --- 3. Cas limites de next() ----------------------------------------------
    TutorialRules_Reset()
    TutorialRules_StartQueuing()
    TutorialRules_Request("Tuto_X")
    TutorialRules_Request("Tuto_X")
    TutorialRules_Request("Tuto_Y")
    _eq(TutorialRules_QueueLength(), 3, "doublon en file tant qu'il n'est pas vu")
    TutorialRules_Flush()
    _eq(TutorialRules_GetCurrent($TUT_Q_KEY), "Tuto_X", "le premier s'affiche")
    TutorialRules_Next()
    _ok(Not TutorialRules_IsVisible(), "bulle de la file deja vue : fermeture")
    _eq(TutorialRules_QueueLength(), 1, "le reste de la file attend")
    TutorialRules_Flush()
    _eq(TutorialRules_GetCurrent($TUT_Q_KEY), "Tuto_Y", "et sort au flushQueue suivant")

    TutorialRules_Reset()
    TutorialRules_Request("Tuto_V")
    TutorialRules_Request("Tuto_W")
    TutorialRules_StartQueuing()
    TutorialRules_Next()
    _ok(Not TutorialRules_IsVisible(), "clic pendant la pause : fermeture")
    _eq(TutorialRules_QueueLength(), 1, "la bulle retourne en file")
    _ok(Not TutorialRules_HasSeen("Tuto_W"), "sans etre vue")

    TutorialRules_Reset()
    TutorialRules_Request("Tuto_C1")
    TutorialRules_Request("Tuto_C2")
    TutorialRules_ClearQueue()
    TutorialRules_Hide()
    _eq(TutorialRules_QueueLength(), 0, "changement de scene : file perdue")
    _ok(Not TutorialRules_HasSeen("Tuto_C2"), "bulle perdue : reviendra")

    ; --- 4. Le voile -----------------------------------------------------------
    TutorialRules_Reset()
    Local $iSerial = TutorialRules_GetSerial()
    TutorialRules_Request("Tuto_M1")
    _ok(Not TutorialRules_IsMaskContinued(), "premiere bulle : voile depuis zero")
    _eq(TutorialRules_GetSerial(), $iSerial + 1, "numero de bulle incremente")
    TutorialRules_Request("Tuto_M2")
    TutorialRules_Next()
    _ok(TutorialRules_IsMaskContinued(), "bulle suivante : voile repris")
    TutorialRules_Next()
    TutorialRules_Request("Tuto_M3")
    _ok(Not TutorialRules_IsMaskContinued(), "apres fermeture : voile depuis zero")

    ; --- 5. La sauvegarde ------------------------------------------------------
    TutorialRules_Reset()
    Local $aSeen[3] = ["Tuto_Intro1", "", "Tuto_Swap2"]
    TutorialRules_LoadSeen($aSeen)
    _ok(TutorialRules_HasSeen("Tuto_Intro1") And TutorialRules_HasSeen("Tuto_Swap2"), "cles relues")
    _eq(UBound(TutorialRules_GetSeen()), 2, "cle vide ignoree")
    _ok(Not TutorialRules_Request("Tuto_Intro1"), "cle relue : plus affichee")
    TutorialRules_Reset()
    _eq(UBound(TutorialRules_GetSeen()), 0, "nouvelle partie : rien de vu")

    ; --- 6. Le placement -------------------------------------------------------
    _eq(TutorialRules_Ease(0), 0, "TEase : depart")
    _eq(TutorialRules_Ease(0.5), 0.5, "TEase : symetrique")
    _eq(TutorialRules_Ease(2), 1, "TEase : bornee")
    Local $iBx = 0, $iBy = 0
    TutorialRules_PlaceBox(True, 300, 200, 45, 0, 100, 60, 680, $iBx, $iBy)
    _eq($iBx, 250, "cercle : boite centree sur la zone")
    _eq($iBy, 90, "cercle : au-dessus, a rayon + 5")
    TutorialRules_PlaceBox(True, 300, 80, 45, 0, 100, 60, 680, $iBx, $iBy)
    _eq($iBy, 130, "cercle trop haut : dessous")
    TutorialRules_PlaceBox(True, 660, 200, 45, 0, 100, 60, 680, $iBx, $iBy)
    _eq($iBx, 580, "bornee a droite")
    TutorialRules_PlaceBox(True, 10, 200, 45, 0, 100, 60, 680, $iBx, $iBy)
    _eq($iBx, 0, "bornee a gauche")
    TutorialRules_PlaceBox(False, 200, 285, 225, 60, 100, 60, 680, $iBx, $iBy)
    _eq($iBx, 262, "rectangle : centre sur sa largeur")
    _eq($iBy, 220, "rectangle : au-dessus, a 5 px")
    TutorialRules_PlaceBox(False, 200, 35, 270, 165, 100, 60, 680, $iBx, $iBy)
    _eq($iBy, 205, "rectangle trop haut : dessous")

    ; --- 7. Le texte -----------------------------------------------------------
    _eq(TutorialRules_ExpandIconMarkers("BETISE_({life2}) et ENNUI_{boredom}"), "BETISE ({life2}) et ENNUI {boredom}", _
            "« _ » devant une icone : une espace")
    _eq(TutorialRules_ExpandIconMarkers("a_b"), "a_b", "« _ » ordinaire conserve")

    ; --- 7 bis. Milieu d'un rang (#1307) ---------------------------------------
    Local $aNone[0]
    _eq(TutorialRules_ClosestToRowMiddle($aNone, 8), -1, "rang sans place : aucune")
    Local $aCols1[3] = [0, 6, 2]
    _eq(TutorialRules_ClosestToRowMiddle($aCols1, 8), 2, "8 colonnes : la colonne 2 est la plus proche de 3,5")
    Local $aCols2[2] = [4, 3]
    _eq(TutorialRules_ClosestToRowMiddle($aCols2, 8), 0, "egalite 3 / 4 : la premiere de la liste")
    Local $aCols3[2] = [6, 1]
    _eq(TutorialRules_ClosestToRowMiddle($aCols3, 8), 0, "egalite aux deux bouts : la premiere")
    Local $aCols4[1] = [7]
    _eq(TutorialRules_ClosestToRowMiddle($aCols4, 8), 0, "une seule place : elle")

    ; --- 8. Le cablage ---------------------------------------------------------
    Local $sTuto = FileRead(@ScriptDir & "\..\src\Tutorial.au3")
    Local $sUi = FileRead(@ScriptDir & "\..\lang\fr\ui.txt")
    Local $aKeys = StringRegExp($sTuto, '"(Tuto_\w+)"', 3)
    Local $sMissing = ""
    For $i = 0 To UBound($aKeys) - 1
        If Not StringRegExp($sUi, "(?m)^" & $aKeys[$i] & "=") Then $sMissing &= " " & $aKeys[$i]
    Next
    _eq($sMissing, "", "chaque bulle a son texte")
    Local $aUiKeys = StringRegExp($sUi, "(?m)^(Tuto_\w+)=", 3)
    Local $sUnused = ""
    For $i = 0 To UBound($aUiKeys) - 1
        If Not StringInStr($sTuto, '"' & $aUiKeys[$i] & '"') Then $sUnused &= " " & $aUiKeys[$i]
    Next
    _eq(UBound($aUiKeys), 34, "34 bulles dans les textes de l'original")
    _eq($sUnused, "", "chaque texte de bulle est demande")
    _ok(StringInStr(FileRead(@ScriptDir & "\fixtures\save_schema_v1.sql"), "CREATE TABLE tutorial_seen") > 0, _
            "instantane v1 : table des bulles vues")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\SavePersistence.au3"), "Tutorial_LoadFromDb()") > 0, "bulles vues relues au chargement")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\main.au3"), "Tutorial_Update()") > 0, "file rythmee chaque image")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\main.au3"), "If Tutorial_IsVisible() Then") > 0, "interface verrouillee par une bulle")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\RenderOutGameUi.au3"), "Tutorial_Render(") > 0, "bulle dessinee")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\BuyPopup.au3"), "Tutorial_FlushQueue()") > 0, "popup d'achat : file videe")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\RaiseHand.au3"), "Tutorial_OnHandUp(") > 0, "main levee")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\GameFeedback.au3"), "Tutorial_OnStateAdded(") > 0, "etat pose")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\GameFeedback.au3"), "Tutorial_OnStudentDefeated(") > 0, "eleve vaincu")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\RenderHud.au3"), "Tutorial_OnSwapSelected(") > 0, "changement de place")

    TutorialRules_Reset()
EndFunc
