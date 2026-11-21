#include-once

; ============================================================================
; Jauge d'XP pleine : alternance de couleurs (issue #1365)
; ----------------------------------------------------------------------------
; Dans l'original, une jauge d'XP pleine (passage de niveau en attente, ou niveau
; maximum du grade rempli) passe sans fin du jaune au vert et retour, en fondu
; de 500 ms entre les deux etats ; sa bordure suit, entre deux autres couleurs.
; Les couleurs vivent avec la jauge (RenderOutGameUi.au3) ; ici, seulement la
; courbe du fondu et le melange de deux couleurs.
;
; Module sans dependance a l'etat du jeu, couvert par tests\test_xp_bar_fx_rules.au3.
; ============================================================================

; Duree d'un fondu d'un etat a l'autre.
Global Const $XP_BAR_FX_FADE_MS = 500

; Part du second etat a l'instant $iTimeMs : 0 au depart, 1 apres un fondu,
; de nouveau 0 apres le fondu retour (dent de scie symetrique, periode 2 x
; $iFadeMs). Lineaire.
Func XpBarFxRules_GetBlend($iTimeMs, $iFadeMs = $XP_BAR_FX_FADE_MS)
    $iFadeMs = Int($iFadeMs)
    If $iFadeMs <= 0 Then Return 0
    Local $fT = Number($iTimeMs)
    If $fT < 0 Then $fT = 0
    Local $iPeriod = 2 * $iFadeMs
    Local $fPhase = $fT - (Floor($fT / $iPeriod) * $iPeriod)
    If $fPhase <= $iFadeMs Then
        Return $fPhase / $iFadeMs
    EndIf
    Return 2 - ($fPhase / $iFadeMs)
EndFunc

; Melange canal par canal de deux couleurs 0xAARRGGBB : $fT = 0 donne $iFrom,
; 1 donne $iTo. Arrondi a l'entier le plus proche.
Func XpBarFxRules_LerpArgb($iFrom, $iTo, $fT)
    If $fT <= 0 Then Return $iFrom
    If $fT >= 1 Then Return $iTo
    Local $iResult = 0
    For $iShift = 0 To 24 Step 8
        Local $iA = BitAND(BitShift($iFrom, $iShift), 0xFF)
        Local $iB = BitAND(BitShift($iTo, $iShift), 0xFF)
        Local $iC = Int($iA + (($iB - $iA) * $fT) + 0.5)
        $iResult = BitOR($iResult, BitShift($iC, -$iShift))
    Next
    Return $iResult
EndFunc
