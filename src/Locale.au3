#include-once

; Choix de la langue (issues #1415, #1467) : langues jouables, langue de Windows,
; argument /lang et langue retenue par le joueur.
;
; Partage par le jeu (Localization.au3, Language.au3) et le launcher, qui ne peut
; pas ouvrir la sauvegarde. Module sans dependance locale : inclus par le launcher
; depuis son propre dossier, il ne peut pas inclure d'autre fichier de src\
; (Au3Stripper resout les includes relatifs depuis le dossier du script principal).

; Langue de reference et langues jouables (issue #1415), dans l'ordre du
; selecteur de langue. Le francais doit rester la premiere : c'est le repli.
Global Const $L10N_DEFAULT_LOCALE = "fr"
Global Const $L10N_LOCALES = "fr|en|es"

; Langues jouables, dans l'ordre du selecteur.
Func L10n_GetLocales()
    Return StringSplit($L10N_LOCALES, "|", 2)
EndFunc

; True si $sLocale est une langue jouable.
Func L10n_IsSupportedLocale($sLocale)
    Local $sClean = StringLower(StringStripWS(String($sLocale), 3))
    If $sClean = "" Then Return False
    Return StringInStr("|" & $L10N_LOCALES & "|", "|" & $sClean & "|") > 0
EndFunc

; Code de locale nettoye (minuscules), ou le francais si la langue n'est pas jouable.
Func L10n_NormalizeLocale($sLocale)
    Local $sClean = StringLower(StringStripWS(String($sLocale), 3))
    If L10n_IsSupportedLocale($sClean) Then Return $sClean
    Return $L10N_DEFAULT_LOCALE
EndFunc

; Locale jouable deduite d'un code de langue Windows ($sOsLang au format de
; @OSLang, ex. "040C"), ou "" si la langue du systeme n'est pas jouable. Seul
; l'octet de poids faible compte : c'est la langue, l'autre octet est le pays
; (fr-FR 040C, fr-BE 080C, en-GB 0809, es-MX 080A...).
Func L10n_LocaleFromOsLang($sOsLang = @OSLang)
    Local $sHex = StringRight(StringStripWS(String($sOsLang), 3), 2)
    If Not StringRegExp($sHex, "^[0-9A-Fa-f]{2}$") Then Return ""
    Switch Dec($sHex)
        Case 0x0C
            Return "fr"
        Case 0x09
            Return "en"
        Case 0x0A
            Return "es"
    EndSwitch
    Return ""
EndFunc

; Locale passee par /lang <code> (ou -lang <code>), "" sinon ou si elle n'est
; pas jouable.
Func L10n_GetCommandLineLocale()
    For $i = 1 To $CmdLine[0] - 1
        Local $sArg = StringLower($CmdLine[$i])
        If $sArg = "/lang" Or $sArg = "-lang" Then
            If L10n_IsSupportedLocale($CmdLine[$i + 1]) Then Return L10n_NormalizeLocale($CmdLine[$i + 1])
            Return ""
        EndIf
    Next
    Return ""
EndFunc

; --- Langue retenue hors de la sauvegarde (issue #1467) -------------------------
;
; Le reglage du joueur vit dans la sauvegarde (app_settings). Le jeu en recopie
; la langue dans un fichier ini a cote d'elle, pour qui ne peut pas la lire : le
; launcher, et les messages du jeu d'avant son ouverture. Le fichier n'est qu'une
; copie : absent ou abime, la langue de Windows prend le relais.
Global Const $L10N_PREFERRED_SECTION = "game"
Global Const $L10N_PREFERRED_KEY = "language"

; Langue copiee dans $sIniPath, "" si le fichier manque ou si elle n'est pas
; jouable.
Func L10n_ReadPreferredLocale($sIniPath)
    Local $sLocale = IniRead($sIniPath, $L10N_PREFERRED_SECTION, $L10N_PREFERRED_KEY, "")
    If Not L10n_IsSupportedLocale($sLocale) Then Return ""
    Return L10n_NormalizeLocale($sLocale)
EndFunc

; Copie $sLocale dans $sIniPath ("" : le joueur n'a rien choisi, la copie est
; retiree). Rien n'est ecrit si elle est deja a jour.
Func L10n_WritePreferredLocale($sIniPath, $sLocale)
    If Not L10n_IsSupportedLocale($sLocale) Then
        If FileExists($sIniPath) Then IniDelete($sIniPath, $L10N_PREFERRED_SECTION, $L10N_PREFERRED_KEY)
        Return
    EndIf
    $sLocale = L10n_NormalizeLocale($sLocale)
    If IniRead($sIniPath, $L10N_PREFERRED_SECTION, $L10N_PREFERRED_KEY, "") == $sLocale Then Return
    IniWrite($sIniPath, $L10N_PREFERRED_SECTION, $L10N_PREFERRED_KEY, $sLocale)
EndFunc

; Langue sans la sauvegarde, par priorite : /lang, copie du choix du joueur,
; langue de Windows, francais.
Func L10n_ResolveEarlyLocale($sIniPath, $sOsLang = @OSLang)
    Local $sLocale = L10n_GetCommandLineLocale()
    If $sLocale = "" Then $sLocale = L10n_ReadPreferredLocale($sIniPath)
    If $sLocale = "" Then $sLocale = L10n_LocaleFromOsLang($sOsLang)
    If $sLocale = "" Then $sLocale = $L10N_DEFAULT_LOCALE
    Return $sLocale
EndFunc
