#include-once
#include "..\src\AttackTargetRoll.au3"
#include "_assert.au3"

; Tests du tirage individuel des cibles de « Gaz hilarant », « Concert privé » et
; « Malaise vagal » (US #1059).
;
; Contrat teste : chaque candidat a SA chance d'etre touche, independamment des
; autres -- plus de « toute la classe ou personne » --, les touches gardent
; l'ordre des candidats (c'est l'ordre d'etalement des etats), et un tirage a vide
; retient un candidat au hasard. La regression attrapee est muette en jeu : un
; retour au tout-ou-rien ne se voit qu'en comptant les rieurs sur des dizaines
; d'attaques.
;
; Le generateur est graine (SRandom) : la suite est reproductible, et les bornes
; statistiques sont assez larges pour ne pas dependre de la graine.

; Candidats 0..$iCount-1, comme des indices d'eleves.
Func _Test_AtrCandidates($iCount)
    Local $aOut[$iCount]
    For $i = 0 To $iCount - 1
        $aOut[$i] = $i
    Next
    Return $aOut
EndFunc

; Vrai si $aHits est une sous-liste STRICTEMENT croissante de 0..$iCount-1 : que
; des candidats, sans doublon, dans leur ordre d'origine.
Func _Test_AtrIsOrderedSubset(ByRef $aHits, $iCount)
    Local $iPrev = -1
    For $i = 0 To UBound($aHits) - 1
        If $aHits[$i] <= $iPrev Or $aHits[$i] >= $iCount Then Return False
        $iPrev = $aHits[$i]
    Next
    Return True
EndFunc

Func Test_AttackTargetRoll()
    _Test_Section("AttackTargetRoll (tirage individuel #1059)")
    SRandom(1059)

    ; --- Jet : 1 a 100, touche jusqu'a la chance incluse ---------------------
    _ok(AttackTargetRoll_IsHit(1, 20), "Jet 1 a 20 % : touche")
    _ok(AttackTargetRoll_IsHit(20, 20), "Jet 20 a 20 % : touche (borne incluse)")
    _ok(Not AttackTargetRoll_IsHit(21, 20), "Jet 21 a 20 % : rate")
    _ok(Not AttackTargetRoll_IsHit(1, 0), "Chance 0 % : le jet 1 rate")
    _ok(AttackTargetRoll_IsHit(100, 100), "Chance 100 % : le jet 100 touche")

    ; --- Liste vide : rien a tirer -------------------------------------------
    Local $aEmpty[0]
    Local $aHits[0]
    _eq(AttackTargetRoll_Pick($aEmpty, 20, $aHits), 0, "Aucun candidat : 0 touche")
    _eq(UBound($aHits), 0, "Aucun candidat : liste de sortie vide")

    ; --- 100 % : tout le monde, dans l'ordre ---------------------------------
    Local $aCandidates = _Test_AtrCandidates(6)
    _eq(AttackTargetRoll_Pick($aCandidates, 100, $aHits), 6, "100 % : les 6 candidats touches")
    _ok(_Test_AtrIsOrderedSubset($aHits, 6) And UBound($aHits) = 6, "100 % : ordre des candidats garde")

    ; --- Jamais a vide : 0 % retient quand meme UN candidat ------------------
    Local $bAlwaysOne = True
    Local $bValid = True
    Local $aSeen[6]
    For $iRun = 1 To 300
        If AttackTargetRoll_Pick($aCandidates, 0, $aHits) <> 1 Or UBound($aHits) <> 1 Then $bAlwaysOne = False
        If Not _Test_AtrIsOrderedSubset($aHits, 6) Then $bValid = False
        If UBound($aHits) = 1 Then $aSeen[$aHits[0]] = True
    Next
    _ok($bAlwaysOne, "0 % : toujours exactement 1 touche (l'attaque ne tombe jamais a vide)")
    _ok($bValid, "0 % : le touche de secours est bien un candidat")
    ; Le secours est tire au hasard, pas toujours le premier (le lanceur).
    Local $bAllSeen = True
    For $i = 0 To 5
        If Not $aSeen[$i] Then $bAllSeen = False
    Next
    _ok($bAllSeen, "0 % : le touche de secours varie (chaque candidat sort au moins une fois)")

    ; --- Un seul candidat : toujours touche ----------------------------------
    Local $aSolo = _Test_AtrCandidates(1)
    _eq(AttackTargetRoll_Pick($aSolo, 20, $aHits), 1, "Candidat seul a 20 % : touche (jamais a vide)")

    ; --- 20 % sur une classe de 20 : tirage PARTIEL, ni tout ni rien ---------
    Local $iRuns = 2000
    Local $iTotal = 0
    Local $iPartial = 0
    Local $iAll = 0
    Local $bOrdered = True
    $aCandidates = _Test_AtrCandidates(20)
    For $iRun = 1 To $iRuns
        Local $iHits = AttackTargetRoll_Pick($aCandidates, 20, $aHits)
        $iTotal += $iHits
        If $iHits >= 2 And $iHits <= 4 Then $iPartial += 1
        If $iHits = 20 Then $iAll += 1
        If Not _Test_AtrIsOrderedSubset($aHits, 20) Or UBound($aHits) <> $iHits Then $bOrdered = False
    Next
    _ok($bOrdered, "20 % : touches = candidats sans doublon, dans leur ordre, compte exact")
    ; Esperance : 20 % de 20 = 4 touches, a peine plus avec le secours (0,8^20 ~ 1 %).
    Local $fMean = $iTotal / $iRuns
    _ok($fMean >= 3.6 And $fMean <= 4.4, "20 % / 20 eleves : ~4 touches en moyenne (obtenu " & Round($fMean, 2) & ")")
    _ok($iPartial > $iRuns / 3, "20 % / 20 eleves : 2 a 4 touches dans plus d'un tiers des attaques (obtenu " & $iPartial & ")")
    _eq($iAll, 0, "20 % / 20 eleves : jamais toute la classe d'un coup")
EndFunc
