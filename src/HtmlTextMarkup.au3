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

; Decoupe un texte HTML de l'original en lignes d'une seule couleur, pour les
; cartouches au curseur qui dessinent ligne par ligne (infobulle du chrono,
; « ChronoTip », issue #1321). Une ligne (separee par « <br/> ») entierement
; dans un « <font color> » prend cette couleur, sinon $iDefaultColor ; les
; balises sont retirees. Renvoie un tableau [n][2] : [0] = couleur ARGB,
; [1] = texte. Sans dependance au jeu (tests/test_bonus_student.au3).
Func HtmlText_ToColoredLines($sHtml, $iDefaultColor)
    Local $aLines = StringSplit(StringRegExpReplace(String($sHtml), "(?i)<br\s*/?>", @LF), @LF, 1)
    Local $aOut[$aLines[0]][2]
    For $i = 1 To $aLines[0]
        Local $sLine = $aLines[$i]
        Local $iColor = $iDefaultColor
        Local $aFont = StringRegExp($sLine, "(?i)^\s*<font color=['""](?:0x|#)([0-9A-Fa-f]{6})['""]>(.*?)</font>\s*$", 1)
        If IsArray($aFont) Then
            ; BitOR : meme entier signe 32 bits qu'une constante 0xFFRRGGBB.
            $iColor = BitOR(0xFF000000, Dec($aFont[0]))
            $sLine = $aFont[1]
        EndIf
        $aOut[$i - 1][0] = $iColor
        $aOut[$i - 1][1] = StringRegExpReplace($sLine, "<[^>]*>", "")
    Next
    Return $aOut
EndFunc
