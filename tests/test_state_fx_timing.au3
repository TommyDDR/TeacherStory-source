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
;
; La courbe de teinte et le bond sont PARAMETRES depuis l'US #1007 (couleur libre,
; durees libres, cycle libre) : une mise en scene d'attaque les rejoue avec ses
; propres reglages. Les blocs ajoutes verifient donc les memes bornes que ci-dessus
; sur des durees ASYMETRIQUES -- une montee de 200 ms et une descente de 800 ms ne
; doivent pas plus laisser de teinte residuelle que les 500/500 de l'enerve -- et
; que les facades « enerve » / « mort de rire » n'ont rien change pour leurs
; appelants d'origine.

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
    _eq(StateFx_TintRatio(0), 0, "palier 0 : aucune teinte")
    _eq(StateFx_TintRatio(-3), 0, "palier negatif borne a 0")
    _eq(StateFx_TintRatio($iSteps), 1, "palier plein : teinte entiere")
    _eq(StateFx_TintRatio($iSteps + 5), 1, "palier au-dela borne a 1")
    _ok(StateFx_TintRatio(1) > 0 And StateFx_TintRatio(1) < 1, "palier intermediaire dans ]0, 1[")
    _ok(StateFx_TintRatio(1) < StateFx_TintRatio(2), "le ratio croit avec le palier")

    ; --- Bond de tete du mort de rire ---------------------------------------
    Local $iHalf = $STATE_FX_LAUGH_CYCLE_MS / 2
    _eq($iHalf, 100, "une bascule toutes les 3 images a 30 i/s")
    _eq(StateFx_LaughBobY(0), 0, "debut du rire : tete a sa place")
    _eq(StateFx_LaughBobY($iHalf - 1), 0, "fin des 3 premieres images : tete encore a sa place")
    _eq(StateFx_LaughBobY($iHalf), $STATE_FX_LAUGH_BOB_PX, "3 images suivantes : tete basse")
    _eq(StateFx_LaughBobY($STATE_FX_LAUGH_CYCLE_MS - 1), $STATE_FX_LAUGH_BOB_PX, "fin de cycle : tete basse")
    ; L'assertion qui compte : la tete repasse par 0, sinon elle reste enfoncee.
    _eq(StateFx_LaughBobY($STATE_FX_LAUGH_CYCLE_MS), 0, "cycle suivant : tete a sa place")
    _eq(StateFx_LaughBobY(-5), 0, "avant la pose : tete a sa place")

    ; --- Bras du rire (issue #1487) -----------------------------------------
    _eq(StateFx_LaughArmsY($STATE_FX_LAUGH_BOB_PX, False), -1, "debout : les bras montent quand la tete descend")
    _eq(StateFx_LaughArmsY(0, False), 0, "debout, tete a sa place : bras a leur place")
    _eq(StateFx_LaughArmsY($STATE_FX_LAUGH_BOB_PX, True), 0, "assis : les bras ne bougent pas (overArms)")

    ; --- Mort de rire : quand l'animation de l'etat joue-t-elle ? ------------
    _ok(StateFx_IsLaughAnimated(True, True, False, False, False), "mort de rire a sa table : il rit")
    _ok(Not StateFx_IsLaughAnimated(False, True, False, False, False), "sans l'etat : non")
    _ok(Not StateFx_IsLaughAnimated(True, False, False, False, False), "hors de la classe : non")
    _ok(Not StateFx_IsLaughAnimated(True, True, True, False, False), "en marche : goto leve la pose")
    _ok(Not StateFx_IsLaughAnimated(True, True, False, True, False), "une pose de mise en scene passe devant")
    _ok(Not StateFx_IsLaughAnimated(True, True, False, False, True), "discute ou chantonne a sa table : SA_Talk passe devant")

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

    ; Le bond va vers le BAS (l'axe Y de l'ecran descend) : jamais negatif.
    _ok($STATE_FX_LAUGH_BOB_PX > 0, "le bond enfonce la tete, il ne la souleve pas")

    ; --- Intervalle du criterium ---------------------------------------------
    _ok($STATE_FX_CRITERIUM_MIN_MS > 0, "l'intervalle du criterium est non nul")
    _ok($STATE_FX_CRITERIUM_MIN_MS < $STATE_FX_CRITERIUM_MAX_MS, "intervalle du criterium bien ordonne")

    ; --- Courbe de teinte parametree (US #1007) ------------------------------
    ; Durees volontairement asymetriques : c'est le cas que les 500/500 de
    ; l'enerve ne testaient pas.
    Local $iIn = 200
    Local $iOut = 800
    _eq(StateFx_TintDurationMs($iIn, $iOut), 1000, "duree de teinte = montee + descente")
    _eq(StateFx_TintStep(-1, $iIn, $iOut), 0, "avant la teinte : aucun palier")
    _eq(StateFx_TintStep(0, $iIn, $iOut), 0, "au depart : aucun palier")
    _eq(StateFx_TintStep($iIn, $iIn, $iOut), $iSteps, "teinte pleine pile a la fin de la montee")
    ; Les deux assertions qui comptent : la tete est rendue a sa couleur.
    _eq(StateFx_TintStep($iIn + $iOut, $iIn, $iOut), 0, "teinte revenue a zero pile a la fin")
    _eq(StateFx_TintStep(99999, $iIn, $iOut), 0, "bien apres la teinte : toujours zero")
    ; La descente est PLUS ETALEE que la montee : a 100 ms du bout elle a donc
    ; deja plus baisse que la montee n'avait monte 100 ms apres son depart.
    ; La verifier interdit d'inverser $iIn et $iOut dans la courbe.
    _ok(StateFx_TintStep($iIn + $iOut - 100, $iIn, $iOut) < StateFx_TintStep(100, $iIn, $iOut), _
            "descente etalee : teinte plus basse a 100 ms du bout qu'a 100 ms du depart")

    Local $bTintInRange = True
    For $iMs = -50 To $iIn + $iOut + 50 Step 10
        Local $iTintStep = StateFx_TintStep($iMs, $iIn, $iOut)
        If $iTintStep < 0 Or $iTintStep > $iSteps Then
            $bTintInRange = False
            ExitLoop
        EndIf
    Next
    _ok($bTintInRange, "palier toujours dans [0, " & $iSteps & "] sur des durees asymetriques")

    ; Durees nulles : jamais de division par zero, et un cote absent se lit comme
    ; « instantane » -- une montee nulle donne un coup de teinte plein qui redescend,
    ; une descente nulle coupe net a la fin de la montee.
    _eq(StateFx_TintStep(10, 0, 0), 0, "durees nulles des deux cotes : aucune teinte")
    _ok(StateFx_IsTintOver(0, 0, 0), "durees nulles : teinte finie d'emblee")
    _eq(StateFx_TintStep($iSteps, 0, 500), $iSteps, "montee nulle : teinte pleine des la 1re ms")
    _eq(StateFx_TintStep(500, 0, 500), 0, "montee nulle : teinte revenue a zero a l'echeance")
    _eq(StateFx_TintStep(100, 500, 0), StateFx_TintStep(100, 500, 500), _
            "descente nulle : la montee est inchangee")
    _eq(StateFx_TintStep(500, 500, 0), 0, "descente nulle : plus rien apres la montee")

    _ok(Not StateFx_IsTintOver($iIn + $iOut - 1, $iIn, $iOut), "teinte non finie 1 ms avant")
    _ok(StateFx_IsTintOver($iIn + $iOut, $iIn, $iOut), "teinte finie a l'echeance")

    ; --- Les facades « enerve » n'ont rien change ----------------------------
    Local $aiFacade[5] = [0, 120, 500, 900, 1000]
    For $i = 0 To UBound($aiFacade) - 1
        _eq(StateFx_AngerTintStep($aiFacade[$i]), _
                StateFx_TintStep($aiFacade[$i], $STATE_FX_ANGER_FLASH_IN_MS, $STATE_FX_ANGER_FLASH_OUT_MS), _
                "le flash de l'enerve suit la courbe generique a " & $aiFacade[$i] & " ms")
    Next

    ; --- Bond parametre (US #1007) -------------------------------------------
    ; Un autre cycle et une autre amplitude que ceux du rire : c'est ce qu'une
    ; mise en scene d'attaque demande.
    _eq(StateFx_LoopBobY(0, 400, 3), 0, "debut de cycle : tete a sa place")
    _eq(StateFx_LoopBobY(199, 400, 3), 0, "1re moitie du cycle : tete encore a sa place")
    _eq(StateFx_LoopBobY(200, 400, 3), 3, "2nde moitie du cycle : tete basse de l'amplitude demandee")
    _eq(StateFx_LoopBobY(399, 400, 3), 3, "fin de cycle : tete basse")
    ; L'assertion qui compte : la tete repasse par 0.
    _eq(StateFx_LoopBobY(400, 400, 3), 0, "cycle suivant : la tete revient a sa place")
    _eq(StateFx_LoopBobY(10, 0, 3), 0, "cycle nul : la tete ne bouge pas")

    ; --- Fondu entrant-sortant adouci (issue #1049) ----------------------------
    ; Cuit dans le composite de table comme la teinte : memes bornes a tenir. Un
    ; palier residuel laisserait le contour allume pour le reste du cours.
    Local $iPulseMs = 500
    _eq(StateFx_PulseStep(0, $iPulseMs), 0, "fondu : eteint au depart")
    _eq(StateFx_PulseStep($iPulseMs / 2, $iPulseMs), $STATE_FX_PULSE_STEPS, "fondu : plein a la moitie")
    _eq(StateFx_PulseStep($iPulseMs, $iPulseMs), 0, "fondu : eteint pile a la fin")
    _eq(StateFx_PulseStep($iPulseMs + 50, $iPulseMs), 0, "fondu : toujours eteint apres")
    _eq(StateFx_PulseStep(100, 0), 0, "fondu de duree nulle : jamais allume")
    Local $iPulsePrev = 0
    Local $bPulseMonotonic = True
    Local $bPulseInBounds = True
    For $iMs = 0 To $iPulseMs / 2 Step 10
        Local $iPulse = StateFx_PulseStep($iMs, $iPulseMs)
        If $iPulse < $iPulsePrev Then $bPulseMonotonic = False
        If $iPulse < 0 Or $iPulse > $STATE_FX_PULSE_STEPS Then $bPulseInBounds = False
        ; Symetrie : la descente repasse par les memes paliers.
        _eq(StateFx_PulseStep($iPulseMs - $iMs, $iPulseMs), $iPulse, "fondu symetrique a " & $iMs & " ms des deux bouts")
        $iPulsePrev = $iPulse
    Next
    _ok($bPulseMonotonic, "fondu : montee monotone")
    _ok($bPulseInBounds, "fondu : paliers dans [0, $STATE_FX_PULSE_STEPS]")
    ; Adouci : au quart de la montee, nettement sous le lineaire (2 paliers sur 8
    ; en lineaire, 1 en smoothstep).
    _ok(StateFx_PulseStep($iPulseMs / 8, $iPulseMs) < 2, "fondu : depart adouci, sous la rampe lineaire")
    _eq(StateFx_PulseRatio(0), 0, "opacite nulle au palier 0")
    _eq(StateFx_PulseRatio($STATE_FX_PULSE_STEPS), 1, "opacite pleine au dernier palier")
    _eq(StateFx_PulseRatio($STATE_FX_PULSE_STEPS + 3), 1, "opacite bornee a 1")

    ; --- La facade « mort de rire » n'a rien change --------------------------
    Local $afLaugh[4] = [0, 50, 100, 150]
    For $i = 0 To UBound($afLaugh) - 1
        _eq(StateFx_LaughBobY($afLaugh[$i]), _
                StateFx_LoopBobY($afLaugh[$i], $STATE_FX_LAUGH_CYCLE_MS, $STATE_FX_LAUGH_BOB_PX), _
                "le bond du rire suit la courbe generique a " & $afLaugh[$i] & " ms")
    Next

    ; --- Notes de Chantonne (issue #1201) ------------------------------------
    ; (uid + time) % 30 == 0 : une gerbe par periode, aux frontieres de l'eleve.
    Local $iSing = $STATE_FX_SING_PERIOD_MS
    _eq(StateFx_NextSingMs(0), $iSing, "sans dephasage : premiere gerbe a une periode")
    _eq(StateFx_NextSingMs($iSing), 2 * $iSing, "strictement apres la frontiere atteinte")
    _eq(StateFx_NextSingMs($iSing - 1), $iSing, "juste avant la frontiere : la frontiere")
    _eq(StateFx_NextSingMs(0, 250), $iSing - 250, "dephase de 250 ms : frontiere avancee")
    _eq(StateFx_NextSingMs($iSing - 250, 250), 2 * $iSing - 250, "dephase : periode suivante")
    _eq(StateFx_NextSingMs(10, $iSing + 250), StateFx_NextSingMs(10, 250), "dephasage pris modulo la periode")
    Local $fNext = StateFx_NextSingMs(123456.7, 750)
    _eq(StateFx_NextSingMs($fNext, 750) - $fNext, $iSing, "une gerbe par periode, loin dans l'horloge")

    ; --- Bouche qui parle (issue #1284) --------------------------------------
    _ok(Abs(StateFx_TalkClosedMs() - 66.67) < 0.01, "bouche fermee deux images")
    _eq(StateFx_TalkOpenFrames(0), 4, "bouche ouverte : 4 images au plus court")
    _eq(StateFx_TalkOpenFrames(0.33), 4, "1 chance sur 3 de fermer a l'image 4")
    _eq(StateFx_TalkOpenFrames(0.34), 5, "sinon l'image 5...")
    _eq(StateFx_TalkOpenFrames(0.77), 5, "... jusqu'a 7 chances sur 9 cumulees")
    _eq(StateFx_TalkOpenFrames(0.78), 6, "au-dela, l'image 6")
    _eq(StateFx_TalkOpenFrames(0.999), 6, "jamais plus de 6 images")
    _ok(Abs(StateFx_TalkOpenMs(0.5) - 166.67) < 0.01, "5 images de bouche ouverte en ms")

    ; --- Regard de celui qui discute -----------------------------------------
    _eq(StateFx_ChatLookDir(10, 40), -1, "interlocuteur a gauche : regard a gauche")
    _eq(StateFx_ChatLookDir(70, 40), 1, "interlocuteur a droite : regard a droite")
    _eq(StateFx_ChatLookDir(40, 40), 0, "meme abscisse : regard droit")

    ; --- Etincelles du travail personnel -------------------------------------
    _ok(Abs(StateFx_BookSparksDelayMs(0) - 333.33) < 0.01, "gerbe au plus tot apres 10 images")
    _ok(Abs(StateFx_BookSparksDelayMs(0.5) - 500) < 0.01, "tirage median : 15 images")
    _ok(StateFx_BookSparksDelayMs(0.999) < 666.67, "jamais au-dela de 20 images")

    ; --- Attente : regards et clignements (issue #1285) ----------------------
    _eq(Round(StateFx_IdleWaitMs(0)), 1000, "regard au plus tot apres 30 images")
    _eq(Round(StateFx_IdleWaitMs(0.9999)), 3333, "regard au plus tard apres 100 images")
    _eq(Round(StateFx_IdleWaitMs(1)), 3333, "tirage a 1 : borne a 100 images")
    _ok(StateFx_IdleWaitMs(0.5) > StateFx_IdleWaitMs(0.2), "le delai suit le tirage")
    _eq(StateFx_IdleLook(0), -1, "premier tiers : regard a gauche")
    _eq(StateFx_IdleLook(0.34), 0, "deuxieme tiers : regard au centre")
    _eq(StateFx_IdleLook(0.67), 1, "troisieme tiers : regard a droite")
    _eq(StateFx_IdleLook(1), 1, "tirage a 1 : borne a droite")
    _eq(Round(StateFx_IdleLookHoldMs()), 3200, "96 images d'attente apres un regard impose")
    _eq(StateFx_BlinkEyes(-1, 1, 2), -1, "avant le clignement : yeux de l'eleve")
    _eq(StateFx_BlinkEyes(0, 1, 2), 1, "premiere image : yeux fermes")
    _eq(StateFx_BlinkEyes(33, 1, 2), 1, "encore fermes en fin de premiere image")
    _eq(StateFx_BlinkEyes(34, 1, 2), 2, "deuxieme image : yeux mi-clos")
    _eq(StateFx_BlinkEyes(67, 1, 2), -1, "troisieme image : yeux de l'eleve")
    _ok(Not StateFx_IsBlinkOver(66), "clignement en cours a 66 ms")
    _ok(StateFx_IsBlinkOver(67), "clignement termine apres deux images")
EndFunc
