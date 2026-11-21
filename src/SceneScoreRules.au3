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

;--- Assistants de cours (L_ChooseHelper l. 5146, L_TriggerHelper l. 5205) ---

Global Const $SCS_SFX_WIND_LONG = "assets/sounds/sfx/93__SFX_windLong.wav"
Global Const $SCS_SFX_BIP_02 = "assets/sounds/sfx/95__SFX_bip02.wav"
Global Const $SCS_SFX_HAND_UP_01 = "assets/sounds/sfx/47__SFX_handUp01.wav"
Global Const $SCS_SFX_STUDENT_HIT_01 = "assets/sounds/sfx/106__SFX_studentHit01.wav"
Global Const $SCS_SFX_POWER_UP_01 = "assets/sounds/sfx/90__SFX_powerUp01.wav"
Global Const $SCS_SFX_POWER_UP_03 = "assets/sounds/sfx/63__SFX_powerUp03.wav"
Global Const $SCS_SFX_HEAL_01 = "assets/sounds/sfx/69__SFX_heal01.wav"

; L'appel : 200 >> windShort(0.2) ; windLong a 0.3 a gauche (-0.5) ; explosion02 a
; 0.5 a l'arrivee de la photo.
Global Const $SCS_VOL_PHONE_WIND_SHORT = 0.2
Global Const $SCS_VOL_PHONE_WIND_LONG = 0.3
Global Const $SCS_PAN_PHONE_WIND_LONG = -0.5
Global Const $SCS_VOL_PHONE_BLAST = 0.5
; _phone() : fx.words(teacher, ["Bip"], 6, 2) et six bip02, le n-ieme a n x
; Lib.rnd(80, 100) ms, chacun a Lib.rnd(0.05, 0.12) ($SFX_VOLUME_RANGE_BIP02,
; SfxVariants.au3). La musique garde son volume (issue #1356).
Global Const $SCS_PHONE_BIPS = 6
Global Const $SCS_PHONE_WORDS_SPEED = 2
; Directeur : studentHit01 a 0.7 par eleve ; Duke : powerUp01 a 0.5.
Global Const $SCS_VOL_DIRECTOR_HIT = 0.7
Global Const $SCS_VOL_DUKE_POWER = 0.5
; Couleurs RGB de fx.blink (le contour ne passe pas par la palette).
Global Const $SCS_BLINK_RGB_YELLOW = 0xFFFF00
Global Const $SCS_BLINK_RGB_WHITE = 0xFFFFFF
; Tizoc : pop(teacher, "+3", 0x80FF00).
Global Const $SCS_TIZOC_RGB = 0x80FF00

;--- Machine a cafe de la salle des profs (Manager.hx l. 2473, issue #1177) ---

Global Const $SCS_SFX_CLICK = "assets/sounds/sfx/54__SFX_click.wav"
Global Const $SCS_SFX_SWALLOW = "assets/sounds/sfx/76__SFX_swallow.wav"
Global Const $SCS_SFX_FALL_01 = "assets/sounds/sfx/59__SFX_fall01.wav"
Global Const $SCS_SFX_ERROR_01 = "assets/sounds/sfx/82__SFX_error01.wav"
Global Const $SCS_VOL_COFFEE_WIND_SHORT = 0.3
Global Const $SCS_VOL_COFFEE_WIND_LONG = 0.2
Global Const $SCS_VOL_COFFEE_FALL = 0.2
; Le gobelet : fx.projLaunch(t, trash, 0xE2E2E2, 3, 2, 0.7, 5, 0), p.speed = 2.5.
Global Const $SCS_COFFEE_CUP_W = 3
Global Const $SCS_COFFEE_CUP_H = 2
Global Const $SCS_COFFEE_CUP_CURVE = 0.7
Global Const $SCS_COFFEE_CUP_LAUNCH_DX = 5
Global Const $SCS_COFFEE_CUP_SPEED = 2.5

; La corbeille : new Iso(1,1), xr = 0.3, yr = 0 (l. 2352), soit (0.8, 0.5) dans
; le repere de Iso.isoToScreenStatic (x = cx * 14 - cy * 14, y = cx * 7 + cy * 7).
Global Const $SCS_TRASH_CASE_X = 0.8
Global Const $SCS_TRASH_CASE_Y = 0.5
Global Const $SCS_ISO_HALF_W = 14
Global Const $SCS_ISO_HALF_H = 7
; trash.pull(-0.02, 0.02); 50; trash.pull(0, 0);
Global Const $SCS_TRASH_PULL_X = -0.02
Global Const $SCS_TRASH_PULL_Y = 0.02

; Deplacement de la corbeille, en pixels de l'original (= unites monde), pour un
; trash.pull(dx, dy). isoToScreenStatic tronque chaque coordonnee (Std.int) : un
; pull d'une fraction de case decale le meuble d'un pixel entier, ou pas du tout.
Func SceneScoreRules_TrashPullPx($fDx, $fDy, ByRef $iPxX, ByRef $iPxY)
    Local $fX = $SCS_TRASH_CASE_X + $fDx, $fY = $SCS_TRASH_CASE_Y + $fDy
    $iPxX = Int($fX * $SCS_ISO_HALF_W - $fY * $SCS_ISO_HALF_W) _
            - Int($SCS_TRASH_CASE_X * $SCS_ISO_HALF_W - $SCS_TRASH_CASE_Y * $SCS_ISO_HALF_W)
    $iPxY = Int($fX * $SCS_ISO_HALF_H + $fY * $SCS_ISO_HALF_H) _
            - Int($SCS_TRASH_CASE_X * $SCS_ISO_HALF_H + $SCS_TRASH_CASE_Y * $SCS_ISO_HALF_H)
EndFunc

; Delai du n-ieme bip (0 = le premier) : n x Lib.rnd(80, 100).
Func SceneScoreRules_PhoneBipDelayMs($iIndex, $fRnd01)
    Return Int($iIndex * (80 + 20 * $fRnd01))
EndFunc

; Les repliques d'un appel : str.split("|"), sans les blancs autour.
Func SceneScoreRules_SplitCall($sLine)
    Local $aParts = StringSplit($sLine, "|", 2)
    For $i = 0 To UBound($aParts) - 1
        $aParts[$i] = StringStripWS($aParts[$i], 3)
    Next
    Return $aParts
EndFunc

; « +n » d'un regain (addSign).
Func SceneScoreRules_PlusText($iAmount)
    Return "+" & Int($iAmount)
EndFunc

;--- Fin de pause (skipChrono, l. 1442, issue #1354) -------------------------

Global Const $SCS_SFX_JINGLE = "assets/sounds/sfx/27__SFX_jingle.wav"
Global Const $SCS_SFX_POWER_UP_04 = "assets/sounds/sfx/30__SFX_powerUp04.wav"
; SBANK.jingle().playOnChannel(Const.MUSIC_CHANNEL, 0.5).
Global Const $SCS_VOL_JINGLE = 0.5
; fx.fadeOut(Const.SHADOW_COLOR, 2000); 2000;
Global Const $SCS_SKIP_FADE_MS = 2000
; Iso.setVisible : applyVisibility(250), le fondu d'un personnage qui apparait
; ou disparait (fl_visible).
Global Const $SCS_VISIBILITY_MS = 250

; Alpha d'un fondu fl_visible a l'instant $fT (0..1), parti de $fFrom vers $fTo :
; apparition en TEaseOut (bezier(0, 0.5, 1, 1)), disparition lineaire, comme
; Iso.applyVisibility.
Func SceneScoreRules_VisibilityAlpha($fFrom, $fTo, $fT)
    If $fT <= 0 Then Return $fFrom
    If $fT >= 1 Then Return $fTo
    Local $fCurve = $fT
    If $fTo > $fFrom Then
        Local $fU = 1 - $fT
        $fCurve = 1.5 * $fU * $fU * $fT + 3 * $fU * $fT * $fT + $fT * $fT * $fT
    EndIf
    Return $fFrom + ($fTo - $fFrom) * $fCurve
EndFunc

;--- Classe et couloir ------------------------------------------------------

Global Const $SCS_SFX_KNOCK = "assets/sounds/sfx/36__SFX_knock.wav"
Global Const $SCS_SFX_ACTION_SELECT = "assets/sounds/sfx/56__SFX_actionSelect.wav"
Global Const $SCS_SFX_WIND_TRIPLE = "assets/sounds/sfx/34__SFX_windTriple.wav"
Global Const $SCS_SFX_CHAIR_DRAG = "assets/sounds/sfx/35__SFX_chairDrag.wav"
Global Const $SCS_SFX_DROP_01 = "assets/sounds/sfx/33__SFX_drop01.wav"

; L_StudentGoBack (l. 5676) : SBANK.knock().play(0.6, -0.7) ; fx.symbols(porte,
; « toc », 3, lent).
Global Const $SCS_VOL_KNOCK = 0.6
Global Const $SCS_PAN_KNOCK = -0.7
Global Const $SCS_KNOCK_SYMBOLS = 3
; L_StudentGoOut (l. 5665) : la porte reste ouverte 500 ms avant d'etre claquee.
Global Const $SCS_GO_OUT_DOOR_MS = 500
; L_SwapTable (l. 5838) : la table glisse en 1800 ms, drop01 a 1800 ms, la
; place est reprise a 2000 ms.
Global Const $SCS_TABLE_SLIDE_MS = 1800
Global Const $SCS_TABLE_SETTLE_MS = 2000
; L_LaunchItem (l. 5593) : SBANK.windShort().play(0.5).
Global Const $SCS_VOL_PASS_WIND = 0.5
; setPyjama (l. 4842) : 200 >> SBANK.windTriple().play(0.3), fumee 0xCED6E3.
Global Const $SCS_VOL_PYJAMA_WIND = 0.3

; Eleve recu, branche « newbie » de L_StudentGoBack (l. 5733, issue #1187).
Global Const $SCS_SFX_POWER_UP_02 = "assets/sounds/sfx/19__SFX_powerUp02.wav"
; s.event(NewStudentAnnounce, 0x697D1A).
Global Const $SCS_NEWBIE_EVENT_RGB = 0x697D1A
; 1000 >> fx.blink(s, 0xCFFF9F, 8, 3000).
Global Const $SCS_NEWBIE_BLINK_RGB = 0xCFFF9F
Global Const $SCS_NEWBIE_BLINK_DELAY_MS = 1000
Global Const $SCS_NEWBIE_BLINK_COUNT = 8
Global Const $SCS_NEWBIE_BLINK_MS = 3000
; SBANK.powerUp02().play(1, -0.6) ; 1600.
Global Const $SCS_PAN_NEWBIE_POWER_UP = -0.6
Global Const $SCS_NEWBIE_ANNOUNCE_MS = 1600
; Accueil : teacher.say(T_WelcomeNewStudent) ; 1500 ; ... ; studentHit01 (0.5).
Global Const $SCS_NEWBIE_WELCOME_MS = 1500
Global Const $SCS_VOL_NEWBIE_HIT = 0.5
; Objet obtenu par James, le cadeau de l'eleve recu (l. 5765) comme l'objet
; ramasse (TAction.Grab, l. 6332) : t.event(nom de l'objet, 0x3D2C5C) ;
; fx.blink(t, 0xFFD900, 4, 1000).
Global Const $SCS_ITEM_EVENT_RGB = 0x3D2C5C
Global Const $SCS_ITEM_BLINK_RGB = 0xFFD900
Global Const $SCS_ITEM_BLINK_COUNT = 4
Global Const $SCS_ITEM_BLINK_MS = 1000
; TAction.Grab : SBANK.grabItem().play().
Global Const $SCS_SFX_GRAB_ITEM = "assets/sounds/sfx/85__SFX_grabItem.wav"

; La part de glisse d'une table a $fMs (tw TBurnIn de Iso.pull, comme
; SkillScoreUnits_BurnIn : 1 - (1 - t)^3) : 0 au depart, 1 a l'arrivee.
Func SceneScoreRules_TableSlideRatio($fMs)
    If $fMs <= 0 Then Return 0
    If $fMs >= $SCS_TABLE_SLIDE_MS Then Return 1
    Local $fU = 1 - $fMs / $SCS_TABLE_SLIDE_MS
    Return 1 - $fU * $fU * $fU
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
