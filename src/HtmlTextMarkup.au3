#include-once

; Textes HTML de l'original traduits dans le markup couleur du jeu.
;
; Les textes de l'original sont en HTML de TextField (« <br/> »,
; « <font color='0xRRGGBB'>...</font> », ou « <font color="#RRGGBB"> » dans
; textes.json, issue #1315) et marquent le gras par « ** »
; (setBoldTag de SuperText, issue #1187, #1204). Le markup du jeu ne connait que
; [0xRRGGBB] et les sauts de ligne : chaque passage colore ou gras est suivi d'un
; retour a $sNormal, le parseur n'ayant pas de balise « couleur par defaut ».
; Sans dependance au jeu (tests/test_bonus_student.au3).
Func HtmlText_ToColorMarkup($sHtml, $sNormal, $sBold)
    Local $s = StringRegExpReplace(String($sHtml), "(?i)<br\s*/?>", @LF)
    $s = StringRegExpReplace($s, "(?i)<font color=['""](?:0x|#)([0-9A-Fa-f]{6})['""]>(.*?)</font>", "[0x$1]$2" & $sNormal)
    Local $aParts = StringSplit($s, "**", 1)
    Local $sOut = $sNormal
    For $i = 1 To $aParts[0]
        If Mod($i, 2) = 0 Then
            $sOut &= $sBold & $aParts[$i] & $sNormal
        Else
            $sOut &= $aParts[$i]
        EndIf
    Next
    Return $sOut
EndFunc
