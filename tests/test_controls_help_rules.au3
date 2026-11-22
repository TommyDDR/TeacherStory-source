#include-once
#include "..\src\ControlsHelpRules.au3"
#include "_assert.au3"

; Fenetre des commandes du bouton « Aide » (issue #1439).
;
; Contrat teste :
;
;   1. LE JEU D'ICONES : manette XInput = Xbox, Sony = PS4 sauf DualSense (PID)
;      = PS5, generique ou aucune manette = Xbox et PS4 cote a cote.
;   2. LES LIGNES : chaque icone citee existe dans assets, chaque cle est
;      traduite dans les trois langues ; seules Start et Select changent entre
;      PS4 et PS5 ; les deux familles apparaissent quand la manette est inconnue.
;   3. LE CABLAGE : le bouton Aide ouvre la fenetre, modale, dessinee, fermee
;      par Retour arriere, accessible a la manette ; « Rejouer le tutoriel »
;      passe par la question de HelpTutoPopup.

Func Test_ControlsHelpRules()
    _Test_Section("Fenetre des commandes (#1439)")

    ; --- 1. Jeu d'icones --------------------------------------------------------
    _eq(ControlsHelpRules_PadStyle($PAD_FAMILY_XINPUT, 0), $CTRL_HELP_PAD_XBOX, "XInput : icones Xbox")
    _eq(ControlsHelpRules_PadStyle($PAD_FAMILY_SONY, 0x05C4), $CTRL_HELP_PAD_PS4, "DualShock 4 : icones PS4")
    _eq(ControlsHelpRules_PadStyle($PAD_FAMILY_SONY, 0x09CC), $CTRL_HELP_PAD_PS4, "DualShock 4 v2 : icones PS4")
    _eq(ControlsHelpRules_PadStyle($PAD_FAMILY_SONY, $CTRL_HELP_PID_DUALSENSE), $CTRL_HELP_PAD_PS5, "DualSense : icones PS5")
    _eq(ControlsHelpRules_PadStyle($PAD_FAMILY_SONY, $CTRL_HELP_PID_DUALSENSE_EDGE), $CTRL_HELP_PAD_PS5, "DualSense Edge : icones PS5")
    _eq(ControlsHelpRules_PadStyle($PAD_FAMILY_GENERIC, 0x1234), $CTRL_HELP_PAD_BOTH, "generique : les deux")
    _eq(ControlsHelpRules_PadStyle($PAD_FAMILY_NONE, 0), $CTRL_HELP_PAD_BOTH, "aucune manette : les deux")

    ; --- 2. Lignes --------------------------------------------------------------
    Local $aLangs[3] = ["fr", "en", "es"]
    Local $aLangText[3]
    For $i = 0 To 2
        $aLangText[$i] = FileRead(@ScriptDir & "\..\lang\" & $aLangs[$i] & "\ui.txt")
    Next
    Local $sMissingIcons = "", $sMissingKeys = ""
    Local $aKeys = ControlsHelpRules_GetKeyboardRows()
    __Test_ControlsHelpCheckRows($aKeys, $aLangs, $aLangText, $sMissingIcons, $sMissingKeys)
    Local $aStyles[4] = [$CTRL_HELP_PAD_BOTH, $CTRL_HELP_PAD_XBOX, $CTRL_HELP_PAD_PS4, $CTRL_HELP_PAD_PS5]
    For $s = 0 To 3
        Local $aRows = ControlsHelpRules_GetPadRows($aStyles[$s])
        __Test_ControlsHelpCheckRows($aRows, $aLangs, $aLangText, $sMissingIcons, $sMissingKeys)
    Next
    _eq($sMissingIcons, "", "toutes les icones citees existent")
    ; Sens inverse : check_assets.ps1 couvre le dossier par motif, c'est ici
    ; qu'une icone devenue inutile est reperee.
    Local $sAllIcons = " "
    For $r = 0 To UBound($aKeys) - 1
        $sAllIcons &= $aKeys[$r][$CTRL_HELP_ROW_ICONS] & " "
    Next
    For $s = 0 To 3
        Local $aStyleRows = ControlsHelpRules_GetPadRows($aStyles[$s])
        For $r = 0 To UBound($aStyleRows) - 1
            $sAllIcons &= $aStyleRows[$r][$CTRL_HELP_ROW_ICONS] & " "
        Next
    Next
    Local $sUnused = ""
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\" & $CTRL_HELP_ICON_DIR & "*.png")
    If $hSearch <> -1 Then
        While 1
            Local $sFile = FileFindNextFile($hSearch)
            If @error Then ExitLoop
            If Not StringInStr($sAllIcons, " " & StringTrimRight($sFile, 4) & " ") Then $sUnused &= $sFile & " "
        WEnd
        FileClose($hSearch)
    EndIf
    _eq($sUnused, "", "chaque icone du dossier sert a une ligne")
    _eq($sMissingKeys, "", "toutes les cles sont traduites")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\lang\fr\ui.txt"), "ControlsHelp_ReplayTuto=") > 0, "bouton Rejouer traduit")

    Local $aPs4 = ControlsHelpRules_GetPadRows($CTRL_HELP_PAD_PS4)
    Local $aPs5 = ControlsHelpRules_GetPadRows($CTRL_HELP_PAD_PS5)
    Local $sDiff = ""
    For $i = 0 To UBound($aPs4) - 1
        If $aPs4[$i][$CTRL_HELP_ROW_ICONS] <> $aPs5[$i][$CTRL_HELP_ROW_ICONS] Then $sDiff &= $aPs4[$i][$CTRL_HELP_ROW_KEY] & " "
    Next
    _eq(StringStripWS($sDiff, 3), "ControlsHelp_PadStart ControlsHelp_PadSelect", "PS4 / PS5 : seuls Start et Select changent")

    Local $aBoth = ControlsHelpRules_GetPadRows($CTRL_HELP_PAD_BOTH)
    Local $sConfirm = __Test_ControlsHelpIconsOf($aBoth, "ControlsHelp_PadConfirm")
    _ok(StringInStr($sConfirm, "xbox_button_color_a") > 0 And StringInStr($sConfirm, "playstation_button_color_cross") > 0, _
            "les deux : A et Croix pour valider")
    _eq(__Test_ControlsHelpIconsOf(ControlsHelpRules_GetPadRows($CTRL_HELP_PAD_XBOX), "ControlsHelp_PadShortcut"), "xbox_button_color_x", _
            "Xbox : X (gauche) = raccourci, pas valider")
    _eq(__Test_ControlsHelpIconsOf($aBoth, "ControlsHelp_PadStart"), "xbox_button_menu / playstation4_button_options", "les deux : Start Xbox et PS4")

    Local $aTokens = ControlsHelpRules_SplitIcons("keyboard_shift + mouse_left")
    _eq(UBound($aTokens), 3, "jetons : icone, separateur, icone")
    _ok(ControlsHelpRules_IsSeparator("+") And ControlsHelpRules_IsSeparator("/") And Not ControlsHelpRules_IsSeparator("mouse_left"), _
            "separateurs reconnus")
    _eq(UBound(ControlsHelpRules_SplitIcons("")), 0, "chaine vide : aucun jeton")

    ; --- 3. Cablage -------------------------------------------------------------
    Local $sMain = FileRead(@ScriptDir & "\..\src\main.au3")
    _ok(StringInStr($sMain, '#include "ControlsHelp.au3"') > 0, "module inclus")
    _ok(StringRegExp($sMain, "(?s)RenderOutGameUi_IsHelpButtonHit\([^\r\n]*\r?\n\s*ControlsHelp_Open\(\)"), "le bouton Aide ouvre la fenetre")
    _ok(StringInStr($sMain, "If ControlsHelp_IsOpen() Then") > 0, "fenetre modale")
    Local $sModule = FileRead(@ScriptDir & "\..\src\ControlsHelp.au3")
    _ok(StringInStr($sModule, "HelpTutoPopup_Open()") > 0, "Rejouer le tutoriel : question de HelpTutoPopup")
    _ok(StringInStr($sModule, 'Render_RegisterDisposer("ControlsHelp_DisposeCache")') > 0, "caches GDI+ enregistres")
    _ok(StringInStr($sModule, "Gamepad_GetProductId()") > 0, "jeu d'icones d'apres la manette branchee")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\RenderOutGameUi.au3"), "ControlsHelp_Render(") > 0, "fenetre dessinee")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\ScreenNav.au3"), "ControlsHelp_Cancel()") > 0, "retour arriere ferme la fenetre")
    Local $sPad = FileRead(@ScriptDir & "\..\src\PadTargets.au3")
    _ok(StringInStr($sPad, "__PadTargets_AddControlsHelp()") > 0, "fenetre : cibles manette")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\PadFocus.au3"), "ControlsHelp_IsOpen()") > 0, "bandeau bloque sous la fenetre")
EndFunc

; Verifie les icones (fichiers) et les cles (trois langues) d'un tableau de lignes.
Func __Test_ControlsHelpCheckRows(ByRef $aRows, ByRef $aLangs, ByRef $aLangText, ByRef $sMissingIcons, ByRef $sMissingKeys)
    For $i = 0 To UBound($aRows) - 1
        Local $aTokens = ControlsHelpRules_SplitIcons($aRows[$i][$CTRL_HELP_ROW_ICONS])
        If UBound($aTokens) = 0 Then $sMissingIcons &= "(vide:" & $aRows[$i][$CTRL_HELP_ROW_KEY] & ") "
        For $t = 0 To UBound($aTokens) - 1
            If ControlsHelpRules_IsSeparator($aTokens[$t]) Then ContinueLoop
            If Not FileExists(@ScriptDir & "\..\" & ControlsHelpRules_IconPath($aTokens[$t])) Then $sMissingIcons &= $aTokens[$t] & " "
        Next
        For $l = 0 To UBound($aLangs) - 1
            If Not StringRegExp($aLangText[$l], "(?m)^" & $aRows[$i][$CTRL_HELP_ROW_KEY] & "=\S") Then
                $sMissingKeys &= $aLangs[$l] & ":" & $aRows[$i][$CTRL_HELP_ROW_KEY] & " "
            EndIf
        Next
    Next
EndFunc

; Icones de la ligne de cle $sKey, "" si absente.
Func __Test_ControlsHelpIconsOf(ByRef $aRows, $sKey)
    For $i = 0 To UBound($aRows) - 1
        If $aRows[$i][$CTRL_HELP_ROW_KEY] = $sKey Then Return $aRows[$i][$CTRL_HELP_ROW_ICONS]
    Next
    Return ""
EndFunc
