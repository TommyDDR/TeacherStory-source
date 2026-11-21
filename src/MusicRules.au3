#include-once

; ============================================================================
; Musique des ecrans hors « Jouer » (issue #1369)
; ----------------------------------------------------------------------------
; Sur tout ecran du bandeau autre que « Jouer » (Chez soi, Grandes vacances,
; Classement, Forum), la musique d'ambiance du home tourne en boucle, quelle
; que soit la scene sous l'ecran. De retour sur « Jouer », la musique de la
; scene reprend la main.
;
; Module sans dependance a l'etat du jeu, couvert par tests\test_music_rules.au3.
; L'application (MCI, pistes, boucle d'ambiance) vit dans SoundSystem.au3.
; ============================================================================

; Source de la musique d'ambiance pour la frame.
Global Enum $MUSIC_SOURCE_SCENE = 0, $MUSIC_SOURCE_HOME_CELEBRATION, $MUSIC_SOURCE_HOME_OUT_GAME

; La fete de toutes les competences (issue #1367) prime : elle tient deja la
; musique du home. Puis les ecrans hors jeu. Sinon, la scene active.
Func MusicRules_Source($bCelebration, $bOutGame)
    If $bCelebration Then Return $MUSIC_SOURCE_HOME_CELEBRATION
    If $bOutGame Then Return $MUSIC_SOURCE_HOME_OUT_GAME
    Return $MUSIC_SOURCE_SCENE
EndFunc

; De retour sur « Jouer » : la musique du home est coupee pour laisser la scene
; relancer la sienne, sauf si la scene est la maison et qu'elle jouerait
; justement cette piste (ni retenue, ni ecran bloquant) : elle continue alors
; sans coupure.
Func MusicRules_ShouldStopOnReturn($bSceneIsHome, $bHeld, $bBlocked)
    If Not $bSceneIsHome Then Return True
    If $bHeld Or $bBlocked Then Return True
    Return False
EndFunc

; De retour sur « Jouer » : la boucle d'ambiance (sick.wav de l'arret maladie)
; mise en pause a l'entree reprend, sauf sous un ecran bloquant : la reprise
; viendra alors de Sound_UpdateSceneMusic a sa fermeture.
Func MusicRules_ShouldResumeAmbientOnReturn($bBlocked)
    Return Not $bBlocked
EndFunc
