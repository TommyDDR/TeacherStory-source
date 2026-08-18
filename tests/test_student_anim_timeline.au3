#include-once
#include "..\src\StudentAnimTimeline.au3"
#include "_assert.au3"

; Tests du coeur de timeline des mises en scene d'attaque d'eleve (US #1006).
;
; CE QUI EST EN JEU : depuis cette US, les degats d'une attaque ne tombent plus
; a l'appel mais a un PAS de la partition. Si la timeline s'arrete en route, si
; elle saute un pas ou si elle boucle, l'attaque n'a jamais lieu -- l'eleve
; frappe et le prof ne perd rien. Rien dans le jeu ne le signalerait : la popup
; du nom s'affiche quand meme.
;
; Quatre proprietes sont donc verrouillees ici :
;   1. un pas instantane n'attend pas la frame suivante -- les enchainements
;      "SFX + glow + pose" tombent d'un bloc, comme ils sont ecrits ;
;   2. un pas d'attente retient la partition la duree exacte demandee, et
;      l'horloge d'un pas repart de zero a son entree ;
;   3. la boucle est bornee : une partition sans fin ne fige pas la frame ;
;   4. un hook a le droit d'arreter la timeline en plein milieu (c'est ainsi que
;      se joue un verbe de fin), et plus rien ne se deroule apres.
;
; Le module est volontairement sans dependance au jeu, ce qui permet de le
; couvrir ici -- StudentAttackAnim.au3, qui joue les sons et les particules, ne
; l'est pas.

Global $g_aTestSatState[$SATL_STATE_COLS]
Global $g_aTestSatSteps[0][$SAT_COLS]
Global $g_sTestSatLog = ""
; Duree (en ms) que chaque pas doit tenir. -1 = pas instantane.
Global $g_aTestSatHold[0]
; Indice du pas qui doit arreter la timeline depuis son hook d'entree, -1 = aucun.
Global $g_iTestSatStopAt = -1

Func _Test_SatEnter($iIndex)
    If $g_sTestSatLog <> "" Then $g_sTestSatLog &= ","
    $g_sTestSatLog &= "E" & $iIndex
    If $iIndex = $g_iTestSatStopAt Then SatTimeline_Stop($g_aTestSatState)
EndFunc

Func _Test_SatTick($iIndex, $fStepMs)
    If $iIndex < 0 Or $iIndex >= UBound($g_aTestSatHold) Then Return True
    Local $iHold = Int($g_aTestSatHold[$iIndex])
    If $iHold < 0 Then Return True
    Return ($fStepMs >= $iHold)
EndFunc

; Prepare une partition de $iCount pas, tous instantanes par defaut.
Func _Test_SatReset($iCount)
    ReDim $g_aTestSatSteps[$iCount][$SAT_COLS]
    ReDim $g_aTestSatHold[$iCount]
    For $i = 0 To $iCount - 1
        $g_aTestSatSteps[$i][$SAT_KIND] = 0
        $g_aTestSatHold[$i] = -1
    Next
    $g_sTestSatLog = ""
    $g_iTestSatStopAt = -1
    SatTimeline_Init($g_aTestSatState)
    SatTimeline_Start($g_aTestSatState)
EndFunc

Func _Test_SatUpdate($fDeltaMs)
    Return SatTimeline_Update($g_aTestSatState, $g_aTestSatSteps, $fDeltaMs, _
            "_Test_SatEnter", "_Test_SatTick")
EndFunc

Func Test_StudentAnimTimeline()
    _Test_Section("Timeline des mises en scene d'attaque d'eleve (#1006)")

    ; --- 1. Les pas instantanes s'enchainent DANS LA MEME FRAME --------------
    ; Sans cela, une partition de cinq pas mettrait cinq frames a poser ce que
    ; l'auteur a ecrit comme simultane.
    _Test_SatReset(4)
    Local $iResolved = _Test_SatUpdate(16)
    _eq($g_sTestSatLog, "E0,E1,E2,E3", "les quatre pas instantanes sont entres dans la meme frame")
    _eq($iResolved, 4, "les quatre pas sont soldes dans la meme frame")
    _ok(Not SatTimeline_IsActive($g_aTestSatState), "la partition s'arrete au bout du tableau")

    ; --- 2. Un pas d'attente retient la partition exactement sa duree ---------
    _Test_SatReset(3)
    $g_aTestSatHold[1] = 500
    _Test_SatUpdate(16)
    _eq($g_sTestSatLog, "E0,E1", "la partition s'arrete sur le pas d'attente")
    _ok(SatTimeline_IsActive($g_aTestSatState), "elle reste active pendant l'attente")

    ; L'horloge du pas repart de zero A SON ENTREE : le delta de la frame qui l'a
    ; amene ne compte pas pour lui. Apres 16 ms d'entree puis 480 ms, on est donc
    ; a 480 ms dans le pas -- pas encore 500.
    _Test_SatUpdate(480)
    _eq($g_sTestSatLog, "E0,E1", "a 480 ms le pas d'attente retient encore")
    _eq(SatTimeline_GetStepMs($g_aTestSatState), 480, "l'horloge du pas a demarre a son entree, pas avant")

    _Test_SatUpdate(20)
    _eq($g_sTestSatLog, "E0,E1,E2", "a 500 ms pile le pas d'attente laisse passer")
    _ok(Not SatTimeline_IsActive($g_aTestSatState), "la partition se termine derriere")

    ; Une frame tres longue ne fait pas SAUTER les pas d'attente qui suivent :
    ; chacun repart de zero a son entree et sera tenu en entier. Un ralenti ne
    ; peut donc pas escamoter une mise en scene -- il l'etale.
    _Test_SatReset(3)
    $g_aTestSatHold[0] = 100
    $g_aTestSatHold[1] = 100
    _Test_SatUpdate(16)
    _Test_SatUpdate(5000)
    _eq($g_sTestSatLog, "E0,E1", "une frame tres longue solde le pas en cours, pas le suivant")
    _eq(SatTimeline_GetStepMs($g_aTestSatState), 0, "le pas suivant demarre bien a zero")
    _Test_SatUpdate(100)
    _eq($g_sTestSatLog, "E0,E1,E2", "et il est tenu en entier a son tour")

    ; --- 3. La boucle est bornee ---------------------------------------------
    ; Une partition entierement instantanee, plus longue que la borne, avance
    ; d'un paquet par frame au lieu de figer celle-ci.
    _Test_SatReset($SATL_MAX_STEPS_PER_FRAME + 10)
    $iResolved = _Test_SatUpdate(16)
    _eq($iResolved, $SATL_MAX_STEPS_PER_FRAME, "une frame ne solde jamais plus que la borne")
    _ok(SatTimeline_IsActive($g_aTestSatState), "la partition n'est pas abandonnee pour autant")
    _eq(SatTimeline_GetIndex($g_aTestSatState), $SATL_MAX_STEPS_PER_FRAME, "elle reprend au pas suivant")
    _Test_SatUpdate(16)
    _ok(Not SatTimeline_IsActive($g_aTestSatState), "la frame suivante la termine")

    ; --- 4. Un hook peut arreter la partition en plein milieu -----------------
    ; C'est le mecanisme du verbe de fin : les lignes suivantes d'un tableau
    ; rempli partiellement ne doivent JAMAIS etre jouees.
    _Test_SatReset(5)
    $g_iTestSatStopAt = 2
    _Test_SatUpdate(16)
    _eq($g_sTestSatLog, "E0,E1,E2", "rien n'est joue apres le pas qui arrete la partition")
    _ok(Not SatTimeline_IsActive($g_aTestSatState), "la partition est bien arretee")

    ; --- 5. Une timeline arretee ignore les mises a jour ----------------------
    _Test_SatReset(2)
    SatTimeline_Stop($g_aTestSatState)
    $g_sTestSatLog = ""
    _eq(_Test_SatUpdate(16), 0, "une timeline arretee ne solde rien")
    _eq($g_sTestSatLog, "", "et n'entre dans aucun pas")
    _eq(SatTimeline_GetIndex($g_aTestSatState), -1, "son curseur est hors partition")

    ; --- 6. Un hook introuvable fait AVANCER la partition, jamais figer -------
    ; Call() sur un nom inexistant rend "" avec @error : traiter ce cas comme un
    ; pas termine est ce qui garantit qu'une coquille coute une mise en scene
    ; muette, et non un tour d'eleve bloque pour de bon.
    _Test_SatReset(3)
    $g_aTestSatHold[0] = 5000
    SatTimeline_Update($g_aTestSatState, $g_aTestSatSteps, 16, "_Test_SatEnter", "_Test_SatNoSuchTick")
    _ok(Not SatTimeline_IsActive($g_aTestSatState), "un predicat introuvable deroule la partition au lieu de la figer")
EndFunc
