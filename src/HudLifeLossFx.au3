#include-once

; Trainee de perte sur la jauge de self-control (US #948).
;
; Avant cette US, une perte se voyait uniquement a la descente du liquide :
; $g_tScene[$SCENE_PROF_HP] baisse et $g_fHudDisplayedHp le rejoint par un lerp
; exponentiel (Hud_UpdateDisplayedResources). Le joueur voyait QUE ca descend,
; pas DE COMBIEN. On materialise donc le morceau perdu par une seconde jauge
; « fantome » -- hudLifeRemove.png, dessinee DERRIERE hudLife.png -- qui reste
; figee a la hauteur d'avant degats, puis se vide a son tour.
;
; CHRONOLOGIE d'une perte :
;   t=0      le degat s'applique. Le fantome se fige, hudLife entame sa descente,
;            et quatre gerbes de Fx_ShineMC jaunes partent de la ligne de liquide
;            du fantome (setLife de l'original, issue #1137).
;   ~t=0,3s  hudLife a atteint la nouvelle valeur. C'est LA que demarrent les
;            500 ms d'attente -- pas a l'instant du degat.
;   ~t=0,8s  le fantome descend a son tour, deux fois plus lentement que hudLife.
;
; Un GAIN fait partir les memes gerbes, blanches, de la nouvelle ligne de liquide.
;
; ETAT TOUJOURS PRESENT : il n'y a pas d'objet d'animation cree/detruit, juste un
; $g_fHudRemoveHp qui, au repos, colle a $g_fHudDisplayedHp (le fantome est alors
; invisible, le rendu ne le trace que s'il est STRICTEMENT au-dessus). C'est ce
; qui donne gratuitement la regle des degats enchaines : un nouveau degat ne
; reinitialise rien, il repasse juste en phase WAIT_LIFE en laissant le fantome
; ou il en est -- donc plus haut que hudLife, et les etapes restantes de l'anim
; en cours sont abandonnees.
;
; INVARIANT : $g_fHudRemoveHp >= $g_fHudDisplayedHp. Un soin qui fait remonter
; hudLife au-dessus du fantome le rattrape et referme l'animation.

Global Const $HUD_LIFE_LOSS_PHASE_IDLE = 0       ; le fantome colle a hudLife
Global Const $HUD_LIFE_LOSS_PHASE_WAIT_LIFE = 1  ; hudLife descend, fantome fige
Global Const $HUD_LIFE_LOSS_PHASE_DELAY = 2      ; palier de 500 ms, fantome fige
Global Const $HUD_LIFE_LOSS_PHASE_DRAIN = 3      ; le fantome descend a son tour

; Palier entre la fin de descente de hudLife et le depart du fantome.
Global Const $HUD_LIFE_LOSS_DELAY_MS = 500

; Vitesse du lerp du fantome. Hud_UpdateDisplayedResources utilise 8 pour
; hudLife : la moitie donne exactement le « 2x plus lentement » demande, les deux
; courbes etant la meme exponentielle.
Global Const $HUD_LIFE_LOSS_LERP_RATE = 4

; Seuil de collage, identique a celui du lerp de hudLife : un lerp exponentiel
; est asymptotique, sans ce collage le fantome n'atteindrait jamais sa cible.
Global Const $HUD_LIFE_LOSS_SNAP_EPSILON = 0.02

; Les etincelles de la jauge sont celles de setLife (l. 4904) : leur nombre, leurs
; ecarts et leurs couleurs vivent dans GameFeedbackRules.au3 ($GFB_GAUGE_SHINE_*).

; $g_fHudRemoveHp -- la hauteur du fantome, en PV -- est declaree dans main.au3 a
; cote de $g_fHudDisplayedHp : RenderHud.au3 la lit et est inclus avant ce
; module.
Global $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_IDLE
; Horloge propre au module (patron de HudOrbFx.au3) : le palier se compte en
; temps reel, pas en frames. Montee paresseusement -- pas d'appel de fonction a
; la racine d'un module.
Global $g_hHudLifeLossTimer = 0

; Appelee par Scene_AdjustProfHp des qu'une perte est effectivement appliquee.
; Ne touche PAS a $g_fHudRemoveHp : le fantome garde sa hauteur courante, qu'il
; soit au repos (= hudLife d'avant degats, le cas nominal) ou en pleine anim
; (= plus haut, cas des degats enchainés).
Func HudLifeLossFx_TriggerLoss()
    $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_WAIT_LIFE
    $g_hHudLifeLossTimer = 0
    ; setLife, perte : les etincelles jaunes partent tout de suite, de la ligne du
    ; fantome (la hauteur d'avant le coup).
    HudLifeLossFx_PlayShine($g_fHudRemoveHp, True)
EndFunc

; Appelee par Scene_AdjustProfHp des qu'un gain est effectivement applique :
; setLife, gain -- les etincelles blanches, de la nouvelle ligne de liquide.
Func HudLifeLossFx_TriggerGain()
    HudLifeLossFx_PlayShine($g_tScene[$SCENE_PROF_HP], False)
EndFunc

; Remise a plat : le fantome colle a hudLife, plus aucune anim en cours. Appelee
; par Hud_SyncDisplayedResources, qui couvre les ecritures de PV hors du funnel
; Scene_AdjustProfHp (chargement de partie, restauration des grandes vacances,
; fin de mission).
Func HudLifeLossFx_Reset()
    $g_fHudRemoveHp = $g_fHudDisplayedHp
    $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_IDLE
    $g_hHudLifeLossTimer = 0
EndFunc

; Une passe par frame, APRES Hud_UpdateDisplayedResources : la detection de fin
; de descente lit le $g_fHudDisplayedHp fraichement lerpe.
Func HudLifeLossFx_Update()
    ; Invariant : le fantome ne passe jamais SOUS hudLife. Un soin peut faire
    ; remonter le liquide au-dessus de lui, y compris en pleine descente.
    If $g_fHudRemoveHp < $g_fHudDisplayedHp Then
        $g_fHudRemoveHp = $g_fHudDisplayedHp
    EndIf

    Switch $g_iHudLifeLossPhase
        Case $HUD_LIFE_LOSS_PHASE_IDLE
            $g_fHudRemoveHp = $g_fHudDisplayedHp

        Case $HUD_LIFE_LOSS_PHASE_WAIT_LIFE
            ; Hud_UpdateDisplayedResources colle exactement la valeur animee sur
            ; la cible en fin de course : l'egalite suffit, le <= n'est qu'un
            ; filet si un soin a deja repasse la cible au-dessus.
            If $g_fHudDisplayedHp <= $g_tScene[$SCENE_PROF_HP] Then
                ; Rien a montrer : la perte a ete annulee par un soin arrive
                ; avant la fin de la descente. Pas de palier, pas d'etincelles.
                If $g_fHudRemoveHp <= $g_fHudDisplayedHp Then
                    $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_IDLE
                Else
                    $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_DELAY
                    $g_hHudLifeLossTimer = TimerInit()
                EndIf
            EndIf

        Case $HUD_LIFE_LOSS_PHASE_DELAY
            If $g_fHudRemoveHp <= $g_fHudDisplayedHp Then
                $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_IDLE
            ElseIf TimerDiff($g_hHudLifeLossTimer) >= $HUD_LIFE_LOSS_DELAY_MS Then
                $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_DRAIN
            EndIf

        Case $HUD_LIFE_LOSS_PHASE_DRAIN
            Local $fDeltaSeconds = $g_tEngine[$ENGINE_DELTA_MS] / 1000
            If $fDeltaSeconds <= 0 Then
                Return
            EndIf
            Local $fLerpFactor = 1 - Exp(-$HUD_LIFE_LOSS_LERP_RATE * $fDeltaSeconds)
            $g_fHudRemoveHp += ($g_fHudDisplayedHp - $g_fHudRemoveHp) * $fLerpFactor
            If Abs($g_fHudRemoveHp - $g_fHudDisplayedHp) < $HUD_LIFE_LOSS_SNAP_EPSILON Then
                $g_fHudRemoveHp = $g_fHudDisplayedHp
                $g_iHudLifeLossPhase = $HUD_LIFE_LOSS_PHASE_IDLE
            EndIf
    EndSwitch
EndFunc

; Les etincelles de setLife (l. 4904) sur la ligne de liquide de $fHp points :
;   for(x in 0...4) fx.shineMC(hud, _white.x - 10 + x*7, _white.y + 21 - _maskWhite.height, col, 10);
; jaunes (0xFFC600) a la perte, blanches au gain. Appel DIRECT a Fx_ShineMC et non
; via Gfx_Play : le dispatcher ne sait pas transmettre un nombre de points.
;
; Quand la jauge n'est pas a l'ecran (roulette de skills, fin de mission...), on
; saute l'emission : le fantome, lui, finit sa descente.
Func HudLifeLossFx_PlayShine($fHp, $bLoss)
    If Not $g_bGfxReady Or Not HudOrbFx_IsActive() Or Anim_IsMuted() Then
        Return
    EndIf

    Local $iHpMax = $g_tScene[$SCENE_PROF_HP_MAX]
    If $iHpMax <= 0 Then
        Return
    EndIf

    Local $fFill = $fHp / $iHpMax
    If $fFill < 0 Then
        $fFill = 0
    ElseIf $fFill > 1 Then
        $fFill = 1
    EndIf

    Local $iColor = $bLoss ? $FX_COL_ORIG_SHINE_MC : $PAL_WHITE
    Local $fY = HudOrbFx_GetLayerSurfaceY($fFill)
    ; fx.shineMC(hud, ...) : conteneur du HUD, donc ancrees a l'ecran (issue #1303).
    Engine_BeginScreenAnchored()
    For $i = 0 To $GFB_GAUGE_SHINE_BURSTS - 1
        Fx_ShineMC(HudOrbFx_GetLayerCenterX() + GameFeedbackRules_GaugeShineDx($i), $fY, $iColor, $GFB_GAUGE_SHINE_COUNT)
    Next
    Engine_EndScreenAnchored()
EndFunc
