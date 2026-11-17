#include-once

; Tirage pondere de l'action de chouchou d'un caractere (issue #1197).
;
; Chaque caractere porte une liste ORDONNEE d'actions possibles. Dans une liste
; de n actions, chacune pese n, sauf la derniere qui pese 1 : la derniere action
; d'un caractere est sa rarete. Une liste d'une seule action la tire toujours.
;
;     2 actions : 2 / 1          -> 67 % / 33 %
;     3 actions : 3 / 3 / 1      -> 43 % / 43 % / 14 %
;
; Module sans dependance au jeu (tests\test_pet_skill_rules.au3) : l'ordre vient
; de la colonne `position` de character_pet_skills, le jet de l'appelant.

; Poids de l'action a la position $iPosition (0 = premiere) d'une liste de
; $iCount actions. 0 hors de la liste.
Func PetSkillRules_Weight($iPosition, $iCount)
    If $iCount <= 0 Or $iPosition < 0 Or $iPosition >= $iCount Then Return 0
    If $iPosition = $iCount - 1 Then Return 1
    Return $iCount
EndFunc

; Somme des poids d'une liste de $iCount actions : le nombre de jets possibles.
Func PetSkillRules_TotalWeight($iCount)
    If $iCount <= 0 Then Return 0
    Return ($iCount - 1) * $iCount + 1
EndFunc

; Position de l'action designee par le jet $iRoll (0 a TotalWeight - 1) : les
; jets sont distribues dans l'ordre de la liste, la derniere action n'en recoit
; qu'un. -1 si la liste est vide ou le jet hors bornes.
Func PetSkillRules_PickPosition($iCount, $iRoll)
    Local $iTotal = PetSkillRules_TotalWeight($iCount)
    If $iTotal = 0 Or $iRoll < 0 Or $iRoll >= $iTotal Then Return -1
    If $iRoll = $iTotal - 1 Then Return $iCount - 1
    Return Int($iRoll / $iCount)
EndFunc

; Tire une position dans une liste de $iCount actions. -1 si la liste est vide.
Func PetSkillRules_Draw($iCount)
    Local $iTotal = PetSkillRules_TotalWeight($iCount)
    If $iTotal = 0 Then Return -1
    Return PetSkillRules_PickPosition($iCount, Random(0, $iTotal - 1, 1))
EndFunc
