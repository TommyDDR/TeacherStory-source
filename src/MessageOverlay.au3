#include-once

; Message modal de l'original (message(html), Manager.hx l. 3081, issue #1187).
;
; L'original assombrit l'ecran (SHADOW_COLOR a 50 %), pose au centre (40 % de la
; hauteur) un panneau noir a 80 % autour d'un texte « big » gris clair, gras en
; blanc, et attend un clic (end("message") des mises en scene). Meme modalite que
; l'overlay d'erreur : un clic n'importe ou le ferme (garde dans Game_HandleInput),
; et une cinematique l'attend par un $TCS_WAIT_CALL sur MessageOverlay_IsClosed.
;
; Le texte arrive deja en markup couleur ([0xRRGGBB], sauts de ligne) :
; HtmlText_ToColorMarkup traduit le HTML des textes de l'original. Sa mise
; en page (mesures mot a mot) est calculee une fois par texte, pas par frame.
; Une icone facultative (issue #1390, cadeau de Noel) prend la place du jeton
; {icon} du texte, ou suit le dernier mot sans jeton ; centree sur sa ligne, qui
; s'agrandit si l'icone est plus haute que le texte.

Global $g_sMessageOverlayText = ""      ; "" = ferme
; Fonction appelee a la fermeture du message affiche ("" : aucune), issue #1319.
Global $g_sMessageOverlayOnClose = ""
; Icone du message affiche (image GDI+ possedee par l'appelant), 0 : aucune.
Global $g_hMessageOverlayIcon = 0
; Messages en attente derriere celui affiche : [n][texte, fonction de fermeture,
; icone]. Deux messages d'une meme frame (prime du mois, cadeau...) s'enchainent
; au lieu de s'ecraser.
Global $g_aMessageOverlayQueue[0][3]

Global Const $MESSAGE_OVERLAY_PAD = 15        ; var p = 15
Global Const $MESSAGE_OVERLAY_MAX_W = 300     ; stf.setSize(300, ...)
Global Const $MESSAGE_OVERLAY_TEXT_SIZE = 14  ; police big 16 de l'original, a notre echelle
Global Const $MESSAGE_OVERLAY_Y_RATIO = 0.4   ; HEI * 0.4 - hauteur / 2
Global Const $MESSAGE_OVERLAY_ICON_GAP = 5    ; ecart entre le dernier mot et l'icone
Global Const $MESSAGE_OVERLAY_ICON_TOKEN = "{icon}" ; place de l'icone dans le texte

; Mise en page en cache : [n][ligne, x, couleur, texte], largeur et hauteur.
Global $g_aMessageOverlayItems[0][4]
Global $g_sMessageOverlayLayoutKey = ""
Global $g_iMessageOverlayTextW = 0
Global $g_iMessageOverlayTextH = 0
Global $g_iMessageOverlayLineH = 0
; Icone placee : ligne (-1 : aucune), x, taille, et hauteur ajoutee a sa ligne.
Global $g_iMessageOverlayIconLine = -1
Global $g_iMessageOverlayIconX = 0
Global $g_iMessageOverlayIconW = 0
Global $g_iMessageOverlayIconH = 0
Global $g_iMessageOverlayIconExtraH = 0

Func MessageOverlay_IsOpen()
    Return ($g_sMessageOverlayText <> "")
EndFunc

; Step WAIT_CALL : le message a ete ferme.
Func MessageOverlay_IsClosed()
    Return Not MessageOverlay_IsOpen()
EndFunc

; $sMarkup : texte deja en markup couleur. $sOnClose : fonction sans argument
; appelee quand le joueur ferme ce message (issue #1319). $hIcon : image GDI+
; affichee apres le dernier mot (issue #1390), 0 : aucune ; elle doit rester
; valide tant que le message est affiche ou en attente (asset ou cache). Un
; message deja ouvert reste affiche : celui-ci attend son tour.
Func MessageOverlay_Show($sMarkup, $sOnClose = "", $hIcon = 0)
    If MessageOverlay_IsOpen() Then
        Local $iCount = UBound($g_aMessageOverlayQueue)
        ReDim $g_aMessageOverlayQueue[$iCount + 1][3]
        $g_aMessageOverlayQueue[$iCount][0] = String($sMarkup)
        $g_aMessageOverlayQueue[$iCount][1] = String($sOnClose)
        $g_aMessageOverlayQueue[$iCount][2] = $hIcon
        Return
    EndIf
    $g_sMessageOverlayText = String($sMarkup)
    $g_sMessageOverlayOnClose = String($sOnClose)
    $g_hMessageOverlayIcon = $hIcon
EndFunc

; Ferme le message affiche, appelle sa fonction de fermeture, puis affiche le
; suivant de la file.
Func MessageOverlay_Close()
    Local $sOnClose = $g_sMessageOverlayOnClose
    $g_sMessageOverlayText = ""
    $g_sMessageOverlayOnClose = ""
    $g_hMessageOverlayIcon = 0
    If $sOnClose <> "" Then Call($sOnClose)
    If MessageOverlay_IsOpen() Or UBound($g_aMessageOverlayQueue) = 0 Then Return
    Local $sNext = $g_aMessageOverlayQueue[0][0]
    Local $sNextOnClose = $g_aMessageOverlayQueue[0][1]
    Local $hNextIcon = $g_aMessageOverlayQueue[0][2]
    Local $iCount = UBound($g_aMessageOverlayQueue)
    For $i = 1 To $iCount - 1
        For $c = 0 To 2
            $g_aMessageOverlayQueue[$i - 1][$c] = $g_aMessageOverlayQueue[$i][$c]
        Next
    Next
    ReDim $g_aMessageOverlayQueue[$iCount - 1][3]
    MessageOverlay_Show($sNext, $sNextOnClose, $hNextIcon)
EndFunc

Func MessageOverlay_Render($hGfx)
    If Not MessageOverlay_IsOpen() Or $hGfx = 0 Then Return

    Local $iViewW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iViewH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    Local $hBg = Render_CreateSolidBrush($COLOR_MESSAGE_OVERLAY_BG)
    _GDIPlus_GraphicsFillRect($hGfx, 0, 0, $iViewW, $iViewH, $hBg)
    _GDIPlus_BrushDispose($hBg)

    Local $iPad = Render_ScaledSize($MESSAGE_OVERLAY_PAD)
    Local $iMaxW = Render_ScaledSize($MESSAGE_OVERLAY_MAX_W)
    If $iMaxW > $iViewW - 2 * $iPad Then $iMaxW = $iViewW - 2 * $iPad
    If Not MessageOverlay_Layout($hGfx, $iMaxW) Then Return

    Local $iPanelW = $g_iMessageOverlayTextW + 2 * $iPad
    Local $iPanelH = $g_iMessageOverlayTextH + 2 * $iPad
    Local $iPanelX = Int(($iViewW - $iPanelW) / 2)
    Local $iPanelY = Int($iViewH * $MESSAGE_OVERLAY_Y_RATIO - $iPanelH / 2)
    If $iPanelY < 0 Then $iPanelY = 0

    Local $hPanel = Render_CreateSolidBrush($COLOR_MESSAGE_OVERLAY_PANEL)
    _GDIPlus_GraphicsFillRect($hGfx, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $hPanel)
    _GDIPlus_BrushDispose($hPanel)

    Local $hFont = Render_GetBigFontRaw($MESSAGE_OVERLAY_TEXT_SIZE)
    If $hFont = 0 Then Return
    Local $hFmt = Render_GetSharedBigStringFormat()
    For $i = 0 To UBound($g_aMessageOverlayItems) - 1
        Local $hBrush = Render_GetSolidBrush($g_aMessageOverlayItems[$i][2])
        Local $tLayout = _GDIPlus_RectFCreate($iPanelX + $iPad + $g_aMessageOverlayItems[$i][1], _
                $iPanelY + $iPad + MessageOverlay_GetLineY($g_aMessageOverlayItems[$i][0]), 4000, $g_iMessageOverlayLineH + 8)
        _GDIPlus_GraphicsDrawStringEx($hGfx, $g_aMessageOverlayItems[$i][3], $hFont, $tLayout, $hFmt, $hBrush)
    Next

    If $g_iMessageOverlayIconLine >= 0 Then
        ; Haut de la ligne de l'icone : l'icone occupe toute sa hauteur agrandie.
        _GDIPlus_GraphicsDrawImageRect($hGfx, $g_hMessageOverlayIcon, $iPanelX + $iPad + $g_iMessageOverlayIconX, _
                $iPanelY + $iPad + $g_iMessageOverlayIconLine * $g_iMessageOverlayLineH, _
                $g_iMessageOverlayIconW, $g_iMessageOverlayIconH)
    EndIf
EndFunc

; Haut du texte d'une ligne : la ligne de l'icone, agrandie, centre son texte ;
; les lignes suivantes descendent de toute la hauteur ajoutee.
Func MessageOverlay_GetLineY($iLine)
    Local $iY = $iLine * $g_iMessageOverlayLineH
    If $g_iMessageOverlayIconLine < 0 Then Return $iY
    If $iLine = $g_iMessageOverlayIconLine Then Return $iY + Int($g_iMessageOverlayIconExtraH / 2)
    If $iLine > $g_iMessageOverlayIconLine Then Return $iY + $g_iMessageOverlayIconExtraH
    Return $iY
EndFunc

; Coupe le texte en mots colores et les range en lignes de $iMaxW au plus. False
; si rien n'est a dessiner.
Func MessageOverlay_Layout($hGfx, $iMaxW)
    Local $sKey = $g_sMessageOverlayText & "|" & $iMaxW & "|" & $g_hMessageOverlayIcon
    If $sKey = $g_sMessageOverlayLayoutKey Then Return (UBound($g_aMessageOverlayItems) > 0)
    $g_sMessageOverlayLayoutKey = $sKey
    ReDim $g_aMessageOverlayItems[0][4]
    $g_iMessageOverlayTextW = 0
    $g_iMessageOverlayTextH = 0
    $g_iMessageOverlayIconLine = -1
    $g_iMessageOverlayIconExtraH = 0

    Local $hFont = Render_GetBigFontRaw($MESSAGE_OVERLAY_TEXT_SIZE)
    If $hFont = 0 Then Return False
    Local $hFmt = Render_GetSharedBigStringFormat()
    Local $iIgnoredW = 0, $iLineH = 0
    Render_MeasureBigTextWithFont($hGfx, $hFont, $hFmt, "Ag", $iIgnoredW, $iLineH)
    If $iLineH < 1 Then $iLineH = $MESSAGE_OVERLAY_TEXT_SIZE
    $g_iMessageOverlayLineH = $iLineH

    Local $aSegs = Render_ParseColorMarkup($g_sMessageOverlayText, $COLOR_MESSAGE_OVERLAY_TEXT)
    Local $iLine = 0, $iCurX = 0, $iSrcLine = -1, $iCount = 0
    For $s = 0 To UBound($aSegs) - 1
        If Int($aSegs[$s][0]) <> $iSrcLine Then
            If $iSrcLine >= 0 Then
                $iLine += 1
                $iCurX = 0
            EndIf
            $iSrcLine = Int($aSegs[$s][0])
        EndIf
        Local $aWords = StringRegExp(String($aSegs[$s][2]), "\S+\h*|\h+", 3)
        If Not IsArray($aWords) Then ContinueLoop
        For $w = 0 To UBound($aWords) - 1
            Local $sWord = $aWords[$w]
            Local $iWordW = 0, $iWordH = 0
            Render_MeasureBigTextWithFont($hGfx, $hFont, $hFmt, $sWord, $iWordW, $iWordH)
            ; Jeton de l'icone : l'image prend sa place, suivie de ses espaces.
            If StringStripWS($sWord, 3) = $MESSAGE_OVERLAY_ICON_TOKEN Then
                Local $iTokenW = 0
                Render_MeasureBigTextWithFont($hGfx, $hFont, $hFmt, $MESSAGE_OVERLAY_ICON_TOKEN, $iTokenW, $iWordH)
                $iCurX = MessageOverlay_LayoutIcon($iLine, $iCurX, $iMaxW, 0, $iWordW - $iTokenW)
                ContinueLoop
            EndIf
            If StringStripWS($sWord, 8) = "" And $iCurX = 0 Then ContinueLoop
            If $iCurX > 0 And $iCurX + $iWordW > $iMaxW Then
                $iLine += 1
                $iCurX = 0
                If StringStripWS($sWord, 8) = "" Then ContinueLoop
            EndIf
            ReDim $g_aMessageOverlayItems[$iCount + 1][4]
            $g_aMessageOverlayItems[$iCount][0] = $iLine
            $g_aMessageOverlayItems[$iCount][1] = $iCurX
            $g_aMessageOverlayItems[$iCount][2] = $aSegs[$s][1]
            $g_aMessageOverlayItems[$iCount][3] = $sWord
            $iCount += 1
            $iCurX += $iWordW
            If $iCurX > $g_iMessageOverlayTextW Then $g_iMessageOverlayTextW = $iCurX
        Next
    Next
    If $iCount = 0 Then Return False
    ; Sans jeton, l'icone suit le dernier mot.
    If $g_iMessageOverlayIconLine < 0 Then MessageOverlay_LayoutIcon($iLine, $iCurX, $iMaxW, Render_ScaledSize($MESSAGE_OVERLAY_ICON_GAP), 0)
    $g_iMessageOverlayTextH = ($iLine + 1) * $iLineH + $g_iMessageOverlayIconExtraH
    Return True
EndFunc

; Place l'icone en ligne $iLine, a $iGap de l'abscisse $iCurX, ou au debut d'une
; nouvelle ligne si elle ne tient pas. Taille native de l'image, sans mise a
; l'echelle. Une seule icone par message. Renvoie l'abscisse qui suit l'icone et
; $iAfterW (ses espaces), $iCurX inchange sans icone.
Func MessageOverlay_LayoutIcon(ByRef $iLine, $iCurX, $iMaxW, $iGap, $iAfterW)
    If $g_hMessageOverlayIcon = 0 Or $g_iMessageOverlayIconLine >= 0 Then Return $iCurX
    Local $iW = _GDIPlus_ImageGetWidth($g_hMessageOverlayIcon)
    Local $iH = _GDIPlus_ImageGetHeight($g_hMessageOverlayIcon)
    If $iW <= 0 Or $iH <= 0 Then Return $iCurX

    Local $iX = $iCurX + $iGap
    If $iCurX > 0 And $iX + $iW > $iMaxW Then
        $iLine += 1
        $iX = 0
    EndIf
    $g_iMessageOverlayIconLine = $iLine
    $g_iMessageOverlayIconX = $iX
    $g_iMessageOverlayIconW = $iW
    $g_iMessageOverlayIconH = $iH
    If $iH > $g_iMessageOverlayLineH Then $g_iMessageOverlayIconExtraH = $iH - $g_iMessageOverlayLineH
    If $iX + $iW > $g_iMessageOverlayTextW Then $g_iMessageOverlayTextW = $iX + $iW
    Return $iX + $iW + $iAfterW
EndFunc
