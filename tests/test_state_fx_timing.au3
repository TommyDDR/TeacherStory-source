#include-once
#include "..\src\StateFxTiming.au3"
#include "_assert.au3"

; Tests des courbes des effets d'etat temporises (US #1000).
;
; Contrat teste, dans l'ordre d'importance :
;
;   1. LE RETOUR A ZERO. La teinte de l'enerve comme le bond du mort de rire
;      sont CUITS dans le composite haut de l'eleve : une valeur qui ne retombe
;      pas exactement a 0 laisse une tete rouge, ou enfoncee d'1 px, pour le
;      reste du cours -- et rien ne viendra la rattraper, puisque plus personne
;      ne repasse dessus une fois l'etat expire.
;   2. LA QUANTIFICATION de la teinte. Elle n'est pas cosmetique : chaque palier
;      distinct recuit le bitmap de l'eleve. Un palier qui deborderait de
;      [0, $STATE_FX_ANGER_TINT_STEPS] sortirait le ratio de [0, 1] et donnerait
;      une matrice de couleur hors bornes.
;   3. LA SYMETRIE montee / descente : l'US demande deux fois 500 ms, pas une
;      montee brusque suivie d'un fondu long.
;
; Le module est sans dependance au jeu, ce qui permet de l'inclure seul ici.

Func Test_StateFxTiming()
    _Test_Section("StateFxTiming")

    Local $iSteps = $STATE_FX_ANGER_TINT_STEPS
    Local $iTotal = StateFx_AngerFlashDurationMs()
    _eq($iTotal, 1000, "le flash de l'enerve dure 1 s en tout")

    ; --- Bornes du flash -----------------------------------------------------
    _eq(StateFx_AngerTintStep(-100), 0, "avant le flash : aucune teinte")
    _eq(StateFx_AngerTintStep(0), 0, "au depart : aucune teinte")
    _eq(StateFx_AngerTintStep($STATE_FX_ANGER_FLASH_IN_MS), $iSteps, "a 500 ms : teinte pleine")
    ; Les trois assertions qui comptent : passe la seconde, la tete est rendue.
    _eq(StateFx_AngerTintStep($iTotal), 0, "a 1000 ms : teinte revenue a zero pile")
    _eq(StateFx_AngerTintStep($iTotal + 1), 0, "apres le flash : toujours zero")
    _eq(StateFx_AngerTintStep(99999), 0, "bien apres le flash : toujours zero")

    ; --- Symetrie et monotonie ----------------------------------------------
    ; La descente repasse par les memes paliers que la montee, dans l'autre sens.
    Local $aiOffsets[4] = [0, 100, 250, 400]
    For $i = 0 To UBound($aiOffsets) - 1
        Local $iUp = StateFx_AngerTintStep($aiOffsets[$i])
        Local $iDown = StateFx_AngerTintStep($iTotal - $aiOffsets[$i])
        _eq($iDown, $iUp, "teinte symetrique a " & $aiOffsets[$i] & " ms des deux bouts")
    Next

    ; Montee monotone, et jamais hors bornes sur toute la duree du flash.
    Local $iPrev = 0
    For $iMs = 0 To $STATE_FX_ANGER_FLASH_IN_MS Step 25
        Local $iStep = StateFx_AngerTintStep($iMs)
        _ok($iStep >= $iPrev, "montee monotone a " & $iMs & " ms")
        $iPrev = $iStep
    Next
    Local $bInRange = True
    For $iMs = -50 To $iTotal + 50 Step 10
        Local $iStep = StateFx_AngerTintStep($iMs)
        If $iStep < 0 Or $iStep > $iSteps Then
            $bInRange = False
            ExitLoop
        EndIf
    Next
    _ok($bInRange, "le palier ne sort jamais de [0, " & $iSteps & "]")

    ; --- Fin du flash --------------------------------------------------------
    _ok(Not StateFx_IsAngerFlashOver(0), "flash non fini au depart")
    _ok(Not StateFx_IsAngerFlashOver($iTotal - 1), "flash non fini a 999 ms")
    _ok(StateFx_IsAngerFlashOver($iTotal), "flash fini a 1000 ms")
    _ok(StateFx_IsAngerFlashOver($iTotal + 500), "flash fini au-dela")

    ; --- Ratio consomme par le rendu -----------------------------------------
    ; Il doit tenir dans [0, 1] : c'est un coefficient de matrice de couleur.
    _eq(StateFx_AngerTintRatio(0), 0, "palier 0 : aucune teinte")
    _eq(StateFx_AngerTintRatio(-3), 0, "palier negatif borne a 0")
    _eq(StateFx_AngerTintRatio($iSteps), 1, "palier plein : teinte entiere")
    _eq(StateFx_AngerTintRatio($iSteps + 5), 1, "palier au-dela borne a 1")
    _ok(StateFx_AngerTintRatio(1) > 0 And StateFx_AngerTintRatio(1) < 1, "palier intermediaire dans ]0, 1[")
    _ok(StateFx_AngerTintRatio(1) < StateFx_AngerTintRatio(2), "le ratio croit avec le palier")

    ; --- Bond de tete du mort de rire ---------------------------------------
    Local $iHalf = $STATE_FX_LAUGH_CYCLE_MS / 2
    _eq(StateFx_LaughBobY(0), $STATE_FX_LAUGH_BOB_PX, "debut de cycle : tete basse")
    _eq(StateFx_LaughBobY($iHalf - 1), $STATE_FX_LAUGH_BOB_PX, "fin de la 1re moitie : tete encore basse")
    ; L'assertion qui compte : la tete repasse par 0, sinon elle reste enfoncee.
    _eq(StateFx_LaughBobY($iHalf), 0, "2nde moitie : tete a sa place")
    _eq(StateFx_LaughBobY($STATE_FX_LAUGH_CYCLE_MS - 1), 0, "fin de cycle : tete a sa place")

    ; Periodicite : le cycle se repete a l'identique, aussi loin qu'aille
    ; l'horloge du module (elle n'est jamais remise a zero de la partie).
    Local $afTimes[5] = [0, 37, 99, 100, 151]
    For $i = 0 To UBound($afTimes) - 1
        Local $fT = $afTimes[$i]
        _eq(StateFx_LaughBobY($fT + $STATE_FX_LAUGH_CYCLE_MS), StateFx_LaughBobY($fT), _
                "bond periodique a " & $fT & " ms (+1 cycle)")
        _eq(StateFx_LaughBobY($fT + $STATE_FX_LAUGH_CYCLE_MS * 500), StateFx_LaughBobY($fT), _
                "bond periodique a " & $fT & " ms (+500 cycles)")
    Next

    ; Le dephasage decale l'eleve dans le cycle sans changer la forme du bond :
    ; deux voisins qui rient ne pompent pas a l'unisson.
    _eq(StateFx_LaughBobY(0, $iHalf), 0, "dephase d'une demi-periode : tete a sa place au temps 0")
    _eq(StateFx_LaughBobY($iHalf, $iHalf), $STATE_FX_LAUGH_BOB_PX, "dephase d'une demi-periode : tete basse a mi-cycle")
    _eq(StateFx_LaughBobY(42, $STATE_FX_LAUGH_CYCLE_MS), StateFx_LaughBobY(42), "dephasage d'un cycle entier sans effet")

    ; Le bond va vers le BAS (l'axe Y de l'ecran descend) : jamais negatif.
    _ok($STATE_FX_LAUGH_BOB_PX > 0, "le bond enfonce la tete, il ne la souleve pas")

    ; --- Intervalle du criterium ---------------------------------------------
    _ok($STATE_FX_CRITERIUM_MIN_MS > 0, "l'intervalle du criterium est non nul")
    _ok($STATE_FX_CRITERIUM_MIN_MS < $STATE_FX_CRITERIUM_MAX_MS, "intervalle du criterium bien ordonne")
EndFunc
