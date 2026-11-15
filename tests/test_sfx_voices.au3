#include-once
#include "..\src\SfxDirectSound.au3"
#include "_assert.au3"

; Tests du pool de voix DirectSound (issue #1002).
;
; Un buffer DirectSound PORTE son echantillon : une voix ne peut jouer que le son
; auquel elle est reliee, et la relier a un autre son demande de refaire son
; duplicata. Toute la decision -- reutiliser, creer, rebrancher, ou couper qui --
; tient donc dans DSfx_SelectVoice, une fonction PURE : l'etat du pool arrive par
; quatre tableaux paralleles, aucun appel COM, donc testable hors du jeu.
;
; Deux contrats sont proteges ici, et c'est leur absence qui a rendu des sons
; inaudibles apres le portage (#989) :
;
;   1. UN SON DEMANDE PART TOUJOURS. La selection ne rendait aucune voix quand le
;      plafond etait atteint et que rien ne jouait : le 17e son distinct d'une
;      partie restait muet pour de bon, sans erreur (sonnerie, clavier...). La
;      cascade doit toujours finir par un slot.
;   2. UNE VOIX NE JOUE JAMAIS UN AUTRE ECHANTILLON QUE CELUI DEMANDE. L'ancien
;      dernier recours rendait la lecture la plus ancienne, meme liee a un autre
;      son : le mauvais son sortait, et le suivi du pool devenait faux pour les
;      deux. $DSFX_SEL_PLAY ne doit donc tomber que sur un slot qui porte deja le
;      son demande, tout autre slot passant par $DSFX_SEL_REBIND.

Func Test_SfxVoices()
    _Test_SfxPanAndLength()
    _Test_Section("Pool de voix DirectSound (#1002)")

    Local $iVoice = -1

    ; --- Pool vide -----------------------------------------------------------
    Local $aIdx0[0], $aFree0[0], $aElapsed0[0], $aLoop0[0]
    _eq(DSfx_SelectVoice($aIdx0, $aFree0, $aElapsed0, $aLoop0, 7, 4, 16, $iVoice), _
            $DSFX_SEL_CREATE, "pool vide : ouvrir une voix")
    _eq($iVoice, -1, "pool vide : aucun slot designe")

    ; --- Voix libre du son voulu : la premiere, pas la moins recente ---------
    ; L'ordre d'index suffit : toutes ces voix portent deja le bon echantillon,
    ; aucune n'est meilleure qu'une autre.
    Local $aIdx[3] = [5, 5, 9]
    Local $aFree[3] = [True, True, False]
    Local $aElapsed[3] = [10, 500, 20]
    Local $aLoop[3] = [False, False, False]
    _eq(DSfx_SelectVoice($aIdx, $aFree, $aElapsed, $aLoop, 5, 4, 16, $iVoice), _
            $DSFX_SEL_PLAY, "voix libre du son voulu : la rejouer")
    _eq($iVoice, 0, "voix libre du son voulu : la premiere du pool")

    ; --- Libres, mais d'autres sons, sous le plafond -------------------------
    ; Croitre coute moins qu'un rebranchement (pas de duplicata a refaire) et
    ; garde la reutilisation ci-dessus pour les lectures suivantes.
    Local $aIdx2[2] = [1, 2]
    Local $aFree2[2] = [True, True]
    Local $aElapsed2[2] = [100, 200]
    Local $aLoop2[2] = [False, False]
    _eq(DSfx_SelectVoice($aIdx2, $aFree2, $aElapsed2, $aLoop2, 3, 4, 16, $iVoice), _
            $DSFX_SEL_CREATE, "libres d'autres sons sous le plafond : ouvrir plutot que rebrancher")

    ; --- REGRESSION #1002 : 17e son distinct, pool plein, tout silencieux ----
    ; C'est exactement l'etat d'une partie au moment de la sonnerie : 16 sons
    ; distincts ont ete joues, aucun ne joue encore. L'ancien code rendait -1 et
    ; le son ne sortait JAMAIS, pour le reste de la partie.
    Local $aIdxFull[16], $aFreeFull[16], $aElapsedFull[16], $aLoopFull[16]
    For $i = 0 To 15
        $aIdxFull[$i] = $i
        $aFreeFull[$i] = True
        $aElapsedFull[$i] = 1000 - $i * 10 ; le slot 0 est le moins recent
        $aLoopFull[$i] = False
    Next
    Local $iAction = DSfx_SelectVoice($aIdxFull, $aFreeFull, $aElapsedFull, $aLoopFull, 99, 4, 16, $iVoice)
    _ok($iAction <> $DSFX_SEL_NONE, "17e son distinct : jamais muet")
    _eq($iAction, $DSFX_SEL_REBIND, "17e son distinct : rebrancher une voix libre")
    _eq($iVoice, 0, "17e son distinct : la voix libre la moins recemment utilisee")

    ; --- Pool plein, 15 en lecture + 1 libre d'un autre son ------------------
    ; La libre doit etre prise : rien de ce qui sonne ne doit etre coupe.
    For $i = 0 To 15
        $aFreeFull[$i] = ($i = 11)
        $aElapsedFull[$i] = 100 + $i
    Next
    _eq(DSfx_SelectVoice($aIdxFull, $aFreeFull, $aElapsedFull, $aLoopFull, 99, 4, 16, $iVoice), _
            $DSFX_SEL_REBIND, "une seule voix libre : la rebrancher")
    _eq($iVoice, 11, "une seule voix libre : c'est elle, rien n'est coupe")

    ; --- Anti-vol : pool plein, tout joue, aucune voix du son voulu ----------
    ; L'ancien code rendait la plus ancienne SANS la rebrancher : le mauvais
    ; echantillon sortait.
    Local $aIdx3[3] = [1, 2, 3]
    Local $aFree3[3] = [False, False, False]
    Local $aElapsed3[3] = [50, 900, 20]
    Local $aLoop3[3] = [False, False, False]
    _eq(DSfx_SelectVoice($aIdx3, $aFree3, $aElapsed3, $aLoop3, 4, 4, 3, $iVoice), _
            $DSFX_SEL_REBIND, "tout joue, aucun slot du son voulu : rebrancher, jamais jouer tel quel")
    _eq($iVoice, 1, "tout joue : victime = la plus ancienne")

    ; --- Protection des boucles ---------------------------------------------
    ; Une boucle native coupee ne repart jamais (rien ne la relance en
    ; DirectSound), et son "elapsed" grandit sans fin puisqu'elle ne rejoue
    ; jamais : elle serait donc TOUJOURS la victime designee. Les one-shots
    ; passent d'abord.
    Local $aLoop4[3] = [True, False, False]
    Local $aElapsed4[3] = [99999, 900, 20]
    _eq(DSfx_SelectVoice($aIdx3, $aFree3, $aElapsed4, $aLoop4, 4, 4, 3, $iVoice), _
            $DSFX_SEL_REBIND, "boucle la plus ancienne : quand meme un rebranchement")
    _eq($iVoice, 1, "boucle epargnee : victime = le plus ancien one-shot")

    ; Que des boucles : il faut bien en couper une, mais surtout pas rendre NONE.
    Local $aLoop5[3] = [True, True, True]
    _eq(DSfx_SelectVoice($aIdx3, $aFree3, $aElapsed4, $aLoop5, 4, 4, 3, $iVoice), _
            $DSFX_SEL_REBIND, "que des boucles : un son demande part quand meme")
    _eq($iVoice, 0, "que des boucles : victime = la plus ancienne")

    ; --- Couper sa propre copie avant celle d'un autre son ------------------
    ; Une 2e copie du meme son coupee s'entend beaucoup moins qu'un son different
    ; qui disparait.
    Local $aIdx6[3] = [4, 4, 8]
    Local $aFree6[3] = [False, False, False]
    Local $aElapsed6[3] = [300, 100, 9000]
    Local $aLoop6[3] = [False, False, False]
    _eq(DSfx_SelectVoice($aIdx6, $aFree6, $aElapsed6, $aLoop6, 4, 4, 3, $iVoice), _
            $DSFX_SEL_PLAY, "tout joue : reprendre une de ses propres voix")
    _eq($iVoice, 0, "tout joue : la plus ancienne de ses copies (et non le son etranger plus vieux)")

    ; --- Plafond de polyphonie par son --------------------------------------
    ; Regle d'origine, inchangee : un meme effet ne monopolise pas le pool.
    Local $aIdx7[6] = [4, 4, 4, 4, 8, 9]
    Local $aFree7[6] = [False, False, False, False, False, True]
    Local $aElapsed7[6] = [400, 100, 200, 300, 50, 50]
    Local $aLoop7[6] = [False, False, False, False, False, False]
    _eq(DSfx_SelectVoice($aIdx7, $aFree7, $aElapsed7, $aLoop7, 4, 4, 16, $iVoice), _
            $DSFX_SEL_PLAY, "polyphonie saturee : recycler sa propre lecture, pas de voix neuve")
    _eq($iVoice, 0, "polyphonie saturee : sa lecture la plus ancienne")

    ; Plafond a 1 : le cas des boucles et des pas, pilotes par une seule voix.
    Local $aIdx8[2] = [4, 8]
    Local $aFree8[2] = [False, False]
    Local $aElapsed8[2] = [80, 20]
    Local $aLoop8[2] = [False, False]
    _eq(DSfx_SelectVoice($aIdx8, $aFree8, $aElapsed8, $aLoop8, 4, 1, 16, $iVoice), _
            $DSFX_SEL_PLAY, "polyphonie 1 : relancer sur sa voix")
    _eq($iVoice, 0, "polyphonie 1 : sa propre voix, pas celle d'un autre son")

    ; Sous le plafond par son, une voix LIBRE du meme son passe avant toute
    ; coupure.
    Local $aIdx9[3] = [4, 4, 4]
    Local $aFree9[3] = [False, False, True]
    Local $aElapsed9[3] = [400, 100, 900]
    Local $aLoop9[3] = [False, False, False]
    _eq(DSfx_SelectVoice($aIdx9, $aFree9, $aElapsed9, $aLoop9, 4, 4, 3, $iVoice), _
            $DSFX_SEL_PLAY, "polyphonie non saturee : prendre la voix libre")
    _eq($iVoice, 2, "polyphonie non saturee : rien n'est coupe")

    ; --- Slot mort (buffer perdu) -------------------------------------------
    ; _DSfx_MarkVoiceDead pose soundIdx = -1 : le slot se relit libre et "autre
    ; son", donc rebranche en priorite. Le pool se repare de lui-meme.
    Local $aIdx10[2] = [-1, 8]
    Local $aFree10[2] = [True, False]
    Local $aElapsed10[2] = [5, 900]
    Local $aLoop10[2] = [False, False]
    _eq(DSfx_SelectVoice($aIdx10, $aFree10, $aElapsed10, $aLoop10, 4, 4, 2, $iVoice), _
            $DSFX_SEL_REBIND, "slot mort : rebranche avant de couper une lecture")
    _eq($iVoice, 0, "slot mort : c'est lui qui est repris")

    ; --- Seul cas ou aucune voix n'est possible -----------------------------
    _eq(DSfx_SelectVoice($aIdx0, $aFree0, $aElapsed0, $aLoop0, 3, 4, 0, $iVoice), _
            $DSFX_SEL_NONE, "plafond nul et pool vide : seul cas sans voix")

    ; --- Determinisme -------------------------------------------------------
    ; Rien dans la fonction ne doit dependre d'une horloge : memes entrees, meme
    ; sortie.
    Local $iVoiceA = -1, $iVoiceB = -1
    Local $iActionA = DSfx_SelectVoice($aIdx3, $aFree3, $aElapsed4, $aLoop4, 4, 4, 3, $iVoiceA)
    Local $iActionB = DSfx_SelectVoice($aIdx3, $aFree3, $aElapsed4, $aLoop4, 4, 4, 3, $iVoiceB)
    _eq($iActionB, $iActionA, "decision deterministe : meme action")
    _eq($iVoiceB, $iVoiceA, "decision deterministe : meme voix")

    _Test_SfxVoicesSession()
    _Test_SfxVoicesInvariants()
EndFunc

; Simulation d'une partie : 92 sons distincts joues l'un apres l'autre, le pool
; retombant silencieux entre deux lectures (le cas des one-shots). C'est la
; sequence exacte qui rendait la sonnerie muette a la 17e lecture. On applique
; chaque decision au pool simule pour verifier qu'il reste coherent tout du long.
Func _Test_SfxVoicesSession()
    Local $iMaxTotal = $DSFX_MAX_TOTAL_VOICES
    Local $aIdx[0], $aFree[0], $aElapsed[0], $aLoop[0]
    Local $iSilent = 0, $iOverflow = 0, $iWrongSample = 0
    Local $iVoice = -1

    For $iSound = 0 To 91
        Local $iAction = DSfx_SelectVoice($aIdx, $aFree, $aElapsed, $aLoop, $iSound, 4, $iMaxTotal, $iVoice)

        Switch $iAction
            Case $DSFX_SEL_CREATE
                Local $iN = UBound($aIdx)
                ReDim $aIdx[$iN + 1]
                ReDim $aFree[$iN + 1]
                ReDim $aElapsed[$iN + 1]
                ReDim $aLoop[$iN + 1]
                $aIdx[$iN] = $iSound
                $aLoop[$iN] = False
                $iVoice = $iN
            Case $DSFX_SEL_REBIND
                $aIdx[$iVoice] = $iSound
                $aLoop[$iVoice] = False
            Case $DSFX_SEL_PLAY
                ; Le slot doit deja porter le bon echantillon, sinon un autre son
                ; sortirait.
                If $aIdx[$iVoice] <> $iSound Then $iWrongSample += 1
            Case Else
                $iSilent += 1
                ContinueLoop
        EndSwitch

        If UBound($aIdx) > $iMaxTotal Then $iOverflow += 1
        ; La lecture est partie puis terminee : le slot redevient libre, et c'est
        ; desormais le plus recemment utilise.
        For $i = 0 To UBound($aElapsed) - 1
            $aElapsed[$i] += 100
        Next
        $aFree[$iVoice] = True
        $aElapsed[$iVoice] = 0
    Next

    _eq($iSilent, 0, "92 sons distincts a la suite : aucun ne reste muet")
    _eq($iWrongSample, 0, "92 sons distincts : aucune lecture sur l'echantillon d'un autre son")
    _eq($iOverflow, 0, "92 sons distincts : le plafond de voix n'est jamais depasse")
    _eq(UBound($aIdx), $iMaxTotal, "92 sons distincts : le pool sature au plafond, sans le franchir")
EndFunc

; Balayage exhaustif des petits pools : toutes les combinaisons de libre/boucle
; et de son porte, pour les deux positions du plafond (atteint ou non). Les
; invariants verifies ici sont ceux dont depend le son du jeu, pas le detail du
; choix : c'est ce qui interdit qu'une future retouche de la cascade reintroduise
; un son muet ou une lecture sur le mauvais echantillon.
Func _Test_SfxVoicesInvariants()
    Local Const $iWanted = 7
    Local $iCases = 0, $iBadNone = 0, $iBadRange = 0, $iBadCreate = 0
    Local $iBadPlay = 0, $iBadRebind = 0
    Local $iSeenPlay = 0, $iSeenRebind = 0, $iSeenCreate = 0
    Local $iVoice = -1

    For $iCount = 1 To 3
        ; Trois etats binaires par voix (libre, boucle, porte le son voulu).
        Local $iCombos = 1
        For $i = 1 To $iCount * 3
            $iCombos *= 2
        Next

        For $iMask = 0 To $iCombos - 1
            Local $aIdx[$iCount], $aFree[$iCount], $aElapsed[$iCount], $aLoop[$iCount]
            For $i = 0 To $iCount - 1
                $aFree[$i] = (BitAND($iMask, 2 ^ ($i * 3)) <> 0)
                $aLoop[$i] = (BitAND($iMask, 2 ^ ($i * 3 + 1)) <> 0)
                $aIdx[$i] = (BitAND($iMask, 2 ^ ($i * 3 + 2)) <> 0 ? $iWanted : 100 + $i)
                $aElapsed[$i] = ($i + 1) * 37 ; ordres distincts, pas monotones avec l'index
            Next

            For $iMaxTotal = $iCount To $iCount + 1
                For $iMaxPerSound = 1 To 4
                    $iCases += 1
                    Local $iAction = DSfx_SelectVoice($aIdx, $aFree, $aElapsed, $aLoop, _
                            $iWanted, $iMaxPerSound, $iMaxTotal, $iVoice)

                    If $iAction = $DSFX_SEL_NONE Then
                        $iBadNone += 1
                        ContinueLoop
                    EndIf
                    If $iAction = $DSFX_SEL_CREATE Then
                        ; Une voix neuve n'a pas d'index et ne se cree que sous le plafond.
                        If $iVoice <> -1 Or $iCount >= $iMaxTotal Then $iBadCreate += 1
                        $iSeenCreate += 1
                        ContinueLoop
                    EndIf
                    If $iVoice < 0 Or $iVoice >= $iCount Then
                        $iBadRange += 1
                        ContinueLoop
                    EndIf
                    ; L'invariant central : on ne joue jamais tel quel une voix
                    ; reliee a un autre son, et on ne rebranche jamais une voix qui
                    ; porte deja le bon echantillon.
                    If $iAction = $DSFX_SEL_PLAY Then
                        $iSeenPlay += 1
                        If $aIdx[$iVoice] <> $iWanted Then $iBadPlay += 1
                    Else
                        $iSeenRebind += 1
                        If $aIdx[$iVoice] = $iWanted Then $iBadRebind += 1
                    EndIf
                Next
            Next
        Next
    Next

    _ok($iCases > 500, "balayage exhaustif : assez de cas couverts (" & $iCases & ")")
    _eq($iBadNone, 0, "balayage : aucun cas ne rend NONE alors qu'un slot est possible")
    _eq($iBadCreate, 0, "balayage : CREATE seulement sous le plafond, sans index")
    _eq($iBadRange, 0, "balayage : l'index rendu est toujours dans les bornes du pool")
    _eq($iBadPlay, 0, "balayage : PLAY seulement sur un slot portant le son demande")
    _eq($iBadRebind, 0, "balayage : REBIND seulement sur un slot portant un autre son")
    ; Les trois issues doivent etre atteintes, sinon les invariants ci-dessus
    ; seraient verifies a vide (des drapeaux qui ne varient pas les rendraient
    ; tous verts sans rien couvrir).
    _ok($iSeenPlay > 0, "balayage : des cas PLAY ont ete atteints (" & $iSeenPlay & ")")
    _ok($iSeenRebind > 0, "balayage : des cas REBIND ont ete atteints (" & $iSeenRebind & ")")
    _ok($iSeenCreate > 0, "balayage : des cas CREATE ont ete atteints (" & $iSeenCreate & ")")
EndFunc

; Panoramique et duree d'un son (issue #1132), fonctions pures.
Func _Test_SfxPanAndLength()
    _Test_Section("Panoramique et duree DirectSound (#1132)")
    _eq(DSfx_PanToHundredthsDb(0), 0, "pan 0 : centre")
    _eq(DSfx_PanToHundredthsDb(-1), $DSFX_PAN_LEFT, "pan -1 : tout a gauche (droite muette)")
    _eq(DSfx_PanToHundredthsDb(1), $DSFX_PAN_RIGHT, "pan +1 : tout a droite (gauche muette)")
    _eq(DSfx_PanToHundredthsDb(-0.5), -602, "pan -0.5 : droite a mi-amplitude, -6,02 dB")
    _eq(DSfx_PanToHundredthsDb(0.5), 602, "pan +0.5 : gauche a mi-amplitude, symetrique")
    _ok(DSfx_PanToHundredthsDb(-0.7) < DSfx_PanToHundredthsDb(-0.5), "plus a gauche = plus attenue a droite")
    _eq(DSfx_PanToHundredthsDb(-3), $DSFX_PAN_LEFT, "pan hors plage : borne")
    _eq(DSfx_DataLengthMs(88200, 44100, 1, 16), 1000, "1 s de mono 16 bits 44,1 kHz")
    _eq(DSfx_DataLengthMs(88200, 22050, 2, 16), 1000, "1 s de stereo 16 bits 22,05 kHz")
    _eq(DSfx_DataLengthMs(1000, 0, 1, 16), 0, "format inexploitable : duree inconnue")
    _eq(DSfx_VolumeToDecibels(100 * 0.5), -602, "volume joueur 100 % x gain 0.5 : -6,02 dB")
EndFunc
