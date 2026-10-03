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
; en jeu (#1096) en creera avec le type "player" et le texte du joueur dans
; "description" ; l'envoi en ligne (#1097) lit le meme report.json.
;
; report.json, format 1 (UTF-8 sans BOM) :
;   format            1, incremente si une cle change de sens ou disparait
;                     (une cle ajoutee ne change pas le format)
;   type              "crash" ou "player"
;   created_at        horodatage local ISO 8601 avec decalage UTC
;   game_version      version du jeu installe ("" si illisible)
;   launcher_version  version du launcher ("dev" lance depuis ses sources)
;   os                version de Windows, build, architecture
;   exit_code         code de sortie du jeu, null s'il n'y en a pas
;   message           erreur captee, sans chemin personnel ("" si aucune)
;   description       texte du joueur ("" pour un crash)
;   save_included     la sauvegarde est-elle jointe
;   files             fichiers joints presents dans le zip
;
; Module sans dependance locale : inclus par le launcher depuis son propre
; dossier, il ne peut pas inclure d'autre fichier de src\ (Au3Stripper resout
; les includes relatifs depuis le dossier du script principal).

Global Const $BUGREPORT_FORMAT = 1
Global Const $BUGREPORT_TYPE_CRASH = "crash"
Global Const $BUGREPORT_JSON_NAME = "report.json"

; Contenu d'un rapport (tableau de $BUGREPORT_MAX cases), dans l'ordre des cles
; de report.json. $BUGREPORT_EXIT_CODE : nombre, ou "" pour null.
; $BUGREPORT_FILES : noms separes par "|", rempli par BugReport_Create.
Global Enum _
        $BUGREPORT_TYPE, _
        $BUGREPORT_CREATED_AT, _
        $BUGREPORT_GAME_VERSION, _
        $BUGREPORT_LAUNCHER_VERSION, _
        $BUGREPORT_OS, _
        $BUGREPORT_EXIT_CODE, _
        $BUGREPORT_MESSAGE, _
        $BUGREPORT_DESCRIPTION, _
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
    $aInfo[$BUGREPORT_EXIT_CODE] = ""
    $aInfo[$BUGREPORT_MESSAGE] = ""
    $aInfo[$BUGREPORT_DESCRIPTION] = ""
    $aInfo[$BUGREPORT_SAVE_INCLUDED] = False
    $aInfo[$BUGREPORT_FILES] = ""
    Return $aInfo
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
    Local $sExitCode = (IsNumber($aInfo[$BUGREPORT_EXIT_CODE]) ? String($aInfo[$BUGREPORT_EXIT_CODE]) : "null")

    Return "{" & @CRLF & _
            '  "format": ' & $BUGREPORT_FORMAT & "," & @CRLF & _
            '  "type": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_TYPE]) & '",' & @CRLF & _
            '  "created_at": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_CREATED_AT]) & '",' & @CRLF & _
            '  "game_version": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_GAME_VERSION]) & '",' & @CRLF & _
            '  "launcher_version": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_LAUNCHER_VERSION]) & '",' & @CRLF & _
            '  "os": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_OS]) & '",' & @CRLF & _
            '  "exit_code": ' & $sExitCode & "," & @CRLF & _
            '  "message": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_MESSAGE]) & '",' & @CRLF & _
            '  "description": "' & BugReport_JsonEscape($aInfo[$BUGREPORT_DESCRIPTION]) & '",' & @CRLF & _
            '  "save_included": ' & ($aInfo[$BUGREPORT_SAVE_INCLUDED] ? "true" : "false") & "," & @CRLF & _
            '  "files": [' & $sFiles & "]" & @CRLF & _
            "}" & @CRLF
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
