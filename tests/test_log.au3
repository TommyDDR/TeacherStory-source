#include-once
#include "..\src\Log.au3"
#include "_assert.au3"

; Tests du journal du jeu (issue #1092).
;
; Contrat teste :
;   1. LE FORMAT : « date heure.ms [NIVEAU] message », une entree par ligne
;      (retours a la ligne du message neutralises).
;   2. SANS JOURNAL OUVERT, tout appel est sans effet (tests, outils).
;   3. L'ECRITURE : session ouverte puis fermee, lignes relues dans l'ordre,
;      accents compris (UTF-8 sans BOM), ajout a la suite d'une session
;      precedente.
;   4. LA ROTATION : au-dela de $LOG_MAX_BYTES, game.log devient game.1.log a
;      l'ouverture suivante et un journal neuf demarre.
;   5. LES FPS : moyenne arrondie des echantillons, valeurs nulles ignorees,
;      remise a zero apres ecriture.
;   6. LES CHEMINS : seul le nom de fichier est journalise.

Func _Test_LogReadLines($sPath)
    Local $hFile = FileOpen($sPath, 256)
    Local $sText = FileRead($hFile)
    FileClose($hFile)
    Return StringSplit(StringStripWS(StringReplace($sText, @CRLF, @LF), 2), @LF, 2)
EndFunc

Func Test_Log()
    _Test_Section("Journal (#1092)")

    ; --- 1. Format -----------------------------------------------------------------
    _eq(Log_FormatLine("2026-10-03 21:05:33.123", "INFO", "Scene : ecole -> maison"), _
            "2026-10-03 21:05:33.123 [INFO] Scene : ecole -> maison", "format d'une ligne")
    _eq(Log_FormatLine("t", "WARN", "a" & @CRLF & "b" & @LF & "c"), "t [WARN] a | b | c", "retours a la ligne neutralises")
    _ok(StringRegExp(Log_Timestamp(), '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3}$'), "horodatage au format date heure.ms")

    ; --- 2. Sans journal ouvert ------------------------------------------------------
    _ok(Not Log_IsOpen(), "journal ferme par defaut")
    Log_Info("ignore")
    Log_Close()
    _ok(Not Log_IsOpen(), "appels sans effet tant que le journal n'est pas ouvert")

    ; --- 3. Ecriture -------------------------------------------------------------------
    Local $sDir = @TempDir & "\TeacherStory test journal\logs"
    DirRemove(@TempDir & "\TeacherStory test journal", 1)
    Local $sLog = $sDir & "\game.log"

    _ok(Log_Open($sDir), "journal ouvert (dossier cree)")
    Log_Info("Mission acceptée : Sciences")
    Log_Warn("Erreur affichee : _Err_Test")
    Log_Error("Arret au demarrage : test")
    Log_Close()
    _ok(Not Log_IsOpen(), "journal ferme")

    Local $aLines = _Test_LogReadLines($sLog)
    _eq(UBound($aLines), 6, "session = ligne vide + debut + 3 entrees + fin")
    _ok(StringRegExp($aLines[1], '\[INFO\] ===== Debut de session =====$'), "ligne de debut de session")
    _ok(StringRegExp($aLines[2], '\[INFO\] Mission acceptée : Sciences$'), "entree INFO, accents relus")
    _ok(StringRegExp($aLines[3], '\[WARN\] Erreur affichee : _Err_Test$'), "entree WARN")
    _ok(StringRegExp($aLines[4], '\[ERROR\] Arret au demarrage : test$'), "entree ERROR")
    _ok(StringRegExp($aLines[5], '\[INFO\] ===== Fin de session =====$'), "ligne de fin de session")

    Local $hRaw = FileOpen($sLog, 16)
    Local $bRaw = FileRead($hRaw, 3)
    FileClose($hRaw)
    _ok(String($bRaw) <> "0xEFBBBF", "UTF-8 sans BOM")

    Log_Open($sDir)
    Log_Close()
    _eq(UBound(_Test_LogReadLines($sLog)), 9, "session suivante ajoutee a la suite")

    ; --- 4. Rotation -------------------------------------------------------------------
    _ok(Not Log_ShouldRotate($LOG_MAX_BYTES), "pas de rotation a la taille limite")
    _ok(Log_ShouldRotate($LOG_MAX_BYTES + 1), "rotation au-dela de la taille limite")
    ; Contenu > 1 Mo construit par doublements (StringFormat a un tampon borne).
    Local $sBig = "x"
    While StringLen($sBig) <= $LOG_MAX_BYTES
        $sBig &= $sBig
    WEnd
    Local $hBig = FileOpen($sLog, 2 + 256)
    FileWrite($hBig, $sBig)
    FileClose($hBig)
    Log_Open($sDir)
    Log_Close()
    _ok(FileGetSize($sDir & "\game.1.log") > $LOG_MAX_BYTES, "ancien journal archive en game.1.log")
    _eq(UBound(_Test_LogReadLines($sLog)), 3, "game.log repart d'une session neuve")

    ; --- 5. FPS --------------------------------------------------------------------------
    ; Log_Open repart de zero : les echantillons sont pris apres l'ouverture.
    Log_Open($sDir)
    _eq(Log_GetFpsAverage(), 0, "aucun echantillon : moyenne 0")
    Log_AddFpsSample(0)
    Log_AddFpsSample(300)
    Log_AddFpsSample(202)
    _eq(Log_GetFpsAverage(), 251, "moyenne des echantillons, echantillon nul ignore")
    Log_FlushFpsAverage("ecole")
    Log_Close()
    _eq(Log_GetFpsAverage(), 0, "remise a zero apres ecriture")
    Local $aAfter = _Test_LogReadLines($sLog)
    _ok(StringRegExp($aAfter[UBound($aAfter) - 2], '\[INFO\] FPS moyen ecole : 251 \(2 s\)$'), "FPS moyen journalise sous l'etiquette de la scene")

    ; --- 6. Chemins ----------------------------------------------------------------------
    _eq(Log_FileName("C:\Users\Jean\AppData\Local\TeacherStory\son.wav"), "son.wav", "chemin Windows : nom de fichier seul")
    _eq(Log_FileName("assets/sounds/sfx/a.wav"), "a.wav", "chemin relatif : nom de fichier seul")

    DirRemove(@TempDir & "\TeacherStory test journal", 1)
EndFunc
