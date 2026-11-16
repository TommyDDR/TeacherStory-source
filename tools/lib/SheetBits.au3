#include-once
#include <GDIPlus.au3>

; Manipulation de pixels bruts pour les generateurs de spritesheet depuis le .fla
; de l'original (tools\build_james_sheet.au3, issue #1141 ; tools\build_medic_sheet.au3,
; issue #1151). Un « bits » est une chaine binaire ARGB 32 bits, ligne par ligne,
; sans pas de ligne : c'est ce qu'on compare pour fusionner les images identiques.

; Pixels bruts (ARGB) d'un rectangle d'une image.
Func Sheet_ReadBits($hBitmap, $iX, $iY, $iW, $iH)
    Local $tLock = _GDIPlus_BitmapLockBits($hBitmap, $iX, $iY, $iW, $iH, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    Local $iStride = DllStructGetData($tLock, "Stride")
    Local $pScan = DllStructGetData($tLock, "Scan0")
    Local $bBits
    If $iStride = $iW * 4 Then
        Local $tData = DllStructCreate("byte[" & $iStride * $iH & "]", $pScan)
        $bBits = DllStructGetData($tData, 1)
    Else
        ; Sous-rectangle : le pas de ligne est celui de l'image entiere.
        Local $tOut = DllStructCreate("byte[" & $iW * 4 * $iH & "]")
        For $y = 0 To $iH - 1
            Local $tRow = DllStructCreate("byte[" & $iW * 4 & "]", $pScan + $y * $iStride)
            Local $tDst = DllStructCreate("byte[" & $iW * 4 & "]", DllStructGetPtr($tOut) + $y * $iW * 4)
            DllStructSetData($tDst, 1, DllStructGetData($tRow, 1))
        Next
        $bBits = DllStructGetData($tOut, 1)
    EndIf
    _GDIPlus_BitmapUnlockBits($hBitmap, $tLock)
    Return $bBits
EndFunc

; Image GDI+ a partir de pixels bruts.
Func Sheet_BitsToBitmap($bBits, $iW, $iH)
    Local $hBmp = _GDIPlus_BitmapCreateFromScan0($iW, $iH)
    Local $tLock = _GDIPlus_BitmapLockBits($hBmp, 0, 0, $iW, $iH, $GDIP_ILMWRITE, $GDIP_PXF32ARGB)
    Local $tData = DllStructCreate("byte[" & $iW * 4 * $iH & "]", DllStructGetData($tLock, "Scan0"))
    DllStructSetData($tData, 1, $bBits)
    _GDIPlus_BitmapUnlockBits($hBmp, $tLock)
    Return $hBmp
EndFunc

; Recadre des pixels bruts (largeur $iW) au rectangle donne ; les pixels hors
; source sont transparents. $bMirror retourne horizontalement le rectangle.
Func Sheet_CropBits(ByRef $tSrc, $iW, $iH, $iX, $iY, $iCw, $iCh, $bMirror = False)
    Local $tOut = DllStructCreate("int[" & $iCw * $iCh & "]")
    For $y = 0 To $iCh - 1
        Local $sy = $iY + $y
        If $sy < 0 Or $sy >= $iH Then ContinueLoop
        For $x = 0 To $iCw - 1
            Local $sx = $bMirror ? ($iX + $iCw - 1 - $x) : ($iX + $x)
            If $sx < 0 Or $sx >= $iW Then ContinueLoop
            DllStructSetData($tOut, 1, DllStructGetData($tSrc, 1, $sy * $iW + $sx + 1), $y * $iCw + $x + 1)
        Next
    Next
    Local $tView = DllStructCreate("byte[" & $iCw * $iCh * 4 & "]", DllStructGetPtr($tOut))
    Return DllStructGetData($tView, 1)
EndFunc

; Pixels bruts vers une structure int[] (lecture pixel par pixel).
Func Sheet_BitsToStruct($bBits)
    Local $t = DllStructCreate("int[" & BinaryLen($bBits) / 4 & "]")
    Local $tB = DllStructCreate("byte[" & BinaryLen($bBits) & "]", DllStructGetPtr($t))
    DllStructSetData($tB, 1, $bBits)
    Return $t
EndFunc

; Boite englobante des pixels opaques de pixels bruts ($iW x $iH), ou 0 si vide.
; Rend [x0, y0, x1, y1] (bornes incluses).
Func Sheet_OpaqueBox($bBits, $iW, $iH)
    Local $t = Sheet_BitsToStruct($bBits)
    Local $iMinX = $iW, $iMinY = $iH, $iMaxX = -1, $iMaxY = -1
    For $y = 0 To $iH - 1
        Local $iRow = $y * $iW
        For $x = 0 To $iW - 1
            If DllStructGetData($t, 1, $iRow + $x + 1) <> 0 Then
                If $x < $iMinX Then $iMinX = $x
                If $x > $iMaxX Then $iMaxX = $x
                If $y < $iMinY Then $iMinY = $y
                $iMaxY = $y
            EndIf
        Next
    Next
    If $iMaxX < 0 Then Return 0
    Local $aBox[4] = [$iMinX, $iMinY, $iMaxX, $iMaxY]
    Return $aBox
EndFunc
