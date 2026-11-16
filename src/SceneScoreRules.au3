#include-once

; Regles pures des scenes hors skills (issue #1138).
;
; POURQUOI UN MODULE A PART : les scenes hors skills (SceneScore.au3) rejouent les
; cm.create de Manager.hx (docs/client/src/) qui ne sont ni des skills, ni des
; attaques d'eleves, ni des retours de jeu : la fin de cours (ring, l. 4654), la
; crise de nerfs (death, l. 4753), les assistants, les objets, les allees et
; venues de la classe. Leurs CHOIX -- quel ordre, quel delai, quelle replique,
; quel volume, quelle pose -- ne lisent aucun etat de jeu : ils vivent ici,
; incluables seuls depuis tests\ (tests/test_scene_score.au3).

;--- Sons de l'original (SBANK) ---------------------------------------------

Global Const $SCS_SFX_RING = "assets/sounds/sfx/42__SFX_ring.wav"
Global Const $SCS_SFX_APPLAUSE = "assets/sounds/sfx/89__SFX_applause.wav"
Global Const $SCS_SFX_CROWD = "assets/sounds/sfx/66__SFX_crowd.wav"
Global Const $SCS_SFX_EXPLOSION_01 = "assets/sounds/sfx/24__SFX_explosion01.wav"
Global Const $SCS_SFX_EXPLOSION_02 = "assets/sounds/sfx/101__SFX_explosion02.wav"
Global Const $SCS_SFX_EXPLOSION_03 = "assets/sounds/sfx/103__SFX_explosion03.wav"
Global Const $SCS_SFX_EXPLOSION_LONG = "assets/sounds/sfx/18__SFX_explosionLong.wav"
Global Const $SCS_SFX_DEATH_01 = "assets/sounds/sfx/43__SFX_death01.wav"
Global Const $SCS_SFX_DEATH_02 = "assets/sounds/sfx/68__SFX_death02.wav"
Global Const $SCS_SFX_DEATH_03 = "assets/sounds/sfx/78__SFX_death03.wav"
Global Const $SCS_SFX_DEATH_CRY_01 = "assets/sounds/sfx/60__SFX_deathCry01.wav"
Global Const $SCS_SFX_DOOR_OPEN = "assets/sounds/sfx/65__SFX_doorOpen.wav"
Global Const $SCS_SFX_DOOR_CLOSE = "assets/sounds/sfx/39__SFX_doorClose.wav"
Global Const $SCS_SFX_DOOR_SLAM = "assets/sounds/sfx/98__SFX_doorSlam.wav"

;--- Volumes et panoramiques ------------------------------------------------

; ring (l. 4686) : SBANK.ring().play(0.9, -0.7) ; 200 >> SBANK.crowd().play(0.4).
Global Const $SCS_VOL_RING = 0.9
Global Const $SCS_PAN_RING = -0.7
Global Const $SCS_VOL_CROWD = 0.4
; death (l. 4773) : death01 a 0.7, deathCry01 a 0.2, death03 a 0.4.
Global Const $SCS_VOL_DEATH_01 = 0.7
Global Const $SCS_VOL_DEATH_CRY = 0.2
Global Const $SCS_VOL_DEATH_03 = 0.4
; closeDoor (l. 2859) : SBANK.doorClose().play(0.5).
Global Const $SCS_VOL_DOOR_CLOSE = 0.5

;--- Fin de cours (ring, l. 4654) -------------------------------------------

; Le voile plein ecran : jaune 0.4 si le cours est gagne, rouge 0.7 sinon, eteint
; en 3000 ms.
Global Const $SCS_RING_VEIL_WIN_RGB = 0xFFFF84
Global Const $SCS_RING_VEIL_WIN_ALPHA = 0.4
Global Const $SCS_RING_VEIL_LOSE_RGB = 0xFF0000
Global Const $SCS_RING_VEIL_LOSE_ALPHA = 0.7
Global Const $SCS_RING_VEIL_MS = 3000

; « Driiing » : popAt(porte, Tx.RingSound, 0xFFFF00).
Global Const $SCS_RING_POP_RGB = 0xFFFF00

; ringRun : l'eleve n parte n x 100 ms + Std.random(200) apres l'ouverture de la
; porte, en parlant ou en riant (Std.random(100) < 50).
Global Const $SCS_RING_EXIT_STEP_MS = 100
Global Const $SCS_RING_EXIT_RANDOM_MS = 200

Func SceneScoreRules_RingVeilRgb($bWin)
    Return $bWin ? $SCS_RING_VEIL_WIN_RGB : $SCS_RING_VEIL_LOSE_RGB
EndFunc

Func SceneScoreRules_RingVeilAlpha($bWin)
    Return $bWin ? $SCS_RING_VEIL_WIN_ALPHA : $SCS_RING_VEIL_LOSE_ALPHA
EndFunc

; Le bandeau : [Win] ou [TimeOut].
Func SceneScoreRules_RingBigTextKey($bWin)
    Return $bWin ? "Win" : "TimeOut"
EndFunc

; L'explosion 200 ms apres le bandeau : explosion02 si gagne, explosionLong sinon.
Func SceneScoreRules_RingBlastSfx($bWin)
    Return $bWin ? $SCS_SFX_EXPLOSION_02 : $SCS_SFX_EXPLOSION_LONG
EndFunc

; La derniere replique : tg.m_endGameWin() ou tg.m_endGameLose().
Func SceneScoreRules_RingFinalGroup($bWin)
    Return $bWin ? "m_endGameWin" : "m_endGameLose"
EndFunc

; Delai de depart de l'eleve de rang $iIndex (0 = le premier) ; $fRnd01 dans
; [0, 1[ tient lieu de Std.random(200).
Func SceneScoreRules_RingExitDelayMs($iIndex, $fRnd01)
    Return $iIndex * $SCS_RING_EXIT_STEP_MS + SceneScoreRules_RandomInt($SCS_RING_EXIT_RANDOM_MS, $fRnd01)
EndFunc

; Vrai si l'eleve sort en parlant (SA_Talk), faux s'il sort en riant (SA_Laugh).
Func SceneScoreRules_RingExitTalks($fRnd01)
    Return (SceneScoreRules_RandomInt(100, $fRnd01) < 50)
EndFunc

;--- Crise de nerfs (death, l. 4753) ----------------------------------------

; for(s in students) s.pull(0, -Lib.rnd(0.1, 0.3), Lib.irnd(100, 300)) : chaque
; eleve est souleve d'une hauteur et en un temps tires au hasard.
Global Const $SCS_DEATH_LIFT_MIN = 0.1
Global Const $SCS_DEATH_LIFT_MAX = 0.3
Global Const $SCS_DEATH_LIFT_MIN_MS = 100
Global Const $SCS_DEATH_LIFT_MAX_MS = 300

; Le fondu final : fx.fadeOut(Const.SHADOW_COLOR, 1000).
Global Const $SCS_SHADOW_RGB = 0x281C3C

; Hauteur du soulevement, en cases (negative : vers le haut).
Func SceneScoreRules_DeathLiftDy($fRnd01)
    Return -($SCS_DEATH_LIFT_MIN + ($SCS_DEATH_LIFT_MAX - $SCS_DEATH_LIFT_MIN) * $fRnd01)
EndFunc

; Duree du soulevement : Lib.irnd(100, 300), bornes comprises.
Func SceneScoreRules_DeathLiftMs($fRnd01)
    Return $SCS_DEATH_LIFT_MIN_MS + SceneScoreRules_RandomInt($SCS_DEATH_LIFT_MAX_MS - $SCS_DEATH_LIFT_MIN_MS + 1, $fRnd01)
EndFunc

;--- Objets (UseObject, l. 7066) --------------------------------------------

Global Const $SCS_SFX_WIND_SHORT = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SCS_SFX_SPLASH = "assets/sounds/sfx/79__SFX_splash.wav"
Global Const $SCS_SFX_STUDENT_HIT_02 = "assets/sounds/sfx/53__SFX_studentHit02.wav"
Global Const $SCS_SFX_BUFF = "assets/sounds/sfx/94__SFX_buff.wav"

; Eponge : SBANK.splash().play(0.3) a l'impact ; projLaunch(t, s, 0xFFD900, 5, 4,
; 0.2), vitesse 8.5.
Global Const $SCS_VOL_SPLASH = 0.3
Global Const $SCS_SPONGE_BOX = "5,4,0.2"
Global Const $SCS_SPONGE_SPEED = 8.5
; Twinoide : 650 >> SBANK.windShort().play(0.4) ; le nom de l'objet en jaune.
Global Const $SCS_VOL_TWINOID_WIND = 0.4
Global Const $SCS_TWINOID_NAME_RGB = 0xFFFF00
; Boissons : le geste dure 1700 ms ; en pyjama, James se tourne seulement (300 ms).
Global Const $SCS_DRINK_MS = 1700
Global Const $SCS_DRINK_PYJAMA_MS = 300

; Poses de boisson : TA_DrinkHeal1 (verre), 2 (bouteille), 3 (jerrican).
Global Enum $SCS_DRINK_GLASS = 1, $SCS_DRINK_BOTTLE, $SCS_DRINK_JERRICAN

; La pose de boisson d'un type de boisson du jeu (0 = verre, 1 = bouteille, 2 =
; jerrican) ; hors bornes, celle du type le plus proche.
Func SceneScoreRules_DrinkPose($iDrinkType)
    If $iDrinkType <= 0 Then Return $SCS_DRINK_GLASS
    If $iDrinkType = 1 Then Return $SCS_DRINK_BOTTLE
    Return $SCS_DRINK_JERRICAN
EndFunc

;--- Assistant etranger (l. 7485, l. 5039) ----------------------------------

Global Const $SCS_SFX_POWER_UP_05 = "assets/sounds/sfx/86__SFX_powerUp05.wav"
Global Const $SCS_SFX_BIG_HIT_01 = "assets/sounds/sfx/107__SFX_bigHit01.wav"

; fx.charge(assistant, 0xA99EDA, 20).
Global Const $SCS_FOREIGN_CHARGE_COUNT = 20
; Coup recu : fx.slices(assistant, 3, ATK_TXT_COLOR) ; pop « -n » en ATK_TXT_COLOR.
Global Const $SCS_FOREIGN_HIT_SLICES = 3
Global Const $SCS_RGB_ATK_TXT = 0xFF6000

; Le texte du coup recu : « -n ».
Func SceneScoreRules_ForeignHitText($iDamage)
    Return "-" & Int($iDamage)
EndFunc

;--- Outils -----------------------------------------------------------------

; Std.random(n) : un entier de [0, n[, tire de $fRnd01 dans [0, 1[.
Func SceneScoreRules_RandomInt($iCount, $fRnd01)
    If $iCount <= 0 Then Return 0
    Local $iValue = Int($fRnd01 * $iCount)
    If $iValue >= $iCount Then $iValue = $iCount - 1
    If $iValue < 0 Then $iValue = 0
    Return $iValue
EndFunc
