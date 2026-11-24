#include-once
#include <Date.au3>

; Rapports de bug locaux (issue #1095).
;
; Un rapport est un zip depose dans le dossier reports\ des donnees du joueur :
;
;   TeacherStory-<type>-<version>-<AAAAMMJJ-HHMMSS>.zip
;     report.json      ce qui s'est passe (format ci-dessous)
;     game.log, ...    fichiers joints choisis par l'appelant (journaux,
;                      sauvegarde si le joueur l'accepte)
;
; Le launcher en cree un apres un crash du jeu (type "crash"). Le signalement
; en jeu (#1096, BugReportUi.au3) en cree avec le type "player", le texte du
; joueur et l'etat du jeu au moment de l'appui ; l'envoi en ligne (#1097) lit le
; meme report.json.
;
; report.json, format 1 (UTF-8 sans BOM) :
;   format            1, incremente si une cle change de sens ou disparait
;                     (une cle ajoutee ne change pas le format)
;   type              "crash" ou "player"
;   created_at        horodatage local ISO 8601 avec decalage UTC
;   game_version      version du jeu installe ("" si illisible)
;   launcher_version  version du launcher ("dev" lance depuis ses sources, ""
;                     si inconnue)
;   os                version de Windows, build, architecture
;   language          langue du joueur : "fr", "en", "es" ("" si inconnue)
;   exit_code         code de sortie du jeu, null s'il n'y en a pas
;   message           erreur captee, sans chemin personnel ("" si aucune)
;   description       texte du joueur ("" pour un crash)
;   contact           pseudo, Discord... laisse par le joueur ("" sinon)
;   scene             scene active : "ecole", "salle des profs", "maison"
;   screen            ecran plein ecran affiche par-dessus ("" : la scene)
;   mission           classe, matiere et difficulte ("" sans mission)
;   course            "N/M" : cours en cours en classe, dernier cours joue
;                     pendant une pause ; N depasse M en heures sup
;   turn              "N/M" : tour en cours, en classe seulement
;   fps               images par seconde au moment de l'appui, null si inconnu
;   save_included     la sauvegarde est-elle jointe
;   files             fichiers joints presents dans le zip
;
; Le launcher ne connait pas l'etat du jeu : pour un crash, contact, scene,
; screen, mission, course et turn sont vides et fps vaut null.
;
; Module sans dependance locale : inclus par le launcher depuis son propre
; dossier, il ne peut pas inclure d'autre fichier de src\ (Au3Stripper resout
; les includes relatifs depuis le dossier du script principal).

Global Const $BUGREPORT_FORMAT = 1
Global Const $BUGREPORT_TYPE_CRASH = "crash"
Global Const $BUGREPORT_TYPE_PLAYER = "player"
Global Const $BUGREPORT_JSON_NAME = "report.json"
Global Const $BUGREPORT_SCREENSHOT_NAME = "screenshot.png"

; Contenu d'un rapport (tableau de $BUGREPORT_MAX cases), dans l'ordre des cles
; de report.json. $BUGREPORT_EXIT_CODE et $BUGREPORT_FPS : nombre, ou "" pour
; null. $BUGREPORT_FILES : noms separes par "|", rempli par BugReport_Create.
Global Enum _
        $BUGREPORT_TYPE, _
        $BUGREPORT_CREATED_AT, _
        $BUGREPORT_GAME_VERSION, _
        $BUGREPORT_LAUNCHER_VERSION, _
        $BUGREPORT_OS, _
        $BUGREPORT_LANGUAGE, _
        $BUGREPORT_EXIT_CODE, _
        $BUGREPORT_MESSAGE, _
        $BUGREPORT_DESCRIPTION, _
        $BUGREPORT_CONTACT, _
        $BUGREPORT_SCENE, _
        $BUGREPORT_SCREEN, _
        $BUGREPORT_MISSION, _
        $BUGREPORT_COURSE, _
        $BUGREPORT_TURN, _
        $BUGREPORT_FPS, _
        $BUGREPORT_SAVE_INCLUDED, _
        $BUGREPORT_FILES, _
        $BUGREPORT_MAX

; Rapport vierge du type $sType, horodate maintenant.
Func BugReport_NewInfo($sType, $sGameVersion, $sLauncherVersion)
    Local $aInfo[$BUGREPORT_MAX]
    $aInfo[$BUGREPORT_TYPE] = $sType
    $aInfo[$BUGREPORT_CREATED_AT] = BugReport_Now()
    $aInfo[$BUGREPORT_GAME_VERSION] = $sGameVersion
    $aInfo[$BUGREPORT_LAUNCHER_VERSION] = $sLauncherVersion
    $aInfo[$BUGREPORT_OS] = @OSVersion & " " & @OSBuild & " " & @OSArch
    $aInfo[$BUGREPORT_LANGUAGE] = ""
    $aInfo[$BUGREPORT_EXIT_CODE] = ""
    $aInfo[$BUGREPORT_MESSAGE] = ""
    $aInfo[$BUGREPORT_DESCRIPTION] = ""
    $aInfo[$BUGREPORT_CONTACT] = ""
    $aInfo[$BUGREPORT_SCENE] = ""
    $aInfo[$BUGREPORT_SCREEN] = ""
    $aInfo[$BUGREPORT_MISSION] = ""
    $aInfo[$BUGREPORT_COURSE] = ""
    $aInfo[$BUGREPORT_TURN] = ""
    $aInfo[$BUGREPORT_FPS] = ""
    $aInfo[$BUGREPORT_SAVE_INCLUDED] = False
    $aInfo[$BUGREPORT_FILES] = ""
    Return $aInfo
EndFunc

; --- Etat du jeu ---------------------------------------------------------------------

; Cours pour la cle "course" : celui en cours en classe, le dernier joue pendant
; une pause (salle des profs, maison), ou le compteur des cours termines n'a
; plus a etre complete. "" sans cours prevu.
Func BugReport_FormatCourse($iCoursesElapsed, $iCoursesTotal, $bInClass)
    If $iCoursesTotal <= 0 Then Return ""
    Return ($iCoursesElapsed + ($bInClass ? 1 : 0)) & "/" & $iCoursesTotal
EndFunc

; Tour pour la cle "turn" : le tour en cours, borne au dernier une fois le
; compteur arrive au bout (fin de cours en attente). "" sans tour prevu.
Func BugReport_FormatTurn($iTurnsElapsed, $iTurnMax)
    If $iTurnMax <= 0 Then Return ""
    Local $iTurn = $iTurnsElapsed + 1
    If $iTurn > $iTurnMax Then $iTurn = $iTurnMax
    If $iTurn < 1 Then $iTurn = 1
    Return $iTurn & "/" & $iTurnMax
EndFunc

; --- report.json -------------------------------------------------------------------

Func BugReport_BuildJson(ByRef $aInfo)
    Local $sFiles = ""
    If $aInfo[$BUGREPORT_FILES] <> "" Then
        Local $aNames = StringSplit($aInfo[$BUGREPORT_FILES], "|", 2)
        For $i = 0 To UBound($aNames) - 1
            $sFiles &= ($i > 0 ? ", " : "") & '"' & BugReport_JsonEscape($aNames[$i]) & '"'
        Next
    EndIf
    Return "{" & @CRLF & _
            '  "format": ' & $BUGREPORT_FORMAT & "," & @CRLF & _
            '  "type": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_TYPE]) & '",' & @CRLF & _
            '  "created_at": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_CREATED_AT]) & '",' & @CRLF & _
            '  "game_version": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_GAME_VERSION]) & '",' & @CRLF & _
            '  "launcher_version": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_LAUNCHER_VERSION]) & '",' & @CRLF & _
            '  "os": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_OS]) & '",' & @CRLF & _
            '  "language": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_LANGUAGE]) & '",' & @CRLF & _
            '  "exit_code": ' & BugReport_JsonNumberOrNull($aInfo[$BUGREPORT_EXIT_CODE]) & "," & @CRLF & _
            '  "message": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_MESSAGE]) & '",' & @CRLF & _
            '  "description": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_DESCRIPTION]) & '",' & @CRLF & _
            '  "contact": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_CONTACT]) & '",' & @CRLF & _
            '  "scene": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_SCENE]) & '",' & @CRLF & _
            '  "screen": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_SCREEN]) & '",' & @CRLF & _
            '  "mission": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_MISSION]) & '",' & @CRLF & _
            '  "course": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_COURSE]) & '",' & @CRLF & _
            '  "turn": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_TURN]) & '",' & @CRLF & _
            '  "fps": ' & BugReport_JsonNumberOrNull($aInfo[$BUGREPORT_FPS]) & "," & @CRLF & _
            '  "save_included": ' & ($aInfo[$BUGREPORT_SAVE_INCLUDED] ? "true" : "false") & "," & @CRLF & _
            '  "files": [' & $sFiles & "]" & @CRLF & _
            "}" & @CRLF
EndFunc

Func BugReport_JsonNumberOrNull($vValue)
    Return (IsNumber($vValue) ? String($vValue) : "null")
EndFunc

; Chaine JSON : \ et " echappes, caracteres de controle en \n \r \t ou \u00XX.
; Les caracteres non ASCII restent tels quels (fichier en UTF-8).
Func BugReport_JsonEscape($sValue)
    Local $sOut = StringReplace(String($sValue), "\", "\\")
    $sOut = StringReplace($sOut, '"', '\"')
    $sOut = StringReplace($sOut, @CR, "\r")
    $sOut = StringReplace($sOut, @LF, "\n")
    $sOut = StringReplace($sOut, @TAB, "\t")
    If StringRegExp($sOut, "[\x01-\x1F]") Then
        For $iCode = 1 To 31
            $sOut = StringReplace($sOut, Chr($iCode), "\u" & Hex($iCode, 4))
        Next
    EndIf
    Return $sOut
EndFunc

; --- Horodatage ----------------------------------------------------------------------

; Horodatage ISO 8601 : 2026-10-03T21:55:01+02:00.
Func BugReport_FormatTimestamp($iYear, $iMonth, $iDay, $iHour, $iMinute, $iSecond, $iUtcOffsetMinutes)
    Local $iOffset = Abs($iUtcOffsetMinutes)
    Return StringFormat("%04d-%02d-%02dT%02d:%02d:%02d%s%02d:%02d", $iYear, $iMonth, $iDay, $iHour, $iMinute, $iSecond, _
            ($iUtcOffsetMinutes < 0 ? "-" : "+"), Int($iOffset / 60), Mod($iOffset, 60))
EndFunc

Func BugReport_Now()
    Return BugReport_FormatTimestamp(@YEAR, @MON, @MDAY, @HOUR, @MIN, @SEC, BugReport_GetUtcOffsetMinutes())
EndFunc

; Decalage de l'heure locale sur UTC, en minutes (+120 a Paris l'ete), heure
; d'ete comprise. 0 si le fuseau est illisible.
Func BugReport_GetUtcOffsetMinutes()
    Local $aZone = _Date_Time_GetTimeZoneInformation()
    If @error Or Not IsArray($aZone) Then Return 0
    Local $iBias = $aZone[1]
    Switch $aZone[0]
        Case 1
            $iBias += $aZone[4]
        Case 2
            $iBias += $aZone[7]
    EndSwitch
    Return -$iBias
EndFunc

; --- Nettoyage et nommage ----------------------------------------------------------------

; Remplace le dossier du profil Windows (qui contient le nom d'utilisateur) par
; %USERPROFILE%, sans tenir compte de la casse.
Func BugReport_SanitizePaths($sText, $sUserProfileDir)
    If $sUserProfileDir = "" Then Return $sText
    Return StringReplace($sText, $sUserProfileDir, "%USERPROFILE%")
EndFunc

; Nom du zip : TeacherStory-crash-0.2.0-20261003-215501.zip (sans la version si
; elle est inconnue ou contient des caracteres inattendus).
Func BugReport_GetFileName(ByRef $aInfo)
    Local $sStamp = StringRegExpReplace($aInfo[$BUGREPORT_CREATED_AT], '^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d).*$', '$1$2$3-$4$5$6')
    Local $sVersion = $aInfo[$BUGREPORT_GAME_VERSION]
    Local $sName = "TeacherStory-" & $aInfo[$BUGREPORT_TYPE]
    If StringRegExp($sVersion, '^[0-9A-Za-z.\-]+$') Then $sName &= "-" & $sVersion
    Return $sName & "-" & $sStamp & ".zip"
EndFunc

; --- Creation du zip -----------------------------------------------------------------------

; Cree le rapport dans $sReportsDir (cree au besoin) : report.json et les
; fichiers de $aFiles (chemins complets) qui existent, les absents etant
; ignores. Renseigne $aInfo[$BUGREPORT_FILES]. Le zip est fait par le tar.exe de
; Windows (meme outil que l'extraction des mises a jour), lance DANS le dossier
; de travail avec des noms relatifs : aucun chemin du profil, qui peut contenir
; des caracteres non ASCII, ne passe par sa ligne de commande. Renvoie le chemin
; du zip, "" en cas d'echec.
Func BugReport_Create($sReportsDir, ByRef $aInfo, $aFiles)
    If Not FileExists($sReportsDir) And Not DirCreate($sReportsDir) Then Return ""

    Local $sBaseName = StringTrimRight(BugReport_GetFileName($aInfo), 4)
    Local $sZipName = $sBaseName & ".zip"
    Local $iSuffix = 1
    While FileExists($sReportsDir & "\" & $sZipName)
        $iSuffix += 1
        $sZipName = $sBaseName & "-" & $iSuffix & ".zip"
    WEnd
    Local $sZip = $sReportsDir & "\" & $sZipName
    Local $sWorkDir = $sZip & ".tmp"
    DirRemove($sWorkDir, 1)
    If Not DirCreate($sWorkDir) Then Return ""

    Local $sNames = ""
    Local $sArgs = ""
    For $i = 0 To UBound($aFiles) - 1
        Local $sFileName = StringRegExpReplace($aFiles[$i], "^.*[\\/]", "")
        If Not FileExists($aFiles[$i]) Then ContinueLoop
        If Not FileCopy($aFiles[$i], $sWorkDir & "\" & $sFileName, 1) Then ContinueLoop
        $sNames &= ($sNames = "" ? "" : "|") & $sFileName
        $sArgs &= ' "' & $sFileName & '"'
    Next
    $aInfo[$BUGREPORT_FILES] = $sNames

    Local $hJson = FileOpen($sWorkDir & "\" & $BUGREPORT_JSON_NAME, 2 + 256) ; UTF-8 sans BOM
    If $hJson = -1 Then
        DirRemove($sWorkDir, 1)
        Return ""
    EndIf
    FileWrite($hJson, BugReport_BuildJson($aInfo))
    FileClose($hJson)

    Local $iExit = RunWait('"' & @SystemDir & '\tar.exe" -a -c -f "..\' & $sZipName & '" ' & $BUGREPORT_JSON_NAME & $sArgs, $sWorkDir, @SW_HIDE)
    Local $bFailed = (@error Or $iExit <> 0)
    DirRemove($sWorkDir, 1)
    If $bFailed Or Not FileExists($sZip) Then
        FileDelete($sZip)
        Return ""
    EndIf
    Return $sZip
EndFunc

; Remplace dans le rapport $sZip le fichier qui porte le nom de $sFile par sa
; version actuelle : apres un envoi en echec, le journal du zip garde contient
; ainsi la ligne de cet echec (issue #1473). Les autres fichiers ne changent pas.
; False en cas d'echec : le zip reste alors tel quel.
Func BugReport_RefreshFile($sZip, $sFile)
    If Not FileExists($sZip) Or Not FileExists($sFile) Then Return False
    Local $sZipName = StringRegExpReplace($sZip, "^.*[\\/]", "")
    Local $sWorkDir = $sZip & ".tmp"
    Local $sNewZip = $sZip & ".new.zip"
    DirRemove($sWorkDir, 1)
    If Not DirCreate($sWorkDir) Then Return False

    Local $bDone = __BugReport_Repack($sZipName, $sWorkDir, $sFile)
    If $bDone Then $bDone = (FileMove($sNewZip, $sZip, 1) = 1)
    FileDelete($sNewZip)
    DirRemove($sWorkDir, 1)
    Return $bDone
EndFunc

; Extrait le zip dans $sWorkDir, y remplace le fichier du nom de $sFile, et refait
; le tout dans <zip>.new.zip.
Func __BugReport_Repack($sZipName, $sWorkDir, $sFile)
    Local $sTar = '"' & @SystemDir & '\tar.exe"'
    Local $iExit = RunWait($sTar & ' -x -f "..\' & $sZipName & '"', $sWorkDir, @SW_HIDE)
    If @error Or $iExit <> 0 Then Return False
    Local $sTarget = $sWorkDir & "\" & StringRegExpReplace($sFile, "^.*[\\/]", "")
    If Not FileExists($sTarget) Then Return False
    If Not FileCopy($sFile, $sTarget, 1) Then Return False

    Local $sArgs = ""
    Local $hFind = FileFindFirstFile($sWorkDir & "\*")
    If $hFind = -1 Then Return False
    While 1
        Local $sName = FileFindNextFile($hFind)
        If @error Then ExitLoop
        If $sName <> $BUGREPORT_JSON_NAME Then $sArgs &= ' "' & $sName & '"'
    WEnd
    FileClose($hFind)
    $iExit = RunWait($sTar & ' -a -c -f "..\' & $sZipName & '.new.zip" ' & $BUGREPORT_JSON_NAME & $sArgs, $sWorkDir, @SW_HIDE)
    Return (Not @error And $iExit = 0)
EndFunc
