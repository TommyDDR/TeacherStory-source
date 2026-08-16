#include-once
#include "..\src\SequencedQueue.au3"
#include "_assert.au3"

; Tests de la file sequencee des effets multi-eleves (US #972).
;
; Contrat teste : les eleves d'une action sont servis UN PAR UN, a cadence
; RELATIVE (« tant de ms apres le precedent »), une entree a 0 tombant dans la
; meme frame que celle qui la precede. Un predicat de pause -- en jeu,
; l'animation de gain d'XP d'un eleve battu -- suspend le depilage SANS
; consommer le temps deja ecoule : l'entree suivante part des le deblocage, pas
; 250 ms plus tard. Enfin une resolution peut enfiler derriere elle (reaction en
; chaine des explosions), et la boucle doit la reprendre.
;
; Ces regressions sont muettes hors du jeu : elles ne se voient qu'a l'oeil, sur
; une classe qui bascule d'un bloc ou sur une file qui s'arrete au premier
; maillon d'une chaine.

Global $g_aTestSqQueue[0][$SEQQ_COLS]
Global $g_fTestSqClock = 0
Global $g_sTestSqLog = ""
Global $g_bTestSqBusy = False
; Nature conventionnelle des entrees qui enfilent leur suivante a la resolution.
Global Const $TEST_SQ_KIND_CHAIN = 99

; Resolveur de test : journalise l'entree recue, sous forme "eleve" ou
; "eleve:stat:operateur:charge" quand un effet chiffre est porte.
Func _Test_SqResolve($iKind, $vPayload, $iStudent, $iTwinoid, $iDuration, $iSourceEtat, $sStat, $sOperator)
    If $g_sTestSqLog <> "" Then $g_sTestSqLog &= ","
    If $sStat <> "" Then
        $g_sTestSqLog &= $iStudent & ":" & $sStat & ":" & $sOperator & ":" & $vPayload
    Else
        $g_sTestSqLog &= $iStudent
    EndIf

    ; Reaction en chaine : chaque maillon enfile le suivant, jusqu'a l'eleve 0.
    If $iKind = $TEST_SQ_KIND_CHAIN And $iStudent > 0 Then
        SeqQueue_Enqueue($g_aTestSqQueue, $TEST_SQ_KIND_CHAIN, $iStudent - 1, 0, $vPayload)
    EndIf

    ; Les colonnes muettes sont relues telles quelles par _Test_SqRoundTrip.
    Return $iTwinoid & "/" & $iDuration & "/" & $iSourceEtat
EndFunc

Func _Test_SqBusy()
    Return $g_bTestSqBusy
EndFunc

; Resolveur qui rend toutes les colonnes, pour verifier le transport integral.
Global $g_sTestSqRoundTrip = ""
Func _Test_SqResolveVerbose($iKind, $vPayload, $iStudent, $iTwinoid, $iDuration, $iSourceEtat, $sStat, $sOperator)
    $g_sTestSqRoundTrip = $iKind & "|" & $vPayload & "|" & $iStudent & "|" & $iTwinoid & "|" & _
            $iDuration & "|" & $iSourceEtat & "|" & $sStat & "|" & $sOperator
EndFunc

Func _Test_SqReset()
    SeqQueue_Clear($g_aTestSqQueue, $g_fTestSqClock)
    $g_sTestSqLog = ""
    $g_bTestSqBusy = False
EndFunc

Func Test_SequencedQueue()
    _Test_Section("SequencedQueue (file d'effets multi-eleves #972)")

    Local $iResolved = 0

    ; --- Cadence : le delai est attendu, pas approxime ----------------------
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 7, 250, 1)
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 249, "_Test_SqResolve"), 0, _
            "Cadence : rien ne tombe a 249 ms sur une entree a 250")
    _eq(SeqQueue_Count($g_aTestSqQueue), 1, "Cadence : l'entree est toujours en file a 249 ms")
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 1, "_Test_SqResolve"), 1, _
            "Cadence : l'entree tombe a 250 ms pile")
    _eq($g_sTestSqLog, "7", "Cadence : l'eleve resolu est bien celui enfile")
    _eq(SeqQueue_Count($g_aTestSqQueue), 0, "Cadence : la file est videe apres resolution")

    ; --- Une entree a 0 tombe avec celle qui la precede ---------------------
    ; C'est ce qui groupe les plusieurs lignes d'effet d'un MEME eleve, et ce
    ; qui fait partir le premier eleve d'une action sans attendre.
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 3, 0, 1)
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 4, 0, 1)
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 5, 250, 1)
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 16, "_Test_SqResolve"), 2, _
            "Cadence 0 : les deux premieres entrees tombent dans la meme frame")
    _eq($g_sTestSqLog, "3,4", "Cadence 0 : ordre d'enfilage respecte")
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 16, "_Test_SqResolve"), 0, _
            "Cadence 0 : la troisieme attend encore ses 250 ms")
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 250, "_Test_SqResolve"), 1, _
            "Cadence 0 : la troisieme tombe une fois le delai ecoule")
    _eq($g_sTestSqLog, "3,4,5", "Cadence 0 : les trois eleves sont servis dans l'ordre")

    ; --- Predicat de pause : bloque, mais ne consomme pas l'horloge ----------
    ; En jeu, c'est l'animation de gain d'XP de l'eleve battu : le suivant part
    ; des qu'elle est finie, sans 250 ms de plus a purger.
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 1, 250, 1)
    $g_bTestSqBusy = True
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 400, "_Test_SqResolve", "_Test_SqBusy"), 0, _
            "Pause : rien ne tombe tant que le predicat est vrai")
    _eq($g_sTestSqLog, "", "Pause : aucune resolution pendant le blocage")
    $g_bTestSqBusy = False
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 0, "_Test_SqResolve", "_Test_SqBusy"), 1, _
            "Pause : l'entree part des le deblocage, sans delai supplementaire")
    _eq($g_sTestSqLog, "1", "Pause : l'entree bloquee est bien celle qui repart")

    ; Sans predicat, la file avance : le parametre est bien optionnel.
    _Test_SqReset()
    $g_bTestSqBusy = True
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 2, 0, 1)
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 16, "_Test_SqResolve"), 1, _
            "Pause : sans predicat fourni, rien ne bloque")

    ; --- Reentrance : une resolution qui enfile est reprise par la boucle ----
    ; Cas reel : un souffle d'explosion qui abat un voisin mine enfile le
    ; souffle de CE voisin. La chaine doit se solder d'un seul tenant.
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, $TEST_SQ_KIND_CHAIN, 3, 0, 1)
    $iResolved = SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 16, "_Test_SqResolve")
    _eq($iResolved, 4, "Reentrance : les 4 maillons de la chaine sont soldes dans la meme frame")
    _eq($g_sTestSqLog, "3,2,1,0", "Reentrance : la chaine se deroule dans l'ordre")
    _eq(SeqQueue_Count($g_aTestSqQueue), 0, "Reentrance : la file est vide a la fin")

    ; Ce qu'une resolution enfile part en QUEUE, pas en tete : le maillon
    ; enfile passe donc APRES les entrees deja en attente, meme si sa cadence
    ; est nulle. C'est ce qui garde l'ordre geometrique d'une action en cours.
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, $TEST_SQ_KIND_CHAIN, 1, 0, 1)
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 9, 250, 1)
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 16, "_Test_SqResolve"), 1, _
            "Reentrance : le maillon enfile passe derriere l'entree a 250 deja en file")
    _eq($g_sTestSqLog, "1", "Reentrance : seul le premier maillon est tombe")
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 250, "_Test_SqResolve"), 2, _
            "Reentrance : l'entree a 250 puis le maillon (cadence 0) tombent ensuite")
    _eq($g_sTestSqLog, "1,9,0", "Reentrance : ordre de file respecte")

    ; --- Flush : solde tout, chaines comprises ------------------------------
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, $TEST_SQ_KIND_CHAIN, 2, 0, 1)
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 8, 250, 1)
    _eq(SeqQueue_Flush($g_aTestSqQueue, $g_fTestSqClock, "_Test_SqResolve"), 4, _
            "Flush : toutes les entrees sont resolues, delais ignores")
    _eq($g_sTestSqLog, "2,8,1,0", "Flush : l'instantane passe d'abord, la chaine ensuite")
    _eq(SeqQueue_Count($g_aTestSqQueue), 0, "Flush : la file est vide a la fin")
    _eq($g_fTestSqClock, 0, "Flush : l'horloge est remise a zero")

    ; --- Clear : purge seche, aucune resolution -----------------------------
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 5, 0, 1)
    SeqQueue_Enqueue($g_aTestSqQueue, 0, 6, 250, 1)
    SeqQueue_Clear($g_aTestSqQueue, $g_fTestSqClock)
    _eq(SeqQueue_Count($g_aTestSqQueue), 0, "Clear : la file est vide")
    _eq($g_sTestSqLog, "", "Clear : rien n'a ete applique")
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 1000, "_Test_SqResolve"), 0, _
            "Clear : plus rien ne tombe ensuite")

    ; --- Transport integral des colonnes ------------------------------------
    ; La file ne doit rien interpreter : elle rend a la resolution exactement ce
    ; qui a ete enfile, nature comprise.
    _Test_SqReset()
    $g_sTestSqRoundTrip = ""
    SeqQueue_Enqueue($g_aTestSqQueue, 6, 11, 0, 4, 2, 3, 39, "boredom", "sub")
    SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 16, "_Test_SqResolveVerbose")
    _eq($g_sTestSqRoundTrip, "6|4|11|2|3|39|boredom|sub", _
            "Transport : les 8 colonnes arrivent intactes a la resolution")

    ; Valeurs par defaut des colonnes optionnelles.
    _Test_SqReset()
    $g_sTestSqRoundTrip = ""
    SeqQueue_Enqueue($g_aTestSqQueue, 1, 4, 0, 22)
    SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 16, "_Test_SqResolveVerbose")
    _eq($g_sTestSqRoundTrip, "1|22|4|0|-2|-1||", _
            "Transport : defauts (twinoide 0, duree -2, etat source -1, stat vide)")

    ; --- Introspection ------------------------------------------------------
    _Test_SqReset()
    SeqQueue_Enqueue($g_aTestSqQueue, 3, 12, 250, 5, 0, -2, 39)
    _eq(SeqQueue_GetEntry($g_aTestSqQueue, 0, $SEQQ_STUDENT), 12, "GetEntry : eleve en attente lisible")
    _eq(SeqQueue_GetEntry($g_aTestSqQueue, 0, $SEQQ_SOURCE_STATE), 39, "GetEntry : etat source lisible")
    _eq(SeqQueue_GetEntry($g_aTestSqQueue, 1, $SEQQ_STUDENT), "", "GetEntry : indice hors file -> vide")
    _eq(SeqQueue_GetEntry($g_aTestSqQueue, 0, $SEQQ_COLS), "", "GetEntry : colonne hors bornes -> vide")

    ; --- File vide : aucun effet de bord ------------------------------------
    _Test_SqReset()
    _eq(SeqQueue_Update($g_aTestSqQueue, $g_fTestSqClock, 5000, "_Test_SqResolve"), 0, _
            "File vide : Update ne resout rien")
    _eq($g_fTestSqClock, 0, "File vide : l'horloge n'accumule pas")
    _eq(SeqQueue_Flush($g_aTestSqQueue, $g_fTestSqClock, "_Test_SqResolve"), 0, _
            "File vide : Flush ne resout rien")
EndFunc
