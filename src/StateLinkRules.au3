#include-once

; Regles pures des etats lies d'un eleve a l'autre (issue #1217), sans etat global
; ni rendu : testables seules (tests\test_state_links.au3). StateLinks.au3 les
; applique a la classe.
;
; DISCUTE (St, methodes 4817 et 4818) : un bavard a une LISTE d'interlocuteurs.
; Lui retirer Discute le retire de la liste de chacun d'eux, et celui dont la
; liste se vide perd Discute a son tour. Le jeu ne garde qu'une source par etat :
; les interlocuteurs d'un eleve sont donc sa source (celui qui l'a entraine) et
; ceux dont il est la source (ceux qu'il a entraines), s'ils discutent encore.

; Interlocuteurs de $iStudent, dont le Discute a pour source $iOwnSource (-1 sans ;
; c'est aussi la source qu'il avait AVANT de perdre l'etat, pour retrouver ceux
; qui le comptaient). $aHasChat[i] : l'eleve i porte Discute ; $aSource[i] : la
; source de son Discute. Rend un tableau d'indices, sans doublon, $iStudent
; jamais compris.
Func StateLinkRules_ChatInterlocutors($iStudent, $iOwnSource, ByRef $aHasChat, ByRef $aSource)
    Local $aOut[0]
    Local $iCount = UBound($aHasChat)
    $iOwnSource = Int($iOwnSource)
    If $iOwnSource >= 0 And $iOwnSource < $iCount And $iOwnSource <> $iStudent And $aHasChat[$iOwnSource] Then
        ReDim $aOut[1]
        $aOut[0] = $iOwnSource
    EndIf

    For $i = 0 To $iCount - 1
        If $i = $iStudent Or $i = $iOwnSource Then ContinueLoop
        If Not $aHasChat[$i] Then ContinueLoop
        If Int($aSource[$i]) <> $iStudent Then ContinueLoop
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $i
    Next
    Return $aOut
EndFunc
