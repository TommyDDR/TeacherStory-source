#include-once

; Cadres "valeur" du mur de la chambre : emplacements et regles d'affichage
; (issues #397, #399, #1373). Regles pures, sans GDI+ ni etat de scene :
; partagees par le rendu (Render_DrawHomeValeurFrameToGraphics), le hit-test
; (Scene_GetHomeValeurIdAt) et la vue « Chez soi ».
;
; Deblocage : un cadre par grade obtenu au-dela du grade 1 (nb de cadres
; debloques = grade - 1). Le slot i affiche le tableau d'id i + 1.
;
; Le dernier emplacement (issue #1373) est cache derriere la pile de papier
; posee au pied du mur : dans la chambre, il n'est dessine (et survolable)
; qu'une fois la pile partie. La vue « Chez soi » le dessine toujours, pile
; par-dessus.

Global Const $HOME_VALEUR_SLOT_COUNT = 9
; Coin haut-gauche de chaque cadre, depuis $HOME_RENDER_X / $HOME_RENDER_Y.
Global Const $HOME_VALEUR_SLOT_X[$HOME_VALEUR_SLOT_COUNT] = [12, 45, 55, 66, 76, 86, 107, 116, 92]
Global Const $HOME_VALEUR_SLOT_Y[$HOME_VALEUR_SLOT_COUNT] = [16, -2, -7, -13, -16, -14, -2, 0, -3]
; Cadres du mur de droite : sprites retournes.
Global Const $HOME_VALEUR_SLOT_FLIP[$HOME_VALEUR_SLOT_COUNT] = [False, False, False, False, False, True, True, True, True]
; Index du slot cache derriere la pile de papier.
Global Const $HOME_VALEUR_PILE_SLOT = 8

; Nombre de cadres debloques au grade donne (grade - 1, jamais negatif).
Func HomeValeurRules_UnlockedCount($iGrade)
    Local $iUnlocked = Int($iGrade) - 1
    If $iUnlocked < 0 Then $iUnlocked = 0
    Return $iUnlocked
EndFunc

; Le slot $iSlot porte-t-il son tableau au grade donne ?
Func HomeValeurRules_IsSlotUnlocked($iSlot, $iGrade)
    $iSlot = Int($iSlot)
    If $iSlot < 0 Or $iSlot >= $HOME_VALEUR_SLOT_COUNT Then Return False
    Return ($iSlot < HomeValeurRules_UnlockedCount($iGrade))
EndFunc

; Le slot $iSlot est-il dessine ? $bPileGone : la pile de papier a ete
; renversee (chambre). $bAlwaysShowAll : vue « Chez soi », tout est dessine.
Func HomeValeurRules_IsSlotShown($iSlot, $bPileGone, $bAlwaysShowAll = False)
    $iSlot = Int($iSlot)
    If $iSlot < 0 Or $iSlot >= $HOME_VALEUR_SLOT_COUNT Then Return False
    If $bAlwaysShowAll Then Return True
    If $iSlot = $HOME_VALEUR_PILE_SLOT Then Return $bPileGone
    Return True
EndFunc
