#include-once

; Index eleve -> marcheur (issue #1295).
;
; LE PROBLEME : le registre des marcheurs ($g_aStudentWalkers, StudentWalk.au3)
; est une liste, une ligne par eleve leve de sa chaise. Savoir si UN eleve
; marche ou se tient debout obligeait a la balayer, et la question tombe
; plusieurs fois par eleve et PAR FRAME dans le rendu de la classe (debout ?
; devant sa chaise ? en sortie ? quel pas de marche ?). A l'arrivee en cours,
; ou toute la classe est debout, cela faisait huit balayages par eleve.
;
; LA REPONSE : un tableau [eleve] -> ligne du registre, tenu a jour par les
; trois seuls gestes qui changent le registre -- une ligne ajoutee, une ligne
; retiree (la derniere prend sa place), le registre vide.
;
; POURQUOI UN MODULE A PART : meme raison que StudentEtatIndex.au3 (#1031) --
; sans dependance a l'etat du jeu, il est couvert depuis tests\.

; Ligne du registre + 1 pour chaque eleve ; 0 (ou "", cellule jamais ecrite) =
; pas de marcheur. Le decalage de 1 rend un tableau fraichement agrandi juste
; sans avoir a le remplir.
Global $g_aWalkIndexRow[0]

; Vide l'index : plus aucun eleve n'a de marcheur.
Func WalkIndex_Reset()
    ReDim $g_aWalkIndexRow[0]
EndFunc

; Ligne du registre de l'eleve, -1 s'il n'a pas de marcheur. Lecture O(1).
Func WalkIndex_Get($iStudent)
    $iStudent = Int($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aWalkIndexRow) Then Return -1
    Return Int($g_aWalkIndexRow[$iStudent]) - 1
EndFunc

; L'eleve a desormais son marcheur a la ligne $iRow.
Func WalkIndex_Set($iStudent, $iRow)
    $iStudent = Int($iStudent)
    If $iStudent < 0 Or $iRow < 0 Then Return
    If $iStudent >= UBound($g_aWalkIndexRow) Then
        ReDim $g_aWalkIndexRow[$iStudent + 1]
    EndIf
    $g_aWalkIndexRow[$iStudent] = Int($iRow) + 1
EndFunc

; L'eleve n'a plus de marcheur.
Func WalkIndex_Clear($iStudent)
    $iStudent = Int($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aWalkIndexRow) Then Return
    $g_aWalkIndexRow[$iStudent] = 0
EndFunc

; Retrait de la ligne $iRow d'un registre de $iCount lignes, a la maniere de
; StudentWalk_RemoveWalker : la derniere ligne prend la place de la ligne
; retiree. $iRemovedStudent est l'eleve de la ligne retiree, $iLastStudent celui
; de la derniere ligne (lus AVANT le deplacement).
Func WalkIndex_OnSwapRemove($iRow, $iCount, $iRemovedStudent, $iLastStudent)
    WalkIndex_Clear($iRemovedStudent)
    If $iRow < $iCount - 1 Then
        WalkIndex_Set($iLastStudent, $iRow)
    EndIf
EndFunc
