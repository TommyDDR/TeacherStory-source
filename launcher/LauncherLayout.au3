#include-once
#include <FontConstants.au3>
#include <WinAPIGdi.au3>
#include <WinAPIGdiDC.au3>
#include <WinAPIHObj.au3>

; Mesure des textes des fenetres du launcher (issue #1467) : leur longueur change
; avec la langue, la hauteur d'un paragraphe et la largeur d'un bouton se
; calculent donc, avec la police donnee aux controles.

Global Const $LAUNCHER_FONT_NAME = "Segoe UI"
Global Const $LAUNCHER_FONT_SIZE = 9
Global Const $LAUNCHER_BUTTON_MIN_WIDTH = 104
Global Const $LAUNCHER_BUTTON_PADDING = 28

; Taille [largeur, hauteur] de $sText, coupe en lignes de $iMaxWidth pixels.
Func LauncherLayout_MeasureText($sText, $iMaxWidth, $iFontSize = $LAUNCHER_FONT_SIZE, $iWeight = 400)
    Local $hDC = _WinAPI_GetDC(0)
    Local $iHeight = -Round($iFontSize * _WinAPI_GetDeviceCaps($hDC, $LOGPIXELSY) / 72)
    Local $hFont = _WinAPI_CreateFont($iHeight, 0, 0, 0, $iWeight, False, False, False, $DEFAULT_CHARSET, 0, 0, 0, 0, $LAUNCHER_FONT_NAME)
    Local $hOld = _WinAPI_SelectObject($hDC, $hFont)
    Local $tRect = DllStructCreate("long Left;long Top;long Right;long Bottom")
    $tRect.Right = $iMaxWidth
    ; DT_CALCRECT | DT_WORDBREAK | DT_NOPREFIX : coupure comme celle d'un libelle.
    _WinAPI_DrawText($hDC, $sText, $tRect, BitOR(0x400, 0x10, 0x800))
    _WinAPI_SelectObject($hDC, $hOld)
    _WinAPI_DeleteObject($hFont)
    _WinAPI_ReleaseDC(0, $hDC)
    Local $aSize[2] = [$tRect.Right, $tRect.Bottom]
    Return $aSize
EndFunc

; Hauteur d'un libelle de $iWidth pixels de large.
Func LauncherLayout_GetTextHeight($sText, $iWidth, $iFontSize = $LAUNCHER_FONT_SIZE, $iWeight = 400)
    Local $aSize = LauncherLayout_MeasureText($sText, $iWidth, $iFontSize, $iWeight)
    Return $aSize[1] + 2
EndFunc

; Largeur d'un bouton : son texte et ses marges, jamais moins que la largeur
; commune.
Func LauncherLayout_GetButtonWidth($sText)
    Local $aSize = LauncherLayout_MeasureText($sText, 10000)
    Local $iWidth = $aSize[0] + $LAUNCHER_BUTTON_PADDING
    Return ($iWidth < $LAUNCHER_BUTTON_MIN_WIDTH ? $LAUNCHER_BUTTON_MIN_WIDTH : $iWidth)
EndFunc
