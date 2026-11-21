#include-once
#include "..\src\MusicRules.au3"
#include "_assert.au3"

; Musique des ecrans hors « Jouer » (issue #1369).
;
; Contrat teste :
;
;   1. LA SOURCE : la fete prime, puis les ecrans hors jeu (musique du home),
;      sinon la scene active.
;   2. LE RETOUR SUR « JOUER » : la musique du home est coupee, sauf si la scene
;      est la maison sans retenue ni ecran bloquant (elle continue).
;   3. LA BOUCLE D'AMBIANCE : reprise au retour, sauf sous un ecran bloquant.

Func Test_MusicRules()
    _Test_Section("Musique du home hors « Jouer » (#1369)")

    ; --- 1. Source ------------------------------------------------------------
    _eq(MusicRules_Source(False, False), $MUSIC_SOURCE_SCENE, "Jouer : musique de la scene")
    _eq(MusicRules_Source(False, True), $MUSIC_SOURCE_HOME_OUT_GAME, "ecran hors jeu : musique du home")
    _eq(MusicRules_Source(True, False), $MUSIC_SOURCE_HOME_CELEBRATION, "fete : musique du home")
    _eq(MusicRules_Source(True, True), $MUSIC_SOURCE_HOME_CELEBRATION, "la fete prime sur l'ecran hors jeu")

    ; --- 2. Retour sur « Jouer » ----------------------------------------------
    _eq(MusicRules_ShouldStopOnReturn(False, False, False), True, "scene hors maison : home coupee")
    _eq(MusicRules_ShouldStopOnReturn(True, False, False), False, "maison libre : la musique continue")
    _eq(MusicRules_ShouldStopOnReturn(True, True, False), True, "maison retenue (arret maladie) : coupee")
    _eq(MusicRules_ShouldStopOnReturn(True, False, True), True, "maison sous un ecran bloquant : coupee")
    _eq(MusicRules_ShouldStopOnReturn(False, True, True), True, "scene hors maison retenue et bloquee : coupee")

    ; --- 3. Boucle d'ambiance -------------------------------------------------
    _eq(MusicRules_ShouldResumeAmbientOnReturn(False), True, "retour libre : boucle reprise")
    _eq(MusicRules_ShouldResumeAmbientOnReturn(True), False, "retour sous un ecran bloquant : boucle en pause")
EndFunc
