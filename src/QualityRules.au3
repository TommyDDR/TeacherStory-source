#include-once

; ============================================================================
; Qualite reduite de l'original (Const.LOWQ, issue #1297) : ce qui se decide
; sans le jeu. L'etat, la touche Q et la sauvegarde vivent dans Quality.au3
; (tests : tests\test_quality_rules.au3).
;
; Le moteur de particules porte lui-meme ses trois regles (plafond de 40,
; effectifs reduits, pas d'impact des projectiles de projDots) : cf.
; Engine_SetLowQuality dans gfx\ParticleEngine.au3.
;
; Les seuils de cadence sont ceux de Manager.hx, sur la cadence mesuree du jeu
; ($ENGINE_LAST_FPS, images de la seconde ecoulee). 0 = pas encore mesuree (la
; premiere seconde) : jamais lue comme une machine lente.
; ============================================================================

; Manager.setCine : `if( Const.LOWQ || fps<=25 )` bandes posees sans fondu.
Global Const $QUALITY_CINE_INSTANT_MAX_FPS = 25
; Manager.shake : `if( !Const.LOWQ || fps<25 )` tremblement joue.
Global Const $QUALITY_SHAKE_SLOW_FPS = 25
; Plasma (Manager.hx l. 8820) : `freq = Const.LOWQ ? 4 : 2` images entre deux
; rafraichissements du bruit.
Global Const $QUALITY_PLASMA_FREQ_NORMAL = 2
Global Const $QUALITY_PLASMA_FREQ_LOW = 4
; pop(teacher, Tx.LowQuality / Tx.StandardQuality, 0xFF00FF, false).
Global Const $QUALITY_POP_RGB = 0xFF00FF
; Cle du reglage dans app_settings.
Global Const $QUALITY_SETTING_KEY = "low_quality"

; Cadence mesuree sous le seuil donne (strictement ou non). 0 = inconnue.
Func QualityRules_IsFpsBelow($iFps, $iThreshold, $bInclusive)
    If $iFps <= 0 Then Return False
    If $bInclusive Then Return ($iFps <= $iThreshold)
    Return ($iFps < $iThreshold)
EndFunc

; Bandes cinema posees d'un coup, sans fondu d'entree ni glissement de sortie.
Func QualityRules_CineInstant($bLow, $iFps)
    If $bLow Then Return True
    Return QualityRules_IsFpsBelow($iFps, $QUALITY_CINE_INSTANT_MAX_FPS, True)
EndFunc

; Tremblement d'ecran joue. En qualite reduite, seulement sous 25 i/s : c'est la
; condition de l'original telle qu'elle est ecrite.
Func QualityRules_ScreenShakeAllowed($bLow, $iFps)
    If Not $bLow Then Return True
    Return QualityRules_IsFpsBelow($iFps, $QUALITY_SHAKE_SLOW_FPS, False)
EndFunc

; Periode de rafraichissement du plasma, a partir de celle de la qualite normale.
Func QualityRules_PlasmaRefreshMs($bLow, $fNormalMs)
    If Not $bLow Then Return $fNormalMs
    Return $fNormalMs * $QUALITY_PLASMA_FREQ_LOW / $QUALITY_PLASMA_FREQ_NORMAL
EndFunc

; Valeur stockee (app_settings) <-> etat.
Func QualityRules_FromStored($vValue)
    Return (Int(Number($vValue)) <> 0)
EndFunc

Func QualityRules_ToStored($bLow)
    Return ($bLow ? 1 : 0)
EndFunc
