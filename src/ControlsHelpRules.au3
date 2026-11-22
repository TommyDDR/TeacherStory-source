#include-once
#include "GamepadRules.au3"

; ============================================================================
; Fenetre des commandes : regles pures (issue #1439)
; ----------------------------------------------------------------------------
; Ce qui se decide sans GDI+ ni etat du jeu :
;   - le jeu d'icones de la colonne manette d'apres la manette branchee ;
;   - les lignes de chaque colonne : icones a dessiner et cle i18n de l'action.
;
; Une ligne decrit ses icones par une chaine de jetons separes par des espaces :
;   - un nom d'icone (fichier $CTRL_HELP_ICON_DIR & nom & ".png") ;
;   - "/" : alternative (une touche OU l'autre) ;
;   - "+" : combinaison (maintenir la premiere, appuyer sur la seconde).
;
; Seules les commandes du jeu livre figurent ici : les touches de developpement
; (F1 a F11, pave numerique, A, N, $) n'y sont pas.
;
; Module sans dependance a l'etat du jeu, couvert par
; tests\test_controls_help_rules.au3.
; ============================================================================

Global Const $CTRL_HELP_ICON_DIR = "assets/images/ui/input/"

; Jeu d'icones de la colonne manette.
;   XBOX : manette XInput ;
;   PS4 / PS5 : DualShock 4 / DualSense lues en HID ;
;   BOTH : manette generique ou aucune manette, Xbox et PS4 cote a cote.
Global Enum $CTRL_HELP_PAD_BOTH = 0, $CTRL_HELP_PAD_XBOX, $CTRL_HELP_PAD_PS4, $CTRL_HELP_PAD_PS5

; Identifiants produit (PID Sony) des DualSense et DualSense Edge : seuls Start
; (Options) et Select (Create) different de la DualShock 4.
Global Const $CTRL_HELP_PID_DUALSENSE = 0x0CE6
Global Const $CTRL_HELP_PID_DUALSENSE_EDGE = 0x0DF2

; Colonnes des tableaux de lignes.
Global Const $CTRL_HELP_ROW_ICONS = 0
Global Const $CTRL_HELP_ROW_KEY = 1

; Jeu d'icones pour la famille de manette $iFamily ($PAD_FAMILY_*) et son
; identifiant produit $iPid (0 si inconnu).
Func ControlsHelpRules_PadStyle($iFamily, $iPid)
    Switch $iFamily
        Case $PAD_FAMILY_XINPUT
            Return $CTRL_HELP_PAD_XBOX
        Case $PAD_FAMILY_SONY
            If $iPid = $CTRL_HELP_PID_DUALSENSE Or $iPid = $CTRL_HELP_PID_DUALSENSE_EDGE Then Return $CTRL_HELP_PAD_PS5
            Return $CTRL_HELP_PAD_PS4
    EndSwitch
    Return $CTRL_HELP_PAD_BOTH
EndFunc

; Lignes de la colonne clavier et souris : [n][2] = icones, cle i18n.
Func ControlsHelpRules_GetKeyboardRows()
    Local $aRows[10][2] = [ _
            ["mouse_left", "ControlsHelp_KeyClick"], _
            ["mouse_right", "ControlsHelp_KeyRightClick"], _
            ["keyboard_shift + mouse_left", "ControlsHelp_KeyShiftClick"], _
            ["mouse_scroll", "ControlsHelp_KeyWheel"], _
            ["keyboard_escape", "ControlsHelp_KeyEscape"], _
            ["keyboard_backspace", "ControlsHelp_KeyBack"], _
            ["keyboard_q", "ControlsHelp_KeyQuality"], _
            ["keyboard_d", "ControlsHelp_KeyFps"], _
            ["keyboard_c", "ControlsHelp_KeyHat"], _
            ["keyboard_f12", "ControlsHelp_KeyBug"]]
    Return $aRows
EndFunc

; Lignes de la colonne manette pour le jeu d'icones $iStyle : [n][2] = icones,
; cle i18n. Les sticks sont identiques sur toutes les manettes : une seule icone.
Func ControlsHelpRules_GetPadRows($iStyle)
    ; Cle, Xbox, PS4, PS5 ("" = comme PS4), les deux (Xbox / PS4).
    Local $aDefs[10][5] = [ _
            ["ControlsHelp_PadMove", "xbox_dpad / xbox_stick_l", "playstation_dpad / xbox_stick_l", "", _
                "xbox_dpad / playstation_dpad / xbox_stick_l"], _
            ["ControlsHelp_PadConfirm", "xbox_button_color_a", "playstation_button_color_cross", "", _
                "xbox_button_color_a / playstation_button_color_cross"], _
            ["ControlsHelp_PadCancel", "xbox_button_color_b", "playstation_button_color_circle", "", _
                "xbox_button_color_b / playstation_button_color_circle"], _
            ["ControlsHelp_PadDetail", "xbox_button_color_y", "playstation_button_color_triangle", "", _
                "xbox_button_color_y / playstation_button_color_triangle"], _
            ["ControlsHelp_PadShortcut", "xbox_button_color_x", "playstation_button_color_square", "", _
                "xbox_button_color_x / playstation_button_color_square"], _
            ["ControlsHelp_PadPage", "xbox_lb xbox_rb", "playstation_trigger_l1 playstation_trigger_r1", "", _
                "xbox_lb xbox_rb / playstation_trigger_l1 playstation_trigger_r1"], _
            ["ControlsHelp_PadSubPage", "xbox_lt xbox_rt", "playstation_trigger_l2 playstation_trigger_r2", "", _
                "xbox_lt xbox_rt / playstation_trigger_l2 playstation_trigger_r2"], _
            ["ControlsHelp_PadScroll", "xbox_stick_r", "xbox_stick_r", "", "xbox_stick_r"], _
            ["ControlsHelp_PadStart", "xbox_button_menu", "playstation4_button_options", "playstation5_button_options", _
                "xbox_button_menu / playstation4_button_options"], _
            ["ControlsHelp_PadSelect", "xbox_button_view", "playstation4_button_share", "playstation5_button_create", _
                "xbox_button_view / playstation4_button_share"]]
    Local $iCol = 4
    Switch $iStyle
        Case $CTRL_HELP_PAD_XBOX
            $iCol = 1
        Case $CTRL_HELP_PAD_PS4
            $iCol = 2
        Case $CTRL_HELP_PAD_PS5
            $iCol = 3
    EndSwitch
    Local $iCount = UBound($aDefs)
    Local $aRows[$iCount][2]
    For $i = 0 To $iCount - 1
        Local $sIcons = $aDefs[$i][$iCol]
        If $sIcons = "" Then $sIcons = $aDefs[$i][2]
        $aRows[$i][$CTRL_HELP_ROW_ICONS] = $sIcons
        $aRows[$i][$CTRL_HELP_ROW_KEY] = $aDefs[$i][0]
    Next
    Return $aRows
EndFunc

; Jetons d'une chaine d'icones (tableau 0-base, vide si la chaine l'est).
Func ControlsHelpRules_SplitIcons($sIcons)
    Local $aEmpty[0]
    $sIcons = StringStripWS($sIcons, 7)
    If $sIcons = "" Then Return $aEmpty
    Return StringSplit($sIcons, " ", 2)
EndFunc

; True si le jeton est un separateur ("/" ou "+"), False si c'est une icone.
Func ControlsHelpRules_IsSeparator($sToken)
    Return ($sToken = "/" Or $sToken = "+")
EndFunc

; Chemin de l'icone $sName, relatif a la racine du jeu.
Func ControlsHelpRules_IconPath($sName)
    Return $CTRL_HELP_ICON_DIR & $sName & ".png"
EndFunc
