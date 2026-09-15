#include-once

; Index de presence des etats par eleve (issue #1031).
;
; LE PROBLEME : $g_aStudentActiveStates est une liste plate (etats de tous les
; eleves confondus). Savoir si UN eleve porte UN etat obligeait a la balayer en
; entier, et ce test tombe par eleve et PAR FRAME dans le rendu de la classe
; (KO, invisible, ligne de visuel d'etat...). A 24 eleves et une classe chargee,
; ces balayages coutaient a eux seuls le budget d'une frame a 500 fps.
;
; LA REPONSE : une grille [eleve][etat] -> True, refaite d'un seul balayage
; quand la liste change, lue en O(1) le reste du temps. La liste ne change
; qu'au fil des tours (une attaque, un skill), jamais par frame.
;
; QUAND LA REFAIRE : ce module ne le sait pas. Il ne lit ni la liste du jeu ni
; sa version ; l'appelant (State_EnsureStudentEtatIndex, StateEngine.au3) lui
; passe la source et decide de la fraicheur avec $g_iStudentStateVersion --
; l'entonnoir unique de toutes les mutations d'etats (issue #737).
;
; POURQUOI UN MODULE A PART : meme raison que SequencedQueue.au3 (#972) -- sans
; dependance a l'etat du jeu, il est couvert depuis tests\, ce que StateEngine
; (constantes dans main.au3) ne permet pas. Les colonnes de la source sont
; passees en parametre pour la meme raison.

; Grille de presence, [eleve][etat]. Une cellule jamais ecrite vaut "" (faux).
Global $g_aEtatIndexHas[0][0]

; Refait la grille d'un seul balayage de $aActive.
;   $aActive       : tableau 2D, une ligne par etat actif ;
;   $iColStudent   : colonne de l'indice d'eleve ;
;   $iColEtat      : colonne de l'id d'etat ;
;   $iStudentCount : nombre d'eleves (largeur de la grille).
; La grille est dimensionnee au plus grand id d'etat PRESENT, pas au plus grand
; id defini : un etat jamais porte ne coute rien, et un id inconnu au moment de
; l'appel n'a pas a etre declare ici. Une ligne hors bornes (eleve negatif ou
; au-dela de l'effectif) est ignoree, comme elle l'etait par les balayages.
Func EtatIndex_Rebuild(ByRef $aActive, $iColStudent, $iColEtat, $iStudentCount)
    Local $iCount = UBound($aActive)
    Local $iMaxEtat = -1
    For $i = 0 To $iCount - 1
        Local $iEtat = Int($aActive[$i][$iColEtat])
        If $iEtat > $iMaxEtat Then $iMaxEtat = $iEtat
    Next

    ; Tableau NEUF plutot que ReDim : ReDim conserve les cellules existantes,
    ; et une presence perimee resterait vraie.
    If $iStudentCount < 0 Then $iStudentCount = 0
    ; Largeur d'au moins 1 : une dimension nulle rend UBound(, 2) indefini.
    Local $iWidth = $iMaxEtat + 1
    If $iWidth < 1 Then $iWidth = 1
    Local $aHas[$iStudentCount][$iWidth]
    For $i = 0 To $iCount - 1
        Local $iStudent = Int($aActive[$i][$iColStudent])
        If $iStudent < 0 Or $iStudent >= $iStudentCount Then ContinueLoop
        Local $iEtatId = Int($aActive[$i][$iColEtat])
        If $iEtatId < 0 Then ContinueLoop
        $aHas[$iStudent][$iEtatId] = True
    Next
    $g_aEtatIndexHas = $aHas
EndFunc

; L'eleve porte-t-il cet etat ? Lecture O(1). Hors grille = faux : un eleve
; au-dela de l'effectif indexe, ou un id d'etat que personne ne porte.
Func EtatIndex_Has($iStudent, $iEtatId)
    If $iStudent < 0 Or $iStudent >= UBound($g_aEtatIndexHas) Then Return False
    If $iEtatId < 0 Or $iEtatId >= UBound($g_aEtatIndexHas, 2) Then Return False
    Return ($g_aEtatIndexHas[$iStudent][$iEtatId] = True)
EndFunc

; Dimensions courantes de la grille (pour les tests et le diagnostic).
Func EtatIndex_StudentCount()
    Return UBound($g_aEtatIndexHas)
EndFunc

Func EtatIndex_EtatCount()
    Return UBound($g_aEtatIndexHas, 2)
EndFunc
