#include-once

; Bouillonnement de la jauge de self-control (US #944).
;
; La jauge est une ORBE : hudLife.png est un disque de 46x46 dessine en
; remplissage par le bas (cf. Render_DrawHudLifeToGraphics), et hudOver.png pose
; le reflet « verre » par-dessus. L'emetteur Fx_Orb du moteur de particules est
; exactement l'effet de cette orbe dans le SWF d'origine : des bulles qui montent
; jusqu'a la surface, des gouttes posees SUR la ligne du liquide, et de la fumee
; quand l'orbe est basse. Il n'etait jusqu'ici joue que par la demo clavier.
;
; ANCRAGE : Fx_Orb prend le CENTRE de l'orbe, pas la ligne du liquide. Il calcule
; lui-meme la surface a partir de son 3e parametre (`cy + 21 - 42 * fill`) : il
; suffit donc de lui passer le centre et le remplissage pour que les particules
; naissent sur la ligne haute de la jauge, a toute hauteur de liquide.
;
; REPERE : la couche du moteur est a la resolution du monde et se compose a
; l'origine de la game view. Comme $HUD_LOGICAL_SCALE et $WORLD_RENDER_SCALE
; valent tous les deux 2, une unite de couche vaut un pixel DESIGN du HUD -- mais
; l'ancre est quand meme derivee des deux echelles, pour rester juste si l'une
; d'elles change.
;
; Z-ORDER : Gfx_Composite compose la couche d'effets par-dessus TOUTE la game
; view, HUD compris (plan DP_INTERF du SWF) -- donc par-dessus hudOver. Les
; particules de l'orbe passent au-dessus du reflet de verre, et c'est VOULU
; (issue #1004).
;
; L'US #944 avait tente l'inverse : re-blitter le sous-rect de hudOver par-dessus
; les particules, apres le composite, pour rendre l'ordre du SWF (particules
; ENTRE hudLife et hudOver). Ce patch avait deux defauts, tous deux visibles :
;
;   - il recouvrait des pixels qui portaient DEJA hudOver (le cache du HUD le
;     contient), or un SourceOver n'est pas idempotent : sur les 2116 pixels du
;     rect de l'orbe, 1628 sont semi-transparents, et un alpha 0,5 pose deux fois
;     en donne 0,75. L'orbe paraissait plus sombre et ses contours renforces ;
;   - pose en fin de frame dans le buffer logique, il passait par-dessus tout ce
;     qui recouvre le HUD (editeur de cutscene et autres overlays plein ecran).
;
; Le composite du moteur etant une ADDITION saturante (cf. Gfx.au3), le verre ne
; faisait de toute facon qu'attenuer un peu les bulles : les laisser par-dessus
; ne coute qu'un bouillonnement legerement plus lumineux, contre un double alpha
; et un z-order faux en moins. hudOver n'est donc dessine qu'une fois, la ou il
; doit l'etre : dans le cache du HUD (cf. Render_RebuildHudCache).
;
; ANCRAGE : dans l'original l'effet est enregistre dans le conteneur du HUD
; (`fx.orb(hud, ...)`), pas dans celui de la scene. Les effets de la couche etant
; fixes dans le MONDE depuis l'issue #1179, l'emission est encadree par
; Engine_BeginScreenAnchored / Engine_EndScreenAnchored : ses particules ne sont pas
; decalees quand la camera bouge (issue #1303).
;
; CADENCE : une emission par pas de simulation (30 Hz), la cadence a laquelle le
; SWF appelait l'effet -- reglable par $HUD_ORB_FX_PERIOD_MS. Consequence de ce
; bouillonnement permanent, quelle que soit la cadence retenue : tant qu'une
; scene a HUD est affichee, le moteur n'est plus jamais idle et son composite
; tourne a chaque frame au lieu de ne rien faire au repos.

Global Const $HUD_ORB_DESIGN_X = 6       ; ancre de hudLife, en pixels design du HUD
Global Const $HUD_ORB_DESIGN_Y = 28
Global Const $HUD_ORB_DESIGN_SIZE = 46   ; hudLife.png est carree : 46x46

; CADENCE D'EMISSION. Reglee sur le pas de simulation, la cadence a laquelle le
; SWF appelait l'effet : c'est le bouillonnement le plus dense. La monter espace
; les bulles et les gouttes (200 ms = un bouillonnement discret) -- ne pas
; toucher $CFG_SIM_STEP_MS pour ca, il pilote tout le moteur de particules.
Global Const $HUD_ORB_FX_PERIOD_MS = 500

; Horloge propre au module (patron de Gfx.au3) : le pas d'emission se compte en
; temps reel et non en frames, la boucle de jeu tournant bien plus vite que la
; simulation. Montee paresseusement -- pas d'appel de fonction a la racine d'un
; module.
Global $g_hHudOrbFxTimer = 0

; Vrai quand la jauge est effectivement a l'ecran. Les ecrans plein ecran
; « Chez soi » et « Grandes vacances » sortent de Game_Update avant l'appel a
; HudOrbFx_Update, mais les trois autres recouvrent le HUD sans que la boucle ne
; s'arrete : sans cette garde, l'orbe continuerait de bouillonner derriere eux et
; le pool se remplirait pour rien.
Func HudOrbFx_IsActive()
    If Not (Scene_IsSchool() Or Scene_IsRestRoom()) Then
        Return False
    EndIf
    If SkillChoice_IsActive() Or MissionEnd_IsActive() Or Mission_ShouldChooseOffer() Then
        Return False
    EndIf
    Return ($g_tScene[$SCENE_PROF_HP_MAX] > 0)
EndFunc

; Centre de l'orbe en coordonnees de COUCHE (unites monde). La jauge est fixee a
; l'ecran : ce n'est pas une position monde, elle ne passe donc pas par
; Gfx_WorldToLayerX/Y.
Func HudOrbFx_GetLayerCenterX()
    Return $HUD_ORB_DESIGN_X + ($HUD_ORB_DESIGN_SIZE / 2)
EndFunc

Func HudOrbFx_GetLayerCenterY()
    Local $iTopScreen = $g_tEngine[$ENGINE_HUD_TOP] + Render_HudScaledOffset($HUD_ORB_DESIGN_Y)
    Return ($iTopScreen / $WORLD_RENDER_SCALE) + ($HUD_ORB_DESIGN_SIZE / 2)
EndFunc

; Ligne de liquide, en coordonnees de couche, pour un remplissage donne (0..1).
; C'est la formule que Fx_Orb applique en interne a son 3e parametre
; (`cy + 21 - 42 * fill`, cf. $CFG_ORB_SURFACE_Y / $CFG_ORB_MASK_HEIGHT) : tout
; effet qui vise la surface la partage, pour rester colle aux bulles quelle que
; soit la hauteur du liquide. L'offset de +2 des gouttes n'en fait pas partie,
; il est propre a leur lot.
Func HudOrbFx_GetLayerSurfaceY($fFill)
    Return HudOrbFx_GetLayerCenterY() + $CFG_ORB_SURFACE_Y - ($CFG_ORB_MASK_HEIGHT * $fFill)
EndFunc

Func HudOrbFx_Update()
    If Not $g_bGfxReady Or Not HudOrbFx_IsActive() Then
        Return
    EndIf
    ; Fx.orb : `if( Const.LOWQ ) return` (issue #1297). Le moteur de particules
    ; retombe ainsi au repos entre deux effets.
    If Quality_IsLow() Then Return

    If $g_hHudOrbFxTimer = 0 Then
        $g_hHudOrbFxTimer = TimerInit()
    ElseIf TimerDiff($g_hHudOrbFxTimer) < $HUD_ORB_FX_PERIOD_MS Then
        Return
    EndIf
    $g_hHudOrbFxTimer = TimerInit()

    ; La valeur ANIMEE, celle que dessine la jauge : le bouillonnement suit la
    ; descente du liquide au lieu de sauter d'un coup a la nouvelle hauteur.
    Local $fFill = $g_fHudDisplayedHp / $g_tScene[$SCENE_PROF_HP_MAX]
    If $fFill < 0 Then
        $fFill = 0
    ElseIf $fFill > 1 Then
        $fFill = 1
    EndIf

    ; fx.orb(hud, ...) (Manager.hx l. 8876) : les particules vont dans le conteneur
    ; du HUD, elles restent donc fixes a l'ecran quand la camera bouge (issue #1303).
    Engine_BeginScreenAnchored()
    Fx_Orb(HudOrbFx_GetLayerCenterX(), HudOrbFx_GetLayerCenterY(), $fFill)
    Engine_EndScreenAnchored()
EndFunc
