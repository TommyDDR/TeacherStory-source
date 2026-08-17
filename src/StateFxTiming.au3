#include-once

; Mecanique pure des effets d'etat temporises (US #1000).
;
; Trois etats portent un effet qui EVOLUE dans le temps, la ou $STATE_VFX_TABLE
; ne sait decrire qu'un visage fixe :
;   - Enerve      : la tete rougit puis se decolore, une fois, sur 1 s ;
;   - Mort de rire: la tete pompe d'1 px, en boucle, tant que l'etat tient ;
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
; Cycle complet du bond : la tete est BASSE la premiere moitie, a sa place la
; seconde. L'US demande 200 ms entre deux bonds.
Global Const $STATE_FX_LAUGH_CYCLE_MS = 200
; Amplitude en px MONDE, vers le BAS (l'axe Y de l'ecran descend).
Global Const $STATE_FX_LAUGH_BOB_PX = 1

; --- Criterium : bruit repete ------------------------------------------------
Global Const $STATE_FX_CRITERIUM_MIN_MS = 100
Global Const $STATE_FX_CRITERIUM_MAX_MS = 500

; Duree totale du flash de l'enerve.
Func StateFx_AngerFlashDurationMs()
    Return $STATE_FX_ANGER_FLASH_IN_MS + $STATE_FX_ANGER_FLASH_OUT_MS
EndFunc

; Palier de teinte a un instant du flash, dans [0, $STATE_FX_ANGER_TINT_STEPS].
; 0 avant le debut et une fois le flash fini -- c'est ce dernier 0 qui rend la
; tete a sa couleur, le pilote n'a rien a remettre a plat lui-meme.
Func StateFx_AngerTintStep($fElapsedMs)
    If $fElapsedMs <= 0 Then
        Return 0
    EndIf

    Local $fRatio
    If $fElapsedMs < $STATE_FX_ANGER_FLASH_IN_MS Then
        $fRatio = $fElapsedMs / $STATE_FX_ANGER_FLASH_IN_MS
    ElseIf $fElapsedMs < StateFx_AngerFlashDurationMs() Then
        $fRatio = (StateFx_AngerFlashDurationMs() - $fElapsedMs) / $STATE_FX_ANGER_FLASH_OUT_MS
    Else
        Return 0
    EndIf

    Return Int($fRatio * $STATE_FX_ANGER_TINT_STEPS + 0.5)
EndFunc

; Le flash est-il termine ? Le pilote desarme alors son chrono.
Func StateFx_IsAngerFlashOver($fElapsedMs)
    Return $fElapsedMs >= StateFx_AngerFlashDurationMs()
EndFunc

; Force de teinte dans [0, 1] pour un palier donne : ce que consomme le rendu
; (Render_ApplyStudentHeadTintAttributes), la ou le reste du jeu ne manipule que
; des paliers entiers -- une cle de cache doit etre exactement comparable, un
; flottant ne l'est pas.
Func StateFx_AngerTintRatio($iStep)
    If $iStep <= 0 Then
        Return 0
    EndIf
    If $iStep >= $STATE_FX_ANGER_TINT_STEPS Then
        Return 1
    EndIf
    Return $iStep / $STATE_FX_ANGER_TINT_STEPS
EndFunc

; Decalage vertical de la tete d'un eleve mort de rire, en px MONDE.
; $iPhaseMs dephase l'eleve dans le cycle : deux voisins qui rient ne pompent pas
; en synchro (meme idee que $STATE_VFX_FX_PHASE_STEP_MS).
Func StateFx_LaughBobY($fNowMs, $iPhaseMs = 0)
    Local $fCycle = Mod($fNowMs + $iPhaseMs, $STATE_FX_LAUGH_CYCLE_MS)
    If $fCycle < 0 Then
        $fCycle += $STATE_FX_LAUGH_CYCLE_MS
    EndIf
    If $fCycle < $STATE_FX_LAUGH_CYCLE_MS / 2 Then
        Return $STATE_FX_LAUGH_BOB_PX
    EndIf
    Return 0
EndFunc
