#include-once
#include "..\src\AttackTablePick.au3"
#include "_assert.au3"

; Tests du choix de la table visee par « Calomnie » (US #1061).
;
; Contrat teste : le lanceur vise une AUTRE table que la sienne, tiree a chances
; egales parmi celles ou un eleve est disponible, et tous ses eleves sont touches ;
; a defaut, il vise sa propre table SANS s'y toucher lui-meme ; seul, il ne touche
; personne. Les touches gardent l'ordre de la classe a plat (ordre d'etalement des
; etats). La regression attrapee etait muette en jeu : le lanceur se mettait
; lui-meme « Enerve » avec toute sa table.
;
; Le generateur est graine (SRandom) : la suite est reproductible, et les bornes
; statistiques sont assez larges pour ne pas dependre de la graine.

; Les eleves touches, separes par des virgules : "" si personne.
Func _Test_AtpJoin(ByRef $aHits)
    Local $sOut = ""
    For $i = 0 To UBound($aHits) - 1
        If $i > 0 Then $sOut &= ","
        $sOut &= $aHits[$i]
    Next
    Return $sOut
EndFunc

Func Test_AttackTablePick()
    _Test_Section("AttackTablePick (table visee par Calomnie #1061)")
    SRandom(1061)

    Local $aHits[0]

    ; --- Classe vide : personne --------------------------------------------------
    Local $aNoSeats[0]
    Local $aNoTables[0]
    _eq(AttackTablePick_Pick($aNoSeats, $aNoTables, 0, $aHits), 0, "Classe vide : 0 touche")
    _eq(UBound($aHits), 0, "Classe vide : liste de sortie vide")

    ; --- Lanceur seul dans la classe : personne ----------------------------------
    Local $aSoloSeats[1] = [7]
    Local $aSoloTables[1] = [0]
    _eq(AttackTablePick_Pick($aSoloSeats, $aSoloTables, 7, $aHits), 0, "Lanceur seul : 0 touche")
    _eq(_Test_AtpJoin($aHits), "", "Lanceur seul : il ne se touche pas lui-meme")

    ; --- Aucune autre table : ses voisins de table, jamais lui -------------------
    Local $aOwnSeats[3] = [0, 1, 2]
    Local $aOwnTables[3] = [0, 0, 0]
    _eq(AttackTablePick_Pick($aOwnSeats, $aOwnTables, 1, $aHits), 2, "Sa table seule : 2 touches")
    _eq(_Test_AtpJoin($aHits), "0,2", "Sa table seule : ses voisins de table, pas le lanceur")

    ; --- Une seule autre table : toute cette table, dans l'ordre -----------------
    ; Indices non tries : l'ordre rendu est celui de la classe a plat, pas celui des
    ; indices d'eleves.
    Local $aOneSeats[4] = [9, 4, 2, 7]
    Local $aOneTables[4] = [0, 1, 1, 1]
    _eq(AttackTablePick_Pick($aOneSeats, $aOneTables, 9, $aHits), 3, "Une autre table : ses 3 eleves touches")
    _eq(_Test_AtpJoin($aHits), "4,2,7", "Une autre table : ordre de la classe garde")

    ; --- Lanceur absent de la liste : toutes les tables sont « autres » ----------
    Local $aAbsentSeats[3] = [0, 1, 2]
    Local $aAbsentTables[3] = [0, 0, 1]
    AttackTablePick_Pick($aAbsentSeats, $aAbsentTables, 5, $aHits)
    Local $sAbsent = _Test_AtpJoin($aHits)
    _ok($sAbsent = "0,1" Or $sAbsent = "2", "Lanceur absent : une table entiere (obtenu " & $sAbsent & ")")

    ; --- Plusieurs autres tables : jamais la sienne, tirage par TABLE ------------
    ; Table 0 : 0, 1, 2 (le lanceur 1) ; table 1 : 3, 4 ; table 2 : 5.
    Local $aSeats[6] = [0, 1, 2, 3, 4, 5]
    Local $aTables[6] = [0, 0, 0, 1, 1, 2]
    Local $iRuns = 400
    Local $iTable1 = 0
    Local $iTable2 = 0
    Local $bValid = True
    For $iRun = 1 To $iRuns
        AttackTablePick_Pick($aSeats, $aTables, 1, $aHits)
        Switch _Test_AtpJoin($aHits)
            Case "3,4"
                $iTable1 += 1
            Case "5"
                $iTable2 += 1
            Case Else
                $bValid = False
        EndSwitch
    Next
    _ok($bValid, "Autres tables : toujours une autre table entiere, jamais celle du lanceur")
    ; Chances egales par table : la table d'un seul eleve sort autant que celle de
    ; deux. Un tirage par eleve la ferait sortir une fois sur trois (~133).
    _ok($iTable2 >= 160 And $iTable2 <= 240, _
            "Autres tables : tirees a chances egales (table d'un eleve " & $iTable2 & "/" & $iRuns & ")")
    _eq($iTable1 + $iTable2, $iRuns, "Autres tables : chaque attaque touche une table")
EndFunc
