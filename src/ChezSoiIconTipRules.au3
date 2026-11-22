#include-once

; Popups de survol des encarts « Chapeaux » et « Assistants » de l'ecran Chez soi
; (issue #1396). Regles pures, sans rendu ni base, testees par
; tests\test_chez_soi_icon_tip_rules.au3.

; Etat d'une case de l'encart « Assistants » : assistant debloque (vrai sprite),
; assistant en cours de deblocage (jauge) ou assistant encore verrouille.
Global Enum _
    $CHEZ_SOI_ASSISTANT_SLOT_UNLOCKED = 0, _
    $CHEZ_SOI_ASSISTANT_SLOT_NEXT, _
    $CHEZ_SOI_ASSISTANT_SLOT_LOCKED

; Encart survole par la souris (aucun, chapeaux ou assistants).
Global Enum _
    $CHEZ_SOI_ICON_BLOCK_NONE = 0, _
    $CHEZ_SOI_ICON_BLOCK_HATS, _
    $CHEZ_SOI_ICON_BLOCK_ASSISTANTS

; Etat de la case $iSlot (0-based) : les $iUnlockedCount premieres sont les
; assistants debloques, la suivante la jauge s'il reste un palier ($bHasNext),
; le reste est verrouille.
Func ChezSoiIconTipRules_AssistantSlotState($iSlot, $iUnlockedCount, $bHasNext)
    If $iSlot < $iUnlockedCount Then Return $CHEZ_SOI_ASSISTANT_SLOT_UNLOCKED
    If $bHasNext And $iSlot = $iUnlockedCount Then Return $CHEZ_SOI_ASSISTANT_SLOT_NEXT
    Return $CHEZ_SOI_ASSISTANT_SLOT_LOCKED
EndFunc

; Grade qui debloque le chapeau de la case $iSlot (1-based) de l'encart : la case
; N est le chapeau de la valeur d'id N, debloque au grade N + 1 (HatsModel.au3).
Func ChezSoiIconTipRules_HatUnlockGrade($iSlot)
    Return Int($iSlot) + 1
EndFunc

; Texte avec majuscule initiale, espaces de bord retires (metier d'un ancetre de
; la table `valeurs`, stocke en minuscules : « shérif » -> « Shérif »).
Func ChezSoiIconTipRules_CapitalizeFirst($sText)
    $sText = StringStripWS(String($sText), 3)
    Return StringUpper(StringLeft($sText, 1)) & StringTrimLeft($sText, 1)
EndFunc

; Case (0-based) d'une grille d'icones sous le point ($iX, $iY), ou -1.
; $iGridX/$iGridY : coin haut-gauche de la premiere case ; $iPerRow cases par
; ligne de $iIcon px, espacees de $iGap px ; $iCount cases au total. Les
; interstices entre cases ne comptent pas.
Func ChezSoiIconTipRules_SlotAt($iX, $iY, $iGridX, $iGridY, $iPerRow, $iIcon, $iGap, $iCount)
    If $iPerRow < 1 Or $iIcon < 1 Or $iCount < 1 Then Return -1
    Local $iDx = $iX - $iGridX
    Local $iDy = $iY - $iGridY
    If $iDx < 0 Or $iDy < 0 Then Return -1
    Local $iStep = $iIcon + $iGap
    Local $iCol = Int($iDx / $iStep)
    Local $iRow = Int($iDy / $iStep)
    If $iCol >= $iPerRow Then Return -1
    If Mod($iDx, $iStep) >= $iIcon Or Mod($iDy, $iStep) >= $iIcon Then Return -1
    Local $iSlot = ($iRow * $iPerRow) + $iCol
    If $iSlot >= $iCount Then Return -1
    Return $iSlot
EndFunc
