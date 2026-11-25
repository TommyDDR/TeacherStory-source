#include-once

; Mecanique pure des effets d'etat temporises (US #1000).
;
; Trois etats portent un effet qui EVOLUE dans le temps, la ou $STATE_VFX_TABLE
; ne sait decrire qu'un visage fixe :
;   - Enerve      : la tete rougit puis se decolore, une fois, sur 1 s ;
;   - Mort de rire: la tete pompe d'1 px, en boucle, tant que l'etat tient ; les
;     poses SA_Laugh et SA_EvilLaugh suivent la meme courbe (issue #1487) ;
;   - Criterium   : un bruit revient a intervalle aleatoire.
; Ce module tient les COURBES de ces trois effets, et rien d'autre. Le pilote
; (StudentStateFx.au3) y ajoute les horloges, les eleves et le rendu.
;
; POURQUOI UN MODULE A PART : meme raison que SkillHopCurve.au3 (US #977) -- il
; ne lit ni horloge, ni global de jeu, tout lui est passe en parametre, et c'est
; la seule facon de le couvrir depuis tests\. Les bornes de ces courbes (la tete
; qui doit repasser EXACTEMENT par le palier 0, sinon l'eleve reste rouge, et le
; bond qui doit repasser EXACTEMENT par 0, sinon sa tete reste enfoncee) sont
; typiquement ce qu'on ne verifie pas a l'oeil.

; --- Enerve : teinte rouge de la tete ---------------------------------------
; Montee puis descente, en ms. L'US demande 500 ms de chaque cote.
Global Const $STATE_FX_ANGER_FLASH_IN_MS = 500
Global Const $STATE_FX_ANGER_FLASH_OUT_MS = 500
; Nombre de paliers de teinte entre 0 (aucune) et la teinte pleine.
;
; La teinte est CUITE dans le composite haut de l'eleve (elle n'a pas de bitmap
; a elle, cf. $g_aStudentHeadTintStep) : chaque changement de palier recuit ce
; bitmap. La quantifier borne donc l'animation a ~2 x 8 recuits sur la seconde,
; pour un seul eleve, au lieu d'un recuit par frame. 8 paliers laissent le degrade
; parfaitement lisible a 60 fps -- l'oeil ne separe pas deux crans de 1/8e de
; teinte espaces de 60 ms.
Global Const $STATE_FX_ANGER_TINT_STEPS = 8

; --- Mort de rire : bond de la tete -----------------------------------------
; SA_Laugh (Student.hx l. 881) : toutes les 3 images, la tete descend d'un pixel ou
; revient a sa place. Elle part droite : 3 images a sa place, 3 images basse.
Global Const $STATE_FX_LAUGH_CYCLE_MS = 200
; Amplitude en px MONDE, vers le BAS (l'axe Y de l'ecran descend).
Global Const $STATE_FX_LAUGH_BOB_PX = 1

; --- Criterium : bruit repete ------------------------------------------------
; Student.hx l. 940 : cd.set("criterium", Lib.rnd(2, 25)), en frames a 30 fps.
Global Const $STATE_FX_CRITERIUM_MIN_MS = 67   ; 2 frames
Global Const $STATE_FX_CRITERIUM_MAX_MS = 833  ; 25 frames

; --- Chantonne : notes qui s'envolent (issue #1201) ---------------------------
; Student.hx l. 950 : (uid + man.time) % 30 == 0, soit une gerbe par seconde a
; 30 fps, dephasee par eleve, de 1 a 3 mots tires dans S_SingNoise.
Global Const $STATE_FX_SING_PERIOD_MS = 1000
Global Const $STATE_FX_SING_WORDS_MIN = 1
Global Const $STATE_FX_SING_WORDS_MAX = 3

; Prochaine gerbe de Chantonne strictement apres $fNowMs : la premiere
; frontiere de periode de l'eleve (dephasee de $iPhaseMs), comme le modulo de
; l'original, qui ne part qu'aux multiples de 30 frames.
Func StateFx_NextSingMs($fNowMs, $iPhaseMs = 0)
    Local $iPeriod = $STATE_FX_SING_PERIOD_MS
    Local $fShifted = $fNowMs + Mod(Int($iPhaseMs), $iPeriod)
    Return (Floor($fShifted / $iPeriod) + 1) * $iPeriod - Mod(Int($iPhaseMs), $iPeriod)
EndFunc

; --- Courbe de teinte, montee puis descente ----------------------------------
; Parametree en ms depuis l'US #1007 : le flash de l'enerve n'est plus que le
; premier de ses clients, une mise en scene d'attaque en demande d'autres (autre
; couleur, autres durees). Les facades « anger » plus bas figent ses 500/500 ms.

Func StateFx_TintDurationMs($iInMs, $iOutMs)
    Return $iInMs + $iOutMs
EndFunc

; Palier de teinte a un instant de la courbe, dans [0, $STATE_FX_ANGER_TINT_STEPS].
; 0 avant le debut et une fois la courbe finie -- c'est ce dernier 0 qui rend la
; tete a sa couleur, le pilote n'a rien a remettre a plat lui-meme.
; Une duree nulle des deux cotes ne teinte donc jamais rien, plutot que de diviser
; par zero.
Func StateFx_TintStep($fElapsedMs, $iInMs, $iOutMs)
    If $fElapsedMs <= 0 Then
        Return 0
    EndIf

    Local $fRatio
    If $iInMs > 0 And $fElapsedMs < $iInMs Then
        $fRatio = $fElapsedMs / $iInMs
    ElseIf $iOutMs > 0 And $fElapsedMs < StateFx_TintDurationMs($iInMs, $iOutMs) Then
        $fRatio = (StateFx_TintDurationMs($iInMs, $iOutMs) - $fElapsedMs) / $iOutMs
    Else
        Return 0
    EndIf

    Return Int($fRatio * $STATE_FX_ANGER_TINT_STEPS + 0.5)
EndFunc

; La courbe est-elle terminee ? Le pilote desarme alors son chrono.
Func StateFx_IsTintOver($fElapsedMs, $iInMs, $iOutMs)
    Return $fElapsedMs >= StateFx_TintDurationMs($iInMs, $iOutMs)
EndFunc

; Force de teinte dans [0, 1] pour un palier donne : ce que consomme le rendu
; (Render_ApplyStudentHeadTintAttributes), la ou le reste du jeu ne manipule que
; des paliers entiers -- une cle de cache doit etre exactement comparable, un
; flottant ne l'est pas.
Func StateFx_TintRatio($iStep)
    If $iStep <= 0 Then
        Return 0
    EndIf
    If $iStep >= $STATE_FX_ANGER_TINT_STEPS Then
        Return 1
    EndIf
    Return $iStep / $STATE_FX_ANGER_TINT_STEPS
EndFunc

; --- Facades du flash de l'enerve --------------------------------------------
; La courbe ci-dessus, figee sur les 500 ms de montee et 500 ms de descente que
; demande l'US #1000.
Func StateFx_AngerFlashDurationMs()
    Return StateFx_TintDurationMs($STATE_FX_ANGER_FLASH_IN_MS, $STATE_FX_ANGER_FLASH_OUT_MS)
EndFunc

Func StateFx_AngerTintStep($fElapsedMs)
    Return StateFx_TintStep($fElapsedMs, $STATE_FX_ANGER_FLASH_IN_MS, $STATE_FX_ANGER_FLASH_OUT_MS)
EndFunc

Func StateFx_IsAngerFlashOver($fElapsedMs)
    Return StateFx_IsTintOver($fElapsedMs, $STATE_FX_ANGER_FLASH_IN_MS, $STATE_FX_ANGER_FLASH_OUT_MS)
EndFunc

; --- Fondu entrant-sortant adouci (issue #1049) --------------------------------
; Une seule duree pour l'aller ET le retour : 0 au depart, plein a la moitie, 0 a
; la fin, chaque moitie adoucie (smoothstep) aux deux bouts. C'est le contour en
; fondu d'un contour d'eleve, comme le palier d'opacite de fx.blink.
;
; Meme raison de quantifier que la teinte : le contour est cuit dans le composite
; de table de l'eleve, chaque palier distinct le recuit.
Global Const $STATE_FX_PULSE_STEPS = 8

; Palier du fondu dans [0, $STATE_FX_PULSE_STEPS]. 0 hors de la fenetre -- ce
; dernier 0 est ce qui eteint le contour -- et pour une duree nulle, plutot que de
; diviser par zero.
Func StateFx_PulseStep($fElapsedMs, $iDurationMs)
    If $iDurationMs <= 0 Or $fElapsedMs <= 0 Or $fElapsedMs >= $iDurationMs Then
        Return 0
    EndIf

    Local $fProgress = $fElapsedMs / $iDurationMs
    Local $fLinear = ($fProgress < 0.5) ? ($fProgress * 2) : ((1 - $fProgress) * 2)
    Local $fEased = $fLinear * $fLinear * (3 - 2 * $fLinear)
    Return Int($fEased * $STATE_FX_PULSE_STEPS + 0.5)
EndFunc

; Opacite dans [0, 1] pour un palier donne, ce que consomme le rendu.
Func StateFx_PulseRatio($iStep)
    If $iStep <= 0 Then
        Return 0
    EndIf
    If $iStep >= $STATE_FX_PULSE_STEPS Then
        Return 1
    EndIf
    Return $iStep / $STATE_FX_PULSE_STEPS
EndFunc

; --- Bond de tete en boucle ---------------------------------------------------
; Tete a sa place la premiere moitie du cycle, BASSE la seconde. Un cycle nul ne fait
; rien bouger, plutot que de diviser par zero.
Func StateFx_LoopBobY($fElapsedMs, $iCycleMs, $iBobPx)
    If $iCycleMs <= 0 Or $fElapsedMs < 0 Then
        Return 0
    EndIf
    If Mod($fElapsedMs, $iCycleMs) < $iCycleMs / 2 Then
        Return 0
    EndIf
    Return $iBobPx
EndFunc

; Bond du rire, $fElapsedMs apres la pose (l'etat Mort de rire ou SA_Laugh /
; SA_EvilLaugh).
Func StateFx_LaughBobY($fElapsedMs)
    Return StateFx_LoopBobY($fElapsedMs, $STATE_FX_LAUGH_CYCLE_MS, $STATE_FX_LAUGH_BOB_PX)
EndFunc

; Les bras montent quand la tete descend (skin.arms.y), mais debout seulement : assis,
; les bras affiches (overArms) ne suivent pas arms.y.
Func StateFx_LaughArmsY($iHeadBobY, $bSeated)
    If $bSeated Then Return 0
    Return -$iHeadBobY
EndFunc

; Le Mort de rire rit-il a cette image ? L'animation de son etat (updatePose l. 743)
; cede a une pose posee par une mise en scene (setAnim), a la bouche qui parle de
; celui qui discute ou chantonne a sa table (SA_Talk, posee apres), et a la marche
; (goto : resetPose).
Func StateFx_IsLaughAnimated($bLaughing, $bVisible, $bWalking, $bPosed, $bTalksAtSeat)
    Return ($bLaughing And $bVisible And Not $bWalking And Not $bPosed And Not $bTalksAtSeat)
EndFunc

; --- Discute, Chantonne : bouche qui parle (issue #1284) ----------------------
; Student.hx l. 880 (SA_Talk), en images a 30 fps : bouche fermee deux images,
; puis ouverte tant que t <= 3 + random(3), le tirage etant refait a chaque image.
Global Const $STATE_FX_FRAME_MS = 1000 / 30
Global Const $STATE_FX_TALK_CLOSED_FRAMES = 2

; Duree de la bouche fermee, en ms.
Func StateFx_TalkClosedMs()
    Return $STATE_FX_TALK_CLOSED_FRAMES * $STATE_FX_FRAME_MS
EndFunc

; Nombre d'images de bouche ouverte pour un tirage $fRandom dans [0, 1[.
; A l'image 4 la bouche se ferme si random(3) = 0 (1 chance sur 3), a l'image 5
; si random(3) <= 1 (2 sur 3 de celles qui restent), a l'image 6 a coup sur.
Func StateFx_TalkOpenFrames($fRandom)
    If $fRandom < 1 / 3 Then Return 4
    If $fRandom < 7 / 9 Then Return 5
    Return 6
EndFunc

Func StateFx_TalkOpenMs($fRandom)
    Return StateFx_TalkOpenFrames($fRandom) * $STATE_FX_FRAME_MS
EndFunc

; Regard de l'eleve qui discute vers son interlocuteur (Student.hx l. 758,
; lookAt(with.sprite.x - sprite.x, 0)) : -1 a gauche, +1 a droite, 0 quand ils
; sont a la meme abscisse.
Func StateFx_ChatLookDir($fPartnerX, $fOwnX)
    If $fPartnerX < $fOwnX Then Return -1
    If $fPartnerX > $fOwnX Then Return 1
    Return 0
EndFunc

; --- Travail personnel : etincelles de la copie (issue #1284) ------------------
; Student.hx l. 956 : cd.hasSet("bookFx", Lib.rnd(10, 20)), en images a 30 fps,
; et Lib.irnd(1, 4) etincelles par gerbe.
Global Const $STATE_FX_BOOK_SPARKS_MIN_FRAMES = 10
Global Const $STATE_FX_BOOK_SPARKS_MAX_FRAMES = 20
Global Const $STATE_FX_BOOK_SPARKS_MIN = 1
Global Const $STATE_FX_BOOK_SPARKS_MAX = 4

; Delai avant la prochaine gerbe pour un tirage $fRandom dans [0, 1[.
Func StateFx_BookSparksDelayMs($fRandom)
    Local $fFrames = $STATE_FX_BOOK_SPARKS_MIN_FRAMES _
            + $fRandom * ($STATE_FX_BOOK_SPARKS_MAX_FRAMES - $STATE_FX_BOOK_SPARKS_MIN_FRAMES)
    Return $fFrames * $STATE_FX_FRAME_MS
EndFunc

; --- Attente de l'eleve : regards et clignements (issue #1285) -----------------
; Student.hx l. 905 : tant qu'aucune animation ne tient l'eleve, il tire toutes
; les Lib.irnd(30, 100) images un regard parmi gauche, centre et droite
; (lookAt(Lib.irnd(0, 2) - 1, 0)) et cligne des yeux. Chaque lookAt venu
; d'ailleurs repousse le prochain tirage de 32 * 3 images (l. 372).
Global Const $STATE_FX_IDLE_WAIT_MIN_FRAMES = 30
Global Const $STATE_FX_IDLE_WAIT_MAX_FRAMES = 100
Global Const $STATE_FX_IDLE_LOOK_HOLD_FRAMES = 96
; Clignement « eyes_blink » (Manager.hx l. 399) : images 1, 2 puis 0, une image
; chacune.
Global Const $STATE_FX_BLINK_FRAMES = 2

; Delai avant le prochain regard pour un tirage $fRandom dans [0, 1[, bornes
; comprises comme Lib.irnd.
Func StateFx_IdleWaitMs($fRandom)
    Local $iSpan = $STATE_FX_IDLE_WAIT_MAX_FRAMES - $STATE_FX_IDLE_WAIT_MIN_FRAMES + 1
    Local $iFrames = $STATE_FX_IDLE_WAIT_MIN_FRAMES + Int($fRandom * $iSpan)
    If $iFrames > $STATE_FX_IDLE_WAIT_MAX_FRAMES Then $iFrames = $STATE_FX_IDLE_WAIT_MAX_FRAMES
    Return $iFrames * $STATE_FX_FRAME_MS
EndFunc

; Regard tire : -1 a gauche, 0 au centre, +1 a droite, a chances egales.
Func StateFx_IdleLook($fRandom)
    Local $iLook = Int($fRandom * 3) - 1
    If $iLook > 1 Then $iLook = 1
    If $iLook < -1 Then $iLook = -1
    Return $iLook
EndFunc

; Attente imposee apres le regard pose par une animation.
Func StateFx_IdleLookHoldMs()
    Return $STATE_FX_IDLE_LOOK_HOLD_FRAMES * $STATE_FX_FRAME_MS
EndFunc

; Yeux du clignement $fElapsedMs apres son depart : $iClosedEyes la premiere
; image, $iHalfEyes la deuxieme, -1 avant et apres (les yeux de l'eleve).
Func StateFx_BlinkEyes($fElapsedMs, $iClosedEyes, $iHalfEyes)
    If $fElapsedMs < 0 Then Return -1
    If $fElapsedMs < $STATE_FX_FRAME_MS Then Return $iClosedEyes
    If $fElapsedMs < $STATE_FX_BLINK_FRAMES * $STATE_FX_FRAME_MS Then Return $iHalfEyes
    Return -1
EndFunc

; Le clignement est-il termine ?
Func StateFx_IsBlinkOver($fElapsedMs)
    Return ($fElapsedMs >= $STATE_FX_BLINK_FRAMES * $STATE_FX_FRAME_MS)
EndFunc
