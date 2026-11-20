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

Global $g_sMessageOverlayText = ""      ; "" = ferme
; Fonction appelee a la fermeture du message affiche ("" : aucune), issue #1319.
Global $g_sMessageOverlayOnClose = ""
; Messages en attente derriere celui affiche : [n][texte, fonction de fermeture].
; Deux messages d'une meme frame (prime du mois, cadeau...) s'enchainent au lieu
; de s'ecraser.
Global $g_aMessageOverlayQueue[0][2]

Global Const $MESSAGE_OVERLAY_PAD = 15        ; var p = 15
Global Const $MESSAGE_OVERLAY_MAX_W = 300     ; stf.setSize(300, ...)
Global Const $MESSAGE_OVERLAY_TEXT_SIZE = 14  ; police big 16 de l'original, a notre echelle
Global Const $MESSAGE_OVERLAY_Y_RATIO = 0.4   ; HEI * 0.4 - hauteur / 2

; Mise en page en cache : [n][ligne, x, couleur, texte], largeur et hauteur.
Global $g_aMessageOverlayItems[0][4]
Global $g_sMessageOverlayLayoutKey = ""
Global $g_iMessageOverlayTextW = 0
Global $g_iMessageOverlayTextH = 0
Global $g_iMessageOverlayLineH = 0

Func MessageOverlay_IsOpen()
    Return ($g_sMessageOverlayText <> "")
EndFunc

; Step WAIT_CALL : le message a ete ferme.
Func MessageOverlay_IsClosed()
    Return Not MessageOverlay_IsOpen()
EndFunc

; $sMarkup : texte deja en markup couleur. $sOnClose : fonction sans argument
; appelee quand le joueur ferme ce message (issue #1319). Un message deja ouvert
; reste affiche : celui-ci attend son tour.
Func MessageOverlay_Show($sMarkup, $sOnClose = "")
    If MessageOverlay_IsOpen() Then
        Local $iCount = UBound($g_aMessageOverlayQueue)
        ReDim $g_aMessageOverlayQueue[$iCount + 1][2]
        $g_aMessageOverlayQueue[$iCount][0] = String($sMarkup)
        $g_aMessageOverlayQueue[$iCount][1] = String($sOnClose)
        Return
    EndIf
    $g_sMessageOverlayText = String($sMarkup)
    $g_sMessageOverlayOnClose = String($sOnClose)
EndFunc

; Ferme le message affiche, appelle sa fonction de fermeture, puis affiche le
; suivant de la file.
Func MessageOverlay_Close()
    Local $sOnClose = $g_sMessageOverlayOnClose
    $g_sMessageOverlayText = ""
    $g_sMessageOverlayOnClose = ""
    If $sOnClose <> "" Then Call($sOnClose)
    If MessageOverlay_IsOpen() Or UBound($g_aMessageOverlayQueue) = 0 Then Return
    Local $sNext = $g_aMessageOverlayQueue[0][0]
    Local $sNextOnClose = $g_aMessageOverlayQueue[0][1]
    Local $iCount = UBound($g_aMessageOverlayQueue)
    For $i = 1 To $iCount - 1
        $g_aMessageOverlayQueue[$i - 1][0] = $g_aMessageOverlayQueue[$i][0]
        $g_aMessageOverlayQueue[$i - 1][1] = $g_aMessageOverlayQueue[$i][1]
    Next
    ReDim $g_aMessageOverlayQueue[$iCount - 1][2]
    MessageOverlay_Show($sNext, $sNextOnClose)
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
                $iPanelY + $iPad + $g_aMessageOverlayItems[$i][0] * $g_iMessageOverlayLineH, 4000, $g_iMessageOverlayLineH + 8)
        _GDIPlus_GraphicsDrawStringEx($hGfx, $g_aMessageOverlayItems[$i][3], $hFont, $tLayout, $hFmt, $hBrush)
    Next
EndFunc

; Coupe le texte en mots colores et les range en lignes de $iMaxW au plus. False
; si rien n'est a dessiner.
Func MessageOverlay_Layout($hGfx, $iMaxW)
    Local $sKey = $g_sMessageOverlayText & "|" & $iMaxW
    If $sKey = $g_sMessageOverlayLayoutKey Then Return (UBound($g_aMessageOverlayItems) > 0)
    $g_sMessageOverlayLayoutKey = $sKey
    ReDim $g_aMessageOverlayItems[0][4]
    $g_iMessageOverlayTextW = 0
    $g_iMessageOverlayTextH = 0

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
    $g_iMessageOverlayTextH = ($iLine + 1) * $iLineH
    Return True
EndFunc
