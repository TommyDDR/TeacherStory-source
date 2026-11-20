#include-once

; ============================================================================
; Historique des ecrans hors jeu (issue #1319)
; ----------------------------------------------------------------------------
; La touche Retour arriere revient a l'ecran precedent, comme un navigateur.
; Chaque changement d'ecran empile l'ecran quitte ; un retour depile jusqu'au
; premier ecran different de l'ecran courant. « Grandes vacances » n'est jamais
; une destination : c'est un choix de grade, pas une page qu'on rouvre.
;
; Module sans dependance a l'etat du jeu, couvert par tests\test_screen_nav_rules.au3.
; ============================================================================

; Ecrans suivis. GAME = aucun ecran hors jeu (scene, choix de mission, bilan...).
Global Enum $SCREEN_NAV_GAME = 0, $SCREEN_NAV_CHEZ_SOI, $SCREEN_NAV_GRANDES_VACANCES, _
        $SCREEN_NAV_RANKING, $SCREEN_NAV_FORUM

; Profondeur gardee : au-dela, les plus anciens tombent.
Global Const $SCREEN_NAV_HISTORY_MAX = 20

; Empile l'ecran quitte $iScreen.
Func ScreenNavRules_Push(ByRef $aStack, $iScreen)
    Local $iCount = UBound($aStack)
    If $iCount >= $SCREEN_NAV_HISTORY_MAX Then
        ; Decale d'un cran : le plus ancien sort.
        For $i = 1 To $iCount - 1
            $aStack[$i - 1] = $aStack[$i]
        Next
        $aStack[$iCount - 1] = Int($iScreen)
        Return
    EndIf
    ReDim $aStack[$iCount + 1]
    $aStack[$iCount] = Int($iScreen)
EndFunc

; Depile la destination d'un retour depuis $iCurrent : le premier ecran different
; de l'ecran courant et autre que « Grandes vacances ». -1 si l'historique est
; epuise.
Func ScreenNavRules_PopTarget(ByRef $aStack, $iCurrent)
    While UBound($aStack) > 0
        Local $iTop = Int($aStack[UBound($aStack) - 1])
        If UBound($aStack) = 1 Then
            Local $aEmpty[0]
            $aStack = $aEmpty
        Else
            ReDim $aStack[UBound($aStack) - 1]
        EndIf
        If $iTop <> Int($iCurrent) And $iTop <> $SCREEN_NAV_GRANDES_VACANCES Then Return $iTop
    WEnd
    Return -1
EndFunc
