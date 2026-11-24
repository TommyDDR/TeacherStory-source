#include-once

; Ajustement d'un texte d'une ligne a une largeur bornee (issue #1476) : la police
; est reduite point par point, puis le texte est abrege. Regles pures : la mesure
; est recue en parametre, $fnMeasure($hGraphics, $sText, $iSize, $vStyle) rend une
; largeur en px.

; Plus petite police essayee avant d'abreger.
Global Const $TEXT_FIT_MIN_SIZE = 7
; Trois points : le caractere unique manque des polices du jeu.
Global Const $TEXT_FIT_ELLIPSIS = "..."

; Plus grande police, de $iSize a $TEXT_FIT_MIN_SIZE, ou $sText tient dans $iMaxW.
; Rend la police plancher si aucune ne convient, et $iSize s'il est deja dessous.
Func TextFitRules_GetSize($fnMeasure, $hGraphics, $sText, $iSize, $vStyle, $iMaxW)
    While $iSize > $TEXT_FIT_MIN_SIZE
        If $fnMeasure($hGraphics, $sText, $iSize, $vStyle) <= $iMaxW Then Return $iSize
        $iSize -= 1
    WEnd
    Return $iSize
EndFunc

; $sText entier s'il tient dans $iMaxW a la police $iSize, sinon son plus long debut
; suivi de « ... » (dichotomie). Rend au moins les points.
Func TextFitRules_Abridge($fnMeasure, $hGraphics, $sText, $iSize, $vStyle, $iMaxW)
    If $fnMeasure($hGraphics, $sText, $iSize, $vStyle) <= $iMaxW Then Return $sText
    Local $iLow = 0, $iHigh = StringLen($sText) - 1
    While $iLow < $iHigh
        Local $iMid = Int(($iLow + $iHigh + 1) / 2)
        If $fnMeasure($hGraphics, TextFitRules_GetAbridged($sText, $iMid), $iSize, $vStyle) <= $iMaxW Then
            $iLow = $iMid
        Else
            $iHigh = $iMid - 1
        EndIf
    WEnd
    Return TextFitRules_GetAbridged($sText, $iLow)
EndFunc

; Les $iLen premiers caracteres, sans espace final, suivis de « ... ».
Func TextFitRules_GetAbridged($sText, $iLen)
    Return StringStripWS(StringLeft($sText, $iLen), 2) & $TEXT_FIT_ELLIPSIS
EndFunc
