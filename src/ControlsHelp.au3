#include-once
#include "ControlsHelpRules.au3"

; ============================================================================
; Fenetre des commandes du bouton « Aide » (issue #1439)
; ----------------------------------------------------------------------------
; Le bouton « Aide » sous la feuille de l'UI hors-jeu ouvre cette fenetre,
; partout ou il est visible (classe comprise). Deux colonnes :
;   - clavier et souris ;
;   - manette, avec les icones de la manette branchee (Xbox, PS4, PS5), ou
;     Xbox et PS4 cote a cote quand la manette est generique ou absente.
; Les lignes viennent de ControlsHelpRules. Deux boutons en bas :
;   - Rejouer le tutoriel : ouvre la question de HelpTutoPopup (#1435) ;
;   - Fermer.
; Un clic hors des boutons, un clic droit, Echap, Retour arriere ou Rond / B
; ferment aussi.
;
; Modale : gardee dans Input_HandleMouse comme la popup d'achat. Rendue dans la
; zone de jeu (repere de la souris en zone de jeu), sous l'overlay d'erreur,
; avec le voile et le panneau de MessageOverlay.
;
; Le panneau (fond, titres, icones, textes) est cuit une fois dans un bitmap,
; indexe par la langue et le jeu d'icones : chaque image ne fait que le blitter
; puis dessiner les deux boutons et leur survol. Le jeu d'icones est fige a
; l'ouverture : une manette branchee pendant que la fenetre est ouverte compte
; a la prochaine ouverture.
; ============================================================================

Global $g_bControlsHelpOpen = False
; Bouton survole : -1 aucun, sinon $CTRL_HELP_BTN_REPLAY / $CTRL_HELP_BTN_CLOSE.
Global $g_iControlsHelpHover = -1
; Jeu d'icones de la colonne manette ($CTRL_HELP_PAD_*), fixe a l'ouverture.
Global $g_iControlsHelpPadStyle = $CTRL_HELP_PAD_BOTH

; Panneau cuit et sa cle (langue|jeu d'icones).
Global $g_hControlsHelpPanelBitmap = 0
Global $g_sControlsHelpPanelKey = ""
; Icones chargees, par nom (0 = introuvable, deja signale).
Global $g_mControlsHelpIcons[]

Global Const $CTRL_HELP_BTN_REPLAY = 0
Global Const $CTRL_HELP_BTN_CLOSE = 1

Global Const $CTRL_HELP_MARGIN_X = 8           ; ecart entre le panneau et les bords de la zone de jeu
Global Const $CTRL_HELP_PAD = 14               ; marge interieure du panneau
Global Const $CTRL_HELP_COL_GAP = 16           ; ecart entre les deux colonnes
Global Const $CTRL_HELP_TITLE_SIZE = 12        ; titres des colonnes
Global Const $CTRL_HELP_TITLE_H = 20
Global Const $CTRL_HELP_TITLE_ROWS_GAP = 4
Global Const $CTRL_HELP_ROW_H = 28
Global Const $CTRL_HELP_ICON_SIZE = 32         ; icones Kenney 64 px reduites ; leur marge transparente deborde de la ligne
Global Const $CTRL_HELP_SEP_SIZE = 10          ; police des separateurs « / » et « + »
Global Const $CTRL_HELP_SEP_PAD = 1            ; marge de chaque cote d'un separateur
Global Const $CTRL_HELP_ICON_TEXT_GAP = 8      ; ecart entre les icones et le texte
Global Const $CTRL_HELP_TEXT_SIZE = 11         ; texte d'une ligne...
Global Const $CTRL_HELP_TEXT_MIN_SIZE = 8      ; ... reduit jusqu'ici s'il deborde
Global Const $CTRL_HELP_ROWS_BTN_GAP = 10      ; ecart entre les lignes et les boutons
Global Const $CTRL_HELP_BTN_TEXT_SIZE = 12
Global Const $CTRL_HELP_BTN_MIN_W = 80
Global Const $CTRL_HELP_BTN_PAD_X = 15
Global Const $CTRL_HELP_BTN_PAD_Y = 6
Global Const $CTRL_HELP_BTN_GAP = 20
Global Const $CTRL_HELP_BTN_RADIUS = 4

Func ControlsHelp_IsOpen()
    Return $g_bControlsHelpOpen
EndFunc

Func ControlsHelp_Open()
    $g_bControlsHelpOpen = True
    $g_iControlsHelpHover = -1
    $g_iControlsHelpPadStyle = ControlsHelpRules_PadStyle(Gamepad_GetFamily(), Gamepad_GetProductId())
    Sound_PlayUiBip()
EndFunc

Func ControlsHelp_Close()
    $g_bControlsHelpOpen = False
    $g_iControlsHelpHover = -1
EndFunc

; --- Geometrie ----------------------------------------------------------------

; Nombre de lignes de la plus longue colonne.
Func ControlsHelp_GetRowCount()
    Local $aKeys = ControlsHelpRules_GetKeyboardRows()
    Local $aPad = ControlsHelpRules_GetPadRows($g_iControlsHelpPadStyle)
    Return (UBound($aKeys) > UBound($aPad) ? UBound($aKeys) : UBound($aPad))
EndFunc

; Geometrie en coordonnees de la zone de jeu : panneau et rects [x, y, w, h]
; des deux boutons. Mesures avec la police du rendu, donc identiques au dessin
; et au clic. False si rien a dessiner.
Func ControlsHelp_ComputeLayout($hGfx, ByRef $iPanelX, ByRef $iPanelY, ByRef $iPanelW, ByRef $iPanelH, _
        ByRef $aReplay, ByRef $aClose)
    If $hGfx = 0 Then Return False
    Local $hBtnFont = Render_GetBigFontRaw($CTRL_HELP_BTN_TEXT_SIZE)
    If $hBtnFont = 0 Then Return False
    Local $hFmt = Render_GetSharedBigStringFormat()

    Local $iReplayW = 0, $iCloseW = 0, $iBtnTextH = 0
    Render_MeasureBigTextWithFont($hGfx, $hBtnFont, $hFmt, L10n_Get("ControlsHelp_ReplayTuto"), $iReplayW, $iBtnTextH)
    Render_MeasureBigTextWithFont($hGfx, $hBtnFont, $hFmt, L10n_Get("ControlsHelp_Close"), $iCloseW, $iBtnTextH)
    Local $iBtnW = ($iReplayW > $iCloseW ? $iReplayW : $iCloseW) + 2 * $CTRL_HELP_BTN_PAD_X
    If $iBtnW < $CTRL_HELP_BTN_MIN_W Then $iBtnW = $CTRL_HELP_BTN_MIN_W
    Local $iBtnH = $iBtnTextH + 2 * $CTRL_HELP_BTN_PAD_Y

    $iPanelW = $GAME_VIEW_WIDTH - 2 * $CTRL_HELP_MARGIN_X
    $iPanelH = 2 * $CTRL_HELP_PAD + $CTRL_HELP_TITLE_H + $CTRL_HELP_TITLE_ROWS_GAP + _
            ControlsHelp_GetRowCount() * $CTRL_HELP_ROW_H + $CTRL_HELP_ROWS_BTN_GAP + $iBtnH
    $iPanelX = $CTRL_HELP_MARGIN_X
    $iPanelY = Int(($GAME_VIEW_HEIGHT - $iPanelH) / 2)
    If $iPanelY < 0 Then $iPanelY = 0

    Local $iRowW = 2 * $iBtnW + $CTRL_HELP_BTN_GAP
    Local $iBtnX = $iPanelX + Int(($iPanelW - $iRowW) / 2)
    Local $iBtnY = $iPanelY + $iPanelH - $CTRL_HELP_PAD - $iBtnH
    $aReplay[0] = $iBtnX
    $aReplay[1] = $iBtnY
    $aReplay[2] = $iBtnW
    $aReplay[3] = $iBtnH
    $aClose[0] = $iBtnX + $iBtnW + $CTRL_HELP_BTN_GAP
    $aClose[1] = $iBtnY
    $aClose[2] = $iBtnW
    $aClose[3] = $iBtnH
    Return True
EndFunc

; Bouton sous le point ($iX, $iY) de la zone de jeu, -1 si aucun.
Func ControlsHelp_GetButtonAt($iX, $iY)
    If Not $g_bControlsHelpOpen Then Return -1
    Local $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aReplay[4], $aClose[4]
    If Not ControlsHelp_ComputeLayout($g_tEngine[$ENGINE_LOGICAL_GFX], $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aReplay, $aClose) Then Return -1
    If ControlsHelp_PointInRect($iX, $iY, $aReplay) Then Return $CTRL_HELP_BTN_REPLAY
    If ControlsHelp_PointInRect($iX, $iY, $aClose) Then Return $CTRL_HELP_BTN_CLOSE
    Return -1
EndFunc

Func ControlsHelp_PointInRect($iX, $iY, ByRef $aRect)
    Return ($iX >= $aRect[0] And $iX < $aRect[0] + $aRect[2] And $iY >= $aRect[1] And $iY < $aRect[1] + $aRect[3])
EndFunc

; --- Saisie -------------------------------------------------------------------

; $bInGameView : la souris est dans la zone de jeu ($iX, $iY dans son repere).
Func ControlsHelp_UpdateHover($bInGameView, $iX, $iY)
    $g_iControlsHelpHover = ($bInGameView ? ControlsHelp_GetButtonAt($iX, $iY) : -1)
EndFunc

; Clic gauche modal : toujours consomme. « Rejouer le tutoriel » passe la main
; a la question de HelpTutoPopup, tout autre clic ferme.
Func ControlsHelp_HandleClick($bInGameView, $iX, $iY)
    Local $iButton = ($bInGameView ? ControlsHelp_GetButtonAt($iX, $iY) : -1)
    ControlsHelp_Close()
    If $iButton = $CTRL_HELP_BTN_REPLAY Then
        HelpTutoPopup_Open()
    Else
        Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
    EndIf
    Return True
EndFunc

; Annulation (clic droit, Echap, Retour arriere, Rond / B).
Func ControlsHelp_Cancel()
    ControlsHelp_Close()
    Sound_PlaySfx("assets/sounds/sfx/74__SFX_cancel.wav")
EndFunc

; --- Rendu --------------------------------------------------------------------

Func ControlsHelp_Render($hGfx)
    If Not $g_bControlsHelpOpen Or $hGfx = 0 Then Return
    Local $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aReplay[4], $aClose[4]
    If Not ControlsHelp_ComputeLayout($hGfx, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $aReplay, $aClose) Then Return

    ; Voile de MessageOverlay.
    _GDIPlus_GraphicsFillRect($hGfx, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, Render_GetSolidBrush($COLOR_MESSAGE_OVERLAY_BG))

    Local $hPanel = ControlsHelp_GetPanelBitmap($iPanelW, $iPanelH)
    If $hPanel <> 0 Then _GDIPlus_GraphicsDrawImageRect($hGfx, $hPanel, $iPanelX, $iPanelY, $iPanelW, $iPanelH)

    ControlsHelp_DrawButton($hGfx, L10n_Get("ControlsHelp_ReplayTuto"), $aReplay, $g_iControlsHelpHover = $CTRL_HELP_BTN_REPLAY)
    ControlsHelp_DrawButton($hGfx, L10n_Get("ControlsHelp_Close"), $aClose, $g_iControlsHelpHover = $CTRL_HELP_BTN_CLOSE)
EndFunc

; Panneau cuit, recuit quand la langue, le jeu d'icones ou la taille changent.
Func ControlsHelp_GetPanelBitmap($iPanelW, $iPanelH)
    Local $sKey = L10n_Locale() & "|" & $g_iControlsHelpPadStyle & "|" & $iPanelW & "x" & $iPanelH
    If $g_hControlsHelpPanelBitmap <> 0 And $g_sControlsHelpPanelKey = $sKey Then Return $g_hControlsHelpPanelBitmap
    ControlsHelp_DisposePanel()

    Local $hG = 0
    Local $hBitmap = Render_CreateOffscreenBitmap($iPanelW, $iPanelH, $hG)
    If $hBitmap = 0 Then Return 0
    Render_RegisterDisposer("ControlsHelp_DisposeCache")
    ; Icones 64 px reduites : filtrage bicubique de qualite (cuisson unique).
    _GDIPlus_GraphicsSetInterpolationMode($hG, 7)
    _GDIPlus_GraphicsFillRect($hG, 0, 0, $iPanelW, $iPanelH, Render_GetSolidBrush($COLOR_MESSAGE_OVERLAY_PANEL))

    ; Largeur des colonnes selon leur contenu : la colonne manette porte jusqu'a
    ; quatre icones par ligne (Xbox et PS4 cote a cote), la place restante se
    ; partage a parts egales ; si tout ne tient pas, au prorata.
    Local $aKeys = ControlsHelpRules_GetKeyboardRows()
    Local $aPad = ControlsHelpRules_GetPadRows($g_iControlsHelpPadStyle)
    Local $iAvail = $iPanelW - 2 * $CTRL_HELP_PAD - $CTRL_HELP_COL_GAP
    Local $iKeysNeed = ControlsHelp_ColumnNaturalWidth($hG, $aKeys)
    Local $iPadNeed = ControlsHelp_ColumnNaturalWidth($hG, $aPad)
    Local $iKeysW = Int($iAvail / 2)
    If $iKeysNeed + $iPadNeed <= $iAvail Then
        $iKeysW = $iKeysNeed + Int(($iAvail - $iKeysNeed - $iPadNeed) / 2)
    ElseIf $iKeysNeed + $iPadNeed > 0 Then
        $iKeysW = Int($iAvail * $iKeysNeed / ($iKeysNeed + $iPadNeed))
    EndIf
    Local $iTop = $CTRL_HELP_PAD
    ControlsHelp_DrawColumn($hG, L10n_Get("ControlsHelp_KeyboardTitle"), $aKeys, $CTRL_HELP_PAD, $iTop, $iKeysW)
    ControlsHelp_DrawColumn($hG, L10n_Get("ControlsHelp_PadTitle"), $aPad, $CTRL_HELP_PAD + $iKeysW + $CTRL_HELP_COL_GAP, $iTop, _
            $iAvail - $iKeysW)

    _GDIPlus_GraphicsDispose($hG)
    $g_hControlsHelpPanelBitmap = $hBitmap
    $g_sControlsHelpPanelKey = $sKey
    Return $hBitmap
EndFunc

; Une colonne : titre, puis une ligne par commande. Les textes commencent tous
; a la meme abscisse, apres la plus large rangee d'icones de la colonne.
Func ControlsHelp_DrawColumn($hG, $sTitle, ByRef $aRows, $iX, $iY, $iColW)
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $hTitleFont = Render_GetBigFontRaw($CTRL_HELP_TITLE_SIZE)
    If $hTitleFont = 0 Then Return
    Local $iW = 0, $iH = 0
    Render_MeasureBigTextWithFont($hG, $hTitleFont, $hFmt, $sTitle, $iW, $iH)
    Local $tTitle = _GDIPlus_RectFCreate($iX, $iY + Int(($CTRL_HELP_TITLE_H - $iH) / 2), $iColW, $iH + 4)
    _GDIPlus_GraphicsDrawStringEx($hG, $sTitle, $hTitleFont, $tTitle, $hFmt, Render_GetSolidBrush($COLOR_BRAND_YELLOW))

    Local $iTextX = $iX + ControlsHelp_MaxIconsWidth($hG, $aRows) + $CTRL_HELP_ICON_TEXT_GAP
    Local $iTextW = $iX + $iColW - $iTextX

    Local $iRowY = $iY + $CTRL_HELP_TITLE_H + $CTRL_HELP_TITLE_ROWS_GAP
    For $i = 0 To UBound($aRows) - 1
        ControlsHelp_DrawIcons($hG, $aRows[$i][$CTRL_HELP_ROW_ICONS], $iX, $iRowY)
        ControlsHelp_DrawRowText($hG, L10n_Get($aRows[$i][$CTRL_HELP_ROW_KEY]), $iTextX, $iRowY, $iTextW)
        $iRowY += $CTRL_HELP_ROW_H
    Next
EndFunc

; Largeur de la plus large rangee d'icones d'une colonne.
Func ControlsHelp_MaxIconsWidth($hG, ByRef $aRows)
    Local $iMax = 0
    For $i = 0 To UBound($aRows) - 1
        Local $iW = ControlsHelp_MeasureIcons($hG, $aRows[$i][$CTRL_HELP_ROW_ICONS])
        If $iW > $iMax Then $iMax = $iW
    Next
    Return $iMax
EndFunc

; Largeur dont une colonne a besoin pour ecrire tous ses textes a la taille
; normale : icones, ecart, plus long texte.
Func ControlsHelp_ColumnNaturalWidth($hG, ByRef $aRows)
    Local $hFont = Render_GetBigFontRaw($CTRL_HELP_TEXT_SIZE)
    If $hFont = 0 Then Return 0
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $iTextMax = 0, $iW = 0, $iH = 0
    For $i = 0 To UBound($aRows) - 1
        Render_MeasureBigTextWithFont($hG, $hFont, $hFmt, L10n_Get($aRows[$i][$CTRL_HELP_ROW_KEY]), $iW, $iH)
        If $iW > $iTextMax Then $iTextMax = $iW
    Next
    Return ControlsHelp_MaxIconsWidth($hG, $aRows) + $CTRL_HELP_ICON_TEXT_GAP + $iTextMax
EndFunc

; Largeur d'une rangee d'icones (icones et separateurs).
Func ControlsHelp_MeasureIcons($hG, $sIcons)
    Local $aTokens = ControlsHelpRules_SplitIcons($sIcons)
    Local $iW = 0
    For $i = 0 To UBound($aTokens) - 1
        $iW += ControlsHelp_TokenWidth($hG, $aTokens[$i])
    Next
    Return $iW
EndFunc

Func ControlsHelp_TokenWidth($hG, $sToken)
    If Not ControlsHelpRules_IsSeparator($sToken) Then Return $CTRL_HELP_ICON_SIZE
    Local $iW = 0, $iH = 0
    Render_MeasureBigTextWithFont($hG, Render_GetBigFontRaw($CTRL_HELP_SEP_SIZE), Render_GetSharedBigStringFormat(), $sToken, $iW, $iH)
    Return $iW + 2 * $CTRL_HELP_SEP_PAD
EndFunc

; Rangee d'icones de la ligne commencant en ($iX, $iRowY), centree verticalement.
Func ControlsHelp_DrawIcons($hG, $sIcons, $iX, $iRowY)
    Local $aTokens = ControlsHelpRules_SplitIcons($sIcons)
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $hSepFont = Render_GetBigFontRaw($CTRL_HELP_SEP_SIZE)
    Local $iIconY = $iRowY + Int(($CTRL_HELP_ROW_H - $CTRL_HELP_ICON_SIZE) / 2)
    For $i = 0 To UBound($aTokens) - 1
        Local $sToken = $aTokens[$i]
        Local $iW = ControlsHelp_TokenWidth($hG, $sToken)
        If ControlsHelpRules_IsSeparator($sToken) Then
            If $hSepFont <> 0 Then
                Local $iTw = 0, $iTh = 0
                Render_MeasureBigTextWithFont($hG, $hSepFont, $hFmt, $sToken, $iTw, $iTh)
                Local $tSep = _GDIPlus_RectFCreate($iX + $CTRL_HELP_SEP_PAD, $iRowY + Int(($CTRL_HELP_ROW_H - $iTh) / 2), $iTw + 4, $iTh + 4)
                _GDIPlus_GraphicsDrawStringEx($hG, $sToken, $hSepFont, $tSep, $hFmt, Render_GetSolidBrush($COLOR_MESSAGE_OVERLAY_TEXT))
            EndIf
        Else
            Local $hIcon = ControlsHelp_GetIcon($sToken)
            If $hIcon <> 0 Then _GDIPlus_GraphicsDrawImageRect($hG, $hIcon, $iX, $iIconY, $CTRL_HELP_ICON_SIZE, $CTRL_HELP_ICON_SIZE)
        EndIf
        $iX += $iW
    Next
EndFunc

; Texte d'une ligne, reduit d'un point a la fois tant qu'il deborde de $iMaxW.
Func ControlsHelp_DrawRowText($hG, $sText, $iX, $iRowY, $iMaxW)
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $hFont = 0, $iW = 0, $iH = 0
    For $iSize = $CTRL_HELP_TEXT_SIZE To $CTRL_HELP_TEXT_MIN_SIZE Step -1
        $hFont = Render_GetBigFontRaw($iSize)
        If $hFont = 0 Then Return
        Render_MeasureBigTextWithFont($hG, $hFont, $hFmt, $sText, $iW, $iH)
        If $iW <= $iMaxW Then ExitLoop
    Next
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iRowY + Int(($CTRL_HELP_ROW_H - $iH) / 2), $iMaxW + 8, $iH + 4)
    _GDIPlus_GraphicsDrawStringEx($hG, $sText, $hFont, $tLayout, $hFmt, Render_GetSolidBrush($COLOR_WHITE))
EndFunc

; Icone $sName, chargee a la premiere demande (0 si le fichier manque).
Func ControlsHelp_GetIcon($sName)
    If MapExists($g_mControlsHelpIcons, $sName) Then Return $g_mControlsHelpIcons[$sName]
    Local $hImage = Render_LoadImage(ControlsHelpRules_IconPath($sName))
    $g_mControlsHelpIcons[$sName] = $hImage
    If $hImage <> 0 Then Render_RegisterDisposer("ControlsHelp_DisposeCache")
    Return $hImage
EndFunc

; Bouton aux couleurs des lignes de la popup d'achat (fond, survol, lisere blanc).
Func ControlsHelp_DrawButton($hGfx, $sLabel, ByRef $aRect, $bHovered)
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 2)
    Render_FillRoundedRect($hGfx, $aRect[0], $aRect[1], $aRect[2], $aRect[3], $CTRL_HELP_BTN_RADIUS, _
            Render_GetSolidBrush($bHovered ? $BUY_POPUP_HOVER_COLOR : $BUY_POPUP_BG_COLOR))
    _GDIPlus_GraphicsSetSmoothingMode($hGfx, 0)
    Local $hPen = _GDIPlus_PenCreate($BUY_POPUP_BORDER_COLOR, 1)
    _GDIPlus_GraphicsDrawRect($hGfx, $aRect[0], $aRect[1], $aRect[2] - 1, $aRect[3] - 1, $hPen)
    _GDIPlus_PenDispose($hPen)

    Local $hFont = Render_GetBigFontRaw($CTRL_HELP_BTN_TEXT_SIZE)
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $iW = 0, $iH = 0
    Render_MeasureBigTextWithFont($hGfx, $hFont, $hFmt, $sLabel, $iW, $iH)
    Local $tLayout = _GDIPlus_RectFCreate($aRect[0] + Int(($aRect[2] - $iW) / 2), $aRect[1] + Int(($aRect[3] - $iH) / 2), $iW + 8, $iH + 8)
    _GDIPlus_GraphicsDrawStringEx($hGfx, $sLabel, $hFont, $tLayout, $hFmt, Render_GetSolidBrush($BUY_POPUP_TEXT_COLOR))
EndFunc

; --- Caches GDI+ --------------------------------------------------------------

Func ControlsHelp_DisposePanel()
    If $g_hControlsHelpPanelBitmap <> 0 Then _GDIPlus_BitmapDispose($g_hControlsHelpPanelBitmap)
    $g_hControlsHelpPanelBitmap = 0
    $g_sControlsHelpPanelKey = ""
EndFunc

; Disposer enregistre (Render_RegisterDisposer) : panneau cuit et icones.
Func ControlsHelp_DisposeCache()
    ControlsHelp_DisposePanel()
    For $sName In MapKeys($g_mControlsHelpIcons)
        If $g_mControlsHelpIcons[$sName] <> 0 Then _GDIPlus_ImageDispose($g_mControlsHelpIcons[$sName])
    Next
    Local $mEmpty[]
    $g_mControlsHelpIcons = $mEmpty
EndFunc
