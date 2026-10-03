#include-once

; Journal du jeu (issue #1092).
;
; Un fichier texte par poste, game.log, dans le dossier des donnees du joueur
; (logs\ sous %LOCALAPPDATA%\TeacherStory en release, a la racine du depot en
; dev). Il accompagne les bug reports : ce que faisait le jeu juste avant le
; probleme.
;
;   Log_Open($sDir)             au demarrage ; rotation au-dela de 1 Mo
;   Log_Info / Log_Warn / Log_Error($sMessage)
;   Log_AddFpsSample($iFps)     une fois par seconde, avec le calcul des FPS
;   Log_FlushFpsAverage($sLabel) FPS moyen depuis le dernier appel
;   Log_Close()                 a la fermeture
;
; Regles :
;   - aucune ecriture depuis la boucle de rendu : evenements rares seulement ;
;   - chaque ligne part sur le disque aussitot (FileFlush) : une erreur fatale
;     ne fait rien perdre de ce qui precede ;
;   - aucun chemin complet dans les messages : il contiendrait le nom
;     d'utilisateur Windows, et le journal est envoye avec les bug reports ;
;   - avant Log_Open (tests, outils), tout appel est sans effet.
;
; Une erreur fatale AutoIt ne peut pas etre journalisee ici : la session se
; termine alors sans ligne « Fin de session », et c'est le launcher qui capte
; le message d'erreur (issue #1095).

Global Const $LOG_FILE_NAME = "game.log"
Global Const $LOG_MAX_BYTES = 1048576

Global $g_hLogFile = -1
Global $g_iLogFpsSum = 0
Global $g_iLogFpsSamples = 0

; Ouvre le journal $sFileName dans $sDir (cree au besoin). Le launcher (#1093)
; ecrit launcher.log a cote de game.log. Si le fichier depasse $LOG_MAX_BYTES,
; il devient <nom>.1.log (une seule archive, l'ancienne est remplacee). False si
; l'ouverture echoue : le programme continue sans journal.
Func Log_Open($sDir, $sFileName = $LOG_FILE_NAME)
    Log_Close()
    If Not FileExists($sDir) And Not DirCreate($sDir) Then Return False

    Local $sPath = $sDir & "\" & $sFileName
    If FileExists($sPath) And Log_ShouldRotate(FileGetSize($sPath)) Then
        FileMove($sPath, $sDir & "\" & Log_GetArchiveName($sFileName), 1)
    EndIf

    $g_hLogFile = FileOpen($sPath, 1 + 256) ; ajout, UTF-8 sans BOM
    If $g_hLogFile = -1 Then Return False
    $g_iLogFpsSum = 0
    $g_iLogFpsSamples = 0
    FileWriteLine($g_hLogFile, "")
    Log_Info("===== Debut de session =====")
    Return True
EndFunc

; Ecrit la ligne de fin de session et ferme le journal.
Func Log_Close()
    If $g_hLogFile = -1 Then Return
    Log_Info("===== Fin de session =====")
    FileClose($g_hLogFile)
    $g_hLogFile = -1
EndFunc

Func Log_IsOpen()
    Return ($g_hLogFile <> -1)
EndFunc

Func Log_Info($sMessage)
    __Log_Write("INFO", $sMessage)
EndFunc

Func Log_Warn($sMessage)
    __Log_Write("WARN", $sMessage)
EndFunc

Func Log_Error($sMessage)
    __Log_Write("ERROR", $sMessage)
EndFunc

; Une entree = une ligne : les retours a la ligne du message sont remplaces par
; " | " pour que chaque ligne du fichier reste datee.
Func Log_FormatLine($sTimestamp, $sLevel, $sMessage)
    Return $sTimestamp & " [" & $sLevel & "] " & StringRegExpReplace($sMessage, "\R", " | ")
EndFunc

Func Log_Timestamp()
    Return @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC & "." & @MSEC
EndFunc

Func Log_ShouldRotate($iSizeBytes)
    Return ($iSizeBytes > $LOG_MAX_BYTES)
EndFunc

; Nom de l'archive d'un journal : game.log -> game.1.log.
Func Log_GetArchiveName($sFileName)
    Return StringRegExpReplace($sFileName, "(?i)(\.log)?$", ".1.log", 1)
EndFunc

; Nom de fichier seul, pour journaliser un chemin sans le dossier (et donc sans
; le nom d'utilisateur).
Func Log_FileName($sPath)
    Return StringRegExpReplace($sPath, "^.*[\\/]", "")
EndFunc

; Echantillon de FPS (une valeur par seconde). Les valeurs nulles (fenetre qui
; demarre) sont ignorees.
Func Log_AddFpsSample($iFps)
    If $iFps <= 0 Then Return
    $g_iLogFpsSum += $iFps
    $g_iLogFpsSamples += 1
EndFunc

; FPS moyen des echantillons accumules (0 sans echantillon).
Func Log_GetFpsAverage()
    If $g_iLogFpsSamples = 0 Then Return 0
    Return Round($g_iLogFpsSum / $g_iLogFpsSamples)
EndFunc

; Journalise le FPS moyen accumule sous l'etiquette $sLabel (la scene qui se
; termine), puis repart de zero.
Func Log_FlushFpsAverage($sLabel)
    If $g_iLogFpsSamples > 0 Then
        Log_Info("FPS moyen " & $sLabel & " : " & Log_GetFpsAverage() & " (" & $g_iLogFpsSamples & " s)")
    EndIf
    $g_iLogFpsSum = 0
    $g_iLogFpsSamples = 0
EndFunc

Func __Log_Write($sLevel, $sMessage)
    If $g_hLogFile = -1 Then Return
    FileWriteLine($g_hLogFile, Log_FormatLine(Log_Timestamp(), $sLevel, $sMessage))
    FileFlush($g_hLogFile)
EndFunc
