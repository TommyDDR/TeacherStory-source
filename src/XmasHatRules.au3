#include-once

; ============================================================================
; Chapeaux de Noel : regles pures (issue #1268)
; ----------------------------------------------------------------------------
; Aucun global du jeu : tout entre par parametre (testable en isolation).
;
; - Chaque lieu a son chapeau (table de reference `xmas_hats`) : maison = noel,
;   salle des profs = renne, classe = bonhomme_neige. Il se debloque en cliquant
;   sur l'etoile du sapin du lieu, pendant Noel.
; - L'etoile occupe le meme rectangle sur sapin1.png et sapin2.png, cale au
;   pixel : colonnes 8 a 14, lignes 0 a 6 (pointe basse comprise). Le hit-test
;   la croise avec l'alpha du sapin : seuls ses pixels opaques comptent.
; - Les chapeaux portables forment un ENSEMBLE : ceux du grade (grade - 1
;   premiers), puis les chapeaux de Noel obtenus, dans l'ordre des cases de
;   l'encart « Chapeaux » (9 a 11).
; ============================================================================

Global Const $XMAS_HAT_PLACE_HOME = "home"
Global Const $XMAS_HAT_PLACE_STAFF = "staff"
Global Const $XMAS_HAT_PLACE_CLASS = "class"

; Rectangle de l'etoile dans le bitmap du sapin (pixels source).
Global Const $XMAS_STAR_SRC_X = 8
Global Const $XMAS_STAR_SRC_Y = 0
Global Const $XMAS_STAR_SRC_W = 7
Global Const $XMAS_STAR_SRC_H = 7

; Le pixel source ($iX, $iY) du sapin est-il dans le rectangle de l'etoile ?
Func XmasHatRules_IsInStarRect($iX, $iY)
    Return ($iX >= $XMAS_STAR_SRC_X And $iX < $XMAS_STAR_SRC_X + $XMAS_STAR_SRC_W _
            And $iY >= $XMAS_STAR_SRC_Y And $iY < $XMAS_STAR_SRC_Y + $XMAS_STAR_SRC_H)
EndFunc

; Cles des chapeaux portables, dans l'ordre des cases de l'encart :
;   - $aGradeKeys : chapeaux de grade ordonnes (index 0 = grade 2) ;
;   - $iGrade : grade courant (grade 1 = aucun chapeau de grade) ;
;   - $aXmasKeys : chapeaux de Noel ordonnes (cases 9, 10, 11) ;
;   - $mOwned : Map cle -> True des chapeaux de Noel obtenus.
; Une cle de Noel deja presente parmi celles du grade n'est pas doublee.
Func XmasHatRules_UnlockedKeys($aGradeKeys, $iGrade, $aXmasKeys, $mOwned)
    Local $iGradeCount = XmasHatRules_GradeUnlockedCount($iGrade, UBound($aGradeKeys))
    Local $aKeys[0]
    For $i = 0 To $iGradeCount - 1
        __XmasHatRules_AppendUnique($aKeys, String($aGradeKeys[$i]))
    Next
    For $i = 0 To UBound($aXmasKeys) - 1
        Local $sKey = String($aXmasKeys[$i])
        If $sKey = "" Then ContinueLoop
        If Not IsMap($mOwned) Or Not MapExists($mOwned, $sKey) Then ContinueLoop
        __XmasHatRules_AppendUnique($aKeys, $sKey)
    Next
    Return $aKeys
EndFunc

; Nombre de chapeaux de grade debloques : grade - 1, borne a [0, $iGradeHatCount].
Func XmasHatRules_GradeUnlockedCount($iGrade, $iGradeHatCount)
    Local $iCount = Int($iGrade) - 1
    If $iCount < 0 Then $iCount = 0
    If $iCount > $iGradeHatCount Then $iCount = $iGradeHatCount
    Return $iCount
EndFunc

; Touche « c » : chapeau suivant dans le cycle [tete nue] + $aUnlocked, qui
; reboucle. Un chapeau porte absent de la liste repart de la tete nue.
Func XmasHatRules_NextHat($aUnlocked, $sSelected)
    Local $iCount = UBound($aUnlocked)
    If $iCount = 0 Then Return ""
    Local $iPos = 0
    If $sSelected <> "" Then
        For $i = 0 To $iCount - 1
            If $aUnlocked[$i] == $sSelected Then
                $iPos = $i + 1
                ExitLoop
            EndIf
        Next
    EndIf
    Local $iNext = Mod($iPos + 1, $iCount + 1)
    If $iNext = 0 Then Return ""
    Return $aUnlocked[$iNext - 1]
EndFunc

Func __XmasHatRules_AppendUnique(ByRef $aKeys, $sKey)
    If $sKey = "" Then Return
    For $i = 0 To UBound($aKeys) - 1
        If $aKeys[$i] == $sKey Then Return
    Next
    ReDim $aKeys[UBound($aKeys) + 1]
    $aKeys[UBound($aKeys) - 1] = $sKey
EndFunc
